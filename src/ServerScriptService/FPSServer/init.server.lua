-- FPS test range server. The server owns every hit check and all damage:
-- the client only says "I fired weapon X from here, this way, with this spread seed".
-- The server checks the weapon, fire rate, ammo and origin, then traces the bullets itself.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FPS = ReplicatedStorage:WaitForChild("FPS")
local WeaponData = require(FPS.WeaponData)
local Ballistics = require(FPS.Ballistics)
local RangeBuilder = require(script.RangeBuilder)
local Destruction = require(script.Destruction)
local MapManager = require(script.MapManager)
local Stance = require(script.Stance)
local GunFeel = require(ReplicatedStorage.FPS.GunFeel)
local TDM = require(script.TDM)

-- Remotes
local remotes = FPS:FindFirstChild("Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = FPS
end
local function remote(name, class)
	local r = remotes:FindFirstChild(name)
	if not r then
		r = Instance.new(class)
		r.Name = name
		r.Parent = remotes
	end
	return r
end
local FireRemote = remote("Fire", "RemoteEvent")
local EquipRemote = remote("Equip", "RemoteEvent")
local ReloadRemote = remote("Reload", "RemoteEvent")
local AmmoRemote = remote("Ammo", "RemoteEvent")
local HitConfirm = remote("HitConfirm", "RemoteEvent")
local ShotFx = remote("ShotFx", "RemoteEvent")
local SetAttachment = remote("SetAttachment", "RemoteFunction")
local StanceRemote = remote("Stance", "RemoteEvent")
local SwitchMap = remote("SwitchMap", "RemoteEvent")
local MapChanged = remote("MapChanged", "RemoteEvent")
local WallFx = remote("WallFx", "RemoteEvent")
local KnifeRemote = remote("Knife", "RemoteEvent")
local KnifeFx = remote("KnifeFx", "RemoteEvent")

-- World: the range is one of the maps; MapManager swaps maps when someone presses M.
local range = RangeBuilder.build()
local dummyFolder = workspace:FindFirstChild("Dummies") or Instance.new("Folder")
dummyFolder.Name = "Dummies"
dummyFolder.Parent = workspace
dummyFolder:ClearAllChildren()
MapManager.init({
	range = range,
	dummyFolder = dummyFolder,
	switchRemote = SwitchMap,
	changedRemote = MapChanged,
	fxRemote = WallFx,
})
Stance.init(StanceRemote)

-- Per-player weapon state
local states = {}

local function weaponState(st, name)
	local w = st.weapons[name]
	if not w then
		w = { attachments = {}, ammo = WeaponData.getStats(name, {}).magSize, lastShot = 0, reloadUntil = 0, reloadToken = 0 }
		st.weapons[name] = w
	end
	return w
end

-- Low jump (Kenneth: jump only onto steps and small things; walls and cover are vaulted).
local MoveData = require(ReplicatedStorage.FPS.MoveData)
local function setupJump(char)
	local hum = char:WaitForChild("Humanoid", 10)
	if hum then
		hum.UseJumpPower = false
		hum.JumpHeight = MoveData.jumpHeight
	end
end
local function onPlayer(player)
	states[player] = { equipped = nil, weapons = {} }
	player.CharacterAdded:Connect(setupJump)
	if player.Character then
		task.spawn(setupJump, player.Character)
	end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do
	onPlayer(p)
end
Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)

EquipRemote.OnServerEvent:Connect(function(player, name)
	local st = states[player]
	if not st or type(name) ~= "string" or not WeaponData.Weapons[name] then
		return
	end
	if st.equipped and st.weapons[st.equipped] then
		local old = st.weapons[st.equipped]
		old.reloadUntil = 0
		old.reloadToken += 1 -- switching cancels a reload
	end
	st.equipped = name
	weaponState(st, name)
end)

ReloadRemote.OnServerEvent:Connect(function(player, name)
	local st = states[player]
	if not st or st.equipped ~= name then
		return
	end
	local w = weaponState(st, name)
	local stats = WeaponData.getStats(name, w.attachments)
	local now = os.clock()
	if now < w.reloadUntil or w.ammo >= stats.magSize then
		return
	end
	w.reloadUntil = now + stats.reloadTime * 0.9 -- a little slack for lag
	w.reloadToken += 1
	local token = w.reloadToken
	task.delay(stats.reloadTime * 0.9, function()
		if w.reloadToken == token then
			w.ammo = stats.magSize
			w.reloadUntil = 0
			AmmoRemote:FireClient(player, name, w.ammo)
		end
	end)
end)

