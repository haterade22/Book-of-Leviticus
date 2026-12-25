# Supplies: enough cures for one long wade (`levi supplies`, the first step of `gowade`)

The maintainer, 2026-12-16: before `gowade` goes to the wade, check that we have enough herbs, minerals, salves and
elixirs to last, against the maximum that the game and our artefacts allow; later, restock in Mhaldor from the
cheapest `DIRECTORY` shop, with gold from the top hat, the pack or the bank.

**Stage A (built, v4.7.699): the check.** It only asks the game and reads. **Stage B (built, not released): the food
and the restock** -- the food count, `levi restock`, gowade's food step, and eating at the first hunger line. The
maintainer, 2026-12-16: "stock up on food til about 300 stock to ensure we are good for wading with gowade", food first.
**The fluids (v4.7.788)**: `levi restock go cures` fills the rift and the empty vials from the shops' tuns ("Fluids from the tuns", below).

| File | What |
|---|---|
| `src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/025_Supplies.lua` | parsers, maxima, comparison, the table, DIRECTORY prices |
| `src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/019_Go_Wade.lua` | stage `supplies` before `check`; `gowade force` |
| `src_new/aliases/levi_ataxia/for_levi/levi_062424/208_Supplies.lua` | `levi supplies` |
| `src_new/tests/test_supplies.lua` | the real parsers on the game's own text of 2026-12-16; gowade's supply and food steps |
| `tools/supply_use.py` | how much our wades use: per wade, per hour, one long wade; `--lua` prints `SUP.NEED` |
| `src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/026_Restock.lua` | `levi restock`: the plan, the run, the gold safety's pause |
| `src_new/aliases/levi_ataxia/for_levi/levi_062424/210_Restock.lua` | `levi restock ...` and `aconfig restock ...`; the only caller of the run |
| `src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/022_Horn_Of_Plenty.lua` | carried food first, then the horn; the hunger episode (eat, STAT, again) |
| `src_new/triggers/levi_ataxia/for_levi/leviticus/814_Hunger_Lines.lua` | the game's five hunger lines |
| `src_new/triggers/levi_ataxia/for_levi/leviticus/anti-theft_gold/001_Gold_from_pack.lua` | the gold safety; it rests while a restock run has it paused |
| `src_new/tests/test_restock.lua` | the WARES text, the run and each of its endings, the gold safety, GO never by code, the hunger lines |
| `tools/food_use.py` | how much food our wades eat, the hunger lines, the pass-outs, the STAT words; it derives no need |

## Commands

