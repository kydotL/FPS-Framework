-- Builds "Qasr al-Rimal", the desert village 3v3 map, from the layout in docs/maps/desert-village.md.
--
-- Everything is generated here so the map lives in git. Detail meshes (pointed arches, domes,
-- crates, barrels, palms, awnings, tents, carts, the well and a wrecked boat) come from the
-- Blender kit "Desert_Kit" (Model asset 89279231299567), kept in ServerStorage.FPSMapKit.Desert.
-- Without the kit the map still builds; it just loses those details.
--
-- Units are studs, +X east, +Z south, ground y = 0. The west half is described once and mirrored
-- (x -> -x) for the east team; the centre pieces on x = 0 are built once.
-- Returns the Geometry model plus the features (breakable, .50 cal, broken and low walls) that
-- MapManager places with Destruction.
local ServerStorage = game:GetService("ServerStorage")

local DesertVillage = {}

local T = 1.5 -- wall thickness
local STORY = 12

local C = {
	walls = {
		Color3.fromRGB(216, 186, 142),
		Color3.fromRGB(226, 204, 166),
		Color3.fromRGB(204, 168, 122),
		Color3.fromRGB(232, 216, 186),
		Color3.fromRGB(210, 176, 140),
	},
	trim = Color3.fromRGB(236, 222, 194),
	plinth = Color3.fromRGB(168, 134, 96),
	stone = Color3.fromRGB(196, 164, 120),
	stoneDark = Color3.fromRGB(170, 140, 100),
	sand = Color3.fromRGB(222, 196, 150),
	paving = Color3.fromRGB(218, 190, 146),
	canalFloor = Color3.fromRGB(190, 162, 120),
	wood = Color3.fromRGB(112, 78, 48),
	woodDark = Color3.fromRGB(78, 52, 30),
	floorTile = Color3.fromRGB(190, 150, 110),
}

local M = Enum.Material

---------------------------------------------------------------- primitives
local folder -- where new parts go

local function part(size, cf, mat, color, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Material = mat
	p.Color = color
	if props then
		for k, v in props do
			p[k] = v
		end
	end
	p.Parent = folder
	return p
end

-- Axis-aligned box from two corners.
local function box(x0, y0, z0, x1, y1, z1, mat, color, props)
	local sx, sy, sz = math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0)
	if sx < 0.02 or sy < 0.02 or sz < 0.02 then
		return nil
	end
	return part(Vector3.new(sx, sy, sz), CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), mat, color, props)
end

local DECOR = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = true }

-- Which kit meshes block players and bullets. Everything else is decoration.
local SOLID = {
	Crate = true, Barrel = true, Pot = true, Cart = true, Boat = true, Dome = true,
	["Well.Ring"] = true, ["Palm.Trunk"] = true,
}

local KIT = nil

-- Colour and material for each kit mesh (the GLB import comes in plain grey).
local LOOK = {
	["ArchDoor.Trim"] = { C.trim, M.Limestone }, ["ArchWindow.Trim"] = { C.trim, M.Limestone },
	["ArchWindow.Sill"] = { C.trim, M.Limestone }, ["Lattice.Wood"] = { C.woodDark, M.Wood },
	["Dome.Shell"] = { C.trim, M.Plaster }, ["Dome.Drum"] = { C.walls[4], M.Plaster },
	["Dome.Finial"] = { Color3.fromRGB(214, 172, 70), M.Metal },
	["Crate.Box"] = { Color3.fromRGB(160, 116, 70), M.WoodPlanks }, ["Crate.Frame"] = { Color3.fromRGB(104, 72, 42), M.Wood },
	["Barrel.Body"] = { Color3.fromRGB(122, 82, 48), M.WoodPlanks }, ["Barrel.Bands"] = { Color3.fromRGB(60, 58, 56), M.Metal },
	["Pot.Body"] = { Color3.fromRGB(178, 104, 62), M.Plaster },
	["Palm.Trunk"] = { Color3.fromRGB(116, 88, 60), M.Wood }, ["Palm.Fronds"] = { Color3.fromRGB(86, 116, 48), M.Grass },
	["Awning.StripeA"] = { Color3.fromRGB(150, 40, 34), M.Fabric }, ["Awning.StripeB"] = { Color3.fromRGB(228, 214, 184), M.Fabric },
	["Awning.Poles"] = { C.woodDark, M.Wood },
	["Tent.Canvas"] = { Color3.fromRGB(204, 184, 146), M.Fabric }, ["Tent.Poles"] = { C.woodDark, M.Wood },
	["Tent.Rug"] = { Color3.fromRGB(128, 44, 40), M.Fabric },
	["Cart.Bed"] = { Color3.fromRGB(140, 100, 62), M.WoodPlanks }, ["Cart.Wheels"] = { C.woodDark, M.Wood },
	["Boat.Hull"] = { Color3.fromRGB(120, 92, 62), M.WoodPlanks }, ["Boat.Thwarts"] = { C.woodDark, M.Wood },
	["Well.Ring"] = { C.trim, M.Limestone }, ["Well.Frame"] = { C.woodDark, M.Wood },
	["Well.Bucket"] = { Color3.fromRGB(70, 68, 64), M.Metal },
}

-- Places kit piece `name` with its origin at cf. scale is a number or Vector3.
-- recolor maps a sub-mesh name to { color, material }.
local function kit(name, cf, scale, recolor)
	local src = KIT and KIT:FindFirstChild(name)
	if not src then
		return false
	end
	local s = typeof(scale) == "Vector3" and scale or Vector3.one * (scale or 1)
	for _, mp in src:GetChildren() do
		if mp:IsA("MeshPart") then
			local c = mp:Clone()
			local off = mp:GetAttribute("Offset")
			c.Size = mp.Size * s
			c.CFrame = cf * CFrame.new(off.Position * s) * off.Rotation
			local solid = SOLID[name] or SOLID[name .. "." .. mp.Name]
			c.CanCollide = solid or false
			c.CanQuery = solid or false
			c.CanTouch = false
			local look = LOOK[name .. "." .. mp.Name]
			if look then
				c.Color = look[1]
				c.Material = look[2]
			end
			local rc = recolor and recolor[mp.Name]
			if rc then
				c.Color = rc[1]
				if rc[2] then
					c.Material = rc[2]
				end
			end
			c.Parent = folder
		end
	end
	return true
end

