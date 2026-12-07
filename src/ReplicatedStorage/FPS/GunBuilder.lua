-- Builds a gun Model from the Blender-designed shapes in GunSpec, with its attachments.
-- Returns the model (PrimaryPart "Root", every part welded to it) and an info table.
-- Root-space attachments on Root: Aim (sight line), Muzzle, LeftHand, RightHand.
local GunSpec = require(script.Parent.GunSpec)
local WeaponData = require(script.Parent.WeaponData)

local GunBuilder = {}

local function v3(t)
	return Vector3.new(t[1], t[2], t[3])
end

local function colour(key)
	local c = GunSpec.colors[key]
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function hasTag(tags, tag)
	return table.find(tags, tag) ~= nil
end

-- Creates one part. mountCF places the spec's local position inside gun space.
local function makePart(spec, mountCF, model, root, sizeOverride, cfOverride)
	local name, shape, size, pos, rot, col, tags = spec[1], spec[2], spec[3], spec[4], spec[5], spec[6], spec[7]
	local cf = cfOverride or (mountCF * CFrame.new(v3(pos)) * CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3])))
	local s = sizeOverride or v3(size)
	local part
	if shape == "W" then
		part = Instance.new("WedgePart")
		part.Size = s
	else
		part = Instance.new("Part")
		if shape == "C" then
			part.Shape = Enum.PartType.Cylinder
			-- Roblox cylinders run along X; the spec runs them along Z.
			part.Size = Vector3.new(s.Z, s.Y, s.X)
			cf = cf * CFrame.Angles(0, math.rad(90), 0)
		elseif shape == "S" then
			part.Shape = Enum.PartType.Ball
			part.Size = Vector3.new(s.X, s.X, s.X)
		else
			part.Size = s
		end
	end
	part.Name = name
	part.Color = colour(col)
	part.Material = Enum.Material.SmoothPlastic
	if col == "chrome" then
		part.Reflectance = 0.25
	end
	if hasTag(tags, "Neon") then
		part.Material = Enum.Material.Neon
	end
	if hasTag(tags, "Glass") then
		part.Material = Enum.Material.Glass
		part.Transparency = 0.6
	end
	for _, t in tags do
		part:SetAttribute(t, true)
	end
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part.CFrame = root.CFrame * cf
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
	part.Parent = model
	return part, cf
end

