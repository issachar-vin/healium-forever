-- Smoke test: loads the addon against a fake WoW API, fires its events, runs its
-- slash commands in and out of combat, and calls every script handler it set, to
-- catch Lua runtime errors in our code. It can't check how anything looks, nor that
-- the real game behaves as faked (secure frames, secret values, Aura Containers).
--
-- Usage: luajit tests/smoke.lua addon/HealiumForever.toc [style]   (VERBOSE=1 prints chat)
-- style is a saved UI style (forever, eui, classic, blizzard), as if picked before a reload.
--
-- Unknown Blizzard globals resolve to a permissive stub, so the fake stays small. Globals
-- named Healium_* are strict: reading one that was never defined is an error, which
-- catches typos in our own code.

local tocFile, style = arg[1], arg[2]
local VERBOSE = os.getenv("VERBOSE")
local addonDir = tocFile:match("^(.*)/[^/]+$") or "."

---------------------------------------------------------------- permissive stub
local Stub
Stub = setmetatable({}, {
	__index = function() return Stub end,
	__call = function() return nil end,
})

-- Globals that start out nil in the game: libraries check for an existing copy, and
-- the addon checks for optional addons.
local NIL_GLOBALS = { LibStub = true, EllesmereUI = true, ELLESMERE_GREEN = true, AddonCompartmentFrame = true }

setmetatable(_G, { __index = function(_, key)
	if NIL_GLOBALS[key] then return nil end
	if type(key) == "string" and key:match("^Healium_") then
		error("read of undefined global " .. key, 2)
	end
	-- the dropdown library's state globals start out nil
	if type(key) == "string" and key:match("^LIB_UIDROPDOWNMENU_") then return nil end
	return Stub
end })

---------------------------------------------------------------- fake widgets
local objects = {}
local inCombat = false

local NUMERIC = {
	GetWidth = 120, GetHeight = 28, GetFrameLevel = 1, GetEffectiveScale = 1, GetScale = 1,
	GetVerticalScroll = 0, GetVerticalScrollRange = 100, GetNumPoints = 1, GetAlpha = 1,
	GetLeft = 0, GetRight = 120, GetTop = 28, GetBottom = 0, GetStringHeight = 12,
}

local NewObject

local function FireScript(obj, script, ...)
	local handlers = obj._scripts[script]
	if not handlers then return end
	for _, fn in ipairs(handlers) do fn(obj, ...) end
end

