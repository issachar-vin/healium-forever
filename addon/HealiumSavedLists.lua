-- Button Profiles and Frame Layouts: named, saved copies the player can add, overwrite,
-- load, rename and delete. Both work the same way, so one SavedList drives both; the
-- settings window draws them. Behaviour and messages are unchanged from Healium.
local _, ns = ...

StaticPopupDialogs["HEALIUM_PROFILE_NAME"] = {
	text = "%s",
	button1 = ACCEPT,
	button2 = CANCEL,
	hasEditBox = true,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
	OnShow = function(self, data)
		self.EditBox:SetMaxLetters(40)
		self.EditBox:SetText(data.initialName or "")
		self.EditBox:HighlightText()
		self.EditBox:SetFocus()
	end,
	OnAccept = function(self, data)
		data.callback(self.EditBox:GetText())
	end,
	EditBoxOnEnterPressed = function(editBox)
		local dialog = editBox:GetParent()
		dialog.Buttons[1]:Click()
	end,
	EditBoxOnEscapePressed = function(editBox)
		editBox:GetParent():Hide()
	end,
}

StaticPopupDialogs["HEALIUM_PROFILE_CONFIRM"] = {
	text = "%s",
	button1 = YES,
	button2 = NO,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
	OnAccept = function(_, data) data.callback() end,
}

StaticPopupDialogs["HEALIUM_PROFILE_OVERWRITE"] = {
	text = "%s",
	button1 = "Overwrite",
	button2 = CANCEL,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
	OnAccept = function(_, data) data.callback() end,
}

local function AskName(prompt, initialName, callback)
	StaticPopup_Show("HEALIUM_PROFILE_NAME", prompt, nil, { initialName = initialName, callback = callback })
end

local function Confirm(prompt, callback)
	StaticPopup_Show("HEALIUM_PROFILE_CONFIRM", prompt, nil, { callback = callback })
end

local function ConfirmOverwrite(prompt, callback)
	StaticPopup_Show("HEALIUM_PROFILE_OVERWRITE", prompt, nil, { callback = callback })
end

-- spec: {
--   noun        "button profile"
--   store()     the saved table, keyed by name
--   capture()   a copy of the current setup to save
--   apply(v)    loads a saved copy; returns true on success
--   fromWhat    "your current Healium button setup"
--   loadPrompt(name) the question asked before loading
--   deletePrompt shown after "Delete the saved <noun> '<name>'?"
--   loaded(name) status text after loading
-- }
-- Every action takes onDone(statusText, selectedName), called when it finishes.
local function SavedList(spec)
	local list = {}

	local function Find(name, ignoredName)
		local wanted = string.lower(name)
		for existingName in pairs(spec.store()) do
			if existingName ~= ignoredName and string.lower(existingName) == wanted then
				return existingName
			end
		end
	end

	local function Normalize(name)
		name = strtrim(name or "")
		if name == "" then
			Healium_Warn("Enter a " .. spec.noun .. " name.")
			return
		end
		return name
	end

	local function CanLoad()
		if InCombatLockdown() then
			Healium_Warn(spec.Nouns .. " cannot be loaded during combat.")
			return false
		end
		return true
	end

	function list.Names()
		local names = {}
		for name in pairs(spec.store()) do table.insert(names, name) end
		table.sort(names, function(a, b) return string.lower(a) < string.lower(b) end)
		return names
	end

	function list.Add(onDone)
		AskName("Name the new " .. spec.noun .. ":", "", function(name)
			name = Normalize(name)
			if not name then return end
			local existingName = Find(name)
			if existingName then
				ConfirmOverwrite("A " .. spec.noun .. " named '" .. existingName .. "' already exists. Replace it with " .. spec.fromWhat .. "?", function()
					spec.store()[existingName] = spec.capture()
					onDone("Overwrote '" .. existingName .. "'.", existingName)
				end)
				return
			end
			spec.store()[name] = spec.capture()
			onDone("Added '" .. name .. "' from " .. spec.fromWhat .. ".", name)
		end)
	end

	function list.Overwrite(name, onDone)
		Confirm("Replace '" .. name .. "' with " .. spec.fromWhat .. "?", function()
			spec.store()[name] = spec.capture()
			onDone("Overwrote '" .. name .. "'.", name)
		end)
	end

	function list.Load(name, onDone)
		local saved = spec.store()[name]
		if not saved or not CanLoad() then return end
		Confirm(spec.loadPrompt(name), function()
			if not CanLoad() then return end
			if spec.apply(saved) then onDone(spec.loaded(name), name) end
		end)
	end

	function list.Rename(oldName, onDone)
		AskName("Rename the selected " .. spec.noun .. ":", oldName, function(newName)
			newName = Normalize(newName)
			if not newName or newName == oldName then return end
			if Find(newName, oldName) then
				Healium_Warn("A " .. spec.noun .. " named '" .. newName .. "' already exists.")
				return
			end
			local store = spec.store()
			store[newName], store[oldName] = store[oldName], nil
			onDone("Renamed '" .. oldName .. "' to '" .. newName .. "'.", newName)
		end)
	end

	function list.Delete(name, onDone)
		Confirm("Delete the saved " .. spec.noun .. " '" .. name .. "'? " .. spec.deletePrompt, function()
			spec.store()[name] = nil
			onDone("Deleted '" .. name .. "'.", nil)
		end)
	end

	return list
