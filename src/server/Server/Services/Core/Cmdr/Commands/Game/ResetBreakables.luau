--!strict

return {
	Name = "ResetBreakables",
	Aliases = { "rb" },
	Description = "Rebuilds the players' breakable props, unbroken.",
	Group = "DefaultAdmin",
	Args = {
		{
			Type = "players",
			Name = "Players",
			Description = "Whose breakables.",
		},
	},
}
