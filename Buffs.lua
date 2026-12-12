-- Fantastic Frames: a themed frame behind the game's buffs and debuffs (top
-- right). This reads where their icons are, twice a second, and sizes a
-- panel of our own behind them.
--
-- With the minimap moved to the bottom, the top right corner is empty, so
-- (db.buffsTopRight) the game's buff frame is placed there, its top right
-- on our "buffs" anchor (/ff move drags it). Out of combat, with plain
-- screen numbers (no anchoring to our frames, no hooks), checked twice a
-- second in case the game puts it back. The debuffs move with it: by the
-- same amount, unless the game already anchors them to the buffs.

local _, ns = ...
local Skin = ns.Skin
local Buffs = {}
ns.Buffs = Buffs

local PAD, PAD_BOTTOM = 6, 14 -- (the bottom leaves room for the time left under each icon)

local panels = {} -- [game frame name] = our panel

-- Some values can come back secret (unreadable) on this client, notably for
-- the aura buttons of forms and stances: a secret "shown" counts as shown,
-- a secret texture as an icon. A button whose size or place can't be read
-- makes the panel cover the whole buff area instead (Buffs.Bounds).

-- Whether a region is shown (secret: assumed so)
local function Shown(region)
	local v = ns.Try(region.IsShown, region)
	if ns.IsSecret(v) then return true end
	return v and true or false
end

-- Whether an aura button shows an icon (the game keeps some empty ones shown)
local function HasIcon(btn)
	local name = ns.Plain(ns.Try(btn.GetName, btn))
	local icon = btn.Icon or btn.icon or (type(name) == "string" and _G[name .. "Icon"])
	if type(icon) ~= "table" or not icon.GetTexture then return false end
	local texture = ns.Try(icon.GetTexture, icon)
	return Shown(icon) and (ns.IsSecret(texture) or texture ~= nil)
end

