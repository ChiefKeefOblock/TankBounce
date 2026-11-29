-- Builds the physical maze (floor + walls) from a seed and publishes the seed so
-- clients can regenerate the same wall segments for bullet prediction.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Maze = require(Shared.Maze)

local Arena = {}

local FLOOR_A = Color3.fromRGB(222, 216, 200)
local FLOOR_B = Color3.fromRGB(211, 205, 189)
local WALL_COLOR = Color3.fromRGB(46, 48, 59)

local version = 0
local folder: Folder? = nil

local function anchoredPart(props): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

-- a big dark ground plane under everything, built once
local function ensureGround()
	if workspace:FindFirstChild("Ground") then return end
	anchoredPart({
		Name = "Ground",
		Size = Vector3.new(2048, 2, 2048),
		CFrame = CFrame.new(0, -2, 0),
		Color = Color3.fromRGB(28, 30, 38),
		Parent = workspace,
	})
end

-- Size of the maze grows with the number of players
local function sizeFor(playerCount: number): (number, number)
	if playerCount <= 2 then return 10, 6 end
	if playerCount <= 4 then return 12, 7 end
	if playerCount <= 6 then return 14, 8 end
	return 16, 9
end

function Arena.Build(playerCount: number)
	ensureGround()
	if folder then folder:Destroy() end

	local cols, rows = sizeFor(playerCount)
	local cell = Config.CellSize
	local seed = math.random(1, 2 ^ 30)
	local extra = Config.ExtraWallRemovalMin + math.random() * (Config.ExtraWallRemovalMax - Config.ExtraWallRemovalMin)
	local maze = Maze.generate(seed, cols, rows, cell, extra)

	local f = Instance.new("Folder")
	f.Name = "Arena"

	-- checkerboard floor tiles
	for r = 1, rows do
		for c = 1, cols do
			local x, z = Maze.cellCenter(maze, r, c)
			anchoredPart({
				Name = "Floor",
				Size = Vector3.new(cell, 1, cell),
				CFrame = CFrame.new(x, -0.5, z),
				Color = ((r + c) % 2 == 0) and FLOOR_A or FLOOR_B,
				Parent = f,
			})
		end
	end

	-- walls: a box per segment plus round posts at the ends (matches the bullet physics exactly)
	local T, H = Config.WallThickness, Config.WallHeight
	local posts = {}
	for _, s in maze.segs do
		local len = math.max(math.abs(s.x2 - s.x1), math.abs(s.z2 - s.z1))
		local size = (s.z1 == s.z2) and Vector3.new(len, H, T) or Vector3.new(T, H, len)
		anchoredPart({
			Name = "Wall",
			Size = size,
			CFrame = CFrame.new((s.x1 + s.x2) / 2, H / 2, (s.z1 + s.z2) / 2),
			Color = WALL_COLOR,
			Parent = f,
		})
		posts[s.x1 .. "," .. s.z1] = Vector3.new(s.x1, H / 2, s.z1)
		posts[s.x2 .. "," .. s.z2] = Vector3.new(s.x2, H / 2, s.z2)
	end
	for _, pos in posts do
		anchoredPart({
			Name = "Post",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(H, T, T),
			CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2),
			Color = WALL_COLOR,
			Parent = f,
		})
	end

	f.Parent = workspace
	folder = f

	-- publish for clients (they rebuild the same maze from the seed)
	version += 1
	ReplicatedStorage:SetAttribute("ArenaSeed", seed)
	ReplicatedStorage:SetAttribute("ArenaCols", cols)
	ReplicatedStorage:SetAttribute("ArenaRows", rows)
	ReplicatedStorage:SetAttribute("ArenaCell", cell)
	ReplicatedStorage:SetAttribute("ArenaExtra", extra)
	ReplicatedStorage:SetAttribute("ArenaVersion", version)

	return maze, f
end

-- Picks `n` spawn cells spread as far apart as possible, each facing an open direction.
function Arena.SpawnPoints(maze, n: number): { CFrame }
	local chosen = {}
	local result = {}
	for i = 1, n do
		local bestR, bestC, bestScore = 1, 1, -1
		for _ = 1, 60 do
			local r, c = math.random(1, maze.rows), math.random(1, maze.cols)
			local score = math.huge
			for _, ch in chosen do
				score = math.min(score, math.abs(ch[1] - r) + math.abs(ch[2] - c))
			end
			if #chosen == 0 then score = 0 end
			if score > bestScore then bestR, bestC, bestScore = r, c, score end
		end
		table.insert(chosen, { bestR, bestC })
		local x, z = Maze.cellCenter(maze, bestR, bestC)
		local dirs = Maze.openDirections(maze, bestR, bestC)
		local d = dirs[math.random(1, math.max(1, #dirs))] or { 0, -1 }
		local pos = Vector3.new(x, 0, z)
		result[i] = CFrame.lookAt(pos, pos + Vector3.new(d[1], 0, d[2]))
	end
	return result
end

return Arena
