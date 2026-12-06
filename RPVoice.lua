-- RP Voice: hands your chat line to the helper with a tag saying who speaks.
--
-- Addons cannot reach BridgeControl (no network in the game). The helper on Windows
-- does that part: WoW Helper (its docs/VOICE.md; before 0.4.2 helper\RPVoice.ahk, which
-- still works the same way). Its hotkey works like this, while you are typing in a chat box:
--   1. helper presses Ctrl+Shift+F12  -> this addon puts the tag in front and selects the line
--   2. helper presses Ctrl+C          -> copies tag + line
--   3. helper presses Ctrl+Shift+F11  -> this addon puts your line back as it was, selected
--   4. helper asks BridgeControl, then re-presses Ctrl+Shift+F11 and pastes the answer
-- You still press Enter yourself.
-- For speech, the helper first presses Ctrl+Shift+F10: the chat box opens (or its
-- text is selected) and the transcript is pasted in. Step 1 is then Ctrl+Shift+F9: tagged as
-- the Talk setting says (Voice: as Shift+Enter; Normal: rp=off to translate with Language
-- English, else no tag and the words stay as heard).

local RPV = RPVoiceTag

local TAG_KEY = "F12"
local UNTAG_KEY = "F11"
local OPEN_KEY = "F10"
local TALK_KEY = "F9"
local TAG_TIMEOUT = 2 -- seconds; a tag still there after this is removed

local function Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cffd8a35aRP Voice:|r " .. msg)
end

local function Warn(msg)
	if UIErrorsFrame then
		UIErrorsFrame:AddMessage(msg, 1, 0.3, 0.3)
	else
		Print(msg)
	end
end

local function OneOf(list, value)
	for _, v in ipairs(list) do
		if v == value then return value end
	end
	return list[1]
end

