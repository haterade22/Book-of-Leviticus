# Gear Audit & BiS Analysis

> Moved verbatim from `CLAUDE.md` on 2026-11-13 (`docs/adrs/002-knowledge-delivery-tiers.md`). Until then every session loaded this text. It is not yet reconciled with the other documents of this subject: where they disagree, check the code or the game source, then correct the wrong one.

### Gear Audit & BiS Analysis (`gearAudit`)
Automated gear inventory and PvE Best-in-Slot scoring system. Collects all gear via GEAR LIST ALL + GEAR PROBE, scores each piece, scraps what is
not the best of its set, slot and category, and restores the gear that we wear. The game's rules and the look of its answers: `kb/items/gear.md`.

**Key File:** `src_new/scripts/.../gear_system/001_Gear_Audit.lua`
**Alias:** `src_new/aliases/.../gear_system/001_Gear_Audit.lua` (`gearaudit`)

**Commands:**
| Command | Purpose |
|---------|---------|
| `gearaudit` | Start new gear audit (GEAR LIST ALL + GEAR PROBE all items) |
| `gearaudit show` | Display all collected gear |
| `gearaudit detail <id>` | Full details for a gear ID |
| `gearaudit set/slot/effect <filter>` | Filter by set, slot, or effect keyword (plain text) |
| `gearaudit cat` | Best pieces per slot for damage, rage, defence and the rest |
| `gearaudit bis` | PvE Best-in-Slot analysis (all slots, per-set + overall) |
| `gearaudit bis <slot>` | BiS analysis for a specific slot |
| `gearaudit score <id>` | Detailed score breakdown with weights |
| `gearaudit scrap` | Show what would go, what stays instead, the worth and the sum. Reads the list, changes nothing |
| `gearaudit scrap go` | Scrap it, when each piece is accounted for ("`gearaudit scrap go`" below) |
| `gearaudit scrap <set> [go]` | The same for one set (a part of its name, or the list's short name) |
| `gearaudit scrap [<set>] [go] tagged` | The same, and also the pieces under the junk tag that the keep rule keeps: the player's explicit yes |
| `gearaudit restore` | Show the gear that we wear, the fewest months left first, with the price and what the ephemera pays for |
| `gearaudit restore go` | Restore it one by one until the next one is not paid for |
| `gearaudit save/load` | Manual save/load. An empty audit is never saved |

**BiS Scoring Weights** (configurable via `gearAudit.config.bisWeights`):
| Stat | Weight | Priority |
|------|--------|----------|
| Additional Damage % / Bonus Damage % | 10.0 | Highest |
| Celerity | 8.0 | Very High |
| Burst Damage (normalized) | 7.0 | High |
| Ignore Denizen Resistance | 6.0 | High |
| Crit Chance | 5.0 | High |
| Crit Damage | 4.0 | Moderate |
| HP Increase / Battlerage Damage | 3.0 | Moderate |
| HP Regen | 2.5 | Moderate |
| Damage Reduction / Rage Gen / BR Rage Gen / Bleed Damage | 2.0 | Low |
| Resistance | 1.5 | Low |
| WP Regen / Blackout Reduction | 1.0 | Lowest |
| Berserker damage / its damage taken | 10.0 / -2.0 | High: plain bonus damage, less the damage taken at the weight of damage reduction |
| Heal on kill | 2.0 | Low: once for each kill |
| Low-health damage, stagger, entangle avoidance, endurance regen | 1.0 | Lowest: works only under 30% health; delays damage and does not cut it; one affliction now and then; like willpower |
| Weakness chance, loki insight, faster respawn | 0.5 | Lowest: once in 20 s at most; shows and does not cure; no help in a fight |
| Slower respawn | 0.25 | Lowest: keeps a cleared way clear |

Conditional gear (location-locked) discounted 50%; battlerage-conditional 30%.
Burst damage normalized to per-attack value: `effectivePct = burstPct / (cooldown / 3)`.
**A piece is scored by `gearAudit.scoreGear(gear)`**, not by `scoreEffect` alone: it adds the list's Constraint column
("desert", "moghedu underg") and the list's "[Undead]" as a 50% discount, because the probe's sentence for most of them is
not on file. The Mnemosyne is named, not discounted (a denizen type with it still is). Only the game's own sentences give
points (`effectLines`): a chat line that came between the rules of a probe gives none. At equal score (`tieBreak`) the higher rarity is first, then more
months left, then the id. Rarity gives no points: its better numbers are already in the effect.
**Category** (`categoryOf`): each stat belongs to one of damage, rage, defence and other (respawn speed); a piece belongs to the one where it has the most points.

### The keep rule (2026-12-21, the maintainer: "only keep 1 per set per category that is the best")

`getScrapRecommendations`: of each **set, slot, category and kind** the best ONE stays (`config.keepPerSet` = 1), the others are scrap. Trinkets have no set: one per category and kind.

- A piece that we WEAR always stays and takes the place of its group. An unworn piece that beats the worn one stays too, and is named ("is better or lasts longer than ..., which you wear"): more points, or as many and then rarity, months left, id (`tieBreak`). Until the review of 2026-12-21 a tie lost: a worn piece with one month left would have sent its twin with 56 months to the scrap.
- **A piece is scrapped only for a piece of its own kind (the maintainer, 2026-12-21: each kind keeps its own best).** The kind is part of the group key (`kindOf`): the place (constraint), the condition and the game's effect sentences with the numbers masked. Another stat, damage type or resistance, another denizen type, another place is another kind: a `[Buckawn] damage 7%` piece does nothing against gnolls, so `[Gnoll] damage 2%` stays beside it, and psychic beside cutting damage. Two `[Gnoll]` pieces of 2% and 3%: the 2% goes. Until this change a piece of another kind went for a higher one, and only at EQUAL points was it "YOUR CHOICE" (`unlike`); that section of the view, `plan.choice` and `unlike` are gone, since no piece of another kind competes now. A worn piece of kind A takes a place only in its own kind: a free piece of kind B has its own place. "an additional N% damage" and "N% bonus damage" score as the same stat but are two kinds (different sentences), so a weaker piece in the other wording stays: more is kept, never less (decided 2026-12-21).
- A piece with more than one effect is left alone, and a worn one takes no place (`effectCount`, sentence by sentence): HELP GEAR says that the game's own DEDUP skips them, with "no reasonable way to resolve a comparison". So is a number with a decimal point.
- **The junk tag changes nothing.** A tagged piece is judged like any other one, and it can be the best of its group. One that the rule keeps comes back in `plan.kept`, with the reason. A piece that is left alone (`heldBack`) takes no place, so the next best stays.
- A piece with no known set or no points in a category competes with nobody and stays.
- The rules of before (top 3; hands: a burst under 15%, damage under 2%) are gone: the second one could take the best of a group.
- `gearAudit.config` is not saved: each load of the script sets it, so no save holds the old 3.

### How the display reads (2026-12-17, the maintainer: "updated and made cleaner for the human eye")

Presentation only: parsing, scoring, BiS, junk rules and the scrap safety are as before. One layout for every view:

```
(LEVI): [gear] GEAR LIST -- 48 pieces in 8 blocks, 5 worn        headline: leviEcho, tag gear, the counts
head 10   chest 10   hands 11   feet 14   trinket 3             grey line: pieces per slot
--------------------------------------------------------------   grey rule, as wide as the view
    ID  SLOT     RAR    MONTHS  SCORE   EFFECT                   grey header; numbers right-aligned
DUNGEONEER'S ACCOUTREMENTS OF THE MNEMOSYNE 8                   one block per set, the pieces in slot order, best first
* 2840  head     cmn     13/88   92.5   +37% HP Regen w/BR       a green * = worn
 18714  chest    cmn     55/60      - ? When suffering ...       "-" = no points LEVI can read; gold ? = the game's whole sentence
--------------------------------------------------------------
* worn   ? ...   - ...                                          legend (grey), then "Next:" with the commands (cyan)
```

- **Width.** `gearAudit.viewWidth()` = the console width, never over 110 (the style manual: one line under 110). `config.display.width` pins it. The effect column takes what the fixed columns leave and wraps under itself; the `?` and the continuation rows line up with it. A test holds every line of every view at or under the width.
- **Colours** are the text roles of the style manual (section 5): headers, labels and the legend grey, values white, commands cyan, worn and BiS green, `?` gold (OPEN: the effect has no short form yet). No colour per column. The BiS tag is white (the word says it); green is only the worn star. Text of the game or the player goes through `safe()` (a `<` starts no colour tag) and an echoed filter is cut at 24 characters. `set`/`effect` filters and `scrap SET` match plain text, the same way. Rarity is the word `cmn`/`rare`/... (grey for common, white for the rest): the rarity colour table was not used because `dark_violet` (rare) is 2.4:1 on black.
- **Nothing is cut.** `gearAudit.briefEffect(gear)` is the short form of a row: `summarizeEffect`, minus the stored-battlerage clause that repeats the `w/BR` tag already on the figure. When no pattern fits it returns the game's own sentences IN FULL and `raw = true`, and the row shows the gold `?`; with no probe at all it shows the list's phrase `(list only)`. `gearaudit detail <id>` prints each sentence of the game whole, wrapped. The old 34-, 58- and 60-character cuts of `cat` and `scrap` are gone, and `summarizeEffect` no longer prints "2% the" after an afflict chance. Pattern-less effects are still the place where a new pattern is written from.
- **Views.** `show`/`set`/`slot`/`effect`: the list above (filters are plain text). `detail`: facts (set, slot, rarity, months, status, list phrase, constraint, short form, score), then "THE GAME'S WORDS". `bis`: per slot, the best overall on the slot line, the pieces under their set (`BiS` best of its set, `KEEP` it stays, `LOW` = the keep rule lets it go; the answer comes from `getScrapRecommendations` itself). `cat`: per slot and category, the category word once, the runners-up on their own rows. `score`: facts, rank, then STAT / VALUE / WEIGHT / MULT / POINTS (the multiplier is the one that was applied: the old "Condition: ... (mult 0.7x)" line could differ from the points). `scrap`: one block per set, slot, category and kind (the label repeats when a set has several kinds): the piece that `stays` (green), under it those that `goes` (red) or `waits` (goldenrod: the 999 cap) with months, worth and short form; a `j` in front = it has the junk tag; then the tagged pieces that the rule keeps, and the sum. The headline counts everything that `go` destroys ("17 pieces go (2 had the junk tag before)") and names the set. `restore`: ID, SLOT, MONTHS, USED (restorations of 3), PRICE (gold `?` = an estimate), PAID (`unsure` = the estimate is above what is left), EFFECT. `show` marks a junk piece with a grey `j`. `help`: four groups (collect, look, decide, scrap and restore).
- **Echo.** `gearAudit.echo` is `leviEcho("gear", text)`: `(LEVI): [gear] ...` (it was the purple `[GearAudit]` prefix).
- **Tests:** `src_new/tests/test_gear_audit.lua`, "the display ..." (every command renders in ASCII within the width; columns align; a raw effect is whole; the detail view holds every word; blocks and the star; the dash; the multiplier). Each rule was broken back once. How it looks in the maintainer's window is live check 440.

### The audit (rewritten 2026-12-15, after ANNOUNCE #5873)

1. **List** (`readList`, `listLine`, `parseListRow`). The header gives the column of the constraint, because effect and constraint both hold single spaces. Nothing counts before our header. A prompt parts the game's answers: a chat line before it is no heading, and a list that stops at one without its last line (a GEAR LIST FEET typed before) is thrown away, as is a list that another one follows within 1.5 s. A list of one slot, or of worn gear only, is refused when we know other gear.
2. **Probe** (`probeLine`, `finishProbe`). The name, the full set name, the status and the rarity come from here: the list no longer prints a name. **The answer does not say the gear id.** So it must print slot, rarity, set, months (left and maximum) and status, all equal to the list's row (`sameGear`), and the number of the list must stand in the effect. Any other block is passed over, and ours may still come. A trinket has set `none` in the list; how its probe says that is not captured, so a missing `Set:` line is accepted there only.
3. **End** (`complete`). The new audit is built in `state.staged`. An audit changes `gearAudit.data`, the file and the profile backup only here. (A scrap that is done takes its pieces out, and a restore writes the new months.)

| Fields | From |
|---|---|
| `id`, `listEffect`, `denizenType`, `word`, `constraint` (nil = none) | the list |
| `group` | the list: the heading above the row, a tag of the player's own. The game's `Untagged:` is none |
| `junk` | the list: the row stands below `Junk (GEAR CLEANUP JUNK to scrap):` |
| `worn`, `rarity`, `slot`, `setCode`, `monthsLeft`, `monthsMax` | the list, and the probe agrees |
| `name` (without its `(JUNK)`), `set`, `status`, `effects`, `links`, `tag` (`Tagged as:`), `restored` (`Restorations made: 0/3`), `unknownFields` | the probe |
| `stale` | no probe answer that we can trust; what the audit before knew about the same piece was copied in |

**An audit that fails replaces nothing** (`fail`): no readable row, no end of the list in 60 s, `gearaudit stop`, a disconnect, a reload, or three silent probes in a row (10 s each). Up to v4.7.680 `start` cleared the data first and each of these endings saved what was there. With the game's new list that was an EMPTY table, over the file and over the backup.

**A list that we cannot read whole replaces nothing either** (`failUnread`). How a preserved piece looks has never been captured. The rows that hold a piece and do not parse are shown word for word, with the probes of the first five, for the player to send to us.

**A reload during an audit.** The trigger on every line and the timers are known only by the ids in `gearAudit.state`, so the file runs the old `cleanup` before it makes a new state. Without that each line was read twice, each probe closed at its first rule, and 48 pieces with no effects were saved as a complete audit (found by two reviews on 2026-12-15, before the release).

### `gearaudit scrap go` (2026-12-21)

`gearaudit scrap` alone reads GEAR LIST ALL and shows; it changes nothing. `go` is the player's own order, typed by the player. A wrong scrap cannot be undone.

**The invariant: a piece goes only while the list just read shows, untagged, the better one that stays in its place; or when the player said `tagged` for it.** LEVI writes down no tags. A
tag that a cut-off run left behind (a disconnect, a closed client) meets the same rule as a tag of the player, so nobody needs to know who gave it.

1. **The list** (`scrapListed`, `scrapPlan`). The keep rule judges every unworn piece of it, the tagged ones too. A tagged piece that the rule keeps (best of its group and kind, better than the worn one, left alone, newer than the audit, changed) stands in the block "UNDER THE JUNK TAG, BUT THE KEEP RULE KEEPS THEM", with the reason and `GEAR UNTAG <id>`, and **`go` sends nothing while that block has a row**. `go tagged` scraps them too: then they hold no place, and the rule judges the others again, so that the best of the others stays. A tagged piece that we wear stops it in any case. If a piece that we wear is not what the audit read (GEAR TRANSFORM; not a restore, which changes only the months), nothing is judged: a new `gearaudit`.
2. **`GEAR JUNK <ids>`** (20 in a command), **then the list again and THE GATE** (`scrapGate`).
3. **`GEAR CLEANUP JUNK`** without CONFIRM (`cleanupLine`, `cleanupDoubt`), judged at the prompt behind it. The `(#id)`s are exactly the pieces that the run showed: none more, none less, none twice; the count and the sum fit; no line is unknown (HELP GEAR says that it warns about the cap, and how that reads is not known); the ephemera held plus the sum is 999 or less.
4. **The list once more, and THE GATE again** (`scrapConfirm`). It checks the list that the game sent about 1.5 s (`listSettle`) before the CONFIRM; a GEAR JUNK or WEAR that the player types in that window is not seen.

**THE GATE** believes only the list that was just read. Every row of the run's first list is still there (a filter, a page or a gift makes it "not whole"); each tagged row was shown as going, is not worn and is unchanged (effect, slot, set, rarity, constraint, maximum, no months added); its keeper is there, untagged and unchanged, in the same group, with more points or as many and not the weaker twin (`holdsPlace`); the number of tagged rows is the number of the headline.

Only then goes `GEAR CLEANUP JUNK CONFIRM`. Any doubt, a silence of 10 s, a row that does not parse, `gearaudit stop`, a reload or a disconnect: no CONFIRM, and the reason. LEVI sends `GEAR UNTAG` for
the pieces of this run (`scrapFailed`), reads the list once, and prints the command for what still has the tag; without a connection it prints the command only.

**How the game answers the CONFIRM is not captured, so nothing reads it:** the list 1.5 s later is the judge (`scrapDone`), against the list just before the CONFIRM. DONE needs a whole list. When another
row is missing, or no list comes: "NOT SURE", nothing is saved, no row leaves the audit, and the audit no longer counts. Only the ids that the run destroyed leave `gearAudit.data`.

- **While it runs**, `gearaudit clear` and `gearaudit load` refuse: they would change the table that it compares with.
- **It refuses** when the audit is not of this session (`gearAudit.audit`, never saved; a load, a clear, a reload or a disconnect drops it), is incomplete, or something still runs, and when no set has the given name.
- **GEAR CLEANUP JUNK has no filter.** So **`scrap <set> go` refuses while a piece outside that set has the junk tag**, also with `tagged`, and prints the GEAR UNTAG command.
- **The cap** (999, read from the list's last line). When the sum passes it, the pieces of the lowest worth wait. When the tagged pieces alone pass it, nothing goes. A restore first makes room.
- **It leaves alone** (`heldBack`, and it says how many and why): a piece that we wear; a status that is not plain `unequipped`; a piece under a tag of the player's own (**`GEAR TAG <id> keep` keeps a piece**); a probe with an unknown field, with no `[Mark as junk]` (a piece that was probed under the junk tag has only `[Equip]`: that is ordinary), or with a link other than `[Equip]`; more than one effect; a "[word]" that is no denizen type (`[Undead] damage`, `[Undead] resist`) or that the effect does not name; any line of the effect that gives no points (`unreadEffects`). These ask for what an ordinary piece shows, because a preserved piece has not been captured.
- Tests: the last one of the scrap block runs 200 random lists with one random event each (stop, disconnect, hidden rows, a gift, a tag, a transform, worn or not) and a second run, and judges each CONFIRM by the game's books with a score of its own.
- History: up to v4.7.680 it sent `GEAR SCRAP <id> CONFIRM` for each recommendation with no question; up to v4.7.787 it only tagged, and one tagged piece in the list stopped every scrap (the heading `Untagged:` was read as a tag).

### `gearaudit restore go` (2026-12-21, the maintainer: "We use the essence to restore out equipped gear")

Only worn pieces (the star of the list read just before), the fewest months left first, never one at its maximum or with 3 of 3 restorations. One `GEAR RESTORE <id>` at a time: out of the tower, basher off, no fight for
two minutes (`ataxiaNightly.inWade` / `inFight`), not prone, balance and equilibrium up. 4 s later, when both are up again, it reads the list and judges (`restoreListed`): **the months went up and the
ephemera went down**, else it stops and shows what the game said. No sentence of the answer is captured, so none is matched.

**The price is an ESTIMATE: 1 ephemera for each month of the maximum** (HELP: it "charges for all the months it adds", and it adds the whole maximum). The first restore of a session shows the real one: `gearAudit.restoreRate`
= the ephemera that went / the maximum months (session state, printed). It stops at the first piece that the ephemera does not pay for; it does not skip to a cheaper one. While the price is an estimate it does not say that a piece cannot be paid for: it says that the
estimate is above what we hold, and prints `GEAR RESTORE <id>` for the player to try.

**Open, for the live run (live check 783):** the answers to GEAR JUNK, to the CONFIRM and to GEAR RESTORE; the price; how GEAR CLEANUP JUNK reads for one piece and at the cap; the look of a piece with a tag of the player's own and of a preserved one.

### The rage floor

Trigger 380 reads "Your attacks will deal N% bonus damage so long as you have M battlerage or more" from the game's summary of worn gear and sets `ataxiaBasher.rageFloor`. **GEAR PROBE prints the same sentence, also for a piece that we do not wear**, so an audit set the floor from the last such piece that it probed. Trigger 380 now also reads the probe's `Status:` line, and an unworn status counts until that probe ends: at its closing rule, or at a prompt that does not stand between two pages (`onFloorLine`). The sentence must open its line, so a chat that quotes it changes nothing, and an audit sets nothing.

**A tower-only piece (2026-12-21).** A chest piece whose effect "persists only within the waters of the Mnemosyne"
pays nothing outside, but its floor held everywhere (COLLIDE waited for 54 rage instead of 14). Now that line, as the
next game line after the floor sentence (`ataxiaTemp.gameLine`), sets `ataxiaBasher.rageFloorTower`, and
`ataxiaBasher_rageAfford` uses no floor while we are not in the tower. Without the line the floor holds everywhere, as
before: the probe prints it; whether the TOTAL BONUSES summary does has not been captured (and reading the summary
without it clears the mark). `bash floor <n|off>` clears the mark, so a floor typed by hand holds everywhere;
Berserker's Edge's 100 ignores it. A floor saved before this is judged once from the worn chest piece of the audit
(`gearAudit.markTowerFloor`).

**Persistence:** `gearaudit` file via `table.save/load` with `_ataxia_backup` fallback (also when the file is empty or does not load).

### The wording of each effect (2026-12-21)

The sentences of 52 pieces (26 families of the list's phrases) are in `kb/raw/live/2026-12-21_gear_junk_restore.txt`, among them the 15 that had no wording on file or no points on 2026-12-15. Each one is read, scored, in a
category and has a short form (`test_gear_audit.lua`, "the game's sentences of 2026-12-21"). A sentence that nobody has captured gives no points, and its piece is never scrapped.
