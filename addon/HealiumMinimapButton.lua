-- The minimap button, made with LibDBIcon so minimap button collectors (EllesmereUI's
-- drawer among them) handle it like every other addon's button. Its position and
-- dragging belong to LibDBIcon or the collector: this file never moves, re-parents,
-- hides or re-scripts the button itself.
local LDB = LibStub("LibDataBroker-1.1")
local LDBIcon = LibStub("LibDBIcon-1.0")

local ICON = "Interface/Icons/Spell_Holy_LayOnHands"

local function OnClick(button, mouseButton)
	if mouseButton == "RightButton" then
		Healium_ShowConfigPanel()
	elseif IsShiftKeyDown() then
		Healium_ToggleAllFrames()
	else
		Lib_ToggleDropDownMenu(1, nil, HealiumMenu, button, 0, 0)
	end
end

local function OnTooltipShow(tooltip)
	tooltip:AddLine(Healium_AddonColoredName)
	tooltip:AddLine("|cFF55FF55Left-click|r " .. Healium_AddonName .. " menu", 1, 1, 1)
	tooltip:AddLine("|cFF55FF55Shift-left-click|r Show or hide frames", 1, 1, 1)
	tooltip:AddLine("|cFF55FF55Right-click|r Settings", 1, 1, 1)
	tooltip:AddLine("|cFF55FF55Drag|r Move this button", 1, 1, 1)
end

function Healium_CreateMiniMapButton()
	local launcher = LDB:NewDataObject(Healium_AddonFolder, {
		type = "launcher",
		label = Healium_AddonName,
		icon = ICON,
		OnClick = OnClick,
		OnTooltipShow = OnTooltipShow,
	})
	Healium.MinimapIcon.hide = not Healium.ShowMinimapButton
	LDBIcon:Register(Healium_AddonFolder, launcher, Healium.MinimapIcon)
	Healium_MMButton = LDBIcon:GetMinimapButton(Healium_AddonFolder)
end
