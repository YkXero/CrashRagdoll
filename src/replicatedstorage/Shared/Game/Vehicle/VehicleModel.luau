--!strict

-- CONSTANTS
local WHEELS = { "FL", "FR", "RL", "RR" }
local FRONT = { FL = true, FR = true }

-- Chassis (PrimaryPart) with Seat and Wheel<Id> attachments, plus Wheel<Id> parts on a Mount weld.
local VehicleModel = {}

VehicleModel.Folder = "Vehicles" -- in Workspace (live) and ReplicatedStorage.Assets (templates)
VehicleModel.WreckageFolder = "Wreckage" -- in Workspace, client only: parts knocked off the local player's vehicle
VehicleModel.Panels = { "Hood", "Trunk", "Door_FL", "Door_FR", "Door_RL", "Door_RR", "Bumper_F", "Bumper_R" }
-- dent along with the panels but never come off (left out, they poke through a crushed side)
VehicleModel.DentWith = { "Body", "Trim", "Lights", "TailLights", "Interior", "Seats" }

function VehicleModel.GetChassis(Vehicle: Model): BasePart?
	return Vehicle.PrimaryPart
end

function VehicleModel.GetSeat(Vehicle: Model): Attachment?
	local Chassis = Vehicle.PrimaryPart
	local Seat = Chassis and Chassis:FindFirstChild("Seat")
	return if Seat and Seat:IsA("Attachment") then Seat else nil
end

export type Wheel = {
	Id: string,
	Front: boolean,
	Hub: Attachment,
	Part: BasePart,
	Mount: Weld,
}

--- The wheels this vehicle has (a wheel needs its hub, part and mount; missing ones are skipped).
function VehicleModel.GetWheels(Vehicle: Model): { Wheel }
	local Wheels = {}
	local Chassis = Vehicle.PrimaryPart
	if not Chassis then
		return Wheels
	end
	for _, Id in WHEELS do
		local Hub = Chassis:FindFirstChild("Wheel" .. Id)
		local Part = Vehicle:FindFirstChild("Wheel" .. Id)
		local Mount = Part and Part:FindFirstChild("Mount")
		if Hub and Hub:IsA("Attachment") and Part and Part:IsA("BasePart") and Mount and Mount:IsA("Weld") then
			table.insert(Wheels, { Id = Id, Front = FRONT[Id] == true, Hub = Hub, Part = Part, Mount = Mount })
		end
	end
	return Wheels
end

--- The rim welded to wheel Id, if the model has one.
function VehicleModel.GetRim(Vehicle: Model, Id: string): BasePart?
	local Rim = Vehicle:FindFirstChild("Rim" .. Id)
	return if Rim and Rim:IsA("BasePart") then Rim else nil
end

--- The panels this vehicle has (parts that come off).
function VehicleModel.GetPanels(Vehicle: Model): { MeshPart }
	local Panels = {}
	for _, Name in VehicleModel.Panels do
		local Panel = Vehicle:FindFirstChild(Name)
		if Panel and Panel:IsA("MeshPart") then
			table.insert(Panels, Panel)
		end
	end
	return Panels
end

--- Everything that can dent.
function VehicleModel.GetDentParts(Vehicle: Model): { MeshPart }
	local Parts = VehicleModel.GetPanels(Vehicle)
	for _, Name in VehicleModel.DentWith do
		local Part = Vehicle:FindFirstChild(Name)
		if Part and Part:IsA("MeshPart") then
			table.insert(Parts, Part)
		end
	end
	return Parts
end

--- A panel's kind, its name without the side: "Door_FL" -> "Door".
function VehicleModel.GetPanelKind(Name: string): string
	return string.match(Name, "^[^_]+") or Name
end

--- nil when the model follows the contract, otherwise what's wrong.
function VehicleModel.Validate(Vehicle: Model): string?
	if not Vehicle.PrimaryPart then
		return "no PrimaryPart (Chassis)"
	end
	if not VehicleModel.GetSeat(Vehicle) then
		return "no Seat attachment on the Chassis"
	end
	if #VehicleModel.GetWheels(Vehicle) == 0 then
		return "no complete wheel (Chassis.Wheel<Id> attachment + Wheel<Id> part with a Mount weld)"
	end
	return nil
end

return VehicleModel
