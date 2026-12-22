--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RagdollConfig = require(
	Shared:WaitForChild("Definitions"):WaitForChild("Player"):WaitForChild("Ragdoll"):WaitForChild("RagdollConfig")
)
local BonesConfig =
	require(Shared:WaitForChild("Definitions"):WaitForChild("Player"):WaitForChild("Bones"):WaitForChild("BonesConfig"))

-- TYPES
export type JointPose = { [AnimationConstraint]: CFrame }

-- CONSTANTS
local STATE_ATTRIBUTE = "RagdollState" -- RagdollRig.States, or nil (normal)
local BASE_FRICTION_ATTRIBUTE = "BaseFriction"
local BROKEN_ATTRIBUTE = "Broken" -- on a ball socket: its body part has a broken bone
local NO_COLLIDE_NAME = "RagdollNoCollide"
local ROOT_NAME = "HumanoidRootPart"
local HIPS_NAME = "LowerTorso"
local TORSO_PARTS = { "UpperTorso", "Torso", ROOT_NAME } -- the first one it has
local FLAT_EPSILON = 0.3 -- below this a flattened direction is too short to face along

local RagdollRig = {}

RagdollRig.States = {
	Riding = "Riding", -- physical but not limp, held on a vehicle seat in the seated pose
	Limp = "Limp",
	GettingUp = "GettingUp", -- the owner client is springing it back up
}

-- CanCollide each part had before going physical, restored after. Per side, weak keys.
RagdollRig._StandCollide = setmetatable({} :: { [BasePart]: boolean }, { __mode = "k" })

--- Server, on spawn and again once the appearance has loaded (parts can be replaced). Idempotent.
function RagdollRig.Prepare(Character: Model)
	for _, Joint in RagdollRig.GetJoints(Character) do
		local Part0 = Joint.Attachment0 and Joint.Attachment0.Parent
		local Part1 = Joint.Attachment1 and Joint.Attachment1.Parent
		if Part0 and Part1 and Part0:IsA("BasePart") and Part1:IsA("BasePart") then
			RagdollRig._IgnorePair(Part0, Part1)
		end
	end

	local Body = RagdollConfig.Body
	local Physics =
		PhysicalProperties.new(Body.Density, Body.Friction, Body.Elasticity, Body.FrictionWeight, Body.ElasticityWeight)
	for _, Part in RagdollRig.GetBodyParts(Character) do
		if Part.Name ~= ROOT_NAME then
			Part.CustomPhysicalProperties = Physics
		end
	end

	for _, Child in Character:GetChildren() do
		if Child:IsA("Accessory") then
			RagdollRig.PrepareAccessory(Child)
		end
	end
end

--- Accessories ride along without weight or collisions: a hat must not prop the head up.
function RagdollRig.PrepareAccessory(Accessory: Accessory)
	for _, Part in Accessory:GetDescendants() do
		if Part:IsA("BasePart") then
			Part.Massless = true
			Part.CanCollide = false
			Part.CanTouch = false
			Part.CanQuery = false
		end
	end
end

--- Call it on the server first, or the limbs freeze.
function RagdollRig.SetPhysical(Character: Model, Physical: boolean)
	for _, Joint in RagdollRig.GetJoints(Character) do
		if not RagdollConfig.StiffJoints[Joint.Name] then
			Joint.IsKinematic = not Physical
			if not Physical then
				Joint.Enabled = true
			end
		end
	end
	if Physical then
		RagdollRig._TuneJointFriction(Character)
	end

	for _, Part in RagdollRig.GetBodyParts(Character) do
		if Part.Name == ROOT_NAME then
			Part.CanCollide = not Physical
			Part.Massless = Physical
		elseif Physical then
			if RagdollRig._StandCollide[Part] == nil then
				RagdollRig._StandCollide[Part] = Part.CanCollide
			end
			Part.CanCollide = true
		else
			local Stand = RagdollRig._StandCollide[Part]
			if Stand ~= nil then
				Part.CanCollide = Stand
				RagdollRig._StandCollide[Part] = nil
			end
		end
	end
end

--- Limp = joints off, only the ball sockets hold the body. Only while physical.
function RagdollRig.SetLimp(Character: Model, Limp: boolean)
	for _, Joint in RagdollRig.GetJoints(Character) do
		if not RagdollConfig.StiffJoints[Joint.Name] then
			Joint.Enabled = not Limp
		end
	end
end

--- The server's word on the ragdoll (RagdollRig.States), replicated through an attribute.
function RagdollRig.SetState(Character: Model, State: string?)
	Character:SetAttribute(STATE_ATTRIBUTE, State)
end

function RagdollRig.GetState(Character: Model): string?
	local State = Character:GetAttribute(STATE_ATTRIBUTE)
	return if type(State) == "string" then State else nil
end

--- The middle of the body, for hit checks.
function RagdollRig.FindTorso(Character: Model): BasePart?
	for _, Name in TORSO_PARTS do
		local Part = Character:FindFirstChild(Name)
		if Part and Part:IsA("BasePart") then
			return Part
		end
	end
	return nil
end

