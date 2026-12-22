--!strict

-- CONSTANTS
local START_SUFFIX = "_Start"
local END_SUFFIX = "_End"

-- Workspace.Map.<Course>.Markers: Spawn, Finish, Traffic_<Highway>_<Lane>_Start / _End, Shot_<n>.
local CourseModel = {}

CourseModel.Markers = "Markers"
CourseModel.Spawn = "Spawn"
CourseModel.Finish = "Finish"
CourseModel.LanePrefix = "Traffic_"
CourseModel.ShotPrefix = "Shot_"
CourseModel.DriftAttribute = "Drift" -- studs the camera moves over the shot, in the Shot's own space

export type Shot = {
	Index: number,
	CFrame: CFrame,
	Drift: Vector3?, -- the Shot's Drift attribute (its own space), nil = the default
}

export type Lane = {
	Name: string, -- "<Highway>_<Lane>", e.g. "H1_E1"
	Start: Vector3,
	End: Vector3,
}

--- Every course in Workspace.Map (a Model with Markers).
function CourseModel.GetCourses(): { Model }
	local Courses = {}
	local Map = workspace:FindFirstChild("Map")
	if not Map then
		return Courses
	end
	for _, Child in Map:GetChildren() do
		if Child:IsA("Model") and Child:FindFirstChild(CourseModel.Markers) then
			table.insert(Courses, Child)
		end
	end
	return Courses
end

function CourseModel.GetCourse(Name: string): Model?
	local Map = workspace:FindFirstChild("Map")
	local Course = Map and Map:FindFirstChild(Name)
	return if Course and Course:IsA("Model") and Course:FindFirstChild(CourseModel.Markers) then Course else nil
end

function CourseModel.GetSpawn(Course: Model): BasePart?
	local Markers = Course:FindFirstChild(CourseModel.Markers)
	local Spawn = Markers and Markers:FindFirstChild(CourseModel.Spawn)
	return if Spawn and Spawn:IsA("BasePart") then Spawn else nil
end

function CourseModel.GetFinish(Course: Model): BasePart?
	local Markers = Course:FindFirstChild(CourseModel.Markers)
	local Finish = Markers and Markers:FindFirstChild(CourseModel.Finish)
	return if Finish and Finish:IsA("BasePart") then Finish else nil
end

--- Direction from Spawn to Finish, and the distance between them.
function CourseModel.GetAxis(Course: Model): (Vector3?, number?)
	local Spawn = CourseModel.GetSpawn(Course)
	if not Spawn then
		return nil, nil
	end
	local Finish = CourseModel.GetFinish(Course)
	local Flat = if Finish then (Finish.Position - Spawn.Position) * Vector3.new(1, 0, 1) else Vector3.zero
	if Flat.Magnitude < 1 then
		return (Spawn.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit, nil
	end
	return Flat.Unit, math.floor(Flat.Magnitude)
end

--- The course picker's camera shots, in order (Shot_1, Shot_2...).
function CourseModel.GetShots(Course: Model): { Shot }
	local Shots = {}
	local Markers = Course:FindFirstChild(CourseModel.Markers)
	if not Markers then
		return Shots
	end
	for _, Part in Markers:GetChildren() do
		local Index = tonumber(string.match(Part.Name, "^" .. CourseModel.ShotPrefix .. "(%d+)$"))
		if Index and Part:IsA("BasePart") then
			local Drift = Part:GetAttribute(CourseModel.DriftAttribute)
			table.insert(Shots, {
				Index = Index,
				CFrame = Part.CFrame,
				Drift = if typeof(Drift) == "Vector3" then Drift else nil,
			})
		end
	end
	table.sort(Shots, function(A, B)
		return A.Index < B.Index
	end)
	return Shots
end

--- The course's traffic lanes (a lane needs both its _Start and _End marker).
function CourseModel.GetLanes(Course: Model): { Lane }
	local Lanes = {}
	local Markers = Course:FindFirstChild(CourseModel.Markers)
	if not Markers then
		return Lanes
	end
	for _, Start in Markers:GetChildren() do
		local Name = Start.Name
		local Prefix, Suffix = string.sub(Name, 1, #CourseModel.LanePrefix), string.sub(Name, -#START_SUFFIX)
		if Start:IsA("BasePart") and Prefix == CourseModel.LanePrefix and Suffix == START_SUFFIX then
			local LaneName = string.sub(Name, #CourseModel.LanePrefix + 1, -#START_SUFFIX - 1)
			local End = Markers:FindFirstChild(CourseModel.LanePrefix .. LaneName .. END_SUFFIX)
			if End and End:IsA("BasePart") then
				table.insert(Lanes, { Name = LaneName, Start = Start.Position, End = End.Position })
			end
		end
	end
	return Lanes
end

return CourseModel
