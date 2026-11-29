-- HUD (status, coins, HP, ammo), notifications, kill feed, and the Shop.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local TankBuilder = require(Shared.TankBuilder)

local UI = {}

local player = Players.LocalPlayer
local remotes: Folder
local profile: any = nil

-- palette
local BG = Color3.fromRGB(20, 22, 29)
local PANEL = Color3.fromRGB(32, 35, 46)
local CARD = Color3.fromRGB(42, 46, 60)
local TEXT = Color3.fromRGB(235, 236, 240)
local MUTED = Color3.fromRGB(150, 155, 170)
local GOLD = Color3.fromRGB(255, 205, 70)
local GREEN = Color3.fromRGB(90, 215, 120)
local BLUE = Color3.fromRGB(80, 140, 255)
local RED = Color3.fromRGB(235, 80, 80)

-- tiny helper for building instances
local function new(class: string, props: { [string]: any }?, children: { Instance }?): any
	local inst = Instance.new(class)
	local parent = nil
	for k, v in props or {} do
		if k == "Parent" then parent = v else (inst :: any)[k] = v end
	end
	for _, c in children or {} do c.Parent = inst end
	if parent then inst.Parent = parent end
	return inst
end
local function corner(px: number?) return new("UICorner", { CornerRadius = UDim.new(0, px or 8) }) end
local function pad(px: number)
	return new("UIPadding", {
		PaddingTop = UDim.new(0, px), PaddingBottom = UDim.new(0, px),
		PaddingLeft = UDim.new(0, px), PaddingRight = UDim.new(0, px),
	})
end
local function label(props): TextLabel
	local base = {
		BackgroundTransparency = 1, TextColor3 = TEXT, Font = Enum.Font.GothamBold,
		TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left,
	}
	for k, v in props do base[k] = v end
	return new("TextLabel", base)
end
local function button(props): TextButton
	local base = {
		BackgroundColor3 = BLUE, TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold,
		TextSize = 16, AutoButtonColor = true,
	}
	for k, v in props do base[k] = v end
	local b = new("TextButton", base)
	corner(6).Parent = b
	return b
end

local gui: ScreenGui
local coinsLabel: TextLabel
local statusLabel: TextLabel
local timerLabel: TextLabel
local banner: TextLabel
local toastHolder: Frame
local feedHolder: Frame
local hud: Frame
local hpFill: Frame
local hpText: TextLabel
local loadoutText: TextLabel
local ammoHolder: Frame
local hintLabel: TextLabel

-- NOTIFICATIONS ----------------------------------------------
local function toast(text: string, color: Color3?)
	local l = label({
		Size = UDim2.new(1, 0, 0, 30), Text = text, TextColor3 = color or TEXT,
		TextXAlignment = Enum.TextXAlignment.Center, TextSize = 18,
		BackgroundColor3 = BG, BackgroundTransparency = 0.25, Parent = toastHolder,
	})
	corner(6).Parent = l
	task.delay(2.5, function()
		local tw = TweenService:Create(l, TweenInfo.new(0.5), { TextTransparency = 1, BackgroundTransparency = 1 })
		tw:Play()
		tw.Completed:Wait()
		l:Destroy()
	end)
end

local function killFeed(text: string)
	local l = label({
		Size = UDim2.new(1, 0, 0, 24), Text = text, TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.5, Parent = feedHolder,
	})
	local items = {}
	for _, c in feedHolder:GetChildren() do
		if c:IsA("TextLabel") then table.insert(items, c) end
	end
	if #items > 5 then items[1]:Destroy() end
	task.delay(6, function()
		if l.Parent then l:Destroy() end
	end)
end

