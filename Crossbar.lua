-- Fantastic Frames: the controller crossbar (Gamepad UI on).
--
-- The game's own crossbar keeps doing the work (its buttons and bindings stay,
-- only faded out by Blizzard.lua); this draws it the way the mockups show:
-- the set in use large, as two diamonds either side of the minimap (D-pad on
-- the left, face buttons on the right), and the other three sets small and
-- dim above it (L2 left, L2+R2 middle, R2 right). Which set is in use follows
-- the triggers you're holding. Nothing here is secure: it only displays.

local _, ns = ...
local Logic, Skin, Slots, Layout = ns.Logic, ns.Skin, ns.Slots, ns.Layout
local Crossbar = {}
ns.Crossbar = Crossbar

local BIG, STEP = 52, 56 -- slot size, centre-to-centre distance in a diamond
local CLUSTER_X, CLUSTER_Y = 182, 88 -- diamond centres, from the anchor's bottom centre
local MINI, MINI_GAP = 16, 2
local MINI_Y = 196

local POSITIONS = { "up", "right", "down", "left" }
local OFFSET = { up = { 0, 1 }, right = { 1, 0 }, down = { 0, -1 }, left = { -1, 0 } }
local FACE_GLYPH = { up = "PAD4", right = "PAD2", down = "PAD1", left = "PAD3" }
local DPAD_GLYPH = { up = "PADDUP", right = "PADDRIGHT", down = "PADDDOWN", left = "PADDLEFT" }

local bar
local big = {} -- ["dpad-up"] = slot frame
local minis = {} -- [1..3] = { frame, label, slots = { [1..8] } }
local slotOf = {} -- ["dpad-up"] = n (1-8), from the bindings
local keyOf = {} -- [n] = pad key
local layer = 0
local triggerMethod = "none"

-- The game's crossbar -------------------------------------------------------------

local function Util()
	return _G.GamepadActionBarBindingUtil
end

local function Page()
	local frame = _G.GamepadMainActionBarFrame
	local unit = frame and frame.PageUnit
	if unit and unit.GetCurrentPage then return ns.Plain(ns.Try(unit.GetCurrentPage, unit)) or 1 end
	return 1
end

-- The action slot behind slot n of a layer, or nil; and whether the game
-- keeps it for itself (Jump, Interact...)
local function Storage(page, lay, n)
	local util = Util()
	if not util then return nil end
	local unitSlot = Logic.UnitSlot(lay, n)
	if util.IsBindablePageUnitSlotID then
		local ok, bindable = pcall(util.IsBindablePageUnitSlotID, unitSlot)
		if ok and bindable == false then return nil, true end
	end
	local ok, storage = pcall(util.GetGamepadStorageSlotIndexFromPageAndPageUnitSlotID, page, unitSlot)
	if ok and type(storage) == "number" then return storage end
end

-- Which pad key fires each of the 8 slots (GAMEPADACTIONBUTTON1-8)
local function ReadBindings()
	wipe(slotOf)
	for n = 1, 8 do
		local key = GetBindingKey("GAMEPADACTIONBUTTON" .. n) or Logic.DEFAULT_PAD_KEYS[n]
		keyOf[n] = key
		local cluster, dir = Logic.PadPosition(key)
		if cluster and not slotOf[cluster .. "-" .. dir] then slotOf[cluster .. "-" .. dir] = n end
	end
end

-- Triggers --------------------------------------------------------------------------

local triggerIndex

local function FindTriggerIndexes()
	triggerIndex = {}
	if not (C_GamePad and C_GamePad.ButtonIndexToConfigName) then return end
	for i = 0, 63 do
		local name = ns.Plain(ns.Try(C_GamePad.ButtonIndexToConfigName, i))
		if name == "PADLTRIGGER" then triggerIndex.l = i + 1 end
		if name == "PADRTRIGGER" then triggerIndex.r = i + 1 end
		if name == "PADLSHOULDER" then triggerIndex.l1 = i + 1 end
		if name == "PADRSHOULDER" then triggerIndex.r1 = i + 1 end
	end
end

local wheel = false -- a shoulder + trigger wheel of the game's is open

