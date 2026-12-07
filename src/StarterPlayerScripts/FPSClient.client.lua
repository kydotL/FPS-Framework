-- FPS test range client: first-person gun, aiming down sights, recoil, HUD and the attachment menu.
-- Hits and damage are decided by the server; this script only predicts the visuals.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local FPS = ReplicatedStorage:WaitForChild("FPS")
local WeaponData = require(FPS:WaitForChild("WeaponData"))
local GunBuilder = require(FPS:WaitForChild("GunBuilder"))
local Ballistics = require(FPS:WaitForChild("Ballistics"))
local Effects = require(FPS:WaitForChild("Effects"))
local ViewSpring = require(FPS:WaitForChild("ViewSpring"))
local Movement = require(FPS:WaitForChild("Movement"))
local MapData = require(FPS:WaitForChild("MapData"))
local GunFeel = require(FPS:WaitForChild("GunFeel"))
local MoveData = require(FPS:WaitForChild("MoveData"))
local Feel = WeaponData.Feel
local Remotes = FPS:WaitForChild("Remotes")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local BASE_FOV = 70
local VIEWMODEL_SCALE = 0.6 -- guns are built at world size; shrink them for first person
local INSPECT_CF = CFrame.new(1.3, -0.3, -2.6) * CFrame.Angles(math.rad(8), math.rad(65), math.rad(10))

local state = {
	equipped = nil,
	weapons = {},
	triggerDown = false,
	aimHeld = false,
	aimAlpha = 0,
	sprintHeld = false,
	sprintAlpha = 0,
	menuOpen = false,
	menuAlpha = 0,
	lastShot = 0,
	reloading = false,
	reloadT = 0,
	reloadToken = 0,
	equipT = 1,
	cycleT = 1,
	bobT = 0,
	bullet = nil, -- shot number in the current burst (spray pattern)
	camRecoil = Vector2.zero, -- spray-pattern camera offset applied so far (degrees, x side, y up)
	camRecoilTarget = Vector2.zero,
	spreadNow = 0, -- current inaccuracy cone, for the crosshair
}
for _, name in WeaponData.Order do
	state.weapons[name] = { attachments = {}, ammo = WeaponData.getStats(name, {}).magSize }
end

local function stats()
	return WeaponData.getStats(state.equipped, state.weapons[state.equipped].attachments)
end

-- Springs (ViewSpring: stiffness, damping). Gun kick grows during a spray, Evostrike-style.
local gunKick = ViewSpring.Recoil.new(WeaponData.Feel) -- x pitch (deg), y yaw (deg), z push back (studs)
local camKick = ViewSpring.new(250, 25) -- camera pitch/yaw in degrees
local sway = ViewSpring.new(128, 16)
local lastCamKick = Vector3.zero

---------------------------------------------------------------- GUI
local gui = Instance.new("ScreenGui")
gui.Name = "FPSHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local function frame(props, parent)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in props do
		f[k] = v
	end
	f.Parent = parent
	return f
end
local function label(props, parent)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBold
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.5
	for k, v in props do
		t[k] = v
	end
	t.Parent = parent
	return t
end
local function corner(parent, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 8)
	c.Parent = parent
end

-- Crosshair
local cross = frame({ Name = "Crosshair", Size = UDim2.fromOffset(0, 0), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1 }, gui)
local crossBars = {}
for i, d in { Vector2.new(0, -1), Vector2.new(0, 1), Vector2.new(-1, 0), Vector2.new(1, 0) } do
	local vertical = d.X == 0
	local b = frame({
		Size = vertical and UDim2.fromOffset(2, 9) or UDim2.fromOffset(9, 2),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1),
	}, cross)
	local s = Instance.new("UIStroke")
	s.Thickness = 1
	s.Transparency = 0.4
	s.Parent = b
	crossBars[i] = { bar = b, dir = d }
end
local dot = frame({ Size = UDim2.fromOffset(2, 2), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(1, 1, 1) }, cross)

-- Hit marker
local hitMarker = frame({ Size = UDim2.fromOffset(0, 0), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Visible = false }, gui)
for _, r in { 45, 135, 225, 315 } do
	local rad = math.rad(r)
	frame({
		Size = UDim2.fromOffset(10, 2),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(math.cos(rad) * 11, math.sin(rad) * 11),
		Rotation = r,
		BackgroundColor3 = Color3.new(1, 1, 1),
	}, hitMarker)
end

-- Ammo panel
local ammoPanel = frame({ Size = UDim2.fromOffset(260, 96), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -24), BackgroundColor3 = Color3.fromRGB(15, 15, 20), BackgroundTransparency = 0.35 }, gui)
corner(ammoPanel)
local weaponLabel = label({ Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(10, 6), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 20 }, ammoPanel)
local ammoLabel = label({ Size = UDim2.new(1, -20, 0, 40), Position = UDim2.fromOffset(10, 28), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 36, Font = Enum.Font.GothamBlack }, ammoPanel)
local attLabel = label({ Size = UDim2.new(1, -20, 0, 18), Position = UDim2.fromOffset(10, 70), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 13, Font = Enum.Font.Gotham, TextColor3 = Color3.fromRGB(200, 200, 200), TextTruncate = Enum.TextTruncate.AtEnd }, ammoPanel)

