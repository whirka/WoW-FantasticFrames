-- Fantastic Frames: a themed frame behind the game's buffs and debuffs (top
-- right). The game's buff frames are left alone: this only reads where their
-- icons are, twice a second, and sizes a panel of our own behind them.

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

function Buffs.Status()
	return ("buffs: %d icons read%s"):format(lastRead.buttons,
		lastRead.unknown and ", some unreadable (panel covers the whole buff area)" or "")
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

local function Place(p, l, r, t, b)
	local box = { l - PAD, r + PAD, t + PAD, b - PAD_BOTTOM }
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

ns.OnRefresh(Buffs.Update)
ns.Every(0.5, Buffs.Update)
ns.On("UNIT_AURA", function(unit)
	if unit == "player" then Buffs.Update() end
end)
