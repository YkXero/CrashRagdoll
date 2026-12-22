-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local React = require(Packages:WaitForChild("react"))
local ReactCharm = require(Packages:WaitForChild("ReactCharm"))

-- MODULES
local Client = ReplicatedStorage:WaitForChild("Client")
local UI = Client:WaitForChild("UI")
local Components = UI:WaitForChild("Components"):WaitForChild("Bones")
local DesignTokens = require(UI:WaitForChild("Config"):WaitForChild("DesignTokens"))
local BoneCounter = require(Components:WaitForChild("BoneCounter"))
local BonePopup = require(Components:WaitForChild("BonePopup"))
local ComboMeter = require(UI:WaitForChild("Components"):WaitForChild("Combo"):WaitForChild("ComboMeter"))
local usePx = require(UI:WaitForChild("Hooks"):WaitForChild("usePx"))
local State = Client:WaitForChild("State")
local BonesState = require(State:WaitForChild("Player"):WaitForChild("Bones"):WaitForChild("BonesState"))
local CourseState = require(State:WaitForChild("Game"):WaitForChild("Course"):WaitForChild("CourseState"))
local ComboState = require(State:WaitForChild("Player"):WaitForChild("Combo"):WaitForChild("ComboState"))

-- CONSTANTS
local Tokens = DesignTokens.Bones

local function BonesHud()
	local Px = usePx()
	local Broken = ReactCharm.useAtom(BonesState.Broken)
	local Feed = ReactCharm.useAtom(BonesState.Feed)
	local Phase = ReactCharm.useAtom(CourseState.Phase)
	local ComboCount = ReactCharm.useAtom(ComboState.Count)
	local Deadline = ReactCharm.useAtom(ComboState.Deadline)
	if (Broken == 0 and #Feed == 0) or Phase ~= "Driving" then
		return nil
	end

	local Children = {
		Layout = React.createElement("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, Px(Tokens.Gap)),
		}),
		Counter = React.createElement(BoneCounter, {
			Broken = Broken,
			LayoutOrder = -2 ^ 30, -- above every popup
		}),
		Combo = if ComboCount >= 2
			then React.createElement(ComboMeter, {
				Count = ComboCount,
				Deadline = Deadline,
				LayoutOrder = -2 ^ 30 + 1, -- right under the counter
			})
			else nil,
	} :: { [string]: any }
	for _, Entry in Feed do
		Children[`Break{Entry.Id}`] = React.createElement(BonePopup, {
			Entry = Entry,
			LayoutOrder = -Entry.Id, -- newest right under the counter
		})
	end

	return React.createElement("ScreenGui", {
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, {
		Column = React.createElement("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, Px(Tokens.Top)),
			Size = UDim2.fromOffset(Px(Tokens.Width), 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
		}, Children),
	})
end

return BonesHud
