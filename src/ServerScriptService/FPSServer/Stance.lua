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

local function joints(char)
	local list = {}
	for _, m in char:GetDescendants() do
		if m:IsA("Motor6D") then
			list[m.Name] = m
			if m:GetAttribute("BaseC0") == nil then
				m:SetAttribute("BaseC0", m.C0)
			end
		end
	end
	return list
end

local function apply(char)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.RigType ~= Enum.HumanoidRigType.R15 then
		return -- R6 rigs only get the camera part of crouch, prone and lean
	end
	local stance = char:GetAttribute("Stance") or "Stand"
	local lean = char:GetAttribute("Lean") or 0
	local pose = POSES[stance] or POSES.Stand
	for name, m in joints(char) do
		local base = m:GetAttribute("BaseC0")
		local goal = base * (pose[name] or CFrame.identity)
		if name == "Waist" then
			goal = goal * CFrame.Angles(0, 0, -LEAN_WAIST * lean)
		end
		TweenService:Create(m, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { C0 = goal }):Play()
	end
end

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