local function showBanner(text: string, color: Color3?)
	banner.Text = text
	banner.TextColor3 = color or TEXT
	banner.TextTransparency = 0
	banner.TextStrokeTransparency = 0.4
	banner.Visible = true
	task.delay(2.2, function()
		if banner.Text == text then
			TweenService:Create(banner, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

-- SHOP -------------------------------------------------------
local shop = {
	frame = nil :: Frame?,
	tab = "Tanks",
	selected = {} :: { [string]: string },
	grid = nil :: ScrollingFrame?,
	tabButtons = {} :: { [string]: TextButton },
	viewport = nil :: ViewportFrame?,
	previewModel = nil :: Model?,
	previewKey = "",
	infoTitle = nil :: TextLabel?,
	infoText = nil :: TextLabel?,
	coins = nil :: TextLabel?,
}

local TABS = { "Tanks", "Guns", "Colors", "Materials", "Robux" }

local function previewLoadout()
	local l = table.clone(profile and profile.Equipped or Items.Defaults)
	for cat, id in shop.selected do l[cat] = id end
	return l
end

local function statsText(cat: string, item): string
	if cat == "Tanks" then
		local s = ("HP %d   Speed %d   Turn %.1f\nDamage x%.1f"):format(item.MaxHP, item.Speed, item.Turn, item.DamageMult or 1)
		if item.BulletSpeedMult then s ..= ("   Bullet speed x%.2f"):format(item.BulletSpeedMult) end
		return s
	elseif cat == "Guns" then
		local dmg = item.Damage
		if (item.Pellets or 1) > 1 then dmg = ("%dx%d"):format(item.Damage, item.Pellets) end
		return ("Damage %s   Ammo %d\nFire rate %.1f/s   Speed %d\nBounces %s"):format(
			tostring(dmg), item.MaxBullets, 1 / item.Cooldown, item.Speed,
			item.MaxBounces and tostring(item.MaxBounces) or "unlimited")
	end
	return ""
end

local function refreshPreview()
	if not shop.viewport then return end
	local l = previewLoadout()
	local key = l.Tanks .. l.Guns .. l.Colors .. l.Materials
	if key ~= shop.previewKey then
		shop.previewKey = key
		if shop.previewModel then shop.previewModel:Destroy() end
		local m = TankBuilder.build(l.Tanks, l.Guns, l.Colors, l.Materials, false)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then d.Anchored = true end
		end
		m.Parent = shop.viewport
		shop.previewModel = m
	end
	-- info about the tank + gun being previewed
	local tank = Items.GetOr("Tanks", l.Tanks)
	local gun = Items.GetOr("Guns", l.Guns)
	if shop.infoTitle and shop.infoText then
		shop.infoTitle.Text = tank.Name .. "  +  " .. gun.Name
		shop.infoText.Text = tank.Desc .. "\n" .. statsText("Tanks", tank) .. "\n\n" .. gun.Desc .. "\n" .. statsText("Guns", gun)
	end
end

local function doShop(action: string, cat: string, id: string)
	local ok, msg = remotes.Shop:InvokeServer(action, cat, id)
	toast(msg, ok and GREEN or RED)
end

local function makeCard(cat: string, item)
	local owned = profile.Owned[cat][item.Id]
	local equipped = profile.Equipped[cat] == item.Id
	local selected = shop.selected[cat] == item.Id

	local card = new("TextButton", {
		Text = "", AutoButtonColor = false, BackgroundColor3 = CARD, LayoutOrder = item.Index,
		Parent = shop.grid,
	}, { corner(8) })
	if selected or equipped then
		new("UIStroke", { Color = equipped and GREEN or BLUE, Thickness = 2, Parent = card })
	end
	card.MouseButton1Click:Connect(function()
		shop.selected[cat] = item.Id
		UI.RefreshShop()
	end)

	-- top visual
	local top = new("Frame", {
		Size = UDim2.new(1, -16, 0, 56), Position = UDim2.fromOffset(8, 8),
		BackgroundColor3 = BG, Parent = card,
	}, { corner(6) })
	if cat == "Colors" then
		top.BackgroundColor3 = item.Color
		if item.Rainbow then
			top.BackgroundColor3 = Color3.new(1, 1, 1)
			new("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 0.75, 1)),
					ColorSequenceKeypoint.new(0.25, Color3.fromHSV(0.25, 0.75, 1)),
					ColorSequenceKeypoint.new(0.5, Color3.fromHSV(0.5, 0.75, 1)),
					ColorSequenceKeypoint.new(0.75, Color3.fromHSV(0.75, 0.75, 1)),
					ColorSequenceKeypoint.new(1, Color3.fromHSV(1, 0.75, 1)),
				}),
				Parent = top,
			})
		end
	elseif cat == "Materials" then
		-- little 3D swatch of the material in your current color
		local vp = new("ViewportFrame", {
			Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
			Ambient = Color3.fromRGB(160, 160, 160), LightDirection = Vector3.new(-1, -1, -1), Parent = top,
		})
		local colorItem = Items.GetOr("Colors", profile.Equipped.Colors)
		local p = new("Part", {
			Size = Vector3.new(6, 2, 2), Anchored = true, Material = item.Material,
			Color = colorItem.Color, Transparency = item.Transparency or 0,
			CFrame = CFrame.Angles(0.3, 0.5, 0), Parent = vp,
		})
		local cam = new("Camera", { FieldOfView = 30, Parent = vp })
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 0, 9), p.Position)
		vp.CurrentCamera = cam
	else
		local stats = label({
			Size = UDim2.fromScale(1, 1), Text = statsText(cat, item), TextSize = 11,
			TextColor3 = MUTED, TextWrapped = true, Font = Enum.Font.Gotham,
			TextXAlignment = Enum.TextXAlignment.Center, Parent = top,
		})
		pad(4).Parent = stats
	end

	label({
		Size = UDim2.new(1, -16, 0, 20), Position = UDim2.fromOffset(8, 70),
		Text = item.Name, TextSize = 16, TextTruncate = Enum.TextTruncate.AtEnd, Parent = card,
	})
	if item.Desc then
		label({
			Size = UDim2.new(1, -16, 0, 44), Position = UDim2.fromOffset(8, 90),
			Text = item.Desc, TextSize = 11, TextColor3 = MUTED, Font = Enum.Font.Gotham,
			TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Parent = card,
		})
	end

	local btn
	if equipped then
		btn = button({ Text = "EQUIPPED", BackgroundColor3 = Color3.fromRGB(60, 120, 75), AutoButtonColor = false })
	elseif owned then
		btn = button({ Text = "EQUIP", BackgroundColor3 = BLUE })
		btn.MouseButton1Click:Connect(function() doShop("Equip", cat, item.Id) end)
	else
		local afford = profile.Coins >= item.Price
		btn = button({
			Text = "🪙 " .. item.Price, BackgroundColor3 = afford and Color3.fromRGB(200, 150, 30) or Color3.fromRGB(80, 70, 50),
			TextColor3 = afford and Color3.new(1, 1, 1) or MUTED,
		})
		btn.MouseButton1Click:Connect(function() doShop("Buy", cat, item.Id) end)
	end
	btn.Size = UDim2.new(1, -16, 0, 30)
	btn.Position = UDim2.new(0, 8, 1, -38)
	btn.Parent = card
