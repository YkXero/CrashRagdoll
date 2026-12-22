--!strict

return {
	Name = "IncrementDataKey",
	Aliases = { "idk" },
	Description = "Adds an amount to a numeric data key (e.g. Cash).",
	Group = "DefaultAdmin",
	Args = {
		{
			Type = "player",
			Name = "Player",
			Description = "Whose data to change.",
		},
		{
			Type = "string",
			Name = "Key",
			Description = "Numeric top-level key (e.g. Cash).",
		},
		{
			Type = "number",
			Name = "Amount",
			Description = "How much to add. Negative subtracts.",
		},
	},
}
