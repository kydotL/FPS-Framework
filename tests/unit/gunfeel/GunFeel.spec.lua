-- Unit tests for ReplicatedStorage.FPS.GunFeel. Run in Studio (Edit mode) with execute_luau:
--   return require(<this ModuleScript>)()  -- or paste the body and run it.
-- Returns "PASS n" or errors with the first failing check. Fixtures are built here, not taken
-- from WeaponData, so tuning the game's numbers never breaks the tests.
return function()
	local GunFeel = require(game:GetService("ReplicatedStorage").FPS.GunFeel)
	local n = 0
	local function check(cond, msg)
		n += 1
		if not cond then
			error("FAIL " .. msg, 2)
		end
	end
	local function near(a, b)
		return math.abs(a - b) < 1e-4
	end

	local feel = {
		recoilScale = 1, spreadScale = 1, adsAccuracyMult = 0.5,
		counterStrafeSpeed = 7, runSpeed = 17,
		wallbangMaterials = { LightMetal = 0.7, HeavyMetal = 0.4, LightWood = 0.85, HeavyWood = 0.5, Ignore = 1 },
	}
	local gun = {
		name = "TestGun_" .. tostring(math.random(1, 1e9)),
		pattern = { { 1, 0, 0 }, { 3, 2, 4 }, { 5, -2, 4 } },
		camFollow = 0.25, recoilReset = 0.5,
		accuracy = { first = 1, base = 2, crouch = 1.5, walk = 10, run = 20, jump = 5 },
		hipSpread = 3, adsSpread = 0.5,
		damage = 30, headMult = 4, legMult = 0.5,
		falloffStart = 100, falloffPerStud = 0.1, falloffMin = 20,
	}

	-- Pattern keyframes fill in linearly and hold after the last key
	local p = GunFeel.buildPattern(gun.pattern, 8)
	check(p[1] == Vector2.new(0, 0), "bullet 1 has no offset")
	check(near(p[2].X, 1) and near(p[2].Y, 2), "bullet 2 is halfway to key 3")
	check(near(p[4].X, 0) and near(p[4].Y, 4), "bullet 4 is between keys 3 and 5")
	check(p[8] == p[5], "pattern holds after the last key")

	-- Camera + bullet parts add up to the full pattern
	local full = GunFeel.patternAt(gun, feel, 3)
	local sum = GunFeel.cameraOffset(gun, feel, 3) + GunFeel.bulletOffset(gun, feel, 3)
	check((full - sum).Magnitude < 1e-4, "camera and bullet parts sum to the pattern")

	-- Burst counting resets after recoilReset seconds
	check(GunFeel.nextBullet(nil, 0, gun) == 1, "first shot is bullet 1")
	check(GunFeel.nextBullet(4, 0.1, gun) == 5, "quick follow-up continues the burst")
	check(GunFeel.nextBullet(4, 0.5, gun) == 1, "pausing resets the burst")

	-- Accuracy states
	local still = { speed = 0, airborne = false, stance = "Stand" }
	check(near(GunFeel.spread(gun, feel, still, 1, false), 3 + 1), "first bullet, hip")
	check(near(GunFeel.spread(gun, feel, still, 2, false), 3 + 2), "spraying, hip")
	check(near(GunFeel.spread(gun, feel, still, 2, true), 0.5 + 1), "spraying, aiming halves inaccuracy")
	check(near(GunFeel.spread(gun, feel, { speed = 6.9, airborne = false, stance = "Stand" }, 1, false), 4), "counter-strafed counts as still")
	check(near(GunFeel.spread(gun, feel, { speed = 12, airborne = false, stance = "Stand" }, 1, false), 13), "walking")
	check(near(GunFeel.spread(gun, feel, { speed = 20, airborne = false, stance = "Stand" }, 1, false), 23), "running")
	check(near(GunFeel.spread(gun, feel, { speed = 0, airborne = true, stance = "Stand" }, 1, false), 9), "jumping adds")
	check(near(GunFeel.spread(gun, feel, { speed = 0, airborne = false, stance = "Crouch" }, 2, false), 4.5), "crouched spray")

	-- Damage
	check(GunFeel.damage(gun, feel, 50, "Body", 1) == 30, "full damage before falloff")
	check(GunFeel.damage(gun, feel, 150, "Body", 1) == 25, "falloff per stud")
	check(GunFeel.damage(gun, feel, 1000, "Body", 1) == 20, "falloff floor")
	check(GunFeel.damage(gun, feel, 50, "Head", 1) == 120, "headshot")
	check(GunFeel.damage(gun, feel, 50, "Leg", 1) == 15, "leg shot")
	check(GunFeel.damage(gun, feel, 50, "Body", 0.25) == 8, "wall multiplier (30 * 0.25 = 7.5, rounds to 8)")

	-- Wallbang: Evostrike averages each wall's material value with the damage kept so far
	local wood = Instance.new("Part")
	wood.Material = Enum.Material.WoodPlanks
	local metal = Instance.new("Part")
	metal.Material = Enum.Material.Metal
	check(near(GunFeel.wallbang(1, wood, feel), 0.925), "one wood wall")
	check(near(GunFeel.wallbang(GunFeel.wallbang(1, metal, feel), metal, feel), 0.55), "two metal walls")
	metal:SetAttribute("Bangable", "Ignore")
	check(near(GunFeel.wallbang(1, metal, feel), 1), "Bangable attribute overrides the material")
	wood:Destroy()
	metal:Destroy()
	check(GunFeel.zone("LeftUpperLeg") == "Leg" and GunFeel.zone("Head") == "Head" and GunFeel.zone("UpperTorso") == "Body", "zones")

	-- Direction offsets: up is up, positive side is to the right
	local up = GunFeel.offsetDir(Vector3.new(0, 0, -1), Vector2.new(0, 10))
	check(up.Y > 0.17 and up.Y < 0.18, "pitch up 10 degrees")
	local right = GunFeel.offsetDir(Vector3.new(0, 0, -1), Vector2.new(10, 0))
	check(right.X > 0.17, "side offset goes right")

	return "PASS " .. n
end
