-- Low-mana banner and one-key party announce.
--
-- Forever keeps the player's mana secret, so Lua can't check "below 20%" itself. The
-- banner's LOW MANA and OOM texts get their alpha from step curves on UnitPowerPercent,
-- so the game makes the comparison. When mana is readable (no secrets), plain Lua does
-- it instead. Addons may only talk in chat on a key press or click, and can't read the
-- banner back, so there are two announces: low mana and OOM.
local _, ns = ...

local LOW_THRESHOLD, OOM_THRESHOLD = 0.20, 0.10
local MESSAGES = {
	LOW = "Mana getting low",
	OOM = "OOM - Don't pull, I need to drink!",
}

local banner
local curves
local disabled -- set when this client can't drive the banner at all

BINDING_HEADER_HEALIUMFOREVER = "Healium Forever"
BINDING_NAME_HEALIUMFOREVER_ANNOUNCE_LOW = "Announce low mana"
BINDING_NAME_HEALIUMFOREVER_ANNOUNCE_OOM = "Announce out of mana"

local function IsSecret(value) return issecretvalue and issecretvalue(value) end

-- Step curves: input is the mana fraction (0-1), output is an alpha (0 or 1).
local function StepCurve(points)
	local curve = C_CurveUtil.CreateCurve()
	curve:SetType(Enum.LuaCurveType.Step)
	for _, point in ipairs(points) do curve:AddPoint(point[1], point[2]) end
	return curve
end

local function BuildCurves()
	if not (C_CurveUtil and C_CurveUtil.CreateCurve and UnitPowerPercent) then return nil end
	local ok, built = pcall(function()
		return {
			any = StepCurve({ { 0, 1 }, { LOW_THRESHOLD, 0 } }),
			low = StepCurve({ { 0, 0 }, { OOM_THRESHOLD, 1 }, { LOW_THRESHOLD, 0 } }),
			oom = StepCurve({ { 0, 1 }, { OOM_THRESHOLD, 0 } }),
		}
	end)
	return ok and built or nil
end

-- Readable mana as numbers, or nil when the game keeps it secret.
local function ReadableMana()
	local mana = UnitPower("player", Enum.PowerType.Mana)
	local maxMana = UnitPowerMax("player", Enum.PowerType.Mana)
	if IsSecret(mana) or IsSecret(maxMana) or not maxMana or maxMana == 0 then return end
	return mana, maxMana
end

local function SetLevels(any, low, oom)
	banner:SetAlpha(any)
	banner.low:SetAlpha(low)
	banner.oom:SetAlpha(oom)
end

local function UpdateLevels()
	local mana, maxMana = ReadableMana()
	if mana then
		local fraction = mana / maxMana
		SetLevels(fraction < LOW_THRESHOLD and 1 or 0,
			(fraction >= OOM_THRESHOLD and fraction < LOW_THRESHOLD) and 1 or 0,
			fraction < OOM_THRESHOLD and 1 or 0)
		banner.percent:SetFormattedText("%.0f%%", fraction * 100)
		return
	end
	if not curves then
		disabled = true
		return
	end
	local power = Enum.PowerType.Mana
	SetLevels(UnitPowerPercent("player", power, false, curves.any),
		UnitPowerPercent("player", power, false, curves.low),
		UnitPowerPercent("player", power, false, curves.oom))
	banner.percent:SetFormattedText("%.0f%%", UnitPowerPercent("player", power, false, CurveConstants.ScaleTo100))
end

local function Update()
	if disabled then return end
	local wanted = Healium.ShowManaBanner and IsInGroup() and UnitPowerMax("player", Enum.PowerType.Mana) ~= 0
	if not wanted and Healium.ManaBannerUnlocked then wanted = true end
	banner:SetShown(wanted and true or false)
	if not wanted then return end

	local ok, err = pcall(UpdateLevels)
	if not ok then disabled = true; Healium_DebugPrint("Mana banner unavailable: ", err) end
	if disabled then
		banner:Hide()
		return
	end
	banner.percent:SetShown(Healium.ShowManaBannerPercent and true or false)
	-- While unlocked for moving, show the banner whatever the mana.
	if Healium.ManaBannerUnlocked then SetLevels(1, 1, 0) end