-- Rectangle subtraction: splits rect minus holes into a few axis-aligned rects.
local function subtract(r, holes)
	local xs, zs = { r[1], r[3] }, { r[2], r[4] }
	for _, h in holes do
		if h[1] > r[1] and h[1] < r[3] then table.insert(xs, h[1]) end
		if h[3] > r[1] and h[3] < r[3] then table.insert(xs, h[3]) end
		if h[2] > r[2] and h[2] < r[4] then table.insert(zs, h[2]) end
		if h[4] > r[2] and h[4] < r[4] then table.insert(zs, h[4]) end
	end
	table.sort(xs)
	table.sort(zs)
	local out = {}
	for j = 1, #zs - 1 do
		local runStart = nil
		for i = 1, #xs do
			local inside = true
			if i < #xs and xs[i + 1] - xs[i] > 1e-3 and zs[j + 1] - zs[j] > 1e-3 then
				local cx, cz = (xs[i] + xs[i + 1]) / 2, (zs[j] + zs[j + 1]) / 2
				inside = false
				for _, h in holes do
					if cx > h[1] and cx < h[3] and cz > h[2] and cz < h[4] then
						inside = true
						break
					end
				end
			end
			if not inside and not runStart then
				runStart = xs[i]
			elseif inside and runStart then
				table.insert(out, { runStart, zs[j], xs[i], zs[j + 1] })
				runStart = nil
			end
		end
	end
	return out
end

local function slab(rect, holes, yTop, thick, mat, color, props)
	for _, r in subtract(rect, holes or {}) do
		box(r[1], yTop - thick, r[2], r[3], yTop, r[4], mat, color, props)
	end
end

---------------------------------------------------------------- features
local features

local FEATURE = {
	breakable = { kind = "Breakable", w = 14, top = 9 },
	heavy = { kind = "Heavy", w = 14, top = 10 },
	broken = { kind = "Broken", w = 16, top = 8 },
}

local function feature(kind, x, z, y, yaw)
	table.insert(features, { kind = kind, x = x, z = z, y = y, yaw = yaw or 0 })
end

