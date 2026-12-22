--!strict

local MathUtils = require("../../src/replicatedstorage/Shared/Utils/Math/MathUtils")

return {
	["IsFinite rejects what a DataStore can't save"] = function()
		assert(MathUtils.IsFinite(0))
		assert(MathUtils.IsFinite(-1e300))
		assert(not MathUtils.IsFinite(0 / 0))
		assert(not MathUtils.IsFinite(math.huge))
		assert(not MathUtils.IsFinite(-math.huge))
	end,

	["RandomRange stays inside the range"] = function()
		for _ = 1, 1000 do
			local Value = MathUtils.RandomRange({ -2, 5 })
			assert(Value >= -2 and Value <= 5)
		end
	end,
}
