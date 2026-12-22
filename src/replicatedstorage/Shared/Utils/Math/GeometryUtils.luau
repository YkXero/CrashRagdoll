--!strict

local GeometryUtils = {}

--- Distance from Point to an axis-aligned box (Center, Size); 0 inside. Use local space for a part's box.
function GeometryUtils.DistanceToBox(Point: Vector3, Center: Vector3, Size: Vector3): number
	local Offset = Point - Center
	local Half = Size / 2
	local Outside = Vector3.new(
		math.max(math.abs(Offset.X) - Half.X, 0),
		math.max(math.abs(Offset.Y) - Half.Y, 0),
		math.max(math.abs(Offset.Z) - Half.Z, 0)
	)
	return Outside.Magnitude
end

--- Whether Point is inside a box (world), grown by Margin on every side.
function GeometryUtils.IsInBox(Point: Vector3, BoxCFrame: CFrame, BoxSize: Vector3, Margin: number): boolean
	local Local = BoxCFrame:PointToObjectSpace(Point)
	local Half = BoxSize / 2 + Vector3.one * Margin
	return math.abs(Local.X) <= Half.X and math.abs(Local.Y) <= Half.Y and math.abs(Local.Z) <= Half.Z
end

--- A random unit vector.
function GeometryUtils.RandomDirection(): Vector3
	local Direction = Vector3.new(math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1)
	return if Direction.Magnitude > 1e-3 then Direction.Unit else Vector3.yAxis
end

return GeometryUtils
