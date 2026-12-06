-- Run from the addon folder: lua5.1 tests\test_clean.lua
-- Clean Forever (CleanSkin.lua) headless: theme and picker, every role paints,
-- slices pinned to edges, Legacy given back exactly. A small WoW UI mock
-- builds the real /rpv window (Options.lua) under both looks.
package.path = "./?.lua;" .. package.path

local failures, checks = 0, 0
local function check(name, ok, detail)
	checks = checks + 1
	if not ok then
		failures = failures + 1
		print("FAIL " .. name .. (detail and ("\n  " .. tostring(detail)) or ""))
	end
end

---------------------------------------------------------------------------
-- WoW mock
---------------------------------------------------------------------------
local registry = {}          -- every region, in creation order
local noop = function() end
local NOOP = {}
for name in ([[SetFrameStrata SetToplevel EnableMouse SetMovable SetClampedToScreen RegisterForDrag
	StartMoving StopMovingOrSizing RegisterEvent UnregisterEvent SetFrameLevel EnableKeyboard
	SetPropagateKeyboardInput EnableMouseWheel RegisterForClicks SetHitRectInsets SetJustifyH SetJustifyV
	SetWordWrap SetAutoFocus SetTextInsets SetMaxLetters SetMultiLine SetSpacing SetCursorPosition
	SetBlendMode SetDrawLayer SetIgnoreParentAlpha SetHighlightTexture SetNormalTexture SetPushedTexture
	SetMotionScriptsWhileDisabled]]):gmatch("%S+") do NOOP[name] = noop end

local FONTS = {
	GameFontNormal = { 1, 0.82, 0, 1 }, GameFontNormalLarge = { 1, 0.82, 0, 1 },
	GameFontHighlight = { 1, 1, 1, 1 }, GameFontHighlightSmall = { 1, 1, 1, 1 },
	GameFontDisableSmall = { 0.5, 0.5, 0.5, 1 }, GameFontDisable = { 0.5, 0.5, 0.5, 1 },
}
local function FontObject(name)
	local c = FONTS[name] or { 1, 1, 1, 1 }
	return { name = name, GetTextColor = function() return c[1], c[2], c[3], c[4] end }
end

local Region = {}
Region.__index = function(t, k)
	local m = rawget(Region, k)
	if m ~= nil then return m end
	local kind = rawget(t, "_kind")
	local extra = kind and Region["_" .. kind]
	if extra and extra[k] then return extra[k] end
	if rawget(t, "_backdrop") ~= nil and Region._Backdrop[k] then return Region._Backdrop[k] end
	return NOOP[k]
end

