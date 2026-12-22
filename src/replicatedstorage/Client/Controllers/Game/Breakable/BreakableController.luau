--!strict

-- SERVICES
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Janitor = require(Packages:WaitForChild("Janitor"))
local Networker = require(Packages:WaitForChild("Networker"))

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Definitions = Shared:WaitForChild("Definitions")
local BreakableConfig = require(Definitions:WaitForChild("Game"):WaitForChild("Breakable"):WaitForChild("BreakableConfig"))
local CollisionConfig = require(Definitions:WaitForChild("Game"):WaitForChild("Collision"):WaitForChild("CollisionConfig"))
local BreakableModel = require(Shared:WaitForChild("Game"):WaitForChild("Breakable"):WaitForChild("BreakableModel"))
local PlayerGroup = require(Shared:WaitForChild("Game"):WaitForChild("Collision"):WaitForChild("PlayerGroup"))
local PartPool = require(Shared:WaitForChild("Utils"):WaitForChild("Instances"):WaitForChild("PartPool"))
local Debris = require(script.Parent.Helpers.Debris)
local Dents = require(script.Parent.Helpers.Dents)
local Ghost = require(script.Parent.Helpers.Ghost)
local Smasher = require(script.Parent.Helpers.Smasher)
local Structure = require(script.Parent.Helpers.Structure)

-- TYPES
type Sweep = {
	CFrame: CFrame,
	Size: Vector3,
	Velocity: Vector3,
	Power: number,
	Chassis: BasePart?, -- set when it's the car
}

-- CONSTANTS
local LAYOUT_WAIT = 10 -- seconds to wait for the server's layout to replicate
local CAST_MARGIN = 0.5 -- studs added to the sweep, so a hit is found before contact
local BODY_PARTS = { "UpperTorso", "Torso", "Head" }

local BreakableController = {}
BreakableController.__index = BreakableController

function BreakableController.new(Character: Model, Manager)
	local self = setmetatable({}, BreakableController)
	self.Character = Character
	self.Manager = Manager
	self.Janitor = Janitor.new()
	self.BuildJanitor = self.Janitor:Add(Janitor.new(), "Destroy")
	self.BodyParts = {} :: { BasePart }
	for _, Name in BODY_PARTS do
		local Part = Character:FindFirstChild(Name)
		if Part and Part:IsA("BasePart") then
			table.insert(self.BodyParts, Part)
		end
	end
	self.Group = PlayerGroup.Get(Players.LocalPlayer)
	self.Live = self.Janitor:Add(Instance.new("Folder"))
	self.Live.Name = BreakableModel.Folder
	self.GhostFolder = Instance.new("Folder")
	self.GhostFolder.Name = "Ghost"
	self.GhostFolder.Parent = self.Live
	self.Live.Parent = workspace
	return self
end

function BreakableController:Initialize()
	self.VehicleController = self.Manager:GetController(self.Character, "VehicleController")
	self.RagdollController = self.Manager:GetController(self.Character, "RagdollController")
	self.Networker = Networker.client.new("BreakableService", self)
	local Pool = BreakableConfig.Pool
	PartPool.Prewarm({ Part = Pool.Part, WedgePart = Pool.WedgePart }, Pool.PerFrame)

	local Assets = ReplicatedStorage:WaitForChild("Assets")
	self.Layout = Assets:WaitForChild(BreakableModel.Folder, LAYOUT_WAIT)
	if not self.Layout then
		return
	end
	self.GhostDebris = self.Janitor:Add(Debris.new(), "Destroy")
	self.Ghost = Ghost.new(self.GhostFolder, self.Layout, self.GhostDebris)
	self:_Build()
	self.Janitor:Add(RunService.PreSimulation:Connect(function(DeltaTime)
		self:_Step(DeltaTime)
	end))
end

--- Server -> client. A new run: rebuild our breakables, unbroken.
function BreakableController:Reset()
	if self.Layout then
		self:_Build()
	end
end

--- Server -> client. Another player broke their copy of PropId: show it, visual only.
function BreakableController:OtherBroke(PropId: unknown, Point: unknown, Velocity: unknown, Radius: unknown)
	if typeof(Point) ~= "Vector3" or typeof(Velocity) ~= "Vector3" then
		return
	end
	if not self.Ghost or type(PropId) ~= "string" or type(Radius) ~= "number" then
		return
	end
	self.Ghost:Burst(PropId, Point, Velocity, Radius)
end

function BreakableController:_Build()
	self.BuildJanitor:Cleanup()
	local Intact = self.BuildJanitor:Add(Instance.new("Folder"))
	Intact.Name = "Intact"

	local Props = {}
	for _, Template in self.Layout:GetChildren() do
		local Prop = Template:Clone()
		for _, Part in BreakableModel.GetParts(Prop) do
			Part.CollisionGroup = self.Group
			Part.CanTouch = false
		end
		Prop.Parent = Intact
		table.insert(Props, Prop)
	end
	Intact.Parent = self.Live
	self.Intact = Intact

	-- chunks live in the pool's folder, so queries look there too
	local PoolFolder = PartPool.GetFolder()
	local Pieces = self.BuildJanitor:Add(Structure.new(Intact, PoolFolder), "Destroy")
	for _, Prop in Props do
		Pieces:AddProp(Prop)
	end
	Pieces:Link()
	self.Structure = Pieces
	self.Debris = self.BuildJanitor:Add(Debris.new(), "Destroy")
	self.Dents = self.BuildJanitor:Add(Dents.new(), "Destroy")

	self.CastParams = RaycastParams.new()
	self.CastParams.FilterType = Enum.RaycastFilterType.Include
	self.CastParams.FilterDescendantsInstances = { Intact, PoolFolder }
	local Overlap = OverlapParams.new()
	Overlap.FilterType = Enum.RaycastFilterType.Include
	Overlap.FilterDescendantsInstances = { Intact, PoolFolder }
	self.Smasher = Smasher.new(Pieces, self.Debris, Overlap)
