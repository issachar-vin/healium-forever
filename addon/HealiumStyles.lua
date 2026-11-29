-- Healium Forever: the four UI style kits (WoW Forever, EllesmereUI, Classic, Blizzard).
-- Ported from Who Are You People?'s Styles.lua, with sliders, tabs and a dropdown whose
-- items can change (the spell list) added.
--
-- The style is picked once, when the addon loads (changing it asks for a reload), and
-- every window builder asks ns.UI, the active kit, for its pieces.
local _, ns = ...

local STYLES = {
	{ key = "forever",  name = "WoW Forever" },
	{ key = "eui",      name = "EllesmereUI" },
	{ key = "classic",  name = "Classic WoW UI" },
	{ key = "blizzard", name = "Blizzard (Retail)" },
}
local KITS = {}

local BACKDROP = BackdropTemplateMixin and "BackdropTemplate" or nil
local TOOLTIP_BACKDROP = {
	bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 14,
	insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
local DIALOG_BACKDROP = {
	bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
	edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
	tile = true, tileSize = 32, edgeSize = 32,
	insets = { left = 11, right = 12, top = 12, bottom = 11 },
}

local function Backdrop(frame, def, r, g, b, a)
	if not frame.SetBackdrop then Mixin(frame, BackdropTemplateMixin) end
	frame:SetBackdrop(def)
	frame:SetBackdropColor(r or 0, g or 0, b or 0, a or 1)
end

local function Fill(frame, layer, r, g, b, a, sublevel)
	local t = frame:CreateTexture(nil, layer, nil, sublevel)
	t:SetColorTexture(r, g, b, a or 1)
	return t
end

-- Shared by every look: movable, kept on screen, and Esc closes it.
local function Movable(f, name, w, h, strata)
	f:SetSize(w, h)
	f:SetFrameStrata(strata)
	f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	tinsert(UISpecialFrames, name)
end

-- Game-font text for the Blizzard-drawn looks; size picks the closest font object.
local function GameText(parent, size, alpha)
	local template
	if alpha and alpha < 1 then template = (size or 12) >= 13 and "GameFontDisable" or "GameFontDisableSmall"
	elseif (size or 12) >= 15 then template = "GameFontNormalLarge"
	elseif (size or 12) >= 13 then template = "GameFontNormal"
	elseif (size or 12) >= 12 then template = "GameFontHighlight"
	else template = "GameFontHighlightSmall" end
	return parent:CreateFontString(nil, "OVERLAY", template)
end

-- Hover text for any control that has a .tooltipText.
local function AddTooltip(frame, title, text)
	if not text then return end
	frame:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title or "", 1, 1, 1)
		GameTooltip:AddLine(text, nil, nil, nil, true)
		GameTooltip:Show()
	end)
	frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

---------------------------------------------------------------- dropdown
-- One dropdown for every look, built from the kit's own button and panel. getItems
-- returns { { text, icon, value } ... } and runs each time the list opens, so the
-- items can change (the spell list does). Long lists scroll with the mouse wheel.
-- The list is parented to UIParent so a scrolling settings page can't clip it.
local MAX_ROWS, ROW_HEIGHT = 14, 20
local openList

