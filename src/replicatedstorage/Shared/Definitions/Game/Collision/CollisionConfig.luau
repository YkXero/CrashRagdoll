--!strict

return {
	PlayerGroupPrefix = "Player_", -- + UserId: one group per player; two players' groups never collide
	GhostGroup = "Ghost", -- visual-only things (other players' debris): hit the map, nothing else
	PassThroughGroup = "PassThrough", -- debris just smashed loose: hits the map and itself, never a player's things
}
