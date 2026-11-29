-- Draws bullets. The server sends spawn data once; this client simulates the
-- exact same bounces locally (BulletSim is deterministic), so bullets are smooth.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local BulletSim = require(Shared.BulletSim)
local ArenaClient = require(script.Parent.ArenaClient)

local Bullets = {}

local live: { [number]: { b: any, part: BasePart } } = {}
local folder: Folder

local function ownerColor(userId: number): Color3
	local p = Players:GetPlayerByUserId(userId)
	local char = p and p.Character
	local colorId = char and char:GetAttribute("ColorId")
	local item = Items.GetOr("Colors", colorId)
	if item.Rainbow then return Items.RainbowColor(userId % 7 / 7) end
	return item.Color
end

local function makePart(b, color: Color3): BasePart
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.one * b.radius * 2
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Position = Vector3.new(b.x, Config.BulletHeight, b.z)

	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(b.radius * 0.6, 0, 0)
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(-b.radius * 0.6, 0, 0)
	a1.Parent = p
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.12
	trail.Color = ColorSequence.new(color)
	trail.Transparency = NumberSequence.new(0.3, 1)
	trail.LightEmission = 0.6
	trail.FaceCamera = true
	trail.Parent = p

	p.Parent = folder
	return p
end

local function remove(id: number)
	local e = live[id]
	if e then
		e.part:Destroy()
		live[id] = nil
	end
end

local function hitEffect(x: number, z: number)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.one * 0.6
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 220, 120)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = false
	p.Position = Vector3.new(x, Config.BulletHeight, z)
	p.Parent = folder
	local tw = TweenService:Create(p, TweenInfo.new(0.25), { Size = Vector3.one * 4, Transparency = 1 })
	tw:Play()
	tw.Completed:Connect(function() p:Destroy() end)
end

function Bullets.Init(remotes: Folder)
	folder = Instance.new("Folder")
	folder.Name = "ClientBullets"
	folder.Parent = workspace

	remotes.BulletSpawned.OnClientEvent:Connect(function(list)
		for _, d in list do
			local b = BulletSim.fromData(d)
			live[b.id] = { b = b, part = makePart(b, ownerColor(b.owner)) }
		end
	end)

	remotes.BulletRemoved.OnClientEvent:Connect(function(ids)
		if ids == "all" then
			for id in live do remove(id) end
		else
			for _, id in ids do remove(id) end
		end
	end)

	remotes.Effect.OnClientEvent:Connect(function(kind, x, z)
		if kind == "hit" then hitEffect(x, z) end
	end)

	RunService.RenderStepped:Connect(function()
		local maze = ArenaClient.maze
		if not maze then return end
		local now = workspace:GetServerTimeNow()
		for id, e in live do
			local res = BulletSim.advance(maze, e.b, now)
			if res == "expired" then
				remove(id)
			else
				e.part.Position = Vector3.new(e.b.x, Config.BulletHeight, e.b.z)
			end
		end
	end)
end

return Bullets
