--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local React = require(Packages:WaitForChild("react")) :: any
local ReactRoblox = require(Packages:WaitForChild("react-roblox")) :: any
local UILabs = require(Packages:WaitForChild("ui-labs")) :: any

-- MODULES
local BestStamp = require(script.Parent:WaitForChild("BestStamp"))

return UILabs.CreateReactStory({
	summary = "NEW BEST! stamp: tilted yellow tag that slams down from big.",
	controls = {
		Replay = UILabs.Boolean(false),
	},
	react = React,
	reactRoblox = ReactRoblox,
}, function(Props)
	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(40, 44, 54),
	}, {
		[`Stamp{Props.controls.Replay}`] = React.createElement(BestStamp, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
		}),
	})
end)
