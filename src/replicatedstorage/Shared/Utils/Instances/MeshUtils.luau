--!strict

local MeshUtils = {}

--- Raycast against the visible mesh. Returns position and normal.
function MeshUtils.Raycast(Part: MeshPart, Mesh: EditableMesh, Origin: Vector3, Direction: Vector3): (Vector3?, Vector3?)
	local Scale = Part.Size / Part.MeshSize
	local LocalOrigin = Part.CFrame:PointToObjectSpace(Origin) / Scale
	local LocalDirection = Part.CFrame:VectorToObjectSpace(Direction) / Scale
	local FaceId, Point, _, A, B, C = Mesh:RaycastLocal(LocalOrigin, LocalDirection)
	if not FaceId or not Point then
		return nil, nil
	end
	local Travel = (Point - LocalOrigin):Dot(LocalDirection)
	if Travel < 0 or Travel > LocalDirection:Dot(LocalDirection) then
		return nil, nil
	end
	local PA, PB, PC = Mesh:GetPosition(A), Mesh:GetPosition(B), Mesh:GetPosition(C)
	local Normal = Part.CFrame:VectorToWorldSpace((PB - PA):Cross(PC - PA) / Scale) -- normals scale by 1 / Scale
	if Normal.Magnitude < 1e-8 then
		return nil, nil
	end
	Normal = Normal.Unit
	if Normal:Dot(Direction) > 0 then
		Normal = -Normal
	end
	return Part.CFrame:PointToWorldSpace(Point * Scale), Normal
end

return MeshUtils
