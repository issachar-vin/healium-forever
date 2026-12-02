-- Healium - Maintained by Engee of Durotan.  Based on FB Healbox by Dourd of Argent Dawn EU
--
-- Programming notes
-- WARNING In LUA all logical operators consider false and nil as false and anything else as true.  This means not 0 is false!!!!!!!!
-- Color control characters |CAARRGGBB  then |r resets to normal, where AA == Alpha, RR = Red, GG = Green, BB = blue
-- To get the wow interface number use /run print((select(4, GetBuildInfo())))
-- Interface folders:
-- _classic_era_ = Classic
-- _classic_ = Cata Classic, used to be LK Classic
-- _retail_ = mainline 

Healium_Debug = false

local _, _, _, Healium_InterfaceVersion = GetBuildInfo()
-- Forever currently reports WOW_PROJECT_MAINLINE. Use its 1.60-1.99
-- interface range until Blizzard provides a unique project ID.
Healium_IsForever = type(Healium_InterfaceVersion) == "number"
	and Healium_InterfaceVersion > 16000
	and Healium_InterfaceVersion < 20000

-- Constants
local NamePlateWidth = 120
local _, HealiumClass = UnitClass("player")
local _, HealiumRace = UnitRace("player")
local MaxParty = 5 -- Max number of people in party
local MinRangeCheckPeriod = .2 -- .2 = 5Hz
local MaxRangeCheckPeriod = 2  -- 2 = .5Hz
local DefaultRangeCheckPeriod = .5
local DefaultButtonCount = 5

--local LoadedTime = 0
local stable

-- Global Constants
Healium_MaxButtons = 15		-- Max Possible buttons 
Healium_AddonFolder = "HealiumForever"
Healium_AddonName = "Healium Forever"
Healium_AddonColor = "|cFF55AAFF"
Healium_AddonColoredName = Healium_AddonColor .. Healium_AddonName .. "|r"
Healium_MaxClassSpells = 20 -- For now this is manually set to the max number of class specific spells in Healium_Spell.Name which currently is priest

Healium_Type_Spell = 0  -- note that nil also means Spell!  This is because we don't init the Spelltypes table.
Healium_Type_Macro = 1
Healium_Type_Item = 2

Healium_DebuffTypeColor = {
    Magic   = { r = 0.2, g = 0.6, b = 1.0 },  -- blue
    Curse   = { r = 0.6, g = 0.0, b = 1.0 },  -- purple
    Disease = { r = 0.6, g = 0.4, b = 0.0 },  -- brown
    Poison  = { r = 0.0, g = 0.6, b = 0.0 },  -- green
	None    = { r = 1.0, g = 1.0, b = 0.0 },  -- default/yellow	
	Secret  = { r = 0.6, g = 0.0, b = 1.0 },  -- purple
}	
	
local HealiumDefaults = {
  Scale = 1.0,									-- Scale of frames
  DoRangeChecks = true,							-- Whether or not to do range checks on buttons 
  RangeCheckPeriod = .5,						-- Time period between range checks  
  EnableCooldowns = true,						-- Whether or not to do cooldown animations on buttons
  ShowToolTips = true,							-- Whether or not to display a tooltip for the spell when hovering over buttons
  ShowPercentage = true,						-- Whether or not to display the health percentage
  UseClassColors = false,						-- Whether or not to color the healthbar the color of the class instead of green/yellow/red
  OpaqueHealthbarBackground = false,			-- Whether or not to show a dark opaque background behind the healthbar
  ShowDefaultPartyFrames = false,				-- Whether or not to show the default party frames
  ShowPartyFrame = true,						-- Whether or not to show the party frame
  ShowPetsFrame = true,							-- Whether or not to show the pets frame
  ShowMeFrame = false,  						-- Whether or not to show the me frame
  ShowFriendsFrame = false,						-- Whether or not to show the friends frame
  ShowGroupFrames = { },  						-- Whether or not to show individual group frame
  ShowDamagersFrame = false,			     	-- Whether or not to show the Damagers frame
  ShowHealersFrame = false,						-- Whether or not to show the Heals frame
  ShowTanksFrame = false,						-- Whether or not to show the Tanks frame
  ShowTargetFrame = false,						-- Whether or not to show the target frame
  ShowFocusFrame = false,						-- Whether or not to show the focus frame
  ShowBuffs = true,								-- Whether or not to show your own buffs, that are configured in Healium to the left of the healthbar
  HideCloseButton = false,						-- Whether or not to hide the close (X) button, to prevent accidental closing of the Healium Frame
  HideCaptions = false,							-- Whether or not to hide the caption when the mouse leaves the caption area
  LockFrames = false,							-- Whether or not to prevent dragging of the frame
  EnableClique = false,							-- Whether or not to enable Clique support on the health bars
  EnableDebufs = true,							-- Whether or not to enable the debuf warning system
  EnableDebufHealthbarHighlighting = true,		-- Whether or not to highlight the healthbar of a player when they have a debuf which you can cure
  EnableDebufButtonHighlighting = true,			-- Whether or not to highlight buttons which are assigned a spell that can cure a debuff on a player
	ShowDebuffIcon = true,							-- Whether or not to show the debuff icon over matching cure buttons
  EnableDebufHealthbarColoring = false,			-- Whether or not to color the heatlhbar of a player when they have a debuf which you can cure
  ShowMana = true,								-- Whether or not to show mana
  ShowThreat = true,							-- Whether or not to show the threat warnings
  ShowRole = true,								-- Whether or not to show the role icon
  ShowIncomingHeals = true,						-- Whether or not to show incoming heals
  ShowRaidIcons = true,							-- Whether or not to show raid icons
  UppercaseNames = true,						-- Whether or not to show names in UPPERCASE
  ShowMinimapButton = true,						-- Whether or not to show the minimap button
  HealthBarWidth = 111,							-- Width of the health bar
  HealthBarHeight = 24,							-- Height of the health bar
  ManaBarOrientation = "VERTICAL",				-- "VERTICAL": mana bar left of the health bar; "HORIZONTAL": under it
  ManaBarThickness = 5,							-- Mana bar width when vertical, height when horizontal
  ShowManaBanner = true,						-- Show the LOW MANA / OOM banner while in a group
  ShowManaBannerPercent = true,					-- Show your mana percentage on the banner
  ManaBannerUnlocked = false,					-- Show the banner and let it be dragged
  ShowAbsorbs = true,							-- Show shields (absorbs) on the health bar
  RowSpacing = 0,								-- Gap between player rows in a frame
  ShowWeakenedSoul = true,						-- Priests: show Weakened Soul once Power Word: Shield is gone, and its timer on the PW:S button
}

-- Bar colours, { r, g, b, a }. The defaults are Healium's original colours: no health
-- bar background, and a red background behind the mana bar.
Healium_DefaultColors = {
  HealthFill = { 0, 1, 0, 1 },
  HealthBackground = { 0, 0, 0, 0 },
  IncomingHeals = { 0, 0.45, 0.25, 1 },
  Absorb = { 1, 1, 1, 0.8 },
  ManaFill = { 0, 0, 1, 1 },
  ManaBackground = { 1, 0, 0, 1 },
}

function Healium_DeepCopy(object)
    local lookup_table = {}
    local function _copy(object)
        if type(object) ~= "table" then
            return object
        elseif lookup_table[object] then
            return lookup_table[object]
        end
        local new_table = {}
        lookup_table[object] = new_table
        for index, value in pairs(object) do
            new_table[_copy(index)] = _copy(value)
        end
        return setmetatable(new_table, getmetatable(object))
    end
    return _copy(object)
