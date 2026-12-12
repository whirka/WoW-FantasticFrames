-- Fantastic Frames: drawing. Panels, bars, fonts and controller glyphs, made
-- from plain colour textures and lines (no art files), per theme style:
-- neon (Cyberpunk), brass (Steampunk), gold (Fantasy), flat (Simple).
--
-- Theme switching: each owner frame keeps one decoration frame per theme
-- (Skin.Themed), built the first time that theme is shown; switching only
-- shows one and hides the others, so it also works in combat.

local _, ns = ...
local Logic = ns.Logic
local Skin = {}
ns.Skin = Skin

local WHITE = "Interface\\Buttons\\WHITE8X8"
local DISC = "Interface\\CharacterFrame\\TempPortraitAlphaMask" -- a white disc
Skin.WHITE, Skin.DISC = WHITE, DISC

-- Shapes ----------------------------------------------------------------------

function Skin.Rect(f, color, layer, sub, alpha)
	local t = f:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
	local r, g, b, a = Logic.Hex(color)
	t:SetColorTexture(r, g, b, a * (alpha or 1))
	return t
end

function Skin.Disc(f, color, size, layer, sub)
	local t = f:CreateTexture(nil, layer or "BORDER", nil, sub or 0)
	t:SetTexture(DISC)
	t:SetVertexColor(Logic.Hex(color))
	t:SetSize(size, size)
	return t
end

-- A square turned 45 degrees (a diamond)
function Skin.Diamond(f, color, size, layer, sub)
	local t = Skin.Rect(f, color, layer or "BORDER", sub)
	t:SetSize(size, size)
	if t.SetRotation then t:SetRotation(math.rad(45)) end
	return t
end

-- A border `thick` px wide, `inset` px inside the frame's edge (negative: outside)
function Skin.Border(f, color, thick, inset, layer, sub)
	inset, thick = inset or 0, thick or 1
	local top = Skin.Rect(f, color, layer or "BORDER", sub)
	top:SetPoint("TOPLEFT", inset, -inset)
	top:SetPoint("TOPRIGHT", -inset, -inset)
	top:SetHeight(thick)
	local bottom = Skin.Rect(f, color, layer or "BORDER", sub)
	bottom:SetPoint("BOTTOMLEFT", inset, inset)
	bottom:SetPoint("BOTTOMRIGHT", -inset, inset)
	bottom:SetHeight(thick)
	local left = Skin.Rect(f, color, layer or "BORDER", sub)
	left:SetPoint("TOPLEFT", inset, -inset - thick)
	left:SetPoint("BOTTOMLEFT", inset, inset + thick)
	left:SetWidth(thick)
	local right = Skin.Rect(f, color, layer or "BORDER", sub)
	right:SetPoint("TOPRIGHT", -inset, -inset - thick)
	right:SetPoint("BOTTOMRIGHT", -inset, inset + thick)
	right:SetWidth(thick)
	return { top, bottom, left, right }
end

-- The neon style's corner brackets (top-left and bottom-right)
local function Brackets(f, color, len)
	len = len or 12
	for _, c in ipairs({ { "TOPLEFT", 1, -1 }, { "BOTTOMRIGHT", -1, 1 } }) do
		local h = Skin.Rect(f, color, "ARTWORK")
		h:SetSize(len, 3)
		h:SetPoint(c[1], f, c[1], 0, 0)
		local v = Skin.Rect(f, color, "ARTWORK")
		v:SetSize(3, len)
		v:SetPoint(c[1], f, c[1], 0, 0)
	end
end

-- Theme decoration ------------------------------------------------------------

-- Shows owner's decoration for the current theme, building it with
-- build(frame, theme, owner) the first time.
function Skin.Themed(owner, build, levelOffset)
	owner.ffThemed = owner.ffThemed or {}
	local name = ns.ThemeName()
	for k, f in pairs(owner.ffThemed) do f:SetShown(k == name) end
	local f = owner.ffThemed[name]
	if not f then
		f = CreateFrame("Frame", nil, owner)
		f:SetAllPoints(owner)
		f:SetFrameLevel(math.max(0, owner:GetFrameLevel() + (levelOffset or 0)))
		build(f, ns.Theme(), owner)
		owner.ffThemed[name] = f
	end
	return f
