--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Log = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Core"):WaitForChild("Logging"):WaitForChild("Log"))

local StateBase = {}
StateBase.__index = StateBase

--- A new state class named Name, inheriting the defaults below.
function StateBase.Extend(Name: string)
	local Class = setmetatable({}, StateBase)
	Class.__index = Class
	Class.Name = Name
	Class.new = function(Machine)
		local self = setmetatable({}, Class)
		self.Machine = Machine
		self:Init()
		return self
	end
	return Class
end

--- Runs once, when the state is created.
function StateBase:Init() end

function StateBase:Enter()
	Log.print(`[Ragdoll] {self.Name}`)
end

function StateBase:Step(_DeltaTime: number) end

function StateBase:Exit() end

function StateBase:Destroy() end

return StateBase