local function MakeDropdown(kit, parent, w, getItems, getCurrentText, onPick)
	local dd = kit.Button(parent, "", w, 24)
	local label = dd:GetFontString()
	label:ClearAllPoints()
	label:SetPoint("LEFT", 10, 0)
	label:SetPoint("RIGHT", -24, 0)
	label:SetJustifyH("LEFT")
	label:SetWordWrap(false)
	local arrow = dd:CreateTexture(nil, "OVERLAY")
	arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
	arrow:SetSize(12, 12)
	arrow:SetPoint("RIGHT", -8, -3)

	local list = CreateFrame("Frame", nil, UIParent, BACKDROP)
	list:SetFrameStrata("FULLSCREEN_DIALOG")
	list:SetPoint("TOPLEFT", dd, "TOPLEFT", 0, -26)
	list:SetWidth(w)
	list:EnableMouse(true)
	list:EnableMouseWheel(true)
	kit.Panel(list)
	list:Hide()

	local rows, items, offset = {}, {}, 0

	local function Redraw()
		local current = getCurrentText()
		for i, row in ipairs(rows) do
			local item = items[i + offset]
			if item then
				row.item = item
				row.text:SetText(item.text)
				row.icon:SetTexture(item.icon)
				row.icon:SetShown(item.icon ~= nil)
				row.mark:SetShown(item.text == current)
				row:Show()
			else
				row:Hide()
			end
		end
	end

	local function Open()
		if openList and openList ~= list then openList:Hide() end
		openList = list
		items = getItems()
		offset = 0
		local count = math.min(#items, MAX_ROWS)
		for i = #rows + 1, count do
			local row = CreateFrame("Button", nil, list)
			row:SetSize(w - 10, ROW_HEIGHT)
			row:SetPoint("TOPLEFT", 5, -5 - (i - 1) * ROW_HEIGHT)
			kit.RowHighlight(row)
			row.mark = kit.SelectedMark(row)
			row.icon = row:CreateTexture(nil, "ARTWORK")
			row.icon:SetSize(16, 16)
			row.icon:SetPoint("LEFT", 20, 0)
			row.text = kit.Text(row, 12)
			row.text:SetPoint("LEFT", 40, 0)
			row.text:SetPoint("RIGHT", -4, 0)
			row.text:SetJustifyH("LEFT")
			row:SetScript("OnClick", function(self) list:Hide(); onPick(self.item) end)
			rows[i] = row
		end
		list:SetHeight(count * ROW_HEIGHT + 10)
		Redraw()
		list:Show()
	end

	list:SetScript("OnMouseWheel", function(_, delta)
		offset = math.max(0, math.min(#items - MAX_ROWS, offset - delta))
		Redraw()
	end)

	function dd:Refresh() label:SetText(getCurrentText()) end
	dd:SetScript("OnClick", function()
		if list:IsShown() then list:Hide() else Open() end
	end)
	dd:HookScript("OnHide", function() list:Hide() end)
	return dd
end

---------------- WoW Forever: the game's own windows, buttons and checkboxes
-- (on the Forever client these templates draw Forever's bronze art)
local forever = { key = "forever", accent = { 0.25, 1, 0.25 } }
KITS.forever = forever

forever.Text = GameText

function forever.Window(name, w, h, titleText, strata)
	local f = CreateFrame("Frame", name, UIParent, "BasicFrameTemplateWithInset")
	Movable(f, name, w, h, strata)
	local title = f.TitleText or f.title
	if not title then
		title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		title:SetPoint("TOP", 0, -5)
	end
	title:SetText(titleText)
	f.title = title
	return f
end

function forever.Button(parent, text, w, h)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(w or 84, h or 22)
	b:SetText(text or "")
	return b
end

function forever.Check(parent, labelText, onClick)
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb:SetSize(24, 24)
	local text = cb.Text or cb.text
	if not text then
		text = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		text:SetPoint("LEFT", cb, "RIGHT", 4, 1)
	end
	text:SetText(labelText)
	cb.label = text
	cb:SetScript("OnClick", onClick)
	return cb
end

function forever.Slider(parent, w, min, max, step, onChange)
	local s = CreateFrame("Slider", nil, parent, "UISliderTemplate")
	s:SetSize(w, 16)
	s:SetMinMaxValues(min, max)
	s:SetValueStep(step)
	s:SetObeyStepOnDrag(true)
	s:SetScript("OnValueChanged", function(self, value, userInput)
		if userInput then onChange(value) end
	end)
	return s
end

function forever.Panel(frame, alpha)
	Backdrop(frame, TOOLTIP_BACKDROP, 0, 0, 0, alpha or 0.9)
	frame:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
end

function forever.RowHighlight(row)
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
end

function forever.SelectedMark(row)
	local t = row:CreateTexture(nil, "ARTWORK")
	t:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
	t:SetSize(16, 16)
	t:SetPoint("LEFT", 2, 0)
	return t
end

function forever.Scroll(panel)
	local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(10, 10)
	scroll:SetScrollChild(content)
	return scroll, content
end

-- A page heading with a rule under it.
function forever.Heading(parent, text)
	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	fs:SetText(text)
	return fs
end

-- Sidebar page button; SetSelected marks the open page.
function forever.Tab(parent, text)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(140, 24)
	b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	local sel = b:CreateTexture(nil, "BACKGROUND")
	sel:SetAllPoints()
	sel:SetTexture("Interface\\QuestFrame\\UI-QuestLogTitleHighlight")
	sel:SetVertexColor(1, 0.82, 0, 0.45)
	local label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	label:SetPoint("LEFT", 10, 0)
	label:SetText(text)
	function b:SetSelected(on) sel:SetShown(on) end
	return b
end

function forever.Divider(parent)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetColorTexture(0.6, 0.5, 0.3, 0.5)
	return t
end

-- Unit frames: the XML already draws Healium's own look, which is this style's.
-- The tooltip-border art has transparent padding, so the threat border needs 4px to
-- land just outside the row.
forever.ThreatOutset = 4
function forever.UnitFrame() end
function forever.UnitButton() end
function forever.HealButton() end

---------------- Blizzard (Retail): retail's window frame where the client has it
-- On the Forever client retail's art names draw Forever art, so this looks like
-- WoW Forever there until the retail art is mapped.
local blizzard = setmetatable({ key = "blizzard" }, { __index = forever })
KITS.blizzard = blizzard

function blizzard.Window(name, w, h, titleText, strata)
	local ok, f = pcall(CreateFrame, "Frame", name, UIParent, "ButtonFrameTemplate")
	if not ok then return forever.Window(name, w, h, titleText, strata) end
	Movable(f, name, w, h, strata)
	if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(f) end
	if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(f) end
	local title = (f.TitleContainer and f.TitleContainer.TitleText) or f.TitleText
	if not title then
		title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		title:SetPoint("TOP", 0, -5)
	end
	title:SetText(titleText)
	f.title = title
	return f
end

-- A plain dark caption with a thin grey border. The bars keep Healium's texture: a
-- retail bar file missing from the Forever client would draw nothing.
function blizzard.UnitFrame(uf)
	Backdrop(uf.CaptionBar, {
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	}, 0, 0, 0, 0.75)
	uf.CaptionBar:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
end

---------------- Classic WoW UI: the original dialog frames, red buttons and checkboxes
local classic = setmetatable({ key = "classic" }, { __index = forever })
KITS.classic = classic

function classic.Window(name, w, h, titleText, strata)
	local f = CreateFrame("Frame", name, UIParent, BACKDROP)
	Movable(f, name, w, h, strata)
	Backdrop(f, DIALOG_BACKDROP, 1, 1, 1, 1)
	local header = f:CreateTexture(nil, "ARTWORK")
	header:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Header")
	header:SetSize(300, 64)
	header:SetPoint("TOP", 0, 12)
	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.title:SetPoint("TOP", header, "TOP", 0, -14)
	f.title:SetText(titleText)
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -4, -4)
	return f
end

function classic.Button(parent, text, w, h)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w or 84, h or 22)
	for state, file in pairs({ Normal = "Up", Pushed = "Down", Disabled = "Disabled" }) do
		local t = b:CreateTexture()
		t:SetTexture("Interface\\Buttons\\UI-Panel-Button-" .. file)
		t:SetTexCoord(0, 0.625, 0, 0.6875)
		t:SetAllPoints()
		b["Set" .. state .. "Texture"](b, t)
	end
	local hl = b:CreateTexture()
	hl:SetTexture("Interface\\Buttons\\UI-Panel-Button-Highlight")
	hl:SetTexCoord(0, 0.625, 0, 0.6875)
	hl:SetAllPoints()
	b:SetHighlightTexture(hl, "ADD")
	local label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	label:SetPoint("CENTER", 0, 1)
	b:SetFontString(label)
	b:SetText(text or "")
	return b
end

function classic.Check(parent, labelText, onClick)
	local cb = CreateFrame("CheckButton", nil, parent)
	cb:SetSize(24, 24)
	cb:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
	cb:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
	cb:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
	cb:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
	cb:SetDisabledCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check-Disabled")
	cb.label = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	cb.label:SetPoint("LEFT", cb, "RIGHT", 4, 1)
	cb.label:SetText(labelText)
	cb:SetScript("OnClick", onClick)
	return cb
end

function classic.Panel(frame, alpha)
	Backdrop(frame, DIALOG_BACKDROP, 1, 1, 1, alpha or 1)
end

-- the original dialog background with the gold-trimmed border
function classic.UnitFrame(uf)
	Backdrop(uf.CaptionBar, {
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
		tile = true, tileSize = 32, edgeSize = 16,
		insets = { left = 5, right = 5, top = 5, bottom = 5 },
	}, 1, 1, 1, 1)
end

---------------- EllesmereUI: flat dark panels and hairline borders
-- Drawn with plain colour textures, so none of EllesmereUI's art is used; its
-- font is used only when EllesmereUI itself is installed.
local LOOK = {
	bg    = { 0.069, 0.058, 0.047 },  -- window background
	shade = 0.3,                      -- black alpha over it for title bars, sidebars and inputs
	line  = 0.08,                     -- white alpha for borders and dividers
	edge  = 0.12,                     -- white alpha for button and input borders
	dim   = 0.53,                     -- white alpha for secondary text
}
local eui = { key = "eui", flat = true, accent = { 12/255, 210/255, 157/255 } }
KITS.eui = eui

local function EuiFont()
	return (EllesmereUI and EllesmereUI.EXPRESSWAY) or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end

-- 1px border just inside the frame's edges; frame:SetOutline(r, g, b, a) recolours it
local function Outline(frame, a)
	local edges = {}
	for i = 1, 4 do edges[i] = Fill(frame, "OVERLAY", 1, 1, 1, a or LOOK.line, 7) end
	edges[1]:SetPoint("TOPLEFT"); edges[1]:SetPoint("TOPRIGHT"); edges[1]:SetHeight(1)
	edges[2]:SetPoint("BOTTOMLEFT"); edges[2]:SetPoint("BOTTOMRIGHT"); edges[2]:SetHeight(1)
	edges[3]:SetPoint("TOPLEFT"); edges[3]:SetPoint("BOTTOMLEFT"); edges[3]:SetWidth(1)
	edges[4]:SetPoint("TOPRIGHT"); edges[4]:SetPoint("BOTTOMRIGHT"); edges[4]:SetWidth(1)
	function frame:SetOutline(r, g, b, alpha)
		for _, e in ipairs(edges) do e:SetColorTexture(r, g, b, alpha) end
	end
end

function eui.Text(parent, size, alpha)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	fs:SetFont(EuiFont(), size or 12, "")
	fs:SetTextColor(1, 1, 1, alpha or 1)
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 0.6)
	return fs
end

-- the dark background plus a faint accent glow fading down from the top
local function FlatBackground(frame)
	local bg = Fill(frame, "BACKGROUND", LOOK.bg[1], LOOK.bg[2], LOOK.bg[3], 0.97, -8)
	bg:SetAllPoints()
	local r, g, b = unpack(eui.accent)
	local glow = Fill(frame, "BACKGROUND", 1, 1, 1, 1, -7)
	glow:SetPoint("TOPLEFT"); glow:SetPoint("TOPRIGHT"); glow:SetHeight(140)
	glow:SetGradient("VERTICAL", CreateColor(r, g, b, 0), CreateColor(r, g, b, 0.10))
end

-- the border lights up in the accent colour while hovered
local function AccentOutlineOn(frame) local r, g, b = unpack(eui.accent); frame:SetOutline(r, g, b, 0.8) end
local function AccentOutlineOff(frame) frame:SetOutline(1, 1, 1, LOOK.edge) end

function eui.Button(parent, text, w, h)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w or 84, h or 22)
	Fill(b, "BACKGROUND", 1, 1, 1, 0.06):SetAllPoints()
	Fill(b, "HIGHLIGHT", 1, 1, 1, 0.05):SetAllPoints()
	Outline(b, LOOK.edge)
	local label = eui.Text(b, 12)
	label:SetPoint("CENTER")
	b:SetFontString(label)
	b:SetText(text or "")
	b:HookScript("OnEnter", AccentOutlineOn)
	b:HookScript("OnLeave", AccentOutlineOff)
	b:HookScript("OnDisable", function() label:SetAlpha(0.4) end)
	b:HookScript("OnEnable", function() label:SetAlpha(1) end)
	return b
