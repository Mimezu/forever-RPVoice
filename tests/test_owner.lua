-- Run from the addon folder: lua5.1 tests\test_owner.lua
-- Owner stamp on the per-character save: a save copied from another character
-- loses that character's identity (name, persona, race); its settings stay.
package.path = "./?.lua;" .. package.path
local RPV = dofile("Tag.lua")

local failures = 0
local function check(name, got, want)
	if got ~= want then
		failures = failures + 1
		print(("FAIL %s\n  got:  %s\n  want: %s"):format(name, tostring(got), tostring(want)))
	end
end

local his = { name = "Alberich", persona = "undead paladin", race = "Forsaken", style = "strong", tone = "grim" }
check("unstamped save: kept", RPV.OwnCharDB(his, "Player-1-A"), false)
check("and stamped", his.owner, "Player-1-A")
check("his name stays", his.name, "Alberich")
check("his own save again", RPV.OwnCharDB(his, "Player-1-A"), false)

local copy = { name = "Alberich", persona = "undead paladin", race = "Forsaken", style = "strong", tone = "grim",
	owner = "Player-1-A", channels = { SAY = true } }
check("copied save: cleared", RPV.OwnCharDB(copy, "Player-1-B"), true)
check("name gone", copy.name, nil)
check("persona gone", copy.persona, nil)
check("race gone", copy.race, nil)
check("style kept", copy.style, "strong")
check("channels kept", copy.channels.SAY, true)
check("stamped for her", copy.owner, "Player-1-B")
check("next login: hers", RPV.OwnCharDB(copy, "Player-1-B"), false)
check("no GUID: nothing", RPV.OwnCharDB(copy, nil), false)
check("his save untouched", his.name, "Alberich")

if failures > 0 then
	print(failures .. " failed")
	os.exit(1)
end
print("all owner tests passed")
