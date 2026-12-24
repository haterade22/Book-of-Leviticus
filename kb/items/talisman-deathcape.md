---
topic: talisman-deathcape
confidence: mixed (tagged per claim)
sources:
  - kb/raw/help/19.24.2_death-talismans.txt
  - kb/raw/live/2026-12-04_talisman-info-deathcape.txt
  - kb/raw/players/deathcape-reset-user-2026-12-04.txt
  - kb/raw/live/master_of_four_proc_2026-11-29.txt
  - kb/raw/live/2026-12-04_deathcape-kill-line-two-rows.txt
  - kb/raw/announcements/old_changes_2021.txt
code:
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/021_Death_Cape.lua
  - src_new/triggers/levi_ataxia/for_levi/leviticus/343_Cape_Stack.lua
  - src_new/scripts/levi_ataxia/levi/levi_scripts/update_windows/007_showCape.lua
  - src_new/timers/levi_ataxia/for_levi/levi_062424/death_cape/001_Deathcape_Timer.lua
  - src_new/scripts/levi_ataxia/levi/levi_scripts/build_windows/016_buildVitalBars.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/014_Boon_Advisor.lua
  - src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/130_Claim_Another_Boon.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/genrunning/001_Bashing_API.lua
last_verified: 2026-12-15
---

# The death cape (a sycophantic shoulder cape)

A Death set talisman that we wear. Each denizen we kill adds to our maximum health, up to 150% of the
standard maximum. The bonus goes away when we kill nothing for a time. In the Mnemosyne tower a full
stack is a third of our maximum health, and the boon screen, where we kill nothing, is where we lose it.
Its record in the card database ([cards.json](cards.json), key `deathcape`) ranks it first among our bashing aids;
this page stays the home of how the stack is measured.

## Facts

- **Effect:** "killing a denizen confers a bonus to your total maximum health. This increases up to
  150% of standard maximum." Not against loyal entities. **CONFIRMED (HELP 19.24.2, TALISMAN INFO
  DEATHCAPE)**.
- **Kills to a full stack: 50; one kill is one point** (1% of the standard maximum). **CONFIRMED (OURS)**: 56 ripples in
  which the stack was building, the gain divided by the kills: median 1.00, quartiles 0.99 and 1.00 (wades 194 to 209, GMCP
  `maxhp` in `.wades/journal`). Told before (the maintainer, 2026-12-04: "it also takes 50 kills to completely charge up").
