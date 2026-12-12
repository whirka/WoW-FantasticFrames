-- Smoke test: every file in the TOC loads, in order, against stand-ins for the
-- game's API; login builds every frame; refreshes, ticks, events, theme
-- switches, both bar modes and the commands all run without an error.
-- It doesn't test game behaviour: that's for the game.

local function readToc()
	local files = {}
	for line in io.lines("FantasticFrames.toc") do
		line = line:gsub("%s+$", "")
		if line ~= "" and not line:find("^#") then table.insert(files, line) end
	end
	return files
end

-- A frame (or texture, line, font string...) that accepts any method call
local function Stub(name)
	local handlers, state, attrs = {}, { alpha = 1 }, {}
	local self
	self = setmetatable({ ffStubName = name }, {
		__index = function(_, key)
			if not key:find("^%u") then return nil end -- (fields: only methods are stubbed)
			if key:find("^Create") then return function() return Stub() end end
			if key:find("Height$") or key:find("Width$") then return function() return 10 end end
			if key == "SetScript" then return function(_, event, fn) handlers[event] = fn end end
			if key == "GetScript" then return function(_, event) return handlers[event] end end
			if key == "SetText" then return function(_, t) state.text = t end end
			if key == "GetText" then return function() return state.text end end
			if key == "Show" then return function() state.shown = true end end
			if key == "Hide" then return function() state.shown = false end end
			if key == "SetShown" then return function(_, v) state.shown = v and true or false end end
			if key == "IsShown" or key == "IsVisible" then return function() return state.shown ~= false end end
			if key == "SetAlpha" then return function(_, a) state.alpha = a end end
			if key == "GetAlpha" then return function() return state.alpha end end
			if key == "SetAttribute" then return function(_, k, v) attrs[k] = v end end
			if key == "GetAttribute" then return function(_, k) return attrs[k] end end
			if key == "GetFrameLevel" then return function() return 1 end end
			if key == "GetNumPoints" then return function() return 0 end end
			if key == "GetZoomLevels" then return function() return 5 end end
			if key == "GetZoom" then return function() return 0 end end
			if key == "GetStatusBarTexture" then return function() return Stub() end end
			if key == "GetName" then return function() return name or "stub" end end
			return function() return nil end
		end,
	})
	return self
end

-- A texture or font string at a place on the screen
local function Region(kind, top, left, size, text)
	local r = Stub()
	rawset(r, "GetObjectType", function() return kind end)
	rawset(r, "GetTop", function() return top end)
	rawset(r, "GetBottom", function() return top - size end)
	rawset(r, "GetLeft", function() return left end)
	rawset(r, "GetRight", function() return left + size end)
	rawset(r, "GetWidth", function() return size end)
	rawset(r, "GetHeight", function() return size end)
	rawset(r, "GetText", function() return text end)
	return r
end

-- A frame whose regions and children are given
local function Holder(name, regions, children)
	local f = Stub(name)
	rawset(f, "GetRegions", function() return unpack(regions or {}) end)
	rawset(f, "GetChildren", function() return unpack(children or {}) end)
	return f
end