-- Weapon slots
local slotBar = frame({ Size = UDim2.fromOffset(4 * 118, 44), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 24, 1, -24), BackgroundTransparency = 1 }, gui)
local slotFrames = {}
for i, name in WeaponData.Order do
	local f = frame({ Size = UDim2.fromOffset(110, 44), Position = UDim2.fromOffset((i - 1) * 118, 0), BackgroundColor3 = Color3.fromRGB(15, 15, 20), BackgroundTransparency = 0.4 }, slotBar)
	corner(f, 6)
	label({ Size = UDim2.fromScale(1, 1), Text = i .. "  " .. WeaponData.Weapons[name].display, TextSize = 13, TextWrapped = true }, f)
	slotFrames[name] = f
end

-- Controls hint
label({
	Size = UDim2.fromOffset(1050, 22),
	Position = UDim2.fromOffset(16, 12),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextSize = 14,
	Font = Enum.Font.GothamMedium,
	Text = "1-4 guns · Right-click aim · R reload · T attachments · Shift sprint · C crouch · Z prone · Q/E lean · Space vault (jump is low) · F knife (hold to keep: left click slash, right click stab)",
}, gui)

local mapLabel = label({ Size = UDim2.fromOffset(300, 22), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 40), TextXAlignment = Enum.TextXAlignment.Right, TextSize = 16, Font = Enum.Font.GothamBold, Text = "" }, gui)

local reloadLabel = label({ Size = UDim2.fromOffset(200, 24), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 40), Text = "RELOADING", TextSize = 16, Visible = false }, gui)

