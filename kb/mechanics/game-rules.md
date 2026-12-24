---
topic: game-rules
confidence: CONFIRMED (HELP, captured live 2026-12-15) unless a row says otherwise
sources:
  - kb/raw/help/          # one file for each scroll; the number in the Scroll column starts the file name
code:
  - src_new/scripts/levi_ataxia/levi/ataxia/ataxia/003_Queueing_Related.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/014_Balance_Timers.lua
  - src_new/scripts/levi_ataxia/levi/levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua
last_verified: 2026-12-15
---

# Game rules that a decision can use

The rules of the HELP scrolls in short rows, for code that decides. A rule that has a page already is one link, not a copy.
**Where HELP and our logs disagree, our logs win,** and the row says so.

**Columns.** Scroll: the HELP number. Our code: the place that uses the rule (read on 2026-12-15), or **not used**. "Not used" means that a search of `src_new`
found no reader of the rule; SSC can still do it for us. Paths are under `src_new/scripts/levi_ataxia/levi/ataxia/` unless they start with `levi_scripts/`
or `triggers/`.

## Balance, equilibrium and time

| Rule | Scroll | Our code |
|---|---|---|
| Most abilities need both balance and equilibrium, and spend one. So an equilibrium act beside a swing costs its whole time | 4.6; [balance-and-queueing.md](balance-and-queueing.md), "An equilibrium rider is not free" | `ataxia_recoveryLeft` (`014_Balance_Timers.lua`:58) gives the seconds until both are back |
| Recovery is "generally from 2 to 5 seconds" | 4.6 | Our own costs go lower: 0.78 s to 6.25 s. Our readings win: [balance-and-queueing.md](balance-and-queueing.md), "Our speed factors" |
| Equilibrium that does not return by itself needs CONCENTRATE. Confusion blocks CONCENTRATE | 13.7.4 | `ataxia_conDisGained` (`curing/004_Confusion_Disrupted.lua`:57), `ataxia_eqWatchTick` (`014`:133) |
| Only what the SERVER runs has no lag: the queue, server-side curing, an alias body, a scenario | 4.6.1, 13.7.8, 2.10 | `ataxia_queueChain` (`ataxia/003`:904), `ataxia_roundDeliver` (:468). What one order of ours costs: [server-side-curing.md](../curing/server-side-curing.md), "What an order costs in time" |
| An Air Lord who flies has "a 10% bonus to balance and equilibrium" | 18.9 | **not used** |

## The queue

| Rule | Scroll | Our code |
|---|---|---|
| Ten commands in ALL queues together. ADDCLEAR fails when its own clear leaves no room. INSERT or PREPEND past ten deletes the last queued command | 4.6.1; [balance-and-queueing.md](balance-and-queueing.md), "The server queue" | **not used**: nothing counts the entries. `queue prepend eqbal stand` (`004_Aff_gains_losses.lua`:368) can delete the newest entry |
| Custom queue flags, so that one entry waits for exactly what it needs | 4.6.1; the same page, "Queue types" | `ataxia_queueChain` (`ataxia/003`:904) uses `free`; no chain of ours uses a custom type |
| An alias takes arguments: `%1`, `%2`, and the target as `&tar`. A name has at most 12 characters | 2.10 | `ataxia_queueChain` (`ataxia/003`:904) writes the target's name into the text; `&tar` stands only in two old aliases (`043_GUT`, `044_INCANTATION`). Hitting something new changes `tar` by itself |

## Curing

