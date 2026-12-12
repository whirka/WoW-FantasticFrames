-- Fantastic Frames: the options page (Options > AddOns > Fantastic Frames,
-- or /ff, which shows it in Fantastic Frames' own window).

local _, ns = ...
local Logic = ns.Logic

local panel = CreateFrame("Frame", "FantasticFramesOptionsPanel")
panel.name = "Fantastic Frames"
panel:Hide() -- so showing it always fires OnShow, which fills in the controls

-- The controls sit on `content`, in a scroll frame: the page is taller than
-- the game's settings window (with a scroll bar where the game has the
-- template, the mouse wheel either way)
local CONTENT_WIDTH = 780
local okScroll, scroll = pcall(CreateFrame, "ScrollFrame", "FantasticFramesOptionsScroll", panel, "UIPanelScrollFrameTemplate")
if not okScroll then scroll = CreateFrame("ScrollFrame", "FantasticFramesOptionsScroll", panel) end
scroll:SetPoint("TOPLEFT", 0, -4)
scroll:SetPoint("BOTTOMRIGHT", -28, 4)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(CONTENT_WIDTH, 800)
scroll:SetScrollChild(content)
scroll:EnableMouseWheel(true)
scroll:SetScript("OnMouseWheel", function(self, delta)
	local range = ns.Plain(self:GetVerticalScrollRange()) or 0
	local now = ns.Plain(self:GetVerticalScroll()) or 0
	self:SetVerticalScroll(Logic.Clamp(now - delta * 50, 0, range))
end)

local refreshers = {}
local col = { x = 16, y = -16 } -- where the next control goes

local function Refresh()
	for _, fn in ipairs(refreshers) do fn() end
end
ns.RefreshOptions = function()
	if panel:IsShown() then Refresh() end
end

-- A setting changed: update the addon and the page
local function Changed()
	ns.Refresh()
	Refresh()
end

local function Column(x, y)
	col.x, col.y = x, y
end

local function Tooltip(frame, title, text)
	if not text then return end
	frame:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title, 1, 1, 1)
		GameTooltip:AddLine(text, nil, nil, nil, true)
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", GameTooltip_Hide)
end

local function Heading(text)
	col.y = col.y - 6
	local fs = content:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	fs:SetPoint("TOPLEFT", col.x, col.y)
	fs:SetText(text)
	col.y = col.y - 24
end

local function Note(text, width)
	local fs = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	fs:SetPoint("TOPLEFT", col.x + 4, col.y)
	fs:SetWidth(width or 340)
	fs:SetJustifyH("LEFT")
	fs:SetText(text)
	col.y = col.y - math.max(12, fs:GetStringHeight()) - 8
end

local function Check(label, tip, get, set)
	local cb = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
	cb:SetSize(24, 24)
	cb:SetPoint("TOPLEFT", col.x, col.y)
	local fs = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	fs:SetPoint("LEFT", cb, "RIGHT", 4, 1)
	fs:SetText(label)
	cb:SetScript("OnClick", function(self)
		set(self:GetChecked() and true or false)
		Changed()
	end)
	Tooltip(cb, label, tip)
	table.insert(refreshers, function() cb:SetChecked(get() and true or false) end)
	col.y = col.y - 24
end

-- A button showing the current choice; clicking moves to the next one
local function Cycle(label, tip, values, textFor, get, set)
	local fs = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	fs:SetPoint("TOPLEFT", col.x + 4, col.y - 4)
	fs:SetText(label)
	local b = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
	b:SetSize(150, 22)
	b:SetPoint("TOPLEFT", col.x + 190, col.y)
	b:SetScript("OnClick", function()
		set(Logic.NextChoice(values, get()))
		Changed()
	end)
	Tooltip(b, label, tip)
	table.insert(refreshers, function() b:SetText(textFor(get())) end)
	col.y = col.y - 26
end

local function Button(text, x, width, tip, onClick)
	local b = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
	b:SetSize(width, 22)
	b:SetPoint("TOPLEFT", x, col.y)
	b:SetText(text)
	b:SetScript("OnClick", function()
		onClick()
		Changed()
	end)
	Tooltip(b, text, tip)
	return b
end