describe("loading the addon", function()
	local env, frames, printed, bindings, drivers

	before_each(function()
		frames, printed, bindings, drivers = {}, {}, {}, {}
		local padKeys = { "PADDUP", "PADDRIGHT", "PADDDOWN", "PADDLEFT", "PAD4", "PAD2", "PAD1", "PAD3" }
		local barKeys = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=" }
		env = setmetatable({
			CreateFrame = function(_, name)
				local f = Stub(name)
				table.insert(frames, f)
				if name then env[name] = f end
				return f
			end,
			UIParent = Stub("UIParent"), GameTooltip = Stub(), Minimap = Stub("Minimap"),
			ChatFrame1 = Stub("ChatFrame1"), PlayerFrame = Stub("PlayerFrame"), TargetFrame = Stub("TargetFrame"),
			MinimapCluster = Stub("MinimapCluster"),
			SlashCmdList = {},
			STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF",
			RAID_CLASS_COLORS = { DRUID = { r = 1, g = 0.49, b = 0.04 } },
			PowerBarColor = { RAGE = { r = 1, g = 0, b = 0 } },
			GetTime = function() return 100 end,
			date = function() return "00:00:00 " end,
			print = function(...) table.insert(printed, table.concat({ ... }, " ")) end,
			wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
			InCombatLockdown = function() return false end,
			GetCVar = function() return "0" end,
			ReloadUI = function() end,

			-- Bindings and secure helpers
			GetBindingKey = function(action)
				local n = tonumber(action:match("GAMEPADACTIONBUTTON(%d+)"))
				if n then return padKeys[n] end
				n = tonumber(action:match("^ACTIONBUTTON(%d+)"))
				if n then return barKeys[n] end
			end,
			SetOverrideBindingClick = function(_, _, key, target) bindings[key] = target end,
			ClearOverrideBindings = function() for k in pairs(bindings) do bindings[k] = nil end end,
			SecureHandlerWrapScript = function() end,
			RegisterStateDriver = function(_, kind, driver) drivers[kind] = driver end,
			UnregisterStateDriver = function() end,
			RegisterUnitWatch = function() end,
			UnregisterUnitWatch = function() end,
			GameTooltip_Hide = function() end,
			GameTooltip_SetDefaultAnchor = function() end,
			CooldownFrame_Set = function() end,
			SetPortraitTexture = function() end,
			GetMinimapZoneText = function() return "The Barrens" end,

			-- You: a level 60 druid, targeting a level 61 elite casting
			UnitExists = function() return true end,
			UnitName = function(unit) return unit == "player" and "Whirka" or "Ragehoof Brute" end,
			UnitClass = function() return "Druid", "DRUID" end,
			UnitLevel = function(unit) return unit == "target" and 61 or 60 end,
			UnitClassification = function(unit) return unit == "target" and "elite" or "normal" end,
			UnitIsPlayer = function(unit) return unit ~= "target" end,
			UnitCanAttack = function(_, unit) return unit == "target" end,
			UnitIsTapDenied = function() return false end,
			UnitIsConnected = function() return true end,
			UnitIsDeadOrGhost = function() return false end,
			UnitGroupRolesAssigned = function() return "HEALER" end,
			UnitHealth = function() return 18420 end,
			UnitHealthMax = function() return 21000 end,
			UnitPower = function() return 72 end,
			UnitPowerMax = function() return 100 end,
			UnitPowerType = function() return 0, "MANA" end,
			UnitCastingInfo = function(unit)
				if unit == "target" then return "Ground Stomp", "", 1, 99000, 100800 end
				if unit == "player" then return "Starfire", "", 1, 99000, 101000 end
			end,
			UnitChannelInfo = function() end,
			UnitXP = function() return 580 end,
			UnitXPMax = function() return 1000 end,
			GetXPExhaustion = function() return 200 end,
			C_UnitAuras = {
				GetAuraDataByIndex = function(_, i)
					if i == 1 then return { name = "Moonfire", expirationTime = 112 } end
				end,
			},

			-- Actions
			HasAction = function(slot) return slot % 3 ~= 0 end,
			GetActionTexture = function() return 136096 end,
			GetActionCooldown = function() return 0, 0, 1 end,
			GetActionCount = function() return 0 end,
			IsUsableAction = function() return true, false end,
			IsActionInRange = function() return true end,
			IsConsumableAction = function() return false end,
			GetActionBarPage = function() return 1 end,
			GetBonusBarOffset = function() return 0 end,
		}, { __index = _G })
		env._G = env
	end)

	-- The Gamepad UI's crossbar, for the controller mode
	local function addGamepad()
		env.GamepadMainActionBarFrame = Stub("GamepadMainActionBarFrame")
		rawset(env.GamepadMainActionBarFrame, "PageUnit", { GetCurrentPage = function() return 1 end })
		-- the button legend: two lines, an L1 icon beside the first
		local l1 = Region("Texture", 500, 10, 16)
		rawset(l1, "GetAtlas", function() return "Gamepad_Ltr_LShoulder_64" end)
		env.GamepadPersistentInputLegend = Holder("GamepadPersistentInputLegend", {
			Region("FontString", 470, 30, 14, "Auto-Run"),
			l1,
			Region("FontString", 500, 30, 14, "(Tap/Hold) Friendly Targeting"),
			Region("Texture", 600, 0, 200), -- (its background art: too big to be an icon)
		})
		env.GamepadActionBarBindingUtil = {
			GetGamepadStorageSlotIndexFromPageAndPageUnitSlotID = function(page, unitSlot) return page * 100 + unitSlot end,
			IsBindablePageUnitSlotID = function(unitSlot) return not (unitSlot == 6 or unitSlot == 7 or unitSlot == 8) end,
		}
		env.C_GamePad = {
			IsEnabled = function() return true end,
			ButtonIndexToConfigName = function(i)
				return ({ [8] = "PADLSHOULDER", [9] = "PADRSHOULDER", [10] = "PADLTRIGGER", [11] = "PADRTRIGGER" })[i]
			end,
			GetActiveDeviceID = function() return 1 end,
			GetDeviceMappedState = function()
				return { labelStyle = env.padLabel, buttons = { [9] = env.l1held or false, [10] = false, [11] = env.l2held or false, [12] = false } }
			end,
		}
	end

	local function fire(event, ...)
		for _, f in ipairs(frames) do
			local onEvent = f:GetScript("OnEvent")
			if onEvent then onEvent(f, event, ...) end
		end
	end

	local function tick(seconds)
		for _, f in ipairs(frames) do
			local onUpdate = f:GetScript("OnUpdate")
			if onUpdate then onUpdate(f, seconds) end
		end
	end

	local function loadAll()
		local ns = {}
		for _, file in ipairs(readToc()) do
			local chunk = assert(loadfile(file))
			setfenv(chunk, env)
			chunk("FantasticFrames", ns)
		end
		fire("ADDON_LOADED", "FantasticFrames")
		fire("PLAYER_LOGIN")
		fire("PLAYER_ENTERING_WORLD")
		return ns
	end

	local function noErrors()
		for _, line in ipairs(printed) do
			assert.is_nil(line:find("failed"), line)
		end
		for _, line in ipairs(env.FantasticFramesDB.log or {}) do
			assert.is_nil(line:find("error"), line)
			assert.is_nil(line:find("ticker"), line)
		end
	end

	it("loads every file, fills in the settings and builds without an error", function()
		local ns = loadAll()
		assert.is_table(env.FantasticFramesDB)
		assert.equals("cyberpunk", env.FantasticFramesDB.theme)
		assert.is_function(ns.OpenOptions)
		assert.is_function(env.GetMinimapShape)
		tick(0.3)
		noErrors()
	end)

	it("draws the unit frames", function()
		loadAll()
		tick(0.3)
		local target = env.FantasticFramesTarget
		assert.equals("RAGEHOOF BRUTE", target.name:GetText())
		assert.equals("18.4K · 88%", target.healthText:GetText())
		-- (elite: the frame's mark says it, not the info text)
		assert.equals("", target.info:GetText())
		assert.is_true(target.marks.elite.frame:IsShown())
		assert.is_nil(target.marks.rare)
		assert.truthy(target.extraRight:GetText():find("Moonfire"))
		assert.is_true(target.castbar:IsShown()) -- (its cast: a bar above the frame)
		assert.equals("Ground Stomp", target.castbar.label:GetText())
		assert.equals("STARFIRE", env.FantasticFramesCastBar.label:GetText())
		noErrors()
	end)

	it("sets the font for names above heads as it loads, and says when a theme switch needs a login", function()
		local ns = loadAll()
		assert.truthy(env.UNIT_NAME_FONT:find("Rajdhani"))
		assert.is_false(ns.Skin.WorldNamesStale())
		env.SlashCmdList.FANTASTICFRAMES("theme fantasy")
		assert.is_true(ns.Skin.WorldNamesStale())
		local told = 0
		for _, line in ipairs(printed) do
			if line:find("next login") then told = told + 1 end
		end
		assert.equals(1, told)
		noErrors()
	end)

	it("switches between all four themes and back", function()
		local ns = loadAll()
		for _, name in ipairs(ns.THEME_ORDER) do
			env.SlashCmdList.FANTASTICFRAMES("theme " .. name)
			assert.equals(name, env.FantasticFramesDB.theme)
			tick(0.3)
		end
		env.SlashCmdList.FANTASTICFRAMES("theme next")
		assert.equals("cyberpunk", env.FantasticFramesDB.theme)
		env.SlashCmdList.FANTASTICFRAMES("theme nonsense")
		assert.equals("cyberpunk", env.FantasticFramesDB.theme)
		noErrors()
	end)

	it("runs the keyboard bar, binding the bar keys with modifiers", function()
		local ns = loadAll()
		assert.equals("keyboard", ns.Mode())
		assert.truthy(drivers.page and drivers.page:find("mod:shift"))
		assert.equals("FantasticFramesKeyButton1", bindings["1"])
		assert.equals("FantasticFramesKeyButton1", bindings["SHIFT-1"])
		assert.equals("FantasticFramesKeyButton12", bindings["ALT-="])
		-- the state driver moving to the Shift set
		local header = env.FantasticFramesKeyBar
		header.OnPage(header, "shift")
		tick(0.3)
		assert.equals("s1", env.FantasticFramesKeyButton1.hotkey:GetText())
		env.FantasticFramesDB.bindModifierSets = false
		ns.Refresh()
		assert.is_nil(bindings["SHIFT-1"])
		assert.equals("FantasticFramesKeyButton1", bindings["1"])
		noErrors()
	end)

	it("puts a dragged spell in a slot and picks one up, out of combat only", function()
		local placed, picked, cursor, combat = {}, {}, nil, false
		env.GetCursorInfo = function() return cursor end
		env.PlaceAction = function(slot) table.insert(placed, slot) end
		env.PickupAction = function(slot) table.insert(picked, slot) end
		env.HasAction = function() return true end
		env.InCombatLockdown = function() return combat end
		env.GetCVarBool = function() return false end
		loadAll()
		tick(0.3)
		local b = env.FantasticFramesKeyButton3
		local slot = b.ffAction
		assert.truthy(slot)
		cursor = "spell"
		b:GetScript("OnReceiveDrag")(b)
		assert.same({ slot }, placed)
		b:GetScript("OnDragStart")(b)
		assert.same({ slot }, picked)
		combat = true
		b:GetScript("OnReceiveDrag")(b)
		assert.equals(1, #placed)
		noErrors()
	end)

	it("runs the crossbar, following the triggers, and fades out the game's", function()
		addGamepad()
		local ns = loadAll()
		assert.equals("gamepad", ns.Mode())
		assert.is_nil(next(bindings)) -- (the keyboard bar binds nothing)
		tick(0.3)
		assert.equals(0, env.GamepadMainActionBarFrame:GetAlpha())
		assert.truthy(ns.Crossbar.Status():find("layer Base"))
		env.l2held = true
		tick(0.05)
		assert.truthy(ns.Crossbar.Status():find("layer L2"))
		env.l2held = false
		tick(0.05)
		assert.truthy(ns.Crossbar.Status():find("layer Base"))
		-- L1 + L2: the game's shapeshift wheel (its own frame); both crossbars stay as they are
		env.l1held, env.l2held = true, true
		tick(0.05)
		assert.equals(0, env.GamepadMainActionBarFrame:GetAlpha())
		assert.equals(1, env.FantasticFramesCrossbar:GetAlpha())
		env.l1held, env.l2held = false, false
		tick(0.05)
		assert.equals(0, env.GamepadMainActionBarFrame:GetAlpha())
		assert.equals(1, env.FantasticFramesCrossbar:GetAlpha())
		-- a form: the set whose game buttons hold the form's slots swaps to them
		assert.truthy(ns.Crossbar.Status():find("no form"))
		env.GetBonusBarOffset = function() return 1 end
		assert.truthy(ns.Crossbar.Status():find("R2 assumed"))
		-- the game's buttons, read if the stance bar isn't there
		local button = { action = 266 }
		env.GamepadMainActionBarFramePageUnitLeftCenteredAnchorLeftBar = {
			GetChildren = function() return button end,
		}
		function button.GetChildren() end
		assert.truthy(ns.Crossbar.Status():find("swaps L2"))
		-- the stance bar, moved under a set's anchor while a form is up
		local anchor = { GetName = function() return "GamepadMainActionBarFramePageUnitBottomCenteredAnchor" end }
		env.GamepadMainActionBarFramePageUnitTopCenteredAnchorStanceBar = {
			isOverrideBarActive = true, GetParent = function() return anchor end,
		}
		assert.truthy(ns.Crossbar.Status():find("swaps L2%+R2"))
		env.GetBonusBarOffset = function() return 0 end
		-- the button legend: read top to bottom, ours shown and the game's faded
		local lines = ns.Legend.Read(env.GamepadPersistentInputLegend)
		assert.equals(2, #lines)
		assert.equals("(Tap/Hold) Friendly Targeting", lines[1].text)
		assert.equals("Gamepad_Ltr_LShoulder_64", lines[1].icons[1].atlas)
		assert.equals(0, #lines[2].icons)
		assert.is_true(env.FantasticFramesLegend:IsShown())
		assert.equals(0, env.GamepadPersistentInputLegend:GetAlpha())
		assert.truthy(ns.Legend.Status():find("2 lines"))
		env.FantasticFramesDB.legend = "game"
		ns.Refresh()
		assert.equals(1, env.GamepadPersistentInputLegend:GetAlpha())
		assert.is_false(env.FantasticFramesLegend:IsShown())
		env.FantasticFramesDB.legend = "hidden"
		ns.Refresh()
		assert.equals(0, env.GamepadPersistentInputLegend:GetAlpha())
		noErrors()
	end)

	it("draws every bottom background in every theme", function()
		local ns = loadAll()
		for _, style in ipairs(ns.BOTTOM_BGS) do
			env.FantasticFramesDB.bottomBg = style
			for _, name in ipairs(ns.THEME_ORDER) do
				env.SlashCmdList.FANTASTICFRAMES("theme " .. name)
				tick(0.05)
			end
			assert.equals(style ~= "none", env.FantasticFramesBottom:IsShown())
		end
		noErrors()
	end)

	it("puts other addons' minimap buttons back at their angle around our minimap", function()
		local placed = {}
		local lib = {
			GetButtonList = function() return { "TomTom", "Questie" } end,
			GetMinimapButton = function(_, name)
				return name == "TomTom" and { db = { minimapPos = 90 } } or { minimapPos = 200 }
			end,
			SetButtonToPosition = function(_, _, pos) placed[#placed + 1] = pos end,
		}
		env.LibStub = function(major) if major == "LibDBIcon-1.0" then return lib end end
		local ns = loadAll()
		tick(1.1)
		assert.same({ 90, 200 }, placed)
		tick(1.1) -- (nothing changed: not placed again)
		assert.equals(2, #placed)
		env.SlashCmdList.FANTASTICFRAMES("theme steampunk") -- (round now: placed again)
		assert.equals(4, #placed)
		assert.truthy(ns)
		noErrors()
	end)

	it("shows the stance bar in keyboard mode, totems while some are down, and a pet frame", function()
		env.GetNumShapeshiftForms = function() return 2 end
		env.GetShapeshiftFormInfo = function(i) return 132115, i == 1, true, 768 + i end
		env.GetSpellInfo = function(id) return "Form " .. id end
		local totemUp = false
		env.GetTotemInfo = function(i) if totemUp and i == 1 then return true, "Searing Totem", 0, 60, 135825 end end
		env.GetTime = function() return 10 end
		local ns = loadAll()
		assert.truthy(ns.Units.Frame("Pet"))
		env.SlashCmdList.FANTASTICFRAMES("mode keyboard")
		tick(0.3)
		assert.is_true(env.FantasticFramesStanceBar:IsShown())
		assert.equals("Form 769", env.FantasticFramesStanceButton1:GetAttribute("spell"))
		assert.is_false(env.FantasticFramesStanceButton3:IsShown())
		assert.is_false(env.FantasticFramesTotems:IsShown())
		totemUp = true
		tick(0.3)
		assert.is_true(env.FantasticFramesTotems:IsShown())
		env.SlashCmdList.FANTASTICFRAMES("mode gamepad")
		tick(0.3)
		assert.is_false(env.FantasticFramesStanceBar:IsShown())
		assert.truthy(ns.ClassBars.Status():find("2 stances"))
		noErrors()
	end)

	it("shows combo points on the target frame, only while you have some", function()
		local ns = loadAll()
		local target = ns.Units.Frame("Target")
		local combo = 0
		env.GetComboPoints = function() return combo end
		target:Show()
		tick(0.2)
		assert.is_false(target.combo:IsShown())
		combo = 3
		for _, name in ipairs(ns.THEME_ORDER) do
			env.SlashCmdList.FANTASTICFRAMES("theme " .. name)
			tick(0.2)
			assert.is_true(target.combo:IsShown())
		end
		noErrors()
	end)

	it("sweeps the slots holding the spell being cast, over its cast time", function()
		env.GetActionInfo = function(slot) return "spell", slot == 1 and 2912 or 5176 end
		local casting = true
		env.UnitCastingInfo = function(unit)
			if unit == "player" and casting then return "Starfire", "", 1, 99000, 101000, false, "g", false, 2912 end
		end
		local ns = loadAll()
		tick(0.3)
		local function Swept()
			local on, off = 0, 0
			for btn in pairs(ns.Slots.all) do
				if btn.cast:IsShown() then on = on + 1 else off = off + 1 end
			end
			return on, off
		end
		fire("UNIT_SPELLCAST_START", "player", "g", 2912)
		local on, off = Swept()
		assert.is_true(on > 0 and off > 0)
		casting = false
		fire("UNIT_SPELLCAST_STOP", "player", "g", 2912)
		on = Swept()
		assert.equals(0, on)
		assert.truthy(ns.Slots.Status():find("cooldowns"))
		noErrors()
	end)

	it("borrows the game's target frame for its debuffs, faded but for them", function()
		local debuff = Region("Frame", 500, 600, 20)
		rawset(debuff, "Border", Stub())
		rawset(debuff, "Icon", Stub())
		debuff:Show()
		local buff = Region("Frame", 500, 630, 20)
		rawset(buff, "Icon", Stub())
		rawset(buff, "Stealable", Stub())
		local art = Stub()
		local tf = Holder("TargetFrame", { art }, { debuff, buff })
		rawset(tf, "GetLeft", function() return 595 end)
		rawset(tf, "GetBottom", function() return 500 end)
		env.TargetFrame = tf
		env.TargetFrameToT = Stub("TargetFrameToT")
		local ns = loadAll()
		tick(0.2)
		assert.is_false(ns.Blizzard.IsHidden("TargetFrame"))
		assert.is_false(ns.Blizzard.IsHidden("TargetFrameToT")) -- (moving it breaks the game's debuffs)
		assert.equals(1, debuff:GetAlpha())
		assert.equals(0, buff:GetAlpha())
		assert.equals(0, art:GetAlpha())
		assert.truthy(ns.Blizzard.TargetStatus():find("1 shown", 1, true))
		noErrors()
	end)

	it("finds the game's debuff icons in an aura holder deep in its target frame", function()
		local debuff = Region("Frame", 500, 600, 20)
		rawset(debuff, "Border", Stub())
		rawset(debuff, "Icon", Stub())
		debuff:Show()
		local holder = Holder("Auras", {}, { debuff })
		local name = Stub()
		local contextual = Holder("Contextual", {}, { holder })
		rawset(contextual, "Auras", holder)
		local content = Holder("Content", {}, { contextual, name })
		local portrait = Stub()
		local tf = Holder("TargetFrame", {}, { portrait, content })
		rawset(tf, "GetLeft", function() return 595 end)
		rawset(tf, "GetBottom", function() return 500 end)
		env.TargetFrame = tf
		local ns = loadAll()
		tick(0.2)
		assert.equals(1, content:GetAlpha())
		assert.equals(1, contextual:GetAlpha())
		assert.equals(1, holder:GetAlpha())
		assert.equals(1, debuff:GetAlpha())
		assert.equals(0, name:GetAlpha())
		assert.equals(0, portrait:GetAlpha())
		assert.truthy(ns.Blizzard.TargetStatus():find("1 shown (aura holder found)", 1, true))
		noErrors()
	end)

	it("shows the level on the player and target frames, in either shape", function()
		local ns = loadAll()
		local player, target = ns.Units.Frame("Player"), ns.Units.Frame("Target")
		player:Show()
		target:Show()
		tick(0.2)
		assert.equals("60", player.portrait.level:GetText())
		assert.equals("61", target.portrait.level:GetText())
		env.FantasticFramesDB.shape.player = "bar"
		env.FantasticFramesDB.shape.target = "bar"
		ns.Refresh()
		tick(0.2)
		assert.truthy(player.info:GetText():find("^60 · "))
		assert.truthy(target.info:GetText():find("|cffffd10061|r · ", 1, true)) -- (in its difficulty colour)
		noErrors()
	end)

	it("colours the badge by difficulty, with a skull for a boss, and marks it in every theme", function()
		local level, class = 61, "elite"
		env.UnitLevel = function(unit) return unit == "target" and level or 60 end
		env.UnitClassification = function(unit) return unit == "target" and class or "normal" end
		local ns = loadAll()
		local target = ns.Units.Frame("Target")
		target:Show()
		tick(0.2)
		assert.is_false(target.portrait.skull:IsShown())
		assert.equals("61", target.portrait.level:GetText())
		level, class = -1, "worldboss"
		tick(0.2)
		assert.is_true(target.portrait.skull:IsShown())
		assert.is_false(target.portrait.level:IsShown())
		assert.is_true(target.marks.boss.frame:IsShown())
		assert.is_false(target.marks.elite.frame:IsShown())
		for _, theme in ipairs({ "steampunk", "fantasy", "simple" }) do
			env.FantasticFramesDB.theme = theme
			ns.Refresh()
			tick(0.2)
		end
		env.FantasticFramesDB.shape.target = "bar"
		ns.Refresh()
		tick(0.2)
		assert.truthy(target.info:GetText():find("|cffff2020??|r", 1, true))
		env.FantasticFramesDB.show.classify = false
		tick(0.2)
		assert.is_false(target.marks.boss.frame:IsShown())
		noErrors()
	end)

	it("shows a PvP badge on your frame while you're flagged, in every theme", function()
		local flagged = false
		env.UnitIsPVP = function(unit) return unit == "player" and flagged end
		env.UnitIsPVPFreeForAll = function() return false end
		local ns = loadAll()
		local player = ns.Units.Frame("Player")
		player:Show()
		tick(0.2)
		assert.is_false(player.pvp:IsShown())
		flagged = true
		for _, theme in ipairs({ "cyberpunk", "steampunk", "fantasy", "simple" }) do
			env.FantasticFramesDB.theme = theme
			ns.Refresh()
			tick(0.2)
			assert.is_true(player.pvp:IsShown())
		end
		env.FantasticFramesDB.shape.player = "bar"
		ns.Refresh()
		tick(0.2)
		assert.is_true(player.pvp:IsShown())
		env.FantasticFramesDB.show.pvp = false
		tick(0.2)
		assert.is_false(player.pvp:IsShown())
		noErrors()
	end)

	it("marks the player and target frames while they're in combat, in every theme", function()
		local fighting = {}
		env.UnitAffectingCombat = function(unit) return fighting[unit] or false end
		local ns = loadAll()
		local player, target = ns.Units.Frame("Player"), ns.Units.Frame("Target")
		player:Show()
		target:Show()
		tick(0.2)
		assert.is_false(player.combat:IsShown())
		assert.is_false(target.combat:IsShown())
		fighting.target = true
		tick(0.2)
		assert.is_false(player.combat:IsShown())
		assert.is_true(target.combat:IsShown())
		assert.is_true(target.combat.edge:IsShown())
		fighting.player = true
		for _, theme in ipairs({ "cyberpunk", "steampunk", "fantasy", "simple" }) do
			env.FantasticFramesDB.theme = theme
			ns.Refresh()
			tick(0.2)
			assert.is_true(player.combat:IsShown())
			player.combat:GetScript("OnUpdate")(player.combat, 0.05)
		end
		env.FantasticFramesDB.shape.player = "bar"
		ns.Refresh()
		tick(0.2)
		assert.is_true(player.combat:IsShown())
		env.FantasticFramesDB.show.combat = false
		tick(0.2)
		assert.is_false(player.combat:IsShown())
		assert.is_false(target.combat.edge:IsShown())
		noErrors()
	end)

	it("shows misses and hits over the portraits, and fades them", function()
		local ns = loadAll()
		local player, target = ns.Units.Frame("Player"), ns.Units.Frame("Target")
		player:Show()
		target:Show()
		tick(0.2)
		fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
		assert.is_true(target.feedback:IsShown())
		assert.equals("DODGE", target.feedback.text:GetText():upper())
		fire("UNIT_COMBAT", "player", "WOUND", "CRITICAL", 1234, 1)
		assert.equals("-" .. ns.Logic.ShortNumber(1234), player.feedback.text:GetText():upper())
		fire("UNIT_COMBAT", "player", "HEAL", "", 800, 2)
		assert.equals("+800", player.feedback.text:GetText())
		fire("UNIT_COMBAT", "player", "ENERGIZE", "", 20, 1)
		assert.equals("+800", player.feedback.text:GetText())
		env.GetTime = function() return 102 end
		tick(0.1)
		assert.is_false(target.feedback:IsShown())
		assert.truthy(ns.Units.FeedbackStatus():find("seen", 1, true))
		noErrors()
	end)

	it("shows incoming heals, and a druid's mana while in a form", function()
		local heals, ptype = 0, 0
		env.UnitGetIncomingHeals = function() return heals end
		env.UnitPowerType = function() return ptype, ptype == 3 and "ENERGY" or "MANA" end
		local ns = loadAll()
		local player = ns.Units.Frame("Player")
		player:Show()
		tick(0.2)
		assert.is_false(player.heal:IsShown())
		assert.is_false(player.mana:IsShown())
		heals, ptype = 2500, 3
		tick(0.2)
		assert.is_true(player.heal:IsShown())
		assert.truthy(player.healthText:GetText():find("+2", 1, true))
		assert.is_true(player.mana:IsShown())
		env.FantasticFramesDB.show.mana = false
		env.FantasticFramesDB.show.heals = false
		ns.Refresh()
		tick(0.2)
		assert.is_false(player.mana:IsShown())
		assert.is_false(player.heal:IsShown())
		noErrors()
	end)

	it("times the cooldown sweep itself when the game's numbers are secret", function()
		local secret = {}
		env.issecretvalue = function(v) return v == secret end
		env.GetActionCooldown = function() return secret, secret, 1 end
		env.GetActionInfo = function() return "spell", 1082 end
		env.GetSpellBaseCooldown = function() return 0, 1000 end
		local now = 50
		env.GetTime = function() return now end
		local ns = loadAll()
		tick(0.3)
		assert.truthy(ns.Slots.Status():find("timed from your casts"))
		local set = {}
		for btn in pairs(ns.Slots.all) do
			rawset(btn.cooldown, "SetCooldown", function(_, s, d) set[#set + 1] = { s, d } end)
		end
		fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 1082)
		tick(0.3)
		assert.is_true(#set > 0)
		assert.same({ 50, 1 }, set[1])
		noErrors()
	end)

	it("themes the tooltips, fading the game's border, and gives it back when off", function()
		local tip = Stub("GameTooltip")
		rawset(tip, "NineSlice", Stub())
		rawset(tip, "GetFrameLevel", function() return 5 end)
		env.GameTooltip = tip
		local plain = Stub("ItemRefTooltip") -- (no NineSlice: left as the game draws it)
		env.ItemRefTooltip = plain
		local ns = loadAll()
		assert.is_true(ns.Tooltips.IsThemed(tip))
		assert.equals(0, tip.NineSlice:GetAlpha())
		assert.is_false(ns.Tooltips.IsThemed(plain))
		env.FantasticFramesDB.show.tooltips = false
		ns.Refresh()
		assert.is_false(ns.Tooltips.IsThemed(tip))
		assert.equals(1, tip.NineSlice:GetAlpha())
		noErrors()
	end)

	it("frames the buffs around their icons", function()
		local a, b = Region("Frame", 800, 1500, 30), Region("Frame", 800, 1540, 30)
		local icon = Stub()
		rawset(icon, "GetTexture", function() return 136096 end)
		rawset(a, "Icon", icon)
		rawset(b, "Icon", icon)
		env.BuffFrame = Holder("BuffFrame", {}, { Holder("AuraContainer", {}, { a, b }) })
		-- debuffs: only an empty button, so no panel
		local empty = Region("Frame", 700, 1500, 30)
		rawset(empty, "Icon", Stub())
		env.DebuffFrame = Holder("DebuffFrame", {}, { empty })
		local ns = loadAll()
		tick(0.6)
		local l, r, t, bottom = ns.Buffs.Bounds(env.BuffFrame)
		assert.same({ 1500, 1570, 800, 770 }, { l, r, t, bottom })
		assert.is_true(env.FantasticFramesBuffFrameBack:IsShown())
		assert.is_false(env.FantasticFramesDebuffFrameBack:IsShown())
		env.FantasticFramesDB.show.buffs = false
		ns.Refresh()
		assert.is_false(env.FantasticFramesBuffFrameBack:IsShown())
		noErrors()
	end)

	it("draws the glyphs of the pad plugged in, or the one chosen", function()
		addGamepad()
		env.padLabel = "Shapes"
		local ns = loadAll()
		assert.equals("Shapes", ns.PadStyle())
		env.padLabel = "Letters" -- (an Xbox pad plugged in)
		tick(1.1)
		assert.equals("Letters", ns.PadStyle())
		env.padLabel = "Generic"
		tick(1.1)
		assert.equals("Letters", ns.PadStyle())
		env.FantasticFramesDB.padGlyphs = "Reverse"
		ns.Refresh()
		assert.equals("Reverse", ns.PadStyle())
		assert.truthy(ns.PadStyleStatus():find("Reverse"))
		noErrors()
	end)

	it("moves the buffs to the top right while the minimap is at the bottom", function()
		local points = {}
		local function Placed(name, right, top)
			local f = Holder(name, {}, {})
			rawset(f, "GetRight", function() return right end)
			rawset(f, "GetTop", function() return top end)
			rawset(f, "GetLeft", function() return right - 100 end)
			rawset(f, "GetBottom", function() return top - 40 end)
			rawset(f, "GetEffectiveScale", function() return 1 end)
			rawset(f, "SetPoint", function(_, ...) points[name] = { ... } end)
			return f
		end
		env.BuffFrame = Placed("BuffFrame", 1700, 1000)
		env.DebuffFrame = Placed("DebuffFrame", 1700, 900)
		local ns = loadAll()
		local a = ns.Layout.Anchor("buffs")
		rawset(a, "GetRight", function() return 1900 end)
		rawset(a, "GetTop", function() return 1060 end)
		rawset(a, "GetLeft", function() return 1600 end)
		rawset(a, "GetBottom", function() return 970 end)
		rawset(a, "GetEffectiveScale", function() return 1 end)
		tick(0.6)
		assert.is_true(ns.MinimapMoved())
		assert.same({ "TOPRIGHT", env.UIParent, "BOTTOMLEFT", 1900, 1060 }, points.BuffFrame)
		assert.same({ "TOPRIGHT", env.UIParent, "BOTTOMLEFT", 1900, 960 }, points.DebuffFrame)
		-- off: left where it is
		points.BuffFrame = nil
		env.FantasticFramesDB.buffsTopRight = false
		rawset(a, "GetRight", function() return 1500 end)
		tick(0.6)
		assert.is_nil(points.BuffFrame)
		assert.truthy(ns.Buffs.Status())
		noErrors()
	end)

	it("themes, places or hides the game's menu bar", function()
		local points, parents = {}, {}
		local function Bar(name, right, top, width, children)
			local f = Holder(name, {}, children)
			rawset(f, "GetRight", function() return right end)
			rawset(f, "GetTop", function() return top end)
			rawset(f, "GetLeft", function() return right - width end)
			rawset(f, "GetBottom", function() return top - 40 end)
			rawset(f, "GetEffectiveScale", function() return 1 end)
			rawset(f, "SetPoint", function(_, ...) points[name] = { ... } end)
			rawset(f, "SetParent", function(_, parent) parents[name] = parent end)
			return f
		end
		-- (the frames are bigger than their buttons: the panel fits the buttons)
		env.MicroMenuContainer = Bar("MicroMenuContainer", 1900, 40, 300,
			{ Holder("MicroMenu", {}, { Region("Button", 35, 1700, 30) }) })
		env.BagsBar = Bar("BagsBar", 1900, 80, 200, { Region("Button", 75, 1850, 30) })
		local ns = loadAll()
		env.FantasticFramesDB.mode = "keyboard"
		ns.Refresh()
		local a = ns.Layout.Anchor("menu")
		rawset(a, "GetRight", function() return 1880 end)
		rawset(a, "GetBottom", function() return 50 end)
		rawset(a, "GetLeft", function() return 1580 end)
		rawset(a, "GetTop", function() return 100 end)
		rawset(a, "GetEffectiveScale", function() return 1 end)
		tick(0.6)
		-- both moved by the same amount: the buttons' bottom right onto the anchor's
		assert.same({ "TOPRIGHT", env.UIParent, "BOTTOMLEFT", 1900, 85 }, points.MicroMenuContainer)
		assert.same({ "TOPRIGHT", env.UIParent, "BOTTOMLEFT", 1900, 125 }, points.BagsBar)
		assert.is_true(env.FantasticFramesmenuBack:IsShown())
		assert.same({ 1694, 1886, 81, -1 }, env.FantasticFramesmenuBack.ffBox)
		-- controller mode: nothing (the Gamepad UI hides the menu itself)
		env.FantasticFramesDB.mode = "gamepad"
		ns.Refresh()
		tick(0.6)
		assert.is_false(env.FantasticFramesmenuBack:IsShown())
		env.FantasticFramesDB.mode = "keyboard"
		assert.truthy(ns.Buffs.Status():find("themed"))
		-- the game's: no panel, not moved
		env.FantasticFramesDB.menuBar = "game"
		points.BagsBar = nil
		ns.Refresh()
		tick(0.6)
		assert.is_false(env.FantasticFramesmenuBack:IsShown())
		assert.is_nil(points.BagsBar)
		-- hidden: into the hider
		env.FantasticFramesDB.menuBar = "hidden"
		ns.Refresh()
		assert.equals(env.FantasticFramesHider, parents.MicroMenuContainer)
		assert.equals(env.FantasticFramesHider, parents.BagsBar)
		noErrors()
	end)

	it("shows an exit button on a flight in keyboard mode", function()
		local landed = 0
		env.UnitOnTaxi = function() return env.onTaxi or false end
		env.TaxiRequestEarlyLanding = function() landed = landed + 1 end
		local stanceParent
		env.StanceBar = Stub("StanceBar")
		rawset(env.StanceBar, "SetParent", function(_, parent) stanceParent = parent end)
		local ns = loadAll()
		env.FantasticFramesDB.mode = "keyboard"
		ns.Refresh()
		tick(0.6)
		-- (the game's stance bar goes: ours replaces it)
		assert.equals(env.FantasticFramesHider, stanceParent)
		assert.is_false(env.FantasticFramesExitButton:IsShown())
		env.onTaxi = true
		tick(0.6)
		assert.is_true(env.FantasticFramesExitButton:IsShown())
		env.FantasticFramesExitButton:GetScript("OnClick")(env.FantasticFramesExitButton)
		assert.equals(1, landed)
		env.onTaxi = false
		tick(0.6)
		assert.is_false(env.FantasticFramesExitButton:IsShown())
		-- not with a controller: the game's crossbar has its own
		env.FantasticFramesDB.mode = "gamepad"
		env.onTaxi = true
		ns.Refresh()
		tick(0.6)
		assert.is_false(env.FantasticFramesExitButton:IsShown())
		assert.truthy(ns.KeyBars.ExitStatus())
		noErrors()
	end)

	it("centres everything in the compact layout, the art on the chat's other side", function()
		local ns = loadAll()
		env.FantasticFramesDB.bottomBg = "theme"
		env.FantasticFramesDB.positions.chat = { "CENTER", "CENTER", 0, 0 } -- (dragged: put back on switching)
		env.SlashCmdList.FANTASTICFRAMES("layout compact")
		assert.equals("compact", env.FantasticFramesDB.layout)
		assert.is_nil(env.FantasticFramesDB.positions.chat)
		assert.equals("BOTTOMRIGHT", ns.Layout.Default("chat")[1])
		for _, name in ipairs(ns.THEME_ORDER) do
			env.SlashCmdList.FANTASTICFRAMES("theme " .. name)
			tick(0.3)
		end
		env.SlashCmdList.FANTASTICFRAMES("layout wide")
		assert.equals("BOTTOMLEFT", ns.Layout.Default("chat")[1])
		env.SlashCmdList.FANTASTICFRAMES("layout sideways")
		assert.equals("wide", env.FantasticFramesDB.layout)
		tick(0.3)
		noErrors()
	end)

	it("draws the embellishments in every theme, and turns them off", function()
		local ns = loadAll()
		env.FantasticFramesDB.bottomBg = "theme"
		for _, name in ipairs(ns.THEME_ORDER) do
			env.SlashCmdList.FANTASTICFRAMES("theme " .. name)
			tick(0.3)
			assert.is_true(env.FantasticFramesEmbellish:IsShown())
		end
		env.FantasticFramesDB.embellish = false
		ns.Refresh()
		assert.is_false(env.FantasticFramesEmbellish:IsShown())
		noErrors()
	end)

	it("hides the game's frames, and brings them back with /ff blizzard", function()
		local ns = loadAll()
		assert.is_true(ns.Blizzard.IsHidden("PlayerFrame"))
		assert.is_true(ns.Blizzard.IsHidden("MinimapCluster"))
		assert.equals("SQUARE", env.GetMinimapShape())
		env.SlashCmdList.FANTASTICFRAMES("theme fantasy")
		assert.equals("ROUND", env.GetMinimapShape())
		env.SlashCmdList.FANTASTICFRAMES("blizzard")
		assert.is_false(env.FantasticFramesDB.hideBlizzard.player)
	end)

	it("survives secret values", function()
		local secret = {}
		env.issecretvalue = function(v) return v == secret end
		env.UnitHealth = function() return secret end
		env.UnitName = function() return secret end
		env.UnitCastingInfo = function() return secret, "", 1, secret, secret end
		loadAll()
		tick(0.3)
		noErrors()
	end)

	it("answers its commands", function()
		local ns = loadAll()
		for _, cmd in ipairs({ "", "status", "move", "lock", "scale 120", "mode keyboard", "mode auto", "resetpos", "help", "reset" }) do
			env.SlashCmdList.FANTASTICFRAMES(cmd)
		end
		assert.equals(1.0, env.FantasticFramesDB.scale)
		assert.is_true(env.FantasticFramesDB.locked)
		assert.truthy(table.concat(printed, "\n"):find("bar mode"))
		assert.is_function(ns.Status)
		noErrors()
	end)
end)
