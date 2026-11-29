--!strict
-- ============================================================
--  TANK BOUNCE - main settings
--  Edit the numbers here to tune the game.
-- ============================================================
local Config = {}

-- Round flow
Config.MinPlayers = 2            -- players needed to start a round (Studio playtests allow 1 for solo practice)
Config.IntermissionTime = 8      -- seconds between rounds
Config.RoundTime = 150           -- max round length (seconds) before it's called a draw
Config.RoundEndGrace = 2         -- after only one tank is left, wait this long (late bullets can still cause a draw!)
Config.PostRoundTime = 4

-- Arena (procedural maze)
Config.CellSize = 12             -- studs per maze cell
Config.WallThickness = 1
Config.WallHeight = 4
Config.ExtraWallRemovalMin = 0.08 -- fraction of extra walls knocked out to create loops
Config.ExtraWallRemovalMax = 0.20
Config.BulletHeight = 1.6        -- height bullets fly at

-- Rewards (coins)
Config.Rewards = {
	Kill = 15,
	Win = 30,
	Participation = 5,
}
Config.VipCoinMultiplier = 2
Config.StartingCoins = 50

-- ============================================================
--  ROBUX PURCHASES
--  1. Publish the game (File > Publish to Roblox)
--  2. On create.roblox.com > your game > Monetization:
--       - Passes:              create "VIP" and paste its ID below
--       - Developer Products:  create one per coin pack, paste IDs below
--  Anything left at 0 is simply hidden in the shop.
-- ============================================================
Config.VipGamepassId = 0
Config.CoinPacks = {
	{ ProductId = 0, Coins = 500, Name = "Pouch of Coins" },
	{ ProductId = 0, Coins = 1500, Name = "Bag of Coins" },
	{ ProductId = 0, Coins = 5000, Name = "Chest of Coins" },
}

Config.DataStoreName = "TankBounce_v1"

return Config