local function Cap(s) return (s:gsub("^%l", string.upper)) end
local function db() return ns.db end

-- Left column -------------------------------------------------------------------------

local title = content:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText("Fantastic Frames")
Column(16, -50)
Note("Unit frames, minimap, chat and action bar in one look. Works with a controller (Gamepad UI) or keyboard and mouse.", 700)

Heading("Theme")
do
	local x = col.x
	for _, name in ipairs(ns.THEME_ORDER) do
		local theme = ns.THEMES[name]
		local b = Button(theme.label, x, 84, nil, function() ns.SetTheme(name) end)
		table.insert(refreshers, function()
			local current = db().theme == name
			b:SetText(current and ("|cffffd200" .. theme.label .. "|r") or theme.label)
			b:SetEnabled(not current)
		end)
		x = x + 88
	end
	col.y = col.y - 30
end

Heading("Action bar")
Cycle("Bar mode", "Auto: the crossbar when the Gamepad UI is on, the keyboard bar when it's off. A /reload updates which of the game's bars are hidden.",
	ns.MODES, function(v)
		if v == "auto" then return "Auto (" .. (ns.Mode() == "gamepad" and "controller" or "keyboard") .. ")" end
		return v == "gamepad" and "Controller" or "Keyboard"
	end,
	function() return db().mode end, function(v) db().mode = v end)
Cycle("Small sets", "How visible the sets you're not using are.", ns.INACTIVE_ALPHAS,
	function(v) return ("%d%% opacity"):format(v * 100 + 0.5) end,
	function() return db().inactiveAlpha end, function(v) db().inactiveAlpha = v end)
Cycle("Controller hints", "The Gamepad UI's list of what the shoulder buttons and sticks do (top left). Themed: the same list, in the theme; it changes as the game's does. Move it with Move frames.",
	ns.LEGENDS, function(v) return ({ themed = "Themed", game = "The game's", hidden = "Hidden" })[v] or v end,
	function() return db().legend end, function(v) db().legend = v end)
Cycle("Button glyphs", "The controller buttons drawn on the crossbar. Auto: the shapes or letters of the controller plugged in.",
	ns.PAD_GLYPHS, function(v)
		local names = { Shapes = "PlayStation", Letters = "Xbox", Reverse = "Nintendo" }
		if v == "auto" then return "Auto (" .. names[ns.PadStyle()] .. ")" end
		return names[v] or v
	end,
	function() return db().padGlyphs end, function(v) db().padGlyphs = v end)
Cycle("Menu bar (keyboard)", "The game's menu buttons and bags (with a controller, the Gamepad UI hides them). Themed: in a frame in the theme, above the experience bar; move it with Move frames. Hidden: gone (your key bindings still open everything). Bringing them back from hidden needs a /reload.",
	ns.MENU_BARS, function(v) return ({ themed = "Themed", game = "The game's", hidden = "Hidden" })[v] or v end,
	function() return db().menuBar end, function(v) db().menuBar = v end)
Check("Exit button (keyboard)", "Keyboard bar: a button to leave a flight path, a windrider or a vehicle, shown only while you're on one. Move it with Move frames.",
	function() return db().exitButton end, function(v) db().exitButton = v end)
Check("Shift / Ctrl / Alt use the small sets", "Keyboard bar: holding a modifier with your bar keys uses that set (bottom-left, bottom-right, right bars). This replaces other Shift / Ctrl / Alt bindings on those keys while the bar is shown.",
	function() return db().bindModifierSets end, function(v) db().bindModifierSets = v end)

Heading("Unit frames")
Cycle("Health colour", nil, ns.HEALTH_COLORS,
	function(v) return ({ theme = "Theme", class = "Class colour", gradient = "Green to red" })[v] or v end,
	function() return db().healthColor end, function(v) db().healthColor = v end)
Cycle("Health text", nil, ns.HEALTH_TEXTS,
	function(v) return ({ both = "18.4K · 88%", percent = "88%", current = "18.4K", missing = "-2.6K", none = "None" })[v] or v end,
	function() return db().healthText end, function(v) db().healthText = v end)
Cycle("Portrait", "Badge: your level in the theme's shape. Picture: the game's portrait. Model: a 3D model.",
	ns.PORTRAITS, Cap, function() return db().portrait end, function(v) db().portrait = v end)
