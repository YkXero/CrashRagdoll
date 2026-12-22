--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RagdollConfig = require(
	Shared:WaitForChild("Definitions"):WaitForChild("Player"):WaitForChild("Ragdoll"):WaitForChild("RagdollConfig")
)
local RagdollRig = require(script.Parent.RagdollRig)

-- CONSTANTS
local ROOT_NAME = "HumanoidRootPart"
local SEAT_POSITION_NAME = "SeatHoldPosition"
local SEAT_ORIENTATION_NAME = "SeatHoldOrientation"
local ARMS_NO_COLLIDE_NAME = "RidingArmsNoCollide"
local ARM_PARTS = { "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand" }
local BODY_PARTS = { "Head", "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg" }

local RagdollSeat = {}

-- Arm joints' AngularStrength / AngularDamping before SetArmsSteady, restored after. Weak keys.
RagdollSeat._ArmTuning = setmetatable({} :: { [AnimationConstraint]: { number } }, { __mode = "k" })

--- Constraints, not a weld: undoing a weld in the crash froze the body.
function RagdollSeat.HoldOnSeat(Character: Model, Seat: Attachment)
	RagdollSeat.ReleaseSeat(Character)
	local Root = Character:FindFirstChild(ROOT_NAME) :: BasePart?
	local RootAttachment = Root and Root:FindFirstChild("RootAttachment") :: Attachment?
	if not Root or not RootAttachment then
		return
	end
	local Hold = RagdollConfig.SeatHold

	local Position = Instance.new("AlignPosition")
	Position.Name = SEAT_POSITION_NAME
	Position.Attachment0 = RootAttachment
	Position.Attachment1 = Seat
	Position.RigidityEnabled = true
	Position.MaxForce = Hold.MaxForce
	Position.Parent = Root

	local Orientation = Instance.new("AlignOrientation")
	Orientation.Name = SEAT_ORIENTATION_NAME
	Orientation.Attachment0 = RootAttachment
	Orientation.Attachment1 = Seat
	Orientation.RigidityEnabled = true
	Orientation.MaxTorque = Hold.MaxTorque
	Orientation.Parent = Root
end

--- Client: turns the seat hold off (or on) locally, the frame the rider falls off.
function RagdollSeat.SetSeatHold(Character: Model, Enabled: boolean)
	local Root = Character:FindFirstChild(ROOT_NAME)
	if not Root then
		return
	end
	for _, Name in { SEAT_POSITION_NAME, SEAT_ORIENTATION_NAME } do
		local Constraint = Root:FindFirstChild(Name)
		if Constraint and Constraint:IsA("Constraint") then
			Constraint.Enabled = Enabled
		end
	end
end

--- Server: removes the seat hold.
function RagdollSeat.ReleaseSeat(Character: Model)
	local Root = Character:FindFirstChild(ROOT_NAME)
	if not Root then
		return
	end
	for _, Name in { SEAT_POSITION_NAME, SEAT_ORIENTATION_NAME } do
		local Constraint = Root:FindFirstChild(Name)
		if Constraint then
			Constraint:Destroy()
		end
	end
end

--- Stiffer arms that don't catch on the body while driving.
function RagdollSeat.SetArmsSteady(Character: Model, Steady: boolean)
	local Tuning = RagdollConfig.RidingArms
	for _, Joint in RagdollRig.GetJoints(Character) do
		if table.find(Tuning.Joints, Joint.Name) then
			local Saved = RagdollSeat._ArmTuning[Joint]
			if Steady then
				if not Saved then
					RagdollSeat._ArmTuning[Joint] = { Joint.AngularStrength, Joint.AngularDamping }
				end
				Joint.AngularStrength = Tuning.AngularStrength
				Joint.AngularDamping = Tuning.AngularDamping
			elseif Saved then
				Joint.AngularStrength, Joint.AngularDamping = Saved[1], Saved[2]
				RagdollSeat._ArmTuning[Joint] = nil
			end
		end
	end

	local Holder = Character:FindFirstChild(ARMS_NO_COLLIDE_NAME)
	if Holder then
		Holder:Destroy()
	end
	if not Steady then
		return
	end
	Holder = Instance.new("Folder")
	Holder.Name = ARMS_NO_COLLIDE_NAME
	for Index, ArmName in ARM_PARTS do
		local Arm = Character:FindFirstChild(ArmName)
		if Arm and Arm:IsA("BasePart") then
			-- the body, and the left arm also skips the right arm (the hands meet on the wheel)
			local Others = table.clone(BODY_PARTS)
			if Index <= 3 then
				table.move(ARM_PARTS, 4, 6, #Others + 1, Others)
			end
			for _, OtherName in Others do
				local Part = Character:FindFirstChild(OtherName)
				if Part and Part:IsA("BasePart") then
					local NoCollide = Instance.new("NoCollisionConstraint")
					NoCollide.Part0 = Arm
					NoCollide.Part1 = Part
					NoCollide.Parent = Holder
				end
			end
		end
	end
	Holder.Parent = Character
end

--- The joint Transforms of RagdollConfig.SeatedPose (joints not listed: rest pose).
function RagdollSeat.GetSeatedPose(): { [string]: CFrame }
	local Pose = {}
	for Name, Angles in RagdollConfig.SeatedPose do
		Pose[Name] = CFrame.Angles(math.rad(Angles[1]), math.rad(Angles[2]), math.rad(Angles[3]))
	end
	return Pose
end

return RagdollSeat
