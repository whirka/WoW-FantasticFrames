-- Fantastic Frames: chat in a themed frame at the bottom left. The game's own
-- chat window (ChatFrame1, with its docked tabs) is placed inside the frame,
-- tabs along the top and the typing box along the bottom. Move the frame with
-- /ff move; dragging the chat tab itself gets undone.

local _, ns = ...
local Skin, Layout = ns.Skin, ns.Layout

local TOP, SIDE, BOTTOM = 32, 12, 34
local deco
local active = false

local function BuildDeco(f, theme)
	Skin.Panel(f, theme, theme.style == "neon")
	local line = Skin.Rect(f, theme.style == "neon" and theme.border2 or theme.border2, "ARTWORK", 0,
		theme.style == "flat" and 1 or 0.7)
	line:SetPoint("TOPLEFT", SIDE, -TOP + 4)
	line:SetPoint("TOPRIGHT", -SIDE, -TOP + 4)
	line:SetHeight(theme.style == "brass" and 2 or 1)
	local foot = Skin.Rect(f, "#000000", "ARTWORK", 0, 0.25)
	foot:SetPoint("BOTTOMLEFT", SIDE, 8)
	foot:SetPoint("BOTTOMRIGHT", -SIDE, 8)
	foot:SetHeight(BOTTOM - 14)
end

local function IsPlaced(f, anchor)
	local _, rel = f:GetPoint(1)
	return rel == anchor and f:GetNumPoints() == 2
end

-- The chat text, inset from the frame's edges (the game's chat window draws
-- a little outside its own bounds, so the right side gets more room)
local function PlaceChat(cf, anchor)
	cf:ClearAllPoints()
	cf:SetPoint("TOPLEFT", anchor, "TOPLEFT", SIDE, -TOP)
	cf:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -SIDE - 12, BOTTOM + 4)
end

-- The typing box, in the strip along the bottom
local function PlaceEditBox(box, anchor)
	box:ClearAllPoints()
	box:SetPoint("BOTTOMLEFT", anchor, "BOTTOMLEFT", SIDE - 4, 4)
	box:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -SIDE + 4, 4)
end

local function Place()
	local cf = _G.ChatFrame1
	if not (active and cf) then return end
	local anchor = Layout.Anchor("chat")
	local box = _G.ChatFrame1EditBox
	if not IsPlaced(cf, anchor) then
		local ok, err = pcall(PlaceChat, cf, anchor)
		if not ok then ns.Log("couldn't place the chat: %s", tostring(err)) end
	end
	if box and not IsPlaced(box, anchor) then
		local ok, err = pcall(PlaceEditBox, box, anchor)
		if not ok then ns.Log("couldn't place the chat's typing box: %s", tostring(err)) end
	end
end

ns.OnLogin(function()
	active = ns.db.show.chat and _G.ChatFrame1 ~= nil
	local anchor = Layout.Anchor("chat")
	deco = CreateFrame("Frame", nil, anchor)
	deco:SetAllPoints()
	deco:SetFrameStrata("BACKGROUND")
	Place()
end)

ns.OnRefresh(function()
	if not deco then return end
	active = ns.db.show.chat and _G.ChatFrame1 ~= nil
	Layout.Anchor("chat").ffEnabled = active
	deco:SetShown(active)
	if active then
		Skin.Themed(deco, BuildDeco, 0)
		Place()
	end
end)

ns.On("PLAYER_ENTERING_WORLD", Place)
ns.On("UPDATE_CHAT_WINDOWS", Place)
ns.Every(1, Place)