-- The shown aura buttons under frame (icon-sized frames with an icon, two
-- levels down at most); unknown[1] is set when a child's size can't be read
local function Scan(frame, out, depth, unknown)
	for _, c in ipairs({ frame:GetChildren() }) do
		if Shown(c) then
			local w, h = ns.Plain(ns.Try(c.GetWidth, c)), ns.Plain(ns.Try(c.GetHeight, c))
			if not (w and h) then
				if HasIcon(c) then unknown[1] = true end
			elseif w >= 14 and w <= 64 and h >= 14 and h <= 80 then
				if HasIcon(c) then out[#out + 1] = c end
			elseif depth < 2 then
				Scan(c, out, depth + 1, unknown)
			end
		end
	end
end

local function Rect(f, ui)
	local k = (ns.Plain(ns.Try(f.GetEffectiveScale, f)) or ui) / ui
	local l, r = ns.Plain(ns.Try(f.GetLeft, f)), ns.Plain(ns.Try(f.GetRight, f))
	local t, b = ns.Plain(ns.Try(f.GetTop, f)), ns.Plain(ns.Try(f.GetBottom, f))
	if l and r and t and b then return l * k, r * k, t * k, b * k end
end

local lastRead = { buttons = 0, unknown = false }

-- The box around frame's shown buttons, in UIParent's units, or nil
function Buffs.Bounds(frame)
	local buttons, unknown = {}, {}
	Scan(frame, buttons, 0, unknown)
	local l, r, t, b
	local ui = ns.Plain(UIParent:GetEffectiveScale()) or 1
	local function Add(bl, br, bt, bb)
		l = math.min(l or math.huge, bl)
		r = math.max(r or -math.huge, br)
		t = math.max(t or -math.huge, bt)
		b = math.min(b or math.huge, bb)
	end
	for _, btn in ipairs(buttons) do
		local bl, br, bt, bb = Rect(btn, ui)
		if bl then Add(bl, br, bt, bb) else unknown[1] = true end
	end
	-- (a button we can't place: cover the game's whole buff area)
	if unknown[1] then
		local fl, fr, ft, fb = Rect(frame, ui)
		if fl and fr - fl > 4 and ft - fb > 4 then Add(fl, fr, ft, fb) end
	end
	if frame == _G.BuffFrame then lastRead.buttons, lastRead.unknown = #buttons, unknown[1] and true or false end
	if l then return l, r, t, b end
end

local function Panel(name)
	local p = panels[name]
	if p then return p end
	p = CreateFrame("Frame", "FantasticFrames" .. name .. "Back", UIParent)
	p:SetFrameStrata("BACKGROUND")
	p:SetFrameLevel(3)
	p:EnableMouse(false)
	p:Hide()
	panels[name] = p
	return p
end

local function Place(p, l, r, t, b, padBottom)
	local box = { l - PAD, r + PAD, t + PAD, b - (padBottom or PAD_BOTTOM) }
	local old = p.ffBox
	if old and math.abs(old[1] - box[1]) < 0.5 and math.abs(old[2] - box[2]) < 0.5
		and math.abs(old[3] - box[3]) < 0.5 and math.abs(old[4] - box[4]) < 0.5 then
		return
	end
	p.ffBox = box
	p:ClearAllPoints()
	p:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", box[1], box[3])
	p:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", box[2], box[4])
end

-- Moving the game's buffs to the top right ----------------------------------------------

local moved = { count = 0 }

local function Wanted()
	local db = ns.db
	return db and db.buffsTopRight and ns.MinimapMoved and ns.MinimapMoved() and true or false
end

-- Moves f by dx, dy (UIParent's units), as one TOPRIGHT point on the screen
local function Shift(f, dx, dy, ui)
	local k = ns.Plain(ns.Try(f.GetEffectiveScale, f))
	local r, t = ns.Plain(ns.Try(f.GetRight, f)), ns.Plain(ns.Try(f.GetTop, f))
	if not (k and k > 0 and r and t) then return false end
	local x, y = r + dx * ui / k, t + dy * ui / k
	return pcall(function()
		f:ClearAllPoints()
		f:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", x, y)
	end)
end

function Buffs.Place()
	local want = Wanted()
	ns.Layout.Anchor("buffs").ffEnabled = want
	local game = _G.BuffFrame
	if not (want and game) or InCombatLockdown() then return end
	local ui = ns.Plain(UIParent:GetEffectiveScale()) or 1
	-- (Rect: left, right, top, bottom)
	local _, ar, at = Rect(ns.Layout.Anchor("buffs"), ui)
	local _, br, bt = Rect(game, ui)
	if not (ar and at and br and bt) then return end
	local dx, dy = ar - br, at - bt
	if math.abs(dx) < 0.5 and math.abs(dy) < 0.5 then return end
	-- (the debuffs first, while the buffs are still where they were measured)
	local debuffs = _G.DebuffFrame
	if debuffs then
		local _, rel = debuffs:GetPoint(1)
		if rel ~= game then Shift(debuffs, dx, dy, ui) end
	end
	if Shift(game, dx, dy, ui) then
		moved.count = moved.count + 1
		if moved.count <= 3 then ns.Log("buffs: moved to the top right (by %d, %d)", dx, dy) end
	else
		ns.Log("buffs: couldn't move the game's buff frame")
	end
end

-- The menu bar (keyboard mode) -----------------------------------------------------
-- The game's menu buttons and bags bar (bottom right; the Gamepad UI hides
-- them). db.menuBar: themed (placed together on our "menu" anchor, above
-- the experience bar, with a themed panel behind), game (left alone) or
-- hidden (Blizzard.lua moves them into its hidden frame). Nothing in
-- controller mode.

local MENU_FRAMES = { "MicroMenuContainer", "BagsBar", "MicroButtonAndBagsBar" }
local menuMoved = 0

-- The box around f's shown buttons (button-sized frames, two levels down at
-- most), added to box: the game's frames are bigger than their buttons
-- (screenshot 2026-12-12: empty room on the right and the bottom)
local function AddButtons(f, ui, box, depth)
	for _, c in ipairs({ f:GetChildren() }) do
		if ns.Yes(ns.Try(c.IsShown, c)) then
			local cl, cr, ct, cb = Rect(c, ui)
			local w, h = cl and cr - cl, cl and ct - cb
			if w and w >= 10 and w <= 80 and h >= 10 and h <= 80 then
				box.l, box.r = math.min(box.l or cl, cl), math.max(box.r or cr, cr)
				box.t, box.b = math.max(box.t or ct, ct), math.min(box.b or cb, cb)
			elseif depth < 2 then
				AddButtons(c, ui, box, depth + 1)
			end
		end
	end