-- Scope overlay: a round window cut out of black with a huge stroke.
local scope = frame({ Name = "Scope", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, gui)
local lens = frame({ Size = UDim2.fromScale(0.92, 0.92), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1 }, scope)
do
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.DominantAxis = Enum.DominantAxis.Height
	ar.Parent = lens
	corner(lens, 10000)
	local c = lens:FindFirstChildOfClass("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	local s = Instance.new("UIStroke")
	s.Thickness = 2000
	s.Color = Color3.new(0, 0, 0)
	s.Parent = lens
	frame({ Size = UDim2.new(1, 0, 0, 2), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Color3.new(0, 0, 0) }, lens)
	frame({ Size = UDim2.new(0, 2, 1, 0), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Color3.new(0, 0, 0) }, lens)
	local centre = frame({ Size = UDim2.fromOffset(5, 5), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(255, 40, 40) }, lens)
	corner(centre, 3)
end

---------------------------------------------------------------- Viewmodel
local view = { model = nil, info = nil, magParts = {}, parts = {} }

local function makeArm(name)
	local arm = Instance.new("Model")
	arm.Name = name
	local function p(n, size, color)
		local part = Instance.new("Part")
		part.Name = n
		part.Size = size
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = arm
		return part
	end
	p("Sleeve", Vector3.new(0.38, 0.38, 1), Color3.fromRGB(62, 74, 52))
	p("Hand", Vector3.new(0.3, 0.3, 0.36), Color3.fromRGB(234, 184, 146))
	return arm
end
local rightArm = makeArm("RightArm")
local leftArm = makeArm("LeftArm")
local RIGHT_SHOULDER = Vector3.new(0.85, -1.6, 0.4)
local LEFT_SHOULDER = Vector3.new(-0.75, -1.6, 0.2)

local function placeArm(arm, shoulderWorld, handWorld, visible)
	local sleeve, hand = arm.Sleeve, arm.Hand
	local d = handWorld - shoulderWorld
	local len = math.max(d.Magnitude - 0.15, 0.1)
	sleeve.Size = Vector3.new(0.38, 0.38, len)
	sleeve.CFrame = CFrame.lookAt(shoulderWorld + d.Unit * (len / 2), handWorld)
	hand.CFrame = CFrame.lookAt(handWorld, handWorld + d.Unit)
	sleeve.LocalTransparencyModifier = visible and 0 or 1
	hand.LocalTransparencyModifier = visible and 0 or 1
end

local function buildViewmodel()
	if view.model then
		view.model:Destroy()
	end
	local model, info = GunBuilder.build(state.equipped, state.weapons[state.equipped].attachments)
	model.Root.Anchored = true
	model:ScaleTo(VIEWMODEL_SCALE)
	info.aim = model.Root.Aim.CFrame -- sight line after scaling
	view.model = model
	view.info = info
	view.magParts = {}
	view.parts = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(view.parts, p)
			if p:GetAttribute("Mag") or p.Name == "MagCap" or p.Name == "PullTab" then
				table.insert(view.magParts, p)
			end
		end
	end
	model.Parent = camera
	rightArm.Parent = camera
	leftArm.Parent = camera
end

local function setGunVisible(visible)
	for _, p in view.parts do
		p.LocalTransparencyModifier = visible and 0 or 1
	end
end

---------------------------------------------------------------- Knife
-- mode: "gun" (normal), "quick" (tap F: one slash with the gun lowered), "knife" (held out).
local K = WeaponData.Knife
local knife = {
	mode = "gun",
	alpha = 0, -- 0 gun up, 1 knife up
	swingT = 1, -- progress of the current slash (1 = idle)
	swingTime = K.Light.swingTime,
	kind = "Light", -- "Light" slash or "Heavy" stab
	swingSide = 1, -- alternates forehand and backhand
	hitSent = true,
	fHeld = false,
	fDownAt = 0,
	model = GunBuilder.buildKnife(),
	parts = {},
}
knife.model.Root.Anchored = true
knife.model:ScaleTo(0.85) -- a little bigger than the guns so the blade reads on screen
for _, p in knife.model:GetDescendants() do
	if p:IsA("BasePart") then
		table.insert(knife.parts, p)
	end
end
knife.model.Parent = camera

local function setKnifeVisible(visible)
	for _, p in knife.parts do
		p.LocalTransparencyModifier = visible and 0 or 1
	end
end
setKnifeVisible(false)

---------------------------------------------------------------- HUD updates
local function updateHud()
	if not state.equipped then
		return
	end
	local s = stats()
	local w = state.weapons[state.equipped]
	if knife.mode == "knife" then
		weaponLabel.Text = K.display
		ammoLabel.Text = "—"
		ammoLabel.TextColor3 = Color3.new(1, 1, 1)
		attLabel.Text = "Left click / F slash · 1-4 back to guns"
		return
	end
	weaponLabel.Text = s.display
	ammoLabel.Text = string.format("%d / %d", w.ammo, s.magSize)
	ammoLabel.TextColor3 = (w.ammo <= math.ceil(s.magSize * 0.25)) and Color3.fromRGB(255, 120, 90) or Color3.new(1, 1, 1)
	local names = {}
	for _, slot in WeaponData.SlotOrder do
		local a = w.attachments[slot]
		if a then
			table.insert(names, WeaponData.Attachments[a].display)
		end
	end
	attLabel.Text = #names > 0 and table.concat(names, " · ") or "Iron sights · no attachments"
	for name, f in slotFrames do
		f.BackgroundColor3 = (name == state.equipped) and Color3.fromRGB(255, 150, 30) or Color3.fromRGB(15, 15, 20)
	end
end

local hitToken = 0
local function showHitMarker(killed, head)
	hitToken += 1
	local token = hitToken
	for _, b in hitMarker:GetChildren() do
		b.BackgroundColor3 = killed and Color3.fromRGB(255, 60, 60) or (head and Color3.fromRGB(255, 220, 80) or Color3.new(1, 1, 1))
	end
	hitMarker.Visible = true
	task.delay(killed and 0.35 or 0.15, function()
		if hitToken == token then
			hitMarker.Visible = false
		end
	end)
end

---------------------------------------------------------------- Actions
local menu -- forward declaration (built below)

local function cancelReload()
	state.reloadToken += 1
	state.reloading = false
	reloadLabel.Visible = false
	for _, p in view.magParts do
		p.Transparency = 0
	end
end

local function equip(name)
	if state.equipped == name then
		return
	end
	cancelReload()
	state.equipped = name
	state.bullet = nil
	Remotes.Equip:FireServer(name)
	buildViewmodel()
	state.equipT = 0
	updateHud()
	if menu and state.menuOpen then
		menu.refresh()
	end
end

local function reload()
	if not state.equipped or state.reloading then
		return
	end
	local s = stats()
	local w = state.weapons[state.equipped]
	if w.ammo >= s.magSize then
		return
	end
	state.reloading = true
	state.reloadT = 0
	state.reloadToken += 1
	local token = state.reloadToken
	local weapon = state.equipped
	reloadLabel.Visible = true
	Remotes.Reload:FireServer(weapon)
	task.spawn(function()
		local t0 = os.clock()
		local hidden = false
		while os.clock() - t0 < s.reloadTime do
			if state.reloadToken ~= token then
				return
			end
			state.reloadT = (os.clock() - t0) / s.reloadTime
			local shouldHide = state.reloadT > 0.3 and state.reloadT < 0.65
			if shouldHide ~= hidden then
				hidden = shouldHide
				for _, p in view.magParts do
					p.Transparency = hidden and 1 or 0
				end
			end
			RunService.RenderStepped:Wait()
		end
		if state.reloadToken == token then
			state.weapons[weapon].ammo = s.magSize
			state.reloading = false
			state.reloadT = 0
			reloadLabel.Visible = false
			for _, p in view.magParts do
				p.Transparency = 0
			end
			updateHud()
		end
	end)
end

local function characterParts()
	local list = { camera }
	if player.Character then
		table.insert(list, player.Character)
	end
	return list
end

local function fire()
	local s = stats()
	local w = state.weapons[state.equipped]
	if w.ammo <= 0 then
		reload()
		return
	end
	w.ammo -= 1
	local now = os.clock()
	state.bullet = GunFeel.nextBullet(state.bullet, now - state.lastShot, s)
	state.lastShot = now
	local aiming = state.aimAlpha > 0.6
	local origin = camera.CFrame.Position
	local look = camera.CFrame.LookVector
	local seed = math.random(1, 2 ^ 30)
	Remotes.Fire:FireServer(state.equipped, origin, look, seed, aiming)
	-- Same rule the server uses: pattern offset past the crosshair, plus movement inaccuracy.
	local aimDir = GunFeel.offsetDir(look, GunFeel.bulletOffset(s, Feel, state.bullet))
	local spreadDeg = GunFeel.spread(s, Feel, GunFeel.moveInfo(player.Character), state.bullet, aiming)

	-- Predicted visuals (the server makes its own decision about hits)
	local muzzle = view.model.Root.Muzzle.WorldCFrame
	Effects.play(s.suppressed and "MuzzleFlashSuppressed" or "MuzzleFlash", muzzle * CFrame.Angles(0, 0, 0), { scale = s.name == "Sniper" and 1.6 or 1 })
	local dirs = Ballistics.spread(origin, aimDir, seed, s.pellets, spreadDeg)
	for _, d in dirs do
		local res = Ballistics.cast(origin, d, {
			speed = s.castSpeed,
			gravityFactor = s.gravityFactor,
			maxDistance = s.maxDistance,
			penetration = s.penetration,
			exclude = characterParts(),
		})
		Effects.tracer(res.points, muzzle.Position, math.min(s.bulletSpeed, 1200), s.suppressed and Color3.fromRGB(200, 200, 200) or nil)
		for _, h in res.hits do
			local cf = CFrame.lookAt(h.position, h.position + h.normal)
			task.delay(math.min(h.time, 0.5), function()
				if h.character then
					Effects.play("ImpactFlesh", cf)
				else
					Effects.play("ImpactHard", cf, { attachTo = h.instance:IsA("BasePart") and h.instance or nil })
				end
			end)
		end
	end

	-- Recoil: the spray pattern moves the camera (it drifts back after the burst), and a spring
	-- punch kicks the camera and gun on every shot.
	state.camRecoilTarget = GunFeel.cameraOffset(s, Feel, state.bullet)
	local side = (math.random() * 2 - 1) * s.recoilSide
	camKick:impulse(Vector3.new(s.recoilUp * 70, side * 70, 0) * (aiming and 0.8 or 1))
	gunKick:fire(s, state.bullet, side / math.max(s.recoilSide, 0.01))
	if s.name == "Shotgun" or s.name == "Sniper" then
		state.cycleT = 0
	end
	updateHud()
end

local function canFire()
	if not state.equipped or state.reloading or state.menuOpen or state.equipT < 1 then
		return false
	end
	if state.sprintAlpha > 0.3 or Movement.vaulting or knife.mode ~= "gun" or knife.alpha > 0.05 then
		return false
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return false
	end
	return os.clock() - state.lastShot >= stats().fireInterval
end

---------------------------------------------------------------- Attachment menu
menu = {}
do
	local panel = frame({ Name = "AttachmentMenu", Size = UDim2.fromOffset(540, 440), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 30, 0.5, 0), BackgroundColor3 = Color3.fromRGB(18, 18, 24), BackgroundTransparency = 0.08, Visible = false }, gui)
	corner(panel, 12)
	local title = label({ Size = UDim2.new(1, -30, 0, 34), Position = UDim2.fromOffset(16, 10), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 24, Font = Enum.Font.GothamBlack }, panel)
	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "Close"
	closeBtn.Size = UDim2.fromOffset(90, 28)
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -12, 0, 12)
	closeBtn.Text = "Close (T)"
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 14
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
	closeBtn.Modal = true -- frees the mouse while the menu is open
	closeBtn.Parent = panel
	corner(closeBtn, 6)
	local rows = frame({ Name = "Rows", Size = UDim2.new(1, -32, 0, 270), Position = UDim2.fromOffset(16, 52), BackgroundTransparency = 1 }, panel)
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = rows
	local statsLabel = label({ Size = UDim2.new(1, -32, 0, 100), Position = UDim2.new(0, 16, 1, -112), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextSize = 14, Font = Enum.Font.GothamMedium, TextColor3 = Color3.fromRGB(215, 215, 215), TextWrapped = true }, panel)
	local busy = false

	local function choose(slot, attName)
		if busy then
			return
		end
		busy = true
		local weapon = state.equipped
		local ok, atts, ammo = Remotes.SetAttachment:InvokeServer(weapon, slot, attName or "")
		busy = false
		if ok and weapon == state.equipped then
			state.weapons[weapon].attachments = atts or {}
			state.weapons[weapon].ammo = ammo
			cancelReload()
			buildViewmodel()
			updateHud()
			menu.refresh()
		end
	end

	function menu.refresh()
		for _, c in rows:GetChildren() do
			if c:IsA("Frame") then
				c:Destroy()
			end
		end
		local weapon = state.equipped
		local w = state.weapons[weapon]
		title.Text = WeaponData.Weapons[weapon].display
		for order, slot in WeaponData.SlotOrder do
			local options = WeaponData.allowed(weapon, slot)
			if #options == 0 then
				continue
			end
			local row = frame({ Name = slot, Size = UDim2.new(1, 0, 0, 58), BackgroundTransparency = 1, LayoutOrder = order }, rows)
			label({ Size = UDim2.new(1, 0, 0, 18), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 14, Text = WeaponData.SlotNames[slot]:upper(), TextColor3 = Color3.fromRGB(255, 170, 70) }, row)
			local btnRow = frame({ Name = "Buttons", Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 22), BackgroundTransparency = 1 }, row)
			local h = Instance.new("UIListLayout")
			h.FillDirection = Enum.FillDirection.Horizontal
			h.SortOrder = Enum.SortOrder.LayoutOrder
			h.Padding = UDim.new(0, 6)
			h.Parent = btnRow
			local choices = { false }
			for _, o in options do
				table.insert(choices, o)
			end
			for i, choice in choices do
				local selected = (choice == false and w.attachments[slot] == nil) or (choice ~= false and w.attachments[slot] == choice)
				local b = Instance.new("TextButton")
				b.AutomaticSize = Enum.AutomaticSize.X
				b.Size = UDim2.fromOffset(0, 34)
				b.Font = Enum.Font.GothamBold
				b.TextSize = 13
				b.Text = "  " .. (choice and WeaponData.Attachments[choice].display or (slot == "Optic" and "Iron Sights" or "None")) .. "  "
				b.TextColor3 = selected and Color3.fromRGB(20, 20, 20) or Color3.new(1, 1, 1)
				b.BackgroundColor3 = selected and Color3.fromRGB(255, 160, 40) or Color3.fromRGB(48, 48, 58)
				b.AutoButtonColor = true
				b.Name = slot .. "_" .. (choice or "None")
				b.LayoutOrder = i
				b.Parent = btnRow
				corner(b, 6)
				b.Activated:Connect(function()
					choose(slot, choice or nil)
				end)
			end
		end
		local s = stats()
		statsLabel.Text = string.format(
			"Damage %d%s · %d RPM · Mag %d · Reload %.1fs\nRecoil up %.1f / side %.1f · Aim time %.2fs · Zoom %.1fx%s\n(All numbers are first guesses; tune them in WeaponData.)",
			math.floor(s.damage + 0.5),
			s.pellets > 1 and (" x" .. s.pellets) or "",
			s.rpm,
			s.magSize,
			s.reloadTime,
			s.recoilUp,
			s.recoilSide,
			s.aimTime,
			s.zoom,
			s.suppressed and " · Silenced" or ""
		)
	end

	function menu.setOpen(open)
		state.menuOpen = open
		panel.Visible = open
		UserInputService.MouseIconEnabled = open
		if open then
			state.triggerDown = false
			state.aimHeld = false
			menu.refresh()
		end
	end
	closeBtn.Activated:Connect(function()
		menu.setOpen(false)
	end)
