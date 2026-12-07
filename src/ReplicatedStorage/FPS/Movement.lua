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

	-- 1. Is there something in front of the shins or knees? (Two heights, so a kerb or a
	-- footing at the base doesn't hide the wall face.)
	local hit = nil
	for _, h in { 1.4, 0.9, 2.0 } do
		local probeStart = Vector3.new(root.Position.X, feetY + h, root.Position.Z)
		local r = workspace:Spherecast(probeStart, 0.45, fwd * MoveData.vaultReach, params)
		if r and math.abs(r.Normal.Y) < 0.5 then
			hit = r
			break
		end
	end
	if not hit then
		return false
	end

	-- 2. Find its top: the highest point across its first stud and a half (sandbags on a barrier count).
	local over = hit.Position + fwd * 0.3
	local topY = nil
	for k = 0, 6 do
		local p = over + fwd * (k * 0.25)
		-- a body-wide box swept down, so gaps between sandbags don't hide the top
		local r = workspace:Blockcast(
			CFrame.lookAt(Vector3.new(p.X, feetY + MoveData.vaultMax + 1.5, p.Z), Vector3.new(p.X, feetY + MoveData.vaultMax + 1.5, p.Z) + fwd),
			Vector3.new(1.4, 0.1, 0.2),
			Vector3.new(0, -(MoveData.vaultMax + 1.5), 0),
			params
		)
		if r and r.Position.Y - feetY > 0.3 then
			topY = math.max(topY or -math.huge, r.Position.Y)
		end
	end
	if not topY then
		return false
	end
	local height = topY - feetY
	if height < MoveData.vaultMin or height > MoveData.vaultMax then
		return false
	end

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

---------------------------------------------------------------- Source-style movement (from Evostrike)
-- Evostrike drives its own collider. Here the Humanoid stays in charge of collisions, steps,
-- jumping and vaulting; this only decides the horizontal velocity each frame with Source's
-- friction and acceleration rules, then asks the Humanoid to walk at exactly that velocity.
-- Input comes from the keys directly (newer places run Roblox's default controls inside the
-- engine, with no PlayerModule to ask), plus a gamepad's left stick.
local function moveInput()
	if UserInputService:GetFocusedTextBox() then
		return Vector3.zero
	end
	local function down(a, b)
		return (UserInputService:IsKeyDown(a) or UserInputService:IsKeyDown(b)) and 1 or 0
	end
	local x = down(Enum.KeyCode.D, Enum.KeyCode.Right) - down(Enum.KeyCode.A, Enum.KeyCode.Left)
	local z = down(Enum.KeyCode.S, Enum.KeyCode.Down) - down(Enum.KeyCode.W, Enum.KeyCode.Up)
	local v = Vector3.new(x, 0, z)
	if v.Magnitude < 0.05 then
		for _, st in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			if st.KeyCode == Enum.KeyCode.Thumbstick1 and st.Position.Magnitude > 0.2 then
				v = Vector3.new(st.Position.X, 0, -st.Position.Y)
			end
		end
	end
	return v.Magnitude > 1 and v.Unit or v
end

local vel = Vector3.zero
local wasAir = false
local landedAt = -math.huge

local function wishDirection(hum)
	local mv = moveInput()
	if mv.Magnitude < 0.05 then
		return Vector3.zero, 0
	end
	local look = workspace.CurrentCamera.CFrame.LookVector
	local fwd = Vector3.new(look.X, 0, look.Z)
	if fwd.Magnitude < 0.01 then
		return Vector3.zero, 0
	end
	fwd = fwd.Unit
	local right = fwd:Cross(Vector3.yAxis)
	local dir = right * mv.X - fwd * mv.Z
	local amount = math.min(dir.Magnitude, 1)
	return dir.Unit, amount
end

local function accelerate(wishDir, wishSpeed, accel, dt)
	local current = vel:Dot(wishDir)
	local add = wishSpeed - current
	if add <= 0 then
		return
	end
	vel += wishDir * math.min(accel * dt * wishSpeed, add)
end

local function friction(dt, mult)
	local speed = vel.Magnitude
	if speed < 0.05 then
		vel = Vector3.zero
		return
	end
	local control = math.max(speed, MoveData.stopSpeed)
	local newSpeed = math.max(speed - control * MoveData.friction * dt * mult, 0)
	vel *= newSpeed / speed
end

-- Roblox's Humanoid floats on a hip spring and its floor sensor reaches past the body, so near
-- the top of even a small jump it finds the top of a waist-high wall and stands you on it.
-- While you are in the air, anything too tall to jump onto (its top above where you took off
-- plus the jump height) pushes you away and you can't move into it. Walls and cover need a
-- vault; small things you can still jump onto. On the ground nothing changes, so stairs work.
local groundY = nil
local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Exclude
local jumpedAt = -math.huge
local function keepOffTallLedges(char, hum, root, feetY, air)
	if hum.Jump or hum:GetState() == Enum.HumanoidStateType.Jumping then
		jumpedAt = os.clock()
	end
	if not air or not groundY or Movement.vaulting or os.clock() - jumpedAt > 1.2 then
		groundY = feetY
		return
	end
	local keep = MoveData.ledgeKeepAway
	local bottom = groundY + MoveData.jumpHeight + MoveData.jumpClearance
	local top = bottom + 3
	local centre = Vector3.new(root.Position.X, (bottom + top) / 2, root.Position.Z)
	overlapParams.FilterDescendantsInstances = { char, workspace.CurrentCamera }
	local box = CFrame.new(centre) * root.CFrame.Rotation
	local parts = workspace:GetPartBoundsInBox(box, Vector3.new(keep * 2 + 0.5, top - bottom, keep * 2 + 0.5), overlapParams)
	for _, part in parts do
		if part.CanCollide then
			-- nearest point of the part to us, flattened
			local lp = part.CFrame:PointToObjectSpace(root.Position)
			local h = part.Size / 2
			local cp = part.CFrame:PointToWorldSpace(Vector3.new(math.clamp(lp.X, -h.X, h.X), math.clamp(lp.Y, -h.Y, h.Y), math.clamp(lp.Z, -h.Z, h.Z)))
			local d = (root.Position - cp) * Vector3.new(1, 0, 1)
			local dist = d.Magnitude
			if dist > 0.01 and dist < keep then
				local n = d / dist
				local into = vel:Dot(n)
				if into < 0 then
					vel -= n * into
				end
				vel += n * (keep - dist) * 12
			end
		end
	end
end

-- Speed you would move at right now (studs/s, horizontal). Used for the gun's movement inaccuracy.
function Movement.speed()
	return vel.Magnitude
end

-- Called every frame from the FPS client with the top speed allowed right now
-- (gun weight, sprint, aiming and stance already applied).
function Movement.drive(dt, maxSpeed)
	local char, hum, root = character()
	if not char then
		vel = Vector3.zero
		return
	end
	-- In the air = feet more than a little above the ground. (FloorMaterial and the Humanoid's
	-- state both report "on the ground" during most of a low jump, so ask a raycast instead.)
	local legs = hum.HipHeight + root.Size.Y / 2
	local down = workspace:Raycast(root.Position, Vector3.new(0, -(legs + 2), 0), castParams(char))
	local inAir = not down or (root.Position.Y - down.Position.Y) - legs > 0.2
	Movement.airborne = inAir
	local feetY = root.Position.Y - legs
	if Movement.vaulting then
		local v = root.AssemblyLinearVelocity
		vel = Vector3.new(v.X, 0, v.Z)
		return
	end
	dt = math.min(dt, 1 / 20)
	-- If something stopped us (a wall) or pushed us (a vault ending), take the real velocity.
	-- Small gaps are just the Humanoid catching up, so they are ignored.
	local actual = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	if (vel - actual).Magnitude > 4 and (actual.Magnitude < vel.Magnitude * 0.5 or actual.Magnitude > vel.Magnitude + 4) then
		vel = actual
	end

	local air = inAir
	local now = os.clock()
	if wasAir and not air then
		landedAt = now
	end
	wasAir = air
	if now - landedAt < MoveData.landSlowTime then
		maxSpeed *= MoveData.landSpeedMult
	end

	local wishDir, amount = wishDirection(hum)
	if not air then
		friction(dt, 1)
		if amount > 0 then
			accelerate(wishDir, maxSpeed * amount, MoveData.groundAccelerate, dt)
		end
		if vel.Magnitude > maxSpeed then
			vel = vel.Unit * maxSpeed
		end
	else
		if amount > 0 then
			accelerate(wishDir, math.min(maxSpeed, MoveData.airWishSpeed) * amount, MoveData.airAccelerate, dt)
		end
		if vel.Magnitude > MoveData.airMaxSpeed then
			vel = vel.Unit * MoveData.airMaxSpeed
		end
	end

	keepOffTallLedges(char, hum, root, feetY, air)

	local speed = vel.Magnitude
	if speed < 0.05 then
		hum.WalkSpeed = 0
		hum:Move(Vector3.zero, false)
	else
		hum.WalkSpeed = speed
		hum:Move(vel / speed, false)
	end
end

player.CharacterAdded:Connect(function(char)
	vel = Vector3.zero
	wasAir = false
	task.spawn(function()
		local hum = char:WaitForChild("Humanoid", 10)
		if hum then
			hum.UseJumpPower = false
			hum.JumpHeight = MoveData.jumpHeight
		end
	end)
	Movement.stance = "Stand"
	Movement.leanAlpha = 0
	Movement.vaulting = false
	Movement.camY = 0
	baseHip = nil
	sentStance, sentLean = nil, nil
end)

return Movement
