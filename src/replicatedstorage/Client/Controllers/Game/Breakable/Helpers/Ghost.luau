--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Definitions = Shared:WaitForChild("Definitions")
local BreakableConfig = require(Definitions:WaitForChild("Game"):WaitForChild("Breakable"):WaitForChild("BreakableConfig"))
local CollisionConfig = require(Definitions:WaitForChild("Game"):WaitForChild("Collision"):WaitForChild("CollisionConfig"))
local BreakableModel = require(Shared:WaitForChild("Game"):WaitForChild("Breakable"):WaitForChild("BreakableModel"))
local GeometryUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Math"):WaitForChild("GeometryUtils"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Math"):WaitForChild("MathUtils"))
local PartPool = require(Shared:WaitForChild("Utils"):WaitForChild("Instances"):WaitForChild("PartPool"))
local Debris = require(script.Parent.Debris)
local Shatter = require(script.Parent.Shatter)

local Ghost = {}
Ghost.__index = Ghost

function Ghost.new(Folder: Instance, Layout: Instance, DebrisList)
	local self = setmetatable({}, Ghost)
	self.Folder = Folder -- for copies the pool can't make (mesh parts)
	self.Debris = DebrisList
	self.Props = {} :: { [string]: Instance }
	for _, Prop in Layout:GetChildren() do
		local Id = Prop:GetAttribute(BreakableModel.IdAttribute)
		if type(Id) == "string" then
			self.Props[Id] = Prop
		end
	end
	return self
end

function Ghost:Burst(PropId: string, Point: Vector3, Velocity: Vector3, Radius: number)
	local Prop = self.Props[PropId]
	local TypeConfig = Prop and BreakableConfig.Types[Prop:GetAttribute(BreakableModel.TypeAttribute) :: string]
	if not Prop or not TypeConfig then
		return
	end
	local Parts
	if TypeConfig.Shatter then
		Parts = self:_Shards(Prop, Point, TypeConfig.Shatter)
	elseif TypeConfig.Chunk then
		Parts = self:_Chunks(Prop, Point, Radius, TypeConfig.Chunk)
	else
		Parts = self:_Copies(Prop, Point, Radius)
	end
	local Impact = Velocity.Magnitude
	for _, Part in Parts do
		Part.Transparency = math.max(Part.Transparency, BreakableConfig.Ghost.Transparency)
		Part.CollisionGroup = CollisionConfig.GhostGroup
		Part.CanQuery = false
		Part.CanTouch = false
		Part.CastShadow = false
		Part.Anchored = false
		local Falloff = 1 - math.clamp((Part.Position - Point).Magnitude / math.max(Radius, 1e-3), 0, 1)
		local Linear, Angular = Debris.Launch(Velocity, Impact, TypeConfig, Falloff)
		Part.AssemblyLinearVelocity = Linear
		Part.AssemblyAngularVelocity = Angular
	end
	self.Debris:Expire(Parts, BreakableConfig.Ghost.Lifetime)
end

function Ghost:_Chunks(Prop: Instance, Point: Vector3, Radius: number, SizeRange: { number }): { BasePart }
	local Look = self:_NearestPart(Prop, Point)
	if not Look then
		return {}
	end
	local Count = math.clamp(math.round(Radius * BreakableConfig.Ghost.PerStud), 1, BreakableConfig.Ghost.MaxPieces)
	local Parts = {}
	for _ = 1, Count do
		local Part = PartPool.Get("Part", Look)
		Part.Shape = Enum.PartType.Block
		Part.Size = Vector3.new(MathUtils.RandomRange(SizeRange), MathUtils.RandomRange(SizeRange), MathUtils.RandomRange(SizeRange))
		local Offset = GeometryUtils.RandomDirection() * Radius * 0.5 * math.random()
		Part.CFrame = CFrame.new(Point + Offset) * CFrame.Angles(math.random() * 6.28, math.random() * 6.28, math.random() * 6.28)
		table.insert(Parts, Part)
	end
	return Parts
end

--- The whole pane nearest the hit, shattered (a pooled stand-in is shattered; the layout is untouched).
function Ghost:_Shards(Prop: Instance, Point: Vector3, Settings): { BasePart }
	local Pane = self:_NearestPart(Prop, Point)
	if not Pane then
		return {}
	end
	local StandIn = PartPool.Get("Part", Pane)
	StandIn.Size = Pane.Size
	StandIn.CFrame = Pane.CFrame
	return Shatter.Break(StandIn, Point, Settings)
end

--- Copies of the prop's parts within Radius of Point (at least the nearest), unwelded.
function Ghost:_Copies(Prop: Instance, Point: Vector3, Radius: number): { BasePart }
	local Sources = {}
	for _, Part in BreakableModel.GetParts(Prop) do
		if (Part.Position - Point).Magnitude <= Radius then
			table.insert(Sources, Part)
		end
	end
	if #Sources == 0 then
		Sources = { self:_NearestPart(Prop, Point) }
	end
	local Parts = {}
	for Index = 1, math.min(#Sources, BreakableConfig.Ghost.MaxPieces) do
		local Source = Sources[Index]
		local Copy
		if Source.ClassName == "Part" then
			Copy = PartPool.Get("Part", Source)
		else
			Copy = Source:Clone()
			Copy:ClearAllChildren()
			Copy.Parent = self.Folder
		end
		Copy.Size = Source.Size
		Copy.CFrame = Source.CFrame
		table.insert(Parts, Copy)
	end
	return Parts
end

function Ghost:_NearestPart(Prop: Instance, Point: Vector3): BasePart?
	local Best, BestDistance = nil, math.huge
	for _, Part in BreakableModel.GetParts(Prop) do
		local Distance = (Part.Position - Point).Magnitude
		if Distance < BestDistance then
			Best, BestDistance = Part, Distance
		end
	end
	return Best
end

return Ghost