| Rule | Scroll | Our code |
|---|---|---|
| HELP names four curing balances: salve, herb/mineral, health/mana elixir, moss/potash. So moss has its own, as our logs showed | 13.7.3 | Incomplete: smoke, focus and tree have their own clocks too ([foundations.md](foundations.md), "Clocks"). Those numbers win |
| What cures what: the list of 2026-12-15 agrees with AFFLICTION SHOW in every row that names one affliction (51 rows compared by a script, no difference) | 13.7.2; [catalog](../afflictions/catalog.md) | `ataxia_defaultCuringPrios` (`ataxia/001_Default_Curing_Prios.lua`:209) |
| A second WRITHE while we writhe makes it longer. Two bonds need two writhes, one after the other | 13.7.7 | No `writhe` is sent by our code; SSC does it |
| WAKE again delays the waking | 5.15 | No `wake` is sent by our code |
| A pipe goes out when nobody smokes it "now and then" | 13.7.5 | **not used** |
| Ablaze also ends in water | 13.7.2 | **not used** |
| Regeneration of health from artefacts, runes and armour counts up to 3 levels together; the boar tattoo and the boosts are on top. The same for mana, apart. HELP 5.1.1 counts the artefact, berkana, trollskin and Ri'shen. Berkana adds no health regen once the regen levels are at 3 (SOURCE: HELP 5.1.1 and our AUDIT HEALTH of 2026-12-16: artefact +3 levels, berkana +1, "Regen Level 3 ... (1 level unused)"). Its only other use is the Berkana Surround boon (5% off mana, willpower and endurance costs while the rune is on). AUDIT HEALTH and AUDIT MANA (new 2026-12-16) list the sources and cost eq 0.85 s and bal 0.9 s (OURS) | 5.1.1; [raw](../raw/live/2026-12-16_audit-health-mana.txt) | gowade skips berkana at a level 3 health regen artefact (`ataxiaGoWade_berkanaWasted`, `mnemosyne/019_Go_Wade.lua`); the advisor scores Berkana Surround 0 while the rune is known off (`mnemosyne/024_Boon_Use.lua`, `U.score`) |

## Server-side curing

| Rule | Scroll | Our code |
|---|---|---|
| A scenario runs on the server when a condition starts, and again when it ends; its change counts from the NEXT cure on | 13.7.8; [server-side-curing.md](../curing/server-side-curing.md), "Scenarios" | **not used** |
| SSC cures at a speed that "simulates average latency" | 13.7.8 | Measured: [foundations.md](foundations.md), Refuted, "SSC acts with no delay" |
| SSC touches the tree "when a normal cure is unavailable" | 13.7.8 | `Algedonic.canTree` (`levi_scripts/algedonic_defense_1.0/001`:1205) touches it earlier, on a lock that comes |
| A manual cure in the curing queue goes before every priority | 13.7.8 | `levi_scripts/algedonic_defense_1.0/001`:926, `003_Kill_Alarms.lua`:302 |
| One PRIOAFF at a time, until that affliction is cured | 13.7.8; `.claude/projects/curing/README.md`, "ONE `curing prioaff` SLOT" | `ataxia_prioAff` (`levi_scripts/algedonic_defense_1.0/001`:178) |

## Defences

| Rule | Scroll | Our code |
|---|---|---|
| **Rebounding lasts until somebody takes it down "or you act aggressively"** | 13.7.1. CONFIRMED (OURS), 45 of 46 losses: [CONFLICTS](../CONFLICTS.md) #102 | Half used: `triggers/levi_ataxia/for_levi/leviticus/318_Prompt_Trigger.lua`:74-100 keeps it up only against weapon classes. No decision counts it as gone at our next attack |
| Mass stops moves against our will; levitation; insomnia and kola against sleep | 13.2.1; [defences/README.md](../defences/README.md) | `addToKeepup("rebounding")` in the same trigger (:96) takes mass off when it puts rebounding on |
| Asleep or meditating we take more damage from some abilities | 5.12 | **not used** |
| A monolith sigil on the ground stops most instant teleports into the room. An eye sigil keeps souls out; thrown down, it pulls phased people back | 7.3 | **not used** in a decision |

## Movement and the room

| Rule | Scroll | Our code |
|---|---|---|
| FLY works from any outdoor location; the exits in the sky are the exits on the ground; a follower on the ground is left behind | 6.2 | `S._canFly` (`mnemosyne/009_Swarm_Tactics.lua`:5671), `S._indoors` (:265) |
| Pulled into the sky without flight, we have "a fleeting amount of time" to levitate | 6.2; [launched-into-sky.md](launched-into-sky.md) | `ataxia_launchedLand` (`misc_scripts/032_Launch_Land.lua`:68) |
| Every Forest, Jungle and Garden room has trees to climb. A step in the trees into a room with none is a fall, and can break a limb | 6.3 | **not used** |
| TUMBLE passes most obstacles, doors not among them | 2.5; [walls-and-jumps.md](walls-and-jumps.md) | `S._queueMove` (`mnemosyne/009`) |
| Over rubble: step once and "wait a second or so without entering further commands" | 2.5 | `CLAMBER_GRACE = 10` (`mnemosyne/008_Explorer.lua`:70) |
| In a safe room no offensive ability works | 13.6 | **not used** |
| On a move the GMCP of the new room comes as `Char.Items.List` FIRST, then `Room.Info` 2 to 3 ms later (OURS, the raw wade record 2026-12-21_094634, not in git: 822 of 823 room changes in part 1, 541 of 542 in part 2; the gap at most 0.118 s). SINGLE (one day, one class, in the tower) | no scroll; our logs | `ataxia_roomListClaim` (`update_stuff/003_ataxia_RoomContents_Update.lua`) |

