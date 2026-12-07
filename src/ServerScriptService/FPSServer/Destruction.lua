-- Breakable walls, .50 cal-only walls, broken (vaultable) walls and low cover.
--
-- From godot_voxel: a destructible wall is a voxel grid. A hit carves a sphere out of the grid
-- (like VoxelTool's do_sphere in "remove" mode), and the removed cells regrow later.
-- From Effekseer: the debris burst is a node list played on every client (Effects "WallDebris").
-- From JoltPhysics: knocked-out chunks are real bodies, pushed with an impulse at the hit point.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")

local Destruction = {}

local REGROW_TIME = 40 -- seconds before a carved cell grows back (test-place convenience)
local MAX_LOOSE = 80 -- cap on loose debris chunks at once
local loose = 0
local fxRemote = nil

Destruction.Kinds = {
	Breakable = { width = 14, height = 9, thick = 1, voxel = 1, colors = { Color3.fromRGB(196, 140, 90), Color3.fromRGB(176, 122, 78) }, material = Enum.Material.Brick },
	Heavy = { width = 14, height = 10, thick = 2, voxel = 1, colors = { Color3.fromRGB(120, 124, 130), Color3.fromRGB(108, 112, 118) }, material = Enum.Material.Concrete, heavy = true },
	Broken = { width = 16, height = 8, thick = 1, voxel = 1, colors = { Color3.fromRGB(205, 196, 178), Color3.fromRGB(188, 180, 162) }, material = Enum.Material.Plaster, notch = { width = 6, floor = 3 } },
}

local function newPart(props, parent)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		p[k] = v
	end
	p.Parent = parent
	return p
end

local function label(part, face, text, color)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.CanvasSize = Vector2.new(400, 80)
	sg.LightInfluence = 0.6
	sg.Parent = part
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = color
	t.Text = text
	t.Parent = sg
end

-- Builds a voxel wall of `kind` standing on `cf` (cf at the bottom centre, wall runs along its X).
-- style (optional, per map) overrides colors and material so the wall matches the map.
function Destruction.buildWall(kind, cf, parent, style)
	local k = Destruction.Kinds[kind]
	if style then
		k = table.clone(k)
		k.colors = style.colors or k.colors
		k.material = style.material or k.material
	end
	local model = Instance.new("Model")
	model.Name = kind .. "Wall"
	local nx = math.floor(k.width / k.voxel)
	local ny = math.floor(k.height / k.voxel)
	local nz = math.floor(k.thick / k.voxel)
	local rng = Random.new(math.floor(cf.Position.X * 7 + cf.Position.Z * 13))
	for x = 0, nx - 1 do
		local notchFloor = ny
		if k.notch then
			-- A jagged hole down to notch.floor in the middle of the wall, for vaulting through.
			local cx = (x + 0.5) * k.voxel - k.width / 2
			local halfW = k.notch.width / 2
			if math.abs(cx) < halfW then
				notchFloor = math.floor(k.notch.floor / k.voxel) + rng:NextInteger(0, 1)
			elseif math.abs(cx) < halfW + 1.5 then
				notchFloor = math.floor((k.notch.floor + 2.5) / k.voxel) + rng:NextInteger(0, 2)
			end
		end
		for y = 0, ny - 1 do
			if y < notchFloor then
				for z = 0, nz - 1 do
					local local_ = CFrame.new((x + 0.5) * k.voxel - k.width / 2, (y + 0.5) * k.voxel, (z + 0.5) * k.voxel - k.thick / 2)
					local v = newPart({
						Name = "Voxel",
						Size = Vector3.one * k.voxel,
						CFrame = cf * local_,
						Color = k.colors[((x + y) % 2) + 1],
						Material = k.material,
					}, model)
					v:SetAttribute("Voxel", true)
					v:SetAttribute("Home", v.CFrame)
					if k.heavy then
						v:SetAttribute("Heavy", true)
					end
				end
			end
		end
	end
	if k.heavy then
		-- Yellow-black cap and a stencil so players know only the .50 cal breaks it.
		newPart({ Name = "HazardCap", Size = Vector3.new(k.width, 0.3, k.thick + 0.1), CFrame = cf * CFrame.new(0, k.height + 0.15, 0), Color = Color3.fromRGB(240, 190, 30), Material = Enum.Material.Metal }, model)
		local sign = newPart({ Name = "Stencil", Size = Vector3.new(8, 1.6, 0.05), CFrame = cf * CFrame.new(0, k.height - 1.6, -k.thick / 2 - 0.03), Transparency = 1, CanCollide = false, CanQuery = false }, model)
		label(sign, Enum.NormalId.Front, ".50 CAL ONLY", Color3.fromRGB(250, 200, 40))
		local back = sign:Clone()
		back.CFrame = cf * CFrame.new(0, k.height - 1.6, k.thick / 2 + 0.03) * CFrame.Angles(0, math.pi, 0)
		back.Parent = model
	end
	if k.notch then
		-- Rubble at the foot of the hole.
		for i = 1, 6 do
			local s = rng:NextNumber(0.6, 1.3)
			newPart({
				Name = "Rubble",
				Size = Vector3.new(s, s * 0.7, s),
				CFrame = cf * CFrame.new(rng:NextNumber(-3, 3), s * 0.35, (i % 2 == 0 and 1 or -1) * rng:NextNumber(1, 2.5)) * CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 6), rng:NextNumber(0, 1)),
				Color = k.colors[1],
				Material = k.material,
				CanCollide = false,
			}, model)
		end
	end
	model:SetAttribute("Kind", kind)
	model.Parent = parent
	return model
