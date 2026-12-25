# The group truelock engine (`ataxiaGroupLock`)

Plan step A1 of `docs/plans/all-classes-adaptive.md`. The maintainer, 2026-12-17: in a group "we usually try and true
lock people as you can do that almost instantly with the right number of people. Damage is the second option." Our
round gives the truelock piece the target still lacks. One engine serves every class.

| Part | Where |
|---|---|
| The engine | `src_new/scripts/levi_ataxia/levi/ataxia/ataxia/012_Group_Lock_Engine.lua` |
| The party-call intake | triggers `426_Party_Afflictions.lua`, `428_Double_Party_Affs.lua`, `436_PARTY_AFFS_DIFFERENT.lua` (each calls `ataxiaGroupLock.observe`); the venom word through `ataxia_venomToAff` (`ataxia/ataxia/001_Miscellaneous_Aff_Tracking_Methods.lua`) |
| Classes on it | Serpent (`serpent/002_Serpent_Offense.lua`, `serpent.GROUP_SPEC`, `pickVenomGroup`), Shaman (`shaman/028_Shaman_Offense.lua`, `shamanOffense.GROUP_SPEC`, `selectGroupCurses`), Bard (`bard/002_Bard_Group.lua`, `bard.GROUP_SPEC`, `bard.groupAssign`; wave B1), Magi (wave B1: the piece table `mage/008_Magi_Group_Lock.lua` `magiGroupLock.spec`, built each press by `mage/004_Magi_Offense.lua` `magi.offense.selectGroupLock`); Runewarden Dual Cutting, Sword and Shield, Two Handed (wave B2: the piece tables `dwc_runie/009_Runewarden_Group_Lock.lua` `rwGroupLock.DWC_SPEC`, `SNB_SPEC`, `TWOHANDED_SPEC`, used by `dwc_runie/007`, `008` and `rw_2h/001`; Dual Blunt gives no venom), Blademaster (wave B2: `blademaster/005_CC_BM_Ice.lua` `blademaster.GROUP_SPEC`, `blademaster.groupLockPlan`, STRATEGY 5), Depthswalker (wave B3: `depthswalker/016_DW_Group.lua` `depthswalkerGroup.SPEC`, `depthswalkerGroup.assign`) |
| Classes on it | Serpent (`serpent/002_Serpent_Offense.lua`, `serpent.GROUP_SPEC`, `pickVenomGroup`), Shaman (`shaman/028_Shaman_Offense.lua`, `shamanOffense.GROUP_SPEC`, `selectGroupCurses`), Bard (`bard/002_Bard_Group.lua`, `bard.GROUP_SPEC`, `bard.groupAssign`; wave B1), Magi (wave B1: the piece table `mage/008_Magi_Group_Lock.lua` `magiGroupLock.spec`, built each press by `mage/004_Magi_Offense.lua` `magi.offense.selectGroupLock`); Runewarden Dual Cutting, Sword and Shield, Two Handed (wave B2: the piece tables `dwc_runie/009_Runewarden_Group_Lock.lua` `rwGroupLock.DWC_SPEC`, `SNB_SPEC`, `TWOHANDED_SPEC`, used by `dwc_runie/007`, `008` and `rw_2h/001`; Dual Blunt gives no venom), Blademaster (wave B2: `blademaster/005_CC_BM_Ice.lua` `blademaster.GROUP_SPEC`, `blademaster.groupLockPlan`, STRATEGY 5), Alchemist (wave B3: the pure round `class_things/007_Alchemist_Lock.lua` `alchemistLock.spec` / `alchemistLock.round`, driven by `class_things/006_Alchemist_Group.lua` on `sr` and `zz`) |
| Classes on it | Serpent (`serpent/002_Serpent_Offense.lua`, `serpent.GROUP_SPEC`, `pickVenomGroup`), Shaman (`shaman/028_Shaman_Offense.lua`, `shamanOffense.GROUP_SPEC`, `selectGroupCurses`), Bard (`bard/002_Bard_Group.lua`, `bard.GROUP_SPEC`, `bard.groupAssign`; wave B1), Magi (wave B1: the piece table `mage/008_Magi_Group_Lock.lua` `magiGroupLock.spec`, built each press by `mage/004_Magi_Offense.lua` `magi.offense.selectGroupLock`); Runewarden Dual Cutting, Sword and Shield, Two Handed (wave B2: the piece tables `dwc_runie/009_Runewarden_Group_Lock.lua` `rwGroupLock.DWC_SPEC`, `SNB_SPEC`, `TWOHANDED_SPEC`, used by `dwc_runie/007`, `008` and `rw_2h/001`; Dual Blunt gives no venom), Blademaster (wave B2: `blademaster/005_CC_BM_Ice.lua` `blademaster.GROUP_SPEC`, `blademaster.groupLockPlan`, STRATEGY 5), Psion (wave B3: `psion/003_Psion_Group_Lock.lua` `psionGroupLock.GROUP_SPEC`, `psionGroupLock.spec` built each press, used by `psion/002` `psionGroup.decide`) |
| The simulator | `tools/sim/group/group_sim.py`, `group.lua`, `params.json` |
| Tests | `src_new/tests/test_group_lock_engine.lua`; the Serpent block at the end of `src_new/tests/test_serpent_spar_fixes.lua`; Magi and the several-piece command: `src_new/tests/test_magi_group_lock_2026_12_17.lua`; Runewarden: `src_new/tests/test_rw_group_lock_2026_12_17.lua`; Blademaster: `src_new/tests/test_blademaster_group_lock_2026_12_17.lua`; Shaman's slickness by COAGULATION and `cannot`: `src_new/tests/test_shaman_wave_b2.lua`; Depthswalker: `src_new/tests/test_dw_group_lock_2026_12_17.lua` |
| Classes on it | Serpent (`serpent/002_Serpent_Offense.lua`, `serpent.GROUP_SPEC`, `pickVenomGroup`), Shaman (`shaman/028_Shaman_Offense.lua`, `shamanOffense.GROUP_SPEC`, `selectGroupCurses`), Bard (`bard/002_Bard_Group.lua`, `bard.GROUP_SPEC`, `bard.groupAssign`; wave B1), Magi (wave B1: the piece table `mage/008_Magi_Group_Lock.lua` `magiGroupLock.spec`, built each press by `mage/004_Magi_Offense.lua` `magi.offense.selectGroupLock`); Runewarden Dual Cutting, Sword and Shield, Two Handed (wave B2: the piece tables `dwc_runie/009_Runewarden_Group_Lock.lua` `rwGroupLock.DWC_SPEC`, `SNB_SPEC`, `TWOHANDED_SPEC`, used by `dwc_runie/007`, `008` and `rw_2h/001`; Dual Blunt gives no venom), Blademaster (wave B2: `blademaster/005_CC_BM_Ice.lua` `blademaster.GROUP_SPEC`, `blademaster.groupLockPlan`, STRATEGY 5), Monk Tekura and Shikudo (wave B3: the piece tables `ataxia/monk/005_Monk_Group_Lock.lua` `monkGroupLock`, used by `shikudo/007` and `tekura/002` runGroup, only with an ally known) |
| The simulator | `tools/sim/group/group_sim.py`, `group.lua`, `params.json` |
| Tests | `src_new/tests/test_group_lock_engine.lua`; the Serpent block at the end of `src_new/tests/test_serpent_spar_fixes.lua`; Magi and the several-piece command: `src_new/tests/test_magi_group_lock_2026_12_17.lua`; Runewarden: `src_new/tests/test_rw_group_lock_2026_12_17.lua`; Blademaster: `src_new/tests/test_blademaster_group_lock_2026_12_17.lua`; Monk: `src_new/tests/test_monk_wave_b3.lua`; Shaman's slickness by COAGULATION and `cannot`: `src_new/tests/test_shaman_wave_b2.lua` |
| Classes on it | Serpent (`serpent/002_Serpent_Offense.lua`, `serpent.GROUP_SPEC`, `pickVenomGroup`), Shaman (`shaman/028_Shaman_Offense.lua`, `shamanOffense.GROUP_SPEC`, `selectGroupCurses`), Bard (`bard/002_Bard_Group.lua`, `bard.GROUP_SPEC`, `bard.groupAssign`; wave B1), Magi (wave B1: the piece table `mage/008_Magi_Group_Lock.lua` `magiGroupLock.spec`, built each press by `mage/004_Magi_Offense.lua` `magi.offense.selectGroupLock`); Runewarden Dual Cutting, Sword and Shield, Two Handed (wave B2: the piece tables `dwc_runie/009_Runewarden_Group_Lock.lua` `rwGroupLock.DWC_SPEC`, `SNB_SPEC`, `TWOHANDED_SPEC`, used by `dwc_runie/007`, `008` and `rw_2h/001`; Dual Blunt gives no venom), Blademaster (wave B2: `blademaster/005_CC_BM_Ice.lua` `blademaster.GROUP_SPEC`, `blademaster.groupLockPlan`, STRATEGY 5), Dragon (wave B3: `dragon/001_Dragon_Kill_Routes.lua` `dragonRoutes.groupSpec`, `dragonRoutes.slots`; `dragon/002_Dragon_Offense.lua` `dragonOffense.dispatch("group")`) |
| The simulator | `tools/sim/group/group_sim.py`, `group.lua`, `params.json` |
| Tests | `src_new/tests/test_group_lock_engine.lua`; the Serpent block at the end of `src_new/tests/test_serpent_spar_fixes.lua`; Magi and the several-piece command: `src_new/tests/test_magi_group_lock_2026_12_17.lua`; Runewarden: `src_new/tests/test_rw_group_lock_2026_12_17.lua`; Blademaster: `src_new/tests/test_blademaster_group_lock_2026_12_17.lua`; Dragon: `src_new/tests/test_dragon_wave_b3.lua`; Shaman's slickness by COAGULATION and `cannot`: `src_new/tests/test_shaman_wave_b2.lua` |
| Game facts it reads | the truelock: `kb/afflictions/locks.md`; class cures and blockers: `kb/afflictions/class-cures.md`; universal kill routes: `kb/afflictions/locks.md`, "Universal kill routes" |

