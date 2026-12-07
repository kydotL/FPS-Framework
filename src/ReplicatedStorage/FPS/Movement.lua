-- Client movement: crouch (C / Left Ctrl), prone (Z), lean (hold Q / E) and vault (Space at a low wall).
--
-- Ideas from JoltPhysics' CharacterVirtual, rebuilt on Roblox's own Humanoid:
--  * Probe with shape casts before moving (Spherecast / Blockcast), never with a single thin ray,
--    so a lean or vault can't push the head or body through a wall.
--  * Treat a vault like Jolt's "walk stairs" step: cast forward to find the obstacle, cast down
--    to find its top, check there is room for the body above it, then move along a short arc.
-- The server poses the body for everyone (Stance.lua), so hitboxes match what players see.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FPS = ReplicatedStorage:WaitForChild("FPS")
local MoveData = require(FPS:WaitForChild("MoveData"))
local Remotes = FPS:WaitForChild("Remotes")

local player = Players.LocalPlayer

local Movement = {
	stance = "Stand",
	lean = 0, -- -1 left, 1 right (target)
	leanAlpha = 0, -- smoothed and clamped by walls
	vaulting = false,
	vaultAlpha = 0, -- 0..1..0 over a vault, for the gun dip
	camY = 0,
	blocked = nil, -- function() -> true while menus are open
}

local leftHeld, rightHeld = false, false
local baseHip = nil
local sentStance, sentLean = nil, nil

local function character()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and root and hum.Health > 0 then
		return char, hum, root
	end
	return nil
end

local function castParams(char)
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.FilterDescendantsInstances = { char, workspace.CurrentCamera }
	p.IgnoreWater = true
	return p
end

-- True if there is room for a standing (or crouching) body at the character's spot.
local function roomFor(stance)
	local char, hum, root = character()
	if not char then
		return false
	end
	local feet = root.Position.Y - root.Size.Y / 2 - hum.HipHeight
	local height = stance == "Stand" and 5 or 3.2
	local cf = CFrame.new(root.Position.X, feet + 0.6 + height / 2, root.Position.Z)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { char, workspace.CurrentCamera }
	for _, p in workspace:GetPartBoundsInBox(cf, Vector3.new(1.6, height - 1.2, 1.2), overlap) do
		if p.CanCollide then
			return false
		end
	end
	return true
end

function Movement.setStance(stance)
	if stance == Movement.stance or Movement.vaulting then
		return
	end
	-- Standing up (or rising from prone) needs headroom.
	local order = { Prone = 1, Crouch = 2, Stand = 3 }
	if order[stance] > order[Movement.stance] and not roomFor(stance) then
		if stance == "Stand" and Movement.stance == "Prone" and roomFor("Crouch") then
			stance = "Crouch"
		else
			return
		end
	end
	Movement.stance = stance
end

function Movement.speedMult()
	local m = MoveData[Movement.stance].speed
	if math.abs(Movement.leanAlpha) > 0.3 then
		m *= MoveData.leanSpeedMult
	end
	return m
end

function Movement.canSprint()
	return Movement.stance == "Stand" and not Movement.vaulting
end

-- Called when the player starts sprinting: sprinting stands you up.
function Movement.onSprint()
	if Movement.stance ~= "Stand" then
		Movement.setStance("Stand")
	end
end

