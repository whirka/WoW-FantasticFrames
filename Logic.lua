-- Fantastic Frames: pure logic, with no game API, unit-tested (spec/logic_spec.lua).

local _, ns = ...
local Logic = {}
ns.Logic = Logic

-- Settings ---------------------------------------------------------------------

local function Copy(v)
	if type(v) ~= "table" then return v end
	local t = {}
	for k, x in pairs(v) do t[k] = Copy(x) end
	return t
end
Logic.Copy = Copy

-- Fills in every missing setting (nested tables too) from the defaults
function Logic.FillDefaults(db, defaults)
	for k, v in pairs(defaults) do
		if db[k] == nil then
			db[k] = Copy(v)
		elseif type(v) == "table" and type(db[k]) == "table" then
			Logic.FillDefaults(db[k], v)
		end
	end
	return db
end

-- The choice after `current` in `list`, wrapping round (the first if not found)
function Logic.NextChoice(list, current)
	for i, v in ipairs(list) do
		if v == current then return list[i % #list + 1] end
	end
	return list[1]
end

function Logic.Contains(list, value)
	for _, v in ipairs(list) do
		if v == value then return true end
	end
	return false
end

-- "/ff Theme  Fantasy" -> "theme", "fantasy"
function Logic.ParseCommand(msg)
	msg = (msg or ""):lower():match("^%s*(.-)%s*$")
	local cmd, arg = msg:match("^(%S*)%s*(.-)$")
	return cmd or "", arg or ""
end

function Logic.Clamp(v, lo, hi)
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

-- Numbers and colours ----------------------------------------------------------

-- 950 -> "950", 18420 -> "18.4K", 2500000 -> "2.5M"
function Logic.ShortNumber(n)
	n = tonumber(n) or 0
	local a = math.abs(n)
	local s
	if a >= 1e6 then
		s = ("%.1fM"):format(a / 1e6)
	elseif a >= 1e4 then
		s = ("%.1fK"):format(a / 1e3)
	else
		s = ("%d"):format(math.floor(a + 0.5))
	end
	s = s:gsub("%.0([KM])$", "%1")
	return (n < 0 and "-" or "") .. s
end

function Logic.Percent(cur, max)
	cur, max = tonumber(cur) or 0, tonumber(max) or 0
	if max <= 0 then return 0 end
	return math.floor(Logic.Clamp(cur / max, 0, 1) * 100 + 0.5)
end

-- The health text in the chosen format
function Logic.HealthText(cur, max, format)
	if format == "none" then return "" end
	local pct = Logic.Percent(cur, max)
	if format == "percent" then return pct .. "%" end
	if format == "current" then return Logic.ShortNumber(cur) end
	if format == "missing" then
		local missing = (tonumber(max) or 0) - (tonumber(cur) or 0)
		return missing > 0 and Logic.ShortNumber(-missing) or ""
	end
	return Logic.ShortNumber(cur) .. " · " .. pct .. "%"
end

-- Red at 0%, yellow at 50%, green at 100%
function Logic.Gradient(pct)
	pct = Logic.Clamp((tonumber(pct) or 0) / 100, 0, 1)
	local r1, g1, b1, r2, g2, b2, t
	if pct < 0.5 then
		r1, g1, b1, r2, g2, b2, t = 0.9, 0.2, 0.2, 0.95, 0.8, 0.2, pct * 2
	else
		r1, g1, b1, r2, g2, b2, t = 0.95, 0.8, 0.2, 0.3, 0.8, 0.35, (pct - 0.5) * 2
	end
	return r1 + (r2 - r1) * t, g1 + (g2 - g1) * t, b1 + (b2 - b1) * t
end

-- "#00f0ff" -> 0, 0.94, 1 (and an alpha from "#00f0ff80")
function Logic.Hex(hex)
	hex = (hex or ""):gsub("^#", "")
	local r, g, b = tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16)
	local a = #hex >= 8 and tonumber(hex:sub(7, 8), 16) or 255
	if not (r and g and b and a) then return 1, 1, 1, 1 end
	return r / 255, g / 255, b / 255, a / 255
end

local CLASSIFICATION = { elite = "Elite", rareelite = "Rare Elite", rare = "Rare", worldboss = "Boss" }
function Logic.Classification(c) return CLASSIFICATION[c] or "" end

-- The kind of mark a unit's frame gets: elite, rare, rareelite, boss, or nil
local CLASS_KIND = { elite = "elite", rare = "rare", rareelite = "rareelite", worldboss = "boss" }
function Logic.ClassKind(c) return CLASS_KIND[c] end

-- The highest level that gives no experience to a player of level p
function Logic.GrayLevel(p)
	if p <= 5 then return 0 end
	if p <= 39 then return p - math.floor(p / 10) - 5 end
	if p <= 59 then return p - math.floor(p / 5) - 1 end
	return p - 9
end

