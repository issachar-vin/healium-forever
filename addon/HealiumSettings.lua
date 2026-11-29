-- Healium Forever: the settings window, drawn in the chosen UI style, and the page in
-- the game's AddOns options that opens it. Every option from Healium's options panel
-- is here, calling the same Healium_Update* / Healium_ShowHide* functions as before.
local _, ns = ...

local WIDTH, HEIGHT, SIDEBAR = 780, 600, 170
local CONTENT_WIDTH = WIDTH - SIDEBAR - 60

local window
local controls = {}   -- everything with a :Refresh(), redrawn by Healium_Update_ConfigPanel

StaticPopupDialogs["HEALIUM_RELOAD_STYLE"] = {
	text = "Healium Forever switches to the %s style after a UI reload. Reload now? (If nothing happens, type /reload.)",
	button1 = RELOADUI or "Reload",
	button2 = LATER or "Later",
	OnAccept = function() ReloadUI() end,
	timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

---------------------------------------------------------------- page layout
-- A page stacks rows top to bottom. Each row builder adds its control to `controls`
-- so Healium_Update_ConfigPanel can redraw it from the saved settings.
local function Page(content)
	local page = { y = -6 }
	local UI = ns.UI

	local function Place(frame, x, height)
		frame:SetPoint("TOPLEFT", content, "TOPLEFT", x or 0, page.y)
		page.y = page.y - (height or frame:GetHeight()) - 4
	end

	function page:Heading(text)
		page.y = page.y - 8
		local fs = UI.Heading(content, text)
		Place(fs, 0, 20)
		local rule = UI.Divider(content)
		rule:SetHeight(1)
		rule:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -3)
		rule:SetWidth(CONTENT_WIDTH)
		page.y = page.y - 4
	end

	function page:Note(text)
		local fs = UI.Text(content, 11, ns.LOOK.dim)
		fs:SetWidth(CONTENT_WIDTH)
		fs:SetJustifyH("LEFT")
		fs:SetText(text)
		Place(fs, 0, fs:GetStringHeight() + 2)
		return fs
	end

	-- spec: label, tip, get(), set(checked), indent, enabledIf()
	function page:Check(spec)
		local cb = UI.Check(content, spec.label, function(checkbox)
			spec.set(checkbox:GetChecked() and true or false)
			Healium_Update_ConfigPanel()
		end)
		ns.AddTooltip(cb, spec.label, spec.tip)
		Place(cb, (spec.indent or 0) * 24, 24)
		function cb.Refresh()
			cb:SetChecked(spec.get())
			local enabled = not spec.enabledIf or spec.enabledIf()
			if enabled then cb:Enable() else cb:Disable() end
			local shade = enabled and 1 or 0.5
			cb.label:SetTextColor(shade, shade, shade)
		end
		table.insert(controls, cb)
		return cb
	end

	-- spec: label, tip, min, max, step, get(), set(value), format(value) -> text
	function page:Slider(spec)
		local label = UI.Text(content, 12)
		Place(label, 0, 16)
		local slider = UI.Slider(content, 260, spec.min, spec.max, spec.step, function(value)
			spec.set(value)
			label:SetText(spec.format(spec.get()))
		end)
		ns.AddTooltip(slider, spec.format(spec.get()), spec.tip)
		Place(slider, 4, 20)
		function slider.Refresh()
			slider:SetValue(spec.get())
			label:SetText(spec.format(spec.get()))
		end
		table.insert(controls, slider)
		return slider
	end

	-- spec: label, tip, width, items() -> { {text, icon, value} }, current() -> text, pick(item)
	function page:Choice(spec)
		local label = UI.Text(content, 12)
		label:SetText(spec.label)
		Place(label, 0, 16)
		local dd = UI.Dropdown(content, spec.width or 220, spec.items, spec.current, function(item)
			spec.pick(item)
			Healium_Update_ConfigPanel()
		end)
		ns.AddTooltip(dd, spec.label, spec.tip)
		Place(dd, 0, 26)
		table.insert(controls, dd)
		return dd
	end

	-- A dropdown with its label on the same line, for long lists such as the buttons.
	function page:InlineChoice(labelText, width, items, current, pick)
		local row = CreateFrame("Frame", nil, content)
		row:SetSize(CONTENT_WIDTH, 26)
		local label = UI.Text(row, 12)
		label:SetPoint("LEFT", 0, 0)
		label:SetText(labelText)
		local dd = UI.Dropdown(row, width, items, current, function(item)
			pick(item)
			Healium_Update_ConfigPanel()
		end)
		dd:SetPoint("LEFT", row, "LEFT", 90, 0)
		Place(row, 0, 26)
		table.insert(controls, dd)
		return dd
	end

	-- spec: label, tip, color (the saved {r, g, b, a} table, edited in place), hasAlpha, onChange()
	function page:Color(spec)
		local row = CreateFrame("Frame", nil, content)
		row:SetSize(CONTENT_WIDTH, 26)
		local swatch = UI.Button(row, "", 40, 20)
		swatch:SetPoint("LEFT", 4, 0)
		local fill = swatch:CreateTexture(nil, "OVERLAY")
		fill:SetPoint("TOPLEFT", 3, -3)
		fill:SetPoint("BOTTOMRIGHT", -3, 3)
		local label = UI.Text(row, 12)
		label:SetPoint("LEFT", swatch, "RIGHT", 10, 0)
		label:SetText(spec.label)
		ns.AddTooltip(swatch, spec.label, spec.tip)
		swatch:SetScript("OnClick", function() ns.PickColor(spec.color(), spec.hasAlpha, spec.onChange) end)
		Place(row, 0, 26)
		table.insert(controls, { Refresh = function() fill:SetColorTexture(unpack(spec.color())) end })
	end

	function page:Button(text, width, onClick)
		local b = UI.Button(content, text, width, 24)
		b:SetScript("OnClick", onClick)
		Place(b, 0, 24)
		return b
	end

	function page:Finish() content:SetHeight(-page.y + 20) end

	return page