## What reached the tracker before this (step 1a, 2026-12-17)

**Reaches V3 today** (each adds through `tarAffed` or `paAff`):
- **Party calls**: `426_Party_Afflictions.lua` (11 formats, incl. the colon list and the bracket list), `428_Double_Party_Affs.lua`,
  `436_PARTY_AFFS_DIFFERENT.lua`, each through `paAff` (`ataxia/ataxia/001_Miscellaneous_Aff_Tracking_Methods.lua`). A call
  counts only for our target (`isTargeted`). Until now the CALLER was dropped: nothing recorded who gives what.
- **Symptom lines the room sees**, in the folder "Third Person" (active): `420_Paralysis.lua` (the curare line "Horror overcomes
  X's face as his body stiffens into paralysis", seen from an ally's curare in `kb/raw/logs/ours/2026-11-03_081532_Tabethys.log:24-27`),
  `414_Impatience_1`, `415_Epilepsy`, `416_Clumsiness_1`, `417`-`419`, `421_Darkshade`, `422_Nausea`, `423_Hypersomnia`,
  `424_Got_slickness`, `429_Proned`, `431`, `433`, `434`, `437`-`440`, `442`. They name the target, not the giver.
- **Class lines that show another player's ability on the target**: e.g. `priest/004_Anorexia.lua`, `jester/004_Itchpowder.lua`,
  `logographs/*` (Pariah), `plague_swarm_related/*`, `general/022_Resonance_Afflictions.lua` (Magi). Also giver-blind.
- **Cures** are public: an eat, smoke, salve, focus, tree or class cure line works whoever gave the affliction.

**Does not reach V3**: an ally's venom other than curare (the second venom of the scourge strike in the same log, rows 25-28,
printed no affliction), an ally's evileye, curse or jinx (our patterns are first person: `462_NEW_DEADEYES.lua`), unless the ally
calls it. An ally's Shikudo strikes DO reach it, whatever our class: `3rd_person_shikudo/` and `calls/` (switched off until 2026-12-24).
No source records who is hitting our target: class detection counts only lines that name us (`class_detect/001`, `namesUs`).

**Built here**: the caller of every party call is recorded (`ataxiaGroupLock.observe`). Third-person attack lines attributed
by name are NOT built: the line-to-ability map belongs to the opponent model (`kb/combat/attack-map/README.md`), and no
log of ours grades which of an ally's lines show what lands.

## What each `sr` branch did toward a truelock (step 1b, 2026-12-17)

Read by a Sonnet survey from the files named (each line a hypothesis checked at the file for Serpent, Shaman, Pariah and Infernal).

