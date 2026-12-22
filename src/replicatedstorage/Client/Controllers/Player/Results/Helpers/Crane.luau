--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- PACKAGES
local Ripple = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Ripple")) :: any

-- MODULES
local Definitions = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Definitions"):WaitForChild("Player")
local ResultsConfig = require(Definitions:WaitForChild("Results"):WaitForChild("ResultsConfig"))

-- CONSTANTS
local STEP_NAME = "ResultsCrane"
local FLAT = Vector3.new(1, 0, 1)

local Crane = {}
Crane.__index = Crane

function Crane.new()
	local self = setmetatable({}, Crane)
	self.Active = false
	self.Target = nil :: BasePart?
	self.Angle = 0
	self.Eye = nil :: any
	self.Look = nil :: any
	return self
end

--- Takes the camera and cranes up over Target (the body).
function Crane:Start(Target: BasePart)
	if self.Active then
		return
	end
	self.Active = true
	self.Target = Target
	local Camera = workspace.CurrentCamera
	local From = Camera.CFrame.Position
	local Away = (From - Target.Position) * FLAT
	if Away.Magnitude < 1e-3 then
		Away = -Camera.CFrame.LookVector * FLAT
	end
	self.Angle = math.atan2(Away.Z, Away.X) -- start circling from the side we're already on
	self.Eye = Ripple.createMotion(From)
	self.Look = Ripple.createMotion(Camera.Focus.Position)
	Camera.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 2, function(DeltaTime)
		self:_Step(DeltaTime)
	end)
end

--- Restore = give the camera back to the character (else it stays put for whoever takes it next).
function Crane:Stop(Restore: boolean)
	if not self.Active then
		return
	end
	self.Active = false
	RunService:UnbindFromRenderStep(STEP_NAME)
	self.Eye:destroy()
	self.Look:destroy()
	if Restore then
		workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	end
end

function Crane:_Step(DeltaTime: number)
	local Config = ResultsConfig.Camera
	local Target = self.Target :: BasePart
	self.Angle += math.rad(Config.OrbitSpeed) * DeltaTime
	local Center = Target.Position
	local Out = Vector3.new(math.cos(self.Angle), 0, math.sin(self.Angle)) * Config.Back
	self.Eye:spring(Center + Out + Vector3.yAxis * Config.Height, Config.Spring)
	self.Look:spring(Center - Vector3.yAxis * Config.Drop, Config.Spring)
	local Camera = workspace.CurrentCamera
	Camera.CameraType = Enum.CameraType.Scriptable
	Camera.CFrame = CFrame.lookAt(self.Eye:step(DeltaTime), self.Look:step(DeltaTime))
end

function Crane:Destroy()
	self:Stop(true)
end

return Crane
