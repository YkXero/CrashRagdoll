--!strict

local DataConfig = {
	-- Separate stores for testing. Set to false for release.
	Test = true,
	--- Fresh throwaway store every server start: nothing loads, nothing persists.
	MockData = false,

	StoreNames = {
		Release = { Live = "Live_PlayerData", Studio = "Studio_PlayerData" },
		Test = { Live = "Test_LiveData1", Studio = "Test_StudioData1" },
	},
	KeyPattern = "Player_%d",
}

return DataConfig
