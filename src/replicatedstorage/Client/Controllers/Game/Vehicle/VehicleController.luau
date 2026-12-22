--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Janitor = require(Packages:WaitForChild("Janitor"))
local Networker = require(Packages:WaitForChild("Networker"))
local Signal = require(Packages:WaitForChild("Signal"))

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local VehicleDefinitions = Shared:WaitForChild("Definitions"):WaitForChild("Game"):WaitForChild("Vehicle")
local DamageConfig = require(VehicleDefinitions:WaitForChild("DamageConfig"))
local VehicleConfig = require(VehicleDefinitions:WaitForChild("VehicleConfig"))
local VehicleModel = require(Shared:WaitForChild("Game"):WaitForChild("Vehicle"):WaitForChild("VehicleModel"))
local Log = require(Shared:WaitForChild("Core"):WaitForChild("Logging"):WaitForChild("Log"))
local Client = ReplicatedStorage:WaitForChild("Client")
local InputActions = require(Client:WaitForChild("Core"):WaitForChild("Input"):WaitForChild("InputActions"))
local VehicleState = require(Client:WaitForChild("State"):WaitForChild("Game"):WaitForChild("Vehicle"):WaitForChild("VehicleState"))
local CarPhysics = require(script.Parent.Helpers.CarPhysics)
local Damage = require(script.Parent.Helpers.Damage)

-- TYPES
type Crash = {
	Kind: "Breakable" | "Solid" | "Land" | "Flip" | "Rammed",
	WallContact: Vector3?, -- where it hit a breakable
	CarLaunch: { [string]: number }?, -- rammed by a car: how that throws the rider
	Direction: Vector3?,
}

-- CONSTANTS
local INPUT_CONTEXT = "Vehicle"
local VEHICLE_WAIT = 5 -- seconds to wait for the vehicle to replicate
local UPSIDE_DOWN = 0 -- chassis UpVector.Y below this counts as upside down

local VehicleController = {}
VehicleController.__index = VehicleController

function VehicleController.new(Character: Model, Manager)
	local self = setmetatable({}, VehicleController)
	self.Character = Character
	self.Manager = Manager
	self.Janitor = Janitor.new()
	self.DriveJanitor = self.Janitor:Add(Janitor.new(), "Destroy")
	self.Hit = self.Janitor:Add(Signal.new(), "Destroy") -- (Point, Push, Strength): every hit the vehicle takes (BonesController)
	return self
end

function VehicleController:Initialize()
	self.RagdollController = self.Manager:GetController(self.Character, "RagdollController")
	self.CameraController = self.Manager:GetController(self.Character, "CameraController")
	self.Context = InputActions.GetContext(INPUT_CONTEXT)
	self.Steer = InputActions.GetAction(INPUT_CONTEXT, "Steer")
	self.Throttle = InputActions.GetAction(INPUT_CONTEXT, "Throttle")
	self.Networker = Networker.client.new("VehicleService", self)
end

