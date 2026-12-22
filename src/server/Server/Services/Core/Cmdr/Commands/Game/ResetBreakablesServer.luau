--!strict

return function(Context, Targets: { Player })
	local BreakableService = Context.Manager:GetController("BreakableService")
	for _, Player in Targets do
		BreakableService:Reset(Player)
	end
	return `Reset breakables for {#Targets} player(s)`
end
