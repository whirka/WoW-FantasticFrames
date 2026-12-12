-- Fantastic Frames: the keyboard and mouse bar (Gamepad UI off).
--
-- Same layout as the crossbar: the set in use large, as two blocks of six
-- either side of the minimap (keys 1-6 left, 7-= right), and the other sets
-- small and dim above. Holding Shift, Ctrl or Alt makes that set the large
-- one: the bottom-left, bottom-right and right bars (action slots 61-72,
-- 49-60, 25-36). Bar 1 follows the game's paging (forms, vehicles).
--
-- The 12 large buttons are secure action buttons; a state driver swaps their
-- action slots (also in combat). Your bar keys (whatever ACTIONBUTTON1-12 are
-- bound to) are bound to them while this bar is shown, with Shift / Ctrl / Alt
-- too when bindModifierSets is on.

local _, ns = ...
local Logic, Skin, Slots, Layout = ns.Logic, ns.Skin, ns.Slots, ns.Layout
local KeyBars = {}
ns.KeyBars = KeyBars

local SIZE, GAP = 48, 8
local CLUSTER_X, CLUSTER_Y = 182, 88
local MINI, MINI_GAP, MINI_Y = 12, 2, 196
local MODS = { "", "SHIFT-", "CTRL-", "ALT-" }
local MOD_PREFIX = { base = "", shift = "SHIFT-", ctrl = "CTRL-", alt = "ALT-" }

local header
local buttons = {}
local minis = {}
local state = "1"
local enabled = false

-- Fires once per press: on the press or the release, as the game's
-- "cast on key down" setting says (copied in as actOnDown)
local CLICK_PRE = [[
	if (down and true or false) == (self:GetAttribute("actOnDown") and true or false) then
		return button
	end
	return false
]]

local PAGE_SNIPPET = [[
	local offset
	if newstate == "shift" then
		offset = 60
	elseif newstate == "ctrl" then
		offset = 48
	elseif newstate == "alt" then
		offset = 24
	else
		offset = ((tonumber(newstate) or 1) - 1) * 12
	end
	for i = 1, 12 do
		self:GetFrameRef("b" .. i):SetAttribute("action", offset + i)
	end
	self:CallMethod("OnPage", newstate)
]]

local function MakeMini(i, x)
	local m = CreateFrame("Frame", nil, header)
	local width = 12 * MINI + 11 * MINI_GAP + 6
	m:SetSize(width, MINI + 16)
	m:SetPoint("BOTTOM", header, "BOTTOM", x, MINI_Y)
	m.label = Skin.Text(m, "head", -3)
	m.label:SetPoint("TOP")
	m.slots = {}
	for k = 1, 12 do
		local s = CreateFrame("Frame", nil, m)
		Slots.Decorate(s, MINI, { mini = true, alt = k > 6 })
		s:SetPoint("BOTTOMLEFT", (k - 1) * (MINI + MINI_GAP) + (k > 6 and 6 or 0), 0)
		s:SetScript("OnEnter", Slots.OnEnter)
		s:SetScript("OnLeave", GameTooltip_Hide)
		Slots.EnableDrag(s, function() KeyBars.Update() end)
		m.slots[k] = s
	end
	minis[i] = m
end