end

-- dark title bar with an accent rule under it and a close X
function eui.Window(name, w, h, titleText, strata)
	local f = CreateFrame("Frame", name, UIParent)
	Movable(f, name, w, h, strata)
	FlatBackground(f)
	Outline(f, LOOK.edge)
	local bar = Fill(f, "BORDER", 0, 0, 0, LOOK.shade)
	bar:SetPoint("TOPLEFT"); bar:SetPoint("TOPRIGHT"); bar:SetHeight(28)
	local rule = Fill(f, "ARTWORK", eui.accent[1], eui.accent[2], eui.accent[3], 0.7)
	rule:SetPoint("TOPLEFT", bar, "BOTTOMLEFT"); rule:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT"); rule:SetHeight(1)

	f.title = eui.Text(f, 13)
	f.title:SetPoint("LEFT", bar, "LEFT", 12, 0)
	f.title:SetText(titleText)

	local close = CreateFrame("Button", nil, f)
	close:SetSize(28, 28)
	close:SetPoint("TOPRIGHT")
	local x = eui.Text(close, 16, LOOK.dim)
	x:SetPoint("CENTER", 0, 1)
	x:SetText("×")
	close:SetScript("OnEnter", function() x:SetTextColor(1, 1, 1, 1) end)
	close:SetScript("OnLeave", function() x:SetTextColor(1, 1, 1, LOOK.dim) end)
	close:SetScript("OnClick", function() f:Hide() end)
	return f
