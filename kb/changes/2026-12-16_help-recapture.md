---
topic: help-recapture-2026-12-16
confidence: SOURCE for the 15.4 change; SOURCE that the shared-number pages are unchanged (re-read by name)
sources:
  - kb/raw/help/15.4_player-killing-pk-or-pvp@2026-12-16.txt
  - kb/raw/help/15.4_player-killing-pk-or-pvp.txt
---
# HELP re-capture of 2026-12-16 (night)

**Method.** All 1,179 HELP files we hold were asked again through Mudlet's MCP (the maintainer's client). A diff
flagged 16 numbers. The 5 numbers that hold two pages each (12.16.2, 13.7.8, 9.17, 9.24, 9.29) were read again per
page. Each captured page was cleaned of game broadcasts (deaths, "Kill breakdown for ...", caravan calls, ship
sinkings, renown, other players' lines, prompts) and compared with our file word by word, ignoring line wrapping and
a hyphen broken at a line end. Names in broadcasts are not kept here.

**One real change.**
- 15.4 Player killing: a new paragraph after the ISSUE text: "NOTE: This does not mean you, as the killer, have carte
  blanche to kill everyone once or break the rules once with each individual other character. Patterns of behaviour
  will be punished even for "single" kills." Filed as `kb/raw/help/15.4_player-killing-pk-or-pvp@2026-12-16.txt`;
  fact in `kb/mechanics/policy-and-commands.md` (15.4, Retribution line). No code reads it.

**Noise only (same words as our file).** 10.3 city leaders, 12.2.1 Minia, 19.4.6 artefact upgrade credits, 7.30.3
cognition rules, 17.7.2, 19.10.33, 19.10.40, 19.10.46, 2.3, 3.2.1, 17.1 (only a different wrap or a hyphen at a line
end; the diff's "new/old" sentences were wrapping splits). 11.7.4 (a yell), 12.12.8 (a death), 2.9 (a death), 24.3 (a
ship broadcast): one broadcast line each, removed. 13.7.8 (both pages), 12.16.2 (both pages), 9.17 Excision, 9.24
Metamorphosis, 9.29 Physiology: identical to our files. The earlier "short" flag of 13.7.8 was a cut capture; the
per-page re-read is complete and unchanged, so the server-side curing rules are unchanged (no effect on curing code
or the curing sync design).

**Capture artefact, not filed.** 9.17 Riding, 9.24 Discipline and 9.29 Pestilence, read by number, end with
the ability list of the OTHER page of the same number (both pages of a number print one list). The page text above
the list is unchanged. We keep our files, captured by name (`help riding`, `help discipline`, `help pestilence`).
Settled 2026-12-16 ~20:25: read by name, `help discipline` and `help pestilence` match our files word for word; `help riding` matches except one game line that arrived mid-capture (a mind-intrusion attempt on us). No change.

**Tool.** `tools/kb_help.py` knows the dated name rule (`kb/raw/help/README.md`): the newest dated file of a scroll
wins, the old one stays. `import` files a changed scroll under a dated name instead of overwriting.
