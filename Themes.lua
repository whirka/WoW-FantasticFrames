-- Fantastic Frames: the four themes. Colours are "#rrggbb" (or "#rrggbbaa");
-- `style` picks how Skin.lua draws panels, bars, slots and the minimap.
-- `names`: the font for the names above characters' heads (db.worldNames),
-- one that has the accented letters people put in names.

local _, ns = ...

local FONTS = "Interface\\AddOns\\FantasticFrames\\Fonts\\"

ns.THEMES = {
	cyberpunk = {
		label = "Cyberpunk",
		style = "neon", -- thin neon borders, corner brackets, segmented bars
		head = FONTS .. "Orbitron-Bold.ttf", body = FONTS .. "Rajdhani-SemiBold.ttf",
		names = FONTS .. "Rajdhani-SemiBold.ttf", -- (Orbitron has no ø, ł...)
		headSize = 11, bodySize = 13, upper = true,
		bg = "#0d0b18d9", border = "#00f0ff", border2 = "#ff2bd6", accent = "#f5e900",
		text = "#d8f6ff", dim = "#8fb8c8", empty = "#141a24",
		health = "#00f0ff", hostile = "#ff3b5c", power = "#ff2bd6", mana = "#2f8cff", cast = "#f5e900", xp = "#9b5cff",
		minimap = "square",
	},
	steampunk = {
		label = "Steampunk",
		style = "brass", -- riveted leather plates, double brass borders, glass tubes
		head = FONTS .. "IMFellEnglishSC.ttf", body = FONTS .. "CrimsonPro-SemiBold.ttf",
		names = FONTS .. "IMFellEnglishSC.ttf",
		headSize = 15, bodySize = 14,
		bg = "#2a1b10f2", border = "#c9a24a", border2 = "#6b5124", accent = "#f0c860", rivet = "#e3c27a",
		text = "#ecdcb8", dim = "#bfa77a", empty = "#2a2118",
		health = "#a8322b", hostile = "#a8322b", power = "#2e6f9e", mana = "#3f86c4", cast = "#d9a640", xp = "#8a5cc0",
		minimap = "round",
	},
	fantasy = {
		label = "Fantasy",
		style = "gold", -- gold double borders, ruby gems
		head = FONTS .. "Cinzel-Bold.ttf", body = FONTS .. "AlegreyaSans-Medium.ttf",
		names = FONTS .. "Cinzel-Bold.ttf",
		headSize = 13, bodySize = 14,
		bg = "#12162eeb", border = "#d9b45a", border2 = "#6b5420", accent = "#f2cf6b", gem = "#b3263c",
		text = "#efe6cf", dim = "#bfb08a", empty = "#1a1d33",
		health = "#2f9e44", hostile = "#2f9e44", power = "#2f63c9", mana = "#3a73e0", cast = "#e0b84a", xp = "#8a5cc0",
		minimap = "round",
	},
	simple = {
		label = "Simple",
		style = "flat", -- dark panels, one faint border
		head = FONTS .. "Inter-Bold.ttf", body = FONTS .. "Inter-Medium.ttf",
		names = FONTS .. "Inter-Bold.ttf",
		headSize = 12, bodySize = 12,
		bg = "#101115cc", border = "#ffffff1f", border2 = "#ffffff1f", accent = "#ffd35c",
		text = "#e8eaee", dim = "#9aa1ad", empty = "#2a2d34",
		health = "#46c35a", hostile = "#e5534b", power = "#3d7eff", mana = "#3d7eff", cast = "#ffd35c", xp = "#a371f7",
		minimap = "square",
	},
}

function ns.ThemeName()
	local name = ns.db and ns.db.theme
	if not ns.THEMES[name] then name = "cyberpunk" end
	return name
end

function ns.Theme() return ns.THEMES[ns.ThemeName()] end

-- r, g, b, a of one of the theme's colours
function ns.Color(key, theme)
	theme = theme or ns.Theme()
	return ns.Logic.Hex(theme[key] or "#ffffff")
end
