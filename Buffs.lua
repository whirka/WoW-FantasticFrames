-- Fantastic Frames: a themed frame behind the game's buffs and debuffs (top
-- right). The game's buff frames are left alone: this only reads where their
-- icons are, twice a second, and sizes a panel of our own behind them.

local _, ns = ...
local Skin = ns.Skin
local Buffs = {}
ns.Buffs = Buffs

local PAD, PAD_BOTTOM = 6, 14 -- (the bottom leaves room for the time left under each icon)

local panels = {} -- [game frame name] = our panel

-- Whether an aura button shows an icon (the game keeps some empty ones shown)
local function HasIcon(btn)
	local name = ns.Plain(btn:GetName())
	local icon = btn.Icon or btn.icon or (type(name) == "string" and _G[name .. "Icon"])
	if type(icon) ~= "table" or not icon.GetTexture then return false end
	return ns.Yes(icon:IsShown()) and ns.Plain(icon:GetTexture()) ~= nil
end

-- The shown aura buttons under frame (icon-sized frames with an icon, two
-- levels down at most)
local function Scan(frame, out, depth)
	for _, c in ipairs({ frame:GetChildren() }) do
		if ns.Yes(c:IsVisible()) then
			local w, h = ns.Plain(c:GetWidth()), ns.Plain(c:GetHeight())
			if w and h and w >= 14 and w <= 64 and h >= 14 and h <= 80 then
				if HasIcon(c) then out[#out + 1] = c end
			elseif depth < 2 then
				Scan(c, out, depth + 1)
			end
		end
	end
end

-- The box around frame's shown buttons, in UIParent's units, or nil
function Buffs.Bounds(frame)
	local buttons = {}
	Scan(frame, buttons, 0)
	local l, r, t, b
	local ui = ns.Plain(UIParent:GetEffectiveScale()) or 1
	for _, btn in ipairs(buttons) do
		local k = (ns.Plain(btn:GetEffectiveScale()) or ui) / ui
		local bl, br = ns.Plain(btn:GetLeft()), ns.Plain(btn:GetRight())
		local bt, bb = ns.Plain(btn:GetTop()), ns.Plain(btn:GetBottom())
		if bl and br and bt and bb then
			l = math.min(l or math.huge, bl * k)
			r = math.max(r or -math.huge, br * k)
			t = math.max(t or -math.huge, bt * k)
			b = math.min(b or math.huge, bb * k)
		end
	end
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
			if on and game and ns.Yes(game:IsVisible()) then l, r, t, b = Buffs.Bounds(game) end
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
