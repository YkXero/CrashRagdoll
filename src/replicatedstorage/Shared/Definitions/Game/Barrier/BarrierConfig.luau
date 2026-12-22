--!strict

return {
	Tag = "Barrier", -- CollectionService tag on the map's barrier meshes (set in Studio)
	MinSpeed = 10, -- studs/s: slower vehicles don't look for barriers
	Lookahead = 2, -- physics steps of movement checked ahead
	CrackSpeed = 18, -- studs/s into the barrier that leave a crack
	CrashSpeed = 55, -- studs/s into the barrier that throw the rider off straight away
	Crack = { -- a chipped crater with cracks forking out of it (BarrierController/Helpers/CrackMesh)
		Rays = { 5, 8 }, -- cracks out from the hit
		RadiusPerSpeed = 0.07, -- studs of crack per studs/s of impact
		Radius = { 1.5, 6 }, -- studs, smallest / biggest
		Width = 0.1, -- studs at the crater, tapering to nothing at the tips
		Step = 0.4, -- studs between the turns of a crack
		Wiggle = 0.5, -- radians a crack can turn at each step
		Branch = 0.13, -- chance per step that a crack forks
		CraterShare = 0.14, -- crater radius, share of the crack radius
		Crater = { 0.3, 0.7 }, -- studs, smallest / biggest crater radius
		Color = Color3.fromRGB(50, 50, 54), -- cracks
		Core = Color3.fromRGB(70, 68, 66), -- deep in the crater
		Rim = Color3.fromRGB(172, 168, 160), -- crushed concrete at the crater's edge
		Max = 40, -- cracks kept; past this the oldest go
		Cooldown = 0.3, -- seconds between two cracks
	},
}