## Denizens

| Rule | Scroll | Our code |
|---|---|---|
| Hit one denizen, and every denizen in the ROOM with the same loyalty attacks us | 7.26 | **not used**: the pull and the first target count all denizens, not loyalties |
| Berserkers attack as soon as we come in. A denizen may panic and run | 7.26, 13.8 | **not used** as a property of a denizen |
| With a group, a denizen hits the one who made it angriest, mostly the one with the most damage; healing others adds anger | 7.26 | **not used** |
| A village remembers a crime when a sentient of the same village is within 3 rooms, but not in the same room. A village that hates us attacks on sight; it forgets in up to a year | 7.1 | **not used** |
| CONSIDER shows how much health a denizen has left; its power words are one absolute scale | 4.16.1 | The target's health comes from GMCP: `ataxiaBasher_dsSetHp` (`basher/008_Denizen_State.lua`:145) |
| A kill puts the corpse in our hands and the gold on the ground | 4.24 | The round's `g body` and `g gold` (`ataxia/003`:130) |

## Rage and battlerage

Rage and the ten afflictions of denizens: `.claude/projects/basher/battlerage-pve.md`. Here only what differs or is missing there.

| Rule | Scroll | Our code |
|---|---|---|
| Charm: 20% chance to do nothing, 20% less damage, **7 s** | 9.61 | `ataxiaBasher_BR_AFFS` (`basher/008`), 7 s since v4.7.682. Whether it also hits the others for us is open: [CONFLICTS](../CONFLICTS.md) #98 |
| Amnesia is a count, the next 2-3 attacks, not a time | 9.61 | 30 s as a backstop for a missed end line (`basher/008`:67-73) |
| Rage fades "after 15 seconds of not using or gaining" | 9.61 | **not used**: no code spends the rage that a long walk will lose |
| One second between any two battlerage abilities | 9.61 | `ataxiaBasher_brSent` (`basher/001_Bashing_Functions.lua`:3876) |

## Critical hits

| Rule | Scroll | Our code |
|---|---|---|
| Seven tiers, 2x to 128x. The last two need a paragon, a psion or the Mnemosyne | 13.8; [critical-hits.md](critical-hits.md) | `R.critTier` (`mnemosyne/020_Wade_Log.lua`), all seven since v4.7.682; our line of the seventh is not captured: [CONFLICTS](../CONFLICTS.md) #99 |
| The chance rises with our level | 13.8 | **not used** (no number is given) |

## Experience and gold

| Rule | Scroll | Our code |
|---|---|---|
| **The gold cap:** in one Achaean month gold from kills shrinks from 350,000 earned, and is at its smallest from 450,000. It starts again with the next month. GOLDCAP shows where we are. Fishing, seamonster trophies, diving and voyages count in the same sum | 5.24 | **not used** |
| XPBONUSES shows each thing that raises our experience; DEFENCES shows the sum | 18.3.1; [mnemosyne-entry.md](mnemosyne-entry.md), last section | **not used** |
| After a death, each kill of a player gives back 10% of the experience that is missing (Dauntless 20%, a Mark 25%) | 18.3.1, 13.12, 13.15 | **not used** |
| Grouping denizens give an experience bonus | 7.1 | **not used** (no number is given) |
| A group shares the experience by level, and the pool is larger than alone | 7.26 | **not used** |

## Food and hunger

HELP 5.9 and 6.8, and our own lines of 2026-12-16: [2026-12-16_hunger-lines.txt](../raw/live/2026-12-16_hunger-lines.txt) (one wade,
Bard, 0.81 h: each timing there is OURS, one sample) and [2026-12-16_wares-taproom-food.txt](../raw/live/2026-12-16_wares-taproom-food.txt).

