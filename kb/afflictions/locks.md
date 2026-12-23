---
topic: locks
confidence: guide (community) unless tagged
sources:
  - kb/raw/guides/lock-types.txt
  - kb/raw/help/conditional-afflictions-for-the-achaean-forms.txt
see_also:
  - .claude/classes/lock_types.md      # the established, longer lock reference
  - .claude/databases/locks.yaml       # machine-readable lock definitions
last_verified: 2026-10-10
---

# Locks

A lock is a set of afflictions where **each one blocks the cure for another**, so the target
cannot cure any of them. Each lock below adds one more channel to the shut list (see
[cure-channels.md](cure-channels.md)). This page is the short version.
`.claude/classes/lock_types.md` is the long one.

| Lock | Afflictions | Channels shut | How it is escaped |
|---|---|---|---|
| **Softlock** | asthma, anorexia, slickness | eat, apply, smoke | FOCUS cures anorexia -> eat bloodroot (slickness) -> eat kelp (asthma). Also the tree. |
| **Venomlock** | + paralysis | + tree | FOCUS -> anorexia, then the same chain |
| **Truelock / Hardlock** | + impatience | + focus | None from curatives. Only a **class cure** ([class-cures.md](class-cures.md)) or outside help, so add that class's lock affliction (weariness, voyria, stupidity, recklessness, ...). |
| **Focuslock** | venomlock + several mentals (instead of impatience) | tree | FOCUS works, but picks randomly among mentals. Each focus that misses anorexia buys a round. |
| **Riftlock** | two broken arms + slickness + asthma | cannot outrift herbs, cannot apply mending, cannot smoke valerian | Smoke valerian -> mend arms -> rift herbs. **Addiction** (vardrax) helps: broken-armed targets eat whatever is already in hand. |
| **Salvelock** | two arm breaks at **level 2+** + slickness + asthma | as riftlock, and RESTORE cannot heal level-2 breaks | Very hard. Needs several mending applications. |
| **Sleeplock** | sleep x3 in rapid succession | everything while asleep | 1st sleep strips **insomnia**, 2nd strips the **instant-wake** defence, 3rd sleeps them. |
| **Aeonlock** | aeon + asthma (+ more kelp afflictions) | one action at a time; cannot smoke elm/cinnabar for aeon | Cure asthma (eat kelp/aurum) -> smoke elm. A kelp stack (clumsiness, sensitivity, weariness, healthleech) keeps asthma stuck. |

## What the logs add (2026-11-01, MEASURED; model in [foundations](../mechanics/foundations.md))

- **FITNESS is a softlock escape the table omits.** Asthma out re-opens smoke, then valerian or realgar takes slickness,
  and then the salve takes anorexia. Four focuses missed anorexia across 7 s in `2N1HTSWZ`; FITNESS solved it in 0.3 s.
  FITNESS works while paralysed and needs balance and equilibrium (CONFIRMED live, 2026-11-01).
- **Focus can miss.** It takes mentals before anorexia (`LcJC-rJ5` 2026-11-01 row 782, `X8pRorzR` rows 1588-1631).
- **Equilibrium may also be a piece.** Disrupted landed 1.79 s after equilibrium returned in `Z5cyffxx`, rows 5460-5466,
  and 12 later Salts drew no reply. That it was a deliberate denial is INFERRED.
- **Passive timing.** A Dagaz rune measured 15.03 s, 59 ticks, against "about 10 s" below. It took voyria 2 of 2 without
  Latency and 0 of 2 under it (INFERRED, n=4).

## Corrections to the source text

- **Sleeplock defences.** The guide says the second sleep strips "the Gypsum/Kola defence".
  HELP 13.7.1 says **gypsum (= cohosh) gives insomnia** and **quartz (= kola) lets you wake
  instantly**. The order is therefore: 1st strips insomnia (cohosh/gypsum), 2nd strips
  instant-wake (kola/quartz), 3rd sleeps them.
- **Truelock vs hardlock.** The guide treats these as the same thing. Our
  `.claude/databases/locks.yaml` separates hardlock (+impatience) from truelock (+the class
  affliction). Use the yaml's terms in code.

## Passive cures and voyria

Passive cures fire about every 10 seconds and **cure voyria before anything else**. Against
a class with a passive cure (Apostate, Bard, Priest, Paladin, Pariah, Runewarden,
Druid/Sylvan, Jester/Occultist, Magi, Air Lord):
1. Keep voyria up.
2. When the passive fires, it takes voyria. Use the window to land another lock affliction.
3. Reapply voyria before the next tick.

(HELP "Conditional afflictions for the Achaean forms" and the guide both say this.)

## Universal kill routes (2026-12-17)

