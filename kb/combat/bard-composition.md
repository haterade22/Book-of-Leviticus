---
topic: bard-composition-refrains-and-finales
confidence: SOURCE (the game's own ABADMIN records), except where a line says otherwise
sources:
  - kb/raw/abadmin/composition_paean_3170@2026-12-16.txt (and bhajan 3174, nomos 3175, gusheh 3176, ode 3182, ghazal 3183, elegy 3184, prosodion 3186, all @2026-12-16)
  - kb/raw/abadmin/composition_refrain_3172.txt
  - kb/raw/abadmin/composition_finale_3189.txt
  - kb/raw/abadmin/composition_crescendo_3188.txt
  - kb/raw/abadmin/composition_performance_3168.txt
code:
  - src_new/scripts/levi_ataxia/levi/levi_scripts/bard/001_LeviBard.lua
  - src_new/scripts/levi_ataxia/levi/levi_scripts/bard/002_Bard_Group.lua
  - src_new/triggers/levi_ataxia/for_levi/leviticus/composition/
last_verified: 2026-12-16
---

# Bard Composition: what each song does as a refrain and as a finale

The game re-captured on 2026-12-16 (`kb/raw/abadmin/README.md`) has each song's own record state its refrain
and its finale. Before that, only the REFRAIN record (3172) listed the refrains, without prosodion, and only the
FINALE record (3189) listed the finales. The finale texts of the song records are the same as those of 3189.
How our Bard plays: `.claude/classes/bard.md`.

## The three ways a song works

- **The song itself** (`COMPOSE <song> [movement]`, PERFORMANCE 3168): it strikes every enemy in the room
  periodically while the performance lasts. Each song costs 2.50 s of equilibrium (BASE, the records).
- **As a refrain** (REFRAIN 3172): a song sung with a bladedance move (`BLADE <move> <target> [<limb>] <song>`).
  "The refrain hits before the bladedance attack."
- **As a finale** (FINALE 3189, `FINALE <target>`, 2.00 s of equilibrium BASE): needs five stacks of crescendo on the
  target and ENDS the performance. Its effect is the one of the song being PERFORMED (the song of `COMPOSE`), not of
  a refrain. Crescendo gains a stack each time a passive song hits someone who has it (CRESCENDO 3188).

## Each song

| Song (id) | The song, passively | When refrained (SOURCE) | Finale (SOURCE) |
|---|---|---|---|
| Paean (3170) | all enemies bleed: a small amount or 20% of their current bleeding, whichever is higher | gives paralysis | gives reeling for 20 seconds: ALL bladedance attacks are performed from the back position until it fades |
| Bhajan (3174) | gives fear | gives dizziness | stupidity and epilepsy; if they have head trauma, they lose focus balance "for a significant period of time" |
| Nomos (3175) | destroys a single reflection, else halves the reflections | breaks shield and prismatic if either is present; if neither, breaks any aura of rebounding | mangles a leg already broken to level two, the left before the right |
| Gusheh (3176) | stuns for a short time | gives addiction | mangles an arm already broken to level two, the left before the right |
| Ode (3182) | unable to SAY for a short time, longer if asthmatic (telepathy is not touched) | gives asthma | unable to communicate by any means for five minutes |
| Ghazal (3183) | lovestruck: every enemy check has a chance to fail outright | gives slickness | love-wrought madness for 30 seconds: they cannot perceive their own state (like recklessness) and all physical damage is unblockable |
| Elegy (3184) | celerity set one below maximum; a lethargic hearer's celerity is maxed out | gives lethargy | removes any blessing of the stars and any starburst tattoos |
| Prosodion (3186) | some damage to all enemies | gives sensitivity | transfixes the hearer with the Accentato: earworm is incurable for 20 seconds |

Notes:

- **Nomos.** The REFRAIN record (3172) says "Breaks shield and lyre if either are present"; the NOMOS record says
  "shield and prismatic". Whether "lyre" there means the prismatic barrier is UNVERIFIED (`.claude/classes/bard.md`,
  `lyre_risk`). Both cases were seen against us, a shield (`kb/raw/logs/2026-12-16_sprucebruce_apostate-vs-bard_loss_1cmdikIP.txt`:95)
  and the aura when no shield was up (`..._EP_u7Wfg.txt`:671). The NOMOS text of 2026-11-13 named denizens only;
  the record of 2026-12-16 has no such limit (`kb/CONFLICTS.md`, Resolved, "was #108").
- **Prosodion.** With the hearer's deafness up, the refrain only strips deafness (Salisa's logs, `..._1cmdikIP.txt`:763-764,
  `..._EP_u7Wfg.txt`:692-693). The record does not say so; it is the deafness rule, not the song's (CORROBORATED in
  two logs, ANOTHER PLAYER). Was `kb/CONFLICTS.md` #109.
- **"Head trauma"** (Bhajan's finale): which head state counts is UNVERIFIED (`kb/afflictions/` has no affliction of
  that name; a damaged head, `damagedhead`, is the likely reading).
- **"Level two broken"** (Nomos and Gusheh finales): read as state 2 of a limb, "mutilated and broken", which our
  tracker calls `damaged<limb>`; the finale makes it `mangled<limb>` (`kb/afflictions/limb-damage.md`, the state
  table and "How this maps to our code"). INFERRED, not seen in a log.

## Our code

- `bard.REFRAIN_AFFS` (`001_LeviBard.lua`:91) matches every "When refrained" line: paean paralysis, ode asthma,
  ghazal slickness, elegy lethargy, prosodion sensitivity, bhajan dizziness, gusheh addiction. Nomos gives none and is
  sent as `bard._refrainOverride` against rebounding alone, and with punctuate against a shield (`001_LeviBard.lua`,
  `002_Bard_Group.lua` `decide`). Test: `src_new/tests/test_bard_refrain_records_2026_12_16.lua` reads the records.
- The trigger of the nomos and rapier aura lines (`composition/008_Nomos_-_Shield_or_Rebounding.lua`) erased the
  SHIELD instead of the aura whenever we believed a shield. Fixed on 2026-12-16: both lines erase rebounding, and the
  nomos line also the shield, since nomos takes the aura only when no shield or prismatic is up.
- No PvP round of ours composes a song: the finale (`;finale <target>` when `bladefinale`, sent after a `;`, so off balance and
  never landing: `.claude/classes/bard.md`, "The `;` fault and the right sequencing"; set at crescendo 5 by
  `blade_dance/012_Crescendo_5.lua`) has the effect of whatever song the player composed by hand. Only the basher
  composes (`ataxia.bardStuff.bashCompose`, default `paean prelude scherzo sonata maqam`).
- The finales are NOT built into the offence. What they could do: `.claude/classes/bard.md`, "Finales that could
  kill or lock".