end

local function makeRobuxCard(title: string, desc: string, buttonText: string, order: number, onClick: () -> ())
	local card = new("Frame", { BackgroundColor3 = CARD, LayoutOrder = order, Parent = shop.grid }, { corner(8) })
	label({
		Size = UDim2.new(1, -16, 0, 56), Position = UDim2.fromOffset(8, 8), Text = "💎",
		TextSize = 40, TextXAlignment = Enum.TextXAlignment.Center, Parent = card,
	})
	label({ Size = UDim2.new(1, -16, 0, 20), Position = UDim2.fromOffset(8, 70), Text = title, Parent = card })
	label({
		Size = UDim2.new(1, -16, 0, 44), Position = UDim2.fromOffset(8, 90), Text = desc, TextSize = 12,
		TextColor3 = MUTED, Font = Enum.Font.Gotham, TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top, Parent = card,
	})
	local b = button({
		Text = buttonText, BackgroundColor3 = GREEN, Size = UDim2.new(1, -16, 0, 30),
		Position = UDim2.new(0, 8, 1, -38), Parent = card,
	})
	b.MouseButton1Click:Connect(onClick)
end

function UI.RefreshShop()
	if not (shop.frame and shop.grid and profile) then return end
	if shop.coins then shop.coins.Text = "🪙 " .. profile.Coins end
	for name, b in shop.tabButtons do
		b.BackgroundColor3 = (name == shop.tab) and BLUE or CARD
	end
	for _, c in shop.grid:GetChildren() do
		if not c:IsA("UIGridLayout") then c:Destroy() end
	end

	if shop.tab == "Robux" then
		local any = false
		if Config.VipGamepassId ~= 0 then
			any = true
			local owned = player:GetAttribute("VIP")
			makeRobuxCard("VIP Pass", ("Earn x%d coins from every kill, win and round. Forever."):format(Config.VipCoinMultiplier),
				owned and "OWNED" or "BUY", 0, function()
					if not owned then MarketplaceService:PromptGamePassPurchase(player, Config.VipGamepassId) end
				end)
		end
		for i, pack in Config.CoinPacks do
			if pack.ProductId ~= 0 then
				any = true
				makeRobuxCard(pack.Name, ("+%d coins to spend on tanks, guns and skins."):format(pack.Coins), "BUY", i, function()
					MarketplaceService:PromptProductPurchase(player, pack.ProductId)
				end)
			end
		end
		if not any then
			label({
				Size = UDim2.new(1, 0, 0, 60), Text = "Robux items aren't set up yet.\n(Game owner: add product IDs in Shared > Config)",
				TextColor3 = MUTED, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, Parent = shop.grid,
			})
		end
	else
		for _, item in Items[shop.tab] do
			makeCard(shop.tab, item)
		end
	end
	refreshPreview()
