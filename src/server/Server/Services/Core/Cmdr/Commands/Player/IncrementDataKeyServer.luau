--!strict

return function(Context, Player: Player, Key: string, Amount: number)
	local DataService = Context.Manager:GetController("DataService")
	if not DataService:Increment(Player, Key, Amount) then
		return `Could not increment '{Key}' (see Output)`
	end
	return `{Player.Name}.{Key} = {tostring(DataService:Get(Player, Key))}`
end