| Rule | Scroll or source | Our code |
|---|---|---|
| From level 15 we grow hungry and need food; STATUS shows how hungry we are, from "utterly satiated" to "starving to death" (passing out and damage). "Generally speaking, the more expensive the food, the more sustenance value it has, though there is not an exact one-to-one correspondence." | 5.9 ([5.9_hunger.txt](../raw/help/5.9_hunger.txt)) | `ataxiaSupplies_hungerRank` (`mnemosyne/025_Supplies.lua`); gowade eats first at "feeling a bit peckish" or worse (`mnemosyne/019_Go_Wade.lua`, `S.food`); `levi restock` buys the dearest food first (`mnemosyne/026_Restock.lua`). Sustenance per food is **not measured** (live check 238) |
| WARES lists `<item id> <description> <stock> <price>gp`; the description is cut at 40 characters; a drink names its container (`ale (flagon)`). A search word must match the shop's word (`DIRECTORY meat` found nothing, `DIRECTORY meats` found the bowl) | 6.8; the WARES file | `ataxiaRestock_parseWaresRow`, `ataxiaRestock_isDrink` (026); `DIRECTORY <food word>` records the shop (025) |
| Five warning lines, mildest first: "Your stomach notifies you that it is beginning to feel hungry. ...", "Your need for sustenance is becoming serious. ...", "Your legs begin to tremble with weakness ...", "Your mental equilibrium is disturbed by overpowering thoughts of food." (it costs equilibrium), "You double over in pain as your stomach virtually collapses." (damage). The first pass-out came 19 min after the first line (12:49:58 to 13:09:07), six in 8 min after it | the hunger file; 14 such lines in the record | trigger 814 -> `ataxia_hungerLine` (`misc_scripts/022_Horn_Of_Plenty.lua`): counts the boon screen's food alarm and eats; until 2026-12-16 none had a trigger |
| STAT's hunger word was "weak from hunger" at the wade's start and "starving to death" at its end | the hunger file, rows 385 and 101980 | the same |
| The eat line changes as we fill: "You quickly devour" (twice), "You consume ... leisurely, enjoying every bite", "You eat ... with gusto", four small loaves of waybread in one second from "starving to death". **UNVERIFIED** which hunger word each line stands for, and what one food restores: no STAT came after | the hunger file, 13:14:58-59 | `tools/food_use.py` counts all four as food |
| "What do you want to eat?" answers EAT of something we do not hold; "Try as you might, you cannot eat that." answered EAT CORPSE without Obligate Carnivore | the hunger file | carried food is eaten by its id (`ataxia_carriedEat`); either line ends a hunger episode as not eaten |
| A shop's tun fills an empty vial or the rift, 200 sips a refill, with the gold in hand; shop policies count. `DIRECTORY <fluid>` lists the tuns of that fluid in the city we stand in, and drops one that is sold out (2.9 s of balance, OURS). The answers to FILL, OURS: "You pay 90 gold sovereigns and fill your rift with 200 ...", "You carefully turn a small spigot on ...", "Your rift is too full.", "What do you wish to fill?" (no empty vial), "There are no tuns matching that description stocked in this shop." | 6.8.5 ([6.8.5_refill-tuns.txt](../raw/help/6.8.5_refill-tuns.txt)); [2026-12-21_tun-refills_gold_ir.txt](../raw/live/2026-12-21_tun-refills_gold_ir.txt) | `ataxiaRestock_fillAnswer`, `ataxiaRestock_fluidPlan` (026); `ataxiaSupplies_directory` (025) |
| GMCP `Char.Status.gold` is the gold in the hand AND in the containers: 4552783 = 145560 + 4407223 of the game's `GOLD` (OURS) | [2026-12-21_tun-refills_gold_ir.txt](../raw/live/2026-12-21_tun-refills_gold_ir.txt), part 6 | `heldGold` (026), `goldLine` (025) |
| Food is not riftable (the rift takes herbs, minerals, inks, crystals, commodities and fluids) | 7.14 | food is counted in the inventory and the horn (`ataxiaSupplies_foodCheck`) |

## Death

| Rule | Scroll | Our code |
|---|---|---|
| Dead, our mana drains; at 0 we must embrace death. So there is a time limit on a resurrection | 5.5 | **not used** |
| A resurrection loses no experience; EMBRACE DEATH does | 5.6, 5.7 | **not used** |
| After EMBRACE DEATH we are in grace: we can hurt nobody, until RENOUNCE GRACE or about 15 minutes. WADE MNEMOSYNE is refused too: "You currently walk in Divine Grace and may neither be harmed nor harm another." (OURS, 2026-12-23); the renunciation costs 5.05 s of equilibrium | 6.14, 1.8 | `gowade` renounces it once (`mnemosyne/019` `ataxiaGoWade_onGrace`, v4.7.833) |
| On quitting, plants on the ground or in the hands are lost; the rift is safe. On death HELP says the same, but Changes 45 (2021-02-25) says that every riftable goes into the rift as far as there is room: [CONFLICTS](../CONFLICTS.md) 123 | 7.9, 7.14 | SSC eats from the rift: [server-side-curing.md](../curing/server-side-curing.md), "Where SSC eats from" |