end

-- A check bound to a Healium setting, with the update function to call after it changes.
local function Setting(key, label, tip, onChange, extra)
	local spec = {
		label = label,
		tip = tip,
		get = function() return Healium[key] end,
		set = function(checked)
			Healium[key] = checked
			if onChange then onChange() end
		end,
	}
	for k, v in pairs(extra or {}) do spec[k] = v end
	return spec
end

-- Opens the game's colour picker on a saved {r, g, b, a} table. Cancel restores it.
function ns.PickColor(color, hasAlpha, onChange)
	if not (ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow) then
		Healium_Warn("This game client has no colour picker.")
		return
	end
	local r, g, b, a = unpack(color)
	local function Apply()
		color[1], color[2], color[3] = ColorPickerFrame:GetColorRGB()
		if hasAlpha then color[4] = ColorPickerFrame:GetColorAlpha() end
		onChange()
		Healium_Update_ConfigPanel()
	end
	ColorPickerFrame:SetupColorPickerAndShow({
		r = r, g = g, b = b, opacity = a, hasOpacity = hasAlpha,
		swatchFunc = Apply,
		opacityFunc = Apply,
		cancelFunc = function()
			color[1], color[2], color[3], color[4] = r, g, b, a
			onChange()
			Healium_Update_ConfigPanel()
		end,
	})
end

---------------------------------------------------------------- pages
local function SpellItems()
	local items = {}
	for k, name in ipairs(Healium_Spell.Name) do
		if not Healium_Spell.Rank[k] and Healium_Spell.Icon[k] then
			table.insert(items, { text = name, icon = Healium_Spell.Icon[k], value = k })
		end
	end
	table.insert(items, { text = "No Spell" })
	return items
end

-- What a button shows: the same text Healium's dropdowns showed.
local function ButtonText(index)
	local profile = Healium_GetProfile()
	local name = profile.SpellNames[index]
	if profile.SpellTypes[index] == Healium_Type_Macro then return "Macro: " .. name end
	if profile.SpellTypes[index] == Healium_Type_Item then return "Item: " .. name end
	if not name then return "No Spell" end
	if profile.SpellRanks[index] then return name .. " (" .. profile.SpellRanks[index] .. ")" end
	return name
end

local function PickSpell(index, item)
	local profile = Healium_GetProfile()
	local k = item.value
	if k and Healium_Spell.Name[k] then
		Healium_SetProfileSpell(profile, index, Healium_Spell.Name[k], Healium_Spell.ID[k], Healium_Spell.Icon[k], Healium_Spell.Rank[k] or nil)
	else
		Healium_SetProfileSpell(profile, index, nil, nil, nil, nil)
	end
	Healium_UpdateButtonIcons()
	Healium_UpdateButtonAttributes()
end

