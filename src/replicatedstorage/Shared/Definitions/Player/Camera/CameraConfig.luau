--!strict

return {
	MinStrength = 3, -- studs/s of hit damage under this don't move the camera
	FullStrength = 60, -- studs/s of damage that gives the full shake
	Shake = {
		MaxAngle = Vector3.new(3, 3, 5), -- degrees pitch / yaw / roll at full shake
		Frequency = 16, -- wobbles per second
		Decay = { tension = 70, friction = 20 }, -- the shake dying out
	},
	Lurch = { -- the view carries on the way we were going, then springs back
		PerSpeed = 0.3, -- studs/s kick per studs/s of damage
		MaxSpeed = 22,
		Spring = { tension = 220, friction = 16 },
	},
	Fov = { -- the view punches out
		PerSpeed = 1.6, -- degrees/s kick per studs/s of damage
		MaxSpeed = 120,
		Spring = { tension = 160, friction = 18 },
	},
}
