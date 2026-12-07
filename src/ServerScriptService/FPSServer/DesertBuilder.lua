-- Builds "Lihid", a desert compound made from parts. FPS3's Lihid model is a copy of another game's
-- map, so this is an original layout in the same sandstone-and-crates theme instead.
local DesertBuilder = {}

local SAND = Color3.fromRGB(214, 186, 140)
local STONE = Color3.fromRGB(196, 168, 124)
local STONE_DARK = Color3.fromRGB(170, 142, 102)
local WOOD = Color3.fromRGB(128, 92, 56)

local function part(parent, name, size, cf, color, material, shape)
	local p = Instance.new(shape == "Wedge" and "WedgePart" or "Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.Sandstone
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- A straight wall from a to b (on the ground), with optional door gaps {from, to} measured along it.
local function wall(parent, a, b, height, thick, gaps, color)
	local dir = (b - a)
	local len = dir.Magnitude
	local u = dir.Unit
	local cuts = { 0 }
	for _, g in gaps or {} do
		table.insert(cuts, g[1])
		table.insert(cuts, g[2])
	end
	table.insert(cuts, len)
	local yaw = CFrame.lookAt(Vector3.zero, Vector3.new(u.X, 0, u.Z))
	for i = 1, #cuts, 2 do
		local s, e = cuts[i], cuts[i + 1]
		if e - s > 0.1 then
			local mid = a + u * ((s + e) / 2)
			part(parent, "Wall", Vector3.new(thick, height, e - s), CFrame.new(mid.X, height / 2, mid.Z) * yaw, color or STONE)
		end
	end
	-- Lintels over the doors
	for _, g in gaps or {} do
		local mid = a + u * ((g[1] + g[2]) / 2)
		local doorH = 8
		if height > doorH + 0.5 then
			part(parent, "Lintel", Vector3.new(thick, height - doorH, g[2] - g[1]), CFrame.new(mid.X, doorH + (height - doorH) / 2, mid.Z) * yaw, STONE_DARK)
		end
	end
	-- A darker trim along the top
	local mid = (a + b) / 2
	part(parent, "Trim", Vector3.new(thick + 0.4, 0.6, len + 0.4), CFrame.new(mid.X, height + 0.3, mid.Z) * yaw, STONE_DARK)
end

-- A flat-roofed building centred on (x, z) with a door in the south wall (+Z side) and the north wall.
local function building(parent, x, z, w, d, h)
	local x0, x1, z0, z1 = x - w / 2, x + w / 2, z - d / 2, z + d / 2
	local door = { w / 2 - 3, w / 2 + 3 }
	wall(parent, Vector3.new(x0, 0, z1), Vector3.new(x1, 0, z1), h, 1.5, { door })
	wall(parent, Vector3.new(x0, 0, z0), Vector3.new(x1, 0, z0), h, 1.5, { door })
	wall(parent, Vector3.new(x0, 0, z0), Vector3.new(x0, 0, z1), h, 1.5, { { d / 2 - 2.5, d / 2 + 2.5 } })
	wall(parent, Vector3.new(x1, 0, z0), Vector3.new(x1, 0, z1), h, 1.5)
	part(parent, "Roof", Vector3.new(w + 1.5, 1, d + 1.5), CFrame.new(x, h + 0.5, z), STONE_DARK)
	-- Parapet so the roof is a fighting position
	for _, s in { { 0, d / 2 }, { 0, -d / 2 } } do
		part(parent, "Parapet", Vector3.new(w + 1.5, 2.5, 0.8), CFrame.new(x + s[1], h + 2.25, z + s[2]), STONE)
	end
	-- Ramp up to the roof on the east side
	local rampLen = h * 2.2
	part(parent, "Ramp", Vector3.new(6, h, rampLen), CFrame.new(x1 + 3.75, h / 2, z - d / 2 + rampLen / 2 + 0.75) * CFrame.Angles(0, math.pi, 0), STONE, Enum.Material.Sandstone, "Wedge")
end

local function crate(parent, x, z, size, stack)
	for i = 0, (stack or 1) - 1 do
		local c = part(parent, "Crate", Vector3.one * size, CFrame.new(x, size / 2 + i * size, z) * CFrame.Angles(0, math.rad((x * 13 + z * 7 + i * 31) % 20 - 10), 0), WOOD, Enum.Material.WoodPlanks)
		c.Name = "Crate"
	end
end

function DesertBuilder.build()
	local model = Instance.new("Model")
	model.Name = "Geometry"
	part(model, "Ground", Vector3.new(280, 2, 280), CFrame.new(0, -1, 0), SAND, Enum.Material.Sand)
	-- Courtyard paving
	part(model, "Paving", Vector3.new(70, 0.2, 70), CFrame.new(0, 0.1, 0), Color3.fromRGB(184, 160, 122), Enum.Material.Cobblestone)

	-- Outer walls with gates on each side
	local R = 130
	wall(model, Vector3.new(-R, 0, -R), Vector3.new(R, 0, -R), 18, 3, { { 120, 140 } })
	wall(model, Vector3.new(-R, 0, R), Vector3.new(R, 0, R), 18, 3, { { 120, 140 } })
	wall(model, Vector3.new(-R, 0, -R), Vector3.new(-R, 0, R), 18, 3)
	wall(model, Vector3.new(R, 0, -R), Vector3.new(R, 0, R), 18, 3)

	-- Buildings
	building(model, -60, -60, 36, 30, 14)
	building(model, 60, 60, 36, 30, 14)
	building(model, -70, 65, 30, 24, 10)
	building(model, 70, -65, 30, 24, 10)

	-- Lane walls with archways
	wall(model, Vector3.new(5, 0, -25), Vector3.new(45, 0, -25), 12, 2, { { 16, 24 } })
	wall(model, Vector3.new(-45, 0, 25), Vector3.new(-5, 0, 25), 12, 2, { { 16, 24 } })
	wall(model, Vector3.new(-100, 0, -40), Vector3.new(-100, 0, 40), 12, 2, { { 35, 45 } })
	wall(model, Vector3.new(100, 0, -40), Vector3.new(100, 0, 40), 12, 2, { { 35, 45 } })

	-- Crates for cover
	crate(model, -20, 50, 4, 2)
	crate(model, -15, 52, 4, 1)
	crate(model, 22, -48, 4, 2)
	crate(model, 18, -52, 3, 1)
	crate(model, -85, 0, 4, 1)
	crate(model, 85, 6, 4, 2)
	crate(model, 0, 80, 5, 1)
	crate(model, 4, -82, 5, 1)
	crate(model, 115, 110, 4, 2)
	crate(model, -115, -110, 4, 2)

	-- Palm-ish posts and awnings for some colour
	for _, p in { { -35, -10 }, { 35, 10 } } do
		part(model, "AwningPost", Vector3.new(0.6, 9, 0.6), CFrame.new(p[1] - 5, 4.5, p[2]), WOOD, Enum.Material.Wood)
		part(model, "AwningPost", Vector3.new(0.6, 9, 0.6), CFrame.new(p[1] + 5, 4.5, p[2]), WOOD, Enum.Material.Wood)
		part(model, "Awning", Vector3.new(12, 0.3, 7), CFrame.new(p[1], 9, p[2] + 3) * CFrame.Angles(math.rad(-12), 0, 0), Color3.fromRGB(170, 60, 45), Enum.Material.Fabric)
	end
	return model
end

return DesertBuilder
