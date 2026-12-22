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
local ResultsCard = require(script.Parent:WaitForChild("ResultsCard"))

return UILabs.CreateReactStory({
	summary = "Results card: distance and bones count up, NEW BEST stamps slam on and shake the card.",
	controls = {
		Distance = UILabs.Slider(1373, 0, 10000, 1),
		Bones = UILabs.Slider(48, 0, 500, 1),
		NewBest = UILabs.Boolean(true),
		NewBestBones = UILabs.Boolean(false),
		Replay = UILabs.Boolean(false),
	},
	react = React,
	reactRoblox = ReactRoblox,
}, function(Props)
	local Controls = Props.controls
	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(70, 90, 120),
	}, {
		[`Card{Controls.Replay}`] = React.createElement(ResultsCard, {
			CourseName = "Highway",
			Time = 23.4,
			Distance = Controls.Distance,
			BestDistance = if Controls.NewBest then Controls.Distance else Controls.Distance + 512,
			NewBest = Controls.NewBest,
			Bones = Controls.Bones,
			BestBones = if Controls.NewBestBones then Controls.Bones else Controls.Bones + 13,
			NewBestBones = Controls.NewBestBones,
			OnRetry = function()
				Log.print("[ResultsCard.story] retry")
			end,
			OnChangeCourse = function()
				Log.print("[ResultsCard.story] change course")
			end,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -40),
		}),
	})
end)