local function New(kind, parent, o)
	local r = setmetatable({ _kind = kind, _parent = parent, _points = {}, _alpha = 1, _shown = true,
		_scripts = {}, _hooks = {}, _children = {} }, Region)
	for k, v in pairs(o or {}) do r[k] = v end
	if parent and parent._children then table.insert(parent._children, r) end
	registry[#registry + 1] = r
	return r
end

-- Geometry: anchors resolved to rects {l, b, r, t}, y up.
local SCREEN = { 0, 0, 1920, 1080 }
local function Anchor(rect, point)
	local x = point:find("LEFT") and rect[1] or point:find("RIGHT") and rect[3] or (rect[1] + rect[3]) / 2
	local y = point:find("TOP") and rect[4] or point:find("BOTTOM") and rect[2] or (rect[2] + rect[4]) / 2
	return x, y
end
function Region:GetRect4()
	if self == UIParent then return SCREEN end
	local c = {}
	for _, p in ipairs(self._points) do
		local rel = p.rel or self._parent or UIParent
		local ax, ay = Anchor(rel:GetRect4(), p.relPoint)
		ax, ay = ax + p.x, ay + p.y
		local h = p.point:find("LEFT") and "l" or p.point:find("RIGHT") and "r" or "cx"
		local v = p.point:find("TOP") and "t" or p.point:find("BOTTOM") and "b" or "cy"
		c[h], c[v] = ax, ay
	end
	local w, h = self._w or 0, self._h or 0
	if c.l and c.r then w = c.r - c.l elseif c.l then c.r = c.l + w elseif c.r then c.l = c.r - w
	elseif c.cx then c.l, c.r = c.cx - w / 2, c.cx + w / 2 else
		local pr = (self._parent or UIParent):GetRect4(); c.l, c.r = pr[1], pr[1] + w end
	if c.t and c.b then h = c.t - c.b elseif c.t then c.b = c.t - h elseif c.b then c.t = c.b + h
	elseif c.cy then c.b, c.t = c.cy - h / 2, c.cy + h / 2 else
		local pr = (self._parent or UIParent):GetRect4(); c.t, c.b = pr[4], pr[4] - h end
	return { c.l, c.b, c.r, c.t }
end
function Region:GetSize() local r = self:GetRect4(); return r[3] - r[1], r[4] - r[2] end
function Region:GetWidth() return (self:GetSize()) end
function Region:GetHeight() return select(2, self:GetSize()) end
function Region:SetSize(w, h) self._w, self._h, self._sized = w, h, true end
function Region:SetWidth(w) self._w, self._sized = w, true end
function Region:SetHeight(h) self._h, self._sized = h, true end
function Region:SetPoint(point, a, b, c, d)
	local p = { point = point, x = 0, y = 0 }
	if type(a) == "number" then p.x, p.y = a, b or 0
	elseif a ~= nil then
		p.rel = a
		if type(b) == "string" then p.relPoint = b; p.x, p.y = c or 0, d or 0
		elseif type(b) == "number" then p.x, p.y = b, c or 0 end
	end
	p.relPoint = p.relPoint or point
	for i, q in ipairs(self._points) do if q.point == point then table.remove(self._points, i) break end end
	table.insert(self._points, p)
end
function Region:SetAllPoints(rel)
	self:ClearAllPoints()
	self:SetPoint("TOPLEFT", rel or self._parent, "TOPLEFT")
	self:SetPoint("BOTTOMRIGHT", rel or self._parent, "BOTTOMRIGHT")
end
function Region:ClearAllPoints() self._points = {} end
function Region:GetNumPoints() return #self._points end
function Region:GetPoint(i) local p = self._points[i]; return p.point, p.rel, p.relPoint, p.x, p.y end
function Region:GetParent() return self._parent end
function Region:SetParent(p) self._parent = p end
function Region:SetAlpha(a) self._alpha = a end
function Region:GetAlpha() return self._alpha end
function Region:SetScale(s) self._scale = s end
function Region:IsShown() return self._shown end
function Region:IsVisible()
	if not self._shown then return false end
	return self._parent == nil or self._parent == UIParent or self._parent:IsVisible()
end
function Region:Fire(script, ...)
	local fn = self._scripts[script]
	if fn then fn(self, ...) end
	for _, hook in ipairs(self._hooks[script] or {}) do hook(self, ...) end
end
function Region:Show()
	if self._shown then return end
	self._shown = true
	if self:IsVisible() then self:Fire("OnShow") end
end
function Region:Hide()
	if not self._shown then return end
	local was = self:IsVisible()
	self._shown = false
	if was then self:Fire("OnHide") end
end
function Region:SetShown(v) if v then self:Show() else self:Hide() end end
function Region:IsObjectType(t)
	local k = self._kind
	return k == t or (t == "Button" and k == "CheckButton") or (t == "Frame" and k ~= "Texture" and k ~= "FontString")
end
function Region:SetScript(script, fn) self._scripts[script] = fn; self._hooks[script] = nil end
function Region:GetScript(script) return self._scripts[script] end
function Region:HasScript() return true end
function Region:HookScript(script, fn)
	self._hooks[script] = self._hooks[script] or {}
	table.insert(self._hooks[script], fn)
end
function Region:GetFrameLevel() return self._level or 1 end
function Region:SetFrameLevel(l) self._level = l end
function Region:CreateTexture(_, layer, _, sub)
	return New("Texture", self, { _layer = layer or "ARTWORK", _sub = sub or 0 })
end
function Region:CreateFontString(_, layer, template)
	local fs = New("FontString", self, { _layer = layer, _text = "" })
	fs:SetFontObject(template)
	return fs
end

Region._Texture = {
	SetTexture = function(t, f) t._file = f; t._color = nil end,
	GetTexture = function(t) return t._file end,
	SetAtlas = function(t, a) t._file = "atlas:" .. a end,
	SetColorTexture = function(t, r, g, b, a) t._color = { r, g, b, a or 1 }; t._file = nil end,
	SetTexCoord = function(t, ...) t._coords = { ... } end,
	SetVertexColor = function(t, r, g, b, a) t._vertex = { r, g, b, a or 1 } end,
	GetVertexColor = function(t) local v = t._vertex or { 1, 1, 1, 1 }; return v[1], v[2], v[3], v[4] end,
}
Region._FontString = {
	SetText = function(f, s) f._text = s or "" end,
	GetText = function(f) return f._text end,
	GetStringWidth = function(f) return #(f._text or "") * 6 end,
	SetTextColor = function(f, r, g, b, a) f._ink = { r, g, b, a or 1 } end,
	GetTextColor = function(f) local c = f._ink or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] end,
	SetFontObject = function(f, name) f._font = name; f._ink = { FontObject(name).GetTextColor() } end,
}
local ButtonMethods = {
	IsEnabled = function(b) return b._enabled ~= false end,
	Enable = function(b) if b._enabled == false then b._enabled = true; b:Fire("OnEnable") end end,
	Disable = function(b) if b._enabled ~= false then b._enabled = false; b:Fire("OnDisable") end end,
	SetEnabled = function(b, v) if v then b:Enable() else b:Disable() end end,
	GetFontString = function(b) return b._fs end,
	SetText = function(b, s)
		if not b._fs then b._fs = b:CreateFontString(nil, "OVERLAY", b._normalFont or "GameFontNormal"); b._fs:SetPoint("CENTER") end
		b._fs:SetText(s)
	end,
	GetNormalFontObject = function(b) return FontObject(b._normalFont or "GameFontNormal") end,
	GetDisabledFontObject = function() return FontObject("GameFontDisable") end,
	GetNormalTexture = function(b) return b._normal end,
	GetPushedTexture = function(b) return b._pushed end,
	GetHighlightTexture = function(b) return b._highlight end,
	GetDisabledTexture = function(b) return b._disabled end,
	GetCheckedTexture = function(b) return b._checked end,
	GetDisabledCheckedTexture = function(b) return b._disabledChecked end,
}
Region._Button = ButtonMethods
Region._CheckButton = setmetatable({
	SetChecked = function(b, v) b._isChecked = v and true or false end,
	GetChecked = function(b) return b._isChecked == true end,
}, { __index = ButtonMethods })
Region._EditBox = {
	SetText = function(e, s) e._text = s or "" end,
	GetText = function(e) return e._text or "" end,
	HasFocus = function(e) return _G.__focus == e end,
	SetFocus = function(e)
		if _G.__focus == e then return end
		if _G.__focus then _G.__focus:ClearFocus() end
		_G.__focus = e; e:Fire("OnEditFocusGained")
	end,
	ClearFocus = function(e) if _G.__focus == e then _G.__focus = nil; e:Fire("OnEditFocusLost") end end,
	SetFontObject = noop,
}
Region._Backdrop = {
	SetBackdrop = function(f, b) f._backdrop = b or false end,
	SetBackdropColor = function(f, r, g, b, a) f._bg = { r, g, b, a or 1 } end,
	GetBackdropColor = function(f) local c = f._bg or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] end,
	SetBackdropBorderColor = function(f, r, g, b, a) f._edge = { r, g, b, a or 1 } end,
	GetBackdropBorderColor = function(f) local c = f._edge or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] end,
}

