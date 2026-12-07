-- Team balancing, ported from kydotL/muster (src/server/Round/Teams.luau, MIT).
-- Seeded shuffle, then deal round-robin so team sizes never differ by more than one.
local Teams = {}

local function nextRandom(state: number): number
	local x = state
	x = bit32.bxor(x, bit32.lshift(x, 13))
	x = bit32.bxor(x, bit32.rshift(x, 17))
	x = bit32.bxor(x, bit32.lshift(x, 5))
	return x
end

function Teams.balance(players: { any }, teamCount: number, seed: number): { { any } }
	assert(teamCount >= 1, "teamCount must be at least 1")
	local state = bit32.band(math.floor(seed), 0xFFFFFFFF)
	if state == 0 then
		state = 0x9E3779B9
	end
	local shuffled = table.clone(players)
	for i = #shuffled, 2, -1 do
		state = nextRandom(state)
		local j = state % i + 1
		shuffled[i], shuffled[j] = shuffled[j], shuffled[i]
	end
	local teams: { { any } } = {}
	for t = 1, teamCount do
		teams[t] = {}
	end
	for i, player in shuffled do
		table.insert(teams[(i - 1) % teamCount + 1], player)
	end
	return teams
end

function Teams.smallest(teams: { { any } }): number
	local best = 1
	for i = 2, #teams do
		if #teams[i] < #teams[best] then
			best = i
		end
	end
	return best
end

return Teams