end

---------------------------------------------------------------- announce
local function ChatChannel()
	if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
	if IsInGroup() then return "PARTY" end
end

-- level: "LOW" or "OOM". Adds the numbers only when the game lets the addon read them.
function Healium_AnnounceMana(level)
	local channel = ChatChannel()
	if not channel then
		Healium_Print("You're not in a group.")
		return
	end
	local message = MESSAGES[level]
	local mana, maxMana = ReadableMana()
	if mana then
		message = string.format("%s %.0f%% | %d / %d", message, mana / maxMana * 100, mana, maxMana)
	end
	if C_ChatInfo and C_ChatInfo.SendChatMessage then
		C_ChatInfo.SendChatMessage(message, channel)
	else
		SendChatMessage(message, channel)
	end
end

---------------------------------------------------------------- banner frame
local function SavePosition(self)
	local point, _, relativePoint, x, y = self:GetPoint(1)
	Healium.ManaBannerPoint = { point = point, relativePoint = relativePoint, x = x, y = y }
end

local function PlaceBanner()
	local p = Healium.ManaBannerPoint
	banner:ClearAllPoints()
	if p then
		banner:SetPoint(p.point, UIParent, p.relativePoint, p.x, p.y)
	else
		banner:SetPoint("TOP", UIParent, "TOP", 0, -180)
	end
end

function Healium_CreateManaBanner()
	curves = BuildCurves()
	local UI = ns.UI
	banner = CreateFrame("Button", "HealiumManaBanner", UIParent, BackdropTemplateMixin and "BackdropTemplate")
	banner:SetSize(220, 44)
	banner:SetFrameStrata("HIGH")
	banner:SetClampedToScreen(true)
	banner:SetMovable(true)
	banner:RegisterForDrag("LeftButton")
	banner:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	UI.Panel(banner, 0.8)

	banner.low = UI.Text(banner, 18)
	banner.low:SetPoint("CENTER", 0, 4)
	banner.low:SetText("LOW MANA")
	banner.low:SetTextColor(1, 0.6, 0.1)
	banner.oom = UI.Text(banner, 18)
	banner.oom:SetPoint("CENTER", 0, 4)
	banner.oom:SetText("OOM")
	banner.oom:SetTextColor(1, 0.2, 0.2)
	banner.percent = UI.Text(banner, 11)
	banner.percent:SetPoint("BOTTOM", 0, 4)

	banner:SetScript("OnClick", function(_, mouseButton)
		Healium_AnnounceMana(mouseButton == "RightButton" and "OOM" or "LOW")
	end)
	banner:SetScript("OnDragStart", function(self)
		if Healium.ManaBannerUnlocked then self:StartMoving() end
	end)
	banner:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		SavePosition(self)
	end)
	banner:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:AddLine(Healium_AddonColoredName .. " mana banner")
		GameTooltip:AddLine("|cFF55FF55Left-click|r Tell the party: " .. MESSAGES.LOW, 1, 1, 1)
		GameTooltip:AddLine("|cFF55FF55Right-click|r Tell the party: " .. MESSAGES.OOM, 1, 1, 1)
		GameTooltip:AddLine("Key bindings: Options > Keybindings > Healium Forever", 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	banner:SetScript("OnLeave", function() GameTooltip:Hide() end)

	banner:SetScript("OnEvent", function(_, event, unit, powerType)
		if (event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER") and (unit ~= "player" or powerType ~= "MANA") then return end
		Update()
	end)
	for _, event in ipairs({ "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "UNIT_DISPLAYPOWER" }) do
		banner:RegisterEvent(event)
	end

	PlaceBanner()
	Update()
end

-- Re-reads the banner settings: on/off, percentage, unlocked for moving.
function Healium_UpdateManaBanner()
	if banner then Update() end
end

function Healium_ResetManaBanner()
	Healium.ManaBannerPoint = nil
	if banner then PlaceBanner() end
end
