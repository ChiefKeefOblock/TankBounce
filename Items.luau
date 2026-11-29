-- ============================================================
--  All purchasable items: tanks, guns, colors, materials.
--  Add new ones by copying an entry. Price is in coins.
-- ============================================================
local Items = {}

Items.Categories = { "Tanks", "Guns", "Colors", "Materials" }

-- TANKS ------------------------------------------------------
--  MaxHP, Speed (studs/s), Turn (radians/s), Hull size (width, height, length)
--  DamageMult / BulletSpeedMult scale whatever gun you use.
--  Trait: nil | "Regen" | "Lifesteal" | "Cloak"
Items.Tanks = {
	{
		Id = "rookie", Name = "Rookie", Price = 0,
		Desc = "Balanced all-rounder. A Classic shot one-taps it.",
		MaxHP = 100, Speed = 14, Turn = 3.2, Hull = Vector3.new(3.2, 1.2, 4.2),
		DamageMult = 1,
	},
	{
		Id = "speedster", Name = "Speedster", Price = 350,
		Desc = "Very fast and nimble, but fragile.",
		MaxHP = 70, Speed = 21, Turn = 4.6, Hull = Vector3.new(2.8, 1.0, 3.8),
		DamageMult = 0.9,
	},
	{
		Id = "glass", Name = "Glass Cannon", Price = 450,
		Desc = "x2.5 damage and faster bullets... but only 40 HP. Don't get hit.",
		MaxHP = 40, Speed = 15, Turn = 3.4, Hull = Vector3.new(3.0, 1.1, 4.0),
		DamageMult = 2.5, BulletSpeedMult = 1.25,
	},
	{
		Id = "juggernaut", Name = "Juggernaut", Price = 600,
		Desc = "Huge armored brick. Survives 2 Classic hits, but slow and a big target.",
		MaxHP = 260, Speed = 10, Turn = 2.2, Hull = Vector3.new(4.0, 1.6, 5.0),
		DamageMult = 0.9,
	},
	{
		Id = "regen", Name = "Regenerator", Price = 700,
		Desc = "TRAIT: heals 8 HP/s after 3s without taking damage.",
		MaxHP = 110, Speed = 13, Turn = 3.0, Hull = Vector3.new(3.4, 1.3, 4.3),
		DamageMult = 1, Trait = "Regen", RegenPerSec = 8, RegenDelay = 3,
	},
	{
		Id = "vampire", Name = "Vampire", Price = 850,
		Desc = "TRAIT: heals 50% of the damage it deals to enemies.",
		MaxHP = 90, Speed = 14, Turn = 3.3, Hull = Vector3.new(3.1, 1.2, 4.3),
		DamageMult = 1, Trait = "Lifesteal", Lifesteal = 0.5,
	},
	{
		Id = "phantom", Name = "Phantom", Price = 1200,
		Desc = "TRAIT: turns invisible to enemies 2s after firing or getting hit.",
		MaxHP = 80, Speed = 15, Turn = 3.4, Hull = Vector3.new(3.0, 1.0, 4.4),
		DamageMult = 1, Trait = "Cloak", CloakDelay = 2,
	},
}

-- GUNS -------------------------------------------------------
--  Damage, Speed (studs/s), Life (s), MaxBullets on screen, Cooldown (s)
--  Pellets + Spread (radians, fan) | Parallel (side offset for multi-barrel)
--  Jitter (random aim wobble) | MaxBounces (nil = infinite)
--  BounceSpeedMult/MaxSpeed (speeds up every bounce) | Radius (bullet size)
Items.Guns = {
	{
		Id = "classic", Name = "Classic", Price = 0,
		Desc = "The original. Bullets bounce until they fizzle out.",
		Damage = 100, Speed = 40, Life = 9, MaxBullets = 5, Cooldown = 0.25, Radius = 0.4,
		Barrel = { Length = 2.6, Width = 0.5, Count = 1 },
	},
	{
		Id = "twin", Name = "Twin", Price = 300,
		Desc = "Two barrels, two bullets side by side.",
		Damage = 55, Speed = 42, Life = 7, MaxBullets = 10, Cooldown = 0.3, Radius = 0.35,
		Pellets = 2, Parallel = 0.7,
		Barrel = { Length = 2.4, Width = 0.4, Count = 2 },
	},
	{
		Id = "shotgun", Name = "Shotgun", Price = 450,
		Desc = "Fan of 5 short-range pellets. Brutal up close.",
		Damage = 30, Speed = 46, Life = 1.4, MaxBullets = 15, Cooldown = 0.9, Radius = 0.3,
		Pellets = 5, Spread = 0.45,
		Barrel = { Length = 2.0, Width = 0.8, Count = 1 },
	},
	{
		Id = "ricochet", Name = "Ricochet", Price = 500,
		Desc = "Slow at first, but gets 15% faster with every bounce.",
		Damage = 60, Speed = 26, Life = 14, MaxBullets = 4, Cooldown = 0.4, Radius = 0.45,
		BounceSpeedMult = 1.15, MaxSpeed = 90,
		Barrel = { Length = 2.2, Width = 0.6, Count = 1 },
	},
	{
		Id = "sniper", Name = "Sniper", Price = 650,
		Desc = "Lightning fast, heavy damage, but only bounces once.",
		Damage = 160, Speed = 120, Life = 3, MaxBullets = 2, Cooldown = 1.3, Radius = 0.3,
		MaxBounces = 1,
		Barrel = { Length = 3.8, Width = 0.35, Count = 1 },
	},
	{
		Id = "minigun", Name = "Minigun", Price = 800,
		Desc = "Hold fire to spray a wobbly stream of small bullets.",
		Damage = 18, Speed = 50, Life = 2.5, MaxBullets = 25, Cooldown = 0.07, Radius = 0.25,
		Jitter = 0.1,
		Barrel = { Length = 2.8, Width = 0.7, Count = 1 },
	},
	{
		Id = "cannon", Name = "Heavy Cannon", Price = 1000,
		Desc = "Huge slow cannonballs. 3 bounces, massive damage.",
		Damage = 140, Speed = 24, Life = 8, MaxBullets = 2, Cooldown = 1.5, Radius = 0.9,
		MaxBounces = 3,
		Barrel = { Length = 2.4, Width = 1.1, Count = 1 },
	},
}