end

---------------------------------------------------------------- Map menu (M)
local mapMenu = { open = false }
do
	local panel = frame({ Name = "MapMenu", Size = UDim2.fromOffset(300, 0), AutomaticSize = Enum.AutomaticSize.Y, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -30, 0.5, 0), BackgroundColor3 = Color3.fromRGB(18, 18, 24), BackgroundTransparency = 0.08, Visible = false }, gui)
	corner(panel, 12)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 12)
	pad.PaddingBottom = UDim.new(0, 12)
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingRight = UDim.new(0, 14)
	pad.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = panel
	label({ Size = UDim2.new(1, 0, 0, 30), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 22, Font = Enum.Font.GothamBlack, Text = "Maps", LayoutOrder = 0 }, panel)
	local buttons = {}
	for i, name in MapData.Order do
		local b = Instance.new("TextButton")
		b.Name = "Map_" .. name
		b.Size = UDim2.new(1, 0, 0, 36)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 15
		b.TextXAlignment = Enum.TextXAlignment.Left
		b.Text = "   " .. MapData.Maps[name].display
		b.TextColor3 = Color3.new(1, 1, 1)
		b.BackgroundColor3 = Color3.fromRGB(48, 48, 58)
		b.LayoutOrder = i
		b.Parent = panel
		corner(b, 6)
		buttons[name] = b
		b.Activated:Connect(function()
			Remotes.SwitchMap:FireServer(name)
			mapMenu.setOpen(false)
		end)
	end
	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.Size = UDim2.new(1, 0, 0, 28)
	close.Font = Enum.Font.GothamBold
	close.TextSize = 13
	close.Text = "Close (M) · switching respawns everyone"
	close.TextColor3 = Color3.fromRGB(200, 200, 200)
	close.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
	close.Modal = true
	close.LayoutOrder = 100
	close.Parent = panel
	corner(close, 6)
	close.Activated:Connect(function()
		mapMenu.setOpen(false)
	end)

	function mapMenu.refresh()
		local cur = workspace:GetAttribute("CurrentMap")
		mapLabel.Text = cur and ("Map: " .. MapData.Maps[cur].display) or ""
		for name, b in buttons do
			local on = name == cur
			b.BackgroundColor3 = on and Color3.fromRGB(255, 160, 40) or Color3.fromRGB(48, 48, 58)
			b.TextColor3 = on and Color3.fromRGB(20, 20, 20) or Color3.new(1, 1, 1)
		end
	end
	function mapMenu.setOpen(open)
		if open and state.menuOpen then
			menu.setOpen(false)
		end
		mapMenu.open = open
		panel.Visible = open
		UserInputService.MouseIconEnabled = open or state.menuOpen
		if open then
			state.triggerDown = false
			state.aimHeld = false
			mapMenu.refresh()
		end
	end
	workspace:GetAttributeChangedSignal("CurrentMap"):Connect(mapMenu.refresh)
	mapMenu.refresh()
