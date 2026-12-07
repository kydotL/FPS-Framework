-- Bullet casts shared by server (hit checks) and client (tracers).
-- With WeaponData.Feel.hitscan on (the default, like Evostrike), stats.castSpeed is so high that
-- one step covers the whole range: the shot is instant and straight. Turn hitscan off to get
-- bullet travel time and drop back.
-- Penetration: thin surfaces are measured with a reverse ray and the bullet carries on if it has
-- enough penetration left; the damage kept per wall follows Evostrike's material table (GunFeel).
local Ballistics = {}

local STEP = 1 / 60
local MAX_TIME = 3

-- Pellet directions for a shot. The same seed gives the same spread on client and server.
function Ballistics.spread(origin, lookDir, seed, pellets, spreadDeg)
	local rng = Random.new(seed)
	local base = CFrame.lookAt(origin, origin + lookDir)
	local dirs = {}
	for i = 1, pellets do
		local spin = rng:NextNumber(0, math.pi * 2)
		local r = spreadDeg * math.sqrt(rng:NextNumber())
		if pellets == 1 and spreadDeg <= 0 then
			r = 0
		end
		dirs[i] = (base * CFrame.Angles(0, 0, spin) * CFrame.Angles(math.rad(r), 0, 0)).LookVector
	end
	return dirs
end

local function findModelWithHumanoid(inst)
	local model = inst:FindFirstAncestorOfClass("Model")
	while model do
		if model:FindFirstChildOfClass("Humanoid") then
			return model
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil
end
Ballistics.findCharacter = findModelWithHumanoid

-- opts: speed, gravityFactor, maxDistance, penetration (studs), exclude (list of instances)
-- Returns {points = {Vector3...}, hits = {{instance, position, normal, material, distance, character}}, endPos, time}
function Ballistics.cast(origin, dir, opts)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude = table.clone(opts.exclude or {})
	params.FilterDescendantsInstances = exclude
	params.IgnoreWater = true

	local gravity = Vector3.new(0, -workspace.Gravity * opts.gravityFactor, 0)
	local pos = origin
	local vel = dir.Unit * opts.speed
	local travelled = 0
	local t = 0
	local penLeft = opts.penetration or 0
	local points = { origin }
	local hits = {}

	while t < MAX_TIME and travelled < opts.maxDistance do
		local nextPos = pos + vel * STEP + 0.5 * gravity * STEP * STEP
		local seg = nextPos - pos
		local result = workspace:Raycast(pos, seg, params)
		if result then
			local hitDist = travelled + (result.Position - pos).Magnitude
			local character = findModelWithHumanoid(result.Instance)
			table.insert(hits, {
				instance = result.Instance,
				position = result.Position,
				normal = result.Normal,
				material = result.Material,
				distance = hitDist,
				character = character,
				time = t + (result.Position - pos).Magnitude / math.max(vel.Magnitude, 1),
			})
			table.insert(points, result.Position)
			-- Characters and terrain stop the bullet. Thin parts may be shot through.
			if character or result.Instance:IsA("Terrain") or penLeft <= 0 then
				return { points = points, hits = hits, endPos = result.Position, time = t }
			end
			local segDir = seg.Unit
			local probeStart = result.Position + segDir * penLeft
			local back = RaycastParams.new()
			back.FilterType = Enum.RaycastFilterType.Include
			back.FilterDescendantsInstances = { result.Instance }
			local exitHit = workspace:Raycast(probeStart, -segDir * penLeft, back)
			local thickness = exitHit and (exitHit.Position - result.Position).Magnitude or math.huge
			if exitHit == nil and not result.Instance:IsA("BasePart") then
				thickness = math.huge
			end
			if exitHit == nil then
				-- No exit within range: the part is thicker than our penetration left.
				return { points = points, hits = hits, endPos = result.Position, time = t }
			end
			penLeft -= thickness
			if penLeft < 0 then
				return { points = points, hits = hits, endPos = result.Position, time = t }
			end
			table.insert(exclude, result.Instance)
			params.FilterDescendantsInstances = exclude
			travelled = hitDist + thickness
			pos = exitHit.Position + segDir * 0.01
			vel = vel * 0.8
			table.insert(points, pos)
		else
			travelled += seg.Magnitude
			pos = nextPos
			vel += gravity * STEP
			t += STEP
			table.insert(points, pos)
		end
	end
	return { points = points, hits = hits, endPos = pos, time = t }
end

return Ballistics
