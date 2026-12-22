--!strict

return {
	Name = "SetDataKey",
	Aliases = { "sdk" },
	Description = "Sets a top-level data key. The value is read as a number, true/false, or text.",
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
			Description = "Existing top-level key (e.g. Cash).",
		},
		{
			Type = "string",
			Name = "Value",
			Description = "New value.",
		},
	},
}
