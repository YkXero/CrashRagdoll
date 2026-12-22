--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local React = require(Packages:WaitForChild("react")) :: any
local ReactRoblox = require(Packages:WaitForChild("react-roblox")) :: any
local UILabs = require(Packages:WaitForChild("ui-labs")) :: any

-- MODULES
local BoneCounter = require(script.Parent:WaitForChild("BoneCounter"))

return UILabs.CreateReactStory({
	summary = "BONES BROKEN counter; jumps each time the count goes up.",
	controls = {
		Broken = UILabs.Slider(12, 0, 500, 1),
	},
	react = React,
	reactRoblox = ReactRoblox,
}, function(Props)
	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(70, 90, 120),
	}, {
		Layout = React.createElement("UIListLayout", {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
		Padding = React.createElement("UIPadding", { PaddingTop = UDim.new(0, 40) }),
		Counter = React.createElement(BoneCounter, { Broken = Props.controls.Broken }),
	})
end)
