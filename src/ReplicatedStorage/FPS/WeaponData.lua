-- Weapon and attachment stats. Every number here is a starting guess for the test range:
-- tune them freely. Gameplay values live here, not in the gun or server scripts.
local WeaponData = {}

-- Order matches the number keys 1-4.
WeaponData.Order = { "AR", "Sniper", "Deagle", "Shotgun" }

-- Evostrike-style feel. Everything here is a guess to tune by play-testing.
-- Kenneth asked for recoil and spread clearly higher than the old game but a bit lower than
-- Evostrike, so the scales sit below 1 (1 = Evostrike-strength numbers in each gun below).
WeaponData.Feel = {
	recoilScale = 0.7, -- spray pattern size vs Evostrike
	spreadScale = 0.6, -- movement / jump inaccuracy vs Evostrike
	adsAccuracyMult = 0.5, -- aiming down sights halves the movement inaccuracy (Evostrike has no ADS)
	counterStrafeSpeed = 7, -- slower than this counts as standing still (Evostrike uses 7)
	runSpeed = 17, -- at or above this you get the gun's "run" inaccuracy
	-- Damage kept by wall material (Evostrike's table). Each wall averages with the damage kept so far.
	wallbangMaterials = { LightMetal = 0.7, HeavyMetal = 0.4, LightWood = 0.85, HeavyWood = 0.5, Ignore = 1 },
	hitscan = true, -- Evostrike bullets hit instantly in a straight line (no travel time or drop)
	camRecoverSpeed = 5, -- how fast the camera drifts back after a spray (per second)
	viewKickGrowth = 0.12, -- each bullet in a spray kicks the gun model 12% harder (Evostrike viewmodel springs)
	viewKickMax = 1.8, -- ...up to 1.8x
}

-- Spray patterns are keyframes {bullet, side, up} in degrees of total offset from where the
-- burst started (Evostrike strength). Bullets between keyframes are filled in linearly.
-- camFollow: share of the pattern the camera shows; the rest puts the bullet above the crosshair.
-- accuracy: inaccuracy in degrees at Evostrike strength (first bullet, spraying, crouched,
-- walking, running, extra in the air). hipSpread / adsSpread are the old cones, kept as a floor.
WeaponData.Weapons = {
	AR = {
		display = "Assault Rifle",
		damage = 33, headMult = 4, legMult = 0.75, pellets = 1,
		rpm = 600, auto = true, magSize = 30, reloadTime = 2.0, equipTime = 0.55,
		bulletSpeed = 1800, gravityFactor = 0.15, maxDistance = 1200,
		hipSpread = 3.0, adsSpread = 0.35, recoilUp = 1.1, recoilSide = 0.45,
		falloffStart = 90, falloffPerStud = 0.04, falloffMin = 22,
		recoilReset = 0.45, camFollow = 0.45,
		pattern = { { 1, 0, 0 }, { 2, 0.1, 0.6 }, { 5, 0.35, 2.4 }, { 9, 0.15, 4.0 }, { 13, -1.5, 4.3 }, { 18, -1.7, 4.4 }, { 24, 1.4, 4.5 }, { 30, 0.4, 4.6 } },
		accuracy = { first = 0.2, base = 0.5, crouch = 0.4, walk = 20, run = 20, jump = 15 },
		moveSpeed = -1.2,
		penetration = 0.5, knockback = 6, voxelRadius = 0.8,
		aimTime = 0.18, ironZoom = 1.2,
		hipOffset = Vector3.new(0.5, -0.55, -1.3), aimDistance = 1.5,
		optics = { "RedDot", "Holo", "ACOG", "Sniper8x" },
		magExtra = 0.25,
	},
	Sniper = {
		display = ".50 Cal Sniper",
		damage = 150, headMult = 2.0, legMult = 0.75, pellets = 1,
		rpm = 45, auto = false, magSize = 5, reloadTime = 3.2, equipTime = 0.8,
		bulletSpeed = 3000, gravityFactor = 0.35, maxDistance = 3000,
		hipSpread = 6.0, adsSpread = 0.0, recoilUp = 6.5, recoilSide = 1.2,
		falloffStart = 2000, falloffPerStud = 0.02, falloffMin = 120,
		recoilReset = 0.5, camFollow = 0.6,
		pattern = { { 1, 0, 0 }, { 2, 0.4, 3.0 } },
		accuracy = { first = 0.1, base = 0.1, crouch = 0.1, walk = 10, run = 10, jump = 12.5 },
		moveSpeed = -2.5,
		penetration = 3.0, knockback = 60, voxelRadius = 2.2,
		breaksHeavy = true, -- the only gun that breaks ".50 CAL ONLY" walls
		aimTime = 0.3, ironZoom = 1.3,
		hipOffset = Vector3.new(0.5, -0.55, -1.4), aimDistance = 1.5,
		optics = { "RedDot", "Holo", "ACOG", "Sniper8x" },
		magExtra = 0.2,
	},
	Deagle = {
		display = "Desert Eagle",
		damage = 55, headMult = 3.3, legMult = 0.75, pellets = 1,
		rpm = 260, auto = false, magSize = 7, reloadTime = 1.8, equipTime = 0.4,
		bulletSpeed = 1400, gravityFactor = 0.2, maxDistance = 700,
		hipSpread = 2.0, adsSpread = 0.5, recoilUp = 4.5, recoilSide = 1.2,
		falloffStart = 60, falloffPerStud = 0.06, falloffMin = 33,
		recoilReset = 0.55, camFollow = 0.6,
		pattern = { { 1, 0, 0 }, { 2, 0.4, 2.2 }, { 4, 0.8, 4.0 }, { 7, 0.6, 5.0 } },
		accuracy = { first = 0.5, base = 3.6, crouch = 3.4, walk = 17.5, run = 17.5, jump = 15 },
		moveSpeed = -0.4,
		penetration = 0.5, knockback = 20, voxelRadius = 1.0,
		aimTime = 0.14, ironZoom = 1.15,
		hipOffset = Vector3.new(0.45, -0.45, -1.4), aimDistance = 1.6,
		optics = { "RedDot", "Holo" },
		magExtra = 0.25,
	},
	Shotgun = {
		display = "Pump Shotgun",
		damage = 12, headMult = 1.5, legMult = 0.75, pellets = 8,
		rpm = 70, auto = false, magSize = 6, reloadTime = 2.6, equipTime = 0.6,
		bulletSpeed = 1100, gravityFactor = 0.2, maxDistance = 250,
		hipSpread = 6.0, adsSpread = 4.5, recoilUp = 5.5, recoilSide = 1.6,
		falloffStart = 25, falloffPerStud = 0.12, falloffMin = 3,
		recoilReset = 0.9, camFollow = 0.7,
		pattern = { { 1, 0, 0 }, { 2, 0.3, 2.0 }, { 4, 0.5, 3.5 } },
		accuracy = { first = 0, base = 0, crouch = 0, walk = 4, run = 6, jump = 10 },
		moveSpeed = -1.2,
		penetration = 0, knockback = 8, voxelRadius = 0.6,
		aimTime = 0.2, ironZoom = 1.15,
		hipOffset = Vector3.new(0.5, -0.55, -1.3), aimDistance = 1.5,
		optics = { "RedDot", "Holo", "ACOG" },
		magExtra = 0.3,
	},
}

-- Combat knife (F). Tap F for a quick slash with the gun lowered; hold F to keep the knife out,
-- then left click slashes. All numbers are guesses. The server does the hit check (init.server.lua).
WeaponData.Knife = {
	display = "Combat Knife",
	-- Two attacks, like Evostrike's knife: a quick light slash (left click or F tap) and a slow
	-- heavy stab (right click while the knife is out). Backstabs (attack direction within ~50
	-- degrees of the target's facing) do much more. Numbers follow Evostrike's, rounded.
	Light = { damage = 30, backstabDamage = 80, swingTime = 0.38, hitAt = 0.4, minInterval = 0.3 },
	Heavy = { damage = 55, backstabDamage = 150, swingTime = 0.75, hitAt = 0.5, minInterval = 0.6 },
	headMult = 1.5,
	backstabDot = 0.65,
	range = 5.5, -- studs from the camera
	radius = 0.9, -- swept sphere, so a slash doesn't need pixel aim
	quickTime = 0.42, -- quick slash animation (gun lowered)
	equipHold = 0.3, -- hold F this long to keep the knife out
	knockback = 10,
	voxelRadius = 0.9, -- knives chip breakable walls a little (never .50 cal walls)
	moveSpeed = 1.0, -- knife out: a little faster than any gun (Evostrike knife has no speed penalty)
}

-- Attachment effects (also guesses). Multipliers stack on the weapon's own stats.
WeaponData.Attachments = {
	RedDot = { slot = "Optic", display = "Red Dot (1x)", zoom = 1.25, aimTimeMult = 1.0 },
	Holo = { slot = "Optic", display = "Holo Sight (1.5x)", zoom = 1.6, aimTimeMult = 1.05 },
	ACOG = { slot = "Optic", display = "4x Scope", zoom = 4, aimTimeMult = 1.2, overlay = true },
	Sniper8x = { slot = "Optic", display = "8x Sniper Scope", zoom = 8, aimTimeMult = 1.35, overlay = true },
	VerticalGrip = { slot = "Under", display = "Vertical Grip", recoilUpMult = 0.7 },
	AngledGrip = { slot = "Under", display = "Angled Grip", recoilSideMult = 0.65, aimTimeMult = 0.85 },
	ExtendedMag = { slot = "Mag", display = "Extended Mag", magMult = 1.5, reloadMult = 1.15 },
	FastMag = { slot = "Mag", display = "Fast Mag", reloadMult = 0.65 },
	Suppressor = { slot = "Muzzle", display = "Silencer", damageMult = 0.9, speedMult = 0.95, suppressed = true },
}

WeaponData.SlotNames = { Optic = "Scope", Under = "Grip", Mag = "Magazine", Muzzle = "Muzzle" }
WeaponData.SlotOrder = { "Optic", "Under", "Mag", "Muzzle" }

-- Which attachments a weapon can take in a slot.
function WeaponData.allowed(weaponName, slot)
	local w = WeaponData.Weapons[weaponName]
	if not w then
		return {}
	end
	if slot == "Optic" then
		return w.optics
	elseif slot == "Under" then
		if weaponName == "Deagle" then
			return {}
		end
		return { "VerticalGrip", "AngledGrip" }
	elseif slot == "Mag" then
		return { "ExtendedMag", "FastMag" }
	elseif slot == "Muzzle" then
		return { "Suppressor" }
	end
	return {}
end

function WeaponData.isAllowed(weaponName, slot, attName)
	if attName == nil then
		return true
	end
	for _, n in WeaponData.allowed(weaponName, slot) do
		if n == attName then
			return true
		end
	end
	return false
end

-- Final stats for a weapon with its attachments ({slot = attachmentName}).
function WeaponData.getStats(weaponName, attachments)
	local base = WeaponData.Weapons[weaponName]
	local s = table.clone(base)
	s.name = weaponName
	s.zoom = base.ironZoom
	s.overlay = false
	s.suppressed = false
	for _, attName in attachments or {} do
		local a = WeaponData.Attachments[attName]
		if a then
			if a.zoom then s.zoom = a.zoom end
			if a.overlay then s.overlay = true end
			if a.suppressed then s.suppressed = true end
			s.aimTime *= a.aimTimeMult or 1
			s.recoilUp *= a.recoilUpMult or 1
			s.recoilSide *= a.recoilSideMult or 1
			s.magSize = math.ceil(s.magSize * (a.magMult or 1))
			s.reloadTime *= a.reloadMult or 1
			s.damage *= a.damageMult or 1
			s.bulletSpeed *= a.speedMult or 1
		end
	end
	s.fireInterval = 60 / s.rpm
	if WeaponData.Feel.hitscan then
		-- one cast covers the whole range instantly, in a straight line
		s.castSpeed = s.maxDistance * 61
		s.gravityFactor = 0
	else
		s.castSpeed = s.bulletSpeed
	end
	return s
end

return WeaponData
