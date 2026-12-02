-- luacheck config. WoW has no luacheck standard library, so the globals below are a
-- snapshot of what the addon used when linting was added. A global that isn't listed
-- here is reported, which catches typos; add real WoW API names as new code needs them.
std = "lua51"
max_line_length = false
exclude_files = { "original/**", "release/**", "addon/UIDropDownMenu.lua", "addon/libs/**" }
ignore = {
	"212", -- unused arguments: normal in WoW script and event callbacks
	"61.", "621", -- whitespace and indentation: the upstream Healium code mixes tabs and spaces
}

-- Globals the addon defines (shared between its files and with the game).
globals = {
	"Healium_DefaultColors", "Healium_UpdateBarColors", "Healium_UpdateRowSpacing", "Healium_UpdateShowAbsorbs",
	"BINDING_HEADER_HEALIUMFOREVER", "BINDING_NAME_HEALIUMFOREVER_ANNOUNCE_LOW", "BINDING_NAME_HEALIUMFOREVER_ANNOUNCE_OOM",
	"Healium_AnnounceMana", "Healium_CreateManaBanner", "Healium_ResetManaBanner", "Healium_UpdateManaBanner",
	"Healium_ApplyBarLayout", "Healium_UpdateBarLayout",
	"ClickCastFrames", "CureName", "Healium", "HealiumDropDownButton", "HealiumDropDownButtonIcon",
	"HealiumGlobal", "HealiumMenu", "HealiumUnitFrames_Button_OnAttributeChanged",
	"HealiumUnitFrames_Button_OnHide", "HealiumUnitFrames_Button_OnLoad",
	"HealiumUnitFrames_Button_OnMouseDown", "HealiumUnitFrames_Button_OnMouseUp",
	"HealiumUnitFrames_Button_OnShow", "HealiumUnitFrames_OnEnter", "HealiumUnitFrames_OnLeave",
	"HealiumUnitFrames_OnMouseDown", "HealiumUnitFrames_OnMouseUp", "HealiumUnitFrames_ShowHideFrame",
	"Healium_AddonColor", "Healium_AddonColoredName", "Healium_AddonFolder", "Healium_AddonName",
	"Healium_ApplyFrameLayout", "Healium_CanCureDebuff", "Healium_CaptureFrameLayout",
	"Healium_CreateButtonsForNameplate", "Healium_CreateConfigPanel", "Healium_CreateMiniMapButton",
	"Healium_CreateUnitFrames", "Healium_DebuffTypeColor", "Healium_Debug", "Healium_DebugCures",
	"Healium_DebugPrint", "Healium_DeepCopy", "Healium_FixNameplates", "Healium_Frames",
	"Healium_GetCureDispelTypes", "Healium_GetPlayerName", "Healium_GetProfile",
	"Healium_GetSpecialization", "Healium_GetSpellName", "Healium_HealButton_OnDragStart",
	"Healium_HealButton_OnEnter", "Healium_HealButton_OnEvent", "Healium_HealButton_OnLeave",
	"Healium_HealButton_OnLoad", "Healium_HealButton_OnReceiveDrag", "Healium_HealButton_OnUpdate",
	"Healium_HideAllRaidFrames", "Healium_InitMenu", "Healium_InitSlashCommands",
	"Healium_InitSpells", "Healium_IsForever", "Healium_MMButton", "Healium_MakeRankedSpellName",
	"Healium_ManaStatusBar_OnLoad", "Healium_MaxButtons", "Healium_MaxClassSpells", "Healium_OnEvent",
	"Healium_OnLoad", "Healium_Print", "Healium_RangeCheckButton", "Healium_RefreshAuraContainers",
	"Healium_ResetAllFramePositions", "Healium_ResetCharacterSettings", "Healium_ResetProfiles",
	"Healium_RunProbe", "Healium_SetButtonAttributes", "Healium_SetButtonCount",
	"Healium_SetProfileItem", "Healium_SetProfileMacro", "Healium_SetProfileSpell",
	"Healium_SetScale", "Healium_Show10ManRaidFrames", "Healium_Show25ManRaidFrames",
	"Healium_Show40ManRaidFrames", "Healium_ShowAllRaidFramesWithMembers", "Healium_ShowConfigPanel",
	"Healium_ShowDebuffButtons", "Healium_ShowHideDamagersFrame", "Healium_ShowHideFocusFrame",
	"Healium_ShowHideFriendsFrame", "Healium_ShowHideGroupFrame", "Healium_ShowHideHealersFrame",
	"Healium_ShowHideMeFrame", "Healium_ShowHidePartyFrame", "Healium_ShowHidePetsFrame",
	"Healium_ShowHideTanksFrame", "Healium_ShowHideTargetFrame", "Healium_ShownFrames",
	"Healium_Slash", "Healium_SlashCmdHandler", "Healium_Spell", "Healium_TableLength",
	"Healium_ToggleAllFrames", "Healium_Type_Item", "Healium_Type_Macro", "Healium_Type_Spell",
	"Healium_Units", "Healium_UpdateButtonAttributes", "Healium_UpdateButtonCooldownByUnitFrame",
	"Healium_UpdateButtonCooldowns", "Healium_UpdateButtonCooldownsByColumn",
	"Healium_UpdateButtonIcon", "Healium_UpdateButtonIcons", "Healium_UpdateButtonVisibility",
	"Healium_UpdateButtons", "Healium_UpdateClassColors", "Healium_UpdateCloseButtons",
	"Healium_UpdateCures", "Healium_UpdateEnableClique", "Healium_UpdateEnableDebuffs",
	"Healium_UpdateFocusFrame", "Healium_UpdateFriends", "Healium_UpdateHideCaptions",
	"Healium_UpdateOpaqueHealthbarBackgrounds",
	"Healium_UpdatePartyFrameOrder", "Healium_UpdatePercentageVisibility",
	"Healium_UpdateRaidTargetIcon", "Healium_UpdateShowBuffs", "Healium_UpdateShowFocusFrame",
	"Healium_UpdateShowIncomingHeals", "Healium_UpdateShowMana", "Healium_UpdateShowMinimapButton",
	"Healium_UpdateShowRaidIcons", "Healium_UpdateShowRole", "Healium_UpdateShowTargetFrame",
	"Healium_UpdateShowThreat", "Healium_UpdateSpecialBuffs", "Healium_UpdateTargetFrame",
	"Healium_UpdateUnitHealth", "Healium_UpdateUnitMana", "Healium_UpdateUnitName",
	"Healium_UpdateUnitNames", "Healium_UpdateUnitRole", "Healium_UpdateUnitThreat",
	"Healium_Update_ConfigPanel", "Healium_UsesAuraContainers", "Healium_Version", "Healium_Warn",
	"LoadedTime", "SLASH_HEALIUM1", "SlashCmdList", "StaticPopupDialogs", "button", "name",
}

