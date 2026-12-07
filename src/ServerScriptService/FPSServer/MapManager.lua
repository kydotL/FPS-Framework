-- Loads one map at a time into workspace.Map and switches maps when a player asks (M menu).
-- Each map gets its spawns, breakable / .50 cal / vault walls and a few dummies from MapData.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapData = require(ReplicatedStorage.FPS.MapData)
local Destruction = require(script.Parent.Destruction)
local DesertBuilder = require(script.Parent.DesertBuilder)
local Dummies = require(script.Parent.Dummies)

local MapManager = {}

local SWITCH_COOLDOWN = 4

local current = nil
local range = nil
local dummyFolder = nil
local lastSwitch = -math.huge
local rangeLighting = nil
local rangeGravity = workspace.Gravity
local changedRemote = nil

local function saveRangeLighting()
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local sky = Lighting:FindFirstChildOfClass("Sky")
	rangeLighting = {
		ClockTime = Lighting.ClockTime,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		Brightness = Lighting.Brightness,
		FogColor = Lighting.FogColor,
		FogEnd = Lighting.FogEnd,
		atmoDensity = atmo and atmo.Density,
		atmoColor = atmo and atmo.Color,
		atmoDecay = atmo and atmo.Decay,
		atmoHaze = atmo and atmo.Haze,
		stars = sky and sky.StarCount,
		celestial = sky and sky.CelestialBodiesShown,
	}
end

local function applyLighting(l)
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local sky = Lighting:FindFirstChildOfClass("Sky")
	local r = rangeLighting
	Lighting.ClockTime = l and l.clock or r.ClockTime
	Lighting.Ambient = l and l.ambient or r.Ambient
	Lighting.OutdoorAmbient = l and (l.outdoor or l.ambient) or r.OutdoorAmbient
	Lighting.Brightness = l and (l.brightness or 2.5) or r.Brightness
	Lighting.FogColor = l and l.fogColor or r.FogColor
	Lighting.FogEnd = r.FogEnd
	if atmo then
		atmo.Density = l and l.atmosphere or r.atmoDensity
		atmo.Color = l and (l.atmosphereColor or l.fogColor) or r.atmoColor
		atmo.Decay = l and (l.atmosphereColor or l.fogColor) or r.atmoDecay
		atmo.Haze = l and (l.atmosphere > 0.4 and 2.5 or 0.5) or r.atmoHaze
	end
	if sky then
		sky.StarCount = (l and l.stars) and 5000 or r.stars
		sky.CelestialBodiesShown = r.celestial
	end
end

-- Floor height under (x, z) in the map, looking down from above.
local function floorAt(map, x, z, from)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local geo = map:FindFirstChild("Geometry")
	if not geo then
		return 0 -- the range: flat ground at y = 0
	end
	params.FilterDescendantsInstances = { geo }
	local top = from or 60
	local hit = workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -top - 200, 0), params)
	return hit and hit.Position.Y or 0
end

-- Walls stand on the lowest of a few floor samples so they never float on slopes;
-- the extra height is buried in the ground.
local function wallBase(map, x, z, yaw, width, from)
	local cf = CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	local low = math.huge
	for _, dx in { -width / 2, 0, width / 2 } do
		local p = cf:PointToWorldSpace(Vector3.new(dx, 0, 0))
		low = math.min(low, floorAt(map, p.X, p.Z, from))
	end
	return CFrame.new(x, low - 0.05, z) * CFrame.Angles(0, math.rad(yaw), 0)
end

local function buildFeatures(map, data, from)
	local folder = Instance.new("Folder")
	folder.Name = "Features"
	folder.Parent = map
	for _, ft in data.features or {} do
		if ft.kind == "Low" then
			Destruction.buildLowWall(wallBase(map, ft.x, ft.z, ft.yaw, 12, from), folder)
		else
			local k = Destruction.Kinds[ft.kind]
			Destruction.buildWall(ft.kind, wallBase(map, ft.x, ft.z, ft.yaw, k.width, from), folder)
		end
	end
end