end

-- Healium holds per character settings
Healium = Healium_DeepCopy(HealiumDefaults)

-- HealiumGlobal is the variable that holds all Healium settings that are not character specific
HealiumGlobal = {
  Friends = { },								-- List of healium friends
}

--[[
Healium.Profiles is a table of tables with this signature
{
	ButtonCount -- Current button count (as set by slider)
	PartyFrameOrder -- Party frame ordering: "DEFAULT" or "TANK_HEALER_DPS"
	SpellNames -- Table of current spell names
	SpellIcons -- Table of current spell icons
	SpellTypes -- One of the Healium_Type_ (new in Healium 2.0)
	SpellRank -- Spell subtext if it has subtext, or nil (new in Healium 2.7.0)
	IDs -- item ID when SpelType is Healium_Type_Item
}
TODO refactor Healium.Profiles to instead contain a single table named Spells which contain a variable for each of the above tables 
]]


-- NEW FRAMES VARIABLES
Healium_Units = { { } } -- table of tables that maps unit names to their frame, used for efficient handling of UNIT_HEALTH so each button doesn't get a UNIT_HEALTH event for every unit.
Healium_Frames = { } -- table of all created "unit" frames.  Can access buttons from each of these.
Healium_ShownFrames = { } -- table of all shown "unit" frames.
Healium_FixNameplates = { } -- nameplates that need various updates when out of combat

--[[
List of spells, icons for the spells, and SlotIDs. 
These only contain specifically selected spells in HealiumSpells.lua
The Name gets filled in in Healium_InitSpells(). Healium_UpdateSpells() will fill in the ID and Icon if
the player actually has the spell.
--]]
Healium_Spell = {
	BaseName = {},
	Name = {},
	Rank = {},
	DisplayName = {},
	Icon = {},
	ID = {} -- This is the spell SlotID (spellbook index), not the global SpellID
}

function Healium_GetSpellName(spellID)
	local name = C_Spell.GetSpellName(spellID)
	return name	
end



-- locale safe versions of spell names
local ActivatePrimarySpecSpellName = Healium_GetSpellName(63645)
local ActivateSecondarySpecSpellName = Healium_GetSpellName(63644) 
local PWSName = Healium_GetSpellName(17) -- Power Word: Shield
local WeakendSoulName = Healium_GetSpellName(6788) -- Weakened Soul
local SwiftMendName = Healium_GetSpellName(18562) -- Swift Mend
local RejuvinationName = Healium_GetSpellName(774) -- Rejuvenation
local RegrowthName = Healium_GetSpellName(8936) -- Regrowth
local WildGrowthName = Healium_GetSpellName(48438) -- Wild Growth

local HealiumFrame = nil

function Healium_Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage(Healium_AddonColor .. Healium_AddonName .. "|r " .. tostring(msg))		
end

function Healium_TableLength(T)
  local count = 0
  for _ in pairs(T) do count = count + 1 end
  return count
end

local function Healium_TableToString(tbl, indent, visited)
    indent = indent or 0
    visited = visited or {}

    if type(tbl) ~= "table" then
        return tostring(tbl)
    end

    if visited[tbl] then
        return string.rep(" ", indent) .. "*RECURSION*"
    end

    visited[tbl] = true

    local lines = {}
    table.insert(lines, string.rep(" ", indent) .. "{")

    for k, v in pairs(tbl) do
        local keyStr = tostring(k)
        local valueStr

        if type(v) == "table" then
            valueStr = Healium_TableToString(v, indent + 4, visited)
        else
            valueStr = tostring(v)
        end

        table.insert(
            lines,
            string.rep(" ", indent + 4) .. keyStr .. " = " .. valueStr
        )
    end

    table.insert(lines, string.rep(" ", indent) .. "}")
    return table.concat(lines, "\n")
end

function Healium_DebugPrint(...)
    if not Healium_Debug then return end

    local result = "Debug:"

    for i = 1, select("#", ...) do
        local value = select(i, ...)
        local str

        if type(value) == "table" then
            str = "\n" .. Healium_TableToString(value)
        else
            str = tostring(value)
        end

        result = result .. " " .. str
    end

    Healium_Print(result)
end

