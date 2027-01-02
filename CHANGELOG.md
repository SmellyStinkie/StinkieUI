# Stinkie UI changelog

## 0.71.0
- Class Resource (Death Knight): added a **Runic Power** bar stacked directly under the 6-rune bar for Death Knights (toggleable under `Unit Frames > Class Resource`, with runic power color and numeric readout).
- Flag Cap Indicator & Battleground Blitz Overhaul: fixed secret-value crashes in Midnight PvP carrier scanning that broke enemy class colors and caused stationary flag carriers to flash `DROPPED`; fixed broken `BGEnemies` team/class cross-lookups, dead `arena1–5` carrier slots, `(0, 0)` flag coordinates, two-pass texture matching, and disabling mid-match; fixed the 10-second `DROPPED` countdown after long carries and `CAPPED!` vs `RETURNED` timing when the score ticks one poll early; shortened narrow attached chip text so banners stay clean; and matched **"The Battle for Gilneas"** in **BG Timers** with automatic 30-second Blitz non-cycle base capture timers and deterministic timer sorting.
- Battleground Frames, BG Score, Blitz Map & Auto-Assist: prevented hovering or targeting an enemy from replacing their live nameplate binding on **Battleground Frames** (with automatic re-scan on unbind), guarded `FindRowLoose` with player and race checks, preserved the opposite team's frames when clicking a single-faction tab on Blizzard's scoreboard, and rebound ally raid units immediately during combat; restored `bgCapture` anchor points and unskinned pooled score bars in **BG Score** while keeping 40-player Epic BG raid frames restoring reliably; fixed empty-atlas base icons and UI scale refresh on **Blitz Map**; and restricted Blitz auto-assist to actual instance raid leaders (ignoring duo-queue party leadership).
- History (`/sh` / `/mh`): added automatic post-match **Top Abilities** spell-recap backfill when Blizzard's Damage Meter unlocks after leaving PvP, plus a **Top Abilities** toggle button on full 16-player Battleground / Blitz scoreboards; prevented cross-realm namesakes from hijacking your scoreboard row when GUIDs are readable; ignored hidden score widgets; and handled single-faction scoreboard tab filtering cleanly at match end.
- Window Skins & Fonts: fixed a `SetTexCoord` Lua error on circularly masked toast icons (such as newly learned Fishing / Profession recipe alerts), and applied your chosen font to floating combat text absorb/incoming numbers when `Blizzard_CombatText` loads.