---------------------------------------------------------------- Vault
local function tryVault()
	if Movement.vaulting or Movement.stance == "Prone" then
		return false
	end
	local char, hum, root = character()
	if not char or hum.FloorMaterial == Enum.Material.Air then
		return false
	end
	local params = castParams(char)
	local look = workspace.CurrentCamera.CFrame.LookVector
	local fwd = Vector3.new(look.X, 0, look.Z)
	if hum.MoveDirection.Magnitude > 0.1 then
		fwd = hum.MoveDirection
	end
	if fwd.Magnitude < 0.1 then
		return false
	end
	fwd = fwd.Unit
	local feetY = root.Position.Y - root.Size.Y / 2 - hum.HipHeight

	-- 1. Is there something in front of the shins?
	local probeStart = Vector3.new(root.Position.X, feetY + MoveData.vaultMin * 0.8, root.Position.Z)
	local hit = workspace:Spherecast(probeStart, 0.5, fwd * MoveData.vaultReach, params)
	if not hit or math.abs(hit.Normal.Y) > 0.5 then
		return false
	end

	-- 2. Find its top just past the face we hit.
	local over = hit.Position + fwd * 0.5
	local topHit = workspace:Raycast(Vector3.new(over.X, feetY + MoveData.vaultMax + 1.5, over.Z), Vector3.new(0, -(MoveData.vaultMax + 1.5), 0), params)
	if not topHit then
		return false
	end
	local height = topHit.Position.Y - feetY
	if height < MoveData.vaultMin or height > MoveData.vaultMax then
		return false
	end
	local topY = topHit.Position.Y

	-- 3. Room above the top for the body (no low ceiling, no wall above a notch).
	local bodyH = 3
	local clear = workspace:Blockcast(
		CFrame.new(Vector3.new(root.Position.X, topY + 0.4 + bodyH / 2, root.Position.Z)),
		Vector3.new(1.4, bodyH, 1),
		(over - root.Position) * Vector3.new(1, 0, 1) + fwd * 1.2,
		params
	)
	if clear then
		return false
	end

	-- 4. How thick is it? Walk forward on top until the ground drops away.
	local landing = nil
	local thick = false
	for d = 0.5, MoveData.vaultMaxThickness, 0.5 do
		local p = over + fwd * d
		local down = workspace:Raycast(Vector3.new(p.X, topY + 1, p.Z), Vector3.new(0, -(height + 6), 0), params)
		if not down or down.Position.Y < topY - 1 then
			-- the far side: land a body-width beyond the edge
			local landXZ = over + fwd * (d + 1.6)
			local ground = workspace:Raycast(Vector3.new(landXZ.X, topY + 1, landXZ.Z), Vector3.new(0, -(height + 12), 0), params)
			if ground then
				landing = ground.Position
			end
			break
		end
	end
	if not landing then
		-- Too thick to vault over: climb onto it instead (mantle).
		thick = true
		local p = over + fwd * 1.2
		landing = Vector3.new(p.X, topY, p.Z)
	end
	-- Room to stand where we land.
	local hipNow = hum.HipHeight + root.Size.Y / 2
	local landRoot = landing + Vector3.new(0, hipNow + 0.05, 0)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { char, workspace.CurrentCamera }
	for _, p in workspace:GetPartBoundsInBox(CFrame.new(landRoot + Vector3.new(0, 0.6, 0)), Vector3.new(1.4, 2.4, 1), overlap) do
		if p.CanCollide then
			return false
		end
	end

	-- 5. Move along an arc: up and over the top, then down to the landing spot.
	Movement.vaulting = true
	local duration = thick and MoveData.mantleTime or MoveData.vaultTime
	local p0 = root.Position
	local peak = Vector3.new(over.X, topY + hipNow + 0.6, over.Z)
	local p2 = landRoot
	local yaw = CFrame.lookAt(Vector3.zero, fwd)
	local autoRotate = hum.AutoRotate
	hum.AutoRotate = false
	hum:ChangeState(Enum.HumanoidStateType.Physics)
	task.spawn(function()
		local t0 = os.clock()
		while true do
			local t = math.min((os.clock() - t0) / duration, 1)
			if not root.Parent or hum.Health <= 0 then
				break
			end
			-- quadratic Bezier through the peak
			local a = p0:Lerp(peak, t)
			local b = peak:Lerp(p2, t)
			local pos = a:Lerp(b, t)
			root.CFrame = CFrame.new(pos) * yaw
			root.AssemblyLinearVelocity = Vector3.zero
			Movement.vaultAlpha = math.sin(t * math.pi)
			if t >= 1 then
				break
			end
			RunService.Heartbeat:Wait()
		end
		Movement.vaultAlpha = 0
		hum.AutoRotate = autoRotate
		hum:ChangeState(Enum.HumanoidStateType.Running)
		if not thick then
			root.AssemblyLinearVelocity = fwd * MoveData.vaultExitSpeed
		end
		Movement.vaulting = false
	end)
	return true
end
Movement.tryVault = tryVault

---------------------------------------------------------------- Input
local function blocked()
	return Movement.blocked and Movement.blocked()
end