local function BuildGeneral(page)
	page:Heading("General")
	page:Choice({
		label = "UI style",
		tip = "The look of every " .. Healium_AddonColoredName .. " window and frame, matching EllesmereUI's styles. Takes effect after a UI reload.",
		items = function()
			local items = {}
			for _, style in ipairs(ns.STYLES) do table.insert(items, { text = style.name, value = style.key }) end
			return items
		end,
		current = function() return ns.StyleByKey(HealiumGlobal.UIStyle).name end,
		pick = function(item)
			if item.value == (HealiumGlobal.UIStyle or "forever") then return end
			HealiumGlobal.UIStyle = item.value
			StaticPopup_Show("HEALIUM_RELOAD_STYLE", item.text)
		end,
	})
	page:Slider({
		label = "Scale", min = 0.6, max = 5.0, step = 0.1,
		tip = "Sets the scale of all " .. Healium_AddonColoredName .. " frames.",
		get = function() return Healium.Scale end,
		set = function(value) Healium.Scale = value; Healium_SetScale() end,
		format = function(value) return "Scale: |cFFFFFFFF" .. format("%.1f", value) .. "|r" end,
	})
	page:Check(Setting("ShowToolTips", "Show Button ToolTips",
		"Shows spell tooltips when hovering the mouse over the " .. Healium_AddonColoredName .. " buttons."))
	page:Check(Setting("UseClassColors", "Use Class Colors",
		"Colors the healthbar based on the unit's class instead of green/yellow/red based on it's current health.",
		Healium_UpdateClassColors))
	page:Check(Setting("OpaqueHealthbarBackground", "Opaque Healthbar Background",
		"Displays a solid dark background behind the healthbar, making missing health and player names easier to see.",
		Healium_UpdateOpaqueHealthbarBackgrounds))
	page:Check(Setting("HideCloseButton", "Hide Close Buttons",
		"Hides the X (close) button on the upper-right of the " .. Healium_AddonColoredName .. " caption bar.",
		Healium_UpdateCloseButtons))
	page:Check(Setting("HideCaptions", "Hide Captions",
		"Automatically hides the caption bar of " .. Healium_AddonColoredName .. " frames when the mouse leaves the caption.",
		Healium_UpdateHideCaptions))
	page:Check(Setting("LockFrames", "Lock Frame Positions",
		"Prevents dragging of any " .. Healium_AddonColoredName .. " frames."))
	page:Check(Setting("EnableClique", "Enable Clique Support",
		"Allows use of the Clique addon on the healthbar.  Clique will override the ability to LeftClick to target the unit unless you configure Clique to do that, which it can.",
		Healium_UpdateEnableClique))
	page:Check(Setting("UppercaseNames", "UPPERCASE names", "Shows names in UPPERCASE text.", Healium_UpdateUnitNames))
	page:Check(Setting("ShowMinimapButton", "Show Minimap button", "Shows the Minimap button", Healium_UpdateShowMinimapButton))
end

local MANA_ORIENTATIONS = {
	{ text = "Vertical, left of the health bar", value = "VERTICAL" },
	{ text = "Horizontal, under the health bar", value = "HORIZONTAL" },
}

local function BarSlider(key, label, min, max, tip)
	return {
		label = label, min = min, max = max, step = 1, tip = tip,
		get = function() return Healium[key] end,
		set = function(value)
			Healium[key] = floor(value + 0.5)
			Healium_UpdateBarLayout()
		end,
		format = function(value) return label .. ": |cFFFFFFFF" .. floor(value + 0.5) .. "|r" end,
	}
end