-- COLORS (skins) ---------------------------------------------
Items.Colors = {
	{ Id = "red",     Name = "Crimson",   Price = 0,    Color = Color3.fromRGB(230, 64, 64) },
	{ Id = "blue",    Name = "Azure",     Price = 0,    Color = Color3.fromRGB(77, 128, 255) },
	{ Id = "green",   Name = "Forest",    Price = 0,    Color = Color3.fromRGB(77, 204, 89) },
	{ Id = "yellow",  Name = "Canary",    Price = 0,    Color = Color3.fromRGB(242, 217, 64) },
	{ Id = "orange",  Name = "Tangerine", Price = 60,   Color = Color3.fromRGB(255, 140, 38) },
	{ Id = "purple",  Name = "Violet",    Price = 60,   Color = Color3.fromRGB(166, 89, 242) },
	{ Id = "cyan",    Name = "Cyan",      Price = 80,   Color = Color3.fromRGB(64, 230, 230) },
	{ Id = "pink",    Name = "Bubblegum", Price = 80,   Color = Color3.fromRGB(255, 128, 204) },
	{ Id = "white",   Name = "Ghost",     Price = 120,  Color = Color3.fromRGB(245, 245, 245) },
	{ Id = "black",   Name = "Shadow",    Price = 120,  Color = Color3.fromRGB(40, 40, 46) },
	{ Id = "mint",    Name = "Mint",      Price = 150,  Color = Color3.fromRGB(150, 255, 200) },
	{ Id = "camo",    Name = "Olive Drab", Price = 150, Color = Color3.fromRGB(96, 110, 60) },
	{ Id = "gold",    Name = "Gold",      Price = 400,  Color = Color3.fromRGB(255, 199, 51) },
	{ Id = "rainbow", Name = "Rainbow",   Price = 1500, Color = Color3.fromRGB(255, 255, 255), Rainbow = true },
}

-- MATERIALS --------------------------------------------------
Items.Materials = {
	{ Id = "plastic",  Name = "Plastic",       Price = 0,    Material = Enum.Material.SmoothPlastic },
	{ Id = "metal",    Name = "Metal",         Price = 100,  Material = Enum.Material.Metal },
	{ Id = "wood",     Name = "Wood",          Price = 100,  Material = Enum.Material.WoodPlanks },
	{ Id = "plate",    Name = "Diamond Plate", Price = 200,  Material = Enum.Material.DiamondPlate },
	{ Id = "rust",     Name = "Rusted",        Price = 200,  Material = Enum.Material.CorrodedMetal },
	{ Id = "marble",   Name = "Marble",        Price = 300,  Material = Enum.Material.Marble },
	{ Id = "ice",      Name = "Ice",           Price = 350,  Material = Enum.Material.Ice },
	{ Id = "foil",     Name = "Foil",          Price = 450,  Material = Enum.Material.Foil },
	{ Id = "glass",    Name = "Glass",         Price = 500,  Material = Enum.Material.Glass, Transparency = 0.35 },
	{ Id = "neon",     Name = "Neon",          Price = 800,  Material = Enum.Material.Neon },
	{ Id = "force",    Name = "Force Field",   Price = 1200, Material = Enum.Material.ForceField },
}

-- Defaults every new player owns
Items.Defaults = {
	Tanks = "rookie",
	Guns = "classic",
	Colors = "red",
	Materials = "plastic",
}

-- lookup tables
local byId = {}
for _, cat in Items.Categories do
	byId[cat] = {}
	for i, item in Items[cat] do
		item.Index = i
		byId[cat][item.Id] = item
	end
end

function Items.Get(category: string, id: string?)
	local list = byId[category]
	if not list then return nil end
	return list[id or ""]
end

-- Gets the item, falling back to the default if the id is missing/invalid
function Items.GetOr(category: string, id: string?)
	return Items.Get(category, id) or Items.Get(category, Items.Defaults[category])
end

function Items.HitRadius(tank)
	return (tank.Hull.X + tank.Hull.Z) / 4
end

function Items.RainbowColor(phase: number?): Color3
	return Color3.fromHSV((os.clock() * 0.25 + (phase or 0)) % 1, 0.75, 1)
end

return Items