-- How hard a unit is for you, as the game colours levels: trivial, easy, even,
-- hard, veryhard, or skull (a hidden level, ??, or a boss). nil: unknown.
function Logic.Difficulty(level, playerLevel, boss)
	if boss or (level and level < 0) then return "skull" end
	if not (level and playerLevel) then return nil end
	local d = level - playerLevel
	if d >= 5 then return "veryhard" end
	if d >= 3 then return "hard" end
	if d >= -2 then return "even" end
	if level > Logic.GrayLevel(playerLevel) then return "easy" end
	return "trivial"
end

Logic.DIFFICULTY_COLOR = {
	trivial = "#9d9d9d", easy = "#40bf40", even = "#ffd100", hard = "#ff8040", veryhard = "#ff2020", skull = "#ff2020",
}

-- Combat feedback (UNIT_COMBAT's action): "avoid" and the word to show, or
-- "damage" / "heal" (the amount is shown), or nil for anything else
local AVOIDED = {
	MISS = "Miss", DODGE = "Dodge", PARRY = "Parry", BLOCK = "Block", RESIST = "Resist",
	IMMUNE = "Immune", EVADE = "Evade", DEFLECT = "Deflect", ABSORB = "Absorb", REFLECT = "Reflect",
}
function Logic.Feedback(action)
	if AVOIDED[action] then return "avoid", AVOIDED[action] end
	if action == "WOUND" then return "damage" end
	if action == "HEAL" then return "heal" end
end

-- The crossbar (Gamepad UI) -------------------------------------------------------
-- Its 32 slots per page are 4 layers of 8: no trigger, L2, R2, L2+R2.

Logic.LAYER_NAMES = { [0] = "Base", "L2", "R2", "L2+R2" }

function Logic.Layer(l2, r2)
	if l2 and r2 then return 3 end
	if r2 then return 2 end
	if l2 then return 1 end
	return 0
end

-- The page unit slot (1-32) of slot n (1-8) on a layer
function Logic.UnitSlot(layer, n) return layer * 8 + n end

-- In a form or stance (GetBonusBarOffset 1-5), the crossbar's paged set runs
-- the form's own slots instead: eight per form from 265 (as ConsolePort's
-- build for this client lays them out). nil outside a form.
Logic.FORM_FIRST, Logic.FORM_COUNT = 265, 5
function Logic.FormSlot(offset, n)
	if type(offset) ~= "number" or offset < 1 or offset > Logic.FORM_COUNT then return nil end
	return Logic.FORM_FIRST + (offset - 1) * 8 + n - 1
end

-- The small sets, left to right: L2 (left trigger) on the left, R2 on the
-- right, L2+R2 in the middle; the active one's place is taken by Base.
function Logic.MiniOrder(active)
	local order = { 1, 3, 2 }
	for i, layer in ipairs(order) do
		if layer == active then order[i] = 0 end
	end
	return order
end

-- Where a pad button's slot sits: its cluster and direction
local PAD_POSITION = {
	PADDUP = { "dpad", "up" }, PADDRIGHT = { "dpad", "right" }, PADDDOWN = { "dpad", "down" }, PADDLEFT = { "dpad", "left" },
	PAD4 = { "face", "up" }, PAD2 = { "face", "right" }, PAD1 = { "face", "down" }, PAD3 = { "face", "left" },
}
function Logic.PadPosition(key)
	local p = key and PAD_POSITION[key:match("([^-]+)$")]
	if p then return p[1], p[2] end
end

-- The default layout when the bindings can't be read: GAMEPADACTIONBUTTON1-8
Logic.DEFAULT_PAD_KEYS = { "PADDUP", "PADDRIGHT", "PADDDOWN", "PADDLEFT", "PAD4", "PAD2", "PAD1", "PAD3" }

local GLYPH = {
	PADDUP = "up", PADDRIGHT = "right", PADDDOWN = "down", PADDLEFT = "left",
	PAD4 = "triangle", PAD2 = "circle", PAD1 = "cross", PAD3 = "square",
}
function Logic.PadGlyph(key) return key and GLYPH[key:match("([^-]+)$")] end

-- The face buttons' labels by pad style (the game's own names for them):
-- Shapes (PlayStation), Letters (Xbox, and any pad the game doesn't know:
-- "Generic") and Reverse (Nintendo: A and B, X and Y swapped).
Logic.PAD_STYLES = { "Shapes", "Letters", "Reverse" }
local FACE_LETTER = {
	Letters = { cross = "A", circle = "B", square = "X", triangle = "Y" },
	Reverse = { cross = "B", circle = "A", square = "Y", triangle = "X" },
}
-- (Xbox's colours by letter; Nintendo's buttons are all one grey)
local LETTER_COLOR = { A = "#5ed65e", B = "#ff5e5e", X = "#5ea8ff", Y = "#ffd040" }

