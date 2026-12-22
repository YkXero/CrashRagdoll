--!strict

return function(Context, Targets: { Player })
	local CourseService = Context.Manager:GetController("CourseService")
	local Count = 0
	for _, Player in Targets do
		if CourseService:EndRun(Player, "Ended") then
			Count += 1
		end
	end
	return `Ended {Count} run(s)`
end
