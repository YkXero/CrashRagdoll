-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- PACKAGES
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

-- MODULES
local UI = ReplicatedStorage:WaitForChild("Client"):WaitForChild("UI")
local Hooks = UI:WaitForChild("Hooks")
local DesignTokens = require(UI:WaitForChild("Config"):WaitForChild("DesignTokens"))
local usePx = require(Hooks:WaitForChild("usePx"))
local useRippleMotion = require(Hooks:WaitForChild("useRippleMotion"))
local Definitions = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Definitions"):WaitForChild("Player")
local ComboConfig = require(Definitions:WaitForChild("Combo"):WaitForChild("ComboConfig"))

-- CONSTANTS
local Tokens = DesignTokens.Bones
local Combo = Tokens.Combo

export type Props = {
	Count: number, -- body parts broken in the combo
	Deadline: number, -- os.clock() it runs out
	LayoutOrder: number?,
}

local function ComboMeter(Props: Props)
	local Px = usePx()
	local Scale, ScaleMotion = useRippleMotion(1)
	local Left, SetLeft = React.useBinding(1)

	React.useEffect(function()
		ScaleMotion:impulse(Combo.Kick / 1000) -- Ripple: per ms
		ScaleMotion:spring(1, Combo.Spring)
	end, { Props.Count })

	React.useEffect(function()
		local Connection = RunService.RenderStepped:Connect(function()
			SetLeft(math.clamp((Props.Deadline - os.clock()) / ComboConfig.Window, 0, 1))
		end)
		return function()
			Connection:Disconnect()
		end
	end, { Props.Deadline })

	local Text = `x{Props.Count} COMBO`
	return React.createElement("Frame", {
		LayoutOrder = Props.LayoutOrder,
		Size = UDim2.new(1, 0, 0, Px(Combo.Height + Combo.BarHeight) + Px(Tokens.Gap)),
		BackgroundTransparency = 1,
	}, {
		Scale = React.createElement("UIScale", { Scale = Scale }),
		Label = React.createElement("TextLabel", {
			Size = UDim2.new(1, 0, 0, Px(Combo.Height)),
			BackgroundTransparency = 1,
			Font = DesignTokens.Fonts.Display,
			Text = Text,
			TextColor3 = Tokens.Stunt,
			TextScaled = true,
		}, {
			Stroke = React.createElement("UIStroke", {
				Color = Tokens.Stroke,
				Thickness = Px(Tokens.StrokeThickness),
			}),
		}),
		Bar = React.createElement("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.new(Combo.BarWidth, 0, 0, Px(Combo.BarHeight)),
			BackgroundColor3 = Combo.BarBack,
			BorderSizePixel = 0,
		}, {
			Corner = React.createElement("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			Fill = React.createElement("Frame", {
				Size = Left:map(function(Share: number)
					return UDim2.fromScale(Share, 1)
				end),
				BackgroundColor3 = Combo.Bar,
				BorderSizePixel = 0,
			}, {
				Corner = React.createElement("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			}),
		}),
	})
end

return ComboMeter