local methods = {
	SetScript = function(self, script, fn) self._scripts[script] = fn and { fn } or nil end,
	HookScript = function(self, script, fn)
		self._scripts[script] = self._scripts[script] or {}
		table.insert(self._scripts[script], fn)
	end,
	GetScript = function(self, script) return self._scripts[script] and self._scripts[script][1] end,
	HasScript = function() return true end,
	Show = function(self)
		if self._shown then return end
		self._shown = true
		FireScript(self, "OnShow")
	end,
	Hide = function(self)
		if not self._shown then return end
		self._shown = false
		FireScript(self, "OnHide")
	end,
	SetShown = function(self, shown) if shown then self:Show() else self:Hide() end end,
	IsShown = function(self) return self._shown end,
	IsVisible = function(self) return self._shown end,
	Enable = function(self) self._enabled = true end,
	Disable = function(self) self._enabled = false end,
	IsEnabled = function(self) return self._enabled end,
	SetText = function(self, text) self._text = text end,
	SetFormattedText = function(self, fmt, ...) self._text = string.format(fmt, ...) end,
	GetText = function(self) return self._text end,
	SetFontString = function(self, fs) self._fs = fs end,
	GetFontString = function(self) return self._fs end,
	GetName = function(self) return self._name end,
	GetParent = function(self) return self._parent end,
	SetParent = function(self, parent) self._parent = parent end,
	GetObjectType = function(self) return self._kind end,
	IsObjectType = function(self, kind) return self._kind == kind end,
	GetPoint = function() return "CENTER", nil, "CENTER", 0, 0 end,
	GetCenter = function() return 100, 100 end,
	SetSize = function(self, w, h) self._w, self._h = w, h end,
	SetWidth = function(self, w) self._w = w end,
	SetHeight = function(self, h) self._h = h end,
	GetWidth = function(self) return self._w or NUMERIC.GetWidth end,
	GetHeight = function(self) return self._h or NUMERIC.GetHeight end,
	GetSize = function(self) return self:GetWidth(), self:GetHeight() end,
	SetAttribute = function(self, name, value)
		self._attributes[name] = value
		FireScript(self, "OnAttributeChanged", name, value)
	end,
	GetAttribute = function(self, name) return self._attributes[name] end,
	SetChecked = function(self, checked) self._checked = checked end,
	GetChecked = function(self) return self._checked end,
	SetAlpha = function(self, alpha) self._alpha = alpha end,
	SetStatusBarColor = function(self, ...) self._color = { ... } end,
	SetColorTexture = function(self, ...) self._color = { ... } end,
	GetAlpha = function(self) return self._alpha or 1 end,
	SetValue = function(self, value)
		if self._value == value then return end
		self._value = value
		FireScript(self, "OnValueChanged", value)
	end,
	GetValue = function(self) return self._value or 0 end,
	SetMinMaxValues = function(self, min, max) self._min, self._max = min, max end,
	GetMinMaxValues = function(self) return self._min or 0, self._max or 100 end,
	SetValueStep = function(self, step) self._step = step end,
	GetValueStep = function(self) return self._step or 1 end,
	GetStatusBarTexture = function(self)
		self._fill = self._fill or NewObject("Texture", nil, self)
		return self._fill
	end,
	GetChildren = function(self) return unpack(self._children) end,
	GetRegions = function() end,
	RegisterEvent = function(self, event) self._events[event] = true end,
	UnregisterEvent = function(self, event) self._events[event] = nil end,
	IsEventRegistered = function(self, event) return self._events[event] or false end,
	AddMessage = function(_, msg) if VERBOSE then print("  [chat] " .. tostring(msg)) end end,
	GetID = function() return 1 end,
	GetTexture = function() return "Interface\\Icons\\INV_Misc_QuestionMark" end,
	HasFocus = function() return false end,
	IsMouseOver = function() return false end,
	GetStringWidth = function() return 50 end,
	GetNumLines = function() return 1 end,
}

local VERB_PREFIXES = {
	"Set", "Enable", "Disable", "Register", "Unregister", "Clear", "Add", "Remove", "Start",
	"Stop", "Raise", "Lower", "Lock", "Unlock", "Play", "Apply", "Reset", "Refresh", "Update",
	"Show", "Hide", "Toggle", "Click", "Lock", "Adjust", "Insert", "Scroll",
}

