--!strict

return {
	Name = "Ragdoll",
	Aliases = { "rd" },
	Description = "Makes players go limp. Speed (studs/s) throws them forward and up.",
	Group = "DefaultAdmin",
	Args = {
		{
			Type = "players",
			Name = "Players",
			Description = "Who goes limp.",
		},
		{
			Type = "number",
			Name = "Speed",
			Description = "Launch speed in studs/s (0 = just collapse).",
			Optional = true,
			Default = 0,
		},
	},
}
