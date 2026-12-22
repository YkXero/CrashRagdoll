--!strict

return {
	ShotTime = 7, -- seconds on each shot
	Drift = Vector3.new(0, 0, -45), -- studs the camera moves over a shot (Shot's own space) without a Drift attribute
	FieldOfView = 60,
	CurtainTime = 0.35, -- seconds the screen goes black before a cut
	Fallback = { Back = 140, Height = 160, Ahead = 500 }, -- shot behind the Spawn for a course with no Shots
}
