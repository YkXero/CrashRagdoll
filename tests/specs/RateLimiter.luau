--!strict

local RateLimiter = require("../../src/replicatedstorage/Shared/Utils/Network/RateLimiter")

-- Slow enough that nothing refills while a test runs; time passes by rewinding LastRefill.
local OPTIONS = { Capacity = 3, RefillPerSecond = 0.001 }

return {
	["allows a burst up to Capacity, then refuses"] = function()
		local Limiter = RateLimiter.new(OPTIONS)
		for _ = 1, 3 do
			assert(Limiter:Consume("A"))
		end
		assert(not Limiter:Consume("A"))
	end,

	["keys don't share a bucket"] = function()
		local Limiter = RateLimiter.new(OPTIONS)
		assert(Limiter:Consume("A", 3))
		assert(Limiter:Consume("B"))
	end,

	["refills over time, never past Capacity"] = function()
		local Limiter = RateLimiter.new(OPTIONS)
		assert(Limiter:Consume("A", 3))
		Limiter.Buckets.A.LastRefill -= 1e6
		assert(Limiter:Consume("A", 3))
		assert(not Limiter:Consume("A"))
	end,

	["Forget starts the key over"] = function()
		local Limiter = RateLimiter.new(OPTIONS)
		assert(Limiter:Consume("A", 3))
		Limiter:Forget("A")
		assert(Limiter:Consume("A", 3))
	end,
}