---------------------------------------------------------------- walls
-- A straight, axis-aligned wall. Along X when az == bz, along Z when ax == bx.
-- openings: { off = centre along the wall from a, w, sill, top, kind } (sill/top relative to y0).
-- opts: color, mat, thick, outward (+1/-1 side that gets vigas), cornice, plinth, beams (list of v).
local function wall(ax, az, bx, bz, y0, h, openings, opts)
	opts = opts or {}
	local t = opts.thick or T
	local color = opts.color or C.walls[1]
	local mat = opts.mat or M.Plaster
	local alongX = math.abs(az - bz) < 1e-3
	local a = alongX and math.min(ax, bx) or math.min(az, bz)
	local L = alongX and math.abs(bx - ax) or math.abs(bz - az)
	local fixed = alongX and az or ax
	local flipped = (alongX and bx < ax) or (not alongX and bz < az)

	local function world(u0, u1, v0, v1, tt, off)
		off = off or 0
		if alongX then
			return box(a + u0, y0 + v0, fixed - tt / 2 + off, a + u1, y0 + v1, fixed + tt / 2 + off, mat, color)
		end
		return box(fixed - tt / 2 + off, y0 + v0, a + u0, fixed + tt / 2 + off, y0 + v1, a + u1, mat, color)
	end
	local function band(u0, u1, v0, v1, tt, bmat, bcolor)
		local p = world(u0, u1, v0, v1, tt)
		if p then
			p.Material = bmat
			p.Color = bcolor
		end
	end
	local function kitAt(name, u, v, scale, recolor)
		local cf
		if alongX then
			cf = CFrame.new(a + u, y0 + v, fixed)
		else
			cf = CFrame.new(fixed, y0 + v, a + u) * CFrame.Angles(0, math.pi / 2, 0)
		end
		return kit(name, cf, scale, recolor)
	end

	local ops = {}
	for _, o in openings or {} do
		local off = flipped and (L - o.off) or o.off
		table.insert(ops, { u0 = off - o.w / 2, u1 = off + o.w / 2, sill = o.sill or 0, top = math.min(o.top or 9, h), o = o })
	end
	table.sort(ops, function(p, q)
		return p.u0 < q.u0
	end)

	-- Split the wall into vertical strips at every opening edge; each strip is solid except where
	-- openings cover it (openings may share a strip at different heights, e.g. a door under a window).
	local cuts = { 0, L }
	for _, op in ops do
		table.insert(cuts, math.clamp(op.u0, 0, L))
		table.insert(cuts, math.clamp(op.u1, 0, L))
	end
	table.sort(cuts)
	local pieces = {}
	for i = 1, #cuts - 1 do
		local u0, u1 = cuts[i], cuts[i + 1]
		if u1 - u0 > 1e-3 then
			local mid = (u0 + u1) / 2
			local holes = {}
			for _, op in ops do
				if mid > op.u0 and mid < op.u1 then
					table.insert(holes, { op.sill, op.top })
				end
			end
			table.sort(holes, function(p, q)
				return p[1] < q[1]
			end)
			local v = 0
			for _, hv in holes do
				if hv[1] > v then
					table.insert(pieces, { u0, u1, v, hv[1] })
				end
				v = math.max(v, hv[2])
			end
			if v < h then
				table.insert(pieces, { u0, u1, v, h })
			end
		end
	end
	-- Merge neighbouring strips with the same vertical span into one part.
	local merged = {}
	for _, pc in pieces do
		local found = false
		for _, m in merged do
			if math.abs(m[2] - pc[1]) < 1e-3 and m[3] == pc[3] and m[4] == pc[4] then
				m[2] = pc[2]
				found = true
				break
			end
		end
		if not found then
			table.insert(merged, table.clone(pc))
		end
	end
	pieces = merged

	-- Trim bands (plinth, cornice, string course) run unbroken along every stretch of wall that is
	-- solid at their height, as one part per stretch. Where a stretch ends at an opening the band
	-- stops 0.02 short of the jamb, so the band's end never shares a plane with the jamb face.
	-- Walls along Z get their bands a hair taller than walls along X, so bands crossing at a
	-- corner never share a plane either. Both rules avoid z-fighting.
	local e = alongX and 0 or 0.04
	for _, pc in pieces do
		world(pc[1], pc[2], pc[3], pc[4], t)
	end
	-- At the wall's own ends a band runs past the end: walls along X wrap the house corner,
	-- walls along Z poke a hair into the wall they meet (or past a free end).
	local function runBand(v0, v1, depth, bmat, bcolor, ext)
		local spans = {}
		for _, pc in pieces do
			if pc[3] <= v0 + 1e-3 and pc[4] >= v1 - 1e-3 then
				table.insert(spans, { pc[1], pc[2] })
			end
		end
		table.sort(spans, function(p, q)
			return p[1] < q[1]
		end)
		local merged = {}
		for _, sp in spans do
			local last = merged[#merged]
			if last and sp[1] <= last[2] + 1e-3 then
				last[2] = math.max(last[2], sp[2])
			else
				table.insert(merged, { sp[1], sp[2] })
			end
		end
		for _, sp in merged do
			local u0 = sp[1] < 1e-3 and -ext or sp[1] + 0.02
			local u1 = sp[2] > L - 1e-3 and L + ext or sp[2] - 0.02
			band(u0, u1, v0, v1, depth, bmat, bcolor)
		end
	end
	local endExt = alongX and 0.2 or 0.02
	if opts.plinth ~= false then
		runBand(0, 1.1 + e, t + 0.3 + e, M.Sandstone, C.plinth, endExt)
	end
	if opts.cornice ~= false then
		runBand(h - 0.5 - e, h + 0.15 + e, t + 0.5 + e, M.Limestone, C.trim, alongX and 0.3 or 0.05)
	end
	for _, v in opts.bands or {} do
		runBand(v - 0.2 - e, v + 0.2 + e, t + 0.3 + e, M.Limestone, C.trim, endExt)
	end

	-- Opening dressing: pointed arches over doors and windows, voxel walls in feature holes.
	for _, op in ops do
		local o, w = op.o, op.u1 - op.u0
		local mid = (op.u0 + op.u1) / 2
		local recolor = { Infill = { color, mat } }
		if o.kind == "door" or o.kind == "arch" then
			if op.top < h then
				kitAt("ArchDoor", mid, op.sill, Vector3.new(w / 6, (op.top - op.sill) / 9, t / 1.5), recolor)
			end
		elseif o.kind == "window" then
			kitAt("ArchWindow", mid, op.sill + 0.03, Vector3.new(w / 4, (op.top - op.sill) / 4, t / 1.5), recolor)
		elseif FEATURE[o.kind] then
			local x, z
			if alongX then
				x, z = a + mid, fixed
			else
				x, z = fixed, a + mid
			end
			feature(FEATURE[o.kind].kind, x, z, y0 + op.sill, alongX and 0 or 90)
		end
	end

	-- Wooden beam ends (vigas) poking out under each roof line.
	if opts.outward and opts.beams then
		for _, v in opts.beams do
			local u = 2
			while u < L - 1.5 do
				local blocked = false
				for _, op in ops do
					if u > op.u0 - 0.8 and u < op.u1 + 0.8 and v > op.sill - 0.6 and v < op.top + 0.6 then
						blocked = true
						break
					end
				end
				if not blocked then
					local out = opts.outward * (t / 2 + 0.45)
					local cf
					if alongX then
						cf = CFrame.new(a + u, y0 + v, fixed + out) * CFrame.Angles(0, math.pi / 2, 0)
					else
						cf = CFrame.new(fixed + out, y0 + v, a + u)
					end
					part(Vector3.new(1.1, 0.5, 0.5), cf, M.Wood, C.woodDark, { Shape = Enum.PartType.Cylinder, CanCollide = false, CanQuery = false })
				end
				u += 3.2
			end
		end
	end
end

---------------------------------------------------------------- stairs and ramps
-- Unit vectors for a direction name.
local DIRS = {
	["+X"] = Vector3.new(1, 0, 0), ["-X"] = Vector3.new(-1, 0, 0),
	["+Z"] = Vector3.new(0, 0, 1), ["-Z"] = Vector3.new(0, 0, -1),
}

local function wedge(x, y, z, dir, run, rise, width, visible, mat, color)
	local f = DIRS[dir]
	local centre = Vector3.new(x, y + rise / 2, z) + f * run / 2
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.Size = Vector3.new(width, rise, run)
	-- A WedgePart is tallest at its back (+Z), so its back faces the way the ramp rises.
	w.CFrame = CFrame.lookAt(centre, centre - f)
	w.Material = mat or M.Sandstone
	w.Color = color or C.stone
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	if not visible then
		w.Transparency = 1
		w.CanQuery = false
	end
	w.Parent = folder
	return w
end

-- floorY (optional) fills the steps down to that height, for a flight that starts above the floor.
local function stairs(x, y, z, dir, run, rise, width, mat, color, floorY)
	wedge(x, y, z, dir, run, rise, width, false)
	local f = DIRS[dir]
	local n = math.max(2, math.floor(rise / 0.75 + 0.5))
	for i = 0, n - 1 do
		local u0, u1 = run * i / n, run * (i + 1) / n
		local top = rise * (i + 1) / n
		local base = floorY or y
		local h = y + top - base
		local c = Vector3.new(x, base + h / 2, z) + f * (u0 + u1) / 2
		local size = (f.X ~= 0) and Vector3.new(u1 - u0, h, width) or Vector3.new(width, h, u1 - u0)
		part(size, CFrame.new(c), mat or M.Sandstone, color or C.stone, { CanCollide = false })
	end
end

-- Two flights and a landing in an 8 x 13 footprint (the doc's STW module).
-- s = { x0, z0, x1, z1, dir = first flight's rising direction, side = "low"/"high" (which half
-- holds the first flight, across dir), y = bottom, rise = total }.
local function switchback(spec, color)
	-- Built 0.05 inside its footprint so no step face lines up with a wall or floor edge.
	local s = table.clone(spec)
	s.x0 += 0.05
	s.z0 += 0.05
	s.x1 -= 0.05
	s.z1 -= 0.05
	local rise = s.rise or STORY
	local f = DIRS[s.dir]
	local alongZ = f.Z ~= 0
	local len = alongZ and (s.z1 - s.z0) or (s.x1 - s.x0)
	local wid = alongZ and (s.x1 - s.x0) or (s.z1 - s.z0)
	local fw = (wid - 1) / 2 -- flight width
	local run = math.min(9.6, len - 3.4)
	local startF = (f.X + f.Z > 0) and (alongZ and s.z0 or s.x0) or (alongZ and s.z1 or s.x1)
	local lowS = alongZ and s.x0 or s.z0
	local highS = alongZ and s.x1 or s.z1
	local function at(fd, sd) -- world x, z from distance along f and across
		local along = startF + (f.X + f.Z) * fd
		local across
		if s.side == "low" then
			across = lowS + sd
		else
			across = highS - sd
		end
		if alongZ then
			return across, along
		end
		return along, across
	end
	local back = ({ ["+X"] = "-X", ["-X"] = "+X", ["+Z"] = "-Z", ["-Z"] = "+Z" })[s.dir]
	-- flight 1
	local x1, z1 = at(0, fw / 2)
	stairs(x1, s.y, z1, s.dir, run, rise / 2, fw, M.Sandstone, color)
	-- landing
	local lx0, lz0 = at(run, 0)
	local lx1, lz1 = at(len, wid)
	box(math.min(lx0, lx1), s.y, math.min(lz0, lz1), math.max(lx0, lx1), s.y + rise / 2, math.max(lz0, lz1), M.Sandstone, color or C.stone)
	-- flight 2 comes back the other way
	local x2, z2 = at(run, wid - fw / 2)
	stairs(x2, s.y + rise / 2, z2, back, run, rise / 2, fw, M.Sandstone, color, s.y)
	-- the wall between the flights
	local dx0, dz0 = at(0, fw)
	local dx1, dz1 = at(run, fw + 1)
	box(math.min(dx0, dx1), s.y, math.min(dz0, dz1), math.max(dx0, dx1), s.y + rise * 0.5 + 1, math.max(dz0, dz1), M.Plaster, C.walls[2])
	return { spec.x0, spec.z0, spec.x1, spec.z1 }, function(yTop)
		-- rails around the stair hole at the floor above, leaving flight 2's top open
		local ax, az = at(0, 0)
		local bx, bz = at(0, fw + 0.5)
		box(math.min(ax, bx) - 0.15, yTop, math.min(az, bz) - 0.15, math.max(ax, bx) + 0.15, yTop + 2.9, math.max(az, bz) + 0.15, M.Wood, C.woodDark, nil)
		local cx, cz = at(len, 0)
		local ex, ez = at(len, wid)
		box(math.min(cx, ex) - 0.15, yTop, math.min(cz, ez) - 0.15, math.max(cx, ex) + 0.15, yTop + 2.9, math.max(cz, ez) + 0.15, M.Wood, C.woodDark, nil)
		local gx, gz = at(0, 0)
		local hx, hz = at(len, 0)
		box(math.min(gx, hx) - 0.15, yTop, math.min(gz, hz) - 0.15, math.max(gx, hx) + 0.15, yTop + 2.9, math.max(gz, hz) + 0.15, M.Wood, C.woodDark, nil)
		local ix, iz = at(0, wid)
		local jx, jz = at(len, wid)
		box(math.min(ix, jx) - 0.15, yTop, math.min(iz, jz) - 0.15, math.max(ix, jx) + 0.15, yTop + 2.9, math.max(iz, jz) + 0.15, M.Wood, C.woodDark, nil)
	end
end

---------------------------------------------------------------- houses
-- h = { x0, z0, x1, z1, y = 0, floors = 1, roof = "terrace" | "flat", color, openings = {
--   { side = "N"|"S"|"W"|"E", off, w, kind, level = 0 } }, stairs = { switchback specs },
--   parapet = height, noFloor = true }
-- Openings are measured from the west end (N/S sides) or north end (W/E sides) of the footprint.
local function house(h)
	local y = h.y or 0
	local floors = h.floors or 1
	local parapet = h.parapet or (h.roof == "terrace" and 3 or 2)
	local STORY = h.story or STORY
	local H = floors * STORY + parapet + (h.baseExtra or 0)
	local y0 = y - (h.baseExtra or 0)
	local color = h.color or C.walls[1]
	local sideOps = { N = {}, S = {}, W = {}, E = {} }
	for _, o in h.openings or {} do
		local lvl = (o.level or 0) + (h.baseExtra or 0)
		local sill, top
		if o.kind == "window" then
			sill, top = lvl + 3, lvl + 7
		elseif FEATURE[o.kind] then
			sill, top = lvl, lvl + FEATURE[o.kind].top
		elseif o.kind == "gap" then
			sill, top = lvl, H
		else
			sill, top = lvl, lvl + (o.top or 9)
		end
		local w = FEATURE[o.kind] and FEATURE[o.kind].w or o.w
		local off = o.off
		if o.side == "W" or o.side == "E" then
			off -= T -- side walls start inside the N and S walls
		end
		table.insert(sideOps[o.side], { off = off, w = w, sill = sill, top = top, kind = o.kind, lattice = o.lattice })
	end
	local beams = {}
	for k = 1, h.noBeams and 0 or floors do
		table.insert(beams, (h.baseExtra or 0) + k * STORY - 1.4)
	end
	local base = { color = color, beams = beams, bands = floors > 1 and { (h.baseExtra or 0) + STORY } or nil }
	local function o(t, extra)
		local r = table.clone(base)
		for k, v in extra do
			r[k] = v
		end
		return r
	end
	wall(h.x0, h.z0 + T / 2, h.x1, h.z0 + T / 2, y0, H, sideOps.N, o(base, { outward = -1 }))
	wall(h.x0, h.z1 - T / 2, h.x1, h.z1 - T / 2, y0, H, sideOps.S, o(base, { outward = 1 }))
	wall(h.x0 + T / 2, h.z0 + T, h.x0 + T / 2, h.z1 - T, y0, H, sideOps.W, o(base, { outward = -1 }))
	wall(h.x1 - T / 2, h.z0 + T, h.x1 - T / 2, h.z1 - T, y0, H, sideOps.E, o(base, { outward = 1 }))

	local inner = { h.x0 + T, h.z0 + T, h.x1 - T, h.z1 - T }
	-- A warm hanging lamp on each floor so the rooms aren't black inside.
	if not h.noLamp then
		for k = 0, floors - 1 do
			local lamp = part(Vector3.new(0.8, 1, 0.8), CFrame.new((h.x0 + h.x1) / 2 + 2.5, y + k * STORY + STORY - 2.6, (h.z0 + h.z1) / 2 + 2.5),
				M.Neon, Color3.fromRGB(255, 196, 120), DECOR)
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 190, 120)
			light.Brightness = 1.2
			light.Range = 18
			light.Shadows = false
			light.Parent = lamp
			box(lamp.Position.X - 0.05, lamp.Position.Y + 0.5, lamp.Position.Z - 0.05, lamp.Position.X + 0.05, y + k * STORY + STORY - 1, lamp.Position.Z + 0.05, M.Metal, C.woodDark, DECOR)
		end
	end
	if not h.noFloor then
		box(inner[1], y, inner[2], inner[3], y + 0.12, inner[4], M.Slate, C.floorTile, { CanCollide = true })
	end
	-- Floors above, with holes for the stairs that arrive there.
	local railFns = {}
	local holesAt = {}
	for _, st in h.stairs or {} do
		local hole, rails = switchback(st, h.stairColor)
		local top = st.y + (st.rise or STORY)
		holesAt[top] = holesAt[top] or {}
		table.insert(holesAt[top], hole)
		table.insert(railFns, { top, rails })
	end
	for _, extra in h.holes or {} do
		holesAt[extra[5]] = holesAt[extra[5]] or {}
		table.insert(holesAt[extra[5]], extra)
	end
	for k = 1, floors do
		local top = y + k * STORY
		local isRoof = k == floors
		slab(inner, holesAt[top], top, 1, isRoof and M.Sandstone or M.WoodPlanks, isRoof and C.stone or C.wood)
		if not isRoof then
			-- ceiling skin under the wooden floor
			slab(inner, holesAt[top], top - 1, 0.2, M.Plaster, color)
		end
	end
	for _, rf in railFns do
		if not h.noRails then
			rf[2](rf[1])
		end
	end