end

-- The menu frames on this client that are shown, and the box around their
-- shown buttons, or nothing: with the Gamepad UI the frames stay shown,
-- empty (screenshot 2026-12-12), so the frames' own box isn't used
local function MenuFrames(ui)
	local list, box = {}, {}
	for _, name in ipairs(MENU_FRAMES) do
		local f = _G[name]
		if f and ns.Yes(ns.Try(f.IsVisible, f)) then
			local fl, fr, ft, fb = Rect(f, ui)
			if fl and fr - fl > 4 and ft - fb > 4 then
				list[#list + 1] = f
				AddButtons(f, ui, box, 0)
			end
		end
	end
	return list, box.l, box.r, box.t, box.b
end

-- (keyboard mode only: the Gamepad UI hides the menu itself)
local function MenuThemed() return ns.db and ns.db.menuBar == "themed" and ns.Mode() == "keyboard" end

function Buffs.PlaceMenu()
	local want = MenuThemed()
	ns.Layout.Anchor("menu").ffEnabled = want and true or false
	if not want or InCombatLockdown() then return end
	local ui = ns.Plain(UIParent:GetEffectiveScale()) or 1
	local list, _, r, _, b = MenuFrames(ui)
	local _, ar, _, ab = Rect(ns.Layout.Anchor("menu"), ui)
	if not (r and ar and ab) then return end
	local dx, dy = ar - r, ab - b
	if math.abs(dx) < 0.5 and math.abs(dy) < 0.5 then return end
	-- (a frame the game anchors to another of them moves with it)
	local inList = {}
	for _, f in ipairs(list) do inList[f] = true end
	local toMove = {}
	for _, f in ipairs(list) do
		local _, rel = f:GetPoint(1)
		if not inList[rel] then toMove[#toMove + 1] = f end
	end
	for _, f in ipairs(toMove) do Shift(f, dx, dy, ui) end
	menuMoved = menuMoved + 1
	if menuMoved <= 3 then ns.Log("menu bar: moved by %d, %d (%d frames)", dx, dy, #toMove) end
end

function Buffs.UpdateMenu()
	local p = panels.menu or (MenuThemed() and Panel("menu"))
	if not p then return end
	local ui = ns.Plain(UIParent:GetEffectiveScale()) or 1
	local _, l, r, t, b = MenuFrames(ui)
	if MenuThemed() and l then
		Place(p, l, r, t, b, PAD)
		Skin.Themed(p, function(f, theme) Skin.Panel(f, theme) end, 0)
		p:Show()
	else
		p:Hide()
	end
end

function Buffs.Status()
	return ("buffs: %d icons read%s; %s. Menu bar: %s (%d frames shown, placed %d times)"):format(lastRead.buttons,
		lastRead.unknown and ", some unreadable (panel covers the whole buff area)" or "",
		Wanted() and ("at the top right (placed %d times)"):format(moved.count) or "where the game puts them",
		tostring(ns.db.menuBar), #(MenuFrames(ns.Plain(UIParent:GetEffectiveScale()) or 1)), menuMoved)
end

function Buffs.Update()
	local on = ns.db and ns.db.show.buffs
	for _, name in ipairs({ "BuffFrame", "DebuffFrame" }) do
		local game = _G[name]
		local p = (on and game) and Panel(name) or panels[name]
		if p then
			local l, r, t, b
			if on and game and Shown(game) then l, r, t, b = Buffs.Bounds(game) end
			if l then
				Place(p, l, r, t, b)
				Skin.Themed(p, function(f, theme) Skin.Panel(f, theme) end, 0)
				p:Show()
			else
				p:Hide()
			end
		end
	end
end

local function All()
	Buffs.Place()
	Buffs.Update()
	Buffs.PlaceMenu()
	Buffs.UpdateMenu()
end
ns.OnRefresh(All)
ns.Every(0.5, All)
ns.On("UNIT_AURA", function(unit)
	if unit == "player" then Buffs.Update() end
end)
