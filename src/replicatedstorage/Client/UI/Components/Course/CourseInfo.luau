-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

-- MODULES
local Client = ReplicatedStorage:WaitForChild("Client")
local UI = Client:WaitForChild("UI")
local Hooks = UI:WaitForChild("Hooks")
local Menu = UI:WaitForChild("Components"):WaitForChild("Menu")
local DesignTokens = require(UI:WaitForChild("Config"):WaitForChild("DesignTokens"))
local Icon = require(Menu:WaitForChild("Icon"))
local Plate = require(Menu:WaitForChild("Plate"))
local Text = require(Menu:WaitForChild("Text"))
local usePx = require(Hooks:WaitForChild("usePx"))
local useRippleMotion = require(Hooks:WaitForChild("useRippleMotion"))
local Utils = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils")
local FormatUtils = require(Utils:WaitForChild("Data"):WaitForChild("FormatUtils"))
local CourseState = require(Client:WaitForChild("State"):WaitForChild("Game"):WaitForChild("Course"):WaitForChild("CourseState"))

-- CONSTANTS
local Tokens = DesignTokens.Picker
local Colors = DesignTokens.Colors

export type Props = {
	Course: CourseState.Course,
	Record: CourseState.Record?, -- the player's records here, nil = never played
	Index: number, -- this course's place in the list (1-based)
	Count: number,
	Position: any, -- UDim2 or a binding
	AnchorPoint: Vector2?,
}

--- Icon, LABEL, value.
local function Stat(Props: { Icon: string, Label: string, Value: string, LayoutOrder: number })
	local Px = usePx()
	local Card = Tokens.Card
	local Children = {
		Layout = React.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, Px(Card.StatGap)),
		}),
		Icon = React.createElement(Icon, { Name = Props.Icon, Color = Colors.Yellow, Size = Px(Card.IconSize), LayoutOrder = 1 }),
		Label = React.createElement(Text, {
			Text = Props.Label,
			Size = Px(Card.LabelSize),
			Color = Colors.Muted,
			Font = DesignTokens.Fonts.Label,
			LayoutOrder = 2,
		}),
		Value = React.createElement(Text, {
			Text = Props.Value,
			Size = Px(Card.StatSize),
			Color = Colors.Text,
			Font = DesignTokens.Fonts.Label,
			LayoutOrder = 3,
		}),
	}
	return React.createElement("Frame", {
		LayoutOrder = Props.LayoutOrder,
		Size = UDim2.fromOffset(0, Px(Card.IconSize)),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
	}, Children)
end

local function Divider(Props: { LayoutOrder: number })
	local Px = usePx()
	return React.createElement("Frame", {
		LayoutOrder = Props.LayoutOrder,
		Size = UDim2.fromOffset(Px(2), Px(Tokens.Card.IconSize * 0.8)),
		BackgroundColor3 = Colors.Divider,
		BorderSizePixel = 0,
	})
end

local function CourseInfo(Props: Props)
	local Px = usePx()
	local Scale, ScaleMotion = useRippleMotion(1)
	local Card = Tokens.Card

	React.useEffect(function()
		ScaleMotion:set(Tokens.SwapScale)
		ScaleMotion:spring(1, Tokens.SwapSpring)
	end, { Props.Course.Name })

	local Course = Props.Course
	local Record = Props.Record or {}
	return React.createElement(Plate, {
		Position = Props.Position,
		AnchorPoint = Props.AnchorPoint,
		Size = UDim2.fromOffset(Px(Card.Width), 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Accent = true,
		Scale = Scale,
	}, {
		Padding = React.createElement("UIPadding", {
			PaddingTop = UDim.new(0, Px(Card.Padding)),
			PaddingBottom = UDim.new(0, Px(Card.Padding)),
			PaddingLeft = UDim.new(0, Px(Card.Padding)),
			PaddingRight = UDim.new(0, Px(Card.Padding)),
		}),
		Layout = React.createElement("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, Px(Card.Gap)),
		}),
		Tag = React.createElement(Text, {
			Text = `COURSE  {Props.Index} / {Props.Count}`,
			Size = Px(Card.TagSize),
			Color = Colors.Muted,
			Font = DesignTokens.Fonts.Label,
			LayoutOrder = 1,
		}),
		Name = React.createElement(Text, {
			Text = string.upper(Course.DisplayName),
			Size = Px(Card.NameSize),
			Color = Colors.Text,
			Font = DesignTokens.Fonts.Title,
			LayoutOrder = 2,
		}),
		Stats = React.createElement("Frame", {
			LayoutOrder = 3,
			Size = UDim2.fromOffset(0, Px(Card.IconSize)),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
		}, {
			Layout = React.createElement("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, Px(Card.DividerGap / 2)),
			}),
			Length = React.createElement(Stat, {
				Icon = "Road",
				Label = "LENGTH",
				Value = if Course.Length then FormatUtils.Commas(Course.Length) else "?",
				LayoutOrder = 1,
			}),
			DividerA = React.createElement(Divider, { LayoutOrder = 2 }),
			Farthest = React.createElement(Stat, {
				Icon = "Trophy",
				Label = "FARTHEST",
				Value = if Record.Distance then FormatUtils.Commas(Record.Distance) else "-",
				LayoutOrder = 3,
			}),
			DividerB = React.createElement(Divider, { LayoutOrder = 4 }),
			Bones = React.createElement(Stat, {
				Icon = "Bone",
				Label = "MOST BONES",
				Value = if Record.Bones then FormatUtils.Commas(Record.Bones) else "-",
				LayoutOrder = 5,
			}),
		}),
	})
end

return CourseInfo
