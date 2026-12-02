-- /hlm probe: checks which Forever APIs return secret values in the current situation.
-- Results print to chat and are kept in HealiumGlobal.ProbeLog so they can be read
-- from the SavedVariables file after a /reload.
--
--   /hlm probe        mana, widget read-back, curves and spell usability
--   /hlm probe chat   party chat sends (typed, delayed, secret-formatted)
--   /hlm probe aura   a test Aura Container showing Weakened Soul and Power Word: Shield
--   /hlm probe debuffs every debuff and your own buffs on you, with their real spell IDs
--   /hlm probe clear  empties the saved log

local WEAKENED_SOUL = 6788
local POWER_WORD_SHIELD = 17

local function Describe(value)
	if issecretvalue and issecretvalue(value) then return "SECRET" end
	return tostring(value)
end

local function Context()
	local inInstance, instanceType = IsInInstance()
	return string.format("combat=%s instance=%s(%s) group=%s auraSecret=%s",
		tostring(InCombatLockdown()), tostring(inInstance), tostring(instanceType),
		tostring(IsInGroup()),
		Describe(C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()))
end

local function Log(label, text)
	local line = label .. ": " .. text
	Healium_Print("|cFFAAAAAAprobe|r " .. line)
	HealiumGlobal.ProbeLog = HealiumGlobal.ProbeLog or {}
	table.insert(HealiumGlobal.ProbeLog, date("%H:%M:%S") .. " " .. line)
end

-- Runs fn under pcall and logs every return value, or the error.
local function Try(label, fn)
	local results = { pcall(fn) }
	if not results[1] then
		Log(label, "ERROR " .. tostring(results[2]))
		return
	end
	local parts = {}
	for i = 2, #results do parts[#parts + 1] = Describe(results[i]) end
	Log(label, #parts > 0 and table.concat(parts, ", ") or "(no values)")
end

local function MakeStepCurve(threshold)
	local curve = C_CurveUtil.CreateCurve()
	curve:SetType(Enum.LuaCurveType.Step)
	curve:AddPoint(0, 1)
	curve:AddPoint(threshold, 0)
	return curve
end

local readbackBar

local function ProbeMana()
	Log("context", Context())
	Try("UnitPower(player, mana)", function() return UnitPower("player", Enum.PowerType.Mana) end)
	Try("UnitPowerMax(player, mana)", function() return UnitPowerMax("player", Enum.PowerType.Mana) end)
	Try("UnitPowerPercent(player, mana)", function()
		return UnitPowerPercent("player", Enum.PowerType.Mana, false, CurveConstants.ScaleTo100)
	end)
	Try("compare mana < 1", function() return UnitPower("player", Enum.PowerType.Mana) < 1 end)
	Try("string.format(%d, mana)", function() return string.format("%d", UnitPower("player", Enum.PowerType.Mana)) end)

	if not readbackBar then
		readbackBar = CreateFrame("StatusBar", nil, UIParent)
		readbackBar:SetSize(100, 10)
		readbackBar:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -200, 200) -- off screen
		readbackBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	end
	Try("bar:SetValue(mana)", function()
		readbackBar:SetMinMaxValues(0, UnitPowerMax("player", Enum.PowerType.Mana))
		readbackBar:SetValue(UnitPower("player", Enum.PowerType.Mana))
	end)
	Try("bar:GetValue()", function() return readbackBar:GetValue() end)
	Try("fill:GetWidth()", function() return readbackBar:GetStatusBarTexture():GetWidth() end)
	Try("fill:GetRight()", function() return readbackBar:GetStatusBarTexture():GetRight() end)

	Try("curve percent (step at 20%)", function()
		return UnitPowerPercent("player", Enum.PowerType.Mana, false, MakeStepCurve(0.2))
	end)
	Try("SetAlpha(curve) then GetAlpha()", function()
		local fill = readbackBar:GetStatusBarTexture()
		fill:SetAlpha(UnitPowerPercent("player", Enum.PowerType.Mana, false, MakeStepCurve(0.2)))
		return fill:GetAlpha()
	end)

	local profile = Healium_GetProfile()
	local spell = profile and profile.SpellNames[1]
	if spell then
		Try("IsSpellUsable(" .. spell .. ") usable, noMana", function() return C_Spell.IsSpellUsable(spell) end)
		Try("GetSpellPowerCost(" .. spell .. ")[1].cost", function()
			local costs = C_Spell.GetSpellPowerCost(spell)
			return costs and costs[1] and costs[1].cost
		end)
	else
		Log("IsSpellUsable", "skipped: assign a spell to button 1 first")
	end
