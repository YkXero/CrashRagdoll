--!strict

return {
	Timeline = { -- seconds after the run ends
		XRay = 0.35, -- the body starts turning X-ray
		Distance = 0.45, -- the distance starts counting up
		Bones = 1.1, -- the bone count starts and broken bones start snapping red
		BonesTime = 1.3, -- the snaps are spread over this (the count takes about as long)
	},
	CountSpring = { tension = 40, friction = 13 }, -- counting up, ~1 s, no overshoot
	XRay = {
		FadeSpring = { tension = 90, friction = 19 },
		Shell = Color3.fromRGB(64, 170, 255), -- the ghost body and its outline
		ShellTransparency = 0.7,
		ShellOutline = 0.2, -- outline transparency once faded in
		Bone = Color3.fromRGB(232, 240, 255), -- Neon
		Broken = Color3.fromRGB(255, 52, 44),
		SnapGap = 0.22, -- studs a broken bone's halves pull apart
		SnapTilt = 28, -- degrees each half bends
		PopGap = 0.12, -- studs a broken bone that doesn't split (finger, vertebra) pops out from its part's centre
		PopTilt = 15, -- degrees it turns as it pops
		SoundGap = 0.08, -- seconds between crack sounds (many small bones snap close together)
		SnapSpring = { tension = 520, friction = 14 },
		SnapVolume = 0.35, -- crack sound on each snap
	},
	Camera = {
		Height = 12, -- studs above the body
		Back = 8, -- studs out from it
		Drop = 4.5, -- studs below the body it looks at (puts the body above the card)
		OrbitSpeed = 5, -- degrees/s it circles
		Spring = { tension = 26, friction = 10 },
	},
}
