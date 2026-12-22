-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Definitions = Shared:WaitForChild("Definitions")
local RagdollConfig = require(Definitions:WaitForChild("Player"):WaitForChild("Ragdoll"):WaitForChild("RagdollConfig"))
local RagdollRig = require(Shared:WaitForChild("Player"):WaitForChild("Ragdoll"):WaitForChild("RagdollRig"))
local AirConfig = require(Definitions:WaitForChild("Game"):WaitForChild("Physics"):WaitForChild("AirConfig"))
local GravityUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Physics"):WaitForChild("GravityUtils"))
local Controllers = ReplicatedStorage:WaitForChild("Client"):WaitForChild("Controllers")
local RagdollHelpers = Controllers:WaitForChild("Player"):WaitForChild("Ragdoll"):WaitForChild("Helpers")
local AirSteer = require(RagdollHelpers:WaitForChild("AirSteer"))
local StateBase = require(script.Parent.StateBase)

local LimpState = StateBase.Extend("Limp")

function LimpState:Enter(Velocity: Vector3?, Spin: Vector3?)
	StateBase.Enter(self)
	local Character = self.Machine.Character
	self.Machine.Humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	RagdollRig.SetPhysical(Character, true)
	RagdollRig.SetLimp(Character, true)
	if Velocity then
		RagdollRig.Launch(Character, Velocity, Spin)
	end
	self.Joints = RagdollRig.GetJoints(Character)
	self.BodyParts = RagdollRig.GetBodyParts(Character)
	local Torso = Character:FindFirstChild("UpperTorso") :: BasePart?
	self.Steer = AirSteer.new(self.BodyParts, Torso or self.Machine.Root)
	self.GroundParams = RaycastParams.new()
	self.GroundParams.FilterType = Enum.RaycastFilterType.Exclude
	self.GroundParams.FilterDescendantsInstances = { Character }
	self.GroundParams.CollisionGroup = self.Machine.Root.CollisionGroup -- skips other players' things
end

function LimpState:Step(DeltaTime: number)
	self:_Air(DeltaTime)
	for _, Joint in self.Joints do
		if RagdollConfig.StiffJoints[Joint.Name] then
			Joint.Transform = CFrame.identity
		else
			local Attachment0, Attachment1 = Joint.Attachment0, Joint.Attachment1
			if Attachment0 and Attachment1 then
				Joint.Transform = Attachment0.WorldCFrame:ToObjectSpace(Attachment1.WorldCFrame)
			end
		end
	end
end

function LimpState:_Air(DeltaTime: number)
	local Root: BasePart = self.Machine.Root
	if workspace:Raycast(Root.Position, -Vector3.yAxis * AirConfig.RagdollGround, self.GroundParams) then
		self.Machine.Airborne = false
		self.Steer:Land()
		return
	end
	self.Machine.Airborne = true
	GravityUtils.Apply(self.BodyParts, AirConfig.RagdollGravity, DeltaTime)
	if self.Machine:CanSteer() then
		self.Steer:Step(self.Machine:GetAirInput(), DeltaTime)
	end
end

return LimpState
