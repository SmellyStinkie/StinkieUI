# Stinkie UI: notes for AI coding agents

Stinkie UI is a flat, PvP-first, all-in-one UI addon for World of Warcraft by Stinkie
(twitch.tv/smellystinkie). It covers unit, party, raid, arena and battleground frames, nameplates,
castbars, chat, cooldown bars, BG timers, match history and many small quality-of-life features.
One build ships to two game versions:

- **Midnight** (retail 12.1.5 and 12.1.7, Interface 120105 and 120107)
- **WoW Forever** (Interface 16001). `ns.IS_FOREVER` is set from the project constants, with a
  fallback to the build's interface number (10000-19999).

Published on CurseForge (project 1780262), Wago (rNkgx3Na) and GitHub Releases by the GitHub
Actions workflow in `.github/workflows/release.yml` when a `v*` tag is pushed.

Machine-specific notes (local paths, current state) live in `LOCAL_HANDOFF.md`, which is in
`.gitignore` and must never be committed. Personal agent notes (`CLAUDE.md`, `.claude/`) are also
local only.

## 1. Rules that never bend

- **Only original code.** Reading other addons or Blizzard's UI source for API facts is fine;
  copying their code is not. No libraries are bundled (LibSharedMedia is used only if another addon
  already loaded it).
- **Author identity.** The author is "Stinkie (twitch.tv/smellystinkie)". Never put the owner's
  real name, character names, account folder names, e-mail addresses or local paths anywhere in
  the addon, the repo, commit messages, changelogs or shared documents. Before every release, scan
  the staged diff for personal information. Commits are authored as "Stinkie" with a GitHub
  no-reply address.
- **Edit and test only by default.** By default, only edit files and run `python dev/tests/run.py`
  so Stinkie can test live with `/reload`. Never commit, push, bump versions, or tag unless
  Stinkie explicitly asks.
- **Releases are batched.** Don't bump the version, edit the changelog or suggest a release after
  each change. Wait until Stinkie calls for one.
- **How to report.** Plain words, conclusion first, precise and direct. Make the change rather
  than describing it. Label anything not actually checked in game as unverified: passing tests do
  not prove it works in game.
- **Preset rule.** The default layout carries looks, sizes and positions only. Anything that acts
  for the player or makes noise (automation, sounds, skipped confirmations, raid frames) stays off
  for new players.

## 2. Design philosophy

- **Flat look:** solid colors, 1px borders, zoomed icons, one font everywhere.
- **Restyle Blizzard, don't replace it,** wherever Blizzard's frame already does the job (chat,
  action bars, buff frame, damage meter, objective tracker, boss warnings, character window).
  Position and size of those stay in the game's Edit Mode. Own frames are built where Blizzard's
  can't be bent (unit, party, raid, arena, battleground frames, nameplate contents).
- **Modular.** Every feature is a module the player can switch off; a module that's off costs
  nothing. Each module also steps aside when a well-known addon that does the same job is loaded
  (for example Bartender, ElvUI, Chattynator, BugGrabber).
- **Cheap.** No per-frame work unless something is visibly animating. `/stinkie cpu` profiles it.
- **Options in plain words,** written for players, not programmers.

## 3. Midnight (12.x) API rules: secret values and taint

### Secret values

- Many values are "secret" in combat and in PvP instances: unit names, auras, health, some
  scoreboard and widget values, sometimes text width.
