--!strict

-- SERVICES
local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Janitor = require(Packages:WaitForChild("Janitor"))

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Definitions = Shared:WaitForChild("Definitions"):WaitForChild("Game")
local BarrierConfig = require(Definitions:WaitForChild("Barrier"):WaitForChild("BarrierConfig"))
local Log = require(Shared:WaitForChild("Core"):WaitForChild("Logging"):WaitForChild("Log"))
local MeshUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Instances"):WaitForChild("MeshUtils"))
local CrackMesh = require(script.Parent:WaitForChild("Helpers"):WaitForChild("CrackMesh"))

-- CONSTANTS
local CAST_MARGIN = 0.5 -- studs added to the sweep, so a hit is found before contact

local BarrierController = {}
BarrierController.__index = BarrierController

function BarrierController.new(Character: Model, Manager)
	local self = setmetatable({}, BarrierController)
	self.Character = Character
	self.Manager = Manager
	self.Janitor = Janitor.new()
	self.Cracks = {} :: { CrackMesh.Crack }
	self.Destroyed = false
	self.Shapes = {} :: { [BasePart]: EditableMesh | false } -- visible mesh per barrier; false = loading / failed
	self.NextCrack = 0
	self.Folder = self.Janitor:Add(Instance.new("Folder"))
	self.Folder.Name = "Cracks"
	self.Folder.Parent = workspace
	self.CastParams = RaycastParams.new()
	self.CastParams.FilterType = Enum.RaycastFilterType.Include
	return self
end

function BarrierController:Initialize()
	self.VehicleController = self.Manager:GetController(self.Character, "VehicleController")
	self:_RefreshBarriers()
	for _, Barrier in CollectionService:GetTagged(BarrierConfig.Tag) do
		self:_LoadShape(Barrier)
	end
	self.Janitor:Add(CollectionService:GetInstanceAddedSignal(BarrierConfig.Tag):Connect(function(Barrier)
		self:_RefreshBarriers()
		self:_LoadShape(Barrier)
	end))
	self.Janitor:Add(CollectionService:GetInstanceRemovedSignal(BarrierConfig.Tag):Connect(function()
		self:_RefreshBarriers()
	end))
	self.Janitor:Add(RunService.PreSimulation:Connect(function(DeltaTime)
		self:_Step(DeltaTime)
	end))
end

function BarrierController:_RefreshBarriers()
	self.CastParams.FilterDescendantsInstances = CollectionService:GetTagged(BarrierConfig.Tag)
end

--- Loads an EditableMesh copy of the barrier's mesh in the background, for laying cracks on.
function BarrierController:_LoadShape(Barrier: Instance)
	if not Barrier:IsA("MeshPart") or self.Shapes[Barrier] ~= nil then
		return
	end
	self.Shapes[Barrier] = false
	task.spawn(function()
		local Loaded, Shape = pcall(AssetService.CreateEditableMeshAsync, AssetService, Barrier.MeshContent)
		if not Loaded or not Shape then
			Log.warn(`[BarrierController] can't load {Barrier:GetFullName()}'s mesh, cracks use its collision: {Shape}`)
			return
		end
		if self.Destroyed then
			Shape:Destroy()
			return
		end
		self.Shapes[Barrier] = Shape
	end)
end

--- How a crack finds the surface of Barrier: its visible mesh once loaded, else its collision shape.
function BarrierController:_SurfaceCast(Barrier: BasePart): CrackMesh.Cast
	local Shape = self.Shapes[Barrier]
	if Shape and Barrier:IsA("MeshPart") then
		return function(Origin: Vector3, Direction: Vector3)
			return MeshUtils.Raycast(Barrier, Shape, Origin, Direction)
		end
	end
	return function(Origin: Vector3, Direction: Vector3)
		local Result = workspace:Raycast(Origin, Direction, self.CastParams)
		if not Result then
			return nil, nil
		end
		return Result.Position, Result.Normal
	end
end

function BarrierController:_Step(DeltaTime: number)
	local Vehicle = self.VehicleController:GetVehicle()
	local Chassis = Vehicle and Vehicle.PrimaryPart
	if not Vehicle or not Chassis or DeltaTime <= 0 then
		return
	end
	local Velocity = Chassis.AssemblyLinearVelocity
	local Speed = Velocity.Magnitude
	if Speed < BarrierConfig.MinSpeed then
		return
	end
	local BoxCFrame, BoxSize = Vehicle:GetBoundingBox()
	local Distance = Speed * DeltaTime * BarrierConfig.Lookahead + CAST_MARGIN
	local Result = workspace:Blockcast(BoxCFrame, BoxSize, Velocity.Unit * Distance, self.CastParams)
	if not Result then
		return
	end
	local Impact = math.max(-Velocity:Dot(Result.Normal), 0)
	if Impact >= BarrierConfig.CrackSpeed and os.clock() >= self.NextCrack then
		self.NextCrack = os.clock() + BarrierConfig.Crack.Cooldown
		self:_Crack(Result.Position, Result.Normal, Impact, Result.Instance :: BasePart)
	end
	if Impact >= BarrierConfig.CrashSpeed then
		self.VehicleController:CrashInto(Velocity)
	end
end

--- Yields while the mesh is made, so it runs in its own thread.
function BarrierController:_Crack(Point: Vector3, Normal: Vector3, Impact: number, Barrier: BasePart)
	local Settings = BarrierConfig.Crack
	local Radius = math.clamp(Impact * Settings.RadiusPerSpeed, Settings.Radius[1], Settings.Radius[2])
	local Cast = self:_SurfaceCast(Barrier)
	task.spawn(function()
		local Crack = CrackMesh.Build(Point, Normal, Radius, Barrier.Color, Cast, Settings)
		if not Crack then
			return
		end
		if self.Destroyed then
			Crack.Part:Destroy()
			Crack.Mesh:Destroy()
			return
		end
		Crack.Part.Parent = self.Folder
		table.insert(self.Cracks, Crack)
		if #self.Cracks > Settings.Max then
			local Oldest = table.remove(self.Cracks, 1) :: CrackMesh.Crack
			Oldest.Part:Destroy()
			Oldest.Mesh:Destroy()
		end
	end)
end

function BarrierController:Destroy()
	self.Destroyed = true
	for _, Crack in self.Cracks do
		Crack.Mesh:Destroy()
	end
	table.clear(self.Cracks)
	for _, Shape in self.Shapes do
		if Shape then
			Shape:Destroy()
		end
	end
	table.clear(self.Shapes)
	self.Janitor:Destroy()
end

return BarrierController
