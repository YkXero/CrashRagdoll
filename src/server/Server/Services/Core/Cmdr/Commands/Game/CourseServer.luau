--!strict

return function(Context, Targets: { Player }, CourseName: string?, VehicleId: string?)
	local CourseService = Context.Manager:GetController("CourseService")
	local Course = CourseName or "Highway"
	local Count, Problem = 0, nil
	for _, Player in Targets do
		local Started, Reason = CourseService:BeginRun(Player, Course, VehicleId)
		if Started then
			Count += 1
		else
			Problem = Reason
		end
	end
	return if Problem then `Sent {Count}; failed: {Problem}` else `Sent {Count} to {Course}`
end