- Test with `issecret(v)` before comparing, doing arithmetic, using it as a table key, concatenating
  or branching on it. Every file that needs it starts with `local issecret = ns.issecret`
  (`ns.issecret` is the game's `issecretvalue`). Forgetting that local makes `issecret` nil.
- A secret value can still be passed straight to widget setters (`SetText`, `SetValue`,
  `SetMinMaxValues`, and the `SetAlphaFromBoolean` family for secret booleans). Drive bars with
  duration objects and colors with booleans (see `Castbar.lua`).
- Check each API's documentation flags: `UnitName` is SecretWhenUnitNameIdentityRestricted,
  `UnitCreatureID` is SecretWhenUnitIdentityRestricted, `UnitIsUnit` is
  SecretWhenUnitComparisonRestricted.
- Addons can't read auras in live PvP. Aura icons go through Blizzard's aura container
  (`Auras.lua`: `ns.CreateAuraContainer`, `ns.SetAuraUnit`, `ns.SetAuraGroupFilter`,
  `ns.SetAuraGroupCandidates`, `ns.RestyleAuraButtons`), which picks and draws them securely.

### Taint

- **Never edit Blizzard tables.** Editing `PAPERDOLL_STATCATEGORIES` once broke Blitz and Solo
  Shuffle.
- **Never call Blizzard update or layout functions** (`ObjectiveTrackerManager:UpdateAll`,
  `CharacterFrame:Expand` / `Collapse`, tracker `Update`...). One reviewed exception exists: the
  chat edit box's own `UpdateHeader`, called through `pcall` for Tab cycling in `Chat.lua`.
- **Never `Hide()` Blizzard Edit Mode frames.** Change alpha or move anchors instead.
- **Never write fields into Blizzard frames.** Keep what you need in your own weak-keyed tables
  (see `BossWarnings.lua`).
- Do instead: alpha changes, own frames, and post-hooks with `hooksecurefunc` or
  `frame:HookScript`. Guard every hook on the target existing (`if _G.Name then`), because
  functions move between patches.
- **Protected work goes through `ns:RunOOC(fn)`** (runs now, or when combat ends): anything that
  shows, hides, moves, sizes or sets attributes on secure frames.
- Frame attributes carry no taint, so secure frames are configured with `SetAttribute` out of
  combat.
- `dev/tests/check_api.py` fails the test run on any call into Blizzard's Lua functions that
  hasn't been reviewed. Use C APIs (`C_*`, `Unit*`); a reviewed exception goes in
  `dev/tests/api/reviewed.txt` with its reason.
- `/stinkie taint` lists Blizzard values the game has marked as written by Stinkie UI.

### Secure frame rules

- Click-to-target rows and unit frames are secure buttons. Their `unit`, `type` and `macrotext`
  attributes can only change out of combat.
- A frame with a `unit` attribute is that unit to the game, so `[@mouseover]` macros work on it.
  Arena, party and unit frames get it in `UF.Dress`; ally battleground rows get the teammate's
  full name (a valid unit id for group members, and stable when raid slots shift).
- Enemy battleground rows have no unit token at all. They target with `/targetexact Name` and
  can never support mouseover. Don't try.
- Compound tokens (`party1target`) are refused inside arenas and battlegrounds and have no events
  (`PartyTargets.lua` polls and hides there).
- Raid frames use the game's own secure group header to build unit buttons; boss frames use unit
  watch, so both keep working in combat.

### Gotchas already solved here: don't regress them

- **Whisper tabs can't be reopened at login.** That needs `FCF_OpenTemporaryWindow`, a taint risk.
  Instead the earlier conversation is put back when the tab next opens (`CH.OnTemporaryWindow`).
  Stinkie accepted this.
- **Tab cycling in chat** defers one frame (`C_Timer.After(0)`) after `ChatEdit_CustomTabPressed`
  and sets the edit box's `chatType` / `tellTarget` attributes.
- **Boss warning text** is restyled only in a post-hook on each text's `Init`; the game's own font
  is remembered per text so "the game's" can be restored. Long text is un-shrunk and wrapped
  (`BW.Fit`), skipped when the width is secret.
- **12.1.7** moved `InspectPaperDollFrame_OnShow` onto the frame; `CharacterSheet.lua` hooks
  either. `CHARACTERFRAME_EXPANDED_WIDTH` is gone; the code falls back to 540. Retail still uses
  `CharacterStatsPane` (the new scroll-box pane is for another game type).
- **Objective tracker (since 0.33):** never call its update code; the quest list only re-anchors
  Blizzard's sections after Blizzard's own layout (`Objectives.lua`, `QuestList.lua`).
- **Floating combat text and world name fonts** are read once while the world loads, so they are
  set at `ADDON_LOADED` and take a relog.
- **Battleground chat is hidden from addons** during a match; BG timers work from widgets and map
  data instead.
- **Reload can be refused** on WoW Forever; `ns.Reload` falls back to a dialog with a Reload
  button.
- **A game setting a module forces** must be remembered with `ns.Modules.Remember(id, cvar)`
  before the write, so it is put back once the module is off.
- **Party role, spec and name data** in Blitz is partly hidden: specs show as text, roles as
  symbols from two small bundled fonts.

## 4. Architecture

Everything hangs off the addon namespace: every file starts with `local _, ns = ...`. No globals
except saved variables, slash commands and the addon compartment function. Modules talk to each
other only through `ns` (for example `ns.UF`, `ns.BGEnemies`, `ns.Modules`) and never assume
another module is on: check `ns.Modules.Loaded(id)`.

### Core services (`Core.lua`)

| Service | What it does |
| --- | --- |
| `ns:On(event, fn)` | Event dispatcher; one shared frame. Handlers get `(event, ...)`. |
| `ns:RegisterModule(name, mod)` | Registers a module table with `Init` and `Refresh`. Last line of each file. |
| `ns:RunOOC(fn)` | Runs now, or when combat ends. |
| `ns.defaults` | Every setting and its default. Defaults for features in new files must live here. |
| `ns.db` | The active profile (defaults filled in). Modules read `ns.db.<section>`. |
| `ns.DB_VERSION` + `Migrate` | Bump and add a step **only** when an existing released default changes for people who already have the addon. New keys need no migration. |
| `ns:ExportProfile` / `ns:ImportProfile` | `STINKIEUI1:` strings. |
| `ns.Error(err)` | Reports an error caught in a `pcall`; recorded for `/stinkie report`. |
| `ns.GetFontPath`, `ns.OutlineFlags` | The chosen font and outline flags. |
| `ns.issecret`, `ns.IS_FOREVER`, `ns.Reload`, `ns:Print` | Helpers. |
| `ns.profile` | CPU profiler behind `/stinkie cpu`. |

Startup: `ADDON_LOADED` loads the store and sets `ns.db`; at login each module whose entry in
`Modules.lua` is on runs `Init` once. `Refresh` re-applies settings and is called after any option
changes, so it must be safe to call repeatedly.

### Module registry (`Modules.lua`)

`M.LIST` entries: `id`, `name`, `desc`, `category` (Unit Frames, PvP, Interface, Quality of Life),
`files` (the names passed to `RegisterModule`, not file names), `pages` (options pages it owns),
`enabled` (settings sections with their own "enabled" box), `requires`, `conflicts`, `available`.
**A new module needs an entry here, or it is treated as core and always loads.** The player's
choices are per profile in `ns.db.modules[id]` and take effect on `/reload`. Always-on core:
options, profiles, fonts and media, slash commands, roles, castbars.

### Load order and what each file owns (`StinkieUI.toc`)

A new `.lua` file must be added to the toc, and the game needs a **full restart** (not `/reload`)
to see a new file or any toc change. Say so in the changelog when a release adds a file.

| File | Owns |
| --- | --- |
| `Core.lua` | Namespace, events, defaults, migrations, profiles, export/import, slash commands, movers, profiler |
| `Preset.lua` | Default layout for new profiles: only values that differ from `ns.defaults`. Generated by `dev/tools/make_preset.py` |
| `Fonts.lua` | Chosen font on Blizzard's font objects (module "GlobalFont") |
| `Widgets.lua` | Shared flat widgets: bars, 1px borders, text, color helpers |
| `Modules.lua` | Module registry and the module picker |
| `Report.lua` | `/stinkie report` and the Error Catcher (module "Errors") |
| `Castbar.lua` | Castbars used by the frame modules (secret-safe) |
| `SwingTimers.lua` | Flat look for Blizzard's swing timers |
| `Auras.lua` | Aura icons through Blizzard's aura container |
| `Roles.lua` | Who is a healer (group role, scoreboard, inspect) |
| `UnitFrames.lua` | Player, target, target of target, focus, pet (`ns.UF`) |
| `ClassPower.lua` | Class resource bar |
| `Party.lua` | Party frames (built on `ns.UF`) |
| `Arena.lua` | Arena frames arena1-3 |
| `ArenaAssist.lua` | PvP Assist (settings key stays `arenaAssist`) |
| `BGEnemies.lua` | Battleground team frames, enemy and ally (`bgEnemies`, `bgAllies`) |
| `BGWidgets.lua` | Battleground score widgets |
| `FlagCap.lua` | Flag Cap Indicator |
| `BGTimers.lua` | Base timers, predicted winner, resurrection wave |
| `BlitzMap.lua` | Blitz Map window |
| `MatchRecorder.lua` | Saves one compact line per finished PvP match |
| `QueueInfo.lua` | Queue Time & MMR |
| `PartyTargets.lua` | Party members' targets |
| `Raid.lua` | Raid frames (secure group header) |
| `BossFrames.lua` | Boss frames boss1-5 |
| `Minimap.lua`, `Chat.lua`, `Buffs.lua`, `Tooltip.lua`, `Objectives.lua`, `QuestList.lua`, `ActionBars.lua`, `DamageMeter.lua`, `BossWarnings.lua`, `CharacterSheet.lua`, `Skins.lua` | Restyles of the matching Blizzard UI |
| `Misc.lua` | GCD History, APM, automation (quests, repairs, junk, Quick Buy) |
| `QuestArrow.lua` | Quest marker and off-screen arrow |
| `DamageText.lua` | Floating damage numbers |
| `WindowMover.lua` | Drag and scale Blizzard windows |
| `Nameplates.lua` | Nameplates |
| `Cooldowns.lua` | Cooldown Manager centering and custom cooldown bars |
| `Cursor.lua`, `Combat.lua`, `CombatLog.lua` | Cursor ring, combat indicator, automatic combat logging |
| `Options.lua` | Options window (loads last). Pages are `Build...Page` functions; the navigation list is at the bottom; `ShowPopup` is the shared dropdown. Page helpers: `page:Header`, `Check`, `Slider`, `Choice`, `Note`, with `Getter(section, key)` / `Setter(section, key)` |

`StinkieUI_History/` is a separate load-on-demand addon (the `/mh` window): `Data.lua` (archive and
stats, pure Lua), `Import.lua` (one-time Rated Tracker import), `UI.lua`. It ships as its own
folder through `move-folders` in `.pkgmeta`.

## 5. Saved variables

Declared in the toc files.

| Variable | Scope | Shape |
| --- | --- | --- |
| `StinkieUIDB` | account | `{ profiles = { [name] = settings }, chars = { ["Name - Realm"] = profile name }, specProfiles = { [character] = { enabled, [spec index] = profile name } }, lastSpec = { [character] = spec } }`. An old flat table is moved into the default profile on load. |
| `StinkieUIMatchInbox` | account | Match lines waiting to be moved into the history archive |
| `StinkieUIChatHistory` | per character | Chat messages and whisper conversations kept across reloads |
| `StinkieUIMatchHistory` | account (History addon) | Archive of compact match lines plus a shared string table |

A profile (`settings`) is `ns.defaults` with the player's changes: `version`, global look (`scale`,
`font`, `globalFont`, `combatTextFont`, `worldNameFont`, `classColorHealth`, `colors`), `modules`
(module choices), and one section per feature: `units`, `party`, `raid`, `bossFrames`,
`partyTargets`, `arena`, `arenaAssist`, `bgEnemies`, `bgAllies`, `bgWidgets`, `flagCap`,
`bgTimers`, `blitzMap`, `matchHistory`, `queueInfo`, `nameplates`, `classPower`, `combat`,
`swingTimers`, `actionBars`, `cooldowns`, `chat`, `minimap`, `buffs`, `tooltip`, `objectives`,
`character`, `skins`, `damageMeter`, `bossWarnings`, `damageText`, `windowMover`, `errors`, `misc`,
`cursor`, `combatLog`.

