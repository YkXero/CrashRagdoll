--!strict

-- Workspace.Map.Hazards.<Hazard>.Mover: the part that moves, with a PrimaryPart.
local HazardModel = {}

HazardModel.Folder = "Hazards" -- under Workspace.Map
HazardModel.Mover = "Mover"
HazardModel.TypeAttribute = "Hazard"
HazardModel.PhaseAttribute = "Phase"

--- The hazards folder, if the map has one.
function HazardModel.GetFolder(): Instance?
	local Map = workspace:FindFirstChild("Map")
	return Map and Map:FindFirstChild(HazardModel.Folder)
end

--- What's wrong with Hazard (nil = fine). Types = HazardConfig.Types.
function HazardModel.Validate(Hazard: Instance, Types: { [string]: any }): string?
	if not Hazard:IsA("Model") then
		return "not a Model"
	end
	local Type = Hazard:GetAttribute(HazardModel.TypeAttribute)
	if type(Type) ~= "string" or not Types[Type] then
		return `attribute {HazardModel.TypeAttribute} '{tostring(Type)}' is not a HazardConfig type`
	end
	local Mover = Hazard:FindFirstChild(HazardModel.Mover)
	if not Mover or not Mover:IsA("Model") or not Mover.PrimaryPart then
		return `no {HazardModel.Mover} Model with a PrimaryPart`
	end
	return nil
end

return HazardModel
