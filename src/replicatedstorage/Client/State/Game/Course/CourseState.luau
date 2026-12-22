--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Charm = require(Packages:WaitForChild("charm")) :: any
local Signal = require(Packages:WaitForChild("Signal"))

-- TYPES
export type Phase = "Picking" | "Starting" | "Driving" | "Results"
export type Course = {
	Name: string, -- the Model's name in Workspace.Map (what the server is sent)
	DisplayName: string,
	Length: number?, -- studs from the Spawn to the Finish
}
export type Record = {
	Distance: number?, -- farthest run, studs
	Bones: number?, -- most bones broken in one run
}
export type Result = {
	Course: string,
	Distance: number, -- studs toward the Finish
	Length: number?, -- studs from the Spawn to the Finish
	Time: number, -- seconds
	Reason: string,
	Best: number, -- the course's best distance, this run included
	NewBest: boolean,
	BestBones: number?, -- the course's most bones, this run included (arrives just after the result)
	NewBestBones: boolean?,
}

local CourseState = {}

--- Charm atom of Phase.
CourseState.Phase = Charm.atom("Picking")

--- The courses in the place, in picker order (Charm atom of { Course }).
CourseState.Courses = Charm.atom({})

--- Name of the course the picker shows (Charm atom of string?).
CourseState.Selected = Charm.atom(nil)

--- The player's records per course name (Charm atom of { [string]: Record }).
CourseState.Bests = Charm.atom({})

--- The screen is going black (camera cuts, starting a run). Charm atom of boolean.
CourseState.Curtain = Charm.atom(false)

--- The last run's summary (Charm atom of Result?).
CourseState.Result = Charm.atom(nil)

--- (Kind: "Pick" | "Retry", Course: string?): the UI asked for a run. CourseSession listens.
CourseState.Requested = Signal.new()

function CourseState.Pick(Course: string)
	if CourseState.Phase() == "Starting" then
		return
	end
	CourseState.Phase("Starting")
	CourseState.Requested:Fire("Pick", Course)
end

function CourseState.Retry()
	if CourseState.Phase() == "Starting" then
		return
	end
	CourseState.Phase("Starting")
	CourseState.Requested:Fire("Retry")
end

--- Back to the course picker, on the course just played (no server call until a course is picked).
function CourseState.ChangeCourse()
	local Result = CourseState.Result()
	if Result then
		CourseState.Select(Result.Course)
	end
	CourseState.Phase("Picking")
end

function CourseState.Select(Name: string)
	CourseState.Selected(Name)
end

--- The picker's arrows: Step = -1 / 1, wrapping around.
function CourseState.Cycle(Step: number)
	local Courses = CourseState.Courses()
	if #Courses == 0 then
		return
	end
	local Index = 1
	for At, Course in Courses do
		if Course.Name == CourseState.Selected() then
			Index = At
		end
	end
	CourseState.Selected(Courses[(Index - 1 + Step) % #Courses + 1].Name)
end

--- Sets the courses; keeps the selection if it's still there, else the first course.
function CourseState.SetCourses(Courses: { Course })
	CourseState.Courses(Courses)
	local Selected = CourseState.Selected()
	for _, Course in Courses do
		if Course.Name == Selected then
			return
		end
	end
	CourseState.Selected(if Courses[1] then Courses[1].Name else nil)
end

function CourseState.SetBests(Bests: { [string]: Record })
	CourseState.Bests(Bests)
end

--- The course's most bones, as the server saved it after the run; fills in that run's Result too.
function CourseState.SetBonesResult(Course: string, Best: number, NewBest: boolean)
	CourseState._SetRecord(Course, "Bones", Best)
	local Result = CourseState.Result()
	if Result and Result.Course == Course then
		local Copy = table.clone(Result)
		Copy.BestBones, Copy.NewBestBones = Best, NewBest
		CourseState.Result(Copy)
	end
end

function CourseState._SetRecord(Course: string, Key: string, Value: number)
	CourseState.Bests(function(Bests)
		local Copy = table.clone(Bests)
		local Record = table.clone(Copy[Course] or {})
		Record[Key] = Value
		Copy[Course] = Record
		return Copy
	end)
end

function CourseState.SetCurtain(Closed: boolean)
	CourseState.Curtain(Closed)
end

function CourseState.SetDriving()
	CourseState.Phase("Driving")
end

function CourseState.SetResult(Result: Result)
	CourseState.Result(Result)
	CourseState._SetRecord(Result.Course, "Distance", Result.Best)
	CourseState.Phase("Results")
end

--- The server refused or failed to start the run: back to where the player asked from.
function CourseState.SetFailed()
	CourseState.Phase(if CourseState.Result() then "Results" else "Picking")
end

return CourseState
