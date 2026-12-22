--!strict

return {
	Name = "GetData",
	Aliases = { "gd" },
	Description = "Shows a player's saved data (whole profile or one key).",
	Group = "DefaultAdmin",
	Args = {
		{
			Type = "player",
			Name = "Player",
			Description = "Whose data to show.",
		},
		{
			Type = "string",
			Name = "Key",
			Description = "Top-level key (e.g. Cash). Leave empty for everything.",
			Optional = true,
		},
	},
}