local function spawnDummies(map, data, from)
	dummyFolder:ClearAllChildren()
	local gen = (dummyFolder:GetAttribute("Gen") or 0) + 1
	dummyFolder:SetAttribute("Gen", gen)
	local spots = Instance.new("Folder")
	spots.Name = "DummySpots"
	spots.Parent = map
	if data == MapData.Maps.Range then
		for _, s in range.DummySpots:GetChildren() do
			Dummies.spawn(s, dummyFolder)
		end
	end
	for i, d in data.dummies or {} do
		local y = floorAt(map, d[1], d[2], from)
		local s = Instance.new("Part")
		s.Name = "MapDummy" .. i
		s.Anchored = true
		s.CanCollide = false
		s.CanQuery = false
		s.Transparency = 1
		s.Size = Vector3.new(3, 0.2, 3)
		s.CFrame = CFrame.new(d[1], y + 0.1, d[2])
		s.Parent = spots
		Dummies.spawn(s, dummyFolder)
	end
end

local function makeSpawns(map, data, from)
	local folder = Instance.new("Folder")
	folder.Name = "Spawns"
	folder.Parent = map
	for i, s in data.spawns or {} do
		local y = floorAt(map, s[1], s[2], from)
		local sp = Instance.new("SpawnLocation")
		sp.Name = "Spawn" .. i
		sp.Anchored = true
		sp.Neutral = true
		sp.Duration = 0
		sp.CanCollide = false
		sp.CanQuery = false
		sp.Transparency = 1
		sp.Size = Vector3.new(4, 0.2, 4)
		sp.CFrame = CFrame.new(s[1], y + 0.15, s[2])
		local decal = sp:FindFirstChildOfClass("Decal")
		if decal then
			decal:Destroy()
		end
		sp.Parent = folder
	end
end

-- Unloads the current map and loads `name`. Returns true on success.
function MapManager.load(name)
	local data = MapData.Maps[name]
	if not data then
		return false
	end
	local old = workspace:FindFirstChild("Map")
	if old then
		old:Destroy()
	end
	dummyFolder:ClearAllChildren()

	local map = Instance.new("Model")
	map.Name = "Map"
	map:SetAttribute("MapName", name)
	if name == "Range" then
		-- The range keeps its own build, spawn and dummies; its ground is flat at y = 0,
		-- which is what floorAt returns when there is no Geometry to hit.
		range.Parent = workspace
	else
		local geo
		if data.builder == "Desert" then
			geo = DesertBuilder.build()
		else
			local maps = ServerStorage:FindFirstChild("FPSMaps")
			local src = maps and maps:FindFirstChild(data.geometry)
			if not src then
				warn("Map geometry missing: ServerStorage.FPSMaps." .. tostring(data.geometry))
				return false
			end
			geo = src.Geometry:Clone()
		end
		range.Parent = ServerStorage
		geo.Name = "Geometry"
		if data.floor then
			local fl = Instance.new("Part")
			fl.Name = "FloorSurface"
			fl.Anchored = true
			fl.Size = data.floor.size
			fl.CFrame = CFrame.new(0, data.floor.y + 0.05 - data.floor.size.Y / 2, 0)
			fl.Material = data.floor.material
			fl.Color = data.floor.color
			fl.Parent = geo
		end
		geo.Parent = map
	end
	map.Parent = workspace

	local from = data.rayFrom
	makeSpawns(map, data, from)
	buildFeatures(map, data, from)
	spawnDummies(map, data, from)

	workspace.Gravity = data.gravity or rangeGravity
	applyLighting(data.lighting)
	current = name
	workspace:SetAttribute("CurrentMap", name)
	if changedRemote then
		changedRemote:FireAllClients(name)
	end
	-- Everyone starts the new map at one of its spawns.
	for _, p in Players:GetPlayers() do
		task.spawn(function()
			p:LoadCharacter()
		end)
	end
	return true
end

function MapManager.current()
	return current
end

function MapManager.init(opts)
	range = opts.range
	dummyFolder = opts.dummyFolder
	changedRemote = opts.changedRemote
	saveRangeLighting()
	Destruction.setFxRemote(opts.fxRemote)
	opts.switchRemote.OnServerEvent:Connect(function(player, name)
		if type(name) ~= "string" or not MapData.Maps[name] or name == current then
			return
		end
		if os.clock() - lastSwitch < SWITCH_COOLDOWN then
			return
		end
		lastSwitch = os.clock()
		MapManager.load(name)
	end)
	MapManager.load("Range")
end

return MapManager
