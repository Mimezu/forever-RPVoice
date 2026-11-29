-- Run from the addon folder: lua5.1 tests\test_tag.lua
package.path = "./?.lua;" .. package.path
local RPV = dofile("Tag.lua")

local failures = 0
local function check(name, got, want)
	if got ~= want then
		failures = failures + 1
		print(("FAIL %s\n  got:  %s\n  want: %s"):format(name, tostring(got), tostring(want)))
	end
end

local info = { race = "Orc", faction = "Horde", sex = "male", chat = "SAY", name = "Grom", persona = "old; [veteran]=gruff|x", style = "medium" }

check("full tag", RPV.BuildTag(info),
	"[[RPV race=Orc; faction=Horde; sex=male; chat=SAY; name=Grom; persona=old veteran gruff x; style=medium]] ")
check("short tag", RPV.BuildTag(info, true), "[[RPV race=Orc; faction=Horde; sex=male; chat=SAY]] ")
check("no persona", RPV.BuildTag({ race = "Dwarf", faction = "Alliance", sex = "female", chat = "PARTY" }),
	"[[RPV race=Dwarf; faction=Alliance; sex=female; chat=PARTY]] ")

check("voice fields", RPV.BuildTag({ race = "Dwarf", faction = "Alliance", sex = "male", chat = "SAY",
	style = "strong", tone = "cheerful", native = "none", length = "shorter", lang = "english", phrases = "By my beard!, Stone", avoid = "lass" }),
	"[[RPV race=Dwarf; faction=Alliance; sex=male; chat=SAY; style=strong; tone=cheerful; native=none; length=shorter; lang=english; phrases=By my beard!, Stone; avoid=lass]] ")
check("rp off, English: translate only", RPV.BuildTag({ race = "Orc", faction = "Horde", sex = "male", chat = "SAY", lang = "english", rp = "off" }),
	"[[RPV race=Orc; faction=Horde; sex=male; chat=SAY; lang=english; rp=off]] ")
check("rp on: no field", RPV.BuildTag({ race = "Orc", faction = "Horde", sex = "male", chat = "SAY", rp = "on" }),
	"[[RPV race=Orc; faction=Horde; sex=male; chat=SAY]] ")
check("short tag keeps rp=off", RPV.BuildTag({ race = "Orc", faction = "Horde", sex = "male", chat = "SAY", rp = "off" }, true),
	"[[RPV race=Orc; faction=Horde; sex=male; chat=SAY; rp=off]] ")
check("talk voice", RPV.TalkAction("voice", "english"), "voice")
check("talk normal english", RPV.TalkAction("normal", "english"), "translate")
check("talk normal same", RPV.TalkAction("normal", "same"), nil)

local Chat = dofile("MimezuChat.lua")
local function channels(list) return function(i) local c = list[i]; if c then return i, c end return 0, nil end end
check("slash party", Chat.Slash("party"), "/p")
check("slash trade", Chat.Slash("trade", channels({ "General - Orgrimmar", "Trade - City" })), "/2")
check("slash trade missing", Chat.Slash("trade", channels({ "General - Barrens" })), nil)
check("slash of a talk way", Chat.Slash("voice"), nil)
check("macro", Chat.Macro("guild"), '/run MimezuChat.Pick("guild")')
check("macro unknown", Chat.Macro("nope"), nil)
local kept = {}
Chat.SetKeeper({ get = function() return kept.to, kept.talk end,
	set = function(p) if p.talk then kept.talk = p.talk else kept.to = p.key end end })
Chat.Pick("guild"); Chat.Pick("normal")
check("pick keeps channel", kept.to, "guild")
check("pick keeps talk", kept.talk, "normal")
check("lit channel", Chat.IsOn("guild"), true)
check("unlit channel", Chat.IsOn("party"), false)
check("lit talk", Chat.IsOn("normal"), true)

local db = { talk = "voice", lang = "same", enabled = true, channels = { GUILD = true, PARTY = false } }
local plan = RPV.TalkPlan(db, "SAY", Chat)
check("plan box voice", plan.how .. " " .. plan.chat .. " " .. tostring(plan.to), "voice SAY nil")
db.talkTo = "guild"
plan = RPV.TalkPlan(db, "SAY", Chat)
check("plan guild", plan.how .. " " .. plan.chat .. " " .. plan.to, "voice GUILD /g")
db.talkTo = "party"
check("plan party switched off: keep", RPV.TalkPlan(db, "SAY", Chat).how, "keep")
db.talkTo, db.talk = "guild", "normal"
check("plan normal", RPV.TalkPlan(db, "SAY", Chat).how, "keep")
db.lang = "english"
check("plan normal english", RPV.TalkPlan(db, "SAY", Chat).how, "translate")
db.talk, db.lang, db.enabled = "voice", "same", false
check("plan rp off", RPV.TalkPlan(db, "SAY", Chat).how, "keep")
db.enabled, db.talkTo = true, "trade"
plan = RPV.TalkPlan(db, "SAY", Chat)
check("plan trade not joined", tostring(plan.to) .. " " .. plan.send .. " " .. plan.warn, "nil no Not in Trade")
db.autoSend = true
check("plan auto-send not joined", RPV.TalkPlan(db, "SAY", Chat).send, "no")
db.talkTo = "guild"
check("plan auto-send", RPV.TalkPlan(db, "SAY", Chat).send, "yes")
db.autoSend = false
check("plan no auto-send", tostring(RPV.TalkPlan(db, "SAY", Chat).send), "nil")
check("tag auto-send", RPV.BuildTag({ race = "Orc", faction = "Horde", sex = "male", chat = "SAY", talk = "keep", send = "yes" }, true),
	"[[RPV race=Orc; faction=Horde; sex=male; chat=SAY; talk=keep; send=yes]] ")
check("tag talk fields", RPV.BuildTag({ race = "Orc", faction = "Horde", sex = "male", chat = "GUILD", talk = "keep", to = "/g", send = "no" }, true),
	"[[RPV race=Orc; faction=Horde; sex=male; chat=GUILD; talk=keep; to=/g; send=no]] ")
check("channel officer", RPV.ChannelKey("OFFICER"), "GUILD")
check("channel instance", RPV.ChannelKey("INSTANCE_CHAT"), "RAID")
check("channel say", RPV.ChannelKey("SAY"), "SAY")

check("race token", RPV.RaceName("Scourge", "Undead"), "Forsaken")
check("race night elf", RPV.RaceName("NightElf", "Elfe de la nuit"), "Night Elf")
check("race unknown", RPV.RaceName("Vulpera", "Vulpéra"), "Vulpéra")

check("can tag", RPV.CanTag("hello there"), true)
check("empty", RPV.CanTag("   "), false)
check("slash", RPV.CanTag("/dance"), false)
check("already tagged", RPV.CanTag(RPV.BuildTag(info) .. "hi"), false)

local line = "hello, friend"
check("strip", RPV.StripTag(RPV.BuildTag(info) .. line), line)
check("strip untagged", RPV.StripTag(line), line)

check("clean length", RPV.Clean("one two three four", 9), "one two")

if failures > 0 then
	print(failures .. " failed")
	os.exit(1)
end
print("all tag tests passed")
