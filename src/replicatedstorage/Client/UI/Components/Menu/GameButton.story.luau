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
local GameButton = require(script.Parent:WaitForChild("GameButton"))

return UILabs.CreateReactStory({
	summary = "Big call-to-action button (PLAY): two-tone fill, lit edge, dark outline, icon + label.",
	controls = {
		Label = UILabs.String("PLAY"),
		WithIcon = UILabs.Boolean(true),
		Dark = UILabs.Boolean(false),
	},
	react = React,
	reactRoblox = ReactRoblox,
}, function(Props)
	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(70, 90, 120),
	}, {
		Button = React.createElement(GameButton, {
			Label = Props.controls.Label,
			Icon = if Props.controls.WithIcon then "Play" else nil,
			Variant = if Props.controls.Dark then "Dark" else nil,
			OnClick = function()
				Log.print("[GameButton.story] clicked")
			end,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
		}),
	})
end)
