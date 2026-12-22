--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Log = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Core"):WaitForChild("Logging"):WaitForChild("Log"))

-- CONSTANTS
--- Old key -> new key. Numbers are added onto the new key, anything else overwrites it.
--- Example: `Coins = "Cash"`.
local MIGRATIONS: { [string]: string } = {}

local DataRepair = {}

function DataRepair.Repair(Profile)
	local Data = Profile.Data

	local Results = {
		DataRepair._ApplyMigrations(Data),
		DataRepair._StampJoinDate(Data),
	}

	if table.find(Results, true) then
		Log.print("[DataRepair] Profile data was repaired/migrated for UserId:", Profile.UserIds[1])
	end
end

function DataRepair._ApplyMigrations(Data: any): boolean
	local Changed = false

	for OldKey, NewKey in MIGRATIONS do
		local OldValue = Data[OldKey]
		if OldValue == nil then
			continue
		end

		Log.warn(`[DataRepair] Migrating '{OldKey}' ({tostring(OldValue)}) to '{NewKey}'`)
		local NewValue = Data[NewKey]
		local CanAdd = type(OldValue) == "number" and (NewValue == nil or type(NewValue) == "number")
		Data[NewKey] = if CanAdd then (NewValue or 0) + OldValue else OldValue
		Data[OldKey] = nil
		Changed = true
	end

	return Changed
end

function DataRepair._StampJoinDate(Data: any): boolean
	if (Data.JoinedAt or 0) ~= 0 then
		return false
	end
	Data.JoinedAt = os.time()
	return true
end

return DataRepair
