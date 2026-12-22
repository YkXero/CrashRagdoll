--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

-- MODULES
local Screens = script.Parent:WaitForChild("Screens")
local AirButtons = require(Screens:WaitForChild("AirButtons"))
local BonesHud = require(Screens:WaitForChild("BonesHud"))
local CoursePicker = require(Screens:WaitForChild("CoursePicker"))
local Curtain = require(Screens:WaitForChild("Curtain"))
local DriveButtons = require(Screens:WaitForChild("DriveButtons"))
local RunResults = require(Screens:WaitForChild("RunResults"))

local function App()
	return React.createElement(React.Fragment, nil, {
		BonesHud = React.createElement(BonesHud),
		DriveButtons = React.createElement(DriveButtons),
		AirButtons = React.createElement(AirButtons),
		Curtain = React.createElement(Curtain),
		CoursePicker = React.createElement(CoursePicker),
		RunResults = React.createElement(RunResults),
	})
end

return App
