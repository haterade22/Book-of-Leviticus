# Miz (Runewarden, dual cutting) vs Proficy (Apostate): won by BISECT at about 21% health

> Source: `kb/raw/logs/2026-12-17_miz_runewarden-vs-apostate_win_zG-BBsqE.txt` (2,145 rows; the maintainer's paste of 2026-12-17, export `unlabelled_zG-BBsqE.html`, Mudlet, "main console extract from Miz Achaea profile"; converted by `tools/kb_log_import.py`, which read it without change). Row numbers are rows of that text. Everything here is **ANOTHER PLAYER**.
> **No time anywhere** (0 stamps; `kb_timing` and `kb_replay` skip it). The logger's system prints `--- got aff X ---` / `--- lost aff X ---` (a Svof-style tracker: belief, not game text), `[Proficy ATE BLOODROOT]`, `[Lock] LOCKED | seal voyria | paralyse | mentals N` (his lock tracker), `(Party): You say, "..."` calls and the falcon's `Proficy, who has N health of a maximum of 10754` lines (a real game line: the falcon's health read).

## 1. Who and result

- **Logger: "Miz"**, from the profile name only (SINGLE; the text never prints it). **Runewarden**, Dual Cutting: a "blackened sword of thrumming iron" and a "verdant blade of sharpened jade" (runeblades, 27, 32), a falcon and a bat Lethe (22-24), RAZE of rebounding and shield (27, 492), an "Orcsplitter battleaxe" with delphinium for BISECT (2002-2004, 2115-2120).
- **Opponent: Proficy, an Apostate** (CORROBORATED: Claes's logs name him an Apostate, `2026-11-01_claes_two-apostates_LcJC-rJ5_WO7tC3kL.md`; here the crimson-hued daegger 5, the Infernal dingo 1, Baalzadeen and nightmare demons 58, 408, "mutters words of death and decay" gravehands 429, a pitch-darkness cast 6). Maximum health 10,754 (falcon line 82).
- **One fight, one kill:** an arena "combat free-for-all" ("The tolling of an enormous gong ... new challenger", 9-10) ending "You have slain Proficy." (2121) and "You have WON the combat free-for-all." (2145). Other combatants are never shown. **Result: win**. Miz's health reads `8280h` on all 292 prompts: Proficy never hurt him.

## 2. How the Runewarden killed

| Phase | Rows | What |
|---|---|---|
| Strip | 27, 492, 549, 600, 662 ... 1806 (11 RAZEs of shield or rebounding) | sword or jade blade razes `magical shield` / rebounding; the falcon rips rebounding too (223); calls "Proficy SHIELD DOWN" 11 times |
| Paralysis grind | 35, 89, 121, 433 ... 1417 (13 `got aff paralyse`) | jade-blade jabs with venom; each cured by Proficy's bloodroot (12 `ATE BLOODROOT`), as in the Serpent log |
| Lock tracker | 261-1931 (41 `[Lock]` rows, 20 `LOCKED`) | `LOCKED` is his own state (paralysis + the mentals count; not game text) |
| Voyria | got 360, 641, 816, 906, 1855, 1926; lost 570, 782, 828, 923, 1900 | six lands, five cures in a few hundred rows; the sixth (1926) stood when he went for the kill |
| Damage | falcon and bat (8 "yelps in pain", 106) | Proficy's health reads: 10,754 (82), 7,053 (488, 510), 8,971 (597), 10,754 (1118), 10,754 (1400), 5,557 (1965), 4,275 (1998), 2,317 (2111) |
| BISECT 1 | 2002-2008 | at 4,275 of 10,754 (39.8%): battleaxe + delphinium; "Proficy swoons for a moment then rises again, flushed but strong." and `Balance used: 3.7s.` : failed |
| BISECT 2 | 2115-2121 | at 2,317 (21.5%, falcon read 7 rows before): "The blade sweeps through Proficy, bisecting him without even slowing in its passing." |

BISECT's record says it works at health 20% or less (`kb/raw/abadmin/runelore_bisect_3107.txt`; table `.claude/classes/runewarden.md`:73). The first try at 39.8% failed, the second at about 21.5% (a falcon read taken before the hit; the true value at the hit is lower) worked: consistent with the threshold, and a failed BISECT costs a 3.7 s balance (his client prints it).

## 3. The loser's defence

- Cures: bloodroot 12 (paralysis), kelp 9 (weariness/clumsiness), goldenseal 4, hawthorn 1, potash 8, pipe 11, a crystal vial 11, salve 8.
- **Tree: 2 touches, 1059 and 1513.** The first follows bloodroot's "lost aff paralyse" (1056), the second a vial drink plus rebound; neither falls inside a `LOCKED` run (the runs are 436-764, 818, 908, 1860, 1931). So the tree went only in the gaps where paralysis was already cured, and never in a locked stretch: the tree is blocked by paralysis (`kb/mechanics/foundations.md`:41). **No FITNESS line in this log** (`grep -i fitness`: no match).
- Shield: razed 11 times and re-raised each time (the logger calls "SHIELD DOWN" for the group); rebounding razed or ripped (27, 223).
- He never cured by dying less: Miz was untouched; Proficy fled by tumbling (12) and mount (1, 68).

## 4. Tree, FITNESS and shield timing

Supports "tree only when lock pieces stand" in the sense that Proficy's two touches came when paralysis was gone and only ~1 piece stood; it says nothing about FITNESS. The attacker's real finish was **health**, not the lock: the lock tracker never reached a kill (voyria cured 5 of 6), and BISECT took him at ~21%.

## 5. Lessons

| Lesson | Mark | Our data |
|---|---|---|
| Fall back to BISECT when the lock does not finish (voyria cured 5 of 6) | COPY (our offense with Runewarden) | built in the head route and `sr`, `zz` (`.claude/classes/runewarden.md`:73-82) |
| Do not BISECT at 40%: it failed and cost 3.7 s | COPY (our threshold is 20% to 34%: `config.bisectThreshold` 34, `runewarden.md`:162) | BEAT: 34 is above the 20% the record states; this log shows a fail at 39.8% and a kill at ~21.5%; check the config value against the record (not changed here) |
| Falcon health reads tell the bisect moment | COPY | `rw2h.healthKnown` (8 s) in the table |
| Defence vs this Runewarden: cure paralysis with bloodroot, then tree only in the gap; keep shield and rebounding re-raised is a balance each (11 razes) | AVOID spending balance on shield against RAZE | Dossier of Runewarden |
