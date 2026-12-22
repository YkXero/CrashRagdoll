-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Ripple = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Ripple")) :: any

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Definitions = Shared:WaitForChild("Definitions"):WaitForChild("Player")
local RagdollConfig = require(Definitions:WaitForChild("Ragdoll"):WaitForChild("RagdollConfig"))
local RagdollRig = require(Shared:WaitForChild("Player"):WaitForChild("Ragdoll"):WaitForChild("RagdollRig"))
local StateBase = require(script.Parent.StateBase)

-- CONSTANTS
local Settings = RagdollConfig.GetUp

local GettingUpState = StateBase.Extend("GettingUp")

function GettingUpState:Init()
	self.Rise = Ripple.createMotion(0)
end

function GettingUpState:Enter()
	StateBase.Enter(self)
	local Machine = self.Machine
	local Character = Machine.Character
	self.Joints = RagdollRig.GetJoints(Character)
	self.From = RagdollRig.CaptureJoints(Character)
	self.Written = {} :: { [AnimationConstraint]: CFrame } -- what we wrote last step
	self.AnimatorPose = {} :: { [AnimationConstraint]: CFrame } -- the Animator's latest pose per joint
	for _, Joint in self.Joints do
		self.Written[Joint] = Joint.Transform -- LimpState's write, not the Animator's
	end
	self.StartRoot = Machine.Root.CFrame
	self.EndRoot = RagdollRig.GetStandingCFrame(Character, Machine.Humanoid) or self.StartRoot
	self.Finished = false

	local Animator = Machine.Humanoid:FindFirstChildOfClass("Animator")
	if Animator then
		for _, Track in Animator:GetPlayingAnimationTracks() do
			Track:Stop(0)
		end
	end
	-- before the server does, or the idle pose flashes
	RagdollRig.SetPhysical(Character, false)
	self:_BlendJoints(0)
	self.Rise:immediate(0)
	self.Rise:spring(1, Settings.RiseSpring)
end

function GettingUpState:Step(DeltaTime: number)
	local Alpha = self.Rise:step(DeltaTime)
	self:_BlendJoints(Alpha)
	local Root = self.Machine.Root
	Root.CFrame = self.StartRoot:Lerp(self.EndRoot, Alpha)
	Root.AssemblyLinearVelocity = Vector3.zero
	Root.AssemblyAngularVelocity = Vector3.zero
	if not self.Finished and Alpha >= Settings.RiseDone then
		self.Finished = true
		self.Machine:StoodUp()
	end
end

--- The Animator skips frames, so keep its last pose or the joints jitter.
function GettingUpState:_BlendJoints(Alpha: number)
	for _, Joint in self.Joints do
		local From = self.From[Joint]
		if From then
			local Current = Joint.Transform
			if Current ~= self.Written[Joint] then
				self.AnimatorPose[Joint] = Current
			end
			local Blended = From:Lerp(self.AnimatorPose[Joint] or CFrame.identity, Alpha)
			Joint.Transform = Blended
			self.Written[Joint] = Blended
		end
	end
end

function GettingUpState:Destroy()
	self.Rise:destroy()
end

return GettingUpState
