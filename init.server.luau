-- TANK BOUNCE - server entry point & round loop
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local DataService = require(script.DataService)
local Combat = require(script.Combat)
local Arena = require(script.Arena)

Players.CharacterAutoLoads = false

-- Remotes -----------------------------------------------------
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
for _, name in { "Fire", "BulletSpawned", "BulletRemoved", "Effect", "Notify", "KillFeed", "ProfileUpdated" } do
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
end
for _, name in { "GetProfile", "Shop" } do
	local r = Instance.new("RemoteFunction")
	r.Name = name
	r.Parent = remotes
end
remotes.Parent = ReplicatedStorage

DataService.Init(remotes)
Combat.Init(remotes)

-- Round loop --------------------------------------------------
local function setStatus(phase: string, text: string, endsAt: number?)
	ReplicatedStorage:SetAttribute("Phase", phase)
	ReplicatedStorage:SetAttribute("Status", text)
	ReplicatedStorage:SetAttribute("EndsAt", endsAt or 0)
end

local function readyPlayers(): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if DataService.Get(p) then table.insert(list, p) end
	end
	return list
end

local minPlayers = RunService:IsStudio() and 1 or Config.MinPlayers

-- start with an empty arena so the lobby has something to look at
Combat.SetArena(Arena.Build(2))

while true do
	-- wait for enough players
	while #readyPlayers() < minPlayers do
		setStatus("Waiting", ("Waiting for players (%d/%d)"):format(#readyPlayers(), minPlayers))
		task.wait(1)
	end

	-- intermission
	local cancelled = false
	local endsAt = workspace:GetServerTimeNow() + Config.IntermissionTime
	while workspace:GetServerTimeNow() < endsAt do
		if #readyPlayers() < minPlayers then
			cancelled = true
			break
		end
		setStatus("Intermission", "Next round starting", endsAt)
		task.wait(0.25)
	end

	if not cancelled then
		-- build arena + spawn everyone
		local players = readyPlayers()
		local maze, folder = Arena.Build(#players)
		Combat.SetArena(maze, folder)
		local spawns = Arena.SpawnPoints(maze, #players)
		for i, p in players do
			Combat.SpawnTank(p, spawns[i])
		end
		local participants = #players
		Combat.SetActive(true)

		local roundEnds = workspace:GetServerTimeNow() + Config.RoundTime
		setStatus("Round", "FIGHT!", roundEnds)
		local graceUntil = nil
		while true do
			task.wait(0.1)
			local alive = #Combat.Alive()
			local tnow = workspace:GetServerTimeNow()
			local over = (participants >= 2 and alive <= 1) or alive == 0
			if over and not graceUntil then
				graceUntil = tnow + Config.RoundEndGrace
			end
			if (graceUntil and tnow >= graceUntil) or tnow >= roundEnds then
				break
			end
			if not graceUntil then
				setStatus("Round", ("%d tanks left"):format(alive), roundEnds)
			end
		end
		Combat.SetActive(false)

		-- results
		local alive = Combat.Alive()
		local winnerText = "Draw!"
		for _, p in Combat.Participants() do
			DataService.AddCoins(p, Config.Rewards.Participation)
			DataService.AddStat(p, "Rounds", 1)
		end
		if #alive == 1 and participants >= 2 then
			local w = alive[1].player
			DataService.AddStat(w, "Wins", 1)
			local got = DataService.AddCoins(w, Config.Rewards.Win)
			remotes.Notify:FireClient(w, ("You won the round!  +%d coins"):format(got))
			winnerText = w.DisplayName .. " wins the round!"
		elseif participants < 2 then
			winnerText = "Practice round over"
		end
		setStatus("PostRound", winnerText, workspace:GetServerTimeNow() + Config.PostRoundTime)
		task.wait(Config.PostRoundTime)
		Combat.Clear()
		for _, p in Players:GetPlayers() do
			task.spawn(DataService.Save, p)
		end
	end
end