end

function BreakableController:_Step(DeltaTime: number)
	if not self.Structure or DeltaTime <= 0 then
		return
	end
	local Vehicle = self.VehicleController:GetVehicle()
	local Chassis = Vehicle and Vehicle.PrimaryPart
	if Vehicle and Chassis then
		local BoxCFrame, BoxSize = Vehicle:GetBoundingBox()
		local Velocity = Chassis.AssemblyLinearVelocity
		self:_Sweep({ CFrame = BoxCFrame, Size = BoxSize, Velocity = Velocity, Power = 1, Chassis = Chassis }, DeltaTime)
	end
	if self.RagdollController:GetState() ~= "Riding" then
		for _, Part in self.BodyParts do
			local Velocity = Part.AssemblyLinearVelocity
			self:_Sweep({ CFrame = Part.CFrame, Size = Part.Size, Velocity = Velocity, Power = BreakableConfig.RagdollPower }, DeltaTime)
		end
	end
end

--- Sweeps a box ahead along its velocity and smashes the breakable in the way, if hit hard enough.
function BreakableController:_Sweep(Sweep: Sweep, DeltaTime: number)
	local Velocity, Power, Chassis = Sweep.Velocity, Sweep.Power, Sweep.Chassis
	local Speed = Velocity.Magnitude
	if Speed * Power < BreakableConfig.MinSmashSpeed then
		return
	end
	local Distance = Speed * DeltaTime * BreakableConfig.Lookahead + CAST_MARGIN
	local Result = workspace:Blockcast(Sweep.CFrame, Sweep.Size, Velocity.Unit * Distance, self.CastParams)
	local Piece = Result and self.Structure:Get(Result.Instance)
	if not Result or not Piece then
		return
	end
	local TypeConfig = BreakableConfig.Types[Piece.Type]
	local Impact = math.max(-Velocity:Dot(Result.Normal), 0) * Power
	if TypeConfig.Dent then
		self.Dents:Hit(Piece, Result.Position, -Result.Normal, Impact, TypeConfig.Dent)
		return
	end
	local Hard = TypeConfig.EjectSpeed ~= nil and Impact >= TypeConfig.EjectSpeed
	if Chassis and not TypeConfig.Solid then
		-- breaking through something shouldn't count as a crash
		self.VehicleController:IgnoreHits(BreakableConfig.HitGrace)
	end
	if Impact < TypeConfig.BreakSpeed then
		return
	end
	self:_Smash(Piece, Result.Position, Velocity, Impact, Sweep.CFrame.Position)
	if Chassis then
		Chassis.AssemblyLinearVelocity *= 1 - TypeConfig.SpeedLoss
		local Contact = Result.Position - Velocity.Unit * Result.Distance
		self.VehicleController:HitBreakable(Contact, Velocity, Impact * TypeConfig.CarDamage)
		if Hard and self.VehicleController:IsWrecked() then
			self.VehicleController:Eject(Velocity, Contact)
		end
	end
end

--- Breaks everything around Point, then drops what's left hanging. Center: the middle of what hit it.
function BreakableController:_Smash(Hit: Structure.Piece, Point: Vector3, Velocity: Vector3, Impact: number, Center: Vector3)
	local HitConfig = BreakableConfig.Types[Hit.Type]
	local Reach = HitConfig.Radius + (Impact - HitConfig.BreakSpeed) * HitConfig.RadiusPerSpeed
	local Radius = math.min(Reach, HitConfig.MaxRadius)
	self.Smasher:Smash({
		Hit = Hit,
		Point = Point,
		Velocity = Velocity,
		Impact = Impact,
		Radius = Radius,
		Center = Center,
		PassThrough = self:_PassThrough(),
	})
	self.Networker:fire("Broke", Hit.PropId, Point, Velocity, Radius)
end

--- What the pieces have to clear before they can hit us again.
function BreakableController:_PassThrough(): Debris.PassThrough?
	if self.Group == "Default" or not PhysicsService:IsCollisionGroupRegistered(CollisionConfig.PassThroughGroup) then
		return nil
	end
	local Ours = { self.Intact, PartPool.GetFolder(), self.Character } :: { Instance }
	local Vehicle = self.VehicleController:GetVehicle()
	if Vehicle then
		table.insert(Ours, Vehicle)
	end
	local Overlap = OverlapParams.new()
	Overlap.FilterType = Enum.RaycastFilterType.Include
	Overlap.FilterDescendantsInstances = Ours
	return { Group = self.Group, Overlap = Overlap }
end

function BreakableController:Destroy()
	self.Networker:destroy()
	self.Janitor:Destroy()
end

return BreakableController