end

local function Send(text)
	if C_ChatInfo and C_ChatInfo.SendChatMessage then
		C_ChatInfo.SendChatMessage(text, "PARTY")
	else
		SendChatMessage(text, "PARTY")
	end
end

local blockedWatcher

local function ProbeChat()
	Log("context", Context())
	if not IsInGroup() then
		Log("chat", "skipped: join a party first")
		return
	end
	if not blockedWatcher then
		blockedWatcher = CreateFrame("Frame")
		blockedWatcher:RegisterEvent("ADDON_ACTION_BLOCKED")
		blockedWatcher:RegisterEvent("ADDON_ACTION_FORBIDDEN")
		blockedWatcher:SetScript("OnEvent", function(_, event, addon, action)
			Log(event, tostring(addon) .. " " .. tostring(action))
		end)
	end
	Try("send typed (hardware event)", function() Send("Healium Forever probe: typed") end)
	C_Timer.After(1, function()
		Try("send after 1s (no hardware event)", function() Send("Healium Forever probe: delayed") end)
	end)
	Try("send secret-formatted text", function()
		local percent = UnitPowerPercent("player", Enum.PowerType.Mana, false, CurveConstants.ScaleTo100)
		Send(string.format("Healium Forever probe: mana %.0f%%", percent))
	end)
end

local auraFrame

-- Each column asks the game for auras a different way, in its own Aura Container, so
-- one test shows which way can display Weakened Soul. F (Power Word: Shield) is the
-- control: if F shows the shield, the box itself works.
local AURA_COLUMNS = {
	{ key = "A", what = "group HARMFUL (all debuffs)", group = "HARMFUL" },
	{ key = "B", what = "group HARMFUL|PLAYER (debuffs you cast)", group = "HARMFUL|PLAYER" },
	{ key = "C", what = "group HARMFUL, isFromPlayerOrPlayerPet", group = "HARMFUL",
		candidates = { isFromPlayerOrPlayerPet = true } },
	{ key = "D", what = "group HARMFUL, includeSpellIDs 6788", group = "HARMFUL",
		candidates = { includeSpellIDs = { [WEAKENED_SOUL] = true } } },
	{ key = "E", what = "slot HARMFUL, includeSpellIDs 6788", slot = "HARMFUL",
		candidates = { includeSpellIDs = { [WEAKENED_SOUL] = true } } },
	{ key = "F", what = "slot HELPFUL, includeSpellIDs PW:S (control)", slot = "HELPFUL", candidates = "PWS" },
}
local COLUMN_WIDTH = 44

local function InitIcon(auraButton)
	auraButton:SetSize(32, 32)
	local icon = auraButton:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	auraButton:SetIcon(icon)
	local cooldown = CreateFrame("Cooldown", nil, auraButton, "CooldownFrameTemplate")
	cooldown:SetAllPoints()
	auraButton:SetDurationCooldown(cooldown)
end

-- Each learned rank of PW:S applies its buff under that rank's spell ID.
local function PowerWordShieldIDs()
	local ids = { [POWER_WORD_SHIELD] = true }
	local pwsName = C_Spell.GetSpellName(POWER_WORD_SHIELD)
	for i, name in ipairs(Healium_Spell.Name) do
		if name == pwsName then
			local info = C_SpellBook.GetSpellBookItemInfo(Healium_Spell.ID[i], Enum.SpellBookSpellBank.Player)
			if info and info.spellID then ids[info.spellID] = true end
		end
	end
	return ids
end