end

---------------------------------------------------------------- mirroring
local function mx(x)
	return -x
end

local function mirrorHouse(h)
	local m = table.clone(h)
	m.x0, m.x1 = mx(h.x1), mx(h.x0)
	local width = h.x1 - h.x0
	m.openings = {}
	for _, o in h.openings or {} do
		local c = table.clone(o)
		if o.side == "W" then
			c.side = "E"
		elseif o.side == "E" then
			c.side = "W"
		else
			c.off = width - o.off
		end
		table.insert(m.openings, c)
	end
	m.stairs = {}
	for _, s in h.stairs or {} do
		local c = table.clone(s)
		c.x0, c.x1 = mx(s.x1), mx(s.x0)
		if s.dir == "+X" then
			c.dir = "-X"
		elseif s.dir == "-X" then
			c.dir = "+X"
		else
			c.side = s.side == "low" and "high" or "low"
		end
		table.insert(m.stairs, c)
	end
	if h.holes then
		m.holes = {}
		for _, r in h.holes do
			table.insert(m.holes, { mx(r[3]), r[2], mx(r[1]), r[4], r[5] })
		end
	end
	if h.color2 then
		m.color = h.color2
	end
	return m
end

local function both(fn, spec, mirror)
	fn(spec)
	fn(mirror(spec))
