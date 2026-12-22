--!strict

return {
	Window = 1.5, -- seconds after a break the combo stays alive
	LandTime = 0.15, -- seconds on the ground that end a flight (a quick bounce is the same flight)
	Stunts = {
		Airtime = { Min = 1.5 }, -- seconds in the air: "AIRTIME 2.3s"
		Flip = { Labels = { "FLIP", "DOUBLE FLIP", "TRIPLE FLIP", "QUAD FLIP" } }, -- past these: "5X FLIP"
		Headfirst = { MinAir = 0.5, Label = "HEADFIRST!" }, -- seconds flying before the head hits
		MidAir = { MinAir = 0.3, Label = "MID-AIR HIT" }, -- a car hits us this long into a flight
	},
}
