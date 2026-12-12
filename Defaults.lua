-- Fantastic Frames: default settings. Saved settings (FantasticFramesDB, shared
-- by all your characters) start from these; change them in game with /ff.

local _, ns = ...

ns.DEFAULTS = {
	theme = "cyberpunk", -- cyberpunk | steampunk | fantasy | simple
	mode = "auto", -- auto | gamepad | keyboard: which action bar the addon draws
	scale = 1.0,
	layout = "wide", -- wide (chat and experience bar at the screen's edges) | compact (everything centred)
	locked = true,
	positions = {}, -- [anchor name] = { point, relativePoint, x, y } once moved

	healthColor = "theme", -- theme | class | gradient
	healthText = "both", -- both | percent | current | missing | none
	portrait = "badge", -- badge | picture | model | none
	shape = { player = "portrait", target = "portrait", focus = "bar", party = "bar" }, -- portrait | bar; party: bar | grid

	-- What the addon draws
	show = {
		player = true, target = true, tot = true, focus = true, party = true, pet = true,
		totems = true, -- shamans' totems, with time left
		petbar = true, -- your pet's actions (Attack, Follow...), while you have a pet
		stancebar = true, -- stances, forms, auras: keyboard mode (with a controller, the game's wheel does this)
		castbar = true, minimap = true, chat = true, actionbar = true, xpbar = true,
		buffs = true, -- a themed frame behind the game's buffs and debuffs
		tooltips = true, -- the game's tooltips in the theme
		heals = true, -- incoming heals on the health bars
		targetDebuffs = true, -- the target's debuffs under its frame (the game's own icons, borrowed)
		targetCast = true, -- the target's cast bar, above its frame
		feedback = true, -- misses, dodges, hits and heals over the portraits
		classify = true, -- elite, rare and boss marks on the target and focus frames
		pvp = true, -- a badge on your frame while you're flagged for PvP
		combat = true, -- a beating burst and red edge on your and the target's frames in combat
		mana = true, -- a druid's mana under the player frame's power bar, in forms
	},
	-- Which of the game's own frames are hidden (needs a /reload to bring one back)
	hideBlizzard = {
		player = true, target = true, focus = true, party = true, castbar = true,
		minimap = true, actionbar = true, xpbar = true,
	},

	-- The Gamepad UI's button legend (top left): game | themed (our copy of
	-- it, in the theme) | hidden
	legend = "themed",
	padGlyphs = "auto", -- auto (the pad plugged in) | Shapes (PlayStation) | Letters (Xbox) | Reverse (Nintendo)
	buffsTopRight = true, -- the game's buffs and debuffs moved to the top right while the minimap is at the bottom
	menuBar = "themed", -- themed | game | hidden: the game's menu buttons and bags bar (keyboard and mouse)
	exitButton = true, -- keyboard mode: a button to leave a flight, a windrider or a vehicle

	bottomBg = "none", -- none | theme | fade | dark: a band across the bottom of the screen
	bottomAlpha = 0.7, -- its opacity
	embellish = true, -- each theme's extra art (pipes, wings, circuit traces...)
	worldNames = true, -- the names above characters' heads in the theme's font (from the next login)

	inactiveAlpha = 0.45, -- the small, inactive sets
	bindModifierSets = true, -- keyboard mode: Shift / Ctrl / Alt + your bar keys use those sets
}

-- Choices offered in the options
ns.THEME_ORDER = { "cyberpunk", "steampunk", "fantasy", "simple" }
ns.MODES = { "auto", "gamepad", "keyboard" }
ns.SCALES = { 0.8, 0.9, 1.0, 1.1, 1.25, 1.4 }
ns.HEALTH_COLORS = { "theme", "class", "gradient" }
ns.HEALTH_TEXTS = { "both", "percent", "current", "missing", "none" }
ns.PORTRAITS = { "badge", "picture", "model", "none" }
ns.UNIT_SHAPES = { "portrait", "bar" }
ns.PARTY_SHAPES = { "bar", "grid" }
ns.INACTIVE_ALPHAS = { 0.25, 0.35, 0.45, 0.6, 0.8 }
ns.LAYOUTS = { "wide", "compact" }
ns.PAD_GLYPHS = { "auto", "Shapes", "Letters", "Reverse" }
ns.MENU_BARS = { "themed", "game", "hidden" }
ns.LEGENDS ={ "themed", "game", "hidden" }
ns.BOTTOM_BGS ={ "none", "theme", "fade", "dark" }
ns.BOTTOM_ALPHAS = { 0.3, 0.5, 0.7, 0.85, 1 }
