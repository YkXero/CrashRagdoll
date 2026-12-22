--!strict

return {
	Vehicle = "Sedan", -- VehicleConfig id every run starts in (until the car shop)
	StandHeight = 3, -- studs above the Spawn marker for the HumanoidRootPart
	SettleSpeed = 4, -- studs/s: the ragdoll slower than this counts as still
	SettleTime = 1.5, -- seconds still that end the run
	MaxCrashTime = 15, -- seconds after the crash the run ends anyway (traffic keeps hitting the body)
	MaxRunTime = 150, -- seconds after the start the run ends anyway (stuck, never crashed)
	RequestLimit = { Capacity = 2, RefillPerSecond = 0.5 }, -- StartRun + Retry calls per player
	BestsLimit = { Capacity = 2, RefillPerSecond = 0.1 }, -- GetBests calls per player
	ReportLimit = { Capacity = 3, RefillPerSecond = 0.5 }, -- ReportBones calls per player
	MaxBonesPerSecond = 40, -- a run's reported bones are capped at this × its seconds (bones are counted on the client)
}
