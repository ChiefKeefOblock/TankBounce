-- Rebuilds the same maze the server built (from the published seed),
-- so this client can predict bullet bounces locally.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Maze = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Maze"))

local ArenaClient = {}
ArenaClient.maze = nil

local function rebuild()
	local seed = ReplicatedStorage:GetAttribute("ArenaSeed")
	if not seed then return end
	ArenaClient.maze = Maze.generate(
		seed,
		ReplicatedStorage:GetAttribute("ArenaCols"),
		ReplicatedStorage:GetAttribute("ArenaRows"),
		ReplicatedStorage:GetAttribute("ArenaCell"),
		ReplicatedStorage:GetAttribute("ArenaExtra")
	)
end

function ArenaClient.Init()
	ReplicatedStorage:GetAttributeChangedSignal("ArenaVersion"):Connect(rebuild)
	rebuild()
end

-- arena size in studs (with defaults before the first arena exists)
function ArenaClient.Size(): (number, number)
	local cols = ReplicatedStorage:GetAttribute("ArenaCols") or 10
	local rows = ReplicatedStorage:GetAttribute("ArenaRows") or 6
	local cell = ReplicatedStorage:GetAttribute("ArenaCell") or 12
	return cols * cell, rows * cell
end

return ArenaClient
