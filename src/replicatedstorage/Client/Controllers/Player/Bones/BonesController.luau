--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Janitor = require(Packages:WaitForChild("Janitor"))

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local BonesDefinitions = Shared:WaitForChild("Definitions"):WaitForChild("Player"):WaitForChild("Bones")
local BonesConfig = require(BonesDefinitions:WaitForChild("BonesConfig"))
local Skeleton = require(BonesDefinitions:WaitForChild("Skeleton"))
local RagdollRig = require(Shared:WaitForChild("Player"):WaitForChild("Ragdoll"):WaitForChild("RagdollRig"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Math"):WaitForChild("MathUtils"))
local SoundUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Instances"):WaitForChild("SoundUtils"))
local Log = require(Shared:WaitForChild("Core"):WaitForChild("Logging"):WaitForChild("Log"))
local State = ReplicatedStorage:WaitForChild("Client"):WaitForChild("State")
local BonesState = require(State:WaitForChild("Player"):WaitForChild("Bones"):WaitForChild("BonesState"))
local CourseState = require(State:WaitForChild("Game"):WaitForChild("Course"):WaitForChild("CourseState"))

-- TYPES
type Bone = { -- one body part and its real bones
	Part: BasePart,
	Label: string,
	Broken: number,
	Breaks: { [string]: number }, -- times each Skeleton bone broke, by Id
	Last: Vector3, -- its speed after the last physics step
	ReadyAt: number,
}
type Hit = { Bone: Bone, Speed: number, Change: Vector3 }

-- CONSTANTS
local RAM_PART = "UpperTorso"

-- Client only for now. The server has to check this once bones pay cash.
local BonesController = {}
BonesController.__index = BonesController

function BonesController.new(Character: Model, Manager)
	local self = setmetatable({}, BonesController)
	self.Character = Character
	self.Manager = Manager
	self.Janitor = Janitor.new()
	self.Bones = {} :: { Bone }
	-- listen first: on the client a new character's limbs can arrive after it does
	self.Janitor:Add(Character.ChildAdded:Connect(function(Child)
		self:_Bind(Child)
	end))
	for _, Child in Character:GetChildren() do
		self:_Bind(Child)
	end
	self.Sounds = { Crack = SoundUtils.GetAll("Bones", "Crack"), Snap = SoundUtils.GetAll("Bones", "Snap") }
	if #self.Sounds.Crack == 0 then
		Log.warn("[BonesController] No crack sounds in Assets.Sounds.Bones")
	end
	self.Overlap = OverlapParams.new()
	self.Overlap.FilterType = Enum.RaycastFilterType.Exclude
	self.Overlap.FilterDescendantsInstances = { Character }
	BonesState.Reset()
	return self
end

function BonesController:Initialize()
	self.RagdollController = self.Manager:GetController(self.Character, "RagdollController")
	self.CameraController = self.Manager:GetController(self.Character, "CameraController")
	self.VehicleController = self.Manager:GetController(self.Character, "VehicleController")
	self.ComboController = self.Manager:GetController(self.Character, "ComboController")
	self.ThrownAt = -math.huge
	local Root = self.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if Root then
		self.Overlap.CollisionGroup = Root.CollisionGroup -- skips other players' things
	end
	self.Janitor:Add(self.RagdollController.Thrown:Connect(function(RamSpeed: number?)
		self:_Thrown(RamSpeed)
	end))
	self.Janitor:Add(self.VehicleController.Hit:Connect(function(Point: Vector3, Push: Vector3, Strength: number)
		self:_VehicleHit(Point, Push, Strength)
	end))
	self.Janitor:Add(RunService.PostSimulation:Connect(function()
		self:_Step()
	end))
end

--- Child is one of the body parts with bones: tracked (in place of the one it replaced).
function BonesController:_Bind(Child: Instance)
	local Label = BonesConfig.Parts[Child.Name]
	if not Label or not Child:IsA("BasePart") then
		return
	end
	for _, Bone in self.Bones do
		if Bone.Part.Name == Child.Name then
			Bone.Part = Child
			return
		end
	end
	table.insert(self.Bones, {
		Part = Child,
		Label = Label,
		Broken = 0,
		Breaks = {},
		Last = Vector3.zero,
		ReadyAt = 0,
	})
end

--- After a throw: its speed is no hit. A ram is one, on the torso.
function BonesController:_Thrown(RamSpeed: number?)
	self.ThrownAt = os.clock()
	for _, Bone in self.Bones do
		Bone.Last = Bone.Part.AssemblyLinearVelocity
	end
	if RamSpeed and RamSpeed >= BonesConfig.MinImpact and BonesController._InRun() then
		for _, Bone in self.Bones do
			if Bone.Part.Name == RAM_PART then
				Bone.ReadyAt = os.clock() + BonesConfig.PartCooldown
				self:_Break({ { Bone = Bone, Speed = RamSpeed, Change = Bone.Part.AssemblyLinearVelocity } })
			end
		end
	end
end

--- Our vehicle took a hit: riding (or thrown by it a moment ago), the body part nearest it breaks.
function BonesController:_VehicleHit(Point: Vector3, Push: Vector3, Strength: number)
	local Ride = BonesConfig.Ride
	local Riding = self.RagdollController:GetState() == "Riding"
	if Strength < Ride.MinStrength or not BonesController._InRun() or not (Riding or os.clock() - self.ThrownAt <= Ride.ThrowGrace) then
		return
	end
	local Nearest, Distance = nil :: Bone?, math.huge
	for _, Bone in self.Bones do
		local Away = (Bone.Part.Position - Point).Magnitude
		if Away < Distance then
			Nearest, Distance = Bone, Away
		end
	end
	if not Nearest or os.clock() < Nearest.ReadyAt then
		return
	end
	Nearest.ReadyAt = os.clock() + BonesConfig.PartCooldown
	-- as fast as a body hit that breaks the same bones, so _Break counts it the same way
	local Speed = BonesConfig.MinImpact + (Strength - Ride.MinStrength) / Ride.StrengthPerBone * BonesConfig.SpeedPerBone
	self:_Break({ { Bone = Nearest, Speed = Speed, Change = Push } }, true)
end

function BonesController:_Step()
	local Limp = self.RagdollController:GetState() == "Limp" and BonesController._InRun()
	local Now = os.clock()
	local Hits = {} :: { Hit }
	for _, Bone in self.Bones do
		local Velocity = Bone.Part.AssemblyLinearVelocity
		if Limp and Now >= Bone.ReadyAt then
			local Change = Velocity - Bone.Last
			local Speed = Change.Magnitude
			if Speed >= BonesConfig.MinImpact and self:_Touching(Bone.Part) then
				Bone.ReadyAt = Now + BonesConfig.PartCooldown
				table.insert(Hits, { Bone = Bone, Speed = Speed, Change = Change })
			end
		end
		Bone.Last = Velocity
	end
	if #Hits > 0 then
		self:_Break(Hits)
	end
end

--- Times each bone broke this run, per body part name, by Skeleton Id (the results' X-ray).
function BonesController:GetBroken(): { [string]: { [string]: number } }
	local Broken = {}
	for _, Bone in self.Bones do
		Broken[Bone.Part.Name] = table.clone(Bone.Breaks)
	end
	return Broken
end

--- Which of Bone's real bones Count breaks pick: unbroken ones first (random), then any again.
function BonesController._Pick(Bone: Bone, Count: number): { string }
	local Bones = Skeleton[Bone.Part.Name] or {}
	local Fresh, Picked = {}, {}
	for _, Entry in Bones do
		if not Bone.Breaks[Entry.Id] then
			table.insert(Fresh, Entry.Id)
		end
	end
	for _ = 1, Count do
		local Id
		if #Fresh > 0 then
			Id = table.remove(Fresh, math.random(#Fresh))
		elseif #Bones > 0 then
			Id = Bones[math.random(#Bones)].Id
		end
		if Id then
			table.insert(Picked, Id)
		end
	end
	return Picked
end

--- "LEFT FEMUR", "LEFT FEMUR x2", "+3 RIBS" or "+4 CHEST".
function BonesController._Text(Bone: Bone, Picked: { string }, Count: number): string
	local Bones = Skeleton[Bone.Part.Name] or {}
	local ById = {}
	for _, Entry in Bones do
		ById[Entry.Id] = Entry
	end
	local First = ById[Picked[1]]
	if not First then
		return `+{Count} {Bone.Label}`
	end
	local SameBone, SameGroup = true, true
	for _, Id in Picked do
		SameBone = SameBone and Id == First.Id
		SameGroup = SameGroup and ById[Id] ~= nil and ById[Id].Group == First.Group
	end
	if SameBone then
		return if Count > 1 then `{First.Label} x{Count}` else First.Label
	end
	return `+{Count} {if SameGroup then First.Group else Bone.Label}`
end

--- Bones only break during a run: once it has ended, the results' count stays as it was.
function BonesController._InRun(): boolean
	return CourseState.Phase() == "Driving"
end

--- Whether something (not our own body) is right against Part.
function BonesController:_Touching(Part: BasePart): boolean
	local Grown = Part.Size + Vector3.one * BonesConfig.ContactMargin * 2
	return #workspace:GetPartBoundsInBox(Part.CFrame, Grown, self.Overlap) > 0
end

--- One sound and one shake per frame, for the biggest hit.
function BonesController:_Break(Hits: { Hit }, NoShake: boolean?)
	local Total, Biggest, Skull = 0, nil :: Hit?, false
	local Parts = {}
	for _, Hit in Hits do
		table.insert(Parts, Hit.Bone.Part.Name)
	end
	self.ComboController:Hit(Parts)
	for _, Hit in Hits do
		local Bone = Hit.Bone
		local Extra = math.floor((Hit.Speed - BonesConfig.MinImpact) / BonesConfig.SpeedPerBone)
		local Count = math.min(1 + Extra, BonesConfig.MaxPerHit)
		if Bone.Broken == 0 then
			RagdollRig.BreakJoint(Bone.Part)
		end
		local Picked = BonesController._Pick(Bone, Count)
		for _, Id in Picked do
			Bone.Breaks[Id] = (Bone.Breaks[Id] or 0) + 1
		end
		Bone.Broken += Count
		Total += Count
		Skull = Skull or Bone.Part.Name == "Head"
		local Text = BonesController._Text(Bone, Picked, Count)
		BonesState.AddBreak(Text, Count, Count >= BonesConfig.BigHit or Bone.Part.Name == "Head")
		if not Biggest or Hit.Speed > Biggest.Speed then
			Biggest = Hit
		end
	end
	if not Biggest then
		return
	end
	local Big = Total >= BonesConfig.BigHit or Skull
	self:_PlaySound(Biggest.Bone.Part, Total, Big)
	if not NoShake and Biggest.Change.Magnitude > 1e-3 then
		self.CameraController:Impact(Biggest.Change.Unit, Biggest.Speed * BonesConfig.Shake)
	end
end

function BonesController:_PlaySound(Part: BasePart, Count: number, Big: boolean)
	local List = if Big and #self.Sounds.Snap > 0 then self.Sounds.Snap else self.Sounds.Crack
	local Settings = BonesConfig.Sounds
	local Share = math.clamp((Count - 1) / math.max(BonesConfig.BigHit - 1, 1), 0, 1)
	local Volume = Settings.Volume[1] + (Settings.Volume[2] - Settings.Volume[1]) * Share
	SoundUtils.PlayRandom(List, Part, Volume, MathUtils.RandomRange(Settings.Pitch))
end

function BonesController:Destroy()
	self.Janitor:Destroy()
end

return BonesController
