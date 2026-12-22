-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

-- MODULES
local Log = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Core"):WaitForChild("Logging"):WaitForChild("Log"))

-- CONSTANTS
local MAX_RETRIES = 20
local RETRY_INTERVAL = 0.5

local CORE_GUI_CONFIG = {
	ResetButtonCallback = false,
	-- Hides the default backpack / hotbar and blocks ` / ~ from opening it.
	Backpack = false,
}

local Interface = {}

function Interface.Configure()
	for ConfigKey, Value in CORE_GUI_CONFIG do
		task.spawn(function()
			-- CoreGui may not be ready yet
			for _ = 1, MAX_RETRIES do
				local Success = pcall(function()
					if ConfigKey == "ResetButtonCallback" then
						StarterGui:SetCore("ResetButtonCallback", Value)
					elseif Enum.CoreGuiType[ConfigKey] then
						StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType[ConfigKey], Value)
					end
				end)

				if Success then
					return
				end
				task.wait(RETRY_INTERVAL)
			end

			Log.warn(`[Bootstrap] Failed to configure {ConfigKey}`)
		end)
	end
end

return Interface
