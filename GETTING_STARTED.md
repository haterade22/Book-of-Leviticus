# Getting Started with The Book of Leviticus

## Quick Start

### 1. Install

1. Download **[Book_of_Leviticus.mpackage](https://github.com/haterade22/Book-of-Leviticus/releases/latest/download/Book_of_Leviticus.mpackage)**. You do not have to build anything.
2. In Mudlet: **Package Manager** (toolbox icon) > **Install** > select the file.
3. Connect to Achaea. Your settings load by themselves, also after an update.

The area hunt (`F1`), `goto` and the walk home from danger need the Mudlet **mapper**, a package of its own. The Package Manager lists it as `mudlet-mapper` when your profile has it; if it does
not, see [IRE mapping script](https://wiki.mudlet.org/w/IRE_mapping_script) on the Mudlet wiki. `F3`, the fights and the tower work without it.

**Optional:** tick the variable `_ataxia_backup` (type: table) in Mudlet's Variables panel for a third copy of your settings. Without it there are two: each settings file and its `.bak`, both in the profile folder.

To build the package yourself from this repository instead: [README.md, "Building from Source"](README.md#building-from-source). The short version is `./build.sh`, and the result is `muddler_project/build/Book_of_Leviticus.mpackage`.

### 2. Verify GMCP is Enabled

The system relies heavily on GMCP for real-time game data. In Mudlet:
1. Go to Settings > Protocols
2. Ensure "Enable GMCP" is checked
3. Reconnect to Achaea if needed

### 3. First-Time Setup (In-Game)

> **The quick way: type `atut`.** The tutorial walks you through the install, your first hunt, the
> Mnemosyne, duels and group fights, one short lesson at a time. It asks you once by itself after the
> install. The same lessons are a page: [docs/tutorial.md](docs/tutorial.md).

The setup wizard has every setting:

```
levi setup
```

#### Step 1: Install the subsystems

```
atinstall          -- Core system (type twice within 5s to confirm). Run it ONCE: it resets your settings
abinstall          -- Basher (hunting system). It fills in what is missing and keeps your own values
```

The name database makes itself on the first load. `aninstall` **erases** it and starts an empty one, so
you need that command only if you want to throw the names away.

Or use `levi setup install` for a guided walkthrough that explains each step.

#### Step 2: Configure your settings

The setup wizard has individual pages for each area:

```
levi setup class           -- Shows your class (the game reports it; nothing to set)
levi setup separator       -- Command separator (default ;)
levi setup weapons         -- Weapon IDs for your class
levi setup basher          -- Flee thresholds, gold pack, shield swap
levi setup sipping         -- Health/mana sip percentages
levi setup tracking        -- Affliction tracking settings
levi setup combat          -- Party relay, oyster pearls, gag clot, gold command, Serpent attack first
levi setup gui             -- Toggle the GUI on/off
levi setup ndb             -- City highlight colours, enemy formatting
```

#### Step 3: Learn what's configurable

For a full walkthrough of every option in each subsystem:

```
levi setup guide           -- Overview of all three guides
levi setup guide core      -- Core: separator, prompt, defences, highlights, priorities
levi setup guide basher    -- Hunting: targets, flee, danger, gold, shields, rageraze
levi setup guide ndb       -- Players: city colours, enemy format, notes, whois
```

#### Step 4: Check your settings

```
levi setup status          -- One-page overview of all current values
levi curing sync apply normal -- Take LEVI's order of cures, once. It replaces the values in your `normal` curing set
```

Have you tuned your `normal` curing set yourself? Then leave that command out: your order stays. LEVI raises single afflictions in a fight and puts your own value back after it.

#### Step 5: Your first hunt

1. **Your weapons.** `levi setup weapons scan` reads the game's `weaponlist` and shows what it would use, and `levi setup weapons confirm` saves that. A Magi names the shield too, which is not on that list: `levi setup weapons set shield [id]` with its number (`ii shield` shows it), or `none`.
2. **When it leaves.** At 1000 health the basher leaves the room, waits until you are at full health, and goes back (without the mapper you walk back yourself). When that takes longer than 20 seconds, it ends the hunt: press F3 again when you are healed. 1000 is little when one denizen hits for 900: set the line to two of the hardest hits at least, with `levi setup basher fleepct [percent]`.
3. **Where.** Go to an area that is easy for you. LEVI attacks and learns every denizen there that the game lets you attack, except guards: also shopkeepers and the ones that a quest needs. Choose an area without them. Or type `levi setup basher autolearn off` first; then it attacks only what is on the list: what you add with `bash add`, and what you have killed yourself.
4. Press **F3** and walk. It fights in each room; when the room is empty, you walk on.
5. `bash room` shows what it learned. [R] there takes a denizen off the list, and it stays off in that area until you put it back with `bash add`. **F3** again stops the hunt.

The rest is in the tutorial: `atut hunt`, or [the same lessons as a page](docs/tutorial.md#hunting-with-the-basher).

### 4. Updating the System

Nothing updates by itself. Type `sysupdate` for the link to the newest package (https://github.com/haterade22/Book-of-Leviticus/releases/latest): remove the old package in the Package Manager, install the new one and restart Mudlet once.

**A reimport replaces every edit you made inside `Book_of_Leviticus`.** It cannot keep a changed trigger, alias or script. See [Keeping Your Own Changes](#keeping-your-own-changes).

### 5. Is It Working?

```
levi setup status            -- the settings are there
why                          -- what LEVI chose last, and why it waits
mconfig                      -- the settings of the mapper, when you have it
```

The `lua` blocks below are for your own scripts. To try one line in the game, put `lua` before it: `lua display(ataxia.defences)`.

---

## System Overview

### Mudlet Mapper (mmp)

Navigation and pathfinding with speedwalking, fast travel, and balance-aware movement.

```
mconfig                      -- Configure mapper
goto 12345                   -- Speedwalk to room
```

```lua
mmp.gotoRoom(12345)          -- The same from a script
mmp.gotoArea("Ashtan")       -- Go to area entrance
```

### The combat core

The engine (in Lua: the table `ataxia`): affliction tracking, curing, defense management, limb tracking.

**Location**: `src_new/scripts/levi_ataxia/levi/ataxia/`

```lua
display(ataxia.afflictions)  -- View current afflictions
display(ataxia.defences)     -- View active defenses
target                       -- Current combat target (a global; `t [name]` sets it)
```

### Class Offense Modules

Automated combat for 18+ classes. Each class has its own subdirectory under `src_new/scripts/levi_ataxia/levi/levi_scripts/`.

| Class | Command | Kill Route |
|-------|---------|------------|
| Serpent | `zz`/`vv`/`xx`, `sr` in a group | Ekanelia lock, darkshade, scytherus. `aconfig serpent attackfirst on\|off` sends the attack as each round's first command (off by default) |
| Shaman | `zz` | Tzantza, affliction locks, bleed |
| Blademaster | `bmd`/`bmbs`, `sr` in a group | Limb prep, brokenstar |
| Infernal DWC | `zz` | Vivisect, damage kill |
| Apostate | `zz`/`xx`, `vv` or `sr` in a group | Lock, corrupt, vivisect |
| Monk (Shikudo) | `zz`/`xx`, `sr`/`srd` in a group | Limb prep, spinkick |
| Monk (Tekura) | `zz`/`vv`, `sr` or `srd` in a group | Backbreaker; kai enfeeble and cripple in a group |
| Magi | `xx`/`vv`/`ww`/`zz`/`cc`, `sr` in a group | Fire burns, glaciate, water freeze, salve push, lock. The tutorial teaches this class: `atut duel`, `atut group` |

### Automated Basher

PvE hunting system with 20+ class support, area pathing, and safety features.

**Location**: `src_new/scripts/levi_ataxia/levi/ataxia/basher/` and `genrunning/`

| Key or command | What it does |
|---|---|
| **F3** | Manual hunt on or off: you walk, it fights, and each denizen you meet joins the area's target list |
| **F1** | Area hunt on or off: it walks the area and fights. It needs a target list and the mapper (below) |
| `bash pause` | Hold, and go on |
| `why` | What it chose last, and why it waits |

The area hunt, `goto` and the walks away from danger use the Mudlet **mapper**, which is a package of its
own (Package Manager > mudlet-mapper). The lessons of `atut hunt` go through all of it.

```lua
-- The same from Lua, for your own scripts
ataxiaBasher_manual()         -- F3
ataxiaBasher_areabash()       -- F1

-- Configure
ataxiaBasher.goldPack = "pack12345"
ataxiaBasher.shieldTimers = { ["a mhun knight"] = 4.7 }
ataxiaBasher.ldeckRules = {
  { mob = "an elite mhun keeper", count = 3, cards = {"maran", "matic"} },
}
```

### Gear Management

Audit your gear inventory and find Best-in-Slot items for PvE.

```
gearaudit            -- Scan all gear (GEAR LIST ALL + GEAR PROBE)
gearaudit show       -- Full table of every item and what it does
gearaudit detail 1667 -- Every raw effect line for one item
gearaudit bis        -- PvE Best-in-Slot analysis (per set + overall)
gearaudit bis head   -- BiS for a specific slot
gearaudit score 1667 -- Detailed score breakdown for an item
gearaudit scrap      -- Shows what would go: all but the best of each set, slot, category and kind
gearaudit scrap go   -- Scraps it for ephemera
gearaudit restore    -- Shows the gear you wear, its months left and the price of a restore
gearaudit restore go -- Restores it, the fewest months first (Armoursmithing)
```

Scoring prioritizes: damage % > celerity > burst > resistance penetration > crit > survivability. Weights are configurable via `gearAudit.config.bisWeights`.

`gearaudit show` and `gearaudit bis` never truncate — columns size themselves to your data and long effect text wraps onto continuation rows, fitted to your console width. If an effect prints as a full raw game sentence rather than a short summary, that is a wording the summarizer has no pattern for yet.

`gearaudit scrap` needs a complete `gearaudit` of the same session. Alone it changes nothing. `gearaudit scrap go` tags its pieces with `GEAR JUNK`, asks the game with `GEAR CLEANUP JUNK` what would go, and confirms only when each piece is accounted for. It never takes gear that you wear, gear with a tag of your own (`GEAR TAG <id> keep`), or gear with an effect that it cannot read. Each kind (stat, damage type, denizen type, place) keeps its own best piece: a piece goes only for a better piece of its own kind. While a piece that LEVI would keep has the junk tag, nothing goes: take the tag off, or say `gearaudit scrap go tagged`.

> **Warning:** `gearaudit scrap go` destroys the gear for good, and `gearaudit scrap go tagged` every piece that has the junk tag. Look at `gearaudit scrap` first.

### Custom GUI (ataxiagui)

Health/mana gauges, map display, tabbed chat, balance indicators.

```lua
ataxiagui_Create()  -- Create the GUI
```

### Player Database (ataxiaNDB)

Tracks player information via the Achaea API.

```lua
ataxiaNDB_isEnemy("PlayerName")
ataxiaNDB_getCitizenship("PlayerName")
ataxiaNDB_getColour("PlayerName")
```

---

## Source Code Layout

### File Organization

Each `.lua` file has a YAML metadata header and uses numbered prefixes for load order:

```
src_new/
├── scripts/levi_ataxia/levi/
│   ├── ataxia/                    # Core combat system
│   │   ├── 017_Affliction_Management.lua
│   │   ├── affliction_tracking_v2/  # V2 (deactivated, stubs route to V3)
│   │   ├── affliction_tracking_core/ # V3 probability engine (single source of truth)
│   │   ├── basher/                  # Bashing attack builders
│   │   ├── genrunning/              # Basher API and automation
│   │   ├── deffing/                 # Defense tracking
│   │   └── ...
│   └── levi_scripts/              # Class offense modules
│       ├── serpent/
│       ├── shaman/
│       ├── blademaster/
│       ├── dwc/
│       ├── apostate/
│       └── ...  (18+ class dirs)
├── triggers/                      # 1800+ game text triggers
├── aliases/                       # Command aliases
├── timers/                        # Timer definitions
└── keys/                          # Key bindings
```

### Finding Code

- **Affliction tracking**: `scripts/.../ataxia/017_Affliction_Management.lua`
- **V3 tracker**: `scripts/.../ataxia/affliction_tracking_core/007_Branching_State_Tracker.lua` + `008_V3_Integration.lua`
- **Class offense**: `scripts/.../levi_scripts/<class>/`
- **Basher**: `scripts/.../ataxia/basher/` and `genrunning/`
- **GUI**: search `scripts/` for GUI creation files
- **Triggers**: `triggers/levi_ataxia/` organized by subsystem

### Group Hierarchy

Each item type has a `_groups.yaml` defining the folder tree in Mudlet. The conversion script uses these to build the JSON hierarchy that Muddler consumes.

---

## Common Tasks

### Updating the Package

**For users**: import the newest `Book_of_Leviticus.mpackage` (`sysupdate` shows the link; nothing updates by itself). It replaces edits inside `Book_of_Leviticus`: see [Keeping Your Own Changes](#keeping-your-own-changes).

**For developers releasing a new version**:
1. Bump version: `/version-bump <new_version>` in Claude Code, or manually update `version.txt`, `muddler_project/mfile`, and `ataxiaVersion` in `_groups.yaml`
2. Build: `./build.sh` or press `Ctrl+Shift+B` in VS Code
3. Run `python -B tools/ci_local.py`, commit and push. The workflows on GitHub are switched off, so nothing is built there and no tag is needed
4. The maintainer copies the files and the built package to the public repository with `tools/publish_public.py`

> **Run `git config core.hooksPath .githooks` once** (see [CONTRIBUTING.md](CONTRIBUTING.md), "One-time setup"): the pre-push hook then refuses a rewrite of `main` and a wrong tag.

### Rebuild After Editing

After modifying files in `src_new/`, rebuild:

```bash
./build.sh                 # Full build
./build.sh --convert-only  # Convert only (skip Muddler)
./build.sh --dry-run       # Preview without writing
```

Or press `Ctrl+Shift+B` in VS Code, or use `/build` in Claude Code.

Then reinstall the `.mpackage` in Mudlet.

### Run Tests

```bash
python -B tools/ci_local.py                                # every step of CI's validate job; push only on "Ready to push: YES"
python tools/run_lua_tests.py [src_new/tests/test_x.lua]   # the Lua suite only, or one file
```

Use a Python that has `lupa` (it embeds Lua 5.1, the Lua that Mudlet runs) and `pyyaml`. A bare `lua` is often 5.4 and gives false failures. Tests use `src_new/tests/mock_mudlet.lua` to stub the Mudlet API so combat logic can run outside the client.

`python -B tools/ci_local.py --list` prints each CI step and what it proves (see [CONTRIBUTING.md](CONTRIBUTING.md), "CI").

### Build a Separate Package

```bash
python tools/convert_to_muddler.py --src ./src_new --output ./my_project \
  --package-name My_Package --package-title "My Package" --include-roots My_Package
```

See `python tools/convert_to_muddler.py --help` for all options.

---

## Dependencies and Load Order

1. **mmp** loads first (navigation foundation)
2. **ataxia** loads second (combat core)
3. **ataxiagui** needs ataxia
4. **ataxiaBasher** needs ataxia
5. **ataxiaNDB** is independent

Load order within each group is controlled by the numbered file prefixes.

---

## Extending the System

### Keeping Your Own Changes

A reimport of `Book_of_Leviticus` replaces the package. Before v4.7.586 the package was called `Levi_Ataxia`: the load removes that one when both are installed.

| What you changed | After a reimport |
|---|---|
| A trigger, alias, script, timer or key inside `Book_of_Leviticus` | Replaced |
| A new item that you put in a `Book_of_Leviticus` folder | Removed |
| Items in your own top-level folder, outside `Book_of_Leviticus` | Kept |
| Settings in the saved files (`ataxia`, `basher`, `basherpaths`, `andb`, `slcconfig` in your profile folder) | Kept |

**Put your own items in your own top-level folder.** To change how a package trigger behaves, turn nothing off inside the package: add your own trigger or alias in your folder. If you must edit a package item, keep a copy of the edit in your folder too, because the update replaces it.

**Backups.** The profile backup of `sysupdate` (`<profile>/sysupdate_backups/`, v4.7.478 to v4.7.729) went with the remote update. Copy an edit into your own folder before you reimport.

To get an edit back:
1. Open `backup_1.xml` in a text editor. Do not import it: it holds the whole profile, and importing it would add a second copy of everything.
2. Search for the name of your item.
3. Copy your code into a new item in your own folder.

### Custom Aliases

```lua
-- Alias: ^foe (.+)$
expandAlias("t " .. matches[2])       -- the package's own target command
echo("Target set to: " .. target .. "\n")
```

### Event Handlers

```lua
registerAnonymousEventHandler("gmcp.Char.Vitals", "myVitalsHandler")

function myVitalsHandler()
    -- Your code here
end
```

### Adding Functions

```lua
function ataxia.myCustomFunction()
    -- Your code here
end
```

---

## Troubleshooting

### Scripts Won't Load
1. Check Mudlet's error console for syntax errors
2. Verify GMCP is enabled (Settings > Protocols)
3. Ensure the package installed correctly (Package Manager shows it)

### Finding Functions
Use your editor's search across `src_new/`:
```bash
grep -r "functionName" src_new/
```

---

## Development Tools

| Tool | Purpose |
|------|---------|
| `build.sh` | One-command build: `./build.sh [--dry-run] [--convert-only]` |
| `.vscode/tasks.json` | VS Code build/test tasks (`Ctrl+Shift+B`) |
| `.luacheckrc` | Lua 5.1 linter config (run with `luacheck src_new/`) |
| `stylua.toml` | Lua formatter config (run with `stylua src_new/path/to/file.lua`) |
| `.github/workflows/build.yml` | Syntax check, version check, tests, release builds (switched off: `tools/ci_local.py` does it here) |
| `.claude/skills/` | Slash commands for Claude Code (`/build`, `/version-bump`, `/verify`, `/kb-ingest` and others) |
| `.claude/agents/` | Custom subagents for offense development, builds, and team work |
| `.claude/hooks/` | Hook scripts for Claude Code (they do not run today; see below) |

## Claude Code Hooks

Eight hook scripts live in `.claude/hooks/` and are registered in `.claude/settings.local.json`. **None of them runs today.** Claude Code reads settings only from the folder a session starts in, and sessions start in the parent folder. Three of them (`block-git-bypass.sh`, `lint-before-commit.sh`, `protect-config.sh`) also read `$TOOL_INPUT`, while hook input arrives on stdin, so they could not block. The facts and their sources are in `docs/reference/harness-facts.md`. Do not rely on a hook. The gate that works is `tools/ci_local.py` before a push.

## Further Documentation

| Document | Purpose |
|----------|---------|
| [README.md](README.md) | Project overview, build instructions, repo structure |
| [CLAUDE.md](CLAUDE.md) | Rules for every change (build, test, release, conventions) and the index ("Where Things Are") to the system, class and game documents |
| [CHANGELOG.md](CHANGELOG.md) | Detailed change history |
| [docs/tutorial.md](docs/tutorial.md) | The in-game tutorial (`atut`) as a page: setup, hunting, the Mnemosyne, duels, group fights, tools |
| [docs/legend-deck.md](docs/legend-deck.md) | Legend Deck card effects and PVE guide |
