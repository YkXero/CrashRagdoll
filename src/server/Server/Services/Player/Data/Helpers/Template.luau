--!strict

local Template = {
	-- Lifetime statistics.
	Stats = {
		PlaytimeSeconds = 0,
	},

	JoinedAt = 0, -- os.time() of first profile load. Stamped once by DataRepair.

	Courses = {}, -- [course name] = { BestDistance = studs, BestBones = count, Runs = count }
	RedeemedCodes = {}, -- [code] = true
	Settings = {}, -- client preferences; only changed keys are stored
}

return Template
