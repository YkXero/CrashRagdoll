-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local UI = ReplicatedStorage:WaitForChild("Client"):WaitForChild("UI")
local Hooks = UI:WaitForChild("Hooks")
local Menu = UI:WaitForChild("Components"):WaitForChild("Menu")
local DesignTokens = require(UI:WaitForChild("Config"):WaitForChild("DesignTokens"))
local GameButton = require(Menu:WaitForChild("GameButton"))
local Plate = require(Menu:WaitForChild("Plate"))
local Text = require(Menu:WaitForChild("Text"))
local ResultStat = require(script.Parent:WaitForChild("ResultStat"))
local usePx = require(Hooks:WaitForChild("usePx"))
local useRippleMotion = require(Hooks:WaitForChild("useRippleMotion"))
local FormatUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Data"):WaitForChild("FormatUtils"))
local Definitions = Shared:WaitForChild("Definitions"):WaitForChild("Player")
local ResultsConfig = require(Definitions:WaitForChild("Results"):WaitForChild("ResultsConfig"))

-- CONSTANTS
local Tokens = DesignTokens.Results
local Colors = DesignTokens.Colors

export type Props = {
	CourseName: string, -- shown name
	Time: number, -- seconds
	Distance: number,
	BestDistance: number,
	NewBest: boolean,
	Bones: number,
	BestBones: number?, -- nil until the server answers
	NewBestBones: boolean?,
	OnRetry: () -> (),
	OnChangeCourse: () -> (),
	AnchorPoint: Vector2?,
	Position: UDim2, -- where it ends up (it rises into place)
}

local function Row(Props: { Gap: number, LayoutOrder: number, children: any })
	local Children = {
		Layout = React.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, Props.Gap),
		}),
	} :: { [string]: any }
	for Key, Child in Props.children do
		Children[Key] = Child
	end
	return React.createElement("Frame", {
		LayoutOrder = Props.LayoutOrder,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, Children)
end

local function ResultsCard(Props: Props)
	local Px = usePx()
	local Enter, EnterMotion = useRippleMotion(1) -- 1 = below the screen, 0 = in place
	local Shake, ShakeMotion = useRippleMotion(0) -- px sideways
	local Card = Tokens.Card
	local Timeline = ResultsConfig.Timeline

	React.useEffect(function()
		EnterMotion:spring(0, Tokens.EnterSpring)
	end, {})

	local function OnStamp()
		local Side = if math.random() < 0.5 then -1 else 1
		ShakeMotion:spring(0, Tokens.Shake.Spring)
		ShakeMotion:impulse(Side * Px(Tokens.Shake.Speed) / 1000) -- Ripple: per ms
	end

	local Offset = Px(Tokens.EnterOffset)
	local Position = React.joinBindings({ Enter, Shake }):map(function(Values: { number })
		return Props.Position + UDim2.fromOffset(Values[2], Values[1] * Offset)
	end)

	return React.createElement(Plate, {
		Position = Position,
		AnchorPoint = Props.AnchorPoint,
		Size = UDim2.fromOffset(Px(Card.Width), 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Accent = true,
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
			Text = `{string.upper(Props.CourseName)}  ·  {string.format("%.1f", Props.Time)} S`,
			Size = Px(Card.TagSize),
			Color = Colors.Muted,
			Font = DesignTokens.Fonts.Label,
			LayoutOrder = 1,
		}),
		Title = React.createElement(Text, {
			Text = "RUN OVER",
			Size = Px(Card.TitleSize),
			Color = Colors.Text,
			Font = DesignTokens.Fonts.Title,
			LayoutOrder = 2,
		}),
		Stats = React.createElement(Row, { Gap = Px(Card.SectionGap), LayoutOrder = 3 }, {
			Distance = React.createElement(ResultStat, {
				Icon = "Road",
				Label = "DISTANCE",
				Value = Props.Distance,
				Delay = Timeline.Distance,
				Best = `BEST {FormatUtils.Commas(Props.BestDistance)}`,
				NewBest = Props.NewBest,
				OnStamp = OnStamp,
				LayoutOrder = 1,
			}),
			Divider = React.createElement("Frame", {
				LayoutOrder = 2,
				Size = UDim2.fromOffset(Px(2), Px(Tokens.DividerHeight)),
				BackgroundColor3 = Colors.Divider,
				BorderSizePixel = 0,
			}),
			Bones = React.createElement(ResultStat, {
				Icon = "Bone",
				Label = "BONES BROKEN",
				Value = Props.Bones,
				Delay = Timeline.Bones,
				Best = if Props.BestBones then `BEST {FormatUtils.Commas(Props.BestBones)}` else "BEST -",
				NewBest = Props.NewBestBones,
				OnStamp = OnStamp,
				LayoutOrder = 3,
			}),
		}),
		Buttons = React.createElement(Row, { Gap = Px(Tokens.ButtonGap), LayoutOrder = 4 }, {
			Retry = React.createElement(GameButton, {
				Label = "RETRY",
				Width = Tokens.ButtonWidth,
				OnClick = Props.OnRetry,
				LayoutOrder = 1,
			}),
			Change = React.createElement(GameButton, {
				Label = "CHANGE COURSE",
				Variant = "Dark",
				Width = Tokens.ButtonWidth,
				TextSize = Tokens.SecondaryTextSize,
				OnClick = Props.OnChangeCourse,
				LayoutOrder = 2,
			}),
		}),
	})
end

return ResultsCard