ContextActionService:BindActionAtPriority("FPSVault", function(_, inputState)
	if inputState ~= Enum.UserInputState.Begin or blocked() then
		return Enum.ContextActionResult.Pass
	end
	if tryVault() then
		return Enum.ContextActionResult.Sink
	end
	if Movement.stance ~= "Stand" then
		Movement.setStance(Movement.stance == "Prone" and "Crouch" or "Stand")
		return Enum.ContextActionResult.Sink -- no jumping out of a crouch
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Space)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or blocked() then
		return
	end
	local k = input.KeyCode
	if k == Enum.KeyCode.C or k == Enum.KeyCode.LeftControl then
		Movement.setStance(Movement.stance == "Crouch" and "Stand" or "Crouch")
	elseif k == Enum.KeyCode.Z then
		Movement.setStance(Movement.stance == "Prone" and "Stand" or "Prone")
	elseif k == Enum.KeyCode.Q then
		leftHeld = true
	elseif k == Enum.KeyCode.E then
		rightHeld = true
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Q then
		leftHeld = false
	elseif input.KeyCode == Enum.KeyCode.E then
		rightHeld = false
	end
end)

---------------------------------------------------------------- Per frame
local function approach(current, target, rate, dt)
	if current < target then
		return math.min(target, current + rate * dt)
	end
	return math.max(target, current - rate * dt)
end

-- Called from the FPS client's render step, after the camera module and before the gun is placed.
-- Returns the extra camera roll to apply this frame.
function Movement.update(dt)
	local char, hum, root = character()
	if not char then
		Movement.leanAlpha = 0
		return CFrame.identity
	end
	if baseHip == nil or hum:GetAttribute("BaseHip") == nil then
		baseHip = hum.HipHeight
		hum:SetAttribute("BaseHip", baseHip)
	end
	local rigR15 = hum.RigType == Enum.HumanoidRigType.R15

	-- Stance: lower the body (R15 hip height) and the eye.
	local sd = MoveData[Movement.stance]
	local targetHip = rigR15 and math.max(baseHip - sd.hipDrop, 0.05) or baseHip
	if math.abs(hum.HipHeight - targetHip) > 0.01 then
		hum.HipHeight = targetHip
	end
	local camTarget = sd.cameraY + (rigR15 and 0 or -sd.hipDrop)
	Movement.camY = approach(Movement.camY, camTarget, MoveData.stanceBlend, dt)

	-- Lean: hold Q / E. Prone players don't lean.
	local want = 0
	if not blocked() and Movement.stance ~= "Prone" and not Movement.vaulting then
		want = (rightHeld and 1 or 0) - (leftHeld and 1 or 0)
	end
	Movement.lean = want
	local target = want
	if want ~= 0 then
		-- Sphere-cast from the head sideways and stop the lean short of any wall.
		local head = char:FindFirstChild("Head")
		local from = (head and head.Position or root.Position + Vector3.new(0, 1.5, 0))
		local side = root.CFrame.RightVector * want
		local hit = workspace:Spherecast(from, MoveData.leanProbeRadius, side * (MoveData.leanDistance + 0.2), castParams(char))
		if hit then
			target = want * math.clamp((hit.Distance - 0.1) / MoveData.leanDistance, 0, 1)
		end
	end
	Movement.leanAlpha = approach(Movement.leanAlpha, target, MoveData.leanSpeed, dt)

	hum.CameraOffset = Vector3.new(Movement.leanAlpha * MoveData.leanDistance, Movement.camY, 0)

	-- Tell the server (which poses the body for everyone) when something changed.
	local leanStep = math.floor(Movement.leanAlpha * 4 + 0.5) / 4
	if sentStance ~= Movement.stance or sentLean ~= leanStep then
		sentStance, sentLean = Movement.stance, leanStep
		Remotes.Stance:FireServer(Movement.stance, leanStep)
	end

	return CFrame.Angles(0, 0, -math.rad(MoveData.leanRoll) * Movement.leanAlpha)
end

player.CharacterAdded:Connect(function()
	Movement.stance = "Stand"
	Movement.leanAlpha = 0
	Movement.vaulting = false
	Movement.camY = 0
	baseHip = nil
	sentStance, sentLean = nil, nil
end)

return Movement
