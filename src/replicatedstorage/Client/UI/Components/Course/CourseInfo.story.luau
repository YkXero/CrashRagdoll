--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local React = require(Packages:WaitForChild("react")) :: any
local ReactRoblox = require(Packages:WaitForChild("react-roblox")) :: any
local UILabs = require(Packages:WaitForChild("ui-labs")) :: any

-- MODULES
local CourseInfo = require(script.Parent:WaitForChild("CourseInfo"))

return UILabs.CreateReactStory({
	summary = "Course card (bottom-left of the picker). Changing the name replays the pop.",
	controls = {
		DisplayName = UILabs.String("Highway"),
		Length = UILabs.Slider(1373, 0, 10000, 1),
		Played = UILabs.Boolean(true),
		Farthest = UILabs.Slider(820, 0, 10000, 1),
		Bones = UILabs.Slider(143, 0, 2000, 1),
		Index = UILabs.Slider(1, 1, 9, 1),
		Count = UILabs.Slider(3, 1, 9, 1),
	},
	react = React,
	reactRoblox = ReactRoblox,
}, function(Props)
	local Controls = Props.controls
	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(70, 90, 120),
	}, {
		Info = React.createElement(CourseInfo, {
			Course = {
				Name = Controls.DisplayName,
				DisplayName = Controls.DisplayName,
				Length = if Controls.Length > 0 then Controls.Length else nil,
			},
			Record = if Controls.Played then { Distance = Controls.Farthest, Bones = Controls.Bones } else nil,
			Index = Controls.Index,
			Count = Controls.Count,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
		}),
	})
end)
