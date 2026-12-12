-- Fantastic Frames: saved settings, messages, the event and ticker hub,
-- secret-value helpers, combat deferral, the bar mode, and /ff.

local ADDON, ns = ...
local Logic = ns.Logic
ns.TITLE = "Fantastic Frames"

BINDING_HEADER_FANTASTICFRAMES = "Fantastic Frames"
BINDING_NAME_FANTASTICFRAMES_OPTIONS = "Open the options"
BINDING_NAME_FANTASTICFRAMES_NEXTTHEME = "Next theme"

-- Messages --------------------------------------------------------------------

local MAX_LOG = 150

local function AddLog(line)
	local db = FantasticFramesDB
	if not db then return end
	db.log = db.log or {}
	table.insert(db.log, date("%H:%M:%S ") .. line)
	while #db.log > MAX_LOG do table.remove(db.log, 1) end
end

-- Printed in chat and saved (readable after a /reload)
function ns.Print(msg, ...)
	if select("#", ...) > 0 then msg = msg:format(...) end
	print("|cffff66ccFantastic Frames:|r " .. msg)
	AddLog(msg)
end

-- Saved only, not printed
function ns.Log(msg, ...)
	if select("#", ...) > 0 then msg = msg:format(...) end
	AddLog("(log) " .. msg)
end

-- Secret values ----------------------------------------------------------------
-- Some calls return "secret" values on this client: testing, comparing or
-- doing sums with one errors. They can still go to SetText / SetValue.

ns.IsSecret = issecretvalue or function() return false end

-- v, or nil when it's secret
function ns.Plain(v)
	if ns.IsSecret(v) then return nil end
	return v
end

-- Whether v is a plain true value (a secret counts as no)
function ns.Yes(v)
	return not ns.IsSecret(v) and v and true or false
end

-- Calls fn(...) and returns its results, or nothing if it errors
function ns.Try(fn, ...)
	if type(fn) ~= "function" then return end
	local r = { pcall(fn, ...) }
	if r[1] then return unpack(r, 2) end
end

-- Settings and events ------------------------------------------------------------

local loadFns, loginFns, refreshFns, events, tickers = {}, {}, {}, {}, {}
local driver = CreateFrame("Frame")
driver:RegisterEvent("ADDON_LOADED")
driver:RegisterEvent("PLAYER_LOGIN")
driver:RegisterEvent("PLAYER_REGEN_ENABLED")

-- fn runs once the saved settings are ready
function ns.OnLoad(fn) table.insert(loadFns, fn) end

-- fn runs at login, after OnLoad (build frames here)
function ns.OnLogin(fn) table.insert(loginFns, fn) end

-- fn runs whenever a setting changes (ns.Refresh), and once after login
function ns.OnRefresh(fn) table.insert(refreshFns, fn) end

function ns.Refresh()
	if not ns.loggedIn then return end
	for _, fn in ipairs(refreshFns) do
		local ok, err = pcall(fn)
		if not ok then ns.Log("refresh error: %s", tostring(err)) end
	end
end

