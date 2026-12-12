-- luacheck settings: https://luacheck.readthedocs.io
-- Run with .\scripts\check.ps1 (or just `luacheck .` in this folder).
std = "lua51"
max_line_length = false
codes = true

exclude_files = { ".release/", ".luacheckrc" }

ignore = {
	"212/self", -- unused self in methods
	"212/_.*", -- arguments named _ or _x are unused on purpose
	"211/_.*",
	"432/self", -- secure snippets' "self" shadowing
}

-- The unit tests run under busted, outside the game
files["spec/"] = { std = "+busted" }

-- Globals this addon defines
globals = {
	"FantasticFramesDB", -- saved variables
	"UNIT_NAME_FONT", -- the game's font for names above heads (set at load: Skin.lua)
	"BINDING_HEADER_FANTASTICFRAMES",
	"BINDING_NAME_FANTASTICFRAMES_OPTIONS",
	"BINDING_NAME_FANTASTICFRAMES_NEXTTHEME",
	"SLASH_FANTASTICFRAMES1",
	"SLASH_FANTASTICFRAMES2",
	"SlashCmdList",
	"GetMinimapShape", -- asked by minimap-button addons
	"FantasticFrames_OpenOptions", -- Bindings.xml
	"FantasticFrames_NextTheme",
}

-- The game's API the addon reads (add new ones here as they're used)
read_globals = {
	-- Lua extras the game adds
	"date", "wipe", "issecretvalue", "unpack",
	-- Other addons' shared libraries (LibDBIcon's minimap buttons)
	"LibStub",

	-- Namespaces
	"C_ActionBar", "C_GamePad", "C_UnitAuras", "C_Timer",
	"Settings", "GamepadActionBarBindingUtil",

	-- Frames and UI
	"CreateFrame", "UIParent", "GameTooltip", "GameTooltip_Hide", "GameTooltip_SetDefaultAnchor",
	"InterfaceOptions_AddCategory", "ReloadUI", "STANDARD_TEXT_FONT",
	"SecureHandlerWrapScript", "RegisterStateDriver", "UnregisterStateDriver",
	"RegisterUnitWatch", "UnregisterUnitWatch", "CooldownFrame_Set", "SetPortraitTexture",
	"Minimap", "MinimapCluster", "ChatFrame1", "GameTime_GetTime", "GetMinimapZoneText",
	"RAID_CLASS_COLORS", "CUSTOM_CLASS_COLORS", "PowerBarColor", "AbbreviateNumbers",
	"MAX_PLAYER_LEVEL", "GetMaxLevelForPlayerExpansion",

	-- Flights and vehicles (the exit button)
	"UnitOnTaxi", "TaxiRequestEarlyLanding", "CanExitVehicle", "VehicleExit",

	-- Bindings, input, combat
	"ClearOverrideBindings", "SetOverrideBindingClick", "GetBindingKey", "InCombatLockdown",
	"IsKeyDown", "GetCVar", "GetCVarBool", "IsShiftKeyDown", "GetCursorInfo", "PlaceAction", "PickupAction", "GetTime",

	-- Actions
	"GetMacroSpell", "GetSpellBaseCooldown", "GetSpellCooldown", "UnitGetIncomingHeals", "UnitAura", "UnitDebuff", "AuraUtil", "UnitGUID", "CombatLogGetCurrentEventInfo", "UnitCastingDuration", "UnitChannelDuration",
	"HasAction", "GetActionTexture", "GetActionCooldown", "GetActionCount", "IsUsableAction",
	"IsActionInRange", "IsConsumableAction", "IsStackableAction", "GetActionBarPage", "GetBonusBarOffset",
	"GetActionInfo", "GetShapeshiftForm", "GetComboPoints",
	-- Class bars (totems, pet bar, stance bar)
	"GetTotemInfo", "GetPetActionInfo", "GetPetActionCooldown", "GetNumShapeshiftForms",
	"GetShapeshiftFormInfo", "GetShapeshiftFormCooldown", "GetSpellInfo", "C_Spell",

	-- Units
	"UnitExists", "UnitName", "UnitClass", "UnitLevel", "UnitClassification", "UnitIsPlayer",
	"UnitCanAttack", "UnitIsTapDenied", "UnitIsConnected", "UnitIsPVP", "UnitIsPVPFreeForAll", "UnitAffectingCombat", "UnitIsDeadOrGhost", "UnitGroupRolesAssigned",
	"UnitHealth", "UnitHealthMax", "UnitPower", "UnitPowerMax", "UnitPowerType",
	"UnitCastingInfo", "UnitChannelInfo", "UnitXP", "UnitXPMax", "GetXPExhaustion",
}
