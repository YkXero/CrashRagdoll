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
local Tokens = DesignTokens.DriveButton

export type Props = {
	Label: string,
	Value: number, -- fired while held
	Fire: (number) -> (), -- from useScriptableBinding
	Position: UDim2, -- of the button's centre
}

local function DriveButton(Props: Props)
	local Px = usePx()
	local Scale, ScaleMotion = useRippleMotion(1)
	local Size = Px(Tokens.Size)

	local function IsPress(Input: InputObject): boolean
		return Input.UserInputType == Enum.UserInputType.Touch or Input.UserInputType == Enum.UserInputType.MouseButton1
	end

	return React.createElement("ImageButton", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = Props.Position,
		Size = UDim2.fromOffset(Size, Size),
		BackgroundColor3 = Tokens.Background,
		BackgroundTransparency = Tokens.BackgroundTransparency,
		AutoButtonColor = false,
		Image = "",
		[React.Event.InputBegan] = function(_, Input: InputObject)
			if IsPress(Input) then
				Props.Fire(Props.Value)
				ScaleMotion:spring(Tokens.PressedScale, Tokens.PressSpring)
			end
		end,
		[React.Event.InputEnded] = function(_, Input: InputObject)
			if IsPress(Input) then
				Props.Fire(0)
				ScaleMotion:spring(1, Tokens.ReleaseSpring)
			end
		end,
	}, {
		Corner = React.createElement("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Stroke = React.createElement("UIStroke", {
			Color = Tokens.Stroke,
			Thickness = Px(Tokens.StrokeThickness),
			Transparency = Tokens.StrokeTransparency,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		Scale = React.createElement("UIScale", { Scale = Scale }),
		Label = React.createElement("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, Tokens.TextSize),
			BackgroundTransparency = 1,
			Font = DesignTokens.Fonts.Heavy,
			Text = Props.Label,
			TextColor3 = Tokens.Text,
			TextScaled = true,
		}),
	})
end

return DriveButton