-- fn(...) on a game event, once the settings are loaded
function ns.On(event, fn)
	if not events[event] then
		events[event] = {}
		-- (an event this client doesn't have would stop the calling file loading)
		if not pcall(driver.RegisterEvent, driver, event) then ns.Log("no such event here: %s", event) end
	end
	table.insert(events[event], fn)
end

-- fn() every `interval` seconds, after login
function ns.Every(interval, fn)
	table.insert(tickers, { interval = interval, fn = fn, elapsed = 0 })
end

-- Combat: secure frames can't be moved, resized or reconfigured in combat.
-- ns.AfterCombat(key, fn) runs fn now, or once combat ends (latest per key).
local pending, pendingOrder = {}, {}
function ns.AfterCombat(key, fn)
	if not InCombatLockdown() then
		fn()
		return true
	end
	if not pending[key] then table.insert(pendingOrder, key) end
	pending[key] = fn
	return false
end

local function RunPending()
	local order = pendingOrder
	pendingOrder = {}
	for _, key in ipairs(order) do
		local fn = pending[key]
		pending[key] = nil
		if fn then
			local ok, err = pcall(fn)
			if not ok then ns.Log("after-combat %s: %s", key, tostring(err)) end
		end
	end
end

driver:SetScript("OnEvent", function(_, event, ...)
	if event == "ADDON_LOADED" then
		if ... ~= ADDON then return end
		FantasticFramesDB = Logic.FillDefaults(FantasticFramesDB or {}, ns.DEFAULTS)
		ns.db = FantasticFramesDB
		if not ns.THEMES[ns.db.theme] then ns.db.theme = "cyberpunk" end
		for _, fn in ipairs(loadFns) do fn() end
		return
	end
	if not ns.db then return end
	if event == "PLAYER_LOGIN" then
		for _, fn in ipairs(loginFns) do
			local ok, err = pcall(fn)
			if not ok then
				ns.Print("|cffff6666something failed to build:|r %s", tostring(err))
			end
		end
		ns.loggedIn = true
		ns.Refresh()
		return
	end
	if event == "PLAYER_REGEN_ENABLED" then RunPending() end
	for _, fn in ipairs(events[event] or {}) do
		local ok, err = pcall(fn, ...)
		if not ok then ns.Log("%s: %s", event, tostring(err)) end
	end
end)

driver:SetScript("OnUpdate", function(_, elapsed)
	if not ns.loggedIn then return end
	for _, t in ipairs(tickers) do
		t.elapsed = t.elapsed + elapsed
		if t.elapsed >= t.interval then
			t.elapsed = 0
			local ok, err = pcall(t.fn)
			if not ok and not t.failed then
				t.failed = true -- (logged once, not every tick)
				ns.Log("ticker: %s", tostring(err))
			end
		end
	end
end)

-- Bar mode ----------------------------------------------------------------------------

-- Whether the Gamepad UI's crossbar is there to mirror
function ns.GamepadAvailable()
	if not (_G.GamepadActionBarBindingUtil and _G.GamepadMainActionBarFrame) then return false end
	if C_GamePad and C_GamePad.IsEnabled then
		local on = ns.Try(C_GamePad.IsEnabled)
		if on ~= nil and not ns.IsSecret(on) then return on and true or false end
	end
	return GetCVar("GamePadEnable") == "1"
end

-- "gamepad" or "keyboard"
function ns.Mode()
	return Logic.ResolveMode(ns.db.mode, ns.GamepadAvailable())
end

-- Controller glyphs: the pad's style -------------------------------------------------

-- The style the game itself uses for the pad plugged in ("Shapes",
-- "Letters", "Reverse" or "Generic"), from what its own prompts use, else
-- from the active pad; nil without one
local detectedPad, padMethod = nil, "none"
local function DetectPadStyle()
	local manager = _G.InputDeviceIconSetManager
	if manager and manager.GetActiveInputDeviceIconSet then
		local ok, style = pcall(manager.GetActiveInputDeviceIconSet, manager)
		style = ok and ns.Plain(style)
		if style == "Shapes" or style == "Letters" or style == "Reverse" then return style, "game prompts" end
	end
	if C_GamePad and C_GamePad.GetActiveDeviceID and C_GamePad.GetDeviceMappedState then
		local id = ns.Plain(ns.Try(C_GamePad.GetActiveDeviceID))
		local state = id and ns.Try(C_GamePad.GetDeviceMappedState, id)
		if type(state) == "table" then
			local style = ns.Plain(state.labelStyle)
			if type(style) == "string" then return style, "pad" end
		end
	end
	return nil, "none"
end

-- The glyph style to draw: the setting, else the pad's (Logic.PadStyle)
function ns.PadStyle()
	return Logic.PadStyle(ns.db and ns.db.padGlyphs, detectedPad)
end

function ns.PadStyleStatus()
	return ("button glyphs: %s (setting %s, pad says %s, from %s)"):format(ns.PadStyle(),
		tostring(ns.db.padGlyphs), tostring(detectedPad), padMethod)
end

local function WatchPad()
	local before = ns.PadStyle()
	detectedPad, padMethod = DetectPadStyle()
	if ns.PadStyle() ~= before and ns.Skin then ns.Skin.RestyleGlyphs() end
end
ns.OnLogin(WatchPad)
ns.Every(1, WatchPad)
-- (the setting changed: every glyph to the new style)
ns.OnRefresh(function() if ns.Skin then ns.Skin.RestyleGlyphs() end end)

-- Themes -------------------------------------------------------------------------------

-- Said once per session, on the first theme switch that needs it
local toldWorldNames
local function TellWorldNames()
	if toldWorldNames or not (ns.Skin and ns.Skin.WorldNamesStale and ns.Skin.WorldNamesStale()) then return end
	toldWorldNames = true
	ns.Print("the names above characters' heads change to this theme's font at your next login.")
end

function ns.SetTheme(name)
	if not ns.THEMES[name] then return false end
	ns.db.theme = name
	ns.Refresh()
	if ns.RefreshOptions then ns.RefreshOptions() end
	TellWorldNames()
	return true
end

-- wide | compact. The frames the layout places (chat, experience bar) go
-- back to its default spots, even if you'd dragged them.
function ns.SetLayout(layout)
	if not Logic.Contains(ns.LAYOUTS, layout) then return false end
	ns.db.layout = layout
	for name in pairs(ns.Layout.COMPACT) do ns.db.positions[name] = nil end
	ns.Refresh()
	if ns.RefreshOptions then ns.RefreshOptions() end
	return true
end

function ns.NextTheme()
	ns.SetTheme(Logic.NextChoice(ns.THEME_ORDER, ns.db.theme))
	ns.Print("theme: %s.", ns.Theme().label)
end

-- /ff ------------------------------------------------------------------------------

local HELP = {
	"/ff - options",
	"/ff theme cyberpunk | steampunk | fantasy | simple | next",
	"/ff mode auto | gamepad | keyboard - which action bar to draw",
	"/ff layout wide | compact - chat and experience bar at the screen's edges, or everything centred",
	"/ff move, /ff lock - drag the frames, then lock them",
	"/ff scale 80-140 - size of everything",
	"/ff resetpos - frames back to where they started",
	"/ff blizzard - bring back the game's own frames (then /reload)",
	"/ff status - what the addon can see (for bug reports)",
	"/ff reset - default settings",
}

SLASH_FANTASTICFRAMES1 = "/ff"
SLASH_FANTASTICFRAMES2 = "/fantasticframes"
SlashCmdList.FANTASTICFRAMES = function(msg)
	local db = ns.db
	if not db then return end
	local cmd, arg = Logic.ParseCommand(msg)
	if cmd == "" or cmd == "options" or cmd == "config" then
		if ns.OpenOptions then ns.OpenOptions() end
		return
	elseif cmd == "theme" then
		if arg == "next" or arg == "" then
			ns.NextTheme()
		elseif not ns.SetTheme(arg) then
			ns.Print("themes: cyberpunk, steampunk, fantasy, simple.")
		else
			ns.Print("theme: %s.", ns.Theme().label)
		end
		return
	elseif cmd == "mode" and Logic.Contains(ns.MODES, arg) then
		db.mode = arg
		ns.Print("bar mode: %s (now %s). /reload to update which of the game's bars are hidden.", arg, ns.Mode())
	elseif cmd == "move" or cmd == "unlock" then
		db.locked = false
		ns.Print("drag the boxes to move the frames, then type /ff lock.")
	elseif cmd == "lock" then
		db.locked = true
	elseif cmd == "layout" then
		if not ns.SetLayout(arg) then
			ns.Print("layouts: wide (screen edges), compact (centred).")
		else
			ns.Print("layout: %s.", arg)
		end
		return
	elseif cmd == "scale" and tonumber(arg) then
		db.scale = Logic.Clamp(tonumber(arg), 50, 200) / 100
		ns.Print("scale %d%%.", db.scale * 100 + 0.5)
	elseif cmd == "resetpos" then
		db.positions = {}
		ns.Print("frames moved back.")
	elseif cmd == "blizzard" then
		for k in pairs(db.hideBlizzard) do db.hideBlizzard[k] = false end
		ns.Print("the game's own frames come back after a |cffffff00/reload|r. Turn them off again in /ff.")
	elseif cmd == "status" or cmd == "debug" then
		if ns.Status then ns.Status() end
		return
	elseif cmd == "borrow" and (arg == "stay" or arg == "move") then
		-- (a test: leave the game's target frame where the game puts it)
		db.borrowStay = arg == "stay" or nil
		ns.Print("the game's target frame: %s. |cffffff00/reload|r to apply.",
			arg == "stay" and "left where the game puts it" or "moved under ours")
		return
	elseif cmd == "dump" then
		if ns.Crossbar and ns.Crossbar.Dump then ns.Crossbar.Dump(arg) end
		return
	elseif cmd == "reset" then
		FantasticFramesDB = Logic.FillDefaults({ log = db.log }, ns.DEFAULTS)
		ns.db = FantasticFramesDB
		ns.Print("settings reset. /reload to bring back hidden frames' defaults.")
	else
		for _, line in ipairs(HELP) do print(line) end
		return
	end
	ns.Refresh()
	if ns.RefreshOptions then ns.RefreshOptions() end
end