local ownerChecked = false
local function CharDB()
	RPVoiceCharDB = RPVoiceCharDB or {}
	local db = RPVoiceCharDB
	-- owner stamp: a save copied from another character speaks as this one, not as them
	if not ownerChecked then
		local ok, guid = pcall(UnitGUID, "player")
		if ok and guid ~= nil and not (issecretvalue and issecretvalue(guid)) and type(guid) == "string" then
			ownerChecked = true
			RPV.OwnCharDB(db, guid)
		end
	end
	if db.enabled == nil then db.enabled = true end
	db.style = RPV.STYLES[db.style or ""] and db.style or "medium"
	db.tone = OneOf(RPV.TONES, db.tone)
	db.native = OneOf(RPV.NATIVE, db.native)
	db.length = OneOf(RPV.LENGTHS, db.length)
	db.lang = OneOf(RPV.LANGS, db.lang)
	if db.talk == "plain" then db.talk = "normal" end -- (0.5.0's name)
	db.talk = OneOf(RPV.TALKS, db.talk)
	-- db.talkTo: where talks go, a MimezuChat channel key; nil: the chat box's own
	if db.talkTo and not (MimezuChat and MimezuChat.IsChannel(db.talkTo)) then db.talkTo = nil end
	-- db.autoSend: a talk's line is sent for you (send=yes in its tag); off by default
	db.autoSend = db.autoSend == true
	-- db.race: nil = the character's real race, otherwise a name from RPV.RACE_LIST
	if db.race and OneOf(RPV.RACE_LIST, db.race) ~= db.race then db.race = nil end
	db.channels = db.channels or {}
	for _, ch in ipairs(RPV.CHANNELS) do
		if db.channels[ch.key] == nil then db.channels[ch.key] = true end
	end
	return db
end

local function SpeakerInfo(editBox)
	local db = CharDB()
	local raceLocalized, raceFile = UnitRace("player")
	local faction = UnitFactionGroup("player")
	local chat = editBox and editBox:GetAttribute("chatType") or "SAY"
	return {
		race = db.race or RPV.RaceName(raceFile, raceLocalized),
		faction = faction or "Neutral",
		sex = RPV.SEX_NAMES[UnitSex("player")] or "unknown",
		chat = chat,
		name = (db.name and db.name ~= "") and db.name or UnitName("player"),
		persona = db.persona,
		-- (off with Language English: the helper translates the line, no voice; rp=off in the tag)
		rp = db.enabled and "on" or "off",
		style = db.style,
		tone = db.tone,
		native = db.native,
		length = db.length,
		lang = db.lang,
		phrases = db.phrases,
		avoid = db.avoid,
	}
end

-- The chat box only shows 255 bytes. Lift that while the tag is in, put it back after.
local LIMITS = {
	{ "GetVisibleTextByteLimit", "SetVisibleTextByteLimit" },
	{ "GetMaxBytes", "SetMaxBytes" },
	{ "GetMaxLetters", "SetMaxLetters" },
}

local function LiftLimits(editBox)
	local saved = {}
	for _, pair in ipairs(LIMITS) do
		local get, set = editBox[pair[1]], editBox[pair[2]]
		if get and set then
			local ok, value = pcall(get, editBox)
			if ok and value and value > 0 then
				saved[pair[2]] = value
				pcall(set, editBox, 0)
			end
		end
	end
	return saved
end

local function RestoreLimits(editBox, saved)
	for setter, value in pairs(saved or {}) do
		pcall(editBox[setter], editBox, value)
	end
end

local function Untag(editBox)
	if editBox.rpvOriginal then
		local original = editBox.rpvOriginal
		editBox.rpvOriginal = nil
		editBox:SetText(original)
		RestoreLimits(editBox, editBox.rpvLimits)
		editBox.rpvLimits = nil
	elseif RPV.HasTag(editBox:GetText()) then
		editBox:SetText(RPV.StripTag(editBox:GetText()))
	end
	editBox:HighlightText()
end

-- plan: a talk's (RPV.TalkPlan), which has already weighed RP Voice and the channel switches.
local function Tag(editBox, plan)
	local db = CharDB()
	-- (off: nothing, unless Language English: the helper then only translates)
	if not plan and not db.enabled and db.lang ~= "english" then
		Warn("RP Voice off")
		return
	end
	if editBox.rpvOriginal then
		Untag(editBox)
	end
	local original = editBox:GetText()
	if not RPV.CanTag(original) then
		Warn("Nothing to rewrite")
		return
	end

	local info = SpeakerInfo(editBox)
	if plan then
		info.chat, info.to, info.send = plan.chat, plan.to, plan.send
		if plan.how == "translate" then info.rp = "off" end
		if plan.how == "keep" then info.talk = "keep" end
	end
	local channel = RPV.ChannelKey(info.chat)
	if not plan and db.channels[channel] == false then
		Warn("RP Voice off in " .. RPV.ChannelLabel(channel))
		return
	end
	editBox.rpvLimits = LiftLimits(editBox)
	editBox.rpvOriginal = original

	local tagged = RPV.BuildTag(info) .. original
	editBox:SetText(tagged)
	if editBox:GetText() ~= tagged then
		tagged = RPV.BuildTag(info, true) .. original
		editBox:SetText(tagged)
	end
	if editBox:GetText() ~= tagged then
		Untag(editBox)
		Warn("Line too long")
		return
	end
	editBox:HighlightText()

	-- Only this tag's timer may untag: a later tag gets a new token.
	local token = (editBox.rpvTagToken or 0) + 1
	editBox.rpvTagToken = token
	C_Timer.After(TAG_TIMEOUT, function()
		if editBox.rpvTagToken == token and editBox.rpvOriginal and RPV.HasTag(editBox:GetText()) then
			Untag(editBox)
		end
	end)
end

-- A talk's line (helper, after pasting the transcript): as Talk and Talk to say. Always tagged,
-- so the helper knows where it goes ("to=/g") even when the words stay as heard (talk=keep).
local function TagTalk(editBox)
	local plan = RPV.TalkPlan(CharDB(), editBox:GetAttribute("chatType"), MimezuChat)
	if plan.warn then Warn(plan.warn) end
	Tag(editBox, plan)
end

local function OnKeyDown(editBox, key)
	if not (IsControlKeyDown() and IsShiftKeyDown()) then return end
	if key == TAG_KEY then
		Tag(editBox)
	elseif key == TALK_KEY then
		TagTalk(editBox)
	elseif key == UNTAG_KEY then
		Untag(editBox)
	elseif key == OPEN_KEY then
		editBox:HighlightText()
	end
end

-- Speech (helper's hold Ctrl+Enter): Ctrl+Shift+F10 opens the chat box, or selects
-- its text when it is already open (OnKeyDown above), so the transcript can be pasted in.
-- Opening runs Blizzard's own OPENCHAT binding: opening chat from addon code taints the
-- pad's chat bindings, and the next Esc then leaves the gamepad stuck until /reload.

local hooked = {}

local function OnStripChange()
	if RPVoiceCore and RPVoiceCore.StripChanged then RPVoiceCore.StripChanged() end
end

local function HookEditBox(editBox)
	if editBox and not hooked[editBox] then
		hooked[editBox] = true
		editBox:HookScript("OnKeyDown", OnKeyDown)
		editBox:HookScript("OnShow", OnStripChange)
		editBox:HookScript("OnHide", OnStripChange)
		if editBox:HasScript("OnEditFocusGained") then editBox:HookScript("OnEditFocusGained", OnStripChange) end
		if editBox:HasScript("OnEditFocusLost") then editBox:HookScript("OnEditFocusLost", OnStripChange) end
	end
end

local function HookAll()
	local frames = CHAT_FRAMES
	if frames then
		for _, frameName in ipairs(frames) do
			HookEditBox(_G[frameName .. "EditBox"])
		end
	end
	for i = 1, (NUM_CHAT_WINDOWS or 10) do
		HookEditBox(_G["ChatFrame" .. i .. "EditBox"])
	end
end

local function ShowStatus()
	local db = CharDB()
	local info = SpeakerInfo(nil)
	Print(string.format("%s · %s, %s %s, %s · %s",
		db.enabled and "|cff80ff80On|r" or "|cffff8080Off|r",
		info.name, info.sex, info.race, info.faction, (db.style:gsub("^%l", string.upper))))
	Print((db.persona and db.persona ~= "") and ("Persona: " .. db.persona) or "No persona")
	Print("/rpv  on | off | name | persona | style | test | help")
end

SLASH_RPVOICE1 = "/rpv"
SLASH_RPVOICE2 = "/rpvoice"
SlashCmdList.RPVOICE = function(msg)
	local db = CharDB()
	local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
	cmd = (cmd or ""):lower()
	if cmd == "on" or cmd == "off" then
		db.enabled = (cmd == "on")
		if RPVoiceCore.StripChanged then RPVoiceCore.StripChanged() end
		Print(db.enabled and "On" or "Off")
	elseif cmd == "name" then
		db.name = (rest:lower() ~= "clear") and RPV.Clean(rest, 40) or nil
		if RPVoiceCore.MarkDirty then RPVoiceCore.MarkDirty() end
		Print("Name: " .. (db.name or UnitName("player")))
	elseif cmd == "persona" then
		db.persona = (rest:lower() ~= "clear" and rest ~= "") and RPV.Clean(rest, 200) or nil
		if RPVoiceCore.MarkDirty then RPVoiceCore.MarkDirty() end
		Print(db.persona and ("Persona: " .. db.persona) or "No persona")
	elseif cmd == "style" then
		local style = rest:lower()
		if RPV.STYLES[style] then
			db.style = style
			if RPVoiceCore.MarkDirty then RPVoiceCore.MarkDirty() end
			Print("Style: " .. style)
		else
			Print("Style: light, medium or strong")
		end
	elseif cmd == "test" then
		Print("Tag: " .. RPV.BuildTag(SpeakerInfo(nil)))
	elseif cmd == "help" or cmd == "status" then
		ShowStatus()
	elseif RPVoiceOptions_Toggle then
		RPVoiceOptions_Toggle()
	else
		ShowStatus()
	end
end

local TO_IDS = {
	say = 1, party = 2, raid = 3, guild = 4, general = 5,
	trade = 6, yell = 7, emote = 8, reply = 9,
}
local stripDirty = false

-- Shared with Options.lua and HelperLink.lua
RPVoiceCore = {
	CharDB = CharDB,
	SpeakerInfo = SpeakerInfo,
	Print = Print,
	StripChanged = function()
		if RPVoiceCore.onStripChange then RPVoiceCore.onStripChange() end
	end,
	MarkDirty = function()
		stripDirty = true
		if RPVoiceCore.onStripChange then RPVoiceCore.onStripChange() end
	end,
	VoiceStripState = function()
		local db = CharDB()
		local to = TO_IDS[db.talkTo or ""] or 0
		local chan = 1
		if (to == 5 or to == 6) and MimezuChat then
			local pick = MimezuChat.Get(db.talkTo)
			chan = pick and pick.channel and MimezuChat.ChannelNumber(pick.channel) or 0
			if chan > 15 then chan = 15 end
		elseif to == 0 then
			chan = 0
		end
		return {
			to = to,
			chan = chan,
			normal = db.talk == "normal",
			autoSend = db.autoSend == true,
			rpOn = db.enabled ~= false,
			dirty = stripDirty,
			chatOpen = (ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() ~= nil) or false,
		}
	end,
}

local loader = CreateFrame("Frame")

-- Override bindings are refused in combat (a /reload mid-fight): then bound when it ends.
local function BindOpenKey()
	if InCombatLockdown() then
		loader:RegisterEvent("PLAYER_REGEN_ENABLED")
		return
	end
	loader:UnregisterEvent("PLAYER_REGEN_ENABLED")
	SetOverrideBinding(loader, true, "CTRL-SHIFT-" .. OPEN_KEY, "OPENCHAT")
end

loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_REGEN_ENABLED" then
		BindOpenKey()
		return
	end
	CharDB()
	HookAll()
	-- Talk picks from pad keys and Halo slices (MimezuChat.Pick): kept here, per character
	if MimezuChat then
		MimezuChat.SetKeeper({
			get = function() local db = CharDB(); return db.talkTo, db.talk end,
			set = function(pick)
				local db = CharDB()
				if pick.talk then db.talk = pick.talk else db.talkTo = pick.key end
				if RPVoiceCore.StripChanged then RPVoiceCore.StripChanged() end
				if RPVoiceOptions_Refresh then RPVoiceOptions_Refresh() end
			end,
		})
	end
	BindOpenKey()
	if FCF_OpenTemporaryWindow then
		hooksecurefunc("FCF_OpenTemporaryWindow", HookAll)
	end
end)
