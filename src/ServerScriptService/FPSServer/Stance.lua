-- Server side of crouch, prone and lean. The client lowers its own body (hip height) and moves its
-- camera; the server bends the joints so every player, and the server's own hit checks, see the
-- same pose. Joint angles are first guesses, tuned by eye in Studio.
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local TweenService = game:GetService("TweenService")

local Stance = {}

local BODY_GROUP = "FPSBody"
local VALID = { Stand = true, Crouch = true, Prone = true }

-- R15 poses: joint -> CFrame applied on top of the joint's original C0.
local POSES = {
	Stand = {},
	Crouch = {
		Root = CFrame.Angles(math.rad(-12), 0, 0),
		LeftHip = CFrame.Angles(math.rad(75), 0, 0),
		RightHip = CFrame.Angles(math.rad(75), 0, 0),
		LeftKnee = CFrame.Angles(math.rad(-95), 0, 0),
		RightKnee = CFrame.Angles(math.rad(-95), 0, 0),
	},
	Prone = {
		Root = CFrame.new(0, -0.55, 0.6) * CFrame.Angles(math.rad(-88), 0, 0),
		Neck = CFrame.Angles(math.rad(70), 0, 0),
		LeftShoulder = CFrame.Angles(math.rad(150), 0, 0),
		RightShoulder = CFrame.Angles(math.rad(150), 0, 0),
	},
}
local LEAN_WAIST = math.rad(22)

local function setupCollisions()
	pcall(function()
		PhysicsService:RegisterCollisionGroup(BODY_GROUP)
	end)
	-- Limbs and torso don't collide with the world, so a bent or lying body can't snag on things.
	-- The HumanoidRootPart still collides, so movement works as before.
	PhysicsService:CollisionGroupSetCollidable(BODY_GROUP, "Default", false)
	PhysicsService:CollisionGroupSetCollidable(BODY_GROUP, BODY_GROUP, false)
end

-- Joints by name. Classic rigs use Motor6D (pose through C0); newer avatars use
-- AnimationConstraint (pose through its parent-side attachment, Attachment0).
local function joints(char)
	local list = {}
	for _, j in char:GetDescendants() do
		if j:IsA("Motor6D") then
			if j:GetAttribute("BaseC0") == nil then
				j:SetAttribute("BaseC0", j.C0)
			end
			list[j.Name] = j
		elseif j:IsA("AnimationConstraint") and j.Attachment0 then
			local a = j.Attachment0
			if a:GetAttribute("BaseCF") == nil then
				a:SetAttribute("BaseCF", a.CFrame)
			end
			list[j.Name] = j
		end
	end
	return list
end

local TWEEN = TweenInfo.new(0.18, Enum.EasingStyle.Quad)

local function setPose(j, offset)
	if j:IsA("Motor6D") then
		TweenService:Create(j, TWEEN, { C0 = j:GetAttribute("BaseC0") * offset }):Play()
	else
		local a = j.Attachment0
		TweenService:Create(a, TWEEN, { CFrame = a:GetAttribute("BaseCF") * offset }):Play()
	end
end

-- Poses a character (players, or a test rig) for a stance and lean.
function Stance.apply(char)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.RigType ~= Enum.HumanoidRigType.R15 then
		return -- R6 rigs only get the camera part of crouch, prone and lean
	end
	local stance = char:GetAttribute("Stance") or "Stand"
	local lean = char:GetAttribute("Lean") or 0
	local pose = POSES[stance] or POSES.Stand
	for name, j in joints(char) do
		local offset = pose[name] or CFrame.identity
		if name == "Waist" then
			offset = offset * CFrame.Angles(0, 0, -LEAN_WAIST * lean)
		end
		setPose(j, offset)
	end
end
local apply = Stance.apply

function Stance.init(remote)
	setupCollisions()
	local last = {}
	remote.OnServerEvent:Connect(function(player, stance, lean)
		local char = player.Character
		if not char or not VALID[stance] or type(lean) ~= "number" or lean ~= lean then
			return
		end
		lean = math.clamp(math.floor(lean * 4 + 0.5) / 4, -1, 1)
		local now = os.clock()
		if last[player] and now - last[player] < 0.03 then
			return
		end
		last[player] = now
		if char:GetAttribute("Stance") == stance and char:GetAttribute("Lean") == lean then
			return
		end
		char:SetAttribute("Stance", stance)
		char:SetAttribute("Lean", lean)
		apply(char)
	end)
	local function onCharacter(char)
		char:SetAttribute("Stance", "Stand")
		char:SetAttribute("Lean", 0)
		local function group(p)
			if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
				p.CollisionGroup = BODY_GROUP
			end
		end
		for _, p in char:GetDescendants() do
			group(p)
		end
		char.DescendantAdded:Connect(group)
	end
	local function onPlayer(player)
		player.CharacterAdded:Connect(onCharacter)
		if player.Character then
			onCharacter(player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		last[p] = nil
	end)
end

return Stance
