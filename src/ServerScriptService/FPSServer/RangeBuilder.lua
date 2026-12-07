-- Builds the shooting range (floor, lanes, dummy spots, test walls) if it isn't in the place yet.
-- The voxel wall borrows godot_voxel's idea: a grid of blocks that bullets carve out, then regrow.
local Debris = game:GetService("Debris")

local RangeBuilder = {}

local function part(props, parent)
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

local function sign(text, cf, parent)
	local board = part({ Name = "Sign", Size = Vector3.new(6, 2.2, 0.3), CFrame = cf, Color = Color3.fromRGB(245, 245, 245) }, parent)
	part({ Name = "SignPost", Size = Vector3.new(0.4, 3, 0.4), CFrame = cf * CFrame.new(0, -2.5, 0.2), Color = Color3.fromRGB(90, 70, 50) }, parent)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.CanvasSize = Vector2.new(300, 110)
	sg.Parent = board
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(30, 30, 30)
	t.Text = text
	t.Parent = sg
	return board
end

function RangeBuilder.build()
	local existing = workspace:FindFirstChild("FPSRange")
	if existing then
		return existing
	end
	local range = Instance.new("Model")
	range.Name = "FPSRange"

	part({ Name = "Ground", Size = Vector3.new(260, 2, 460), CFrame = CFrame.new(0, -1, -190), Color = Color3.fromRGB(86, 148, 72), Material = Enum.Material.Grass }, range)
	part({ Name = "FiringLine", Size = Vector3.new(60, 0.05, 0.5), CFrame = CFrame.new(0, 0.03, -2), Color = Color3.fromRGB(255, 255, 255), Material = Enum.Material.Neon }, range)
	part({ Name = "FiringPad", Size = Vector3.new(60, 0.2, 18), CFrame = CFrame.new(0, 0.1, 7), Color = Color3.fromRGB(150, 150, 155), Material = Enum.Material.Concrete }, range)
	for i, x in { -40, -20, 20, 40 } do
		part({ Name = "LaneLine" .. i, Size = Vector3.new(0.4, 0.05, 330), CFrame = CFrame.new(x, 0.03, -168), Color = Color3.fromRGB(235, 235, 235), Material = Enum.Material.SmoothPlastic }, range)
	end
	part({ Name = "Backstop", Size = Vector3.new(220, 40, 8), CFrame = CFrame.new(0, 20, -345), Color = Color3.fromRGB(120, 92, 62), Material = Enum.Material.Ground }, range)
	part({ Name = "WallLeft", Size = Vector3.new(4, 12, 360), CFrame = CFrame.new(-112, 6, -165), Color = Color3.fromRGB(160, 160, 165), Material = Enum.Material.Concrete }, range)
	part({ Name = "WallRight", Size = Vector3.new(4, 12, 360), CFrame = CFrame.new(112, 6, -165), Color = Color3.fromRGB(160, 160, 165), Material = Enum.Material.Concrete }, range)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "RangeSpawn"
	spawn.Size = Vector3.new(6, 0.4, 6)
	spawn.CFrame = CFrame.new(0, 0.4, 10)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = Color3.fromRGB(255, 170, 0)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Parent = range

	-- Dummy spots: dummies stand on these and face the firing line.
	local spots = Instance.new("Folder")
	spots.Name = "DummySpots"
	spots.Parent = range
	local function spot(name, x, z, walker)
		local s = part({ Name = name, Size = Vector3.new(3, 0.2, 3), CFrame = CFrame.new(x, 0.1, z), Color = Color3.fromRGB(255, 120, 40), Material = Enum.Material.SmoothPlastic, CanCollide = false }, spots)
		if walker then
			s:SetAttribute("Walker", true)
			s.Transparency = 1
		end
		return s
	end
	for i, x in { -12, -4, 4, 12 } do
		spot("Near" .. i, x, -25)
	end
	for i, x in { -10, 0, 10 } do
		spot("Mid" .. i, x, -60)
	end
	spot("Walker", -25, -90, true)
	for i, x in { -8, 8 } do
		spot("Far" .. i, x, -150)
	end
	for i, x in { -10, 0, 10 } do
		spot("Sniper" .. i, x, -300)
	end
	spot("BehindWall", -30, -50)

	sign("25 studs", CFrame.new(-22, 4, -25) * CFrame.Angles(0, math.pi, 0), range)
	sign("60 studs", CFrame.new(-22, 4, -60) * CFrame.Angles(0, math.pi, 0), range)
	sign("90 studs: moving", CFrame.new(-38, 4, -90) * CFrame.Angles(0, math.pi, 0), range)
	sign("150 studs", CFrame.new(-22, 4, -150) * CFrame.Angles(0, math.pi, 0), range)
	sign("300 studs: sniper", CFrame.new(-25, 4, -300) * CFrame.Angles(0, math.pi, 0), range)

	-- Penetration test: a 1-stud concrete wall. Only the .50 cal goes through it.
	part({ Name = "PenetrationWall", Size = Vector3.new(10, 8, 1), CFrame = CFrame.new(-30, 4, -42), Color = Color3.fromRGB(175, 175, 180), Material = Enum.Material.Concrete }, range)
	sign("Only the .50 cal goes through", CFrame.new(-30, 9.6, -42) * CFrame.Angles(0, math.pi, 0), range)

	-- Voxel wall
	local voxels = Instance.new("Folder")
	voxels.Name = "VoxelWall"
	voxels.Parent = range
	local origin = CFrame.new(30, 0, -40)
	for x = 0, 9 do
		for y = 0, 6 do
			local shade = ((x + y) % 2 == 0) and Color3.fromRGB(196, 140, 90) or Color3.fromRGB(176, 122, 78)
			local v = part({
				Name = "Voxel",
				Size = Vector3.new(1, 1, 1),
				CFrame = origin * CFrame.new(x - 4.5, y + 0.5, 0),
				Color = shade,
				Material = Enum.Material.SmoothPlastic,
			}, voxels)
			v:SetAttribute("Voxel", true)
			v:SetAttribute("Home", v.CFrame)
		end
	end
	sign("Breakable wall", CFrame.new(30, 9, -40) * CFrame.Angles(0, math.pi, 0), range)

	range.Parent = workspace
	return range
end

-- Knocks out voxels around a hit, then they grow back.
function RangeBuilder.breakVoxels(range, pos, radius, dir)
	local folder = range:FindFirstChild("VoxelWall")
	if not folder then
		return
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { folder }
	for _, v in workspace:GetPartBoundsInRadius(pos, radius, params) do
		if v:GetAttribute("Voxel") and not v:GetAttribute("Broken") then
			local home = v:GetAttribute("Home")
			local chunk = v:Clone()
			chunk.Name = "VoxelDebris"
			chunk:SetAttribute("Voxel", nil)
			chunk.Size = Vector3.new(0.9, 0.9, 0.9)
			chunk.Anchored = false
			chunk.CanQuery = false
			chunk.Parent = workspace
			chunk:ApplyImpulse((dir + Vector3.new(0, 0.4, 0)).Unit * chunk.AssemblyMass * math.random(15, 30))
			Debris:AddItem(chunk, 4)
			v.Transparency = 1
			v.CanCollide = false
			v.CanQuery = false
			v:SetAttribute("Broken", true)
			task.delay(12, function()
				if v.Parent then
					v.CFrame = home
					v.Transparency = 0
					v.CanCollide = true
					v.CanQuery = true
					v:SetAttribute("Broken", nil)
				end
			end)
		end
	end
end

return RangeBuilder