| Class | Decide function | Truelock pieces, in order | Reads the tracker |
|---|---|---|---|
| Apostate | `apostate/015_CC_Apostate.lua:1072` (curses `:509`, `:534`) | DEADEYES pair: impatience, asthma, sicken (slickness), anorexia, class lock; paralysis first in slot 2 | yes |
| Monk Tekura | `tekura/002_Tekura_6Limb_Offense.lua:1135` | none: KAI ENFEEBLE / CRIPPLE / the combo (on the engine since wave B3, below) | no |
| Monk Shikudo | `shikudo/007_CC_Shikudo_Lock.lua:596` | MIND: impatience, paralysis; asthma/slickness/anorexia only from kicks (on the engine since wave B3, below) | yes |
| Serpent | `serpent/002_Serpent_Offense.lua` `pickVenomGroup` | curare, kalmia, gecko (after asthma), vernalius, slike (after impatience+slickness+asthma); impatience by IMPULSE | yes |
| Blademaster | `blademaster/005_CC_BM_Ice.lua:2123` | paralysis (NECK) only, sent without a check (on the engine since wave B2, below) | partly |
| Runewarden DWB | `dwb_runie/001_DWB_Runie_Logic.lua:737` | none: limb breaks | no |
| Runewarden 2H | `rw_2h/001_RW_2H_Logic.lua:406` | the bastard venom: asthma, slickness (nausea first) | yes |
| Infernal DWC | `dwc/002_Infernal_Group_Lock.lua:248` | curare always; kalmia, gecko, slike, the class lock; no impatience (`:30-32`) | yes |
| Shaman | `shaman/028_Shaman_Offense.lua` `selectGroupCurses`, `GROUP_PRIORITY` | impatience, asthma, paralysis, weariness, class lock; anorexia gated; no slickness (since wave B2 on the engine: slickness by COAGULATION, below) | yes |
| Alchemist | `class_things/006_Alchemist_Group.lua:282` | TRUEWRACK: paralysis, asthma, slickness, anorexia | yes |
| Psion | `psion/002_Psion_Group.lua:153` | PREPARE: paralysis, asthma | yes |
| Depthswalker | `depthswalker/016_DW_Group.lua:135` | reap venom: curare, kalmia, gecko, slike, vernalius (on the engine since wave B3, below) | yes |
| Psion | `psion/002_Psion_Group.lua:153` | PREPARE: paralysis, asthma (before wave B3; now on the engine, below) | yes |
| Depthswalker | `depthswalker/016_DW_Group.lua:135` | reap venom: curare, kalmia, gecko, slike, vernalius | yes |
| Bard | `bard/002_Bard_Group.lua:124`, refrain `bard/001_LeviBard.lua:93` | refrain: paralysis, asthma, slickness (before wave B1; now on the engine, below) | yes |
| Pariah | `pariah/002_Pariah_Group.lua:109` | none: fissure, virulence, sting, wrack (plagues) | plagues only |
| Runewarden DWC | `dwc_runie/007_Runewarden_Dual_Cutting_Group.lua:104` | venoms: asthma, slickness, anorexia, paralysis | yes |
| Runewarden SnB | `dwc_runie/008_Runewarden_SnB_Decision.lua:137` | smash paralysis; slice: kalmia, gecko, slike | yes |
| Magi | `mage/004_Magi_Offense.lua` `selectGroupSpell` | none in the group round (damage spells); on the engine since wave B1 | partly |

No group branch gave impatience except Apostate, Shaman, Shikudo and Serpent's impulse.

## How a class plugs in

A class hands the engine a SPEC and builds its own command from the pick:

```lua
spec = { class = "Serpent", slots = 2,
  pieces = { paralysis = { cmd = "curare", clock = "bal", cost = 2.8 },             -- BASE cost, record named in the file
             anorexia = { cmd = "slike", ..., needHeld = { "impatience" } },          -- waits for impatience
             weariness = { cmd = "vernalius", ... } },                                -- a blocker entry (not a piece)
  universal = { darkshade = { cmd = "darkshade" }, addiction = { cmd = "vardrax" } }, -- for a universal route
  handaxe = false }                                                                   -- can throw an envenomed handaxe
local plan = ataxiaGroupLock.pick(spec)   -- plan.picks[1].entry.cmd, plan.prefer, plan.line
```

