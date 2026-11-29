-- Tanks, firing, bullets, damage, traits. Server-authoritative:
-- clients only ask to fire, the server decides where bullets go and what they hit.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local BulletSim = require(Shared.BulletSim)
local TankBuilder = require(Shared.TankBuilder)
local DataService = require(script.Parent.DataService)

local Combat = {}

type TankState = {
	player: Player, model: Model, root: BasePart,
	def: any, gun: any,
	hp: number, alive: boolean, radius: number,
	lastFire: number, lastDamage: number, lastShot: number,
	out: number, kills: number,
	px: number, pz: number,
	bar: Frame?, cloaked: boolean,
}

local tanks: { [Player]: TankState } = {}
local bullets: { [number]: any } = {}
local nextBulletId = 0
local maze = nil
local active = false
local remotes: Folder
local arenaFolder: Instance? = nil

local function now(): number
	return workspace:GetServerTimeNow()
end

-- HP bar + name shown over every tank
local function makeBillboard(t: TankState, color: Color3)
	local gui = Instance.new("BillboardGui")
	gui.Name = "TankLabel"
	gui.Size = UDim2.fromOffset(120, 34)
	gui.StudsOffset = Vector3.new(0, 3.6, 0) -- camera-relative, so "above" on the top-down screen
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 1000

	local name = Instance.new("TextLabel")
	name.Size = UDim2.new(1, 0, 0, 18)
	name.BackgroundTransparency = 1
	name.Text = t.player.DisplayName
	name.TextColor3 = Color3.new(1, 1, 1)
	name.TextStrokeTransparency = 0.3
	name.Font = Enum.Font.GothamBold
	name.TextScaled = true
	name.Parent = gui

	local back = Instance.new("Frame")
	back.Position = UDim2.new(0.1, 0, 0, 22)
	back.Size = UDim2.new(0.8, 0, 0, 8)
	back.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
	back.BorderSizePixel = 0
	back.Parent = gui
	Instance.new("UICorner", back).CornerRadius = UDim.new(1, 0)

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = back
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

	gui.Parent = t.root
	t.bar = fill
end

local function updateHP(t: TankState)
	t.hp = math.clamp(t.hp, 0, t.def.MaxHP)
	t.model:SetAttribute("HP", math.ceil(t.hp))
	if t.bar then
		local frac = t.hp / t.def.MaxHP
		t.bar.Size = UDim2.fromScale(frac, 1)
		t.bar.BackgroundColor3 = Color3.fromHSV(0.33 * frac, 0.8, 0.95)
	end
end

local function updateAmmo(t: TankState)
	t.model:SetAttribute("Ammo", math.max(0, t.gun.MaxBullets - t.out))
end

function Combat.SpawnTank(player: Player, cframe: CFrame)
	local data = DataService.Get(player)
	if not data then return end
	local eq = data.Equipped
	local model = TankBuilder.build(eq.Tanks, eq.Guns, eq.Colors, eq.Materials, true)
	model.Name = player.Name
	local def = Items.GetOr("Tanks", eq.Tanks)
	local gun = Items.GetOr("Guns", eq.Guns)
	local root = model.PrimaryPart :: BasePart

	local t: TankState = {
		player = player, model = model, root = root, def = def, gun = gun,
		hp = def.MaxHP, alive = true, radius = Items.HitRadius(def),
		lastFire = -1e9, lastDamage = -1e9, lastShot = now(),
		out = 0, kills = 0, px = 0, pz = 0, bar = nil, cloaked = false,
	}
	tanks[player] = t

	model:SetAttribute("OwnerId", player.UserId)
	model:SetAttribute("MaxHP", def.MaxHP)
	model:SetAttribute("Cloaked", false)
	local colorItem = Items.GetOr("Colors", eq.Colors)
	makeBillboard(t, colorItem.Color)
	updateHP(t)
	updateAmmo(t)

	local y = TankBuilder.HIP_HEIGHT + def.Hull.Y / 2 + 0.1
	model:PivotTo(CFrame.new(cframe.Position.X, y, cframe.Position.Z) * cframe.Rotation)
	model.Parent = workspace
	player.Character = model
	pcall(function()
		root:SetNetworkOwner(player)
	end)
