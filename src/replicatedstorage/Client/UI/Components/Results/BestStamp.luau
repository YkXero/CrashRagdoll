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
local Tokens = DesignTokens.Results.Stamp
local Colors = DesignTokens.Colors

export type Props = {
	OnLand: (() -> ())?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
}

local function BestStamp(Props: Props)
	local Px = usePx()
	local Scale, ScaleMotion = useRippleMotion(Tokens.FromScale)

	React.useEffect(function()
		ScaleMotion:spring(1, Tokens.Spring)
		local Land = task.delay(Tokens.HitDelay, function()
			if Props.OnLand then
				Props.OnLand()
			end
		end)
		return function()
			task.cancel(Land)
		end
	end, {})

	return React.createElement("Frame", {
		Position = Props.Position,
		AnchorPoint = Props.AnchorPoint,
		Size = UDim2.fromOffset(Px(Tokens.Width), Px(Tokens.Height)),
		Rotation = Tokens.Rotation,
		BackgroundColor3 = Colors.Yellow,
		BorderSizePixel = 0,
	}, {
		Scale = React.createElement("UIScale", { Scale = Scale }),
		Outline = React.createElement("UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			LineJoinMode = Enum.LineJoinMode.Miter,
			Color = Colors.Ink,
			Thickness = Px(Tokens.OutlineThickness),
		}),
		Label = React.createElement("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			FontFace = DesignTokens.Fonts.Title,
			Text = "NEW BEST!",
			TextColor3 = Colors.Ink,
			TextSize = Px(Tokens.TextSize),
		}),
	})
end

return BestStamp
