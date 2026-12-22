--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Charm = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("charm")) :: any

local VehicleState = {}

--- True while the local player drives a vehicle (Charm atom of boolean).
VehicleState.Driving = Charm.atom(false)

function VehicleState.SetDriving(Driving: boolean)
	VehicleState.Driving(Driving)
end

return VehicleState
