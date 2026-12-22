--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Utils = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils")
local PartPool = require(Utils:WaitForChild("Instances"):WaitForChild("PartPool"))

-- CONSTANTS
local MIN_SIZE = 0.03 -- studs: thinner wedges are skipped
local MIN_AREA = 0.01 -- studs²: smaller cells (clipped corners) are skipped

local Shatter = {}

--- The shards replacing Pane (Pane is released). Settings = the type's Shatter entry.
function Shatter.Break(Pane: BasePart, Hit: Vector3, Settings): { BasePart }
	local Size = Pane.Size
	local Thin, U, V = Shatter._Axes(Size)
	local HalfU, HalfV = Size:Dot(U) / 2, Size:Dot(V) / 2
	local Thickness = Size:Dot(Thin)
	local HitLocal = Pane.CFrame:PointToObjectSpace(Hit)
	local Center = Vector2.new(math.clamp(HitLocal:Dot(U), -HalfU, HalfU), math.clamp(HitLocal:Dot(V), -HalfV, HalfV))

	-- Crack points: Rings[k][j] for ring k, sector j.
	local Far = math.max((Center - Vector2.new(-HalfU, -HalfV)).Magnitude, (Center - Vector2.new(HalfU, -HalfV)).Magnitude,
		(Center - Vector2.new(-HalfU, HalfV)).Magnitude, (Center - Vector2.new(HalfU, HalfV)).Magnitude)
	local Sectors = Settings.Sectors
	local Spacing = 2 * math.pi / Sectors
	local Offset = math.random() * Spacing
	local Rings = {}
	local Radius = Settings.FirstRing
	while true do
		local Ring = {}
		for Sector = 0, Sectors - 1 do
			local Angle = Offset + Sector * Spacing + (math.random() * 2 - 1) * Settings.Jitter * Spacing / 2
			local Distance = Radius * (1 + (math.random() * 2 - 1) * Settings.Jitter * 0.3)
			table.insert(Ring, Center + Vector2.new(math.cos(Angle), math.sin(Angle)) * Distance)
		end
		table.insert(Rings, Ring)
		if Radius > Far * 1.15 then
			break
		end
		Radius *= Settings.RingGrowth
	end

	local Shards = {}
	local ToWorld = function(Point: Vector2): Vector3
		return Pane.CFrame:PointToWorldSpace(U * Point.X + V * Point.Y)
	end
	for Ring = 1, #Rings do
		for Sector = 1, Sectors do
			local Next = Sector % Sectors + 1
			local Cell = if Ring == 1
				then { Center, Rings[1][Sector], Rings[1][Next] }
				else { Rings[Ring - 1][Sector], Rings[Ring][Sector], Rings[Ring][Next], Rings[Ring - 1][Next] }
			local Clipped = Shatter._Clip(Cell, HalfU, HalfV)
			if #Clipped < 3 or Shatter._Area(Clipped) < MIN_AREA then
				continue
			end
			for Corner = 2, #Clipped - 1 do
				Shatter._Triangle(Pane, ToWorld(Clipped[1]), ToWorld(Clipped[Corner]), ToWorld(Clipped[Corner + 1]), Thickness, Shards)
			end
		end
	end
	PartPool.Release(Pane)
	return Shards
end

--- The thin axis and the two axes of the pane's face (local unit vectors).
function Shatter._Axes(Size: Vector3): (Vector3, Vector3, Vector3)
	if Size.X <= Size.Y and Size.X <= Size.Z then
		return Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
	elseif Size.Y <= Size.Z then
		return Vector3.yAxis, Vector3.xAxis, Vector3.zAxis
	end
	return Vector3.zAxis, Vector3.xAxis, Vector3.yAxis
end

--- Polygon clipped to the rectangle |x| <= HalfU, |y| <= HalfV (Sutherland-Hodgman).
function Shatter._Clip(Polygon: { Vector2 }, HalfU: number, HalfV: number): { Vector2 }
	local Edges = { { "X", HalfU }, { "X", -HalfU }, { "Y", HalfV }, { "Y", -HalfV } }
	local Result = Polygon
	for _, Edge in Edges do
		local Axis, Limit = Edge[1] :: string, Edge[2] :: number
		local Sign = if Limit > 0 then 1 else -1
		local Input = Result
		Result = {}
		for Index, Current in Input do
			local Previous = Input[(Index - 2) % #Input + 1]
			local CurrentValue = if Axis == "X" then Current.X else Current.Y
			local PreviousValue = if Axis == "X" then Previous.X else Previous.Y
			local CurrentIn = CurrentValue * Sign <= Limit * Sign
			local PreviousIn = PreviousValue * Sign <= Limit * Sign
			if CurrentIn ~= PreviousIn then
				local T = (Limit - PreviousValue) / (CurrentValue - PreviousValue)
				table.insert(Result, Previous:Lerp(Current, T))
			end
			if CurrentIn then
				table.insert(Result, Current)
			end
		end
		if #Result == 0 then
			return Result
		end
	end
	return Result
end

function Shatter._Area(Polygon: { Vector2 }): number
	local Sum = 0
	for Index, Point in Polygon do
		local Next = Polygon[Index % #Polygon + 1]
		Sum += Point.X * Next.Y - Next.X * Point.Y
	end
	return math.abs(Sum) / 2
end

--- Triangle A B C (world) as two wedges, Thickness deep, added to Shards.
function Shatter._Triangle(Pane: BasePart, A: Vector3, B: Vector3, C: Vector3, Thickness: number, Shards: { BasePart })
	local AB, AC, BC = B - A, C - A, C - B
	local ABLength, ACLength, BCLength = AB:Dot(AB), AC:Dot(AC), BC:Dot(BC)
	if ABLength > ACLength and ABLength > BCLength then
		A, C = C, A
	elseif ACLength > BCLength and ACLength > ABLength then
		A, B = B, A
	end
	AB, AC, BC = B - A, C - A, C - B
	local Normal = AC:Cross(AB)
	if Normal.Magnitude < 1e-4 or BC.Magnitude < 1e-4 then
		return
	end
	local Right = Normal.Unit
	local Up = BC:Cross(Right).Unit
	local Back = BC.Unit
	local Height = math.abs(AB:Dot(Up))
	local Halves = {
		{ Depth = math.abs(AB:Dot(Back)), CFrame = CFrame.fromMatrix((A + B) / 2, Right, Up, Back) },
		{ Depth = math.abs(AC:Dot(Back)), CFrame = CFrame.fromMatrix((A + C) / 2, -Right, Up, -Back) },
	}
	for _, Half in Halves do
		if Height < MIN_SIZE or Half.Depth < MIN_SIZE then
			continue
		end
		local Wedge = PartPool.Get("WedgePart", Pane)
		Wedge.Size = Vector3.new(Thickness, Height, Half.Depth)
		Wedge.CFrame = Half.CFrame
		table.insert(Shards, Wedge)
	end
end

return Shatter