end

local function CopyProfile(profile)
	return {
		ButtonCount = profile.ButtonCount,
		PartyFrameOrder = profile.PartyFrameOrder,
		SpellNames = Healium_DeepCopy(profile.SpellNames or {}),
		SpellIcons = Healium_DeepCopy(profile.SpellIcons or {}),
		SpellTypes = Healium_DeepCopy(profile.SpellTypes or {}),
		SpellRanks = Healium_DeepCopy(profile.SpellRanks or {}),
		IDs = Healium_DeepCopy(profile.IDs or {}),
	}
end

ns.ButtonProfiles = SavedList({
	noun = "button profile",
	Nouns = "Button profiles",
	store = function()
		local _, class = UnitClass("player")
		HealiumGlobal.ClassProfiles = HealiumGlobal.ClassProfiles or {}
		HealiumGlobal.ClassProfiles[class] = HealiumGlobal.ClassProfiles[class] or {}
		return HealiumGlobal.ClassProfiles[class]
	end,
	capture = function() return CopyProfile(Healium_GetProfile()) end,
	apply = function(saved)
		Healium.Profiles[Healium_GetSpecialization()] = CopyProfile(saved)
		Healium_Update_ConfigPanel()
		Healium_UpdateButtonIcons()
		Healium_UpdateButtonAttributes()
		Healium_UpdateButtonVisibility()
		Healium_RefreshAuraContainers()
		if not Healium_UpdatePartyFrameOrder() then
			Healium_Print("Party Frame Order will be applied when combat ends.")
		end
		return true
	end,
	fromWhat = "your current Healium button setup",
	loadPrompt = function(name)
		return "Load '" .. name .. "'? This will replace your current specialization's Healium button setup."
	end,
	deletePrompt = "This will not change any character's Healium button setup.",
	loaded = function(name) return "Loaded '" .. name .. "' into your current specialization." end,
})

ns.FrameLayouts = SavedList({
	noun = "frame layout",
	Nouns = "Frame layouts",
	store = function()
		HealiumGlobal.FrameLayouts = HealiumGlobal.FrameLayouts or {}
		return HealiumGlobal.FrameLayouts
	end,
	capture = function() return Healium_CaptureFrameLayout() end,
	apply = function(layout)
		if Healium_ApplyFrameLayout(layout) then
			Healium_Update_ConfigPanel()
			return true
		end
	end,
	fromWhat = "your current frame layout",
	loadPrompt = function(name)
		return "Load the frame layout '" .. name .. "'? This will change frame positions, visibility, scale, and bar sizes."
	end,
	deletePrompt = "This will not move or hide any frames.",
	loaded = function(name) return "Loaded '" .. name .. "'." end,
})
