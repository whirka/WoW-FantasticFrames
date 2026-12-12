# Fantastic Frames

A WoW addon: a complete interface in four switchable themes (Cyberpunk, Steampunk, Fantasy, Simple). It adds unit frames (player, target, target of target, focus, party), a cast bar, an experience bar, the minimap moved to the bottom centre, chat in a themed frame, and an action bar. With the Gamepad UI on, the action bar is a crossbar: the set in use is drawn large, the other sets small and dim. With the Gamepad UI off, it's a keyboard bar where Shift, Ctrl and Alt switch the set. Author name: Whirka. The design mockups are the reference for the look (link in `CLAUDE.local.md`).

- **Client:** "WoW Forever", interface `16001`, Lua 5.1. Its API is mostly retail's, but not all; check before assuming a retail function exists.
- **The player's setup:** PlayStation controller, **Gamepad UI on**, Blizzard's crossbar. Don't suggest ConsolePort or turning the Gamepad UI off. See the sister projects' notes (`..\ControllerRadial\CLAUDE.md`, `..\LootManager\CLAUDE.md`) for what's been learned about this client.

## Files

| File | What |
| --- | --- |
| `FantasticFrames.toc` | Load order. `Bindings.xml` is loaded by the game automatically: keep it out of the TOC. |
| `Defaults.lua` | Default settings and the choices the options cycle through. |
| `Logic.lua` | Pure logic with **no game API**, unit-tested: settings, number and health formats, colours, crossbar layers and pad positions, keyboard sets and paging. Put new testable logic here. |
| `Themes.lua` | The four themes: fonts, colours, `style` (neon, brass, gold, flat), minimap shape. |
| `Core.lua` | Saved settings, `ns.Print` / `ns.Log`, secret-value helpers (`ns.Plain`, `ns.Yes`, `ns.Try`), the event and ticker hub (`ns.On`, `ns.Every`, `ns.OnLoad`, `ns.OnLogin`, `ns.OnRefresh` / `ns.Refresh`), `ns.AfterCombat`, the bar mode, `/ff`. |
| `Skin.lua` | Drawing from colour textures and lines: panels, borders, bars, fonts, controller glyphs. `Skin.Themed` keeps one decoration frame per theme per owner, so switching themes only shows and hides frames. |
| `Layout.lua` | Anchor frames and their default positions; `/ff move` boxes; scale. |
| `Blizzard.lua` | Hides the game's frames that ours replace. |
| `Units.lua` | Unit frames and the player cast bar. |
| `ClassBars.lua` | What the hidden game frames carried for some classes: totems (display), the pet bar (secure, `type` pet, shown by a `[pet]` state driver) and the stance bar (secure, `type` spell, keyboard mode only). The pet frame is in `Units.lua`. |
| `Minimap.lua`, `Chat.lua` | The minimap moved and framed; chat placed in a themed frame. |
| `Slots.lua` | One action slot as drawn: border, icon, cooldown, count, key, glyph. |
| `Crossbar.lua` | Controller mode: draws the game's crossbar (display only). |
| `KeyBars.lua` | Keyboard mode: 12 secure buttons, a state driver for the modifier sets, override bindings. |
| `Extras.lua` | Experience bar, `/ff status`. |
| `Embellish.lua` | Each theme's optional extra art (circuit traces, pipes and cogs, gold wings, hairlines), hung on Layout's anchors, behind the frames. `embellish` turns it on or off. |
| `Legend.lua` | The Gamepad UI's button legend, copied into a themed panel. |
| `Buffs.lua` | A themed panel behind the game's buffs and debuffs. |
| `Tooltips.lua` | The game's tooltips in the theme: a child panel of ours one level under each tooltip, its NineSlice faded out. |
| `Options.lua` | Options > AddOns > Fantastic Frames, also shown in its own window by `/ff`. |
| `Fonts/` | The theme fonts (static TTFs from Google Fonts) and their SIL OFL licences. |
| `media/` | `icon-400.png`, the project logo (CurseForge, GitHub), drawn by `scripts/make-icon.ps1`. Not part of the addon's package. |
| `docs/curseforge.md` | The CurseForge page: summary, categories, description. Keep it in step with the README. Not packaged. |
| `spec/` | busted tests. `load_spec.lua` loads every TOC file against stand-ins for the game and runs login, themes, both bar modes and commands. |

