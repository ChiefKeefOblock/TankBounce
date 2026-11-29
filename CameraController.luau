-- Fixed top-down camera that always fits the whole arena on screen (like the original game).
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ArenaClient = require(script.Parent.ArenaClient)

local CameraController = {}

function CameraController.Init()
	RunService:BindToRenderStep("TankCamera", Enum.RenderPriority.Camera.Value + 1, function()
		local cam = workspace.CurrentCamera
		if not cam then return end
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = 35
		local w, d = ArenaClient.Size()
		local vp = cam.ViewportSize
		local aspect = vp.X / math.max(vp.Y, 1)
		-- leave room for the top bar and bottom HUD
		local halfV = math.max((d / 2 + 2) * 1.18, (w / 2 + 2) / aspect)
		local height = halfV / math.tan(math.rad(cam.FieldOfView) / 2) + Config.WallHeight
		cam.CFrame = CFrame.lookAt(Vector3.new(0, height, 0), Vector3.zero, Vector3.new(0, 0, -1))
	end)
end

return CameraController