end
Movement.blocked = function()
	return state.menuOpen or mapMenu.open
end

---------------------------------------------------------------- Knife actions
local function approach(current, target, rate, dt)
	if current < target then
		return math.min(target, current + rate * dt)
	end
	return math.max(target, current - rate * dt)
end
local function ease(t)
	return t * t * (3 - 2 * t)
end

local function canSlash()
	if state.menuOpen or mapMenu.open or Movement.vaulting then
		return false
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0 and knife.swingT >= 1
end

local function startSlash(duration, kind)
	knife.kind = kind or "Light"
	knife.swingT = 0
	knife.swingTime = duration
	knife.swingSide = -knife.swingSide
	knife.hitSent = false
	state.sprintHeld = false
end

local function setKnifeMode(mode)
	knife.mode = mode
	if mode ~= "gun" then
		cancelReload()
		Remotes.Equip:FireServer(state.equipped) -- tells the server to drop any reload in progress
	end
	updateHud()
end

-- F pressed: in gun mode, a quick slash (the knife stays out if F is still held when it ends).
local function onKnifeKey()
	if not canSlash() then
		return
	end
	if knife.mode == "gun" then
		setKnifeMode("quick")
		startSlash(K.quickTime)
	else
		startSlash(K.Light.swingTime)
	end
