--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local React = require(Packages:WaitForChild("react"))
local ReactCharm = require(Packages:WaitForChild("ReactCharm"))

-- MODULES
local Client = ReplicatedStorage:WaitForChild("Client")
local UI = Client:WaitForChild("UI")
local Hooks = UI:WaitForChild("Hooks")
local TouchControls = require(UI:WaitForChild("Components"):WaitForChild("Vehicle"):WaitForChild("TouchControls"))
local usePreferredInput = require(Hooks:WaitForChild("usePreferredInput"))
local useScriptableBinding = require(Hooks:WaitForChild("useScriptableBinding"))
local RagdollState = require(Client:WaitForChild("State"):WaitForChild("Player"):WaitForChild("Ragdoll"):WaitForChild("RagdollState"))

local function AirButtons()
	local Preferred = usePreferredInput()
	local Steerable = ReactCharm.useAtom(RagdollState.Steerable)
	local FireSteer = useScriptableBinding("Air", "Steer", "Touch", Vector2.zero)
	local Held = React.useRef(Vector2.zero)
	local FireX = React.useCallback(function(Value: number)
		Held.current = Vector2.new(Value, Held.current.Y)
		FireSteer(Held.current)
	end, { FireSteer })
	local FireY = React.useCallback(function(Value: number)
		Held.current = Vector2.new(Held.current.X, Value)
		FireSteer(Held.current)
	end, { FireSteer })
	React.useEffect(function()
		if not Steerable then -- the buttons go away: let go of whatever was held
			Held.current = Vector2.zero
			FireSteer(Vector2.zero)
		end
	end, { Steerable, FireSteer } :: { any })
	if not Steerable or Preferred ~= Enum.PreferredInput.Touch then
		return nil
	end

	return React.createElement(TouchControls, {
		FireX = FireX,
		FireY = FireY,
		UpLabel = "DIVE",
		DownLabel = "BACK",
	})
end

return AirButtons
