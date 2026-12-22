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
local Plate = require(script.Parent:WaitForChild("Plate"))
local usePressScale = require(Hooks:WaitForChild("usePressScale"))
local usePx = require(Hooks:WaitForChild("usePx"))

-- CONSTANTS
local Tokens = DesignTokens.Picker

export type Props = {
	Direction: number, -- -1 = left, 1 = right
	OnClick: () -> (),
	Position: any, -- UDim2 or a binding
	AnchorPoint: Vector2?,
}

local function ArrowButton(Props: Props)
	local Px = usePx()
	local Scale, PressEvents = usePressScale(Tokens)
	local Size = Px(Tokens.Arrow.Size)

	local ButtonProps = {
		Position = Props.Position,
		AnchorPoint = Props.AnchorPoint,
		Size = UDim2.fromOffset(Size, Size),
		BackgroundTransparency = 1,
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
		Plate = React.createElement(Plate, { Size = UDim2.fromScale(1, 1) }, {
			Chevron = React.createElement(Icon, {
				Name = if Props.Direction < 0 then "ChevronLeft" else "ChevronRight",
				Color = DesignTokens.Colors.Text,
				Size = Px(Tokens.Arrow.IconSize),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
			}),
		}),
	})
end

return ArrowButton