end

-- On/off switch in place of a checkbox, matching EllesmereUI's settings toggle: a 40x20
-- pill with a 16px knob inset 2px, sliding in 0.075s. With EllesmereUI installed it uses
-- EllesmereUI's own pill and circle art; otherwise the same shape is drawn with round
-- masks. Keeps the CheckButton calls the settings code uses (SetChecked, GetChecked,
-- Enable, Disable, .label).
local TOGGLE_W, TOGGLE_H, KNOB_PAD, TOGGLE_ANIM = 40, 20, 2, 0.075
local KNOB_SIZE = TOGGLE_H - 2 * KNOB_PAD
local TRACK_OFF = { 0.267, 0.267, 0.267, 0.65 }
local TRACK_ON_ALPHA = 0.75
local KNOB_OFF = { 1, 1, 1, 0.5 }
local KNOB_ON = { 1, 1, 1, 1 }
local CIRCLE_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local function Masked(parent, layer, w, h, left, right)
	local t = parent:CreateTexture(nil, layer)
	t:SetSize(w, h)
	t:SetColorTexture(1, 1, 1, 1)
	local mask = parent:CreateMaskTexture()
	mask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetTexCoord(left, right, 0, 1)
	mask:SetAllPoints(t)
	t:AddMaskTexture(mask)
	return t
