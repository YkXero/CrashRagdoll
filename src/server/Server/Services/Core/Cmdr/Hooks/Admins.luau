-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- MODULES
local RateLimiter = require(ReplicatedStorage.Shared.Utils.Network.RateLimiter)

-- CONSTANTS
--- Roblox UserIds allowed to run admin commands in live servers.
local ADMINS = {
	[721451314] = true, -- xero
	[479887962] = true, -- tairen
}

local PUBLIC_GROUPS = {
	Help = true,
}

local SELF_GROUPS = {
	Tester = true,
}

local TESTER_LIMIT = { Capacity = 3, RefillPerSecond = 0.5 } -- a few back to back, then one per 2 s

return function(Registry)
	local Limiter = RateLimiter.new(TESTER_LIMIT)

	Registry:RegisterHook("BeforeRun", function(Context)
		local Executor = Context.Executor
		if RunService:IsStudio() or PUBLIC_GROUPS[Context.Group] or ADMINS[Executor.UserId] then
			return nil
		end
		if not SELF_GROUPS[Context.Group] then
			return "You don't have permission to run this command"
		end
		for _, Argument in Context.Arguments do
			local Value = Argument:GetValue()
			local Targets = if typeof(Value) == "Instance" then { Value } elseif type(Value) == "table" then Value else {}
			for _, Target in Targets do
				if typeof(Target) == "Instance" and Target:IsA("Player") and Target ~= Executor then
					return "You can only use this on yourself (me)"
				end
			end
		end
		if RunService:IsServer() and not Limiter:Consume(Executor) then
			return "Slow down: try again in a moment"
		end
		return nil
	end)
end
