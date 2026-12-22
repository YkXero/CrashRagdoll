-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Root = ReplicatedStorage:WaitForChild("Client"):WaitForChild("Sessions")
local Game = Root:WaitForChild("Game")

local SESSION_MODULES = {
	-- Game
	Game:WaitForChild("Course"):WaitForChild("CourseSession"),
}

local Sessions = {
	Started = {} :: { [string]: any },
}

function Sessions.Start()
	for _, Module in SESSION_MODULES do
		local Session = require(Module).new()
		Session:Start()
		Sessions.Started[Module.Name] = Session
	end
end

return Sessions