for _, key in ipairs({ "player", "target", "focus" }) do
	Cycle(Cap(key) .. " frame", "Portrait: big, with picture or badge. Bar: compact.", ns.UNIT_SHAPES, Cap,
		function() return db().shape[key] end, function(v) db().shape[key] = v end)
end
Cycle("Party frames", "A column of bars, or a 2 x 2 grid.", ns.PARTY_SHAPES,
	function(v) return v == "grid" and "Grid" or "Bars" end,
	function() return db().shape.party end, function(v) db().shape.party = v end)

Heading("Bottom of the screen")
Check("Embellishments", "Each theme's extra art around the frames: circuit traces (Cyberpunk), brass pipes, cogs and an experience gauge (Steampunk), gold wings and gems (Fantasy), thin dividers (Simple).",
	function() return db().embellish end, function(v) db().embellish = v end)
Cycle("Background", "A band across the whole bottom of the screen, behind the chat, bars and minimap.", ns.BOTTOM_BGS,
	function(v) return ({ none = "None", theme = "Theme panel", fade = "Theme, fading up", dark = "Dark" })[v] or v end,
	function() return db().bottomBg end, function(v) db().bottomBg = v end)
Cycle("Background opacity", nil, ns.BOTTOM_ALPHAS,
	function(v) return ("%d%%"):format(v * 100 + 0.5) end,
	function() return db().bottomAlpha end, function(v) db().bottomAlpha = v end)

Heading("Size and position")
Cycle("Layout", "Wide: the chat and the experience bar at the screen's edges. Compact: everything centred, the chat beside the action bar and the bottom background only as wide as the block. Switching puts the chat and the experience bar back in the layout's place.",
	ns.LAYOUTS, function(v) return v == "compact" and "Compact (centred)" or "Wide (screen edges)" end,
	function() return db().layout end, function(v) ns.SetLayout(v) end)
Check("Buffs at the top right", "With the minimap at the bottom, your buffs and debuffs move into the empty top right corner. Move them with Move frames. Turning this off puts them back after a /reload.",
	function() return db().buffsTopRight end, function(v) db().buffsTopRight = v end)
Cycle("Scale", nil, ns.SCALES, function(v) return ("%d%%"):format(v * 100 + 0.5) end,
	function() return db().scale end, function(v) db().scale = v end)
local move = Button("Move frames", col.x, 130, "Shows a box for each frame: drag them, then click again (or close the options) to lock.",
	function() db().locked = not db().locked end)
table.insert(refreshers, function() move:SetText(db().locked and "Move frames" or "Lock frames") end)
Button("Reset positions", col.x + 136, 130, "Puts every frame back where it started.", function() db().positions = {} end)
col.y = col.y - 30

-- Right column ------------------------------------------------------------------------

local leftBottom = col.y
Column(420, -84)
Heading("Show")
local SHOW = {
	{ "player", "Player" }, { "target", "Target" }, { "tot", "Target of target" }, { "focus", "Focus" },
	{ "party", "Party" }, { "pet", "Pet" }, { "totems", "Totems (shamans)" }, { "petbar", "Pet action bar" },
	{ "stancebar", "Stance bar (keyboard)" }, { "castbar", "Cast bar" }, { "minimap", "Minimap at the bottom (/reload)" },
	{ "chat", "Chat in a frame (/reload to undo)" }, { "actionbar", "Action bar" }, { "xpbar", "Experience bar" },
	{ "buffs", "Frame around your buffs" }, { "tooltips", "Tooltips in the theme" },
	{ "heals", "Incoming heals on health bars" }, { "targetDebuffs", "Debuffs under the target" },
	{ "targetCast", "Target's cast bar" }, { "mana", "Druid mana in forms" },
	{ "feedback", "Hits and misses on portraits" }, { "classify", "Elite, rare and boss marks" }, { "pvp", "PvP badge on your frame" }, { "combat", "In-combat marker" },
}
for _, s in ipairs(SHOW) do
	Check(s[2], nil, function() return db().show[s[1]] end, function(v) db().show[s[1]] = v end)
