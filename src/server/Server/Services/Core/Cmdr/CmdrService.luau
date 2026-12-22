--!strict

-- SERVICES
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

-- PACKAGES
local Cmdr = require(ServerScriptService:WaitForChild("ServerPackages").cmdr)

local CmdrService = {}
CmdrService.__index = CmdrService

function CmdrService.new(Manager)
	local self = setmetatable({}, CmdrService)
	self.Manager = Manager
	return self
end

function CmdrService:Initialize()
	Cmdr:RegisterHook("BeforeRun", function(Context)
		if RunService:IsServer() then
			Context.Manager = self.Manager
		end
		return nil
	end)

	-- Types first: commands that reference them fail to register otherwise.
	Cmdr:RegisterTypesIn(script.Parent.Types)
	Cmdr:RegisterDefaultCommands()
	Cmdr:RegisterCommandsIn(script.Parent.Commands)
	Cmdr:RegisterHooksIn(script.Parent.Hooks)
end

function CmdrService:Destroy()
	table.clear(self)
end

return CmdrService
