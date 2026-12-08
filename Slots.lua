-- Fantastic Frames: one action slot as drawn on our bars: themed border,
-- icon, cooldown, count, key label and controller glyph. Shared by the
-- crossbar (Crossbar.lua) and the keyboard bar (KeyBars.lua).

local _, ns = ...
local Logic, Skin = ns.Logic, ns.Skin
local Slots = {}
ns.Slots = Slots
Slots.all = setmetatable({}, { __mode = "k" }) -- every full-size slot (for the cast sweep)

-- How far the icon sits inside the border, per style
local INSET = { neon = 1, brass = 4, gold = 3, flat = 0 }

local function BuildDeco(f, theme, btn)
	local border = btn.ffAlt and theme.border2 or theme.border
	local bg = Skin.Rect(f, theme.empty)
	bg:SetAllPoints()
	if btn.ffMini then
		Skin.Border(f, theme.style == "flat" and "#ffffff26" or border, 1, 0, "OVERLAY")
		return
	end
	if theme.style == "neon" then
		Skin.Border(f, border, 1, 0, "OVERLAY")
		local tick = Skin.Rect(f, border, "OVERLAY")
		tick:SetSize(8, 3)
		tick:SetPoint("BOTTOMRIGHT")
	elseif theme.style == "brass" then
		Skin.Border(f, theme.border, 3, 0, "OVERLAY")
		Skin.Border(f, theme.border2, 1, 3, "OVERLAY")
	elseif theme.style == "gold" then
		Skin.Border(f, theme.border, 2, 0, "OVERLAY")
		Skin.Border(f, "#00000099", 1, 2, "OVERLAY")
	else
		Skin.Border(f, "#ffffff1a", 1, 0, "OVERLAY")
	end
end

-- Turns btn (a Button or Frame) into a slot of `size` px.
-- opts: alt (second border colour), mini (small and plain), glyph (pad key)
function Slots.Decorate(btn, size, opts)
	opts = opts or {}
	btn:SetSize(size, size)
	btn.ffAlt, btn.ffMini, btn.ffSize = opts.alt, opts.mini, size

	btn.deco = CreateFrame("Frame", nil, btn)
	btn.deco:SetAllPoints()
	btn.deco:SetFrameLevel(btn:GetFrameLevel() + 1)
	btn.art = CreateFrame("Frame", nil, btn)
	btn.art:SetAllPoints()
	btn.art:SetFrameLevel(btn:GetFrameLevel() + 2)
	btn.icon = btn.art:CreateTexture(nil, "ARTWORK")
	btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	if not opts.mini then
		btn.cooldown = CreateFrame("Cooldown", nil, btn.art, "CooldownFrameTemplate")
		btn.cooldown:SetAllPoints(btn.icon)
		-- The cast in progress: a coloured sweep that fills over the cast time
		btn.cast = CreateFrame("Cooldown", nil, btn.art, "CooldownFrameTemplate")
		btn.cast:SetAllPoints(btn.icon)
		btn.cast:SetFrameLevel(btn.cooldown:GetFrameLevel() + 1)
		pcall(btn.cast.SetReverse, btn.cast, true)
		pcall(btn.cast.SetDrawEdge, btn.cast, true)
		pcall(btn.cast.SetHideCountdownNumbers, btn.cast, true)
		btn.cast:Hide()
		Slots.all[btn] = true
		btn.top = CreateFrame("Frame", nil, btn)
		btn.top:SetAllPoints()
		btn.top:SetFrameLevel(btn:GetFrameLevel() + 6)
		btn.count = Skin.Text(btn.top, "body", -1)
		btn.count:SetPoint("BOTTOMRIGHT", -4, 3)
		btn.hotkey = Skin.Text(btn.top, "body", -2)
		btn.hotkey:SetPoint("TOPRIGHT", -4, -3)
		btn.label = Skin.Text(btn.top, "body", -2)
		btn.label:SetPoint("BOTTOM", 0, 4)
		btn.label:SetShadowColor(0, 0, 0, 1)
		btn.label:SetShadowOffset(1, -1)
		if opts.glyph then
			local kind = Logic.PadGlyph(opts.glyph)
			btn.glyph = Skin.Glyph(btn.top, kind, 13)
			btn.glyph:SetPoint("TOPLEFT", 4, -4)
		end
	end
	Slots.Restyle(btn)
