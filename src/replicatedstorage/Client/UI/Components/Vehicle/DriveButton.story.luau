--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local React = require(Packages:WaitForChild("react")) :: any
local ReactRoblox = require(Packages:WaitForChild("react-roblox")) :: any
local UILabs = require(Packages:WaitForChild("ui-labs")) :: any

-- MODULES
local Log = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Core"):WaitForChild("Logging"):WaitForChild("Log"))
local DriveButton = require(script.Parent:WaitForChild("DriveButton"))

return UILabs.CreateReactStory({
	summary = "Round on-screen driving button: fires Value while held, 0 on release.",
	controls = {
		Label = UILabs.String("GO"),
		Value = UILabs.Slider(1, -1, 1, 1),
	},
	react = React,
	reactRoblox = ReactRoblox,
}, function(Props)
	local Controls = Props.controls
	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(70, 90, 120),
	}, {
		Button = React.createElement(DriveButton, {
			Label = Controls.Label,
			Value = Controls.Value,
			Fire = function(Value: number)
				Log.print(`[DriveButton.story] fired {Value}`)
			end,
			Position = UDim2.fromScale(0.5, 0.5),
		}),
	})
end)
