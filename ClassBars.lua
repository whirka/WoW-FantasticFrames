-- Fantastic Frames: what some classes need that the game's hidden frames
-- carried: totems with their time left (shamans), the pet's action bar
-- (hunters, warlocks) and the stance bar (warrior stances, druid forms,
-- paladin auras, rogue stealth).
--
-- Totems only display. The pet and stance buttons are secure buttons of ours
-- (SecureActionButtonTemplate, type "pet" / "spell"); the pet bar shows and
-- hides with a state driver ([pet]), the stance bar's spells and size are set
-- out of combat. The stance bar is for keyboard mode: with a controller, the
-- game's L1 + L2 wheel does that job.

local _, ns = ...
local Slots, Layout = ns.Slots, ns.Layout
local ClassBars = {}
ns.ClassBars = ClassBars

local SIZE, GAP = 26, 3
local TOTEMS, PET_SLOTS, STANCE_SLOTS = 4, 10, 10

local totemBar, petBar, stanceBar
local totems, petButtons, stanceButtons = {}, {}, {}

local function SpellName(id)
	if C_Spell and C_Spell.GetSpellName then
		local name = ns.Plain(ns.Try(C_Spell.GetSpellName, id))
		if name then return name end
	end
	return ns.Plain(ns.Try(GetSpellInfo, id))
end

local function Row(parent, list, count, size, fromRight)
	for i = 1, count do
		local b = list[i]
		b:ClearAllPoints()
		local x = (i - 1) * (size + GAP)
		if fromRight then
			b:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -x, 0)
		else
			b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, 0)
		end
	end
end

-- Totems ------------------------------------------------------------------------------

local function BuildTotems()
	totemBar = CreateFrame("Frame", "FantasticFramesTotems", Layout.Anchor("totems"))
	totemBar:SetAllPoints()
	for i = 1, TOTEMS do
		local s = CreateFrame("Frame", nil, totemBar)
		Slots.Decorate(s, 30, {})
		s.slot = i
		s:EnableMouse(true)
		s:SetScript("OnEnter", function(self)
			if not GameTooltip then return end
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			if pcall(GameTooltip.SetTotem, GameTooltip, self.slot) then GameTooltip:Show() end
		end)
		s:SetScript("OnLeave", GameTooltip_Hide)
		totems[i] = s
	end
end

local function UpdateTotems()
	if not totemBar then return end
	if not ns.db.show.totems then
		totemBar:Hide()
		return
	end
	local shown = 0
	local now = GetTime()
	for i = 1, TOTEMS do
		local have, _, start, duration, icon = ns.Try(GetTotemInfo, i)
		local s = totems[i]
		start, duration = ns.Plain(start), ns.Plain(duration)
		if ns.Yes(have) and start and duration and duration > 0 then
			shown = shown + 1
			s:Show()
			s:ClearAllPoints()
			s:SetPoint("TOPRIGHT", totemBar, "TOPRIGHT", -(shown - 1) * (30 + GAP + 4), 0)
			s.icon:SetTexture(icon)
			s.icon:SetVertexColor(1, 1, 1)
			s.icon:Show()
			local left = math.max(0, start + duration - now)
			s.label:SetText(left >= 60 and ("%dm"):format(math.ceil(left / 60)) or ("%d"):format(math.ceil(left)))
		else
			s:Hide()
		end
	end
	totemBar:SetShown(shown > 0)
end

-- Pet bar -------------------------------------------------------------------------------

local function PetSlotOnEnter(self)
	if not GameTooltip then return end
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	if pcall(GameTooltip.SetPetAction, GameTooltip, self.index) then GameTooltip:Show() end
end

local function BuildPetBar()
	petBar = CreateFrame("Frame", "FantasticFramesPetBar", Layout.Anchor("petbar"), "SecureHandlerStateTemplate")
	petBar:SetAllPoints()
	for i = 1, PET_SLOTS do
		local b = CreateFrame("Button", "FantasticFramesPetButton" .. i, petBar, "SecureActionButtonTemplate")
		Slots.Decorate(b, SIZE, { alt = true })
		b.index = i
		b:SetAttribute("type", "pet")
		b:SetAttribute("action", i)
		b:RegisterForClicks("AnyUp")
		b:SetScript("OnEnter", PetSlotOnEnter)
		b:SetScript("OnLeave", GameTooltip_Hide)
		petButtons[i] = b
	end
	Row(petBar, petButtons, PET_SLOTS, SIZE, true)
	petBar:Hide()
end

local function UpdatePetBar()
	if not (petBar and ns.Yes(petBar:IsVisible())) then return end
	for i, b in ipairs(petButtons) do
		local name, texture, isToken, isActive, _, autoCastOn = ns.Try(GetPetActionInfo, i)
		texture = ns.Plain(texture)
		if ns.Yes(isToken) and type(texture) == "string" then texture = _G[texture] or texture end
		b.icon:SetShown(texture ~= nil)
		if texture then b.icon:SetTexture(texture) end
		b.icon:SetVertexColor(1, 1, 1)
		-- active (Attack, Follow...): highlighted; autocast on: a mark
		b.label:SetText(ns.Yes(autoCastOn) and "auto" or "")
		b.hotkey:SetText(ns.Yes(isActive) and "•" or "")
		if name == nil then b.label:SetText("") end
		local start, duration, enable = ns.Try(GetPetActionCooldown, i)
		if start and CooldownFrame_Set then pcall(CooldownFrame_Set, b.cooldown, start, duration, enable) end
	end