end

-- A themed panel: fill, borders and ornaments. alt: the second border colour
-- (hostile targets in Cyberpunk).
function Skin.Panel(f, theme, alt)
	local border = alt and theme.border2 or theme.border
	local bg = Skin.Rect(f, theme.bg, "BACKGROUND")
	bg:SetAllPoints()
	if theme.style == "neon" then
		Skin.Border(f, border, 1, 0)
		Brackets(f, border)
	elseif theme.style == "brass" then
		Skin.Border(f, theme.border, 2, 0)
		Skin.Border(f, theme.border2, 1, 4)
		for _, c in ipairs({ { "TOPLEFT", 7, -7 }, { "TOPRIGHT", -7, -7 }, { "BOTTOMLEFT", 7, 7 }, { "BOTTOMRIGHT", -7, 7 } }) do
			local rivet = Skin.Disc(f, theme.rivet, 5, "ARTWORK")
			rivet:SetPoint("CENTER", f, c[1], c[2], c[3])
		end
	elseif theme.style == "gold" then
		Skin.Border(f, theme.border, 2, 0)
		Skin.Border(f, theme.border2, 1, -4)
		local setting = Skin.Diamond(f, theme.border, 13, "ARTWORK", 0)
		setting:SetPoint("CENTER", f, "TOP", 0, 0)
		local gem = Skin.Diamond(f, theme.gem, 8, "ARTWORK", 1)
		gem:SetPoint("CENTER", f, "TOP", 0, 0)
	else
		Skin.Border(f, theme.border, 1, 0)
	end
end

-- Fonts -------------------------------------------------------------------------

local fontStrings = {}

local function ApplyFont(fs, theme)
	local path = fs.ffRole == "head" and theme.head or theme.body
	local size = (fs.ffRole == "head" and theme.headSize or theme.bodySize) + (fs.ffDelta or 0)
	if fs:SetFont(path, size, fs.ffFlags or "") == false then
		fs:SetFont(STANDARD_TEXT_FONT, size, fs.ffFlags or "")
	end
	fs:SetShadowColor(0, 0, 0, 0.85)
	fs:SetShadowOffset(1, -1)
end

