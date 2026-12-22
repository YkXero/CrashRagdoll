--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

-- MODULES
local UI = ReplicatedStorage:WaitForChild("Client"):WaitForChild("UI")
local DesignTokens = require(UI:WaitForChild("Config"):WaitForChild("DesignTokens"))
local usePx = require(UI:WaitForChild("Hooks"):WaitForChild("usePx"))
local DriveButton = require(script.Parent:WaitForChild("DriveButton"))

-- CONSTANTS
local Tokens = DesignTokens.DriveButton

export type Props = {
	FireX: (Value: number) -> (), -- left thumb: -1 / 1
	FireY: (Value: number) -> (), -- right thumb: 1 = the corner button, -1 = the one beside it
	UpLabel: string,
	DownLabel: string,
}

local function TouchControls(Props: Props)
	local Px = usePx()
	local Size = Px(Tokens.Size)
	local Corner = Px(Tokens.Margin) + Size / 2 -- centre of the button in the corner
	local Inner = Corner + Size + Px(Tokens.Gap) -- centre of the one beside it
	return React.createElement("ScreenGui", {
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, {
		Left = React.createElement(DriveButton, {
			Label = "<",
			Value = -1,
			Fire = Props.FireX,
			Position = UDim2.new(0, Corner, 1, -Corner),
		}),
		Right = React.createElement(DriveButton, {
			Label = ">",
			Value = 1,
			Fire = Props.FireX,
			Position = UDim2.new(0, Inner, 1, -Corner),
		}),
		Up = React.createElement(DriveButton, {
			Label = Props.UpLabel,
			Value = 1,
			Fire = Props.FireY,
			Position = UDim2.new(1, -Corner, 1, -Corner),
		}),
		Down = React.createElement(DriveButton, {
			Label = Props.DownLabel,
			Value = -1,
			Fire = Props.FireY,
			Position = UDim2.new(1, -Inner, 1, -Corner),
		}),
	})
end

return TouchControls