end

-- Stance bar --------------------------------------------------------------------------

local function BuildStanceBar()
	stanceBar = CreateFrame("Frame", "FantasticFramesStanceBar", Layout.Anchor("stancebar"))
	stanceBar:SetAllPoints()
	for i = 1, STANCE_SLOTS do
		local b = CreateFrame("Button", "FantasticFramesStanceButton" .. i, stanceBar, "SecureActionButtonTemplate")
		Slots.Decorate(b, SIZE, {})
		b.index = i
		b:SetAttribute("type", "spell")
		b:RegisterForClicks("AnyUp")
		b:SetScript("OnEnter", function(self)
			if not GameTooltip then return end
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			if pcall(GameTooltip.SetShapeshift, GameTooltip, self.index) then GameTooltip:Show() end
		end)
		b:SetScript("OnLeave", GameTooltip_Hide)
		b:Hide()
		stanceButtons[i] = b
	end
	Row(stanceBar, stanceButtons, STANCE_SLOTS, SIZE, false)
	stanceBar:Hide()
end

local function StanceCount()
	return math.min(STANCE_SLOTS, ns.Plain(ns.Try(GetNumShapeshiftForms)) or 0)
end

-- Spells and which buttons show (out of combat)
local function ApplyStances()
	ns.AfterCombat("stancebar", function()
		if not stanceBar then return end
		local count = StanceCount()
		local want = ns.db.show.stancebar and ns.Mode() == "keyboard" and count > 0
		for i, b in ipairs(stanceButtons) do
			local spell
			if i <= count then
				local _, _, _, spellID = ns.Try(GetShapeshiftFormInfo, i)
				spell = ns.Plain(spellID) and SpellName(ns.Plain(spellID))
			end
			b:SetAttribute("spell", spell)
			b:SetShown(want and spell ~= nil)
		end
		stanceBar:SetShown(want)
		Layout.Anchor("stancebar").ffEnabled = want
	end)
end

local function UpdateStanceBar()
	if not (stanceBar and ns.Yes(stanceBar:IsVisible())) then return end
	for i = 1, StanceCount() do
		local b = stanceButtons[i]
		local icon, active, castable = ns.Try(GetShapeshiftFormInfo, i)
		b.icon:SetTexture(ns.Plain(icon))
		b.icon:Show()
		if ns.Yes(active) then
			b.icon:SetVertexColor(1, 1, 1)
			b.hotkey:SetText("•")
		else
			b.hotkey:SetText("")
			local plain = ns.Plain(castable)
			if plain == false then b.icon:SetVertexColor(0.4, 0.4, 0.4) else b.icon:SetVertexColor(0.85, 0.85, 0.85) end
		end
		local start, duration, enable = ns.Try(GetShapeshiftFormCooldown, i)
		if start and CooldownFrame_Set then pcall(CooldownFrame_Set, b.cooldown, start, duration, enable) end
	end
end

-- Setup ---------------------------------------------------------------------------------

local petDriver = false

local function ApplyPetBar()
	ns.AfterCombat("petbar", function()
		if not petBar then return end
		local want = ns.db.show.petbar and ns.db.show.actionbar
		if want and not petDriver then
			RegisterStateDriver(petBar, "visibility", "[pet]show;hide")
		elseif not want and petDriver then
			UnregisterStateDriver(petBar, "visibility")
			petBar:Hide()
		end
		petDriver = want and true or false
		Layout.Anchor("petbar").ffEnabled = petDriver
	end)
end

ns.OnLogin(function()
	BuildTotems()
	BuildPetBar()
	BuildStanceBar()
end)

ns.OnRefresh(function()
	if not totemBar then return end
	for _, list in ipairs({ totems, petButtons, stanceButtons }) do
		for _, b in ipairs(list) do Slots.Restyle(b) end
	end
	Layout.Anchor("totems").ffEnabled = ns.db.show.totems and true or false
	ApplyPetBar()
	ApplyStances()
	UpdateTotems()
	UpdatePetBar()
	UpdateStanceBar()
end)

ns.Every(0.2, function()
	UpdateTotems()
	UpdatePetBar()
	UpdateStanceBar()
end)

for _, e in ipairs({ "UPDATE_SHAPESHIFT_FORMS", "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB" }) do
	ns.On(e, ApplyStances)
end
for _, e in ipairs({ "PET_BAR_UPDATE", "UNIT_PET", "PET_BAR_UPDATE_COOLDOWN" }) do
	ns.On(e, UpdatePetBar)
end
ns.On("PLAYER_TOTEM_UPDATE", UpdateTotems)

function ClassBars.Status()
	return ("class bars: %d stances (stance bar %s), pet bar %s, totems %s"):format(
		StanceCount(), stanceBar and ns.Yes(stanceBar:IsShown()) and "shown" or "hidden",
		petBar and ns.Yes(petBar:IsShown()) and "shown" or "hidden",
		totemBar and ns.Yes(totemBar:IsShown()) and "shown" or "hidden")
end
