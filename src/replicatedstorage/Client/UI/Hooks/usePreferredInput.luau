--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

-- PACKAGES
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react")) :: any

local function usePreferredInput(): Enum.PreferredInput
	local Preferred, SetPreferred = React.useState(UserInputService.PreferredInput)

	React.useEffect(function()
		local Connection = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
			SetPreferred(UserInputService.PreferredInput)
		end)
		return function()
			Connection:Disconnect()
		end
	end, {})

	return Preferred
end

return usePreferredInput
