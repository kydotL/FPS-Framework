-- Client-side visual effects. Each effect is a small node list in the style of Effekseer:
-- every node has a type, a lifetime and start/end values that are blended over its life.
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Effects = {}

local TEX = {
	spark = "rbxasset://textures/particles/sparkles_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	fire = "rbxasset://textures/particles/fire_main.dds",
}

local fxFolder
local function folder()
	if not fxFolder or not fxFolder.Parent then
		fxFolder = Instance.new("Folder")
		fxFolder.Name = "FPS_FX"
		fxFolder.Parent = workspace.CurrentCamera
	end
	return fxFolder
end
Effects.folder = folder

local function newPart(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		p[k] = v
	end
	p.Parent = folder()
	return p
end

-- Effect definitions (node lists).
Effects.Defs = {
	MuzzleFlash = {
		{ type = "Light", life = 0.06, color = Color3.fromRGB(255, 200, 120), range = 14, brightness = 4 },
		{ type = "Petals", life = 0.05, count = 4, color = Color3.fromRGB(255, 210, 110), length = { 0.5, 0.9 }, width = 0.12 },
		{ type = "Core", life = 0.05, color = Color3.fromRGB(255, 240, 190), size = { 0.25, 0.4 } },
		{ type = "Burst", texture = "smoke", count = 3, life = { 0.4, 0.8 }, speed = { 2, 5 }, size = { 0.3, 1.2 }, color = Color3.fromRGB(200, 200, 200), transparency = { 0.6, 1 } },
	},
	MuzzleFlashSuppressed = {
		{ type = "Burst", texture = "smoke", count = 2, life = { 0.3, 0.6 }, speed = { 1, 3 }, size = { 0.2, 0.7 }, color = Color3.fromRGB(190, 190, 190), transparency = { 0.75, 1 } },
	},
	ImpactHard = {
		{ type = "Burst", texture = "spark", count = 8, life = { 0.15, 0.35 }, speed = { 8, 18 }, size = { 0.25, 0 }, color = Color3.fromRGB(255, 200, 100), light = true, spread = 50 },
		{ type = "Burst", texture = "smoke", count = 4, life = { 0.5, 1.0 }, speed = { 1, 4 }, size = { 0.5, 2 }, color = Color3.fromRGB(170, 160, 150), transparency = { 0.4, 1 }, spread = 40 },
		{ type = "Hole", life = 8, size = 0.22 },
	},
	-- Wall chunks breaking off: dust plus fast chips, tinted with the wall's colour.
	WallDebris = {
		{ type = "Burst", texture = "smoke", count = 10, life = { 0.8, 1.6 }, speed = { 3, 9 }, size = { 1, 4 }, color = Color3.fromRGB(190, 175, 160), transparency = { 0.3, 1 }, spread = 60 },
		{ type = "Burst", texture = "spark", count = 12, life = { 0.3, 0.7 }, speed = { 12, 26 }, size = { 0.4, 0.1 }, color = Color3.fromRGB(150, 130, 110), transparency = { 0, 0.6 }, spread = 70 },
	},
	ImpactFlesh = {
		{ type = "Burst", texture = "smoke", count = 6, life = { 0.25, 0.5 }, speed = { 4, 10 }, size = { 0.3, 1 }, color = Color3.fromRGB(200, 30, 30), transparency = { 0.2, 1 }, spread = 40 },
	},
}

local function lerpRange(r, rng)
	if type(r) == "table" then
		return r[1] + (r[2] - r[1]) * rng:NextNumber()
	end
	return r
end

local rng = Random.new()

local function burst(node, cf, color)
	local p = newPart({ Size = Vector3.new(0.1, 0.1, 0.1), Transparency = 1, CFrame = cf })
	local a = Instance.new("Attachment")
	a.Parent = p
	local e = Instance.new("ParticleEmitter")
	e.Texture = TEX[node.texture] or TEX.spark
	e.Color = ColorSequence.new(color or node.color)
	e.Lifetime = NumberRange.new(node.life[1], node.life[2])
	e.Speed = NumberRange.new(node.speed[1], node.speed[2])
	e.Size = NumberSequence.new(node.size[1], node.size[2])
	local tr = node.transparency or { 0, 1 }
	e.Transparency = NumberSequence.new(tr[1], tr[2])
	e.SpreadAngle = Vector2.new(node.spread or 25, node.spread or 25)
	e.EmissionDirection = Enum.NormalId.Front
	e.LightEmission = node.light and 1 or 0.2
	e.Drag = 3
	e.Rate = 0
	e.Parent = a
	e:Emit(node.count)
	Debris:AddItem(p, node.life[2] + 0.2)
end

-- Plays an effect definition at a CFrame (LookVector = facing direction).
function Effects.play(name, cf, opts)
	opts = opts or {}
	local def = Effects.Defs[name]
	if not def then
		return
	end
	for _, node in def do
		if node.type == "Light" then
			local p = newPart({ Size = Vector3.new(0.1, 0.1, 0.1), Transparency = 1, CFrame = cf })
			local l = Instance.new("PointLight")
			l.Color = node.color
			l.Range = node.range
			l.Brightness = node.brightness
			l.Shadows = false
			l.Parent = p
			Debris:AddItem(p, node.life)
		elseif node.type == "Petals" then
			local spin = rng:NextNumber(0, math.pi * 2)
			for i = 1, node.count do
				local len = lerpRange(node.length, rng) * (opts.scale or 1)
				local ang = spin + (i / node.count) * math.pi * 2
				local p = newPart({
					Size = Vector3.new(node.width, len, node.width),
					Color = node.color,
					CFrame = cf * CFrame.Angles(0, 0, ang) * CFrame.Angles(math.rad(-35), 0, 0) * CFrame.new(0, len / 2, 0),
				})
				Debris:AddItem(p, node.life)
			end
		elseif node.type == "Core" then
			local s = lerpRange(node.size, rng) * (opts.scale or 1)
			local p = newPart({ Shape = Enum.PartType.Ball, Size = Vector3.new(s, s, s), Color = node.color, CFrame = cf, Transparency = 0.1 })
			TweenService:Create(p, TweenInfo.new(node.life), { Transparency = 1, Size = Vector3.new(s, s, s) * 1.6 }):Play()
			Debris:AddItem(p, node.life)
		elseif node.type == "Burst" then
			burst(node, cf, opts.color)
		elseif node.type == "Hole" then
			local p = newPart({
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.02, node.size, node.size),
				Color = Color3.fromRGB(20, 20, 20),
				Material = Enum.Material.SmoothPlastic,
				CFrame = CFrame.lookAt(cf.Position, cf.Position + cf.LookVector) * CFrame.Angles(0, math.rad(90), 0),
			})
			if opts.attachTo and not opts.attachTo.Anchored then
				p.Anchored = false
				p.Massless = true
				local w = Instance.new("WeldConstraint")
				w.Part0 = p
				w.Part1 = opts.attachTo
				w.Parent = p
			end
			Debris:AddItem(p, node.life)
		end
	end
