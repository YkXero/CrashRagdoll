-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local UI = ReplicatedStorage:WaitForChild("Client"):WaitForChild("UI")
local Hooks = UI:WaitForChild("Hooks")
local DesignTokens = require(UI:WaitForChild("Config"):WaitForChild("DesignTokens"))
local Menu = UI:WaitForChild("Components"):WaitForChild("Menu")
local Icon = require(Menu:WaitForChild("Icon"))
local Text = require(Menu:WaitForChild("Text"))
local BestStamp = require(script.Parent:WaitForChild("BestStamp"))
local usePx = require(Hooks:WaitForChild("usePx"))
local useRippleMotion = require(Hooks:WaitForChild("useRippleMotion"))
local FormatUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Data"):WaitForChild("FormatUtils"))
local Definitions = Shared:WaitForChild("Definitions"):WaitForChild("Player")
local ResultsConfig = require(Definitions:WaitForChild("Results"):WaitForChild("ResultsConfig"))

-- CONSTANTS
local Tokens = DesignTokens.Results
local Colors = DesignTokens.Colors

export type Props = {
	Icon: string, -- key of DesignTokens.Icons
	Label: string,
	Value: number,
	Delay: number, -- seconds before it starts counting
	Best: string, -- the line under it ("BEST 1,373")
	NewBest: boolean?, -- stamp instead of the Best line (nil = not known yet)
	OnStamp: (() -> ())?,
	LayoutOrder: number?,
}

local function ResultStat(Props: Props)
	local Px = usePx()
	local Count, CountMotion = useRippleMotion(0)
	local Counted, SetCounted = React.useState(false)
	local Stat = Tokens.Stat

	React.useEffect(function()
		local Start = task.delay(Props.Delay, function()
			CountMotion:spring(Props.Value, ResultsConfig.CountSpring)
		end)
		local Done = task.delay(Props.Delay + Tokens.Stamp.After, function()
			SetCounted(true)
		end)
		return function()
			task.cancel(Start)
			task.cancel(Done)
		end
	end, {})

	local Sub
	if Props.NewBest then
		Sub = if Counted
			then React.createElement(BestStamp, {
				OnLand = Props.OnStamp,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
			})
			else nil
	else
		Sub = React.createElement("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			FontFace = DesignTokens.Fonts.Label,
			Text = Props.Best,
			TextColor3 = Colors.Muted,
			TextSize = Px(Stat.SubSize),
		})
	end

	return React.createElement("Frame", {
		LayoutOrder = Props.LayoutOrder,
		Size = UDim2.fromOffset(Px(Stat.Width), 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, {
		Layout = React.createElement("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
		Header = React.createElement("Frame", {
			LayoutOrder = 1,
			Size = UDim2.fromOffset(0, Px(Stat.IconSize)),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
		}, {
			Layout = React.createElement("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, Px(Stat.HeaderGap)),
			}),
			Icon = React.createElement(Icon, { Name = Props.Icon, Color = Colors.Yellow, Size = Px(Stat.IconSize), LayoutOrder = 1 }),
			Label = React.createElement(Text, {
				Text = Props.Label,
				Size = Px(Stat.LabelSize),
				Color = Colors.Muted,
				Font = DesignTokens.Fonts.Label,
				LayoutOrder = 2,
			}),
		}),
		Value = React.createElement("TextLabel", {
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 0, Px(Stat.ValueSize)),
			BackgroundTransparency = 1,
			FontFace = DesignTokens.Fonts.Title,
			Text = Count:map(function(Value: number)
				return FormatUtils.Commas(math.round(Value))
			end),
			TextColor3 = Colors.Text,
			TextSize = Px(Stat.ValueSize),
		}),
		Sub = React.createElement("Frame", {
			LayoutOrder = 3,
			Size = UDim2.new(1, 0, 0, Px(Stat.SubHeight)),
			BackgroundTransparency = 1,
		}, { Sub = Sub }),
	})
end

return ResultStat
