-- Gun feel rules ported from Evostrike's weapon system (rewritten for this game, not copied):
--  * Spray patterns: every bullet in a burst has a fixed offset (side, up) from where you started
--    aiming. Part of it moves the camera, the rest puts the bullet above the crosshair, so you
--    pull down (and left/right) to control a spray, like Counter-Strike.
--  * Burst reset: stop firing for `recoilReset` seconds and the pattern starts again at bullet 1.
--  * Accuracy states: first bullet, spraying, crouched, walking, running and in the air each have
--    their own inaccuracy. Moving slower than `counterStrafeSpeed` counts as standing still.
--  * Damage falloff per stud after a distance, down to a minimum.
-- The server and the client use the same functions, so the server decides where bullets go.
-- All numbers live in WeaponData; the scale knobs are WeaponData.Feel.
local GunFeel = {}

local patternCache = {}

-- Builds a per-bullet {side, up} table (degrees, before scaling) from keyframes
-- {bullet, side, up}, filling the bullets between keyframes linearly.
function GunFeel.buildPattern(keys, length)
	local out = {}
	for i = 1, length do
		local a, b = keys[1], keys[#keys]
		for k = 1, #keys - 1 do
			if i >= keys[k][1] and i <= keys[k + 1][1] then
				a, b = keys[k], keys[k + 1]
				break
			end
		end
		if i >= keys[#keys][1] then
			a, b = keys[#keys], keys[#keys]
		end
		local t = b[1] == a[1] and 0 or (i - a[1]) / (b[1] - a[1])
		out[i] = Vector2.new(a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t)
	end
	return out
end

-- Total recoil offset (degrees, x = side, y = up) for bullet n of a burst, already scaled.
function GunFeel.patternAt(stats, feel, n)
	local key = stats.name
	local pat = patternCache[key]
	if not pat then
		pat = GunFeel.buildPattern(stats.pattern, 60)
		patternCache[key] = pat
	end
	local p = pat[math.clamp(n, 1, #pat)]
	return p * feel.recoilScale * (stats.recoilMult or 1)
end

-- The part of the pattern that does NOT move the camera: the bullet lands this far from the crosshair.
function GunFeel.bulletOffset(stats, feel, n)
	return GunFeel.patternAt(stats, feel, n) * (1 - stats.camFollow)
end

-- The part of the pattern the camera shows.
function GunFeel.cameraOffset(stats, feel, n)
	return GunFeel.patternAt(stats, feel, n) * stats.camFollow
end

-- Next bullet number in the burst, given the previous one and seconds since the last shot.
function GunFeel.nextBullet(prev, sinceLast, stats)
	if prev == nil or sinceLast >= stats.recoilReset then
		return 1
	end
	return prev + 1
end

-- How the shooter is moving. move = {speed = horizontal studs/s, airborne = bool, stance = "Stand"|"Crouch"|"Prone"}
-- Returns the inaccuracy cone in degrees.
function GunFeel.spread(stats, feel, move, bullet, aiming)
	local acc = stats.accuracy
	local a
	if bullet <= 1 then
		a = acc.first
	else
		a = acc.base
	end
	if bullet > 1 and move.stance ~= "Stand" then
		a = acc.crouch
	end
	if move.speed >= feel.runSpeed then
		a = acc.run
	elseif move.speed > feel.counterStrafeSpeed then
		a = acc.walk
	end
	if move.airborne then
		a += acc.jump
	end
	local floor = aiming and stats.adsSpread or stats.hipSpread
	return floor + a * feel.spreadScale * (aiming and feel.adsAccuracyMult or 1)
end

-- Damage at a distance: full damage up to falloffStart, then minus falloffPerStud, never below falloffMin.
-- part: "Head", "Leg" or "Body". wallMult: damage kept after the walls the bullet went through
-- (1 = none; see GunFeel.wallbang).
function GunFeel.damage(stats, feel, distance, part, wallMult)
	local dmg = stats.damage
	if distance > stats.falloffStart then
		dmg = math.max(dmg - (distance - stats.falloffStart) * stats.falloffPerStud, stats.falloffMin)
	end
	if part == "Head" then
		dmg *= stats.headMult
	elseif part == "Leg" then
		dmg *= stats.legMult or 1
	end
	if wallMult then
		dmg *= wallMult
	end
	return math.floor(dmg + 0.5)
end

-- Evostrike's wallbang rule: each wall averages the damage kept so far with the wall material's
-- value, so the first wall costs the most. A part can set its class with a "Bangable"
-- attribute (LightMetal, HeavyMetal, LightWood, HeavyWood, Ignore); otherwise it's guessed from
-- its Roblox material.
local MATERIAL_CLASS = {
	[Enum.Material.Metal] = "HeavyMetal", [Enum.Material.DiamondPlate] = "HeavyMetal",
	[Enum.Material.CorrodedMetal] = "LightMetal", [Enum.Material.Foil] = "LightMetal",
	[Enum.Material.Wood] = "LightWood", [Enum.Material.WoodPlanks] = "LightWood",
	[Enum.Material.Fabric] = "Ignore", [Enum.Material.Glass] = "Ignore", [Enum.Material.Leather] = "Ignore",
	[Enum.Material.Plastic] = "LightMetal", [Enum.Material.SmoothPlastic] = "LightMetal",
}
function GunFeel.wallClass(inst)
	local tag = inst:GetAttribute("Bangable") or (inst.Parent and inst.Parent:GetAttribute("Bangable"))
	if tag then
		return tag
	end
	return MATERIAL_CLASS[inst.Material] or "HeavyWood" -- brick, concrete, sandstone and the rest
end
function GunFeel.wallbang(mult, inst, feel)
	local v = feel.wallbangMaterials[GunFeel.wallClass(inst)] or feel.wallbangMaterials.HeavyWood
	return (mult + v) / 2
end

-- Which damage zone a body part is.
function GunFeel.zone(partName)
	if partName == "Head" then
		return "Head"
	end
	if string.find(partName, "Leg") or string.find(partName, "Foot") then
		return "Leg"
	end
	return "Body"
end

-- Rotates a direction by an offset in degrees (x = side/yaw to the right, y = up/pitch).
function GunFeel.offsetDir(dir, offsetDeg)
	local cf = CFrame.lookAt(Vector3.zero, dir)
	return (cf * CFrame.Angles(math.rad(offsetDeg.Y), -math.rad(offsetDeg.X), 0)).LookVector
end

-- Movement info for a character (works on the server and the client).
function GunFeel.moveInfo(char)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum then
		return { speed = 0, airborne = false, stance = "Stand" }
	end
	local v = root.AssemblyLinearVelocity
	-- Feet more than a little above the ground. (The Humanoid's own state says "landed" near the
	-- top of a low jump, so a raycast is used instead.)
	local legs = hum.HipHeight + root.Size.Y / 2
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }
	local down = workspace:Raycast(root.Position, Vector3.new(0, -(legs + 2), 0), params)
	local airborne = not down or (root.Position.Y - down.Position.Y) - legs > 0.2
	return {
		speed = Vector3.new(v.X, 0, v.Z).Magnitude,
		airborne = airborne,
		stance = char:GetAttribute("Stance") or "Stand",
	}
end

return GunFeel