local function Templates(f, template)
	for name in (template or ""):gmatch("[^,%s]+") do
		if name == "BackdropTemplate" then f._backdrop = false end
		if name == "UIPanelButtonTemplate" then
			for _, key in ipairs({ "Left", "Middle", "Right" }) do f[key] = f:CreateTexture(nil, "BACKGROUND") end
			f._normal, f._pushed = f:CreateTexture(nil, "ARTWORK"), f:CreateTexture(nil, "ARTWORK")
			f._disabled, f._highlight = f:CreateTexture(nil, "ARTWORK"), f:CreateTexture(nil, "HIGHLIGHT")
		elseif name == "UIPanelCloseButtonNoScripts" then
			f._normal, f._pushed, f._highlight = f:CreateTexture(nil, "ARTWORK"), f:CreateTexture(nil, "ARTWORK"),
				f:CreateTexture(nil, "HIGHLIGHT")
		elseif name == "UICheckButtonTemplate" then
			f._normal, f._pushed, f._highlight = f:CreateTexture(nil, "ARTWORK"), f:CreateTexture(nil, "ARTWORK"),
				f:CreateTexture(nil, "HIGHLIGHT")
			f._checked, f._disabledChecked = f:CreateTexture(nil, "OVERLAY"), f:CreateTexture(nil, "OVERLAY")
			f.Text = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		end
	end