end

-- A glowing tracer that flies along the bullet path at bullet speed.
function Effects.tracer(points, startPos, speed, color)
	if #points < 2 then
		return
	end
	local path = table.clone(points)
	path[1] = startPos
	local segLens, total = {}, 0
	for i = 2, #path do
		segLens[i] = (path[i] - path[i - 1]).Magnitude
		total += segLens[i]
	end
	local len = math.min(4, total)
	local p = newPart({ Size = Vector3.new(0.06, 0.06, len), Color = color or Color3.fromRGB(255, 220, 140), Transparency = 0.1 })
	local function pointAt(d)
		local acc = 0
		for i = 2, #path do
			if acc + segLens[i] >= d then
				local a = (d - acc) / math.max(segLens[i], 1e-3)
				return path[i - 1]:Lerp(path[i], a)
			end
			acc += segLens[i]
		end
		return path[#path]
	end
	local travelled = 0
	local conn
	conn = game:GetService("RunService").RenderStepped:Connect(function(dt)
		travelled += speed * dt
		local head = pointAt(math.min(travelled, total))
		local tail = pointAt(math.max(travelled - len, 0))
		if (head - tail).Magnitude > 0.05 then
			p.Size = Vector3.new(0.06, 0.06, (head - tail).Magnitude)
			p.CFrame = CFrame.lookAt((head + tail) / 2, head)
		end
		if travelled - len >= total then
			conn:Disconnect()
			p:Destroy()
		end
	end)
end

-- Floating damage number at a world position.
function Effects.damageNumber(pos, amount, isHead, killed)
	local p = newPart({ Size = Vector3.new(0.1, 0.1, 0.1), Transparency = 1, CFrame = CFrame.new(pos) })
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(120, 40)
	bb.AlwaysOnTop = true
	bb.StudsOffset = Vector3.new(rng:NextNumber(-0.5, 0.5), 1, 0)
	bb.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.Text = (killed and "☠ " or "") .. tostring(amount)
	t.TextColor3 = isHead and Color3.fromRGB(255, 70, 70) or Color3.fromRGB(255, 255, 255)
	t.TextStrokeTransparency = 0.3
	t.Parent = bb
	TweenService:Create(bb, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = bb.StudsOffset + Vector3.new(0, 2.5, 0) }):Play()
	TweenService:Create(t, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(p, 0.85)
end

return Effects
