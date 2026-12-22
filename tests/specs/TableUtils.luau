--!strict

local TableUtils = require("../../src/replicatedstorage/Shared/Utils/Data/TableUtils")

return {
	["DeepCopy shares no table with the source"] = function()
		local Source = { Stats = { Runs = 1 }, Name = "Highway" }
		local Copy = TableUtils.DeepCopy(Source)
		Copy.Stats.Runs = 2
		assert(Source.Stats.Runs == 1)
		assert(Copy.Name == "Highway")
	end,

	["Merge overrides without touching its inputs"] = function()
		local Base, Patch = { A = 1, B = 2 }, { B = 3 }
		local Merged = TableUtils.Merge(Base, Patch)
		assert(Merged.A == 1 and Merged.B == 3)
		assert(Base.B == 2)
	end,

	["Merge accepts missing tables"] = function()
		assert(next(TableUtils.Merge(nil, nil)) == nil)
	end,
}