end

-- Runs every frame from the viewmodel step.
local function updateKnife(dt)
	if knife.swingT < 1 then
		knife.swingT = math.min(1, knife.swingT + dt / knife.swingTime)
		if not knife.hitSent and knife.swingT >= K[knife.kind].hitAt then
			knife.hitSent = true
			Remotes.Knife:FireServer(camera.CFrame.Position, camera.CFrame.LookVector, knife.kind)
		end
		if knife.swingT >= 1 and knife.mode == "quick" then
			setKnifeMode((knife.fHeld and os.clock() - knife.fDownAt >= K.equipHold) and "knife" or "gun")
		end
	end
	-- Holding F in gun mode (e.g. pressed while a slash was blocked) also brings the knife out.
	if knife.mode == "gun" and knife.fHeld and os.clock() - knife.fDownAt >= K.equipHold and canSlash() then
		setKnifeMode("knife")
	end
	if knife.mode == "knife" and state.triggerDown and canSlash() then
		startSlash(K.Light.swingTime)
	end
	knife.alpha = math.clamp(knife.alpha + (knife.mode ~= "gun" and 1 or -1) * dt / 0.12, 0, 1)
end

-- Slash poses in camera space (tuned by eye in Studio). A forehand cuts from the right side of
-- the screen down to the lower left; the next slash is a backhand that cuts back the other way.
local KNIFE_HOLD = CFrame.new(0.6, -0.6, -1.6) * CFrame.Angles(math.rad(40), math.rad(25), math.rad(-55))
local KNIFE_RIGHT = CFrame.new(1.0, 0.05, -1.4) * CFrame.Angles(math.rad(35), math.rad(-5), math.rad(-95))
local KNIFE_LEFT = CFrame.new(-0.35, -0.55, -1.5) * CFrame.Angles(math.rad(-5), math.rad(70), math.rad(-80))
-- Heavy stab: pull the knife back and up, then thrust it forward to the centre of the screen.
local KNIFE_BACK = CFrame.new(0.75, -0.15, -0.9) * CFrame.Angles(math.rad(70), math.rad(10), math.rad(-60))
local KNIFE_THRUST = CFrame.new(0.15, -0.35, -2.3) * CFrame.Angles(math.rad(80), math.rad(0), math.rad(-80))
local function knifePose()
	local t = knife.swingT
	if t >= 1 then
		return KNIFE_HOLD
	end
	if knife.kind == "Heavy" then
		if t < 0.4 then
			return KNIFE_HOLD:Lerp(KNIFE_BACK, ease(t / 0.4))
		elseif t < 0.6 then
			return KNIFE_BACK:Lerp(KNIFE_THRUST, ease((t - 0.4) / 0.2))
		end
		return KNIFE_THRUST:Lerp(KNIFE_HOLD, ease((t - 0.6) / 0.4))
	end
	local from, to = KNIFE_RIGHT, KNIFE_LEFT
	if knife.swingSide < 0 then
		from, to = KNIFE_LEFT, KNIFE_RIGHT
	end
	if t < 0.25 then
		return KNIFE_HOLD:Lerp(from, ease(t / 0.25))
	elseif t < 0.55 then
		return from:Lerp(to, ease((t - 0.25) / 0.3))
	end
	return to:Lerp(KNIFE_HOLD, ease((t - 0.55) / 0.45))
end

---------------------------------------------------------------- Input
UserInputService.InputBegan:Connect(function(input, processed)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if processed or state.menuOpen or mapMenu.open then
			return
		end
		state.triggerDown = true
		if knife.mode == "knife" then
			if canSlash() then
				startSlash(K.Light.swingTime)
			end
		elseif canFire() then
			fire()
		elseif state.equipped and state.weapons[state.equipped].ammo <= 0 then
			reload()
		end
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		if processed or state.menuOpen or mapMenu.open then
			return
		end
		if knife.mode == "knife" then
			-- Heavy stab (Evostrike's knife secondary attack)
			if canSlash() then
				startSlash(K.Heavy.swingTime, "Heavy")
			end
		else
			state.aimHeld = true
		end
	elseif processed then
		return
	elseif input.KeyCode == Enum.KeyCode.F then
		knife.fHeld = true
		knife.fDownAt = os.clock()
		onKnifeKey()
	elseif input.KeyCode == Enum.KeyCode.R then
		if knife.mode == "gun" then
			reload()
		end
	elseif input.KeyCode == Enum.KeyCode.T then
		if mapMenu.open then
			mapMenu.setOpen(false)
		end
		menu.setOpen(not state.menuOpen)
	elseif input.KeyCode == Enum.KeyCode.M then
		mapMenu.setOpen(not mapMenu.open)
	elseif input.KeyCode == Enum.KeyCode.LeftShift then
		state.sprintHeld = true
		Movement.onSprint()
	else
		local keys = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four }
		local i = table.find(keys, input.KeyCode)
		if i then
			if knife.mode ~= "gun" and knife.swingT >= 1 then
				setKnifeMode("gun")
				state.equipT = 0
			end
			if knife.mode == "gun" then
				equip(WeaponData.Order[i])
			end
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		state.triggerDown = false
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		state.aimHeld = false
	elseif input.KeyCode == Enum.KeyCode.LeftShift then
		state.sprintHeld = false
	elseif input.KeyCode == Enum.KeyCode.F then
		knife.fHeld = false
	end
end)

