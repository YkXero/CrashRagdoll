--!strict

return function(Context, Targets: { Player }, VehicleId: string?)
	local VehicleService = Context.Manager:GetController("VehicleService")
	local Id = VehicleId or "Sedan"
	local Count, Problem = 0, nil
	for _, Player in Targets do
		local Spawned, Reason = VehicleService:Spawn(Player, Id)
		if Spawned then
			Count += 1
		else
			Problem = Reason
		end
	end
	return if Problem then `Spawned {Count}; failed: {Problem}` else `Spawned {Count} {Id}(s)`
end
