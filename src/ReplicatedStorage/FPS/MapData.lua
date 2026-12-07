-- The maps you can switch between with M. Only the test range for now: the FPS3 maps were
-- removed on 2026-12-07. A new map needs `geometry` (a model in ServerStorage.FPSMaps with a
-- "Geometry" child), rayFrom, spawns, features and dummies, as in git history before that date.
--
-- Positions are map-local studs. Y is ignored for features: they are dropped onto the floor below.
-- Feature kinds: Breakable, Heavy (.50 cal only), Broken (pre-broken wall you vault through), Low (vault over).
-- yaw 0: the wall runs along X and you cross it moving along Z. yaw 90: runs along Z.
-- All lighting and gravity values are first guesses.
local MapData = {}

MapData.Order = { "Range" }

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
}

return MapData
