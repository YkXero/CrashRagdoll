--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Janitor = require(Packages:WaitForChild("Janitor"))
local Ripple = require(Packages:WaitForChild("Ripple")) :: any

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Definitions = Shared:WaitForChild("Definitions"):WaitForChild("Player")
local CameraConfig = require(Definitions:WaitForChild("Camera"):WaitForChild("CameraConfig"))

-- CONSTANTS
local UNDO_STEP = "CameraImpactUndo"
local APPLY_STEP = "CameraImpactApply"

local CameraController = {}
CameraController.__index = CameraController

function CameraController.new(Character: Model, Manager)
	local self = setmetatable({}, CameraController)
	self.Character = Character
	self.Manager = Manager
	self.Janitor = Janitor.new()
	self.Trauma = Ripple.createMotion(0)
	self.Lurch = Ripple.createMotion(Vector3.zero) -- studs, camera space
	self.Fov = Ripple.createMotion(0) -- degrees added
	self.Applied = CFrame.identity
	self.FovApplied = 0
	self.Seed = math.random() * 1000
	return self
end

function CameraController:Initialize()
	RunService:BindToRenderStep(UNDO_STEP, Enum.RenderPriority.Camera.Value - 1, function()
		self:_Undo()
	end)
	RunService:BindToRenderStep(APPLY_STEP, Enum.RenderPriority.Camera.Value + 1, function(DeltaTime)
		self:_Apply(DeltaTime)
	end)
	self.Janitor:Add(function()
		RunService:UnbindFromRenderStep(UNDO_STEP)
		RunService:UnbindFromRenderStep(APPLY_STEP)
		self:_Undo()
		self.Trauma:destroy()
		self.Lurch:destroy()
		self.Fov:destroy()
	end)
end

--- A hit pushing us along Push (world, unit), Strength studs/s of damage (Helpers/Damage).
function CameraController:Impact(Push: Vector3, Strength: number)
	if Strength < CameraConfig.MinStrength then
		return
	end
	local Amount = math.clamp(Strength / CameraConfig.FullStrength, 0, 1)
	self.Trauma:set(math.min(self.Trauma:get() + Amount, 1))
	self.Trauma:spring(0, CameraConfig.Shake.Decay)

	local Lurch = CameraConfig.Lurch
	local Camera = workspace.CurrentCamera
	local Ahead = Camera.CFrame:VectorToObjectSpace(-Push)
	self.Lurch:spring(Vector3.zero, Lurch.Spring)
	self.Lurch:impulse(Ahead * math.min(Strength * Lurch.PerSpeed, Lurch.MaxSpeed) / 1000) -- Ripple: per ms

	local Fov = CameraConfig.Fov
	self.Fov:spring(0, Fov.Spring)
	self.Fov:impulse(math.min(Strength * Fov.PerSpeed, Fov.MaxSpeed) / 1000)
end

--- Takes last frame's kick back off, so the camera scripts work from the real view.
function CameraController:_Undo()
	local Camera = workspace.CurrentCamera
	if self.Applied ~= CFrame.identity then
		Camera.CFrame *= self.Applied:Inverse()
		self.Applied = CFrame.identity
	end
	if self.FovApplied ~= 0 then
		Camera.FieldOfView -= self.FovApplied
		self.FovApplied = 0
	end
end

function CameraController:_Apply(DeltaTime: number)
	local Trauma: number = self.Trauma:step(DeltaTime)
	local Lurch: Vector3 = self.Lurch:step(DeltaTime)
	local Fov: number = self.Fov:step(DeltaTime)
	if Trauma <= 1e-3 and Lurch.Magnitude <= 1e-3 and math.abs(Fov) <= 1e-2 then
		return
	end
	local Shake = CameraConfig.Shake
	local Time = os.clock() * Shake.Frequency + self.Seed
	local Size = Trauma * Trauma
	local Angles = Vector3.new(math.noise(Time, 0.3), math.noise(Time, 7.1), math.noise(Time, 13.7)) * 2 * Size
	local Offset = CFrame.new(Lurch)
		* CFrame.Angles(math.rad(Angles.X * Shake.MaxAngle.X), math.rad(Angles.Y * Shake.MaxAngle.Y), math.rad(Angles.Z * Shake.MaxAngle.Z))
	local Camera = workspace.CurrentCamera
	Camera.CFrame *= Offset
	self.Applied = Offset
	Camera.FieldOfView += Fov
	self.FovApplied = Fov
end

function CameraController:Destroy()
	self.Janitor:Destroy()
end

return CameraController
