--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Janitor = require(Packages:WaitForChild("Janitor"))

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Definitions = Shared:WaitForChild("Definitions"):WaitForChild("Game")
local HazardConfig = require(Definitions:WaitForChild("Hazard"):WaitForChild("HazardConfig"))
local HazardModel = require(Shared:WaitForChild("Game"):WaitForChild("Hazard"):WaitForChild("HazardModel"))
local RagdollRig = require(Shared:WaitForChild("Player"):WaitForChild("Ragdoll"):WaitForChild("RagdollRig"))
local GeometryUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Math"):WaitForChild("GeometryUtils"))
local Log = require(Shared:WaitForChild("Core"):WaitForChild("Logging"):WaitForChild("Log"))
local HazardMotion = require(script.Parent.Helpers.HazardMotion)

-- TYPES
type Hazard = {
	Model: Model,
	Mover: Model,
	Parts: { BasePart },
	Moved: { BasePart }, -- every part of the Mover
	Offsets: { CFrame }, -- each Moved part from the Mover's pivot
	Type: string,
	Tuning: { [string]: number },
	Phase: number,
	Rest: CFrame,
	Last: CFrame,
	Now: CFrame,
	Center: Vector3,
	Radius: number,
	HitTime: number,
}

-- CONSTANTS
local RESCAN = 2 -- seconds between looks for the hazards folder while there's none
local CAST_MARGIN = 0.5 -- studs added to the sweep, so a hit is found before contact
local REST_ATTRIBUTE = "RestPivot" -- set on the Mover on this client only, the first time we see it

local HazardController = {}
HazardController.__index = HazardController

function HazardController.new(Character: Model, Manager)
	local self = setmetatable({}, HazardController)
	self.Character = Character
	self.Manager = Manager
	self.Janitor = Janitor.new()
	self.FolderJanitor = self.Janitor:Add(Janitor.new(), "Destroy")
	self.Hazards = {} :: { Hazard }
	self.NextScan = 0
	self.LastTime = workspace:GetServerTimeNow()
	self.CastParams = RaycastParams.new()
	self.CastParams.FilterType = Enum.RaycastFilterType.Include
	self.Torso = RagdollRig.FindTorso(Character)
	return self
end

function HazardController:Initialize()
	self.VehicleController = self.Manager:GetController(self.Character, "VehicleController")
	self.RagdollController = self.Manager:GetController(self.Character, "RagdollController")
	self.Janitor:Add(RunService.PreSimulation:Connect(function()
		self:_Step()
	end))
end

