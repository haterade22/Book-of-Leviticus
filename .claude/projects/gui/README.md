# GUI system (ataxiagui): the reference that was in CLAUDE.md

> Moved verbatim from `CLAUDE.md` on 2026-11-13 (`docs/adrs/002-knowledge-delivery-tiers.md`). Until then every session loaded this text. It is not yet reconciled with the other documents of this subject: where they disagree, check the code or the game source, then correct the wrong one.

### GUI System (ataxiagui)

**The style manual: [style-guide.md](style-guide.md).** Every window, button, map cell, bar, echo colour and highlight follows it (the maintainer, 2026-12-04). Gate: `tools/check_style_guide.py`. Every live window, its place and its target look: section 11 of the manual. The work to bring every system to the look, in stages: `docs/plans/ui-look-migration.md`.

~20 windows using `Adjustable.Container`. Tabbed chat, map, bash stats, afflictions, vital bars, SLC, and more.

**Full documentation**: See `memory/gui-windows.md` (Adjustable.Container patterns, namespace migration status, vital bars, ANSI color handling)

**Chat colours are the GAME'S CONFIG COLOUR (v4.7.375).** `zgui.showChat` (`update_windows/001_showChat.lua`) keeps the ANSI in `Comm.Channel.Text.text` (`ataxiagui_chatAnsiToDecho`), so the chat matches the main window. Clans take CONFIG COLOUR CLANS. Never repaint from a package palette. The channel comes from **`Text.channel`** (`ataxiagui_chatChannel`), never from the deprecated `Comm.Channel.Start`: Start arrives AFTER Text, so on the Text event it names the PREVIOUS message's channel. v4.7.100 read it first, and every line was coloured and routed as the one before it.

## The style module (`ataxiagui.style`)

`misc_scripts/047_Style.lua` is the code home of the tables of the style manual (`style-guide.md`). It is an unsaved
table (`ataxiagui.style`, local `S`); every table is a constant assigned again at each load, and a builder returns a
string and never prints. **Rule: new code echoes with `leviEcho(tag, text)` and takes its colours from the module**
(a tag is one of the tag table of manual section 5). `tools/check_style_guide.py` holds the module against the manual: the roles of `S.ROLE` (colours and echo tag), the `S.STATE` words,
the `S.HL` highlight families (colour and bold), the `S.BASHTAG` Bash Log tags, and the literal tags of `leviEcho`, `leviDebug` and
`leviStatusHeader` calls and the literal families of `leviHighlight` calls. A tag or family passed as a variable is not checked.

- `S.ROLE`, `S.CHROME`, `S.TAB`, `S.TEXT`, `S.STATE`, `S.HUD`, `S.HL`, `S.BASHTAG`, `S.DAMAGE`: the manual's tables as data
  (`S.DAMAGE`: the one damage-type table of manual section 12, lower-case keys).
- `leviEcho(tag, text)`: prints `(LEVI): [tag] text`; with no tag the visible text is the old `(LEVI): ` line.
  `ataxiaEcho` calls it with no tag (a plain fallback runs when the module is not loaded yet).
- `leviDebug(tag, text)`: the same prefix, `[tag:debug]` (`[debug]` with no tag), a grey body. `S.prefix(tag, debug)`: the prefix string.
- `leviStatusHeader(tag, what, width)`: prints the `STATUS -- <what>` line and the grey rule.
- `S.stateWord(word)`, `S.bool(v)`, `S.cmd(text)`, `S.value(v)`, `S.rule(width)`, `S.section(title)`: cecho strings.
- `S.row(label, value, hint, cmd, width)`: one status row (a boolean or a state word is shown as a state word).
- `S.hudBar(label, pct, opts)`: a decho bar of ten cells (`opts.target` = white, no LOW); `S.belief(text, p, floor)`.
- `S.cellStyle(role)`, `S.buttonStyle(role, on)`, `S.tabStyle(state)`: Qt stylesheets in the form of `006_Ripple_Map_Window.lua`.
- `leviHighlight(family, text)`: colours the current trigger line (or `text` in it) with a family of manual section 6;
  an unknown family returns `false, reason`.

Tests: `src_new/tests/test_style_module.lua`.

## The six live windows on the module (stage 2, v4.7.617)

Each window reads `ataxiagui.style` when it builds or draws, never at file load (a script under `levi_scripts`
can load before `misc_scripts/047`). The Limb Counter is the one exception: it is built at load, so its chrome
strings are literals of the manual. Tests: `src_new/tests/test_ui_chat.lua`, `test_ui_bashlog.lua`,
`test_ui_limb_counter.lua`, `test_ui_bonuses.lua`, `test_ui_map.lua`, `test_ui_bars.lua`.