end

-- A pill-shaped shape; returns a function that colours it.
local function Pill(parent, layer, w, h)
	if EllesmereUI and EllesmereUI.SetPillArt then
		local t = parent:CreateTexture(nil, layer)
		t:SetAllPoints(parent)
		if pcall(EllesmereUI.SetPillArt, t, h) then
			return function(r, g, b, a) t:SetVertexColor(r, g, b, a) end
		end
		t:Hide()
	end
	-- Two half circles and a rectangle, with no overlap, so a see-through colour stays even.
	local half = h / 2
	local leftCap = Masked(parent, layer, half, h, 0, 0.5)
	leftCap:SetPoint("LEFT")
	local rightCap = Masked(parent, layer, half, h, 0.5, 1)
	rightCap:SetPoint("RIGHT")
	local middle = parent:CreateTexture(nil, layer)
	middle:SetColorTexture(1, 1, 1, 1)
	middle:SetPoint("TOPLEFT", half, 0)
	middle:SetPoint("BOTTOMRIGHT", -half, 0)
	return function(r, g, b, a)
		for _, t in ipairs({ leftCap, rightCap, middle }) do t:SetVertexColor(r, g, b, a) end
	end
end

local function Circle(parent, layer, d)
	if EllesmereUI and EllesmereUI.SetCircleArt then
		local t = parent:CreateTexture(nil, layer)
		t:SetSize(d, d)
		if pcall(EllesmereUI.SetCircleArt, t, d) then return t end
		t:Hide()
	end
	return Masked(parent, layer, d, d, 0, 1)