## The Mnemosyne

| Rule | Scroll | Our code |
|---|---|---|
| WADE MNEMOSYNE needs FULL health and FULL mana | 14.12; [mnemosyne-entry.md](mnemosyne-entry.md) | **not used**: `S.wade` (`mnemosyne/019_Go_Wade.lua`:688) waits for balance, equilibrium and quiet, and turns curing off; it does not read health or mana |
| WADE MNEMOSYNE with a mode needs CONFIRM (Changes 469). Modes: INFINITE (default), ASCENSION <level> | 14.12; [mnemosyne-entry.md](mnemosyne-entry.md) | `ataxiaGoWade_wadeCommand` (`mnemosyne/019`), trigger `mnemosyne/169` |
| An Ascension run's clear time stops only while the wade is stilled, not at a boon screen or in the hub | 14.12 | **not used**: the player decides |
| A run blocks the next one for 10 minutes from its START | 14.12 | **not used** (it matters only when a run ends in its first 10 minutes) |
| Three lives. A death puts us at the place where we began the ripple. Starburst does not save a life in a ripple; "soulcage or similar" does | 14.12 | `M.onLivesLeft` (`mnemosyne/004_Parsers.lua`:807) stores the number and shows it. No decision reads it |
| One affix from ripple 5, two from 10, three from 15, new in each ripple. Four from 100, five from 200, six from 300 (Changes 398, 409, 434) | 14.12; [mnemosyne-affixes.md](mnemosyne-affixes.md) | `M.affixesOver` (`mnemosyne/004`:449) |
| **One boon reroll for every five ripples done, at most three in the bank** | 14.12 | Used since v4.7.832: `M.rerollAdvice` (`mnemosyne/014`), and `mnem autopick` sends it. The numbers: [mnemosyne-boons.md](mnemosyne-boons.md), "Boon rerolls" |
| After the last claim, five seconds to the next ripple | 14.12 | 13-14 s to GO! in our log, and that wins: [CONFLICTS](../CONFLICTS.md) #106 |
| A combo boon comes by itself when we hold all its parts, in any order | 14.12; [mnemosyne-boons.md](mnemosyne-boons.md) | `M.comboProgress` (`mnemosyne/015_Boon_Combos.lua`:117) |
| Wade stones: what each tailors and how often | 14.12; [wade-stones.md](wade-stones.md) | `St.LIMIT` (`mnemosyne/022_Wade_Stones.lua`:61) |
| WADE STILL: 48 hours in all, full again at each fifth ripple; at a boon screen or a shrine's offer (Changes 469) | 14.12 | `M.onStilledTime` (`mnemosyne/004`:890) |
| With depth: denizens track and move faster (Changes 397); from 150 they resist critical hits and their attack speed has a higher cap (409); from 350 they block some magical travel and tumbling (434) | news | **not used** |
| No Endless Wrath in a boss ripple. Stun, fear and charm work on denizens at every depth (Changes 405) | news | **not used** |
| We are fully healed when we come to the hub for the next ripple (Changes 400) | news | **not used** |
| Balance and equilibrium boons multiply with each other: 30%, 20% and 20% give about 55%, not 70% (Changes 404) | news | not checked in `011_Bonuses.lua` |
| A parasite from a denizen stops our natural health and mana regeneration (Changes 424) | news | **not used** |
| A disconnect returns us to the same depths, if they have not collapsed (Changes 425) | news | **not used** |
| Gold from denizens stops rising at about ripple 25 (Changes 437) | news | **not used** |
| **An invasion:** another player can enter. Denizens are invincible and do not track or wander; each 10 s everybody is pulled out of phase; the invaders are removed when the ripple owner dies to another adventurer; an invader that dies by any means is forced to embrace death; the invasion persists when the owner dies to a denizen; if neither is dead after fifteen minutes it times out (`kb/raw/help/14.12_the-trials-of-mnemosyne.txt:134-139`); LEAVE takes "significantly longer" | 14.12 | **not used**: no match for `invasion` or `invade` in `src_new`. The basher would go on hitting invincible denizens |

## Gear

Our tool: `.claude/projects/gear-audit/README.md`.