The maintainer, 2026-12-17: some kill routes follow from an affliction, not from a class ("Darkshade functions like
that normally"). Any class that can give the key affliction (itself, or with an envenomed weapon when it has a gap) can
run one. The group lock engine reads this table (`.claude/projects/group-lock/README.md`, "Universal kill routes").

| Route | Key | What keeps it on | Condition | Kill | Grades and sources |
|---|---|---|---|---|---|
| Darkshade | darkshade | Its cure is an eat of ginseng or ferrum (`kb/raw/live/affliction_show/darkshade.txt`: "Cure(s): Eat Ginseng / Eat Ferrum"). One ginseng eat takes ONE held ginseng affliction at random ([CONFLICTS #107](../CONFLICTS.md)), so a stack of the other ginseng afflictions (haemophilia, addiction, nausea, scytherus, lethargy, flushings: `curingTable.ginseng`, `src_new/scripts/levi_ataxia/levi/ataxia/curing/002_Wide_Groups.lua:34`) makes each eat less likely to take it; anorexia stops the eat | Outdoors: "Stay outside too long and you will surely die" (the same record). A LIGHTWALL in the room runs it indoors and at night too: a sunlight tick ("Sunlight shines down upon you mercilessly, rippling across your skin like fire.") every 2.0 s in "A grand foyer in the Oniar estate. (indoors)" by night (`kb/raw/logs/2026-11-01_nikita_depthswalker-vs-serpent_win_X8pRorzR.txt`:1034, 1181-1456, 2277). Outdoors by day with no wall a tick every 6.0 s (`kb/raw/logs/2026-11-01_claes_runewarden-vs-serpent_loss_azbErKcK.txt`:3434, 3640-3868). OURS by day with no wall, the first of our logs (the 2026-12-17 spar, on a target, `kb/raw/logs/ours/2026-12-17_161653_Antoninus.log`): "Antoninus lets out a piercing scream, as if wounded by the very sunlight." (:371, 528, 699, 829, 861) every 6.06, 6.01, 6.00 and 6.13 s (mean 6.05 s, 4 intervals), the first 5.95 s after our last darkshade DSTAB (:202); outdoors on Mhaldor Road at noon ("Poised at the very peak of the firmament, the fiery sun ...", :917) and no lightwall (MAINTAINER for the room); five ticks, then a ferrum eat 0.19 s after the fifth (:864) ended it after 30.3 s held, with no paralysis line and no death. Indoors with no wall it rests: "You feel your allergy to the sun going into temporary remission." (Nikita :2109, 3756, 5124). Outdoors at night with no wall: NOT known | About 22 s with a lightwall, about 60 s outdoors by day without one. The 7th tick paralyses: "The sun has rendered you too weak to move a muscle." 14.03 and 14.06 s after the darkshade line with a wall (Nikita :1520, 6555). No death by sunlight is logged | Cure and outdoors: SOURCE (the record). Ticks: CORROBORATED by day (two logs of ANOTHER PLAYER and OURS, the 2026-12-17 spar); with a wall, paralysis, remission: ANOTHER PLAYER (two logs). 22 s and 60 s: MAINTAINER (2026-12-19, answering ach-11): "For serpent with lightwall darkshade is 22 seconds regardless of inside, outside, sun or not. Regular 60 seconds without serpent lightwall"; first ANOTHER PLAYER (three arena players on Discord, via the maintainer, 2026-12-17: 60 s two votes, 22 s one, "26 with lightwall" recalled); they replace the maintainer's "about 26 s" (MAINTAINER, 2026-12-17), which is the lightwall figure. The code's one copy: `src_new/scripts/levi_ataxia/levi/ataxia/023_Darkshade_Clock.lua`. Night, the kill, a wall on an exit: live checks 296, 301, 570-573 |
| Voyria | voyria | Only SIP IMMUNITY cures it (`kb/raw/live/affliction_show/voyria.txt`), and a passive class cure takes it first (above) | The victim cannot sip immunity. No truelock piece stops a sip; the maintainer's word (2026-12-17) is that two ACCELERATEs make voyria incurable | "Quickly causes death" (the record); 9.8 and 10.0 s in two logged Pariah kills (ANOTHER PLAYER, `tools/sim/pariah.lua` VOYRIA_TTK) | Cure: SOURCE. The kill time: ANOTHER PLAYER. The sip block: MAINTAINER, a live check |

**Who gives darkshade.** The darkshade venom (Venom record 1284, `kb/raw/abadmin/venom_darkshade_1284.txt`; a Serpent
BITE or DSTAB) and the crafted one (Toxicology record 1961); Pariah VIRULENCE over flushings + rebbies (AB 2883, as
`tools/sim/pariah.lua` P.VIRULENCE reads it); our triggers also read an Infernal's maggots and a plague swarm giving it
(`src_new/triggers/levi_ataxia/for_levi/leviticus/infernal/002_MAGGOTS_DARKSHADE.lua`,
`plague_swarm_related/003_Darkshade.lua`: code, UNVERIFIED as game rules).

**A weapon venom.** Every venom of the Venom skill can envenom an edged weapon except camus, notechis and sumac, whose
records say so (`kb/raw/abadmin/venom_camus_1292.txt`, `venom_notechis_1299.txt`, `venom_sumac_1278.txt`; ENVENOM,
`kb/classes/serpent.md:105`). So darkshade and voyria can ride a weapon. A thrown handaxe is `THROW HANDAXE AT <target>`
(Skirmishing record 1180, `kb/raw/abadmin/skirmishing_returning_1180.txt`); which classes have it, its balance, and
whether its venom lands are live checks. The maintainer's rule (R4 of `docs/plans/all-classes-adaptive.md`): a handaxe
only fills a gap the class cannot give itself.