-- Game API and constants the addon reads.
read_globals = {
	"C_UnitAuras",
	"ColorPickerFrame", "UnitGetTotalAbsorbs",
	"C_CurveUtil", "LE_PARTY_CATEGORY_INSTANCE",
	"ACCEPT", "AnchorUtil", "AuraUtil", "BackdropTemplateMixin", "ButtonFrameTemplate_HideButtonBar",
	"ButtonFrameTemplate_HidePortrait", "CANCEL", "CLASS_ICON_TCOORDS", "C_AddOns", "C_ChatInfo",
	"C_CurveUtil", "C_Item", "C_Secrets", "C_Spell", "C_SpellBook", "C_Timer", "C_XMLUtil",
	"ClearCursor", "CreateColor", "CreateFrame", "CurveConstants", "DEFAULT_CHAT_FRAME",
	"DevTools_Dump", "EllesmereUI", "Enum", "GRAY_FONT_COLOR", "GameTooltip",
	"GameTooltip_SetDefaultAnchor", "GetBuildInfo", "GetCursorInfo", "GetItemInfo", "GetMacroInfo",
	"GetMacroSpell", "GetMicroIconForRoleEnum", "GetRaidRosterInfo", "GetRaidTargetIndex",
	"GetSpecialization", "GetThreatStatusColor", "GetTime", "HideUIPanel", "InCombatLockdown",
	"IsAddOnLoaded", "IsInGroup", "IsInInstance", "IsPlayerSpell", "IsShiftKeyDown", "LATER",
	"LIB_UIDROPDOWNMENU_MENU_VALUE", "LibStub", "Lib_ToggleDropDownMenu",
	"Lib_UIDropDownMenu_AddButton", "Lib_UIDropDownMenu_CreateInfo", "Lib_UIDropDownMenu_Initialize",
	"Lib_UIDropDownMenu_SetSelectedValue", "Lib_UIDropDownMenu_SetText",
	"Lib_UIDropDownMenu_SetWidth", "LoadAddOn", "Minimap", "Mixin", "NO", "NORMAL_FONT_COLOR",
	"PickupItem", "PickupMacro", "PowerBarColor", "RAID_CLASS_COLORS", "RELOADUI",
	"RegisterUnitWatch", "ReloadUI", "STANDARD_TEXT_FONT", "SecureButton_GetUnit", "SendChatMessage",
	"SetRaidTargetIconTexture", "Settings", "SettingsPanel", "StaticPopup_Show",
	"TextureKitConstants", "UIParent", "UnitClass", "UnitExists", "UnitGetIncomingHeals",
	"UnitGroupRolesAssigned", "UnitGroupRolesAssignedEnum", "UnitHealth", "UnitHealthMax",
	"UnitHealthPercent", "UnitIsDeadOrGhost", "UnitName", "UnitPower", "UnitPowerMax",
	"UnitPowerPercent", "UnitPowerType", "UnitRace", "UnitThreatSituation", "YES", "date", "floor",
	"format", "issecretvalue", "strtrim", "strupper",
}

-- The smoke test defines the fake game API as globals.
files["tests/smoke.lua"] = { allow_defined = true, ignore = { "131", "142", "143" } }
files["addon/Healium.lua"] = { ignore = { "211", "213", "221", "231", "432" } } -- unused locals in the upstream code
files["addon/HealiumHealButton.lua"] = { ignore = { "211" } } -- unused locals in the upstream code
files["addon/HealiumMenu.lua"] = { ignore = { "213" } } -- unused locals in the upstream code
files["addon/HealiumSlashCommands.lua"] = { ignore = { "211", "213", "231" } } -- unused locals in the upstream code
files["addon/HealiumSpells.lua"] = { ignore = { "213" } } -- unused locals in the upstream code
files["addon/HealiumUnitFrames.lua"] = { ignore = { "211", "213" } } -- unused locals in the upstream code
