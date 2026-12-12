-- Fantastic Frames: the experience bar (bottom right; hidden at max level)
-- and /ff status.

local _, ns = ...
local Logic, Skin, Layout = ns.Logic, ns.Skin, ns.Layout

local xp

local function MaxLevel()
	return (GetMaxLevelForPlayerExpansion and ns.Try(GetMaxLevelForPlayerExpansion)) or MAX_PLAYER_LEVEL or 60
end

local function UpdateXP()
	if not xp then return end
	local level = ns.Plain(ns.Try(UnitLevel, "player")) or 0
	local cur, max = ns.Plain(ns.Try(UnitXP, "player")), ns.Plain(ns.Try(UnitXPMax, "player"))
	local show = ns.db.show.xpbar and cur and max and max > 0 and level < MaxLevel()
	xp:SetShown(show and true or false)
	if not show then return end
	xp.bar:SetMinMaxValues(0, max)
	xp.bar:SetValue(cur)
	local rested = ns.Plain(ns.Try(GetXPExhaustion))
	local r, g, b = ns.Color("xp")
	if rested and rested > 0 then r, g, b = math.min(1, r + 0.15), math.min(1, g + 0.15), math.min(1, b + 0.25) end
	xp.bar:SetStatusBarColor(r, g, b)
	xp.text = ("Experience %s / %s (%d%%)%s"):format(Logic.ShortNumber(cur), Logic.ShortNumber(max),
		Logic.Percent(cur, max), rested and rested > 0 and (", rested " .. Logic.ShortNumber(rested)) or "")
end

ns.OnLogin(function()
	local anchor = Layout.Anchor("xpbar")
	xp = CreateFrame("Frame", "FantasticFramesXP", anchor)
	xp:SetAllPoints()
	xp.bar = Skin.Bar(xp, 8)
	xp.bar:SetPoint("BOTTOMLEFT")
	xp.bar:SetPoint("BOTTOMRIGHT")
	xp:EnableMouse(true)
	xp:SetScript("OnEnter", function(self)
		if not (GameTooltip and self.text) then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(self.text, 1, 1, 1)
		GameTooltip:Show()
	end)
	xp:SetScript("OnLeave", GameTooltip_Hide)
end)

ns.OnRefresh(function()
	if not xp then return end
	Layout.Anchor("xpbar").ffEnabled = ns.db.show.xpbar
	Skin.StyleBar(xp.bar)
	UpdateXP()
end)
ns.On("PLAYER_XP_UPDATE", UpdateXP)
ns.On("PLAYER_LEVEL_UP", UpdateXP)
ns.On("UPDATE_EXHAUSTION", UpdateXP)

-- The bottom background: one band across the whole bottom of the screen,
-- behind the chat, the bars and the minimap. Styles: the theme's panel
-- colour with its edge along the top, the same fading out upwards, or plain
-- dark; with its own opacity.

local strip
local STRIP_HEIGHT = 250 -- at 100% scale
ns.BOTTOM_HEIGHT = STRIP_HEIGHT
local FADE_BANDS = 10

local function Solid(color) return color:sub(1, 7) end -- (without its alpha: the opacity setting decides)

local function TopEdge(f, theme)
	local function Line(color, thick, y)
		local t = Skin.Rect(f, color, "ARTWORK")
		t:SetPoint("TOPLEFT", 0, y or 0)
		t:SetPoint("TOPRIGHT", 0, y or 0)
		t:SetHeight(thick)
		return t
	end
	if theme.style == "neon" then
		Line(theme.border, 1)
		Line(theme.border2, 1, -3)
	elseif theme.style == "brass" then
		Line(theme.border, 3)
		Line(theme.border2, 1, -5)
	elseif theme.style == "gold" then
		Line(theme.border, 2)
		Line(theme.border2, 1, -4)
		local setting = Skin.Diamond(f, theme.border, 14, "OVERLAY", 0)
		setting:SetPoint("CENTER", f, "TOP", 0, -1)
		local gem = Skin.Diamond(f, theme.gem, 9, "OVERLAY", 1)
		gem:SetPoint("CENTER", f, "TOP", 0, -1)
	else
		Line(theme.border, 1)
	end
end

