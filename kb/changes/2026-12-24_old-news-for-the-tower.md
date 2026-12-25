---
topic: old-news-for-the-tower-2026-12-24
confidence: mixed (tagged per claim)
sources:
  - kb/raw/announcements/old_changes_2020.txt
  - kb/raw/announcements/old_changes_2021.txt
  - kb/raw/announcements/old_changes_2022.txt
  - kb/raw/announcements/old_changes_2023.txt
  - kb/raw/announcements/old_changes_2024.txt
  - kb/raw/announcements/old_changes_2025.txt
  - kb/raw/announcements/old_changes_2026.txt
  - kb/raw/announcements/announce_5738_2025-11-14.txt
  - kb/raw/announcements/announce_5812_2026-06-20.txt
  - kb/raw/announcements/announce_5816_2026-06-25.txt
  - kb/raw/announcements/announce_5822_2026-08-01.txt
  - kb/raw/announcements/announce_5826_2026-08-10.txt
  - kb/raw/announcements/announce_5829_2026-09-01.txt
  - kb/raw/announcements/announce_5836_2026-09-18.txt
code:
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/017_Affix_Registry.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/007_History.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/basher/021_Denizen_Blows.lua
last_verified: 2026-12-24
---

# The old news posts, read for the tower

The question: which news posts that we never judged change something in the Mnemosyne, and is our code or `kb/` out of date because of them?

| Posts | Dates | Read by | Result |
|---|---|---|---|
| Changes 1 to 353 | 2020 to 2025 | three readers, every post start to end; each hit below checked again at its source | No post names the Mnemosyne (0 matches in the six year files): the tower opened on 2026-06-20 (Announce 5812). Only general rules can matter |
| Changes 354 to 395 | 2026 | an earlier review | not repeated here |
| Changes 396 to 440 | 2026-07-03 to 2026-10-23 | one reader | Most of the tower's rules of Season 1 and 2 stand here, and our pages missed several |
| Announce before 5852 that name the tower | 2025-11-14 to 2026-09-18 | one reader | Eleven posts filed in `kb/raw/announcements/`. The rules in them agree with our pages |

From Changes 441 on: [2026-12-15_news-since-october.md](2026-12-15_news-since-october.md).

**No line of our code is proved wrong by posts 1 to 353.** All numbers below are BASE, the game's own. **Confidence:** CONFIRMED (announcement), unless a row says otherwise.

## Changes 396 to 440: the tower

