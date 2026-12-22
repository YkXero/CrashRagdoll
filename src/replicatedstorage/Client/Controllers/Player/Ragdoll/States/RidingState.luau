-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Ripple = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Ripple")) :: any

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Definitions = Shared:WaitForChild("Definitions"):WaitForChild("Player")
local RagdollConfig = require(Definitions:WaitForChild("Ragdoll"):WaitForChild("RagdollConfig"))
local RagdollRig = require(Shared:WaitForChild("Player"):WaitForChild("Ragdoll"):WaitForChild("RagdollRig"))
local RagdollSeat = require(Shared:WaitForChild("Player"):WaitForChild("Ragdoll"):WaitForChild("RagdollSeat"))
local GravityUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Physics"):WaitForChild("GravityUtils"))
local StateBase = require(script.Parent.StateBase)

-- CONSTANTS
local Settings = RagdollConfig.DrivingPose

local RidingState = StateBase.Extend("Riding")

function RidingState:Init()
	self.Pose = RagdollSeat.GetSeatedPose()
	self.Steer = Ripple.createMotion(0)
	self.Throttle = Ripple.createMotion(0)
end

function RidingState:Enter()
	StateBase.Enter(self)
	local Character = self.Machine.Character
	self.Machine.Humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	RagdollRig.SetPhysical(Character, true)
	RagdollRig.SetLimp(Character, false)
	RagdollSeat.SetSeatHold(Character, true)
	RagdollSeat.SetArmsSteady(Character, true)
	self.Joints = RagdollRig.GetJoints(Character)
	self.BodyParts = RagdollRig.GetBodyParts(Character)
	self.Machine:SetDriveInput(0, 0)
	self.Machine:SetRideGravity(1)
	self.Steer:set(0)
	self.Throttle:set(0)
end

function RidingState:Step(DeltaTime: number)
	local Machine = self.Machine
	self.Steer:spring(math.clamp(Machine.DriveSteer, -1, 1), Settings.Spring)
	self.Throttle:spring(math.clamp(Machine.DriveThrottle, -1, 1), Settings.Spring)
	local Steer = self.Steer:step(DeltaTime)
	local Throttle = self.Throttle:step(DeltaTime)
	for _, Joint in self.Joints do
		local Pose = self.Pose[Joint.Name] or CFrame.identity
		Joint.Transform = Pose * RidingState._DriveOffset(Joint.Name, Steer, Throttle)
	end
	GravityUtils.Apply(self.BodyParts, Machine.RideGravity, DeltaTime)
end

function RidingState:Exit()
	RagdollSeat.SetArmsSteady(self.Machine.Character, false)
end

--- The joint's bend for this steer / throttle (identity for joints DrivingPose doesn't move).
function RidingState._DriveOffset(JointName: string, Steer: number, Throttle: number): CFrame
	local SteerAngles = Settings.Steer[JointName]
	local ThrottleAngles = Settings.Throttle[JointName]
	if not SteerAngles and not ThrottleAngles then
		return CFrame.identity
	end
	local X, Y, Z = 0, 0, 0
	if SteerAngles then
		X, Y, Z = SteerAngles[1] * Steer, SteerAngles[2] * Steer, SteerAngles[3] * Steer
	end
	if ThrottleAngles then
		X += ThrottleAngles[1] * Throttle
		Y += ThrottleAngles[2] * Throttle
		Z += ThrottleAngles[3] * Throttle
	end
	return CFrame.Angles(math.rad(X), math.rad(Y), math.rad(Z))
end

function RidingState:Destroy()
	self.Steer:destroy()
	self.Throttle:destroy()
end

return RidingState