-- Any other widget method is a no-op, except that Create* methods return a new
-- widget and Get*/Is*/Has* return nil (or a plausible number, see NUMERIC).
local function MissingMethod(obj, key)
	if NUMERIC[key] then return function() return NUMERIC[key] end end
	if type(key) ~= "string" or not key:match("^%u") then return nil end
	if key:match("^Create") then
		local kind = key:gsub("^Create", "")
		return function(self) return NewObject(kind, nil, self) end
	end
	if key:match("^Get") or key:match("^Is") or key:match("^Has") then
		return function() return nil end
	end
	for _, prefix in ipairs(VERB_PREFIXES) do
		if key:sub(1, #prefix) == prefix then return function() end end
	end
	return nil -- a parentKey field the addon hasn't set
end

local objectMeta = { __index = function(obj, key) return methods[key] or MissingMethod(obj, key) end }

NewObject = function(kind, name, parent)
	local obj = setmetatable({
		_kind = kind, _name = name, _parent = parent, _scripts = {}, _events = {},
		_attributes = {}, _children = {}, _shown = true, _enabled = true, _text = "",
	}, objectMeta)
	if parent and parent._children then table.insert(parent._children, obj) end
	table.insert(objects, obj)
	return obj
end

local function Child(parent, key, kind)
	local child = NewObject(kind, nil, parent)
	parent[key] = child
	return child
end

local function SetHandlers(obj, handlers)
	for script, fn in pairs(handlers) do obj._scripts[script] = { fn } end
end

---------------------------------------------------------------- templates
-- Each builder reproduces the parentKey children and scripts of the matching XML
-- template, then runs its OnLoad, in the same order the game does.
local templates = {}

templates.HealiumUnitFrameTemplate = function(f)
	local bar = Child(f, "CaptionBar", "Frame")
	Child(bar, "Caption", "FontString")
	Child(bar, "CloseButton", "Button")
	SetHandlers(f, {
		OnShow = function(self) HealiumUnitFrames_ShowHideFrame(self, true) end,
		OnHide = function(self) HealiumUnitFrames_ShowHideFrame(self, false) end,
	})
	SetHandlers(bar, {
		OnEnter = function(self) HealiumUnitFrames_OnEnter(self) end,
		OnLeave = function(self) HealiumUnitFrames_OnLeave(self) end,
		OnMouseDown = function(self, button) HealiumUnitFrames_OnMouseDown(self:GetParent(), button) end,
		OnMouseUp = function(self, button) HealiumUnitFrames_OnMouseUp(self:GetParent(), button) end,
	})
end

templates.HealiumUnitFrames_ButtonTemplate = function(f)
	f._attributes.type1 = "target"
	local health = Child(f, "HealthBar", "StatusBar")
	Child(health, "name", "FontString")
	Child(health, "HPText", "FontString")
	Child(health, "RoleIcon", "Texture")
	Child(health, "raidTargetIcon", "Texture")
	local clip = Child(f, "PredictionClipFrame", "Frame")
	f.PredictBar = Child(clip, "PredictBar", "StatusBar")
	local mana = Child(f, "ManaBar", "StatusBar")
	Child(mana, "Background", "Texture")
	Healium_ManaStatusBar_OnLoad(mana)
	Child(f, "CurseBar", "Frame")
	Child(f, "AggroBar", "Frame")
	SetHandlers(f, {
		OnShow = function(self) HealiumUnitFrames_Button_OnShow(self) end,
		OnHide = function(self) HealiumUnitFrames_Button_OnHide(self) end,
		OnAttributeChanged = function(self, name, value) HealiumUnitFrames_Button_OnAttributeChanged(self, name, value) end,
		OnMouseDown = function(self, button) HealiumUnitFrames_Button_OnMouseDown(self, button) end,
		OnMouseUp = function(self, button) HealiumUnitFrames_Button_OnMouseUp(self, button) end,
	})
	HealiumUnitFrames_Button_OnLoad(f)
end

templates.HealiumHealButtonTemplate = function(f)
	Child(f, "icon", "Texture")
	Child(f, "cooldown", "Cooldown")
	Child(f, "CurseBar", "Frame")
	f._attributes.type = "spell"
	SetHandlers(f, {
		OnEnter = Healium_HealButton_OnEnter,
		OnEvent = Healium_HealButton_OnEvent,
		OnLeave = Healium_HealButton_OnLeave,
		OnUpdate = Healium_HealButton_OnUpdate,
		OnReceiveDrag = Healium_HealButton_OnReceiveDrag,
		OnDragStart = Healium_HealButton_OnDragStart,
	})
	Healium_HealButton_OnLoad(f)
end

-- Secure group headers spawn one unit button the first time they are shown, so the
-- group frames' code paths run too.
local function GroupHeader(f)
	f:HookScript("OnShow", function(self)
		if self._spawned then return end
		self._spawned = true
		local child = CreateFrame("Button", self._name .. "UnitButton1", self, self:GetAttribute("template"))
		child:SetAttribute("unit", "party1")
	end)
end
templates.SecureGroupHeaderTemplate = GroupHeader
templates.SecureGroupPetHeaderTemplate = GroupHeader

templates.UIPanelButtonTemplate = function(f) f._fs = NewObject("FontString", nil, f) end
templates.UICheckButtonTemplate = function(f) f.Text = NewObject("FontString", nil, f) end
templates.BasicFrameTemplateWithInset = function(f) f.TitleText = NewObject("FontString", nil, f) end
templates.ButtonFrameTemplate = function(f) f.TitleContainer = { TitleText = NewObject("FontString", nil, f) } end

-- Aura Containers call initializeFrame for every slot and group frame they create.
local auraMethods = {
	SetAuraGroupCandidateFilters = function(self, key, filters) self._filters[key] = filters end,
	SetAuraSlotCandidateFilters = function(self, key, filters) self._filters[key] = filters end,
	SetAuraGroupEnabled = function(self, key, enabled) self._enabled[key] = enabled end,
	AddAuraGroup = function(self, key, filter, options)
		self._filters[key] = options and options.candidateFilters
		local button = NewObject("Button", nil, self)
		if options and options.initializeFrame then options.initializeFrame(button) end
		return button
	end,
	AddAuraSlot = function(self, key, filter, options)
		self._filters[key] = options and options.candidateFilters
		local button = NewObject("Button", nil, self)
		if options and options.initializeFrame then options.initializeFrame(button) end
		return button
	end,
}
templates.CustomAuraContainerTemplate = function(f)
	f._filters, f._enabled = {}, {}
	for name, fn in pairs(auraMethods) do f[name] = fn end
end

function CreateFrame(kind, name, parent, template)
	if type(name) == "string" and name:find("%$parent") then
		name = name:gsub("%$parent", parent and parent._name or "")
	end
	if name == "" then name = nil end
	local f = NewObject(kind, name, parent)
	if name then rawset(_G, name, f) end
	for t in tostring(template or ""):gmatch("[^,%s]+") do
		if templates[t] then templates[t](f) end
	end
	return f
end

---------------------------------------------------------------- game API
UIParent = NewObject("Frame", "UIParent")
Minimap = NewObject("Frame", "Minimap")
DEFAULT_CHAT_FRAME = NewObject("Frame", "ChatFrame1")
GameTooltip = NewObject("GameTooltip", "GameTooltip")
WorldFrame = NewObject("Frame", "WorldFrame")

function GetBuildInfo() return "1.60.1", "70755", "Nov 1 2026", 16001 end
function InCombatLockdown() return inCombat end
local fakeMana, secretMana = 500, false
function issecretvalue(value) return secretMana and value == fakeMana end
function GetTime() return os.clock() end
function GetCursorPosition() return 100, 100 end
local shiftDown = false
function IsShiftKeyDown() return shiftDown end
function IsControlKeyDown() return false end
function IsAltKeyDown() return false end
function IsMouseButtonDown() return false end
function IsInGroup() return true end
function IsInRaid() return false end
function IsInInstance() return false, "none" end
function GetNumGroupMembers() return 2 end
function UnitClass() return "Priest", "PRIEST" end
function UnitRace() return "Human", "Human" end
function UnitName(unit) return unit == "player" and "Tester" or "Partner" end
function UnitExists() return true end
function UnitIsDeadOrGhost() return false end
function UnitHealth() return 800 end
function UnitHealthMax() return 1000 end
function UnitHealthPercent() return 80 end
function UnitGetIncomingHeals() return 0 end
function UnitGetTotalAbsorbs() return 120 end
function UnitPower() return fakeMana end
function UnitPowerMax() return 1000 end
function UnitPowerPercent() return 50 end
function UnitPowerType() return 0, "MANA" end
function UnitThreatSituation() return 0 end
function UnitGroupRolesAssigned() return "NONE" end
function GetRaidTargetIndex() return nil end
function GetMacroSpell() return nil end
function GetMacroInfo() return "Macro", 1, "" end
function GetCursorInfo() return nil end
function ClearCursor() end
function RegisterUnitWatch() end
function UnregisterUnitWatch() end
function SecureButton_GetUnit(f) return f:GetAttribute("unit") end
function hooksecurefunc(a, b, c)
	local tbl, name, fn = a, b, c
	if type(a) == "string" then tbl, name, fn = _G, a, b end
	local original = rawget(tbl, name) or tbl[name]
	tbl[name] = function(...)
		local results = { original(...) }
		fn(...)
		return unpack(results)
	end
end
function Mixin(obj, ...)
	for i = 1, select("#", ...) do
		for k, v in pairs(select(i, ...) or {}) do obj[k] = v end
	end
	return obj
end
function CreateColor(r, g, b, a) return { r = r, g = g, b = b, a = a } end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
strupper, strlower, format, tinsert = string.upper, string.lower, string.format, table.insert
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
table.wipe = wipe
function securecallfunction(fn, ...) return fn(...) end
function securecall(fn, ...)
	if type(fn) == "string" then fn = _G[fn] end
	return fn(...)
end
function cos(deg) return math.cos(math.rad(deg)) end
function sin(deg) return math.sin(math.rad(deg)) end
date = os.date
floor, ceil, abs, max, min = math.floor, math.ceil, math.abs, math.max, math.min

RAID_CLASS_COLORS = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1 } end })
PowerBarColor = { MANA = { r = 0, g = 0, b = 1 } }
UISpecialFrames, StaticPopupDialogs, SlashCmdList = {}, {}, {}
BackdropTemplateMixin = {}

