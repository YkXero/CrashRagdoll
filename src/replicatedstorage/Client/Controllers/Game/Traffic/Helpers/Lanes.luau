--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Definitions = Shared:WaitForChild("Definitions"):WaitForChild("Game")
local TrafficConfig = require(Definitions:WaitForChild("Traffic"):WaitForChild("TrafficConfig"))
local CourseModel = require(Shared:WaitForChild("Game"):WaitForChild("Course"):WaitForChild("CourseModel"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Math"):WaitForChild("MathUtils"))

-- TYPES
export type Lane = {
	Start: Vector3,
	End: Vector3,
	Middle: Vector3,
	Speed: number,
	NextStart: number,
	Highway: string, -- "<Course>/H1": the lanes of both directions of one highway
	Neighbors: { Lane }, -- the lanes beside it, same direction
}

local Lanes = {}

--- Every lane of every course.
function Lanes.Find(Now: number): { Lane }
	local All: { Lane } = {}
	for _, Course in CourseModel.GetCourses() do
		local Groups = {} :: { [string]: { [number]: Lane } } -- "H1_E" -> lane number -> lane
		for _, Found in CourseModel.GetLanes(Course) do
			local Lane: Lane = {
				Start = Found.Start,
				End = Found.End,
				Middle = (Found.Start + Found.End) / 2,
				Speed = MathUtils.RandomRange(TrafficConfig.Speed),
				NextStart = Now + MathUtils.RandomRange(TrafficConfig.Interval),
				Highway = `{Course.Name}/{string.match(Found.Name, "^([^_]+)_") or Found.Name}`,
				Neighbors = {},
			}
			table.insert(All, Lane)
			local Group, Number = string.match(Found.Name, "^(.-)(%d+)$")
			if Group and Number then
				Groups[Group] = Groups[Group] or {}
				Groups[Group][tonumber(Number) :: number] = Lane
			end
		end
		Lanes._LinkNeighbors(Groups)
	end
	return All
end

function Lanes._LinkNeighbors(Groups: { [string]: { [number]: Lane } })
	for _, Group in Groups do
		for Number, Lane in Group do
			for _, Beside in { Number - 1, Number + 1 } do
				if Group[Beside] then
					table.insert(Lane.Neighbors, Group[Beside])
				end
			end
		end
	end
end

--- Whether any of Points lies in Lane, From..To studs ahead of Car (negative = behind).
function Lanes.IsBlocked(Car: any, Lane: Lane, Points: { Vector3 }, From: number, To: number): boolean
	local Position: Vector3 = Car.Chassis.Position
	for _, Point in Points do
		local Along = (Point - Position):Dot(Car.Direction)
		local Across = math.abs((Point - Lane.Start):Dot(Car.Side))
		if Along > From and Along < To and Across < TrafficConfig.Avoid.Width then
			return true
		end
	end
	return false
end

--- A lane beside Lane that Car can move into: no crash ahead in it, no car beside or just behind.
function Lanes.FindClear(Car: any, Lane: Lane, Crashes: { Vector3 }, Others: { Vector3 }, Reach: number): Lane?
	local Avoid = TrafficConfig.Avoid
	local Options = table.clone(Lane.Neighbors)
	if #Options == 2 and math.random() < 0.5 then
		Options[1], Options[2] = Options[2], Options[1]
	end
	for _, Option in Options do
		local Crashed = Lanes.IsBlocked(Car, Option, Crashes, -Avoid.ClearBehind, Reach)
		if not Crashed and not Lanes.IsBlocked(Car, Option, Others, -Avoid.ClearBehind, Avoid.ClearAhead) then
			return Option
		end
	end
	return nil
end

return Lanes