end

local function buildShop()
	local frame = new("Frame", {
		Name = "Shop", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53),
		Size = UDim2.fromOffset(940, 580), BackgroundColor3 = PANEL, Visible = false, Parent = gui,
	}, { corner(12) })
	local scale = new("UIScale", { Parent = frame })
	local function rescale()
		local vp = workspace.CurrentCamera.ViewportSize
		scale.Scale = math.min(1, (vp.X - 20) / 940, (vp.Y - 80) / 580)
	end
	rescale()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

	label({ Size = UDim2.fromOffset(200, 40), Position = UDim2.fromOffset(20, 10), Text = "SHOP", TextSize = 28, Parent = frame })
	shop.coins = label({
		Size = UDim2.fromOffset(220, 40), Position = UDim2.new(1, -290, 0, 10), Text = "🪙 0",
		TextSize = 24, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Right, Parent = frame,
	})
	local close = button({
		Text = "X", Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -54, 0, 10),
		BackgroundColor3 = RED, TextSize = 20, Parent = frame,
	})
	close.MouseButton1Click:Connect(function() UI.ToggleShop(false) end)

	-- tabs
	local tabs = new("Frame", {
		Size = UDim2.new(1, -40, 0, 36), Position = UDim2.fromOffset(20, 58), BackgroundTransparency = 1, Parent = frame,
	}, { new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) }) })
	for i, name in TABS do
		local b = button({
			Text = name == "Robux" and "💎 Robux" or name, Size = UDim2.fromOffset(110, 36),
			BackgroundColor3 = CARD, LayoutOrder = i, Parent = tabs,
		})
		b.MouseButton1Click:Connect(function()
			shop.tab = name
			UI.RefreshShop()
		end)
		shop.tabButtons[name] = b
	end

	-- item grid
	shop.grid = new("ScrollingFrame", {
		Size = UDim2.new(0, 560, 1, -120), Position = UDim2.fromOffset(20, 104),
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = frame,
	}, {
		new("UIGridLayout", {
			CellSize = UDim2.fromOffset(172, 182), CellPadding = UDim2.fromOffset(10, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	-- preview panel
	local side = new("Frame", {
		Size = UDim2.new(0, 330, 1, -120), Position = UDim2.new(1, -350, 0, 104),
		BackgroundColor3 = BG, Parent = frame,
	}, { corner(10) })
	local vp = new("ViewportFrame", {
		Size = UDim2.new(1, 0, 0, 220), BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(140, 140, 150), LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-1, -2, -1), Parent = side,
	})
	local cam = new("Camera", { FieldOfView = 40, Parent = vp })
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 7, 10), Vector3.new(0, 0.5, 0))
	vp.CurrentCamera = cam
	shop.viewport = vp

	shop.infoTitle = label({
		Size = UDim2.new(1, -24, 0, 24), Position = UDim2.fromOffset(12, 222), Text = "", TextSize = 18, Parent = side,
	})
	shop.infoText = label({
		Size = UDim2.new(1, -24, 1, -256), Position = UDim2.fromOffset(12, 250), Text = "",
		TextSize = 13, Font = Enum.Font.Gotham, TextColor3 = MUTED, TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top, Parent = side,
	})

	shop.frame = frame
end

function UI.ToggleShop(open: boolean?)
	if not shop.frame then return end
	if open == nil then open = not shop.frame.Visible end
	shop.frame.Visible = open
	if open then
		table.clear(shop.selected)
		UI.RefreshShop()
	end
end

-- HUD --------------------------------------------------------
local function buildHud()
	gui = new("ScreenGui", {
		Name = "TankUI", ResetOnSpawn = false, IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui"),
	})

	-- top bar
	local bar = new("Frame", {
		Size = UDim2.new(1, 0, 0, 64), BackgroundColor3 = BG, BackgroundTransparency = 0.15, Parent = gui,
	})
	coinsLabel = label({
		Size = UDim2.fromOffset(260, 40), Position = UDim2.fromOffset(70, 20), Text = "🪙 ...",
		TextSize = 22, TextColor3 = GOLD, Parent = bar,
	})
	statusLabel = label({
		Size = UDim2.new(0.5, 0, 0, 26), Position = UDim2.new(0.25, 0, 0, 12), Text = "",
		TextSize = 22, TextXAlignment = Enum.TextXAlignment.Center, Parent = bar,
	})
	timerLabel = label({
		Size = UDim2.new(0.5, 0, 0, 18), Position = UDim2.new(0.25, 0, 0, 40), Text = "",
		TextSize = 14, TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Center, Parent = bar,
	})
	local shopBtn = button({
		Text = "🛒 SHOP (B)", Size = UDim2.fromOffset(150, 40), Position = UDim2.new(1, -170, 0, 16),
		BackgroundColor3 = Color3.fromRGB(200, 150, 30), TextSize = 18, Parent = bar,
	})
	shopBtn.MouseButton1Click:Connect(function() UI.ToggleShop() end)

	banner = label({
		Size = UDim2.new(1, 0, 0, 80), Position = UDim2.new(0, 0, 0.42, 0), Text = "", TextSize = 56,
		Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Center, Visible = false, Parent = gui,
	})

	toastHolder = new("Frame", {
		Size = UDim2.fromOffset(460, 200), Position = UDim2.new(0.5, -230, 0, 74),
		BackgroundTransparency = 1, Parent = gui,
	}, { new("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center }) })

	feedHolder = new("Frame", {
		Size = UDim2.fromOffset(360, 160), Position = UDim2.new(1, -376, 0, 74),
		BackgroundTransparency = 1, Parent = gui,
	}, { new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }) })

	-- bottom-left tank HUD
	hud = new("Frame", {
		Size = UDim2.fromOffset(300, 92), Position = UDim2.new(0, 16, 1, -108),
		BackgroundColor3 = BG, BackgroundTransparency = 0.15, Visible = false, Parent = gui,
	}, { corner(10) })
	loadoutText = label({ Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 8), Text = "", Parent = hud })
	local hpBack = new("Frame", {
		Size = UDim2.new(1, -24, 0, 18), Position = UDim2.fromOffset(12, 36),
		BackgroundColor3 = Color3.fromRGB(50, 50, 60), Parent = hud,
	}, { corner(9) })
	hpFill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = GREEN, Parent = hpBack }, { corner(9) })
	hpText = label({
		Size = UDim2.fromScale(1, 1), Text = "", TextSize = 13, ZIndex = 2,
		TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.5, Parent = hpBack,
	})
	ammoHolder = new("Frame", {
		Size = UDim2.new(1, -24, 0, 14), Position = UDim2.fromOffset(12, 64), BackgroundTransparency = 1, Parent = hud,
	}, { new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 3) }) })

	hintLabel = label({
		Size = UDim2.new(1, 0, 0, 24), Position = UDim2.new(0, 0, 1, -30), TextSize = 14, TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.6,
		Text = "WASD / Arrows: drive   ·   Space / Click: fire (hold for auto)   ·   B: shop",
		Parent = gui,
	})
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		hintLabel.Text = "Joystick: drive   ·   FIRE button: shoot"
	end
