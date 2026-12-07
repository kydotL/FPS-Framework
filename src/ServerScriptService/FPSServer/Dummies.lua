-- Target dummies: R6-style rigs that take damage, get knocked back, ragdoll and respawn.
-- Knockback and ragdolls follow JoltPhysics ideas on top of Roblox physics:
--   * hits apply an impulse at the hit point (Jolt's Body::AddImpulse at a position)
--   * ragdoll joints are swing-twist limited ball sockets (Jolt's SwingTwistConstraint)
--   * standing dummies are held home by a soft spring (AlignPosition), like a Jolt spring constraint
-- The walking dummy uses PathfindingService, Roblox's built-in Recast/Detour navmesh
-- (the same library as the recastnavigation repo), with Recast-style agent radius and height.
local PathfindingService = game:GetService("PathfindingService")
local TweenService = game:GetService("TweenService")

local Dummies = {}

local BODY = Color3.fromRGB(204, 170, 120)
local LIMB = Color3.fromRGB(176, 140, 96)
local HEAD = Color3.fromRGB(226, 196, 140)

local RESPAWN_TIME = 4 -- seconds (guess)
local DUMMY_HEALTH = 100

local function newPart(model, name, size, cf, color)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

local function joint(name, part0, part1, worldCF)
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = part0
	m.Part1 = part1
	m.C0 = part0.CFrame:ToObjectSpace(worldCF)
	m.C1 = part1.CFrame:ToObjectSpace(worldCF)
	m.Parent = part0
	return m
end

-- Builds a dummy standing at cf (feet on cf.Position, facing cf.LookVector).
function Dummies.build(cf)
	local model = Instance.new("Model")
	model.Name = "TargetDummy"
	local up = function(x, y, z)
		return cf * CFrame.new(x, y, z)
	end
	local hrp = newPart(model, "HumanoidRootPart", Vector3.new(2, 2, 1), up(0, 3, 0), BODY)
	hrp.Transparency = 1
	hrp.CanCollide = false
	local torso = newPart(model, "Torso", Vector3.new(2, 2, 1), up(0, 3, 0), BODY)
	local head = newPart(model, "Head", Vector3.new(2, 1, 1), up(0, 4.5, 0), HEAD)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Head
	mesh.Scale = Vector3.new(1.25, 1.25, 1.25)
	mesh.Parent = head
	local face = Instance.new("Decal")
	face.Name = "face"
	face.Texture = "rbxasset://textures/face.png"
	face.Parent = head
	local la = newPart(model, "Left Arm", Vector3.new(1, 2, 1), up(-1.5, 3, 0), LIMB)
	local ra = newPart(model, "Right Arm", Vector3.new(1, 2, 1), up(1.5, 3, 0), LIMB)
	local ll = newPart(model, "Left Leg", Vector3.new(1, 2, 1), up(-0.5, 1, 0), LIMB)
	local rl = newPart(model, "Right Leg", Vector3.new(1, 2, 1), up(0.5, 1, 0), LIMB)
	for _, p in { la, ra, ll, rl } do
		p.CanCollide = false
	end

	joint("RootJoint", hrp, torso, up(0, 3, 0))
	joint("Neck", torso, head, up(0, 4, 0))
	joint("Left Shoulder", torso, la, up(-1.5, 3.6, 0))
	joint("Right Shoulder", torso, ra, up(1.5, 3.6, 0))
	joint("Left Hip", torso, ll, up(-0.5, 2, 0))
	joint("Right Hip", torso, rl, up(0.5, 2, 0))

	-- Target rings on the chest (Roblox-style bullseye).
	local rings = {
		{ 1.5, Color3.fromRGB(245, 245, 245) },
		{ 1.1, Color3.fromRGB(220, 40, 40) },
		{ 0.7, Color3.fromRGB(245, 245, 245) },
		{ 0.3, Color3.fromRGB(220, 40, 40) },
	}
	for i, r in rings do
		local disc = newPart(model, "Target", Vector3.new(0.02 + i * 0.01, r[1], r[1]), torso.CFrame * CFrame.new(0, 0.05, -0.5) * CFrame.Angles(0, math.rad(90), 0), r[2])
		disc.Shape = Enum.PartType.Cylinder
		disc.CanCollide = false
		disc.Massless = true
		local w = Instance.new("WeldConstraint")
		w.Part0 = torso
		w.Part1 = disc
		w.Parent = disc
	end

	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R6
	hum.MaxHealth = DUMMY_HEALTH
	hum.Health = DUMMY_HEALTH
	hum.BreakJointsOnDeath = false
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.RequiresNeck = false
	hum.Parent = model

	-- Health bar
	local bb = Instance.new("BillboardGui")
	bb.Name = "HealthBar"
	bb.Size = UDim2.fromOffset(110, 26)
	bb.StudsOffset = Vector3.new(0, 2.2, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 400
	bb.Parent = head
	local back = Instance.new("Frame")
	back.Size = UDim2.new(1, 0, 0, 10)
	back.Position = UDim2.fromOffset(0, 14)
	back.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	back.BorderSizePixel = 0
	back.Parent = bb
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(80, 220, 90)
	fill.BorderSizePixel = 0
	fill.Parent = back
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.new(1, 0, 0, 14)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.Text = "Dummy  " .. DUMMY_HEALTH
	label.Parent = bb
	hum.HealthChanged:Connect(function(h)
		local f = math.clamp(h / hum.MaxHealth, 0, 1)
		fill.Size = UDim2.fromScale(f, 1)
		fill.BackgroundColor3 = Color3.fromRGB(255, 70, 60):Lerp(Color3.fromRGB(80, 220, 90), f)
		label.Text = "Dummy  " .. math.max(0, math.floor(h + 0.5))
	end)

	model.PrimaryPart = hrp
	return model
end

-- Soft spring that pulls a standing dummy back to its spot after knockback.
local function holdHome(model, homeCF)
	local hrp = model.HumanoidRootPart
	local a = Instance.new("Attachment")
	a.Name = "HomeAttachment"
	a.Parent = hrp
	local ap = Instance.new("AlignPosition")
	ap.Name = "HomeSpring"
	ap.Mode = Enum.PositionAlignmentMode.OneAttachment
	ap.Attachment0 = a
	ap.Position = homeCF.Position + Vector3.new(0, 3, 0)
	ap.MaxForce = 6000
	ap.Responsiveness = 10
	ap.Parent = hrp
	local ao = Instance.new("AlignOrientation")
	ao.Name = "HomeUpright"
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = a
	ao.CFrame = homeCF.Rotation
	ao.MaxTorque = 8000
	ao.Responsiveness = 12
	ao.Parent = hrp
end

-- Replaces the Motor6D joints with swing-twist limited ball sockets.
function Dummies.ragdoll(model)
	for _, d in model:GetDescendants() do
		if d:IsA("AlignPosition") or d:IsA("AlignOrientation") then
			d.Enabled = false
		end
	end
	for _, m in model:GetDescendants() do
		if m:IsA("Motor6D") then
			local a0 = Instance.new("Attachment")
			a0.CFrame = m.C0
			a0.Parent = m.Part0
			local a1 = Instance.new("Attachment")
			a1.CFrame = m.C1
			a1.Parent = m.Part1
			local bs = Instance.new("BallSocketConstraint")
			bs.Attachment0 = a0
			bs.Attachment1 = a1
			bs.LimitsEnabled = true
			bs.TwistLimitsEnabled = true
			local isNeck = m.Name == "Neck"
			local isRoot = m.Name == "RootJoint"
			bs.UpperAngle = isNeck and 30 or (isRoot and 5 or 70)
			bs.TwistLowerAngle = isNeck and -30 or -25
			bs.TwistUpperAngle = isNeck and 30 or 25
			bs.Parent = m.Part0
			m.Enabled = false
		end
	end
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" and p.Name ~= "Target" then
			p.CanCollide = true
		end
	end
	model.HumanoidRootPart.CanCollide = false
end

local function serverOwn(model)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p:CanSetNetworkOwnership() then
			p:SetNetworkOwner(nil)
		end
	end
end

local function walk(model, a, b)
	local hum = model:FindFirstChildOfClass("Humanoid")
	hum.WalkSpeed = 8
	local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = false, WaypointSpacing = 4 })
	task.spawn(function()
		local target = b
		while model.Parent and hum.Health > 0 do
			local ok = pcall(function()
				path:ComputeAsync(model.HumanoidRootPart.Position, target)
			end)
			if ok and path.Status == Enum.PathStatus.Success then
				for _, wp in path:GetWaypoints() do
					if hum.Health <= 0 or not model.Parent then
						return
					end
					hum:MoveTo(wp.Position)
					local reached = false
					local conn = hum.MoveToFinished:Connect(function()
						reached = true
					end)
					local t0 = os.clock()
					while not reached and os.clock() - t0 < 3 and hum.Health > 0 do
						task.wait(0.1)
					end
					conn:Disconnect()
				end
			else
				task.wait(1)
			end
			target = (target == b) and a or b
			task.wait(0.5)
		end
	end)
end

-- Spawns a dummy on a spot part and handles its death and respawn.
function Dummies.spawn(spot, parent)
	local homeCF = CFrame.new(spot.Position + Vector3.new(0, 0.1, 0)) -- faces -Z by default; turn to face the firing line
	homeCF = homeCF * CFrame.Angles(0, math.pi, 0)
	local model = Dummies.build(homeCF)
	local gen = parent:GetAttribute("Gen")
	model.Parent = parent
	serverOwn(model)
	local isWalker = spot:GetAttribute("Walker")
	if isWalker then
		walk(model, spot.Position + Vector3.new(0, 0, 0), spot.Position + Vector3.new(50, 0, 0))
	else
		holdHome(model, homeCF)
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	-- Died can fire more than once while a ragdoll settles, so react only to the first one.
	hum.Died:Once(function()
		Dummies.ragdoll(model)
		serverOwn(model)
		-- The killing shot's push, set by the server before it applied damage.
		local impulse = model:GetAttribute("LastHitImpulse")
		local partName = model:GetAttribute("LastHitPart")
		local hitPos = model:GetAttribute("LastHitPos")
		if impulse then
			local target = model:FindFirstChild(partName or "Torso") or model:FindFirstChild("Torso")
			if target and target:IsA("BasePart") then
				target:ApplyImpulseAtPosition(impulse * target.AssemblyMass, hitPos or target.Position)
			end
		end
		task.wait(RESPAWN_TIME)
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				TweenService:Create(p, TweenInfo.new(0.5), { Transparency = 1 }):Play()
			elseif p:IsA("Decal") then
				p.Transparency = 1
			end
		end
		task.wait(0.6)
		model:Destroy()
		-- Only respawn if the map this dummy belongs to is still loaded.
		if parent:GetAttribute("Gen") == gen and spot:IsDescendantOf(workspace) then
			Dummies.spawn(spot, parent)
		end
	end)
	return model
end

return Dummies
