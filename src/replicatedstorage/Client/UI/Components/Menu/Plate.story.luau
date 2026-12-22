--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local React = require(Packages:WaitForChild("react")) :: any
local ReactRoblox = require(Packages:WaitForChild("react-roblox")) :: any
local UILabs = require(Packages:WaitForChild("ui-labs")) :: any

-- MODULES
local Plate = require(script.Parent:WaitForChild("Plate"))

return UILabs.CreateReactStory({
	summary = "Dark panel chrome every card sits on, with or without the yellow accent bar.",
	controls = {
		Width = UILabs.Slider(500, 60, 1200, 1),
		Height = UILabs.Slider(220, 60, 800, 1),
		Accent = UILabs.Boolean(true),
	},
	react = React,
	reactRoblox = ReactRoblox,
}, function(Props)
	local Controls = Props.controls
	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(70, 90, 120),
	}, {
		Plate = React.createElement(Plate, {
			Size = UDim2.fromOffset(Controls.Width, Controls.Height),
			Accent = Controls.Accent,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
		}),
	})
end)