- **Chat** (`build_windows/012_buildChat.lua`): tabs `All City House Order Party Clans Tells Market Misc Why` in
  `S.tabStyle`. `ataxiagui_chatTabLabel(name, count)` gives the label (`Party 3`); `ataxiagui_chatNoteLine(tab)`
  counts a line for a tab that is not open (`zgui.showChat` calls it; All never counts). A click clears the count.
  The Why tab console is `ataxia.chat.whychat` (the decision log: `.claude/projects/decision-log/README.md`).
- **No Bash Log window since v4.7.830** (the maintainer, 2026-12-23: "does the circle really do anything for us anymore? if not remove it and reuse
  that room!"). `bashConsoleLine(tag, msg, detail)` and its callers (`bashConsoleEcho`, `bashConsoleEchom`, in the `genRunning` inline script of
  `_groups.yaml`) stay: a tag that the Limb Counter counts (`bashConsoleCounted`: ATK, DEN, BAL, SIP, gold ...) is printed nowhere, every other one
  (fishing, gathering, a bard's songs) goes to the main window as `[bash]`. The old layout (`ataxia.usegui`) still prints into its own console. The one
  figure that stood only there, the recovery time of balance and equilibrium, is now two rows under DPS (`ataxiaTemp.recovered`).
  `ataxiaLayouts.takeRoom()` (058) gives the room to the Limb Counter where it stood at the foot of the old window, once, for each stored size.
- **Limb Counter** (`windows/001_Limb_Counter_Window.lua`): `S.hudBar`, grey sections, `S.belief`, `S.DAMAGE`.
- **Bonuses** (`mnemosyne/011_Bonuses.lua`, `012_Bonuses_Window.lua`): each row is a list of coloured parts;
  `M.bonusRowMarkup(row)` and `M.bonusTitleMarkup(title)` give the cecho string to the window and to `mnem bonuses`.
- **Map** (`zulahgui_-_saonji_edit/002_buildMap.lua`) and the Wilderness console (`wildwalker/001_WildernessCoords.lua`).
- **Chat** (`build_windows/012_buildChat.lua`): the unread counts are the session table `ataxiagui.chatUnread` (and the last
  painted tab states `ataxiagui.chatTabState`), never the saved `ataxia.chat`.
- **Vital bars** (`build_windows/016_buildVitalBars.lua`): `ataxia.bars.ensure()` builds the bars once, at the
  first `levibars on`, `off` or `<name>`, and after the settings load when the saved `levibars on` is true (handler on
  `ataxia system loaded`, id `ataxiaTemp.barsLoadHandler`); a bar is built when `bar.window` exists (the save keeps an empty table
  for each bar). The band of each bar is cached in `ataxiagui.barBand`. The Geyser objects sit under the saved
  `ataxia.bars`; `sanitizeForSave` (`001_Save_Load_Settings.lua`) drops a table with a metatable, so they are
  not written.

Not seen in Mudlet yet: the look of each window after v4.7.617.

## Window places for each screen size (`levi layout`, v4.7.824)

`misc_scripts/058_Window_Layouts.lua` (`ataxiaLayouts`). Mudlet keeps one place for each `Adjustable.Container`, whatever the size of its window. LEVI keeps one set for each
size of the main window (`getMainWindowSize()`), in `<profile>/levi_layouts.lua`, and loads the set when the size changes (`sysWindowResizeEvent`, 1.5 s after the last one).

- **It learns by itself.** A size that stood for 30 s, is stored when Mudlet closes and when the size changes; a window that you move is stored at once. Sizes within 4% of each other are one size.
- **A window that is built late** (the chat and the game map at the login, the Room window after them) stands at the place of the last exit, maybe of the other screen. `L.late()` lays it out 3 and 12 s after
  `gmcp.Char.Name`, when zgui or the Room window is built, and after a reinstall. Until then its stored place is not overwritten (`L.placed`, keyed by the container: a relog builds the chat and the map anew).
- `levibars reset` drops the stored places of the bars (`L.forgetWindow`).
- **Only the place and the size.** Shown, hidden, locked and attached stay as they are; a minimised or attached window is left alone and keeps its stored place.
- A size that is not known changes nothing: the places are in percent, so they scale.
- `levi layout` (the list), `levi layout save`, `levi layout forget 1920x1040`, `levi layout off` / `on` (`ataxia.settings.windowLayouts`).

Tests: `src_new/tests/test_room_window_2026_12_22.lua`.

## The Room window's look (v4.7.830)

`mnemosyne/031_Room_Window.lua`, `P.lines(width, rows)`: decho rows, each filled to the width on `S.PANEL.body`, so the window is one surface. The parts from the top: the head ROOM with the
verdict at its right end; our health as a wide bar (red under the escape line, amber for their next round, green for the rest); the denizens in columns, traits wrapped under their own
column and never cut; NEXT DOOR, a row for each door, the fullest first; READY as chips. `rows` is the height of the window: spare rows go to the traits and then to space between the
parts, and in a low window the doors give way first. Type: Consolas 11 (9 in a window under 600 pixels).