-- Whether L2 and R2 are held (and notes whether a shoulder is held with them)
local function Triggers()
	if not triggerIndex then FindTriggerIndexes() end
	local l1, r1, l2, r2
	if C_GamePad and C_GamePad.GetActiveDeviceID and triggerIndex.l and triggerIndex.r then
		local id = ns.Try(C_GamePad.GetActiveDeviceID)
		local state = id and ns.Try(C_GamePad.GetDeviceMappedState, id)
		local buttons = state and state.buttons
		if buttons then
			triggerMethod = "pad state"
			l2, r2 = ns.Yes(buttons[triggerIndex.l]), ns.Yes(buttons[triggerIndex.r])
			l1 = triggerIndex.l1 and ns.Yes(buttons[triggerIndex.l1])
			r1 = triggerIndex.r1 and ns.Yes(buttons[triggerIndex.r1])
		end
	end
	if l2 == nil and IsKeyDown then
		triggerMethod = "key state"
		l2, r2 = ns.Yes(ns.Try(IsKeyDown, "PADLTRIGGER")), ns.Yes(ns.Try(IsKeyDown, "PADRTRIGGER"))
		l1, r1 = ns.Yes(ns.Try(IsKeyDown, "PADLSHOULDER")), ns.Yes(ns.Try(IsKeyDown, "PADRSHOULDER"))
	end
	if l2 == nil then
		triggerMethod = "none"
		l2, r2 = false, false
	end
	wheel = Logic.WheelHeld(l1, r1, l2, r2)
	return l2, r2
end

-- The game's crossbar is shown again while one of its wheels is open (the
-- shapeshift wheel is drawn as part of it), and ours steps aside
function Crossbar.WheelOpen() return wheel end

-- Drawing ----------------------------------------------------------------------------

local function BuildCentre(f, theme)
	if theme.style == "gold" then
		local s = Skin.Diamond(f, theme.border, 26, "BORDER", 0)
		s:SetPoint("CENTER")
		local g = Skin.Diamond(f, theme.gem, 20, "BORDER", 1)
		g:SetPoint("CENTER")
	elseif theme.style == "brass" then
		local ring = Skin.Disc(f, theme.border2, 34, "BORDER", 0)
		ring:SetPoint("CENTER")
		local hub = Skin.Disc(f, "#24170d", 24, "BORDER", 1)
		hub:SetPoint("CENTER")
	end
end

local function MakeCluster(cluster, sign)
	local centre = CreateFrame("Frame", nil, bar)
	centre:SetSize(BIG, BIG)
	centre:SetPoint("CENTER", bar, "BOTTOM", sign * CLUSTER_X, CLUSTER_Y)
	centre.ffDeco = CreateFrame("Frame", nil, centre)
	centre.ffDeco:SetAllPoints()
	local top = CreateFrame("Frame", nil, centre)
	top:SetAllPoints()
	top:SetFrameLevel(centre:GetFrameLevel() + 5)
	centre.label = Skin.Text(top, "head", -2)
	centre.label:SetPoint("CENTER")
	for _, dir in ipairs(POSITIONS) do
		local s = CreateFrame("Frame", nil, bar)
		local glyph = cluster == "dpad" and DPAD_GLYPH[dir] or FACE_GLYPH[dir]
		Slots.Decorate(s, BIG, { alt = cluster == "face", glyph = glyph })
		local o = OFFSET[dir]
		s:SetPoint("CENTER", bar, "BOTTOM", sign * CLUSTER_X + o[1] * STEP, CLUSTER_Y + o[2] * STEP)
		s:EnableMouse(true)
		s:SetScript("OnEnter", Slots.OnEnter)
		s:SetScript("OnLeave", GameTooltip_Hide)
		big[cluster .. "-" .. dir] = s
	end
	return centre
end