end

function Combat.Fire(player: Player)
	local t = tanks[player]
	if not (active and t and t.alive and maze) then return end
	local gun, def = t.gun, t.def
	local tnow = now()
	-- small tolerance for network jitter
	if tnow - t.lastFire < gun.Cooldown * 0.85 then return end
	if t.out >= gun.MaxBullets then return end
	t.lastFire = tnow
	t.lastShot = tnow

	local cf = t.root.CFrame
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z).Unit
	local right = Vector3.new(-look.Z, 0, look.X)
	local pellets = gun.Pellets or 1
	local spawned = {}

	for i = 1, pellets do
		if t.out >= gun.MaxBullets then break end
		local ang = 0
		if gun.Spread and pellets > 1 then
			ang = (i - 1) / (pellets - 1) * gun.Spread - gun.Spread / 2
		end
		if gun.Jitter then
			ang += (math.random() * 2 - 1) * gun.Jitter
		end
		local c, s = math.cos(ang), math.sin(ang)
		local dx, dz = look.X * c - look.Z * s, look.X * s + look.Z * c
		local side = 0
		if gun.Parallel and pellets > 1 then
			side = (i - (pellets + 1) / 2) * gun.Parallel
		end
		local pos = t.root.Position + right * side

		nextBulletId += 1
		local b = {
			id = nextBulletId, owner = player.UserId, ownerPlayer = player,
			x = pos.X, z = pos.Z, dx = dx, dz = dz,
			speed = gun.Speed * (def.BulletSpeedMult or 1), radius = gun.Radius,
			t = tnow, t0 = tnow, life = gun.Life,
			bounces = 0, maxBounces = gun.MaxBounces,
			bounceMult = gun.BounceSpeedMult, maxSpeed = gun.MaxSpeed,
			damage = gun.Damage * (def.DamageMult or 1), safe = true, gunId = gun.Id,
		}
		bullets[b.id] = b
		t.out += 1
		table.insert(spawned, BulletSim.toData(b))
	end
	updateAmmo(t)
	if #spawned > 0 then
		remotes.BulletSpawned:FireAllClients(spawned)
	end
end

local function kill(t: TankState, killer: Player?)
	t.alive = false
	t.hp = 0
	updateHP(t)
	local pos = t.root.Position

	local ex = Instance.new("Explosion")
	ex.Position = pos
	ex.BlastPressure = 0
	ex.BlastRadius = 4
	ex.DestroyJointRadiusPercent = 0
	ex.ExplosionType = Enum.ExplosionType.NoCraters
	ex.Parent = workspace

	if t.player.Character == t.model then
		t.player.Character = nil
	end
	TankBuilder.wreck(t.model)
	t.model.Parent = arenaFolder or workspace

	local msg
	if killer and killer ~= t.player and tanks[killer] then
		local k = tanks[killer]
		k.kills += 1
		DataService.AddStat(killer, "Kills", 1)
		local got = DataService.AddCoins(killer, Config.Rewards.Kill)
		remotes.Notify:FireClient(killer, ("Destroyed %s  +%d coins"):format(t.player.DisplayName, got))
		msg = ("%s destroyed %s"):format(killer.DisplayName, t.player.DisplayName)
	elseif killer == t.player then
		msg = ("%s was hit by their own bullet!"):format(t.player.DisplayName)
	else
		msg = ("%s was destroyed"):format(t.player.DisplayName)
	end
	remotes.KillFeed:FireAllClients(msg)
end

local function damage(t: TankState, amount: number, attacker: Player?, x: number, z: number)
	local before = t.hp
	t.hp -= amount
	t.lastDamage = now()
	remotes.Effect:FireAllClients("hit", x, z)

	if attacker and attacker ~= t.player then
		local a = tanks[attacker]
		if a and a.alive and a.def.Trait == "Lifesteal" then
			a.hp += math.min(amount, before) * a.def.Lifesteal
			updateHP(a)
		end
	end

	if t.hp <= 0 then
		kill(t, attacker)
	else
		updateHP(t)
	end
