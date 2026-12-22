--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

export type Props = {
	Text: string,
	Size: number, -- screen px, already through usePx
	Color: Color3,
	Font: Font,
	LayoutOrder: number?,
}

--- One line of text, as wide as it needs to be.
local function Text(Props: Props)
	return React.createElement("TextLabel", {
		LayoutOrder = Props.LayoutOrder,
		Size = UDim2.fromOffset(0, Props.Size),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		FontFace = Props.Font,
		Text = Props.Text,
		TextColor3 = Props.Color,
		TextSize = Props.Size,
	})
end

return Text
