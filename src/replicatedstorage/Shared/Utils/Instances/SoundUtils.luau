--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SoundUtils = {}

--- Every sound called Name in Assets.Sounds.<Folder>.
function SoundUtils.GetAll(Folder: string, Name: string): { Sound }
	local Sounds = ReplicatedStorage:WaitForChild("Assets"):FindFirstChild("Sounds")
	local Group = Sounds and Sounds:FindFirstChild(Folder)
	local Found: { Sound } = {}
	if Group then
		for _, Child in Group:GetChildren() do
			if Child:IsA("Sound") and Child.Name == Name then
				table.insert(Found, Child)
			end
		end
	end
	return Found
end

--- Plays a random one of List on Part, once.
function SoundUtils.PlayRandom(List: { Sound }, Part: BasePart, Volume: number, Speed: number?)
	if #List == 0 then
		return
	end
	local Sound = List[math.random(#List)]:Clone()
	Sound.Volume = Volume
	Sound.PlaybackSpeed = Speed or Sound.PlaybackSpeed
	Sound.Parent = Part
	Sound.Ended:Once(function()
		Sound:Destroy()
	end)
	Sound:Play()
end

return SoundUtils