end

function CreateFrame(kind, name, parent, template)
	local f = New(kind, parent or UIParent, { _name = name })
	Templates(f, template)
	if name then _G[name] = f end
	return f
end

UIParent = setmetatable({ _kind = "Frame", _points = {}, _shown = true, _scripts = {}, _hooks = {}, _children = {} }, Region)
UIParent.GetRect4 = function() return SCREEN end

-- Size changes reach OnSizeChanged on the next layout pass, as in game.
local function Layout()
	for _ = 1, 6 do
		local changed = false
		for i = 1, #registry do
			local f = registry[i]
			if f._kind ~= "Texture" and f._kind ~= "FontString" then
				local w, h = f:GetSize()
				if f._lw ~= w or f._lh ~= h then
					f._lw, f._lh = w, h
					changed = true
					f:Fire("OnSizeChanged", w, h)
				end
			end
		end
		if not changed then return end
	end
end

local function Click(b, button)
	if b._kind == "CheckButton" then b:SetChecked(not b:GetChecked()) end
	b:Fire("OnClick", button or "LeftButton")
end

function hooksecurefunc(t, name, fn)
	local original = t[name]
	t[name] = function(...)
		local a, b, c, d = original(...)
		fn(...)
		return a, b, c, d
	end
end

GameTooltip = setmetatable({}, { __index = function() return noop end })
SOUNDKIT, UISpecialFrames, CLOSE = {}, {}, "Close"
PlaySound = noop
NineSliceUtil = { ApplyLayoutByName = function(f) f.TopEdge = f:CreateTexture(nil, "BORDER") end }
C_Texture = { GetAtlasInfo = function(atlas)
	return { width = 64, height = 64, file = "atlas/" .. atlas, leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 }
end }
function UnitName() return "Grom" end
function UnitRace() return "Orc", "Orc" end
function InCombatLockdown() return false end
local bound = { RPVOICE_TOGGLE = "CTRL-R" }
function GetBindingKey(action) return bound[action] end
function GetBindingText(k) return k end
function GetBindingAction() return "" end
function SetBinding(k, a) if a then bound[a] = k else for a2, k2 in pairs(bound) do if k2 == k then bound[a2] = nil end end end end
SaveBindings, GetCurrentBindingSet = noop, function() return 1 end
function IsAltKeyDown() end
function IsControlKeyDown() end
function IsShiftKeyDown() end

---------------------------------------------------------------------------
-- Load the addon (the window's files; RPVoice.lua's core is stubbed)
---------------------------------------------------------------------------
dofile("MimezuChat.lua")
dofile("Tag.lua")
dofile("Keys.lua")
local db = { enabled = true, style = "medium", tone = "natural", native = "few", length = "same", lang = "same",
	talk = "voice", autoSend = false, channels = {} }
