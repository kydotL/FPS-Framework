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
}
