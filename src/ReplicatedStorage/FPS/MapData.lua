-- The maps you can switch between with M.
-- A map needs either `geometry` (a model in ServerStorage.FPSMaps with a "Geometry" child) or
-- `builder` (a module in FPSServer whose build() returns the Geometry model and its features,
-- and whose Spawns lists each team's spawn points). `mode = "TDM"` turns on team deathmatch.
--
-- Positions are map-local studs. Y is ignored for features: they are dropped onto the floor below.
-- Feature kinds: Breakable, Heavy (.50 cal only), Broken (pre-broken wall you vault through), Low (vault over).
-- yaw 0: the wall runs along X and you cross it moving along Z. yaw 90: runs along Z.
-- All lighting and gravity values are first guesses.
local MapData = {}

MapData.Order = { "Range", "Desert" }

local function f(kind, x, z, yaw)
	return { kind = kind, x = x, z = z, yaw = yaw or 0 }
end

MapData.Maps = {
	Range = {
		display = "Test Range",
		-- The range is built by RangeBuilder and keeps its own spawn and dummies.
		features = {
			f("Heavy", 62, -45), f("Breakable", 88, -45),
			f("Low", -60, -14), f("Broken", -60, -60), f("Low", 70, -14),
		},
		dummies = { { 62, -55 }, { 88, -55 }, { -60, -72 } },
	},
	-- Qasr al-Rimal: desert village, 3v3 TDM. Layout: docs/maps/desert-village.md.
	-- Built by FPSServer.DesertVillage; its breakable, .50 cal, broken and low walls are set into
	-- the houses there. Three practice dummies stand on the east side for solo testing.
	Desert = {
		display = "Desert Village (3v3 TDM)",
		builder = "DesertVillage",
		mode = "TDM",
		rayFrom = 40,
		dummies = { { 80, 0 }, { 40, -54 }, { 20, 47 } },
		lighting = {
			clock = 16.4,
			latitude = 28,
			brightness = 3.2,
			ambient = Color3.fromRGB(118, 100, 84),
			outdoor = Color3.fromRGB(150, 128, 104),
			fogColor = Color3.fromRGB(226, 206, 170),
			atmosphere = 0.32,
			atmosphereColor = Color3.fromRGB(236, 214, 176),
			colorShiftTop = Color3.fromRGB(255, 226, 180),
			diffuse = 1,
			specular = 0.6,
		},
		featureStyle = {
			Breakable = { colors = { Color3.fromRGB(184, 136, 92), Color3.fromRGB(168, 122, 82) }, material = Enum.Material.Brick },
			Heavy = { colors = { Color3.fromRGB(150, 138, 120), Color3.fromRGB(138, 126, 110) }, material = Enum.Material.Concrete },
			Broken = { colors = { Color3.fromRGB(222, 200, 160), Color3.fromRGB(214, 192, 152) }, material = Enum.Material.Plaster },
			Low = { color = Color3.fromRGB(200, 168, 124), footColor = Color3.fromRGB(170, 138, 100), material = Enum.Material.Sandstone },
		},
	},
}

return MapData
