-- Fantastic Frames: the minimap, moved to the bottom centre in a themed frame:
-- a square with neon brackets (Cyberpunk), a geared brass bezel (Steampunk),
-- a gold ring with a gem (Fantasy), or a plain square (Simple). Zone and
-- clock are drawn on it; the mouse wheel zooms.
--
-- The game's Minimap frame is moved into our anchor at login (only then: to
-- put it back, turn the option off and /reload).

local _, ns = ...
local Skin, Layout = ns.Skin, ns.Layout

local SIZE = 146
local MASKS = {
	round = "Interface\\CharacterFrame\\TempPortraitAlphaMask",
	square = "Interface\\Buttons\\WHITE8X8",
}

local moved = false
local back, front
local HideGameRing, PlaceAddonButtons -- (below)

function ns.MinimapMoved() return moved end

-- Other addons (minimap buttons) ask this
function GetMinimapShape()
	if moved and ns.Theme().minimap == "square" then return "SQUARE" end
	return "ROUND"
end

local function BuildBack(f, theme)
	local half = SIZE / 2
	if theme.style == "neon" then
		local fill = Skin.Rect(f, theme.border)
		fill:SetPoint("CENTER")
		fill:SetSize(SIZE + 4, SIZE + 4)
		-- magenta L-brackets just outside each corner
		local e = half + 6
		for _, s in ipairs({ { -1, 1 }, { 1, 1 }, { -1, -1 }, { 1, -1 } }) do
			local h = Skin.Rect(f, theme.border2, "BORDER")
			h:SetSize(18, 3)
			h:SetPoint("CENTER", f, "CENTER", s[1] * (e - 9), s[2] * e)
			local v = Skin.Rect(f, theme.border2, "BORDER")
			v:SetSize(3, 18)
			v:SetPoint("CENTER", f, "CENTER", s[1] * e, s[2] * (e - 9))
		end
	elseif theme.style == "brass" then
		local teeth = 30
		for i = 1, teeth do
			local a = (i - 1) / teeth * 2 * math.pi
			local t = Skin.Rect(f, theme.border2)
			t:SetSize(9, 9)
			t:SetPoint("CENTER", f, "CENTER", math.cos(a) * (half + 10), math.sin(a) * (half + 10))
			if t.SetRotation then t:SetRotation(a) end
		end
		local ring = Skin.Disc(f, theme.border, SIZE + 16, "BORDER", 0)
		ring:SetPoint("CENTER")
		local inner = Skin.Disc(f, theme.border2, SIZE + 6, "BORDER", 1)
		inner:SetPoint("CENTER")
	elseif theme.style == "gold" then
		local glow = Skin.Disc(f, "#d9b45a40", SIZE + 30, "BACKGROUND")
		glow:SetPoint("CENTER")
		local ring = Skin.Disc(f, theme.border, SIZE + 16, "BORDER", 0)
		ring:SetPoint("CENTER")
		local dark = Skin.Disc(f, "#0f1228", SIZE + 10, "BORDER", 1)
		dark:SetPoint("CENTER")
		local ticks = 48
		for i = 1, ticks do
			local a = (i - 1) / ticks * 2 * math.pi
			local t = Skin.Rect(f, "#3a2f14", "BORDER", 2)
			t:SetSize(1.5, 4)
			t:SetPoint("CENTER", f, "CENTER", math.cos(a) * (half + 3), math.sin(a) * (half + 3))
			if t.SetRotation then t:SetRotation(a + math.pi / 2) end
		end
		local lip = Skin.Disc(f, theme.border, SIZE + 3, "BORDER", 3)
		lip:SetPoint("CENTER")
	else
		local edge = Skin.Rect(f, "#ffffff33")
		edge:SetPoint("CENTER")
		edge:SetSize(SIZE + 2, SIZE + 2)
	end
end

local function BuildFront(f, theme)
	local half = SIZE / 2
	f.zone = Skin.Text(f, "head", -2)
	f.clock = Skin.Text(f, "body", -1)
	f.zone:SetJustifyH("CENTER")
	if theme.style == "flat" then
		local strip = Skin.Rect(f, "#101115b3", "BACKGROUND")
		strip:SetPoint("TOPLEFT", f, "CENTER", -half, half)
		strip:SetPoint("BOTTOMRIGHT", f, "CENTER", half, half - 20)
		f.zone:SetPoint("LEFT", strip, "LEFT", 8, 0)
		f.zone:SetJustifyH("LEFT")
		f.clock:SetPoint("RIGHT", strip, "RIGHT", -8, 0)
	else
		f.zone:SetPoint("TOP", f, "CENTER", 0, half - 9)
		f.zone:SetWidth(SIZE - 30)
		f.clock:SetPoint("BOTTOM", f, "CENTER", 0, -half + 8)
	end
	if theme.style == "gold" then
		local setting = Skin.Diamond(f, theme.border, 16, "ARTWORK", 0)
		setting:SetPoint("CENTER", f, "CENTER", 0, half + 8)
		local gem = Skin.Diamond(f, theme.gem, 10, "ARTWORK", 1)
		gem:SetPoint("CENTER", f, "CENTER", 0, half + 8)
	end
	f.zone:SetTextColor(ns.Color(theme.style == "neon" and "border" or "text", theme))
	f.clock:SetTextColor(ns.Color("accent", theme))
end

local function UpdateTexts()
	if not (moved and front) then return end
	local deco = front.ffThemed and front.ffThemed[ns.ThemeName()]
	if not deco then return end
	local zone = ns.Try(GetMinimapZoneText) or ""
	deco.zone:SetText(ns.Theme().upper and not ns.IsSecret(zone) and zone:upper() or zone)
	local clock = GameTime_GetTime and ns.Try(GameTime_GetTime, false) or date("%H:%M")
	deco.clock:SetText(clock or "")
