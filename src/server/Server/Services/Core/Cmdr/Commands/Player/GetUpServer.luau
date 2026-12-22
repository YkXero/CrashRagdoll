--!strict

return function(Context, Targets: { Player })
	local RagdollService = Context.Manager:GetController("RagdollService")
	local Count = 0
	for _, Player in Targets do
		if RagdollService:GetUp(Player) then
			Count += 1
		end
	end
	return `{Count} player(s) got up`
end