Saved data is account-wide, in `FantasticFramesDB`: the settings and `log`.

## Commands

```powershell
.\scripts\check.ps1   # luacheck, must report 0 warnings
.\scripts\test.ps1    # busted under Lua 5.1, through WSL
.\scripts\build.ps1 -InstallTo "<game folder>\Interface\AddOns"   # build and install into the game
```

Machine-specific paths are in `CLAUDE.local.md`, which isn't committed. Keep personal details out of committed files.

- **Edit this repo, never the installed copy.** Install with `build.ps1 -InstallTo`.
- **Reloading:** `/reload` picks up changed files. Adding a file, a font or changing the TOC needs a full game restart; tell the user which one applies.
- **New game functions:** add each one the addon starts using to `read_globals` in `.luacheckrc`.
- Only commit, tag or push when the user asks.

## How it works

- **Theme switching** works in combat: every themed decoration is a plain frame per theme (`Skin.Themed`), shown or hidden. Sizes of secure frames (shape changes, scale, positions) wait for combat to end (`ns.AfterCombat`).
- **Hiding the game's frames:** at login, out of combat, each one is moved into a hidden parent (`Blizzard.lua`). There are no hooks, no secure wraps of game frames, and no fields written onto them. Bringing one back needs a `/reload`; `/ff blizzard` turns all of them back on.
- **Crossbar:** the game's crossbar keeps doing the work. It's only faded to alpha 0 and checked every 0.5 s, never re-parented, so its buttons and bindings stay. `Crossbar.lua` reads its slots: `GamepadActionBarBindingUtil.GetGamepadStorageSlotIndexFromPageAndPageUnitSlotID(page, layer * 8 + n)`, with n = `GAMEPADACTIONBUTTONn` and layers 0 Base, 1 L2, 2 R2, 3 L2+R2. The layer in use comes from the triggers held: `C_GamePad.GetDeviceMappedState` buttons, found by `ButtonIndexToConfigName`, falling back to `IsKeyDown`. `/ff status` says which method worked. **Forms and stances:** the storage util ignores them (it gives the no-form slots), but the game's crossbar swaps one set to the form's own slots, 8 per form from 265 (`Logic.FormSlot`, offset = `GetBonusBarOffset()` 1-5; layout from ConsolePort's build for this client). Confirmed by `/ff dump` (2026-12-05): cat (offset 1) is 265-272, bear (3) 281-288. The set that swaps is the one whose anchor the game's `GamepadMainActionBarFramePageUnitTopCenteredAnchorStanceBar` sits under while its `isOverrideBarActive` is true: it was under `RightCenteredAnchor` (R2). Fallbacks: the bar buttons' `action`, then R2. `/ff status` says which; `/ff dump` writes the game's crossbar frames to the log.
- **Keyboard bar:** a `SecureHandlerStateTemplate` header with `Logic.KEY_DRIVER` swaps the 12 buttons' action slots: Shift 61-72, Ctrl 49-60, Alt 25-36, otherwise bar 1's page. Your `ACTIONBUTTON1-12` keys get override bindings to our buttons, with modifiers when `bindModifierSets` is on. Each button fires once, on the press or the release as `ActionButtonUseKeyDown` says (`CLICK_PRE`).
- **Shoulder + trigger wheels** (L1 + L2 is the shapeshift wheel) are drawn by the game: the L1 + L2 one is `GamepadSpellFlyout`, on `UIParent`, not under the crossbar (log 2026-12-06). So nothing changes while it's held: the game's crossbar stays faded and ours stays shown (confirmed 2026-12-06). The wheel can't be themed.
- **Minimap:** the game's `Minimap` is re-parented into our anchor at login, its mask set per theme (`GetMinimapShape` tells other addons). Its compass ring and zoom buttons travel with it, so they're moved into a hidden frame (checked every second). Other addons' LibDBIcon buttons are placed when they load, at the game minimap's size, so `PlaceAddonButtons` puts each back at its own saved angle (`lib:SetButtonToPosition`) whenever the button count, shape or size changes. A button whose addon doesn't save its angle still resets on reload: that's the addon's.
- **Layouts:** `db.layout` wide (chat and experience bar at the screen's edges) or compact (`Layout.COMPACT`: both beside the action bar, the band only `Layout.CompactWidth()` wide, the chat's embellishments out of its left side; `Embellish.lua` keeps one copy per layout). `ns.SetLayout` clears the dragged positions of those two.
- **Tooltips (confirmed in game, 2026-12-04):** a child panel of ours one frame level below each tooltip draws under its text, and the faded NineSlice stays faded.
- **Names above heads:** `UNIT_NAME_FONT` is set at ADDON_LOADED (Skin.lua) to the theme's `names` font when `db.worldNames` is on. The game reads it once, entering the world, so a theme switch shows at the next login (said once per session). `names` must cover accented Latin letters: Orbitron doesn't (no ø, ł), so Cyberpunk uses Rajdhani. None of the fonts has Korean; Inter and Alegreya Sans alone have Cyrillic.
- **Bottom background:** `FantasticFramesBottom` (Extras.lua), a band across the screen's bottom: `bottomBg` none / theme / fade / dark, `bottomAlpha`.
- **Button legend:** the top-left "(Tap/Hold) Friendly Targeting…" box is the Gamepad UI's `GamepadPersistentInputLegend`. The user wants it kept, themed (`db.legend` themed / game / hidden). `Legend.lua` reads its shown font strings and the small textures beside them (skipping its `.Background`) every 0.1 s and draws the same lines in our panel; the game's is faded to alpha 0, never moved. Nothing readable: the game's stays.
- **Buffs:** `Buffs.lua` puts a themed panel behind `BuffFrame` and `DebuffFrame`, sized to their shown icons (read twice a second). Their frames aren't touched. A secret `IsShown` / texture counts as shown; a button whose size or place is secret makes the panel cover the game frame's whole area (`/ff status` says so). Written after the panel shrank or vanished on druid form changes (2026-12-05); the secret-value cause is a guess.
- **Other addons on the user's screen:** the quest log on the right is QuestieForeverGamepad's, not the game's.
- **Chat:** `ChatFrame1` is re-pointed into the chat frame, and checked every second.
- **Incoming heals (`Units.lua`):** `UnitGetIncomingHeals(unit)` on a StatusBar (`b.heal`) anchored to the health bar's fill texture's right edge, as wide as the health bar, inside a clipping frame (`b.healClip`): no arithmetic, so secret values still work. The amount is added to the health text only when readable. `show.heals`.
- **Target debuffs: the game's, borrowed (`Blizzard.lua`).** **In combat this client refuses every aura call from addon code** ("GetAuraSlots(): Auras cannot be accessed when secret while tainted by 'FantasticFrames'"; the same for `GetUnitAuras`, `GetAuraDataByIndex`, `AuraUtil.ForEachAura`; `UnitAura` / `UnitDebuff` don't exist), and **`COMBAT_LOG_EVENT_UNFILTERED` never reaches addons** (logs 2026-12-06). An addon-drawn row (with cast and combat-log tracking) was built, showed nothing in combat, and was removed without being committed. Now, with `show.targetDebuffs`, neither `TargetFrame` nor `TargetFrameToT` is re-parented into the hider. With the ToT re-parented, the game's own frame showed no debuffs either (`auraRows=0` in `/ff dump`, 2026-12-06; fine with Fantastic Frames off, Better Blizz Frames on or off). The ToT is now only faded, and its mouse turned off out of combat. But the real reason nothing showed was likely our fading: on this client (with Better Blizz Frames) the debuff icons sit in an aura holder three levels down (`TargetFrame` > content > contextual, key `Auras`), and fading every direct child but debuffs faded the holder too. `AuraPath` finds the holder (`rawget(f, "Auras")`, depth 4) and `FadeLevel` keeps that path at alpha 1, fading only its art and other children. Confirmed in game 2026-12-06: the debuffs show in combat, placed under our frame. Every 0.1 s its own regions and every child but the debuff icons (`IsDebuff`: name has "Debuff", or own fields `Border` + `Icon` without `Stealable`) go to alpha 0, and out of combat its top-left is placed 3 px under our target anchor's bottom-left, nudged left by `ICON_X` (22 of its units): on this client the debuffs run along its top, about 15 px in (`/ff dump`, 2026-12-06; measuring the icons didn't work, it caught the cast bar). Its clicks target the same unit as ours. `/ff status` and the log (children list, once a session) say what it found.
- **Difficulty, marks and feedback (`Units.lua`, approved mockup board "Elite, rare, boss and difficulty", 2026-12-06):** `Logic.Difficulty` (the game's level colours; `skull` for level -1 or `worldboss`) colours the badge fill for any unit but you and friendly players, and the level text in the bar shape (`ColoredLevel`). A skull drawn from discs and rects (`p.skull`) replaces the level. `b.marks[kind]` (target and focus, `show.classify`): per kind three holders (on the frame at +7: borders and tag; under the portrait: cog or wings; over it: gem), each `Skin.Themed`; colours in `MARK`. With marks on, the info text drops "Elite". Combat feedback: `UNIT_COMBAT` (unit, action, descriptor, amount) on player, target and focus (`show.feedback`); `/ff status` says whether the event was seen.
- **Pad glyphs:** `ns.PadStyle()` (Core.lua) is `db.padGlyphs`, else what the game says about the pad plugged in: `InputDeviceIconSetManager:GetActiveInputDeviceIconSet()`, else `C_GamePad.GetDeviceMappedState(id).labelStyle` ("Shapes", "Letters", "Reverse"; "Generic" gets Letters), checked every second. `Skin.Glyph` keeps one drawing per style, made on first use (`Skin.SetGlyphStyle`); letters come from `Logic.GlyphLetter`. Asked for by a tester, 2026-12-12.
- **Exit button (`KeyBars.lua`, keyboard mode):** the game's leave-vehicle button is on `MainActionBar`, which keyboard mode hides. Ours is a plain slot on the "exit" anchor (the minimap's top edge), shown while `UnitOnTaxi` or `CanExitVehicle`; it calls `TaxiRequestEarlyLanding` or `VehicleExit` (neither protected).
- **Menu bar (`Buffs.lua`, `db.menuBar` themed / game / hidden):** the game's `MicroMenuContainer` and `BagsBar` (`MicroButtonAndBagsBar` on older clients). Keyboard mode only: the Gamepad UI hides their buttons but keeps the frames shown, empty (screenshot 2026-12-12), so the panel is sized to the shown buttons inside (`AddButtons`, two levels down), never the frames, and is drawn only in keyboard mode. Themed: both moved by the same amount so the box around the buttons sits on our "menu" anchor (bottom right, above the experience bar), out of combat, checked twice a second (one anchored to the other isn't moved), with a themed panel behind. Hidden: into Blizzard.lua's hider (a `/reload` to undo). The game moves the menu buttons into its vehicle bar while you're in a vehicle.
- **Buffs at the top right (`Buffs.lua`, `db.buffsTopRight`):** with the minimap moved, `BuffFrame`'s top right is placed on our "buffs" anchor, out of combat, with plain screen numbers, checked twice a second. `DebuffFrame` moves by the same amount unless the game anchors it to `BuffFrame`. Turning it off needs a `/reload`.
- **Druid mana (`Units.lua`):** `b.mana` on the player frame, under the power bar, shown while `UnitPowerType` isn't mana (0). The room for it depends on the setting (`show.mana`) and class, not the form, so nothing resizes in combat; in the bar shape the health moves up 2 px.
- **Slot sweeps (`Slots.lua`):** the dark sweep is the action's cooldown (global cooldown included). In cat and bear form `GetActionCooldown` returns secret values and `SetCooldown` refuses them from addon code ("only allowed during untainted execution", log 2026-12-05). Then: a duration object (`C_ActionBar.GetActionCooldownDuration` / `C_Spell.GetSpellCooldownDuration` + `SetCooldownFromDurationObject`) if the client has them, else our own timing from `UNIT_SPELLCAST_SUCCEEDED`: the global cooldown (spell 61304's cooldown, else `GetSpellBaseCooldown`'s gcd, else 1 s for energy, 1.5 s otherwise) and the spell's base cooldown when over 1.5 s (talents that shorten it aren't counted). `/ff status` says which; it also says what it last read and `/ff dump` logs the big slots' raw cooldowns. A second, theme-coloured sweep (`btn.cast`) fills over the cast time on every slot holding the spell being cast or channelled (`UNIT_SPELLCAST_*`, matched by spell ID, a macro's spell, or name). Instant spells (cat and bear abilities) have no cast, so only the global cooldown.

## Not yet confirmed in game

- Pad glyphs: whether either detection works on this client (`/ff status` says what the pad reports), and the letters' look.
- The menu bar: whether moving it taints Edit Mode, and whether the panel fits the buttons.
- The exit button on a flight and in a vehicle; whether `CanExitVehicle` exists here.
- Buffs at the top right: whether moving `BuffFrame` taints Edit Mode or the Gamepad UI, whether the game moves it back, and whether the debuffs follow.

- Combat feedback (whether `UNIT_COMBAT` reaches addons here), the difficulty colours, the skull and the elite / rare / boss marks.

- Warrior stances and rogue stealth on the crossbar (cat and bear confirmed).
- The pet frame, pet bar (`type` pet clicks), stance bar and totems: built without a hunter, warlock or shaman to test on.
- Whether the buff panel now wraps all the icons through form changes.
- Whether the global cooldown sweep shows in cat form (reported missing 2026-12-05), and the cast sweep.
- Whether the chat's typing box stays in the frame's bottom strip.
- Whether the legend's lines and icons read correctly (`/ff status` says how many lines), and change with the triggers.
- Whether the buff panel fits the icons (the time left under each may need more room).

- Whether fading `GamepadMainActionBarFrame` keeps all crossbar presses working, and whether the trigger reading follows L2 / R2 (and L2+R2) in real time.
- Whether re-parenting `PlayerFrame`, `TargetFrame`, `MinimapCluster` and the action bars causes taint with the Gamepad UI. If it does, switch that frame to alpha 0, like the crossbar.
- Whether `SecureUnitButtonTemplate`'s `togglemenu` opens the unit menu on this client.
- Whether `UnitHealth` and the cast times are secret in combat here (the frames then show the game's abbreviation and a full cast bar).
- The fonts' look in game, and whether `SetFont` accepts them (it falls back to the game's font).

## Debugging with the user

- **Saved files:** ask the user to `/reload`, then read the saved file (path in `CLAUDE.local.md`). Nothing reaches disk until a `/reload` or logout.
- **Logging:** `ns.Log(...)` saves a line without printing it. Refresh and event errors are logged there, not printed.
- `/ff status` prints the mode, the crossbar's page, layer and trigger method, and which game frames were hidden.

## Conventions

- **Never open the game's Settings window from addon code; never use StaticPopup dialogs or `UISpecialFrames`.** With the Gamepad UI on, each of them taints (ADDON_ACTION_FORBIDDEN). `/ff` opens `FantasticFramesWindow`.
- **Never hook or secure-wrap the game's frames** (it broke the game's own wheel in ControllerRadial). Wrapping our own buttons is fine.
- **Secret values:** every game value that might be secret goes through `ns.Plain` / `ns.Yes` / `ns.Try` before a test, comparison or sum. Secret values may still go to `SetText` / `SetValue`.
- **Files:** UTF-8 without a BOM. Tabs for indentation in Lua.
- **Windows PowerShell 5.1:** write files with the Write tool or `[IO.File]::WriteAllText(path, text, (New-Object Text.UTF8Encoding $false))`. For a multi-line commit message, use `git commit -F`.
- **Writing for the user:** write user-facing text (chat output, CHANGELOG, CurseForge description) for players, in plain language.