end

function Slots.Restyle(btn)
	local theme = ns.Theme()
	Skin.Themed(btn.deco, function(f, t) BuildDeco(f, t, btn) end, 0)
	local inset = btn.ffMini and 1 or (INSET[theme.style] or 1)
	btn.icon:ClearAllPoints()
	btn.icon:SetPoint("TOPLEFT", inset, -inset)
	btn.icon:SetPoint("BOTTOMRIGHT", -inset, inset)
	if btn.cast then
		local r, g, b = ns.Color("accent")
		pcall(btn.cast.SetSwipeColor, btn.cast, r, g, b, 0.45)
	end
	if btn.hotkey then
		btn.hotkey:SetTextColor(ns.Color("accent"))
		btn.count:SetTextColor(ns.Color("text"))
		btn.label:SetTextColor(ns.Color("text"))
	end
end

-- Cooldown start, duration, enabled for an action (old or new API)
local function Cooldown(action)
	if GetActionCooldown then return ns.Try(GetActionCooldown, action) end
	if C_ActionBar and C_ActionBar.GetActionCooldown then
		local info = ns.Try(C_ActionBar.GetActionCooldown, action)
		if info then return info.startTime, info.duration, info.isEnabled end
	end
end

local function SpellName(id)
	if C_Spell and C_Spell.GetSpellName then return ns.Plain(ns.Try(C_Spell.GetSpellName, id)) end
	return ns.Plain((ns.Try(GetSpellInfo, id)))
end

-- The spell ID behind an action slot (a spell, or a macro's spell), or nil
local function ActionSpell(action)
	local kind, id = ns.Try(GetActionInfo, action)
	kind, id = ns.Plain(kind), ns.Plain(id)
	if kind == "macro" and id then
		return ns.Plain((ns.Try(GetMacroSpell, id)))
	end
	if kind == "spell" then return id end
end

-- What the cooldown sweep last read, for /ff status
local cdNote, cdLogged = "no cooldown seen yet", false

local function ClearCooldown(cd)
	if cd.Clear then pcall(cd.Clear, cd) else cd:Hide() end
end

-- Cooldowns timed by us, for when the game keeps its numbers secret (seen
-- in cat and bear form: the sweep refuses secret values from an addon).
-- Each spell you cast starts the global cooldown and, if it has one, its own.
local GCD_SPELL = 61304 -- the game's "Global Cooldown" spell
local own = { gcd = nil, spells = {} } -- { start, duration }
local castStart = {} -- [spell ID] = when its cast (with a cast time) began

local function Plain2(a, b)
	return ns.Plain(a), ns.Plain(b)
end

-- The global cooldown's length right now, in seconds (nil: unknown)
local function GcdLength(spell)
	local s, d
	if C_Spell and C_Spell.GetSpellCooldown then
		local info = ns.Try(C_Spell.GetSpellCooldown, GCD_SPELL)
		if type(info) == "table" then s, d = Plain2(info.startTime, info.duration) end
	elseif GetSpellCooldown then
		s, d = Plain2(ns.Try(GetSpellCooldown, GCD_SPELL))
	end
	if s and d and d > 0 then return d end
	local _, gcdMs = ns.Try(GetSpellBaseCooldown, spell)
	gcdMs = ns.Plain(gcdMs)
	if gcdMs and gcdMs > 0 then return gcdMs / 1000 end
	-- (energy users, cat form among them, have a 1 second global cooldown)
	return ns.Plain(ns.Try(UnitPowerType, "player")) == 3 and 1 or 1.5
end

ns.On("UNIT_SPELLCAST_START", function(unit, _, spell)
	if unit == "player" and ns.Plain(spell) then castStart[spell] = GetTime() end
end)

ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spell)
	spell = ns.Plain(spell)
	if unit ~= "player" or not spell then return end
	local now = GetTime()
	-- (a spell with a cast time has spent its global cooldown while casting)
	local began = castStart[spell]
	castStart[spell] = nil
	if not (began and now - began > 0.5) then
		own.gcd = { start = now, duration = GcdLength(spell) }
	end
	local cdMs = ns.Plain((ns.Try(GetSpellBaseCooldown, spell)))
	if cdMs and cdMs > 1500 then own.spells[spell] = { start = now, duration = cdMs / 1000 } end
