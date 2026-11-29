-- Client-side tank visuals: rainbow paint animation and Phantom cloaking.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Items)
local TankBuilder = require(Shared.TankBuilder)

local TankFx = {}
local localPlayer = Players.LocalPlayer

function TankFx.Init()
	RunService.RenderStepped:Connect(function()
		for _, p in Players:GetPlayers() do
			local char = p.Character
			if char and char.Parent then
				-- rainbow skin
				local colorItem = Items.Get("Colors", char:GetAttribute("ColorId"))
				if colorItem and colorItem.Rainbow then
					TankBuilder.paint(char, colorItem.Id, char:GetAttribute("MaterialId"), Items.RainbowColor(p.UserId % 7 / 7))
				end
				-- cloak: enemies almost can't see you, you see yourself as a ghost
				local cloaked = char:GetAttribute("Cloaked") == true
				local mod = 0
				if cloaked then
					mod = (p == localPlayer) and 0.6 or 0.97
				end
				for _, d in char:GetDescendants() do
					if d:IsA("BasePart") then
						d.LocalTransparencyModifier = mod
					elseif d:IsA("BillboardGui") then
						d.Enabled = not (cloaked and p ~= localPlayer)
					end
				end
			end
		end
	end)
end

return TankFx
