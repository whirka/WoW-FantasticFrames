-- Fantastic Frames: hiding the game's own frames that ours replace.
--
-- Hidden by moving them into a hidden parent, out of combat, at login: no
-- hooks, no secure wraps and no fields written onto them (on this client
-- those break the Gamepad UI). The crossbar is only faded out (alpha 0), never
-- re-parented: its buttons keep working, and ours mirror them. Bringing a
-- frame back needs a /reload (turn its option off first, or /ff blizzard).

local _, ns = ...
local Blizzard = {}
ns.Blizzard = Blizzard

local hider = CreateFrame("Frame", "FantasticFramesHider", UIParent)
hider:Hide()

-- [option key] = global frame names (whichever exist on this client)
local FRAMES = {
	player = { "PlayerFrame" },
	target = { "TargetFrame", "TargetFrameToT" },
	focus = { "FocusFrame" },
	party = { "PartyFrame", "PartyMemberFrame1", "PartyMemberFrame2", "PartyMemberFrame3", "PartyMemberFrame4", "CompactPartyFrame" },
	castbar = { "PlayerCastingBarFrame", "CastingBarFrame" },
	minimap = { "MinimapCluster" },
	xpbar = { "StatusTrackingBarManager", "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" },
}
-- Keyboard mode only: the bars our keyboard bar replaces
local KEYBOARD_BARS = { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight" }
-- Keyboard mode, while ours are shown: the game's stance and pet bars (a
-- second row of forms showed beside ours, screenshot 2026-12-12)
local STANCE_BARS = { "StanceBar", "StanceBarFrame" }
local PET_BARS = { "PetActionBar", "PetActionBarFrame" }
-- The menu buttons and bags bar, with db.menuBar "hidden"
local MENU_BARS = { "MicroMenuContainer", "BagsBar", "MicroButtonAndBagsBar" }

local hidden = {} -- [name] = true once moved into the hider

-- Whether the game's target frame is borrowed for its debuffs (see below)
local function Borrowing()
	local db = ns.db
	return (db.show.targetDebuffs and db.show.target and db.hideBlizzard.target) and true or false
end

local function HideFrame(name)
	if hidden[name] then return end
	local f = _G[name]
	if not (f and f.SetParent) then return end
	local ok, err = pcall(f.SetParent, f, hider)
	if ok then
		hidden[name] = true
	else
		ns.Log("couldn't hide %s: %s", name, tostring(err))
	end
end