- **A death takes the whole stack at once.** **CONFIRMED (announcement, `raw/announcements/old_changes_2021.txt:301`: "Dying will now
  clear deathcape stacks immediately."; and OURS, every death with `maxhp` recorded).** **Exception since Season 3 (classleads 179 (2026-12-19), BASE): with Gravedigger held a death no longer empties the cape; it still fades after a time without a kill. UNVERIFIED in play (no death with it recorded): the code keeps the count and the standard (`021_Death_Cape.lua`, `C.onDeath`).**
- **No heal of its own is documented.** HELP and TALISMAN INFO name only the maximum health. The boon text calls it "the life-stealing
  effect"; what Death's Demise took in wade 209 is the stack (`maxhp` 14199 to 12605). A heal at a kill is **UNVERIFIED**.
- **GMCP `Char.Vitals.maxhp` carries the stack.** **INFERRED (OURS, the wade log in the Mudlet profile,
  `wades/2026-12-03_150638.jsonl` and `2026-12-04_093109.jsonl`, not in git):** our maximum outside the
  tower is 8915, and a WADE STATUS row read 13372 = 1.5 x 8915 at ripple 5 of one wade and ripple 17 of
  another; other rows moved in steps of 89 or 90, 1% of 8915 (11856, 11946, 12035). This is what lets the
  code measure the stack. Between ripples 19 and 33 of the wade of 2026-12-03 the rows stayed within one
  or two steps of 11856: the stack did not last from one ripple to the next.
- **Time to the reset: 240 s from the last kill.** **CONFIRMED (OURS)**: 88 measured drops from 2026-12-09 to 2026-12-15 (the `cape`
  rows "measured the reset" of the decision logs), 240 to 247 s but for two (182 s and 196 s, both with Death's Demise held). Another
  player's 180 s (TOLD, 2026-12-04) is refuted for us. Conflict #87 in [CONFLICTS.md](../CONFLICTS.md).
- **All at once.** Where the drop and the return to the standard were both seen, they had the same second (241 s and 241 s, wades
  197, 203, 204, 205, 208). One row differs (wade 202: 240 s, back at 317 s).
- **Line seen (ours):** "You feel a surge of energy course through your body as a sycophantic shoulder
  cape feeds upon the lifeforce of your fallen foe." 127 columns: **it reaches Mudlet in two rows**,
  "...feeds upon the lifeforce of your " and "fallen foe." (**CONFIRMED, OURS:** the live buffer,
  2026-12-04, read with the Mudlet MCP: 79 cape lines in the last 20,000 rows, every one split there;
  `raw/live/2026-12-04_deathcape-kill-line-two-rows.txt`).
  A paste shows it whole (`raw/live/master_of_four_proc_2026-11-29.txt:18`). Until 2026-12-04 both
  triggers that read it anchored on the whole line and never matched: no kill was ever counted. Trigger
  `343_Cape_Stack.lua:35` now matches up to "feeds upon the lifeforce". No line is captured for the reset.
- **Boons that change it:** Death's Demise ("you can no longer benefit from the life-stealing effect of
  a death cape") and Gravedigger ("Your death cape can now stack up to 200% of your health"; Season 3: the full cape is +100% of the health (doubling it), not +200%, and a death no longer empties it, classleads 179 (2026-12-19), BASE; the game's own text is pending)
  (`mnemosyne/010_Boon_Seed.lua:104,162`). Gravedigger is voided by Death's Demise
  (`014_Boon_Advisor.lua:142`).
- **Death's Demise, measured (OURS, Season 2):** the claim sets `maxhp` to 1.33 times the standard, the first echo to 1.55, the second to 1.77 (Season 3, classleads 179 (2026-12-19), BASE: +33% for each echo and 3 echoes at most, so 1.66 and 1.99 expected: not measured by us)
  (wades 197, 203, 206, 207, 208). A death does not take it (wade 202: 14909 after a death on a standard of 11210). With it held the
  cape gives about 1 point a ripple, not a kill, and loses it at a reset (at most +10 in our wades).
- **A boon that moves `maxhp` per kill:** Bodybuilder ("Each kill on a denizen grants you 2 additional
  maximum health", no echo; the game's text, contemplated 2026-12-19; until then 3, and 6 with its echo; not measured by us). That health is
  not the cape's, so the code raises the standard by it at each kill while the boon is held this run
  (`C.bodybuilder`, `021:203`; 3 for each claim of it in the run, more than two claims **INFERRED**).
  Without it a reset fell 0.9% above the standard after 30 kills and was never seen.

## Against Death's Demise (OURS, 2026-12-15)

The maintainer: "The problem with the death cape is once you die in the later wades, it is almost impossible to build up your cape which
is why people choose death demise". Our numbers say the same. Source: `.wades/wades.db` (209 wades, 5,780 screens) and the 16 wades with
`maxhp` recorded (194 to 209).

| Fact | Number |
|---|---|
| Kills a ripple, at ripples 1-10 / 11-20 / 21-30 / 31+ | 15.2 / 15.3 / 13.2 / 12.1 |
| Seconds a kill, the same ripples | 13.8 / 15.5 / 17.8 / 33.2 |
| Resets in ripples entered with +10% or more | 3 of 107 / 1 of 88 / 1 of 42 / 2 of 13 |
| Share of the fight time with the cape under +33% | 25% / 4% / 8% / 48% (the last: 37 minutes only) |
| The stack at our deaths without Death's Demise or Gravedigger (wades 198, 204, 205) | first deaths +50, +50, +15; the later ones +17, 0, +4, 0, +5, 0 |
| Kills from the first death to the end (13 wades to 2026-12-15; 18 wades to 2026-12-21: median 30, 3 to 244) | median 20 (3 to 153); 4 of 13 had 33 or more, 3 more than 50 |
| Back at +33% after a first death without Death's Demise | 1 of 4 wades (205: two ripples later, at +50% one later, then a reset and the end) |
| Every death in the last three ripples of the wade | 11 of 13 wades |
| A held Death's Demise offered again | 89 of 2,362 later screens (3.8%); 57 of 111 wades (51%) (counted again 2026-12-22; until then several screens of one ripple were one) |

**The expected bonus to the maximum health** over the rest of the wade, and over its last three ripples (a Monte Carlo of 2026-12-15 with 3.5% and 13 wades, not run again, so the Death's Demise side is a little low;
three copies at most). The 95% interval is a bootstrap over the 16 wades, for Death's Demise minus the cape.

| State | Cape | Death's Demise | Difference | Cape, last 3 | Death's Demise, last 3 | Difference |
|---|---|---|---|---|---|---|
| ripple 2, stack +15 | 42 | 44 | +2 (-1 .. +5) | 30 | 51 | +22 (+14 .. +30) |
| ripple 10, stack +50 | 42 | 41 | -1 (-4 .. +2) | 30 | 47 | +18 (+12 .. +24) |
| ripple 17, stack +48 | 41 | 40 | 0 (-3 .. +3) | 29 | 45 | +17 (+11 .. +23) |
| ripple 25, stack +50 | 37 | 38 | +2 (-2 .. +6) | 27 | 42 | +15 (+7 .. +21) |
| ripple 30, stack +50 | 34 | 37 | +4 (-2 .. +12) | 27 | 40 | +13 (+6 .. +21) |
| after a death, stack 0, ripple 30 | 14 | 35 | +21 | 15 | 35 | +20 |
| after a death, stack +50 again, ripple 30 | 45 | 35 | -10 (one wade got there) | 44 | 35 | -9 |

**The maintainer's rule outranks this table (2026-12-21):** "Death's Demise needs to be taken before ripple 15 or else it isn't good for us
because we need as many ripples as we can to try and max it out." The advisor follows it since v4.7.784: the first copy from ripple 15 on is
no top pick.

**What follows from the numbers alone.** No cut by ripple shows: with a full cape and no death the two are equal over the rest of the wade, and the first
copy stays at the top as before. After a death it is clearly better. The one state in which the cape is ahead (a death, and the stack
back near +50%) was reached by one wade, so it changes nothing. **Gravedigger** (Season 2 figures; since Season 3 it keeps the cape through a death and the full cape is +100%, classleads 179 (2026-12-19), BASE) lifts only the part above +50%: after a death it needs
51 - stack kills before it gives anything, and the median of our 18 wades (to 2026-12-21) had 30 left after the first death (3 to 244). **The maintainer's word outranks this (2026-12-22): "gravedigger is amazing at all levels".** The advisor keeps it on top at every ripple since v4.7.812.

**Limits.** The death, the resets and the kills are drawn without regard to the boon: whether the +17 points of a full cape prevent
the first death is not known (first deaths at ripples 16-30: 2 in 106 with Death's Demise, 3 in 86 with the cape, one of them with Gravedigger). What a pick costs, the
other boon on the screen, is not in the table. Resilience of Lessers (20% resistance to all damage) was beside the first copy on 30
screens and was never taken. If 20% means a fifth less damage, +20% beside a worn cape is worth more than the first copy in every state
(ripple 17: 1.41 / 0.80 = 1.76 against 1.40). How resistances add up is not measured: AUDIT shows a
"multiplicative running total" (`raw/announcements/old_changes_2026.txt:1125`), so a fifth less is likely (**INFERRED**). Break-even, by
the last three ripples: a hit at 0.89 of its size or less (full cape, no death, ripple 17: 1.29 / 1.45), 0.84 after a death (over the rest of
the wade: 1.14 / 1.35), 0.75 with no cape (1 / 1.33). **OPEN**, live check 194 says what to read; until then the maintainer's order stands:
Death's Demise first.

## How it is measured (`021_Death_Cape.lua`)

- **The standard maximum** is `maxhp` while no stack is known (count 0) (`C.onVitals`, `:423`). A boon
  claim (from the send, `C.onClaimSent` `:536`) and a wave's start (GO!, an affix) open an 8 s window in
  which the standard moves with `maxhp` by the same factor (`C.rebase`, `:405`), except for a fall onto
  the standard 60 s or more after the last kill: that is the cape's own reset, measured as any other
  (`capeFall`, `:383`). A new run, its end, a pause (WADE STILL) and leaving the tower end the measurement
  of that cycle, and with no stack known the standard is taken again (`C.onRunEdge`, `:705`). `maxhp`
  below the standard lowers it (boons gone, or a standard taken over a stack). Stack = `maxhp / standard
  - 1`, under 0.5% is none (`C.stackPct`, `:163`).
- **A standard that may hold a stack.** A standard taken while no reset has been seen this session (Mudlet
  started in the middle of a wade) is marked: while the mark holds, a reading at the standard is not "no
  stack", the count is not ended at the standard, and the kill count decides the pick. The mark ends when
  `maxhp` falls from above the standard to it or below (`track`, `:343`).
- **GMCP comes before the text.** When an event's line arrives, the code has already read the `maxhp` that
  the event brought. So a new sample is held 3 s (`C.PENDING`) and saved only if no run edge, pause,
  leave or death comes in that time (`hold`, `:305`; `dropPending`, `:313`; the death from
  `genrunning/001_Bashing_API.lua:172`). While a SURVEY ask is open (`ataxiaTemp.mnemLeftTimer`,
  `basher/001_Bashing_Functions.lua:2144`: when the run's end was missed, the leave comes only from it, after
  up to three 2 s windows) the sample waits longer (`surveyOpen`, `:271`). A run edge also takes back a
  sample saved within its lookback + 3 s (`C.onRunEdge`), with one echo. GO! undoes what its own reading
  (the one within 0.25 s before the line) did, and opens its window from the reading before it
  (`C.rebase`). The first kill inside a window takes back the rise of its own reading and closes the window
  (`C.onKill`, `:457`). A death ends an open window and takes the standard again at the next reading
  (`C.onDeath`, `:485`): a window would carry the death's change of `maxhp` into the standard. With Gravedigger held (Season 3) `C.onDeath` keeps the count and the standard instead.
- **The reset time:** from the last kill, the first drop of `maxhp` with no kill in between and the return
  to the standard are one sample, saved in `ataxia.settings.cape.samples` (the last 10). A drop counts only
  when the reading before it is at most 5 s old (`C.RECENT`: after a longer quiet the drop happened
  somewhere in it, and the late reading would make a reset that is too long), and only at margin + 30 s
  or more after the last kill (`C.minSample`, `:110`: the screen opens at the wave's last kill, so a
  shorter reset leaves no time to read it). The smallest such drop is the reset time once one exists; else
  the told value, `ataxia.settings.cape.reset` (default 180, read with `or` and written only when set) (`C.resetSecs`,
  `:137`). A death ends the cycle (no sample).

## What it means for our code

Built 2026-12-04 (claim `cape-autopick`): the boon screen holds us without kills, a claim waits for its
confirmation, and the next kill can take more time.

- **One owner of the kill:** trigger 343 calls `ataxiaCape.onKill` (`021:457`): the stamp of the last
  kill (getEpoch, `ataxiaTemp.cape.lastKill`) and the count (at most 50). A death reaches the cape from the
  real death path once it is a death: trigger 407 (or 406) -> `ataxiaBasher_onDeath`
  (`genrunning/001_Bashing_API.lua:172`), below the Wrath and Righteousness hold (a save is no death). The
  cape window
  (`update_windows/007_showCape.lua:48-94`), its timer (`death_cape/001_Deathcape_Timer.lua`) and the
  vital bar (`build_windows/016_buildVitalBars.lua:395`) read `ataxiaCape.view()`: the same reset time,
  not 240 s. The old DeathCape trigger is deleted.
- **The boon screen line:** `cape: +38% health, 41 s left` (`C.screenLine`, `021:229`, printed by
  `014_Boon_Advisor.lua:986`). None with no cape kill this session, with no stack, or with Death's Demise
  held.
- **The automatic pick** (`C.plan`, `021:636`): while the offer screen is open and unclaimed, without
  Death's Demise, with a kill since the stack last ended, and with a stack (or kills counted when the stack
  is not measured yet, or the standard may hold one): when the time since
  the last kill reaches reset - margin (margin `ataxia.settings.cape.margin`, default 60 s, the
  maintainer's), it claims the option the advisor marks RECOMMEND (`M.recommendOf`,
  `014_Boon_Advisor.lua:864`) through the BOON CLAIM alias, so the claim waits for the game's answer like
  one by hand. One timer on `ataxiaTemp.cape.timer`, killed when the screen closes, a claim goes out, a
  kill comes (then armed again from the new stamp), the run ends, we leave the tower or the pick is
  switched off. No clean RECOMMEND, or a refusal: a warning with the reason and the seconds left, no
  guess, and never a second claim for one pick. Every decision is a decision log row (system `cape`)
  and one echo; with no cape kill this session the row only.
- **A second pick** (Negotiator's Prospero's Fortune): the game answers the claim with `Claim another
  boon.` and prints no new screen ([mechanics/mnemosyne-boons.md](../mechanics/mnemosyne-boons.md)).
  Trigger `mnemosyne/130_Claim_Another_Boon.lua` calls `C.onAnotherPick` (`021:554`): the screen opens
  again with its options less the one claimed, and the pick claims the RECOMMEND that the advisor's own
  ranking (`M.rankOffer`, `M.recommendOf`) gives for the options left, never one that is no longer offered
  (`C.recommendation`, `021:607`). No clean RECOMMEND among them: a warning, no guess.
- **Commands:** `mnem capepick [on|off|at <s>|reset <s>|forget]`
  ([05-commands.md](../../.claude/projects/mnemosyne/05-commands.md)). A value out of range names its limit.
- **Seen live:** the automatic claim (wade 209, ripple 16), the drop of `maxhp` at the reset and at a death (above).
- **NOT SEEN LIVE:** the second pick, the 8 s window after a claim (when the game's new `maxhp` arrives), whether GO!'s own `maxhp`
  comes before its line and how long before (OPEN: an affix reading more than 0.25 s before GO! is read as a drop), and
  Bodybuilder's gain per kill.

## Conflicts

- #87: the reset time. RESOLVED 2026-12-15: 240 s, measured.
