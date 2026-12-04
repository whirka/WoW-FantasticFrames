-- Fantastic Frames: embellishments, optional art that goes with each theme,
-- drawn behind the frames (never over a button) and turned on or off in the
-- options:
--   Cyberpunk  circuit traces, ruler ticks, chevrons, corner brackets
--   Steampunk  brass pipes, cogs beside the map, an experience gauge
--   Fantasy    gold wings on the map, gem studs, scroll curls
--   Simple     hairline dividers, accent caps, a soft shadow
-- Each piece hangs on the frame it decorates (Layout's anchors), so it
-- follows /ff move, and is shown only while that frame is. The compact
-- layout gets its own copy: the chat's art comes out of its other side.

local _, ns = ...
local Skin, Layout, Logic = ns.Skin, ns.Layout, ns.Logic

local root
local GROUPS = { "band", "chat", "minimap", "player", "target", "bar", "xp" }

-- Drawing helpers -------------------------------------------------------------------

-- A rectangle: its `point` on `rel`'s `relPoint`, offset x, y
local function Seg(f, color, point, rel, relPoint, x, y, w, h, alpha, layer)
	local t = Skin.Rect(f, color, layer or "ARTWORK", 0, alpha)
	t:SetPoint(point, rel, relPoint, x, y)
	t:SetSize(w, h)
	return t
end

-- A rectangle centred on (x, y) from rel's relPoint, turned `deg` degrees
local function Rot(f, color, rel, relPoint, x, y, w, h, deg, layer, sub)
	local t = Skin.Rect(f, color, layer or "ARTWORK", sub)
	t:SetPoint("CENTER", rel, relPoint, x, y)
	t:SetSize(w, h)
	if t.SetRotation then t:SetRotation(math.rad(deg)) end
	return t
end

local function Dot(f, color, rel, relPoint, x, y, size, layer, sub)
	local d = Skin.Disc(f, color, size, layer or "ARTWORK", sub)
	d:SetPoint("CENTER", rel, relPoint, x, y)
	return d
end

local function Gem(f, theme, rel, relPoint, x, y)
	Rot(f, theme.border, rel, relPoint, x, y, 13, 13, 45, "OVERLAY", 0)
	Rot(f, theme.gem, rel, relPoint, x, y, 8, 8, 45, "OVERLAY", 1)
end

-- ">" (dir 1) or "<" (dir -1)
local function Chevron(f, color, rel, relPoint, x, y, dir)
	Rot(f, color, rel, relPoint, x, y + 2.5, 8, 1.5, -45 * dir)
	Rot(f, color, rel, relPoint, x, y - 2.5, 8, 1.5, 45 * dir)
end

local function Cog(f, rel, relPoint, x, y, r)
	local teeth = 10
	for i = 1, teeth do
		local a = (i - 1) / teeth * 360
		Rot(f, "#8a6a2e", rel, relPoint, x + math.cos(math.rad(a)) * (r + 2), y + math.sin(math.rad(a)) * (r + 2), 5, 5, a, "ARTWORK", 0)
	end
	Dot(f, "#8a6a2e", rel, relPoint, x, y, r * 2, "ARTWORK", 1)
	Dot(f, "#2a1b10", rel, relPoint, x, y, r * 0.7, "ARTWORK", 2)
end

-- A brass pipe, horizontal (w long) or vertical (h long)
local function Pipe(f, theme, point, rel, relPoint, x, y, w, h)
	local vertical = h > w
	Seg(f, theme.border2, point, rel, relPoint, x, y, w, h, nil, "ARTWORK")
	-- (horizontal pipes hang by their LEFT point, vertical ones by BOTTOMLEFT)
	local core = Seg(f, theme.border, point, rel, relPoint, vertical and x + 2 or x, y,
		vertical and w - 4 or w, vertical and h or h - 4, nil, "ARTWORK")
	core:SetDrawLayer("ARTWORK", 1)
end

-- Per theme -----------------------------------------------------------------------------

local A = function(name) return Layout.Anchor(name) end

-- Where the chat's art goes: out of its outer side, away from the action
-- bar (its right in the wide layout, its left in the compact one). x grows
-- outwards from that side.
local Out = {}
function Out.Set(compact) Out.s = compact and -1 or 1 end
-- A rectangle hanging from the chat's outer top corner
function Out.Seg(f, color, x, y, w, h, alpha)
	if Out.s > 0 then return Seg(f, color, "TOPLEFT", A("chat"), "TOPRIGHT", x, y, w, h, alpha) end
	return Seg(f, color, "TOPRIGHT", A("chat"), "TOPLEFT", -x, y, w, h, alpha)
end
function Out.Corner(top) return (top and "TOP" or "BOTTOM") .. (Out.s > 0 and "RIGHT" or "LEFT") end

local BUILD = {}

-- (band: the bottom background, Extras.lua; art along it hangs from its top edge)
function BUILD.neon(g, theme, band)
	local cyan, pink, yellow = theme.border, theme.border2, theme.accent
	-- band: ruler ticks under its top edge, labels above it
	for i = 0, 8 do
		local long = i % 4 == 0
		Seg(g.band, cyan, "TOPLEFT", band, "TOPLEFT", 20 + i * 20, -4, 1, long and 6 or 3, 0.7)
		Seg(g.band, cyan, "TOPRIGHT", band, "TOPRIGHT", -20 - i * 20, -4, 1, long and 6 or 3, 0.7)
	end
	local left = Skin.Text(g.band, "head", -3)
	left:SetPoint("BOTTOMLEFT", band, "TOPLEFT", 16, 6)
	left:SetText("// FF-01 LINK")
	left:SetTextColor(Logic.Hex(cyan))
	left:SetAlpha(0.8)
	local right = Skin.Text(g.band, "head", -3)
	right:SetPoint("BOTTOMRIGHT", band, "TOPRIGHT", -56, 6)
	right:SetText("SYNC")
	right:SetTextColor(Logic.Hex(cyan))
	right:SetAlpha(0.8)
	for i = 1, 4 do
		Seg(g.band, cyan, "BOTTOMLEFT", right, "BOTTOMRIGHT", 4 + (i - 1) * 7, 1, 5, 8, i < 4 and 0.9 or 0.3)
	end
	-- chat: two traces leaving its outer side
	local chat = A("chat")
	Out.Seg(g.chat, cyan, 2, -30, 22, 2, 0.8)
	Out.Seg(g.chat, cyan, 22, -30, 2, 120, 0.8)
	Out.Seg(g.chat, cyan, 22, -148, 40, 2, 0.8)
	Dot(g.chat, cyan, chat, Out.Corner(true), Out.s * 63, -149, 7)
	Out.Seg(g.chat, pink, 2, -44, 12, 1, 0.8)
	Out.Seg(g.chat, pink, 13, -44, 1, 120, 0.8)
	Out.Seg(g.chat, pink, 13, -163, 60, 1, 0.8)
	Dot(g.chat, pink, chat, Out.Corner(true), Out.s * 74, -163, 7)
	-- action bar: a trace off the face buttons
	local bar = A("actionbar")
	Seg(g.bar, cyan, "TOPLEFT", bar, "BOTTOM", 272, 89, 50, 2, 0.8)
	Seg(g.bar, cyan, "TOPLEFT", bar, "BOTTOM", 320, 159, 2, 70, 0.8)
	Seg(g.bar, cyan, "TOPLEFT", bar, "BOTTOM", 320, 159, 24, 2, 0.8)
	Dot(g.bar, cyan, bar, "BOTTOM", 346, 158, 7)
	-- minimap: chevrons pointing at it
	local map = A("minimap")
	for i = 0, 2 do
		Chevron(g.minimap, yellow, map, "TOP", -48 + i * 8, 14, 1)
		Chevron(g.minimap, yellow, map, "TOP", 48 - i * 8, 14, -1)
	end
	-- unit frames: a bracket on the outer top corner
	local player, target = A("player"), A("target")
	Seg(g.player, pink, "TOPLEFT", player, "TOPLEFT", -8, 8, 12, 2)
	Seg(g.player, pink, "TOPLEFT", player, "TOPLEFT", -8, 8, 2, 12)
	Seg(g.target, pink, "TOPRIGHT", target, "TOPRIGHT", 8, 8, 12, 2)
	Seg(g.target, pink, "TOPRIGHT", target, "TOPRIGHT", 8, 8, 2, 12)
end

function BUILD.brass(g, theme, band)
	-- band: rivets under its top edge
	for i = 0, 2 do
		Dot(g.band, theme.rivet, band, "TOPLEFT", 30 + i * 60, -12, 6)
		Dot(g.band, theme.rivet, band, "TOPRIGHT", -30 - i * 60, -12, 6)
	end
	-- chat: a pipe out of its outer side, with a coupling and an end cap
	local chat, corner, s = A("chat"), Out.Corner(false), Out.s
	Pipe(g.chat, theme, s > 0 and "LEFT" or "RIGHT", chat, corner, 0, 50, 70, 10)
	Seg(g.chat, theme.rivet, "CENTER", chat, corner, s * 34, 50, 8, 16)
	Dot(g.chat, theme.border, chat, corner, s * 72, 50, 14)
	-- action bar: a pipe from the face buttons, turning up
	local bar = A("actionbar")
	Pipe(g.bar, theme, "LEFT", bar, "BOTTOM", 268, 50, 60, 10)
	Pipe(g.bar, theme, "BOTTOMLEFT", bar, "BOTTOM", 318, 45, 10, 60)
	Dot(g.bar, theme.border, bar, "BOTTOM", 323, 50, 12)
	Seg(g.bar, theme.rivet, "CENTER", bar, "BOTTOM", 323, 82, 16, 8)
	-- minimap: two cogs at its shoulders
	local map = A("minimap")
	Cog(g.minimap, map, "CENTER", -102, 44, 16)
	Cog(g.minimap, map, "CENTER", 98, 48, 12)
	-- experience: a pressure gauge, its needle showing how far along you are
	local xp = A("xpbar")
	local cx, cy = -44, 52
	Dot(g.xp, theme.border, xp, "TOPRIGHT", cx, cy, 66, "ARTWORK", 0)
	Dot(g.xp, theme.text, xp, "TOPRIGHT", cx, cy, 56, "ARTWORK", 1)
	for i = 0, 8 do
		local a = math.rad(210 - i * 30)
		Rot(g.xp, i >= 7 and "#a8322b" or "#24170d", xp, "TOPRIGHT", cx + math.cos(a) * 22, cy + math.sin(a) * 22,
			5, 2, math.deg(a), "ARTWORK", 2)
	end
	g.needle = Rot(g.xp, "#24170d", xp, "TOPRIGHT", cx, cy, 20, 2.5, 0, "OVERLAY", 0)
	g.needleAt = { xp, cx, cy }
	Dot(g.xp, "#24170d", xp, "TOPRIGHT", cx, cy, 8, "OVERLAY", 1)
	local label = Skin.Text(g.xp, "head", -6)
	label:SetPoint("CENTER", xp, "TOPRIGHT", cx, cy - 14)
	label:SetText("XP")
	label:SetTextColor(Logic.Hex("#24170d"))
end

function BUILD.gold(g, theme, band)
	-- band: a gem at its centre, dotted gold either side
	Gem(g.band, theme, band, "TOP", 0, 0)
	for _, side in ipairs({ { "TOPLEFT", 1 }, { "TOPRIGHT", -1 } }) do
		for i = 0, 17 do
			Seg(g.band, theme.border, "CENTER", band, side[1], side[2] * (40 + i * 8), -10, 2, 1, 0.8)
		end
	end
	-- minimap: a fan of gold feathers either side
	local map = A("minimap")
	for _, s in ipairs({ 1, -1 }) do
		for i, deg in ipairs({ 30, 12, -6, -24 }) do
			local len = 50 - i * 6
			local a = math.rad(deg)
			local x, y = s * (84 + math.cos(a) * len / 2), 4 + math.sin(a) * len / 2
			local rot = s > 0 and deg or 180 - deg
			Rot(g.minimap, theme.border2, map, "CENTER", x, y, len + 2, 9, rot, "ARTWORK", i * 2 - 2)
			Rot(g.minimap, theme.border, map, "CENTER", x, y, len, 7, rot, "ARTWORK", i * 2 - 1)
		end
	end
	-- unit frames: a gem on the outer top corner
	Gem(g.player, theme, A("player"), "TOPLEFT", 0, 0)
	Gem(g.target, theme, A("target"), "TOPRIGHT", 0, 0)
	-- chat: gold curls on its top corners
	local chat = A("chat")
	for _, corner in ipairs({ "TOPLEFT", "TOPRIGHT" }) do
		Dot(g.chat, theme.border, chat, corner, 0, 0, 16, "OVERLAY", 0)
		Dot(g.chat, theme.bg:sub(1, 7), chat, corner, 0, 0, 10, "OVERLAY", 1)
		Dot(g.chat, theme.gem, chat, corner, 0, 0, 5, "OVERLAY", 2)
	end
end

function BUILD.flat(g, theme, band, compact)
	-- band: a soft shadow above it, an accent cap at its centre
	local shadow = Skin.Rect(g.band, "#000000", "BACKGROUND", 0, 0.18)
	shadow:SetPoint("BOTTOMLEFT", band, "TOPLEFT")
	shadow:SetPoint("BOTTOMRIGHT", band, "TOPRIGHT")
	shadow:SetHeight(10)
	Seg(g.band, theme.accent, "CENTER", band, "TOP", 0, 0, 60, 2)
	-- unit frames: an accent cap on their outer top edge
	Seg(g.player, theme.accent, "BOTTOMLEFT", A("player"), "TOPLEFT", 0, 3, 40, 2)
	Seg(g.target, theme.accent, "BOTTOMRIGHT", A("target"), "TOPRIGHT", 0, 3, 40, 2)
	-- hairlines beside the chat and the action bar (compact: the chat sits
	-- right beside the bar, so only the chat's)
	Out.Seg(g.chat, "#ffffff", 10, -8, 1, 192, 0.12)
	if not compact then
		local bar = A("actionbar")
		Seg(g.bar, "#ffffff", "BOTTOM", bar, "BOTTOM", -300, 10, 1, 150, 0.12)
		Seg(g.bar, "#ffffff", "BOTTOM", bar, "BOTTOM", 300, 10, 1, 150, 0.12)
	end
end

-- (one decoration per layout and theme: the owner frame is the layout's)
local function Build(f, theme, owner)
	f.groups = {}
	for _, name in ipairs(GROUPS) do
		local g = CreateFrame("Frame", nil, f)
		g:SetAllPoints()
		f.groups[name] = g
	end
	Out.Set(owner.ffCompact)
	local build = BUILD[theme.style]
	if build then build(f.groups, theme, ns.BottomStrip(), owner.ffCompact) end
	-- (the gauge's needle, if any, lives on the groups table)
	f.needle, f.needleAt = f.groups.needle, f.groups.needleAt
end

-- Showing ----------------------------------------------------------------------------

local function Shown(name)
	local f = _G[name]
	return f and ns.Yes(f:IsShown()) or false
end

local function UpdateNeedle(deco)
	if not (deco and deco.needle) then return end
	local cur, max = ns.Plain(ns.Try(UnitXP, "player")), ns.Plain(ns.Try(UnitXPMax, "player"))
	local frac = (cur and max and max > 0) and math.min(1, cur / max) or 0
	local a = math.rad(210 - 240 * frac)
	local rel, cx, cy = deco.needleAt[1], deco.needleAt[2], deco.needleAt[3]
	deco.needle:ClearAllPoints()
	deco.needle:SetPoint("CENTER", rel, "TOPRIGHT", cx + math.cos(a) * 9, cy + math.sin(a) * 9)
	if deco.needle.SetRotation then deco.needle:SetRotation(a) end
end

local function Update()
	if not root then return end
	local db = ns.db
	root:SetShown(db.embellish and true or false)
	if not db.embellish then return end
	root:SetScale(db.scale or 1)
	local compact = db.layout == "compact"
	root.wide:SetShown(not compact)
	root.compact:SetShown(compact)
	local deco = Skin.Themed(compact and root.compact or root.wide, Build, 0)
	local show = {
		band = db.bottomBg ~= "none",
		chat = db.show.chat and true or false,
		minimap = ns.MinimapMoved(),
		player = Shown("FantasticFramesPlayer"),
		target = Shown("FantasticFramesTarget"),
		bar = db.show.actionbar and true or false,
		xp = Shown("FantasticFramesXP"),
	}
	for _, name in ipairs(GROUPS) do deco.groups[name]:SetShown(show[name] or false) end
	UpdateNeedle(deco)
end

ns.OnLogin(function()
	root = CreateFrame("Frame", "FantasticFramesEmbellish", UIParent)
	root:SetAllPoints()
	root:SetFrameStrata("BACKGROUND")
	root:SetFrameLevel(1)
	root:EnableMouse(false)
	for _, layout in ipairs({ "wide", "compact" }) do
		local owner = CreateFrame("Frame", nil, root)
		owner:SetAllPoints()
		owner.ffCompact = layout == "compact"
		root[layout] = owner
	end
end)

ns.OnRefresh(Update)
ns.Every(0.25, Update)
