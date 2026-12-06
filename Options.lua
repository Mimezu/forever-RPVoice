-- RP Voice settings window. Opens with /rpv.
-- Look follows the suite's Legacy windows (ForeverNames layout B): leather, bronze cards,
-- gold accents, segmented choices and steppers instead of dropdowns. Look: Clean Forever
-- (CleanSkin.lua) paints the same widgets smooth and warm while it is chosen.

local RPV = RPVoiceTag
local S = RPVoiceSkin
local Clean = S.Clean
local Core = RPVoiceCore

local W, H = 660, 768
local GOLD = { 1, 0.82, 0 }
local NOTE = { 0.80, 0.77, 0.70 }
local DIM = { 0.62, 0.60, 0.55 }
local BRONZE = { 0.68, 0.50, 0.26 }
local ROW = 28
local PAD = 14
local LABEL_W = 96

local frame
local refreshers = {}

local function Refresh()
	for _, fn in ipairs(refreshers) do fn() end
end

local function OnRefresh(fn)
	refreshers[#refreshers + 1] = fn
end

local function Capitalize(s)
	return (s:gsub("^%l", string.upper))
end

local function Tooltip(widget, title, text)
	widget:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title, GOLD[1], GOLD[2], GOLD[3])
		if text then GameTooltip:AddLine(text, NOTE[1], NOTE[2], NOTE[3], true) end
		GameTooltip:Show()
	end)
	widget:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

---------------------------------------------------------------------------
-- Building blocks
---------------------------------------------------------------------------

local function Line(parent, alpha)
	local t = parent:CreateTexture(nil, "BORDER")
	t:SetColorTexture(BRONZE[1], BRONZE[2], BRONZE[3], alpha)
	return t
end

-- A rule between parts of the window: bronze, or the Clean line colour.
local function Rule(parent, alpha)
	return Clean:Line(Line(parent, alpha), "line", { BRONZE[1], BRONZE[2], BRONZE[3], alpha })
end

-- A section card: soft leather wash, thin bronze edges, gold title.
local function Card(parent, title, x, y, w, h)
	local card = CreateFrame("Frame", nil, parent)
	card:SetPoint("TOPLEFT", x, y)
	card:SetSize(w, h)
	local fill = card:CreateTexture(nil, "BACKGROUND", nil, 1)
	fill:SetAllPoints()
	fill:SetColorTexture(0.25, 0.17, 0.085, 0.16)
	local top = Line(card, 0.55); top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(1)
	local bottom = Line(card, 0.3); bottom:SetPoint("BOTTOMLEFT"); bottom:SetPoint("BOTTOMRIGHT"); bottom:SetHeight(1)
	local left = Line(card, 0.3); left:SetPoint("TOPLEFT"); left:SetPoint("BOTTOMLEFT"); left:SetWidth(1)
	local right = Line(card, 0.3); right:SetPoint("TOPRIGHT"); right:SetPoint("BOTTOMRIGHT"); right:SetWidth(1)
	local heading = card:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	heading:SetPoint("TOPLEFT", PAD, -11)
	heading:SetText(title)
	Clean:Text(heading, "title")
	Clean:Add(card, "card", { textures = { fill, top, bottom, left, right } })
	card.nextY = -34
	return card
end

-- Next row inside a card, with a white label on the left. Returns the row frame.
local function Row(card, label, height)
	height = height or ROW
	local row = CreateFrame("Frame", nil, card)
	row:SetPoint("TOPLEFT", PAD, card.nextY)
	row:SetPoint("RIGHT", card, "RIGHT", -PAD, 0)
	row:SetHeight(height)
	card.nextY = card.nextY - height - 4
	if label then
		local text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		text:SetPoint("TOPLEFT", 0, -6)
		text:SetWidth(LABEL_W)
		text:SetJustifyH("LEFT")
		text:SetText(label)
		row.label = Clean:Text(text, "muted")
	end
	return row
end

