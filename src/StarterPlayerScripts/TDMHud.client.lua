-- Team deathmatch HUD: team scores, round timer, your team and kills, and the round result.
-- Reads the workspace attributes TDM.lua publishes; hidden when no TDM round is running.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "TDMHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local TEAM_COLORS = { Color3.fromRGB(220, 70, 60), Color3.fromRGB(70, 130, 230) }
local TEAM_NAMES = { "RED", "BLUE" }

local function new(class, props, parent)
	local i = Instance.new(class)
	for k, v in props do
		i[k] = v
	end
	i.Parent = parent
	return i
end

local bar = new("Frame", {
	Name = "ScoreBar", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 62),
	Size = UDim2.fromOffset(300, 44), BackgroundColor3 = Color3.fromRGB(16, 16, 20), BackgroundTransparency = 0.25, Visible = false,
}, gui)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, bar)

local function scoreBox(i, x)
	local f = new("Frame", {
		Size = UDim2.fromOffset(92, 36), Position = UDim2.fromOffset(x, 4), BackgroundColor3 = TEAM_COLORS[i], BackgroundTransparency = 0.1,
	}, bar)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, f)
	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 12), Position = UDim2.fromOffset(0, 2), BackgroundTransparency = 1, Font = Enum.Font.GothamBold,
		TextSize = 11, TextColor3 = Color3.new(1, 1, 1), Text = TEAM_NAMES[i],
	}, f)
	return new("TextLabel", {
		Name = "Score", Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 13), BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack, TextSize = 22, TextColor3 = Color3.new(1, 1, 1), Text = "0",
	}, f)
end
local score1 = scoreBox(1, 4)
local score2 = scoreBox(2, 204)
local timer = new("TextLabel", {
	Size = UDim2.fromOffset(104, 24), Position = UDim2.fromOffset(98, 4), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack,
	TextSize = 22, TextColor3 = Color3.new(1, 1, 1), Text = "8:00",
}, bar)
local target = new("TextLabel", {
	Size = UDim2.fromOffset(104, 14), Position = UDim2.fromOffset(98, 27), BackgroundTransparency = 1, Font = Enum.Font.Gotham,
	TextSize = 11, TextColor3 = Color3.fromRGB(210, 210, 210), Text = "first to 30",
}, bar)
local you = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 110), Size = UDim2.fromOffset(300, 18),
	BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 14, TextStrokeTransparency = 0.5,
	TextColor3 = Color3.new(1, 1, 1), Text = "", Visible = false,
}, gui)
local banner = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.32), Size = UDim2.fromOffset(600, 70),
	BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextSize = 54, TextStrokeTransparency = 0.3,
	TextColor3 = Color3.new(1, 1, 1), Text = "", Visible = false,
}, gui)

local function teamIndex()
	if not player.Team then
		return nil
	end
	for i, n in { "Red", "Blue" } do
		if player.Team.Name == n then
			return i
		end
	end
	return nil
end

RunService.RenderStepped:Connect(function()
	local state = workspace:GetAttribute("TDM_State")
	bar.Visible = state ~= nil
	you.Visible = state ~= nil
	if not state then
		banner.Visible = false
		return
	end
	score1.Text = tostring(workspace:GetAttribute("TDM_Score1") or 0)
	score2.Text = tostring(workspace:GetAttribute("TDM_Score2") or 0)
	target.Text = "first to " .. tostring(workspace:GetAttribute("TDM_Target") or "?")
	local left = math.max(0, (workspace:GetAttribute("TDM_EndsAt") or 0) - workspace:GetServerTimeNow())
	timer.Text = string.format("%d:%02d", left // 60, math.floor(left % 60))
	local t = teamIndex()
	you.Text = t and string.format("You: %s  ·  %d kills", TEAM_NAMES[t], player:GetAttribute("TDM_Kills") or 0) or ""
	you.TextColor3 = t and TEAM_COLORS[t]:Lerp(Color3.new(1, 1, 1), 0.35) or Color3.new(1, 1, 1)
	if state == "Results" then
		local w = workspace:GetAttribute("TDM_Winner")
		banner.Visible = true
		if w == 0 then
			banner.Text = "DRAW"
			banner.TextColor3 = Color3.new(1, 1, 1)
		elseif w then
			banner.Text = TEAM_NAMES[w] .. " WINS" .. (w == t and "!" or "")
			banner.TextColor3 = TEAM_COLORS[w]
		end
		timer.Text = "--:--"
	else
		banner.Visible = false
	end
end)