local function BuildBars(page)
	page:Heading("Bar Sizes")
	page:Note("Bar sizes apply outside combat. The heal buttons keep their size; rows are never shorter than the buttons.")
	page:Slider(BarSlider("HealthBarWidth", "Health bar width", 60, 300,
		"Width of the health bar. The frame grows or shrinks to fit."))
	page:Slider(BarSlider("HealthBarHeight", "Health bar height", 10, 60,
		"Height of the health bar."))
	page:Choice({
		label = "Mana bar",
		tip = "Where the mana bar goes: a thin vertical bar on the left (Healium's original), or a horizontal bar under the health bar.",
		width = 260,
		items = function() return MANA_ORIENTATIONS end,
		current = function()
			return Healium.ManaBarOrientation == "HORIZONTAL" and MANA_ORIENTATIONS[2].text or MANA_ORIENTATIONS[1].text
		end,
		pick = function(item)
			Healium.ManaBarOrientation = item.value
			Healium_UpdateBarLayout()
		end,
	})
	local spacing = BarSlider("RowSpacing", "Row spacing", 0, 20,
		"The gap between player rows in each frame.")
	spacing.set = function(value)
		Healium.RowSpacing = floor(value + 0.5)
		Healium_UpdateRowSpacing()
	end
	page:Slider(spacing)
	local thickness = BarSlider("ManaBarThickness", "Mana bar size", 2, 20,
		"Width of the vertical mana bar, or height of the horizontal one. Set separately from the health bar.")
	thickness.format = function(value)
		local what = Healium.ManaBarOrientation == "HORIZONTAL" and "Mana bar height" or "Mana bar width"
		return what .. ": |cFFFFFFFF" .. floor(value + 0.5) .. "|r"
	end
	page:Slider(thickness)

	page:Heading("Health and Mana Bars")
	page:Check(Setting("ShowMana", "Show Mana", "Shows the unit's mana.", Healium_UpdateShowMana))
	page:Check(Setting("ShowPercentage", "Show Health Percentage",
		"Shows the unit's health as a percentage on the right side of the health bar.", Healium_UpdatePercentageVisibility))
	page:Check(Setting("ShowIncomingHeals", "Show Incoming Heals",
		"Shows incoming heals as a dark green bar extending from the unit's current health.", Healium_UpdateShowIncomingHeals))
	page:Check(Setting("ShowAbsorbs", "Show Shields",
		"Shows shields (absorbs such as Power Word: Shield) on the health bar: first over missing health, then over current health from the right end.",
		Healium_UpdateShowAbsorbs))
	page:Check(Setting("ShowThreat", "Show Threat",
		"Shows a threat indicator that displays if the unit has threat on any mob.", Healium_UpdateShowThreat))
	page:Check(Setting("ShowRole", "Show Role Icons",
		"Shows unit's role icon (healer, tank, damage) when in random dungeons.  Will override Health Percentage text when unit is assigned a role.",
		Healium_UpdateShowRole))
	page:Check(Setting("ShowRaidIcons", "Show Raid Icons", "Shows the raid icon assigned to this unit.", Healium_UpdateShowRaidIcons))

	page:Heading("Colors")
	page:Note("Use Class Colors and debuff healthbar coloring still take over the health bar color while they apply.")
	local function ColorRow(key, label, tip, hasAlpha)
		page:Color({ label = label, tip = tip, hasAlpha = hasAlpha, onChange = Healium_UpdateBarColors,
			color = function() return Healium.Colors[key] end })
	end
	ColorRow("HealthFill", "Health bar", "The health bar's color.")
	ColorRow("HealthBackground", "Health bar background", "The color behind the health bar, shown where health is missing.", true)
	ColorRow("IncomingHeals", "Incoming heals", "The color of the incoming heals bar.", true)
	ColorRow("Absorb", "Shields", "The color of shields on the health bar.", true)
	ColorRow("ManaFill", "Mana bar", "The mana bar's color.")
	ColorRow("ManaBackground", "Mana bar background", "The color behind the mana bar.", true)
	page:Button("Reset colors", 160, function()
		for key, color in pairs(Healium_DefaultColors) do Healium.Colors[key] = Healium_DeepCopy(color) end
		Healium_UpdateBarColors()
		Healium_Update_ConfigPanel()
	end)
end

local function BuildButtons(page)
	page:Heading("Button Configuration")
	page:Note("Dropdown selections use the highest learned rank. To assign a lower rank, drag it from your spellbook onto a " ..
		Healium_AddonColoredName .. " button. If lower ranks are hidden, type |cFFFFFFFF/console ShowAllSpellRanks 1|r and then reopen your spellbook. Buffs can be dragged too!")
	page:Slider({
		label = "Buttons", min = 0, max = Healium_MaxButtons, step = 1,
		tip = "How many " .. Healium_AddonColoredName .. " buttons to show.",
		get = function() return Healium_GetProfile().ButtonCount end,
		set = function(value) Healium_SetButtonCount(floor(value + 0.5)) end,
		format = function(value) return "Show |cFFFFFFFF" .. value .. "|r Buttons" end,
	})
	for i = 1, Healium_MaxButtons do
		page:InlineChoice("Button " .. i, 260, SpellItems,
			function() return ButtonText(i) end,
			function(item) PickSpell(i, item) end)
	end

	page:Heading("CPU Intensive Settings")
	page:Note("Enabling these settings may cause extra lag.")
	page:Check(Setting("EnableCooldowns", "Enable Cooldowns",
		"Enables cooldown animations on the " .. Healium_AddonColoredName .. " buttons."))
	page:Check(Setting("DoRangeChecks", "Enable Range Checks",
		"Enables range checks on the " .. Healium_AddonColoredName .. " buttons."))
	page:Slider({
		label = "Range Check Frequency", min = 0.5, max = 5.0, step = 0.1,
		tip = "Controls how often to do range checks.  The further to the right, the more often range checks are performed and the more CPU it will use.",
		get = function() return 1.0 / Healium.RangeCheckPeriod end,
		set = function(value) Healium.RangeCheckPeriod = 1.0 / value end,
		format = function(value) return "Range Check Frequency: |cFFFFFFFF" .. format("%.1f", value) .. " Hz|r" end,
	})
