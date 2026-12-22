--!strict

-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

-- PACKAGES
local ProfileStore = require(ServerScriptService:WaitForChild("ServerPackages").ProfileStore)
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Signal = require(Packages.Signal)

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared:WaitForChild("Core"):WaitForChild("Logging"):WaitForChild("Log"))
local TableUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Data"):WaitForChild("TableUtils"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Math"):WaitForChild("MathUtils"))
local Template = require(script.Parent.Helpers.Template)
local DataConfig = require(script.Parent.Helpers.DataConfig)
local DataRepair = require(script.Parent.Helpers.DataRepair)

-- CONSTANTS
local ENVIRONMENT = if RunService:IsStudio() then "Studio" else "Live"
local BUILD = if DataConfig.Test then "Test" else "Release"
local STORE_NAME = if DataConfig.MockData then `MockData_{os.time()}` else DataConfig.StoreNames[BUILD][ENVIRONMENT]

-- CLASS
local DataService = {}
DataService.__index = DataService

-- CONSTRUCTOR
function DataService.new(Manager)
	local self = setmetatable({}, DataService)

	self.Manager = Manager
	self.Store = ProfileStore.New(STORE_NAME, Template)
	self.Profiles = {} -- [Player] = Profile
	self.Waiters = {} -- [Player] = { resume functions from WaitForData }
	self.ProfileLoaded = Signal.new() -- (Player, Profile)
	--- Fires right before the session ends, while data can still be written.
	self.ProfileUnloading = Signal.new() -- (Player, Profile)

	return self
end

function DataService:Initialize()
	Players.PlayerAdded:Connect(function(Player)
		self:_OnPlayerAdded(Player)
	end)

	Players.PlayerRemoving:Connect(function(Player)
		self:_OnPlayerRemoving(Player)
	end)

	-- Players who joined before this service started (Studio playtest).
	for _, Player in Players:GetPlayers() do
		task.spawn(function()
			self:_OnPlayerAdded(Player)
		end)
	end

	game:BindToClose(function()
		self:_OnClose()
	end)

	Log.print(`[DataService] Initialized ({STORE_NAME})`)
end

function DataService:_OnClose()
	for Player, Profile in table.clone(self.Profiles) do
		self:_Release(Player, Profile)
	end
end

-- PRIVATE METHODS
function DataService:_OnPlayerAdded(Player: Player)
	local Key = string.format(DataConfig.KeyPattern, Player.UserId)
	local Profile = self.Store:StartSessionAsync(Key, {
		Cancel = function()
			return Player.Parent == nil
		end,
	})

	if not Profile then
		-- Load failed (e.g. another server is still holding the session), or they left mid-load.
		self:_ResumeWaiters(Player, nil)
		Player:Kick("Unable to load profile data - Please rejoin")
		return
	end

	Profile:AddUserId(Player.UserId) -- GDPR
	Profile:Reconcile() -- Fill in keys added to the Template since this profile was saved
	DataRepair.Repair(Profile)

	-- Also fires when we end the session ourselves; only kick if someone else took it.
	Profile.OnSessionEnd:Connect(function()
		if ProfileStore.IsClosing or self.Profiles[Player] ~= Profile then
			return
		end
		self.Profiles[Player] = nil
		Log.warn("[DataService] Session taken elsewhere for", Player.Name)
		Player:Kick("Profile session ended - Please rejoin")
	end)

	if Player.Parent == nil then
		-- Left before the profile finished loading.
		self:_ResumeWaiters(Player, nil)
		Profile:EndSession()
		return
	end

	-- count playtime on every save, so a crash doesn't lose the session
	local LastFlush = os.clock()
	Profile.OnSave:Connect(function()
		local Now = os.clock()
		local Elapsed = math.floor(Now - LastFlush)
		local Stats = Profile.Data.Stats
		if Elapsed > 0 and type(Stats) == "table" then
			Stats.PlaytimeSeconds = (tonumber(Stats.PlaytimeSeconds) or 0) + Elapsed
			LastFlush += Elapsed
		end
	end)

	self.Profiles[Player] = Profile
	Log.print("[DataService] Profile loaded for", Player.Name)
	self:_ResumeWaiters(Player, Profile.Data)
	self.ProfileLoaded:Fire(Player, Profile)
end

function DataService:_OnPlayerRemoving(Player: Player)
	self:_ResumeWaiters(Player, nil)

	local Profile = self.Profiles[Player]
	if Profile then
		self:_Release(Player, Profile)
	end
end

