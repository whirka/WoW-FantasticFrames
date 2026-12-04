-- Fantastic Frames: one action slot as drawn on our bars: themed border,
-- icon, cooldown, count, key label and controller glyph. Shared by the
-- crossbar (Crossbar.lua) and the keyboard bar (KeyBars.lua).

local _, ns = ...
local Logic, Skin = ns.Logic, ns.Skin
local Slots = {}
ns.Slots = Slots

-- How far the icon sits inside the border, per style
local INSET = { neon = 1, brass = 4, gold = 3, flat = 0 }

local function BuildDeco(f, theme, btn)
	local border = btn.ffAlt and theme.border2 or theme.border
	local bg = Skin.Rect(f, theme.empty)
	bg:SetAllPoints()
	if btn.ffMini then
		Skin.Border(f, theme.style == "flat" and "#ffffff26" or border, 1, 0, "OVERLAY")
		return
	end
	if theme.style == "neon" then
		Skin.Border(f, border, 1, 0, "OVERLAY")
		local tick = Skin.Rect(f, border, "OVERLAY")
		tick:SetSize(8, 3)
		tick:SetPoint("BOTTOMRIGHT")
	elseif theme.style == "brass" then
		Skin.Border(f, theme.border, 3, 0, "OVERLAY")
		Skin.Border(f, theme.border2, 1, 3, "OVERLAY")
	elseif theme.style == "gold" then
		Skin.Border(f, theme.border, 2, 0, "OVERLAY")
		Skin.Border(f, "#00000099", 1, 2, "OVERLAY")
	else
		Skin.Border(f, "#ffffff1a", 1, 0, "OVERLAY")
	end
end

-- Turns btn (a Button or Frame) into a slot of `size` px.
-- opts: alt (second border colour), mini (small and plain), glyph (pad key)
function Slots.Decorate(btn, size, opts)
	opts = opts or {}
	btn:SetSize(size, size)
	btn.ffAlt, btn.ffMini, btn.ffSize = opts.alt, opts.mini, size

	btn.deco = CreateFrame("Frame", nil, btn)
	btn.deco:SetAllPoints()
	btn.deco:SetFrameLevel(btn:GetFrameLevel() + 1)
	btn.art = CreateFrame("Frame", nil, btn)
	btn.art:SetAllPoints()
	btn.art:SetFrameLevel(btn:GetFrameLevel() + 2)
	btn.icon = btn.art:CreateTexture(nil, "ARTWORK")
	btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	if not opts.mini then
		btn.cooldown = CreateFrame("Cooldown", nil, btn.art, "CooldownFrameTemplate")
		btn.cooldown:SetAllPoints(btn.icon)
		btn.top = CreateFrame("Frame", nil, btn)
		btn.top:SetAllPoints()
		btn.top:SetFrameLevel(btn:GetFrameLevel() + 6)
		btn.count = Skin.Text(btn.top, "body", -1)
		btn.count:SetPoint("BOTTOMRIGHT", -4, 3)
		btn.hotkey = Skin.Text(btn.top, "body", -2)
		btn.hotkey:SetPoint("TOPRIGHT", -4, -3)
		btn.label = Skin.Text(btn.top, "body", -2)
		btn.label:SetPoint("BOTTOM", 0, 4)
		btn.label:SetShadowColor(0, 0, 0, 1)
		btn.label:SetShadowOffset(1, -1)
		if opts.glyph then
			local kind = Logic.PadGlyph(opts.glyph)
			btn.glyph = Skin.Glyph(btn.top, kind, 13)
			btn.glyph:SetPoint("TOPLEFT", 4, -4)
		end
	end
	Slots.Restyle(btn)
end

function Slots.Restyle(btn)
	local theme = ns.Theme()
	Skin.Themed(btn.deco, function(f, t) BuildDeco(f, t, btn) end, 0)
	local inset = btn.ffMini and 1 or (INSET[theme.style] or 1)
	btn.icon:ClearAllPoints()
	btn.icon:SetPoint("TOPLEFT", inset, -inset)
	btn.icon:SetPoint("BOTTOMRIGHT", -inset, inset)
	if btn.hotkey then
		btn.hotkey:SetTextColor(ns.Color("accent"))
		btn.count:SetTextColor(ns.Color("text"))
		btn.label:SetTextColor(ns.Color("text"))
	end
end

-- Cooldown start, duration, enabled for an action (old or new API)
local function Cooldown(action)
	if GetActionCooldown then return ns.Try(GetActionCooldown, action) end
	if C_ActionBar and C_ActionBar.GetActionCooldown then
		local info = ns.Try(C_ActionBar.GetActionCooldown, action)
		if info then return info.startTime, info.duration, info.isEnabled end
	end
end

-- Shows action slot `action` (nil: an empty slot). reserved: the text for a
-- slot the game keeps for itself (Jump...).
function Slots.Update(btn, action, reserved)
	btn.ffAction = action
	local has = action and ns.Yes(ns.Try(HasAction, action))
	if not has then
		-- The game's own buttons (Jump...) get an icon and their name
		local icon = reserved and Logic.ReservedIcon(reserved)
		btn.icon:SetShown(icon ~= nil)
		if icon then
			btn.icon:SetTexture(icon)
			btn.icon:SetVertexColor(0.8, 0.8, 0.8)
		end
		if btn.cooldown then btn.cooldown:Hide() end
		if btn.count then btn.count:SetText("") end
		if btn.label then btn.label:SetText(reserved or "") end
		return
	end
	btn.icon:Show()
	btn.icon:SetTexture(ns.Try(GetActionTexture, action))
	if btn.label then btn.label:SetText("") end

	-- Usable / out of mana / out of range
	local usable, noMana = ns.Try(IsUsableAction, action)
	local inRange = ns.Plain(ns.Try(IsActionInRange, action))
	if inRange == false then
		btn.icon:SetVertexColor(0.9, 0.3, 0.3)
	elseif ns.Yes(noMana) then
		btn.icon:SetVertexColor(0.4, 0.5, 1)
	elseif ns.IsSecret(usable) or usable then
		btn.icon:SetVertexColor(1, 1, 1)
	else
		btn.icon:SetVertexColor(0.4, 0.4, 0.4)
	end

	if btn.cooldown then
		local start, duration, enabled = Cooldown(action)
		if start then
			if CooldownFrame_Set then
				pcall(CooldownFrame_Set, btn.cooldown, start, duration, enabled)
			else
				pcall(btn.cooldown.SetCooldown, btn.cooldown, start, duration)
			end
		end
	end
	if btn.count then
		local count = ns.Plain(ns.Try(GetActionCount, action))
		local consumable = ns.Yes(ns.Try(IsConsumableAction, action)) or ns.Yes(ns.Try(IsStackableAction, action))
		btn.count:SetText((consumable and count and count > 0) and tostring(count) or ((count and count > 1) and tostring(count) or ""))
	end
end

-- Tooltip for a slot's action
function Slots.OnEnter(btn)
	if not (GameTooltip and btn.ffAction) then return end
	GameTooltip:SetOwner(btn, "ANCHOR_TOP")
	if pcall(GameTooltip.SetAction, GameTooltip, btn.ffAction) then GameTooltip:Show() end
end