-- A font string in the theme's heading ("head") or body font, `delta` px
-- bigger or smaller than the theme's size
function Skin.Text(parent, role, delta, flags, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY")
	fs.ffRole, fs.ffDelta, fs.ffFlags = role or "body", delta or 0, flags
	fs:SetWordWrap(false)
	ApplyFont(fs, ns.Theme())
	table.insert(fontStrings, fs)
	return fs
end

function Skin.ApplyFonts()
	local theme = ns.Theme()
	for _, fs in ipairs(fontStrings) do ApplyFont(fs, theme) end
end

-- The names above characters' heads (and their guild names): the game reads
-- UNIT_NAME_FONT once, when you enter the world, so this is set as the
-- addon loads, from the theme you had then. A theme switch shows on these
-- names at your next login.
local worldNamesFont
ns.OnLoad(function()
	if not ns.db.worldNames then return end
	worldNamesFont = ns.Theme().names
	if worldNamesFont then UNIT_NAME_FONT = worldNamesFont end
end)

-- Whether the names above heads are in a different theme's font than now
function Skin.WorldNamesStale()
	return worldNamesFont ~= nil and worldNamesFont ~= ns.Theme().names
end

function Skin.SetColor(region, key, alpha)
	local r, g, b, a = ns.Color(key)
	if region.SetTextColor then
		region:SetTextColor(r, g, b, a * (alpha or 1))
	else
		region:SetVertexColor(r, g, b, a * (alpha or 1))
	end
end

-- A name in the theme's case (Cyberpunk shouts)
function Skin.Name(text)
	if ns.Theme().upper and type(text) == "string" and not ns.IsSecret(text) then return text:upper() end
	return text
end

-- Bars --------------------------------------------------------------------------

local TICK_GAP = 14

local function BarDeco(f, theme, bar)
	if theme.style == "neon" then
		f.ticks = {}
		for k = 1, 60 do
			local t = Skin.Rect(f, "#07060d", "OVERLAY", 0, 0.9)
			t:SetWidth(2)
			t:SetPoint("TOPLEFT", bar, "TOPLEFT", k * TICK_GAP, 0)
			t:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", k * TICK_GAP, 0)
			f.ticks[k] = t
		end
	elseif theme.style == "brass" then
		Skin.Border(f, theme.border2, 1, -1)
		local shine = Skin.Rect(f, "#ffffff", "OVERLAY", 0, 0.2)
		shine:SetPoint("TOPLEFT", bar:GetStatusBarTexture(), "TOPLEFT", 0, -1)
		shine:SetPoint("TOPRIGHT", bar:GetStatusBarTexture(), "TOPRIGHT", 0, -1)
		shine:SetHeight(2)
	elseif theme.style == "gold" then
		Skin.Border(f, theme.border2, 1, -1)
	end
end

local BAR_BG = { neon = "#1c1830", brass = "#120b06", gold = "#070914", flat = "#ffffff14" }

local function UpdateTicks(bar)
	local deco = bar.ffThemed and bar.ffThemed[ns.ThemeName()]
	if not (deco and deco.ticks) then return end
	local w = bar:GetWidth() or 0
	for k, t in ipairs(deco.ticks) do t:SetShown(k * TICK_GAP < w - 4) end
end

-- A status bar with a themed background and overlay
function Skin.Bar(parent, height)
	local bar = CreateFrame("StatusBar", nil, parent)
	bar:SetStatusBarTexture(WHITE)
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(1)
	if height then bar:SetHeight(height) end
	bar.bg = bar:CreateTexture(nil, "BACKGROUND")
	bar.bg:SetAllPoints()
	bar:SetScript("OnSizeChanged", UpdateTicks)
	return bar
end

function Skin.StyleBar(bar)
	local theme = ns.Theme()
	bar.bg:SetColorTexture(Logic.Hex(BAR_BG[theme.style] or "#00000080"))
	Skin.Themed(bar, BarDeco, 1)
	UpdateTicks(bar)
end

function Skin.SetBarColor(bar, r, g, b)
	bar:SetStatusBarColor(r, g, b, 1)
end

-- Controller glyphs ------------------------------------------------------------
-- Drawn with lines: filled arrows for the D-pad, and for the face buttons
-- either outlined shapes in their PlayStation colours or a letter in a ring
-- (Xbox, Nintendo), whichever the pad plugged in uses (ns.PadStyle).

local GLYPH_COLOR = { triangle = "#40e0b0", circle = "#ff6878", cross = "#88b0ff", square = "#ff90dc" }

local function Line(g, size, x1, y1, x2, y2, color, thick)
	local l = g:CreateLine(nil, "OVERLAY")
	l:SetThickness(thick or 1.5)
	l:SetColorTexture(Logic.Hex(color))
	l:SetStartPoint("BOTTOMLEFT", g, x1 * size, y1 * size)
	l:SetEndPoint("BOTTOMLEFT", g, x2 * size, y2 * size)
end

local function Ring(g, size, radius, color, thick)
	local n = 14
	for i = 0, n - 1 do
		local a1, a2 = i / n * 2 * math.pi, (i + 1) / n * 2 * math.pi
		Line(g, size, 0.5 + math.cos(a1) * radius, 0.5 + math.sin(a1) * radius,
			0.5 + math.cos(a2) * radius, 0.5 + math.sin(a2) * radius, color, thick)
	end
end

local ROT = { up = 0, right = -90, down = 180, left = 90 }

-- (x, y) in 0..1 turned round the centre by `deg`
local function Turn(x, y, deg)
	local a = math.rad(deg)
	local dx, dy = x - 0.5, y - 0.5
	return 0.5 + dx * math.cos(a) - dy * math.sin(a), 0.5 + dx * math.sin(a) + dy * math.cos(a)
end

-- One drawing of `kind` in `style`, filling g
local function DrawGlyph(g, kind, size, style, dpadColor)
	local letter, letterColor = Logic.GlyphLetter(kind, style)
	local color = GLYPH_COLOR[kind] or dpadColor or "#ffffff"
	if ROT[kind] then
		-- a filled arrow: horizontal strokes narrowing to the tip, turned
		for i = 0, 6 do
			local y = 0.2 + i * 0.1
			local half = 0.36 * (1 - i / 6.5)
			local x1, y1 = Turn(0.5 - half, y, ROT[kind])
			local x2, y2 = Turn(0.5 + half, y, ROT[kind])
			Line(g, size, x1, y1, x2, y2, color, 1.6)
		end
	elseif letter then
		-- a letter in a ring of its colour
		Ring(g, size, 0.46, letterColor, 1.2)
		local text = g:CreateFontString(nil, "OVERLAY")
		-- (the game's font: the letters are the pad's, not the theme's)
		text:SetFont(STANDARD_TEXT_FONT, math.max(6, math.floor(size * 0.62)), "")
		text:SetPoint("CENTER", 0.5, 0)
		text:SetTextColor(Logic.Hex(letterColor))
		text:SetText(letter)
	elseif kind == "triangle" then
		Line(g, size, 0.5, 0.85, 0.12, 0.2, color)
		Line(g, size, 0.12, 0.2, 0.88, 0.2, color)
		Line(g, size, 0.88, 0.2, 0.5, 0.85, color)
	elseif kind == "circle" then
		Ring(g, size, 0.36, color)
	elseif kind == "cross" then
		Line(g, size, 0.18, 0.18, 0.82, 0.82, color)
		Line(g, size, 0.18, 0.82, 0.82, 0.18, color)
	elseif kind == "square" then
		Line(g, size, 0.2, 0.2, 0.8, 0.2, color)
		Line(g, size, 0.8, 0.2, 0.8, 0.8, color)
		Line(g, size, 0.8, 0.8, 0.2, 0.8, color)
		Line(g, size, 0.2, 0.8, 0.2, 0.2, color)
	end
end

local glyphs = setmetatable({}, { __mode = "k" }) -- every glyph made, to restyle

-- Shows g's drawing in `style` (a Logic.PAD_STYLES name), made on first use
function Skin.SetGlyphStyle(g, style)
	-- (the D-pad looks the same in every style)
	local key = ROT[g.ffKind] and "dpad" or style
	if g.ffStyle == key then return end
	g.ffStyle = key
	for k, child in pairs(g.ffDrawn) do child:SetShown(k == key) end
	if not g.ffDrawn[key] then
		local child = CreateFrame("Frame", nil, g)
		child:SetAllPoints()
		DrawGlyph(child, g.ffKind, g.ffSize, style, g.ffDpadColor)
		g.ffDrawn[key] = child
	end
end

-- A frame of `size` px showing the glyph for `kind` (Logic.PadGlyph), in
-- the pad's style
function Skin.Glyph(parent, kind, size, dpadColor)
	local g = CreateFrame("Frame", nil, parent)
	g:SetSize(size, size)
	g.ffKind, g.ffSize, g.ffDpadColor, g.ffDrawn = kind, size, dpadColor, {}
	glyphs[g] = true
	Skin.SetGlyphStyle(g, ns.PadStyle and ns.PadStyle() or "Shapes")
	return g
end

-- Every glyph to the style in use (when the pad or the setting changes)
function Skin.RestyleGlyphs()
	local style = ns.PadStyle()
	for g in pairs(glyphs) do Skin.SetGlyphStyle(g, style) end
end