--- The torso gets the full speed and the limbs less, so the body flops.
function RagdollRig.Launch(Character: Model, Velocity: Vector3, Spin: Vector3?)
	local Tumble = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
			* 2
			* RagdollConfig.LaunchTumble
		+ (Spin or Vector3.zero)
	for _, Part in RagdollRig.GetBodyParts(Character) do
		local Share = RagdollConfig.LaunchShare[Part.Name] or 0.5
		Part.AssemblyLinearVelocity = Velocity * Share
		Part.AssemblyAngularVelocity = if Share >= 1 then Tumble else Vector3.zero
	end
end

--- The angle every joint is really at right now.
function RagdollRig.CaptureJoints(Character: Model): JointPose
	local Pose = {}
	for _, Joint in RagdollRig.GetJoints(Character) do
		local Attachment0, Attachment1 = Joint.Attachment0, Joint.Attachment1
		if Attachment0 and Attachment1 then
			Pose[Joint] = Attachment0.WorldCFrame:ToObjectSpace(Attachment1.WorldCFrame)
		end
	end
	return Pose
end

--- Upright on the floor under the hips, turning as little as possible.
function RagdollRig.GetStandingCFrame(Character: Model, Humanoid: Humanoid): CFrame?
	local Hips = Character:FindFirstChild(HIPS_NAME) :: BasePart?
	local Root = Character:FindFirstChild(ROOT_NAME) :: BasePart?
	if not Hips or not Root then
		return nil
	end

	local Params = RaycastParams.new()
	Params.FilterType = Enum.RaycastFilterType.Exclude
	Params.FilterDescendantsInstances = { Character }
	local Hit = workspace:Raycast(Hips.Position, Vector3.new(0, -(Humanoid.HipHeight + Root.Size.Y) * 2, 0), Params)
	local FloorY = if Hit then Hit.Position.Y else Hips.Position.Y - Hips.Size.Y / 2

	local Upright = CFrame.fromRotationBetweenVectors(Root.CFrame.UpVector, Vector3.yAxis) * Root.CFrame.Rotation
	local Facing = Upright.LookVector * Vector3.new(1, 0, 1)
	if Facing.Magnitude < FLAT_EPSILON then
		Facing = Vector3.new(0, 0, -1)
	end

	local Position = Vector3.new(
		Hips.Position.X,
		FloorY + Humanoid.HipHeight + Root.Size.Y / 2 + RagdollConfig.GetUpLift,
		Hips.Position.Z
	)
	return CFrame.lookAt(Position, Position + Facing.Unit)
end

function RagdollRig.GetJoints(Character: Model): { AnimationConstraint }
	local Joints = {}
	for _, Descendant in Character:GetDescendants() do
		if Descendant:IsA("AnimationConstraint") then
			table.insert(Joints, Descendant)
		end
	end
	return Joints
end

--- The character's own parts (direct children), HumanoidRootPart included, accessories not.
function RagdollRig.GetBodyParts(Character: Model): { BasePart }
	local Parts = {}
	for _, Child in Character:GetChildren() do
		if Child:IsA("BasePart") then
			table.insert(Parts, Child)
		end
	end
	return Parts
end

function RagdollRig._TuneJointFriction(Character: Model)
	for _, Socket in Character:GetDescendants() do
		if Socket:IsA("BallSocketConstraint") then
			local Base = Socket:GetAttribute(BASE_FRICTION_ATTRIBUTE)
			if type(Base) ~= "number" then
				Base = Socket.MaxFrictionTorque
				Socket:SetAttribute(BASE_FRICTION_ATTRIBUTE, Base)
			end
			local Loose = if Socket:GetAttribute(BROKEN_ATTRIBUTE) then BonesConfig.Loose.FrictionScale else 1
			Socket.MaxFrictionTorque = (Base :: number) * RagdollConfig.JointFrictionScale * Loose
		end
	end
end

--- Makes the joint loose for good.
function RagdollRig.BreakJoint(Part: BasePart)
	local Socket = Part:FindFirstChildWhichIsA("BallSocketConstraint")
	if not Socket or Socket:GetAttribute(BROKEN_ATTRIBUTE) then
		return
	end
	Socket:SetAttribute(BROKEN_ATTRIBUTE, true)
	local Extra = BonesConfig.Loose.ExtraAngle
	Socket.UpperAngle = math.min(Socket.UpperAngle + Extra, 180)
	Socket.TwistLowerAngle = math.max(Socket.TwistLowerAngle - Extra, -180)
	Socket.TwistUpperAngle = math.min(Socket.TwistUpperAngle + Extra, 180)
	local Base = Socket:GetAttribute(BASE_FRICTION_ATTRIBUTE)
	if type(Base) == "number" then
		Socket.MaxFrictionTorque = Base * RagdollConfig.JointFrictionScale * BonesConfig.Loose.FrictionScale
	end
end

function RagdollRig._IgnorePair(Part0: BasePart, Part1: BasePart)
	for _, Holder in { Part0, Part1 } do
		for _, Child in Holder:GetChildren() do
			if
				Child:IsA("NoCollisionConstraint")
				and ((Child.Part0 == Part0 and Child.Part1 == Part1) or (Child.Part0 == Part1 and Child.Part1 == Part0))
			then
				return
			end
		end
	end
	local NoCollide = Instance.new("NoCollisionConstraint")
	NoCollide.Name = NO_COLLIDE_NAME
	NoCollide.Part0 = Part0
	NoCollide.Part1 = Part1
	NoCollide.Parent = Part1
end

return RagdollRig
