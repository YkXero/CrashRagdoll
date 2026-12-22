--!strict

return {
	MinSmashSpeed = 6, -- studs/s: slower vehicles / bodies don't look for breakables
	Lookahead = 2, -- physics steps of movement checked ahead for a breakable in the way
	ChunksFullSpeed = 90, -- studs/s impact that gets a type's most chunks (MaxChunks[2])
	TouchMargin = 0.1, -- studs: pieces this close hold each other up
	RagdollPower = 0.5, -- a body hits this hard compared with a vehicle at the same speed
	HitGrace = 0.3, -- seconds a vehicle hitting a breakable can't crash from the slow-down (only an eject throws the rider)
	PassThrough = 0.4, -- seconds pieces smashed loose don't touch the smasher (or anything of ours)
	PassThroughMax = 3, -- seconds: still inside something of ours by then, it never collides with it
	MaxDebris = 500, -- loose pieces kept; past this the oldest fade out
	FadeSpring = { tension = 60, friction = 14 }, -- debris fading out (transparency 0 -> 1)
	Pool = { Part = 400, WedgePart = 250, PerFrame = 40 }, -- parts made ahead for chunks / shards (Utils/Instances/PartPool)
	Ghost = { -- other players' breaks: visual-only debris
		Transparency = 0.5,
		PerStud = 2, -- chunks per stud of break radius (types that split)
		MaxPieces = 16,
		Lifetime = 4, -- seconds before they fade
	},
	Types = {
		-- BreakSpeed: impact needed to break it, studs/s
		-- Radius: studs around the hit that come loose
		-- Chunk: piece size { near the hit, at the edge }
		-- MaxChunks: { slow hit, fast hit }
		-- SpeedLoss: share of the car's speed lost
		-- EjectSpeed: impact that throws the rider once the car is wrecked
		-- CarDamage: share of the impact the car takes
		-- Push / Scatter / Lift / Blast: how the pieces fly
		-- Solid: the car slams into it instead of going through
		-- Dent: never breaks, only crumples
		Concrete = {
			BreakSpeed = 40,
			Radius = 4,
			RadiusPerSpeed = 0.06,
			MaxRadius = 8,
			Chunk = { 0.8, 3 },
			MaxChunks = { 25, 80 },
			SpeedLoss = 0.1,
			CarDamage = 1,
			EjectSpeed = 60,
			Push = 0.9,
			Scatter = 0.25,
			Lift = 0.15,
			Blast = 0.45,
			Spin = 8, -- rad/s, random
			Density = 0.5, -- debris density (light, so it doesn't stop the car)
		},
		Brick = {
			BreakSpeed = 30,
			Radius = 4,
			RadiusPerSpeed = 0.05,
			MaxRadius = 7,
			SpeedLoss = 0.1,
			CarDamage = 0.8,
			EjectSpeed = 60,
			Push = 0.9,
			Scatter = 0.3,
			Lift = 0.15,
			Blast = 0.45,
			Spin = 8,
			Density = 0.5,
		},
		Wood = { -- crates: knocked flying whole, barely scratch the car
			BreakSpeed = 15,
			Radius = 3,
			RadiusPerSpeed = 0.03,
			MaxRadius = 5,
			SpeedLoss = 0.06,
			CarDamage = 0.25,
			Push = 1.05,
			Scatter = 0.35,
			Lift = 0.25,
			Blast = 0.35,
			Spin = 12,
			Density = 0.3,
		},
		Glass = {
			BreakSpeed = 8,
			Radius = 3, -- shards inside it fly; the rest of the pane drops
			RadiusPerSpeed = 0.05,
			MaxRadius = 6,
			Shatter = {
				Sectors = 6, -- cracks out from the hit
				FirstRing = 1, -- studs: the innermost ring of cracks
				RingGrowth = 2.3, -- each ring this many times further out (shards grow away from the hit)
				Jitter = 0.25, -- randomness of the crack points (share of the spacing)
			},
			SpeedLoss = 0.02,
			CarDamage = 0.15,
			Push = 0.8,
			Scatter = 0.25,
			Lift = 0.1,
			Blast = 0.2,
			Spin = 15,
			Density = 0.3,
		},
		Container = { -- shipping containers: never come loose; a hit dents them and shoves them a little
			BreakSpeed = math.huge,
			MaxRadius = 0,
			Dent = { -- Dent types stay anchored; the car slams into them like a wall (its own crash check)
				MinImpact = 12, -- studs/s into the surface (a body counts at RagdollPower)
				DepthPerSpeed = 0.03, -- studs crushed at the contact per studs/s
				MaxDepth = 2.5,
				Zone = 3, -- studs behind the contact that fold
				Width = 2.5, -- studs to the sides that crush, + WidthPerSpeed per studs/s
				WidthPerSpeed = 0.05,
				MaxWidth = 6,
				Wrinkle = 0.25,
				WrinkleSize = 2,
				MaxTotal = 3.5, -- studs a point can end up from where it was built
				NudgePerSpeed = 0.012, -- studs shoved along the hit per studs/s
				MaxNudge = 1, -- studs, one hit
				MaxShift = 3, -- studs it can end up from where it stood
				Cooldown = 0.3, -- seconds between two dents of the same container
			},
		},
		Metal = { -- sign gantries: heavy steel, knocked over whole
			BreakSpeed = 12,
			Radius = 1,
			RadiusPerSpeed = 0,
			MaxRadius = 1,
			SpeedLoss = 0.15,
			CarDamage = 0.5,
			EjectSpeed = 70,
			Push = 0.7,
			Scatter = 0.1,
			Lift = 0.15,
			Blast = 0.15,
			Spin = 3,
			Density = 0.7,
		},
		Light = { -- cones, barrels, lampposts: knocked over whole
			BreakSpeed = 3,
			Radius = 0.5,
			RadiusPerSpeed = 0,
			MaxRadius = 0.5,
			SpeedLoss = 0.01,
			CarDamage = 0.1,
			Push = 1.15,
			Scatter = 0.2,
			Lift = 0.3,
			Blast = 0.3,
			Spin = 10,
			Density = 0.2,
		},
	},
}
