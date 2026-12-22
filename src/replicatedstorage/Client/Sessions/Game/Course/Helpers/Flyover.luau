--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- PACKAGES
local Ripple = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Ripple")) :: any

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CourseModel = require(Shared:WaitForChild("Game"):WaitForChild("Course"):WaitForChild("CourseModel"))
local Definitions = Shared:WaitForChild("Definitions"):WaitForChild("Game")
local FlyoverConfig = require(Definitions:WaitForChild("Course"):WaitForChild("FlyoverConfig"))
local State = ReplicatedStorage:WaitForChild("Client"):WaitForChild("State"):WaitForChild("Game")
local CourseState = require(State:WaitForChild("Course"):WaitForChild("CourseState"))

-- TYPES
type Shot = {
	Start: CFrame,
	Drift: Vector3, -- world studs over the shot
}

-- CONSTANTS
local STEP_NAME = "CourseFlyover"

local Flyover = {}
Flyover.__index = Flyover

function Flyover.new()
	local self = setmetatable({}, Flyover)
	self.Progress = Ripple.createMotion(0) -- 0 -> 1 across the current shot
	self.Shot = nil :: Shot?
	self.Course = nil :: string?
	self.Thread = nil :: thread?
	self.Bound = false
	self.SavedFov = nil :: number?
	return self
end

--- Starts (or switches to) CourseName's shots. Already showing it: carries on.
function Flyover:Play(CourseName: string)
	if self.Thread and self.Course == CourseName then
		return
	end
	self:Hold()
	self.Course = CourseName
	if not self.Bound then
		self.Bound = true
		self.SavedFov = workspace.CurrentCamera.FieldOfView
		RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 2, function(DeltaTime)
			self:_Step(DeltaTime)
		end)
	end
	self.Thread = task.spawn(function()
		self:_Run(CourseName)
	end)
end

--- Stops cutting between shots, but keeps the camera where it is (while a run starts).
function Flyover:Hold()
	if self.Thread then
		task.cancel(self.Thread)
		self.Thread = nil
	end
end

--- Gives the camera back to the game.
function Flyover:Stop()
	self:Hold()
	self.Course = nil
	self.Shot = nil
	if not self.Bound then
		return
	end
	self.Bound = false
	RunService:UnbindFromRenderStep(STEP_NAME)
	local Camera = workspace.CurrentCamera
	Camera.CameraType = Enum.CameraType.Custom
	Camera.FieldOfView = self.SavedFov or Camera.FieldOfView
end

function Flyover:_Run(CourseName: string)
	local Index = 0
	while true do
		local Course = CourseModel.GetCourse(CourseName)
		local Shots = if Course then self:_GetShots(Course) else {}
		if #Shots == 0 then
			return
		end
		Index = Index % #Shots + 1
		CourseState.SetCurtain(true)
		task.wait(FlyoverConfig.CurtainTime)
		self.Shot = Shots[Index]
		self.Progress:set(0)
		self.Progress:linear(1, { speed = 1 / FlyoverConfig.ShotTime })
		CourseState.SetCurtain(false)
		task.wait(FlyoverConfig.ShotTime)
	end
end

--- The course's Shot markers, or one shot behind and above the Spawn when it has none.
function Flyover:_GetShots(Course: Model): { Shot }
	local Shots = {}
	for _, Marker in CourseModel.GetShots(Course) do
		table.insert(Shots, {
			Start = Marker.CFrame,
			Drift = Marker.CFrame:VectorToWorldSpace(Marker.Drift or FlyoverConfig.Drift),
		})
	end
	local Spawn = CourseModel.GetSpawn(Course)
	local Axis = CourseModel.GetAxis(Course)
	if #Shots == 0 and Spawn and Axis then
		local Fallback = FlyoverConfig.Fallback
		local Eye = Spawn.Position - Axis * Fallback.Back + Vector3.yAxis * Fallback.Height
		local Start = CFrame.lookAt(Eye, Spawn.Position + Axis * Fallback.Ahead)
		table.insert(Shots, { Start = Start, Drift = Start:VectorToWorldSpace(FlyoverConfig.Drift) })
	end
	return Shots
end

function Flyover:_Step(DeltaTime: number)
	local Shot = self.Shot
	if not Shot then
		return
	end
	local Progress: number = self.Progress:step(DeltaTime)
	local Camera = workspace.CurrentCamera
	Camera.CameraType = Enum.CameraType.Scriptable
	Camera.CFrame = Shot.Start + Shot.Drift * Progress
	Camera.FieldOfView = FlyoverConfig.FieldOfView
end

function Flyover:Destroy()
	self:Stop()
	self.Progress:destroy()
end

return Flyover
