-- Builds tank models out of parts. Used for player characters (server)
-- and for the shop preview (client).
local Items = require(script.Parent.Items)

local TankBuilder = {}

TankBuilder.HIP_HEIGHT = 0.5

local function part(name: string, size: Vector3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Shape = shape or Enum.PartType.Block
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	return p
end

-- Tint levels: 1 = main color, 0.8 = barrel, 0.45 = treads
local function setTint(p: BasePart, level: number)
	p:SetAttribute("Tint", level)
end

-- Builds a tank. If asCharacter is true the root part gets a Humanoid so it can be a player character.
function TankBuilder.build(tankId: string, gunId: string, colorId: string, materialId: string, asCharacter: boolean?): Model
	local tank = Items.GetOr("Tanks", tankId)
	local gun = Items.GetOr("Guns", gunId)
	local hull = tank.Hull

	local model = Instance.new("Model")
	model.Name = "Tank"

	-- the hull is the root part (and the only part that collides)
	local root = part("HumanoidRootPart", hull)
	root.CanCollide = true
	root.CanQuery = true
	root.Massless = false
	setTint(root, 1)
	root.Parent = model
	model.PrimaryPart = root

	local function attach(p: BasePart, offset: CFrame)
		p.CFrame = root.CFrame * offset
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = p
		w.Parent = p
		p.Parent = model
	end

	-- treads (stick down to the ground)
	local treadH = hull.Y * 0.8 + TankBuilder.HIP_HEIGHT
	for _, side in { -1, 1 } do
		local t = part("Tread", Vector3.new(0.7, treadH, hull.Z * 1.06))
		setTint(t, 0.45)
		attach(t, CFrame.new(side * (hull.X / 2 - 0.15), -hull.Y / 2 - TankBuilder.HIP_HEIGHT + treadH / 2, 0))
	end

	-- turret dome (cylinder axis is X, rotate to vertical)
	local turretD = math.min(hull.X, hull.Z) * 0.62
	local turret = part("Turret", Vector3.new(0.7, turretD, turretD), Enum.PartType.Cylinder)
	setTint(turret, 1.15)
	attach(turret, CFrame.new(0, hull.Y / 2 + 0.3, 0.2) * CFrame.Angles(0, 0, math.pi / 2))

	-- barrel(s) point forward (-Z)
	local b = gun.Barrel
	for i = 1, b.Count do
		local offsetX = 0
		if b.Count > 1 then
			offsetX = (i - (b.Count + 1) / 2) * (gun.Parallel or 0.6)
		end
		local barrel = part("Barrel", Vector3.new(b.Width, b.Width, b.Length))
		setTint(barrel, 0.8)
		attach(barrel, CFrame.new(offsetX, hull.Y / 2 + 0.3, 0.2 - turretD / 2 - b.Length / 2 + 0.3))
	end

	if asCharacter then
		local hum = Instance.new("Humanoid")
		hum.HipHeight = TankBuilder.HIP_HEIGHT
		hum.WalkSpeed = tank.Speed
		hum.UseJumpPower = true
		hum.JumpPower = 0
		hum.AutoRotate = false
		hum.RequiresNeck = false
		hum.BreakJointsOnDeath = false
		hum.MaxHealth = math.huge
		hum.Health = math.huge
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.Parent = model
	end

	model:SetAttribute("TankId", tank.Id)
	model:SetAttribute("GunId", gun.Id)
	TankBuilder.paint(model, colorId, materialId)
	return model
end

-- Re-applies color + material to every tinted part. `overrideColor` is used for rainbow animation.
function TankBuilder.paint(model: Model, colorId: string, materialId: string, overrideColor: Color3?)
	local colorItem = Items.GetOr("Colors", colorId)
	local matItem = Items.GetOr("Materials", materialId)
	local base = overrideColor or colorItem.Color
	if colorItem.Rainbow and not overrideColor then
		base = Items.RainbowColor()
	end
	local h, s, v = base:ToHSV()
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			local level = p:GetAttribute("Tint")
			if level then
				p.Color = Color3.fromHSV(h, s, math.clamp(v * level, 0, 1))
				p.Material = matItem.Material
				p.Transparency = matItem.Transparency or 0
			end
		end
	end
	model:SetAttribute("ColorId", colorItem.Id)
	model:SetAttribute("MaterialId", matItem.Id)
end

-- Turns a destroyed tank into a burnt-out wreck
function TankBuilder.wreck(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.Color = Color3.fromRGB(45, 42, 40)
			d.Material = Enum.Material.CorrodedMetal
			d.Transparency = 0
			d:SetAttribute("Tint", nil)
		elseif d:IsA("Humanoid") or d:IsA("BillboardGui") then
			d:Destroy()
		end
	end
	model.Name = "Wreck"
	model:SetAttribute("ColorId", nil)
end

return TankBuilder
