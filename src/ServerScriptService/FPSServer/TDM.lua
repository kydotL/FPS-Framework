-- 3v3 team deathmatch for maps whose MapData says mode = "TDM".
--
-- Round flow, team balancing and the win check come from kydotL/muster (TeamBalance.lua and
-- WinConditions.lua are ported from it). muster's own lobby, map vote and map loader are left
-- out: here the M menu picks the map and a round starts as soon as a TDM map loads.
--
-- State is published as workspace attributes for the HUD (TDMHud.client.lua):
--   TDM_State ("Playing" / "Results" / nil), TDM_Score1, TDM_Score2, TDM_Target,
--   TDM_EndsAt (server time), TDM_Winner (team index, 0 = draw).
local Players = game:GetService("Players")
local Teams = game:GetService("Teams")

local TeamBalance = require(script.Parent.TeamBalance)
local WinConditions = require(script.Parent.WinConditions)

local TDM = {}

-- Guesses, to tune after real 3v3 games.
TDM.Config = {
	scoreTarget = 30, -- kills to win
	roundSeconds = 8 * 60,
	resultsSeconds = 8,
	respawnSeconds = 3,
	teams = {
		{ name = "Red", color = BrickColor.new("Bright red") },
		{ name = "Blue", color = BrickColor.new("Bright blue") },
	},
}

local active = false
local gen = 0
local teamObjs = {}
local scores = { 0, 0 }
local defaultRespawn = Players.RespawnTime
local onRoundStart = nil

local function now()
	return workspace:GetServerTimeNow()
end

local function publish(stateName)
	workspace:SetAttribute("TDM_State", stateName)
	workspace:SetAttribute("TDM_Score1", scores[1])
	workspace:SetAttribute("TDM_Score2", scores[2])
end

local function ensureTeams()
	for i, t in TDM.Config.teams do
		local obj = Teams:FindFirstChild(t.name)
		if not obj then
			obj = Instance.new("Team")
			obj.Name = t.name
			obj.TeamColor = t.color
			obj.AutoAssignable = false
			obj.Parent = Teams
		end
		teamObjs[i] = obj
	end
end

local function teamIndex(player)
	for i, obj in teamObjs do
		if player.Team == obj then
			return i
		end
	end
	return nil
end

local function roster()
	local r = {}
	for i, obj in teamObjs do
		r[i] = obj:GetPlayers()
	end
	return r
end

local function assignAll()
	local list = Players:GetPlayers()
	table.sort(list, function(a, b)
		return a.UserId < b.UserId
	end)
	local split = TeamBalance.balance(list, #teamObjs, math.floor(now() * 1000))
	for i, members in split do
		for _, p in members do
			p.Neutral = false
			p.Team = teamObjs[i]
		end
	end
end

local function assignLate(player)
	local idx = TeamBalance.smallest(roster())
	player.Neutral = false
	player.Team = teamObjs[idx]
end

local function respawnAll()
	for _, p in Players:GetPlayers() do
		task.spawn(function()
			p:LoadCharacter()
		end)
	end
end

local function startRound(respawn)
	gen += 1
	local myGen = gen
	scores = { 0, 0 }
	for _, p in Players:GetPlayers() do
		p:SetAttribute("TDM_Kills", 0)
	end
	assignAll()
	workspace:SetAttribute("TDM_Target", TDM.Config.scoreTarget)
	workspace:SetAttribute("TDM_EndsAt", now() + TDM.Config.roundSeconds)
	workspace:SetAttribute("TDM_Winner", nil)
	publish("Playing")
	if onRoundStart then
		onRoundStart()
	end
	if respawn then
		respawnAll()
	end
	task.spawn(function()
		while active and gen == myGen do
			local state = {
				teams = roster(),
				alive = {},
				scores = scores,
				timeLeft = workspace:GetAttribute("TDM_EndsAt") - now(),
				target = TDM.Config.scoreTarget,
			}
			local winner = WinConditions.ScoreTarget(state)
			if winner then
				workspace:SetAttribute("TDM_Winner", winner)
				publish("Results")
				task.wait(TDM.Config.resultsSeconds)
				if active and gen == myGen then
					startRound(true)
				end
				return
			end
			task.wait(0.25)
		end
	end)
end

-- Starts TDM (called by MapManager when a TDM map loads). Players are respawned by MapManager.
function TDM.start(opts)
	ensureTeams()
	onRoundStart = opts and opts.onRoundStart
	active = true
	Players.RespawnTime = TDM.Config.respawnSeconds
	startRound(false)
end

function TDM.stop()
	if not active then
		return
	end
	active = false
	gen += 1
	Players.RespawnTime = defaultRespawn
	for _, p in Players:GetPlayers() do
		p.Team = nil
		p.Neutral = true
	end
	for _, attr in { "TDM_State", "TDM_Score1", "TDM_Score2", "TDM_Target", "TDM_EndsAt", "TDM_Winner" } do
		workspace:SetAttribute(attr, nil)
	end
end

function TDM.active()
	return active
end

-- False when TDM is on and both players are on the same team (no friendly fire).
function TDM.canDamage(shooter, victimPlayer)
	if not active or not victimPlayer or not shooter then
		return true
	end
	return shooter.Team == nil or shooter.Team ~= victimPlayer.Team
end

-- Call once per kill. Only kills of enemy players score, and only while a round is playing.
function TDM.onKill(killer, victimCharacter)
	if not active or workspace:GetAttribute("TDM_State") ~= "Playing" or not killer then
		return
	end
	local victim = Players:GetPlayerFromCharacter(victimCharacter)
	if not victim or victim == killer then
		return
	end
	local k = teamIndex(killer)
	if k and k ~= teamIndex(victim) then
		scores[k] += 1
		killer:SetAttribute("TDM_Kills", (killer:GetAttribute("TDM_Kills") or 0) + 1)
		publish("Playing")
	end
end

-- Team-mates' names show through walls, enemies' don't.
local function onCharacter(char)
	local hum = char:WaitForChild("Humanoid", 5)
	if hum then
		hum.NameOcclusion = Enum.NameOcclusion.EnemyOcclusion
	end
end

local function onPlayer(player)
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	if active then
		assignLate(player)
	end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do
	task.spawn(onPlayer, p)
end

return TDM