end

local function Move()
	local map = _G.Minimap
	if not map or moved then return end
	local anchor = Layout.Anchor("minimap")
	local ok, err = pcall(function()
		map:SetParent(anchor)
		map:ClearAllPoints()
		map:SetPoint("CENTER", anchor, "CENTER")
		map:SetSize(SIZE, SIZE)
		map:SetFrameStrata(anchor:GetFrameStrata())
		map:SetFrameLevel(anchor:GetFrameLevel() + 3)
	end)
	if not ok then
		ns.Log("couldn't move the minimap: %s", tostring(err))
		return
	end
	moved = true
	HideGameRing()

	back = CreateFrame("Frame", nil, anchor)
	back:SetAllPoints()
	back:SetFrameLevel(anchor:GetFrameLevel() + 1)
	front = CreateFrame("Frame", nil, anchor)
	front:SetAllPoints()
	front:SetFrameLevel(anchor:GetFrameLevel() + 8)

	-- The mouse wheel zooms (this frame takes only the wheel, not clicks)
	local wheel = CreateFrame("Frame", nil, anchor)
	wheel:SetAllPoints()
	wheel:SetFrameLevel(anchor:GetFrameLevel() + 9)
	wheel:EnableMouse(false)
	wheel:EnableMouseWheel(true)
	wheel:SetScript("OnMouseWheel", function(_, delta)
		local zoom, levels = map:GetZoom(), map:GetZoomLevels()
		map:SetZoom(math.max(0, math.min(levels - 1, zoom + (delta > 0 and 1 or -1))))
	end)

	-- Mail and other indicators, if the game has them, come along
	local indicators = _G.MinimapCluster and _G.MinimapCluster.IndicatorFrame or _G.MiniMapMailFrame
	if indicators then
		pcall(function()
			indicators:SetParent(front)
			indicators:ClearAllPoints()
			indicators:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", -4, -4)
		end)
	end
end

ns.OnLogin(function()
	if ns.db.show.minimap then Move() end
end)

ns.OnRefresh(function()
	Layout.Anchor("minimap").ffEnabled = moved
	if not moved then return end
	pcall(_G.Minimap.SetMaskTexture, _G.Minimap, MASKS[ns.Theme().minimap] or MASKS.round)
	Skin.Themed(back, BuildBack, 0)
	Skin.Themed(front, BuildFront, 0)
	UpdateTexts()
	PlaceAddonButtons()
end)

-- The game's own ring (compass) and zoom buttons travel with the minimap:
-- moved into a hidden frame (no hooks; checked again every second, in case
-- the game puts them back)
local stash = CreateFrame("Frame")
stash:Hide()
function HideGameRing()
	local map = _G.Minimap
	for _, region in ipairs({ _G.MinimapCompassTexture, _G.MinimapCompassTextureUnderlay, _G.MinimapBorder,
		_G.MinimapBorderTop, _G.MinimapNorthTag, map and map.ZoomIn, map and map.ZoomOut,
		_G.MinimapZoomIn, _G.MinimapZoomOut }) do
		if region and region.GetParent and region:GetParent() ~= stash then
			pcall(region.SetParent, region, stash)
		end
	end
	if map then
		for _, fn in ipairs({ "SetArchBlobRingScalar", "SetArchBlobRingAlpha", "SetQuestBlobRingScalar", "SetQuestBlobRingAlpha" }) do
			if map[fn] then pcall(map[fn], map, 0) end
		end
	end
end

-- Other addons' minimap buttons (LibDBIcon) are placed around the minimap
-- at its size and shape when they load, which is before we move and resize
-- it: put each back at its own saved angle around our minimap whenever the
-- buttons, the shape or the size change. (Only positions: their settings
-- and drag scripts are theirs.)
local lastButtons
function PlaceAddonButtons()
	local lib = LibStub and LibStub("LibDBIcon-1.0", true)
	if not (moved and lib and lib.GetButtonList and lib.SetButtonToPosition) then return end
	local list = lib:GetButtonList()
	local sig = #list .. ":" .. GetMinimapShape() .. ":" .. tostring(ns.Plain(_G.Minimap:GetWidth()))
	if sig == lastButtons then return end
	lastButtons = sig
	for _, name in ipairs(list) do
		local button = lib:GetMinimapButton(name)
		if button then
			local pos = (type(button.db) == "table" and button.db.minimapPos) or button.minimapPos
			pcall(lib.SetButtonToPosition, lib, button, pos)
		end
	end
end

-- The game's Edit Mode may take the minimap back into its own frame: if so,
-- dock it again (out of combat)
local function KeepDocked()
	local map = _G.Minimap
	if not (moved and map) or InCombatLockdown() then return end
	HideGameRing()
	local anchor = Layout.Anchor("minimap")
	local _, rel = map:GetPoint(1)
	if map:GetParent() ~= anchor or rel ~= anchor then
		pcall(function()
			map:SetParent(anchor)
			map:ClearAllPoints()
			map:SetPoint("CENTER", anchor, "CENTER")
			map:SetSize(SIZE, SIZE)
			map:SetFrameLevel(anchor:GetFrameLevel() + 3)
		end)
		ns.Log("minimap docked again")
	end
end

ns.Every(1, function()
	UpdateTexts()
	KeepDocked()
	PlaceAddonButtons()
end)
ns.On("ZONE_CHANGED", UpdateTexts)
ns.On("ZONE_CHANGED_INDOORS", UpdateTexts)
ns.On("ZONE_CHANGED_NEW_AREA", UpdateTexts)
