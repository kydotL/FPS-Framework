-- Movement tuning: stance, lean and vault numbers. All are first guesses; tune them here.
return {
	-- Stances. speed multiplies walk speed. hipDrop lowers Humanoid.HipHeight (R15),
	-- cameraY moves the eye on top of that.
	Stand = { speed = 1.0, hipDrop = 0, cameraY = 0 },
	Crouch = { speed = 0.55, hipDrop = 1.1, cameraY = -0.3 },
	Prone = { speed = 0.25, hipDrop = 1.85, cameraY = -1.2 },
	stanceBlend = 8, -- how fast the camera moves between stances (per second)

	-- Lean (hold Q / E)
	leanDistance = 1.4, -- studs the eye moves sideways
	leanRoll = 14, -- degrees of camera roll
	leanSpeed = 7,
	leanProbeRadius = 0.6, -- sphere cast so you can't lean your head through a wall
	leanSpeedMult = 0.7, -- walk slower while leaning

	-- Vault and mantle (Space in front of a low wall)
	vaultReach = 3.5, -- how far ahead to look for an obstacle
	vaultMin = 1.2, -- lower than this you just walk over it
	vaultMax = 4.8, -- higher than this is a wall you can't vault
	vaultMaxThickness = 5, -- thicker than this and you climb on top instead of over
	vaultTime = 0.45,
	mantleTime = 0.55,
	vaultExitSpeed = 14,

	-- Jump: very low on purpose. You can hop onto steps and kerbs, but cover and walls need a
	-- vault (Space in front of them). Roblox's default is 7.2. Guess.
	jumpHeight = 1.6,
	jumpClearance = 0.15, -- in the air, anything taller than take-off + jumpHeight + this is kept away
	ledgeKeepAway = 1.6, -- ...by this many studs from your centre (the Humanoid's floor sensor reaches ~1)

	-- Source-engine style movement, ported from Evostrike (which follows Fragsurf / CS).
	-- You speed up and slow down over a few frames instead of instantly, so letting go of a key
	-- (or tapping the opposite one, "counter-strafing") stops you for an accurate shot.
	-- Speeds are studs per second. All guesses, tuned against Evostrike's config.
	runSpeed = 18.5, -- base speed with nothing in hand (Evostrike ground max 21.5 minus a typical gun)
	sprintBonus = 5, -- Shift adds this
	adsSpeedMult = 0.65, -- aiming down sights
	groundAccelerate = 10, -- Evostrike 10
	friction = 7, -- Evostrike 7
	stopSpeed = 12.6, -- below this speed friction acts as if you were going this fast (Evostrike groundDeccelerate)
	airAccelerate = 40, -- Evostrike 52; lower so air strafing is milder
	airWishSpeed = 6, -- Evostrike airSpeed
	airMaxSpeed = 24, -- Evostrike 36.5; capped lower so bunny hopping can't build speed
	landSlowTime = 0.35, -- after landing you move slower for this long (Evostrike 0.4)
	landSpeedMult = 0.7, -- Evostrike landing friction 0.73
}