`needs = function(view) return ok, why end` takes any other precondition (a trace path, plagues). `cannot = { aff = why }`
(wave B2) names a piece of the class's own CLASS_GIVES row that it cannot give now: `G.giverOf` then does not count the
row as "ours" (a Shaman's slickness with no aspar or no bleeding). The class keeps its
shield and rebounding handling, its finisher and its damage: it uses them when `plan.picks` is empty (`plan.prefer`
"damage", "no piece left that this class gives"). An entry whose key is no truelock piece (weariness, voyria,
stupidity, ...) is used only as the target's class blocker (`getLockingAffliction("name")`).

- **Serpent**: `serpentGroupPlan()` once a round; `engineVenom` gives each DSTAB slot the first pick that is not the
  other slot's venom (a piece the group is landing is skipped only while `LANDING_LAST` is on); with no pick the old chain
  decides (it keeps vernalius for the impulse's own conditions). `serp_sendAttack` charges the engine's venoms only when
  the line left as a DSTAB carrying them. Wave B2 (2026-12-17) checked the spec and the `CLASS_GIVES` row against the Venom
  records (curare 1285, kalmia 1282, gecko 1305, slike 1296, vernalius 1293; impatience by the monkshood reaction, 1288,
  which no venom gives: `kb/classes/venom-gaps.md`, so no handaxe): no change. The solo kill routes of `zz`/`vv` are
  `serpent/004_Serpent_Kill_Routes.lua` (`.claude/classes/serpent.md`, "Kill routes (all)"); they do not touch `sr`.
- **Shaman**: in mode "group" only, `groupEngineCurses()` gives the curse and, with jinx charged, the next pick as the
  partner; with no pick `GROUP_PRIORITY` decides (clumsiness and the rest). Its spec is built each press
  (`shamanOffense.groupSpec()`, wave B2): slickness is an invoke piece (`invoke = true`: COAGULATION, Aspar, on a target
  that bleeds) whose `needs` is `coagulationReady`; it rides on the round's curse (`curse <t> <x> invoke coagulation
  slickness`) and a sent round that carries it charges it. With aspar not bound or no bleeding, the spec's `cannot`
  names why. Damage pressure and the tzantza build keep
  `GROUP_PRIORITY`. Since 2026-12-17 `sendAttack` only PENDS the engine's curse and invoke of a round that left
  (`shamanOffense.groupPend`, `ataxiaTemp.shamanGroupPending`); the round's run line (`clean-up/001` ->
  `shamanOffense.groupRan`) charges what a curse, swiftcurse or jinx in the text that ran carries, once. A round that a
  later press replaced before it ran charges nothing (it was charged at the send before; with the repeat rule's
  line-only key, `.claude/AGENTS.md` "A skipped repeat hides a changed alias body", it even charged the OLD curse). Every Shaman round now goes through the round alias (`ataxia/003` `ROUND_DEFAULT_ALIAS`, `.claude/classes/shaman.md`,
  "One queue entry per round").
- **Pariah (branch `pariah3` rebuilds `pariah/002`)**: its spec is the logographs (serpent = paralysis, jackal = asthma,
  skein = impatience, nest = weariness: `tools/sim/pariah.lua` P.GIVES) with `needs` reading the trace graph
  (P.GRAPH: is the logograph a legal next link), and VIRULENCE for slickness and anorexia with `needs` = the plague pair
  held. Its fissure on a shield and its wrack stay its own. The simulation below gives the reason: Pariah's group round
  reaches no truelock of its own today.
- **Bard (wave B1, 2026-12-17)**: one round is ONE blade move and ONE refrain, so `bard.groupAssign` maps the picks onto
  two slots: the first piece only a move gives (anorexia by the back torso jab, impatience by the Sunset, a class blocker)
  takes the move, the first refrain piece the move does not give takes the refrain; with no move-only piece a refrain
  piece our position gives by the move goes in the move, so the refrain carries another. Every piece costs the round
  (2.20 s BASE) so the engine's order decides. The Bard charges the engine on the GAME'S RUN LINE of its round
  (`bard.groupRan`, from `clean-up/001_Queue_Scanning.lua`), not on the send: with balance up every press sends. Its
  finisher (RECITE ENDBRINGER on a truelock) and its damage rung are its own. `.claude/classes/bard.md`, "Group round (`sr`)".
- **Apostate** (branch `apostfork` was changing its files): the same pattern; SICKEN is `needHeld = { "paralysis" }`
  (the manaleech step between is not modelled).
- **Magi (wave B1, 2026-12-17)**: no fixed spec. Each press `magi.offense.groupSpec()` hands `magiGroupLock.spec` our
  resonance and the target's V3 state, and gets the cast that gives each piece NOW (resonance: air 0 -> 1 asthma, earth
  1 -> 2 paralysis, water 2 -> 3 anorexia; MUDSLIDE slickness), with its `covers`, or the first step of the cheapest chain
  (`setup`). `selectGroupLock` takes the first pick, then Magi's finisher, then damage; `noteGroupSend` charges every piece
  of `pick.covers` after a round that left. No impatience, no handaxe, no universal route. The piece table:
  `.claude/classes/magi.md`, "Group truelock (`sr`)".
- **Runewarden (wave B2, 2026-12-17)**: one table a bladed spec (`dwc_runie/009`), each a plain literal that
  `group_sim.py` reads (`LIVE_SPECS`). `rwGroupLock.venoms(spec, n, exclude)` returns the first `n` picks as venoms: Dual
  Cutting two for a DSL, one for an RSL; Sword and Shield one for the slice, the shield attack's affliction excluded; Two
  Handed one for the bastard, in `sr` only (no curare; no `class`, so CLASS_GIVES' Runewarden paralysis is not claimed).
  An empty list (damage, unreachable, no engine) leaves the slot to the spec's old list. The pieces are charged on the
  game's RUN LINE of the attack (`rwGroupLock.expect`, then `rwGroupLock.ran` from `clean-up/001`), as the Bard's; a
  replaced round charges nothing. No impatience; the class blockers and the universal venoms are our own ENVENOM, no
  handaxe. Numbers and break-backs: `.claude/classes/runewarden.md`, "Group truelock on the engine".

- **Blademaster (wave B2, 2026-12-17)**: `blademaster.GROUP_SPEC` (`blademaster/005`): each piece is a strike on a
  POMMELSTRIKE (1.50 s, record 243): NECK paralysis, THROAT asthma, UNDERARM slickness, STOMACH anorexia; impatience is
  CHEST, a `setup` entry (cost 10.81 s: the pommelstrike and the 9.31 s hypochondria chain) with a `needs` that reads
  hypochondria through the engine's new `spec.watch` (G.view reads those afflictions too); the blockers SHOULDER, GROIN,
  TEMPLE. `sr` runs the finisher first (impale ... brokenstar), then the engine's pick, then the damage leg prep. The
  pieces are charged on the game's run line (`blademaster.groupRan`, the Bard's pattern). `.claude/classes/blademaster.md`,
  "Strategy 5".

- **Depthswalker (wave B3, 2026-12-17)**: a reap has two slots, the instill and the venom. `depthswalkerGroup.SPEC`
  (`depthswalker/016`) holds the venoms (`slot = "venom"`) and one instill piece: impatience, a `setup` step (depression; the
  ladder's hypochondria gives impatience about 9.3 s later, the Blademaster CHEST pattern, `watch` hypochondria).
  `depthswalkerGroup.assign` puts the first instill pick on the instill and the first venom pick on the venom; curare never on
  a depression instill (record 2384). The kills (Dictate, Cull) and the shield strip stay first. Charged on the game's run
  line of the reap or the cull (`depthswalkerGroup.ran`, from `clean-up/001`). CLASS_GIVES Depthswalker gained impatience as
  `slow`. The simulator's Depthswalker seat runs the shipped table and `assign` and lands each reap's instill rung
  (`tools/sim/group/group.lua`, "DEPTHSWALKER"; `--dw-impatience`, `--dw-paralysis-first`). Numbers and break-backs:
  `.claude/classes/depthswalker.md`, "Group round (`sr`)".
- **Alchemist (wave B3, 2026-12-17)**: `alchemistLock.spec(tempers)` is built each press from our humour counts: every
  affliction a WRACK gives (record 28) is an entry, paralysis with a `needs` of two sanguine tempers (38); `universal` names
  the two darkshade buffers a wrack gives (haemophilia, nausea), with no darkshade and no handaxe, so no route is offered.
  `slots = 2`, but the TRUEWRACK takes the first pick and the first later pick of ANOTHER humour (`alchemistLock.wrackPair`:
  "wrack two humours"). INUNDATE phlegmatic is on humour balance, a clock of its own, so it is no `covers` entry: its pieces
  go into `view.exclude` before `G.choose`, and both are charged on the round's run line (`alchemistGroup.groupRan`, the
  Bard's pattern). REAVE is the finisher on a truelock; the damage round when `plan.prefer` is "damage". `zz` passes an
  empty roster (the solo order). CLASS_GIVES Alchemist now names impatience and weariness (record 28). The simulator's
  Alchemist seat runs the shipped `alchemistLock.round` (`group.lua`, "THE ALCHEMIST SEAT"; `group_sim.py --ours
  Alchemist`, the new group `solo`). Numbers: `.claude/classes/alchemist.md`, "Kill routes (all)".
- **Psion (wave B3, 2026-12-17)**: three slots a round (the weave, its preparation, the free psionic at full transcendence),
  each entry of `psionGroupLock.spec(full)` names its `slot`; `psionGroupLock.assign` puts the first pick of each slot in it
  (asthma's VAPOURS has DEATHBLOW as `alt` for the weave slot). Impatience is OVERHAND, a `setup` on a standing target without
  stupidity (2361); anorexia EXSANGUINATE, with DEATHBLOW as its first step until the target bleeds enough; slickness is
  bloodfire by COMBUSTION (below, "Stand-ins"). The pieces are charged on the game's run line of the weave
  (`psionGroupLock.ran`, the Runewarden's pattern). `.claude/classes/psion.md`, "Group round (`sr`)" and "Kill routes (all)".
  The CLASS_GIVES row of Psion said paralysis and asthma; since wave B3 it is paralysis, asthma, impatience, weariness,
  anorexia and slickness, the last two `slow` (they need bleeding).

**Stand-ins (wave B3).** `G.STANDS_IN = { slickness = { { aff = "bloodfire", with = "haemophilia" } } }`: bloodfire makes it
"impossible to apply salves" (`kb/raw/live/affliction_show/bloodfire.txt`), the channel slickness shuts, but it is cured "once
all bleeding is clotted away" (2724), and a clot is a channel no truelock piece shuts: only haemophilia keeps it. So `G.view`
holds slickness at most at min(p(bloodfire), p(haemophilia)) (the wave B3 review, F2; every class's view). A bloodfire
landing counts as the slickness landing in the charge's streaks (`G.onAfflicted`, F6). `G.charge(key, land)`: a key that
is no affliction (a Psion's first step, `setup:impatience`) names the afflictions whose landing resets its streak (F4).
- **Monk (wave B3, 2026-12-17)**: `ataxia/monk/005_Monk_Group_Lock.lua` (`monkGroupLock`). The engine runs only with an
  ally known (`view.group.count > 0`): alone, `sr` is the class's own round (Shikudo the lock of Mystor's route, Tekura its
  kai ladder), and `srd` never asks. Tekura's spec: MIND IMPATIENCE and MIND PARALYSE (records 920, 927), no `class` (the
  Monk row is spec-blind), so allies who lack asthma, slickness or anorexia make the truelock unreachable and the kai ladder
  goes. Shikudo's spec is built each press from the form the round is in (`FORM_GIVES`, the forms' records): NERVESTRIKE,
  LIVESTRIKE, RUKU TORSO, HIRAKU, KURO, and the two MIND commands; 007 sends the first pick as a MIND round, or up to two
  strikes first in the combo. MIND IMPATIENCE has a `needs`: two afflictions stuck on the target, prone not counting (the
  maintainer's rule of 2026-11-02, in a group too by the PM's ruling of 2026-12-17). Charged on the game's run line (`monkGroupLock.ran`, `clean-up/001`). The `CLASS_GIVES.Monk`
  row stays paralysis and impatience (the PM's ruling: the player database has no specialisation); our Shikudo spec names
  the rest in `gives`. The engine runs only on the alias path (the raw run line names only `G BODY`). `.claude/classes/monk.md`, "Group truelock on the engine (`sr`)".
- **Dragon (wave B3, 2026-12-17)**: two slots a round, the rend's venom and the delayed DRAGONCURSE (records 1557, 1573).
  `dragonRoutes.groupSpec(curseReady)` lists every piece at one round's cost (so `G.PIECES` decides), impatience with a
  `needs` on the curse being ready, the blockers (weariness, stupidity, recklessness by curse or venom, voyria by venom) and
  darkshade with its buffer; `dragonRoutes.slots` puts impatience on the curse and a venom piece on the rend. A truelock
  devours. The pieces are charged on the game's run line (`dragonOffense.ran`, the Runewarden's pattern). `CLASS_GIVES`
  has a Dragon row (five pieces and weariness, two a round). `.claude/classes/dragon.md`, "The PvP round".

## A command that gives several pieces (wave B1, 2026-12-17)

A Magi MUDSLIDE at earth 1 and water 2 gives slickness, paralysis and anorexia on one cast. An entry may name `covers`,
the pieces (and the target's blocker) its command gives on this cast. `G.choose`:
1. counts the MISSING ones it covers (not held, not excluded, not resting) and sorts by the cost a piece: cost / n (three
   pieces for 2.30 s cost 0.77 s each, so the mudslide goes before a 2.20 s FREEZE for asthma alone);
2. names the cast once: a later pick whose piece an earlier pick covers is dropped (`skipped[aff]` = "given by the same
   cast as ..."), and so is a blocker the earlier cast gives;
3. hands the class `pick.covers`, every missing piece the cast gives now: the class charges each of them after a sent round.
An entry with `setup = true` is a first step toward its piece: its cost is the whole chain, its `covers` what the first
step gives now (charged), and the piece itself is not charged. An entry with no `covers` gives its own piece (n = 1): the
order of Serpent and Shaman is unchanged (their tests pass unchanged). `G.planLine(plan, view)` is the plan's text line for
a class that builds its plan from `G.view` and `G.choose` (Magi's `pickSpell` must have no side effect; `G.pick` says the
solo line).

## The pick order

1. A missing truelock piece this class gives, in the order of `G.PIECES`: **impatience, paralysis, asthma, slickness,
   anorexia** (a piece counts as held at V3 probability 0.70, `G.HELD`, the lock's own bar, `serpent/002` haveAff_tactical).
2. A universal route that is live (below).
3. The target's class blocker (weariness against FITNESS, voyria against a passive, ...).
4. The class's finisher, then its damage (the class does these).

The order is the simulation's choice: impatience first was faster than paralysis first and than "stick first" (a piece
whose cure channels are already shut). Both are kept as constants for the simulator (`G.ORDER_BY`, `G.PIECES`).

**Bounded, never silent.** The engine never holds a round. The count is charged on a SENT round only (the tier 1 review,
2026-12-17: it was charged on every build, so a held key while prone benched impatience with no curse sent): the class
calls `G.charge(aff)`, or `G.chargeIfSent(serial, aff)` with the send serial of `misc_scripts/031` (`ataxiaTemp.sendSerial`,
which a round dropped by the repeat rule or a hold does not raise), after its send. A piece sent `G.REPEAT_LIMIT` (4)
times in a row with no "tar afflicted" line adding it since its last send (it did not land: a refusal, a line we do not
read) rests `G.REST` (8 s) on that target; each rest is said, and the plan line shows "resting: ...". A target change ends
a rest. A piece that lands and is cured again never rests. The class's own fallback (Shaman's `GROUP_PRIORITY`, Serpent's
old venom chain) skips a resting piece too and says so once (the fix review, F1), and `selectVenoms` clears the engine's
venoms of a held `sr` press, so a later `zz` DSTAB cannot charge them (F3). Shaman's charge waits for the round's run
line since 2026-12-17 (`shamanOffense.groupRan`, from `clean-up/001`) and reads the text that RAN: the alias body
(`ataxiaTemp.roundSend.aliases[name].text`, which a slowed round or a TOUCH TENTACLE cuts), or the run line's command in
raw mode (F2). `G.status` reads the view and the pure pick: it charges nothing.
**A blocked send is neither a landing nor a refusal (2026-12-18).** `G.onBlocked` listens to `"tar blocked"`
(`ataxia_attackBlocked`, `ataxia/017`; the V3 README, "A blocked attack"): a landing that the block line took back is
none (`landedAt` returns to `landedPrev`, only for that give record's id), and the latest ROUND charged on that target
(one charge time and send serial, `s.at` and `s.serial`) does not count toward `REPEAT_LIMIT` for the pieces the block
stopped: the ones it took back, or, when it took nothing back (the shield beam, a miss), the ones of that round that have
not landed since their charge. A parry of blade 2 leaves blade 1's piece counted (the review of 2026-12-17, MEDIUM 4;
Serpent charges its two venoms separately). Once per charge. A rest that the blocked send started is lifted and said: `Group lock: <aff> does not rest: the last
send was blocked (<kind>), not refused.` A shield or a rebounding is the class's to strip; resting the piece behind it
was wrong. Every class on the engine gets this through `G.charge` / `G.chargeIfSent` (the census: `tools/blocked_hits_census.py`).
With no ally known the pick is the solo order, said once a target. A blocker answer that is no affliction key (a curse
word) is ignored (`G.BLOCKERS`), so the lock level reads right. A target who is not in the database has the blocker paralysis (v4.7.747).

## The group model

The maintainer, 2026-12-17: account for how many are on our target, their classes, what they do and can give.

| Input | Source today | Confidence |
|---|---|---|
| Who is in the room | `ataxia.playersHere` (GMCP Room.Players, `update_stuff/001_ataxia_Players_Update.lua`) | observation |
| In our party | `ataxia_isFriend` (`ataxia/016_Targeting_Functions.lua`): spoke in party or joined our group in the last 30 min (`party_targetting/007_Party_Friends.lua`), or on the ally list. No full party roster is read (no GMCP party member list in our code) | observation, partial |
| Same city (Mhaldorians) | `ataxiaNDB_getCitizenship(name)` against our `ct` caption (`ataxia.channels.ct`, as `ataxia_mindnetTellParty` reads it) | stored guess |
| Class | `ataxiaNDB_getClass(name)` | stored guess (no specialisation) |
| On our target, giving what | a party call naming our target, by its caller (`G.observe`), for `G.SEEN_FOR` (6 s): "T hit with X.", "Afflicted T: X.", the colon list | observation of a landing |
| What an ally's tracker holds | the bracket list "T - [a] [b] - 42%HP." (`kb/raw/live/party-calls-bracket_2026-11-19.txt`): kept as a REPORT (`ally.reported`), never as landing | report of the target's state |
| Hitting our target by attack lines | NOT BUILT (above) | - |

`G.roster(target)` builds the allies (party friend or same city, present), each with class, role (`G.CLASS_GIVES`:
affliction-heavy 3+ pieces, mixed 2, damage-heavy 0-1, unknown) and what each called. `G.kind` names the group by
its most common role. It is recomputed at every press, so an ally who arrives, leaves, switches target or dies changes
the next pick. `lua ataxiaGroupLock.status()` prints it.

**Three adaptive rules, built and OFF.** `G.LANDING_LAST` (a piece an ally is landing now goes last), `G.USE_COVER` (a
piece the allies' classes can give goes after one they cannot) and `G.PREFER_DAMAGE` (damage when the group lands every
missing piece, or the group is damage-heavy and we give fewer than three). In the simulation none made the truelock faster,
and together they made it slower in mixed groups. They stay off until a log or a better model says otherwise; this is a push
back on the maintainer's "do not duplicate a piece the group is already landing" with the numbers below.

## Unreachable truelock (`G.UNREACHABLE_DAMAGE`, ON; the PM's decision, 2026-12-17)

The maintainer's rule is "truelock first, damage second". When the truelock cannot form, chasing pieces only delays the kill.
So, with ALLIES KNOWN (the roster has one or more), a missing truelock piece with NO known giver makes the truelock
unreachable: `plan.unreachable` names the pieces, `plan.prefer` is "damage", and `G.sayUnreachable` says it once a target
("Group lock: the truelock is unreachable: no giver known for impatience ...: <what the class does> until a giver is
known."; the spec's `onDamage` names it: Magi "its finisher, then its damage round", Shaman "its own curse order
(GROUP_PRIORITY)", Serpent "the old venom chain"). "Once" is once a fight: `G.forgetSaid` on a target change (the
"changed target" event) and on our target's death (trigger 401). A giver (`G.giverOf`) is:
- "ours": our spec's pieces, the spec's `gives` list (what the class gives outside the spec: Serpent's IMPULSE gives
  impatience), or our class's own CLASS_GIVES row (the tier 1 review, state F1: without it Serpent's `sr` read "unreachable:
  impatience" beside Runewarden + Infernal and switched the engine off);
- "seen": an ally who called it landing on this target, at ANY time since the target was set (`ally.gave`; state F4:
  the 6 s SEEN_FOR window made the line flap);
- "class <Name>": an ally whose class gives it by CLASS_GIVES (the player database's class, a STORED GUESS).
When a giver is known again (an ally arrives, a call shows it landing) or the piece lands, the picks come back by
themselves. With NO ally known the rule does nothing: the solo order stays. It is its own switch: PREFER_DAMAGE stays off.
Only the truelock pieces count, not the class blocker.

What a class does with "damage": Magi `sr` runs its finisher, then its damage round; Serpent's `engineVenom` returns nil
and the old venom chain decides; Shaman's `groupEngineCurses` returns nil and `GROUP_PRIORITY` decides (wave B1, the PM:
for a Shaman the unreachable piece is slickness, which no Shaman curse gives; since wave B2 our own COAGULATION gives it
when aspar is bound and the target bleeds, so it is unreachable only without those). Pariah is not on the engine in the live
code; the simulator's Pariah seat is.

**The simulation** (MODEL, UNCHECKED; `C:/Python314/python -B tools/sim/group/group_sim.py --seeds 100 --ours Magi --ours
Serpent --ours Shaman --ours Pariah --policy fixed --policy engine --policy group --rule UNREACHABLE_DAMAGE=off`, then
`=on`). The rule needs the roster, so it acts only in the GROUP policy (the live path always reads the roster); with the
other three group rules off, GROUP equals ENGINE when the rule is off. Truelock share and median s / kill median s:

Since wave B2 the Blademaster ally gives its strikes' pieces (the CLASS_GIVES row, below), so the three Blademaster + Monk
rows are superseded: there every piece now has a giver, and the rule changes nothing (re-run 2026-12-17, the same
command with `--group dmg2`: Magi 0% / 12.4 s FIXED, 76% 6.4 s / 13.8 s GROUP; Shaman 76% 7.9 s / 13.2 s, 76% 8.5 s /
13.2 s; Pariah 0% / 10.7 s, 57% 10.4 s / 12.4 s; rule off and on alike).

| Ours | Allies | FIXED | GROUP, rule off | GROUP, rule ON |
|---|---|---|---|---|
| Magi | Infernal + Psion (no impatience) | 0% / 15.4 s | 0% / 21.7 s | 0% / **15.4 s** (superseded by wave B3: the Psion row gives impatience by OVERHAND, so the truelock is reachable; re-run 2026-12-17 with `--group mixed2`: FIXED 80% 7.0 s / kill 13.0 s, GROUP 80% 4.2 s / 11.5 s, rule off and on alike) |
| Magi | Blademaster + Monk | 0% / 10.4 s | 0% / 15.7 s | 0% / 15.7 s (the Monk gives impatience by CLASS_GIVES: reachable) |
| Shaman | Blademaster + Monk (no slickness) | 0% / 15.4 s | 0% / 14.2 s | 0% / **9.8 s** (wave B2 re-run, the same: the seat has no bleeding, so its spec says `cannot` slickness, as the live spec does on a target that does not bleed) |
| Pariah | Blademaster + Monk | 0% / 8.2 s | 0% / 13.2 s | 0% / 13.2 s (since the class fix: Pariah's own CLASS_GIVES row gives slickness and anorexia by VIRULENCE, so nothing is unreachable; the first run, without it, gave 8.2 s) |
| every class | Serpent; Apostate + Shaman; three affliction; four mixed; four damage | - | - | the same as rule off, cell for cell (every truelock gain kept) |
| Serpent | every group | - | - | the same as rule off (the live spec, with `gives` impatience) |

Kept ON: it restores the kill time where no giver is known (Magi with Infernal + Psion, Shaman with Blademaster + Monk)
and changes no cell of an affliction group. Run again after the tier 1 review's fixes (the live Serpent spec read from
`serpent/002`, `gives`, the class row): the table above is that run. It does NOT restore Magi with Blademaster + Monk: the Monk is a known
impatience giver by its class, though in the model he lands none (0% truelock). That is the narrow rule as decided; a
"giver that never lands" test is not built. Tests: `src_new/tests/test_magi_group_lock_2026_12_17.lua`, the
UNREACHABLE_DAMAGE block (each broken back).

## Universal kill routes

`G.UNIVERSAL` holds the routes of `kb/afflictions/locks.md`, "Universal kill routes" (the facts and grades live there).
A class offers a route when it gives the key (by its own ability, or an envenomed handaxe when `spec.handaxe` and it has
no own source) and lists its buffer pieces in `spec.universal`. **Darkshade** is live outdoors (`gmcp.Room.Info.details`
has no "indoors"; an unread room is not outdoors), or with a lightwall in the room (`view.lightwall`, `ataxia.lightwall`;
since 2026-12-17: the wall runs it indoors too), when darkshade is held or the target holds two ginseng buffer pieces
(allies stacking ginseng): then we add darkshade or the missing buffer piece, after the missing truelock pieces.
**Voyria** is offered and never picked until a sip blocker is known. Serpent offers darkshade, addiction, nausea and
scytherus; Shaman offers addiction, nausea and haemophilia (no darkshade: a handaxe gap, a live check). A handaxe pick's
command is `throw handaxe at <target>` with the venom named beside it (no class sets `spec.handaxe` yet: live check 297).
A darkshade pick records day or night (`ataxia.time.daynight`, IRE.Time, `misc_scripts/030`) and the darkshade clock's
kill time (`ataxia/023`: 22 s with a wall, 60 s by day; the table's `killSeconds` is gone) in its reason; whether
darkshade hurts at night is live check 296, so night does not gate it.

## The simulation (MODEL, UNCHECKED)

`C:/Python314/python -B tools/sim/group/group_sim.py --seeds 100 --policy damage --policy fixed --policy engine`, and
`... --policy group --rule LANDING_LAST=on --rule USE_COVER=on --rule PREFER_DAMAGE=on`. Each cell pools five victims
(monk, runewarden, alchemist, depthswalker, priest; theorycraft's victim with `pariah_sim.victim_model`'s class cures).
The priest's blocker (voyria) is given by no seat, so 80% is the ceiling. Our seat runs FIXED (our `sr` order today;
for Pariah and Magi that is damage only, because their group rounds give no truelock piece, not an "old order" of pieces),
ENGINE (the real `ataxiaGroupLock.choose`) or GROUP (the engine with the group model). Allies read the true board; our
tracker sees an ally's piece with chance 0.6 (`seen`). Numbers: `tools/sim/group/params.json` with tags.

Truelock share and median seconds (2026-12-17 run, engine as shipped):

| Ours | Allies | FIXED | ENGINE |
|---|---|---|---|
| Pariah | Serpent / Infernal+Psion / 4 mixed | 0% / 0% / 0% | 80% 9.8 s / 80% 6.9 s / 80% 5.0 s |
| Magi (wave B1: the real piece table) | Apostate+Shaman / Serpent+Apostate+Shaman / 4 damage | 80% 8.3 s / 80% 4.3 s / 27% 7.2 s | 80% 5.0 s / 80% 3.2 s / 68% 6.1 s |
| Serpent | Serpent / Infernal+Psion / 4 mixed | 80% 9.8 s / 76% 9.8 s / 78% 6.5 s | 100% 7.0 s / 100% 7.0 s / 90% 3.2 s (since the tier 1 review: the LIVE `serpent.GROUP_SPEC`, read from `serpent/002` by `group_sim.py` `live_spec`, with its voyria against the priest's blocker; the IMPULSE's impatience is one slot while missing, outside the spec, `group.lua`) |
| Shaman | Serpent / Apostate+Shaman / 4 damage | 80% 10.9 s / 80% 5.6 s / 69% 5.4 s | 80% 10.7 s / 80% 5.1 s / 72% 5.4 s |
| Apostate | Serpent / Infernal+Psion / 2 damage | 80% 6.9 s / 80% 5.1 s / 51% 12.5 s | 80% 5.6 s / 80% 4.4 s / 37% 12.5 s |
| Bard | Apostate+Shaman / 4 damage | 80% 5.0 s / 56% 7.5 s | 80% 2.9 s / 78% 5.0 s (wave B1, `per 2`: the upper bound; `--bard-per 1`: 80% 5.0 s / 64% 7.5 s) |

Where the engine lost (before wave B2): Apostate with two damage allies (37% against 51%), Serpent with two damage allies
(19% against 27%). **Re-run after wave B2** (the Blademaster's CLASS_GIVES row now gives paralysis, asthma, slickness,
anorexia and weariness at 1.50 s, its impatience `slow`: the ally model leaves it out), the groups with a Blademaster ally
(`--group dmg2 --group mixed4 --group dmg4`, 100 seeds), FIXED / ENGINE truelock share and median s: Apostate 2 damage 80% 6.3 /
80% 5.9, Serpent 2 damage 80% 7.4 / 98% 7.4, Serpent 4 mixed 80% 5.9 / 96% 3.5, Magi 4 damage 70% 6.1 / 80% 3.6, Shaman
4 damage 80% 3.6 / 80% 3.6, Bard 4 damage 80% 3.6 / 80% 1.9, Pariah 4 mixed 14% 6.5 / 80% 3.5. The engine no longer loses
a cell. The cells of the table above with a Blademaster ally (2 damage, 4 mixed, 4 damage) are the run before wave B2. The
group names `dmg2` and `dmg4` (`group_sim.py` GROUPS) now hold an affliction seat: an open question for the PM.
Our Blademaster seat's own table: `.claude/classes/blademaster.md`, "Strategy 5".
**Wave B3** tried a six-piece `CLASS_GIVES.Monk` row (it made the `dmg2` and `dmg4` cells of the other classes the same or
faster in the model). The review ruled it out: the player database holds no specialisation, so a Tekura ally would be
credited with asthma, slickness, anorexia and weariness it cannot give. The row stays paralysis and impatience, and the
cells above stand. Our Monk seats: `.claude/classes/monk.md`, "Group truelock on the engine (`sr`)".
The group rules ON: Apostate with Infernal+Psion 7.4 s (ENGINE 4.4 s), Serpent with Infernal+Psion 6.0 s (5.1 s); only
Serpent with two damage allies gained (61% against 19%).

**Kill times are set by MODEL numbers** (the table's header says so too). A truelock kills 6 s later (`truelock_kill`), damage is 700 an action
(`damage_hit`): with those, pure damage kills a damage-heavy group's target sooner than the lock (Pariah with two damage
allies: 8.2 s against 13.2 s). At `--set damage_hit=350` the lock catches up (Serpent with 4 mixed: 9.2 s against 12.6 s).
So the lock-or-damage choice is not decided by this model; that is why `G.PREFER_DAMAGE` is off.

What the model leaves out: shields and rebounding, the Pariah trace graph and plagues, the Apostate manaleech step,
Serpent's impulse conditions (an impulse is one of its two slots), allies' trackers (they see the true board), our
artefacts (every seat at BASE), and any universal route (outdoors is off).

In CI: `tools/test_group_sim.py` (row `groupsim-test`): a 2-seed smoke run, the KILL note, and every parameter of
`params.json` registered in `tools/sim/sources.json` (`group_sim.*`, stamped).

## Tests (each broken back on 2026-12-17)

`src_new/tests/test_group_lock_engine.lua` (38) and five in `test_serpent_spar_fixes.lua`. Each rule was reverted and a
test failed. First build: the order, needHeld, the blocker never twice, outdoors, the handaxe skill, voyria never live,
same city, the seen window, say once, the 0.70 bar, landing last, 426's observe, the Shaman engine call, the Shaman mode
guard, the Serpent engine call, the Serpent slike gate. The tier 1 review fixes (22 reverts, each caught): a charge on a
build (engine, Shaman, Serpent), the send serial, a status that charges, the Shaman and Serpent charge after a send, the
landing gate (LANDING_LAST off), the bracket report, matches[2] and [3] swapped, the Shaman jinx alias, the blocker
filter, the rest's target, each rest said, the handaxe command, day or night, "resting" in the plan line, the rules'
defaults, USE_COVER and PREFER_DAMAGE on, the bar from both sides, the sim's KILL note. The fix review (5 reverts, each
caught): the Shaman fallback and the Serpent chain skip a resting piece, `selectVenoms` clears the engine's venoms, an
old session table, the charge from the delivered alias text. Party calls run through the REAL 426 patterns on captured rows: Mystor
(`kb/raw/logs/ours/2026-11-11_101431_Mizik.log:76`) and Titonus (`kb/raw/live/party-calls-bracket_2026-11-19.txt`).
Blocked sends (2026-12-18, `test_blocked_hits_2026_12_18.lua`, each broken back): four sends each answered by the shield
beam rest nothing; the fourth send blocked lifts its rest; a landing a rebound took back is none; a parry of blade 2
uncounts only blade 2's piece.

## Open

- The live checks of this engine: `docs/live-checks.md` rows 293-298.
- Third-person attack lines by name (who is hitting our target), and a party roster from the game.
- Whether the group rules help in a real group: needs a group fight log with party calls.