-- The order of a small set's slots: D-pad up, right, down, left, then the face buttons
local MINI_ORDER = {}
for _, c in ipairs({ "dpad", "face" }) do
	for _, d in ipairs(POSITIONS) do MINI_ORDER[#MINI_ORDER + 1] = c .. "-" .. d end
end

local function MakeMini(i, x)
	local m = CreateFrame("Frame", nil, bar)
	local width = 8 * MINI + 7 * MINI_GAP + 6
	m:SetSize(width, MINI + 16)
	m:SetPoint("BOTTOM", bar, "BOTTOM", x, MINI_Y)
	m.label = Skin.Text(m, "head", -3)
	m.label:SetPoint("TOP", 0, 0)
	m.slots = {}
	for k = 1, 8 do
		local s = CreateFrame("Frame", nil, m)
		Slots.Decorate(s, MINI, { mini = true, alt = k > 4 })
		s:SetPoint("BOTTOMLEFT", (k - 1) * (MINI + MINI_GAP) + (k > 4 and 6 or 0), 0)
		m.slots[k] = s
	end
	minis[i] = m
end

local centres = {}

local function Build()
	local anchor = Layout.Anchor("actionbar")
	bar = CreateFrame("Frame", "FantasticFramesCrossbar", anchor)
	bar:SetAllPoints()
	centres.dpad = MakeCluster("dpad", -1)
	centres.face = MakeCluster("face", 1)
	MakeMini(1, -CLUSTER_X)
	MakeMini(2, 0)
	MakeMini(3, CLUSTER_X)
	ReadBindings()
	local wasWheel = false
	bar:SetScript("OnUpdate", function()
		local l2, r2 = Triggers()
		if wheel ~= wasWheel then
			wasWheel = wheel
			bar:SetAlpha(wheel and 0 or 1)
			if ns.Blizzard.CrossbarAlpha then ns.Blizzard.CrossbarAlpha() end
		end
		local now = Logic.Layer(l2, r2)
		if now ~= layer then
			layer = now
			Crossbar.Update()
		end
	end)
end

-- Fills in every slot for the current page and layer
function Crossbar.Update()
	if not (bar and bar:IsShown()) then return end
	local page = Page()
	for pos, s in pairs(big) do
		local n = slotOf[pos]
		local action, reserved
		if n then action, reserved = Storage(page, layer, n) end
		Slots.Update(s, action, reserved and Logic.ReservedLabel(keyOf[n]) or nil)
	end
	local name = Logic.LAYER_NAMES[layer]
	for _, c in pairs(centres) do
		c.label:SetText(Skin.Name(name))
		c.label:SetTextColor(ns.Color("accent"))
	end
	for i, lay in ipairs(Logic.MiniOrder(layer)) do
		local m = minis[i]
		m.label:SetText(Skin.Name(Logic.LAYER_NAMES[lay]))
		m.label:SetTextColor(ns.Color("accent"))
		m:SetAlpha(ns.db.inactiveAlpha)
		for k, pos in ipairs(MINI_ORDER) do
			local n = slotOf[pos]
			local action
			if n then action = Storage(page, lay, n) end
			Slots.Update(m.slots[k], action)
		end
	end
end

function Crossbar.Status()
	local l2, r2 = Triggers()
	return ("crossbar: game's crossbar %s, page %s, layer %s (L2 %s, R2 %s, read by %s)"):format(
		Util() and "found" or "|cffff6666missing|r", tostring(Page()), Logic.LAYER_NAMES[layer],
		tostring(l2), tostring(r2), triggerMethod)
end

ns.OnLogin(Build)

ns.OnRefresh(function()
	if not bar then return end
	local on = ns.db.show.actionbar and ns.Mode() == "gamepad"
	bar:SetShown(on)
	if not on then return end
	Layout.Anchor("actionbar").ffEnabled = true
	for _, s in pairs(big) do Slots.Restyle(s) end
	for _, m in ipairs(minis) do
		for _, s in ipairs(m.slots) do Slots.Restyle(s) end
	end
	for _, c in pairs(centres) do Skin.Themed(c.ffDeco, BuildCentre, 0) end
	ReadBindings()
	Crossbar.Update()
end)

ns.Every(0.2, Crossbar.Update)
ns.On("UPDATE_BINDINGS", function()
	ReadBindings()
	Crossbar.Update()
end)
for _, e in ipairs({ "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "ACTIONBAR_UPDATE_COOLDOWN" }) do
	ns.On(e, function() Crossbar.Update() end)
end