end

local function Lerp(a, b, p) return a + (b - a) * p end

function eui.Check(parent, labelText, onClick)
	local t = CreateFrame("Button", nil, parent)
	t:SetSize(420, 26)
	t.label = eui.Text(t, 14)
	t.label:SetPoint("LEFT", 4, 0)
	t.label:SetText(labelText)
	Fill(t, "HIGHLIGHT", 1, 1, 1, 0.04):SetAllPoints()

	local switch = CreateFrame("Frame", nil, t)
	switch:SetSize(TOGGLE_W, TOGGLE_H)
	switch:SetPoint("RIGHT", -4, 0)
	switch:EnableMouse(false)
	local paintTrack = Pill(switch, "BACKGROUND", TOGGLE_W, TOGGLE_H)
	local knob = Circle(switch, "ARTWORK", KNOB_SIZE)

	local progress, target = 0, 0
	local function Paint()
		local dim = t:IsEnabled() and 1 or 0.35
		local r, g, b = unpack(eui.accent)
		paintTrack(Lerp(TRACK_OFF[1], r, progress), Lerp(TRACK_OFF[2], g, progress), Lerp(TRACK_OFF[3], b, progress),
			Lerp(TRACK_OFF[4], TRACK_ON_ALPHA, progress) * dim)
		knob:SetVertexColor(Lerp(KNOB_OFF[1], KNOB_ON[1], progress), Lerp(KNOB_OFF[2], KNOB_ON[2], progress),
			Lerp(KNOB_OFF[3], KNOB_ON[3], progress), Lerp(KNOB_OFF[4], KNOB_ON[4], progress) * dim)
		knob:ClearAllPoints()
		knob:SetPoint("TOPLEFT", switch, "TOPLEFT", floor(Lerp(KNOB_PAD, TOGGLE_W - KNOB_PAD - KNOB_SIZE, progress) + 0.5), -KNOB_PAD)
	end
	local function Animate(self, elapsed)
		local step = elapsed / TOGGLE_ANIM
		progress = target > progress and math.min(target, progress + step) or math.max(target, progress - step)
		Paint()
		if progress == target then self:SetScript("OnUpdate", nil) end
	end

	function t:SetChecked(on)
		self.checked = on and true or false
		target = self.checked and 1 or 0
		progress = target
		self:SetScript("OnUpdate", nil)
		Paint()
	end
	function t:GetChecked() return self.checked end
	t:HookScript("OnEnable", Paint)
	t:HookScript("OnDisable", Paint)
	t:SetScript("OnClick", function(self)
		self.checked = not self.checked
		target = self.checked and 1 or 0
		self:SetScript("OnUpdate", Animate)
		onClick(self)
	end)
	Paint()
	return t