local BUILD = {
	theme = function(f, theme)
		local fill = Skin.Rect(f, Solid(theme.bg))
		fill:SetAllPoints()
		TopEdge(f, theme)
	end,
	fade = function(f, theme)
		-- bands, fully opaque at the bottom, fading out towards the top
		for i = 1, FADE_BANDS do
			local band = Skin.Rect(f, Solid(theme.bg), "BACKGROUND", 0, 1 - (i - 1) / FADE_BANDS)
			band:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, (i - 1) / FADE_BANDS * STRIP_HEIGHT)
			band:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, (i - 1) / FADE_BANDS * STRIP_HEIGHT)
			band:SetHeight(STRIP_HEIGHT / FADE_BANDS)
		end
	end,
	dark = function(f)
		local fill = Skin.Rect(f, "#000000")
		fill:SetAllPoints()
	end,
}

local function UpdateStrip()
	if not strip then return end
	local style = ns.db.bottomBg
	local on = BUILD[style] ~= nil
	strip:SetShown(on)
	if not on then return end
	local scale = ns.db.scale or 1
	strip:SetHeight(STRIP_HEIGHT * scale)
	-- Wide: the whole screen. Compact: the centred block, chat to experience bar.
	strip:ClearAllPoints()
	local width = ns.db.layout == "compact" and Layout.CompactWidth() * scale
	local screen = ns.Plain(UIParent:GetWidth())
	if width and not (screen and width >= screen) then
		strip:SetPoint("BOTTOM")
		strip:SetWidth(width)
	else
		strip:SetPoint("BOTTOMLEFT")
		strip:SetPoint("BOTTOMRIGHT")
	end
	strip:SetAlpha(ns.db.bottomAlpha or 0.7)
	for name, owner in pairs(strip.styles) do owner:SetShown(name == style) end
	local owner = strip.styles[style]
	if not owner then
		owner = CreateFrame("Frame", nil, strip)
		owner:SetPoint("BOTTOMLEFT")
		owner:SetPoint("BOTTOMRIGHT")
		owner:SetHeight(STRIP_HEIGHT)
		strip.styles[style] = owner
	end
	-- (the bands are laid out at 100%: the owner is scaled instead)
	owner:SetScale(ns.db.scale or 1)
	Skin.Themed(owner, BUILD[style], 0)
end

ns.OnLogin(function()
	strip = CreateFrame("Frame", "FantasticFramesBottom", UIParent)
	strip:SetFrameStrata("BACKGROUND")
	strip:SetFrameLevel(0)
	strip:SetPoint("BOTTOMLEFT")
	strip:SetPoint("BOTTOMRIGHT")
	strip:SetHeight(STRIP_HEIGHT)
	strip:EnableMouse(false)
	strip.styles = {}
end)

ns.OnRefresh(UpdateStrip)

-- The band, for art that hangs along its top edge (Embellish.lua)
function ns.BottomStrip() return strip end

-- /ff status ---------------------------------------------------------------------------

function ns.Status()
	local db = ns.db
	ns.Print("theme %s, bar mode %s (setting %s; Gamepad UI crossbar %s), scale %d%%, frames %s.",
		ns.Theme().label, ns.Mode(), db.mode, ns.GamepadAvailable() and "on" or "off",
		db.scale * 100 + 0.5, db.locked and "locked" or "unlocked")
	if ns.Crossbar and ns.Crossbar.Status then ns.Print(ns.Crossbar.Status()) end
	if ns.Slots then ns.Print(ns.Slots.Status()) end
	ns.Print(ns.Blizzard.TargetStatus())
	if ns.Units and ns.Units.FeedbackStatus then ns.Print(ns.Units.FeedbackStatus()) end
	if ns.Legend then ns.Print(ns.Legend.Status()) end
	if ns.ClassBars then ns.Print(ns.ClassBars.Status()) end
	if ns.Buffs then ns.Print(ns.Buffs.Status()) end
	ns.Print(ns.PadStyleStatus())
	if ns.KeyBars and ns.KeyBars.ExitStatus then ns.Print(ns.KeyBars.ExitStatus()) end
	ns.Print("minimap %s. Hidden game frames: %s.", ns.MinimapMoved() and "moved" or "not moved",
		(function()
			local names = {}
			for _, n in ipairs({ "PlayerFrame", "TargetFrame", "FocusFrame", "PartyFrame", "PlayerCastingBarFrame",
				"MinimapCluster", "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight",
				"StatusTrackingBarManager", "MainStatusTrackingBarContainer" }) do
				if ns.Blizzard.IsHidden(n) then names[#names + 1] = n end
			end
			return #names > 0 and table.concat(names, ", ") or "none"
		end)())
end
