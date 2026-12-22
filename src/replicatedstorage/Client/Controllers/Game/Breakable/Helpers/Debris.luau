--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Janitor = require(Packages:WaitForChild("Janitor"))
local Ripple = require(Packages:WaitForChild("Ripple")) :: any

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Definitions = Shared:WaitForChild("Definitions")
local BreakableConfig = require(Definitions:WaitForChild("Game"):WaitForChild("Breakable"):WaitForChild("BreakableConfig"))
local CollisionConfig = require(Definitions:WaitForChild("Game"):WaitForChild("Collision"):WaitForChild("CollisionConfig"))
local GeometryUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Math"):WaitForChild("GeometryUtils"))
local PartPool = require(Shared:WaitForChild("Utils"):WaitForChild("Instances"):WaitForChild("PartPool"))

-- TYPES
export type PassThrough = {
	Group: string, -- the player's group, restored when the time is up
	Overlap: OverlapParams, -- what a piece must be clear of before it collides with it again
}
type Passing = { Group: string, Overlap: OverlapParams, Ready: number, GiveUp: number }

-- CONSTANTS
local PUSH_JITTER = { 0.85, 1.15 } -- random share of the push each piece gets
local CENTER_DEAD_ZONE = 0.5 -- studs from the path's line: closer, the blast picks a random side

local Debris = {}
Debris.__index = Debris

function Debris.new()
	local self = setmetatable({}, Debris)
	self.Janitor = Janitor.new()
	self.Batches = {} :: { { BasePart } } -- oldest first
	self.Count = 0
	self.Passing = {} :: { [BasePart]: Passing }
	self.Janitor:Add(RunService.Heartbeat:Connect(function()
		self:_RestorePassing()
	end))
	return self
end

--- Falloff goes from 1 at the hit to 0 at the edge.
function Debris.Launch(Velocity: Vector3, Impact: number, TypeConfig, Falloff: number, Side: Vector3?): (Vector3, Vector3)
	local Push = PUSH_JITTER[1] + math.random() * (PUSH_JITTER[2] - PUSH_JITTER[1])
	local Linear = Velocity * TypeConfig.Push * Push * Falloff
		+ GeometryUtils.RandomDirection() * TypeConfig.Scatter * Impact * Falloff
		+ Vector3.yAxis * TypeConfig.Lift * Impact * Falloff
		+ (Side or Vector3.zero) * (TypeConfig.Blast or 0) * Impact * Falloff
	local Angular = GeometryUtils.RandomDirection() * TypeConfig.Spin * math.random() * math.max(Falloff, 0.2)
	return Linear, Angular
end

--- Which way a piece gets pushed to clear the path. Never down.
function Debris.Side(Position: Vector3, Center: Vector3, Velocity: Vector3): Vector3
	if Velocity.Magnitude < 1e-3 then
		return Vector3.zero
	end
	local Ahead = Velocity.Unit
	local Offset = Position - Center
	local Side = Offset - Ahead * Offset:Dot(Ahead)
	if Side.Magnitude < CENTER_DEAD_ZONE then
		Side = Ahead:Cross(GeometryUtils.RandomDirection())
	end
	Side = Vector3.new(Side.X, math.max(Side.Y, 0), Side.Z)
	return if Side.Magnitude > 1e-3 then Side.Unit else Vector3.zero
end

--- Unanchors the parts and throws them.
function Debris:Free(Root: BasePart, Parts: { BasePart }, TypeConfig, Linear: Vector3, Angular: Vector3, PassThrough: PassThrough?)
	local Now = os.clock()
	for _, Part in Parts do
		if PassThrough then
			Part.CollisionGroup = CollisionConfig.PassThroughGroup
			self.Passing[Part] = {
				Group = PassThrough.Group,
				Overlap = PassThrough.Overlap,
				Ready = Now + BreakableConfig.PassThrough,
				GiveUp = Now + BreakableConfig.PassThroughMax,
			}
		end
		local Defaults = PhysicalProperties.new(Part.Material)
		Part.CustomPhysicalProperties = PhysicalProperties.new(
			TypeConfig.Density,
			Defaults.Friction,
			Defaults.Elasticity,
			Defaults.FrictionWeight,
			Defaults.ElasticityWeight
		)
		Part.CanQuery = false
		Part.Anchored = false
	end
	Root.AssemblyLinearVelocity = Linear
	Root.AssemblyAngularVelocity = Angular
	self:_Track(Parts)
end

--- Fades Parts out after Seconds (ghost debris).
function Debris:Expire(Parts: { BasePart }, Seconds: number)
	local Key = {}
	self.Janitor:Add(task.delay(Seconds, function()
		self.Janitor:RemoveNoClean(Key)
		self.Janitor:RemoveNoClean(Parts)
		self:_Fade(Parts)
	end), true, Key)
	self:_HoldUntilDestroy(Parts)
end

--- Pieces collide with us again once they're clear.
function Debris:_RestorePassing()
	if next(self.Passing) == nil then
		return
	end
	local Now = os.clock()
	for Part, Pass in self.Passing do
		if Now < Pass.Ready then
			continue
		end
		if Now >= Pass.GiveUp then
			self.Passing[Part] = nil
		elseif #workspace:GetPartBoundsInBox(Part.CFrame, Part.Size, Pass.Overlap) == 0 then
			Part.CollisionGroup = Pass.Group
			self.Passing[Part] = nil
		end
	end
end

function Debris:_Track(Parts: { BasePart })
	table.insert(self.Batches, Parts)
	self:_HoldUntilDestroy(Parts)
	self.Count += #Parts
	while self.Count > BreakableConfig.MaxDebris and #self.Batches > 1 do
		local Oldest = table.remove(self.Batches, 1) :: { BasePart }
		self.Count -= #Oldest
		self.Janitor:RemoveNoClean(Oldest)
		self:_Fade(Oldest)
	end
end

function Debris:_Fade(Parts: { BasePart })
	local Start = {} :: { [BasePart]: number }
	for _, Part in Parts do
		Start[Part] = Part.Transparency
		self.Passing[Part] = nil
	end
	local Motion = Ripple.createMotion(0, { start = true })
	local Cleanup = function()
		Motion:destroy()
		for Part, From in Start do
			Part.Transparency = From
		end
		Debris._ReleaseAll(Parts)
	end
	self.Janitor:Add(Cleanup, true, Cleanup)
	Motion:onStep(function(Value: number)
		local Shown = math.clamp(Value, 0, 1)
		for Part, From in Start do
			Part.Transparency = From + (1 - From) * Shown
		end
	end)
	Motion:onComplete(function()
		self.Janitor:Remove(Cleanup)
	end)
	Motion:spring(1, BreakableConfig.FadeSpring)
end

--- Parts go back to the pool when this is destroyed (a rebuild), unless they fade first.
function Debris:_HoldUntilDestroy(Parts: { BasePart })
	self.Janitor:Add(function()
		Debris._ReleaseAll(Parts)
	end, true, Parts)
end

function Debris._ReleaseAll(Parts: { BasePart })
	for _, Part in Parts do
		PartPool.Release(Part)
	end
end

function Debris:Destroy()
	table.clear(self.Passing)
	self.Janitor:Destroy()
end

return Debris