---------------------------------------------------------------- Server messages
Remotes.Ammo.OnClientEvent:Connect(function(weapon, ammo)
	if state.weapons[weapon] then
		state.weapons[weapon].ammo = ammo
		updateHud()
	end
end)

Remotes.HitConfirm.OnClientEvent:Connect(function(pos, damage, head, killed)
	showHitMarker(killed, head)
	Effects.damageNumber(pos, damage, head, killed)
end)

Remotes.WallFx.OnClientEvent:Connect(function(pos, normal, color, n)
	Effects.play("WallDebris", CFrame.lookAt(pos, pos + normal), { color = color })
	if n and n > 8 then
		Effects.play("WallDebris", CFrame.lookAt(pos, pos + normal) * CFrame.new(0, 0, -1), { color = color })
	end
end)

Remotes.KnifeFx.OnClientEvent:Connect(function(pos, normal, flesh)
	Effects.play(flesh and "ImpactFlesh" or "ImpactHard", CFrame.lookAt(pos, pos + normal))
end)

Remotes.MapChanged.OnClientEvent:Connect(function()
	cancelReload()
	if mapMenu.open then
		mapMenu.setOpen(false)
	end
end)

Remotes.ShotFx.OnClientEvent:Connect(function(origin, endPoints, suppressed)
	for _, e in endPoints do
		Effects.tracer({ origin, e }, origin, 1000, suppressed and Color3.fromRGB(200, 200, 200) or nil)
	end
end)

---------------------------------------------------------------- Per frame

local function onCharacter(char)
	player.CameraMode = Enum.CameraMode.LockFirstPerson
	local hum = char:WaitForChild("Humanoid")
	hum.WalkSpeed = 16
	knife.mode = "gun"
	knife.swingT = 1
	knife.alpha = 0
	updateHud()
	for _, w in state.weapons do
		w.ammo = w.ammo -- keep ammo through respawn on the test range
	end
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