end

-- a thin track with an accent fill and a square thumb
function eui.Slider(parent, w, min, max, step, onChange)
	local s = CreateFrame("Slider", nil, parent)
	s:SetSize(w, 14)
	s:SetOrientation("HORIZONTAL")
	s:SetMinMaxValues(min, max)
	s:SetValueStep(step)
	s:SetObeyStepOnDrag(true)
	local track = Fill(s, "BACKGROUND", 1, 1, 1, 0.1)
	track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(4)
	local thumb = s:CreateTexture(nil, "OVERLAY")
	thumb:SetColorTexture(eui.accent[1], eui.accent[2], eui.accent[3], 1)
	thumb:SetSize(8, 14)
	s:SetThumbTexture(thumb)
	s:SetScript("OnValueChanged", function(self, value, userInput)
		if userInput then onChange(value) end
	end)
	return s
end

function eui.Panel(frame, alpha)
	Fill(frame, "BACKGROUND", LOOK.bg[1] * 0.8, LOOK.bg[2] * 0.8, LOOK.bg[3] * 0.8, alpha or 0.98):SetAllPoints()
	Outline(frame, LOOK.edge)
end

function eui.RowHighlight(row) Fill(row, "HIGHLIGHT", 1, 1, 1, 0.06):SetAllPoints() end

function eui.SelectedMark(row)
	local bar = Fill(row, "ARTWORK", eui.accent[1], eui.accent[2], eui.accent[3], 1)
	bar:SetPoint("TOPLEFT"); bar:SetPoint("BOTTOMLEFT"); bar:SetWidth(2)
	return bar
end

-- mouse wheel scrolling with a slim bar on the right
function eui.Scroll(panel)
	local scroll = CreateFrame("ScrollFrame", nil, panel)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(10, 10)
	scroll:SetScrollChild(content)
	local thumb = Fill(panel, "ARTWORK", 1, 1, 1, 0.2)
	thumb:SetWidth(3)
	local function UpdateThumb()
		local range, h = scroll:GetVerticalScrollRange(), scroll:GetHeight()
		if range <= 0 or h <= 0 then thumb:Hide() return end
		local th = math.max(24, h * h / (h + range))
		thumb:ClearAllPoints()
		thumb:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 12, -(h - th) * scroll:GetVerticalScroll() / range)
		thumb:SetHeight(th)
		thumb:Show()
	end
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = self:GetVerticalScrollRange()
		self:SetVerticalScroll(math.max(0, math.min(range, self:GetVerticalScroll() - delta * 40)))
	end)
	scroll:SetScript("OnVerticalScroll", UpdateThumb)
	scroll:SetScript("OnScrollRangeChanged", UpdateThumb)
	return scroll, content
end

function eui.Heading(parent, text)
	local fs = eui.Text(parent, 15)
	fs:SetTextColor(unpack(eui.accent))
	fs:SetText(text)
	return fs
end

function eui.Tab(parent, text)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(140, 26)
	Fill(b, "HIGHLIGHT", 1, 1, 1, 0.05):SetAllPoints()
	local tint = Fill(b, "BORDER", eui.accent[1], eui.accent[2], eui.accent[3], 0.14)
	tint:SetAllPoints()
	local bar = Fill(b, "ARTWORK", eui.accent[1], eui.accent[2], eui.accent[3], 1)
	bar:SetPoint("TOPLEFT"); bar:SetPoint("BOTTOMLEFT"); bar:SetWidth(2)
	local label = eui.Text(b, 12)
	label:SetPoint("LEFT", 12, 0)
	label:SetText(text)
	function b:SetSelected(on) tint:SetShown(on); bar:SetShown(on) end
	return b
