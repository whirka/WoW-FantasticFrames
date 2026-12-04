-- Fantastic Frames: hiding the game's own frames that ours replace.
--
-- Hidden by moving them into a hidden parent, out of combat, at login: no
-- hooks, no secure wraps and no fields written onto them (on this client
-- those break the Gamepad UI). The crossbar is only faded out (alpha 0), never
-- re-parented: its buttons keep working, and ours mirror them. Bringing a
-- frame back needs a /reload (turn its option off first, or /ff blizzard).

local _, ns = ...
local Blizzard = {}
ns.Blizzard = Blizzard

local hider = CreateFrame("Frame", "FantasticFramesHider", UIParent)
hider:Hide()

-- [option key] = global frame names (whichever exist on this client)
local FRAMES = {
	player = { "PlayerFrame" },
	target = { "TargetFrame", "TargetFrameToT" },
	focus = { "FocusFrame" },
	party = { "PartyFrame", "PartyMemberFrame1", "PartyMemberFrame2", "PartyMemberFrame3", "PartyMemberFrame4", "CompactPartyFrame" },
	castbar = { "PlayerCastingBarFrame", "CastingBarFrame" },
	minimap = { "MinimapCluster" },
	xpbar = { "StatusTrackingBarManager", "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" },
}
-- Keyboard mode only: the bars our keyboard bar replaces
local KEYBOARD_BARS = { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight" }

local hidden = {} -- [name] = true once moved into the hider

local function HideFrame(name)
	if hidden[name] then return end
	local f = _G[name]
	if not (f and f.SetParent) then return end
	local ok, err = pcall(f.SetParent, f, hider)
	if ok then
		hidden[name] = true
	else
		ns.Log("couldn't hide %s: %s", name, tostring(err))
	end
end

-- What to hide now, given the settings and the bar mode
local function Wanted()
	local db, names = ns.db, {}
	for key, list in pairs(FRAMES) do
		local drawn = db.show[key] ~= false
		if key == "minimap" then drawn = drawn and ns.MinimapMoved and ns.MinimapMoved() end
		if db.hideBlizzard[key] and drawn then
			for _, n in ipairs(list) do names[#names + 1] = n end
		end
	end
	if db.hideBlizzard.actionbar and db.show.actionbar and ns.Mode() == "keyboard" then
		for _, n in ipairs(KEYBOARD_BARS) do names[#names + 1] = n end
	end
	return names
end

function Blizzard.Apply()
	ns.AfterCombat("blizzard", function()
		for _, name in ipairs(Wanted()) do HideFrame(name) end
	end)
end

-- The crossbar: faded out while our action bar draws it (checked every half
-- second, in case the game fades it back in)
local function CrossbarAlpha()
	local f = _G.GamepadMainActionBarFrame
	if not f then return end
	local db = ns.db
	local wheel = ns.Crossbar and ns.Crossbar.WheelOpen()
	local want = (db.show.actionbar and db.hideBlizzard.actionbar and ns.Mode() == "gamepad" and not wheel) and 0 or 1
	local alpha = ns.Plain(f:GetAlpha())
	if alpha and math.abs(alpha - want) > 0.01 then f:SetAlpha(want) end
end

Blizzard.CrossbarAlpha = CrossbarAlpha


function Blizzard.IsHidden(name) return hidden[name] or false end

ns.OnRefresh(Blizzard.Apply)
ns.OnRefresh(CrossbarAlpha)
ns.On("PLAYER_ENTERING_WORLD", Blizzard.Apply)
ns.Every(0.5, CrossbarAlpha)