end

local function DebuffsOn() return Healium.EnableDebufs end

local function BuildBuffs(page)
	page:Heading("Buffs")
	page:Check(Setting("ShowBuffs", "Show Buffs",
		"Shows the buffs and HOTs you have personally cast on the player to the left of the healthbar.  It will only show spells that are configured in " .. Healium_AddonColoredName .. ".",
		Healium_UpdateShowBuffs))
	page:Check(Setting("ShowWeakenedSoul", "Show Weakened Soul",
		"Priests: once Power Word: Shield falls off a player, shows Weakened Soul in its place until you can shield them again, and shows the Weakened Soul timer on your Power Word: Shield button.",
		Healium_RefreshAuraContainers,
		{ indent = 1, enabledIf = function() return Healium.ShowBuffs and select(2, UnitClass("player")) == "PRIEST" end }))

	page:Heading("Debuff Warnings")
	page:Note("Debuff warnings are visual indicators that notify you when you can cure a debuff on a player.")
	page:Check(Setting("EnableDebufs", "Enable Debuff Warnings", "Enables debuff warnings", Healium_UpdateEnableDebuffs))
	local child = { indent = 1, enabledIf = DebuffsOn }
	page:Check(Setting("EnableDebufHealthbarColoring", "Healthbar Coloring",
		"Enables coloring of the healthbar of a player that has a debuff which you can cure", Healium_UpdateEnableDebuffs, child))
	page:Check(Setting("EnableDebufHealthbarHighlighting", "Healthbar Highlight Warning",
		"Enables highlighting of the healthbar of a player that has a debuff which you can cure", Healium_UpdateEnableDebuffs, child))
	page:Check(Setting("EnableDebufButtonHighlighting", "Button Highlight Warning",
		"Enables highlighting of buttons which have been assigned a spell that can cure a debuff on a player", Healium_UpdateEnableDebuffs, child))
	page:Check(Setting("ShowDebuffIcon", "Show Debuff Icon",
		"Shows a Blizzard-managed debuff icon over each configured cure button that can remove it", Healium_UpdateEnableDebuffs, child))
end

local PARTY_ORDERS = {
	{ text = "Default", value = "DEFAULT" },
	{ text = "Tank-Healer-DPS", value = "TANK_HEALER_DPS" },
}

local function FrameCheck(label, key, showHide)
	return Setting(key, label, "Shows the " .. label .. " " .. Healium_AddonColoredName .. " frame.", showHide)
end