end

function eui.Divider(parent)
	return Fill(parent, "ARTWORK", 1, 1, 1, LOOK.line)
end

-- Unit frames: flat bars, 1px hairlines and EllesmereUI's font. The threat and debuff
-- borders keep their colours; only their art changes.
local FLAT = "Interface\\Buttons\\WHITE8X8"
local HAIRLINE = { bgFile = FLAT, edgeFile = FLAT, edgeSize = 1, insets = { left = 0, right = 0, top = 0, bottom = 0 } }

local function EuiFontString(fs, size)
	fs:SetFont(EuiFont(), size, "")
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 0.8)
end

-- The caption bar's close button becomes the same dim "×" as the settings window's.
local function FlatCloseButton(close)
	for _, state in ipairs({ "Normal", "Pushed", "Highlight", "Disabled" }) do
		local clear = close["Clear" .. state .. "Texture"]
		if clear then clear(close) else close["Set" .. state .. "Texture"](close, "") end
	end
	close:SetSize(24, 24)
	local x = eui.Text(close, 16, LOOK.dim)
	x:SetPoint("CENTER", 0, 1)
	x:SetText("×")
	close:HookScript("OnEnter", function() x:SetTextColor(1, 1, 1, 1) end)
	close:HookScript("OnLeave", function() x:SetTextColor(1, 1, 1, LOOK.dim) end)
end

function eui.UnitFrame(uf)
	Backdrop(uf.CaptionBar, HAIRLINE, LOOK.bg[1], LOOK.bg[2], LOOK.bg[3], 0.95)
	uf.CaptionBar:SetBackdropBorderColor(1, 1, 1, LOOK.edge)
	EuiFontString(uf.CaptionBar.Caption, 12)
	uf.CaptionBar.Caption:SetTextColor(unpack(eui.accent))
	FlatCloseButton(uf.CaptionBar.CloseButton)
end

eui.ThreatOutset = 2 -- the flat 2px line sits exactly outside the row

function eui.UnitButton(button)
	Backdrop(button, HAIRLINE, 0, 0, 0, 0.5)
	button:SetBackdropBorderColor(1, 1, 1, LOOK.edge)
	button.HealthBar:SetStatusBarTexture(FLAT)
	button.PredictBar:SetStatusBarTexture(FLAT)
	button.ManaBar:SetStatusBarTexture(FLAT)
	EuiFontString(button.HealthBar.name, 10)
	EuiFontString(button.HealthBar.HPText, 10)
	Backdrop(button.AggroBar, { edgeFile = FLAT, edgeSize = 2 }, 0, 0, 0, 0)
	Backdrop(button.CurseBar, { edgeFile = FLAT, edgeSize = 2 }, 0, 0, 0, 0)
end

-- cropped icon edges and a hairline border
function eui.HealButton(button)
	button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	Outline(button, LOOK.edge)
	Backdrop(button.CurseBar, { edgeFile = FLAT, edgeSize = 2 }, 0, 0, 0, 0)
end

for _, kit in pairs(KITS) do
	kit.Dropdown = function(...) return MakeDropdown(kit, ...) end
end

local function StyleByKey(key)
	for _, s in ipairs(STYLES) do if s.key == key then return s end end
	return STYLES[1]
end

ns.STYLES = STYLES
ns.StyleByKey = StyleByKey
-- With EllesmereUI installed, the flat look uses EllesmereUI's current accent colour.
ns.UseStyle = function(key)
	ns.UI = KITS[StyleByKey(key).key]
	local accent = _G.ELLESMERE_GREEN
	if type(accent) == "table" and type(accent.r) == "number" then eui.accent = { accent.r, accent.g, accent.b } end
end
ns.AddTooltip = AddTooltip
ns.LOOK = LOOK
ns.UseStyle("forever")   -- until the saved choice loads