end

---------------------------------------------------------------- the map
local function door(side, off, level, w)
	return { side = side, off = off, w = w or 6, kind = "door", level = level or 0 }
end
local function win(side, off, level, lattice)
	return { side = side, off = off, w = 4, kind = "window", level = level or 0, lattice = lattice }
end
local function feat(side, off, kind, level)
	return { side = side, off = off, kind = kind, level = level or 0 }
end
local function gap(side, off, w, level)
	return { side = side, off = off, w = w, kind = "gap", level = level or STORY }
end

-- West half houses (east = mirrored). Stairs: footprint, first-flight direction and side.
local HOUSES = {
	-- North row
	N1 = { x0 = -96, z0 = -86, x1 = -78, z1 = -62, roof = "terrace", color = C.walls[1], color2 = C.walls[4],
		openings = { door("S", 9), win("S", 15, 0, true), door("E", 14), gap("E", 18, 5) },
		stairs = { { x0 = -94, z0 = -80, x1 = -86, z1 = -67, dir = "-Z", side = "low", y = 0 } } },
	N2 = { x0 = -70, z0 = -86, x1 = -50, z1 = -62, floors = 2, roof = "flat", color = C.walls[3], color2 = C.walls[5],
		openings = { feat("S", 10, "breakable"), door("W", 8), door("E", 8), door("W", 18, STORY), door("E", 18, STORY),
			win("S", 4, STORY, true), win("S", 16, STORY) },
		stairs = { { x0 = -64.5, z0 = -84.5, x1 = -56.5, z1 = -71.5, dir = "-Z", side = "low", y = 0 } } },
	N3 = { x0 = -42, z0 = -86, x1 = -24, z1 = -62, roof = "terrace", color = C.walls[2], color2 = C.walls[1],
		openings = { feat("S", 9, "broken"), door("W", 14), door("E", 14), gap("W", 18, 5), gap("E", 18, 5) },
		stairs = { { x0 = -40.5, z0 = -84.5, x1 = -32.5, z1 = -71.5, dir = "-Z", side = "low", y = 0 } } },
	-- Connector houses between the lanes
	C1 = { x0 = -96, z0 = -46, x1 = -76, z1 = -16, roof = "flat", color = C.walls[5], color2 = C.walls[2],
		openings = { door("N", 10), feat("S", 10, "broken"), door("E", 15), win("W", 8), win("N", 16, 0, true) } },
	C2 = { x0 = -56, z0 = -46, x1 = -34, z1 = -16, roof = "terrace", color = C.walls[4], color2 = C.walls[3],
		openings = { door("N", 9), door("W", 15), door("S", 11), gap("E", 13, 13), win("N", 5) },
		stairs = { { x0 = -44, z0 = -44.5, x1 = -36, z1 = -31.5, dir = "-Z", side = "low", y = 0 } } },
	T = { x0 = -70, z0 = -10, x1 = -56, z1 = 10, roof = "terrace", color = C.walls[2], color2 = C.walls[5],
		openings = { feat("W", 10, "broken"), door("E", 4.5) },
		stairs = { { x0 = -68.5, z0 = -6.5, x1 = -60.5, z1 = 6.5, dir = "-Z", side = "high", y = 0 } } },
	C3 = { x0 = -96, z0 = 16, x1 = -76, z1 = 40, roof = "flat", color = C.walls[3], color2 = C.walls[1],
		openings = { feat("N", 10, "breakable"), door("E", 6), door("S", 10), win("W", 12, 0, true) } },
	C4 = { x0 = -56, z0 = 16, x1 = -34, z1 = 40, roof = "terrace", color = C.walls[1], color2 = C.walls[4],
		openings = { door("N", 11), door("W", 12), door("S", 3), gap("E", 17, 13), win("W", 20) },
		stairs = { { x0 = -44, z0 = 24, x1 = -36, z1 = 37, dir = "+Z", side = "low", y = 0 } } },
	-- South lane
	S1 = { x0 = -90, z0 = 52, x1 = -66, z1 = 66, roof = "terrace", color = C.walls[4], color2 = C.walls[2],
		openings = { door("N", 12), door("E", 7), door("S", 18), win("N", 4) },
		stairs = { { x0 = -88.5, z0 = 56.5, x1 = -75.5, z1 = 64.5, dir = "-X", side = "low", y = 0 } } },
	BH = { x0 = -50, z0 = 40, x1 = -34, z1 = 54, roof = "flat", color = C.walls[5], color2 = C.walls[3],
		baseExtra = 9, noFloor = true,
		openings = { door("W", 4), door("E", 4), { side = "S", off = 13, w = 6, kind = "door", level = -9 } } },
}

local SPAWN = { -- per-team spawn points (west; east is mirrored)
	{ -122, -11 }, { -122, 0 }, { -122, 11 }, { -113, -7 }, { -113, 7 }, { -110, 0 },
}

-- Canal and other cuts in the ground (west half; the centre canal spans both).
local CUTS_W = {
	{ -104, 66, -40, 78 }, -- CW: west canal
	{ -40, 54, -28, 78 }, -- CB: bend
	{ -118.4, 66, -104, 78 }, -- R1 ramp pit
	{ -50, 46, -34, 54 }, -- boat house cellar
}
local CUT_C = { -28, 54, 28, 66 } -- CC: centre canal, under the bridge

local function mirrorRect(r)
	return { -r[3], r[2], -r[1], r[4] }
end