Enum = setmetatable({
	PowerType = { Mana = 0 },
	SpellBookSpellBank = { Player = 0 },
	SpellBookItemType = { Spell = 1, FutureSpell = 2 },
}, { __index = function() return Stub end })

-- The spellbook holds Power Word: Shield (two ranks) and Lesser Heal, so the spell
-- catalogue, ranks and the PW:S-specific code all run.
local spellNames = { [17] = "Power Word: Shield", [2050] = "Lesser Heal", [6788] = "Weakened Soul" }
local spellbook = {
	{ name = "Power Word: Shield", rank = "Rank 1", spellID = 17 },
	{ name = "Power Word: Shield", rank = "Rank 2", spellID = 592 },
	{ name = "Lesser Heal", rank = "", spellID = 2050 },
}
C_Spell = setmetatable({
	GetSpellName = function(id) return spellNames[id] or ("Spell " .. tostring(id)) end,
	GetSpellTexture = function() return 135940 end,
	GetSpellInfo = function(name) return { spellID = 17, name = name } end,
	GetSpellSubtext = function() return nil end,
	IsSpellUsable = function() return true, false end,
	IsSpellInRange = function() return true end,
	SpellHasRange = function() return true end,
	IsSpellPassive = function() return false end,
	GetSpellCooldownDuration = function() return nil end,
	GetSpellPowerCost = function() return { { cost = 100 } } end,
}, { __index = function() return Stub end })
C_SpellBook = setmetatable({
	GetNumSpellBookSkillLines = function() return 1 end,
	GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #spellbook } end,
	GetSpellBookItemName = function(i)
		local entry = spellbook[i]
		if entry then return entry.name, entry.rank end
	end,
	GetSpellBookItemInfo = function(i)
		local entry = spellbook[i]
		if entry then return { itemType = Enum.SpellBookItemType.Spell, spellID = entry.spellID } end
	end,
}, { __index = function() return Stub end })
C_AddOns = setmetatable({
	GetAddOnEnableState = function() return 0 end,
	IsAddOnLoaded = function() return false end,
}, { __index = function() return Stub end })
C_XMLUtil = { GetTemplateInfo = function() return {} end }
C_Secrets = { ShouldAurasBeSecret = function() return false end }
C_SpecializationInfo = setmetatable({ GetActiveSpecGroup = function() return 1 end },
	{ __index = function() return Stub end })

