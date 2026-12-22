--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Charm = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("charm")) :: any

-- MODULES
local Definitions = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Definitions"):WaitForChild("Player")
local BonesConfig = require(Definitions:WaitForChild("Bones"):WaitForChild("BonesConfig"))

-- TYPES
export type Break = {
	Id: number, -- unique, the popup's key
	Label: string, -- the popup's text: "LEFT FEMUR", "+3 RIBS", "DOUBLE FLIP"
	Count: number, -- bones broken in this hit
	Big: boolean,
	Stunt: boolean?, -- a stunt (ComboController): Label alone, no bones
}

local BonesState = {}

--- Bones broken this run (Charm atom of number).
BonesState.Broken = Charm.atom(0)

--- The latest breaks, newest last, at most BonesConfig.FeedSize (Charm atom of { Break }).
BonesState.Feed = Charm.atom({})

BonesState._NextId = 0

function BonesState.AddBreak(Label: string, Count: number, Big: boolean)
	BonesState._NextId += 1
	BonesState.Broken(BonesState.Broken() + Count)
	BonesState._Push({ Id = BonesState._NextId, Label = Label, Count = Count, Big = Big })
end

--- A stunt's popup ("DOUBLE FLIP") in the same feed as the breaks.
function BonesState.AddStunt(Label: string)
	BonesState._NextId += 1
	BonesState._Push({ Id = BonesState._NextId, Label = Label, Count = 0, Big = false, Stunt = true })
end

function BonesState._Push(Entry: Break)
	BonesState.Feed(function(Feed: { Break })
		local Next = table.clone(Feed)
		table.insert(Next, Entry)
		while #Next > BonesConfig.FeedSize do
			table.remove(Next, 1)
		end
		return Next
	end)
end

--- The popup is done showing (BonePopup, after its fade).
function BonesState.RemoveBreak(Id: number)
	BonesState.Feed(function(Feed: { Break })
		local Next = {}
		for _, Entry in Feed do
			if Entry.Id ~= Id then
				table.insert(Next, Entry)
			end
		end
		return Next
	end)
end

function BonesState.Reset()
	BonesState.Broken(0)
	BonesState.Feed({})
end

return BonesState
