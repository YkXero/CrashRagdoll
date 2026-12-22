--!strict

return function(Context, Player: Player, Key: string, RawValue: string)
	local DataService = Context.Manager:GetController("DataService")
	local Current = DataService:Get(Player, Key)
	-- only existing keys, so a typo doesn't get saved
	if Current == nil then
		return `{Player.Name} has no key '{Key}' (or no profile loaded)`
	end
	if type(Current) == "table" then
		return `'{Key}' is a table; edit it in code or add a dedicated command`
	end

	local Value: any = RawValue
	if tonumber(RawValue) then
		Value = tonumber(RawValue)
	elseif RawValue == "true" or RawValue == "false" then
		Value = RawValue == "true"
	end
	if type(Value) ~= type(Current) then
		return `'{Key}' is a {type(Current)}, got a {type(Value)}`
	end

	if not DataService:Set(Player, Key, Value) then
		return `Could not set '{Key}' (see Output)`
	end
	return `{Player.Name}.{Key} = {tostring(Value)}`
end
