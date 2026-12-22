--!strict

local GravityUtils = {}

--- The impulse that turns gravity on an assembly of Mass into Scale × Workspace.Gravity for DeltaTime.
function GravityUtils.Impulse(Mass: number, Scale: number, DeltaTime: number): Vector3
	return Vector3.yAxis * (1 - Scale) * workspace.Gravity * Mass * DeltaTime
end

--- Applies Scale × gravity for DeltaTime to every assembly Parts belong to (each once).
function GravityUtils.Apply(Parts: { BasePart }, Scale: number, DeltaTime: number)
	if Scale == 1 then
		return
	end
	local Done = {} :: { [BasePart]: boolean }
	for _, Part in Parts do
		local Root = Part.AssemblyRootPart
		if Root and not Done[Root] and not Root.Anchored then
			Done[Root] = true
			Root:ApplyImpulse(GravityUtils.Impulse(Root.AssemblyMass, Scale, DeltaTime))
		end
	end
end

return GravityUtils