-- Text input on a dark inset with a bronze edge; saves as you type.
local function Input(parent, opts)
	local box = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
	box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	-- Legacy: a dark inset with a bronze edge, gold while typing (Clean paints its own).
	local function Backdrop()
		if Clean:On() then return end
		box:SetBackdropColor(0, 0, 0, 0.38)
		local c = box:HasFocus() and GOLD or BRONZE
		box:SetBackdropBorderColor(c[1], c[2], c[3], box:HasFocus() and 0.8 or 0.55)
	end
	box:SetBackdropColor(0, 0, 0, 0.38)
	box:SetBackdropBorderColor(BRONZE[1], BRONZE[2], BRONZE[3], 0.55)
	box:SetFontObject(opts.multi and "GameFontHighlightSmall" or "GameFontHighlight")
	box:SetAutoFocus(false)
	box:SetTextInsets(7, 7, opts.multi and 6 or 0, opts.multi and 6 or 0)
	box:SetMaxLetters(opts.max or 60)
	if opts.multi then
		box:SetMultiLine(true)
		box:SetSpacing(2)
	end

	local hint = box:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	hint:SetPoint("TOPLEFT", 8, opts.multi and -7 or -1)
	hint:SetPoint("RIGHT", -8, 0)
	if not opts.multi then hint:SetPoint("BOTTOM", 0, 0) end
	hint:SetJustifyH("LEFT")
	hint:SetJustifyV(opts.multi and "TOP" or "MIDDLE")
	Clean:Text(hint, "faint")

	local counter
	if opts.counter then
		counter = box:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		counter:SetPoint("BOTTOMRIGHT", -6, 5)
		Clean:Text(counter, "faint")
	end

	local function UpdateHint()
		local text = box:GetText()
		hint:SetText(opts.hint and opts.hint() or "")
		hint:SetShown(text == "" and not box:HasFocus())
		if counter then counter:SetText(#text .. "/" .. (opts.max or 60)) end
	end

	box:SetScript("OnEscapePressed", box.ClearFocus)
	box:SetScript("OnEnterPressed", box.ClearFocus)
	box:SetScript("OnEditFocusGained", function()
		Backdrop()
		UpdateHint()
	end)
	box:SetScript("OnEditFocusLost", function()
		Backdrop()
		-- tidy what was typed (no line breaks or tag characters)
		local clean = RPV.Clean(box:GetText(), opts.max or 60)
		if clean ~= box:GetText() then box:SetText(clean) end
		UpdateHint()
	end)
	box:SetScript("OnTextChanged", function(_, userInput)
		if userInput then
			local value = RPV.Clean(box:GetText(), opts.max or 60)
			opts.set(value ~= "" and value or nil)
			Refresh()
		end
		UpdateHint()
	end)
	box:SetScript("OnMouseDown", function() box:SetFocus() end)
	Clean:Add(box, "edit", { backdrop = Backdrop })

	OnRefresh(function()
		if not box:HasFocus() then
			box:SetText(opts.get() or "")
			box:SetCursorPosition(0)
		end
		UpdateHint()
	end)
	return box
end

-- A plate-backed button cell (segment, stepper arrow, footer button).
local function Cell(parent, w, h)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, h)
	b.art = S.Plate(b, "common-button-list-collapseExpand")
	b:HookScript("OnSizeChanged", function() b.art:Update() end)
	local hover = b:CreateTexture(nil, "HIGHLIGHT")
	hover:SetPoint("TOPLEFT", 3, -3); hover:SetPoint("BOTTOMRIGHT", -3, 3)
	hover:SetColorTexture(1, 0.72, 0.2, 0.12)
	b.wash = b:CreateTexture(nil, "ARTWORK")
	b.wash:SetPoint("TOPLEFT", 3, -3); b.wash:SetPoint("BOTTOMRIGHT", -3, 3)
	b.wash:SetColorTexture(1, 0.72, 0.2, 0.22)
	b.wash:Hide()
	b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.text:SetPoint("CENTER")
	b:HookScript("OnMouseDown", function() b.art:Tint({ 0.7, 0.7, 0.7, 1 }) end)
	b:HookScript("OnMouseUp", function() b.art:Tint({ 1, 1, 1, 1 }) end)
	Clean:Add(b, "cell", { plates = { b.art }, textures = { hover } })
	Clean:Watch(b, b.wash)
	return b
