-- The maps you can switch between with M. Geometry for the FPS3 maps (Cargo, Storage, Complex, Aero)
-- was converted in Blender from kydotL/FPS3's models/maps/*.glb and lives in the place, in
-- ServerStorage.FPSMaps (not in git). Lihid is built from parts by DesertBuilder.lua.
--
-- Positions are map-local studs. Y is ignored for features: they are dropped onto the floor below.
-- Feature kinds: Breakable, Heavy (.50 cal only), Broken (pre-broken wall you vault through), Low (vault over).
-- yaw 0: the wall runs along X and you cross it moving along Z. yaw 90: runs along Z.
-- All lighting and gravity values are first guesses.
local MapData = {}

MapData.Order = { "Range", "Cargo", "Storage", "Complex", "Lihid", "Aero", "Venus" }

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
	Cargo = {
		display = "Cargo",
		rayFrom = 30, -- floor probes start this high (below any roof)
		geometry = "Cargo",
		lighting = { clock = 14, ambient = Color3.fromRGB(110, 120, 135), fogColor = Color3.fromRGB(136, 204, 238), atmosphere = 0.3 },
		floor = { y = 2.2, size = Vector3.new(196, 0.2, 214), material = Enum.Material.Concrete, color = Color3.fromRGB(150, 152, 156) },
		spawns = { { -84, -73 }, { 76, 47 }, { -74, 97 }, { 56, -53 }, { -14, 17 }, { 6, 97 } },
		features = {
			f("Breakable", -64, -3), f("Heavy", -64, 47), f("Broken", -54, -73, 90),
			f("Low", -4, 47, 90), f("Breakable", 26, 7, 90), f("Low", 30, -30),
		},
		dummies = { { -64, 57 }, { -64, 7 }, { 36, 7 } },
	},
	Storage = {
		display = "Storage",
		rayFrom = 12, -- floor probes start this high (below any roof)
		geometry = "Storage",
		lighting = { clock = 13, ambient = Color3.fromRGB(150, 150, 155), fogColor = Color3.fromRGB(235, 235, 240), atmosphere = 0.2 },
		spawns = { { -109, -101 }, { 101, 89 }, { -109, 109 }, { 91, -101 }, { -19, -1 }, { -9, 99 } },
		features = {
			f("Breakable", -109, -71), f("Low", -109, -21, 90), f("Heavy", -109, 29), f("Broken", -59, -71),
			f("Low", -59, -21), f("Breakable", -59, 29), f("Heavy", -49, 79), f("Broken", -9, -91, 90),
		},
		dummies = { { -109, 39 }, { -49, 89 }, { -59, 39 } },
	},
	Complex = {
		display = "Complex",
		rayFrom = 60, -- floor probes start this high (below any roof)
		geometry = "Complex",
		lighting = { clock = 15, ambient = Color3.fromRGB(120, 125, 135), fogColor = Color3.fromRGB(205, 225, 240), atmosphere = 0.35 },
		spawns = { { -200, -150 }, { 200, 130 }, { -110, 150 }, { 100, -150 }, { -50, -40 }, { 40, 100 } },
		features = {
			f("Breakable", -190, -120), f("Low", -190, -70), f("Heavy", -190, -20), f("Broken", -180, 50),
			f("Breakable", -180, 100), f("Low", -160, 150, 90), f("Heavy", -150, -150), f("Broken", -150, 10, 90),
		},
		dummies = { { -190, -10 }, { -150, -140 }, { -190, -110 } },
	},
	Lihid = {
		display = "Lihid",
		rayFrom = 30, -- floor probes start this high (below any roof)
		builder = "Desert",
		lighting = { clock = 16.5, ambient = Color3.fromRGB(150, 125, 95), fogColor = Color3.fromRGB(187, 186, 144), atmosphere = 0.45 },
		spawns = { { -95, -95 }, { 95, 95 }, { -95, 95 }, { 95, -95 }, { 0, -110 }, { 0, 110 } },
		features = {
			f("Breakable", -30, -55), f("Heavy", 30, 55), f("Broken", 0, 0, 90),
			f("Low", -60, 20), f("Low", 60, -20), f("Breakable", 55, 30, 90),
		},
		dummies = { { 30, 65 }, { -30, -45 }, { 10, 0 } },
	},
	Aero = {
		display = "Aero (Moon)",
		rayFrom = 500,
		geometry = "Aero",
		gravity = 60,
		lighting = { clock = 0.5, ambient = Color3.fromRGB(150, 150, 160), outdoor = Color3.fromRGB(200, 200, 210), brightness = 4, fogColor = Color3.fromRGB(0, 0, 0), atmosphere = 0, stars = true },
		spawns = { { 10, 10 }, { -350, -300 }, { 350, 350 }, { 350, -350 }, { -320, 350 }, { 0, -340 } },
		features = {
			f("Breakable", 40, 10, 90), f("Low", -30, 20), f("Heavy", 10, 50), f("Broken", 10, -30),
			f("Low", 60, -40), f("Breakable", -40, -40, 90),
		},
		dummies = { { 10, 60 }, { 50, 10 }, { 10, -40 } },
	},
	Venus = {
		display = "Venus",
		rayFrom = 500,
		geometry = "Aero", -- FPS3 uses the same terrain for Aero and Venus, with a different sky
		gravity = 260,
		lighting = { clock = 17.2, ambient = Color3.fromRGB(150, 120, 80), outdoor = Color3.fromRGB(180, 140, 90), fogColor = Color3.fromRGB(202, 175, 126), atmosphere = 0.55, atmosphereColor = Color3.fromRGB(202, 175, 126) },
		spawns = { { 10, 10 }, { -350, -300 }, { 350, 350 }, { 350, -350 }, { -320, 350 }, { 0, -340 } },
		features = {
			f("Breakable", 40, 10, 90), f("Low", -30, 20), f("Heavy", 10, 50), f("Broken", 10, -30),
			f("Low", 60, -40), f("Breakable", -40, -40, 90),
		},
		dummies = { { 10, 60 }, { 50, 10 }, { 10, -40 } },
	},
}

return MapData