--- Server -> client. We're seated on our vehicle: start driving it.
function VehicleController:Driving(VehicleName: string, VehicleId: string)
	self:_StopDriving()
	local Stats = VehicleConfig[VehicleId]
	local Folder = workspace:WaitForChild(VehicleModel.Folder, VEHICLE_WAIT)
	local Vehicle = Folder and Folder:WaitForChild(VehicleName, VEHICLE_WAIT)
	if not Stats or not Vehicle or not Vehicle:IsA("Model") then
		Log.warn(`[VehicleController] {VehicleName} never arrived (folder {Folder}, stats {Stats ~= nil}): seated with no vehicle to drive`)
		return
	end
	local Chassis = VehicleModel.GetChassis(Vehicle)
	if not Chassis then
		Log.warn(`[VehicleController] {VehicleName} arrived without its chassis`)
		return
	end
	self:_SitOn(Vehicle)

	local Physics = CarPhysics.new(Vehicle, Stats, { Vehicle, self.Character })
	self.DriveJanitor:Add(Physics, "Destroy")
	local Wreck = self.DriveJanitor:Add(Damage.new(Vehicle, Physics, { Vehicle, self.Character }), "Destroy")
	self.Vehicle = Vehicle
	self.Stats = Stats
	self.Damage = Wreck
	self.Physics = Physics
	self.DriveJanitor:Add(function()
		self.Vehicle = nil
		self.Stats = nil
		self.Damage = nil
		self.Physics = nil
	end)
	self.Crashed = false
	self.UpsideDownTime = 0
	self.IgnoreHitsUntil = 0
	self.LastVelocity = Chassis.AssemblyLinearVelocity
	self.HitLoss = 0
	self.HitBefore = self.LastVelocity
	self.DriveJanitor:Add(Wreck.Hit:Connect(function(Point: Vector3, Push: Vector3, Strength: number)
		Physics:Jolt(Point, Push, Strength)
		self.CameraController:Impact(Push, Strength)
		self.Hit:Fire(Point, Push, Strength)
	end))

	self:_SetControls(true)
	self.DriveJanitor:Add(function()
		self:_SetControls(false)
	end)
	self.DriveJanitor:Add(RunService.PreSimulation:Connect(function(DeltaTime)
		local Steer = if self.Steer and not self.Crashed then self.Steer:GetState() :: number else 0
		local Throttle = if self.Throttle and not self.Crashed then self.Throttle:GetState() :: number else 0
		Physics:Step(DeltaTime, Steer, Throttle)
		self.RagdollController:SetDriveInput(Steer, Throttle)
		self.RagdollController:SetRideGravity(Physics:GetGravityScale())
	end))
	self.DriveJanitor:Add(RunService.PostSimulation:Connect(function(DeltaTime)
		-- damage first: a crash's slam changes the velocity it measures hits from
		Wreck:Step(DeltaTime)
		self:_CheckCrash(Chassis, Stats, DeltaTime)
	end))
end

--- The server's teleport can lose to the position we send back, so we sit down ourselves.
function VehicleController:_SitOn(Vehicle: Model)
	local Seat = VehicleModel.GetSeat(Vehicle)
	local Root = self.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local RootAttachment = Root and Root:FindFirstChild("RootAttachment") :: Attachment?
	if not Seat or not Root or not RootAttachment then
		return
	end
	Root.AssemblyLinearVelocity = Vector3.zero
	Root.AssemblyAngularVelocity = Vector3.zero
	self.Character:PivotTo(Seat.WorldCFrame * RootAttachment.CFrame:Inverse() * Root.CFrame:ToObjectSpace(self.Character:GetPivot()))
end

--- The vehicle we're driving (or the wreck we crashed, until the next one), if it still exists.
function VehicleController:GetVehicle(): Model?
	local Vehicle = self.Vehicle
	return if Vehicle and Vehicle.Parent then Vehicle else nil
end

function VehicleController:_CheckCrash(Chassis: BasePart, Stats, DeltaTime: number)
	local Velocity = Chassis.AssemblyLinearVelocity
	if self.Crashed or DeltaTime <= 0 then
		self.LastVelocity = Velocity
		return
	end
	local Flat = Vector3.new(1, 0, 1)
	local Decel = ((self.LastVelocity - Velocity) * Flat).Magnitude / DeltaTime
	local UpsideDown = Chassis.CFrame.UpVector.Y < UPSIDE_DOWN
	self.UpsideDownTime = if UpsideDown then self.UpsideDownTime + DeltaTime else 0

	-- what the world did to the vehicle this step (gravity added back); mostly up = the ground
	local Push = Velocity - self.LastVelocity + Vector3.yAxis * workspace.Gravity * DeltaTime
	local Lift = if Push.Magnitude > 1e-3 then Push.Unit.Y else 0
	local Grace = os.clock() < self.IgnoreHitsUntil
	local OffWheels = Push.Magnitude > 1e-3 and Push.Unit:Dot(Chassis.CFrame.UpVector) < Stats.LandUpright
	-- a hit = consecutive hard slow-down steps; it throws the rider only once it has cost CrashSpeed
	if Decel > Stats.CrashDecel and Lift < Stats.RampLift and not Grace then
		if self.HitLoss == 0 then
			self.HitBefore = self.LastVelocity
		end
		self.HitLoss += Decel * DeltaTime
	else
		self.HitLoss = 0
	end
	if self.HitLoss >= Stats.CrashSpeed then
		Log.print(`[VehicleController] crash: lost {math.round(self.HitLoss)} studs/s, lift {string.format("%.2f", Lift)}`)
		self:_Crash(self.HitBefore, { Kind = "Solid" })
	elseif Lift >= Stats.RampLift and Push.Magnitude > Stats.LandCrash and OffWheels and not Grace then
		Log.print(`[VehicleController] crash: landed off its wheels at {math.round(Push.Magnitude)}`)
		self:_Crash(self.LastVelocity, { Kind = "Land" })
	elseif self.UpsideDownTime > Stats.FlipTime then
		self:_Crash(self.LastVelocity, { Kind = "Flip" })
	end
	self.LastVelocity = Velocity
