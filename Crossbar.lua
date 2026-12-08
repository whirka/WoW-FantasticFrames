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
local formLayer -- the set the current form or stance swaps (see FindFormLayer), or nil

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
	if lay == formLayer then
		local slot = Logic.FormSlot(ns.Plain(ns.Try(GetBonusBarOffset)), n)
		if slot then return slot end
	end
	local ok, storage = pcall(util.GetGamepadStorageSlotIndexFromPageAndPageUnitSlotID, page, unitSlot)
	if ok and type(storage) == "number" then return storage end
end

-- Forms and stances --------------------------------------------------------------
--
-- In a form (cat, bear...) or stance, the game's crossbar swaps one set's
-- slots for the form's own (Logic.FormSlot), but GetGamepadStorageSlot...
-- still names the no-form slots. Which set swaps is read from the game's
-- own crossbar buttons: the set whose buttons hold the form's slots. If
-- none can be read, the set used alone (Base) is assumed.

local BAR_NAMES = {
	[0] = "TopCenteredAnchorTopBar", "LeftCenteredAnchorLeftBar",
	"RightCenteredAnchorRightBar", "BottomCenteredAnchorBottomBar",
}

local formMethod = "no form"

-- Adds the action slots of the buttons under frame to set (a few levels down)
local function CollectActions(frame, set, depth)
	if type(frame) ~= "table" or not frame.GetChildren or depth > 3 then return end
	for _, child in ipairs({ frame:GetChildren() }) do
		local action = ns.Plain(child.action)
		if type(action) ~= "number" and child.GetAttribute then
			action = ns.Plain(ns.Try(child.GetAttribute, child, "action"))
		end
		action = tonumber(action)
		if action then set[action] = true end
		CollectActions(child, set, depth + 1)
	end
end