RPVoiceCore = {
	CharDB = function() return db end,
	SpeakerInfo = function() return { name = "Grom", sex = "male", race = "Orc", faction = "Horde" } end,
	Print = noop, MarkDirty = noop, StripChanged = noop,
}
local minimapShown = true
RPVoiceMinimap = { IsShown = function() return minimapShown end, SetShown = function(v) minimapShown = v end }

local function LoadWindow()
	registry = {}
	_G.__focus = nil
	dofile("Skin.lua")
	dofile("CleanSkin.lua")
	dofile("Options.lua")
	RPVoiceOptions_Toggle()
	Layout()
	return RPVoiceSkin.Clean, _G.RPVoiceOptions
end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function Copy(t) if not t then return nil end local c = {} for k, v in pairs(t) do c[k] = v end return c end
local function Same(a, b)
	if a == nil or b == nil then return a == b end
	for i = 1, math.max(#a, #b) do if math.abs((a[i] or 0) - (b[i] or 0)) > 1e-9 then return false end end
	return true
end
local function Snapshot()
	local snap = {}
	for _, r in ipairs(registry) do
		snap[r] = { shown = r._shown, alpha = r._alpha, file = r._file, color = Copy(r._color),
			vertex = Copy(r._vertex) or (r._kind == "Texture" and { 1, 1, 1, 1 } or nil),
			ink = Copy(r._ink), bg = Copy(r._bg), edge = Copy(r._edge) }
	end
	return snap
end
local function Describe(r)
	local path, p = {}, r
	while p and p ~= UIParent do table.insert(path, 1, p._kind .. (p._text and ("'" .. p._text .. "'") or "")); p = p._parent end
	return table.concat(path, " > ")
end
local function CleanFile(r, Clean) return type(r._file) == "string" and r._file:sub(1, #Clean.DIR) == Clean.DIR end
local function FindText(text)
	for _, r in ipairs(registry) do if r._kind == "FontString" and r._text == text then return r end end
end
local function Items(Clean, role)
	local out = {}
	for frame, item in pairs(Clean.items) do if item.role == role then out[#out + 1] = item end end
	return out
end
local function Visible(part) return part and part.visible == true end

---------------------------------------------------------------------------
-- 1. Theme registered, default Legacy
---------------------------------------------------------------------------
RPVoiceDB = nil
local Clean, win = LoadWindow()
check("Clean registered on the skin", Clean ~= nil and RPVoiceSkin.Clean == Clean)
local found
for _, t in ipairs(Clean.themes) do if t[1] == "Clean Forever" and t[2] == "clean" then found = true end end
check("themes list Clean Forever", found)
check("default look is Legacy", Clean.GetTheme() == "legacy" and not Clean:On())
check("window built and shown", win and win:IsShown())

-- No Clean art anywhere under Legacy.
local leak
for _, r in ipairs(registry) do
	if CleanFile(r, Clean) and r._shown and r._alpha > 0 then leak = Describe(r) break end
end
check("no Clean art shown under Legacy", leak == nil, leak)

-- Every texture the skin names exists.
for name in pairs(Clean.ART) do
	local f = io.open("Assets/Clean/" .. name .. ".png", "rb")
	check("art file " .. name, f ~= nil)
	if f then f:close() end
end
local toc = io.open("RPVoice.toc"):read("*a")
check("toc loads CleanSkin.lua after Skin.lua and before Options.lua",
	toc:find("Skin.lua\r?\nCleanSkin.lua") and toc:find("CleanSkin.lua") < toc:find("Options.lua"))

---------------------------------------------------------------------------
-- 2. Picker
---------------------------------------------------------------------------
check("Keys and look card", FindText("Keys and look") ~= nil)
check("Look row", FindText("Look") ~= nil)
local cleanLabel, legacyLabel = FindText("Clean Forever"), FindText("Legacy")
check("picker cells", cleanLabel and legacyLabel and cleanLabel._parent._kind == "Button")
local legacySnap = Snapshot()

Click(cleanLabel._parent)
Layout()
check("picker chose Clean", Clean.GetTheme() == "clean" and RPVoiceDB.theme == "clean" and Clean:On())
check("picker cell shows Clean selected", Visible(Clean.items[cleanLabel._parent].visuals.fill)
	and Clean.items[cleanLabel._parent].visuals.fill.name == "tab_selected")
check("Legacy cell not selected", not Visible(Clean.items[legacyLabel._parent].visuals.fill))

---------------------------------------------------------------------------
-- 3. Every role paints
---------------------------------------------------------------------------
local counts = {}
for _, item in pairs(Clean.items) do counts[item.role] = (counts[item.role] or 0) + 1 end
for role, want in pairs({ window = 1, card = 5, edit = 4, button = 2, keycap = 1 }) do
	check("role " .. role .. " count", counts[role] == want, tostring(counts[role]))
end
for _, role in ipairs({ "group", "cell", "check" }) do check("role " .. role .. " present", (counts[role] or 0) > 4) end
for _, item in pairs(Clean.items) do
	check("covered " .. item.role, item.covered == true)
end

local window = Items(Clean, "window")[1]
check("window fill, rim, shadow", Visible(window.visuals.fill) and Visible(window.visuals.rim) and Visible(window.visuals.shadow))
check("window heading in title ink", Same(Copy(window.heading._ink), Clean.colors.title))
-- Lesson (BindCards 0.6.1): the old close is hidden, not only faded.
local legacyClose, legacyBorder = win.legacyBorder and nil, win.legacyBorder
for _, f in ipairs(window.frames) do if f ~= legacyBorder then legacyClose = f end end
check("Legacy close hidden outright", legacyClose and not legacyClose:IsShown())
check("Legacy metal hidden", legacyBorder and not legacyBorder:IsShown())
check("Clean close shown", window.closeButton and window.closeButton:IsShown())
local crossCount = 0
for _, r in ipairs(registry) do
	if r._kind == "Texture" and r:IsVisible() and r._alpha > 0 and r._layer ~= "HIGHLIGHT"
		and r._file == Clean.DIR .. "close.png" then crossCount = crossCount + 1 end
end
check("one cross at rest", crossCount == 1, crossCount)
local leather = window.textures[1]
check("leather covered", leather._alpha == 0)
Click(window.closeButton)
check("Clean close hides the window", not win:IsShown())
win:Show(); Layout()

-- Primary (BindCards 0.6.2): bronze tab art, gold rim and ink, never a gold fill.
local closeBtn = FindText("Close")._parent
local primary = Clean.items[closeBtn]
check("Close is primary", primary.kind == "primary")
check("primary uses bronze art", primary.visuals.fill.name == "tab_selected")
check("primary gold rim", Same(primary.visuals.rim.tint, Clean.colors.gold))
check("primary gold ink", Same(Copy(closeBtn._fs._ink), Clean.colors.goldInk))
local gold
for _, r in ipairs(registry) do if type(r._file) == "string" and r._file:find("button_gold") then gold = true end end
check("no gold gradient anywhere", not gold)
local tagBtn = FindText("Show tag")._parent
check("plain button raised art", Clean.items[tagBtn].visuals.fill.name == "button")
check("plain button text ink", Same(Copy(tagBtn._fs._ink), Clean.colors.text))

-- Press, release, disable, enable: every button-like item.
local errors = 0
for frame, item in pairs(Clean.items) do
	if frame:IsObjectType("Button") then
		local ok, err = pcall(function()
			frame:Fire("OnMouseDown"); frame:Fire("OnMouseUp")
			frame:Disable(); frame:Enable()
		end)
		if not ok then errors = errors + 1; print(err) end
	end
end
check("press/disable paints without errors", errors == 0)
tagBtn:Fire("OnMouseDown")
check("pressed button sinks", Clean.items[tagBtn].visuals.fill.name == "button_down")
tagBtn:Fire("OnMouseUp")
tagBtn:Disable()
check("disabled button faint ink", Same(Copy(tagBtn._fs._ink), Clean.colors.faint))
tagBtn:Enable()

-- Edit focus: gold rim and glow, back to the plain rim.
local edit = Items(Clean, "edit")[1]
edit.frame:SetFocus()
check("focused edit gold rim + glow", Same(edit.visuals.rim.tint, Clean.colors.gold) and Visible(edit.visuals.glow))
check("focused edit keeps the backdrop hidden", edit.frame._edge[4] == 0 and edit.frame._bg[4] == 0)
edit.frame:ClearFocus()
check("edit rim back", Same(edit.visuals.rim.tint, Clean.colors.border) and not Visible(edit.visuals.glow))

-- Check: tick follows the state.
local enabledLabel = FindText("Enabled")
local cb
for frame, item in pairs(Clean.items) do if item.role == "check" and frame.label == enabledLabel then cb = item end end
check("Enabled check found", cb ~= nil)
if cb then
	check("checked: tick shown, gold rim", cb.tick:IsShown() and Same(cb.visuals.rim.tint, Clean.colors.gold))
	Click(cb.frame)
	check("unchecked: tick hidden", not cb.tick:IsShown() and Same(cb.visuals.rim.tint, Clean.colors.border))
	Click(cb.frame)
	check("check template art faded", cb.frame._checked._alpha == 0 and cb.frame._normal._alpha == 0)
end

-- Segment selection moves with the choice.
local strong, medium = FindText("Strong")._parent, FindText("Medium")._parent
check("Medium selected", Visible(Clean.items[medium].visuals.fill))
Click(strong); Layout()
check("Strong selected after click", Visible(Clean.items[strong].visuals.fill) and not Visible(Clean.items[medium].visuals.fill))
check("selected cell gold ink", Same(Copy(FindText("Strong")._ink), { Clean.colors.goldInk[1], Clean.colors.goldInk[2], Clean.colors.goldInk[3], 1 }))
Click(medium); Layout()

-- Keycap: parchment when bound, bronze + gold while listening, dark when unset.
local cap = Items(Clean, "keycap")[1]
check("bound keycap parchment", cap.visuals.fill.name == "cap" and Visible(cap.visuals.fill))
check("keycap ink dark", Same(Copy(cap.frame.text._ink), { Clean.colors.capInk[1], Clean.colors.capInk[2], Clean.colors.capInk[3], 1 }))
Click(cap.frame)
check("listening keycap gold", cap.visuals.fill.name == "tab_selected" and Same(cap.visuals.rim.tint, Clean.colors.gold))
cap.frame:GetParent():Stop()
Click(cap.frame, "RightButton") -- clears the binding
check("unset keycap dark", cap.visuals.fill.name == "button" and Same(Copy(cap.frame.text._ink),
	{ Clean.colors.muted[1], Clean.colors.muted[2], Clean.colors.muted[3], 1 }))
bound.RPVOICE_TOGGLE = "CTRL-R"
cap.frame:GetParent():Refresh()
check("keycap backdrop hidden", cap.frame._bg[4] == 0 and cap.frame._edge[4] == 0)

---------------------------------------------------------------------------
-- 4. Slices pinned to edges (BindCards 0.6.3), no seams at odd sizes
---------------------------------------------------------------------------
local sliced, bad = 0, nil
for _, item in pairs(Clean.items) do
	for key, part in pairs(item.visuals) do
		for _, piece in ipairs(part.pieces) do
			sliced = sliced + 1
			local p1, p2 = piece._points[1], piece._points[2]
			local ok = #piece._points == 2 and not piece._sized and p1.point == "TOPLEFT" and p2.point == "BOTTOMRIGHT"
				and p1.rel == item.anchor and p2.rel == item.anchor
			if not ok and not bad then bad = item.role .. "." .. key end
		end
	end
end
check("slices found", sliced > 100, sliced)
check("every slice piece: two anchors on the frame's edges, never sized", bad == nil, bad)

win:SetSize(661.37, 769.71); Layout()
local fill = window.visuals.fill
local function R(i) return fill.pieces[i]:GetRect4() end
local seam
for row = 0, 2 do
	for col = 1, 2 do
		local a, b = R(row * 3 + col), R(row * 3 + col + 1)
		if a[3] ~= b[1] then seam = ("row %d col %d: %.6f vs %.6f"):format(row, col, a[3], b[1]) end
	end
end
for col = 1, 3 do
	for row = 0, 1 do
		local a, b = R(row * 3 + col), R((row + 1) * 3 + col)
		if a[2] ~= b[4] then seam = ("col %d row %d: %.6f vs %.6f"):format(col, row, a[2], b[4]) end
	end
end
check("window slices meet exactly at a fractional size", seam == nil, seam)
local outer, wr = R(1), win:GetRect4()
local inset = Clean.WINDOW_INSET
check("window plate at its inset", outer[1] == wr[1] + inset[1] and outer[4] == wr[4] - inset[2])
win:SetSize(660, 768); Layout()

---------------------------------------------------------------------------
-- 5. Back to Legacy: everything as it was
---------------------------------------------------------------------------
Click(legacyLabel._parent); Layout()
check("picker chose Legacy", Clean.GetTheme() == "legacy" and RPVoiceDB.theme == "legacy")
local after = Snapshot()
local diff
for r, before in pairs(legacySnap) do
	local now = after[r]
	for _, key in ipairs({ "shown", "alpha", "file" }) do
		if before[key] ~= now[key] and not diff then diff = Describe(r) .. " " .. key .. ": " .. tostring(before[key]) .. " -> " .. tostring(now[key]) end
	end
	for _, key in ipairs({ "color", "vertex", "ink", "bg", "edge" }) do
		if not Same(before[key], now[key]) and not diff then diff = Describe(r) .. " " .. key end
	end
end
check("Legacy restored exactly", diff == nil, diff)
local shownClean
for _, r in ipairs(registry) do
	if not legacySnap[r] and r._kind == "Texture" and r:IsVisible() and r._alpha > 0 then shownClean = Describe(r) .. " " .. tostring(r._file) end
	if not legacySnap[r] and r._kind == "Button" and r._shown and r:IsVisible() then shownClean = "button " .. Describe(r) end
end
check("no Clean piece left showing", shownClean == nil, shownClean)
check("Legacy close back", legacyClose:IsShown() and legacyBorder:IsShown() and leather._alpha == 1)
check("Legacy edit backdrop back", Same(edit.frame._bg, { 0, 0, 0, 0.38 }))

-- Round trip again, with a focused edit across the switch.
edit.frame:SetFocus()
Clean.SetTheme("clean"); Layout()
check("focus across switch: gold rim", Same(edit.visuals.rim.tint, Clean.colors.gold))
Clean.SetTheme("legacy")
check("focus across switch: Legacy gold edge", Same(edit.frame._edge, { 1, 0.82, 0, 0.8 }))
edit.frame:ClearFocus()
check("Legacy bronze edge after focus", Same(edit.frame._edge, { 0.68, 0.50, 0.26, 0.55 }))
Clean.SetTheme("bogus")
check("unknown look falls back to Legacy", Clean.GetTheme() == "legacy")

---------------------------------------------------------------------------
-- 6. Built under Clean (a saved choice), then Legacy
---------------------------------------------------------------------------
RPVoiceDB = { theme = "clean" }
Clean, win = LoadWindow()
check("built under Clean", Clean:On() and Items(Clean, "window")[1].covered)
local w2 = Items(Clean, "window")[1]
local leather2, close2
for _, f in ipairs(w2.frames) do if f ~= win.legacyBorder then close2 = f end end
leather2 = w2.textures[1]
check("built under Clean: Legacy hidden", leather2._alpha == 0 and not close2:IsShown() and not win.legacyBorder:IsShown())
local ok, err = pcall(function() Clean.SetTheme("legacy"); Layout() end)
check("switch to Legacy without errors", ok, err)
check("built under Clean: Legacy back", leather2._alpha == 1 and close2:IsShown() and win.legacyBorder:IsShown())
check("built under Clean: Clean close gone", not w2.closeButton:IsShown())
local inkBack = FindText("Show tag")
check("button ink back to its font", Same(Copy(inkBack._ink), { 1, 0.82, 0, 1 }))

print(("%d checks, %d failures"):format(checks, failures))
if failures > 0 then os.exit(1) end
