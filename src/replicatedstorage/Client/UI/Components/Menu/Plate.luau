--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

-- MODULES
local UI = ReplicatedStorage:WaitForChild("Client"):WaitForChild("UI")
local DesignTokens = require(UI:WaitForChild("Config"):WaitForChild("DesignTokens"))
local usePx = require(UI:WaitForChild("Hooks"):WaitForChild("usePx"))

-- CONSTANTS
local Tokens = DesignTokens.Plate

export type Props = {
	Size: UDim2,
	Position: any?, -- UDim2 or a binding
	AnchorPoint: Vector2?,
	AutomaticSize: Enum.AutomaticSize?,
	Accent: boolean?, -- the yellow bar across the top
	Scale: any?, -- number or binding, scales the whole plate
	children: any?,
}

local function Plate(Props: Props)
	local Px = usePx()
	local Grows = Props.AutomaticSize == Enum.AutomaticSize.Y or Props.AutomaticSize == Enum.AutomaticSize.XY
	return React.createElement("Frame", {
		Size = Props.Size,
		Position = Props.Position,
		AnchorPoint = Props.AnchorPoint,
		AutomaticSize = Props.AutomaticSize,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = Tokens.FillTransparency,
		BorderSizePixel = 0,
	}, {
		Scale = if Props.Scale then React.createElement("UIScale", { Scale = Props.Scale }) else nil,
		Fill = React.createElement("UIGradient", { Color = Tokens.Fill, Rotation = 90 }),
		Edge = React.createElement("UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			BorderStrokePosition = Enum.BorderStrokePosition.Inner,
			LineJoinMode = Enum.LineJoinMode.Miter,
			Color = Color3.new(1, 1, 1),
			Thickness = Px(Tokens.EdgeThickness),
		}, {
			Gradient = React.createElement("UIGradient", {
				Color = ColorSequence.new(Tokens.Edge),
				Transparency = Tokens.EdgeTransparency,
				Rotation = 90,
			}),
		}),
		Outline = React.createElement("UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			BorderStrokePosition = Enum.BorderStrokePosition.Outer,
			LineJoinMode = Enum.LineJoinMode.Miter,
			Color = DesignTokens.Colors.Ink,
			Thickness = Px(Tokens.OutlineThickness),
			Transparency = Tokens.OutlineTransparency,
		}),
		Accent = if Props.Accent
			then React.createElement("Frame", {
				Size = UDim2.new(1, 0, 0, Px(Tokens.AccentHeight)),
				BackgroundColor3 = DesignTokens.Colors.Yellow,
				BorderSizePixel = 0,
				ZIndex = 2,
			})
			else nil,
		Content = React.createElement("Frame", {
			Size = if Grows then UDim2.fromScale(1, 0) else UDim2.fromScale(1, 1),
			AutomaticSize = if Grows then Enum.AutomaticSize.Y else nil,
			BackgroundTransparency = 1,
		}, Props.children),
	})
end

return Plate