end)

-- Our own timing for action, or nil
local function OwnCooldown(action)
	local now = GetTime()
	local id = ActionSpell(action)
	local s = id and own.spells[id]
	if s and s.start + s.duration > now then return s.start, s.duration end
	local g = own.gcd
	if g and g.start + g.duration > now then return g.start, g.duration end
end

-- The game's cooldown as a duration object (accepted from addons even when
-- secret), on clients that have them
local function FromDurationObject(btn, action)
	if not btn.cooldown.SetCooldownFromDurationObject then return false end
	local obj
	if C_ActionBar and C_ActionBar.GetActionCooldownDuration then
		obj = ns.Try(C_ActionBar.GetActionCooldownDuration, action)
	end
	if not obj and C_Spell and C_Spell.GetSpellCooldownDuration then
		local id = ActionSpell(action)
		if id then obj = ns.Try(C_Spell.GetSpellCooldownDuration, id) end
	end
	if not obj then return false end
	return pcall(btn.cooldown.SetCooldownFromDurationObject, btn.cooldown, obj)
end

-- Puts action's cooldown (the global cooldown included) on btn's sweep
local function ShowCooldown(btn, action)
	local start, duration, enabled, modRate = Cooldown(action)
	if start == nil then return end
	local s, d = ns.Plain(start), ns.Plain(duration)
	if not (s and d) then
		-- Secret: the game's duration object, else our own timing
		if FromDurationObject(btn, action) then
			cdNote = "secret, shown from the game's duration"
			return
		end
		if not cdLogged then
			cdLogged = true
			ns.Log("cooldown sweep: secret values, no duration object; timing cooldowns from your casts")
		end
		cdNote = "secret, timed from your casts"
		local os, od = OwnCooldown(action)
		if os then
			pcall(btn.cooldown.SetCooldown, btn.cooldown, os, od)
		else
			ClearCooldown(btn.cooldown)
		end
		return
	end
	if s > 0 and d > 0 then
		cdNote = ("last %.1fs, shown"):format(d)
		if not (CooldownFrame_Set and not ns.IsSecret(enabled)
			and pcall(CooldownFrame_Set, btn.cooldown, s, d, enabled, nil, ns.Plain(modRate))) then
			pcall(btn.cooldown.SetCooldown, btn.cooldown, s, d)
		end
	else
		ClearCooldown(btn.cooldown)
	end
end

function Slots.Status()
	return "cooldowns: " .. cdNote
end

-- The cast in progress ---------------------------------------------------------
-- While you cast (or channel) a spell, every slot holding it shows a sweep in
-- the theme's colour, filling over the cast time. Instant spells have none.

local cast -- { spell, name, start, duration } or nil

local function ReadCast(eventSpell)
	local name, _, _, startMs, endMs, _, _, _, spell = ns.Try(UnitCastingInfo, "player")
	if ns.Plain(startMs) == nil then
		local _
		name, _, _, startMs, endMs, _, _, spell = ns.Try(UnitChannelInfo, "player")
	end
	startMs, endMs = ns.Plain(startMs), ns.Plain(endMs)
	if not (startMs and endMs and endMs > startMs) then
		cast = nil
		return
	end
	cast = { spell = ns.Plain(spell) or ns.Plain(eventSpell), name = ns.Plain(name),
		start = startMs / 1000, duration = (endMs - startMs) / 1000 }
end

local function ShowCast(btn)
	if not btn.cast then return end
	local now
	if cast and btn.ffAction then
		local id = ActionSpell(btn.ffAction)
		if id and (id == cast.spell or (cast.name and SpellName(id) == cast.name)) then now = cast end
	end
	if now == btn.ffCast then return end
	btn.ffCast = now
	if now then
		pcall(btn.cast.SetCooldown, btn.cast, now.start, now.duration)
		btn.cast:Show()
	else
		btn.cast:Hide()
	end
end

local function CastChanged(unit, _, spell)
	if unit ~= "player" then return end
	ReadCast(spell)
	for btn in pairs(Slots.all) do ShowCast(btn) end
end

for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
	"UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START",
	"UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_CHANNEL_STOP" }) do
	ns.On(e, CastChanged)
