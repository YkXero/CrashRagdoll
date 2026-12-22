-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local React = require(Packages:WaitForChild("react"))
local ReactCharm = require(Packages:WaitForChild("ReactCharm"))

-- MODULES
local Client = ReplicatedStorage:WaitForChild("Client")
local UI = Client:WaitForChild("UI")
local Components = UI:WaitForChild("Components")
local Menu = Components:WaitForChild("Menu")
local Hooks = UI:WaitForChild("Hooks")
local DesignTokens = require(UI:WaitForChild("Config"):WaitForChild("DesignTokens"))
local ArrowButton = require(Menu:WaitForChild("ArrowButton"))
local GameButton = require(Menu:WaitForChild("GameButton"))
local CourseInfo = require(Components:WaitForChild("Course"):WaitForChild("CourseInfo"))
local usePx = require(Hooks:WaitForChild("usePx"))
local useRippleMotion = require(Hooks:WaitForChild("useRippleMotion"))
local useViewportSize = require(Hooks:WaitForChild("useViewportSize"))
local CourseState = require(Client:WaitForChild("State"):WaitForChild("Game"):WaitForChild("Course"):WaitForChild("CourseState"))

-- CONSTANTS
local Tokens = DesignTokens.Picker

local function CoursePicker()
	local Px = usePx()
	local Viewport = useViewportSize()
	local Phase = ReactCharm.useAtom(CourseState.Phase)
	local Courses = ReactCharm.useAtom(CourseState.Courses)
	local Selected = ReactCharm.useAtom(CourseState.Selected)
	local Bests = ReactCharm.useAtom(CourseState.Bests)
	local Enter, EnterMotion = useRippleMotion(1) -- 1 = off screen, 0 = in place
	local Open = Phase == "Picking"

	React.useEffect(function()
		if Open then
			EnterMotion:set(1)
			EnterMotion:spring(0, Tokens.EnterSpring)
		end
	end, { Open })

	if not Open then
		return nil
	end

	local Course: CourseState.Course? = nil
	local Index = 1
	for At, Entry in Courses do
		if Entry.Name == Selected then
			Course, Index = Entry, At
		end
	end
	local Margin = Px(Tokens.Margin)
	local Offset = Px(Tokens.EnterOffset)
	local Fit = math.min(1, Viewport.X / Px(Tokens.Card.Width + DesignTokens.Button.Width + Tokens.Margin * 3))

	local Children = {} :: { [string]: any }

	if #Courses > 1 then
		Children.Left = React.createElement(ArrowButton, {
			Direction = -1,
			OnClick = function()
				CourseState.Cycle(-1)
			end,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, Margin, 0.45, 0),
		})
		Children.Right = React.createElement(ArrowButton, {
			Direction = 1,
			OnClick = function()
				CourseState.Cycle(1)
			end,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -Margin, 0.45, 0),
		})
	end

	if Course then
		local Picked = Course
		Children.Bottom = React.createElement("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.fromOffset(Viewport.X / Fit, Viewport.Y / Fit),
			BackgroundTransparency = 1,
		}, {
			Fit = React.createElement("UIScale", { Scale = Fit }),
			Info = React.createElement(CourseInfo, {
				Course = Picked,
				Record = Bests[Picked.Name],
				Index = Index,
				Count = #Courses,
				AnchorPoint = Vector2.new(0, 1),
				Position = Enter:map(function(Value: number)
					return UDim2.new(0, Margin, 1, -Margin + Value * Offset)
				end),
			}),
			Play = React.createElement(GameButton, {
				Label = "PLAY",
				Icon = "Play",
				OnClick = function()
					CourseState.Pick(Picked.Name)
				end,
				AnchorPoint = Vector2.new(1, 1),
				Position = Enter:map(function(Value: number)
					return UDim2.new(1, -Margin + Value * Offset, 1, -Margin)
				end),
			}),
		})
	else
		Children.Loading = React.createElement("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(Px(600), Px(60)),
			BackgroundTransparency = 1,
			FontFace = DesignTokens.Fonts.Title,
			Text = "Loading courses...",
			TextColor3 = DesignTokens.Colors.Text,
			TextScaled = true,
		})
	end

	return React.createElement("ScreenGui", {
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = Tokens.DisplayOrder,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, Children)
end

return CoursePicker
