--!strict

return {
	Name = "GetUp",
	Aliases = { "gu" },
	Description = "Stands ragdolled players back up where they lie.",
	Group = "DefaultAdmin",
	Args = {
		{
			Type = "players",
			Name = "Players",
			Description = "Who gets up.",
		},
	},
}
