-- Win checks, ported from kydotL/muster (src/server/Round/WinConditions.luau, MIT).
-- Each takes the round state and returns (winner team index, reason), or nil while undecided. 0 = draw.
local WinConditions = {}

export type State = {
	teams: { { any } },
	alive: { [any]: boolean },
	scores: { number },
	timeLeft: number,
	target: number,
}

type Checker = (State) -> (number?, string?)

-- Highest score wins, a shared top score is a draw.
local function leader(scores: { number }, teamCount: number): number
	local best, bestIndex, tied = -math.huge, 0, false
	for i = 1, teamCount do
		local score = scores[i] or 0
		if score > best then
			best, bestIndex, tied = score, i, false
		elseif score == best then
			tied = true
		end
	end
	if tied then
		return 0
	end
	return bestIndex
end

local function timeUp(state: State): (number?, string?)
	local winner = leader(state.scores, #state.teams)
	if winner == 0 then
		return 0, "draw"
	end
	return winner, "time_up"
end

WinConditions.LastTeamStanding = function(state: State): (number?, string?)
	local standing, count = 0, 0
	for index, team in state.teams do
		for _, player in team do
			if state.alive[player] == true then
				standing = index
				count += 1
				break
			end
		end
	end
	if count == 1 then
		return standing, "last_team_standing"
	end
	if count == 0 then
		return 0, "draw"
	end
	return nil, nil
end :: Checker

WinConditions.ScoreTarget = function(state: State): (number?, string?)
	-- Teams that reach the target in the same step share the win as a draw, as `leader` does.
	local top, topIndex, tied = -math.huge, 0, false
	for i = 1, #state.teams do
		local score = state.scores[i] or 0
		if score >= state.target then
			if score > top then
				top, topIndex, tied = score, i, false
			elseif score == top then
				tied = true
			end
		end
	end
	if topIndex > 0 then
		if tied then
			return 0, "draw"
		end
		return topIndex, "score_target"
	end
	if state.timeLeft <= 0 then
		return timeUp(state)
	end
	return nil, nil
end :: Checker

WinConditions.MostKills = function(state: State): (number?, string?)
	if state.timeLeft <= 0 then
		return timeUp(state)
	end
	return nil, nil
end :: Checker

return WinConditions