function Healium_Warn(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|CFFFF0000Warning|r: " .. tostring(msg))		
end

function Healium_GetSpecialization()
	if Healium_IsForever then
		if _G.C_SpecializationInfo and type(_G.C_SpecializationInfo.GetActiveSpecGroup) == "function" then
			return _G.C_SpecializationInfo.GetActiveSpecGroup() or 1
		end

		return 1
	end

	return GetSpecialization() or 1
end

function Healium_GetProfile()
	local currentSpec = Healium_GetSpecialization()

	return Healium.Profiles[currentSpec] 
end

function Healium_SetProfileSpell(profile, index, spellName, spellID, spellIcon, spellRank)
	profile.SpellNames[index] = spellName
	profile.SpellIcons[index] = spellIcon
	profile.SpellTypes[index] = Healium_Type_Spell
	profile.SpellRanks[index] = spellRank
	profile.IDs[index] = spellID
end

function Healium_SetProfileItem(profile, index, itemName, itemID, itemIcon)
	profile.SpellNames[index] = itemName
	profile.SpellIcons[index] = itemIcon
	profile.SpellTypes[index] = Healium_Type_Item
	profile.SpellRanks[index] = nil	
	profile.IDs[index] = itemID
end

function Healium_SetProfileMacro(profile, index, macroName, macroID, macroIcon)
	profile.SpellNames[index] = macroName
	profile.SpellIcons[index] = macroIcon
	profile.SpellTypes[index] = Healium_Type_Macro
	profile.SpellRanks[index] = nil
	profile.IDs[index] = macroID
end

function Healium_OnLoad(frame)
	HealiumFrame = frame
 	Healium_Print(Healium_Version.." |cFF00FF00Loaded |rClick The MiniMap button for options.")
	Healium_Print("Type " .. Healium_Slash .. " for a list of slash commands." )	

 	-- Do not use the VARIABLES_LOADED event for anything meaningful since VARIABLES_LOADED's order can no longer be relied upon. (it kind of seems random to me)	
	HealiumFrame:RegisterEvent("ADDON_LOADED")
	HealiumFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
	HealiumFrame:RegisterEvent("SPELLS_CHANGED")
	HealiumFrame:RegisterEvent("UNIT_HEALTH")
	HealiumFrame:RegisterEvent("UNIT_MAXHEALTH")
	HealiumFrame:RegisterEvent("PET_BATTLE_OPENING_START")
	HealiumFrame:RegisterEvent("PET_BATTLE_CLOSE")
	HealiumFrame:RegisterEvent("UNIT_SPELLCAST_SENT")	
	HealiumFrame:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED")
	HealiumFrame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
	HealiumFrame:RegisterEvent("SPELL_UPDATE_COOLDOWN")
	HealiumFrame:RegisterEvent("ACTIONBAR_UPDATE_COOLDOWN")
	HealiumFrame:RegisterEvent("BAG_UPDATE_COOLDOWN")
	HealiumFrame:RegisterEvent("SPELL_UPDATE_CHARGES")
	HealiumFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
	HealiumFrame:RegisterEvent("UNIT_NAME_UPDATE")
	HealiumFrame:RegisterEvent("PLAYER_LOGIN")	
	HealiumFrame:RegisterEvent("PLAYER_TALENT_UPDATE")		
end


-- Sets the health bar to its configured colour (green by default).
local function UpdateHealthBar(frame)
	frame.HealthBar:SetStatusBarColor(unpack(Healium.Colors.HealthFill))
end

function Healium_UpdateClassColors()
	for _, k in ipairs(Healium_Frames) do
		if (k.TargetUnit) then
			if UnitExists(k.TargetUnit) then
				if Healium.UseClassColors then
					local class = select(2, UnitClass(k.TargetUnit))
					if class and not issecretvalue(class) and RAID_CLASS_COLORS[class] then
						local color = RAID_CLASS_COLORS[class]
						k.HealthBar:SetStatusBarColor(color.r, color.g, color.b)
					else
						UpdateHealthBar(k)
					end
				else
					UpdateHealthBar(k)
				end
			end
		end
	end
end

function Healium_GetPlayerName(unitName)
	-- UnitName() may return secret now!
	local playerName = UnitName(unitName)
	
	if playerName ~= nil and Healium.UppercaseNames then
		if not issecretvalue(playerName) then
			playerName = strupper(playerName)
		end
	end

	return playerName
end

function Healium_UpdateUnitName(unitName, NamePlate)
	if not NamePlate then return end
	if not UnitExists(unitName) then return end

	local playerName = Healium_GetPlayerName(unitName)
	NamePlate.HealthBar.name:SetText(playerName)
end

function Healium_UpdateUnitNames()
	for _, k in ipairs(Healium_Frames) do
		if (k.TargetUnit) then
			Healium_UpdateUnitName(k.TargetUnit, k)
		end
	end
end

-- The health percentage, and the name's start: the role icon sits in front of the name,
-- so the name moves right while one shows.
local NAME_OFFSET, NAME_OFFSET_WITH_ROLE = 10, 21

local function UpdateHealthBarText(frame)
	frame.HealthBar.HPText:SetShown(Healium.ShowPercentage and true or false)
	frame.HealthBar.name:SetPoint("TOPLEFT", frame.HealthBar, "TOPLEFT", frame.HasRole and NAME_OFFSET_WITH_ROLE or NAME_OFFSET, 0)
end

function Healium_UpdatePercentageVisibility()
	for _, frame in ipairs(Healium_Frames) do
		UpdateHealthBarText(frame)
	end
end

function Healium_UpdateUnitHealth(unitName, NamePlate)
	if not unitName then return end
	if not NamePlate then return end
	if not UnitExists(unitName) then return end
		
	local Health = UnitHealth(unitName)
	local MaxHealth = UnitHealthMax(unitName)
	
	local isDead 
		
	local deadOrGhost = UnitIsDeadOrGhost(unitName)
	if not issecretvalue(deadOrGhost) and deadOrGhost then
		Health = 0
		isDead = 1
	end
	
	if isDead then
		NamePlate.HealthBar.HPText:SetText( "dead" )	
	else
		-- UnitHealth and UnitHealthMax may be secret during combat. Let Blizzard
		-- calculate and format the percentage without inspecting it in Lua.
		local HealthPercent = UnitHealthPercent(unitName, true, CurveConstants.ScaleTo100)
		NamePlate.HealthBar.HPText:SetFormattedText("%.0f%%", HealthPercent)
	end
	
	NamePlate.HealthBar:SetMinMaxValues(0,MaxHealth)
	NamePlate.HealthBar:SetValue(Health)

	if Healium.ShowIncomingHeals then
		-- Secret combat values can be passed directly to StatusBar widgets, but
		-- must not be inspected or combined in Lua.
		local IncomingHealth = UnitGetIncomingHeals(unitName)
		NamePlate.PredictBar:Show()
		NamePlate.PredictBar:SetMinMaxValues(0, MaxHealth)
		if issecretvalue(IncomingHealth) then
			NamePlate.PredictBar:SetValue(IncomingHealth)
		else
			NamePlate.PredictBar:SetValue(IncomingHealth or 0)
		end
	end
	
	if Healium.ShowAbsorbs and UnitGetTotalAbsorbs then
		-- Secret in combat: only ever handed to the status bars, which clip it.
		local absorb = UnitGetTotalAbsorbs(unitName)
		for _, bar in ipairs(NamePlate.AbsorbBars) do
			bar:SetMinMaxValues(0, MaxHealth)
			bar:SetValue(absorb or 0)
		end
	end

	if Healium.EnableDebufs and Healium.EnableDebufHealthbarColoring and NamePlate.hasDebuf then
		NamePlate.HealthBar:SetStatusBarColor(NamePlate.debuffColor.r, NamePlate.debuffColor.g, NamePlate.debuffColor.b)	
	elseif Healium.UseClassColors then
		local class = select(2, UnitClass(unitName))
		if class and not issecretvalue(class) and RAID_CLASS_COLORS[class] then
			local color = RAID_CLASS_COLORS[class]
			NamePlate.HealthBar:SetStatusBarColor(color.r, color.g, color.b)
		else
			UpdateHealthBar(NamePlate)
		end
	else
		UpdateHealthBar(NamePlate)
	end
end

function Healium_UpdateUnitMana(unitName, NamePlate)
	if not Healium.ShowMana then return end
	if not NamePlate then return end
	if not UnitExists(unitName) then return end
	
	local Mana = UnitPower(unitName, Enum.PowerType.Mana)
	local MaxMana = UnitPowerMax(unitName, Enum.PowerType.Mana)

	Healium_DebugPrint("Mana: ", Mana, " MaxMana: ", MaxMana)
	
	if UnitIsDeadOrGhost(unitName) then
		Mana = 0
	end
	
	local grayBar 
	
	if unitName == "player" then 
		grayBar = MaxMana == 0
		-- Can't use MaxMana to properly tell if a unit can have mana. 
		-- It will work fine if you're the player, but it will not work correctly for others when their primary power is not mana. For others it will always report their current Mana as 0, when their primary power is not mana.
		-- This check here prevents stuff like showing gray bar for yourself if you are elemental shaman
	else
		local _, powerType = UnitPowerType(unitName)
		if powerType ~= "MANA" then 
			grayBar = true
		end
	end

	if grayBar then
		-- unit can't have mana so set to gray mana bar
		if (NamePlate.showingMana) then
			Healium_DebugPrint("Graying out manabar for " , unitName)
			NamePlate.ManaBar:SetStatusBarColor( .5, .5, .5 )
			NamePlate.ManaBar:SetMinMaxValues(0,1)
			NamePlate.ManaBar:SetValue(1)
			NamePlate.showingMana = nil
		end
	else
		if not NamePlate.showingMana then
			Healium_DebugPrint("Configuring manabar for " , unitName)
			NamePlate.ManaBar:SetStatusBarColor(unpack(Healium.Colors.ManaFill))
			NamePlate.showingMana = true				
		end
		NamePlate.ManaBar:SetMinMaxValues(0,MaxMana)
		NamePlate.ManaBar:SetValue(Mana)
		Healium_DebugPrint("Set ManaBar to: ", Mana, " MaxMana: ", MaxMana)		
	end
end

function Healium_UpdateShowMana()
	if Healium.ShowMana then
		HealiumFrame:RegisterEvent("UNIT_POWER_UPDATE")
		HealiumFrame:RegisterEvent("UNIT_DISPLAYPOWER")		
	else
		HealiumFrame:UnregisterEvent("UNIT_POWER_UPDATE")	
		HealiumFrame:UnregisterEvent("UNIT_DISPLAYPOWER")				
	end

	for _, k in ipairs(Healium_Frames) do
		if (k.TargetUnit) then
			Healium_UpdateUnitMana(k.TargetUnit, k)
		end
	end

	Healium_UpdateBarLayout()
end

function Healium_UpdateShowBuffs()
	Healium_RefreshAuraContainers()
end

function Healium_UpdateShowAbsorbs()
	-- pcall: registering an event this client doesn't have is an error.
	if Healium.ShowAbsorbs then
		pcall(HealiumFrame.RegisterEvent, HealiumFrame, "UNIT_ABSORB_AMOUNT_CHANGED")
	else
		pcall(HealiumFrame.UnregisterEvent, HealiumFrame, "UNIT_ABSORB_AMOUNT_CHANGED")
	end

	for _, frame in ipairs(Healium_Frames) do
		for _, bar in ipairs(frame.AbsorbBars) do bar:SetShown(Healium.ShowAbsorbs and true or false) end
		Healium_UpdateUnitHealth(frame.TargetUnit, frame)
	end
end

-- Re-applies every configured bar colour to every unit button.
function Healium_UpdateBarColors()
	local colors = Healium.Colors
	for _, frame in ipairs(Healium_Frames) do
		frame.PredictBar:SetStatusBarColor(unpack(colors.IncomingHeals))
		frame.HealthBackground:SetColorTexture(unpack(colors.HealthBackground))
		frame.ManaBackground:SetColorTexture(unpack(colors.ManaBackground))
		for _, bar in ipairs(frame.AbsorbBars) do bar:SetStatusBarColor(unpack(colors.Absorb)) end
		frame.showingMana = nil -- forces the mana bar to recolour
		if frame.TargetUnit then
			Healium_UpdateUnitMana(frame.TargetUnit, frame)
			Healium_UpdateUnitHealth(frame.TargetUnit, frame)
		end
	end
end

function Healium_UpdateShowIncomingHeals()
	if Healium.ShowIncomingHeals then
		HealiumFrame:RegisterEvent("UNIT_HEAL_PREDICTION")
	else
		HealiumFrame:UnregisterEvent("UNIT_HEAL_PREDICTION")
	end

	for _, frame in ipairs(Healium_Frames) do
		if Healium.ShowIncomingHeals then
			frame.PredictBar:Show()
			Healium_UpdateUnitHealth(frame.TargetUnit, frame)
		else
			frame.PredictBar:Hide()
		end
	end
end

function Healium_UpdateUnitThreat(unitName, NamePlate)
	if not NamePlate then return end
	if not UnitExists(unitName) then return end
	
	if Healium.ShowThreat == nil then
		NamePlate.AggroBar:SetAlpha(0)	
		return
	end
	
	local status = UnitThreatSituation(unitName)

	if status and status > 1 then 
		local r, g, b
		r, g, b = GetThreatStatusColor(status) -- GetThreatStatusColor not on classic. Is on LK classic.		
		NamePlate.AggroBar:SetBackdropBorderColor(r,g,b,1)
		NamePlate.AggroBar:SetAlpha(1)
	else
		NamePlate.AggroBar:SetAlpha(0)
	end
end

function Healium_UpdateShowThreat()
	if Healium.ShowThreat then
		HealiumFrame:RegisterEvent("UNIT_THREAT_SITUATION_UPDATE")
	else
		HealiumFrame:UnregisterEvent("UNIT_THREAT_SITUATION_UPDATE")
	end

	for _, k in ipairs(Healium_Frames) do
		if (k.TargetUnit) then
			if Healium.ShowThreat then	
				Healium_UpdateUnitThreat(k.TargetUnit, k)
			else
				k.AggroBar:SetAlpha(0)				
			end
		end
	end
end


function Healium_UpdateUnitRole(unitName, NamePlate)
	if not NamePlate then return end
	if not UnitExists(unitName) then return end
	
	local icon = NamePlate.HealthBar.RoleIcon
	
	if not Healium.ShowRole then
		icon:Hide()
		NamePlate.HasRole = nil
		UpdateHealthBarText(NamePlate)
		return
	end
	
	local role = UnitGroupRolesAssigned(unitName);	
	if issecretvalue(role) then
		NamePlate.HasRole = nil
		icon:Hide()
		UpdateHealthBarText(NamePlate)
		return
	end
	
	if ( role == "TANK" or role == "HEALER" or role == "DAMAGER") then
		NamePlate.HasRole = true
		local enum = UnitGroupRolesAssignedEnum(unitName)
		if enum and not issecretvalue(enum) then
			icon:SetAtlas(GetMicroIconForRoleEnum(enum), TextureKitConstants.IgnoreAtlasSize);
			icon:Show()
		else
			NamePlate.HasRole = nil
			icon:Hide()
		end
	else
		NamePlate.HasRole = nil
		icon:Hide()
	end

	UpdateHealthBarText(NamePlate)
end

local function Healium_UpdateRoles()
	for _, k in ipairs(Healium_Frames) do
		if (k.TargetUnit) then
			Healium_UpdateUnitRole(k.TargetUnit, k)
		end
	end
end

function Healium_UpdateShowRole()
	if Healium.ShowRole then
		HealiumFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
	else
		HealiumFrame:UnregisterEvent("GROUP_ROSTER_UPDATE")
	end
	
	Healium_UpdateRoles()
end


local function Healium_UpdateRaidIcons()
	for _, k in ipairs(Healium_Frames) do
		Healium_UpdateRaidTargetIcon(k)
	end	
end

function Healium_UpdateShowRaidIcons()
	if Healium.ShowRaidIcons then
		HealiumFrame:RegisterEvent("RAID_TARGET_UPDATE")
	else
		HealiumFrame:UnregisterEvent("RAID_TARGET_UPDATE")
	end
	
	Healium_UpdateRaidIcons()
end

-- LibDBIcon's Show and Refresh re-anchor the button to the minimap, which would pull
-- it out of a button collector's grid, so they only run when something changed.
function Healium_UpdateShowMinimapButton()
	local icon = LibStub("LibDBIcon-1.0")
	if Healium_MMButton.db ~= Healium.MinimapIcon then
		-- "/hlm reset all" replaced the settings table
		icon:Refresh(Healium_AddonFolder, Healium.MinimapIcon)
	end

	Healium.MinimapIcon.hide = not Healium.ShowMinimapButton
	if Healium.ShowMinimapButton then
		if not Healium_MMButton:IsShown() then
			icon:Show(Healium_AddonFolder)
		end
	else
		icon:Hide(Healium_AddonFolder)
	end
end

function Healium_UpdateShowTargetFrame()
	if Healium.ShowTargetFrame then 
		Healium_DebugPrint("registering PLAYER_TARGET_CHANGED")	
		HealiumFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
	else
		Healium_DebugPrint("UNregistering PLAYER_TARGET_CHANGED")		
		HealiumFrame:UnregisterEvent("PLAYER_TARGET_CHANGED")	
	end
end

function Healium_UpdateShowFocusFrame()
	if Healium.ShowFocusFrame then 
		Healium_DebugPrint("registering PLAYER_FOCUS_CHANGED")
		HealiumFrame:RegisterEvent("PLAYER_FOCUS_CHANGED")
	else
		Healium_DebugPrint("UNregistering PLAYER_FOCUS_CHANGED")	
		HealiumFrame:UnregisterEvent("PLAYER_FOCUS_CHANGED")	
	end
end

local function GetSpellCount()
	local tabs = C_SpellBook.GetNumSpellBookSkillLines()

	if tabs == nil then return 0 end
	local name, texture, offset, numSpells
	local skillLineInfo = C_SpellBook.GetSpellBookSkillLineInfo(tabs)
	if skillLineInfo then
		offset = skillLineInfo.itemIndexOffset
		numSpells = skillLineInfo.numSpellBookItems
	end

	if offset == nil or numSpells == nil then return 0 end
	return offset + numSpells
end

local function GetSpellSlotID(spell, subtext)
	if spell == nil then return end
	--new check in MoP.
	--This is required because spells for other specs appear in the spell book and are disabled, and we don't want disabled spells appearing by default.
	--GetSpellInfo() will return nil for those disabled spells. 
	--Warning passing an index to GetSpellInfo() will still return a name for disabled spells, but passing the spell name causes it to return nil
	local name = Healium_GetSpellName(spell)
	if not name then
		return nil
	end

	Healium_DebugPrint("GetSpellSlotID: ", spell);	
	local count = GetSpellCount()
	local highestRankSlot
	
	for i = 1, count do
        local spellName, spellSubName 
		spellName, spellSubName = C_SpellBook.GetSpellBookItemName(i, Enum.SpellBookSpellBank.Player)

        if not spellName then
            break
        end
        if (spellName == spell) then
			local slotType
			local info = C_SpellBook.GetSpellBookItemInfo(i, Enum.SpellBookSpellBank.Player)
			--subtext = info.subName
			if (info.itemType == Enum.SpellBookItemType.FutureSpell) then
				break
			end
			 
			if (slotType == "FUTURESPELL") then 
				break
			end

			Healium_DebugPrint("spell: ", spellName, "subtext:", spellSubName);
			
			if not subtext then
				if Healium_IsForever then
					-- Ranked spells are ordered from lowest to highest. Keep scanning
					-- so an unranked selection resolves to the highest learned rank.
					highestRankSlot = i
				else
					return i
				end
			end
			
			if spellSubName == subtext then
				return i
			end
        end
		
        if (i > 300) then
            break
        end
    end
	
	return highestRankSlot
end

local function AddDiscoveredSpell(name, rank, slotID, icon, displayName)
	table.insert(Healium_Spell.Name, name)
	table.insert(Healium_Spell.Rank, rank or false)
	table.insert(Healium_Spell.ID, slotID)
	table.insert(Healium_Spell.Icon, icon)
	table.insert(Healium_Spell.DisplayName, displayName or name)
end

local function GetLearnedSpellRanks(wantedName)
	local entries = {}
	local seenRanks = {}
	local count = GetSpellCount()

	for slotID = 1, count do
		local spellName, spellSubName = C_SpellBook.GetSpellBookItemName(slotID, Enum.SpellBookSpellBank.Player)
		if spellName == wantedName then
			local info = C_SpellBook.GetSpellBookItemInfo(slotID, Enum.SpellBookSpellBank.Player)
			local isFutureSpell = info and info.itemType == Enum.SpellBookItemType.FutureSpell
			local rank = spellSubName ~= "" and spellSubName or nil
			local rankKey = rank or ""

			if not isFutureSpell and not seenRanks[rankKey] then
				seenRanks[rankKey] = true
				table.insert(entries, {
					slotID = slotID,
					rank = rank,
					spellID = info and info.spellID,
				})
			end
		end
	end

	return entries
end

-- Builds the dropdown catalog from the spells the character has learned.
-- Warning UpdateSpells() is a global function from Blizzard. 
local function Healium_UpdateSpells()
	Healium_Spell.Name = {}
	Healium_Spell.Rank = {}
	Healium_Spell.DisplayName = {}
	Healium_Spell.Icon = {}
	Healium_Spell.ID = {}

	for _, spellName in ipairs(Healium_Spell.BaseName) do
		if Healium_IsForever then
			local entries = GetLearnedSpellRanks(spellName)
			if #entries > 0 then
				local highest = entries[#entries]
				local icon = C_Spell.GetSpellTexture(highest.spellID or spellName)
				local hasRanks = false

				for _, entry in ipairs(entries) do
					if entry.rank then
						hasRanks = true
						break
					end
				end

				AddDiscoveredSpell(spellName, nil, highest.slotID, icon,
					hasRanks and (spellName .. " (Highest Rank)") or spellName)

				if hasRanks then
					for _, entry in ipairs(entries) do
						if entry.rank then
							local rankIcon = C_Spell.GetSpellTexture(entry.spellID or spellName) or icon
							AddDiscoveredSpell(spellName, entry.rank, entry.slotID, rankIcon,
								spellName .. " (" .. entry.rank .. ")")
						end
					end
				end
			end
		else
			local slotID = GetSpellSlotID(spellName)
			if slotID then
				AddDiscoveredSpell(spellName, nil, slotID, C_Spell.GetSpellTexture(spellName), spellName)
				Healium_DebugPrint("Found ID for Spell Name: " .. spellName .. " ID:" .. slotID)
			else
				Healium_DebugPrint("Could not find ID, Spell Name: ", spellName)
			end
		end
	end
	
	Healium_UpdateButtonAttributes()
end

-- does special checks for specific buffs/debuffs
function Healium_UpdateSpecialBuffs(unit)
	if Healium_UsesAuraContainers and Healium_UsesAuraContainers() then return end
	if C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() then return end

	if HealiumClass == "PRIEST" then 
		local Profile = Healium_GetProfile()
		
		for i=1, Profile.ButtonCount, 1 do				
		
			-- special check for Power Word: Shield		
			if Profile.SpellNames[i] == PWSName then 
				local units = Healium_Units[unit]

				if units then 	
					local name, _, _, _, weakendSoulduration, expirationTime, _, _, _, _, _, _, _, _, _ = AuraUtil.FindAuraByName(WeakendSoulName, unit)

					if name then 
						local startTime = expirationTime - weakendSoulduration										
				
						for _, frame in pairs(units) do 
							local button = frame.buttons[i]
							if button and button:IsShown() then
								button.cooldown:SetCooldown(startTime, weakendSoulduration)
							end
						end
					end
				end
			end
		end
		return
	end
	
	if HealiumClass == "DRUID" then
		local Profile = Healium_GetProfile()
		
		for i=1, Profile.ButtonCount, 1 do				
		
			-- special check for Swift Mend	
			if Profile.SpellNames[i] == SwiftMendName then 
				local units = Healium_Units[unit]

				if units then 	
					local buff1 = RejuvinationName and RejuvinationName ~= "" and AuraUtil.FindAuraByName(RejuvinationName, unit)
					local buff2 = RegrowthName and RegrowthName ~= "" and AuraUtil.FindAuraByName(RegrowthName, unit)
					local buff3 = WildGrowthName and WildGrowthName ~= "" and AuraUtil.FindAuraByName(WildGrowthName, unit)

					local enabled = buff1 or buff2 or buff3
					
					for _, frame in pairs(units) do 
						local button = frame.buttons[i]
						if button then
							if enabled then 
								button.icon.disabled = nil
								button.icon:SetVertexColor(1.0, 1.0, 1.0)
							else
								button.icon.disabled = true
								button.icon:SetVertexColor(0.4, 0.4, 0.4)
							end
						end
					end
					

				end
			end
		end
		return
		
	end	

end


-- Efficient cooldowns (Midnight-safe)
--
-- Midnight restricts direct use of cooldown start/duration/enabled values in combat ("secret values").
-- To remain combat-safe, we drive cooldown visuals using Blizzard-provided "duration objects"
-- and the Cooldown widget's SetCooldownFromDurationObject().

local function Healium_ApplyDurationObject(cooldownFrame, durObj)
	if not cooldownFrame then return end
	if not durObj then
		cooldownFrame:Hide()
		return
	end

	local ok = pcall(cooldownFrame.SetCooldownFromDurationObject, cooldownFrame, durObj)
	if ok then
		-- Preserve user's preference for numbers if possible
		pcall(cooldownFrame.SetDrawEdge, cooldownFrame, false)
		pcall(cooldownFrame.SetHideCountdownNumbers, cooldownFrame, false)
		cooldownFrame:Show()
	else
		cooldownFrame:Hide()
	end
end

local function Healium_ResolveSpellIDFromSlot(slotID)
	if not slotID then return nil end
	if not C_SpellBook or not C_SpellBook.GetSpellBookItemInfo then return nil end
	local info = C_SpellBook.GetSpellBookItemInfo(slotID, Enum.SpellBookSpellBank.Player)
	if info and info.spellID then
		return info.spellID
	end
	return nil
end

local function Healium_GetCooldownDurationObject(Profile, index)
	if not Profile or not Profile.SpellTypes then return nil end
	if not C_Spell or not C_Spell.GetSpellCooldownDuration then
		return nil
	end

	local stype = Profile.SpellTypes[index]

	if stype == Healium_Type_Spell or stype == nil then
		-- In Healium 3.0.0 Profile.IDs holds a spellbook slot index, not a global spellID.
		local slotOrID = Profile.IDs and Profile.IDs[index]
		local spellID = Healium_ResolveSpellIDFromSlot(slotOrID) or slotOrID
		local name = Profile.SpellNames and Profile.SpellNames[index]

		-- Prefer spellID (most reliable); fall back to name
		if spellID then
			return C_Spell.GetSpellCooldownDuration(spellID)
		end
		if name then
			return C_Spell.GetSpellCooldownDuration(name)
		end
		return nil
	end

	if stype == Healium_Type_Macro then
		local macroName = Profile.SpellNames and Profile.SpellNames[index]
		if not macroName then return nil end
		local spellName = GetMacroSpell(macroName)
		if spellName then
			return C_Spell.GetSpellCooldownDuration(spellName)
		end
		return nil
	end

	-- Items and action slots are intentionally not handled here to avoid restricted cooldown values.
	return nil
end

function Healium_UpdateButtonCooldownByUnitFrame(frame)
	local Profile = Healium_GetProfile()
	if not Profile then return end
	local count = Profile.ButtonCount or 0

	for i = 1, count do
		local button = frame.buttons and frame.buttons[i]
		if button and button.cooldown then
			local durObj = Healium_GetCooldownDurationObject(Profile, i)
			Healium_ApplyDurationObject(button.cooldown, durObj)
		end
	end
end

function Healium_UpdateButtonCooldownsByColumn(column)
	local Profile = Healium_GetProfile()
	if not Profile then return end

	-- Common call site: numeric column index
	if type(column) == "number" then
		for _, frame in ipairs(Healium_Frames) do
			local button = frame.buttons and frame.buttons[column]
			if button and button.cooldown then
				local durObj = Healium_GetCooldownDurationObject(Profile, column)
				Healium_ApplyDurationObject(button.cooldown, durObj)
			end
		end
		return
	end

	-- Alternate call site: pass the unit frame itself
	if type(column) == "table" and column.buttons then
		Healium_UpdateButtonCooldownByUnitFrame(column)
	end
end

function Healium_UpdateButtonCooldowns()
	for _, frame in ipairs(Healium_Frames) do
		Healium_UpdateButtonCooldownByUnitFrame(frame)
	end
end

function Healium_UpdateButtonIcon(button, texture)
	button.icon.disabled = nil
	
	if InCombatLockdown() then
		return
	end

	if (texture) then
		button.icon:SetTexture(texture)
	else
		button.icon:SetTexture("Interface/Icons/INV_Misc_QuestionMark")
	end		
end

function Healium_UpdateButtonIcons()
	if InCombatLockdown() then
		return
	end

	local Profile = Healium_GetProfile()
	for i=1, Healium_MaxButtons, 1 do
		local texture = Profile.SpellIcons[i]
		
		for _, k in ipairs(Healium_Frames) do
			local button = k.buttons[i]
			if button then 
				Healium_UpdateButtonIcon(button, texture)
			end
		end
   end
end

function Healium_SetButtonAttributes(button)
	-- update button.id even while in combat.
	-- This is needed because we use this for a number of things, including tooltips, and the IDs can now change while in combat due to spells dynamically changing.
	-- Spells (possibly not even configured in Healium) can dynamically change/rename, causing all other spellid to shift/change, so in those cases, we need to 
	-- update the button.id to keep on the same spell.
	-- This actually fixed a hard to find Druid bug in 5.0 with Hurricane changing to Astral Storm and causing some spellIDs to shift around.
	local Profile = Healium_GetProfile()	
	local index = button.index
	button.id = Profile.IDs[index]
	
	if InCombatLockdown() then
		return
	end
	
	local stype, spell, macro, item
	
	if Profile.SpellTypes[index] == Healium_Type_Macro then
		stype = "macro"
		macro = Profile.SpellNames[index]
	elseif Profile.SpellTypes[index] == Healium_Type_Item then
		stype = "item"
		item = Profile.SpellNames[index]
	else
		stype = "spell"
		--spell = Profile.SpellNames[index]
		local spellName = Profile.SpellNames[index]
		local spellSubtext = Profile.SpellRanks[index]
		spell = Healium_MakeRankedSpellName(spellName, spellSubtext)
	end
	
	
	button:SetAttribute("type", stype)
	button:SetAttribute("spell", spell)
	button:SetAttribute("macro", macro)
	button:SetAttribute("item", item)
end

function Healium_UpdateButtonAttributes()
	local Profile = Healium_GetProfile()
	
	for i=1, Healium_MaxButtons, 1 do
	
		-- update spell IDs
		if (Profile.SpellTypes[i] == nil) or (Profile.SpellTypes[i] == Healium_Type_Spell) then 
			local name = Profile.SpellNames[i]
			local subtext = Profile.SpellRanks[i]
			if name then 
				Profile.IDs[i] = GetSpellSlotID(name, subtext)
			end
		end
		
		for _,k in ipairs(Healium_Frames) do
			local button = k.buttons[i]
			if button then 
				Healium_SetButtonAttributes(button)
			end
		end
	end
	
	Healium_UpdateCures()
	if Healium_RefreshAuraContainers then
		Healium_RefreshAuraContainers()
	end
end

local function UpdateButtonVisibility(frame)
	if InCombatLockdown() then
		return
	end

	-- Hide all buttons
	for i=1, Healium_MaxButtons, 1 do 
		local button = frame.buttons[i]
		if button then 
			button:Hide()
		end
	end

	-- Show buttons.  The buttons will not actually show up unless their nameplate are visible so it's fine to show them like this.	
	local count = Healium_GetProfile().ButtonCount
	
	for i=1, count, 1 do 
		local button = frame.buttons[i]	
		if button then 
			button:Show()
		end
	end
end

function Healium_UpdateButtonVisibility()
	if InCombatLockdown() then
		return
	end
	
	for _,k in ipairs(Healium_Frames) do
		UpdateButtonVisibility(k)
	end
end

function Healium_UpdateButtons()
	Healium_UpdateButtonVisibility()
	Healium_UpdateButtonAttributes()
	Healium_UpdateButtonIcons()
end

function Healium_RangeCheckButton(button)
	local Profile = Healium_GetProfile()
	
	if (Profile.SpellTypes[button.index] == nil) or (Profile.SpellTypes[button.index] == Healium_Type_Spell) then 
		if (button.id) then
			local isUsable
			local noMana
			
			isUsable, noMana = C_Spell.IsSpellUsable(Profile.SpellNames[button.index])
				--Healium_DebugPrint(Profile.SpellNames[button.index] .. "usable: " .. tostring(isUsable) .. " noMana: " .. tostring(noMana))

			if noMana then
				button.icon:SetVertexColor(0.5, 0.5, 1.0)
			else
				if not button.icon.disabled then 
					button.icon:SetVertexColor(1.0, 1.0, 1.0)
				end
			end
			
			local inRange = C_Spell.IsSpellInRange(Profile.SpellNames[button.index], button:GetParent().TargetUnit)
				--Healium_DebugPrint(Profile.SpellNames[button.index] .. " target: " .. button:GetParent().TargetUnit .. " inRange: " ..  tostring(inRange))
			
			local hasRange = C_Spell.SpellHasRange(Profile.SpellNames[button.index])
				--Healium_DebugPrint(Profile.SpellNames[button.index] .. " hasRange: " .. tostring(hasRange))				

			if hasRange then
				if (inRange == false) or (inRange == 0) or (inRange == nil) then
					--Healium_DebugPrint("REDDING " .. Profile.SpellNames[button.index] .. " for " .. button:GetParent().TargetUnit)				
					button.icon:SetVertexColor(1.0, 0.3, 0.3)
				end
			end
		end
	end

	
	-- todo range check macros, and items
end

function Healium_UpdateRaidTargetIcon(frame)
	if (frame.TargetUnit) then
		if not UnitExists(frame.TargetUnit) then return end
		local index = GetRaidTargetIndex(frame.TargetUnit);
		if ( index  and Healium.ShowRaidIcons ) then
			SetRaidTargetIconTexture(frame.HealthBar.raidTargetIcon, index);
			frame.HealthBar.raidTargetIcon:Show();
		else
			frame.HealthBar.raidTargetIcon:Hide();
		end
	end
end

local function ApplyDefaults(currentValues, defaults)
    for key, value in pairs(defaults) do
        if currentValues[key] == nil then
            currentValues[key] = value
        end
    end
end
-- Sets persisted variables to their default, if they do not exist.
local function InitVariables()
	ApplyDefaults(Healium, HealiumDefaults)
	
	if HealiumGlobal.Friends == nil then
		HealiumGlobal.Friends = { }
	end

	-- Named, class-specific copies of button configurations. These are not
	-- active profiles; loading one copies it into the current specialization.
	if HealiumGlobal.ClassProfiles == nil then
		HealiumGlobal.ClassProfiles = { }
	end
	
	if Healium.Profiles == nil then
		Healium.Profiles = { }
	end

	Healium.Colors = Healium.Colors or { }
	for key, color in pairs(Healium_DefaultColors) do
		if Healium.Colors[key] == nil then
			Healium.Colors[key] = Healium_DeepCopy(color)
		end
	end

	-- LibDBIcon's saved state for the minimap button: { hide, minimapPos }
	if Healium.MinimapIcon == nil then
		Healium.MinimapIcon = { }
	end

	-- Healium.Profiles may exist at this point, but may not be fully inited
	local DefaultProfile = { 
		ButtonCount = DefaultButtonCount,
		PartyFrameOrder = "TANK_HEALER_DPS",
		SpellNames = { },
		SpellIcons = { },
		SpellTypes = { },
		SpellRanks = { },
		IDs = { },
	}

	-- Make sure all Profile member tables exist. This is needed since new tables get added over various releases, and since Profiles variable gets saved/recalled by wow, the values may or may not exist depending on what verison of wow was last used when saving the variable.
	for i = 1,5 do
		if Healium.Profiles[i] == nil then	
			Healium.Profiles[i] = Healium_DeepCopy(DefaultProfile)
		end

		if Healium.Profiles[i].PartyFrameOrder == nil then
			Healium.Profiles[i].PartyFrameOrder = DefaultProfile.PartyFrameOrder
		end

		-- SpellTypes was added in 2.0
		if Healium.Profiles[i].SpellTypes == nil then
			Healium.Profiles[i].SpellTypes = {}
		end

		-- IDs was added in 2.0
		if Healium.Profiles[i].IDs == nil then
			Healium.Profiles[i].IDs = {}
		end

		-- SpellRanks was added in 2.7.0
		if Healium.Profiles[i].SpellRanks == nil then 
			Healium.Profiles[i].SpellRanks = {}
		end
	end

	-- remove old saved variables
	HealiumDropDownButton = nil
	HealiumDropDownButtonIcon = nil
end

local function RefreshUIFromSettings()
	Healium_SetScale()
	Healium_UpdatePercentageVisibility()
	Healium_UpdateClassColors()
	Healium_UpdateOpaqueHealthbarBackgrounds()
	Healium_UpdateShowMana()
	Healium_UpdateShowIncomingHeals()
	Healium_UpdateShowAbsorbs()
	Healium_UpdateBarColors()
	Healium_UpdateRowSpacing()
	Healium_UpdateShowBuffs()
	Healium_UpdateShowThreat()
	Healium_UpdateShowRaidIcons()
	Healium_UpdateShowRole()
	Healium_UpdateUnitNames()
	Healium_UpdateShowMinimapButton()
	Healium_UpdateManaBanner()
	Healium_UpdateCloseButtons()
	Healium_UpdateHideCaptions()
	Healium_UpdateEnableClique()
	Healium_UpdateButtons()
	Healium_UpdatePartyFrameOrder()

	Healium_ShowHidePartyFrame()
	Healium_ShowHidePetsFrame()
	Healium_ShowHideMeFrame()
	Healium_ShowHideFriendsFrame()
	Healium_ShowHideDamagersFrame()
	Healium_ShowHideHealersFrame()
	Healium_ShowHideTanksFrame()
	Healium_ShowHideTargetFrame()
	Healium_ShowHideFocusFrame()
	for i = 1, 8 do
		Healium_ShowHideGroupFrame(i)
	end

	Healium_Update_ConfigPanel()
end

local function CanResetSettings()
	if InCombatLockdown() then
		Healium_Warn("Settings cannot be reset during combat.")
		return false
	end
	return true
end

function Healium_ResetCharacterSettings()
	if not CanResetSettings() then return false end

	local defaults = Healium_DeepCopy(HealiumDefaults)
	for key in pairs(Healium) do
		Healium[key] = nil
	end
	for key, value in pairs(defaults) do
		Healium[key] = value
	end

	InitVariables()
	RefreshUIFromSettings()
	return true
end

function Healium_ResetProfiles()
	if not CanResetSettings() then return false end

	Healium.Profiles = {}
	InitVariables()
	RefreshUIFromSettings()
	return true
end

function Healium_OnEvent(frame, event, ...)
	local arg1 = select(1, ...)
	local arg2 = select(2, ...)

	-------------------------------------------------------------
	-- [[ Update Unit Health Display Whenever Their HP Changes ]]
	-------------------------------------------------------------
    if (event == "UNIT_HEALTH") or (event == "UNIT_MAXHEALTH") or (event == "UNIT_HEAL_PREDICTION") or (event == "UNIT_HEALTH_FREQUENT") or (event == "UNIT_ABSORB_AMOUNT_CHANGED") then
--		if (not HealiumActive) then return 0 end
		
		if Healium_Units[arg1] then
			for _,v  in pairs(Healium_Units[arg1]) do
				Healium_UpdateUnitHealth(arg1, v)
			end
		end
		return
	end

	if event == "UNIT_DISPLAYPOWER" then
		if Healium_Units[arg1] then
			for i,v  in pairs(Healium_Units[arg1]) do
				Healium_UpdateUnitMana(arg1, v)
			end
		end
		return
	end
	
    if event == "UNIT_POWER_UPDATE" then
		if (arg2 == "MANA") and Healium_Units[arg1] then
			for _,v  in pairs(Healium_Units[arg1]) do
				Healium_UpdateUnitMana(arg1, v)
			end
		end
		return
	end
	
	if (event == "UNIT_THREAT_SITUATION_UPDATE") and Healium.ShowThreat then
		if Healium_Units[arg1] then
			for _,v  in pairs(Healium_Units[arg1]) do
				Healium_UpdateUnitThreat(arg1, v)
			end
		end
		return
	end
	
	if (event == "SPELL_UPDATE_COOLDOWN" or event == "ACTIONBAR_UPDATE_COOLDOWN" or event == "BAG_UPDATE_COOLDOWN" or event == "SPELL_UPDATE_CHARGES") and Healium.EnableCooldowns then
		Healium_UpdateButtonCooldowns()
		return
	end
		
	if event == "PLAYER_REGEN_ENABLED" then
		Healium_UpdatePartyFrameOrder()
		for _,v in ipairs(Healium_FixNameplates) do

			if v.fixCreateButtons then 
				Healium_CreateButtonsForNameplate(v)
				UpdateButtonVisibility(v)
				v.fixCreateButtons = nil
			end
			
			if v.fixLayout then
				v.fixLayout = nil
				Healium_ApplyBarLayout(v)
			end
		end
		
		Healium_FixNameplates = {}
		if Healium_RefreshAuraContainers then
			Healium_RefreshAuraContainers()
		end
		return
	end
	
	if event == "UNIT_SPELLCAST_SENT" then
		if issecretvalue(arg2) then 
			return 
		end
	
		if (arg2 == ActivatePrimarySpecSpellName) or (arg2 == ActivateSecondarySpecSpellName) then
--		DEFAULT_CHAT_FRAME:AddMessage("Healium Debug: Respecing Start")
			frame.Respecing = true
			return
		end
	end

	if (event == "UNIT_SPELLCAST_INTERRUPTED") or (event == "UNIT_SPELLCAST_SUCCEEDED") then
		if issecretvalue(arg2) then 
			return 
		end

		if (arg2 == ActivatePrimarySpecSpellName) or (arg2 == ActivateSecondarySpecSpellName) then
	--		DEFAULT_CHAT_FRAME:AddMessage("Healium Debug: Respecing Interrupt or succeeded")
			frame.Respecing = nil
		end
	end
	
	-- This is not sent during initialization during a reload
	if (event == "PLAYER_TALENT_UPDATE") then
		Healium_DebugPrint("PLAYER_TALENT_UPDATE")
		frame.Respecing = nil	
		
		-- mainly to reset cures.  
		Healium_InitSpells(HealiumClass, HealiumRace) 

		Healium_UpdateSpells()
		Healium_UpdateButtons()
		Healium_Update_ConfigPanel()
		Healium_UpdatePartyFrameOrder()
		return
	end

	if ((event == "SPELLS_CHANGED") and (not frame.Respecing)) then
		Healium_DebugPrint("SPELLS_CHANGED")
		Healium_InitSpells(HealiumClass, HealiumRace) -- I have observed swapping around talents not sending PLAYER_TALENT_UPDATE, but instead sending SPELLS_CHANGED, so we need to call this here to handle the case the talent effects cures	
		Healium_UpdateSpells()
		Healium_UpdateButtons()
	end
	
	if ((event == "PLAYER_ENTERING_WORLD") and (not frame.Respecing)) then
		stable = true
		Healium_DebugPrint("PLAYER_ENTERING_WORLD")
		-- Populate the Healium_Spell Table with ID and Icon data.
		Healium_UpdateSpells()
	end
	
	if (event == "RAID_TARGET_UPDATE") and Healium.ShowRaidIcons then
		Healium_UpdateRaidIcons()
		return		
	end
	
	if event == "UNIT_NAME_UPDATE" then
		if Healium_Units[arg1] then
			local playerName = Healium_GetPlayerName(arg1)
			for _,v  in pairs(Healium_Units[arg1]) do
				v.HealthBar.name:SetText(playerName)			
			end
		end
		return
	end
	
	if (event == "GROUP_ROSTER_UPDATE") and Healium.ShowRole then
		Healium_UpdateRoles()
		return
	end
	
	if (event == "PLAYER_TARGET_CHANGED") and Healium.ShowTargetFrame then
		Healium_DebugPrint("PLAYER_TARGET_CHANGED")
		Healium_UpdateTargetFrame()
		return
	end
	
	if (event == "PLAYER_FOCUS_CHANGED") and Healium.ShowFocusFrame then
		Healium_DebugPrint("PLAYER_FOCUS_CHANGED")
		Healium_UpdateFocusFrame()
		return
	end

	if (event == "PET_BATTLE_OPENING_START") then 
		--Healium_DebugPrint("PET_BATTLE_OPENING_START")	
		Healium_ToggleAllFrames(true, true)
	end
	
	if (event == "PET_BATTLE_CLOSE") then 
		--Healium_DebugPrint("PET_BATTLE_CLOSE")		
		Healium_ToggleAllFrames(false, true)	
	end
	
	-- Use this ADDON_LOADED event instead of VARIABLES_LOADED.
	-- ADDON_LOADED will not be called until the variables are loaded.
	if ((event == "ADDON_LOADED") and (arg1 == Healium_AddonFolder)) then
		Healium_DebugPrint("ADDON_LOADED")

		-- The original Healium defines the same globals and frame names.
		if C_AddOns.GetAddOnEnableState("Healium", UnitName("player")) > 0 then
			Healium_Warn("The original Healium addon is also enabled. Disable it, then /reload, to use " .. Healium_AddonName .. ".")
		end

		InitVariables()
		Healium_InitSpells(HealiumClass, HealiumRace) 		
		Healium_CreateMiniMapButton()
		Healium_UpdateShowMinimapButton()
		Healium_CreateConfigPanel(HealiumClass, Healium_Version)
		Healium_CreateManaBanner()
		Healium_InitSlashCommands()
		Healium_InitMenu()		
		Healium_CreateUnitFrames()
		Healium_SetScale()		
		Healium_UpdateClassColors()
		Healium_UpdateShowMana()
		Healium_UpdateShowIncomingHeals()
		Healium_UpdateShowAbsorbs()
		Healium_UpdateBarColors()
		Healium_UpdateRowSpacing()
		Healium_UpdateShowBuffs()
		Healium_UpdateFriends()
		Healium_UpdateShowThreat()
		Healium_UpdateShowRaidIcons()
		Healium_UpdateButtons()		
		Healium_UpdateShowRole()	
		LoadedTime = GetTime()
		return
	end	
	
	if (event == "PLAYER_LOGIN") then
		-- moving the showing of frames to here from ADDON_LOADED to try to overcome units not being shown right after player logs in 
		Healium_DebugPrint("PLAYER_LOGIN")  

		Healium_ShowHidePartyFrame()
		Healium_ShowHidePetsFrame()
		Healium_ShowHideMeFrame()
		Healium_ShowHideDamagersFrame()
		Healium_ShowHideHealersFrame()
		Healium_ShowHideTanksFrame()
		Healium_ShowHideFriendsFrame()
		Healium_ShowHideTargetFrame()
		Healium_ShowHideFocusFrame()
		
		for i=1, 8, 1 do
			Healium_ShowHideGroupFrame(i)
		end

		if Healium.EnableCooldowns then
			Healium_UpdateButtonCooldowns()
		end

		return
	end
end