end

--- Hit a breakable hard enough to throw the rider.
function VehicleController:Eject(Velocity: Vector3, Contact: Vector3)
	if self.Vehicle and not self.Crashed then
		self:_Crash(Velocity, { Kind = "Breakable", WallContact = Contact })
	end
end

--- Same, for things that never break.
function VehicleController:CrashInto(Velocity: Vector3)
	if self.Vehicle and not self.Crashed then
		self:_Crash(Velocity, { Kind = "Solid" })
	end
end

--- Something moving hit us (traffic, hazards).
function VehicleController:Rammed(Velocity: Vector3, CarLaunch: { [string]: number }?, Direction: Vector3?)
	if self.Vehicle and not self.Crashed then
		self:_Crash(Velocity, { Kind = "Rammed", CarLaunch = CarLaunch, Direction = Direction })
	end
end

--- Whether we're still driving: seated on a vehicle that hasn't crashed.
function VehicleController:IsDriving(): boolean
	return self:GetVehicle() ~= nil and not self.Crashed
end

--- Whether the vehicle has taken its Toughness in damage: the next hard smash throws the rider.
function VehicleController:IsWrecked(): boolean
	local Stats = self.Stats
	return Stats ~= nil and self.Damage ~= nil and self.Damage:GetWear() >= Stats.Toughness
end

--- Smashed through a breakable without crashing.
function VehicleController:HitBreakable(Point: Vector3, Velocity: Vector3, Impact: number)
	if self.Damage then
		self.Damage:HitBreakable(Point, Velocity, Impact)
	end
end

--- For Seconds, slowing down suddenly doesn't count as a crash.
function VehicleController:IgnoreHits(Seconds: number)
	self.IgnoreHitsUntil = math.max(self.IgnoreHitsUntil or 0, os.clock() + Seconds)
end

--- Throws the rider and wrecks the car. Velocity is from before the hit.
function VehicleController:_Crash(Velocity: Vector3, Crash: Crash)
	local Kind = Crash.Kind
	self.Crashed = true
	self:_SetControls(false)
	local Throw = if Kind == "Land" then Velocity * Vector3.new(1, 0, 1) else Velocity
	self.RagdollController:Crash(Throw, {
		ThroughWall = Kind == "Breakable",
		CarLaunch = Crash.CarLaunch,
		Direction = Crash.Direction,
	})
	local Physics, Wreck = self.Physics, self.Damage
	if not Physics or not Wreck then
		return
	end
	if Kind == "Land" or Kind == "Rammed" then
		Physics:Rollover(Velocity)
	elseif Kind == "Flip" then
		Physics:Wreck()
	else
		local Lost = Physics:Slam(Velocity, Kind == "Breakable")
		if Crash.WallContact then
			-- stopping in the wall instead of plowing on folds the nose further
			Wreck:HitBreakable(Crash.WallContact, Velocity, Lost * DamageConfig.Slam.Crush)
		end
	end
	Wreck:Rebase()
	Wreck:Wreck(Velocity)
end

function VehicleController:_SetControls(Enabled: boolean)
	if self.Context then
		self.Context.Enabled = Enabled
	end
	VehicleState.SetDriving(Enabled)
end

function VehicleController:_StopDriving()
	self.DriveJanitor:Cleanup()
end

function VehicleController:Destroy()
	self.Networker:destroy()
	self.Janitor:Destroy()
end

return VehicleController
