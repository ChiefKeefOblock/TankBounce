-- TANK BOUNCE - client entry point
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local remotes = ReplicatedStorage:WaitForChild("Remotes")

-- hide default Roblox UI we don't use
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end)
task.spawn(function()
	-- the reset button would just break your tank, so turn it off (SetCore can fail early, so retry)
	for _ = 1, 10 do
		if pcall(StarterGui.SetCore, StarterGui, "ResetButtonCallback", false) then break end
		task.wait(1)
	end
end)

local ArenaClient = require(script.ArenaClient)
local CameraController = require(script.CameraController)
local Controls = require(script.Controls)
local Bullets = require(script.Bullets)
local TankFx = require(script.TankFx)
local UI = require(script.UI)

ArenaClient.Init()
CameraController.Init()
Bullets.Init(remotes)
TankFx.Init()
UI.Init(remotes)
Controls.Init(remotes)