local timers = {}
C_Timer = setmetatable({
	After = function(_, fn) table.insert(timers, fn) end,
	NewTicker = function(_, fn) table.insert(timers, fn); return { Cancel = function() end } end,
}, { __index = function() return Stub end })

Settings = setmetatable({
	RegisterCanvasLayoutCategory = function(panel, name) return { ID = name, GetID = function() return name end }, {} end,
	RegisterCanvasLayoutSubcategory = function(_, panel, name) return { ID = name }, {} end,
	RegisterAddOnCategory = function() end,
	OpenToCategory = function() end,
}, { __index = function() return Stub end })

local sentChat = {}
C_ChatInfo = setmetatable({
	SendChatMessage = function(text, channel) table.insert(sentChat, channel .. ": " .. text) end,
}, { __index = function() return Stub end })

-- UIDropDownMenu.lua is Blizzard's dropdown code, vendored unchanged, and needs its
-- XML templates. The smoke test fakes its API instead, still running the addon's own
-- initialize functions for both menu levels.
local SKIP_FILES = { ["UIDropDownMenu.lua"] = true }
local menuButtons = {}
function Lib_UIDropDownMenu_Initialize(frame, initFunction, displayMode, level)
	frame.initialize = initFunction
	initFunction(frame, level or 1)
end
function Lib_UIDropDownMenu_CreateInfo() return {} end
function Lib_UIDropDownMenu_AddButton(info, level) table.insert(menuButtons, info) end
local function OpenMenu(menu, level, value)
	LIB_UIDROPDOWNMENU_MENU_VALUE = value
	local first = #menuButtons + 1
	menu.initialize(menu, level)
	local last = #menuButtons
	if level >= 3 then return end
	for i = first, last do
		local info = menuButtons[i]
		if info.hasArrow and info.value ~= nil then OpenMenu(menu, level + 1, info.value) end
	end
end
function Lib_ToggleDropDownMenu(level, value, menu)
	if menu and menu.initialize then OpenMenu(menu, level or 1, value) end
end
function Lib_CloseDropDownMenus() end