local function Build()
	local anchor = Layout.Anchor("actionbar")
	header = CreateFrame("Frame", "FantasticFramesKeyBar", anchor, "SecureHandlerStateTemplate")
	header:SetAllPoints()
	header:Hide()
	for i = 1, 12 do
		local b = CreateFrame("Button", "FantasticFramesKeyButton" .. i, header, "SecureActionButtonTemplate")
		Slots.Decorate(b, SIZE, { alt = i > 6 })
		local side = i <= 6 and -1 or 1
		local k = (i - 1) % 6
		local col, row = k % 3, math.floor(k / 3)
		b:SetPoint("CENTER", header, "BOTTOM", side * CLUSTER_X + (col - 1) * (SIZE + GAP),
			CLUSTER_Y + (0.5 - row) * (SIZE + GAP))
		b:SetAttribute("type", "action")
		b:SetAttribute("action", i)
		b:RegisterForClicks("AnyUp", "AnyDown")
		SecureHandlerWrapScript(b, "OnClick", header, CLICK_PRE)
		b:SetScript("OnEnter", Slots.OnEnter)
		b:SetScript("OnLeave", GameTooltip_Hide)
		Slots.EnableDrag(b, function() KeyBars.Update() end)
		header:SetFrameRef("b" .. i, b)
		buttons[i] = b
	end
	for _, side in ipairs({ -1, 1 }) do
		local label = Skin.Text(header, "head", -2)
		label:SetPoint("CENTER", header, "BOTTOM", side * CLUSTER_X, CLUSTER_Y - SIZE - 6)
		header["label" .. side] = label
	end
	MakeMini(1, -CLUSTER_X)
	MakeMini(2, 0)
	MakeMini(3, CLUSTER_X)
	header.OnPage = function(_, newstate)
		state = newstate
		KeyBars.Update()
	end
	header:SetAttribute("_onstate-page", PAGE_SNIPPET)
end

local function KeyLabel(i, set)
	local key = GetBindingKey("ACTIONBUTTON" .. i)
	if not key then return "" end
	return Logic.ShortKey(MOD_PREFIX[set] .. Logic.BareKey(key))
end

function KeyBars.Update()
	if not (header and enabled) then return end
	local set = Logic.KeySetOf(state)
	for i, b in ipairs(buttons) do
		Slots.Update(b, b:GetAttribute("action"))
		b.hotkey:SetText(KeyLabel(i, set))
	end
	local name = Logic.KEY_SET_NAMES[set]
	for _, side in ipairs({ -1, 1 }) do
		local label = header["label" .. side]
		label:SetText(Skin.Name(name))
		label:SetTextColor(ns.Color("accent"))
	end
	local basePage = Logic.BasePage(ns.Try(GetActionBarPage), ns.Try(GetBonusBarOffset))
	for i, s in ipairs(Logic.KeyMiniOrder(set)) do
		local m = minis[i]
		m.label:SetText(Skin.Name(Logic.KEY_SET_NAMES[s]))
		m.label:SetTextColor(ns.Color("accent"))
		m:SetAlpha(ns.db.inactiveAlpha)
		local offset = Logic.KeySetOffset(s, basePage)
		for k, slot in ipairs(m.slots) do Slots.Update(slot, offset + k) end
	end
end

-- Bindings and visibility (out of combat) ---------------------------------------------

local function Apply()
	ns.AfterCombat("keybars", function()
		if not header then return end
		ClearOverrideBindings(header)
		local want = ns.db.show.actionbar and ns.Mode() == "keyboard"
		local actOnDown = GetCVar("ActionButtonUseKeyDown") == "1"
		for _, b in ipairs(buttons) do b:SetAttribute("actOnDown", actOnDown) end
		if want and not enabled then
			RegisterStateDriver(header, "page", Logic.KEY_DRIVER)
			header:Show()
		elseif not want and enabled then
			UnregisterStateDriver(header, "page")
			header:Hide()
		end
		enabled = want
		if not want then return end
		for i, b in ipairs(buttons) do
			for _, key in ipairs({ GetBindingKey("ACTIONBUTTON" .. i) }) do
				local bare = Logic.BareKey(key)
				for _, mod in ipairs(MODS) do
					if mod == "" or ns.db.bindModifierSets then
						SetOverrideBindingClick(header, false, mod .. bare, b:GetName(), "LeftButton")
					end
				end
			end
		end
	end)
end

ns.OnLogin(Build)

ns.OnRefresh(function()
	if not header then return end
	for _, b in ipairs(buttons) do Slots.Restyle(b) end
	for _, m in ipairs(minis) do
		for _, s in ipairs(m.slots) do Slots.Restyle(s) end
	end
	Apply()
	if ns.Mode() == "keyboard" and ns.db.show.actionbar then Layout.Anchor("actionbar").ffEnabled = true end
	KeyBars.Update()
end)

