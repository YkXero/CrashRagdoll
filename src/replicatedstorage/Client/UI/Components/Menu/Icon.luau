--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

-- MODULES
local UI = ReplicatedStorage:WaitForChild("Client"):WaitForChild("UI")
local DesignTokens = require(UI:WaitForChild("Config"):WaitForChild("DesignTokens"))

export type Props = {
	Name: string, -- key of DesignTokens.Icons
	Color: Color3,
	Size: number, -- px
	Rotation: number?,
	LayoutOrder: number?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
}

local function Icon(Props: Props)
	return React.createElement("ImageLabel", {
		LayoutOrder = Props.LayoutOrder,
		Position = Props.Position,
		AnchorPoint = Props.AnchorPoint,
		Size = UDim2.fromOffset(Props.Size, Props.Size),
		Rotation = Props.Rotation,
		BackgroundTransparency = 1,
		Image = (DesignTokens.Icons :: any)[Props.Name] or "",
		ImageColor3 = Props.Color,
	})
end

return Icon