| Command | What it does |
|---|---|
| `levi supplies` | Sends `ELIXSUM` and `IR`, prints one table: item, where (vials or rift), have, max, one long wade, short (to two long wades), price, state; then each fluid (vials + rift) against the plan for 100 ripples (`SUP.DEEP`) with what is short; then the food line (GMCP's inventory and the horn) |
| `levi restock [dry\|go\|stop] [food\|cures\|all]` | DRY (the default) asks only and prints the plan; with `cures` or `all` it sends one `DIRECTORY <fluid>` for each fluid to buy (2.9 s of balance each), so stand in the city. GO buys: the maintainer types it, nothing else starts it. STOP ends a run |
| `aconfig restock [cap <gold>\|food <n>\|gold <container>\|horn on\|off\|<key> default\|goldok]` | The cap of one run (50,000 gp), the food target (300), the gold container (the maintainer's wyrmskin pack `pack409321`, else the basher's gold pack), whether the horn counts. Only what is set is saved; `<key> default` removes it; `goldok` clears the gold note |
| `DIRECTORY <food word>` (the game's) | `meats`, `bread`, `food` ... (`SUP.FOOD_WORDS`): every row is kept by shop for `levi restock`, its item joins the known foods |
| `gowade` | Runs the check first, then the food step (below; **OFF since v4.7.728**: the maintainer, 2026-12-17, "We cant II FOOD yet so just comment out this and dont worry about food for now" -- GMCP sent no inventory in 6 s and every gowade stopped at 'food'; `ataxiaGoWade.FOOD_ON = false` in `mnemosyne/019`, one line "food not checked (off for now)"). For the maintainer (`ataxia_isMaintainer()`), a cure below one long wade, or one not read, stops it before it leaves, with the table. Any other player gets the table as advice and goes on: `SUP.NEED` is OUR use. All fine: one line |
| `gowade force` | The same run; a shortfall, or an answer that we cannot read, does not stop it |
| `DIRECTORY <cure>` (the game's, typed by the player) | The cheapest row is recorded as that cure's price (`<profile>/levi_supplies.lua`). Only for a cure in `SUP.NEED` or a curing herb. The window ends at the closing rule, at the next DIRECTORY (it is saved first) or after 5 s. A row counts only when its item names the searched word (a row of an earlier search can land in the window); a tun row names no fluid, so it is kept: the search lists only the tuns of that fluid (live check 217). `levi restock` asks through the same window, without the `PRICE --` line |

## The facts it rests on

| Fact | Source | Confidence |
|---|---|---|
| The rift holds 2500 of each herb, mineral, commodity; 2000 sips of health and mana; 1000 sips of most other fluids | HELP 7.14, `kb/raw/help/7.14_the-rift.txt` | HELP |
| Our vault and faucet each quadruple it: `rift_expand` level 2 (Prospero's Greater Vault), `fluid_expansion` level 3 (Phaestean Faucet) | `docs/my-artefacts.md`; the item catalog (`item_catalog/002`: lesser vault x2, greater x4; tap x2, spigot x3, faucet x4); live `ataxia_artefact()` 2026-12-16 | CONFIRMED (OURS) |
| The live rift agrees: bisemutum 10000, mana 8000, epidermal, restoration, speed 4000; nothing above | the maintainer's `IR`, 2026-12-16 09:41 (the test file holds it) | CONFIRMED (OURS) |
| A vial holds 200 sips; FILL `<vial>` WITH `<fluid>` FROM RIFT | HELP 18.10.13, 7.14 | HELP |
| No mending in the rift's Salves (caloric, epidermal, mass, restoration only): mending lives in 11 vials (2047 sips) | the same `IR` and `ELIXSUM` | CONFIRMED (OURS) |
| An empty vial refills ITSELF from the rift, with no command of ours, while the rift has that fluid: "You quickly refill a stygian vial with a caloric salve from your rift, bringing the total sips remaining in your rift to 200." (An older row here said that no vial is refilled: the 3 records of 2026-12-15 had no `FILL` row, and nobody had looked for the game's own line.) | `kb/raw/live/2026-12-21_mending-out_restore.txt`, three times on 2026-12-21 | CONFIRMED (OURS) |
| With none in the rift the vial stays empty, and the line does not name the salve: "You have emptied a stygian vial of its salve." | the same file | CONFIRMED (OURS) |
| GMCP `IRE.Rift.List` carries every rift item, fluids too; `Char.Status` has `gold` and `bank` | live, 2026-12-16 (121 rift items) | CONFIRMED (OURS) |
| `Char.Status.gold` is the hand AND the containers: 4552783 = 145560 + 4407223 of the game's `GOLD`; with none in the hand, 4547083 = 4547083 | `kb/raw/live/2026-12-21_tun-refills_gold_ir.txt`, part 6 | CONFIRMED (OURS) |
| Our own rift table (`ataxiaTemp.riftContents`) did not follow the tun fills of mending, caloric and venom (it did for health; cause UNKNOWN); `IRE.Rift.Request` brings the whole list within 0.06 s | the same file, part 8 | OURS, one day |
| A tun refill is 200 sips; `FILL <container or RIFT> WITH <tun>` with the gold in hand; the price is per refill | HELP 6.8.5, 7.15 | HELP |
| `fill rift with mending`: "You pay 90 gold sovereigns and fill your rift with 200 applications of ..."; at the maximum "Your rift is too full."; `fill empty with mending`: "You carefully turn a small spigot on a copper-banded oak tun and fill a stygian vial with ..., paying 90 gold sovereigns."; no empty vial: "What do you wish to fill?"; the tun is out: "There are no tuns matching that description stocked in this shop."; a shop with no tun: the FILL syntax | `kb/raw/live/2026-12-21_tun-refills_gold_ir.txt`, parts 1-5 | CONFIRMED (OURS); the typed commands are not in the console |
| The fluid's word names the tun when a shop has several | from "There are no tuns matching that description ...", when only the mending had run out | INFERRED; live check 782 |
| `DIRECTORY <fluid>` lists only the tuns of that fluid that still have a refill: the lists of mending, caloric, health and immunity differ, and a shop left the mending list when its mending ran out | the same file, parts 1, 2, 7 | CONFIRMED (OURS) |
| DIRECTORY lists the shops of the current area or city only, at the stock price, before the shop's policies | HELP 6.8 | HELP |
| `DIRECTORY` used balance (2.9 s); `ELIXSUM` and `IR` printed no balance line | the maintainer's console, 2026-12-16 09:42 | OURS, one sample each |
| The game's DIRECTORY row has the shop from column 49 with no parentheses: the mapper's trigger 052 (`^.{47} (.+)$`) blanks it and echoes `(shop)` | `src_new/triggers/mudlet-mapper/mudlet_mapper/achaea/052_Make_shop_name_clickable.lua` | CODE; the raw row is live check 216 |
| The verbatim ELIXSUM, IR and DIRECTORY text | `kb/raw/live/2026-12-16_elixsum-ir-directory.txt` | OURS |

## How much a wade uses (`tools/supply_use.py`, 2026-12-16)

The need of one long wade = the highest rate an hour of any record x the hours of the longest of the last 10 wades. OURS, 2026-12-24:

- **The records:** three of 2026-12-15 (Runewarden 1.12 h and 1.33 h, Bard 2.45 h; on the other computer), nine of 2026-12-21 to 24 (Runewarden 6, Serpent 3; 14.0 h).
- **The long wade:** number 213, Runewarden, ripples 1 to 76, **5.74 h**. Its four pauses of more than an hour (`GAP`; 50.7 h) are not counted. Until 2026-12-24 the tool left out
  each wade with such a pause, so it used wade 209 (5.14 h, ripples 1 to 51). A shorter pause counts as wade time: the safe error for a stock target.
- **A rate goes down by hand only.** `--lua` keeps the shipped rate where these records show less, for the records behind it can be on the other computer.
- **Potash** was the upper bound of a replay at the 90% line (340 an hour). Seven records with that line (v4.7.820 to 839) use 6 to 291 an hour: the need is 1,673, measured.

No herb was used: we cure with minerals. A row counts a cure that SSC SENT, so a refused one counts too: a little
high, which is the safe side. Re-run the tool when more records exist and paste `--lua` into `SUP.NEED`.
The tool reads every CLOSED record of this computer and of the other one (`wade_raw.every_record`, 2026-12-24); with `--out <folder>` only the records in that folder.

**A fluid is the vials AND the rift (2026-12-24).** An empty vial refills itself from the rift: 16 times in the records of 2026-12-21 to 23 (mending 7, caloric 5, health 3,
immunity 1). Until then the check counted the vials alone, from the time when that was not known, so `gowade` would have stopped at 1,800 sips of mending in 11 vials with 4,000 in the rift.
With no vial for a fluid the rift counts for nothing, and a rift that was not read counts for nothing.

### The use by depth, and a wade of 100 ripples (2026-12-21, OURS: one Runewarden wade, ripples 17 to 53, 2 h 13 min)

Sips and applications of a ripple, from the `[Curing]:` rows of the raw record. The mending ran out in ripple 52, so its last number is too low.

| Fluid | Ripples 17-40 | Ripples 41-53 | The most in one ripple | All | Plan for 100 ripples |
|---|---|---|---|---|---|
| mending | 11 | 20 or more | 81 (ripple 45, Ricketts) | 517 | 3,500 |
| caloric | 5 | 18 | 162 (ripple 52, an ice ripple) | 339 | 2,500 |
| health | 5 | 10 | 28 | 243 | 2,500 |
| mana | under 0.2 | 15 | 81 (ripple 47) | 187 | 2,000 |
| epidermal | 1 | 1.5 | 8 | 45 | 600 (300 until 2026-12-24) |
| immunity | 0.5 | 0.6 | 4 | 20 | 200 |
| restoration | under 0.2 | 0.6 | 3 | 11 | 150 |
| speed, frost, venom | | | 2 | 15 | 100 each |

The plan column is `SUP.DEEP` in 025 (levitation 100 too). It is an ESTIMATE: ripples 53 to 100 at 1.5 times the rate of 41 to 53, a margin, and the higher rates of the wades of 2026-12-15 for health and
immunity. The affixes decide more than the depth: Ricketts for mending, ice for caloric.

**Below ripple 53 (OURS, one wade: number 213 in `.wades`, Runewarden, December 2026; sips or applications a ripple, UNCHECKED).**

| Fluid | Ripples 41-52 | Ripples 54-76 |
|---|---|---|
| mending | 20.4 | 16.3 |
| caloric | 18.2 | 4.9 |
| health | 9.6 | 10.8 |
| mana | 15.3 | 11.9 |

So the rate did not go up by 1.5 below ripple 53: three of the four fell. Ripple 53 itself is left out, with 143 mending in the one ripple; 53 to 76 is
21.6 mending a ripple. The Serpent's wade 216 used 29.4 at 41 to 54. One wade each, so its affixes weigh heavily.

**By depth, all nine records of 2026-12-21 to 24 (OURS; 168 ripples; sips or applications a ripple, the mean of the band, and the worst wade with five ripples or more in it).**

| Fluid | Ripples 1-20 (64) | 21-40 (54) | 41-53 (26) | 54-76 (24) |
|---|---|---|---|---|
| mending | 4.1, worst 6.7 | 10.2, 13.2 | 29.5, 29.8 | 17.0, 16.3 |
| caloric | 1.1, 2.9 | 5.8, 12.0 | 15.5, 17.2 | 4.8, 4.9 |
| health | 3.1, 3.9 | 6.3, 11.1 | 11.2, 13.6 | 11.2, 10.8 |
| mana | 0.2, 0.6 | 0.4, 0.9 | 12.1, 20.9 | 11.5, 11.9 |
| epidermal | 0.4, 0.9 | 1.7, 5.7 | 2.6, 2.9 | 3.5, 2.7 |
| immunity | 0.5, 0.8 | 0.6, 1.5 | 0.9, 1.1 | 1.5, 1.3 |
| restoration | 0.4, 0.8 | 0.3, 0.8 | 0.7, 0.8 | 0.1, 0.1 |

At the worst rates a wade of 100 ripples takes about 1,600 mending, 1,000 health, 860 mana, 750 caloric and 330 epidermal, so `SUP.DEEP` covers it about twice. Only its epidermal
went up (300 to 600): it stood under the need of one long wade (509). A test holds that for each fluid of the plan.

## The cure watch (v4.7.787, `mnemosyne/029_Cure_Watch.lua`)

`levi supplies` asks before a wade that `gowade` starts. The cure watch asks IN the tower, however the wade began: `ELIXSUM`, its rows hidden, at each new
ripple (60 s apart) and at the line of an emptied vial (trigger `mnemosyne/159`, 3 s apart). The sips are the vials plus the rift (a fresh
`IRE.Rift.Request` first, for our rift table can be stale after a tun fill). LOW is less than one hour of
our highest use (`SUP.NEED` / `SUP.LONG_HOURS`), said once and again at the half. OUT is zero in a WHOLE answer: the box "STILL THE WADE - NO MENDING", again on
each boon screen (`014` `M.offerSummary`), and RESTORE goes at once for a broken limb (`024`, "Broken limbs"). A cut answer is no count,
and the last whole one stands. A fluid that is not vital (mending, health, mana, restoration are) and that we never had this session is no news. A vial that empties inside the gap gets one later ask.
While LDECK LIST is read (`basher/010`, asked at the same ripple line) `W.ask` refuses, and `W.onRipple` asks again about 3 s later (v4.7.789).
State: `ataxiaTemp.cureStock`, `.cureAsk`, `.cureAskAt`, `.cureSaid`, `.cureSeen`, `.cureRetry`. Live check 781.

## Design choices

- **The check fails closed, for the maintainer.** An `ELIXSUM` that we cannot read stops his `gowade`, with the reason;
  `gowade force` goes on. Another player is never stopped (review of 2026-12-16, HIGH 2).
- **The pager.** A `[Type MORE` line while ELIXSUM or IR is read (no other) sends `MORE` (at most 5) and the reader goes on. A rift answer that stays cut
  takes each cure it lacks from GMCP's list, asked anew (`IRE.Rift.Request`); a cure in neither is NOT READ, never 0. An item missing from a WHOLE
  answer is 0: the game lists only what we hold.
- **One answer at a time.** `ELIXSUM` first; `IR` only when ELIXSUM ended (its second rule) or after `SUP.WAIT` (6 s), so a
  `MORE` continues the answer that we read. A check in flight (`levi supplies` asking) makes `gowade` wait a tick; the
  step has a deadline of 2 x `SUP.WAIT` + 2 = 14 s from OUR send. At it the maintainer's run stops; a force run or
  another player goes on with a message.
- **The table shows the vials, the state counts the rift too.** `have` is what is in the vials, `rift 3200/8000` stands beside it, and "short" and MISSING are for both together.
- **Herbs never block.** None was used; one line names the three lowest.
- **Left out:** the rift's other items (venoms, inks, crystals, commodities, reagents ...); the table counts them.
- Session state: `ataxiaTemp.supplies` (the asking), `ataxiaTemp.supplyDir` (a DIRECTORY listing),
  `ataxiaTemp.supplySendHandler`.

## Food (stage B)

**How much a wade eats** (`tools/food_use.py`, 2026-12-16, the four raw records):

| Record | Hours | Food | Corpses | Hunger lines | Pass-outs | STAT hunger |
|---|---|---|---|---|---|---|
| 2026-12-15 Runewarden | 1.12 | 0 | 11 | 0 | 0 | not hungry to utterly satiated |
| 2026-12-15 Runewarden | 1.33 | 0 | 7 | 0 | 0 | peckish three times, then full |
| 2026-12-15 Bard | 2.45 | 0 | 0 | 0 | 0 | utterly satiated, then peckish |
| 2026-12-16 Bard | 0.81 | 4 | 0 | 14 | 6 | weak from hunger at the start, starving to death |

No wade ate bought food until it starved; the Runewarden ate corpses (Obligate Carnivore under Famine). **No food need
per wade is derived** (review 2026-12-16): corpses eaten under a boon's upkeep and food eaten while starving measure no
bought food. An earlier draft took 51 from the corpse rate; it is withdrawn. Until one food's worth is measured (live
check 238), gowade's food rule rests on STAT plus a small carried floor, `SUP.FOOD_FLOOR` = 10, UNVERIFIED (the table
says so). The target of 300 is the maintainer's number and stays the restock target.

**What one food restores is not measured.** Four small loaves of waybread took the maintainer from "starving to death"
to eating "with gusto" (13:14:58-59; the eat line changes: "You quickly devour" twice, "You consume ... leisurely",
"You eat ... with gusto"), and no STAT came after. Live check 238 measures one bowl and one rabbit.

**The count.** Food is not riftable (HELP 7.14). It is counted in the inventory (GMCP `Char.Items.Inv`) and in the horn
of plenty (PROBE HORN), by name: a name counts when it starts with a known food (`SUP.FOODS`: the horn's foods and the
Taproom's twelve, whose WARES text is cut at 40 characters) or an item of a recorded `DIRECTORY <food word>`. A food in
a pack is not counted.

**gowade's food step** (`019 S.food`, after `supplies`): the count, then STAT. For the maintainer, food below the
floor, an answer that did not come, or a hunger that eating did not end stops the run (`gowade force` goes on); any other
player is told and goes on. "Feeling a bit peckish" or worse eats first (`ataxia_hungerStart`) until the row says "not
hungry" or better.

**The hunger lines** (`kb/raw/live/2026-12-16_hunger-lines.txt`; trigger 814; `ataxia_hungerLine`): the first one counts
the boon screen's food alarm (`hungry`, `014 M.FOOD_SIGNS`) and eats at the next safe moment (outside the tower, or no
denizen in the room; at most 60 s later; under Famine at once, v4.7.783); the second and worse eat at once, without a wait for the upkeep's STAT. After each eat a STAT; below "not hungry" it
eats again, at most 8 times. An eat counts only on the game's line (`ataxia_foodEatLine`: the four food lines, the corpse
line, a plain "You eat X." of no cure word); a refusal (anorexia's "The idea of eating or drinking is repulsive to you.",
a stun, unconsciousness, "What do you want to eat?") ends the episode with the reason. The order of food: a corpse (Obligate Carnivore), then carried food (EAT by id, no balance),
then the horn (its GET needs balance). The wade of 2026-12-16 had no trigger for any of these lines and an empty horn.

**Famine's gnaw line** ("Hunger gnaws at your gut.", trigger `mnemosyne/152`, `ataxia_hungerGnaw`): hunger rose, so STAT is read (once per 30 s) and at "peckish" or worse a level-1 episode eats, under Famine at once, also in a fight (v4.7.783; no `hungry` sign). The line is red (DANGER). Source and grade: `kb/mechanics/mnemosyne-affixes.md`, "Famine".

**Famine's upkeep** (`ataxia_hornSatiate`, on a kill and after a STAT row below "utterly satiated"): a corpse with Obligate Carnivore, else
carried food, else the horn (v4.7.783; before, only the horn). At most 3 feeds per 300 s, 20 s apart, and none on a kill while the last
row says "utterly satiated".

**How fast Famine drains, OURS** (`kb/raw/live/2026-12-21_famine_python.txt`, three weak denizens): "reasonably full" to "weak from hunger" in
111 s; "utterly satiated" to "not hungry" in 40 s; 11 pythons eaten in 228 s of fighting. So a wade with Famine wants a big stock: python cost
195 gp at the Taproom (stock 50, 2026-12-16). **More horns are no good answer:** 250 credits each (HELP 19.10.6), at most six foods, the
refill is a chance of one food per Achaean day (the wiki), none came in 19 minutes of a logged fight, the GET needs balance, and our code
reads one horn. **The need, OURS:** about one python per three gnaw lines (33 lines, 11 pythons); 47 gnaws in that ripple, 35 in three
Famine ripples on 2026-12-19; 0 to 4 Famine ripples per wade in 18 records. So 12 to 16 foods for a typical wade, about 64 for the worst.

## Stage B: the restock (built, not released)

`levi restock go` for the maintainer: for each shop, walk (`mmp.gotoRoom`, the room from `mmp.searchRoomExact` as the
mapper's trigger 052 finds it), `WARES`, choose, take exactly that gold in lots of 5,000 (the lot that worked live) from
the gold container, `BUY <n> <id>` each, put what is left back (seen by its line). Food: the dearest first (HELP 5.9); a drink (a
description that ends in its container, `ale (flagon)`) is never food. A cure: the cheapest row that names it, then
`INR ALL <cure>`.

**Fluids from the tuns** (the maintainer, 2026-12-21: "To ensure we have enough vials with everything in them and rift is full"):

1. **What.** For each fluid of `SUP.DEEP`: the rift to its maximum in whole refills of 200, `floor((max - have) / 200)`. Each EMPTY vial goes to
   the fluid with the lowest `sips in vials / plan` at that moment, the vials already given counted (`ataxiaRestock_fluidPlan`).
   The counts come from ELIXSUM and IR; what a cut answer lacks is not planned.
2. **Where.** Our own `DIRECTORY <fluid>` for each fluid to buy, the next one when `gmcp.Char.Vitals.bal` is `"1"` again (10 s at most, then the rest is
   not asked). DIRECTORY lists the city that we stand in. Every tun row is kept, the cheapest shop that the mapper can walk to first.
   It uses balance, so none goes in the tower, on autobash, in gowade or while a player fights us (`busyWith`), also when that starts later.
   A listing that is not whole after 5 s ends the asking: its late rows would price the next fluid. "Nothing matching '<fluid>' was found." is an answer.
3. **GO.** One stop per shop with all its fluids; the gold for the stop in one GET (50,000 a lot); then one `fill rift with <fluid>` or
   `fill empty with <fluid>` at a time, each on its own line, at the price of that line. "Your rift is too full." and "What do you wish to fill?"
   end that part and are no error. Sold out, or the mapper has no path to the shop: the rest goes to the next cheapest shop. Any other answer, or none in 5 s, ends the run and
   the gold goes back. At the end: what was filled for how much, and what is still short.
4. **GO is refused** before the first walk when the fluids, herbs and minerals cost more than we hold (hand and containers; at most the cap counts).
   Food is not in that sum: only WARES gives it.
5. **The price.** A fill whose line says more than 1.25 times the listing is the last one: the run ends (`RS.DEARER`). A shop that asks more than
   twice the cheapest listing of that fluid is never used (`RS.NEXT_MAX`): the fluid stays short, and the price of the rest is said. The plan
   table shows the next shop's price in the column `next`, with `!` when it is too dear.
6. **Limits.** A fluid that no shop here sells keeps its empty vials (they are not given to another fluid). A vial that is partly full is not filled.

- **The gold safety** (trigger anti-theft 001) is paused for the run and is on again in every ending: done, `levi
  restock stop`, an error (each callback runs under pcall), a refusal, a room change, a fight (the event `attacker class
  detected`, the fight log's attack signal), a hit (the game's `Health lost: <n> (<cause>)` line for a cause that is not
  `raw`, or 15% of max health in 10 s: `leviHealthBurst`, the caravan's backstop in `misc_scripts/051`), a death, a disconnect, the cap, a
  reload of 026. A pause with no run is no pause. The death comes from trigger 407 (`ataxiaRestock_onDeath`): nothing raises an event for it.
- **Before each step** (a walk, a GET, a BUY, a FILL) `busyWith` is asked again: a fight whose class event never comes (the same attacker and class, or
  two attackers) and an autobash that is switched on end the run there.
- **A walk.** Only `mmapper failed path` leaves out that shop and goes on; the end line names it. `mstop`, an arrival in another room (the player's own
  `goto`) and 150 s without an arrival can be the player's own doing: they end the run. A stop with a new path to the same shop (the mapper's
  trigger 013, no wormhole) is no stop. The run stops the mapper only on its own walk.
- **The same guards stand while the plan is made** (`guard`, DRY too): a fight, a hit, the health backstop, a death or a disconnect gives the plan up and
  says so. The class event comes once a fight, so a fight that is on already is read from `ataxiaFightState.attackers()`.
- **Stop at any time**: `levi restock stop` while the plan is still being made (DRY too) clears `ataxiaTemp.restockPending`, and
  nothing starts. The go guards (maintainer, autobash, the Mnemosyne, gowade, a fight) are asked again right before the run.
  In a run it waits for the answer to the open GET, FILL or BUY (at most 5 s), then the rest goes back; a second stop does not wait. A fight ends the
  run at once.
- **A command with no answer when the run ends** (a fight, or no answer in 5 s) is watched for 6 s more (`armPut`): a GET line sends the PUT, a FILL line or
  a BUY that GMCP shows (its item, or the gold falling by exactly its price) corrects the note and is a row of `buys`. After a disconnect nobody
  sees the answer: the note says it (`restockGold.also`, "4500 gp may be in your hand"). A reload makes the watch anew, with no second PUT.
- `gowade` does not start while a restock runs.
- **Our own hunger is no hit**: starvation prints "You double over in pain as your stomach virtually collapses." and then
  "Health lost: 4733 (raw)." (`kb/raw/logs/2026-12-07_soldier-osterrych-death.txt`:1210-1211). A raw cause, or a line
  within 1 s of a hunger line, does not stop the run, and the burst waits 0.5 s for a hunger line that explains the drop.
- **A buy counts its own number** (`BUY <n> <id>`), once the game shows it happened: an item of that name in GMCP (one
  grouped row, or late, still counts n) or the gold we hold falling after the BUY. Neither in 5 s is a refusal. The gold
  is the cross-check: a sum unlike n x price is said. The game's own BUY line is not captured (live check 234).
- **The gold goes back, seen**: the PUT is confirmed by "You put <n> gold sovereigns in ..." (the game's line of 13:20).
  Gold taken and not seen going back is a note in `levi_supplies.lua` (`restockGold`), an amount for each shop: + a GET,
  - a buy there, - what a PUT line moved. It is told once a login (at load or login) and at `levi restock` (a disconnect,
  a death, a crash, a refused PUT); `aconfig restock goldok` clears it. After a disconnect the end line says the gold was
  NOT put back. GMCP's gold cannot show what is in the hand (it counts the containers too): the game's `GOLD` does. Gold all spent:
  nothing to put, no note.
- **The cap**: never more than 50,000 gp in one run (`aconfig restock cap`); a buy that would pass it is cut.
- **Every buy** is a row of `buys` in `<profile>/levi_supplies.lua` (time, shop, room, item, id, units, price).
- **GO is typed, never sent**: the alias 210 is the only caller of `ataxiaRestock_command`, and no code sends
  `levi restock go` (a test reads `src_new` for both). Another player's GO prints the plan and buys nothing.

The design before it was built, for the record (superseded where it differs: `Char.Status.gold` counts the containers too, and the tuns are read):

1. **Plan (dry run, the default).** From the check: for each cure below its target, the units to buy, the shop
   (the cheapest recorded DIRECTORY row), the gold. Print the plan; send nothing.
2. **Gold.** `Char.Status.gold` is in hand. Take from the top hat (`get gold from tophat`), then the pack
   (`pack436363`, opened and closed as trigger `012_STASH_GOLD` does), then the bank (WITHDRAW at a Mhaldor bank, 0.5%
   fee, HELP 6.15). Only the plan's sum plus a margin.
3. **Walk** with the mapper to the shop's room (the mapper's `052` already finds a shop's room by its name).
4. **Buy.** A fluid: `FILL RIFT WITH <tun>` once per 200 sips (HELP 6.8.5); then FILL the vials from the rift. A
   mineral or herb: `BUY <n> <item>` then `INR ALL <item>`.
5. **Cap.** A spending cap per run (a setting, no default until the maintainer names one); stop at it.
6. **First real runs only on the maintainer's command**, one cure at a time, each line captured.

**Unknowns** (each now settled in the code or a live check):
- What a BUY prints, and whether a count goes with an id: live check 234. GMCP's item rows and their order: 242 (the gold: 235, done). Which trigger is
  the gold safety: 229. The food names in GMCP and the horn's rows: 230. What one food restores: 231. The hunger lines
  in the tower: 232. gowade's food step: 233. Carrying 300 food: 234.
- The spending cap: 50,000 gp (the task of 2026-12-16), `aconfig restock cap`.

The unknowns of the design, as they stood (the two about tuns were settled on 2026-12-21, the facts table above):
- Whether minerals and herbs are sold in Mhaldor at all, their DIRECTORY rows, and whether a bought item lands in the
  inventory (HELP 7.14 says herbs must be put in the rift).
- The gold in the top hat, the pack and the pouch (only PROBE tells; not sent) and the bank's room in Mhaldor.
- Whether `ELIXSUM` costs balance (no line seen), and whether `rift_expand` also covers fluids for a player with only
  one of the two artefacts.
- The maintainer's spending cap.

## Checks owed (live)

`docs/live-checks.md`, row 782: the first `levi restock go cures`. Rows 216 and 218-220: the raw DIRECTORY row, the balance of ELIXSUM and IR, ELIXSUM
with no vials, and the first live `levi supplies` and `gowade`. Rows 234 and 236-242: stage B (above).