-- Smooth meshes exported from Blender (ReplicatedStorage.FPS.Meshes), if they have been uploaded.
-- Each MeshPart is named "<Item>__<Group>__<colour>" and has an "Offset" CFrame attribute in item space.
-- Parts that stay as Roblox parts: magazines (they resize), glowing sight dots and glass.
local function meshesFor(item)
	local folder = script.Parent:FindFirstChild("Meshes")
	if not folder then
		return nil
	end
	local list = {}
	for _, m in folder:GetChildren() do
		if m:IsA("MeshPart") and m.Name:sub(1, #item + 2) == item .. "__" then
			table.insert(list, m)
		end
	end
	return #list > 0 and list or nil
end

local function addMeshes(list, mountCF, model, root, skipGroups)
	for _, src in list do
		local group = src.Name:split("__")[2]
		if skipGroups[group] then
			continue
		end
		local m = src:Clone()
		m.Anchored = false
		m.CanCollide = false
		m.CanQuery = false
		m.CanTouch = false
		m.Massless = true
		m.CastShadow = false
		m.CFrame = root.CFrame * mountCF * (src:GetAttribute("Offset") or CFrame.new())
		if group ~= "Body" then
			m:SetAttribute(group, true)
		end
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = m
		weld.Parent = m
		m.Parent = model
	end
end

local function point(root, name, pos)
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = pos
	a.Parent = root
	return a
end

-- attachments: {Optic = "RedDot", Under = "VerticalGrip", Mag = "ExtendedMag", Muzzle = "Suppressor"} (any may be nil)
function GunBuilder.build(weaponName, attachments)
	attachments = attachments or {}
	local gun = GunSpec.guns[weaponName]
	local data = WeaponData.Weapons[weaponName]
	assert(gun and data, "Unknown weapon " .. tostring(weaponName))

	local model = Instance.new("Model")
	model.Name = weaponName
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = CFrame.new()
	root.Parent = model
	model.PrimaryPart = root

	local pts = gun.points
	local optic = attachments.Optic
	local under = attachments.Under
	local mag = attachments.Mag
	local muzzle = attachments.Muzzle

	local gunMeshes = meshesFor(weaponName)
	if gunMeshes then
		addMeshes(gunMeshes, CFrame.new(), model, root, { MuzzleDevice = muzzle ~= nil, RearSight = optic ~= nil })
	end

	for _, p in gun.parts do
		local tags = p[7]
		if gunMeshes and not hasTag(tags, "Mag") and not hasTag(tags, "Neon") then
			continue -- drawn by the Blender mesh
		end
		if muzzle and hasTag(tags, "MuzzleDevice") then
			continue
		end
		if optic and hasTag(tags, "RearSight") then
			continue
		end
		if hasTag(tags, "Mag") and mag then
			-- Magazines: extended mags grow along the mag's length, fast mags get a tan body and a pull tab.
			local size = v3(p[3])
			local baseCF = CFrame.new(v3(p[4])) * CFrame.Angles(math.rad(p[5][1]), math.rad(p[5][2]), math.rad(p[5][3]))
			local alongZ = p[2] == "C"
			local extra = (mag == "ExtendedMag") and data.magExtra or 0
			local dir = alongZ and Vector3.new(0, 0, -1) or Vector3.new(0, -1, 0)
			local newSize = alongZ and (size + Vector3.new(0, 0, extra)) or (size + Vector3.new(0, extra, 0))
			local cf = baseCF * CFrame.new(dir * extra / 2)
			local spec = table.clone(p)
			if mag == "FastMag" then
				spec[6] = "tan"
			end
			makePart(spec, CFrame.new(), model, root, newSize, cf)
			if mag == "FastMag" then
				local len = alongZ and newSize.Z or newSize.Y
				local tabCF = cf * CFrame.new(dir * (len / 2 + 0.03))
				makePart({ "PullTab", "B", { 0.1, 0.06, 0.1 }, { 0, 0, 0 }, { 0, 0, 0 }, "orange", {} }, CFrame.new(), model, root, nil, tabCF)
			end
			if mag == "ExtendedMag" then
				local len = alongZ and newSize.Z or newSize.Y
				local capCF = cf * CFrame.new(dir * (len / 2 - 0.02))
				local capSize = alongZ and Vector3.new(size.X + 0.02, size.Y + 0.02, 0.06) or Vector3.new(size.X + 0.03, 0.06, size.Z + 0.03)
				makePart({ "MagCap", "B", { 1, 1, 1 }, { 0, 0, 0 }, { 0, 0, 0 }, "orange", {} }, CFrame.new(), model, root, capSize, capCF)
			end
			continue
		end
		makePart(p, CFrame.new(), model, root)
	end

	local aimPos = v3(pts.Aim)
	local muzzlePos = v3(pts.Muzzle)
	local leftHand = v3(pts.LeftHand)

	if optic then
		local a = GunSpec.attachments[optic]
		local mount = CFrame.new(v3(pts.Optic))
		local list = meshesFor(optic)
		if list then
			addMeshes(list, mount, model, root, {})
		end
		for _, p in a.parts do
			if not list or hasTag(p[7], "Neon") or hasTag(p[7], "Glass") then
				makePart(p, mount, model, root)
			end
		end
		aimPos = Vector3.new(0, pts.Optic[2] + a.aimY, pts.Aim[3])
	end
	if under and pts.Under then
		local a = GunSpec.attachments[under]
		local mount = CFrame.new(v3(pts.Under))
		local list = meshesFor(under)
		if list then
			addMeshes(list, mount, model, root, {})
		end
		for _, p in a.parts do
			if not list or hasTag(p[7], "Neon") or hasTag(p[7], "Glass") then
				makePart(p, mount, model, root)
			end
		end
		leftHand = v3(pts.Under) + v3(a.leftHand)
	end
	if muzzle == "Suppressor" then
		local dia, len = gun.suppressor[1], gun.suppressor[2]
		local start = muzzlePos + Vector3.new(0, 0, 0.16)
		makePart({ "Suppressor", "C", { dia, dia, len }, { 0, 0, 0 }, { 0, 0, 0 }, "blk", {} }, CFrame.new(start - Vector3.new(0, 0, len / 2)), model, root)
		makePart({ "SuppressorCap", "C", { dia + 0.03, dia + 0.03, 0.06 }, { 0, 0, 0 }, { 0, 0, 0 }, "gun", {} }, CFrame.new(start - Vector3.new(0, 0, len - 0.03)), model, root)
		makePart({ "SuppressorRing", "C", { dia + 0.03, dia + 0.03, 0.06 }, { 0, 0, 0 }, { 0, 0, 0 }, "gun", {} }, CFrame.new(start - Vector3.new(0, 0, 0.03)), model, root)
		muzzlePos = start - Vector3.new(0, 0, len)
	end

	point(root, "Aim", aimPos)
	point(root, "Muzzle", muzzlePos)
	point(root, "LeftHand", leftHand)
	point(root, "RightHand", v3(pts.RightHand))

	root.Anchored = false
	return model, { aim = CFrame.new(aimPos), muzzle = CFrame.new(muzzlePos) }
end

-- Builds the combat knife (Blender meshes "Knife__*" when uploaded, simple parts otherwise).
-- Item space: grip centre at the origin, blade along -Z, edge down. Attachments: RightHand, Tip.
function GunBuilder.buildKnife()
	local model = Instance.new("Model")
	model.Name = "Knife"
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = CFrame.new()
	root.Parent = model
	model.PrimaryPart = root
	local list = meshesFor("Knife")
	if list then
		addMeshes(list, CFrame.new(), model, root, {})
	else
		makePart({ "Blade", "B", { 0.04, 0.15, 0.76 }, { 0, -0.01, -0.6 }, { 0, 0, 0 }, "chrome", {} }, CFrame.new(), model, root)
		makePart({ "Guard", "B", { 0.1, 0.25, 0.05 }, { 0, -0.01, -0.195 }, { 0, 0, 0 }, "gun", {} }, CFrame.new(), model, root)
		makePart({ "Grip", "B", { 0.1, 0.15, 0.45 }, { 0, -0.01, 0.065 }, { 0, 0, 0 }, "rubber", {} }, CFrame.new(), model, root)
		makePart({ "Pommel", "B", { 0.1, 0.15, 0.06 }, { 0, 0, 0.325 }, { 0, 0, 0 }, "gun", {} }, CFrame.new(), model, root)
	end
	point(root, "RightHand", Vector3.new(0, -0.01, 0.02))
	point(root, "Tip", Vector3.new(0, 0, -0.98))
	root.Anchored = false
	return model
end

return GunBuilder
