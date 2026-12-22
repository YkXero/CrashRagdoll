--!strict

-- SERVICES
local HttpService = game:GetService("HttpService")

return function(Context, Player: Player, Key: string?)
	local DataService = Context.Manager:GetController("DataService")
	local Data = DataService:GetData(Player)
	if not Data then
		return `{Player.Name} has no profile loaded`
	end

	local Value = if Key then Data[Key] else Data
	if Value == nil then
		return `{Player.Name} has no key '{Key}'`
	end
	if type(Value) ~= "table" then
		return `{Player.Name}.{Key} = {tostring(Value)}`
	end

	local Ok, Json = pcall(HttpService.JSONEncode, HttpService, Value)
	return if Ok then Json else `Could not encode: {Json}`
end
