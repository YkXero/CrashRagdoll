--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Charm = require(Packages:WaitForChild("charm")) :: any
local Janitor = require(Packages:WaitForChild("Janitor"))
local Networker = require(Packages:WaitForChild("Networker"))

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CourseModel = require(Shared:WaitForChild("Game"):WaitForChild("Course"):WaitForChild("CourseModel"))
local CourseList = require(Shared:WaitForChild("Definitions"):WaitForChild("Game"):WaitForChild("Course"):WaitForChild("CourseList"))
local Flyover = require(script.Parent:WaitForChild("Helpers"):WaitForChild("Flyover"))
local State = ReplicatedStorage:WaitForChild("Client"):WaitForChild("State")
local CourseState = require(State:WaitForChild("Game"):WaitForChild("Course"):WaitForChild("CourseState"))
local BonesState = require(State:WaitForChild("Player"):WaitForChild("Bones"):WaitForChild("BonesState"))

local CourseSession = {}
CourseSession.__index = CourseSession

function CourseSession.new()
	local self = setmetatable({}, CourseSession)
	self.Janitor = Janitor.new()
	self.Flyover = self.Janitor:Add(Flyover.new(), "Destroy")
	return self
end

function CourseSession:Start()
	self.Networker = Networker.client.new("CourseService", self)
	self.Janitor:Add(function()
		self.Networker:destroy()
	end)
	self.Janitor:Add(CourseState.Requested:Connect(function(Kind: string, Course: string?)
		if Kind == "Pick" then
			self.Networker:fire("StartRun", Course)
		elseif Kind == "Retry" then
			self.Networker:fire("Retry")
		end
	end))

	self.Janitor:Add(Charm.subscribe(CourseState.Phase, function()
		self:_UpdateCamera()
	end))
	self.Janitor:Add(Charm.subscribe(CourseState.Selected, function()
		self:_UpdateCamera()
	end))
	self:_UpdateCamera()

	task.spawn(function()
		local Bests = self.Networker:fetch("GetBests")
		if type(Bests) == "table" then
			CourseState.SetBests(Bests)
		end
	end)

	task.spawn(function() -- don't hold up the boot waiting for the map
		local Map = workspace:WaitForChild("Map")
		self.Janitor:Add(Map.ChildAdded:Connect(function()
			self:_ListCourses()
		end))
		self.Janitor:Add(Map.ChildRemoved:Connect(function()
			self:_ListCourses()
		end))
		self:_ListCourses()
	end)
end

--- Server -> client. The run on Course has started (we're in the car).
function CourseSession:RunStarted(_Course: string)
	CourseState.SetDriving()
end

--- Fly over the course while picking, hold still while starting, then give the camera back.
function CourseSession:_UpdateCamera()
	local Phase = CourseState.Phase()
	local Selected = CourseState.Selected()
	if Phase == "Picking" then
		if Selected then
			self.Flyover:Play(Selected)
		end
	elseif Phase == "Starting" then
		self.Flyover:Hold()
		CourseState.SetCurtain(true)
	else
		self.Flyover:Stop()
		CourseState.SetCurtain(false)
	end
end

--- Server -> client. The run is over.
function CourseSession:RunEnded(Summary: CourseState.Result)
	CourseState.SetResult(Summary) -- bones stop counting here (Phase leaves Driving)
	local Broken = BonesState.Broken()
	task.spawn(function()
		local Reply = self.Networker:fetch("ReportBones", Broken)
		if type(Reply) == "table" and type(Reply.Best) == "number" then
			CourseState.SetBonesResult(Summary.Course, Reply.Best, Reply.NewBest == true)
		end
	end)
end

--- Server -> client. The run couldn't start.
function CourseSession:RunFailed(_Reason: string)
	CourseState.SetFailed()
end

function CourseSession:_ListCourses()
	local Courses: { CourseState.Course } = {}
	for _, Course in CourseModel.GetCourses() do
		local Entry = CourseList[Course.Name]
		local _, Length = CourseModel.GetAxis(Course)
		table.insert(Courses, {
			Name = Course.Name,
			DisplayName = if Entry then Entry.DisplayName else Course.Name,
			Length = Length,
		})
	end
	table.sort(Courses, function(A, B)
		local OrderA = if CourseList[A.Name] then CourseList[A.Name].Order else math.huge
		local OrderB = if CourseList[B.Name] then CourseList[B.Name].Order else math.huge
		if OrderA ~= OrderB then
			return OrderA < OrderB
		end
		return A.Name < B.Name
	end)
	CourseState.SetCourses(Courses)
end

function CourseSession:Destroy()
	self.Janitor:Destroy()
end

return CourseSession