local function BuildFrames(page)
	page:Heading("Show Frames")
	page:Note("Check each frame to show.")
	page:Check(FrameCheck("Party", "ShowPartyFrame", Healium_ShowHidePartyFrame))
	page:Check(FrameCheck("Pets", "ShowPetsFrame", Healium_ShowHidePetsFrame))
	page:Check(FrameCheck("Me", "ShowMeFrame", Healium_ShowHideMeFrame))
	page:Check(FrameCheck("Friends", "ShowFriendsFrame", Healium_ShowHideFriendsFrame))
	page:Check(FrameCheck("Target", "ShowTargetFrame", Healium_ShowHideTargetFrame))
	page:Check(FrameCheck("Focus", "ShowFocusFrame", Healium_ShowHideFocusFrame))
	for group = 1, 8 do
		page:Check({
			label = "Group " .. group,
			tip = "Shows the Group " .. group .. " " .. Healium_AddonColoredName .. " frame.",
			get = function() return Healium.ShowGroupFrames[group] end,
			set = function(checked)
				Healium.ShowGroupFrames[group] = checked
				Healium_ShowHideGroupFrame(group)
			end,
		})
	end
	page:Check(FrameCheck("Damagers", "ShowDamagersFrame", Healium_ShowHideDamagersFrame))
	page:Check(FrameCheck("Healers", "ShowHealersFrame", Healium_ShowHideHealersFrame))
	page:Check(FrameCheck("Tanks", "ShowTanksFrame", Healium_ShowHideTanksFrame))

	page:Heading("Party Frame Order")
	page:Choice({
		label = "Party Frame Order",
		tip = "Controls ordering only in the Party frame. Tank-Healer-DPS sorts by assigned role, so it needs roles to be set (the dungeon finder sets them).",
		width = 180,
		items = function() return PARTY_ORDERS end,
		current = function()
			local order = Healium_GetProfile().PartyFrameOrder or "DEFAULT"
			return order == "TANK_HEALER_DPS" and "Tank-Healer-DPS" or "Default"
		end,
		pick = function(item)
			Healium_GetProfile().PartyFrameOrder = item.value
			if not Healium_UpdatePartyFrameOrder() then
				Healium_Print("Party Frame Order will be applied when combat ends.")
			end
		end,
	})
end

-- The Button Profiles and Frame Layouts pages: a list to pick from, the actions, and
-- a status line, all driven by a SavedList (HealiumSavedLists.lua).
local LIST_ROWS = 10