**Match line codec (`MatchRecorder.lua`, `C.TOP` / `C.PLAYER`): only ever add new fields at the
end, and never remove one.** Saved lines are positional, and the player list is always the last
part of a line.

## 6. Coding conventions

- Lua 5.1, tabs for indentation, no libraries, no globals.
- Each file opens with a header comment saying what it does and which taint rules apply to it;
  keep those headers accurate.
- A module is a local table with a short name (`BG`, `CH`, `UF`), exposed as `ns.<Name>`, with
  pure helper functions exposed on it so the tests can call them (`BG.AtonementPoint(c)`).
- `local function cfg() return ns.db.<section> end` at the top of each module.
- Comments explain why, in plain words. Option labels and notes are written for players.
- Wrap hook bodies that touch Blizzard objects in `pcall` and send failures to `ns.Error`.
- Never edit `Preset.lua` by hand; regenerate it:
  `python dev/tools/make_preset.py export.txt Preset.lua`.
- Line endings are mixed (some files CRLF); keep each file's existing endings.

## 7. Testing and checks

```
pip install lupa cbor2
python dev/tests/run.py
```

It must end `N passed, 0 failed` and the API check must report `0 new problems`. There is no
separate linter; this run is the check.

- `dev/tests/mock.lua` is a fake WoW client. Add stubs when new code calls an API it doesn't know.
  Quirks: unknown ALL_CAPS globals return their own name as a string; `Frame:GetPoint()` returns
  fixed values (override `SetPoint` in a test to capture); the mock player is a Warlock.