SetAttachment.OnServerInvoke = function(player, name, slot, attName)
	local st = states[player]
	if not st or type(name) ~= "string" or not WeaponData.Weapons[name] or type(slot) ~= "string" then
		return false
	end
	if attName == "" then
		attName = nil
	end
	if attName ~= nil and type(attName) ~= "string" then
		return false
	end
	if not WeaponData.isAllowed(name, slot, attName) then
		return false
	end
	if attName == nil and not table.find(WeaponData.SlotOrder, slot) then
		return false
	end
	local w = weaponState(st, name)
	w.attachments[slot] = attName
	w.reloadToken += 1
	w.reloadUntil = 0
	-- Test range: changing attachments gives you a full magazine.
	w.ammo = WeaponData.getStats(name, w.attachments).magSize
	return true, w.attachments, w.ammo
end

-- Applies one bullet hit. Returns damage dealt to a character (or nil).
local function applyHit(shooter, stats, hit, dir, wallMult)
	local inst = hit.instance
	if hit.character then
		local hum = hit.character:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then
			return nil
		end
		local hitPlayer = Players:GetPlayerFromCharacter(hit.character)
		if hitPlayer == shooter or not TDM.canDamage(shooter, hitPlayer) then
			return nil
		end
		local zone = GunFeel.zone(inst.Name)
		local isHead = zone == "Head"
		local dmg = GunFeel.damage(stats, WeaponData.Feel, hit.distance, zone, wallMult)
		local push = dir.Unit * stats.knockback
		hit.character:SetAttribute("LastHitImpulse", push)
		hit.character:SetAttribute("LastHitPart", inst.Name == "Target" and "Torso" or inst.Name)
		hit.character:SetAttribute("LastHitPos", hit.position)
		hum:TakeDamage(dmg)
		if hum.Health > 0 and not inst.Anchored and not hitPlayer then
			inst:ApplyImpulseAtPosition(push * inst.AssemblyMass * 0.5, hit.position)
		end
		if hum.Health <= 0 then
			TDM.onKill(shooter, hit.character)
		end
		return dmg, isHead, hum.Health <= 0, hit.character
	end
	if inst:GetAttribute("Voxel") then
		Destruction.hit(inst, hit.position, hit.normal, stats, dir)
	elseif inst:IsA("BasePart") and not inst.Anchored then
		inst:ApplyImpulseAtPosition(dir.Unit * stats.knockback * inst.AssemblyMass * 0.3, hit.position)
	end
	return nil
end

FireRemote.OnServerEvent:Connect(function(player, name, origin, lookDir, seed, aiming)
	local st = states[player]
	if not st or st.equipped ~= name then
		return
	end
	if typeof(origin) ~= "Vector3" or typeof(lookDir) ~= "Vector3" or type(seed) ~= "number" then
		return
	end
	if lookDir.Magnitude < 0.5 or lookDir.Magnitude ~= lookDir.Magnitude then
		return
	end
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not head or not hum or hum.Health <= 0 then
		return
	end
	if (origin - head.Position).Magnitude > 8 then
		return -- shot from somewhere the player isn't
	end
	local w = weaponState(st, name)
	local stats = WeaponData.getStats(name, w.attachments)
	local now = os.clock()
	if now < w.reloadUntil or w.ammo <= 0 then
		return
	end
	if now - w.lastShot < stats.fireInterval * 0.75 then
		return -- faster than the gun can fire
	end
	-- Spray pattern: the server counts the burst itself (same rule as the client).
	w.bullet = GunFeel.nextBullet(w.bullet, now - w.lastShot, stats)
	w.lastShot = now
	w.ammo -= 1
	-- Firing ends spawn protection early.
	local ff = char:FindFirstChildOfClass("ForceField")
	if ff then
		ff:Destroy()
	end

	-- Where the bullet goes: the client's camera direction (which already shows part of the
	-- recoil), plus the rest of the spray pattern, plus inaccuracy from how the server sees the
	-- shooter moving (speed, in the air, crouched).
	local aimDir = GunFeel.offsetDir(lookDir.Unit, GunFeel.bulletOffset(stats, WeaponData.Feel, w.bullet))
	local spreadDeg = GunFeel.spread(stats, WeaponData.Feel, GunFeel.moveInfo(char), w.bullet, aiming == true)
	local dirs = Ballistics.spread(origin, aimDir, seed, stats.pellets, spreadDeg)
	local endPoints = {}
	local confirms = {}
	for _, d in dirs do
		local res = Ballistics.cast(origin, d, {
			speed = stats.castSpeed,
			gravityFactor = stats.gravityFactor,
			maxDistance = stats.maxDistance,
			penetration = stats.penetration,
			exclude = { char },
		})
		table.insert(endPoints, res.endPos)
		local wallMult = 1
		for _, h in res.hits do
			local dmg, isHead, killed, target = applyHit(player, stats, h, d, wallMult)
			if not h.character then
				wallMult = GunFeel.wallbang(wallMult, h.instance, WeaponData.Feel)
			end
			if dmg then
				local c = confirms[target]
				if not c then
					c = { damage = 0, head = false, killed = false, pos = h.position }
					confirms[target] = c
				end
				c.damage += dmg
				c.head = c.head or isHead
				c.killed = c.killed or killed
			end
		end
	end
	for _, c in confirms do
		HitConfirm:FireClient(player, c.pos, c.damage, c.head, c.killed)
	end
	for _, other in Players:GetPlayers() do
		if other ~= player then
			ShotFx:FireClient(other, origin, endPoints, stats.suppressed)
		end
	end