local function AddColumn(index, column)
	local x = 10 + (index - 1) * COLUMN_WIDTH
	local letter = auraFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	letter:SetPoint("TOPLEFT", auraFrame, "TOPLEFT", x + 12, -24)
	letter:SetText(column.key)

	local ok, container = pcall(CreateFrame, "AuraContainer", nil, auraFrame, "CustomAuraContainerTemplate")
	if not ok or not container then
		Log(column.key, "container ERROR " .. tostring(container))
		return
	end
	container:SetSize(1, 1)
	container:SetPoint("TOPLEFT", auraFrame, "TOPLEFT", x, -42)
	container:SetUnit("player")

	local candidates = column.candidates == "PWS" and { includeSpellIDs = PowerWordShieldIDs() } or column.candidates
	local added, err
	if column.group then
		pcall(container.SetFlowLayoutAxis, container, AnchorUtil.FlowLayoutAxis.Horizontal)
		pcall(container.SetFlowLayoutAnchorPoint, container, "TOPLEFT")
		pcall(container.SetFlowLayoutGrowthDirection, container, AnchorUtil.FlowDirection.Right, AnchorUtil.FlowDirection.Down)
		added, err = pcall(container.AddAuraGroup, container, "Probe" .. column.key, column.group, {
			maxFrameCount = 1,
			candidateFilters = candidates,
			initializeFrame = InitIcon,
			layout = { elementWidth = 32, elementHeight = 32, elementSpacing = 2, lineSpacing = 0 },
		})
	else
		local slot
		added, slot = pcall(container.AddAuraSlot, container, "Probe" .. column.key, column.slot, {
			candidateFilters = candidates,
			initializeFrame = InitIcon,
		})
		if added then slot:SetPoint("TOPLEFT", auraFrame, "TOPLEFT", x, -42) else err = slot end
	end
	container:SetEnabled(true)
	-- EllesmereUI asks for a full aura scan once a container is set up.
	local scanned = pcall(container.UpdateAllAuras, container)
	Log(column.key .. " " .. column.what, (added and "ok" or ("ERROR " .. tostring(err))) .. (scanned and ", scanned" or ", no UpdateAllAuras"))
end

local function ProbeAura()
	Log("context", Context())
	Log("spell 6788", Describe(C_Spell.GetSpellName(WEAKENED_SOUL)))
	Log("spell 17", Describe(C_Spell.GetSpellName(POWER_WORD_SHIELD)))
	if auraFrame then
		auraFrame:SetShown(not auraFrame:IsShown())
		return
	end

	auraFrame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	auraFrame:SetSize(20 + #AURA_COLUMNS * COLUMN_WIDTH, 86)
	auraFrame:SetPoint("CENTER", 0, 150)
	auraFrame:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background" })
	auraFrame:SetBackdropColor(0, 0, 0, 0.8)
	local title = auraFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	title:SetPoint("TOP", 0, -6)
	title:SetText("Healium probe: which letters show an icon?")

	for index, column in ipairs(AURA_COLUMNS) do AddColumn(index, column) end
	Log("aura", "test box shown above the screen centre; /hlm probe aura toggles it")
end

-- Out of combat the player's auras are readable, so this shows the spell ID Forever
-- really uses for each one (e.g. Weakened Soul after casting Power Word: Shield).
local function ListAuras(filter)
	local found = 0
	for i = 1, 40 do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, filter)
		if not ok then
			Log(filter, "ERROR " .. tostring(aura))
			return
		end
		if not aura then break end
		found = found + 1
		Log(filter .. " " .. i, Describe(aura.name) .. " spellId=" .. Describe(aura.spellId))
	end
	if found == 0 then Log(filter, "none") end
end

local function ProbeDebuffs()
	Log("context", Context())
	ListAuras("HARMFUL")
	ListAuras("HELPFUL|PLAYER")
end

local subcommands = {
	[""] = ProbeMana,
	chat = ProbeChat,
	aura = ProbeAura,
	debuffs = ProbeDebuffs,
	clear = function() HealiumGlobal.ProbeLog = {}; Healium_Print("Probe log cleared.") end,
}

function Healium_RunProbe(args)
	local handler = subcommands[strtrim(string.lower(args or ""))]
	if not handler then
		Healium_Print(Healium_Slash .. " probe [chat | aura | debuffs | clear]")
		return
	end
	handler()
end
