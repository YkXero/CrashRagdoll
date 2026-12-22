--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local React = require(Packages:WaitForChild("react"))
local ReactCharm = require(Packages:WaitForChild("ReactCharm"))

-- MODULES
local Client = ReplicatedStorage:WaitForChild("Client")
local UI = Client:WaitForChild("UI")
local DesignTokens = require(UI:WaitForChild("Config"):WaitForChild("DesignTokens"))
local ResultsCard = require(UI:WaitForChild("Components"):WaitForChild("Results"):WaitForChild("ResultsCard"))
local usePx = require(UI:WaitForChild("Hooks"):WaitForChild("usePx"))
local useViewportSize = require(UI:WaitForChild("Hooks"):WaitForChild("useViewportSize"))
local State = Client:WaitForChild("State")
local CourseState = require(State:WaitForChild("Game"):WaitForChild("Course"):WaitForChild("CourseState"))
local BonesState = require(State:WaitForChild("Player"):WaitForChild("Bones"):WaitForChild("BonesState"))

-- CONSTANTS
local Tokens = DesignTokens.Results

local function RunResults()
	local Px = usePx()
	local Viewport = useViewportSize()
	local Phase = ReactCharm.useAtom(CourseState.Phase)
	local Result = ReactCharm.useAtom(CourseState.Result)
	local Courses = ReactCharm.useAtom(CourseState.Courses)
	local Bones = ReactCharm.useAtom(BonesState.Broken)
	if Phase ~= "Results" or not Result then
		return nil
	end

	local CourseName = Result.Course
	for _, Course in Courses do
		if Course.Name == Result.Course then
			CourseName = Course.DisplayName
		end
	end
	local Fit = math.min(1, Viewport.X / Px(Tokens.Card.Width + Tokens.Margin * 2))

	return React.createElement("ScreenGui", {
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = Tokens.DisplayOrder,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, {
		Fitted = React.createElement("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.fromOffset(Viewport.X / Fit, Viewport.Y / Fit),
			BackgroundTransparency = 1,
		}, {
			Fit = React.createElement("UIScale", { Scale = Fit }),
			Card = React.createElement(ResultsCard, {
				CourseName = CourseName,
				Time = Result.Time,
				Distance = Result.Distance,
				BestDistance = Result.Best,
				NewBest = Result.NewBest,
				Bones = Bones,
				BestBones = Result.BestBones,
				NewBestBones = Result.NewBestBones,
				OnRetry = CourseState.Retry,
				OnChangeCourse = CourseState.ChangeCourse,
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -Px(Tokens.Margin)),
			}),
		}),
	})
end

return RunResults
