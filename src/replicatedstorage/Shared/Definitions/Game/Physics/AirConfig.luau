--!strict

return {
	RagdollGravity = 0.65, -- × Workspace.Gravity on a thrown body: one smooth, lighter arc
	VehicleGravity = 0.35, -- × Workspace.Gravity on a vehicle in the air (real Earth at car scale is ~0.18: 1 stud ≈ 0.28 m)
	SlopeGravity = 0.35, -- × the gravity pulling a vehicle on its wheels down a slope (ramps keep their speed)
	VehicleSteady = { -- after a clean takeoff a vehicle turns toward wheels down, nose along its flight path
		Rate = 6, -- rad/s of turn per radian off (higher = the nose follows the arc closer)
		Response = 8, -- per second: how fast its spin follows
		MaxPitch = 45, -- degrees: the nose follows the path up / down at most this much
		CleanRoll = 0.5, -- rad/s of roll at takeoff still clean (full help)
		CleanTilt = 6, -- degrees tilted sideways at takeoff
		CleanPitch = 2, -- rad/s of pitch at takeoff
		Fade = 1.5, -- × the Clean limits at which the help is gone: a messy takeoff tumbles
		MessySpin = 1.6, -- × the roll / pitch a messy takeoff leaves with (our wheels have no spring rebound)
		TiltRoll = 3, -- rad/s of roll per radian a messy takeoff is tilted: it keeps rolling over its low side
	},
	Steer = { -- steering the thrown body in the air (Air.Steer, camera-relative)
		Push = 35, -- studs/s² forward / back / sideways at full input
		MaxPush = 40, -- studs/s it can add in one flight: a nudge, not flying
		Spin = 4, -- rad/s the body tilts at full input (W dives head-first, S leans back, A/D roll)
		SpinAccel = 20, -- rad/s² toward that spin
		DeadZone = 0.15, -- input below this does nothing (the tumble stays as thrown)
	},
	RagdollGround = 2, -- studs under the body's root: ground this close = not in the air
	VehicleGround = 3, -- studs under the chassis centre (no wheel touching): ground this close = not in the air
}
