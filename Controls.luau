-- Tank-style driving: forward/back + rotate (like the original LÖVE game).
-- Keyboard: WASD or Arrows, Space/F/Left-click to fire.
-- Gamepad: left stick drives, RT or A fires.
-- Touch: thumbstick (tank turns toward where you push, then drives) + on-screen FIRE button.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Items"))

local Controls = {}

local player = Players.LocalPlayer
local held: { [any]: boolean } = {}
local lastFire = 0
local yaw = 0
local currentChar: Model? = nil
local touchMode = false

local FIRE_KEYS = {
	[Enum.KeyCode.Space] = true,
	[Enum.KeyCode.F] = true,
	[Enum.KeyCode.ButtonA] = true,
}

local function key(k: Enum.KeyCode): boolean
	return UserInputService:IsKeyDown(k)
end

local function setupCharacter(char: Model)
	currentChar = char
	local root = char:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	local hum = char:WaitForChild("Humanoid", 5) :: Humanoid?
	if not (root and hum) then return end
	local _, y, _ = root.CFrame:ToOrientation()
	yaw = y
	hum.AutoRotate = false
	for _, state in {
		Enum.HumanoidStateType.Jumping, Enum.HumanoidStateType.FallingDown,
		Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.Climbing,
		Enum.HumanoidStateType.Swimming, Enum.HumanoidStateType.Seated,
	} do
		hum:SetStateEnabled(state, false)
	end
end

function Controls.Init(remotes: Folder)
	touchMode = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

	local PlayerModule = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
	local defaultControls = PlayerModule:GetControls()
	Controls.defaultControls = defaultControls
	if not touchMode then
		defaultControls:Disable()
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then return end
		if FIRE_KEYS[input.KeyCode] then held[input.KeyCode] = true end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then held.Mouse = true end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if FIRE_KEYS[input.KeyCode] then held[input.KeyCode] = nil end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then held.Mouse = nil end
	end)

	-- RT on gamepads + the on-screen FIRE button on touch devices
	ContextActionService:BindAction("TankFire", function(_, state)
		if state == Enum.UserInputState.Begin then
			held.Action = true
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			held.Action = nil
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.ButtonR2)
	ContextActionService:SetTitle("TankFire", "FIRE")
	ContextActionService:SetPosition("TankFire", UDim2.new(1, -150, 1, -150))

	player.CharacterAdded:Connect(setupCharacter)
	if player.Character then task.spawn(setupCharacter, player.Character) end

	RunService:BindToRenderStep("TankDrive", Enum.RenderPriority.Input.Value + 1, function(dt)
		local char = player.Character
		if not char or char ~= currentChar then return end
		local root = char.PrimaryPart
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not (root and hum) then return end
		local tank = Items.GetOr("Tanks", char:GetAttribute("TankId"))
		local gun = Items.GetOr("Guns", char:GetAttribute("GunId"))

		if touchMode then
			-- read the on-screen thumbstick ourselves (the camera looks straight down, so
			-- Roblox's camera-relative movement can't be trusted). Screen up = -Z, right = +X.
			local mv = Controls.defaultControls:GetMoveVector()
			local dir = Vector3.new(mv.X, 0, mv.Z)
			if dir.Magnitude > 0.1 then
				local target = math.atan2(-dir.X, -dir.Z)
				local diff = (target - yaw + math.pi) % (2 * math.pi) - math.pi
				local maxTurn = tank.Turn * dt
				yaw += math.clamp(diff, -maxTurn, maxTurn)
				root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
				local facing = math.abs(diff) < math.rad(60)
				hum:Move(facing and root.CFrame.LookVector * math.min(1, dir.Magnitude) or Vector3.zero, false)
			else
				hum:Move(Vector3.zero, false)
			end
		else
			local throttle, turn = 0, 0
			local typing = UserInputService:GetFocusedTextBox() ~= nil
			if not typing then
				if key(Enum.KeyCode.W) or key(Enum.KeyCode.Up) then throttle += 1 end
				if key(Enum.KeyCode.S) or key(Enum.KeyCode.Down) then throttle -= 1 end
				if key(Enum.KeyCode.A) or key(Enum.KeyCode.Left) then turn -= 1 end
				if key(Enum.KeyCode.D) or key(Enum.KeyCode.Right) then turn += 1 end
			end
			for _, inputObj in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
				if inputObj.KeyCode == Enum.KeyCode.Thumbstick1 and inputObj.Position.Magnitude > 0.2 then
					throttle += inputObj.Position.Y
					turn += inputObj.Position.X
				end
			end
			throttle = math.clamp(throttle, -1, 1)
			turn = math.clamp(turn, -1, 1)

			yaw -= turn * tank.Turn * dt
			root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
			local mag = throttle >= 0 and throttle or throttle * 0.7 -- reversing is slower
			hum:Move(root.CFrame.LookVector * mag, false)
		end

		-- firing (held = auto-fire at the gun's rate; the server double-checks everything)
		if next(held) ~= nil and (char:GetAttribute("Ammo") or 0) > 0 and os.clock() - lastFire >= gun.Cooldown then
			lastFire = os.clock()
			remotes.Fire:FireServer()
		end
	end)
end

return Controls
