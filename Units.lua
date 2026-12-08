-- Fantastic Frames: unit frames (player, target, target of target, focus,
-- party) and the player's cast bar.
--
-- Each unit frame is a SecureUnitButton (left click targets, right click opens
-- the unit's menu) with a plain content frame on top for the bars and text.
-- Everything shown is refreshed ten times a second and on the important
-- events. Values from the game may be secret here: they go straight to
-- SetValue / SetText, and the sums (percent, colour) are skipped for them.

local _, ns = ...
local Logic, Skin, Layout = ns.Logic, ns.Skin, ns.Layout
local Units = {}
ns.Units = Units

local frames = {} -- [key] = button
local order = {} -- keys in the order they were made

-- Sizes per shape (the anchor follows)
local SIZE = {
	portrait = { 256, 76 },
	bar = { 256, 40 },
	focusbar = { 200, 40 },
	tot = { 124, 36 },
	partybar = { 184, 42 },
	partygrid = { 89, 52 },
}

-- Helpers -----------------------------------------------------------------------

local function ClassColor(unit)
	local _, class = ns.Try(UnitClass, unit)
	class = ns.Plain(class)
	local c = class and (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS or {})[class]
	if c then return c.r, c.g, c.b end
end

local function IsPlayerUnit(unit) return ns.Yes(ns.Try(UnitIsPlayer, unit)) end
local function Hostile(unit) return ns.Yes(ns.Try(UnitCanAttack, "player", unit)) end

local function ClassKind(unit) return Logic.ClassKind(ns.Plain(ns.Try(UnitClassification, unit))) end

-- The unit's difficulty for you (nil for you, a friendly player, or unknown)
local function DifficultyOf(unit)
	if unit == "player" or (IsPlayerUnit(unit) and not Hostile(unit)) then return nil end
	local level = ns.Plain(ns.Try(UnitLevel, unit))
	return Logic.Difficulty(level, ns.Plain(ns.Try(UnitLevel, "player")), ClassKind(unit) == "boss")
end

-- The level text in its difficulty colour (for the bar shape and picture portraits)
local function ColoredLevel(unit, levelText)
	local diff = levelText ~= "" and DifficultyOf(unit)
	if not diff then return levelText end
	return "|cff" .. Logic.DIFFICULTY_COLOR[diff]:sub(2, 7) .. levelText .. "|r"
end

local function HealthColor(b, pct)
	local unit, mode = b.unit, ns.db.healthColor
	if ns.Yes(ns.Try(UnitIsTapDenied, unit)) then return 0.5, 0.5, 0.5 end
	if mode == "gradient" and pct then return Logic.Gradient(pct) end
	if (mode == "class" or b.isParty) and IsPlayerUnit(unit) then
		local r, g, bl = ClassColor(unit)
		if r then return r, g, bl end
	end
	if Hostile(unit) then return ns.Color("hostile") end
	return ns.Color("health")
end

local function PowerColor(unit)
	local _, token = ns.Try(UnitPowerType, unit)
	token = ns.Plain(token)
	if token and token ~= "MANA" and PowerBarColor and PowerBarColor[token] then
		local c = PowerBarColor[token]
		return c.r, c.g, c.b
	end
	return ns.Color("power")
end

-- v, or d when v is nil (a secret v is kept: testing it with `or` could fail)
-- Whether v is nil (a secret isn't: comparing a secret could fail)
local function Missing(v) return not ns.IsSecret(v) and v == nil end

local function Or(v, d)
	if ns.IsSecret(v) or v ~= nil then return v end
	return d
end

-- Sets a font string to a value that may be secret
local function SafeText(fs, v)
	if not pcall(fs.SetText, fs, v) then fs:SetText("") end
end

-- Portraits -----------------------------------------------------------------------

-- The level badge: a diamond (neon), a ringed disc (brass, gold) or a square
local PORTRAIT_SIZE = 60

local function BuildBadge(f, theme)
	local size = PORTRAIT_SIZE
	if theme.style == "neon" then
		local edge = Skin.Diamond(f, theme.border, size * 0.72, "BORDER", 0)
		edge:SetPoint("CENTER")
		f.fill = Skin.Diamond(f, "#ffffff", size * 0.66, "BORDER", 1)
	elseif theme.style == "brass" or theme.style == "gold" then
		local ring = Skin.Disc(f, theme.border, size, "BORDER", 0)
		ring:SetPoint("CENTER")
		local gap = Skin.Disc(f, theme.style == "brass" and theme.border2 or "#0f1228", size - 6, "BORDER", 1)
		gap:SetPoint("CENTER")
		f.fill = Skin.Disc(f, "#ffffff", size - 10, "BORDER", 2)
	else
		f.fill = Skin.Rect(f, "#ffffff", "BORDER")
		f.fill:SetSize(size - 4, size - 4)
	end
	f.fill:SetPoint("CENTER")
end

-- A frame around the picture / model, per theme
local function BuildPictureFrame(f, theme)
	if theme.style == "neon" then
		Skin.Border(f, theme.border, 1, -1, "OVERLAY")
	elseif theme.style == "brass" then
		Skin.Border(f, theme.border, 2, -2, "OVERLAY")
	elseif theme.style == "gold" then
		Skin.Border(f, theme.border, 2, -2, "OVERLAY")
		Skin.Border(f, theme.border2, 1, -5, "OVERLAY")
	else
		Skin.Border(f, theme.border, 1, -1, "OVERLAY")
	end
end

local function CreatePortrait(b, size)
	local p = CreateFrame("Frame", nil, b.content)
	p:SetSize(size, size)
	p.badge = CreateFrame("Frame", nil, p)
	p.badge:SetAllPoints()
	-- (the level sits on its own frame: on p itself, the badge's frame covered it)
	p.top = CreateFrame("Frame", nil, p)
	p.top:SetAllPoints()
	p.top:SetFrameLevel(p:GetFrameLevel() + 4)
	p.level = Skin.Text(p.top, "head", 6)
	p.level:SetPoint("CENTER", 0, 0)
	p.level:SetJustifyH("CENTER")
	-- A skull in place of the level (?? or a boss): a dark cranium and jaw,
	-- the eyes and teeth in the badge's colour
	local s = CreateFrame("Frame", nil, p.top)
	s:SetSize(26, 26)
	s:SetPoint("CENTER", 0, 0)
	local cranium = Skin.Disc(s, "#0d0d14", 22, "ARTWORK", 0)
	cranium:SetPoint("CENTER", 0, 3)
	local jaw = Skin.Rect(s, "#0d0d14", "ARTWORK", 0)
	jaw:SetSize(12, 8)
	jaw:SetPoint("CENTER", 0, -8)
	s.holes = {}
	for _, h in ipairs({ { -4.5, 3, 7 }, { 4.5, 3, 7 } }) do
		local eye = Skin.Disc(s, "#ffffff", h[3], "ARTWORK", 1)
		eye:SetPoint("CENTER", h[1], h[2])
		table.insert(s.holes, eye)
	end
	for _, x in ipairs({ -2, 2 }) do
		local gap = Skin.Rect(s, "#ffffff", "ARTWORK", 1)
		gap:SetSize(1, 4)
		gap:SetPoint("CENTER", x, -10)
		table.insert(s.holes, gap)
	end
	s:Hide()
	p.skull = s
	p.picture = p:CreateTexture(nil, "ARTWORK")
	p.picture:SetAllPoints()
	p.frame = CreateFrame("Frame", nil, p)
	p.frame:SetAllPoints()
	p.frame:SetFrameLevel(p:GetFrameLevel() + 3)
	p.model = CreateFrame("PlayerModel", nil, p)
	p.model:SetAllPoints()
	b.portrait = p
end

local function UpdatePortrait(b)
	local p, kind = b.portrait, ns.db.portrait
	if not p then return end
	local shown = b.shape == "portrait" and kind ~= "none"
	p:SetShown(shown)
	if not shown then return end
	local unit = b.unit
	-- (difficulty: the badge's colour; a skull in place of the level for ?? or a boss)
	local diff = DifficultyOf(unit)
	local skull = kind == "badge" and diff == "skull"
	p.badge:SetShown(kind == "badge")
	p.level:SetShown(kind == "badge" and not skull)
	p.skull:SetShown(skull)
	p.picture:SetShown(kind == "picture")
	p.model:SetShown(kind == "model")
	p.frame:SetShown(kind ~= "badge")
	if kind == "badge" then
		local deco = Skin.Themed(p.badge, BuildBadge, 0)
		local r, g, bl
		if diff then
			r, g, bl = Logic.Hex(Logic.DIFFICULTY_COLOR[diff])
		elseif IsPlayerUnit(unit) then
			r, g, bl = ClassColor(unit)
		end
		if not r then
			if Hostile(unit) then r, g, bl = ns.Color("hostile") else r, g, bl = ns.Color("border") end
		end
		deco.fill:SetVertexColor(r, g, bl, 1)
		for _, h in ipairs(p.skull.holes) do h:SetVertexColor(r, g, bl, 1) end
		local level = ns.Plain(ns.Try(UnitLevel, unit))
		p.level:SetText(level and (level < 0 and "??" or tostring(level)) or "")
		p.level:SetTextColor(0.05, 0.05, 0.08)
		p.level:SetShadowOffset(0, 0)
	else
		Skin.Themed(p.frame, BuildPictureFrame, 0)
		if kind == "picture" and b.portraitDirty then
			if SetPortraitTexture then pcall(SetPortraitTexture, p.picture, unit) end
			p.picture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		elseif kind == "model" and b.portraitDirty then
			pcall(p.model.SetUnit, p.model, unit)
			pcall(p.model.SetPortraitZoom, p.model, 1)
		end
	end
	b.portraitDirty = false
end

-- Building a frame ----------------------------------------------------------------

local function OnEnter(self)
	if not GameTooltip then return end
	GameTooltip_SetDefaultAnchor(GameTooltip, self)
	pcall(GameTooltip.SetUnit, GameTooltip, self.unit)
	GameTooltip:Show()
end

local function NewUnitFrame(key, unit, anchorName, opts)
	opts = opts or {}
	local anchor = Layout.Anchor(anchorName)
	local b = CreateFrame("Button", "FantasticFrames" .. key, anchor, "SecureUnitButtonTemplate")
	b:SetAllPoints(anchor)
	b:SetAttribute("unit", unit)
	b:SetAttribute("type1", "target")
	b:SetAttribute("type2", "togglemenu")
	b:RegisterForClicks("AnyUp")
	b:SetScript("OnEnter", OnEnter)
	b:SetScript("OnLeave", GameTooltip_Hide)
	b.unit, b.key, b.anchorName = unit, key, anchorName
	b.mirror, b.isParty, b.compact = opts.mirror, opts.party, opts.compact
	if opts.marks then b.marks = {} end -- (elite, rare and boss marks, built per kind when first seen)

	b.deco = CreateFrame("Frame", nil, b)
	b.deco:SetAllPoints()
	b.deco:SetFrameLevel(b:GetFrameLevel() + 1)
	b.content = CreateFrame("Frame", nil, b)
	b.content:SetAllPoints()
	b.content:SetFrameLevel(b:GetFrameLevel() + 4)

	b.name = Skin.Text(b.content, "head", opts.compact and -1 or 1)
	b.info = Skin.Text(b.content, "body", -2)
	b.health = Skin.Bar(b.content)
	b.health:SetFrameLevel(b.content:GetFrameLevel() + 1)
	-- Incoming heals: a lighter bar starting where the health ends, clipped
	-- to the health bar (anchored, so a secret health value still places it)
	b.healClip = CreateFrame("Frame", nil, b.health)
	b.healClip:SetAllPoints(b.health)
	b.healClip:SetFrameLevel(b.health:GetFrameLevel() + 1)
	pcall(b.healClip.SetClipsChildren, b.healClip, true)
	b.heal = CreateFrame("StatusBar", nil, b.healClip)
	b.heal:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	b.heal:SetPoint("TOPLEFT", b.health:GetStatusBarTexture(), "TOPRIGHT")
	b.heal:SetPoint("BOTTOMLEFT", b.health:GetStatusBarTexture(), "BOTTOMRIGHT")
	b.heal:SetWidth(1)
	b.heal:Hide()
	b.healthTop = CreateFrame("Frame", nil, b.health)
	b.healthTop:SetAllPoints(b.health)
	b.healthTop:SetFrameLevel(b.health:GetFrameLevel() + 2)
	b.healthText = Skin.Text(b.healthTop, "body", -1)
	b.healthText:SetDrawLayer("OVERLAY", 7)
	b.power = Skin.Bar(b.content)
	b.power:SetFrameLevel(b.content:GetFrameLevel() + 1)
	if opts.mana then
		-- A druid's mana, under the power bar while a form uses rage or energy
		b.mana = Skin.Bar(b.content)
		b.mana:SetFrameLevel(b.content:GetFrameLevel() + 1)
		b.mana:Hide()
	end
	b.extraLeft = Skin.Text(b.content, "body", -2)
	b.extraRight = Skin.Text(b.content, "body", -2)
	if opts.portrait then CreatePortrait(b, PORTRAIT_SIZE) end
	b.portraitDirty = true
	if opts.combo then
		b.combo = CreateFrame("Frame", nil, b)
		b.combo:SetSize(5 * 16, 16)
		b.combo:SetPoint("BOTTOM", b, "TOP", 0, 3)
		b.combo:SetFrameLevel(b:GetFrameLevel() + 6)
		b.combo:Hide()
	end

	frames[key] = b
	table.insert(order, key)
	return b
end

-- Places the regions for the frame's shape (non-secure regions: any time)
local function LayoutRegions(b)
	local m = b.mirror
	local side, other = m and "RIGHT" or "LEFT", m and "LEFT" or "RIGHT"
	local sx = m and -1 or 1
	for _, r in ipairs({ b.name, b.info, b.health, b.healthText, b.power, b.extraLeft, b.extraRight }) do r:ClearAllPoints() end
	b.name:SetJustifyH(side)
	b.info:SetJustifyH(other)
	-- (room for the druid mana bar: decided by the setting and class, not the form)
	local _, classToken = ns.Try(UnitClass, "player")
	b.manaRoom = (b.mana ~= nil and ns.db.show.mana and (b.shape == "portrait" or b.shape == "bar")
		and ns.Plain(classToken) == "DRUID") and true or false
	if b.mana then
		b.mana:ClearAllPoints()
		if b.manaRoom then
			local gap, h = 3, 4
			if b.shape == "bar" then gap, h = 1, 2 end
			b.mana:SetPoint("TOPLEFT", b.power, "BOTTOMLEFT", 0, -gap)
			b.mana:SetPoint("TOPRIGHT", b.power, "BOTTOMRIGHT", 0, -gap)
			b.mana:SetHeight(h)
		else
			b.mana:Hide()
		end
	end

	if b.shape == "portrait" then
		local textLeft = 10
		if b.portrait then
			b.portrait:ClearAllPoints()
			b.portrait:SetPoint(side, b, side, 8 * sx, 0)
			if ns.db.portrait ~= "none" then textLeft = 76 end
		end
		b.name:SetPoint("TOP" .. side, b, "TOP" .. side, textLeft * sx, -8)
		b.info:SetPoint("TOP" .. other, b, "TOP" .. other, -10 * sx, -10)
		if m then
			b.name:SetPoint("LEFT", b.info, "RIGHT", 6, 0)
		else
			b.name:SetPoint("RIGHT", b.info, "LEFT", -6, 0)
		end
		b.health:SetPoint("TOP" .. side, b, "TOP" .. side, textLeft * sx, -26)
		b.health:SetPoint("TOP" .. other, b, "TOP" .. other, -10 * sx, -26)
		b.health:SetHeight(14)
		b.power:SetPoint("TOPLEFT", b.health, "BOTTOMLEFT", 0, -4)
		b.power:SetPoint("TOPRIGHT", b.health, "BOTTOMRIGHT", 0, -4)
		b.power:SetHeight(7)
		b.extraLeft:SetPoint("TOPLEFT", b.power, "BOTTOMLEFT", 0, -4)
		b.extraRight:SetPoint("TOPRIGHT", b.power, "BOTTOMRIGHT", 0, -4)
		b.power:Show()
	elseif b.shape == "tot" then
		b.name:SetPoint("TOPLEFT", 8, -5)
		b.name:SetPoint("TOPRIGHT", -8, -5)
		b.health:SetPoint("BOTTOMLEFT", 8, 7)
		b.health:SetPoint("BOTTOMRIGHT", -8, 7)
		b.health:SetHeight(6)
		b.power:Hide()
	elseif b.shape == "partygrid" then
		b.name:SetPoint("TOPLEFT", 6, -6)
		b.name:SetPoint("TOPRIGHT", -6, -6)
		b.info:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -2)
		b.health:SetPoint("BOTTOMLEFT", 6, 6)
		b.health:SetPoint("BOTTOMRIGHT", -6, 6)
		b.health:SetHeight(7)
		b.power:Hide()
	else -- bar, partybar
		b.name:SetPoint("TOPLEFT", 9, -6)
		b.info:SetPoint("TOPRIGHT", -9, -7)
		b.name:SetPoint("RIGHT", b.info, "LEFT", -6, 0)
		local top = b.manaRoom and -21 or -23
		b.health:SetPoint("TOPLEFT", 9, top)
		b.health:SetPoint("TOPRIGHT", -9, top)
		b.health:SetHeight(b.isParty and 8 or 9)
		b.power:SetPoint("TOPLEFT", b.health, "BOTTOMLEFT", 0, -2)
		b.power:SetPoint("TOPRIGHT", b.health, "BOTTOMRIGHT", 0, -2)
		b.power:SetHeight(3)
		b.power:Show()
	end
	b.healthText:SetPoint(other, b.health, other, -4 * sx, 0)
	b.healthText:SetJustifyH(other)
	b.healthText:SetShown(b.shape == "portrait")
	b.extraLeft:SetShown(b.shape == "portrait")
	b.extraRight:SetShown(b.shape == "portrait")
end

local function ShapeOf(b)
	local db = ns.db
	if b.key == "ToT" or b.key == "Pet" then return "tot" end
	if b.isParty then return db.shape.party == "grid" and "partygrid" or "partybar" end
	local s = db.shape[b.anchorName] or "bar"
	if s == "bar" and b.anchorName == "focus" then return "focusbar" end
	if s == "portrait" and not b.portrait then return "bar" end
	return s
end

-- Updating ------------------------------------------------------------------------

local function UpdateTargetExtras(b)
	local unit = b.unit
	-- (what it's casting: its cast bar above the frame, UpdateTargetCast)
	b.extraLeft:SetText("")
	-- Your own effects on it, with time left
	local parts = {}
	if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
		for i = 1, 20 do
			local aura = ns.Try(C_UnitAuras.GetAuraDataByIndex, unit, i, "HARMFUL|PLAYER")
			if not aura then break end
			local n, ex = ns.Plain(aura.name), ns.Plain(aura.expirationTime)
			if n then
				if ex and ex > 0 then
					parts[#parts + 1] = ("%s %d"):format(n, math.max(0, ex - GetTime()) + 0.5)
				else
					parts[#parts + 1] = n
				end
			end
			if #parts >= 3 then break end
		end
	end
	b.extraRight:SetText(table.concat(parts, " · "))
	Skin.SetColor(b.extraRight, "dim")
end

-- Combo points ---------------------------------------------------------------------
-- Five sockets along the target frame's top edge, filled as you build combo
-- points (rogues, druids in cat form); shown only while you have some.

local COMBO_MAX = 5

local function BuildCombo(f, theme)
	local size = ({ brass = 11, gold = 10 })[theme.style] or 9
	local gap = size + 5
	local fill = theme.gem or theme.accent
	f.pips = {}
	for i = 1, COMBO_MAX do
		local x = (i - (COMBO_MAX + 1) / 2) * gap
		local socket, dot
		if theme.style == "brass" then
			socket = Skin.Disc(f, theme.border2 or theme.border, size + 4, "BORDER", 0)
			dot = Skin.Disc(f, fill, size, "ARTWORK", 0)
		elseif theme.style == "gold" then
			socket = Skin.Diamond(f, theme.border, size + 3, "BORDER", 0)
			dot = Skin.Diamond(f, fill, size - 1, "ARTWORK", 0)
		else
			socket = Skin.Rect(f, theme.border, "BORDER", 0)
			socket:SetSize(size + 2, size + 2)
			local hole = Skin.Rect(f, theme.bg or "#000000", "BORDER", 1)
			hole:SetSize(size, size)
			hole:SetPoint("CENTER", f, "BOTTOM", x, size / 2 + 1)
			dot = Skin.Rect(f, fill, "ARTWORK", 0)
			dot:SetSize(size - 2, size - 2)
		end
		socket:SetPoint("CENTER", f, "BOTTOM", x, size / 2 + 1)
		dot:SetPoint("CENTER", f, "BOTTOM", x, size / 2 + 1)
		f.pips[i] = dot
	end
end

local function ComboPoints()
	local n = ns.Plain(ns.Try(GetComboPoints, "player", "target"))
	if type(n) ~= "number" then
		n = ns.Plain(ns.Try(UnitPower, "player", 4)) -- (Enum.PowerType.ComboPoints)
	end
	return type(n) == "number" and n or 0
end

local function UpdateCombo(b)
	local holder = b.combo
	if not holder then return end
	local n = ComboPoints()
	holder:SetShown(n > 0)
	if n <= 0 then return end
	local f = Skin.Themed(holder, BuildCombo, 0)
	for i, dot in ipairs(f.pips or {}) do dot:SetAlpha(i <= n and 1 or 0) end
end

-- The target's cast bar --------------------------------------------------------------
-- Above the target frame (over the combo points), while it casts or channels.
-- Times may be secret in combat: then a duration object drives the bar if the
-- client has them (UnitCastingDuration + SetTimerDuration), else it shows full.

local function BuildTargetCast(b)
	local c = CreateFrame("Frame", nil, b)
	c:SetPoint("BOTTOMLEFT", b, "TOPLEFT", 10, 22)
	c:SetPoint("BOTTOMRIGHT", b, "TOPRIGHT", -10, 22)
	c:SetHeight(20)
	c:SetFrameLevel(b:GetFrameLevel() + 6)
	-- (the spell's icon on the left, the name and bar beside it)
	c.icon = c:CreateTexture(nil, "ARTWORK")
	c.icon:SetSize(20, 20)
	c.icon:SetPoint("BOTTOMLEFT", 0, 0)
	c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	c.label = Skin.Text(c, "head", -2)
	c.label:SetPoint("TOPLEFT", 24, 0)
	c.label:SetPoint("TOPRIGHT", -40, 0)
	c.label:SetJustifyH("LEFT")
	c.time = Skin.Text(c, "body", -2)
	c.time:SetPoint("TOPRIGHT", 0, 0)
	c.bar = Skin.Bar(c, 6)
	c.bar:SetPoint("BOTTOMLEFT", 24, 0)
	c.bar:SetPoint("BOTTOMRIGHT")
	c:Hide()
	b.castbar = c
end

local function UpdateTargetCast(b)
	local c = b.castbar
	if not c then return end
	local unit = b.unit
	local name, _, icon, startMS, endMS, _, _, notInterruptible = ns.Try(UnitCastingInfo, unit)
	local channel = false
	if Missing(name) then
		name, _, icon, startMS, endMS, _, notInterruptible = ns.Try(UnitChannelInfo, unit)
		channel = not Missing(name)
	end
	if not ns.db.show.targetCast or Missing(name) then
		c:Hide()
		return
	end
	c:Show()
	if Missing(icon) or not pcall(c.icon.SetTexture, c.icon, icon) then
		c.icon:SetTexture(134400) -- (the question mark)
	end
	SafeText(c.label, name)
	Skin.SetColor(c.label, "accent")
	Skin.SetColor(c.time, "accent")
	if ns.Yes(notInterruptible) then c.bar:SetStatusBarColor(0.55, 0.55, 0.6) else c.bar:SetStatusBarColor(ns.Color("cast")) end
	local s, e = ns.Plain(startMS), ns.Plain(endMS)
	if s and e and e > s then
		local now = GetTime() * 1000
		local done = Logic.Clamp((now - s) / (e - s), 0, 1)
		if channel then done = 1 - done end
		c.bar:SetMinMaxValues(0, 1)
		c.bar:SetValue(done)
		c.time:SetText(("%.1f"):format(math.max(0, (e - now) / 1000)))
		return
	end
	-- (secret times: the game's duration object, if this client has them)
	c.time:SetText("")
	local fn = channel and UnitChannelDuration or UnitCastingDuration
	local obj = fn and ns.Try(fn, unit)
	if not (obj and c.bar.SetTimerDuration and pcall(c.bar.SetTimerDuration, c.bar, obj)) then
		c.bar:SetMinMaxValues(0, 1)
		c.bar:SetValue(1)
	end
end

-- Elite, rare and boss marks -------------------------------------------------------
-- Per theme: Cyberpunk a neon tag and a brighter border; Steampunk a plaque and
-- a cog behind the badge (silver for rare); Fantasy wings on the badge, gold or
-- silver, with a gem for rare elite and boss; Simple a pill and a top edge.
-- Three holders per kind: on the frame (borders, tag), under the portrait's
-- badge (cog, wings) and over it (gem).

local TAG = { elite = "Elite", rare = "Rare", rareelite = "Rare Elite", boss = "Boss" }
local MARK = {
	neon = {
		border = { elite = "#f5e900", rare = "#ff2bd6", rareelite = "#ff2bd6", boss = "#ff3b5c" },
		tag = { elite = "#f5e900", rare = "#ff2bd6", rareelite = "#f5e900", boss = "#ff3b5c" },
	},
	brass = {
		border = { rare = "#c7ccd1", rareelite = "#c7ccd1", boss = "#c2410c" },
		tag = { elite = "#c9a24a", rare = "#c7ccd1", rareelite = "#c7ccd1", boss = "#7a2a12" },
		cog = { elite = "#e3c27a", rareelite = "#e3c27a", boss = "#c2410c" },
	},
	gold = {
		border = { rare = "#c7ccd1", rareelite = "#c7ccd1" },
		wings = { elite = "#d9b45a", rare = "#c7ccd1", rareelite = "#c7ccd1", boss = "#d9b45a" },
		gem = { rareelite = "#f2cf6b", boss = "#b3263c" },
	},
	flat = {
		border = { elite = "#ffd35c", rare = "#c7ccd1", rareelite = "#c7ccd1", boss = "#e5534b" },
		tag = { elite = "#ffd35c", rare = "#c7ccd1", rareelite = "#ffd35c", boss = "#e5534b" },
	},
}

-- A rectangle turned `deg` degrees, centred x, y from rel's centre
local function Turned(f, color, rel, x, y, w, h, deg, sub)
	local t = Skin.Rect(f, color, "ARTWORK", sub)
	t:SetSize(w, h)
	t:SetPoint("CENTER", rel, "CENTER", x, y)
	if t.SetRotation then t:SetRotation(math.rad(deg)) end
	return t
end

local function BuildTag(f, theme, kind, bg, fg, edge)
	local t = CreateFrame("Frame", nil, f)
	t:SetHeight(16)
	local fill = Skin.Rect(t, bg, "ARTWORK", 0)
	fill:SetAllPoints()
	if edge then Skin.Border(t, edge, 1, 0, "ARTWORK", 1) end
	t.text = Skin.Text(t, "head", -3)
	t.text:SetPoint("CENTER", 0, 0)
	t.text:SetText(theme.upper and TAG[kind]:upper() or TAG[kind])
	t.text:SetTextColor(Logic.Hex(fg))
	t.text:SetShadowOffset(0, 0)
	f.tag = t
end

local function BuildMark(f, theme, kind)
	local m = MARK[theme.style] or MARK.flat
	local border = m.border[kind]
	if theme.style == "flat" then
		local line = Skin.Rect(f, border, "OVERLAY")
		line:SetPoint("TOPLEFT")
		line:SetPoint("TOPRIGHT")
		line:SetHeight(2)
		BuildTag(f, theme, kind, m.tag[kind], "#15161a")
		return
	end
	if border then
		Skin.Border(f, border, 2, 0, "OVERLAY")
		if theme.style == "neon" then
			for _, c in ipairs({ "TOPLEFT", "BOTTOMRIGHT" }) do
				local h = Skin.Rect(f, border, "OVERLAY", 1)
				h:SetSize(14, 3)
				h:SetPoint(c)
				local v = Skin.Rect(f, border, "OVERLAY", 1)
				v:SetSize(3, 14)
				v:SetPoint(c)
			end
		elseif theme.style == "brass" then
			Skin.Border(f, border, 1, 4, "OVERLAY")
		end
	end
	if theme.style == "neon" then
		BuildTag(f, theme, kind, m.tag[kind], "#07060d")
	elseif theme.style == "brass" then
		BuildTag(f, theme, kind, m.tag[kind], kind == "boss" and "#ecdcb8" or "#24170d", "#24170d")
	else
		local edge = border or theme.border
		BuildTag(f, theme, kind, "#0f1228", edge, edge)
	end
end

-- Under the badge: Steampunk's cog, Fantasy's wings
local function BuildUnder(f, theme, kind)
	local m = MARK[theme.style] or {}
	if m.cog and m.cog[kind] then
		local ring = Skin.Disc(f, m.cog[kind], 72, "ARTWORK", 0)
		ring:SetPoint("CENTER")
		for i = 0, 11 do
			local a = math.rad(i * 30)
			local tooth = Skin.Disc(f, m.cog[kind], 13, "ARTWORK", 0)
			tooth:SetPoint("CENTER", math.cos(a) * 36, math.sin(a) * 36)
		end
	elseif m.wings and m.wings[kind] then
		for _, s in ipairs({ 1, -1 }) do
			for i, deg in ipairs({ 28, 8, -12 }) do
				local len = 30 - i * 4
				local a = math.rad(deg)
				local x, y = s * (27 + math.cos(a) * len / 2), 6 + math.sin(a) * len / 2
				local rot = s > 0 and deg or 180 - deg
				Turned(f, theme.border2, f, x, y, len + 2, 8, rot, i * 2 - 2)
				Turned(f, m.wings[kind], f, x, y, len, 6, rot, i * 2 - 1)
			end
		end
	end
end

-- Over the badge: Fantasy's gem
local function BuildOver(f, theme, kind)
	local m = MARK[theme.style] or {}
	if m.gem and m.gem[kind] then
		local setting = Skin.Diamond(f, theme.border, 16, "OVERLAY", 0)
		setting:SetPoint("CENTER", f, "TOP", 0, 0)
		local gem = Skin.Diamond(f, m.gem[kind], 10, "OVERLAY", 1)
		gem:SetPoint("CENTER", f, "TOP", 0, 0)
	end
end

local function MarkHolder(parent, level)
	local h = CreateFrame("Frame", nil, parent)
	h:SetAllPoints(parent)
	h:SetFrameLevel(level)
	return h
end

local function UpdateMarks(b)
	if not b.marks then return end
	local kind = ns.db.show.classify and ClassKind(b.unit) or nil
	for k, set in pairs(b.marks) do
		if k ~= kind then
			for _, h in pairs(set) do h:Hide() end
		end
	end
	if not kind then return end
	local set = b.marks[kind]
	if not set then
		set = { frame = MarkHolder(b, b:GetFrameLevel() + 7) }
		local p = b.portrait
		if p then
			set.under = MarkHolder(p, p:GetFrameLevel())
			set.over = MarkHolder(p, p:GetFrameLevel() + 6)
		end
		b.marks[kind] = set
	end
	local theme = ns.Theme()
	local f = Skin.Themed(set.frame, function(g, t) BuildMark(g, t, kind) end, 0)
	set.frame:Show()
	if set.under then
		Skin.Themed(set.under, function(g, t) BuildUnder(g, t, kind) end, 0)
		Skin.Themed(set.over, function(g, t) BuildOver(g, t, kind) end, 0)
		set.under:Show()
		set.over:Show()
	end
	-- The tag: on the top edge, or (Simple, portrait shape) where the info text sits
	local tag = f.tag
	if tag then
		local w = ns.Plain(tag.text:GetStringWidth())
		tag:SetWidth(math.max(30, (w or 30) + 14))
		tag:ClearAllPoints()
		if theme.style == "flat" and b.shape == "portrait" then
			local side, sx = b.mirror and "LEFT" or "RIGHT", b.mirror and 1 or -1
			tag:SetPoint("TOP" .. side, b, "TOP" .. side, 10 * sx, -9)
		else
			tag:SetPoint("LEFT", b, "TOPLEFT", 16, 0)
		end
	end
end

-- Combat feedback ---------------------------------------------------------------------
-- What just happened to the unit, over its portrait (over the health bar in
-- the bar shape): a miss, dodge, parry, block..., or the damage or healing it
-- took, from UNIT_COMBAT. Bigger for a critical; fades over 1.5 seconds.

local FEEDBACK_TIME, FEEDBACK_HOLD = 1.5, 0.6

local function FeedbackFade(f)
	local t = GetTime() - (f.start or 0)
	if t >= FEEDBACK_TIME then
		f:Hide()
	elseif t > FEEDBACK_HOLD then
		f:SetAlpha(1 - (t - FEEDBACK_HOLD) / (FEEDBACK_TIME - FEEDBACK_HOLD))
	end
end

local function BuildFeedback(b)
	local f = CreateFrame("Frame", nil, b.content)
	f:SetSize(1, 1)
	f:SetFrameLevel(b.content:GetFrameLevel() + 8)
	f.text = Skin.Text(f, "head", 6, "OUTLINE")
	f.text:SetPoint("CENTER")
	f.text:SetJustifyH("CENTER")
	f:SetScript("OnUpdate", FeedbackFade)
	f:Hide()
	b.feedback = f
end

local feedbackSeen -- (logged once a session: whether this client sends UNIT_COMBAT, and plainly)

local function ShowFeedback(b, action, descriptor, amount)
	local kind, word = Logic.Feedback(ns.Plain(action))
	if not kind then return end
	local f = b.feedback
	local text, prefix = word, nil
	if kind ~= "avoid" then
		local n = ns.Plain(amount)
		if n then
			if n <= 0 then return end
			text = Logic.ShortNumber(n)
			prefix = kind == "heal" and "+" or "-"
		else
			-- (a secret amount: shown as the game abbreviates it, without a sign)
			text = AbbreviateNumbers and ns.Try(AbbreviateNumbers, amount) or amount
		end
	end
	if prefix then text = prefix .. text end
	SafeText(f.text, Skin.Name(text))
	if kind == "heal" then
		f.text:SetTextColor(0.49, 1, 0.6)
	elseif kind == "damage" then
		Skin.SetColor(f.text, "hostile")
	else
		Skin.SetColor(f.text, "accent")
	end
	f:ClearAllPoints()
	if b.portrait and ns.Yes(b.portrait:IsShown()) then
		f:SetPoint("CENTER", b.portrait, "CENTER", 0, 0)
	else
		f:SetPoint("CENTER", b.health, "CENTER", 0, 0)
	end
	f:SetScale(ns.Plain(descriptor) == "CRITICAL" and 1.4 or 1)
	f.start = GetTime()
	f:SetAlpha(1)
	f:Show()
end

local function OnUnitCombat(unit, action, descriptor, amount)
	if not feedbackSeen then
		feedbackSeen = true
		ns.Log("combat feedback: UNIT_COMBAT seen (unit %s, action %s, amount %s)",
			ns.IsSecret(unit) and "secret" or tostring(unit), ns.IsSecret(action) and "secret" or tostring(action),
			ns.IsSecret(amount) and "secret" or type(amount))
	end
	if not (ns.db and ns.db.show.feedback) then return end
	unit = ns.Plain(unit)
	if not unit then return end
	for _, key in ipairs(order) do
		local b = frames[key]
		if b.feedback and b.unit == unit and ns.Yes(b:IsVisible()) then
			local ok, err = pcall(ShowFeedback, b, action, descriptor, amount)
			if not ok then ns.Log("combat feedback error: %s", tostring(err)) end
		end
	end
end

function Units.FeedbackStatus()
	return "combat feedback: " .. (feedbackSeen and "UNIT_COMBAT seen" or "no UNIT_COMBAT yet this session")
end

-- PvP badge ---------------------------------------------------------------------------
-- Two crossed swords in a small themed socket, on your frame while you're
-- flagged for PvP (approved board "PvP badge", option A, 2026-12-07).

local PVP_SIZE = 24

-- A bar of `len` x `thick` turned `deg` degrees, centred at x, y
local function Stroke(f, color, len, thick, deg, x, y, sub)
	local t = Skin.Rect(f, color, "ARTWORK", sub)
	t:SetSize(len, thick)
	t:SetPoint("CENTER", x, y)
	if t.SetRotation then t:SetRotation(math.rad(deg)) end
	return t
end

local function BuildPvpBadge(f, theme)
	local size = PVP_SIZE
	local blade, hilt = theme.text, theme.border
	if theme.style == "neon" then
		blade, hilt = theme.border, theme.border2
	elseif theme.style == "flat" then
		hilt = theme.dim
	end
	-- The socket
	if theme.style == "brass" then
		Skin.Disc(f, theme.border, size + 4, "BORDER", 0):SetPoint("CENTER")
		Skin.Disc(f, theme.bg, size, "BORDER", 1):SetPoint("CENTER")
	elseif theme.style == "gold" then
		Skin.Diamond(f, theme.border2, size + 10, "BORDER", 0):SetPoint("CENTER")
		Skin.Diamond(f, theme.border, size + 7, "BORDER", 1):SetPoint("CENTER")
		Skin.Diamond(f, theme.bg, size + 3, "BORDER", 2):SetPoint("CENTER")
	else
		local edge = Skin.Rect(f, theme.style == "neon" and theme.border or theme.dim, "BORDER", 0)
		edge:SetSize(size + 2, size + 2)
		edge:SetPoint("CENTER")
		local hole = Skin.Rect(f, theme.bg, "BORDER", 1)
		hole:SetSize(size, size)
		hole:SetPoint("CENTER")
	end
	-- The swords: blades corner to corner, a crossguard and pommel at each lower end
	Stroke(f, blade, 15, 2, -45, -0.75, 0.75, 0)
	Stroke(f, blade, 15, 2, 45, 0.75, 0.75, 0)
	Stroke(f, hilt, 6, 2, 45, 4, -4, 1)
	Stroke(f, hilt, 6, 2, -45, -4, -4, 1)
	for _, x in ipairs({ 6.5, -6.5 }) do
		Skin.Disc(f, hilt, 4, "ARTWORK", 2):SetPoint("CENTER", x, -6.5)
	end
end

local function BuildPvp(b)
	local f = CreateFrame("Frame", nil, b)
	f:SetSize(PVP_SIZE + 4, PVP_SIZE + 4)
	f:SetFrameLevel(b:GetFrameLevel() + 8)
	f.badge = CreateFrame("Frame", nil, f)
	f.badge:SetAllPoints()
	f:Hide()
	b.pvp = f
end

local function UpdatePvp(b)
	local f = b.pvp
	if not f then return end
	local on = ns.db.show.pvp and (ns.Yes(ns.Try(UnitIsPVP, b.unit)) or ns.Yes(ns.Try(UnitIsPVPFreeForAll, b.unit)))
	f:SetShown(on and true or false)
	if not on then return end
	Skin.Themed(f.badge, BuildPvpBadge, 0)
	-- (on the portrait's lower outer corner; in the other shapes, the frame's bottom-left corner:
	-- the top corners are the in-combat burst's)
	f:ClearAllPoints()
	if b.shape == "portrait" and b.portrait and b.portrait:IsShown() then
		f:SetPoint("CENTER", b.portrait, "BOTTOMLEFT", 2, 4)
	else
		f:SetPoint("CENTER", b, "BOTTOMLEFT", 2, 2)
	end
end

-- In combat ---------------------------------------------------------------------------
-- While the unit is in combat: a burst beating like a heart in a themed socket
-- on the portrait's top outer corner, and the frame's edge breathing red with
-- it (approved board "In combat", option D, 2026-12-08).

local COMBAT_SIZE = 26
local COMBAT_HOT = { neon = "#ff2b4a", brass = "#ff6a1a", gold = "#e0323c", flat = "#e5484d" }
local BEAT = 1.1 -- seconds per heartbeat

local function HotOf(theme) return COMBAT_HOT[theme.style] or "#ff3030" end

local function BuildCombatSocket(f, theme)
	local size = COMBAT_SIZE
	if theme.style == "brass" then
		Skin.Disc(f, theme.border, size + 4, "BORDER", 0):SetPoint("CENTER")
		Skin.Disc(f, theme.bg, size, "BORDER", 1):SetPoint("CENTER")
	elseif theme.style == "gold" then
		Skin.Diamond(f, theme.border2, size + 10, "BORDER", 0):SetPoint("CENTER")
		Skin.Diamond(f, theme.border, size + 7, "BORDER", 1):SetPoint("CENTER")
		Skin.Diamond(f, theme.bg, size + 3, "BORDER", 2):SetPoint("CENTER")
	else
		local edge = Skin.Rect(f, theme.style == "neon" and HotOf(theme) or theme.dim, "BORDER", 0)
		edge:SetSize(size + 2, size + 2)
		edge:SetPoint("CENTER")
		local hole = Skin.Rect(f, theme.bg, "BORDER", 1)
		hole:SetSize(size, size)
		hole:SetPoint("CENTER")
	end
	-- (the socket's glow: a soft square of the hot colour behind it, pulsed with the beat)
	if theme.style == "brass" then
		f.glow = Skin.Disc(f, HotOf(theme), size + 12, "BACKGROUND", 0)
	elseif theme.style == "gold" then
		f.glow = Skin.Diamond(f, HotOf(theme), size + 16, "BACKGROUND", 0)
	else
		f.glow = Skin.Rect(f, HotOf(theme), "BACKGROUND", 0)
		f.glow:SetSize(size + 10, size + 10)
	end
	f.glow:SetPoint("CENTER")
end

-- The burst: an eight-pointed star (two squares, one turned) with a pale heart
local function BuildBurst(f, theme)
	local hot = HotOf(theme)
	local a = Skin.Rect(f, hot, "ARTWORK", 0)
	a:SetSize(13, 13)
	a:SetPoint("CENTER")
	local d = Skin.Diamond(f, hot, 13, "ARTWORK", 0)
	d:SetPoint("CENTER")
	for _, deg in ipairs({ 0, 90 }) do
		local ray = Skin.Rect(f, hot, "ARTWORK", 1)
		ray:SetSize(20, 3)
		ray:SetPoint("CENTER")
		if ray.SetRotation then ray:SetRotation(math.rad(deg + 22.5)) end
		local ray2 = Skin.Rect(f, hot, "ARTWORK", 1)
		ray2:SetSize(20, 3)
		ray2:SetPoint("CENTER")
		if ray2.SetRotation then ray2:SetRotation(math.rad(deg - 22.5)) end
	end
	Skin.Disc(f, "#fff3d6", 7, "ARTWORK", 2):SetPoint("CENTER")
end

-- The frame's edge: a line of the hot colour and a wider, fainter one outside it
local function BuildCombatEdge(f, theme)
	local hot = HotOf(theme)
	Skin.Border(f, hot, 2, -1, "OVERLAY", 6)
	local r, g, bl = Logic.Hex(hot)
	local outer = Skin.Border(f, hot, 3, -4, "OVERLAY", 5)
	if type(outer) == "table" and outer[1] then
		for _, t in ipairs(outer) do t:SetVertexColor(r, g, bl, 0.35) end
	end
end

-- A heartbeat: two quick beats, then rest (0..1)
local function Beat(t)
	local x = (t % BEAT) / BEAT
	local function bump(c, w) local d = (x - c) / w return math.max(0, 1 - d * d) end
	return math.min(1, bump(0.14, 0.12) + 0.7 * bump(0.42, 0.12))
end

local function BuildCombat(b)
	local f = CreateFrame("Frame", nil, b)
	f:SetSize(COMBAT_SIZE + 12, COMBAT_SIZE + 12)
	f:SetFrameLevel(b:GetFrameLevel() + 9)
	f.socket = CreateFrame("Frame", nil, f)
	f.socket:SetAllPoints()
	f.burst = CreateFrame("Frame", nil, f)
	f.burst:SetSize(COMBAT_SIZE, COMBAT_SIZE)
	f.burst:SetPoint("CENTER")
	f.burst:SetFrameLevel(f:GetFrameLevel() + 2)
	f.edge = CreateFrame("Frame", nil, b)
	f.edge:SetAllPoints(b)
	f.edge:SetFrameLevel(b:GetFrameLevel() + 7)
	f.edge:Hide()
	f:SetScript("OnUpdate", function(self)
		local k = Beat(GetTime())
		self.burst:SetScale(0.82 + 0.3 * k)
		self.burst:SetAlpha(0.7 + 0.3 * k)
		if self.deco and self.deco.glow then self.deco.glow:SetAlpha(0.15 + 0.45 * k) end
		self.edge:SetAlpha(0.25 + 0.75 * k)
	end)
	f:Hide()
	b.combat = f
end

local function UpdateCombat(b)
	local f = b.combat
	if not f then return end
	local on = ns.db.show.combat and ns.Yes(ns.Try(UnitAffectingCombat, b.unit))
	f:SetShown(on and true or false)
	f.edge:SetShown(on and true or false)
	if not on then return end
	f.deco = Skin.Themed(f.socket, BuildCombatSocket, 0)
	Skin.Themed(f.burst, BuildBurst, 0)
	Skin.Themed(f.edge, BuildCombatEdge, 0)
	-- (the portrait's top outer corner; in the other shapes, the frame's)
	local corner = b.mirror and "TOPRIGHT" or "TOPLEFT"
	local sx = b.mirror and -1 or 1
	f:ClearAllPoints()
	if b.shape == "portrait" and b.portrait and b.portrait:IsShown() then
		f:SetPoint("CENTER", b.portrait, corner, 2 * sx, -4)
	else
		f:SetPoint("CENTER", b, corner, 2 * sx, -2)
	end
end
local function UpdateFrame(b)
	if not ns.Yes(b:IsVisible()) then return end
	local unit = b.unit
	if not ns.Yes(ns.Try(UnitExists, unit)) then return end

	-- Name and info
	SafeText(b.name, Skin.Name(ns.Try(UnitName, unit)))
	local nr, ng, nb
	if IsPlayerUnit(unit) and (b.isParty or b.key == "ToT" or b.shape ~= "portrait") then nr, ng, nb = ClassColor(unit) end
	if nr then b.name:SetTextColor(nr, ng, nb) else Skin.SetColor(b.name, "text") end

	local info = ""
	local level = ns.Plain(ns.Try(UnitLevel, unit))
	local levelText = level and (level < 0 and "??" or tostring(level)) or ""
	if b.isParty then
		local role = ns.Plain(ns.Try(UnitGroupRolesAssigned, unit))
		info = (role == "TANK" and "Tank") or (role == "HEALER" and "Heal") or ""
	elseif b.shape == "portrait" then
		local class = Logic.Classification(ns.Plain(ns.Try(UnitClassification, unit)))
		-- (elite, rare, boss: the frame's mark says it, when shown)
		if class ~= "" and b.marks and ns.db.show.classify then class = "" end
		if class ~= "" then
			info = class
		elseif IsPlayerUnit(unit) then
			info = ns.Plain(ns.Try(UnitClass, unit)) or ""
		end
		if ns.db.portrait ~= "badge" then info = ColoredLevel(unit, levelText) .. (info ~= "" and " · " .. info or "") end
	elseif b.key ~= "ToT" then
		info = levelText
		local class = Logic.Classification(ns.Plain(ns.Try(UnitClassification, unit)))
		if class ~= "" then info = class .. " " .. info end
	end
	b.info:SetText(Skin.Name(info))
	if info:find("Elite") or info:find("Rare") or info:find("Boss") then Skin.SetColor(b.info, "accent") else Skin.SetColor(b.info, "dim") end

	-- Health
	local cur, max = ns.Try(UnitHealth, unit), ns.Try(UnitHealthMax, unit)
	pcall(b.health.SetMinMaxValues, b.health, 0, Or(max, 1))
	pcall(b.health.SetValue, b.health, Or(cur, 0))
	local pc, pm = ns.Plain(cur), ns.Plain(max)
	local pct = (pc and pm) and Logic.Percent(pc, pm) or nil
	b.health:SetStatusBarColor(HealthColor(b, pct))
	if not ns.Yes(ns.Try(UnitIsConnected, unit)) and IsPlayerUnit(unit) then
		b.healthText:SetText("Offline")
	elseif ns.Yes(ns.Try(UnitIsDeadOrGhost, unit)) then
		b.healthText:SetText("Dead")
	elseif pct then
		b.healthText:SetText(Logic.HealthText(pc, pm, ns.db.healthText))
	elseif ns.db.healthText ~= "none" then
		SafeText(b.healthText, AbbreviateNumbers and ns.Try(AbbreviateNumbers, cur) or "")
	else
		b.healthText:SetText("")
	end
	Skin.SetColor(b.healthText, "text")

	-- Incoming heals (yours and others'), from where the health ends
	local incoming = ns.db.show.heals and ns.Try(UnitGetIncomingHeals, unit) or nil
	local inc = ns.Plain(incoming)
	local healOn = (ns.db.show.heals and (ns.IsSecret(incoming) or (inc and inc > 0))) and true or false
	b.heal:SetShown(healOn)
	if healOn then
		local w = ns.Plain(b.health:GetWidth())
		if w and w > 0 then b.heal:SetWidth(w) end
		pcall(b.heal.SetMinMaxValues, b.heal, 0, Or(max, 1))
		pcall(b.heal.SetValue, b.heal, incoming)
		local r, g, bl = HealthColor(b, pct)
		b.heal:SetStatusBarColor(math.min(1, r + 0.35), math.min(1, g + 0.35), math.min(1, bl + 0.35), 0.6)
		if inc and pct and ns.db.healthText ~= "none" then
			b.healthText:SetText(b.healthText:GetText() .. "  |cff7dff9a+" .. Logic.ShortNumber(inc) .. "|r")
		end
	end
	if b.shape == "bar" or b.shape == "focusbar" then
		-- (the level, then the health text)
		local text = b.healthText:GetText()
		local shown = ColoredLevel(unit, levelText)
		local ok, joined = pcall(function() return shown ~= "" and (shown .. " · " .. text) or text end)
		SafeText(b.info, ok and joined or text)
		Skin.SetColor(b.info, "text")
	end
	if b.isParty and pct then b.info:SetText((info ~= "" and info .. " · " or "") .. pct .. "%") end

	-- Power
	if b.power:IsShown() then
		local p, pmax = ns.Try(UnitPower, unit), ns.Try(UnitPowerMax, unit)
		pcall(b.power.SetMinMaxValues, b.power, 0, Or(pmax, 1))
		pcall(b.power.SetValue, b.power, Or(p, 0))
		b.power:SetStatusBarColor(PowerColor(unit))
	end
	if b.mana then
		-- (only while the form's power isn't mana: in caster form the power bar is mana)
		local ptype = ns.Plain(ns.Try(UnitPowerType, unit))
		local on = b.manaRoom and ptype ~= nil and ptype ~= 0
		b.mana:SetShown(on and true or false)
		if on then
			pcall(b.mana.SetMinMaxValues, b.mana, 0, Or(ns.Try(UnitPowerMax, unit, 0), 1))
			pcall(b.mana.SetValue, b.mana, Or(ns.Try(UnitPower, unit, 0), 0))
			b.mana:SetStatusBarColor(ns.Color("mana")) -- (always a blue, whatever the theme's power colour)
		end
	end

	UpdateMarks(b)
	if b.key == "Target" and b.shape == "portrait" then UpdateTargetExtras(b) end
	if b.key == "Target" then
		UpdateCombo(b)
		UpdateTargetCast(b)
	end
	UpdatePortrait(b)
	UpdatePvp(b)
	UpdateCombat(b)
end

-- Restyles one frame for the theme and shape (sizes: out of combat)
local function Restyle(b)
	b.shape = ShapeOf(b)
	Skin.Themed(b.deco, function(f, theme)
		Skin.Panel(f, theme, b.mirror and theme.style == "neon")
	end, 0)
	Skin.StyleBar(b.health)
	Skin.StyleBar(b.power)
	if b.mana then Skin.StyleBar(b.mana) end
	if b.castbar then Skin.StyleBar(b.castbar.bar) end
	LayoutRegions(b)
	b.portraitDirty = true
	local size = SIZE[b.shape]
	if not b.isParty then Layout.SetSize(b.anchorName, size[1], size[2]) end
end

-- Visibility -----------------------------------------------------------------------

local function SetEnabled(b, on)
	ns.AfterCombat("vis-" .. b.key, function()
		local want = on and true or false
		if b.ffEnabled == want then return end
		b.ffEnabled = want
		if b.isParty then
			if want then
				RegisterStateDriver(b, "visibility", ("[group:raid]hide;[@%s,exists]show;hide"):format(b.unit))
			else
				UnregisterStateDriver(b, "visibility")
				b:Hide()
			end
		elseif b.key == "Player" then
			b:SetShown(want)
		elseif want then
			RegisterUnitWatch(b)
		else
			UnregisterUnitWatch(b)
			b:Hide()
		end
	end)
end

-- Party layout: a column of bars, or a 2 x 2 grid
local function LayoutParty()
	ns.AfterCombat("party-layout", function()
		local grid = ns.db.shape.party == "grid"
		local size = grid and SIZE.partygrid or SIZE.partybar
		local anchor = Layout.Anchor("party")
		for i = 1, 4 do
			local b = frames["Party" .. i]
			b:ClearAllPoints()
			b:SetSize(size[1], size[2])
			if grid then
				b:SetPoint("TOPLEFT", anchor, "TOPLEFT", ((i - 1) % 2) * (size[1] + 6), -math.floor((i - 1) / 2) * (size[2] + 6))
			else
				b:SetPoint("TOPLEFT", anchor, "TOPLEFT", 0, -(i - 1) * (size[2] + 6))
			end
		end
		if grid then
			anchor:SetSize(size[1] * 2 + 6, size[2] * 2 + 6)
		else
			anchor:SetSize(size[1], size[2] * 4 + 18)
		end
	end)
end

-- Player cast bar ------------------------------------------------------------------

local cast

local function BuildCastBar()
	local anchor = Layout.Anchor("castbar")
	cast = CreateFrame("Frame", "FantasticFramesCastBar", anchor)
	cast:SetAllPoints()
	cast.label = Skin.Text(cast, "head", -1)
	cast.label:SetPoint("TOPLEFT", 0, 0)
	cast.time = Skin.Text(cast, "body", -1)
	cast.time:SetPoint("TOPRIGHT", 0, 0)
	cast.bar = Skin.Bar(cast, 8)
	cast.bar:SetPoint("BOTTOMLEFT")
	cast.bar:SetPoint("BOTTOMRIGHT")
	cast:SetAlpha(0)
end

local function UpdateCast()
	if not cast then return end
	if not ns.db.show.castbar then
		cast:Hide()
		return
	end
	cast:Show()
	local name, _, _, startMS, endMS = ns.Try(UnitCastingInfo, "player")
	local channel = false
	if not name then
		name, _, _, startMS, endMS = ns.Try(UnitChannelInfo, "player")
		channel = name ~= nil
	end
	if not name then
		cast:SetAlpha(math.max(0, (ns.Plain(cast:GetAlpha()) or 0) - 0.15))
		return
	end
	cast:SetAlpha(1)
	SafeText(cast.label, Skin.Name(name))
	Skin.SetColor(cast.label, "accent")
	Skin.SetColor(cast.time, "accent")
	cast.bar:SetStatusBarColor(ns.Color("cast"))
	local s, e = ns.Plain(startMS), ns.Plain(endMS)
	if s and e and e > s then
		local now = GetTime() * 1000
		local done = Logic.Clamp((now - s) / (e - s), 0, 1)
		if channel then done = 1 - done end
		cast.bar:SetMinMaxValues(0, 1)
		cast.bar:SetValue(done)
		cast.time:SetText(("%.1f / %.1f"):format(math.max(0, (now - s) / 1000), (e - s) / 1000))
	else
		cast.bar:SetMinMaxValues(0, 1)
		cast.bar:SetValue(1)
		cast.time:SetText("")
	end
end

-- Setup -------------------------------------------------------------------------------

ns.OnLogin(function()
	local player = NewUnitFrame("Player", "player", "player", { portrait = true, mana = true })
	BuildFeedback(player)
	BuildPvp(player)
	BuildCombat(player)
	local target = NewUnitFrame("Target", "target", "target", { portrait = true, mirror = true, combo = true, marks = true })
	BuildTargetCast(target)
	BuildFeedback(target)
	BuildCombat(target)
	NewUnitFrame("ToT", "targettarget", "tot", { compact = true })
	BuildFeedback(NewUnitFrame("Focus", "focus", "focus", { portrait = true, marks = true }))
	NewUnitFrame("Pet", "pet", "pet", { compact = true })
	for i = 1, 4 do
		NewUnitFrame("Party" .. i, "party" .. i, "party", { party = true, compact = true })
	end
	BuildCastBar()
end)

local SHOW_KEY = { Player = "player", Target = "target", ToT = "tot", Focus = "focus", Pet = "pet" }

local function RefreshAll()
	Skin.ApplyFonts()
	for _, key in ipairs(order) do
		local b = frames[key]
		Restyle(b)
		local showKey = b.isParty and "party" or SHOW_KEY[key]
		SetEnabled(b, ns.db.show[showKey])
		Layout.Anchor(b.anchorName).ffEnabled = ns.db.show[showKey] and true or false
		UpdateFrame(b)
	end
	LayoutParty()
	if cast then
		Skin.StyleBar(cast.bar)
		Layout.Anchor("castbar").ffEnabled = ns.db.show.castbar
	end
end
ns.OnRefresh(RefreshAll)

local failed = {} -- [key] = true once its error is logged

-- (each frame on its own: one frame's error mustn't stop the others updating)
local function UpdateAll()
	for _, key in ipairs(order) do
		local ok, err = pcall(UpdateFrame, frames[key])
		if not ok and not failed[key] then
			failed[key] = true
			ns.Log("%s frame update: %s", key, tostring(err))
		end
	end
end

ns.Every(0.1, function()
	UpdateAll()
	UpdateCast()
end)

local function Dirty(key)
	local b = frames[key]
	if b then
		b.portraitDirty = true
		UpdateFrame(b)
	end
end

ns.On("PLAYER_TARGET_CHANGED", function()
	Dirty("Target")
	Dirty("ToT")
end)
ns.On("PLAYER_FOCUS_CHANGED", function() Dirty("Focus") end)
ns.On("UNIT_COMBAT", OnUnitCombat)
ns.On("UNIT_PET", function(unit)
	if unit == "player" then Dirty("Pet") end
end)
ns.On("UNIT_TARGET", function(unit)
	if unit == "target" then Dirty("ToT") end
end)
ns.On("GROUP_ROSTER_UPDATE", function()
	for i = 1, 4 do Dirty("Party" .. i) end
end)
ns.On("UNIT_PORTRAIT_UPDATE", function(unit)
	for _, key in ipairs(order) do
		if frames[key].unit == unit then Dirty(key) end
	end
end)
ns.On("PLAYER_ENTERING_WORLD", function()
	for _, key in ipairs(order) do frames[key].portraitDirty = true end
end)

function Units.Frame(key) return frames[key] end
