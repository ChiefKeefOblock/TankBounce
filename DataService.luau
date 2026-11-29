-- Player profiles: coins, owned items, equipped loadout, stats.
-- Saved with DataStoreService. Also handles shop purchases and Robux receipts.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Items = require(Shared.Items)

local DataService = {}

local profiles: { [Player]: any } = {}
local canSave: { [Player]: boolean } = {}
local remotes: Folder

local store
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.DataStoreName)
	end)
	if ok then
		store = result
	else
		warn("[TankBounce] DataStore unavailable (in Studio: Game Settings > Security > Enable Studio Access to API Services). Progress will not save.", result)
	end
end

local function defaultProfile()
	local p = {
		Coins = Config.StartingCoins,
		Owned = {},
		Equipped = table.clone(Items.Defaults),
		Stats = { Wins = 0, Kills = 0, Rounds = 0 },
		Receipts = {},
	}
	for _, cat in Items.Categories do
		p.Owned[cat] = {}
		for _, item in Items[cat] do
			if item.Price == 0 then p.Owned[cat][item.Id] = true end
		end
	end
	-- give new players a random free color so lobbies look varied
	local free = {}
	for id in p.Owned.Colors do table.insert(free, id) end
	table.sort(free)
	p.Equipped.Colors = free[math.random(1, #free)]
	return p
end

-- fill in anything missing from old/corrupt saves
local function reconcile(data)
	local def = defaultProfile()
	if type(data) ~= "table" then return def end
	data.Coins = tonumber(data.Coins) or def.Coins
	data.Owned = type(data.Owned) == "table" and data.Owned or {}
	data.Equipped = type(data.Equipped) == "table" and data.Equipped or {}
	data.Stats = type(data.Stats) == "table" and data.Stats or def.Stats
	data.Receipts = type(data.Receipts) == "table" and data.Receipts or {}
	for _, cat in Items.Categories do
		data.Owned[cat] = type(data.Owned[cat]) == "table" and data.Owned[cat] or {}
		for id in def.Owned[cat] do data.Owned[cat][id] = true end -- free items
		local eq = data.Equipped[cat]
		if not (Items.Get(cat, eq) and data.Owned[cat][eq]) then
			data.Equipped[cat] = def.Equipped[cat]
		end
	end
	for k, v in def.Stats do
		data.Stats[k] = tonumber(data.Stats[k]) or v
	end
	return data
end

local function updateLeaderstats(player: Player)
	local data = profiles[player]
	local ls = player:FindFirstChild("leaderstats")
	if not (data and ls) then return end
	ls.Coins.Value = data.Coins
	ls.Wins.Value = data.Stats.Wins
	ls.Kills.Value = data.Stats.Kills
end

function DataService.Sync(player: Player)
	local data = profiles[player]
	if not data then return end
	updateLeaderstats(player)
	player:SetAttribute("Coins", data.Coins)
	remotes.ProfileUpdated:FireClient(player, data)
end

function DataService.Get(player: Player)
	return profiles[player]
end

function DataService.WaitFor(player: Player, timeout: number?)
	local start = os.clock()
	while not profiles[player] and player.Parent and os.clock() - start < (timeout or 15) do
		task.wait(0.1)
	end
	return profiles[player]
end

function DataService.Save(player: Player): boolean
	local data = profiles[player]
	if not (store and data and canSave[player]) then return false end
	local ok, err = pcall(function()
		store:SetAsync("u_" .. player.UserId, data)
	end)
	if not ok then warn("[TankBounce] Save failed for", player.Name, err) end
	return ok
end

-- amount is multiplied by VIP bonus unless raw = true
function DataService.AddCoins(player: Player, amount: number, raw: boolean?)
	local data = profiles[player]
	if not data then return 0 end
	if not raw and player:GetAttribute("VIP") then
		amount *= Config.VipCoinMultiplier
	end
	data.Coins += amount
	DataService.Sync(player)
	return amount
end

function DataService.AddStat(player: Player, stat: string, n: number)
	local data = profiles[player]
	if not data then return end
	data.Stats[stat] = (data.Stats[stat] or 0) + n
	updateLeaderstats(player)
end

-- SHOP -------------------------------------------------------
local function shopRequest(player: Player, action: any, category: any, id: any)
	local data = profiles[player]
	if not data then return false, "Still loading..." end
	if type(category) ~= "string" or type(id) ~= "string" then return false, "Bad request" end
	local item = Items.Get(category, id)
	if not item then return false, "Unknown item" end

	if action == "Buy" then
		if data.Owned[category][id] then return false, "You already own that" end
		if data.Coins < item.Price then
			return false, ("Need %d more coins"):format(item.Price - data.Coins)
		end
		data.Coins -= item.Price
		data.Owned[category][id] = true
		data.Equipped[category] = id
		DataService.Sync(player)
		task.spawn(DataService.Save, player)
		return true, "Bought " .. item.Name .. "!"
	elseif action == "Equip" then
		if not data.Owned[category][id] then return false, "You don't own that" end
		data.Equipped[category] = id
		DataService.Sync(player)
		return true, "Equipped " .. item.Name .. (player.Character and " (next round)" or "")
	end
	return false, "Bad action"
end

-- ROBUX ------------------------------------------------------
local function findPack(productId: number)
	for _, pack in Config.CoinPacks do
		if pack.ProductId ~= 0 and pack.ProductId == productId then return pack end
	end
	return nil
end

local function processReceipt(info)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if not player then return Enum.ProductPurchaseDecision.NotProcessedYet end
	local data = DataService.WaitFor(player, 10)
	if not data then return Enum.ProductPurchaseDecision.NotProcessedYet end

	local receiptId = tostring(info.PurchaseId)
	if table.find(data.Receipts, receiptId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local pack = findPack(info.ProductId)
	if not pack then
		warn("[TankBounce] Unknown developer product", info.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	data.Coins += pack.Coins
	table.insert(data.Receipts, receiptId)
	while #data.Receipts > 50 do table.remove(data.Receipts, 1) end

	-- only confirm the purchase once it's safely saved (or we can't save at all, e.g. Studio)
	if canSave[player] and store and not DataService.Save(player) then
		data.Coins -= pack.Coins
		table.remove(data.Receipts)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	DataService.Sync(player)
	remotes.Notify:FireClient(player, ("+%d coins! Thanks for your support!"):format(pack.Coins))
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

local function checkVip(player: Player)
	if Config.VipGamepassId == 0 then return end
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, Config.VipGamepassId)
	end)
	if ok and owns then player:SetAttribute("VIP", true) end
end

-- LIFECYCLE --------------------------------------------------
local function onPlayerAdded(player: Player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	for _, name in { "Coins", "Wins", "Kills" } do
		local v = Instance.new("IntValue")
		v.Name = name
		v.Parent = ls
	end
	ls.Parent = player

	task.spawn(checkVip, player)

	local data, loaded = nil, false
	if store then
		for attempt = 1, 3 do
			local ok, result = pcall(function()
				return store:GetAsync("u_" .. player.UserId)
			end)
			if ok then
				data, loaded = result, true
				break
			end
			warn("[TankBounce] Load attempt", attempt, "failed:", result)
			task.wait(2)
		end
	end
	if not player.Parent then return end
	-- never overwrite a save we failed to read
	canSave[player] = loaded
	profiles[player] = reconcile(data)
	DataService.Sync(player)
end

function DataService.Init(remoteFolder: Folder)
	remotes = remoteFolder

	remotes.GetProfile.OnServerInvoke = function(player)
		return DataService.WaitFor(player)
	end
	remotes.Shop.OnServerInvoke = shopRequest
	MarketplaceService.ProcessReceipt = processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if purchased and passId == Config.VipGamepassId then
			player:SetAttribute("VIP", true)
			remotes.Notify:FireClient(player, "VIP unlocked! You now earn x" .. Config.VipCoinMultiplier .. " coins.")
		end
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, p in Players:GetPlayers() do task.spawn(onPlayerAdded, p) end

	Players.PlayerRemoving:Connect(function(player)
		DataService.Save(player)
		profiles[player] = nil
		canSave[player] = nil
	end)

	game:BindToClose(function()
		local threads = {}
		for _, p in Players:GetPlayers() do
			table.insert(threads, task.spawn(DataService.Save, p))
		end
		task.wait(3)
	end)

	-- autosave
	task.spawn(function()
		while true do
			task.wait(120)
			for _, p in Players:GetPlayers() do task.spawn(DataService.Save, p) end
		end
	end)
end

return DataService
