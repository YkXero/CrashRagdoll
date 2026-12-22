-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Janitor = require(Packages.Janitor)
local Networker = require(Packages.Networker)

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CourseConfig = require(Shared.Definitions.Game.Course.CourseConfig)
local CourseModel = require(Shared.Game.Course.CourseModel)
local RagdollRig = require(Shared.Player.Ragdoll.RagdollRig)
local MathUtils = require(Shared.Utils.Math.MathUtils)
local RateLimiter = require(Shared.Utils.Network.RateLimiter)
local Log = require(Shared.Core.Logging.Log)

-- TYPES
type Run = {
	Course: string,
	Spawn: CFrame,
	Axis: Vector3, -- unit, flat: from the Spawn toward the Finish (or the Spawn's facing)
	Length: number?, -- studs from the Spawn to the Finish along Axis
	Character: Model,
	StartedAt: number,
	CrashedAt: number?,
	StillSince: number?,
	LastPosition: Vector3,
}
export type Summary = {
	Course: string,
	Distance: number, -- studs down the course, toward the Finish
	Length: number?, -- studs from the Spawn to the Finish (nil: the course has no Finish)
	Time: number, -- seconds from the start to the end
	Reason: string, -- "Settled" / "Timeout" / "Died" / "Ended"
	Best: number, -- the course's best distance, this run included
	NewBest: boolean,
}

local CourseService = {}
CourseService.__index = CourseService

function CourseService.new(Manager)
	local self = setmetatable({}, CourseService)
	self.Manager = Manager
	self.Janitor = Janitor.new()
	self.Runs = {} :: { [Player]: Run }
	self.LastCourse = {} :: { [Player]: string }
	self.Starting = {} :: { [Player]: boolean }
	self.Unreported = {} :: { [Player]: { Course: string, Time: number } } -- last ended run, until ReportBones
	self.RequestLimiter = RateLimiter.new(CourseConfig.RequestLimit)
	self.BestsLimiter = RateLimiter.new(CourseConfig.BestsLimit)
	self.ReportLimiter = RateLimiter.new(CourseConfig.ReportLimit)
	return self
end

function CourseService:Initialize()
	self.DataService = self.Manager:GetController("DataService")
	self.LoaderService = self.Manager:GetController("LoaderService")
	self.VehicleService = self.Manager:GetController("VehicleService")
	-- Third argument = the ONLY methods clients may call.
	self.Networker = Networker.server.new("CourseService", self, {
		self.StartRun,
		self.Retry,
		self.GetBests,
		self.ReportBones,
	})
	self.Janitor:Add(Players.PlayerRemoving:Connect(function(Player)
		self.Runs[Player] = nil
		self.LastCourse[Player] = nil
		self.Starting[Player] = nil
		self.Unreported[Player] = nil
		self.RequestLimiter:Forget(Player)
		self.BestsLimiter:Forget(Player)
		self.ReportLimiter:Forget(Player)
	end))
end

function CourseService:Start()
	self.Janitor:Add(RunService.Heartbeat:Connect(function()
		self:_Step()
	end))
end

--- Client -> server. Start a run on CourseName (a course in Workspace.Map).
function CourseService:StartRun(Player: Player, CourseName: unknown)
	if self:_Accept(Player, CourseName) then
		self:BeginRun(Player, CourseName :: string)
	end
end

--- Client -> server. The last course again.
function CourseService:Retry(Player: Player)
	local Course = self.LastCourse[Player]
	if self:_Accept(Player, Course) then
		self:BeginRun(Player, Course)
	end
end

--- Client -> server (fetch). Records per course ({ [course]: { Distance, Bones } }), once the data loads.
function CourseService:GetBests(Player: Player): { [string]: { Distance: number?, Bones: number? } }
	local Bests = {}
	if not self.BestsLimiter:Consume(Player) then
		return Bests
	end
	local Data = self.DataService:WaitForData(Player)
	for Course, Record in if Data and type(Data.Courses) == "table" then Data.Courses else {} do
		if type(Record) == "table" then
			Bests[Course] = { Distance = tonumber(Record.BestDistance), Bones = tonumber(Record.BestBones) }
		end
	end
	return Bests
end

--- The client counts bones, so cap them by how long the run was.
function CourseService:ReportBones(Player: Player, Count: unknown): { Best: number, NewBest: boolean }?
	local Run = self.Unreported[Player]
	if not self.ReportLimiter:Consume(Player) or not Run or type(Count) ~= "number" or not MathUtils.IsFinite(Count) then
		return nil
	end
	self.Unreported[Player] = nil
	local Bones = math.floor(math.clamp(Count, 0, CourseConfig.MaxBonesPerSecond * math.max(Run.Time, 1)))
	local Best, NewBest = Bones, false
	self.DataService:Update(Player, "Courses", function(Courses)
		local Record = self:_GetRecord(Courses, Run.Course)
		local Previous = tonumber(Record.BestBones) or 0
		NewBest = Bones > Previous
		Record.BestBones = math.max(Previous, Bones)
		Best = Record.BestBones
	end)
	return { Best = Best, NewBest = NewBest }
end

--- Starts a run (yields while the character loads). Also for Cmdr. False (with a reason) if it can't.
function CourseService:BeginRun(Player: Player, CourseName: string, VehicleId: string?): (boolean, string?)
	local Course = CourseModel.GetCourse(CourseName)
	local Spawn = Course and CourseModel.GetSpawn(Course)
	if not Spawn then
		return self:_Fail(Player, `no course '{CourseName}' with a Spawn marker`)
	end
	if self.Starting[Player] then
		return false, "already starting a run"
	end
	if not self.LoaderService:IsLoaded(Player) then
		return self:_Fail(Player, "not spawned yet")
	end
	self.Starting[Player] = true
	self.Runs[Player] = nil
	self.LastCourse[Player] = CourseName

	local Loaded = pcall(function()
		self.LoaderService:Respawn(Player)
	end)
	local Character = Player.Character
	if not Loaded or not Character or not Player.Parent then
		self.Starting[Player] = nil
		return self:_Fail(Player, "the character didn't load")
	end
	pcall(function()
		Player:RequestStreamAroundAsync(Spawn.Position)
	end)
	Character:PivotTo(Spawn.CFrame + Vector3.yAxis * CourseConfig.StandHeight)
	local Ok, Spawned, Reason = pcall(function()
		return self.VehicleService:Spawn(Player, VehicleId or CourseConfig.Vehicle)
	end)
	self.Starting[Player] = nil
	if not Ok then
		Log.warn(`[CourseService] vehicle spawn failed: {Spawned}`)
		return self:_Fail(Player, "the vehicle didn't spawn")
	end
	if not Spawned then
		return self:_Fail(Player, Reason or "no vehicle")
	end

	local Axis, Length = CourseModel.GetAxis(Course :: Model)
	self.Runs[Player] = {
		Course = CourseName,
		Spawn = Spawn.CFrame,
		Axis = Axis :: Vector3,
		Length = Length,
		Character = Character,
		StartedAt = os.clock(),
		LastPosition = Spawn.Position,
	}
	self.Networker:fire(Player, "RunStarted", CourseName)
	return true
end

--- Ends Player's run now (Reason in the summary). False if they have none.
function CourseService:EndRun(Player: Player, Reason: string): boolean
	local Run = self.Runs[Player]
	if not Run then
		return false
	end
	self.Runs[Player] = nil
	local Progress = math.max((Run.LastPosition - Run.Spawn.Position):Dot(Run.Axis), 0)
	local Distance = math.floor(if Run.Length then math.min(Progress, Run.Length) else Progress)
	local Best, NewBest = self:_RecordRun(Player, Run.Course, Distance)
	local Summary: Summary = {
		Course = Run.Course,
		Distance = Distance,
		Length = Run.Length,
		Time = math.floor((os.clock() - Run.StartedAt) * 10) / 10,
		Reason = Reason,
		Best = Best,
		NewBest = NewBest,
	}
	self.Unreported[Player] = { Course = Run.Course, Time = Summary.Time }
	Log.print(`[CourseService] {Player.Name} run ended ({Reason}): {Summary.Distance} studs in {Summary.Time} s`)
	self.Networker:fire(Player, "RunEnded", Summary)
	return true
end

function CourseService:_Step()
	local Now = os.clock()
	for Player, Run in self.Runs do
		local Character = Player.Character
		local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")
		local Root = Character and Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if Character ~= Run.Character or not Humanoid or Humanoid.Health <= 0 or not Root then
			self:EndRun(Player, "Died")
			continue
		end
		Run.LastPosition = Root.Position
		if Now - Run.StartedAt > CourseConfig.MaxRunTime then
			self:EndRun(Player, "Timeout")
			continue
		end
		if RagdollRig.GetState(Character) ~= RagdollRig.States.Limp then
			continue
		end
		Run.CrashedAt = Run.CrashedAt or Now
		if Root.AssemblyLinearVelocity.Magnitude < CourseConfig.SettleSpeed then
			Run.StillSince = Run.StillSince or Now
		else
			Run.StillSince = nil
		end
		if Run.StillSince and Now - Run.StillSince >= CourseConfig.SettleTime then
			self:EndRun(Player, "Settled")
		elseif Now - (Run.CrashedAt :: number) > CourseConfig.MaxCrashTime then
			self:EndRun(Player, "Timeout")
		end
	end
end

--- Saves the run on the course's record. Returns the best distance and whether this run set it.
function CourseService:_RecordRun(Player: Player, Course: string, Distance: number): (number, boolean)
	local Best, NewBest = Distance, false
	self.DataService:Update(Player, "Courses", function(Courses)
		local Record = self:_GetRecord(Courses, Course)
		Record.Runs = (tonumber(Record.Runs) or 0) + 1
		local Previous = tonumber(Record.BestDistance) or 0
		NewBest = Distance > Previous
		Record.BestDistance = math.max(Previous, Distance)
		Best = Record.BestDistance
	end)
	return Best, NewBest
end

--- The course's record in Data.Courses, made if missing.
function CourseService:_GetRecord(Courses, Course: string)
	local Record = Courses[Course]
	if type(Record) ~= "table" then
		Record = { BestDistance = 0, BestBones = 0, Runs = 0 }
		Courses[Course] = Record
	end
	return Record
end

--- Whether a client's run request goes on. A refusal has to answer: the client waits behind its curtain.
function CourseService:_Accept(Player: Player, CourseName: unknown): boolean
	if self.Starting[Player] then
		return false -- no answer needed, that run's own is coming
	end
	if type(CourseName) ~= "string" then
		self:_Fail(Player, "no course to start")
		return false
	end
	if not self.RequestLimiter:Consume(Player) then
		self:_Fail(Player, "too many run requests")
		return false
	end
	return true
end

--- Tells the client the run didn't start (its menu comes back). Returns false + Reason for callers.
function CourseService:_Fail(Player: Player, Reason: string): (boolean, string)
	Log.warn(`[CourseService] {Player.Name}: {Reason}`)
	self.Networker:fire(Player, "RunFailed", Reason)
	return false, Reason
end

function CourseService:Destroy()
	self.Janitor:Destroy()
	self.Networker:destroy()
end

return CourseService
