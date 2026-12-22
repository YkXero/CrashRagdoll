--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

-- MODULES
local UI = ReplicatedStorage:WaitForChild("Client"):WaitForChild("UI")
local Hooks = UI:WaitForChild("Hooks")
local DesignTokens = require(UI:WaitForChild("Config"):WaitForChild("DesignTokens"))
local Icon = require(script.Parent:WaitForChild("Icon"))
local usePressScale = require(Hooks:WaitForChild("usePressScale"))
local usePx = require(Hooks:WaitForChild("usePx"))

-- CONSTANTS
local Tokens = DesignTokens.Button

export type Props = {
	Label: string,
	Icon: string?, -- key of DesignTokens.Icons
	Variant: string?, -- key of DesignTokens.Button, default Yellow
	OnClick: () -> (),
	Position: any?, -- UDim2 or a binding
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	Width: number?, -- px at 1080p, default Button.Width
	TextSize: number?, -- px at 1080p, default Button.TextSize
}

local function GameButton(Props: Props)
	local Px = usePx()
	local Scale, PressEvents = usePressScale(Tokens)
	local Style = (Tokens :: any)[Props.Variant or "Yellow"]

	local ButtonProps = {
		Position = Props.Position,
		AnchorPoint = Props.AnchorPoint,
		LayoutOrder = Props.LayoutOrder,
		Size = UDim2.fromOffset(Px(Props.Width or Tokens.Width), Px(Tokens.Height)),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		[React.Event.Activated] = function()
			Props.OnClick()
		end,
	} :: { [any]: any }
	for Event, Handler in PressEvents do
		ButtonProps[Event] = Handler
	end

	return React.createElement("TextButton", ButtonProps, {
		Scale = React.createElement("UIScale", { Scale = Scale }),
		Fill = React.createElement("UIGradient", { Color = Style.Fill, Rotation = 90 }),
		Edge = React.createElement("UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			BorderStrokePosition = Enum.BorderStrokePosition.Inner,
			LineJoinMode = Enum.LineJoinMode.Miter,
			Color = Color3.new(1, 1, 1),
			Thickness = Px(Tokens.EdgeThickness),
		}, {
			Gradient = React.createElement("UIGradient", {
				Color = Style.Edge,
				Transparency = Style.EdgeTransparency,
				Rotation = 90,
			}),
		}),
		Outline = React.createElement("UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			BorderStrokePosition = Enum.BorderStrokePosition.Outer,
			LineJoinMode = Enum.LineJoinMode.Miter,
			Color = Style.Outline,
			Thickness = Px(Tokens.OutlineThickness),
			Transparency = Tokens.OutlineTransparency,
		}),
		Layout = React.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, Px(Tokens.Gap)),
		}),
		Icon = if Props.Icon
			then React.createElement(Icon, {
				Name = Props.Icon,
				Color = Style.Text,
				Size = Px(Tokens.IconSize),
				LayoutOrder = 1,
			})
			else nil,
		Label = React.createElement("TextLabel", {
			LayoutOrder = 2,
			Size = UDim2.fromOffset(0, Px(Props.TextSize or Tokens.TextSize)),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			FontFace = DesignTokens.Fonts.Title,
			Text = Props.Label,
			TextColor3 = Style.Text,
			TextSize = Px(Props.TextSize or Tokens.TextSize),
		}),
	})
end

return GameButton