end

local lastPhase = nil
local lastAmmoKey = ""

local function update()
	-- status + timer
	local phase = ReplicatedStorage:GetAttribute("Phase")
	local status = ReplicatedStorage:GetAttribute("Status") or ""
	local endsAt = ReplicatedStorage:GetAttribute("EndsAt") or 0
	statusLabel.Text = status
	local remaining = endsAt - workspace:GetServerTimeNow()
	if endsAt > 0 and remaining > 0 then
		timerLabel.Text = ("%d:%02d"):format(remaining // 60, math.floor(remaining % 60))
	else
		timerLabel.Text = ""
	end
	if phase ~= lastPhase then
		if phase == "Round" then
			showBanner("FIGHT!", GOLD)
		elseif phase == "PostRound" then
			showBanner(status, TEXT)
		end
		lastPhase = phase
	end

	-- own tank HUD
	local char = player.Character
	if char and char:GetAttribute("MaxHP") then
		hud.Visible = true
		local hp, max = char:GetAttribute("HP") or 0, char:GetAttribute("MaxHP")
		local frac = math.clamp(hp / max, 0, 1)
		hpFill.Size = UDim2.fromScale(frac, 1)
		hpFill.BackgroundColor3 = Color3.fromHSV(0.33 * frac, 0.75, 0.9)
		hpText.Text = ("%d / %d HP"):format(hp, max)
		local tank = Items.GetOr("Tanks", char:GetAttribute("TankId"))
		local gun = Items.GetOr("Guns", char:GetAttribute("GunId"))
		loadoutText.Text = tank.Name .. "  ·  " .. gun.Name .. (char:GetAttribute("Cloaked") and "  ·  CLOAKED" or "")
		local ammo = char:GetAttribute("Ammo") or 0
		local key = ammo .. "/" .. gun.MaxBullets
		if key ~= lastAmmoKey then
			lastAmmoKey = key
			for _, c in ammoHolder:GetChildren() do
				if c:IsA("Frame") then c:Destroy() end
			end
			local w = math.clamp(math.floor(270 / gun.MaxBullets) - 3, 4, 14)
			for i = 1, gun.MaxBullets do
				new("Frame", {
					Size = UDim2.fromOffset(w, 12), LayoutOrder = i, BorderSizePixel = 0,
					BackgroundColor3 = i <= ammo and GOLD or Color3.fromRGB(70, 70, 80), Parent = ammoHolder,
				}, { corner(3) })
			end
		end
	else
		hud.Visible = false
	end
	hintLabel.Visible = phase ~= "Round" or not hud.Visible

	-- shop preview spin + rainbow
	if shop.frame and shop.frame.Visible and shop.previewModel then
		shop.previewModel:PivotTo(CFrame.Angles(0, os.clock() * 0.8, 0))
		local l = previewLoadout()
		local c = Items.GetOr("Colors", l.Colors)
		if c.Rainbow then
			TankBuilder.paint(shop.previewModel, c.Id, l.Materials, Items.RainbowColor())
		end
	end
end

local function onProfile(p)
	profile = p
	local vip = player:GetAttribute("VIP") and "   VIP" or ""
	coinsLabel.Text = "🪙 " .. p.Coins .. vip
	if shop.frame and shop.frame.Visible then UI.RefreshShop() end
end

function UI.Init(remoteFolder: Folder)
	remotes = remoteFolder
	buildHud()
	buildShop()

	remotes.ProfileUpdated.OnClientEvent:Connect(onProfile)
	remotes.Notify.OnClientEvent:Connect(function(text) toast(text, GOLD) end)
	remotes.KillFeed.OnClientEvent:Connect(killFeed)
	player:GetAttributeChangedSignal("VIP"):Connect(function()
		if profile then onProfile(profile) end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then return end
		if input.KeyCode == Enum.KeyCode.B or input.KeyCode == Enum.KeyCode.ButtonY then
			UI.ToggleShop()
		end
	end)

	RunService.RenderStepped:Connect(update)

	task.spawn(function()
		local p = remotes.GetProfile:InvokeServer()
		if p and not profile then onProfile(p) end
	end)
end

return UI