| Rule | Scroll | Our code |
|---|---|---|
| Rarity bands: a higher rarity always beats a lower one of the same kind; a rare is always at the top of the common range, a remnant above it | 14.10 | `gearAudit.scoreEffect` (`levi_scripts/gear_system/001_Gear_Audit.lua`:540) scores the value, not the band |
| GEAR PRESERVE stops a scrap. GEAR JUNK and GEAR DEDUP mark; GEAR CLEANUP JUNK shows first and scraps on CONFIRM | 14.10 | `gearaudit scrap go` tags with GEAR JUNK, reads GEAR CLEANUP JUNK, and sends the CONFIRM only when each piece is accounted for (`gearAudit.cleanupDoubt`) |
| Scrap pays by the decay time that is left. Ephemera stop at 999 | 14.10 | `gearAudit.worthOf`, `gearAudit.scrapPlan` (the cap) |
| A piece can be restored three times, once it is below its maximum, and transformed once (not a trinket). A transform makes a common rare in 1%, a rare a remnant in 0.1%. GEAR REVERT within 60 s undoes it | 14.10 | `gearaudit restore go` restores what we wear (`gearAudit.restoreListed`); the transform is **not used** |

## Classes and conduct

| Rule | Scroll | Our code |
|---|---|---|
| No class switch within **8 minutes** of a hostile act, by us or on us, and none in an enemy city | 4.4.6 | `gowade` waits 480 s and the last tries since v4.7.682 (`mnemosyne/019`, `G.AGGRESSIVE_WAIT`): [CONFLICTS](../CONFLICTS.md) #100 |
| A switch keeps health, mana and RAGE, and drops class defences and what we put on others | 4.4.6 | Entry buffs: [mnemosyne-entry.md](mnemosyne-entry.md), "Buffs that stay when we change class" |
| A race's artefact bonus does not work as a Dragon or an Elemental Lord | 4.12.5; [the post](../changes/2026-11-24_racial-artefact-bonuses.md) | **not used** |
| **Automation that gains gold or experience is against the rules,** whether the player is away or not; so is an act that another player's command triggers. Targeting off somebody's calls is allowed | 15.8 | - |

## BISECT (Runewarden, Runelore)

| Fact | Source | Confidence | Our code |
|---|---|---|---|
| "This is a multi damage typed ability that deals first lightning damage then cutting damage. If your target is an adventurer and at 20% of their health or lower **when the cutting damage would be applied**, they will be slain outright instead." So the health to SEND at is 20% plus the lightning hit's share of his maximum health, not 20%. | `kb/raw/abadmin/runelore_bisect_3107.txt` (record #3107) | SOURCE (the rule); the lightning share is **MODEL 14%** (no captured line states it; ours show only "Lightning follows the path of a vorpal longsword ..., a clap of thunder heralding the bite of the blade.", `ours/2026-11-11_102108_Mizik.log`:1249) | `ataxia_bisectThreshold` (`ataxia/class_things/008_Bisect_Threshold.lua`) |
| "Sensitive skin increases the damage of any painful attacks you receive." So with sensitivity the lightning share is larger and the send line higher; the size is **not known** (MODEL x1.25). | `kb/raw/live/affliction_show/sensitivity.txt` (2026-10-24); the maintainer, 2026-12-17 | SOURCE (the text), MAINTAINER (the use for BISECT) | the same function; live-check rows 600 and 601 |
| Bracket from one fight: Miz's BISECT failed at 39.8% and slew at about 21.5%, so the lightning share is between 1.5% and 19.8%. | the PM session, 2026-12-17 (`kb/combat/fights/` page `zG-BBsqE`; that page is not in this worktree, so UNVERIFIED here: read it before relying on the numbers) | ANOTHER PLAYER (Miz; his artefacts are not known), SINGLE, UNVERIFIED | the model share 14 lies inside it |
| What our own swings teach: a BISECT that slew at reading R proves share >= (R-20)/factor; one that did not slay at R proves share < (R-20)/factor. The drop between readings is lightning + cutting, so it only caps the share. Our fire line is `Lightning follows the path of <weapon> as you sweep it at <T>, a clap of thunder heralding your strike.`; the kill line of a swing is not captured by us as first person (`You have slain <T>.` is used). | `kb/raw/logs/ours/2026-11-11_102108_Mizik.log`:1249 (third-person view of the same fire line); `.claude/classes/runewarden.md` | MODEL (the use); SINGLE (the lines) | `ataxia_bisectLanded`, `ataxia_bisectSlain` (`class_things/008`); `bisect reset` |