end

-- Shows action slot `action` (nil: an empty slot). reserved: the text for a
-- slot the game keeps for itself (Jump...).
function Slots.Update(btn, action, reserved)
	btn.ffAction = action
	local has = action and ns.Yes(ns.Try(HasAction, action))
	ShowCast(btn)
	if not has then
		-- The game's own buttons (Jump...) get an icon and their name
		local icon = reserved and Logic.ReservedIcon(reserved)
		btn.icon:SetShown(icon ~= nil)
		if icon then
			btn.icon:SetTexture(icon)
			btn.icon:SetVertexColor(0.8, 0.8, 0.8)
		end
		if btn.cooldown then btn.cooldown:Hide() end
		if btn.count then btn.count:SetText("") end
		if btn.label then btn.label:SetText(reserved or "") end
		return
	end
	btn.icon:Show()
	btn.icon:SetTexture(ns.Try(GetActionTexture, action))
	if btn.label then btn.label:SetText("") end

	-- Usable / out of mana / out of range
	local usable, noMana = ns.Try(IsUsableAction, action)
	local inRange = ns.Plain(ns.Try(IsActionInRange, action))
	if inRange == false then
		btn.icon:SetVertexColor(0.9, 0.3, 0.3)
	elseif ns.Yes(noMana) then
		btn.icon:SetVertexColor(0.4, 0.5, 1)
	elseif ns.IsSecret(usable) or usable then
		btn.icon:SetVertexColor(1, 1, 1)
	else
		btn.icon:SetVertexColor(0.4, 0.4, 0.4)
	end

	if btn.cooldown then ShowCooldown(btn, action) end
	if btn.count then
		local count = ns.Plain(ns.Try(GetActionCount, action))
		local consumable = ns.Yes(ns.Try(IsConsumableAction, action)) or ns.Yes(ns.Try(IsStackableAction, action))
		btn.count:SetText((consumable and count and count > 0) and tostring(count) or ((count and count > 1) and tostring(count) or ""))
	end
end

-- Tooltip for a slot's action
function Slots.OnEnter(btn)
	if not (GameTooltip and btn.ffAction) then return end
	GameTooltip:SetOwner(btn, "ANCHOR_TOP")
	if pcall(GameTooltip.SetAction, GameTooltip, btn.ffAction) then GameTooltip:Show() end
end

-- Dragging -----------------------------------------------------------------------
-- Drop a spell, item or macro on a slot to put it in that action slot (what
-- was there goes onto the cursor, so ranks and spells can be swapped), or drag
-- one off. Out of combat only. With the game's "Lock Action Bars" on, picking
-- one off needs Shift, as on the game's own bars.

local dragFailed = false

local function Locked()
	local on = ns.Try(GetCVarBool, "lockActionBars")
	if on == nil then on = ns.Try(GetCVar, "lockActionBars") == "1" end
	return ns.Yes(on)
end

local function Act(fn, btn)
	local action = btn.ffAction
	if not action or ns.Yes(InCombatLockdown()) then return end
	local ok, err = pcall(fn, action)
	if not ok and not dragFailed then
		dragFailed = true
		ns.Log("action drag: %s", tostring(err))
	end
	if btn.ffRefresh then btn.ffRefresh() end
end

local function OnReceiveDrag(btn)
	if GetCursorInfo() then Act(PlaceAction, btn) end
end

local function OnDragStart(btn)
	if Locked() and not IsShiftKeyDown() then return end
	if ns.Yes(ns.Try(HasAction, btn.ffAction or 0)) then Act(PickupAction, btn) end
end

-- (a click while holding something drops it, too: only on our plain frames,
-- a secure button's click uses its action)
local function OnMouseUp(btn)
	if GetCursorInfo() then Act(PlaceAction, btn) end
end

-- refresh: called after a change, to redraw the bar at once
function Slots.EnableDrag(btn, refresh)
	btn:EnableMouse(true)
	btn:RegisterForDrag("LeftButton")
	btn:SetScript("OnDragStart", OnDragStart)
	btn:SetScript("OnReceiveDrag", OnReceiveDrag)
	if btn:GetObjectType() ~= "Button" then btn:SetScript("OnMouseUp", OnMouseUp) end
	btn.ffRefresh = refresh
end