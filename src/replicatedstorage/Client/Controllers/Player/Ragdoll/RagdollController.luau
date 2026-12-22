--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Charm = require(Packages:WaitForChild("charm")) :: any
local Janitor = require(Packages:WaitForChild("Janitor"))
local Networker = require(Packages:WaitForChild("Networker"))
local Signal = require(Packages:WaitForChild("Signal"))

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Definitions = Shared:WaitForChild("Definitions"):WaitForChild("Player")
local RagdollConfig = require(Definitions:WaitForChild("Ragdoll"):WaitForChild("RagdollConfig"))
local RagdollRig = require(Shared:WaitForChild("Player"):WaitForChild("Ragdoll"):WaitForChild("RagdollRig"))
local RagdollSeat = require(Shared:WaitForChild("Player"):WaitForChild("Ragdoll"):WaitForChild("RagdollSeat"))
local Client = ReplicatedStorage:WaitForChild("Client")
local CourseState = require(Client:WaitForChild("State"):WaitForChild("Game"):WaitForChild("Course"):WaitForChild("CourseState"))
local RagdollState = require(Client:WaitForChild("State"):WaitForChild("Player"):WaitForChild("Ragdoll"):WaitForChild("RagdollState"))
local InputActions = require(Client:WaitForChild("Core"):WaitForChild("Input"):WaitForChild("InputActions"))
local CameraFollow = require(script.Parent.Helpers.CameraFollow)
local Throw = require(script.Parent.Helpers.Throw)
local StatesFolder = script.Parent.States
local StateClasses = {
	Standing = require(StatesFolder.StandingState),
	Riding = require(StatesFolder.RidingState),
	Limp = require(StatesFolder.LimpState),
	GettingUp = require(StatesFolder.GettingUpState),
} :: { [string]: any }

-- TYPES
export type CrashOptions = {
	ThroughWall: boolean?,
	CarLaunch: { [string]: number }?, -- a car hit us: thrown its way instead
	Direction: Vector3?, -- which way CarLaunch throws
}

local RagdollController = {}
RagdollController.__index = RagdollController

function RagdollController.new(Character: Model, Manager)
	local self = setmetatable({}, RagdollController)
	self.Character = Character
	self.Manager = Manager
	self.Janitor = Janitor.new()
	self.Humanoid = Character:WaitForChild("Humanoid") :: Humanoid
	self.Root = Character:WaitForChild("HumanoidRootPart") :: BasePart
	self.DriveSteer = 0 -- what the driver does (-1..1), shown by RidingState's pose
	self.DriveThrottle = 0
	self.RideGravity = 1 -- the vehicle's gravity scale while riding (RidingState applies it to the body)
	self.Thrown = self.Janitor:Add(Signal.new(), "Destroy") -- (RamSpeed: number?): the body was just thrown
	self.Steerable = false
	self.Airborne = false -- limp with no ground under the body (LimpState writes it)

	self.States = {} :: { [string]: any }
	for Name, Class in StateClasses do
		self.States[Name] = self.Janitor:Add(Class.new(self), "Destroy")
	end
	self.Current = self.States.Standing
	self.CameraFollow = self.Janitor:Add(CameraFollow.new(self.Humanoid, self.Root), "Destroy")
	return self
end

function RagdollController:Initialize()
	-- A new character takes the camera (the last one may have left it on its ragdoll focus).
	local Camera = workspace.CurrentCamera
	Camera.CameraSubject = self.Humanoid
	self.Networker = Networker.client.new("RagdollService", self)
	self.AirContext = InputActions.GetContext("Air")
	self.AirAction = InputActions.GetAction("Air", "Steer")
	self.Janitor:Add(Charm.subscribe(CourseState.Phase, function()
		self:_UpdateSteer()
	end))
	self.Janitor:Add(function()
		self:_SetSteerable(false)
	end)
	self.Janitor:Add(RunService.PreSimulation:Connect(function(DeltaTime)
		self.Current:Step(DeltaTime)
	end))
end

--- Server -> client. Limp, optionally thrown at Velocity.
function RagdollController:Ragdolled(Velocity: Vector3?)
	self:_ChangeState("Limp", Velocity)
	self.Thrown:Fire()
end

