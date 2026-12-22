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
local ArrowButton = require(script.Parent:WaitForChild("ArrowButton"))

return UILabs.CreateReactStory({
	summary = "Square < / > button for switching between choices (hover grows, press squashes).",
	controls = {},
	react = React,
	reactRoblox = ReactRoblox,
}, function()
	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(70, 90, 120),
	}, {
		Left = React.createElement(ArrowButton, {
			Direction = -1,
			OnClick = function()
				Log.print("[ArrowButton.story] left")
			end,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(0.5, -20, 0.5, 0),
		}),
		Right = React.createElement(ArrowButton, {
			Direction = 1,
			OnClick = function()
				Log.print("[ArrowButton.story] right")
			end,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0.5, 20, 0.5, 0),
		}),
	})
end)
