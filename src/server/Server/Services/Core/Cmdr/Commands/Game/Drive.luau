--!strict

return {
	Name = "Drive",
	Aliases = { "car" },
	Description = "Spawns a vehicle under the players and seats them on it.",
	Group = "Tester", -- anyone, on themselves only (Hooks/Admins)
	Args = {
		{
			Type = "players",
			Name = "Players",
			Description = "Who drives.",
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