local function buildGround()
	local holes = { CUT_C }
	for _, r in CUTS_W do
		table.insert(holes, r)
		table.insert(holes, mirrorRect(r))
	end
	-- Body of the ground: canal banks are its sides.
	-- (ground stops inside the perimeter wall so its edge never lines up with the wall's face)
	slab({ -129, -89, 129, 89 }, holes, -0.3, 10, M.Sandstone, C.stoneDark)
	-- Surface: packed sand, with paving in the souk, the bridge square and the streets.
	local paved = {
		{ -34, -26, 34, 26 }, -- souk plaza
		{ -28, 40, 28, 54 }, -- bridge square
		{ -128, -62, -14, -46 }, { 14, -62, 128, -46 }, -- north street
		{ -100, -16, -34, 16 }, { 34, -16, 100, 16 }, -- gate street
	}
	local surfHoles = table.clone(holes)
	for _, r in paved do
		table.insert(surfHoles, r)
	end
	slab({ -129, -89, 129, 89 }, surfHoles, 0, 0.3, M.Sand, C.sand)
	for _, r in paved do
		slab(r, holes, 0, 0.3, M.Cobblestone, C.paving)
	end
	-- Canal bed and a sand drift down the middle.
	slab({ -129, 40, 129, 89 }, {}, -9, 1, M.Sand, C.canalFloor)
	-- Ramps into the canal and the walkway.
	for s = -1, 1, 2 do
		wedge(s * 104, -9, 72, s < 0 and "-X" or "+X", 14.4, 9, 12, true, M.Sandstone, C.stone)
		wedge(s * 81.6, -9, 68, s < 0 and "-X" or "+X", 14.4, 9, 4, true, M.Sandstone, C.stone)
	end
end

-- Perimeter, spawn courtyards and freestanding walls.
local function buildWalls()
	local sand = { mat = M.Sandstone, color = C.stone, thick = 4, plinth = false }
	wall(-132, -88, 132, -88, -0.3, 16.3, {}, sand)
	wall(-132, 88, 132, 88, -0.3, 16.3, {}, sand)
	wall(-130, -86, -130, 86, -0.3, 16.3, {}, sand)
	wall(130, -86, 130, 86, -0.3, 16.3, {}, sand)
	for s = -1, 1, 2 do
		local yard = { mat = M.Sandstone, color = C.stone, thick = 2 }
		-- Caravan courtyard, 14 tall, with gates N, E (toward the village) and S.
		wall(s * 128, -24, s * 100, -24, 0, 14, { { off = 14, w = 8, sill = 0, top = 10, kind = "arch" } }, yard)
		wall(s * 128, 24, s * 100, 24, 0, 14, { { off = 14, w = 8, sill = 0, top = 10, kind = "arch" } }, yard)
		wall(s * 100, -23, s * 100, 23, 0, 14, { { off = 23, w = 8, sill = 0, top = 10, kind = "arch" } }, yard)
		-- Baffle that hides the spawn from the gate street
		wall(s * 104, -5, s * 104, 5, 0, 9, {}, { mat = M.Sandstone, color = C.stoneDark, thick = 1.5 })
		-- Souk wall with two gates and a breakable panel in the middle
		wall(s * 34, -16, s * 34, 16, 0, 9, {
			{ off = 3, w = 6, sill = 0, top = 9, kind = "door" },
			{ off = 16, w = 14, sill = 0, top = 9, kind = "breakable" },
			{ off = 29, w = 6, sill = 0, top = 9, kind = "door" },
		}, { mat = M.Sandstone, color = C.stone, cornice = true })
		-- Walkway along the south wall (top y 6) with its parapet over the canal
		box(s * 100, -0.3, 78, s * 44, 6, 86, M.Sandstone, C.stone)
		wall(s * 100, 78.4, s * 44, 78.4, 6, 3, {}, { mat = M.Sandstone, color = C.trim, thick = 0.8, plinth = false })
		stairs(s * 109.6, 0, 82, s < 0 and "+X" or "-X", 9.6, 6, 8)
		stairs(s * 34.4, 0, 82, s < 0 and "-X" or "+X", 9.6, 6, 8)
		-- Low curbs along the canal edges
		for _, r in { { -104, 66, -40, 66 }, { -34, 54, -28, 54 } } do
			local x0, x1 = s * r[1], s * r[3]
			box(math.min(x0, x1), 0, r[2] - 0.6, math.max(x0, x1), 0.8, r[2] + 0.2, M.Sandstone, C.trim)
		end
		-- External stair up the south arcade's back wall to its roof
		stairs(s * 26, 0, 42, s < 0 and "+X" or "-X", 19.2, 12, 4)
		-- Plank bridges between the north-row roofs (y 12)
		for _, p in { { -78, -70 }, { -50, -42 }, { -24, -14 } } do
			local x0, x1 = s * p[1], s * p[2]
			box(math.min(x0, x1) - 0.5, 11.05, -70, math.max(x0, x1) + 0.5, 12.05, -66, M.WoodPlanks, C.wood)
			for _, z in { -70.1, -65.9 } do
				box(math.min(x0, x1), 10.3, z - 0.25, math.max(x0, x1), 11, z + 0.25, M.Wood, C.woodDark)
			end
		end
		-- Boat house: deck at ground, steps down to the cellar, cellar floor
		stairs(s * 36, -9, 48, s < 0 and "-X" or "+X", 12.5, 9, 4, M.Sandstone, C.stone, -9)
		box(math.min(s * 46, s * 35), 0, 45.8, math.max(s * 46, s * 35), 3, 46.2, M.Wood, C.woodDark)
	end
end

-- Dome Hall, arcades, souk stalls, bridge and shrine on x = 0.
local function buildCentre()
	-- Dome Hall: two floors, roof terrace at 24, stair core in the middle.
	house({
		x0 = -14, z0 = -86, x1 = 14, z1 = -40, floors = 2, roof = "terrace", parapet = 3.5, color = C.walls[4],
		openings = {
			door("W", 28), door("E", 28), door("W", 18, STORY), door("E", 18, STORY),
			feat("W", 36, "breakable", STORY), feat("E", 36, "breakable", STORY),
			door("S", 6), door("S", 22), door("S", 6, STORY), door("S", 22, STORY),
			win("N", 6, STORY, true), win("N", 22, STORY, true),
		},
		holes = { { -5, -82, 5, -52, STORY }, { -3.5, -66, 3.5, -56, 2 * STORY } },
		noRails = true,
	})
	-- Stair core: up 0 -> 12 on the west side going north, 12 -> 24 on the east side coming back.
	local core = { mat = M.Plaster, color = C.walls[2], cornice = false }
	wall(-5, -81.25, 5, -81.25, 0, 23, {}, core)
	wall(-5, -52.75, 5, -52.75, 0, 23, { { off = 5, w = 6, sill = 0, top = 9, kind = "door" } }, core)
	wall(-4.25, -80.5, -4.25, -53.5, 0, 23, { { off = 2.5, w = 4.5, sill = 12, top = 21, kind = "door" } }, core)
	wall(4.25, -80.5, 4.25, -53.5, 0, 23, { { off = 2.5, w = 4.5, sill = 12, top = 21, kind = "door" } }, core)
	stairs(-2, 0, -56, "-Z", 19.2, 12, 3, M.Sandstone, C.stone)
	box(-3.5, 11, -80.5, 3.5, 12, -75.2, M.Sandstone, C.stone) -- landing at 12
	stairs(2, 12, -75.2, "+Z", 19.2, 12, 3, M.Sandstone, C.stone, 0)
	box(-0.5, 0, -75.1, 0.5, 14, -56.1, M.Plaster, C.walls[2]) -- spine wall between the flights
	-- hatch rails on the roof
	box(-3.5, 24, -66.2, 3.5, 27, -65.9, M.Wood, C.woodDark)
	box(-3.6, 24, -66, -3.3, 27, -56, M.Wood, C.woodDark)
	box(-0.15, 24, -66, 0.15, 27, -56, M.Wood, C.woodDark)
	box(-3.5, 24, -56.2, 0, 27, -55.9, M.Wood, C.woodDark)
	-- the dome over the north half, its drum and finial
	if not kit("Dome", CFrame.new(0, 24, -76), 1, { Shell = { C.trim, M.Plaster }, Drum = { C.walls[4], M.Plaster } }) then
		local d = part(Vector3.new(18, 18, 18), CFrame.new(0, 24, -76), M.Plaster, C.trim, { Shape = Enum.PartType.Ball })
		d.Size = Vector3.new(18, 18, 18)
	end
	-- pillars in the ground-floor hall
	for _, p in { { -9, -78 }, { 9, -78 }, { -9, -48 }, { 9, -48 } } do
		part(Vector3.new(12, 1.8, 1.8), CFrame.new(p[1], 6, p[2]) * CFrame.Angles(0, 0, math.pi / 2), M.Limestone, C.trim, { Shape = Enum.PartType.Cylinder })
	end

	-- Arcades north and south of the souk (roofs at 12 join the connector houses' roofs).
	local arcadeN = {}
	for _, x in { -25, -10, 10, 25 } do
		table.insert(arcadeN, door("S", x + 34))
	end
	for _, x in { -28, -8, 8, 28 } do
		table.insert(arcadeN, door("N", x + 34))
	end
	table.insert(arcadeN, door("N", 26, STORY))
	table.insert(arcadeN, door("N", 42, STORY))
	table.insert(arcadeN, gap("W", 7, 11))
	table.insert(arcadeN, gap("E", 7, 11))
	house({ x0 = -34, z0 = -40, x1 = 34, z1 = -26, roof = "terrace", color = C.walls[1], openings = arcadeN })
	local arcadeS = {}
	for _, x in { -25, -10, 10, 25 } do
		table.insert(arcadeS, door("N", x + 34))
	end
	table.insert(arcadeS, door("S", 34))
	table.insert(arcadeS, gap("S", 27, 4))
	table.insert(arcadeS, gap("S", 41, 4))
	table.insert(arcadeS, gap("W", 7, 11))
	table.insert(arcadeS, gap("E", 7, 11))
	house({ x0 = -34, z0 = 26, x1 = 34, z1 = 40, roof = "terrace", color = C.walls[3], openings = arcadeS })

	-- Souk: the well and two closed stalls with counters facing it.
	if not kit("Well", CFrame.new(0, 0, 0)) then
		part(Vector3.new(3.4, 10, 10), CFrame.new(0, 1.7, 0) * CFrame.Angles(0, 0, math.pi / 2), M.Limestone, C.trim, { Shape = Enum.PartType.Cylinder })
	end
	for s = -1, 1, 2 do
		local z0, z1 = s < 0 and -18 or 8, s < 0 and -8 or 18
		local counterSide = s < 0 and "S" or "N"
		house({ x0 = -4, z0 = z0, x1 = 4, z1 = z1, roof = "flat", story = 7, parapet = 0.5, color = C.walls[2], noBeams = true,
			noLamp = true, openings = { { side = counterSide, off = 4, w = 4, kind = "door", level = 0, top = 6.5 } } })
		-- counter top
		local cz = s < 0 and -8.75 or 8.75
		box(-2, 0, cz - 0.75, 2, 3.4, cz + 0.75, M.Wood, C.wood)
		kit("Awning", CFrame.new(0, -2, cz) * CFrame.Angles(0, s < 0 and 0 or math.pi, 0), Vector3.new(1.1, 1, 0.7), {
			StripeA = { s < 0 and Color3.fromRGB(150, 40, 34) or Color3.fromRGB(36, 84, 140) },
		})
	end

	-- Bridge over the centre canal, with a pointed arch face on each side.
	box(-6, -2, 52, 6, 0, 68, M.Sandstone, C.stone)
	for _, x in { -5.6, 5.6 } do
		box(x - 0.4, 0, 52, x + 0.4, 3, 68, M.Sandstone, C.trim)
	end
	for _, x in { -6.4, 6.4 } do
		kit("ArchDoor", CFrame.new(x, -9, 60) * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(2, 0.95, 0.5), { Infill = { C.stone, M.Sandstone } })
	end
	-- Shrine in the south garden with a small dome.
	house({ x0 = -6, z0 = 74, x1 = 6, z1 = 84, roof = "flat", color = C.walls[4],
		openings = { door("W", 5, 0, 4), door("E", 5, 0, 4), door("N", 6) } })
	kit("Dome", CFrame.new(0, 14, 79), 0.5, { Shell = { Color3.fromRGB(70, 130, 150), M.Plaster }, Drum = { C.walls[4], M.Plaster } })
end

---------------------------------------------------------------- props
local function crateStack(x, z, y, n, yaw, seed)
	local rng = Random.new(seed or math.floor(x * 31 + z * 17))
	y = y or 0
	for i = 1, n do
		local layer = (i > 3) and 1 or 0
		local col = (i - 1) % 3
		local cf = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0)
			* CFrame.new((col - 1) * 4.6 + rng:NextNumber(-0.2, 0.2), layer * 4.02, layer == 1 and 0.4 or 0)
			* CFrame.Angles(0, math.rad(rng:NextNumber(-6, 6)), 0)
		if not kit("Crate", cf) then
			part(Vector3.new(4, 4, 4), cf * CFrame.new(0, 2, 0), M.WoodPlanks, C.wood)
		end
	end
end

local function barrels(x, z, y, n)
	for i = 1, n do
		local a = i * 2.4
		local r = i > 1 and 2.5 or 0
		local cf = CFrame.new(x + math.cos(a) * r, y or 0, z + math.sin(a) * r)
		if not kit("Barrel", cf) then
			part(Vector3.new(3, 2.2, 2.2), cf * CFrame.new(0, 1.5, 0) * CFrame.Angles(0, 0, math.pi / 2), M.Wood, C.wood, { Shape = Enum.PartType.Cylinder })
		end
	end
end

local function palm(x, z, y, yaw, planter)
	if planter then
		box(x - 2, y or 0, z - 2, x + 2, (y or 0) + 2, z + 2, M.Sandstone, C.trim)
	end
	kit("Palm", CFrame.new(x, (y or 0) + (planter and 2 or 0), z) * CFrame.Angles(0, math.rad(yaw or 0), 0), 1)
end

local function buildProps(s)
	local function X(x)
		return s * x
	end
	local yaw = s < 0 and 0 or 180
	-- Caravan camp in the spawn courtyard
	kit("Tent", CFrame.new(X(-121), 0, -18.5) * CFrame.Angles(0, math.rad(yaw + 90), 0), 0.8)
	kit("Tent", CFrame.new(X(-121), 0, 18.5) * CFrame.Angles(0, math.rad(yaw + 90), 0), 0.8)
	kit("Cart", CFrame.new(X(-106), 0, -18) * CFrame.Angles(0, math.rad(yaw + 30), 0))
	barrels(X(-126), 0, 0, 0)
	-- North yard
	palm(X(-112), -70, 0, 20)
	palm(X(-118), -56, 0, 140)
	palm(X(-106), -80, 0, 260)
	crateStack(X(-100), -83, 0, 4, 0)
	-- North street
	barrels(X(-80), -49, 0, 3)
	kit("Awning", CFrame.new(X(-60), -1.5, -62) * CFrame.Angles(0, math.rad(s < 0 and 180 or 0), 0), Vector3.new(1.3, 1, 1),
		{ StripeA = { Color3.fromRGB(46, 104, 92) } })
	kit("Pot", CFrame.new(X(-28), 0, -48))
	kit("Pot", CFrame.new(X(-26), 0, -47.5), 0.8)
	-- Rope Alley: crates and rugs on lines
	crateStack(X(-62), -24, 0, 2, 90)
	for _, z in { -36, -28 } do
		box(X(-75.5), 9, z - 0.05, X(-56.5), 9.1, z + 0.05, M.Fabric, C.woodDark, DECOR)
		box(X(-70), 4.6, z - 0.05, X(-64), 9, z + 0.05, M.Fabric, z == -36 and Color3.fromRGB(140, 40, 36) or Color3.fromRGB(44, 74, 120), DECOR)
	end
	-- Gate street
	kit("Cart", CFrame.new(X(-84), 0, -12) * CFrame.Angles(0, math.rad(yaw), 0))
	palm(X(-48), 12, 0, 70, true)
	crateStack(X(-90), 10, 0, 2, 0)
	-- Souk plaza
	palm(X(-24), -20, 0, 10, true)
	palm(X(-24), 20, 0, 200, true)
	crateStack(X(-28), -4, 0, 1, 15)
	barrels(X(-12), 21, 0, 2)
	kit("Pot", CFrame.new(X(-30), 0, 22))
	-- Bridge square
	barrels(X(-24), 48, 0, 3)
	kit("Boat", CFrame.new(X(-30), 0, 46) * CFrame.Angles(math.pi, 0, 0) * CFrame.new(0, -3.4, 0), 0.6)
	-- Canal floor: a wrecked felucca and crates
	kit("Boat", CFrame.new(X(-58), -9, 73) * CFrame.Angles(0, math.rad(s < 0 and 8 or 188), math.rad(10)))
	crateStack(X(-88), 75.6, -9, 1, 0)
	crateStack(X(-20), 62, -9, 1, 30)
	-- Shrine garden
	palm(X(-24), 84, 0, 300)
	palm(X(-10), 70, 0, 110)
	kit("Pot", CFrame.new(X(-17), 0, 68))
	-- Walkway pots
	for x = -96, -50, 12 do
		kit("Pot", CFrame.new(X(x), 6, 85), 0.8)
	end
end

-- Free-standing features (walls set in houses come from their openings).
local FREE = {
	{ "Heavy", -66, -46, 0, 0 }, -- H1 Rope Alley mouth
	{ "Heavy", -68, 40, 0, 0 }, -- H2 south alley mouth
	{ "Heavy", -22, 76, 0, 90 }, -- H3 shrine garden
	{ "Broken", -72, 72, -9, 90 }, -- K3 sluice across the canal
	{ "Low", -20, 0, 0, 90 }, -- L1 souk
	{ "Low", -40, -54, 0, 90 }, -- L2 north street
	{ "Low", -16, 60, -9, 90 }, -- L3 canal under the bridge
	{ "Low", -16, 48, 0, 0 }, -- L4 bridge square
	{ "Low", -14, 79, 0, 90 }, -- L5 shrine garden
	{ "Low", -114, -38, 0, 0 }, -- L6 outside the spawn's north gate
}

-- The city beyond the walls: tall blocks and dunes, seen from the roofs.
local function buildBackdrop()
	local rng = Random.new(7)
	local ring = {}
	for x = -230, 230, 22 do
		table.insert(ring, { x, -110 - rng:NextNumber(0, 30) })
		table.insert(ring, { x, 110 + rng:NextNumber(0, 30) })
	end
	for z = -100, 100, 22 do
		table.insert(ring, { -150 - rng:NextNumber(0, 30), z })
		table.insert(ring, { 150 + rng:NextNumber(0, 30), z })
	end
	for _, p in ring do
		local w, d, h = rng:NextNumber(14, 22), rng:NextNumber(14, 22), rng:NextNumber(18, 46)
		local color = C.walls[rng:NextInteger(1, #C.walls)]
		box(p[1] - w / 2, -1, p[2] - d / 2, p[1] + w / 2, h, p[2] + d / 2, M.Plaster, color, { CanQuery = false })
		box(p[1] - w / 2 - 0.3, h - 0.6, p[2] - d / 2 - 0.3, p[1] + w / 2 + 0.3, h + 0.08, p[2] + d / 2 + 0.3, M.Limestone, C.trim, { CanQuery = false })
		if rng:NextNumber() < 0.15 then
			kit("Dome", CFrame.new(p[1], h, p[2]), math.min(w, d) / 22, { Shell = { rng:NextNumber() < 0.5 and C.trim or Color3.fromRGB(70, 130, 150), M.Plaster } })
		end
	end
	slab({ -420, -420, 420, 420 }, { { -130, -90, 130, 90 } }, -0.31, 2, M.Sand, C.sand, { CanQuery = false })
	for i = 1, 26 do
		local a = i / 26 * math.pi * 2
		local r = rng:NextNumber(300, 380)
		local d = part(Vector3.new(rng:NextNumber(60, 120), rng:NextNumber(20, 45), rng:NextNumber(120, 220)),
			CFrame.new(math.cos(a) * r, -6, math.sin(a) * r) * CFrame.Angles(0, -a, 0), M.Sand, C.sand, { CanQuery = false, CanCollide = false, Shape = Enum.PartType.Ball })
		d.Size = Vector3.new(rng:NextNumber(60, 120), rng:NextNumber(20, 45), rng:NextNumber(120, 220))
	end
end

-- Builds the map. Returns the Geometry model and its features.
function DesertVillage.build()
	local root = ServerStorage:FindFirstChild("FPSMapKit")
	KIT = root and root:FindFirstChild("Desert")
	features = {}
	local geo = Instance.new("Model")
	geo.Name = "Geometry"
	local function section(name, fn)
		folder = Instance.new("Folder")
		folder.Name = name
		fn()
		folder.Parent = geo
		task.wait()
	end
	section("Ground", buildGround)
	section("Walls", buildWalls)
	section("Centre", buildCentre)
	section("Houses", function()
		for _, h in HOUSES do
			both(house, h, mirrorHouse)
		end
	end)
	section("Props", function()
		buildProps(-1)
		buildProps(1)
	end)
	section("Backdrop", buildBackdrop)
	for _, f in FREE do
		feature(f[1], f[2], f[3], f[4], f[5])
		feature(f[1], -f[2], f[3], f[4], f[5])
	end
	return geo, features
end

DesertVillage.Spawns = { West = SPAWN, East = {} }
for _, p in SPAWN do
	table.insert(DesertVillage.Spawns.East, { -p[1], p[2] })
end

return DesertVillage
