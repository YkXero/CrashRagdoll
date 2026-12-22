-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

-- MODULES
local UI = ReplicatedStorage:WaitForChild("Client"):WaitForChild("UI")
local Hooks = UI:WaitForChild("Hooks")
local DesignTokens = require(UI:WaitForChild("Config"):WaitForChild("DesignTokens"))
local usePx = require(Hooks:WaitForChild("usePx"))
local useRippleMotion = require(Hooks:WaitForChild("useRippleMotion"))

-- CONSTANTS
local Tokens = DesignTokens.Bones

export type Props = {
	Broken: number,
	LayoutOrder: number?,
}

local function BoneCounter(Props: Props)
	local Px = usePx()
	local Scale, ScaleMotion = useRippleMotion(1)

	React.useEffect(function()
		if Props.Broken > 0 then
			ScaleMotion:impulse(Tokens.CountKick / 1000) -- Ripple: per ms
			ScaleMotion:spring(1, Tokens.CountSpring)
		end
	end, { Props.Broken })

	local function Text(Value: string, Height: number, Order: number)
		return React.createElement("TextLabel", {
			LayoutOrder = Order,
			Size = UDim2.new(1, 0, 0, Px(Height)),
			BackgroundTransparency = 1,
			Font = if Order == 1 then DesignTokens.Fonts.Heavy else DesignTokens.Fonts.Display,
			Text = Value,
			TextColor3 = Tokens.Text,
			TextScaled = true,
		}, {
			Stroke = React.createElement("UIStroke", {
				Color = Tokens.Stroke,
				Thickness = Px(Tokens.StrokeThickness),
			}),
		})
	end

	return React.createElement("Frame", {
		LayoutOrder = Props.LayoutOrder,
		Size = UDim2.new(1, 0, 0, Px(Tokens.TitleHeight + Tokens.CountHeight)),
		BackgroundTransparency = 1,
	}, {
		Layout = React.createElement("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
		Scale = React.createElement("UIScale", { Scale = Scale }),
		Title = Text("BONES BROKEN", Tokens.TitleHeight, 1),
		Count = Text(tostring(Props.Broken), Tokens.CountHeight, 2),
	})
end

return BoneCounter
