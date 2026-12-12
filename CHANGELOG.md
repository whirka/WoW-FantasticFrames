# Changelog

## 0.1.9-beta

- The crossbar's button glyphs match your controller: PlayStation shapes, Xbox letters or Nintendo letters, picked from the controller plugged in. You can also choose one under Options > Action bar.
- Keyboard and mouse: an exit button on the minimap's top edge while you're on a flight path (windrider, gryphon...) or in a vehicle. Click it to land at the next stop or leave the vehicle. It takes the theme's look, and Move frames can drag it.
- Keyboard and mouse: the game's menu buttons and bags sit in a themed frame in the bottom right corner, above the experience bar. Move frames can drag them, and Options > Action bar can hide them or leave them as the game draws them.
- Keyboard and mouse: the game's own stance bar (and pet bar) no longer shows beside ours.
- With the minimap at the bottom, your buffs and debuffs move into the empty top right corner. Drag them with Move frames, or turn it off under Options > Size and position.

## 0.1.8-beta

- An in-combat marker on your frame and the target's while either is in combat: a burst beating like a heart on the portrait's top corner, and the frame's edge pulsing red with it. Can be turned off under Options > Show.

## 0.1.7-beta

- Drag spells, items and macros onto the action bar's slots, big or small, to place them; what was there is picked up, so you can swap a spell for a new rank or another spell. Drag one off to pick it up (with Shift while the game's Lock Action Bars is on). Out of combat only.

## 0.1.6-beta

- A PvP badge on your frame while you're flagged for PvP: two crossed swords in a small socket in the theme. Can be turned off under Options > Show.

## 0.1.5-beta

- Hits and misses over the portraits of the player, target and focus frames: Dodge, Parry, Miss, Block, Resist and the like, damage in the theme's red and heals in green, bigger for a critical. Can be turned off under Options > Show.
- Difficulty: the level badge takes the colour the game gives the level (grey, green, yellow, orange, red), and a skull replaces the level when it's ?? or a boss. In the bar shape, the level number takes the colour.
- Elite, rare and boss enemies are marked on the target and focus frames, in each theme's style: a neon tag (Cyberpunk), a brass plaque and cog (Steampunk), gold or silver wings (Fantasy), a coloured pill (Simple). Can be turned off under Options > Show.

## 0.1.4-beta

- The target's cast bar, above its frame, with the spell's icon, in the theme (grey when it can't be interrupted). Can be turned off under Options > Show.
- The target's debuffs show under its frame, everyone's, in and out of combat. In combat the game doesn't let addons see them, so these are the game's own debuff icons, borrowed from its target frame: they keep the game's look. Can be turned off under Options > Show.
- Holding L1 + L2 shows the shapeshift wheel over Fantastic Frames' crossbar, instead of bringing back the game's whole crossbar.
- Fixed: the pet bar and totems could stop updating because of an error at load ("unknown event LEARNED_SPELL_IN_TAB").

## 0.1.3-beta

- Your level and your target's level show again in the portrait badge (they were hidden behind it), and in the bar shape before the health.

## 0.1.2-beta

- Incoming heals show on the health bars as a lighter stretch past the health, with the amount ("+2.5K") beside the health text.
- Druids see their mana under the player frame's power bar while in cat or bear form, in a blue that suits each theme.
- Both can be turned off under Options > Show.

## 0.1.1-beta

- While you cast a spell, its button fills with a sweep in the theme's colour over the cast time.
- The cooldown sweep now shows in cat and bear form, where the game keeps the cooldowns hidden from addons.

## 0.1.0-beta

First version.

- Four themes (Cyberpunk, Steampunk, Fantasy, Simple), switchable any time with `/ff theme` or the options.
- Unit frames: player, target, target of target, focus and party (bars or a 2 x 2 grid), plus a cast bar and an experience bar.
- The minimap is moved to the bottom centre, and chat sits in a themed frame.
- Controller (Gamepad UI): the crossbar is redrawn with the set in use large and the other sets small and dim.
- Keyboard: the same layout, with Shift, Ctrl and Alt switching the set.
- `/ff move` to drag everything; `/ff blizzard` to bring the game's frames back.
- Embellishments: optional art for each theme (circuit traces, brass pipes and an experience gauge, gold wings, thin dividers).
- A background band across the bottom of the screen, in the theme's colours or dark, with its own opacity.
- Jump, Interact and Cancel show an icon on the crossbar.
- In a form or stance (cat, bear...), the crossbar shows that form's abilities.
- Combo points above the target frame.
- A pet frame, a pet action bar and shamans' totems with their time left. In keyboard mode, a stance bar (stances, forms, auras).
- The frame around your buffs keeps wrapping them when you change form.
- The shapeshift wheel (L1 + L2) still shows while you hold it.
- The controller hints (top left) in the theme, changing as you hold the shoulders and triggers, or the game's own, or hidden.
- An optional themed frame around your buffs and debuffs.
- Tooltips in the theme (can be turned off).
- Names and guilds above characters' heads in the theme's font (from your next login; can be turned off).
- The options page scrolls.
- A compact layout: everything centred, the chat beside the action bar (`/ff layout compact`).
- Other addons' minimap buttons stay where you put them after a reload.