-- What to hide now, given the settings and the bar mode
local function Wanted()
	local db, names = ns.db, {}
	for key, list in pairs(FRAMES) do
		local drawn = db.show[key] ~= false
		if key == "minimap" then drawn = drawn and ns.MinimapMoved and ns.MinimapMoved() end
		if db.hideBlizzard[key] and drawn then
			for _, n in ipairs(list) do
				-- (borrowed: the target frame and its target of target stay, faded.
				-- Moving the target of target away makes the game lay out the
				-- target's debuffs from our code, and they stop showing for good.)
				if not ((n == "TargetFrame" or n == "TargetFrameToT") and Borrowing()) then names[#names + 1] = n end
			end
		end
	end
	if db.hideBlizzard.actionbar and db.show.actionbar and ns.Mode() == "keyboard" then
		for _, n in ipairs(KEYBOARD_BARS) do names[#names + 1] = n end
		if db.show.stancebar then
			for _, n in ipairs(STANCE_BARS) do names[#names + 1] = n end
		end
		if db.show.petbar then
			for _, n in ipairs(PET_BARS) do names[#names + 1] = n end
		end
	end
	if db.menuBar == "hidden" and ns.Mode() == "keyboard" then
		for _, n in ipairs(MENU_BARS) do names[#names + 1] = n end
	end
	return names
end

function Blizzard.Apply()
	ns.AfterCombat("blizzard", function()
		for _, name in ipairs(Wanted()) do HideFrame(name) end
	end)
end

-- The crossbar: faded out while our action bar draws it (checked every half
-- second, in case the game fades it back in)
local function CrossbarAlpha()
	local f = _G.GamepadMainActionBarFrame
	if not f then return end
	local db = ns.db
	local want = (db.show.actionbar and db.hideBlizzard.actionbar and ns.Mode() == "gamepad") and 0 or 1
	local alpha = ns.Plain(f:GetAlpha())
	if alpha and math.abs(alpha - want) > 0.01 then f:SetAlpha(want) end
end

Blizzard.CrossbarAlpha = CrossbarAlpha

-- Borrowing the game's target debuffs ----------------------------------------------
-- In combat this client won't let addon code read a target's auras at all
-- ("Auras cannot be accessed when secret while tainted"), and gives addons no
-- combat log (log 2026-12-06). The game's own target frame can. So with
-- `show.targetDebuffs` it isn't hidden: it keeps running, everything but its
-- debuff icons faded to alpha 0 (like the crossbar: no hooks, no fields), and
-- it's placed so those icons sit just under our target frame. Its clicks
-- target the same unit as ours. Its target of target is hidden as before.

local AURA_GAP = 3 -- between our frame's bottom and the icons' top
local borrow = { shown = 0, placed = false }

-- Whether a child of the game's target frame is a debuff icon
local function IsDebuff(f)
	-- (not the target's cast bar: it has a border and an icon too)
	if ns.Plain(ns.Try(f.GetObjectType, f)) == "StatusBar" then return false end
	local name = ns.Plain(ns.Try(f.GetName, f))
	if type(name) == "string" and name:find("SpellBar") then return false end
	if type(name) == "string" and name:find("Debuff") then return true end
	-- (rawget: the frame's own fields, not its methods)
	return rawget(f, "Border") ~= nil and (rawget(f, "Icon") ~= nil or rawget(f, "icon") ~= nil)
		and rawget(f, "Stealable") == nil
end

local function SetAlphaTo(r, want)
	local a = ns.Plain(ns.Try(r.GetAlpha, r))
	if a == nil or math.abs(a - want) > 0.01 then pcall(r.SetAlpha, r, want) end
end

-- Where the game draws the debuffs on this client: along the top of its
-- target frame, from about 22 of its units in from the left (/ff dump,
-- 2026-12-06: the frame at 694,178 160x68, the icons' top at its top, their
-- left 15 px in). So its top-left goes under our frame, nudged left by that.
local ICON_X = 22

local function PlaceTarget()
	local tf = _G.TargetFrame
	if not (tf and Borrowing() and not hidden.TargetFrame) or InCombatLockdown() then return end
	if ns.db.borrowStay then return end -- (/ff borrow stay: left where the game puts it, to test)
	-- (placed against the screen with plain numbers, not anchored to our frame:
	-- a game frame anchored to an addon's frame may get its layout tainted)
	local anchor = ns.Layout.Anchor("target")
	local al, ab = ns.Plain(anchor:GetLeft()), ns.Plain(anchor:GetBottom())
	local ak = ns.Plain(anchor:GetEffectiveScale())
	local tk = ns.Plain(tf:GetEffectiveScale())
	if not (al and ab and ak and tk and tk > 0) then return end
	local x = al * ak / tk - ICON_X
	local y = (ab - AURA_GAP) * ak / tk
	local p, rel, rp, px, py = tf:GetPoint(1)
	if borrow.placed and p == "TOPLEFT" and rel == UIParent and rp == "BOTTOMLEFT" and tf:GetNumPoints() == 1
		and math.abs((ns.Plain(px) or 0) - x) < 0.5 and math.abs((ns.Plain(py) or 0) - y) < 0.5 then
		return
	end
	local ok = pcall(function()
		tf:ClearAllPoints()
		tf:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
	end)
	borrow.placed = ok
	if ok then ns.Log("place: the game's target frame's top left moved to %d,%d", x, y)
	else ns.Log("couldn't place the game's target frame") end
end
-- The frames from the target frame down to its aura holder (a frame kept
-- under the key "Auras", e.g. TargetFrameContent > ...Contextual > Auras on
-- this client: /ff dump, 2026-12-06), as a set; just the frame if none
local function AuraPath(tf)
	if borrow.path then return borrow.path end
	local function Search(f, depth, trail)
		local holder = rawget(f, "Auras")
		if type(holder) == "table" and holder.GetChildren then
			trail[#trail + 1] = holder
			return trail
		end
		if depth >= 4 then return end
		for _, c in ipairs({ f:GetChildren() }) do
			local copy = { unpack(trail) }
			copy[#copy + 1] = c
			local found = Search(c, depth + 1, copy)
			if found then return found end
		end
	end
	local found = Search(tf, 0, { tf })
	local set = {}
	for _, f in ipairs(found or { tf }) do set[f] = true end
	borrow.path, borrow.holder = set, found and found[#found] or tf
	if found then ns.Log("game's target frame: aura holder found %d levels down", #found - 1) end
	return set
end

-- One frame on the path: shown, its own art faded; the path goes on, debuff
-- icons stay, the rest fades. In the holder, if nothing looks like a debuff
-- icon, its icons all stay (better the buffs too than nothing).
local function FadeLevel(f, path, out)
	SetAlphaTo(f, 1)
	for _, r in ipairs({ f:GetRegions() }) do SetAlphaTo(r, 0) end
	local children = { f:GetChildren() }
	local anyDebuff = false
	for _, c in ipairs(children) do anyDebuff = anyDebuff or IsDebuff(c) end
	local isHolder = f == borrow.holder
	for _, c in ipairs(children) do
		if path[c] then
			FadeLevel(c, path, out)
		elseif IsDebuff(c) or (isHolder and not anyDebuff) then
			SetAlphaTo(c, 1)
			if ns.Yes(ns.Try(c.IsShown, c)) then out[#out + 1] = c end
		else
			SetAlphaTo(c, 0)
		end
	end
end

-- Fades everything of the game's target frame but its debuff icons
local function FadeTarget()
	local tf = _G.TargetFrame
	if not (tf and Borrowing() and not hidden.TargetFrame) then return end
	local icons = {}
	FadeLevel(tf, AuraPath(tf), icons)
	local shown, first = #icons, icons[1]
	borrow.shown = shown
	borrow.rows = ns.Plain(rawget(tf, "auraRows"))
	-- (the faded target of target mustn't take clicks: out of combat only)
	local tot = _G.TargetFrameToT
	if tot and not InCombatLockdown() and ns.Yes(ns.Try(tot.IsMouseEnabled, tot)) then
		pcall(tot.EnableMouse, tot, false)
	end
	if shown > 0 and not borrow.described then
		-- (once a session: what the icons look like, to check against this client)
		borrow.described = true
		local keys = {}
		for k, v in pairs(first) do
			if type(k) == "string" and type(v) == "table" then keys[#keys + 1] = k end
		end
		ns.Log("game's target debuff icon: %s, fields %s", tostring(ns.Plain(ns.Try(first.GetName, first)) or "?"),
			table.concat(keys, ","))
	end
	PlaceTarget()
end

-- Where a frame is on screen, in screen pixels: "name x,y wxh" (or why not)
local function Rect(f)
	if not f then return "none" end
	local name = ns.Plain(ns.Try(f.GetName, f)) or "?"
	local l, b = ns.Plain(ns.Try(f.GetLeft, f)), ns.Plain(ns.Try(f.GetBottom, f))
	local w, h = ns.Plain(ns.Try(f.GetWidth, f)), ns.Plain(ns.Try(f.GetHeight, f))
	local k = ns.Plain(ns.Try(f.GetEffectiveScale, f)) or 1
	if not (l and b and w and h) then return name .. " (no position)" end
	return ("%s %d,%d %dx%d%s"):format(name, l * k, b * k, w * k, h * k,
		ns.Yes(ns.Try(f.IsVisible, f)) and "" or " hidden")
end

-- /ff dump: everything about where the game's target debuffs are, in one go:
-- our target frame, the game's, its aura holder, and every shown frame
-- under the game's whose size is an icon's (10-60 px), with its parents
function Blizzard.DumpTarget()
	local tf = _G.TargetFrame
	ns.Log("place: ours %s; the game's %s (%s); holder %s", Rect(ns.Layout.Anchor("target")), Rect(tf),
		ns.db.borrowStay and "left in place" or (borrow.placed and "placed" or "not placed"), Rect(borrow.holder))
	if not tf then return end
	local found = 0
	local function Walk(f, depth, trail)
		for _, c in ipairs({ f:GetChildren() }) do
			local w, h = ns.Plain(ns.Try(c.GetWidth, c)), ns.Plain(ns.Try(c.GetHeight, c))
			local k = ns.Plain(ns.Try(c.GetEffectiveScale, c)) or 1
			local cname = ns.Plain(ns.Try(c.GetName, c)) or "?"
			if found < 30 and w and h and w * k >= 10 and w * k <= 60 and h * k >= 10 and h * k <= 60
				and ns.Yes(ns.Try(c.IsVisible, c)) then
				found = found + 1
				ns.Log("place: icon-sized %s in %s, alpha %s, debuff %s", Rect(c), trail,
					tostring(ns.Plain(ns.Try(c.GetEffectiveAlpha, c))), tostring(IsDebuff(c)))
			end
			if depth < 6 then Walk(c, depth + 1, trail .. ">" .. cname) end
		end
	end
	Walk(tf, 1, "TargetFrame")
	if found == 0 then ns.Log("place: nothing icon-sized shown under the game's target frame") end
end

function Blizzard.TargetStatus()
	if not Borrowing() then return "target debuffs: off" end
	if hidden.TargetFrame then return "target debuffs: the game's target frame is hidden (/reload to borrow it)" end
	return ("target debuffs: the game's, %d shown (aura holder %s), %s"):format(borrow.shown,
		(borrow.holder and borrow.holder ~= _G.TargetFrame) and "found" or "not found",
		borrow.placed and "placed under ours" or "not placed yet")
end


function Blizzard.IsHidden(name) return hidden[name] or false end

ns.OnRefresh(Blizzard.Apply)
ns.OnRefresh(CrossbarAlpha)
ns.On("PLAYER_ENTERING_WORLD", Blizzard.Apply)
ns.Every(0.5, CrossbarAlpha)
ns.OnRefresh(function()
	borrow.placed = false
	FadeTarget()
end)
ns.Every(0.1, FadeTarget)