| Post | The game's rule | Our side before today | Now in |
|---|---|---|---|
| 398, 409, 434 | One affix more from ripple 100, one more from 200 ("5 affixes total at 200+"), one more from 300. The one at 200 did not work until 434 (2026-09-30) | "three from 15 on", with no word of more | [mnemosyne-affixes.md](../mechanics/mnemosyne-affixes.md), [game-rules.md](../mechanics/game-rules.md) |
| 399, 408 | An affix Exsanguinate (also written Exsanguinated), ripple 150+. It makes us bleed, not above a certain part of our health, and CLOT costs no willpower. Its sentence is not known | no row anywhere | `.claude/projects/mnemosyne/03-parsing-triggers.md`. The registry in the code: a ledger task |
| 402, 408 | Haemophiliac no longer raises willpower costs; CLOT costs no willpower under it | right: the live sentence of 2026-12-21 | [mnemosyne-affixes.md](../mechanics/mnemosyne-affixes.md). Our stored sentence is still the old one: see "Code" |
| 408 | Under water: "-20% cold resistance and +30% fire resistance" (it was double) | "no line of the game says it" | [mnemosyne-affixes.md](../mechanics/mnemosyne-affixes.md), Deluge |
| 409 | From ripple 150 denizens resist critical hits, and the cap of their attack speed is higher | not on a page | [critical-hits.md](../mechanics/critical-hits.md) |
| 434 | From ripple 350 denizens block "some forms of magical travel and tumbling" | not on a page | [game-rules.md](../mechanics/game-rules.md) |
| 397 | Denizens track and move faster the deeper we are; their attack rate is not part of this | not on a page | [game-rules.md](../mechanics/game-rules.md) |
| 405 | A boss ripple cannot have Endless Wrath. Stun, fear and charm work on denizens at every depth | not on a page | [game-rules.md](../mechanics/game-rules.md) |
| 400 | We are fully healed when we come to the hub for the next ripple | not on a page | [game-rules.md](../mechanics/game-rules.md) |
| 404 | Balance and equilibrium boons multiply: 30%, 20% and 20% give about 55%, not 70% | not on a page | [game-rules.md](../mechanics/game-rules.md) |
| 424 | A parasite from a denizen stops our natural health and mana regeneration | not on a page | [game-rules.md](../mechanics/game-rules.md) |
| 425 | A disconnect returns us to the same depths, if they have not collapsed. AUDIT CRITRATE shows our critical hit rate | not on a page | [game-rules.md](../mechanics/game-rules.md), [critical-hits.md](../mechanics/critical-hits.md) |
| 400, 401, 437 | The Dungeoneer set: 20% resistance penetration, only in the Mnemosyne; its pieces do not drop there by themselves any more. Gold stops rising at about ripple 25 | the set's text only | [gear.md](../items/gear.md), [game-rules.md](../mechanics/game-rules.md) |
| 423 | A corpse from the tower has a cap on its essence | not on a page | here only |
| 421 | The vitality defence gets no long cooldown when it fires in a wade | not on a page | here only |
| 434 | Wrath and Righteousness: 5 minutes less for each echo, not 10. Terror of the Skies does not work on a boss | the first: not on a page | here only |
| 409 | Master of Harmony is rare, its bubble lasts 5 s, and it makes us bleed for 5% of our health | the bubble's 5 s was known | here only |

## Changes 1 to 353: general rules

| Post | The game's rule | Our side before today | Now in |
|---|---|---|---|
| 29 (2021-01-03) | A curingset switch goes through aeon, sleep "and other restrictions" | no word | [server-side-curing.md](../curing/server-side-curing.md) |
| 39 (2021-02-02) | The Pariah's shield logograph gives more against the damage of denizens. It cannot be stripped (classleads, 2025) | the denizen part was missing | `.claude/classes/pariah.md`; whether we keep it up: a ledger task |
| 45 (2021-02-25) | At a death we put every riftable in the rift, as far as there is room; the rest is lost | "plants in the hands are lost" (HELP 7.9) | [game-rules.md](../mechanics/game-rules.md), [CONFLICTS](../CONFLICTS.md) 123 |
| 61 (2021-04-12) | Garrote: dexterity over 19 gives less and less | no word | `.claude/classes/serpent.md` |
| 71 (2021-06-08) | Weaving uses the better one of strength and intelligence | no word | `.claude/classes/psion.md` |
| 97 (2021-10-04) | Infernals have Malignity, not Chivalry | four abilities stood under Chivalry | `.claude/classes/infernal.md`, corrected |
| 190 (2024-02-20) | "Resistant to critical hits" (said of the guards of the elemental planes): a critical hit falls one level, the lowest one becomes a plain hit | no meaning of the word | [critical-hits.md](../mechanics/critical-hits.md): INFERRED for the tower |
| 227 (2024-10-09) | The new Elementalism skills need one arm that is not broken | the ability records say 0 arms for EMANATION and GLACIATE | [CONFLICTS](../CONFLICTS.md) 124 |
| 324 (2025-08-04) | GEAR AUDIT [HERE] [AGAINST target] shows our gear's bonuses, also for this area | the command was on no page | [gear.md](../items/gear.md) |
| 327, 328 (2025-08-05, -06), Changes 2026 | Cooldowns of gear effects: chain lightning 1 s, heal on a critical hit 1 s, the critical bleed 4 s (it was 1 s) and 4 ticks | on no page | [gear.md](../items/gear.md) |
| 332 (2025-08-11) | The critical bleed of gear uses no charge of the maya figurine | on no page | [gear.md](../items/gear.md) |
| 347 (2025-10-14) | A worn piece that decays gives a message | on no page, and no line of ours | [gear.md](../items/gear.md) |
| 217 (2024-08-14) | ASSESS and CONTEMPLATE "now show the percentage as well as the raw amount" | trigger 645 ended its pattern right after the raw amount | DONE in 4.7.852 (T110): the pattern has no end now, so it takes both forms. ASSESS prints `N/N [N%].` (177 rows, OURS); that CONTEMPLATE does the same is INFERRED, 0 rows of it in `kb/raw` and in the logs of the Mudlet profile (live check 919) |