end

-- Low cover you vault over: a concrete barrier with a sandbag top.
-- style (optional) = { color, footColor, material } to match the map, e.g. a mud-brick wall.
function Destruction.buildLowWall(cf, parent, style)
	style = style or {}
	local model = Instance.new("Model")
	model.Name = "LowWall"
	newPart({ Name = "Barrier", Size = Vector3.new(12, 2.6, 1.6), CFrame = cf * CFrame.new(0, 1.3, 0), Color = style.color or Color3.fromRGB(170, 168, 160), Material = style.material or Enum.Material.Concrete }, model)
	newPart({ Name = "BarrierFoot", Size = Vector3.new(12.3, 0.6, 2.4), CFrame = cf * CFrame.new(0, 0.3, 0), Color = style.footColor or Color3.fromRGB(160, 158, 150), Material = style.material or Enum.Material.Concrete }, model)
	for i = 0, 5 do
		local bag = newPart({
			Name = "Sandbag",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1.9, 0.8, 1.2),
			CFrame = cf * CFrame.new(-5 + i * 2, 3.0, 0) * CFrame.Angles(0, 0, 0),
			Color = Color3.fromRGB(150, 130, 92),
			Material = Enum.Material.Fabric,
		}, model)
		bag.Size = Vector3.new(1.9, 0.8, 1.2)
	end
	model.Parent = parent
	return model
end

function Destruction.setFxRemote(remote)
	fxRemote = remote
end

local function characterIn(cf, size)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local chars = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(chars, p.Character)
		end
	end
	params.FilterDescendantsInstances = chars
	return #workspace:GetPartBoundsInBox(cf, size, params) > 0
end

local function regrow(v)
	task.delay(REGROW_TIME, function()
		while v.Parent do
			local home = v:GetAttribute("Home")
			if not characterIn(home, v.Size * 1.2) then
				v.CFrame = home
				v.Transparency = 0
				v.CanCollide = true
				v.CanQuery = true
				v:SetAttribute("Broken", nil)
				return
			end
			task.wait(3) -- don't grow a wall back inside a player
		end
	end)
end

-- Called by the server for every bullet hit. Returns true if the hit carved the wall.
-- stats.breaksHeavy decides whether a "Heavy" voxel can break (only the .50 cal has it).
function Destruction.hit(inst, pos, normal, stats, dir)
	if not inst:GetAttribute("Voxel") or inst:GetAttribute("Broken") then
		return false
	end
	if inst:GetAttribute("Heavy") and not stats.breaksHeavy then
		if fxRemote then
			fxRemote:FireAllClients(pos, normal, inst.Color, 2)
		end
		return false
	end
	local wall = inst.Parent
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { wall }
	local radius = stats.voxelRadius
	local carved = 0
	for _, v in workspace:GetPartBoundsInRadius(pos, radius, params) do
		if v:GetAttribute("Voxel") and not v:GetAttribute("Broken") and (stats.breaksHeavy or not v:GetAttribute("Heavy")) then
			carved += 1
			if loose < MAX_LOOSE then
				local chunk = v:Clone()
				chunk.Name = "VoxelDebris"
				chunk:SetAttribute("Voxel", nil)
				chunk:SetAttribute("Heavy", nil)
				chunk:SetAttribute("Home", nil)
				chunk.Size = v.Size * 0.85
				chunk.Anchored = false
				chunk.CanQuery = false
				chunk.CanTouch = false
				chunk.Parent = workspace
				loose += 1
				task.delay(4, function()
					loose -= 1
				end)
				local push = (dir.Unit + Vector3.new(0, 0.35, 0) + (v.Position - pos) * 0.3).Unit
				chunk:ApplyImpulseAtPosition(push * chunk.AssemblyMass * math.random(14, 28), pos)
				Debris:AddItem(chunk, 4)
			end
			v.Transparency = 1
			v.CanCollide = false
			v.CanQuery = false
			v:SetAttribute("Broken", true)
			regrow(v)
		end
	end
	if carved > 0 and fxRemote then
		fxRemote:FireAllClients(pos, normal, inst.Color, math.min(4 + carved, 14))
	end
	return carved > 0
end

return Destruction