- `dev/tests/tests.lua`: add checks for new logic. `dev/tests/modules.lua` boots each case (fresh
  install, upgrade, each module off, Forever) in its own mock client.
- `dev/tests/check_api.py` checks every game function, method and event used against the real
  clients' lists in `dev/tests/api/` (`retail.txt`, `forever.txt`). Rebuild the lists after a game
  patch with `dev/tools/make_api_list.py` (see `dev/README.md`).
- `test_import.lua` and `test_mem.lua` need a real Rated Tracker file; set `STINKIE_RT` to its
  path.
- The Tests workflow runs the same suite on every branch push.
- In-game debug commands (`/st` is short for `/stinkie`): `dmg`, `cpu`, `score`, `plates`,
  `auras`, `flags`, `timers`, `fontcheck`, `quest`, `tooltip`, `map`, `taint`, `report`,
  `errors`. They print what the game reports, so a pasted result tells you what the client has.

## 8. Release checklist

Only when Stinkie asks for a release.

1. Bump `## Version:` in **both** `StinkieUI.toc` and `StinkieUI_History/StinkieUI_History.toc`
   (same number, `X.Y.Z`; so far every feature release bumps Y).
2. Add a section at the **top** of `CHANGELOG.md`, right under the title:

   ```
   ## X.Y.Z
   - Area: what changed, in plain words, written for players.
   - New: Module Name (Category), ... Restart the game fully after updating.   (when a file was added)
   ```