One line stays here only: random cures do not cure a Fire lord's ablaze (post 56, 2021-03-28; not checked for a later change).

## The announcements

Filed now: 5738, 5812, 5813, 5816, 5822, 5826, 5827, 5828, 5829, 5835, 5836. What they say and our pages did not:

- **WADE INSPECT <person>** from the entrance shows a mutual ally's boons (5822, 2026-08-01).
- **The seasons:** a reset every quarter, with boons and affixes cycled in and out (5826, 2026-08-10). The boon Reaper is retired for "a few months", so it can come back.
- **Combo boons:** "just under 50" in the game on 2026-09-18, one for each class. BOON CONTEMPLATE says that a boon is part of a combo, not of which one (5836).

## Affixes without a sentence

| Affix | What we know | What is missing |
|---|---|---|
| Prey on the Weak | Season 1 and 2: "Denizens are now able to critically strike you and you suffer permanent sensitivity." (the public catalogue, SINGLE: `kb/raw/guides/mnemosyne-boons-catalogue_2026-12-24.txt`). Season 3: ripple 80+, critical hits of up to double damage, our resistance -25%, no sensitivity (classleads 179) | its Season 3 sentence: NOT FOUND |
| Suppression | ripple 80+ (classleads 179) | its sentence and its effect: NOT FOUND |
| Iconoclast | ripple 100+, in place of Heretical, can come together with Dreamcursed (Changes 398); it calls priests (399); it no longer raises all damage that we take (classleads 174) | its sentence: NOT FOUND |

**Where we looked:** our stored sentences of 49 affixes, all raw wade records and logs that we have, the archives of Season 2 and 3, the public catalogue (41 affixes, none of these but the first),
the run tracker (it gives out no affix texts), every HELP file in `kb/raw/help`, the search of the game's site, four web searches. We never met one of the three: 0 matches in our own records.
Not looked at: Discord, and the game's wiki (its search refused us). Live check 766 waits for the sentences.

## Code

What this review found in v4.7.848, and what became of it (ledger tasks T107, T108 and T109, all in one release after v4.7.849):

1. **A stored affix sentence was never renewed.** So the library still said for Haemophiliac "your mana and willpower costs are increased by 20%", and the game printed another sentence on 2026-12-21.
   FIXED: `learnAffix` (`mnemosyne/007`) keeps the newest sentence with its season, and the one before it beside it.
2. **The estimate of a room's damage did not know two affixes,** Feeble Spirit and Prey on the Weak. FIXED: `STATED` in `tools/mob_db.py`, read by `ataxiaMobs.expect` (`basher/021`). It did not make more
   rooms deadly: [mnemosyne-affixes.md](../mechanics/mnemosyne-affixes.md), "What two affixes do to the estimate".
3. The registry had no row for Exsanguinate, and knew no fourth, fifth or sixth affix by depth. FIXED: `M.affixCountAt` (`mnemosyne/017`).
4. The found boon texts were not in the shipped list. FIXED: [mnemosyne-boon-texts.md](../mechanics/mnemosyne-boon-texts.md).