end

local function step(dt: number)
	local tnow = now()

	for _, t in tanks do
		if t.alive and t.root.Parent then
			local p = t.root.Position
			t.px, t.pz = p.X, p.Z
		end
	end

	if maze then
		local removed = {}
		for id, b in bullets do
			local res = BulletSim.advance(maze, b, tnow, function(bb)
				local owner = tanks[bb.ownerPlayer]
				if bb.safe then
					if not owner or not owner.alive then
						bb.safe = false
					else
						local r = owner.radius + bb.radius
						local ddx, ddz = bb.x - owner.px, bb.z - owner.pz
						if ddx * ddx + ddz * ddz > r * r then bb.safe = false end
					end
				end
				for _, t in tanks do
					if t.alive and not (t == owner and bb.safe) then
						local r = t.radius + bb.radius
						local ddx, ddz = bb.x - t.px, bb.z - t.pz
						if ddx * ddx + ddz * ddz < r * r then
							damage(t, bb.damage, bb.ownerPlayer, bb.x, bb.z)
							return true
						end
					end
				end
				return false
			end)
			if res then
				bullets[id] = nil
				table.insert(removed, id)
				local owner = tanks[b.ownerPlayer]
				if owner then
					owner.out = math.max(0, owner.out - 1)
					if owner.model.Parent then updateAmmo(owner) end
				end
			end
		end
		if #removed > 0 then
			remotes.BulletRemoved:FireAllClients(removed)
		end
	end

	-- tank traits
	for _, t in tanks do
		if t.alive then
			local trait = t.def.Trait
			if trait == "Regen" and t.hp < t.def.MaxHP and tnow - t.lastDamage >= t.def.RegenDelay then
				local old = math.ceil(t.hp)
				t.hp += t.def.RegenPerSec * dt
				if math.ceil(math.min(t.hp, t.def.MaxHP)) ~= old then updateHP(t) end
			elseif trait == "Cloak" then
				local cloaked = tnow - math.max(t.lastShot, t.lastDamage) >= t.def.CloakDelay
				if cloaked ~= t.cloaked then
					t.cloaked = cloaked
					t.model:SetAttribute("Cloaked", cloaked)
				end
			end
			-- safety net: anything that leaves the arena (falls through, exploits) is destroyed
			if maze and t.root.Parent then
				local p = t.root.Position
				local hx, hz = maze.cols * maze.cell / 2 + 4, maze.rows * maze.cell / 2 + 4
				if math.abs(p.X) > hx or math.abs(p.Z) > hz or p.Y < -20 or p.Y > 40 then
					kill(t, nil)
				end
			end
		end
	end
end

-- PUBLIC -----------------------------------------------------
function Combat.SetArena(m, folder: Instance?)
	maze = m
	arenaFolder = folder
end

function Combat.SetActive(on: boolean)
	active = on
end

function Combat.Alive(): { TankState }
	local list = {}
	for player, t in tanks do
		if t.alive and player.Parent then table.insert(list, t) end
	end
	return list
end

function Combat.Participants(): { Player }
	local list = {}
	for player in tanks do
		if player.Parent then table.insert(list, player) end
	end
	return list
end

function Combat.Clear()
	for player, t in tanks do
		if player.Character == t.model then player.Character = nil end
		t.model:Destroy()
	end
	table.clear(tanks)
	table.clear(bullets)
	remotes.BulletRemoved:FireAllClients("all")
end

function Combat.Init(remoteFolder: Folder)
	remotes = remoteFolder
	remotes.Fire.OnServerEvent:Connect(Combat.Fire)
	RunService.Heartbeat:Connect(step)
	Players.PlayerRemoving:Connect(function(player)
		local t = tanks[player]
		if t then
			t.alive = false
			t.model:Destroy()
			tanks[player] = nil
		end
	end)
end

return Combat