end)

-- Knife: the client only says "I slashed from here, this way". The server checks the rate and
-- position, sweeps a sphere from the camera itself, and decides damage (backstabs do more).
local lastSlash = {}
Players.PlayerRemoving:Connect(function(player)
	lastSlash[player] = nil
end)
KnifeRemote.OnServerEvent:Connect(function(player, origin, lookDir, kind)
	local K = WeaponData.Knife
	local A = K[kind == "Heavy" and "Heavy" or "Light"]
	if typeof(origin) ~= "Vector3" or typeof(lookDir) ~= "Vector3" then
		return
	end
	if lookDir.Magnitude < 0.5 or lookDir.Magnitude ~= lookDir.Magnitude then
		return
	end
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not head or not hum or hum.Health <= 0 then
		return
	end
	if (origin - head.Position).Magnitude > 8 then
		return
	end
	local now = os.clock()
	if now - (lastSlash[player] or 0) < A.minInterval then
		return
	end
	lastSlash[player] = now
	local st = states[player]
	if st and st.equipped and st.weapons[st.equipped] then
		local w = st.weapons[st.equipped]
		w.reloadUntil = 0
		w.reloadToken += 1 -- a knife slash cancels a reload
	end

	local dir = lookDir.Unit
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }
	-- Start the sweep a little behind the camera so a target pressed against you still counts.
	local start = origin - dir * K.radius
	local res = workspace:Spherecast(start, K.radius, dir * (K.range + K.radius), params)
	if not res then
		return
	end
	local inst = res.Instance
	local target = Ballistics.findCharacter(inst)
	if target then
		local thum = target:FindFirstChildOfClass("Humanoid")
		local victim = Players:GetPlayerFromCharacter(target)
		if not thum or thum.Health <= 0 or victim == player or not TDM.canDamage(player, victim) then
			return
		end
		local troot = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
		local flat = Vector3.new(dir.X, 0, dir.Z)
		local back = false
		if troot and flat.Magnitude > 0.1 then
			local facing = Vector3.new(troot.CFrame.LookVector.X, 0, troot.CFrame.LookVector.Z)
			back = facing.Magnitude > 0.1 and facing.Unit:Dot(flat.Unit) > K.backstabDot
		end
		local dmg = back and A.backstabDamage or A.damage
		if inst.Name == "Head" then
			dmg = math.floor(dmg * K.headMult + 0.5)
		end
		local push = dir * K.knockback
		target:SetAttribute("LastHitImpulse", push)
		target:SetAttribute("LastHitPart", inst.Name == "Target" and "Torso" or inst.Name)
		target:SetAttribute("LastHitPos", res.Position)
		thum:TakeDamage(dmg)
		if thum.Health <= 0 then
			TDM.onKill(player, target)
		end
		HitConfirm:FireClient(player, res.Position, dmg, back, thum.Health <= 0)
		KnifeFx:FireAllClients(res.Position, res.Normal, true)
	else
		if inst:GetAttribute("Voxel") then
			Destruction.hit(inst, res.Position, res.Normal, K, dir)
		end
		KnifeFx:FireAllClients(res.Position, res.Normal, false)
	end
end)
