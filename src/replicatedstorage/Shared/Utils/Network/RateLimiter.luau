--!strict

local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type Options = {
	--- Calls allowed back-to-back from idle. Also the ceiling the bucket refills to.
	Capacity: number,
	--- Tokens restored per second, i.e. the sustained call rate once the burst is spent.
	RefillPerSecond: number,
}

export type Bucket = {
	Tokens: number,
	LastRefill: number,
}

function RateLimiter.new(Options: Options)
	assert(Options.Capacity > 0, "RateLimiter Capacity must be > 0")
	assert(Options.RefillPerSecond > 0, "RateLimiter RefillPerSecond must be > 0")

	local self = setmetatable({}, RateLimiter)
	self.Capacity = Options.Capacity
	self.RefillPerSecond = Options.RefillPerSecond
	self.Buckets = {} :: { [any]: Bucket }
	return self
end

--- Takes `Cost` tokens (default 1) for `Key`. False = over the rate: drop the request, don't queue it.
function RateLimiter:Consume(Key: any, Cost: number?): boolean
	local Amount = Cost or 1
	local Bucket = self:_Refill(Key)
	if Bucket.Tokens < Amount then
		return false
	end
	Bucket.Tokens -= Amount
	return true
end

--- Key's bucket, refilled for the time since it was last touched (created full).
function RateLimiter:_Refill(Key: any): Bucket
	local Now = os.clock()
	local Bucket = self.Buckets[Key]
	if Bucket == nil then
		Bucket = { Tokens = self.Capacity, LastRefill = Now }
		self.Buckets[Key] = Bucket
	else
		local Elapsed = Now - Bucket.LastRefill
		if Elapsed > 0 then
			Bucket.Tokens = math.min(self.Capacity, Bucket.Tokens + Elapsed * self.RefillPerSecond)
			Bucket.LastRefill = Now
		end
	end
	return Bucket
end

--- Drops a key's bucket. Call on PlayerRemoving so a per-player limiter doesn't keep departed players.
function RateLimiter:Forget(Key: any)
	self.Buckets[Key] = nil
end

return RateLimiter
