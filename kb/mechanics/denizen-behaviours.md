---
topic: denizen-behaviours
confidence: CAPTURED (OURS); the enrage, healing and resistance numbers are MEASURED (OURS, the wade records of 2026-12-21 to 23)
sources:
  - "%LOCALAPPDATA%/LEVI/wades-raw/Leviticus Dom Profile/ (the records of 2026-12-21 and 2026-12-22; the maintainer's machine, not in git)"
code:
  - src_new/scripts/levi_ataxia/levi/ataxia/basher/001_Bashing_Functions.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/031_Room_Window.lua
last_verified: 2026-12-23
---

# What CONSIDER says a denizen can do

CONSIDER lists the behaviours of a denizen as sentences (Changes 467, 2026-12-18), then its resistances with their numbers. LEVI asks once for each kind and
keeps the answer in `ataxiaBasher.denizenResist[<kind>]`. The Room window shows it beside the denizen (v4.7.824).

| Sentence | Times in our four records | Kept as | The word in the Room window | Used in a decision |
|---|---|---|---|---|
| "It will track foes who flee." | 40 | `tracks` | chases | the pull and the hit and run: [denizen-chase.md](denizen-chase.md) |
| "It will enrage at low health." | 28 | `enrages` | enrages | no: see the last section |
| "It will reset to you." | 26 | not kept: its meaning is not known | - | no |
| "It can fly." (17 of 113 kinds; under the affix Airborne it is said of every denizen, so LEVI does not keep it then, v4.7.830) | 25 | `flyer` | flies | not yet (a flight does not shake it off, INFERRED) |
| "It cannot be dealt a critical strike." | 6 | `nocrit` | no crits | not yet |
| "It is hardened against critical strikes." | 6 | `hardcrit` | hard to crit | not yet |
| "It will block those who attempt to flee." | 6 | `blocks` | blocks the door | listed in `mnem swarm chases`; its refusal of our step out queues the jump at once (v4.7.836, `denizen-chase.md`) |
| "It will heal its wounds in the heat of battle." | 1 | `heals` | heals itself | no: see the last section |

A CONSIDER without a sentence proves nothing: the flags are only set, never cleared. Not every glass or skill shows them.

## "Low health" is about 30% (OURS)

"<Name> grows visibly enraged and begins to fight with increased desperation." In 100 such lines the target stood at 25 to 29% in 31, at 10 to 24% in 36, under 10% in 15: a hit
jumps past the line. The other 18, above 30%, were another denizen of the room and not our target. So the line is close to 30%. How much harder it hits after
it is measured below. In our death of 2026-12-22 16:42 two Stormshapers, one of them enraged, took 84% of our health in 3.2 s.

## What a decision would gain (OURS, 2026-12-21 to 23)

- **Enraged.** 99 of 100 enrage lines were followed by the kill: after 1.3 s (median), 3.0 s (75 of 100), 9.3 s (90 of 100). Damage to us was 550 a second in the 6 s before
  (median 394) and 720 after it (median 495; the 47 cases that lasted 1.5 s or more): **about 30% more**. The slow ones (9 to 50 s: corrupted priest, buckawn royal guard, Seasone,
  armoured stormshaper, nascent vampire) were hit and runs or escapes. In about 5 h we left a target at 20% health or less some 6 times.
- **Heals itself.** All healing that we saw in a fight: 461% of one denizen's health over about 1,200 denizens. Corrupted priest 116% over 20, haskrovska vine 87% over 11,
  vampire guard of Cor Triphyn 57% over 21.
- **Resistances.** Of 361 stored kinds 87 resist cutting and 79 blunt, nearly always both at the same size. Cutting alone: Arcadian archer, armoured exemplar, fire wyrm (33%), ideryc
  demon. Blunt alone: greater water elemental. Magical 45, psychic 45, fire 31, cold 29, poison 24, electricity 23, asphyxiation 22. A Runewarden's damage is mostly cutting (slice) and blunt (smash), so there is
  nothing to choose between.

**So LEVI does not decide by `enrages`, `heals` or a resistance:** the target is dead before it matters. `nocrit`, `tracks` and `blocks` are used or shown already. The sentences are asked
again for each kind (v4.7.822); on 2026-12-23 5 of the 361 kinds had the new form.
