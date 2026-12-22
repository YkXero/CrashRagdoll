--!strict

return {
	Name = "EndRun",
	Aliases = { "er" },
	Description = "Ends the players' runs now and shows their results.",
	Group = "Tester", -- anyone, on themselves only (Hooks/Admins)
	Args = {
		{
			Type = "players",
			Name = "Players",
			Description = "Whose run ends.",
		},
	},
}
