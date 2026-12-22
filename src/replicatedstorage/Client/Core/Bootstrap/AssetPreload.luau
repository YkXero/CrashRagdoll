--!strict

-- SERVICES
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Log = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Core"):WaitForChild("Logging"):WaitForChild("Log"))

-- CONSTANTS
local MAX_PRELOAD_TIME = 10 -- preload is a nicety; never hold the player on the cover longer

local AssetPreload = {}

function AssetPreload.Run()
	local Assets = ReplicatedStorage:FindFirstChild("Assets")
	if not Assets then
		return
	end

	local Items = Assets:GetDescendants()
	if #Items == 0 then
		return
	end

	local Thread = coroutine.running()
	local Resumed = false
	local function Resume()
		if not Resumed then
			Resumed = true
			task.spawn(Thread)
		end
	end

	local Timer = task.delay(MAX_PRELOAD_TIME, Resume)
	task.spawn(function()
		local Ok, Err = pcall(ContentProvider.PreloadAsync, ContentProvider, Items)
		if not Ok then
			Log.warn(`[AssetPreload] PreloadAsync failed - {Err}`)
		end
		Resume()
	end)
	coroutine.yield()
	if coroutine.status(Timer) == "suspended" then
		task.cancel(Timer)
	end
end

return AssetPreload
