# CurseForge page

Copy these into the project's settings on CurseForge.

## Summary

A complete interface in four themes (Cyberpunk, Steampunk, Fantasy, Simple): unit frames, a crossbar for controllers, the minimap at the bottom centre and framed chat. Works with a controller or keyboard and mouse.

## Categories

- **Main:** Unit Frames
- **Also:** HUDs, Action Bars, Map & Minimap, Chat & Communication (then Tooltip, Buffs & Debuffs, if there's room)

## Project

- CurseForge project ID: 1851619 (in the TOC as `X-Curse-Project-ID`, for the release workflow)

## Source and issues

- Source: https://github.com/whirka/WoW-FantasticFrames
- Issues: https://github.com/whirka/WoW-FantasticFrames/issues

## Description

(Markdown: paste it with the editor set to Markdown.)

---

# Fantastic Frames

**A complete interface in four themes, built for playing with a controller, and just as good with keyboard and mouse.**

Pick **Cyberpunk** (neon edges and circuit lines), **Steampunk** (brass, rivets, pipes and cogs), **Fantasy** (gold trim, gems and wings) or **Simple** (clean and flat). Switch whenever you like, even in combat, with `/ff theme next` or a key binding.

## What you get

- **Unit frames:** player, target, target of target, focus and party. The target frame shows what it's casting and your damage-over-time effects with the time left. You choose the health colour (theme, class or a gradient), the health text and the portrait (a level badge, a picture, a 3D model or none). Party frames come as bars or a 2 × 2 grid.
- **The minimap at the bottom centre**, round or square to suit the theme. The mouse wheel zooms, and other addons' minimap buttons stay where you put them.
- **Chat in a themed frame.**
- **Cast bar and experience bar.** In Steampunk, a pressure gauge shows how far you are through the level.
- **Two layouts:** *Wide*, with the chat and experience bar at the screen's edges, or *Compact*, with everything centred.
- **A background across the bottom of the screen** if you want one: in the theme's colours, fading upward, or dark, at the opacity you like.
- **Embellishments:** each theme's extra art around the frames. Turn it off for a cleaner look.
- **Themed tooltips, buff frame and controller hints.** With the minimap at the bottom, your buffs move into the empty top right corner.
- **Names above heads** in the theme's font (from your next login).

## Controller (Gamepad UI)

Fantastic Frames keeps the game's own crossbar doing all the work, so every button, binding and wheel behaves exactly as before. It only changes how it looks:

- The set you're using is drawn **large**, either side of the minimap: D-pad on the left, face buttons on the right.
- The other sets (L2, L2+R2, R2) sit **small and dim** above it. Hold a trigger and that set becomes the large one.
- Jump, Interact and Cancel show their own icons.
- The button glyphs match your controller: PlayStation shapes, or Xbox or Nintendo letters. Picked from the controller plugged in, or chosen in the options.
- The button hints in the top-left corner are redrawn in the theme and change as you hold the shoulders and triggers.

Shapeshift and other shoulder + trigger wheels are drawn by the game and keep the game's look.

## Keyboard and mouse

The same layout, with 12 buttons either side of the minimap. Bar 1 is the large set. Hold **Shift**, **Ctrl** or **Alt** with your usual bar keys to use those sets. On a flight path or in a vehicle, an exit button on the minimap's top edge lands you at the next stop or gets you out. The game's menu buttons and bags sit in a themed frame in the bottom right corner, or can be hidden.

## Commands

- `/ff` opens the options
- `/ff theme cyberpunk | steampunk | fantasy | simple | next`
- `/ff layout wide | compact`
- `/ff move` and `/ff lock` to drag the frames around
- `/ff scale 80-140`
- `/ff mode auto | gamepad | keyboard`
- `/ff blizzard` brings back the game's own frames (then `/reload`)
- `/ff status` shows what the addon can see, handy for bug reports

## Turning it off

Nothing is saved into the game's own settings. Disable the addon and reload, and the game's frames, minimap and action bars come back as they were.

## Fonts

Fantastic Frames includes Orbitron, Rajdhani, IM Fell English SC, Crimson Pro, Cinzel, Alegreya Sans and Inter, all under the SIL Open Font License (the licences are in the addon's `Fonts` folder).

## Feedback

Found a bug or have an idea? Open an issue on [GitHub](https://github.com/whirka/WoW-FantasticFrames/issues). The output of `/ff status` helps a lot.