## 0.70.0
- History (`/sh` / `/mh`): added a **Delves** mode tracking standard Delve clears, **Labyrinth of Kindo'jan** runs, and **`?` / `??` Nemesis final boss** pull attempts (kills, wipes, pulls-to-first-kill, fastest kill, longest wipe, and Hall of Fame); added **Post-run personal spell recaps** (top Damage and Healing abilities on match/run scoreboards from Blizzard's Damage Meter); added a **Mythic+ Affix filter** dropdown and an **8-Dungeon Season Matrix** (`PUSH` tag on your lowest key in rotation); and expanded **Combat Logging** with per-difficulty Raid checkboxes (LFR / Normal / Heroic / Mythic) and a **Delves** toggle.
- PvP — Flag Cap, Queue Pop, Arena, BG Timers & Reminders: upgraded **Flag Cap Indicator** with a `DROPPED` auto-return countdown and 5-second `RETURNED` and `CAPPED!` banners; added a live **Queue Pop expiration countdown** (`Ready! Xs` with color-coded countdown bar) to **Queue Time & MMR**; added **Shift-click on BG Timers** bars to call remaining time in instance/raid/party chat; added optional **Arena 1 / 2 / 3** enemy name replacement on **Arena Frames** and **1 / 2 / 3** badges above enemy **Nameplates** in Arena (both off by default); added **Left / Right / Detached** castbar placement options for **Arena Frames**; and added an opt-in **Missing PvP Medallion / CC-Breaker Trinket** reminder before gates open (`Quality of Life > Reminders`, re-checking across Solo Shuffle rounds).
- Window Skins — Bags, Toasts & Raid Control Bar: added a flat **Bag Gold & Tracked Currencies** bar (`Interface > Window Skins`) with coin icons (gold, silver, and copper), Warband Bank gold, all tracked currencies right-aligned in right-to-left order, and separate gold/currency font size sliders, replacing Blizzard's default bag footer when enabled; centered individual bag window titles without the left portrait gap; compacted loot and mount toasts (`54px` height with resized `40x40` icon and centered item name) to match gold toasts; right-aligned **Group Loot Roll** buttons; added a skin and hide option for Blizzard's left-side **Party / Raid Control Bar** (`CompactRaidFrameManager`); and cleaned up Arena/Shuffle `0/6 Players Ready` widget centering.
- PvE — Mythic+ Timer HUD, Utility Bar & Spec Reminder: made the flat **Mythic+ Timer HUD** resizable with custom font sizes, `+3` / `+2` / `+1` split lines on the timer bar, and crisp green checkmarks for completed bosses; upgraded **Utility Bar** with a `Never (hidden)` visibility option (which also hides Blizzard's left-side Party/Raid control bar) and a **Vertical** layout option; shortened the Spec & Loadout reminder to `SPEC:` with auto-dismiss once a raid pull, M+ key, or PvP gates start; and hid unused party target test frames when fewer party frames are shown.
- Options, Profiles & Fonts: added **Named Profile Snapshots** (`General > Profiles`) so you can save, name, and revert profile states cleanly (using a safe reload prompt when the client blocks automatic reload); added a **Reload** button in the Options header; added crisp 1px outlines to all Options checkboxes; restored custom fonts on floating world names above characters; and tuned enemy healer detection to eliminate non-healer false positives while fixing teammate major cooldown display on Party frames.
- Stability, Combat Safety & Bug Fixes: fixed 40+ bugs across FlagCap, BGEnemies (Horde mercenary faction), BGWidgets (chained vertical widget centering & secret anchors), BGTimers (preview preserving live timers), Arena (combat-safe layout refresh), Nameplates (badge stacking), Skins (pooled toast height reuse, bag combat safety), Misc (Dungeon Teleporter alpha after combat hide, uncached trinket check), CombatLog (transient zone-in difficulty 0), MatchRecorder (Delve vs. dungeon/raid detection), and History (recap/meta cleanup on delete, detail panel bottom bounds, header spacing).

## 0.69.0
- Themes & Setup: added a **WoW Default (Tools Only)** theme (`General > Theme`, `/stinkie modules`, and the module picker) that turns off all unit-frame, bar, nameplate, font, and window-skin modules to preserve World of Warcraft's native aesthetics while keeping PvP, Mythic+, History, Reminders, Utility Bar, Battle Res, and Quality of Life tools active.
- Reminders (`Quality of Life > Reminders`): added an out-of-combat **Spec & Talent Loadout Reminder** for **Rated PvP** (before gates open) and **Dungeons / Mythic+** (before the key starts) with per-character, per-spec dropdowns populated from your saved Blizzard talent loadouts (plus `Remind to check`, `Warn: wrong spec`, and `Off` per spec); and added per-reminder **Flash & glow alert** toggles for Missing Pet, Spec & Loadout, Missing Group Buffs, Raid Soulstone, and Pre-Pull Consumables.
- Nameplates (`Nameplates > Auras & Units`): added Midnight combat-safe **Mythic+ / Raid Priority Mob** bar coloring using Blizzard's native **Boss** (`UnitIsBossMob`, magenta), **Lieutenant / Miniboss** (`UnitIsLieutenant`, purple), and **Caster** (mana-using mobs, sky blue) flags, plus a one-click **Enable M+ Priority Preset** button.
- Window Skins & Toasts (`Interface > Window Skins`): fixed **Housing Endeavor** and **Traveler's Log / Trading Post** toasts where our flat dark card was drawing in front of Blizzard's text and checkmark (now locked strictly behind Blizzard's toast strata/level, strips wide parchment backgrounds, and brightens dark ink); added a separate **Loot & minor toast size** slider alongside **Achievement toast size**; and made toasts much easier to position (preview toasts can be left-click dragged directly, and the toast mover now always appears with a live sample card in Preview Mode).
- Party, Raid & Battleground Frames: fixed a bug where entering an arena (or triggering a frame layout update) left a stuck target border on all party members until you selected a target, and kept pulsing target highlights from overriding non-targeted frames.

## 0.68.0
- PvE — Mythic+ Timer & Forces HUD, Utility Bar, Boss Frames & Reminders: added an opt-in flat **Mythic+ Timer & Enemy Forces HUD** (`PvE > Mythic+`, showing key level, countdown, `+3/+2/+1` splits, deaths/time lost, enemy forces %, and boss checklist); added an opt-in **Raid / Mythic+ Utility Bar** (`PvE > Utility Bar`, clickable Ready Check, configurable Pull Timer, and world markers 1–8 + clear); upgraded **Boss Frames** with debuffs, buffs, secret-safe raid markers, and right-click focus; added opt-in **Pre-Pull Consumables & Bloodlust** reminders under `Quality of Life > Reminders`; and fixed the **Mythic+ Dungeon Teleporter** popup (now also prints remaining cooldown when a dungeon teleport is on cooldown).
- Class Resource (Death Knight): added a 6-rune bar for **Death Knights** with individual recharge fills, spec colors, and ready-rune count.
- Party & Raid Frames (Major Cooldowns & Dispels): expanded **Unit Frames > Party** with teammate **Major Offensive Cooldowns** alongside Major & External Defensives (configurable where to show, icon size, per-row wrapping, max counts, and defensive/offensive glows, snapping cleanly next to the frame in M+ when PvP trinkets are hidden); fixed party and raid dispellable debuff icons and buff icons rendering behind the health bar; and placed live dispel health-bar tints cleanly beneath unit names and health text.
- History (`/sh` / `/mh`): fixed missing teammate specs in Mythic+ and Raid scoreboards (preferring live Damage Meter spec icons, refreshing inspect cache, and showing class icons as a fallback on older runs without saved specs).
- Window Skins, Chat & Minimap: fixed live **Achievement**, **Feat of Strength**, **Legacy**, **Guild**, **Traveler's Log**, **Dungeon**, and **Scenario** toast reskinning so Blizzard's captured setup functions use the gilded Stinkie toast; restored `AlertFrame` to its original anchor when disabling custom toast positioning; fixed the **Chat Copy** window opening blank; and hid the native 3D player arrow when the minimap is auto-hidden in arena, battlegrounds, M+, or raids.
- PvP Assist: removed the **Arena Kill (`ENEMY DOWN!`)** alert since Midnight hides enemy Feign Death from addons.
- Stability, Combat Safety & Taint Fixes: fixed over 100 bugs across 35+ modules, including restoring **Window Mover** saved window positions and scales, offsetting the Target CC icon past right-side portraits, suppressing false Reminders during active Mythic+ secret auras, exiting test mode cleanly after changing options while unlocked, keeping Party/Queue Eye/Teleporter/Battle Res/MatchRecorder safe during combat and secret values, preserving custom Cooldown bar charge counts in combat, and removing direct field writes from Blizzard's BuffFrame, Minimap, SwingTimers, WindowMover, and BGWidgets frames.

## 0.67.0
- Visual Themes: added a **Theme (look & style)** selector under `General` (`Stinkie Flat` default, or `WoW Plus` for curved metallic gold frames, glossy status bars, and obsidian-gold windows, tabs, and close buttons; reload to apply).
- Unit Frame Portraits: added customizable portraits for **Player**, **Target**, **Focus**, **Pet**, and **Party** frames — toggle on/off, **Square** or **Round**, **Left** or **Right** side, **Border** on/off, and **Flat (2D)** or **Animated (3D)** with automatic 2D fallback when a unit has no 3D portrait model available (enabled by default as Square, bordered, Flat 2D on Player, Target, Pet, and Party).
- Window Skins & Achievement Toasts: rebuilt gilded **Achievement**, **Feat of Strength**, **Legacy**, and **Guild** toasts from scratch with a crisp 3-beat fanfare animation (impact flash, metallic light sweep, and continuous counter-gliding specular rail highlights — pure GPU animations, no bounce) and updated preview toasts; added Stinkie-style corner `x` close buttons across reskinned windows and a matching maximize/minimize arrow on the Map & Quest Log; fixed achievement card bottom borders across window scales; and darkened Achievement Summary progress bars for cleaner contrast.
- History (`/sh` / `/mh`): **PvP**, **Mythic+**, and **Raid** views now default to **Current season** on open; Rating/MMR/M+ Score charts and Stats focus on your highest-rated character and spec instead of mixing alts together; renamed streak text to **Current Streak**; and fixed **Temple of Sethraliss** filtering in the current Mythic+ season rotation.
- Character Sheet, Minimap, Map & Options: fixed Character Sheet collapsed-stats layout persisting across tab switches/reopens and fixed the `<` collapse button being invisible on initial load; switched to the clean face-only Stinkie icon across the round minimap button, Options header, AddOn List, and Addon Compartment; added an **About** page at the bottom of the Options sidebar; hiding the minimap now also hides minimap coordinates (and restores them when shown again); centered World Map coordinates over the map canvas when the Quest Log is open; updated addon description to cover PvP, Mythic+, and Raids; and polished Arena, Battleground, and Blitz Map test mode rosters and paths.

## 0.66.0
- Window Skins & Toasts: added custom flat Stinkie **Achievement**, **Feat of Strength** (legendary orange), **Legacy** (purple), **Guild**, **Loot**, **Collection**, and **World Quest** toasts (with scale, drag-to-move anchor, growth direction, preview buttons, and optional automatic achievement screenshots); redesigned the **Achievements** window header (fully draggable, centered title, gold points pill), flat toast-matching **Achievement cards** (with readable completed criteria & meta components), **Summary** page (Recent Achievements & Progress bars), and **Statistics** panel; applied the plum-dark header bar across all reskinned windows plus Reputation & Currency tabs; restyled the **Hero Talent Selection** dialog, **Adventure Guide** bottom tabs, **Game Menu (Esc)**, **Game Options (`SettingsPanel`)**, **AddOns List**, **Support**, and the **Changing Talents / Activating Specialization** cast bar; and locked bottom tab labels to center across windows so selected tabs never jump.
- Character Sheet: stretched the **Titles** and **Equipment Sets** lists (and scrollbar) all the way to the bottom of the enlarged right sidebar so there is no blank space below them.
- PvE — Battle Res Button: added a standalone, movable, resizable **Battle Res** button under `PvE > Battle Res` (auto-detects Rebirth, Soulstone, Raise Ally, and Intercession; hidden on classes without one) showing available charges, recharge refill swipe, and cooldown timer when 0 charges remain, with **Show in** (`Dungeons & Raids`, `Mythic+ & Raids`, `Always`), **Only while in combat**, and **Only when a party or raid member is dead** options.
- Out-of-Combat (Sap) Indicator: added an optional out-of-combat **Sap** icon (off by default) with configurable size, anchor, and X/Y offsets across **Nameplates**, **Unit Frames**, **Arena Frames**, and **Battleground Frames** (enemy & ally).
- History (`/sh` / `/mh`): added tracking for **Abandoned** Mythic+ keys (`MatchRecorder`, on by default under `History > Mythic+`), kept separate from Depleted runs and personal records/Hall of Fame, with a one-click **Hide abandoned** toggle and Result filter (`No abandoned` / `Abandoned`).
- Tooltips: added a flat Stinkie tooltip skin (1px border, flat health bar, configurable background opacity) and Mythic+ upgrade star thresholds (`+1` / `+2` / `+3`) on tooltips.
- Performance, Taint & Bug Fixes: eliminated wasted event and per-frame work across Arena, Battleground frames, Castbars, Chat, Cooldowns, Damage Meter, Roles, Reminders, Mythic+ Teleporter, Battle Res, Overlay Castbar, and Achievement scrolling; moved Action Bar, Cooldown Manager, Damage Meter, and Tooltip state into weak-keyed tables; fixed **Skip cinematics** breaking Esc on scripted in-engine cutscenes (`CancelScene` vs `StopCinematic`); fixed target marker stacking over nameplate healer/spec icons; fixed unit frame raid target markers; and unified **Health number format** (`1M` / `1.2M` / `990,231`).

## 0.65.0
- Performance & Freezes: fixed a `script ran too long` freeze in **PvP Assist** (`ArenaAssist.lua`) where seasonal PvP title achievement scanning ran across all Feats of Strength on zone and roster events even while the PvP window was closed (now only runs when the PvP Rated tab is open, checks PvP Feats of Strength `15270` first, and caches empty results). Also eliminated redundant load-screen font rescans, minimap re-layouts, and per-zone talent loadout re-snapshots, and put idle background tickers to sleep across Action Bars, PvP Assist, Raid, Arena, Battleground frames and Quest Marker.
- Dispels (Warlock Grimoire: Imp Lord): friendly dispel borders, health bar tints, and debuff icons on **Party**, **Raid**, **Player**, and **Battleground Ally** frames now automatically detect Warlock **Grimoire: Imp Lord** and the **Singe Magic** ability it leaves behind (across all 3 specs, in both PvP and PvE), plus Raid dispel borders now include Magic crowd control.
- Tooltips & Auction House: added a compact **Last seen Auction House price** line on item tooltips (filtering out thin bait listings, stored in compact packed numbers with 60-day auto-pruning) plus a **Scan AH** button on the Auction House window and in `Interface > Tooltip`; also added a side tooltip when browsing **Premade Groups > Dungeons** showing your own M+ score and best timed key per dungeon.
- Unit Frames & Nameplates: added **Health number format** precision options (`1M` / `1.2M` / `1045K` / `990,231`) across unit frames and nameplates (alongside `None` / `%` / `HP` / `Both` on nameplates); added `Off` / `NPCs only` / `All` **Show level** choices on Enemy Nameplates and the Target frame with matching difficulty colors; and sharpened the bottom point on the tank shield icon.
- Chat: right-clicking a chat tab's **Font Size** menu now updates Stinkie UI's font size cleanly, added per-tab font size controls under `Interface > Chat > Text`, and fixed the hover **Copy** button in dungeons and PvP.
- Options, Mythic+ Teleporter & Combat Logging: added a top-level **PvE** sidebar category (`Mythic+` and `Boss Warnings`) and moved **Combat Indicator** under `Quality of Life`; fixed the Mythic+ Dungeon Teleporter missing current-season flyout spells (like Den of Nalorakk) and fixed `CombatLog.lua:44` when entering a Mythic dungeon before the key starts.

## 0.64.1
- Load screens & Fonts: faster login and zone load screens — only your active font (and the 3 tiny role symbol fonts) warm during `ADDON_LOADED`/`PLAYER_LOGIN` while the remaining optional bundled fonts warm gently in the background after entering the world, `RetryFonts` skips text already using the right font, and the Global Font pass is deferred off the synchronous login frame.
- Tooltips (Blitz / PvP): fixed `Tooltip.lua:292` secret-table errors inside Blitz when `C_LFGList` returns protected search-result tables (`ns.istable` now guards `issecrettable` and `canaccesstable`).
- History (`/sh` / `/mh`): fixed missing `?` teammate specs in Mythic+ and Raid scoreboards by mapping `C_DamageMeter`'s `specIconID` to exact spec IDs (with unique class+role fallback), added pet-to-owner attribution for Damage Meter stats, promoted **History** to its own top-level sidebar category in Options, added **Export all history (CSV)** (including boss, key level, interrupts, dispels and damage taken), and documented the `StinkieUIMatchHistory.lua` backup path.
- PvP Assist: switched the Killing Blow alert to an **Arena Kill alert** (`ENEMY DOWN!`, Arena only — disabled in Blitz and battlegrounds), triggering reliably in Midnight Arena whenever an enemy player dies on `arena1–3` (ignoring Feign Death and stealth) and showing the killed enemy's spec when names are hidden.

## 0.64.0
- History (`/sh` or `/mh`): expanded into three top-level modes — **PvP**, **Mythic+** and **Raid** — in one window that remembers the mode you last viewed, with clickable `[View]` chat links, a **Role** filter, a rolling **Last 24h** header pill that updates with your active bracket/filters, cached dropdown lists, expansion season labels (`Midnight S2`, `Midnight S1`, `War Within S3`, ...), 3 clean KPI cards in Stats, **Group by Enemy spec** and **Enemy class**, clickable scoreboard players (head-to-head popup), Solo Shuffle lobby W-L scores, and a tailored 16-card **Hall of Fame** per mode (including Peak MMR and Blitz/Shuffle/Arena switching).
- Queue Time & MMR: added a customizable **Current ratings overlay** (off by default, **Only show while in queue** on by default) showing your live current-season ratings across specs and selectable brackets (Blitz, Solo Shuffle, 3v3, 2v2, Rated BG), optional **Show alts' best ratings** in matching columns with per-rating spec icons, and special ladder rank colors (**Top 3 diamond**, **#4–12 gold**, **#13–50 pink**) plus optional `#rank` display.
- PvP Assist: added a customizable flat **Killing Blow alert** (off by default; size up to 100, optional victim name, duration, sound volume slider and **Preview sound**, defaulting to **Cash / coins** with sound off), expanded built-in sounds with 11 new WoW sound choices across the addon, and added compact seasonal title progress (`x/100`, `x/50`, `x/25`) beside ratings on the PvP Rated tab.
- Window Skins: added flat taint-safe skins for **Bags**, **Bank & Warband**, **Transmogrify**, **Dressing Room**, **Item Upgrade & Catalyst**, **Vendors**, **Mail**, **Auction House**, **Crafting Orders**, **NPC Gossip**, **Trade**, **Group Loot Roll**, **Map & Quest Log**, **Flight Map & Taxi**, **Talents & Spellbook**, **Calendar**, **Macros** (with synced tab highlights), **Ready Check & Popups**, and **Professions Book** (crisp full-color primary icons, bordered row cards, and a Secondary Professions divider).
- Tooltips & Premade Groups: added native **Mythic+ score & best key per dungeon** and **PvP ratings** (self + cached inspect, optional Shift to expand) on unit tooltips and Group Finder listings, plus inline **M+ score** (Dungeons tab) and **2v2/3v3 Arena rating** (Arenas tab) badges on Premade Groups rows.
- Quality of Life & Reminders: added a dedicated **Quality of Life > Reminders** page (all off by default, centered up to size 100) for **Missing Pet** (before PvP gates or inside instances, switching to **`SAC A PET!`** when Warlock **Grimoire of Sacrifice** is talented), **Missing Group Buffs** strip (Mythic+ and Raid only), and **Raid Soulstone** (Warlocks in Raid only); plus **Waypoints** (`/way`) and World Map coordinates integrated into **Quest Marker** (replacing Blizzard's map pin diamond), **Faster auto-loot**, **Auto-fill `DELETE`**, **Hide & disable "Clean Up Bags"**, **Max camera distance**, **Skip cinematics & movies**, **Block duels**, **Auto-accept friend/guild invites**, **Auto-insert M+ keystone**, **`!keys` responder**, and **Minimap Button Collector**.
- Unit Frames, Character Sheet, Fonts & BG Timers: added opacity, border thickness, and glow options for **Dispel** and **Target** highlights across unit/party/raid/BG frames with dispel previews in test mode; fixed Character Sheet slot icon zoom blip and added configurable character name text style (default size 15); added a live **Minimum floating world name size** slider under General; prevented **BG Timers** predicted winner/final score from appearing on Capture the Flag maps (Warsong Gulch and Twin Peaks); and started Mythic+ automatic combat logging on dungeon entry.
- Preview Mode & Options: added a **Revert** button during Preview Mode (on both the floating top bar and Options header) to undo all frame moves and exit preview, an alignment grid, Center X/Y and Reset Box controls, right-click mover jump to options, a confirmed **Reset this Page to Defaults** button at the bottom of each page, a one-click **Healer Starter** setup, a taint-free **Open Edit Mode** button, and **`www.smellystinkie.com`** in the Options header and Community links.

## 0.63.0
- Match History (`/mh`): added a new **Charts** tab (`/mh charts`) with an interactive Performance trend chart (Rating, MMR, Both, or 10-game Rolling Win % with rank milestones, hover tooltips, and click-to-open match), Play Sessions & Momentum / Tilt Detector (1st game, After win, After loss, 2+ losses; click any session to view its matches), a 7x6 Day x Time-of-Day Win-Rate Heatmap, and a toggleable Solo Shuffle 0-6 finish histogram with First-Death breakdown or Top Maps win-rate bars.
- Match History (`/mh`): upgraded the Match Detail scoreboard with `< Prev` / `Next >` match stepping, personal match notes (searchable) and star bookmarks, a **Copy summary** button for Discord, role icons, `DPS`, `Int` (interrupts) and `Disp` (dispels) columns, proportional damage/healing bars, team total summary rows, and detailed player hover tooltips (DPS, HPS, % of team damage/healing, damage taken, race, interrupts and dispels). Interrupts, dispels, and damage taken are captured automatically from Blizzard's Damage Meter when a match ends, and hero talent names are now remembered across alts.
- Match History (`/mh`): Solo Shuffle teammate, opponent, and comp stats now count each round under its actual round pairings; hero talent stats separate shared hero trees by spec (e.g. Hellcaller Destruction vs Hellcaller Affliction); days of week sort Sunday through Saturday; clicking any Match Stats row drills down into those matches; **Rated Eye of the Storm** and **Eye of the Storm** now combine into one map; active filters now show as removable chips in the top bar across every tab; and the filter reset button is now clearly labeled **Clear filters** (never deletes saved matches).
- Minimap button: added a movable Stinkie UI minimap button using the Stinkie icon (left-click: options, right-click: Match History, middle-click: Match Stats, drag around round or square minimaps), with Show/Hide, Lock, Size, and Reset position options under both General and Interface > Minimap.
- Combat Logging: automatic combat logging now starts off by default for new setups while keeping **Turn on Advanced Combat Logging** checked by default.

## 0.62.0
- Mythic+ Dungeon Teleporter: new opt-in popup (Quality of Life > Automation > Mythic+) when you join a Group Finder dungeon group for a dungeon whose Keystone Hero teleport you have learned. Click the popup to cast the teleport, see remaining cooldown if it's on cooldown, or dismiss with Esc or X. Covers Midnight Season 1 plus earlier M+ seasons, with automatic Hero's Path flyout lookup for future seasons.
- Class Resource (Shaman): added Shaman resource tracking — Elemental Maelstrom and Enhancement Maelstrom Weapon stacks now show on the Class Resource bar.
- Player frame: added **Only show power bar when using Mana** under Unit Frames > Player so specs like Shadow hide the bar while specs like Holy or Discipline show it automatically without changing options.
- Party frames: added ready check status icons (on by default, toggle under Unit Frames > Party), matching Raid frames.
- Flag Cap Indicator (Blitz): fixed enemy flag carrier distance pointing to the friendly base after Blitz's delayed map reveal; both carriers now always measure distance to their own cap point.
- Action Bars: fixed a missing-glyph rectangle (`▯`) appearing in the top-right corner of unbound action and pet bar icons when using bundled fonts.
- Match History (`/mh`): fixed Solo Shuffle round team splits staying stale from Round 1 or shifting on post-round scoreboards, waited out premature all-zero Round 1 snapshots, and summed all Damage Meter segments in a round so stealth/drink combat drops no longer lose earlier damage or healing.
- Automation (Blitz): added **Give everyone assist in Blitz (when leader)** under Quality of Life > Automation > Battlegrounds (off by default).

## 0.61.0
- Player frame: added incoming heals (heal prediction) and heal absorbs to the health bar, with an **Incoming heals and heal absorbs** toggle under Unit Frames > Player (on by default).
- Match History (`/mh`): added individual round stats for Solo Shuffle matches — click `All` or `R1`–`R6` in a match's detail view to see each round's 3v3 team split, result, duration, first death, and per-round Damage, Healing, Killing Blows, and Deaths (with sorting that keeps both teams separated).
- Cooldowns (Tracked Bars): fixed a visual bug where the flat bar background extended past the bottom and right of Blizzard's tracked buff bars on Retail and WoW Forever.

## 0.60.1
- Unit Frames (Player, Target, Focus, Party, Raid, Battleground Allies): fixed dispel tint and dispel border turning pure white instead of the dispel type's color (Magic blue, Curse purple, Disease brown, Poison green), and synced the dispel border's dimensions to the full unit frame (including power bar and resizes).

## 0.60.0
- Target & Focus frames: fixed **Dispel border when dispellable** (and dispel tint) showing a box when there is nothing to dispel — friendly targets now only check dispellable debuffs and enemy targets only check purgeable/stealable buffs, and dispel borders now draw crisp 2 px flat edges instead of a stretched square box.
- Cooldowns: automatically disables untouched pre-`0.58.0` default **Custom Cooldown Bar 2** (Warlock preset spells) in existing profiles so Warlocks no longer see overlapping icons behind Blizzard's Cooldown Manager (moved or customized bars are left alone, and entries stay saved).
- Class Resource (Druid): added a **Druid Cat Form shows** choice (`Combo points` / `Energy`) under Unit Frames > Class Resource, and registered `COMBO_TARGET_CHANGED` for target-bound combo points on WoW Forever.
- Options: kept the top **Preview** button label in sync when rebuilding the window after a global font change.

## 0.59.0
- Class Resource & Unit Frames (Druid): fixed Bear Form Rage (and secret power values in combat) showing `0` and not filling on Midnight, added target-based combo point fallback for Cat Form / Rogue on WoW Forever, and snapped player power / Druid mana bars immediately on shapeshift.
- Arena Frames: added **Castbar position** (`Below` / `On frame`) and **Reserve space below for castbar** options under PvP > Arena Frames so setting **Spacing** to `0` can stack arena frames with true zero vertical gap.
- Cooldowns: automatically disables untouched pre-`0.58.0` default Custom Cooldown Bar 1 in existing profiles so a stray trinket icon no longer lingers behind Blizzard's Cooldown Manager (moved or customized bars are left alone, and entries stay saved).

## 0.58.0
- Fonts: added 16 new bundled SIL OFL 1.1 fonts (23 total with game built-ins across condensed/display sans, modern sans, serif/fantasy, and monospace). Font names in General and Action Bars dropdowns now preview in their own typeface with a scrollbar on long lists, and bundled fonts are pre-warmed at startup so Midnight loads them reliably. **Restart the game fully after updating** so WoW picks up the new font files.
- Unit Frames (Player, Target, Focus, Pet, Party, Raid, Battleground Allies): added buff and debuff controls on Player, Target, Focus and Pet (show/hide, mine vs all debuffs, size, and placement), a "my buffs only / all buffs" filter on Raid frames, and a new dispel border highlight option alongside the dispel health-bar tint (including purgeable/stealable enemy buffs on Target and Focus). New setups now show all buffs and debuffs on Player, Target, Party and Raid frames by default.
- Druid Bear Form: Rage now shows and updates immediately on both the Player power bar (with a subtle tinted empty track so 0 rage stays visible) and the Class Resource bar.
- Nameplates: added a caster priority color (light blue by default for mana-using NPCs, with an optional toggle for enemy mana players) and a custom priority unit color list under Nameplates > Auras & Important Units.
- Cooldowns: Custom Cooldown Bar 1 now starts disabled on new setups so an unexpected trinket icon doesn't appear under Blizzard's Cooldown Manager.
- Match History (`/mh`): added a Map filter dropdown, a "This season" shortcut in the Season filter, and a Reset button. Sorting scoreboard columns inside match details now keeps your team and the enemy team separated.
- Options: added section header dividers, a clickable section jump bar on tall pages, a clickable/draggable scrollbar, and a brief highlight flash when jumping to an option from search or the jump bar.

## 0.57.0
- Options: new **Preview** button in the top header (and `/st preview`) unlocks all draggable boxes and turns on test previews across every module at once so you can arrange your whole UI in one pass.
- Player frame: power bar now shows by default for new setups, and Druid forms (Bear Rage, Cat Energy, etc.) update immediately on shapeshift. Added an option under Unit Frames > Player to show a Druid mana bar under the frame in all forms.
- Action Bars: per-bar settings (select any bar to set Show / Mouseover / Hide, its own combat / out-of-combat / arena / BG / dungeon / raid conditions, faded opacity and bar scale), plus a dedicated action bar font choice, button border thickness, and keybind / count / macro text offset sliders.
- Character Sheet: new option to show each item's durability percentage right beside its durability line.
- Friendly unit frames: fixed an error on login when initializing the new dispel health-bar tint.
- `/st taint`: now skips forbidden/secret Blizzard sub-tables instead of erroring during a scan.

## 0.56.0
- Friendly unit frames (Player, Party, Raid, Battleground Allies): new "Color health bar when dispellable" option tints the health bar in the debuff's dispel color (Magic blue, Curse purple, Disease brown, Poison green) whenever you can dispel it. Off by default.
- Action Bars: ticked mouseover bars can now hide only under chosen conditions (in combat, arena, battlegrounds, dungeons or raids) instead of always.
- Nameplates: cleared stale arena role textures between rounds so a healer cross from a previous Solo Shuffle round can't linger on a DPS slot, and expanded `/st auras` with arena role diagnostics.

## 0.55.0
- Talent Loadouts (Quality of Life): copy saved talent loadouts between characters of the same class. Every character snapshots its loadouts automatically; pick another character of your class under Quality of Life > Talent Loadouts to copy your active spec's loadouts (with an option to overwrite matching names).
- Action Bars: new setups no longer auto-hide action bars by default. Existing profiles keep their settings.
- Quest Marker: fixed Lua errors when the game reports no distance for the tracked quest or your corpse.
- Nameplates: non-player units (NPCs and pets) can no longer receive a healer cross, and `/st plates` now reports role detection details on your target for troubleshooting.

## 0.54.0
- Nameplates: in rated PvP where the game hides unit names and NPC IDs, enemy totems (Grounding, Tremor, Psyfiend...) are now highlighted while "Guardians / minor pets" is off. On by default, with a toggle under Nameplates > Auras & Important Units. Also fixed the glowing aura marker on important units when the game hides whether a unit is a player.
- Minimap: fixed "Hide header art" on patch 12.1.7, included the new event button under "Hide buttons", and prevented a hidden zone-text bar from briefly reappearing after loading screens.

## 0.53.1
- Character Sheet: shortened the "Flat look" option label so it no longer overlaps the next column.

## 0.53.0
- Battleground frames: mouseover macros and mouseover casts now work on your teammates' rows, so you can heal a teammate by pointing at their row. Enemy rows stay click to target: the game gives addons nothing to aim a mouseover at for an enemy there.
- Battleground frames: Priests get an icon with its timer on each teammate who has their Atonement. On by default, with options for its size, left / middle / right, and X / Y, under "Atonement on allies (Priests)".
- Ready for patch 12.1.7: the Inspect window keeps its Stinkie UI look after the patch, and the addon is marked as up to date for it.

## 0.52.0
- Party Frames: an icon in the middle of the health bar when a summon is pending, accepted or declined, or a resurrection is on its way. On by default, with a size slider. Raid Frames already had these.

## 0.51.0
- New: Boss Warnings (Interface), a module for the game's own boss warnings. Turn them on or off, pick which ones show (all, medium and critical, or critical only), hide the ones that aren't aimed at you, and switch the boss timeline, all from Stinkie UI. The warning text gets your font, an outline and a size for each of critical, medium and minor. Long warnings keep their size and wrap onto more lines instead of being shrunk and cut off. Moving them stays in the game's Edit Mode. This is a new file, so restart the game fully after updating.
- Nameplates: new quest mark on enemies your quests want (kill or loot), on by default. Options for its size, which side of the health bar it goes on, and X / Y.
- Chat: Tab in the chat box goes to the next chat type: Say, then party, raid, instance and guild when you're in them, then the last 5 people you whispered with. Shift + Tab goes back. A slash command still completes with Tab. On by default; the option is under Chat > Tabs.
- Chat: a whisper tab gets its earlier conversation back. The game closes whisper tabs on a reload or logout; when you next whisper that person or they whisper you, their tab comes back with what was said before. On by default, and it follows the "Keep messages" choice.
- Party Frames: the raid icon (star, skull...) can go on the top, bottom, left or right edge or in the middle, with X / Y sliders, and its size now goes from 6 to 100.
- Target and Focus frames: the buff row can be set above or below the frame, with X / Y sliders. Auto keeps it where it was.
- Automation: the "choose your reward" message is said once per quest instead of every time you talk to the quest giver.
- WoW Forever: when the game refuses the reload after a profile import or a setting that needs one, Stinkie UI now asks with a Reload button instead of failing. Your changes were already saved.

## 0.50.0
- Party Frames: dispellable debuffs can go on the health bar (bottom left corner) as well as below the frame or after the crowd control icons. New sliders set their size and move them left / right and up / down from that spot.
- Party Frames: new option for a shield icon on tanks, with a size slider.
- Raid Frames: new sliders to move the row of debuffs, and a separate size for the debuffs you can dispel.
- The default layout for new profiles is updated to Stinkie's current one (sizes, positions, fonts). Existing profiles keep their settings. Things that act for you or make noise still start off: quest and repair automation, GCD History, Quick Buy's skipped confirmations, the Error Catcher's sound, the custom queue pop sound and the Raid Frames.
- If you already use Stinkie UI: the tank shield on party frames and the party dispellable debuff size are new settings, so they start at the new default (shield on, 20 pixels). Change them under Unit Frames > Party.

## 0.49.0
- New: Error Catcher (Quality of Life), a module that stands in for BugGrabber and BugSack. Lua errors from any addon are kept quietly instead of popping up, and `/st errors` (or `/st e`) opens a window to read and copy them, by session. Options for a chat line, a sound with its own volume, opening the window on an error, and how many errors to keep. It stays off while BugGrabber is loaded.
- New: Quick Buy (Quality of Life > Automation). Shift + right click a vendor item for a box to buy any number of it: type a number, use the arrows, or press Stack or Max. It shows the total and buys without the "are you sure" popup. Options to skip that popup on ordinary purchases too, and to answer the "can no longer be refunded" question when putting an item in the warband bank.
- Queue Time & MMR: pick another sound for the queue pop from a list. The game's own sound is muted while one is chosen.
- Queue Time & MMR: options for the game's queue eye. It now stays visible when the menu icons fade, and it can be hidden, resized and moved.
- Queue Time & MMR: epic battleground and brawl queues show as "Epic BG" and "Brawl". Shorter labels on the options page, which no longer overlap.
- The Stinkie UI page in the game's own options now says what the addon is, with a clearer button to open the options, a button for the module list, and the slash commands.
- Support report (`/stinkie report`): includes Stinkie UI's errors from the Error Catcher with where they happened.
- Game Fonts: the first category button on the Premade Groups page ("Questing", "Arenas") now uses the chosen font.

## 0.48.0
- Target and Focus frames: new option to show the unit's buffs in a row of their own, everyone's or only the ones you cast, with size and count sliders. It's off by default and sits on the other side of the frame from the other aura icons.
- Party and Raid Frames: new "Target outline thickness" slider for the outline on your target.
- Nameplates: pet, guardian and totem plates could show as a very thin bar with tiny text. The game's own "simplified nameplates" setting was shrinking them. Stinkie UI now switches that off for those plates; a new option under Nameplates brings the shrinking back.
- Stinkie UI's questions (load a spec's profile, switch, copy, delete or reset a profile, import) now use the addon's own box instead of the game's popup. The game's popup is the likely cause of "tainted by StinkieUI" errors from the chat tabs in matches.
- Tooltip: fixed an error when changing a setting while the game had a tooltip locked away from addons.

## 0.47.0
- Castbars: empowered spells (Evoker) show a line where each rank is reached, with the rank's number on taller bars. It's on by default for every castbar; the option is with the castbar colors. Casts whose details the game hides show without the marks.
- Party Frames: new option to show buffs. Choose your own buffs or everyone's, on the frame's bottom right corner or in the row under it, with size and count sliders. Big defensives keep their own icon. It's off by default.

## 0.46.0
- New: Raid Frames (Unit Frames > Raid Frames), a module that's off by default. Turn it on in `/stinkie modules`. It replaces Blizzard's raid frames with flat ones you can size freely:
  - Groups as columns or rows, or one list with your own players per column and number of columns. Order by raid group, by tanks then healers then damage, or by name.
  - Health with heal prediction, shields and heal absorbs, power bars for healers or everyone, names (with a maximum length), role icons, target markers, ready checks, aggro and target outlines, and range fading.
  - Summon, resurrection and phasing icons, debuffs (all or only ones you can dispel), your own buffs, big defensives, a dispel outline, and boss debuffs the game draws itself.
  - Optional pets and main tank blocks, vehicles, a test mode with stand-in players and auras, and a mover (`/stinkie unlock`).
  - It's new and has had little testing in real raids. Report anything odd.
- Objectives: a left click on a quest in the zone-grouped quest list opens the map at that quest again, out of combat. The click is carried out by the game's own button, so it doesn't bring back the "blocked" map pin errors. In combat a click still sets the focus. Switch it off under Objectives if you only want the focus.
- Objectives: a yellow box around a quest you can complete by clicking it, and a red box around your prey hunt. Both can be switched off.
- Objectives: the focus boxes are bigger and easier to click, with a size slider.
- Quest progress text: battleground announcements ("The mine cart has arrived...") now show in the same box while you're in a battleground, in their team's color. Switch it off under Objectives > Quest progress text.
- Quest Marker: the distance is on its own line under the quest's name.
- Queue Time & MMR: the "Queued as" option now shows column names on top (Queue, In queue, Estimate, MMR, Rating) and the values lose their repeated labels.
- Party Targets: hidden in raid groups by default, with an option.
- Party Frames: a second test button shows a team of three.
- Blitz Map: teammates the game draws itself (it won't tell addons where they are) now show their names when you hover their dots.
- Nameplates: a totem that had just dropped could get the thin friendly plate and stay that way, so it never turned pink. Each new plate is now checked again a moment later. In rated PvP the game still hides totem names, so only the aura icon (Grounding by default) can mark them there.

## 0.45.0
- Options: the page list is regrouped so settings are easier to find. The groups are General, Unit Frames, Nameplates, PvP, Interface and Quality of Life. Search still finds every setting.
- Options: the old Miscellaneous page is now two pages under Quality of Life: GCD History & APM, and Automation (decor, error messages, quests, vendors, battlegrounds). Quest Marker has its own page there too, and Match History is under PvP.
- Objectives: clicking a quest in the zone-grouped quest list now focuses it, and clicking again takes the focus off. It no longer opens the map, and "View in quest log" is gone from the right-click menu. Opening the map from an addon is the likely cause of the "blocked" map pin errors in combat. Open the map yourself with M.
- Battlegrounds: when Blizzard's raid frames come back after being hidden, Stinkie UI shows them itself instead of running Blizzard's update. This lowers the chance of "tainted by StinkieUI" errors.
- An error in one part of Stinkie UI no longer stops the other parts from handling the same game event.
- APM counter: the key press count uses less CPU.
- Behind the scenes: every game function Stinkie UI calls is now checked against both game versions before a release, and a release only goes out if all tests pass.

## 0.44.0
- New: APM counter, on the Miscellaneous page (now called GCD, APM & Decor). It shows your actions per minute over the last few seconds, with your average for the current or last fight next to it. Count your casts (auto attacks and auto shots left out) or every key press. Set the text size, color and outline, choose when it shows, and drag it with `/stinkie unlock`. It's off by default.
- Match History: matches save again when the game hides names on the scoreboard. Your own line is found by its numbers, and your character name is kept from before the match. This also keeps the MMR on the queue display up to date.
- Match History: leaving a rated match while it waits for the rating change no longer loses the match. It saves what it has read. It also tries for longer, and notes why if a match can't be read.
- New: `/stinkie taint` lists the Blizzard values Stinkie UI has changed. Paste it with "blocked" or "tainted by StinkieUI" errors.

## 0.43.1
- New: move and size the yellow quest progress text ("Boars slain: 3/10"). Under Objectives > Quest progress text, tick "Move and size it" to show those messages in their own box, with its own text size, color, outline and time on screen. Drag it with `/stinkie unlock`. Red error messages stay where Blizzard puts them.
- Objectives: hovering a quest in the zone-grouped quest list shows your party's progress on it again when you're in a group.
- Arena and Solo Shuffle: the "Players Ready" line at the top is centered with the Stinkie UI font.

## 0.43.0
- Modules: Stinkie UI is now split into modules you can turn on and off. A module that's off doesn't load at all: no frames, no events, no changes to your game settings. Open the list with `/stinkie modules` or the new Modules button at the top right of the options window. Changes take effect after a reload, and the panel has an Apply & Reload button.
- New installs start with a setup screen: one button for Stinkie's Full UI (everything on), or pick the modules you want. Open it again any time with `/stinkie setup`.
- Already using Stinkie UI? Nothing changes. Every module stays on, and a chat line points you to `/stinkie modules`.
- Modules that need another one turn it on with them (Party Targets needs Party Frames, for example). Turning a module off also turns off the ones that need it, and the panel tells you which.
- Modules another addon replaces (chat, action bars, arena frames, window mover) show as off while that addon is loaded.
- When you turn off a module that changes game settings, those settings go back the next time you log in: nameplate spacing, stacking and target size, damage number tuning, chat timestamps and whisper mode, and the master volume from the queue pop sound. Settings Stinkie UI only mirrors from Blizzard's options (enemy pets and totems, scrolling combat text, cursor size and the like) stay as they are.
- Options pages of a module that's off stay in the list and in search, with a banner and a button to turn it on.
- Blitz Map is now on for new profiles.
- New: Boss Frames. Flat frames for up to five bosses, in the same look as the other unit frames: health, power, name, health text, raid marker, a castbar under each and an outline on your target. They replace Blizzard's boss frames, and test mode or `/stinkie unlock` shows stand-ins to place them. Settings are under Unit Frames > Boss Frames, or turn the module off in Modules.
- New: a profile per spec. Under General > Profile per spec, tick "Switch profile with your spec" and pick a profile for each spec, such as one for Destruction and another for Affliction. When you change spec, Stinkie UI asks before it reloads into that spec's profile, and waits until you're out of combat. A spec left on "Character profile" uses this character's usual profile.
- New: `/stinkie report`. A box to copy with your Stinkie UI version, game client, modules on and off, addons that turned a module off, other addons loaded, and recent Stinkie UI errors (also from BugSack if you use it). It leaves out character names. Paste it when you ask for help on Discord. There's a Copy report button in the Modules list and a Support report button on the General page.
- Fixed: party frames are back in Solo Shuffle. Shuffle counts as a raid group, so "Hide in raid groups" was hiding them. That option no longer applies in arenas.
- Fixed: a disconnected player's health bar now shows as a full grey bar instead of an empty one.
- Arena and Solo Shuffle: the round and wins info at the top is centered again with the Stinkie UI font.
- If a party frame hits an error during a match, the frames still show.
- Cleanup: removed a few unused bits of code.

## 0.42.5
- Cooldowns: custom bars can now show a spell only while a proc upgrades it. Add `proc:Slam` to a bar and it appears as Heroic Strike when Master of Warfare procs, and stays out of sight the rest of the time. It works for any spell that turns into another one.
- Fixed: an error in Arena.lua during matches.

## 0.42.4
- Flag Cap Indicator: the yards now count down to the base where the carrier can cap, not the one they picked the flag up from, on Warsong Gulch and Twin Peaks.
- `/stinkie flags` now shows where each flag caps.

## 0.42.3
- Blitz Map: Silvershard Mines carts now show on the map, using the game's own cart icons and turning the way they're heading.
- `/stinkie map` now lists the vehicles the game reports.

## 0.42.2
- Queue Time & MMR: the MMR change now shows real gains and losses for Blitz and Solo Shuffle. Blizzard only gives the MMR going into a match there, so the number is how far it moved since your last match, and it runs one game behind. Old +0 values from before this version are hidden.
- Queue Time & MMR: new option to set the volume of the queue pop sound. The game has no volume for one sound, so your master volume moves to that level for 3 seconds and then goes back. It's off by default, and a Play it button lets you try it.
- Match History: click a column header in match details to sort by damage, healing and the rest.
- Blitz Map: healers show as a plus in their class color.
- Blitz Map: teammate dots now draw on top of base icons.
- Nameplates: a flag carrier shows one flag icon instead of two.
- BG Score: on flag maps, Blizzard's flag row under the score bars is gone when our flag indicators are on.
- Battleground Frames: enemy roles and specs now fill in when the scoreboard arrives, without a /reload.
- Fixed: a Chat.lua error during matches, which could repeat thousands of times.
- Match History: a problem with the MMR number can no longer lose a saved match.

## 0.42.1
- Blitz Map: teammate dots now show in real matches. When the game won't give the addon someone's position, the game draws their dot itself, and that dot has no name beside it.
- Blitz Map: base names are gone, and so is their option. Small names printed on the map art itself stay.
- `/stinkie map` now opens a window you can copy the report from.
- Fixed: an error in Chat.lua when you replied to a whisper during a match. That whisper tab keeps flashing until you open it.

## 0.42.0
- New Blitz Map: the zone map for each Blitz with class colored dots and names for your team, flag and orb icons, and bases and uncapped flags. Scroll to zoom, drag to look around, Shift+drag to move the window. Each map remembers its zoom. It has a test mode, and it's off by default.
- New "BGs & Blitz" menu category holding Blitz Map, Battleground Frames, BG Score and BG Timers.
- BG Timers: Arathi Basin and Deepwind Gorge in Blitz now follow the Blitz base cycle: 30 seconds to capture, 45 seconds locked, 5 seconds until it can be taken again.
- Objectives: new "Group quests by zone" option. Zones fold with plus and minus buttons, there's a yellow button on each quest to focus it for the Quest marker, repeatable quests have a blue outline and campaign quests a purple one, and quest names keep their difficulty colors. In a dungeon or group the list folds under one Quests header.
- Objectives: the background defaults to 50% opacity and shrinks to fit when All Objectives is folded.
- Cooldowns: new option to gray out abilities you can't use right now.
- Character Sheet: picture backgrounds now reach the edge of the window, and the lines around the character area and beside the weapons are gone.
- Character Sheet: name and level sit closer together, with more space above.
- Character Sheet: the durability line gets shorter as an item wears out.
- Character Sheet: both Darken background sliders go to 1.00. New profiles start at 1.00 window opacity and 0.65 on both sliders.
- Character Sheet: the Blizzard (race) background is gone, because it didn't fit the larger window. Anyone using it moves to Flat dark.
- Nameplates: spec and healer icons no longer jump up when you target a friendly player. They stay just above the name and target border.
- Mouse circle: moves more smoothly.
- Fixed: a "Font not set" error from nameplates that only show widgets.

## 0.41.0
- Nameplates: the options are now a group of pages: General, Enemy, Friendly, Target, Icons, and Auras & Units.
- Nameplates: friendly plates have their own settings for name (first, last or both), name length, level, health percent and its text, target marker and healer cross size. Your existing plates look the same as before.
- Nameplates: friendly health bars can go up to 40 tall and 300 wide.
- Nameplates: new option to show threat % on your enemy target, above the bar on the left, center or right. Its color runs green, yellow, orange, red, with sliders for where yellow and orange start.
- Nameplates: with a target border outside the bar, the auras, threat, castbar and a name above the bar now move clear of it.
- Quest marker: no more flashing in the middle of the screen, and changes hold for a moment so brief blips don't show.
- New default layout for new profiles. Existing profiles keep their settings. Auto sell junk is on for new players; the other automation stays off.

## 0.40.1
- Fixed: scrolling combat text errors ("secret number value" in CombatText.lua), caused by the scrolling text options in 0.40.0.
- Fixed: on WoW Forever, unit frames and nameplates now show last names: Name shows First, Last and Both all work for characters with a surname.
- Scrolling combat text: Direction is one choice now (Up, Down, Arc, or heals and damage going opposite ways), and it needs a reload to change. Splitting heals and damage now works when the game hides the numbers. The gap between lines only applies to the split directions.
- Quest marker: hides when you're close to an unfinished objective, where it swung around, with a slider for how close (30 yards to start). Turn-ins always show.
- Chat: a whisper tab stops flashing once you reply.

## 0.40.0
- Chat: whispers no longer get lost. New Whispers show in option: Both (a tab for each person plus the main tab, the new default), Main tab or Own tab. Covers character and Battle.net whispers. Tab-only whispers are kept in chat history, and the whisper that opens a new tab now flashes it.
- Quest marker: also points to your corpse while you're dead.
- Scrolling combat text: options for its look on the Damage Numbers page (size, crit size, crit pop, gap between lines, outline, direction), and heals and damage can scroll opposite ways, either way round.
- Damage Numbers: a Show healing you receive option, for heals like Cannibalize. This is Blizzard's scrolling text, so it shows the other things Blizzard scrolls there too.
- Party Targets: option to sit above each party frame and follow it.
- Group leader icon option on party, player, target and focus frames.
- Chat: the social button sits level with the chat tabs (option).
- Minimap on WoW Forever: the zone bar can be hidden, Gap above the map now works on square maps and can go negative, the day / night icon goes in a corner of a square map (corner choice or hidden), and the Omnium Folio options are gone there.
- New `/stinkie tooltip` reports what the game says about the tooltip under your mouse.
- Fixed: tooltips on world objects like signs ignored your tooltip position.

## 0.39.1
- Quest marker: the off-screen arrow now sits near the edge of the screen, with a slider for the gap.
- Quest marker: hides while you're inside the quest's area with objectives left, and comes back to point at the turn-in once the quest is done.
- Fixed: on WoW Forever, the side tabs in Collections (Mounts, Pets, Toys, Heirlooms, Wardrobe) lost their icons with the flat skin, and the selected tab now shows.

## 0.39.0
- New Quest marker (Objectives page, off until you turn it on): a small nameplate in the world on the quest you're actively tracking, with the quest name and distance in yards, in place of Blizzard's diamond. It shows at long range, shrinks with distance and becomes an arrow at the edge of the screen when the spot is off screen. Works for quests ready to turn in. Height above the spot, arrow size, color and text options.
- All unit frames (player, target, target of target, focus, pet, party, party targets, arena): choose whether names show first, last or both, and an option to show level. Nameplates get the same name choice.
- Target markers: show above nameplates (on by default, with a size option), and optionally on party frames.
- New swing timer look (Castbars page): flat melee, off-hand and ranged bars on WoW Forever, with colors and text options, and an option to show them only while you're attacking. Size and position stay in Edit Mode.
- Battleground frames: option to show buffs beside each ally, or only the buffs you cast.
- Miscellaneous: new options to accept and turn in quests, repair, sell junk and release in battlegrounds, all off by default. Hold Shift at an NPC to do quests yourself; reward choices and quests that cost gold, currency or flag you for PvP stay with you.
- Miscellaneous: option to hide red error messages like Not enough mana, and their voice lines.
- Action bars: Lock buttons option, and with keybinds off they can show on the bar under your mouse.
- Damage Numbers: a Show your healing numbers option. `/stinkie dmg` also reports the font the game is using.
- New `/rl` reloads the UI. New `/stinkie quest` reports what the Quest marker can see.
- Fixed: Character Sheet window opacity did nothing with the whole-window background.
- Fixed: hiding or showing action bars on mouseover now stays changed after a reload for bars the default layout hides.
- Fixed: with Include me on, Party Targets showed your own target while you were solo.

## 0.38.0
- Performance:
  - Cursor ring: only moves when the mouse moves (it was re-placed every frame), and shows only in combat by default.
  - GCD History: stops running when no icons are on screen (it ran every frame), and is off by default for new profiles.
  - Action bar fade: does nothing when no bar is set to mouseover. Chat tab fading / flashing runs 5 times a second instead of 10. Minimap button fading only runs in mouseover mode.
  - New `/stinkie cpu`: measures Stinkie UI for 30 seconds and prints which parts use the most (events, nameplates, unit frames, castbars, timers), plus the game's own figure.
  - Your existing settings don't change; turn the cursor ring to combat-only (Cursor page) and GCD History off (GCD History & Decor page) to get the savings there.
- Match History loads the last 12 months by default (setting: 0-60 months, 0 = everything). Older matches stay saved; a Load all button in the window brings them in for that session. With a big Rated Tracker import this keeps the window's memory down.
- New Window Skins page (Miscellaneous): the flat look on Friends / Social, Group Finder and PvP, Adventure Guide, Warband Collections, Achievements, Guild and Communities, Professions, Housing Dashboard, and the Game Menu background. Each window is restyled once when it first opens. Bags, talents / spellbook and the map are left alone.
  - Title bars: a slightly darker band with a thin accent line, and the window name in the Stinkie UI font centered on the window (Blizzard left room for the portrait, so titles sat off center). Achievements: a centered two-line title bar (the name, with your points and shield under it) instead of the old banner; on the Statistics tab it says Statistics. Game Menu: flat header.
- Party frames hide while you're in a raid group (option, on by default).
- New Damage Numbers page (Miscellaneous): the Stinkie UI font for the damage and healing numbers over targets (moved here from General; needs a relog), plus height above the target, size, sideways scatter, fall speed and sideways flight, through the game's own settings. Options the game version doesn't have say so; /stinkie dmg lists them.
- Character Sheet: a thin durability line beside each item with durability: green when repaired, yellow at half, red when broken (width option).
- Damage Numbers: drives Midnight's renamed settings (the "_v2" ones, e.g. WorldTextScale_v2). Height now uses the setting that measures from the target's nameplate (WorldTextScreenY_v2, default 0.015 of the screen height); the old world-height setting didn't visibly move the numbers and is put back to its default. New Critical hits section: crit height and crit pop size. /stinkie dmg also lists every world-text setting the game has, with its value.
- Dropdowns (Match History, Match Stats and the options) close when you click anywhere else, or click the dropdown again.
- `/st` opens Stinkie UI too (same as `/stinkie`); `/st m` and `/st mh` open Match History.
- Match History: battleground and Blitz matches save the final score (Alliance - Horde, read from the score bar when the match ends) and show it on the match's page. Matches recorded before this have no score. `/stinkie score` prints what the score bar holds, for maps it reads wrong.
- Match History: MMR shows N/A when the game gave none (0 or missing), in the list, on the match's page and in the player table.
- Match Stats: the Net rating column is gone; the per-game column is now called Rating/game.
- Match History no longer records your item level, and the match page no longer shows it.

## 0.37.2
- Removes the leftover PvPDR.lua (unused since 0.32; it was still shipping in the zip). No changes in game.

## 0.37.1
- Nameplates: stacking is off by default for enemies and friendlies (plates no longer push each other apart); existing profiles are switched off once. Turn it back on under Nameplates.
- Match History: the list fills the window (22 rows, no empty space at the bottom), and the scroll bar works with the mouse: click anywhere on it to jump, or drag.
- Match History search: every word you type must match (e.g. "pinkie nagrand"), and it now also matches specs and classes ("frost", "mage"), the bracket ("shuffle"), the result ("win", "loss") and the character, as well as maps and player names.
- Match History: the Import Rated Tracker button is gone from the window; it's on the options page (Match History > History & Import).
- Options: the search box at the top of the menu has a visible outline and "Search all options..." hint; a page that fails to build no longer stops the search.

## 0.37.0
- New default layout from Stinkie's current settings: character sheet (warband camp background, 144% size, darker character area, longer item names), queue display (bigger, no "Queued as" line), objectives (bigger text, also hidden in dungeons), buff frame (also hidden in dungeons and raids), party targets on, flag cap bars, Return to Graveyard spot and more. Only new profiles start from it; your saved settings don't change. Window positions remembered by Window Mover aren't part of it.
- WoW Forever: no red "missing enchant" cross on the character sheet (Forever's enchantable slots aren't known yet; enchanted items still get the check). Forever is now also recognized by its interface number if the game's project constants are missing.
- Stinkie UI is built for Midnight and WoW Forever from one build going forward.
- Character Sheet: your name and "Level 90 ..." are centered over the character again (the window is wider than Blizzard's, so they had drifted off center).
- Character Sheet: a small arrow under the trinkets hides or shows the right side (stats, titles, equipment sets); the window gets narrower while it's hidden, and it remembers.
- Character Sheet: no more dark vertical bars beside the item columns. With the background across the window, only the name band at the top and the stat sheet get the darker shade; the item columns share the character's lighter one.

## 0.36.0
- New Tooltip page (Miscellaneous):
  - Size slider.
  - Position: at the mouse (default, offset +128 / +25, both adjustable), at a fixed spot you drag when unlocked, or Blizzard's own spot.
  - Combat: show, hide unit tooltips, or hide all; hold Shift to see them anyway.
  - Health bar on or off.
  - The unit's target: "Target: Name" in class color, or YOU in red when it's targeting you.
  - Guild rank after the guild name, separately for your guild (shown in green) and other guilds.
  - Player names in class color.
  - Spell and item IDs (off by default; handy for the spell ID lists in Stinkie UI).
  - Rated PvP hides names and classes from addons; the target line and colors are left out there.
- Character Sheet:
  - Back to "PvP 344" (compact kept everything else).
  - Window opacity 90% by default (profiles on 55% move up).
  - The chosen background now fills the whole window, not just the character: the name bar, item columns and stat sheet show it too, under a darker shade (adjustable) so text stays readable. The character area keeps its own lighter shade.
  - The window reaches further left so the gems beside the left item column sit inside it.

## 0.35.0
- Character Sheet, compact (on by default, one checkbox to go back):
  - Item names drop the set / season prefix that every piece shares ("Venomous Gladiator's Amulet" -> "Amulet", "Thalassian Competitor's Plate Sabatons" -> "Plate Sabatons") and are capped at 16 characters (slider; 0 = no limit).
  - Enchants are a small icon at the end of the item level line, a green check when enchanted, a red cross when an enchantable slot has none, instead of a whole line. (Hover the item for the enchant's name.)
  - Shorter item level line: "292 P344 C1/6" = item level, PvP item level, Champion 1/6 (track letters: Ex, Ad, V, C, H, M, in the track's color).
  - The weapons' text sits under the weapons (which move up to make room), so it no longer runs into the bottom of the side columns.
  - No text on the shirt and tabard.
  - Smaller text: 11 / 10 (was 12 / 11); profiles still on the old sizes move down.
  - Every item is two lines at most (it was three).

## 0.34.1
- Flag Cap Indicator: each flag now sits under the score of the team carrying it (a Horde player with the Alliance flag shows under the Horde bar), and keeps that side when it's the only flag out. Before, bars filled from the left, so a lone flag, for example after the other carrier died, showed under the wrong team, and the Alliance side showed a flag even when the Alliance didn't have one. Option to swap if your score shows Horde on the left.
- Flag Cap Indicator: when the map shows a flag with art that doesn't name its team (after a drop and re-pickup), it's matched to the flag last seen nearest that spot instead of being treated as a new flag.

## 0.34.0
- Nameplates: your target is now found by its nameplate frame instead of asking the game "is this unit my target", which Blitz and rated PvP answer with a hidden (secret) value. That's why friendly targets in Blitz never got the full plate. Friendly and enemy targets now get the target treatment everywhere the game shows a nameplate for them.
- Flag Cap Indicator:
  - Plain flag icon in the team color only (no more map flag art with its base), in the box and under the score.
  - Shows whenever someone has a flag, and only then: a dropped flag or a flag at home isn't shown. A known carrier whose flag the map isn't showing still gets a bar ("HAS FLAG", no distance).
  - Fixed: it waited until both flags had been picked up before turning on, so a single carried flag never showed. On Warsong Gulch and Twin Peaks it's on from the start.
  - "Sit under the score" is now locked under the score bar at exactly its width (two flags side by side split it). Only the gap below it is adjustable; the X offset and the DROPPED color are gone.
- Important units in rated PvP: the game hides unit names and NPC IDs there (confirmed in Blizzard's API documentation), so the name / ID list can't match and nothing can recolor or resize those plates. New fallback that works with hidden names: a big glowing icon on units carrying a listed aura on themselves (default 8178, Grounding Totem Effect; add more spell IDs on the Plate Auras & Units page).
- /stinkie plates now also shows whether your target's name and NPC ID are hidden, whether it's a minion, whether it counts as important, and whether its plate was found as your target.

## 0.33.0
- Fixed: "Auras cannot be accessed when secret while tainted by StinkieUI" (Edit Mode, scenario / Maw buffs) and gaps in the quest tracker after finishing a quest. Cause: the Objectives module ran Blizzard's tracker update itself and hid the tracker with Hide(), which made Blizzard's own tracker code run as Stinkie UI. It no longer calls the tracker's update code; hiding is now transparency only (it also works in combat now). New text sizes show on the tracker's next update.
- The "MovementSpeed_OnUpdate ... secret number" error in the character window came from 0.31's stat-list edit and was already fixed in 0.32.0.
- Nameplates: the healer cross never shows on classes that have no healing spec (hunters, mages, rogues, warlocks, warriors, death knights, demon hunters), whatever a role source says.
- Nameplates: important units (Grounding Totem, Psyfiend, ...) are bigger (width and height sliders, up to 3x / 4x a normal plate) with a border in the important color, and a plate is checked again when its name arrives (fresh totems often get their name a moment later, so they were missed).
- Nameplates: a friendly player you target gets the full-size plate and the target border (option).
- Nameplates: friendly flag carriers in battlegrounds and Blitz show the flag (their carry aura) where enemy carriers show the carrier icon.
- Battleground frames: teammates show their flag / orb carry aura. Temple of Kotmogu: one orb with the stack count on it, instead of an orb next to an orb debuff.
- Flag Cap Indicator: only in Warsong Gulch and Twin Peaks (no more NOT ON CAP in Temple of Kotmogu).
- Queue Time & MMR: four equal columns (bracket, time, estimate, MMR). N/A for unrated queues and for a bracket whose saved match came without an MMR; "MMR unknown" until you play a match there. Default width 440.
- Match History: rated matches wait up to ~8 seconds for the game to fill in rating and MMR changes before saving, so wins and losses no longer save as +0. An MMR of 0 from the game is saved as "no MMR".
- Match History: the search box also narrows Match Stats groups (search a player while grouped by teammate or opponent to get that player's row). New grouping: Map + faction (battlegrounds). Delete match and Delete all are removed.
- Options: a search box at the top of the menu finds any page or option and jumps to it.
- Arena frames: big DEAD across a dead enemy's frame, and FEIGN for Feign Death when the game reports it (size option).
- Arena / Solo Shuffle info (round 3 of 6, timer): its own position and size, and the Stinkie UI font and text size (BG Score page).
- Party frames: your own frame only shows while you're in a group. Party members out of sight (another zone, far away) no longer show odd buffs like Enlisted; their icons come back when they're near.
- Action bars: the vehicle / taxi exit button stays visible when Action Bar 1 is faded.

## 0.32.0
- Fixed: in Solo Shuffle and Blitz the character window broke (no stats, titles or equipment sets, gear couldn't be changed). Almost certainly caused by Stinkie UI editing Blizzard's stat list to show stats at 0: that tainted it, and in rated PvP the game's hidden stat values then made Blizzard's own code fail. Stinkie UI no longer touches that list; stats at 0 and movement speed are now its own rows under Blizzard's list, and are skipped in rated PvP where the numbers are hidden.
- Match History: queue time for every new match, counting only the time you spent waiting outside other matches (a Blitz queue that runs on while you play a Shuffle doesn't count that Shuffle). New Queue column in the match list, Avg queue in Match Stats, and the average in the summary. Imported Rated Tracker matches keep their queue times.
- Queue Time & MMR: the spec icon you're queued as on each queue, a "Queued as" line on top (both optional), and hidden while you're in an arena or battleground (optional). Solo Shuffle and Blitz MMR come from the spec you queued as. No match yet in a bracket or spec: "MMR unknown, play a game". Default width 360 (was 300).
- Character Sheet: hovering a stat also highlights that stat's row. Equip and Save buttons and the three side tabs (stats, titles, equipment sets) are flat in Stinkie UI's style.
- New Buff Frame page (Miscellaneous): Blizzard's buff and debuff icons get zoomed icons, a 1px border and your fonts for duration and stack count. Auto hide in arenas and battlegrounds (on by default), dungeons, raids, in combat or always; debuffs only if you choose; mouse over the spot to see them. Layout stays in Edit Mode.
- Arena frames: the border on your target is thicker (3 px, outside the frame) with thickness and color options.
- Removed the personal DR timers from PvP Assist.

## 0.31.0
- New Window Mover (Miscellaneous), replacing BlizzMove: drag Blizzard's windows by any empty part of them, Ctrl + mouse wheel over a window to make it bigger or smaller. Positions and sizes are remembered across sessions (or just until logout) and put back whenever the window opens or Blizzard re-arranges its side panels. Alt + right-click resets one window; a button resets them all. Optional key to hold while dragging; add any other window by name. Windows Blizzard protects (spellbook, map) only move out of combat. It switches itself off while BlizzMove is enabled, since both would fight over the same windows: disable BlizzMove to use it.
- The character and inspect window sizes are the same setting in Window Mover and on the Character Sheet page.

## 0.30.0
- Match History window: drag the bottom-right corner to resize it; its size and position are remembered.
- Queue Time & MMR: shows how much your last game changed your MMR (+73 in green, -40 in red). Solo Shuffle and Blitz use your current spec's last game.
- Character Sheet: roomier layout. The window and character area are wider and taller, with more space between item slots and between the weapons (adjustable, or off). Item text is wider to match.
- Character Sheet: gems and empty sockets sit beside each icon on the outside (above the weapons) instead of in the text.
- Character Sheet: window size is re-applied every time the window opens, so a resize sticks. Default window opacity is 55% (profiles still on 95% move to 55%).

## 0.29.0
- Match Stats: click any column heading to sort by it; click again to reverse. (Replaces the Sort dropdown.)
- Match Stats: new groupings, Opponent (every enemy you've faced, like Teammate) and Faction (the side you fought on in Blitz and battlegrounds; arenas have no sides).
- Match History: a "my spec" filter in the top bar, so e.g. grouping by map shows how one spec does on each map.
- Match History: skirmishes, brawls and unrated games (battlegrounds, Solo Shuffle, Blitz) are no longer saved. Each can be turned back on. Matches already saved stay.
- Character Sheet: item level and PvP item level are on the same line as the upgrade track.

## 0.28.1
- Fixed: the character window's item details stopped after the first slot ("CharacterSheet.lua:291: attempt to call a nil value").
- Character Sheet: every secondary and tertiary stat (crit, haste, mastery, versatility, leech, avoidance, speed) now shows even at 0, plus a movement speed row. Option to hide the ones you have none of (Blizzard's default).
- Character Sheet: PvP item level only appears on items (and in the overall line) when it differs from the normal item level. Item levels refresh on their own when they change, including entering and leaving PvP.

## 0.28.0
- Character Sheet: flat look for the character and inspect windows. Blizzard's frame art, portrait, marble background, slot frames and stat-pane gradients are gone; flat window and tabs with 1px borders, zoomed item icons with a border in the item's quality color, thin accent lines under the stat headings. Both windows are bigger by default (120%) and can be resized with a slider or by dragging the bottom-right corner.
- Objectives: flat headers (thin accent line instead of the gradient), flat progress bars with a 1px border, quest item buttons with zoomed icons. The background now defaults to 0% opacity (profiles still on 0.27's 50% are moved to 0%).
- Fixed: the Rated Tracker import stopped partway with "integer overflow attempting to store 4294967295". Values Rated Tracker saved as "unknown" (4294967295) are now treated as missing, very large numbers are saved safely, and a match that can't be converted is skipped instead of stopping the import. Run the import again: matches already brought in are skipped.

## 0.27.0
- New Flag Cap Indicator (BG Score page): Warsong Gulch and Twin Peaks show each flag that's out under the score: the carrier, yards to their cap spot, and ON CAP (flashing) / NOT ON CAP / DROPPED, plus seconds until they reach the cap. Size, width, layout, colors, fonts and position are all adjustable; it can also be moved anywhere. Cap spots are learned from where each flag is picked up and remembered per map.
- New BG Timers page: bars for assaulted bases, the predicted winner and final score, and your next resurrection while dead. Each kind can be turned off. Base capture times are set per map (Arathi Basin, Battle for Gilneas and Deepwind Gorge at 60 s to start).
- New Match History (/mh): every arena, Solo Shuffle, Blitz, rated BG, skirmish, battleground and brawl is saved when it ends, with rating and MMR before and after, comps, talents and every player's full scoreboard line. Browse and filter matches, open any match's scoreboard, and see Match Stats: win rates with a 95% range by map, comp, spec, teammate, hero talents, MMR, length, time of day and weekday, plus rating trend, streaks and CSV export. The window is its own addon (StinkieUI_History) that only loads when opened.
- Match History: import your Rated Tracker history (Match History page, the /mh window, or /mh import). Rated Tracker has to be enabled for that session; its files aren't changed and matches already saved are skipped. Imported matches show what Rated Tracker didn't record (hero talents, PvP talents, item level) as "not recorded", and keep its queue times and Solo Shuffle round details (teammates and first death per round). Single Shuffle rounds it had filed as 2v2 / 3v3 games get their own "Shuffle rounds (imported)" bracket.
- New Queue Time & MMR (Match History group): while you're queued, each queue's bracket, time waited, Blizzard's estimated wait and your MMR (and optionally rating) in that bracket. Movable, resizable, optional background and border. MMR is from your last match in that bracket on that character, since the game only reveals MMR at the end of a match.
- New Character Sheet page: beside each item on your character window (and when inspecting others) its name or upgrade track ("Mythic 6/6" in the track's color), item level, PvP item level for gear that scales in PvP, gem icons (empty sockets too), and the enchant, or "Enchant Missing" in red on helm, shoulders, chest, legs, boots, rings and weapons. Backgrounds: any warband camp, flat dark, Blizzard's, or any texture / atlas, with adjustable darkening. Hovering a secondary or tertiary stat highlights the items that have it. Item level to two decimals, with overall and PvP.
- New Objectives page (Miscellaneous): font sizes and outline for the quest / objective tracker, scale, a flat background with opacity (Blizzard's off), and hiding it in arenas, battlegrounds, raids, Mythic+ or other dungeons.
- New Party Targets frames (Unit Frames > Party Targets, off by default). Blank in arenas and battlegrounds, where Blizzard blocks party targets, so hidden there by default.
- Default settings updated to Stinkie's setup: Flag Cap Indicator side by side, 229 x 40, larger text, green ON CAP / red NOT ON CAP, yards instead of NOT ON CAP; BG Timers 270 x 26 with bigger text. Existing profiles are unchanged.
- Options reorganized: Unit Frames is one group (Player, Target, Target of Target, Focus, Pet, Party, Party Targets), Miscellaneous holds GCD History & Decor, Minimap, Damage Meter and Objectives, Match History holds History & Import and Queue Time & MMR, and pages are renamed Arena Frames, Battleground Frames and Combat Indicator. The "hide Blizzard raid frames" option moved to Battleground Frames.

## 0.26.1
- Default settings updated to Stinkie's current setup: bigger Big Debuffs (60 px, 3 crowd control icons), Howl of Terror added to DR timers, XP / honor bars on mouseover, wider nameplates (210) with larger target arrows and healer crosses, nameplate stacking tuned (spacing 0.6, slide speed 0.05), battleground frames lower with softer out-of-range fading, larger chat text (19), Command Demon on cooldown bar 1. Existing profiles are unchanged.

## 0.26.0
- PvP Assist: DR timers for your own crowd control (Fear by default; add Mortal Coil or others by spell ID and DR category). When your CC lands, the enemy's nameplate and a movable list show the DR window counting down, marked 50% (next one is half length) or IMM (immune). The game hides real DR in Midnight, so this is an estimate from your casts: 20 s reset after the CC (patch 12.1), assuming it ran its full length.

## 0.25.1
- Custom cooldown bars: spells that change into another spell (Command Demon and other overrides) now show the current spell's icon and cooldown, including pet abilities, which report their cooldowns through the pet bar. Updates when you summon a different demon.

## 0.25.0
- Party crowd control icons and the Healer in CC warning glow bright blue (pulsing) when the crowd control is a Magic debuff, i.e. one Singe Magic or another magic dispel can remove. Works in arena: the game itself picks the glow per dispel type. Toggle on the PvP Assist page (/reload to apply).

## 0.24.0
- Nameplates: stacking controls. Turn stacking on or off for enemies and friendlies, set the stacking box height (how far stacked plates climb), and, where the game still has them, vertical spacing, slide speed and distance from the screen top. /stinkie plates lists what this game version supports.

## 0.23.0
- Big Debuffs: crowd control and defensives / offensive cooldowns are now two rows, each placed left or right of the nameplate (default: defensives / offensives left, crowd control right). On the same side, crowd control sits next to the bar.

## 0.22.1
- Fixed: Blizzard Cooldown Manager rows didn't center when the bar is positioned by its left or right edge in Edit Mode (Blizzard shrinks the bar to the icons showing). Rows now center on the full bar as placed in Edit Mode.

## 0.22.0
- Target and focus frames: elite / boss star (gold; silver for rares), with size and corner options.
- Orb carrier icon redrawn as a Temple of Kotmogu style ball (soccer-ball panels, shading and shine), on nameplates and battleground frames.
- Flag / orb icons over nameplates sit just above the name instead of above the icon slot. New position choice (above name / left of bar / old spot) and X / Y offsets.
- Nameplate spec icons no longer have a border (it showed as an empty box when there was no icon).

## 0.21.1
- Fixed: pinging a Stinkie UI unit frame could leave the ping cursor stuck (you couldn't click anything until you pinged again). When the game hides the unit's identity from addons, the frame now declines the ping instead of breaking Blizzard's ping code.

## 0.21.0
- Arena Assist is now PvP Assist (your settings carry over).
- New Big Debuffs: crowd control (Fear, Mortal Coil, stuns...), major defensives and offensive cooldowns shown big to the right of enemy nameplates, with size, count, offset and glow options. By default they're no longer repeated in the small aura row.
- Action bars: the XP / honor bar (and the second status bar) can be set to show only on mouseover.
- Battlegrounds: Blizzard raid frames hide automatically in Blitz and battlegrounds up to 15 players (not in 40-player ones). Toggle on the Battleground Score page.
- Battlegrounds: out-of-range fading follows the game's range updates and re-checks 10 times a second (was 4).
- Combat logging: turns on once per instance and prints one message (was 3 or more).
- Nameplates: target arrow size up to 80.
- Fixed: an error while restyling aura icons in town after a match (icon width can be a hidden value).

## 0.20.2
- Fixed: after a /reload inside an arena or Solo Shuffle, party frames vanished and Precognition / enemy kick tracking stopped for the rest of the match. Blizzard locks aura icons against addons while auras are secret; Stinkie UI now styles icons fully when they're created and saves any later restyle until the match ends.
- Fixed: font refreshes no longer error on aura icon text during matches.
- Nameplates: a plate whose unit changes sides (Solo Shuffle rounds, arena gates) is set up again, so enemy plates get their auras and castbar.
- New: /stinkie auras prints how your target's nameplate aura icons are set up.

## 0.20.1
- Default settings updated to Stinkie's current setup, now including chat (17 px text, no brackets, "From" whispers, whispers in their own tab, 12-hour timestamps), GCD History on, decor auto-confirm on, larger cooldown numbers, and slightly bigger battleground titles. Existing profiles are unchanged.

## 0.20.0
- New Chat page: flat chat windows and tabs, font / size / outline / spacing, messages kept across reloads and into your next login, copy window, timestamps (HH:MM or HH:MM:SS, in the line or in their own column), short channel names, no brackets, no realm names, sender levels, class colors, colors per chat type and channel, whispers in their own tab, flashing tabs, hide until mouseover.
- New Miscellaneous page: GCD History and Auto-Confirm Decor Purchases.
- Action bars: show or hide cooldown numbers, and set their size.

## 0.19.3
- CurseForge and Wago project IDs added for automatic uploads.

## 0.19.2
- Default layout is now Stinkie's own setup (sizes, positions, fonts, glows). Existing profiles are unchanged.
- Enemy kick timers use a rewritten interrupt table: Shadow Silence 30 s and Counterspell 24 s.
- YouTube link on the General page.
- Battleground title size: one setting (Horde / Alliance title).

## 0.19.1
- Countdown text size for Arena Assist and party CC / trinket icons.
- Nameplate name length moved to its own section.

## 0.19.0
- Party test mode: in range, looping casts. Trinket side option. Debuffs toggle keeps crowd control.
- WoW Forever support.
