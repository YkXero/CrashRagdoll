--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local React = require(Packages:WaitForChild("react")) :: any
local ReactRoblox = require(Packages:WaitForChild("react-roblox")) :: any
local UILabs = require(Packages:WaitForChild("ui-labs")) :: any

-- MODULES
local UI = ReplicatedStorage:WaitForChild("Client"):WaitForChild("UI")
local DesignTokens = require(UI:WaitForChild("Config"):WaitForChild("DesignTokens"))
local Icon = require(script.Parent:WaitForChild("Icon"))

-- CONSTANTS
local TINTS = { "Yellow", "Text", "Ink", "Empty" }

return UILabs.CreateReactStory({
	summary = "Every UI icon in one palette colour (they're white + gray facets, tinted in code).",
	controls = {
		Tint = UILabs.Choose(TINTS, 1),
		Size = UILabs.Slider(64, 16, 128, 1),
	},
	react = React,
	reactRoblox = ReactRoblox,
}, function(Props)
	local Controls = Props.controls
	local Children = {
		Layout = React.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 16),
		}),
	} :: { [string]: any }
	for Name in DesignTokens.Icons do
		Children[Name] = React.createElement(Icon, {
			Name = Name,
			Color = (DesignTokens.Colors :: any)[Controls.Tint],
			Size = Controls.Size,
		})
	end
	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = if Controls.Tint == "Ink" then DesignTokens.Colors.Yellow else Color3.fromRGB(40, 43, 52),
	}, Children)
end)