-- The game's Stance Bar takes one set's place in a form (seen: R2's), moved
-- under that set's anchor and marked isOverrideBarActive
local ANCHOR_LAYERS = { Top = 0, Left = 1, Right = 2, Bottom = 3 }

local function StanceBarLayer()
	local stance = _G.GamepadMainActionBarFramePageUnitTopCenteredAnchorStanceBar
	if type(stance) ~= "table" or not ns.Yes(stance.isOverrideBarActive) then return nil end
	local parent = ns.Try(stance.GetParent, stance)
	local name = parent and ns.Plain(ns.Try(parent.GetName, parent))
	local side = type(name) == "string" and name:match("(%u%l+)CenteredAnchor$")
	return side and ANCHOR_LAYERS[side]
end

local function FindFormLayer()
	local offset = ns.Plain(ns.Try(GetBonusBarOffset)) or 0
	local first = Logic.FormSlot(offset, 1)
	if not first then
		formLayer, formMethod = nil, "no form"
		return
	end
	local lay = StanceBarLayer()
	if lay then
		formLayer, formMethod = lay, "form " .. offset .. ", from the game's stance bar"
		return
	end
	for l = 0, 3 do
		local set = {}
		CollectActions(_G["GamepadMainActionBarFramePageUnit" .. BAR_NAMES[l]], set, 1)
		for n = 0, 7 do
			if set[first + n] then
				formLayer, formMethod = l, "form " .. offset .. ", read from the game's buttons"
				return
			end
		end
	end
	formLayer = 2 -- (where the game put it when this was written)
	formMethod = "form " .. offset .. ", stance bar not found: R2 assumed"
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
		s:SetScript("OnEnter", Slots.OnEnter)
		s:SetScript("OnLeave", GameTooltip_Hide)
		Slots.EnableDrag(s, function() Crossbar.Update() end)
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
		s:SetScript("OnEnter", Slots.OnEnter)
		s:SetScript("OnLeave", GameTooltip_Hide)
		Slots.EnableDrag(s, function() Crossbar.Update() end)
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
	bar:SetScript("OnUpdate", function()
		local l2, r2 = Triggers()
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
	FindFormLayer()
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
	FindFormLayer()
	return ("crossbar: game's crossbar %s, page %s, layer %s (L2 %s, R2 %s, read by %s); %s%s"):format(
		Util() and "found" or "|cffff6666missing|r", tostring(Page()), Logic.LAYER_NAMES[layer],
		tostring(l2), tostring(r2), triggerMethod, formMethod,
		formLayer and (", swaps " .. Logic.LAYER_NAMES[formLayer]) or "")
end

-- /ff dump: what the game's crossbar bars and buttons hold, saved to the
-- log (read after a /reload) to find where a form's actions live
local function Describe(f)
	local parts = {}
	local name = ns.Plain(ns.Try(f.GetName, f))
	parts[#parts + 1] = tostring(name or "?") .. " [" .. tostring(ns.Plain(ns.Try(f.GetObjectType, f))) .. "]"
	for k, v in pairs(f) do
		local t = type(v)
		if type(k) == "string" and k ~= "__index" and (t == "number" or t == "string" or t == "boolean") and not ns.IsSecret(v) then
			parts[#parts + 1] = k .. "=" .. tostring(v)
		end
	end
	for _, attr in ipairs({ "action", "actionpage", "type", "slot" }) do
		local v = ns.Plain(ns.Try(f.GetAttribute, f, attr))
		if v ~= nil then parts[#parts + 1] = "@" .. attr .. "=" .. tostring(v) end
	end
	local action = tonumber(ns.Plain(f.action)) or tonumber(ns.Plain(ns.Try(f.GetAttribute, f, "action")))
	if action then
		local kind, id = ns.Try(GetActionInfo, action)
		parts[#parts + 1] = ("-> %s %s"):format(tostring(ns.Plain(kind)), tostring(ns.Plain(id)))
	end
	-- (also: its table fields' names, whether it's shown, its alpha)
	local keys = {}
	for k, v in pairs(f) do
		if type(k) == "string" and type(v) == "table" and k ~= "__index" then keys[#keys + 1] = k end
	end
	if #keys > 0 then parts[#parts + 1] = "{" .. table.concat(keys, ",") .. "}" end
	parts[#parts + 1] = ("shown=%s alpha=%s"):format(tostring(ns.Plain(ns.Try(f.IsShown, f))),
		tostring(ns.Plain(ns.Try(f.GetAlpha, f))))
	return table.concat(parts, " ")
end

local function DumpFrame(f, depth, count, maxDepth)
	if type(f) ~= "table" or depth > (maxDepth or 4) or count[1] > 120 then return end
	count[1] = count[1] + 1
	ns.Log("%s%s", ("  "):rep(depth), Describe(f))
	if f.GetChildren then
		for _, child in ipairs({ f:GetChildren() }) do DumpFrame(child, depth + 1, count, maxDepth) end
	end
end

-- /ff dump: the game's target frame (where its debuff icons are);
-- /ff dump crossbar: the game's crossbar and the form slots
function Crossbar.Dump(what)
	if what ~= "crossbar" then
		if ns.Blizzard and ns.Blizzard.DumpTarget then ns.Blizzard.DumpTarget() end
		ns.Print("written to the log. Now hold L1 + L2 for a second, then |cffffff00/reload|r and tell Claude.")
		return
	end
	local offset = ns.Plain(ns.Try(GetBonusBarOffset))
	ns.Log("dump: bonus offset %s, form %s, page %s", tostring(offset),
		tostring(ns.Plain(ns.Try(GetShapeshiftForm))), tostring(Page()))
	local count = { 0 }
	DumpFrame(_G.GamepadMainActionBarFrame, 0, count)
	for slot = Logic.FORM_FIRST, Logic.FORM_FIRST + 8 * Logic.FORM_COUNT - 1 do
		local kind, id = ns.Try(GetActionInfo, slot)
		if ns.Plain(kind) then ns.Log("slot %d: %s %s", slot, tostring(ns.Plain(kind)), tostring(ns.Plain(id))) end
	end
	-- the cooldowns the big slots read right now (secret values show as "secret")
	local function Show(v) return ns.IsSecret(v) and "secret" or tostring(v) end
	for pos, s in pairs(big) do
		if s.ffAction then
			local start, duration, enabled = ns.Try(GetActionCooldown, s.ffAction)
			ns.Log("cooldown %s (slot %s): start %s, duration %s, enabled %s", tostring(pos), tostring(s.ffAction),
				Show(start), Show(duration), Show(enabled))
		end
	end
	ns.Print("crossbar written to the log (%d frames). /reload, then tell Claude.", count[1])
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
for _, e in ipairs({ "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "UPDATE_SHAPESHIFT_FORM", "ACTIONBAR_UPDATE_COOLDOWN" }) do
	ns.On(e, function() Crossbar.Update() end)
end