---------------------------------------------------------------- load the addon
local files = {}
for line in io.lines(tocFile) do
	line = line:gsub("\r$", "")
	if line:match("^[^#].*%.lua$") and not SKIP_FILES[line] then table.insert(files, line) end
end

local ok, err = xpcall(function()
	-- Every file gets the addon's name and one shared namespace table, as in the game.
	local ns = {}
	for _, file in ipairs(files) do
		local chunk = assert(loadfile(addonDir .. "/" .. file))
		chunk("HealiumForever", ns)
	end

	-- SavedVariables load between the addon's files and ADDON_LOADED.
	if style then
		HealiumGlobal = { UIStyle = style }
	end

	-- Healium.xml: the event frame.
	local eventFrame = CreateFrame("Frame", "HealiumEventFrame", UIParent)
	SetHandlers(eventFrame, { OnEvent = Healium_OnEvent })
	Healium_OnLoad(eventFrame)

	local function Fire(event, ...) Healium_OnEvent(eventFrame, event, ...) end
	local function Events()
		Fire("ADDON_LOADED", "SomeOtherAddon")
		Fire("PLAYER_ENTERING_WORLD")
		Fire("SPELLS_CHANGED")
		Fire("GROUP_ROSTER_UPDATE")
		Fire("UNIT_HEALTH", "player")
		Fire("UNIT_MAXHEALTH", "party1")
		Fire("UNIT_HEAL_PREDICTION", "player")
		Fire("UNIT_POWER_UPDATE", "player", "MANA")
		Fire("UNIT_DISPLAYPOWER", "player")
		Fire("UNIT_THREAT_SITUATION_UPDATE", "player")
		Fire("UNIT_NAME_UPDATE", "player")
		Fire("RAID_TARGET_UPDATE")
		Fire("PLAYER_TARGET_CHANGED")
		Fire("PLAYER_FOCUS_CHANGED")
		Fire("SPELL_UPDATE_COOLDOWN")
		Fire("UNIT_SPELLCAST_SENT", "player", "Lesser Heal")
		Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Lesser Heal")
		Fire("PLAYER_TALENT_UPDATE")
	end

	-- Other frames (the libraries') get the events they registered for.
	local function Broadcast(event, ...)
		for i = 1, #objects do
			local obj = objects[i]
			if obj ~= eventFrame and obj._events[event] then FireScript(obj, "OnEvent", event, ...) end
		end
	end

	Fire("ADDON_LOADED", "HealiumForever")
	Fire("PLAYER_LOGIN")
	Broadcast("PLAYER_LOGIN")
	Events()

	local slash = {
		"", "config", "show", "show party", "show me", "show 3", "show target", "toggle", "toggle",
		"friends add Partner", "friends show", "friends remove Partner", "friends clear",
		"probe", "probe chat", "probe aura", "probe aura", "probe debuffs", "probe clear", "nonsense",
	}
	for _, cmd in ipairs(slash) do SlashCmdList.HEALIUM(cmd) end

	-- Bar layout: the defaults reproduce Healium's original geometry exactly, the other
	-- layouts size as designed, and the secure button only resizes out of combat.
	local unit = rawget(_G, "HealiumTargetFrame_Header")
	local function Size(widget) return widget:GetWidth() .. "x" .. widget:GetHeight() end
	local function Expect(what, actual, wanted)
		assert(actual == wanted, what .. ": expected " .. wanted .. ", got " .. actual)
	end
	Healium_UpdateBarLayout()
	Expect("default frame", Size(unit), "120x28")
	Expect("default health bar", Size(unit.HealthBar), "111x24")
	Expect("default mana bar", Size(unit.ManaBar), "5x24")
	Expect("default debuff border", Size(unit.CurseBar), "124x32")
	local outset = 2 * (style == "eui" and 2 or 4)
	Expect("threat border around the row", Size(unit.AggroBar), (120 + outset) .. "x" .. (28 + outset))

	Healium.ShowMana = false
	Healium_UpdateBarLayout()
	Expect("health bar without mana", Size(unit.HealthBar), "116x24")
	Healium.ShowMana = true

	Healium.ManaBarOrientation, Healium.HealthBarWidth, Healium.HealthBarHeight, Healium.ManaBarThickness = "HORIZONTAL", 150, 30, 8
	Healium_UpdateBarLayout()
	Expect("horizontal frame", Size(unit), "154x43")
	Expect("horizontal health bar", Size(unit.HealthBar), "150x30")
	Expect("horizontal mana bar", Size(unit.ManaBar), "150x8")
	Expect("caption bar", tostring(rawget(_G, "HealiumTargetFrame"):GetWidth()), "154")

	Healium.HealthBarHeight = 10
	Healium_UpdateBarLayout()
	Expect("short bars keep the button-height row", Size(unit), "154x28")

	inCombat = true
	Healium.HealthBarWidth = 200
	Healium_UpdateBarLayout()
	Expect("secure button waits for combat to end", Size(unit), "154x28")
	Expect("bars resize in combat", Size(unit.HealthBar), "200x10")
	inCombat = false
	Fire("PLAYER_REGEN_ENABLED")
	Expect("secure button after combat", Size(unit), "204x28")

	Healium.ManaBarOrientation, Healium.HealthBarWidth, Healium.HealthBarHeight, Healium.ManaBarThickness = "VERTICAL", 111, 24, 5
	Healium_UpdateBarLayout()

	-- Weakened Soul: PW:S stays in the buff row; Weakened Soul is its own aura group,
	-- matching nothing while the setting is off.
	local profile = Healium_GetProfile()
	Healium_SetProfileSpell(profile, 1, "Power Word: Shield", 1, 135940, nil)
	Healium.ShowBuffs, Healium.ShowWeakenedSoul = true, true
	Healium_RefreshAuraContainers()
	local filters = unit.BuffAuraContainer._filters
	assert(filters.HealiumPlayerBuffs.includeSpellIDs[17], "PW:S stays in the buff row")
	assert(filters.HealiumPlayerBuffs.includeSpellIDs[1240848], "Prayer of Mending buff in the buff row")
	assert(filters.HealiumWeakenedSoul.isFromPlayerOrPlayerPet, "Weakened Soul group shows player-cast debuffs")
	assert(unit.BuffAuraContainer._enabled.HealiumWeakenedSoul == true, "Weakened Soul group on")
	Healium.ShowWeakenedSoul = false
	Healium_RefreshAuraContainers()
	assert(unit.BuffAuraContainer._enabled.HealiumWeakenedSoul == false, "Weakened Soul group off")
	assert(filters.HealiumPlayerBuffs.includeSpellIDs[17], "PW:S still in the buff row")
	Healium.ShowWeakenedSoul = true

	-- Shields: two bars sized to the health bar, fed the absorb amount.
	assert(#unit.AbsorbBars == 2, "two shield bars")
	Healium_UpdateBarLayout()
	Expect("shield bar size", Size(unit.AbsorbBars[1]), Size(unit.HealthBar))
	Healium_UpdateUnitHealth("target", unit)
	Expect("shield amount", tostring(unit.AbsorbBars[2]:GetValue()), "120")

	-- Colours: a picked colour reaches the bars.
	Healium.Colors.HealthFill = { 1, 0, 0, 1 }
	Healium.Colors.IncomingHeals = { 0, 0, 1, 0.5 }
	Healium_UpdateBarColors()
	Expect("health colour", table.concat(unit.HealthBar._color, ","), "1,0,0,1")
	Expect("incoming heal colour", table.concat(unit.PredictBar._color, ","), "0,0,1,0.5")
	assert(unit.ManaBackground == unit.ManaBar.Background, "the mana colour drives the mana bar's own background")
	Healium.Colors.ManaBackground = { 0, 0, 0, 0.5 }
	Healium_UpdateBarColors()
	Expect("mana background colour", table.concat(unit.ManaBar.Background._color, ","), "0,0,0,0.5")

	-- The role icon sits in front of the name, so the health % no longer gives way to it.
	Healium.ShowPercentage, unit.HasRole = true, true
	Healium_UpdatePercentageVisibility()
	assert(unit.HealthBar.HPText:IsShown(), "health % shows alongside the role icon")
	unit.HasRole = nil

	-- Row spacing reaches the secure group headers.
	Healium.RowSpacing = 6
	Healium_UpdateRowSpacing()
	Expect("row spacing", tostring(rawget(_G, "HealiumPartyFrame_Header"):GetAttribute("yOffset")), "-6")
	Healium.RowSpacing = 0
	Healium_UpdateRowSpacing()

	-- Mana banner with readable mana: hidden above 20%, LOW MANA under 20%, OOM under 10%;
	-- the announce sends the exact copy with the numbers.
	local banner = rawget(_G, "HealiumManaBanner")
	local function Mana(value)
		fakeMana = value
		banner:GetScript("OnEvent")(banner, "UNIT_POWER_UPDATE", "player", "MANA")
		return banner:GetAlpha() .. "/" .. banner.low:GetAlpha() .. "/" .. banner.oom:GetAlpha()
	end
	Expect("banner at 50%", Mana(500), "0/0/0")
	Expect("banner at 15%", Mana(150), "1/1/0")
	Expect("banner at 5%", Mana(50), "1/0/1")
	sentChat = {}
	Healium_AnnounceMana("LOW")
	Healium_AnnounceMana("OOM")
	Expect("low announce", sentChat[1], "INSTANCE_CHAT: Mana getting low 5% | 50 / 1000")
	Expect("oom announce", sentChat[2], "INSTANCE_CHAT: OOM - Don't pull, I need to drink! 5% | 50 / 1000")

	-- Secret mana: the announce drops the numbers, and without the curve API the banner
	-- turns itself off instead of erroring.
	secretMana = true
	sentChat = {}
	Healium_AnnounceMana("OOM")
	Expect("secret oom announce", sentChat[1], "INSTANCE_CHAT: OOM - Don't pull, I need to drink!")
	Mana(50)
	assert(not banner:IsShown(), "banner should turn off when it can't read mana")
	secretMana, fakeMana = false, 500

	-- The minimap button's clicks: menu, toggle frames (shift), settings (right).
	local minimap = rawget(_G, "LibDBIcon10_HealiumForever")
	assert(minimap and minimap:GetParent() == Minimap, "minimap button missing")
	assert(minimap:GetWidth() >= 20, "EllesmereUI only collects buttons at least 20 wide")
	FireScript(minimap, "OnClick", "LeftButton")
	FireScript(minimap, "OnClick", "RightButton")
	shiftDown = true
	FireScript(minimap, "OnClick", "LeftButton")
	shiftDown = false
	FireScript(minimap, "OnEnter")
	FireScript(minimap, "OnLeave")
	for _, show in ipairs({ false, true, true }) do
		Healium.ShowMinimapButton = show
		Healium_UpdateShowMinimapButton()
	end

	inCombat = true
	Events()
	SlashCmdList.HEALIUM("toggle")
	SlashCmdList.HEALIUM("probe")
	inCombat = false
	Fire("PLAYER_REGEN_ENABLED")

	-- Every script handler the addon set, with plausible arguments.
	local args = {
		OnUpdate = { 1 }, OnClick = { "LeftButton", false }, OnMouseDown = { "LeftButton" },
		OnMouseUp = { "LeftButton" }, OnValueChanged = { 1, true }, OnAttributeChanged = { "unit", "player" },
		OnMouseWheel = { -1 }, OnVerticalScroll = { 0 },
	}
	local skip = { OnEvent = true }
	local count = #objects
	for i = 1, count do
		local obj = objects[i]
		-- Copied first: a handler may set new scripts on the same widget.
		local scripts = {}
		for script, handlers in pairs(obj._scripts) do scripts[script] = { unpack(handlers) } end
		for script, handlers in pairs(scripts) do
			if not skip[script] then
				for _, fn in ipairs(handlers) do fn(obj, unpack(args[script] or {})) end
			end
		end
	end

	-- Every dropdown entry the menus built, as if clicked.
	for _, info in ipairs(menuButtons) do
		if type(info.func) == "function" then
			local button = NewObject("Button")
			button._text, button.value, button.arg1, button.arg2 = info.text, info.value, info.arg1, info.arg2
			info.func(button, info.arg1, info.arg2, info.checked)
		end
	end

	while #timers > 0 do table.remove(timers, 1)() end

	Fire("PET_BATTLE_OPENING_START")
	Fire("PET_BATTLE_CLOSE")
	SlashCmdList.HEALIUM("reset profiles")
	SlashCmdList.HEALIUM("reset all")
	SlashCmdList.HEALIUM("reset frames")
end, debug.traceback)

if not ok then
	print("FAIL" .. (style and (" (" .. style .. ")") or "") .. ": " .. tostring(err))
	os.exit(1)
end
print("ok" .. (style and (" (" .. style .. ")") or "") .. ": " .. #objects .. " widgets")
