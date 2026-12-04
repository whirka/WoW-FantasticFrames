-- Fantastic Frames: the Gamepad UI's button legend (top left: "(Tap/Hold)
-- Friendly Targeting", "Auto-Run"...) in the theme.
--
-- The game's legend (GamepadPersistentInputLegend) keeps doing the work: it
-- changes as you hold the shoulders and triggers. This reads its lines and
-- their button icons several times a second and draws the same list in a
-- themed panel; the game's own is only faded out (alpha 0), never moved or
-- hooked. If its lines can't be read, the game's stays as it is.
--
-- db.legend: themed | game | hidden

local _, ns = ...
local Skin, Layout = ns.Skin, ns.Layout
local Legend = {}
ns.Legend = Legend

local PAD, ROW, ICON, GAP = 10, 22, 16, 2

local panel
local rows = {} -- drawn rows: { text = FontString, icons = { Texture... } }
local lastSig
local lineCount = 0

-- Reading the game's legend ------------------------------------------------------------

local function Num(v) return ns.Plain(v) end

-- Every shown region under frame, except those under `skip` (its background)
local function Collect(frame, skip, out)
	for _, r in ipairs({ frame:GetRegions() }) do out[#out + 1] = r end
	for _, c in ipairs({ frame:GetChildren() }) do
		if c ~= skip and ns.Yes(c:IsShown()) then Collect(c, skip, out) end
	end
end

-- What a texture shows: an atlas, or a file and its texture coordinates
local function Source(tex)
	local atlas = tex.GetAtlas and Num(ns.Try(tex.GetAtlas, tex))
	if type(atlas) == "string" and atlas ~= "" then return { atlas = atlas } end
	local file = Num(ns.Try(tex.GetTexture, tex))
	if file then return { file = file, coords = { tex:GetTexCoord() } } end
end

-- The legend's lines, top to bottom: { text = "...", icons = { source... } }
function Legend.Read(legend)
	local regions = {}
	Collect(legend, legend.Background, regions)
	local texts, icons = {}, {}
	for _, r in ipairs(regions) do
		if ns.Yes(r:IsShown()) then
			local kind = r:GetObjectType()
			local top, bottom, left = Num(r:GetTop()), Num(r:GetBottom()), Num(r:GetLeft())
			if top and bottom and left then
				if kind == "FontString" then
					local text = Num(r:GetText())
					if type(text) == "string" and text ~= "" then
						texts[#texts + 1] = { text = text, top = top, bottom = bottom, left = left }
					end
				elseif kind == "Texture" then
					local w, h = Num(r:GetWidth()), Num(r:GetHeight())
					-- (button icons are small and squarish; the panel's art isn't)
					if w and h and w >= 8 and w <= 40 and h >= 8 and h <= 40 then
						icons[#icons + 1] = { tex = r, left = left, mid = (top + bottom) / 2 }
					end
				end
			end
		end
	end
	table.sort(texts, function(a, b) return a.top > b.top end)
	local lines = {}
	for _, t in ipairs(texts) do
		local mine = {}
		for _, i in ipairs(icons) do
			if i.left < t.left and i.mid <= t.top + 6 and i.mid >= t.bottom - 6 then mine[#mine + 1] = i end
		end
		table.sort(mine, function(a, b) return a.left < b.left end)
		local line = { text = t.text, icons = {} }
		for _, i in ipairs(mine) do line.icons[#line.icons + 1] = Source(i.tex) end
		lines[#lines + 1] = line
	end
	return lines
end

local function Signature(lines)
	local parts = {}
	for _, l in ipairs(lines) do
		parts[#parts + 1] = l.text
		for _, s in ipairs(l.icons) do parts[#parts + 1] = tostring(s.atlas or s.file) end
	end
	return table.concat(parts, "|")
end

-- Drawing ours ------------------------------------------------------------------------

local function Row(i)
	local row = rows[i]
	if row then return row end
	row = { icons = {} }
	row.text = Skin.Text(panel.top, "body", 0)
	row.text:SetJustifyH("LEFT")
	rows[i] = row
	return row
end

local function Icon(row, k)
	local t = row.icons[k]
	if not t then
		t = panel.top:CreateTexture(nil, "ARTWORK")
		t:SetSize(ICON, ICON)
		row.icons[k] = t
	end
	return t
end

local function Draw(lines)
	local most = 0
	for _, l in ipairs(lines) do most = math.max(most, #l.icons) end
	local textX = PAD + most * (ICON + GAP) + (most > 0 and 6 or 0)
	local widest = 0
	for i, l in ipairs(lines) do
		local row = Row(i)
		local y = -PAD - (i - 1) * ROW - ROW / 2
		row.text:ClearAllPoints()
		row.text:SetPoint("LEFT", panel, "TOPLEFT", textX, y)
		row.text:SetText(l.text)
		row.text:SetTextColor(ns.Color("text"))
		row.text:Show()
		widest = math.max(widest, Num(row.text:GetStringWidth()) or 0)
		for k, s in ipairs(l.icons) do
			local t = Icon(row, k)
			if s.atlas then
				t:SetAtlas(s.atlas)
			else
				t:SetTexture(s.file)
				if s.coords and #s.coords >= 8 then t:SetTexCoord(unpack(s.coords)) end
			end
			t:ClearAllPoints()
			t:SetPoint("LEFT", panel, "TOPLEFT", PAD + (k - 1) * (ICON + GAP), y)
			t:Show()
		end
		for k = #l.icons + 1, #row.icons do row.icons[k]:Hide() end
	end
	for i = #lines + 1, #rows do
		rows[i].text:Hide()
		for _, t in ipairs(rows[i].icons) do t:Hide() end
	end
	panel:SetSize(textX + widest + PAD, PAD * 2 + #lines * ROW)
end

-- Keeping up --------------------------------------------------------------------------

local function SetGameAlpha(legend, want)
	local alpha = Num(legend:GetAlpha())
	if alpha and math.abs(alpha - want) > 0.01 then legend:SetAlpha(want) end
end

function Legend.Update()
	if not panel then return end
	local mode = ns.db.legend
	local legend = _G.GamepadPersistentInputLegend
	Layout.Anchor("legend").ffEnabled = mode == "themed"
	if not legend then
		panel:Hide()
		return
	end
	if mode ~= "themed" then
		panel:Hide()
		SetGameAlpha(legend, mode == "hidden" and 0 or 1)
		return
	end
	local visible = ns.Yes(legend:IsVisible())
	local ok, lines = pcall(Legend.Read, legend)
	if not ok then
		ns.Log("couldn't read the controller hints: %s", tostring(lines))
		lines = {}
	end
	lineCount = #lines
	-- (nothing readable: leave the game's legend as it is)
	if not visible or #lines == 0 then
		panel:Hide()
		SetGameAlpha(legend, 1)
		return
	end
	local sig = Signature(lines)
	if sig ~= lastSig then
		lastSig = sig
		Draw(lines)
	end
	panel:Show()
	SetGameAlpha(legend, 0)
end

function Legend.Status()
	return ("controller hints: %s, %d lines read"):format(ns.db.legend, lineCount)
end

ns.OnLogin(function()
	local anchor = Layout.Anchor("legend")
	panel = CreateFrame("Frame", "FantasticFramesLegend", anchor)
	panel:SetPoint("TOPLEFT")
	panel:SetSize(200, 60)
	panel:EnableMouse(false)
	panel.deco = CreateFrame("Frame", nil, panel)
	panel.deco:SetAllPoints()
	panel.top = CreateFrame("Frame", nil, panel)
	panel.top:SetAllPoints()
	panel.top:SetFrameLevel(panel:GetFrameLevel() + 5)
	panel:Hide()
end)

ns.OnRefresh(function()
	if not panel then return end
	Skin.Themed(panel.deco, function(f, theme) Skin.Panel(f, theme) end, 0)
	lastSig = nil -- (colours and fonts may have changed)
	Legend.Update()
end)

ns.Every(0.1, Legend.Update)