end

-- Segmented choice: [Light|Medium|Strong]. Selected cell is gold with a warm wash.
-- opts: labels (value -> shown text), width (else to the row's right edge).
local function Segmented(row, values, get, set, tips, opts)
	opts = opts or {}
	local holder = CreateFrame("Frame", nil, row)
	holder:SetPoint("TOPLEFT", LABEL_W + 6, -2)
	if opts.width then holder:SetWidth(opts.width) else holder:SetPoint("RIGHT", row, "RIGHT", 0, 0) end
	holder:SetHeight(22)
	Clean:Add(holder, "group")
	local cells = {}
	for i, value in ipairs(values) do
		local c = Cell(holder, 10, 22)
		c.text:SetText(opts.labels and opts.labels[value] or Capitalize(value))
		c:SetScript("OnClick", function()
			set(value)
			PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
			Refresh()
		end)
		if tips and tips[value] then Tooltip(c, Capitalize(value), tips[value]) end
		cells[i] = c
	end
	local function Layout()
		local w = holder:GetWidth()
		if w <= 0 then return end
		local cw = w / #cells
		for i, c in ipairs(cells) do
			c:ClearAllPoints()
			c:SetPoint("TOPLEFT", (i - 1) * cw, 0)
			c:SetSize(cw + (i < #cells and 1 or 0), 22)
		end
	end
	holder:HookScript("OnSizeChanged", Layout)
	Layout()
	OnRefresh(function()
		local current = get()
		for i, c in ipairs(cells) do
			local on = values[i] == current
			c.wash:SetShown(on)
			local ink = Clean:Ink(on and "goldInk" or "text") or (on and GOLD or { 0.82, 0.82, 0.82 })
			c.text:SetTextColor(ink[1], ink[2], ink[3])
		end
	end)
	return holder
end

-- Stepper: [<][ value ][>] cycling through a list. labelOf(value) gives the shown text.
local function Stepper(row, values, labelOf, get, set)
	local holder = CreateFrame("Frame", nil, row)
	holder:SetPoint("TOPLEFT", LABEL_W + 6, -2)
	holder:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	holder:SetHeight(22)
	local prev = Cell(holder, 24, 22)
	prev:SetPoint("LEFT")
	prev.text:SetText("<")
	local nextB = Cell(holder, 24, 22)
	nextB:SetPoint("RIGHT")
	nextB.text:SetText(">")
	local mid = Cell(holder, 10, 22)
	mid:SetPoint("LEFT", prev, "RIGHT", -1, 0)
	mid:SetPoint("RIGHT", nextB, "LEFT", 1, 0)
	mid.text:SetFontObject("GameFontHighlight")
	Clean:Add(holder, "group")
	for _, cell in ipairs({ prev, nextB, mid }) do Clean:Text(cell.text, "text") end

	local function IndexOf(v)
		for i, x in ipairs(values) do if x == v then return i end end
		return 1
	end
	local function Step(delta)
		local i = IndexOf(get()) + delta
		if i < 1 then i = #values elseif i > #values then i = 1 end
		set(values[i])
		PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
		Refresh()
	end
	prev:SetScript("OnClick", function() Step(-1) end)
	nextB:SetScript("OnClick", function() Step(1) end)
	mid:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	mid:SetScript("OnClick", function(_, button) Step(button == "RightButton" and -1 or 1) end)
	mid:EnableMouseWheel(true)
	mid:SetScript("OnMouseWheel", function(_, d) Step(d > 0 and -1 or 1) end)
	OnRefresh(function() mid.text:SetText(labelOf(get())) end)
	return holder
end

local function Check(parent, label, get, set)
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb:SetSize(24, 24)
	local text = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	text:SetPoint("LEFT", cb, "RIGHT", 2, 1)
	text:SetText(label)
	if cb.Text then cb.Text:SetText("") end
	cb:SetHitRectInsets(0, -(text:GetStringWidth() + 6), 0, 0)
	cb:SetScript("OnClick", function(self)
		set(self:GetChecked() and true or false)
		PlaySound(self:GetChecked() and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
		Refresh()
	end)
	OnRefresh(function() cb:SetChecked(get()) end)
	cb.label = Clean:Text(text, "text")
	Clean:Add(cb, "check", { inset = { 4, 4, 4, 4 } })
	return cb
end

local function Button(parent, label, w, onClick, kind)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(w, 24)
	b:SetText(label)
	S.Button(b)
	b:SetScript("OnClick", onClick)
	Clean:Add(b, "button", { plates = { b.legacyArt }, textures = { b.legacyHover }, kind = kind })
	return b
end

-- Key setter: the bound key as a keycap, click to listen for the next key.
-- Esc or a plain left/right click cancels; modifiers combine; never in combat.
local Keys = RPVoiceKeys
local listening

-- skin: the window's keycaps take the Clean look (the game's Settings page keeps Legacy).
local function Keycap(parent, skin)
	local cap = CreateFrame("Button", nil, parent, "BackdropTemplate")
	cap:SetHeight(24)
	cap:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	local function Backdrop()
		cap:SetBackdropColor(0, 0, 0, 0.38)
		cap:SetBackdropBorderColor(BRONZE[1], BRONZE[2], BRONZE[3], 0.7)
	end
	Backdrop()
	local front = cap:CreateTexture(nil, "BORDER", nil, 1)
	front:SetPoint("BOTTOMLEFT"); front:SetPoint("BOTTOMRIGHT"); front:SetHeight(2)
	front:SetColorTexture(BRONZE[1], BRONZE[2], BRONZE[3], 0.8)
	local hover = cap:CreateTexture(nil, "HIGHLIGHT")
	hover:SetPoint("TOPLEFT", 1, -1); hover:SetPoint("BOTTOMRIGHT", -1, 1)
	hover:SetColorTexture(1, 0.72, 0.2, 0.12)
	cap.text = cap:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	cap.text:SetPoint("CENTER", 0, 1)
	-- look: "lit" (a bound key), "dim" (none), "listen" (waiting for a key).
	function cap:SetKey(text, color, look)
		self.text:SetText(text)
		self.look = look or "lit"
		color = skin and Clean:Ink(self.look == "lit" and "capInk" or self.look == "listen" and "goldInk" or "muted")
			or color or GOLD
		self.text:SetTextColor(color[1], color[2], color[3])
		self:SetWidth(math.max(64, self.text:GetStringWidth() + 20))
		if skin then Clean:Paint(self) end
	end
	if skin then
		Clean:Add(cap, "keycap", { textures = { front, hover }, backdrop = Backdrop, look = function() return cap.look end })
	end
	return cap
end

local function KeySetter(parent, action, skin)
	local s = CreateFrame("Frame", nil, parent)
	s:SetSize(260, 24)
	s.cap = Keycap(s, skin)
	s.cap:SetPoint("LEFT")
	s.status = s:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	s.status:SetPoint("LEFT", s.cap, "RIGHT", 8, 0)
	s.status:SetTextColor(DIM[1], DIM[2], DIM[3])
	if skin then Clean:Text(s.status, "faint") end
	s.cap:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	Tooltip(s.cap, "Set key", "Right-click clears")

	local catcher = CreateFrame("Frame", nil, s)
	catcher:SetAllPoints(UIParent)
	catcher:SetFrameStrata("FULLSCREEN_DIALOG")
	catcher:Hide()

	function s:Refresh()
		if self.listening then
			self.cap:SetKey("Press a key", NOTE, "listen")
			self.status:SetText("Esc cancels")
		else
			local key = Keys.Bound(action)
			if key then self.cap:SetKey(key, nil, "lit") else self.cap:SetKey("Not set", DIM, "dim") end
		end
	end

	function s:Stop()
		if not self.listening then return end
		self.listening = false
		if listening == self then listening = nil end
		catcher:EnableKeyboard(false)
		catcher:EnableMouse(false)
		catcher:EnableMouseWheel(false)
		catcher:Hide()
		self.status:SetText("")
		self:Refresh()
	end

	local function Take(key)
		local combo = Keys.Combo(key)
		if Keys.Refused(combo) then
			s.status:SetText("Kept for chat")
			return
		end
		s:Stop()
		local _, said = Keys.Bind(action, combo)
		s.status:SetText(said or "")
		s:Refresh()
	end

	function s:Listen()
		if InCombatLockdown() then
			self.status:SetText("Not in combat")
			return
		end
		if listening and listening ~= self then listening:Stop() end
		listening = self
		self.listening = true
		catcher:Show()
		catcher:EnableKeyboard(true)
		if catcher.SetPropagateKeyboardInput then catcher:SetPropagateKeyboardInput(false) end
		catcher:EnableMouse(true)
		catcher:EnableMouseWheel(true)
		self:Refresh()
	end

	catcher:SetScript("OnKeyDown", function(_, key)
		if Keys.MODIFIERS[key] then return end
		if key == "ESCAPE" then s:Stop() return end
		Take(key)
	end)
	catcher:SetScript("OnMouseDown", function(_, button)
		local key = Keys.Button(button)
		if key == "BUTTON1" or key == "BUTTON2" then s:Stop() return end
		Take(key)
	end)
	catcher:SetScript("OnMouseWheel", function(_, delta)
		Take(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN")
	end)

	s.cap:SetScript("OnClick", function(_, button)
		if button == "RightButton" then
			s:Stop()
			local _, said = Keys.Clear(action)
			s.status:SetText(said or "")
			s:Refresh()
		else
			s:Listen()
		end
	end)
	s:SetScript("OnHide", function(self) self:Stop() end)
	s:RegisterEvent("UPDATE_BINDINGS")
	s:RegisterEvent("PLAYER_REGEN_DISABLED")
	s:SetScript("OnEvent", function(self, event)
		if event == "PLAYER_REGEN_DISABLED" then self:Stop() else self:Refresh() end
	end)
	s:Refresh()
	return s
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

local function DB() return Core.CharDB() end

local function Describe()
	local info = Core.SpeakerInfo(nil)
	local db = DB()
	local who = string.format("|cffffd100%s|r  %s %s, %s", info.name, info.sex, info.race, info.faction)
	local voice = Capitalize(db.style)
	if db.tone ~= "natural" then voice = voice .. " · " .. Capitalize(db.tone) end
	if db.lang == "english" then voice = voice .. " · English" end
	if db.talk == "normal" then voice = voice .. " · Normal words" end
	local to = db.talkTo and MimezuChat and MimezuChat.Get(db.talkTo)
	if to then voice = voice .. " · Talk to " .. to.label end
	if db.autoSend then voice = voice .. " · Auto-send" end
	return who, voice
end

local function Build()
	frame = CreateFrame("Frame", "RPVoiceOptions", UIParent, "BackdropTemplate")
	frame:SetSize(W, H)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("DIALOG")
	frame:SetToplevel(true)
	frame:EnableMouse(true)
	frame:Hide()
	table.insert(UISpecialFrames, "RPVoiceOptions")

	local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetText("RP Voice")
	S.Frame(frame, title)

	if FrameGambitAPI and FrameGambitAPI.RegisterCinematicWindow then
		pcall(FrameGambitAPI.RegisterCinematicWindow, frame)
	end

	local content = CreateFrame("Frame", nil, frame)
	content:SetPoint("TOPLEFT", 26, -42)
	content:SetPoint("BOTTOMRIGHT", -22, 50)
	local CW = W - 48
	local COL = math.floor((CW - 10) / 2)

	-- Header: who you are speaking as, and the master switch
	local who = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	who:SetPoint("TOPLEFT", 2, -4)
	who:SetJustifyH("LEFT")
	Clean:Text(who, "text")
	local voiceLine = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	voiceLine:SetPoint("TOPLEFT", who, "BOTTOMLEFT", 0, -3)
	voiceLine:SetTextColor(NOTE[1], NOTE[2], NOTE[3])
	Clean:Text(voiceLine, "muted")
	OnRefresh(function()
		local w, v = Describe()
		who:SetText(w)
		voiceLine:SetText(v .. "   |cff9a9488Shift+Enter · hold Ctrl+Enter|r")
	end)
	local enabled = Check(content, "Enabled", function() return DB().enabled end, function(v) DB().enabled = v; Core.StripChanged() end)
	enabled:SetPoint("TOPRIGHT", -enabled.label:GetStringWidth() - 6, -2)
	local rule = Rule(content, 0.45)
	rule:SetPoint("TOPLEFT", 0, -40); rule:SetPoint("TOPRIGHT", 0, -40); rule:SetHeight(1)

	local top = -50

	-- Character -------------------------------------------------------------
	local char = Card(content, "Character", 0, top, COL, 186)
	local nameRow = Row(char, "Name")
	local nameBox = Input(nameRow, {
		max = 40,
		hint = function() return UnitName("player") end,
		get = function() return DB().name end,
		set = function(v) DB().name = v; Core.MarkDirty() end,
	})
	nameBox:SetPoint("TOPLEFT", LABEL_W + 6, -2); nameBox:SetPoint("RIGHT"); nameBox:SetHeight(22)

	local raceValues = { "auto" }
	for _, r in ipairs(RPV.RACE_LIST) do raceValues[#raceValues + 1] = r end
	local raceRow = Row(char, "Race")
	Stepper(raceRow, raceValues, function(v)
		if v == "auto" then
			local loc, file = UnitRace("player")
			return RPV.RaceName(file, loc) .. " (own)"
		end
		return v
	end, function() return DB().race or "auto" end, function(v) DB().race = (v ~= "auto") and v or nil; Core.MarkDirty() end)

	local personaRow = Row(char, "Persona", 82)
	personaRow.label:SetPoint("TOPLEFT", 0, -6)
	local persona = Input(personaRow, {
		multi = true, max = 200, counter = true,
		hint = function() return "Gruff old veteran" end,
		get = function() return DB().persona end,
		set = function(v) DB().persona = v; Core.MarkDirty() end,
	})
	persona:SetPoint("TOPLEFT", LABEL_W + 6, -2); persona:SetPoint("RIGHT"); persona:SetHeight(80)

	-- Voice -----------------------------------------------------------------
	local voice = Card(content, "Voice", 0, top - 196, COL, 294)
	Segmented(Row(voice, "Rewrite"), RPV.STYLE_LIST, function() return DB().style end, function(v) DB().style = v; Core.MarkDirty() end)
	Stepper(Row(voice, "Tone"), RPV.TONES, Capitalize, function() return DB().tone end, function(v) DB().tone = v; Core.MarkDirty() end)
	Segmented(Row(voice, "Native words"), { "none", "few", "many" }, function() return DB().native end, function(v) DB().native = v; Core.MarkDirty() end)
	Segmented(Row(voice, "Length"), { "shorter", "same", "longer" }, function() return DB().length end, function(v) DB().length = v; Core.MarkDirty() end)
	Segmented(Row(voice, "Language"), RPV.LANGS, function() return DB().lang end, function(v) DB().lang = v; Core.MarkDirty() end)
	-- Talk (helper's Ctrl+Enter / pad Talk): Voice as typed lines, Normal the words as said
	-- (translated with English). Talk to: where talks go; also picked from pad keys and Halo
	-- slices (MimezuChat)
	Segmented(Row(voice, "Talk"), RPV.TALKS, function() return DB().talk end, function(v) DB().talk = v; Core.StripChanged() end,
		{ normal = "Your words, no voice" })
	local toValues = { "box" }
	for _, p in ipairs(MimezuChat and MimezuChat.PICKS or {}) do
		if p.chat then toValues[#toValues + 1] = p.key end
	end
	Stepper(Row(voice, "Talk to"), toValues, function(v)
		if v == "box" then return "Chat box" end
		return MimezuChat.Get(v).label
	end, function() return DB().talkTo or "box" end, function(v) DB().talkTo = (v ~= "box") and v or nil; Core.StripChanged() end)
	-- Auto-send: the helper presses Enter once a talk's line is in (not Shift+Enter)
	Check(Row(voice, nil), "Auto-send", function() return DB().autoSend end, function(v) DB().autoSend = v; Core.StripChanged() end)
		:SetPoint("LEFT", LABEL_W + 2, 0)

	-- Personal touches ------------------------------------------------------
	local x2 = COL + 10
	local touches = Card(content, "Personal touches", x2, top, COL, 186)
	local function Stacked(card, label, note, key, hint)
		local row = Row(card, nil, 62)
		local l = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		l:SetPoint("TOPLEFT", 0, -2)
		l:SetText(label)
		Clean:Text(l, "muted")
		local box = Input(row, {
			max = 150,
			hint = function() return hint end,
			get = function() return DB()[key] end,
			set = function(v) DB()[key] = v; Core.MarkDirty() end,
		})
		box:SetPoint("TOPLEFT", 0, -20); box:SetPoint("RIGHT"); box:SetHeight(22)
		local n = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		n:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 1, -4)
		n:SetTextColor(NOTE[1], NOTE[2], NOTE[3])
		n:SetText(note)
		Clean:Text(n, "muted")
	end
	Stacked(touches, "Favourite expressions", "Used now and then", "phrases", "By my beard!, Light preserve us")
	Stacked(touches, "Never say", "", "avoid", "mon, lass")

	-- Channels --------------------------------------------------------------
	local chans = Card(content, "Rewrite in", x2, top - 196, COL, 294)
	local note = chans:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	note:SetPoint("TOPRIGHT", -PAD, -12)
	note:SetTextColor(DIM[1], DIM[2], DIM[3])
	note:SetText("Off: left as typed")
	Clean:Text(note, "faint")
	local colW = math.floor((COL - 2 * PAD) / 2)
	for i, ch in ipairs(RPV.CHANNELS) do
		local cb = Check(chans, ch.label,
			function() return DB().channels[ch.key] ~= false end,
			function(v) DB().channels[ch.key] = v; Core.MarkDirty() end)
		local col = (i - 1) % 2
		local line = math.floor((i - 1) / 2)
		cb:SetPoint("TOPLEFT", PAD - 4 + col * colW, -32 - line * 28)
	end

	-- Keys ------------------------------------------------------------------
	local keys = Card(content, "Keys and look", 0, top - 500, CW, 96)
	local keyRow = Row(keys, nil)
	local x = 0
	for _, entry in ipairs(Keys.ACTIONS) do
		local label = keyRow:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		label:SetPoint("LEFT", x, 0)
		label:SetText(entry.label)
		Clean:Text(label, "muted")
		local setter = KeySetter(keyRow, entry.action, true)
		setter:SetPoint("LEFT", label, "RIGHT", 10, 0)
		OnRefresh(function() setter:Refresh() end)
		x = x + COL + 10
	end
	local minimap = Check(keyRow, "Minimap icon",
		function() return RPVoiceMinimap.IsShown() end,
		function(v) RPVoiceMinimap.SetShown(v) end)
	minimap:SetPoint("LEFT", COL + 6, 0)
	-- Look of this window (account-wide): Legacy or Clean Forever (CleanSkin.lua)
	local looks, lookNames = {}, {}
	for _, theme in ipairs(Clean.themes) do
		looks[#looks + 1] = theme[2]
		lookNames[theme[2]] = theme[1]
	end
	Segmented(Row(keys, "Look"), looks, Clean.GetTheme, Clean.SetTheme, nil,
		{ labels = lookNames, width = COL - 2 * PAD - LABEL_W - 6 })

	-- Footer ----------------------------------------------------------------
	local preview = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	preview:SetPoint("BOTTOMLEFT", 30, 24)
	preview:SetPoint("RIGHT", frame, "RIGHT", -230, 0)
	preview:SetJustifyH("LEFT")
	preview:SetTextColor(DIM[1], DIM[2], DIM[3])
	preview:SetText("Per character · Needs WoW Helper")
	Clean:Text(preview, "faint")
	preview:SetWordWrap(true)

	local close = Button(frame, CLOSE or "Close", 90, function() frame:Hide() end, "primary")
	close:SetPoint("BOTTOMRIGHT", -30, 20)
	local tagBtn = Button(frame, "Show tag", 90, function()
		Core.Print("Tag: " .. RPV.BuildTag(Core.SpeakerInfo(nil)))
	end)
	tagBtn:SetPoint("RIGHT", close, "LEFT", -8, 0)

	frame:SetScript("OnShow", function()
		local uiW, uiH = UIParent:GetSize()
		local scale = math.min(1, (uiW - 40) / (W + 60), (uiH - 40) / H)
		frame:SetScale(math.max(0.4, scale))
		Refresh()
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
	end)
	frame:SetScript("OnHide", function()
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
	end)
end

-- (a pick from a pad key or a Halo slice: the window shows it)
function RPVoiceOptions_Refresh()
	if frame and frame:IsShown() then Refresh() end
end

function RPVoiceOptions_Toggle()
	if not frame then Build() end
	frame:SetShown(not frame:IsShown())
end

local function GamepadUI()
	if InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() then return true end
	return C_InputInterfaceStyle and C_InputInterfaceStyle.GetCurrentStyle and Enum and Enum.InputDeviceInterfaceType
		and C_InputInterfaceStyle.GetCurrentStyle() == Enum.InputDeviceInterfaceType.Gamepad or false
end

-- Entry in the game's AddOns settings list: a short page with a button to the window.
local function RegisterInSettings()
	if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
	local panel = CreateFrame("Frame")
	local heading = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	heading:SetPoint("TOPLEFT", 16, -16)
	heading:SetText("RP Voice")
	local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	open:SetSize(140, 26)
	open:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -14)
	open:SetText("Open")
	open:SetScript("OnClick", function()
		-- Closing Blizzard's panel from addon code runs the gamepad window manager with
		-- addon taint (pad buttons dead until /reload), so with the pad UI Settings stays
		-- open behind; this window sits above it.
		if SettingsPanel and SettingsPanel:IsShown() and not GamepadUI() then HideUIPanel(SettingsPanel) end
		if not frame then Build() end
		frame:Show()
	end)
	local slash = panel:CreateFontString(nil, "ARTWORK", "GameFontDisable")
	slash:SetPoint("LEFT", open, "RIGHT", 12, 0)
	slash:SetText("/rpv")

	local mm = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
	mm:SetSize(26, 26)
	mm:SetPoint("TOPLEFT", open, "BOTTOMLEFT", -2, -16)
	local mmText = mm:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	mmText:SetPoint("LEFT", mm, "RIGHT", 2, 1)
	mmText:SetText("Minimap icon")
	if mm.Text then mm.Text:SetText("") end
	mm:SetScript("OnClick", function(self)
		RPVoiceMinimap.SetShown(self:GetChecked() and true or false)
	end)

	local y = -16
	local setters = {}
	for _, entry in ipairs(Keys.ACTIONS) do
		local label = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		label:SetPoint("TOPLEFT", mm, "BOTTOMLEFT", 2, y - 4)
		label:SetText(entry.label)
		local setter = KeySetter(panel, entry.action)
		setter:SetPoint("LEFT", label, "LEFT", 110, 0)
		setters[#setters + 1] = setter
		y = y - 30
	end
	panel:SetScript("OnShow", function()
		mm:SetChecked(RPVoiceMinimap.IsShown())
		for _, s in ipairs(setters) do s:Refresh() end
	end)
	local category = Settings.RegisterCanvasLayoutCategory(panel, "RP Voice")
	Settings.RegisterAddOnCategory(category)
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
	pcall(RegisterInSettings)
end)
