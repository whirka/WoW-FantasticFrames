-- Fantastic Frames: where everything goes. Each piece of the interface sits in
-- an anchor frame; /ff move shows the anchors as boxes to drag. Positions are
-- saved in db.positions; db.scale sizes them all.
--
-- The default layout (the design mockups): minimap at the bottom centre, the
-- crossbar either side of it, player and target frames above the crossbar,
-- party on the left, chat at the bottom left.

local _, ns = ...
local Layout = {}
ns.Layout = Layout

-- name = { point, relativePoint, x, y, width, height, label }
Layout.DEFAULTS = {
	player = { "CENTER", "BOTTOM", -150, 300, 256, 76, "Player" },
	target = { "CENTER", "BOTTOM", 150, 300, 256, 76, "Target" },
	tot = { "LEFT", "BOTTOM", 290, 300, 124, 36, "Target of target" },
	focus = { "CENTER", "BOTTOM", -150, 382, 200, 40, "Focus" },
	pet = { "RIGHT", "BOTTOM", -290, 300, 124, 36, "Pet" },
	totems = { "TOPRIGHT", "BOTTOM", -290, 276, 136, 40, "Totems" },
	petbar = { "TOPRIGHT", "BOTTOM", -290, 276, 284, 30, "Pet bar" },
	stancebar = { "TOPLEFT", "BOTTOM", 290, 276, 284, 30, "Stance bar" },
	castbar = { "CENTER", "BOTTOM", 0, 246, 256, 24, "Cast bar" },
	minimap = { "BOTTOM", "BOTTOM", 0, 14, 154, 154, "Minimap" },
	actionbar = { "BOTTOM", "BOTTOM", 0, 8, 560, 226, "Action bar" },
	party = { "TOPLEFT", "TOPLEFT", 14, -200, 184, 200, "Party" },
	chat = { "BOTTOMLEFT", "BOTTOMLEFT", 14, 14, 360, 208, "Chat" },
	xpbar = { "BOTTOMRIGHT", "BOTTOMRIGHT", -14, 14, 280, 12, "Experience" },
	legend = { "TOPLEFT", "TOPLEFT", 14, -14, 300, 110, "Controller hints" },
	-- (the game's buffs are placed with their top right here: where its minimap was)
	buffs = { "TOPRIGHT", "TOPRIGHT", -20, -20, 300, 90, "Buffs" },
	-- (the game's menu buttons and bags bar, keyboard mode: above the experience bar)
	menu = { "BOTTOMRIGHT", "BOTTOMRIGHT", -14, 36, 300, 50, "Menu" },
	-- (keyboard mode: leave a flight or vehicle, on the minimap's top edge)
	exit = { "CENTER", "BOTTOM", 0, 168, 34, 34, "Exit" },
}

-- The compact layout (db.layout "compact"): the whole interface centred. The
-- chat sits just left of the action bar and the experience bar just right
-- of it, the same width each side.
local COMPACT_GAP = 290 -- from the screen's centre to the chat's right edge (the D-pad's slots end at 264)
Layout.COMPACT = {
	chat = { "BOTTOMRIGHT", "BOTTOM", -COMPACT_GAP, 14, 360, 208, "Chat" },
	xpbar = { "BOTTOMLEFT", "BOTTOM", COMPACT_GAP, 14, 360, 12, "Experience" },
}

-- The default place and size of `name` in the current layout
function Layout.Default(name)
	local compact = ns.db and ns.db.layout == "compact"
	return compact and Layout.COMPACT[name] or Layout.DEFAULTS[name]
end

-- The compact block's width (100% scale), with a margin each side wide
-- enough for the chat's embellishments, which come out of its outer side
function Layout.CompactWidth()
	return 2 * (COMPACT_GAP + 360 + 90)
end

local anchors = {}

local function Overlay(anchor, label)
	local o = CreateFrame("Frame", nil, anchor)
	o:SetAllPoints()
	o:SetFrameStrata("DIALOG")
	o:EnableMouse(true)
	local fill = o:CreateTexture(nil, "BACKGROUND")
	fill:SetAllPoints()
	fill:SetColorTexture(1, 0.4, 0.8, 0.25)
	local edge = ns.Skin.Border(o, "#ff66cc", 1, 0)
	o.edge = edge
	local text = o:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	text:SetPoint("CENTER")
	text:SetText(label)
	o:SetScript("OnMouseDown", function(_, button)
		if button ~= "LeftButton" or InCombatLockdown() then return end
		anchor:SetMovable(true)
		anchor:StartMoving()
		anchor.moving = true
	end)
	o:SetScript("OnMouseUp", function()
		if not anchor.moving then return end
		anchor.moving = false
		anchor:StopMovingOrSizing()
		local point, _, relativePoint, x, y = anchor:GetPoint(1)
		ns.db.positions[anchor.ffName] = { point, relativePoint, x, y }
	end)
	o:Hide()
	return o
end

-- The anchor frame for `name`, made on first use
function Layout.Anchor(name)
	local a = anchors[name]
	if a then return a end
	local d = Layout.Default(name)
	a = CreateFrame("Frame", "FantasticFramesAnchor_" .. name, UIParent)
	a.ffName = name
	a:SetSize(d[5], d[6])
	a:SetClampedToScreen(true)
	a.overlay = Overlay(a, d[7])
	anchors[name] = a
	Layout.Place(name)
	return a
end

function Layout.Place(name)
	local a, d = anchors[name], Layout.Default(name)
	if not a or InCombatLockdown() then return end
	local p = ns.db.positions[name] or d
	a:ClearAllPoints()
	a:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	a:SetScale(ns.db.scale or 1)
	-- (only the anchors whose size depends on the layout: the others are sized by their contents)
	if Layout.COMPACT[name] then a:SetSize(d[5], d[6]) end
end

-- Out of combat: an anchor's size follows its contents
function Layout.SetSize(name, w, h)
	local a = Layout.Anchor(name)
	ns.AfterCombat("size-" .. name, function() a:SetSize(w, h) end)
end

-- (registered at login, so it runs after the other files' refreshes have
-- said which anchors are in use)
ns.OnLogin(function()
	ns.OnRefresh(function()
		ns.AfterCombat("layout", function()
			for name, a in pairs(anchors) do
				Layout.Place(name)
				a.overlay:SetShown(not ns.db.locked and a.ffEnabled ~= false)
			end
		end)
	end)
end)

-- Leaving the options (or a /reload) shouldn't leave the boxes up in combat
ns.On("PLAYER_REGEN_DISABLED", function()
	for _, a in pairs(anchors) do a.overlay:Hide() end
end)