function HazardController:_Step()
	local Time = workspace:GetServerTimeNow()
	local Elapsed = Time - self.LastTime
	self.LastTime = Time
	if not self.Folder and os.clock() >= self.NextScan then
		self.NextScan = os.clock() + RESCAN
		self:_Watch(HazardModel.GetFolder())
	end
	local Parts, CFrames = {}, {}
	for _, Hazard in self.Hazards do
		if Hazard.Mover.Parent then
			Hazard.Last = Hazard.Now
			Hazard.Now = Hazard.Rest * HazardMotion.Offset(Hazard.Type, Time + Hazard.Phase, Hazard.Tuning)
			for Index, Part in Hazard.Moved do
				table.insert(Parts, Part)
				table.insert(CFrames, Hazard.Now * Hazard.Offsets[Index])
			end
			if not Hazard.Mover.PrimaryPart then
				Hazard.Mover.WorldPivot = Hazard.Now -- BulkMoveTo doesn't move the pivot; the next spawn's _Build reads it
			end
		end
	end
	if #Parts > 0 then
		-- one bulk move, PivotTo per hazard was slow
		workspace:BulkMoveTo(Parts, CFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	if Elapsed > 0 then
		self:_CheckVehicle(Elapsed)
		self:_CheckBody(Elapsed, Time)
	end
end

--- Follows the hazards folder's children (they stream in and out).
function HazardController:_Watch(Folder: Instance?)
	if not Folder then
		return
	end
	self.Folder = Folder
	self.FolderJanitor:Add(Folder.ChildAdded:Connect(function()
		self:_Refresh()
	end))
	self.FolderJanitor:Add(Folder.ChildRemoved:Connect(function()
		self:_Refresh()
	end))
	self:_Refresh()
end

--- Rebuilds the hazard list, keeping the ones already moving (their rest pivot is the unmoved one).
function HazardController:_Refresh()
	local Known = {}
	for _, Hazard in self.Hazards do
		Known[Hazard.Model] = Hazard
	end
	local Hazards = {}
	for _, Child in (self.Folder :: Instance):GetChildren() do
		local Existing = Known[Child]
		if Existing and Existing.Mover.Parent == Child then
			table.insert(Hazards, Existing)
		else
			local Problem = HazardModel.Validate(Child, HazardConfig.Types)
			if Problem then
				Log.warn(`[HazardController] {Child:GetFullName()}: {Problem}`)
			else
				table.insert(Hazards, self:_Build(Child :: Model))
			end
		end
	end
	self.Hazards = Hazards
end

function HazardController:_Build(Model: Model): Hazard
	local Type = Model:GetAttribute(HazardModel.TypeAttribute) :: string
	local Phase = Model:GetAttribute(HazardModel.PhaseAttribute)
	local Mover = Model:FindFirstChild(HazardModel.Mover) :: Model
	local Parts = {}
	for _, Part in Mover:GetDescendants() do
		-- the hitboxes only: the meshes are visuals (no queries), and their boxes are bigger than them
		if Part:IsA("BasePart") and Part.CanQuery then
			table.insert(Parts, Part)
		end
	end
	-- the controller is rebuilt every spawn, after the Mover has moved: the rest pivot is kept on it
	local Stored = Mover:GetAttribute(REST_ATTRIBUTE)
	local Rest = if typeof(Stored) == "CFrame" then Stored else Mover:GetPivot()
	Mover:SetAttribute(REST_ATTRIBUTE, Rest)
	local Pivot = Mover:GetPivot()
	local Moved, Offsets = {}, {}
	for _, Part in Mover:GetDescendants() do
		if Part:IsA("BasePart") then
			table.insert(Moved, Part)
			table.insert(Offsets, Pivot:ToObjectSpace(Part.CFrame))
		end
	end
	local Tuning = HazardConfig.Types[Type]
	local Offset = if type(Phase) == "number" then Phase else 0
	-- where it is now, not its rest: the first step would read that jump as a huge speed
	local Now = Rest * HazardMotion.Offset(Type, (self.LastTime :: number) + Offset, Tuning)
	local BoxCFrame, BoxSize = Model:GetBoundingBox()
	return {
		Model = Model,
		Mover = Mover,
		Parts = Parts,
		Moved = Moved,
		Offsets = Offsets,
		Type = Type,
		Tuning = Tuning,
		Phase = Offset,
		Rest = Rest,
		Last = Now,
		Now = Now,
		Center = BoxCFrame.Position,
		Radius = BoxSize.Magnitude / 2,
		HitTime = -math.huge,
	}
end

--- The velocity of the Mover's point at Point (world, where it is now), from its last step.
function HazardController._VelocityAt(Hazard: Hazard, Point: Vector3, Elapsed: number): Vector3
	local Local = Hazard.Now:PointToObjectSpace(Point)
	return (Point - Hazard.Last:PointToWorldSpace(Local)) / Elapsed
end

--- Our vehicle and a hazard about to run into each other hard: the rider is thrown off.
function HazardController:_CheckVehicle(Elapsed: number)
	if not self.VehicleController:IsDriving() then
		return
	end
	local Vehicle = self.VehicleController:GetVehicle() :: Model
	local Chassis = Vehicle.PrimaryPart
	if not Chassis then
		return
	end
	local Crash = HazardConfig.Crash
	local Ours = Chassis.AssemblyLinearVelocity
	local BoxCFrame, BoxSize = Vehicle:GetBoundingBox()
	for _, Hazard in self.Hazards do
		if Hazard.Mover.Parent and (Hazard.Center - BoxCFrame.Position).Magnitude < Hazard.Radius + Crash.Reach then
			local Closing = Ours - HazardController._VelocityAt(Hazard, BoxCFrame.Position, Elapsed)
			local Speed = Closing.Magnitude
			if Speed >= Crash.MinImpact then
				self.CastParams.FilterDescendantsInstances = Hazard.Parts
				local Distance = Speed * Elapsed * Crash.Lookahead + CAST_MARGIN
				local Result = workspace:Blockcast(BoxCFrame, BoxSize, Closing.Unit * Distance, self.CastParams)
				if Result then
					local Theirs = HazardController._VelocityAt(Hazard, Result.Position, Elapsed)
					local Impact = -(Ours - Theirs):Dot(Result.Normal)
					if Impact >= Crash.MinImpact then
						Log.print(`[HazardController] hit {Hazard.Type} at {math.round(Impact)} studs/s`)
						self.VehicleController:Rammed(Ours + Theirs * Crash.Carry)
						return
					end
				end
			end
		end
	end
end

--- A hazard running into our limp body throws it.
function HazardController:_CheckBody(Elapsed: number, Time: number)
	local Torso = self.Torso
	if not Torso or self.RagdollController:GetState() ~= "Limp" then
		return
	end
	local Hit = HazardConfig.Hit
	local Point = Torso.Position
	for _, Hazard in self.Hazards do
		local Ready = Time - Hazard.HitTime > Hit.Cooldown
		local Near = (Hazard.Center - Point).Magnitude < Hazard.Radius + HazardConfig.Crash.Reach
		if Hazard.Mover.Parent and Ready and Near then
			for _, Part in Hazard.Parts do
				if GeometryUtils.IsInBox(Point, Part.CFrame, Part.Size, Hit.Margin) then
					local Velocity = HazardController._VelocityAt(Hazard, Point, Elapsed)
					if Velocity.Magnitude >= Hit.MinSpeed then
						Hazard.HitTime = Time
						self.RagdollController:Rammed(Velocity, Hit)
					end
					break
				end
			end
		end
	end
end

function HazardController:Destroy()
	self.Janitor:Destroy()
end

return HazardController