local function BuildSavedList(page, content, list, spec)
	page:Heading(spec.title)
	page:Note(spec.description)

	local box = CreateFrame("Frame", nil, content, BackdropTemplateMixin and "BackdropTemplate")
	box:SetSize(420, LIST_ROWS * 24 + 12)
	box:SetPoint("TOPLEFT", content, "TOPLEFT", 0, page.y)
	page.y = page.y - box:GetHeight() - 10
	ns.UI.Panel(box, 0.5)
	box:EnableMouseWheel(true)
	local empty = ns.UI.Text(box, 12, ns.LOOK.dim)
	empty:SetPoint("CENTER")
	empty:SetText(spec.empty)

	local state = { selected = nil, offset = 0, status = "" }
	local rows, buttons = {}, {}
	local status

	local function Redraw()
		local names = list.Names()
		local found = false
		for _, name in ipairs(names) do if name == state.selected then found = true end end
		if not found then state.selected = nil end
		state.offset = math.max(0, math.min(state.offset, #names - LIST_ROWS))
		for i, row in ipairs(rows) do
			local name = names[i + state.offset]
			row.name = name
			row.text:SetText(name or "")
			row.mark:SetShown(name ~= nil and name == state.selected)
			row:SetShown(name ~= nil)
		end
		empty:SetShown(#names == 0)
		for _, b in ipairs(buttons) do
			if b.needsSelection then b:SetEnabled(state.selected ~= nil) end
		end
		status:SetText(state.status)
	end

	for i = 1, LIST_ROWS do
		local row = CreateFrame("Button", nil, box)
		row:SetSize(400, 22)
		row:SetPoint("TOPLEFT", 10, -6 - (i - 1) * 24)
		ns.UI.RowHighlight(row)
		row.mark = ns.UI.SelectedMark(row)
		row.text = ns.UI.Text(row, 12)
		row.text:SetPoint("LEFT", 22, 0)
		row:SetScript("OnClick", function(self)
			state.selected, state.status = self.name, ""
			Redraw()
		end)
		rows[i] = row
	end
	box:SetScript("OnMouseWheel", function(_, delta)
		state.offset = state.offset - delta
		Redraw()
	end)

	local function Done(message, selected)
		state.status, state.selected = message, selected
		Redraw()
	end

	local actions = {
		{ text = spec.addText, run = function() list.Add(Done) end },
		{ text = spec.overwriteText, needsSelection = true, run = function() list.Overwrite(state.selected, Done) end },
		{ text = spec.loadText, needsSelection = true, run = function() list.Load(state.selected, Done) end },
		{ text = spec.renameText, needsSelection = true, run = function() list.Rename(state.selected, Done) end },
		{ text = spec.deleteText, needsSelection = true, run = function() list.Delete(state.selected, Done) end },
	}
	for i, action in ipairs(actions) do
		local b = ns.UI.Button(content, action.text, 200, 24)
		b.needsSelection = action.needsSelection
		b:SetScript("OnClick", function()
			if action.needsSelection and not state.selected then return end
			action.run()
		end)
		local column, line = (i - 1) % 2, math.floor((i - 1) / 2)
		b:SetPoint("TOPLEFT", content, "TOPLEFT", column * 210, page.y - line * 30)
		buttons[i] = b
	end
	page.y = page.y - math.ceil(#actions / 2) * 30 - 6

	status = ns.UI.Text(content, 11)
	status:SetTextColor(0.4, 1, 0.4)
	status:SetWidth(CONTENT_WIDTH)
	status:SetJustifyH("LEFT")
	status:SetPoint("TOPLEFT", content, "TOPLEFT", 0, page.y)
	page.y = page.y - 20

	table.insert(controls, { Refresh = Redraw })
end

local function BuildProfiles(page, content)
	BuildSavedList(page, content, ns.ButtonProfiles, {
		title = "Button Profiles",
		description = "Button profiles are saved copies of your " .. Healium_AddonColoredName .. " button setup. They can be reused by this character and by other characters of the same class. Button profiles do not include frame positions, visibility, or scale. To update one, select it and click Overwrite Button Profile.",
		empty = "No saved button profiles for this class.",
		addText = "Add New Button Profile...",
		overwriteText = "Overwrite Button Profile",
		loadText = "Load Button Profile",
		renameText = "Rename Button Profile",
		deleteText = "Delete Button Profile",
	})
end

local function BuildLayouts(page, content)
	BuildSavedList(page, content, ns.FrameLayouts, {
		title = "Frame Layouts",
		description = "Frame layouts save the positions and visibility of all " .. Healium_AddonColoredName .. " frames plus their overall scale and bar sizes. Saved frame layouts are available for use on any of your characters and do not change your button setup. To update one, select it and click Overwrite Frame Layout. Layouts can only be loaded outside combat.",
		empty = "No saved frame layouts.",
		addText = "Add New Frame Layout...",
		overwriteText = "Overwrite Frame Layout",
		loadText = "Load Frame Layout",
		renameText = "Rename Frame Layout",
		deleteText = "Delete Frame Layout",
	})
end

local function BannerOn() return Healium.ShowManaBanner end

local function BuildAlerts(page)
	page:Heading("Mana Banner")
	page:Note("While you're in a group, a banner shows LOW MANA under 20% mana and OOM under 10%. Click it to tell your party: left-click for low mana, right-click for out of mana. You can also bind both to keys under Options > Keybindings > Healium Forever.")
	page:Note("WoW Forever doesn't let addons read your mana or talk in chat on their own, so the banner can't post for you; the click or key press is what sends the message. The message includes your mana numbers when the game allows it.")
	page:Check(Setting("ShowManaBanner", "Show mana banner", "Shows the LOW MANA / OOM banner while you're in a group.", Healium_UpdateManaBanner))
	page:Check(Setting("ShowManaBannerPercent", "Show mana percentage", "Shows your mana percentage on the banner.", Healium_UpdateManaBanner,
		{ indent = 1, enabledIf = BannerOn }))
	page:Check(Setting("ManaBannerUnlocked", "Unlock banner to move it", "Shows the banner so you can drag it into place. Lock it again when you're done.", Healium_UpdateManaBanner,
		{ indent = 1, enabledIf = BannerOn }))
	page:Button("Reset banner position", 200, Healium_ResetManaBanner)
end

local function BuildAbout(page)
	page:Heading("About " .. Healium_AddonColoredName)
	page:Note(Healium_AddonColoredName .. Healium_Version)
	page:Note("An unofficial WoW Forever fork of Healium.")
	page:Note("Healium was created by Engee of Durotan.")
	page:Note("Originally based on FB Heal Box, which was created by Dourd of Argent Dawn EU.")
end

local PAGES = {
	{ title = "General", build = BuildGeneral },
	{ title = "Bars", build = BuildBars },
	{ title = "Buttons", build = BuildButtons },
	{ title = "Buffs & Debuffs", build = BuildBuffs },
	{ title = "Frames", build = BuildFrames },
	{ title = "Alerts", build = BuildAlerts },
	{ title = "Button Profiles", build = BuildProfiles },
	{ title = "Frame Layouts", build = BuildLayouts },
	{ title = "About", build = BuildAbout },
}

---------------------------------------------------------------- window
local function ClassIcon(parent)
	local _, class = UnitClass("player")
	local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
	if not coords then return end
	local icon = parent:CreateTexture(nil, "ARTWORK")
	icon:SetSize(36, 36)
	icon:SetTexture("Interface/Glues/CHARACTERCREATE/UI-CHARACTERCREATE-CLASSES")
	icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
	return icon
end

local function BuildWindow()
	local UI = ns.UI
	window = UI.Window("HealiumSettingsWindow", WIDTH, HEIGHT, Healium_AddonName .. " Settings", "DIALOG")
	window:SetPoint("CENTER")
	window:Hide()

	-- Settings that change secure button attributes can't be applied in combat.
	window:RegisterEvent("PLAYER_REGEN_DISABLED")
	window:SetScript("OnEvent", function(self) self:Hide() end)

	local sidebar = CreateFrame("Frame", nil, window)
	sidebar:SetPoint("TOPLEFT", 10, -34)
	sidebar:SetPoint("BOTTOMLEFT", 10, 12)
	sidebar:SetWidth(SIDEBAR - 20)

	local icon = ClassIcon(sidebar)
	if icon then icon:SetPoint("TOPLEFT", 4, -4) end
	local name = UI.Text(sidebar, 13)
	name:SetPoint("TOPLEFT", 46, -6)
	name:SetText(Healium_AddonColoredName)
	local version = UI.Text(sidebar, 11, ns.LOOK.dim)
	version:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -2)
	version:SetText(Healium_Version)

	local divider = UI.Divider(window)
	divider:SetWidth(1)
	divider:SetPoint("TOPLEFT", SIDEBAR, -34)
	divider:SetPoint("BOTTOMLEFT", SIDEBAR, 12)

	local tabs, panels = {}, {}
	local function Select(index)
		for i, tab in ipairs(tabs) do
			tab:SetSelected(i == index)
			panels[i]:SetShown(i == index)
		end
		Healium.SettingsPage = index
	end

	for i, def in ipairs(PAGES) do
		local tab = UI.Tab(sidebar, def.title)
		tab:SetPoint("TOPLEFT", 0, -54 - (i - 1) * 28)
		tab:SetScript("OnClick", function() Select(i) end)
		tabs[i] = tab

		local panel = CreateFrame("Frame", nil, window)
		panel:SetPoint("TOPLEFT", SIDEBAR + 14, -36)
		panel:SetPoint("BOTTOMRIGHT", -34, 12)
		local scroll, content = UI.Scroll(panel)
		scroll:SetAllPoints(panel)
		content:SetWidth(CONTENT_WIDTH)
		local page = Page(content)
		def.build(page, content)
		page:Finish()
		panels[i] = panel
	end

	window:SetScript("OnShow", function() Healium_Update_ConfigPanel() end)
	Select(PAGES[Healium.SettingsPage] and Healium.SettingsPage or 1)
end

-- The game's AddOns options page only holds a button that opens our own window.
local function BuildOptionsStub()
	local stub = CreateFrame("Frame")
	stub.name = Healium_AddonName
	local title = stub:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText(Healium_AddonColoredName .. Healium_Version)
	local text = stub:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
	text:SetPoint("RIGHT", -16, 0)
	text:SetJustifyH("LEFT")
	text:SetText("The settings have their own window. You can also open it with " .. Healium_Slash .. " config or by right-clicking the minimap button.")
	local b = CreateFrame("Button", nil, stub, "UIPanelButtonTemplate")
	b:SetSize(180, 24)
	b:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -12)
	b:SetText("Open Settings")
	b:SetScript("OnClick", Healium_ShowConfigPanel)
	local category = Settings.RegisterCanvasLayoutCategory(stub, Healium_AddonName)
	Settings.RegisterAddOnCategory(category)
end

---------------------------------------------------------------- entry points
-- Called at ADDON_LOADED, once saved settings are available.
function Healium_CreateConfigPanel()
	ns.UseStyle(HealiumGlobal.UIStyle)
	BuildOptionsStub()
end

function Healium_ShowConfigPanel()
	if InCombatLockdown() then
		Healium_Warn("Settings can't be opened during combat.")
		return
	end
	if not window then BuildWindow() end
	if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
	window:Show()
	window:Raise()
end

-- Redraws every control from the saved settings; cheap, and a no-op until the window exists.
function Healium_Update_ConfigPanel()
	if not window then return end
	for _, control in ipairs(controls) do control:Refresh() end
end

function Healium_SetButtonCount(count)
	Healium_GetProfile().ButtonCount = count
	Healium_UpdateButtonVisibility()
	Healium_RefreshAuraContainers()
	Healium_Update_ConfigPanel()
end