RunService:BindToRenderStep("FPSViewmodel", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if not state.equipped or not view.model then
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local alive = hum and hum.Health > 0
	local s = stats()

	updateKnife(dt)
	local kA = ease(knife.alpha)

	-- Automatic fire
	if state.triggerDown and s.auto and canFire() then
		fire()
	end

	-- State blends
	local wantAim = state.aimHeld and knife.mode == "gun" and not state.reloading and not state.menuOpen and state.sprintAlpha < 0.5 and alive
	state.aimAlpha = approach(state.aimAlpha, wantAim and 1 or 0, 1 / s.aimTime, dt)
	local moving = hum and hum.MoveDirection.Magnitude > 0.1
	local wantSprint = state.sprintHeld and moving and not state.aimHeld and not state.menuOpen and Movement.canSprint()
	state.sprintAlpha = approach(state.sprintAlpha, wantSprint and 1 or 0, 5, dt)
	state.menuAlpha = approach(state.menuAlpha, state.menuOpen and 1 or 0, 5, dt)
	state.equipT = approach(state.equipT, 1, 1 / s.equipTime, dt)
	state.cycleT = approach(state.cycleT, 1, 1 / math.max(s.fireInterval * 0.7, 0.1), dt)
	if hum then
		-- Heavier guns are slower (Evostrike's weapon movement penalty); the knife is fastest.
		local top = MoveData.runSpeed + (knife.mode == "knife" and K.moveSpeed or s.moveSpeed) + MoveData.sprintBonus * state.sprintAlpha
		top *= (1 - (1 - MoveData.adsSpeedMult) * state.aimAlpha) * Movement.speedMult()
		Movement.drive(dt, top)
	end

	-- Field of view and mouse sensitivity follow the sight's zoom.
	local a = ease(state.aimAlpha)
	local fov = BASE_FOV / (1 + (s.zoom - 1) * a)
	camera.FieldOfView = fov
	UserInputService.MouseDeltaSensitivity = fov / BASE_FOV

	-- Camera recoil: apply only the change since last frame, so the kick recovers.
	local ck = camKick:update(dt)
	local delta = ck - lastCamKick
	lastCamKick = ck
	camera.CFrame = camera.CFrame * CFrame.Angles(math.rad(delta.X), math.rad(delta.Y), 0)
	-- Spray pattern: the camera follows the pattern while firing and drifts back after.
	if os.clock() - state.lastShot > s.fireInterval * 1.3 then
		state.camRecoilTarget = Vector2.zero
	end
	local goal = state.camRecoilTarget
	local rate = goal.Magnitude > state.camRecoil.Magnitude and 30 or Feel.camRecoverSpeed
	local newRec = state.camRecoil:Lerp(goal, 1 - math.exp(-rate * dt))
	local rd = newRec - state.camRecoil
	state.camRecoil = newRec
	camera.CFrame = camera.CFrame * CFrame.Angles(math.rad(rd.Y), -math.rad(rd.X), 0)
	-- Lean roll (the camera module rebuilds the camera every frame, so this never builds up).
	camera.CFrame = camera.CFrame * Movement.update(dt)

	-- Sway from mouse movement, bob from walking.
	local md = UserInputService:GetMouseDelta()
	sway:impulse(Vector3.new(-md.X, md.Y, 0) * 0.08 * (1 - 0.7 * a))
	local sw = sway:update(dt)
	if moving and hum.FloorMaterial ~= Enum.Material.Air then
		state.bobT += dt * (hum.WalkSpeed / 16) * 9
	end
	local bobAmt = (moving and 1 or 0) * (1 - 0.85 * a) * (1 + state.sprintAlpha)
	local bob = CFrame.new(math.sin(state.bobT) * 0.035 * bobAmt, -math.abs(math.cos(state.bobT)) * 0.03 * bobAmt, 0)

	-- Hip and aim poses. The aim pose lines the sights up with the centre of the screen.
	local hipCF = CFrame.new(s.hipOffset)
	local aimCF = CFrame.new(0, 0, -s.aimDistance) * view.info.aim:Inverse()
	local pose = hipCF:Lerp(aimCF, a)
	pose = pose:Lerp(INSPECT_CF, ease(state.menuAlpha))
	local sp = ease(state.sprintAlpha)
	pose = pose * CFrame.new(-0.15 * sp, -0.25 * sp, 0.1 * sp) * CFrame.Angles(math.rad(-15) * sp, math.rad(35) * sp, math.rad(15) * sp)
	-- Knife out: the gun drops out of view.
	pose = pose * CFrame.new(0, -1.4 * kA, 0.4 * kA) * CFrame.Angles(math.rad(-60) * kA, 0, 0)
	local e = 1 - ease(state.equipT)
	pose = pose * CFrame.new(0, -1.2 * e, 0.3 * e) * CFrame.Angles(math.rad(-50) * e, 0, 0)
	local r = math.sin(math.clamp(state.reloadT, 0, 1) * math.pi)
	if state.reloading then
		pose = pose * CFrame.new(0, -0.35 * r, 0.1 * r) * CFrame.Angles(math.rad(20) * r, math.rad(10) * r, math.rad(35) * r)
	end
	local v = Movement.vaultAlpha
	if v > 0 then
		pose = pose * CFrame.new(0.1 * v, -0.5 * v, 0.2 * v) * CFrame.Angles(math.rad(-25) * v, math.rad(10) * v, math.rad(25) * v)
	end
	local c = math.sin(state.cycleT * math.pi)
	pose = pose * CFrame.new(0, -0.04 * c, 0.12 * c) * CFrame.Angles(math.rad(6) * c, 0, math.rad(-10) * c)
	local k = gunKick:update(dt)
	pose = pose * CFrame.new(0, 0, k.Z * 0.12) * CFrame.Angles(math.rad(k.X), math.rad(k.Y), 0)
	pose = pose * CFrame.Angles(math.rad(sw.Y), math.rad(sw.X), math.rad(sw.X) * 0.6)

	local gunCF = camera.CFrame * bob * pose
	view.model:PivotTo(gunCF)

	-- Scopes with an overlay hide the gun once you're looking through them.
	local scoped = s.overlay and a > 0.9
	scope.Visible = scoped
	local showGun = alive and not scoped and kA < 0.98
	setGunVisible(showGun)
	local root = view.model.Root
	-- Knife: rises from below as the gun drops; the right hand moves to the knife.
	local showKnife = alive and kA > 0.02
	setKnifeVisible(showKnife)
	if showKnife then
		local kcf = camera.CFrame * bob * CFrame.new(0, -1.3 * (1 - kA), 0.3 * (1 - kA)) * knifePose()
		knife.model:PivotTo(kcf * CFrame.Angles(math.rad(sw.Y), math.rad(sw.X), 0))
	end
	local rightHand = showKnife and kA > 0.5 and knife.model.Root.RightHand.WorldPosition or root.RightHand.WorldPosition
	placeArm(rightArm, camera.CFrame:PointToWorldSpace(RIGHT_SHOULDER), rightHand, showGun or showKnife)
	placeArm(leftArm, camera.CFrame:PointToWorldSpace(LEFT_SHOULDER), root.LeftHand.WorldPosition, showGun)

	-- Crosshair spreads with the hip-fire cone and hides when aiming.
	cross.Visible = a < 0.5 and not state.menuOpen and kA < 0.5
	-- Dynamic crosshair: shows the real cone for the next shot (moving, jumping, spraying).
	local nextBullet = GunFeel.nextBullet(state.bullet, os.clock() - state.lastShot, s)
	local cone = GunFeel.spread(s, Feel, GunFeel.moveInfo(char), nextBullet, false)
	state.spreadNow = cone
	local px = math.tan(math.rad(cone)) / math.tan(math.rad(camera.FieldOfView / 2)) * camera.ViewportSize.Y / 2
	local gap = 4 + math.min(px, 120)
	for _, cb in crossBars do
		cb.bar.Position = UDim2.fromOffset(cb.dir.X * (gap + 4), cb.dir.Y * (gap + 4))
	end
	dot.Visible = s.pellets == 1
end)

UserInputService.MouseIconEnabled = false
equip(WeaponData.Order[1])
