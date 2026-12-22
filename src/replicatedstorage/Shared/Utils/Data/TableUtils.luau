--!strict

local TableUtils = {}

--- Deep copy, so players never share a default table.
function TableUtils.DeepCopy<T>(Value: T): T
	if type(Value) ~= "table" then
		return Value
	end
	local Copy = {}
	for Key, Inner in Value :: any do
		Copy[Key] = TableUtils.DeepCopy(Inner)
	end
	return Copy :: any
end

--- Shallow merge into a new table.
function TableUtils.Merge(Base: { [string]: any }?, Patch: { [string]: any }?): { [string]: any }
	local Merged = if type(Base) == "table" then table.clone(Base) else {}
	if type(Patch) == "table" then
		for Key, Value in Patch do
			Merged[Key] = Value
		end
	end
	return Merged
end

return TableUtils
