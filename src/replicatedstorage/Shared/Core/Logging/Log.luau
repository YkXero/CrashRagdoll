--!strict

local RunService = game:GetService("RunService")

local Log = {}

local Enabled: boolean = RunService:IsStudio()

function Log.print(...: any)
	if Enabled then
		print(...)
	end
end

function Log.warn(...: any)
	if Enabled then
		warn(...)
	end
end

return Log