3. Update `README.md` if features, commands or supported game versions changed.
4. After a game patch, update `## Interface:` in both toc files (several numbers may be listed,
   comma separated).
5. Run the tests.
6. Stage, scan for personal information, commit, tag, push:

   ```
   git add -A
   git diff --cached            # read it: no names, e-mails, paths, tokens
   git commit -m "Stinkie UI X.Y.Z"
   git tag vX.Y.Z
   git push origin main
   git push origin vX.Y.Z
   ```

   Tags are `v` + the toc version. Development is on `main`; there are no release branches.
7. Pushing the tag triggers `.github/workflows/release.yml`: it runs the tests, and only if they
   pass runs `BigWigsMods/packager@v2`, which reads `.pkgmeta` and the toc (`X-Curse-Project-ID`,
   `X-Wago-ID`, `## Interface`) and uploads to CurseForge, Wago and GitHub Releases. The upload
   keys are repository secrets (`CF_API_KEY`, `WAGO_API_TOKEN`); never put them in a file.
8. Watch both runs to the end (`gh run list`, `gh run watch <id> --exit-status`). CurseForge and
   Wago show the file a few minutes later.
9. Update the shared status document if one is in use (see `LOCAL_HANDOFF.md`).

`.pkgmeta`: `package-as: StinkieUI`; `move-folders` ships `StinkieUI_History` as a second addon
folder; `ignore` keeps `.github`, `dev`, `*.py` and agent notes out of the zip. Anything new that
players shouldn't get must be added to `ignore`.

## 9. Working without the game (cloud or remote sessions)

- A fix is only ever mock-tested. Say so, and list what to check in game.
- Work on a branch and leave it for Stinkie to review; don't push `main` unless he asks in that
  session.