ns.Every(0.2, KeyBars.Update)
ns.On("UPDATE_BINDINGS", function()
	-- (our own override bindings fire this too: only re-apply when the bar keys changed)
	local keys = {}
	-- (GetBindingKey returns nothing at all for an unbound key: hence the "or")
	for i = 1, 12 do keys[i] = GetBindingKey("ACTIONBUTTON" .. i) or "-" end
	local sig = table.concat(keys, ",")
	if sig ~= KeyBars.lastKeys then
		KeyBars.lastKeys = sig
		Apply()
	end
end)
ns.On("CVAR_UPDATE", function(name)
	if name == "ActionButtonUseKeyDown" or name == "ACTION_BUTTON_USE_KEY_DOWN" then Apply() end
end)
for _, e in ipairs({ "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "ACTIONBAR_UPDATE_COOLDOWN" }) do
	ns.On(e, function() KeyBars.Update() end)
end

-- Exit button ---------------------------------------------------------------------------
-- The game's "leave vehicle" button lives on its main action bar, which the
-- keyboard bar hides. So ours: shown on a flight path (a windrider, a
-- gryphon...) or in a vehicle you can leave, on the minimap's top edge
-- (the "exit" anchor). A plain button: landing early and leaving a vehicle
-- aren't protected, so it works in combat too.

local EXIT_SIZE = 34
local EXIT_ICON = "Interface\\Vehicles\\UI-Vehicles-Button-Exit-Up"
local exit
local landing = false -- asked to land: dimmed until the flight ends

local function OnTaxi() return ns.Yes(ns.Try(UnitOnTaxi, "player")) end

local function CanLeave()
	if OnTaxi() then return true end
	return CanExitVehicle and ns.Yes(ns.Try(CanExitVehicle)) or false
end

function KeyBars.UpdateExit()
	if not exit then return end
	local want = ns.db.exitButton and ns.db.show.actionbar and ns.Mode() == "keyboard"
	Layout.Anchor("exit").ffEnabled = want and true or false
	local taxi = OnTaxi()
	if not taxi then landing = false end
	exit:SetShown(want and CanLeave())
	exit.icon:SetDesaturated(landing)
	exit.icon:SetAlpha(landing and 0.5 or 1)
end

local function BuildExit()
	exit = CreateFrame("Button", "FantasticFramesExitButton", Layout.Anchor("exit"))
	Slots.Decorate(exit, EXIT_SIZE, { alt = true })
	exit:SetPoint("CENTER")
	exit:SetFrameStrata("MEDIUM")
	exit:SetFrameLevel(20)
	exit.icon:SetTexture(EXIT_ICON)
	-- (the game's own crop of that art: the round button without its edge)
	exit.icon:SetTexCoord(0.140625, 0.859375, 0.140625, 0.859375)
	exit.icon:Show()
	exit:RegisterForClicks("AnyUp")
	exit:SetScript("OnClick", function()
		if OnTaxi() then
			if TaxiRequestEarlyLanding then
				TaxiRequestEarlyLanding()
				landing = true
			end
		elseif VehicleExit then
			VehicleExit()
		end
		KeyBars.UpdateExit()
	end)
	exit:SetScript("OnEnter", function(self)
		if not GameTooltip then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		if OnTaxi() then
			GameTooltip:SetText(landing and "Landing at the next stop" or "Land at the next stop")
		else
			GameTooltip:SetText("Leave the vehicle")
		end
		GameTooltip:Show()
	end)
	exit:SetScript("OnLeave", GameTooltip_Hide)
	exit:Hide()
end

ns.OnLogin(BuildExit)
ns.OnRefresh(function()
	if not exit then return end
	Slots.Restyle(exit)
	KeyBars.UpdateExit()
end)
ns.Every(0.5, KeyBars.UpdateExit)
for _, e in ipairs({ "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE", "VEHICLE_UPDATE", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "UPDATE_BONUS_ACTIONBAR" }) do
	ns.On(e, KeyBars.UpdateExit)
end

function KeyBars.ExitStatus()
	return ("exit button: %s (on a flight %s, can leave %s)"):format(exit and ns.Yes(exit:IsShown()) and "shown" or "hidden",
		tostring(OnTaxi()), tostring(CanLeave()))
end
