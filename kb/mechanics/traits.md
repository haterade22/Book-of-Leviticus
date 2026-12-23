# Traits: slots, sets, resets

Sources: HELP 4.4.5 (`kb/raw/help/4.4.5_traits.txt`), HELP 4.4.6 (`kb/raw/help/4.4.6_multiclass.txt`), HELP 19.10.3 (artefacts), the wiki page of 2026-12-22
(`kb/raw/wiki/Traits.wiki`, WIKI: the lowest confidence; `TRAIT INFO <trait>` in the game wins). How LEVI uses them: `.claude/projects/traits/README.md`.

## The rules

| Fact | Source |
|---|---|
| **Each class slot has its own set of traits.** `CLASS SWITCH` switches the traits with the skills | HELP 4.4.6 |
| Dragon has its own traits; some class traits do not count there (the wiki's column "Dragon"). A gilded page resets "your current form" | HELP 19.10.3; WIKI |
| Major traits at levels 20, 50 and 80; minor ones at 30, 40, 60, 70 and 90; ours has a ninth at 100 | HELP 4.4.5; our TRAIT LIST KNOWN |
| `TRAIT SELECT [<slot>] <trait>`: without a slot the first free one is filled, 20 first. Our aliases send `trait select <trait> confirm` | HELP 4.4.5; `gear_system/002` |
| A full set refuses: "You have no free trait slots." There is no way to change ONE trait: a reset clears every slot | trigger 812; HELP 4.4.5 |
| `TRAIT RESET` resets once for free in the life of a character | HELP 4.4.5 |
| Reset: `READ GRIMOIRE`. Grimoire of Adaptation: once in 12 hours (Classleads 178; the help still says a day). **Grimoire of Hasty Adaptation: once in 2 hours** | HELP 19.10.3; Classleads 178 (307) |
| We own a Grimoire of Hasty Adaptation (item 220921) | our item catalogue, read 2026-12-22; not in `docs/my-artefacts.md` until then |
| LETHARGY switches Nimble and Quick-witted off while we have it | old classleads 2021 |

**UNVERIFIED:** the lines of a reset, whether it needs balance or a confirmation, whether it works in a fight, what `TRAIT LIST KNOWN` shows for an empty slot, the size of
each trait (live check 853). `PROBE` of the grimoire says "The grimoire is unlocked and ready for reading." when it is ready (OURS, 2026-12-22).

## The major traits (LIVE, `TRAIT INFO`, 2026-12-22; raw: `kb/raw/live/2026-12-22_traits.txt`)

**They exclude each other in three groups**, so a set is one of each group, or a trait of the last rows in place of one:

| Group | Trait | What the game says |
|---|---|---|
| speed: one of two | Nimble / Quick-witted | balance / equilibrium comes back faster; less resistance to damage |
| critical: one of two | Lucky / Aim to kill | more chance of a critical hit / more damage of all critical hits |
| body: one of six | Improved physique, Brilliance, Agile, Robust | +1 strength, more intelligence, dexterity, constitution |
| | Receptive body / Receptive mind | more from healing / from mana elixirs |
| no conflict | **Health Inspector** | no equilibrium cost on ASSESS. Our execute gates in PvP need it |
| | **Mind Warden** | no equilibrium cost on CONTEMPLATE, more mana |
| | Light stepper | EPITOMISE more often and for longer (the wiki says dodge: old) |
| | Lethal Ink | faster balance on HAMMER, WEB, TENTACLE and BRAZIER tattoos; slower on SHIELD, CLOAK and TREE |
| | Expert Diagnoser | `CHECK <player> FOR <affliction>`, takes balance; slower tree tattoo |
| | Sawbones | `LIMBPROBE <player>`; slower RESTORE |
| | Limbcrusher | TRAMPLE always breaks four limbs; less avoidance when mounted |
| | Cheap shot | a small bleed after our parry |
| | Sticky Stirrups | stays in the saddle through most forced movement |
| | Hated / In crowd | five more enemy / ally slots |

**Dragon only** (OURS, `TRAIT INFO` in Dragonform, 2026-12-23, `kb/raw/live/2026-12-23_dragon_traits.txt`; in class form the game gives no answer). A Dragon has its own three:

| Major trait | What it does |
|---|---|
| Mighty Lungs (we have it) | summon the breath weapon while off balance; its secondary effect comes less often |
| Enduring Fury | the breath storm stays longer; its periodic damage is a little less |
| Bombarder | the breath weapon passes through magical shields |
| Relentless Hunter | BECALM on somebody who takes off also knocks them off balance |
| Majesterial Voice | ROAR passes the silence vibration; its damage is less for good |
| Steely Coils | FLEX (out of entanglements) is faster, but not while off equilibrium |
| Rampager | TRAMPLE always breaks all limbs; its damage is less |
| Silent Predator | TRACK is not seen by skywatch; we lose VIEW |
| Unwavering Stare | VEILGLANCE recovers almost twice as fast |

Minor ones worth knowing: Death's boon (less experience lost to a denizen's kill), Meticulous Care (tattoos fade less), Improved metabolism (more from food), Unsocial (no
asthma from cigars). Ours: Fully fit, Marksman, Master contemplator, Decorated, In service, Clean freak.

## What a class needs (the maintainer's own aliases, 2026-12-22)

| Class | Hunting | PvP |
|---|---|---|
| Magi | quick-witted, lucky, brilliance (`magepve`) | quick-witted, health inspector, brilliance (`armourpvp`) |
| Monk | nimble, lucky, improved physique (`stickpve`) | nimble, health inspector, improved physique (`stickpvp`) |
| Pariah | nimble, lucky, brilliance (`pariahpve`) | derived: health inspector for lucky |
| Blademaster | nimble, lucky, health inspector (`bmpve`) | the same |
| Psion | derived: lucky for health inspector | nimble, mind warden, health inspector (`psionpvp`) |
| Runewarden | nimble, lucky, robust (worn on 2026-12-22) | derived: health inspector for lucky |
| another class | what it has, with lucky | what it has, with health inspector for lucky |

**The rule in each pair of his:** only Lucky and Health Inspector change places. We never critically hit players in his sets' reasoning (UNVERIFIED for every case;
`kb/mechanics/foundations.md` has the fight data). The system that does it: `misc_scripts/060_Trait_Plans.lua`, `docs/plans/trait-plans.md`.
