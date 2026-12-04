-- Fantastic Frames: the game's tooltips in the theme.
--
-- No hooks and nothing written onto the tooltips: each gets a child frame of
-- ours holding a themed panel, one frame level below the tooltip (under its
-- text), and the tooltip's own border and background (its NineSlice) are
-- faded out (alpha 0), as the crossbar is. Being a child, ours shows and
-- hides with the tooltip; its OnUpdate keeps the two in step while it shows.
-- A tooltip that doesn't fit (no NineSlice, or ours can't go below its
-- text) is left as the game draws it.

local _, ns = ...
local Skin = ns.Skin
local Tooltips = {}
ns.Tooltips = Tooltips

local NAMES = { "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "EmbeddedItemTooltip" }

local decos = {} -- [tooltip] = our frame
local themed = {} -- [tooltip] = true while ours is in place of the game's

local function BuildPanel(f, theme) Skin.Panel(f, theme) end

local function SetNineAlpha(nine, want)
	if type(nine) ~= "table" or not nine.GetAlpha then return end
	local alpha = ns.Plain(nine:GetAlpha())
	if alpha and math.abs(alpha - want) > 0.01 then nine:SetAlpha(want) end
end

local function SetLevel(f, level)
	if ns.Plain(f:GetFrameLevel()) ~= level then f:SetFrameLevel(level) end
end

-- Puts ours in place of the game's look, or the game's back.
-- d: ours; d.inner holds the themed panels (one per theme, Skin.Themed).
local function Apply(tip, d)
	local nine = tip.NineSlice
	local level = ns.Plain(tip:GetFrameLevel()) or 0
	local want = ns.db and ns.db.show.tooltips and type(nine) == "table" and level > 0 or false
	if want then
		local below = level - 1
		local panel = Skin.Themed(d.inner, BuildPanel, 0)
		SetLevel(d, below)
		SetLevel(d.inner, below)
		SetLevel(panel, below)
		-- (if the game won't put ours under the tooltip's text, ours would cover it)
		want = (ns.Plain(panel:GetFrameLevel()) or level) < level
	end
	d.inner:SetShown(want)
	SetNineAlpha(nine, want and 0 or 1)
	themed[tip] = want or nil
end

local function Deco(tip)
	local d = decos[tip]
	if d then return d end
	d = CreateFrame("Frame", nil, tip)
	d:SetAllPoints()
	d:EnableMouse(false)
	-- (the panels live on inner, so ours can be off while d's OnUpdate keeps
	-- running whenever the tooltip shows)
	d.inner = CreateFrame("Frame", nil, d)
	d.inner:SetAllPoints()
	d.inner:EnableMouse(false)
	d:SetScript("OnUpdate", function(self) Apply(tip, self) end)
	decos[tip] = d
	return d
end

function Tooltips.Update()
	for _, name in ipairs(NAMES) do
		local tip = _G[name]
		if type(tip) == "table" and tip.GetFrameLevel then Apply(tip, Deco(tip)) end
	end
end

function Tooltips.IsThemed(tip) return themed[tip] or false end

ns.OnRefresh(Tooltips.Update)
