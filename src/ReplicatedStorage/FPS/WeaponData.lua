-- Weapon and attachment stats. Every number here is a starting guess for the test range:
-- tune them freely. Gameplay values live here, not in the gun or server scripts.
local WeaponData = {}

-- Order matches the number keys 1-4.
WeaponData.Order = { "AR", "Sniper", "Deagle", "Shotgun" }

WeaponData.Weapons = {
	AR = {
		display = "Assault Rifle",
		damage = 25, headMult = 1.6, pellets = 1,
		rpm = 600, auto = true, magSize = 30, reloadTime = 2.0,
		bulletSpeed = 1800, gravityFactor = 0.15, maxDistance = 1200,
		hipSpread = 3.0, adsSpread = 0.35, recoilUp = 1.1, recoilSide = 0.45,
		falloffStart = 120, falloffEnd = 400, falloffMin = 0.6,
		penetration = 0.5, knockback = 6, voxelRadius = 0.8,
		aimTime = 0.18, ironZoom = 1.2,
		hipOffset = Vector3.new(0.5, -0.55, -1.3), aimDistance = 1.5,
		optics = { "RedDot", "Holo", "ACOG", "Sniper8x" },
		magExtra = 0.25,
	},
	Sniper = {
		display = ".50 Cal Sniper",
		damage = 150, headMult = 2.0, pellets = 1,
		rpm = 45, auto = false, magSize = 5, reloadTime = 3.2,
		bulletSpeed = 3000, gravityFactor = 0.35, maxDistance = 3000,
		hipSpread = 6.0, adsSpread = 0.0, recoilUp = 6.0, recoilSide = 1.0,
		falloffStart = 2000, falloffEnd = 3000, falloffMin = 0.8,
		penetration = 3.0, knockback = 60, voxelRadius = 2.2,
		breaksHeavy = true, -- the only gun that breaks ".50 CAL ONLY" walls
		aimTime = 0.3, ironZoom = 1.3,
		hipOffset = Vector3.new(0.5, -0.55, -1.4), aimDistance = 1.5,
		optics = { "RedDot", "Holo", "ACOG", "Sniper8x" },
		magExtra = 0.2,
	},
	Deagle = {
		display = "Desert Eagle",
		damage = 55, headMult = 2.0, pellets = 1,
		rpm = 200, auto = false, magSize = 7, reloadTime = 1.8,
		bulletSpeed = 1400, gravityFactor = 0.2, maxDistance = 700,
		hipSpread = 2.0, adsSpread = 0.5, recoilUp = 4.0, recoilSide = 1.0,
		falloffStart = 60, falloffEnd = 250, falloffMin = 0.55,
		penetration = 0.5, knockback = 20, voxelRadius = 1.0,
		aimTime = 0.14, ironZoom = 1.15,
		hipOffset = Vector3.new(0.45, -0.45, -1.4), aimDistance = 1.6,
		optics = { "RedDot", "Holo" },
		magExtra = 0.25,
	},
	Shotgun = {
		display = "Pump Shotgun",
		damage = 12, headMult = 1.3, pellets = 8,
		rpm = 70, auto = false, magSize = 6, reloadTime = 2.6,
		bulletSpeed = 1100, gravityFactor = 0.2, maxDistance = 250,
		hipSpread = 6.0, adsSpread = 4.5, recoilUp = 5.0, recoilSide = 1.5,
		falloffStart = 30, falloffEnd = 110, falloffMin = 0.25,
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
	damage = 50, -- front or side hit
	backstabDamage = 120, -- hit from behind (attack direction within ~50 degrees of the target's facing)
	backstabDot = 0.65,
	range = 5.5, -- studs from the camera
	radius = 0.9, -- swept sphere, so a slash doesn't need pixel aim
	swingTime = 0.38, -- one slash animation, knife in hand
	quickTime = 0.42, -- quick slash animation (gun lowered)
	hitAt = 0.35, -- fraction of the swing when the hit is checked
	minInterval = 0.3, -- server refuses slashes faster than this
	equipHold = 0.3, -- hold F this long to keep the knife out
	knockback = 10,
	voxelRadius = 0.9, -- knives chip breakable walls a little (never .50 cal walls)
	walkMult = 1.1,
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
	return s
end

-- Damage after distance falloff.
function WeaponData.damageAt(stats, distance, isHead)
	local mult = 1
	if distance > stats.falloffStart then
		local t = math.clamp((distance - stats.falloffStart) / (stats.falloffEnd - stats.falloffStart), 0, 1)
		mult = 1 + (stats.falloffMin - 1) * t
	end
	local dmg = stats.damage * mult
	if isHead then
		dmg *= stats.headMult
	end
	return math.floor(dmg + 0.5)
end

return WeaponData