--- Fires ProfileUnloading while the data can still be changed.
function DataService:_Release(Player: Player, Profile)
	if self.Profiles[Player] ~= Profile then
		return -- already released (leaving while the server shuts down)
	end
	self.ProfileUnloading:Fire(Player, Profile)
	self.Profiles[Player] = nil
	Profile:EndSession()
end

--- Wakes every WaitForData call for this player with `Data` (nil = gave up).
function DataService:_ResumeWaiters(Player: Player, Data)
	local List = self.Waiters[Player]
	if not List then
		return
	end
	self.Waiters[Player] = nil
	for _, Resume in List do
		Resume(Data)
	end
end

-- PUBLIC METHODS

--- True once the player's profile has loaded and is safe to read or write.
function DataService:IsLoaded(Player: Player): boolean
	return self.Profiles[Player] ~= nil
end

--- The player's LIVE profile data table, or nil if the profile has not loaded.
function DataService:GetData(Player: Player)
	local Profile = self.Profiles[Player]
	return Profile and Profile.Data
end

--- Waits for the data to load. nil if the player leaves or it times out.
function DataService:WaitForData(Player: Player, TimeoutSeconds: number?)
	local Data = self:GetData(Player)
	if Data or Player.Parent == nil then
		return Data
	end

	local Thread = coroutine.running()
	local Resumed = false
	local function Resume(Value)
		if Resumed then
			return
		end
		Resumed = true
		task.spawn(Thread, Value)
	end

	local List = self.Waiters[Player]
	if not List then
		List = {}
		self.Waiters[Player] = List
	end
	table.insert(List, Resume)

	local Timer = task.delay(TimeoutSeconds or 30, Resume, nil)
	local Result = coroutine.yield()

	-- Woken by the load/leave: stop the timer. Woken by the timer: drop our entry from the list.
	if coroutine.status(Timer) == "suspended" then
		task.cancel(Timer)
	end
	local Current = self.Waiters[Player]
	local Index = Current and table.find(Current, Resume)
	if Index then
		table.remove(Current, Index)
	end

	return Result
end

--- Tables are live: editing one saves it.
function DataService:Get(Player: Player, Key: string)
	local Data = self:GetData(Player)
	return Data and Data[Key]
end

--- Returns false if it couldn't be set.
function DataService:Set(Player: Player, Key: string, Value: any): boolean
	local Data = self:GetData(Player)
	if not Data then
		Log.warn(`[DataService] Set('{Key}') dropped - no profile loaded for {Player.Name}`)
		return false
	end
	if type(Value) == "number" and not MathUtils.IsFinite(Value) then
		Log.warn(`[DataService] Set('{Key}') rejected a non-finite number`)
		return false
	end
	Data[Key] = Value
	return true
end

--- Edits a table field. Return a new table to replace it.
function DataService:Update(Player: Player, Key: string, Transform: (any) -> any?): boolean
	local Data = self:GetData(Player)
	if not Data then
		Log.warn(`[DataService] Update('{Key}') dropped - no profile loaded for {Player.Name}`)
		return false
	end

	local Current = Data[Key]
	if type(Current) ~= "table" then
		if Current ~= nil then
			Log.warn(`[DataService] Update('{Key}') found a {type(Current)} where a table belongs; resetting`)
		end
		local Default = (Template :: any)[Key]
		Current = if type(Default) == "table" then TableUtils.DeepCopy(Default) else {}
		Data[Key] = Current
	end

	local Replacement = Transform(Current)
	if Replacement ~= nil then
		Data[Key] = Replacement
	end
	return true
end

--- Resets the field to its default first if it isn't a number.
function DataService:Increment(Player: Player, Key: string, Amount: number): boolean
	local Data = self:GetData(Player)
	if not Data then
		Log.warn(`[DataService] Increment('{Key}') dropped - no profile loaded for {Player.Name}`)
		return false
	end
	if type(Amount) ~= "number" or not MathUtils.IsFinite(Amount) then
		Log.warn(`[DataService] Increment('{Key}') ignored a non-finite amount`)
		return false
	end

	local Current = Data[Key]
	if type(Current) ~= "number" then
		local Default = (Template :: any)[Key]
		Log.warn(`[DataService] Increment('{Key}') found {type(Current)} for {Player.Name}; restoring the template default`)
		Current = if type(Default) == "number" then Default else 0
	end

	local NewValue = Current + Amount
	if not MathUtils.IsFinite(NewValue) then
		Log.warn(`[DataService] Increment('{Key}') would overflow for {Player.Name}; dropped`)
		return false
	end
	Data[Key] = NewValue
	return true
end

return DataService