end
Check("Names above heads in the theme's font", "Characters' names and guilds above their heads. The game reads this font once, as you log in: a change (or a theme switch) shows at your next login.",
	function() return db().worldNames end, function(v) db().worldNames = v end)

Heading("Hide the game's own")
Note("Bringing one back needs a /reload.")
local HIDE = {
	{ "player", "Player frame" }, { "target", "Target frame" }, { "focus", "Focus frame" }, { "party", "Party frames" },
	{ "castbar", "Cast bar" }, { "minimap", "Minimap frame" }, { "actionbar", "Action bars / crossbar" },
	{ "xpbar", "Experience bar" },
}
for _, s in ipairs(HIDE) do
	Check(s[2], nil, function() return db().hideBlizzard[s[1]] end, function(v) db().hideBlizzard[s[1]] = v end)
end
col.y = col.y - 6
Button("Reload UI", col.x, 120, "Reloads the interface, to apply hidden / shown game frames.", function() ReloadUI() end)
col.y = col.y - 30

-- The scrolling page is as tall as its longer column
content:SetHeight(-math.min(leftBottom, col.y) + 16)

panel:SetScript("OnShow", Refresh)

-- Closing the options locks the frames again
panel:SetScript("OnHide", function()
	if ns.db and not ns.db.locked then
		ns.db.locked = true
		ns.Refresh()
	end
end)

-- Listed under Options > AddOns. Opening the game's settings window from
-- addon code taints it, and closing it then trips the Gamepad UI's protected
-- calls (ADDON_ACTION_FORBIDDEN), so /ff never opens it: it opens the same
-- page in Fantastic Frames' own window. (Don't write fields onto the
-- category object either: that taints it too.)
if Settings and Settings.RegisterCanvasLayoutCategory then
	local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
	Settings.RegisterAddOnCategory(category)
elseif InterfaceOptions_AddCategory then
	InterfaceOptions_AddCategory(panel)
end

local window
local function MakeWindow()
	local ok, w = pcall(CreateFrame, "Frame", "FantasticFramesWindow", UIParent, "BasicFrameTemplateWithInset")
	if not ok then
		w = CreateFrame("Frame", "FantasticFramesWindow", UIParent)
		local bg = w:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(0.05, 0.05, 0.07, 0.95)
		local close = CreateFrame("Button", nil, w, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", 2, 2)
	end
	w:SetSize(830, 720) -- (the page, plus room for its scroll bar)
	w:SetPoint("CENTER")
	w:SetFrameStrata("DIALOG")
	w:SetToplevel(true)
	w:EnableMouse(true)
	w:SetMovable(true)
	w:SetClampedToScreen(true)
	w:RegisterForDrag("LeftButton")
	w:SetScript("OnDragStart", w.StartMoving)
	w:SetScript("OnDragStop", w.StopMovingOrSizing)
	local label = w:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	label:SetPoint("TOP", 0, -5)
	label:SetText("Fantastic Frames")
	w:SetScript("OnShow", function(self)
		panel:SetParent(self)
		panel:ClearAllPoints()
		panel:SetPoint("TOPLEFT", 8, -26)
		panel:SetPoint("BOTTOMRIGHT", -6, 8)
		-- Hide first: Show on a frame already shown doesn't fire OnShow, and
		-- OnShow is what fills in the buttons and checkboxes
		panel:Hide()
		panel:Show()
	end)
	w:SetScript("OnHide", function(self)
		if panel:GetParent() == self then
			panel:Hide()
			panel:SetParent(nil)
		end
	end)
	-- Not in UISpecialFrames (so Escape doesn't close it): that taints the
	-- Gamepad UI. The close button, or /ff again, closes it.
	w:Hide()
	return w
end

-- If the settings window shows the page while our window is open, the page
-- moves there: close the now empty window
panel:HookScript("OnShow", function()
	if window and window:IsShown() and panel:GetParent() ~= window then window:Hide() end
end)

function ns.OpenOptions()
	window = window or MakeWindow()
	if window:IsShown() then window:Hide() else window:Show() end
end

-- Key bindings (Bindings.xml)
function FantasticFrames_OpenOptions() ns.OpenOptions() end
function FantasticFrames_NextTheme() ns.NextTheme() end
