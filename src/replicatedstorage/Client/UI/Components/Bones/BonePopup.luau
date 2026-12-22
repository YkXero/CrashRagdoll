-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

-- MODULES
local Client = ReplicatedStorage:WaitForChild("Client")
local UI = Client:WaitForChild("UI")
local Hooks = UI:WaitForChild("Hooks")
local DesignTokens = require(UI:WaitForChild("Config"):WaitForChild("DesignTokens"))
local usePx = require(Hooks:WaitForChild("usePx"))
local useRippleMotion = require(Hooks:WaitForChild("useRippleMotion"))
local BonesState = require(Client:WaitForChild("State"):WaitForChild("Player"):WaitForChild("Bones"):WaitForChild("BonesState"))

-- CONSTANTS
local Tokens = DesignTokens.Bones

export type Props = {
	Entry: BonesState.Break,
	LayoutOrder: number?,
}

local function BonePopup(Props: Props)
	local Px = usePx()
	local Scale, ScaleMotion = useRippleMotion(Tokens.PopStart)
	local Fade, FadeMotion = useRippleMotion(0)
	local Entry = Props.Entry

	React.useEffect(function()
		ScaleMotion:spring(1, Tokens.PopSpring)
		local FadeThread = task.delay(Tokens.PopupHold, function()
			FadeMotion:spring(1, Tokens.FadeSpring)
		end)
		local RemoveThread = task.delay(Tokens.PopupHold + Tokens.FadeTime, function()
			BonesState.RemoveBreak(Entry.Id)
		end)
		return function()
			task.cancel(FadeThread)
			task.cancel(RemoveThread)
		end
	end, {})

	return React.createElement("TextLabel", {
		LayoutOrder = Props.LayoutOrder,
		Size = UDim2.new(1, 0, 0, Px(if Entry.Big then Tokens.BigPopupHeight else Tokens.PopupHeight)),
		BackgroundTransparency = 1,
		Font = DesignTokens.Fonts.Display,
		Text = Entry.Label,
		TextColor3 = if Entry.Stunt then Tokens.Stunt elseif Entry.Big then Tokens.Big else Tokens.Text,
		TextTransparency = Fade,
		TextScaled = true,
	}, {
		Scale = React.createElement("UIScale", { Scale = Scale }),
		Stroke = React.createElement("UIStroke", {
			Color = Tokens.Stroke,
			Thickness = Px(Tokens.StrokeThickness),
			Transparency = Fade,
		}),
	})
end

return BonePopup