-- The style to draw: the one set in the options, else the pad's, else Letters
function Logic.PadStyle(setting, detected)
	for _, s in ipairs(Logic.PAD_STYLES) do
		if setting == s then return s end
	end
	for _, s in ipairs(Logic.PAD_STYLES) do
		if detected == s then return s end
	end
	return "Letters"
end

-- The letter and colour for a face glyph (Logic.PadGlyph) in a lettered
-- style, or nil (shapes, and the D-pad, are drawn)
function Logic.GlyphLetter(kind, style)
	local letter = FACE_LETTER[style] and FACE_LETTER[style][kind]
	if not letter then return nil end
	return letter, style == "Reverse" and "#d8d8d8" or LETTER_COLOR[letter]
end

-- What the game keeps a face button for when it's pressed alone
local RESERVED = { PAD1 = "Jump", PAD3 = "Interact", PAD2 = "Cancel" }
function Logic.ReservedLabel(key) return key and RESERVED[key:match("([^-]+)$")] or "Game" end

-- An icon for each of those (icons every client has)
local RESERVED_ICON = {
	Jump = "Interface\\Icons\\Spell_Magic_FeatherFall",
	Interact = "Interface\\Icons\\INV_Gauntlets_04",
	Cancel = "Interface\\Icons\\Spell_ChargeNegative",
	Game = "Interface\\Icons\\INV_Misc_Gear_01",
}
function Logic.ReservedIcon(label) return RESERVED_ICON[label] end

-- Whether one of the game's shoulder + trigger wheels is open (L1 + L2 is
-- the shapeshift wheel): a shoulder and a trigger held together
function Logic.WheelHeld(l1, r1, l2, r2)
	return ((l1 or r1) and (l2 or r2)) and true or false
end

-- Keyboard bars -------------------------------------------------------------------
-- Bar 1 follows the game's paging (forms, vehicles); Shift, Ctrl and Alt show
-- the bottom-left, bottom-right and right bars.

Logic.KEY_SETS = { "base", "shift", "ctrl", "alt" }
Logic.KEY_SET_NAMES = { base = "Bar 1", shift = "Shift", ctrl = "Ctrl", alt = "Alt" }
Logic.KEY_SET_OFFSETS = { shift = 60, ctrl = 48, alt = 24 }

-- The state driver: a page number, or a modifier set
Logic.KEY_DRIVER = "[overridebar]14;[vehicleui]12;[possessbar]12;[shapeshift]13;"
	.. "[mod:alt]alt;[mod:ctrl]ctrl;[mod:shift]shift;"
	.. "[bar:2]2;[bar:3]3;[bar:4]4;[bar:5]5;[bar:6]6;"
	.. "[bonusbar:1]7;[bonusbar:2]8;[bonusbar:3]9;[bonusbar:4]10;[bonusbar:5]11;1"

-- The action slot before the first of a set (slot = offset + 1..12)
function Logic.KeySetOffset(set, basePage)
	if Logic.KEY_SET_OFFSETS[set] then return Logic.KEY_SET_OFFSETS[set] end
	local page = tonumber(set) or tonumber(basePage) or 1
	return (page - 1) * 12
end

-- Which set a driver state shows
function Logic.KeySetOf(state)
	if Logic.KEY_SET_OFFSETS[state] then return state end
	return "base"
end

function Logic.KeyMiniOrder(active)
	local order = { "shift", "ctrl", "alt" }
	for i, set in ipairs(order) do
		if set == active then order[i] = "base" end
	end
	return order
end

-- Bar 1's page outside the state driver (for the small sets' preview)
function Logic.BasePage(barPage, bonusOffset)
	barPage, bonusOffset = tonumber(barPage) or 1, tonumber(bonusOffset) or 0
	if barPage == 1 and bonusOffset > 0 then return 6 + bonusOffset end
	return barPage
end

-- Which bar mode to draw
function Logic.ResolveMode(setting, gamepadAvailable)
	if setting == "gamepad" or setting == "keyboard" then return setting end
	return gamepadAvailable and "gamepad" or "keyboard"
end

-- A key with its modifiers removed: "SHIFT-1" -> "1", "CTRL--" -> "-"
function Logic.BareKey(key)
	if not key then return nil end
	local before
	repeat
		before = key
		key = key:gsub("^SHIFT%-", ""):gsub("^CTRL%-", ""):gsub("^ALT%-", ""):gsub("^META%-", "")
	until key == before
	return key
end

-- "SHIFT-F" -> "sF", "BUTTON4" -> "M4", for a small keybind label
function Logic.ShortKey(key)
	if not key then return "" end
	local s = key:upper()
	s = s:gsub("SHIFT%-", "s"):gsub("CTRL%-", "c"):gsub("ALT%-", "a")
	s = s:gsub("MOUSEWHEELUP", "MwU"):gsub("MOUSEWHEELDOWN", "MwD"):gsub("BUTTON", "M")
	s = s:gsub("NUMPAD", "N"):gsub("SPACE", "Sp")
	return s
end
