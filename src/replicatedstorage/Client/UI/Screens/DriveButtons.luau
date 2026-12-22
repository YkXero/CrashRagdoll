--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local React = require(Packages:WaitForChild("react"))
local ReactCharm = require(Packages:WaitForChild("ReactCharm"))

-- MODULES
local Client = ReplicatedStorage:WaitForChild("Client")
local UI = Client:WaitForChild("UI")
local Hooks = UI:WaitForChild("Hooks")
local TouchControls = require(UI:WaitForChild("Components"):WaitForChild("Vehicle"):WaitForChild("TouchControls"))
local usePreferredInput = require(Hooks:WaitForChild("usePreferredInput"))
local useScriptableBinding = require(Hooks:WaitForChild("useScriptableBinding"))
local VehicleState = require(Client:WaitForChild("State"):WaitForChild("Game"):WaitForChild("Vehicle"):WaitForChild("VehicleState"))

local function DriveButtons()
	local Preferred = usePreferredInput()
	local Driving = ReactCharm.useAtom(VehicleState.Driving)
	local FireSteer = useScriptableBinding("Vehicle", "Steer", "Touch")
	local FireThrottle = useScriptableBinding("Vehicle", "Throttle", "Touch")
	if not Driving or Preferred ~= Enum.PreferredInput.Touch then
		return nil
	end

	return React.createElement(TouchControls, {
		FireX = FireSteer,
		FireY = FireThrottle,
		UpLabel = "GO",
		DownLabel = "BRAKE",
	})
end

return DriveButtons