--- Server -> client. Seated on a vehicle (the server already holds the root on the seat).
function RagdollController:Riding()
	self:_ChangeState("Riding")
end

--- The car crashed: let go of the seat and fly.
function RagdollController:Crash(Velocity: Vector3, How: CrashOptions)
	if self.Current.Name ~= "Riding" then
		return
	end
	local Speed = Velocity.Magnitude
	local Thrown, Flip = Throw.FromHit(Velocity, RagdollConfig.CrashLaunch)
	if How.CarLaunch then
		Thrown, Flip = Throw.FromCar(Speed, How.CarLaunch, How.Direction)
	elseif How.ThroughWall then
		Thrown, Flip = Throw.Scatter(Thrown, Flip, Speed)
	end
	RagdollSeat.SetSeatHold(self.Character, false)
	self:_ChangeState("Limp", Thrown, Flip)
	self.Thrown:Fire()
	self.Networker:fire("Crashed")
end

--- Something hit the body while it was lying around.
function RagdollController:Rammed(Velocity: Vector3, Hit: { [string]: number }, CarLaunch: { [string]: number }?)
	-- once the run has ended the body lies still behind the results (traffic kept tossing it)
	if self.Current.Name ~= "Limp" or CourseState.Phase() ~= "Driving" then
		return
	end
	local Speed = Velocity.Magnitude
	local Thrown, Flip = Throw.FromHit(Velocity, Hit)
	if CarLaunch then
		Thrown, Flip = Throw.FromCar(Speed, CarLaunch)
	end
	RagdollRig.Launch(self.Character, Thrown, Flip)
	self.Thrown:Fire(Speed)
end

--- VehicleController, every step while driving: steer and throttle input (-1..1).
function RagdollController:SetDriveInput(Steer: number, Throttle: number)
	self.DriveSteer = Steer
	self.DriveThrottle = Throttle
end

--- VehicleController, every step while driving: the vehicle's gravity scale (CarPhysics:GetGravityScale).
function RagdollController:SetRideGravity(Scale: number)
	self.RideGravity = Scale
end

--- Server -> client. Spring back to standing (the joints go kinematic here first, see GettingUpState).
function RagdollController:GettingUp()
	self:_ChangeState("GettingUp")
end

--- GettingUpState: the body is standing again.
function RagdollController:StoodUp()
	self:_ChangeState("Standing")
	self.Networker:fire("StoodUp")
end

--- Thrown and off the ground (ComboController: airtime, flips).
function RagdollController:IsAirborne(): boolean
	return self.Airborne
end

--- LimpState: whether the player may steer the body in the air.
function RagdollController:CanSteer(): boolean
	return self.Steerable
end

--- LimpState: the Air.Steer input (X = right, Y = forward).
function RagdollController:GetAirInput(): Vector2
	local Action = self.AirAction
	return if Action then Action:GetState() :: Vector2 else Vector2.zero
end

--- Steering is on while limp during a run (not lying behind the results).
function RagdollController:_UpdateSteer()
	self:_SetSteerable(self.Current.Name == "Limp" and CourseState.Phase() == "Driving")
end

function RagdollController:_SetSteerable(Steerable: boolean)
	if self.Steerable == Steerable then
		return
	end
	self.Steerable = Steerable
	if self.AirContext then
		self.AirContext.Enabled = Steerable
	end
	RagdollState.SetSteerable(Steerable)
end

--- "Standing" / "Riding" / "Limp" / "GettingUp".
function RagdollController:GetState(): string
	return self.Current.Name
end

function RagdollController:_ChangeState(Name: string, ...: any)
	self.Current:Exit()
	self.Airborne = false
	self.Current = self.States[Name]
	self.Current:Enter(...)
	self:_UpdateSteer()
	-- A ragdoll's camera follows a smoothed point, not the bouncing hips (Helpers/CameraFollow).
	self.CameraFollow:SetLead(if Name == "Riding" then RagdollConfig.CameraRideLead else 0)
	if Name == "Standing" then
		self.CameraFollow:Stop()
	else
		self.CameraFollow:Start()
	end
end

function RagdollController:Destroy()
	self.Networker:destroy()
	self.Janitor:Destroy()
end

return RagdollController
