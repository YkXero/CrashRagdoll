--!strict

return {
	Name = "Course",
	Aliases = { "goto" },
	Description = "Starts a run on a course: fresh character at its spawn, in a fresh vehicle.",
	Group = "Tester", -- anyone, on themselves only (Hooks/Admins)
	Args = {
		{
			Type = "players",
			Name = "Players",
			Description = "Who goes.",
		},
		{
			Type = "string",
			Name = "Course",
			Description = "Course name in Workspace.Map (Highway...).",
			Optional = true,
			Default = "Highway",
		},
		{
			Type = "string",
			Name = "Vehicle",
			Description = "Vehicle id from VehicleConfig (Sedan, Coupe...).",
			Optional = true,
			Default = "Sedan",
		},
	},
}
