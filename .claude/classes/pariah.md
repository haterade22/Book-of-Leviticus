# Pariah

## Metadata
- **Type**: Base Class
- **Combat Style**: Affliction, with instant kills: SCOURGE, voyria inside LATENCY, and (outdoors) darkshade
- **Difficulty**: Hard
- **Kill afflictions**: voyria (cured by SIP IMMUNITY: LATENCY blocks immunity for 13 s; incurable from the second
  ACCELERATE, the maintainer's word of 2026-12-17), SCOURGE's four (thinned blood, haemophilia, pyramides, 200
  bleeding), and darkshade held outdoors (about 60 s by day, 22 s with a lightwall: ANOTHER PLAYER, 2026-12-17; it was the maintainer's "I think 26 seconds"). Corrected 2026-12-16: this said voyria
  "blocks immunity elixir sip".

## Skills
```
Memorium:   blood logographs traced from a bloodied knife, chained into an epitaph (TRACE, EPITAPH, BLOOD, CRUX)
Pestilence: swarms that carry plagues (SWARM STING/BURROW/LATENCY/SCOURGE/INFEST/EXTRACT, VIRULENCE)
Charnel:    the crypt, sand (ACCURSED ETERNITY), traps; no kill route in a fight (see "Kill routes (all)")
```
The game facts below (lines, clocks, the three logged fights, grades) live in `kb/combat/pariah.md`; the records in
`kb/raw/abadmin/memorium_*`, `pestilence_*`, `charnel_*`. Corrected 2026-12-16: the "Kill Routes", "Offensive
Abilities" (MEMORY, FORGET, IMPLANT, DRAIN, DEATHAURA) and "Fighting Against This Class" sections written before then
named abilities that no Pariah record has. They are replaced by the sections below.

## Shields, from the game's records (2026-11-13)
`kb/classes/shield.md`: FISSURE 2863 breaks a shield and says it bypasses one. VIRULENCE 2883, LATENCY 2891,
BURROW 2886, STING 2887 and INFEST 2888 also say they bypass a shield; most other Memorium, Pestilence and Charnel
records say a shield blocks them. The shield rung (`pariah/001_Pariah_Logic.lua`:390-398, since phase 2) traces
FISSURE and stings on an exposure (STING bypasses); it sends no LATENCY into a shield, because the SERPENT after it would
be blocked. No log we hold shows a Pariah attack into a shield: a spar should keep the lines.
63 of the 81 Pariah records say `Requires arms: 1` (`abadmin-vs-wiki.md`, "The `Requires arms` field"): the
attacker needs at least one unbroken arm (the user, 2026-11-13). So two broken arms stop most Pariah attacks: every
Memorium record (TRACE, CRUX, BLOOD) and the swarm commands STING, BURROW, INFEST, SCOURGE and LATENCY.
VIRULENCE 2883 states `Requires arms: 0` with Pre checks, so its 0 is a statement, and it bypasses a shield.
Since v4.7.500, with both of OUR arms out (`ataxia_selfArmsOut`, `self_limb_tracking/002`:183: broken, damaged or
mangled on each side), `pariah.dispatch` (`pariah/001`:599) sends `virulence <target>` as the only attack (after
combatQueue's prefix, each its own queue entry) when `pariah.canVirulence()` holds and `pariah.state.virulenceTimer`
(the 10 s delay, trigger `plague_swarm_related/009`) is clear. Otherwise it sends nothing and says why, at most once in
3 s (`pariah.armsOutEcho`, :463). One arm out changes nothing.
Test: `test_pariah_arms.lua`. The VIRULENCE record names pairs of plagues (Pyramides + Flushings = Healthleech, and
five more), while `canVirulence` asks for 3 of rebbies, sandfever, flushings and pyramides: a stricter gate, unchanged.


## Kill routes (all)

The maintainer, 2026-12-17: "Each class should have as many kill routes as they can ... I would've done all routes that
lead to a guaranteed kill (the kill factor)". Searched: the Memorium, Pestilence and Charnel records
(`kb/raw/abadmin/memorium_*`, `pestilence_*`, `charnel_*`), the classleads of the three skills (`tools/kb_classleads.py
sql`; 133, 172, 180, 190, 246, 419, 424, 425, 427, 435, 436, 455, 456, 495) and those that name Pariah (158, 174, 189,
260, 322, 329), the Changes board (`tools/news_watch.py find` Pariah, Scourge, Voyria, Haemophilia, Virulence, Latency,
Transpose, Wrack, Sacrifice, Pestilence, Memorium, Charnel), the wiki page (`kb/classes/pariah.md`) and the logs in
`kb/combat/pariah.md`.

| Route | Kill condition | Pieces | Counters | Source | Status |
|---|---|---|---|---|---|
| SCOURGE | thinned blood, haemophilia, pyramides and 200 bleeding at once, no shield | sting pyramides, BEAR twice, SCORPION last | haemophilia or thinned blood eaten (ginseng), clotting, a shield | AB 2894; the logged kill (Reyl, 4c) | built (solo and group) |
| Voyria inside LATENCY | voyria, LATENCY's 13 s without immunity, two ACCELERATEs (then incurable) | BURROW, three plagues, a chain of three, LATENCY, SCORPION, SERPENT, ACCELERATE x2 | a passive, tree or SHRUGGING in the two moments before the second ACCELERATE; a shield; plagues cured | AB 2861, 2891, 2873; Talo's two kills; MAINTAINER (incurable, about 12 s) | built (solo and group) |
| Darkshade, the "ginseng stack" | darkshade held about 60 s while the victim is outdoors by day, 22 s beside a lightwall (ANOTHER PLAYER, 2026-12-17) | flushings + rebbies, VIRULENCE; a ginseng buffer (thinned blood, haemophilia, addiction, flushings) | a ginseng eat that takes it; indoors with no wall; night (not known) | ANOTHER PLAYER (60 s / 22 s; it was MAINTAINER 26 s, "ginseng stack"; `kb/afflictions/locks.md`); the record "Stay outside too long and you will surely die"; `kb/CONFLICTS.md` #114 | simulated (fork `darkshade`); not a rung of the round: it lost to ADAPT on every row, outdoors too (below) |
| SCOURGE behind a ginseng buffer | as SCOURGE | as SCOURGE, with SCARAB and flushings first | as SCOURGE | AB 2882 (flushings bleeds on each ginseng eat); classleads 322 ("pariah haemo>scourge"), 435 | simulated (fork `ginseng`); a way to SCOURGE, not a route of its own; slower than ADAPT on every row |
| Truelock, then a finisher | the truelock (our label), then SCOURGE or voyria | VIRULENCE pairs (slickness, anorexia), JACKAL, SKEIN or sandfever, SERPENT, the class blocker | SIP IMMUNITY is not locked; a passive; a class cure we cannot block | VIRULENCE "was always intended as the lock threat" (`kb/raw/announcements/old_classleads_2021.txt`:714) | built: the group round (`sr`) |
| Deathsickness (BESTOW) | a channel, sped up by the target's plagues, passes our deathsickness to him: a true kill | a lock, deathsickness on us | escape during the channel | classleads #419, APPROVED, not in the game | planned (see "Coming") |
| Damage | health to zero | WRACK (more for each plague), stings (463 to 774 in the logs), SACRIFICE | healing; WRACK is dodgeable without a plague | AB 2856, 2887, 2890; classleads 76, 161 | not a guaranteed kill: the group round's last rung |
| Bleeding out | the bleed ticks alone | BEAR on a haemophiliac | SCOURGE fires at 200 first | AB 2870 | not a route: SCOURGE comes first |
| CRUSH trap | the crypt walls close in about 10 s | an intruder in our crypt's trap room | leaving the room | AB 2905 | not a fight route (our crypt only) |
| SUBVERSION | none of its own: it lends one of the victim's class abilities | a full jar of fresh blood, a crypt ritual | - | AB 3097 | not a route: which ability it lends is random per class and not recorded |
| Behead / prone | - | - | - | classleads #419: "Pariah is unable to prone their opponent" | not a route |

**The kill factor.** The rounds read it each moment: `pariah.killFactor` (`pariah/001`:327) and `P.killFactor`
(`tools/sim/pariah.lua`) count the moments from the board to each kill condition (a moment is one equilibrium command and
one trace; voyria adds its two ACCELERATEs and its death, 10 s at the logged 1.73 s a trace; darkshade, outdoors only, its
26 s). The decision row of the solo round names both counts ("kill factor: SCOURGE n, voyria m moments"). A fork that
PICKS its route by this count alone (`--fork kf`) always found SCOURGE closer, so it played exactly as the phase 1b ladder
did, and lost to ADAPT when SCOURGE waits a balance (tables below). The round therefore picks by the ladder of ADAPT and
writes the kill factor beside it; a count that also weighs the victim's cures is open work.

## Kill routes (forks)

Timings: BASE is the record's, OURS is BASE x our equilibrium factor 0.85 (the Aldar Diadem; it does not touch
balance: `kb/mechanics/balance-and-queueing.md`, "Our speed factors"). Traces cost BALANCE, so our trace is BASE
until our balance is measured. ANOTHER PLAYER is Talo and Reyl (`kb/combat/pariah.md`). Grades: kb/README.md rule 2.

**The engine of every fork (one moment).** Each moment is one equilibrium command, then one trace. The trace needs
balance and equilibrium (every logograph record's `Pre checks`). A trace that EXPOSES the blood's owner makes the next
higher-sorcery command cost no equilibrium, so a sting can ride it. Which trace exposes (`kb/combat/pariah.md`,
"Exposure"):
- On sand (ACCURSED ETERNITY, desert): every trace of a chain, the first included (classlead 2024; Talo's logs).
- Off sand: from the second link of a chain on (Reyl's log). Another reading of the classlead is "every second trace":
  `kb/CONFLICTS.md` #113, live check 263.
- SCORPION never exposes (changes 2024; 0 of 4 logged).
- Without an exposure a sting costs 2.55 s of equilibrium (OURS) and holds the next trace for it.
- VIRULENCE costs 3.00 s of equilibrium (AB 2883) and rides no exposure (classlead 456: "not being an expose-able higher
  sorcery"); that it also spends balance is UNVERIFIED.
- BLASPHEMY (AB 3256) does a trace and a pestilence command in one command; whether we know it: live check 302.

Other clocks:
- Trace to trace: median 1.73 s, p90 2.78 (ANOTHER PLAYER, n=79).
- A trace with no chain: 2.20 s balance (BASE).
- The chain breaks after 6 s (classlead 2024).
- ETERNITY: 2.50 s of equilibrium (BASE), 2.13 s (OURS); blocked by a shield (AB 2914). The sand lasts 3 minutes, 4 with
  the artefact (classleads 79, 2021; `kb/combat/pariah.md`).

**Logograph graph** (SOURCE: the game's EPITAPH flow list, captured live 2026-12-17, `kb/raw/live/other/epitaph.txt`; it
matches `tools/sim/pariah.lua` `P.GRAPH` and `pariah/001` `GRAPH` exactly): serpent->nest/scales/skein, bear->jackal/scarab,
nest->bear/skein, scales->bear, skein->scarab/sun, scarab->jackal, jackal->serpent, sun->serpent, scorpion->serpent,
fissure->none; scorpion after three links (AB 2872). `007_Pariah_things.lua` `pariah.canGraph` has the eight rows and no
SCORPION row; nothing calls it. The logged loop is bear, jackal, serpent, scales, bear.

| Logograph (AB) | Gives | Cure channel | Note |
|---|---|---|---|
| bear | haemophilia + bleeding (50; to 205+ on a haemophiliac) | ginseng (random within the herb) | SCOURGE's haemophilia and bleeding |
| jackal | asthma | kelp; FITNESS (asthma only, blocked by weariness) | |
| serpent | paralysis; + voyria right after scorpion | bloodroot; tree blocked | pyramides is cured only after paralysis (AB 2880) |
| scales / nest | clumsiness / weariness | kelp | nest: the FITNESS blocker |
| skein / sun / scarab | impatience / epilepsy / addiction | goldenseal / goldenseal, focus / ginseng | skein shuts focus; scarab stacks ginseng |
| scorpion | thinned blood (scytherus) | ginseng | 4th link or later (AB 2872); no heartbeat; no exposure |
| fissure | strips a shield | - | does not break the chain (AB 2863) |
| plague by STING | pyramides, flushings, rebbies, sandfever, mycalium | bloodroot, ginseng, kelp, goldenseal, goldenseal | sandfever also shuts focus (AB 2885) |
| VIRULENCE (pairs) | slickness (pyramides+rebbies), anorexia (flushings+sandfever), darkshade (flushings+rebbies), healthleech (pyramides+flushings) | - | AB 2883: "these conditionals do stack" |

### Primary Kill: Scourge
```yaml
type: instakill
summary: pyramides (STING), haemophilia and 200 bleeding (BEAR, then BEAR on the haemophiliac), thinned blood LAST (SCORPION), then SWARM SCOURGE
```
- **Prerequisites:** scytherus, haemophilia and pyramides at once, and 200+ bleeding (AB 2894). No shield. No burrow.
- **Afflictions and channels:**
  - Haemophilia and scytherus are both ginseng; one eat takes one of the herb's held afflictions at random
    (`kb/CONFLICTS.md` #107). Flushings and addiction dilute that eat.
  - Pyramides is bloodroot, cured only after paralysis.
  - One BEAR on a haemophiliac reaches 205+ bleeding (CORROBORATED).
  - Thinned blood goes LAST: the victim eats it early. The logged kill came the same way: scorpion, then bear, then
    SCOURGE (4c:2867-3004).
- **Timing:** SCOURGE costs 3.0 s of equilibrium (BASE), 2.55 s (OURS). Logged: SCOURGE in the same moment as the trace
  before it (`kb/CONFLICTS.md` #111, SINGLE, live check 267). The record says it needs balance. Both readings are
  simulated ("A" and "B" below). Logged kill: 145 s, by a Pariah who did not lead with it.
- **Counters:** haemophilia or thinned blood eaten first; a shield; clotting once haemophilia is cured.

### Alternative Kill: Voyria inside LATENCY
```yaml
type: instakill
summary: three plagues and a burrowed swarm, then LATENCY riding the trace before SCORPION, SERPENT (voyria), ACCELERATE every moment; incurable from the second ACCELERATE; death about 10 s after the voyria
```
- **Prerequisites:** a swarm burrowed (BURROW) and three of the five plagues at once (STING); a chain of 3+ links for
  SCORPION, and an exposure for LATENCY to ride; no shield at the SERPENT; one arm (LATENCY, TRACE, ACCELERATE).
- **Afflictions and channels:**
  - Voyria: only SIP IMMUNITY cures it, or a random cure (tree, a passive, SHRUGGING). LATENCY blocks immunity for 13 s
    (AB 2891).
  - **Incurable from the second ACCELERATE** (MAINTAINER, 2026-12-17; the logs show the voyria flood line after the
    first two ACCELERATEs only: `kb/combat/pariah.md`, "Phase 3 facts"). So a passive, tree or SHRUGGING has only the
    two moments between the SERPENT and the second ACCELERATE; after that no cure takes it. `kb/CONFLICTS.md` #115,
    live check 300.
  - Whether LATENCY also keeps voyria from a passive is UNVERIFIED (`kb/CONFLICTS.md` #110, live check 266): with the
    incurable rule it matters only in those two moments.
  - Serpent's paralysis shuts the tree.
- **Timing:** the logged order: LATENCY with SCORPION, SERPENT one trace later (1.9 s and 2.4 s), ACCELERATE in every
  moment while voyria is up (5 of 5 in both logs), death about 10 s after the voyria: about 12 s from LATENCY, as the
  maintainer says ("Most used to kill with latency and within 12 seconds").
- **Counters:** a shield (it blocks SERPENT and ACCELERATE); SHRUGGING; fast plague cures, so three never stand together;
  our arms broken; our clumsiness (swarm commands).

### Alternative Kill: Darkshade (the ginseng stack)
```yaml
type: instakill (outdoors)
summary: flushings and rebbies, VIRULENCE for darkshade, kept on behind the other ginseng afflictions; the victim dies after about 60 s outdoors by day (22 s with a lightwall)
```
- **Prerequisites:** flushings + rebbies (VIRULENCE, AB 2883), the victim outdoors (GMCP `Room.Info.details` without
  "indoors"). The 26 s and its start are MAINTAINER and in CONFLICT with Claes's log (`kb/CONFLICTS.md` #114).
- **Afflictions and channels:** darkshade is ginseng or ferrum. The buffer: thinned blood (SCORPION), haemophilia (BEAR),
  addiction (SCARAB), flushings. Each sunlight tick: 351 magical every 2.0 s (ANOTHER PLAYER).
- **Use:** in the model it is pressure, not a kill: it shares the ginseng herb with SCOURGE's pieces, and the victim's
  eats take it before 26 s in most fights (the tables below).

### Alternative Kill: Truelock, then a finisher
```yaml
type: affliction
summary: asthma (JACKAL), the class blocker (NEST for FITNESS), slickness and anorexia (VIRULENCE pairs), impatience (SKEIN) or sandfever, paralysis (SERPENT); then SCOURGE or voyria
```
- **Prerequisites:** the VIRULENCE pairs (pyramides+rebbies: slickness; flushings+sandfever: anorexia; AB 2883).
  VIRULENCE "was always intended as the lock threat" (`kb/raw/announcements/old_classleads_2021.txt`:714) and waits after
  each use (unknown; our trigger waits 10 s). It rides no exposure.
- **What a lock does not stop:** SIP IMMUNITY. Its kills in the sim are SCOURGE or voyria once the victim cannot cure.
- **Use:** the group round's first goal (the maintainer's rule A); solo, a pressure layer (13% to 48% kills in 120 s in
  the sim, never against a passive or shielded class).

## The decision model (ADAPT, phase 3, 2026-12-17)

Inputs: the target's class row (`kb/classes/threat-matrix.json`: FITNESS, passive cure, shield); our V3 tracker
(probabilities: herb cures are random within the herb, `kb/CONFLICTS.md` #107); the learned cure order
(`ataxiaTemp.opponentOrder[target]`, else the package's priorities); our resources (balance, equilibrium, exposure, sand,
chain, burrow, LATENCY and VIRULENCE timers, bleeding, arms, clumsiness); the ACCELERATE count on the voyria.

| Order | Condition (all from the board) | Equilibrium command (first) | Trace (second) |
|---|---|---|---|
| 0 | first moment, sand wanted | ETERNITY (paid) | - (waits for equilibrium) |
| 1 | shield up | sting (bypasses), on an exposure | FISSURE |
| 2 | scytherus + haemophilia + pyramides + bleed >= 200 | SCOURGE (kill) | - |
| 3 | voyria up | ACCELERATE (every moment; incurable from the second) | pressure |
| 4 | burrowed, plagues >= 3, links >= 3, LATENCY free, exposed (EVERY class since phase 3) | LATENCY | SCORPION, then SERPENT next moment |
| 5 | not burrowed | BURROW (on an exposure) | pressure |
| 6 | otherwise | sting the missing plague the victim cures LAST; pyramides first while paralysis is up (on an exposure) | pressure |

Pressure (the traces of phase 1b, unchanged), first match: SCORPION when haemophilia, pyramides and 200 bleeding stand;
BEAR on a haemophiliac with pyramides and bleeding under 200; the voyria finisher's SCORPION and SERPENT; BEAR for
haemophilia; SERPENT over pyramides with no paralysis; NEST against FITNESS; JACKAL; SERPENT.

**What changed (phase 3), and why** (the numbers are in "The simulation"):
- The builders are voyria-led (BURROW first, then the plague cured last), the traces SCOURGE-led. Phase 1b stung
  pyramides first. The two readings of #111 favour different ladders; this mix has the smallest worst case under both.
- LATENCY goes against passive-cure classes too. v4.7.717 sent none (a passive had 13 s to take voyria). With voyria
  incurable from the second ACCELERATE the passive has two moments, and skipping LATENCY now loses 7 to 22 points when
  SCOURGE waits a balance.
- The sand verdict stands: lay it until live check 263. The order of LATENCY and SCORPION stands (the logged one). One
  ACCELERATE a moment stands (two in the first moment changed nothing).

**Switch signals:** voyria cured before the second ACCELERATE: SCOURGE pieces until LATENCY ends (it cannot refresh).
The learned order eats ginseng first: no switch (corrected 2026-12-18: no gain in the simulator, "Phase 4" at the end).
Shield up every SERPENT or every SCOURGE: sting damage and FISSURE. The victim left: chase (the chain and sand stay).

```
each moment (balance and equilibrium back):
  board = V3 state (probabilities), class row, learned order, our timers, sand, ACCELERATE count
  if want_sand and not sand and no shield: ETERNITY; return
  if shield: eq = sting(pick_plague()) if exposed; trace FISSURE; return
  if scourge_ready(board): SCOURGE; return
  eq = first of: ACCELERATE if voyria
                 LATENCY if latency_ready(board)            -- every class
                 BURROW / sting(pick_plague(learned_order)), only if exposed
  trace = pressure(board, class_row)                        -- SCOURGE-led
  row  += kill factor (moments to SCOURGE, to voyria)
  send eq and trace as two queue entries (never one ;-chain)
```

## The simulation (phase 3, 2026-12-17)

The engine is `tools/sim/fight.lua`, with a policy attacker `tools/sim/pariah.lua`; `python -B tools/pariah_sim.py`
runs it (`--sensitivity`, `--sanity`, `--group`, `--trace`, `--knob name=value`). Test: `tools/test_pariah_sim.py` (CI
step `pariah-sim-test`). Every parameter is in `tools/sim/sources.json` (ids `pariah.*`, `pariah_sim.*`).

New in phase 3: the knob `incurable` (default on, MAINTAINER'S WORD: from the second ACCELERATE no cure takes voyria);
`accel2` (`double`: two ACCELERATEs in the first moment); `lat=none` (no LATENCY, v4.7.717 against a passive);
`outdoors` and `dark` (darkshade kills after `dark` s outdoors); `mates` (a groupmate's lock affliction every N s). New
forks: `adapt` (phase 3), `adapt1b` (the v4.7.717 ladder), `kf` (the route the kill factor picks), `ginseng`,
`darkshade`, `group`.

The victim is theorycraft's rules model (`kb/sim/rules.json`) with the Pariah rules of `tools/sim/victim.lua`: sandfever
shuts focus; pyramides is cured only after paralysis; LATENCY may hide voyria (knob `hides`, default off); a passive
voyria-first cure for the passive classes; SHRUGGING for the Serpent row. Priest stands for every passive-only class.
Not modelled: healing (except the `damage` sensitivity), Magi's BLOODBOIL, INFEST, HEARTBEAT, flushings' bleed on a
ginseng eat (no amount in AB 2882), night, a group's damage.

Every number here is MODEL output, UNCHECKED by a blind re-derivation (`docs/ai-includes/agent-brief.md`): 200 seeds x
3 seed sets, horizon 120 s; a cell is the kill share and the median time to kill (s), each the median over the sets, the
better of sand on and off per set. Re-run the command before a number backs a release.

**Reading A, SCOURGE in the trace's moment (the log, #111):**
`python -B tools/pariah_sim.py --fork voyria --fork scourge --fork lock --fork adaptv --fork adapt1b --fork ginseng --fork kf --fork adapt`

| Victim | ADAPT (phase 3) | ADAPT1B (v4.7.717) | ADAPTV | VOYRIA | SCOURGE | GINSENG | LOCK |
|---|---|---|---|---|---|---|---|
| Monk | 100%, 26.1 | 100%, 21.5 | 100%, 28.6 | 100%, 43.8 | 100%, 22.1 | 100%, 33.3 | 46%, 84.9 |
| Runewarden | 100%, 28.4 | 100%, 26.2 | 100%, 32.6 | 96%, 49.1 | 100%, 28.1 | 100%, 39.6 | 19%, 89.0 |
| Sentinel | 100%, 26.1 | 100%, 20.7 | 100%, 28.3 | 100%, 42.7 | 100%, 22.2 | 100%, 33.6 | 48%, 85.5 |
| Alchemist | 100%, 29.0 | 100%, 26.4 | 100%, 30.2 | 93%, 53.5 | 100%, 28.1 | 100%, 40.7 | 14%, 93.0 |
| Depthswalker | 100%, 25.5 | 100%, 18.8 | 100%, 27.1 | 99%, 44.1 | 100%, 21.7 | 100%, 32.3 | 44%, 86.9 |
| Priest | 100%, 28.7 | 100%, 26.0 | 100%, 28.6 | 94%, 52.3 | 100%, 27.7 | 100%, 40.8 | 0% |
| Magi (shield) | 75%, 68.6 | 78%, 71.1 | 72%, 66.9 | 11%, 70.2 | 78%, 64.5 | 46%, 78.8 | 0% |
| Serpent (shield, SHRUGGING) | 75%, 68.5 | 80%, 68.0 | 70%, 66.5 | 16%, 77.0 | 77%, 62.1 | 58%, 72.1 | 0% |

**Reading B, SCOURGE waits a balance (the record, AB 2894):** the same command with `--knob sat=false`.

| Victim | ADAPT (phase 3) | ADAPT1B (v4.7.717) | ADAPTV | VOYRIA | SCOURGE | GINSENG | LOCK |
|---|---|---|---|---|---|---|---|
| Monk | 100%, 40.8 | 100%, 48.2 | 100%, 41.5 | 100%, 43.8 | 92%, 53.3 | 95%, 55.3 | 44%, 88.3 |
| Runewarden | 98%, 47.9 | 96%, 56.9 | 98%, 47.0 | 96%, 49.1 | 83%, 59.6 | 90%, 60.0 | 18%, 90.8 |
| Sentinel | 100%, 40.2 | 100%, 47.3 | 100%, 40.8 | 100%, 42.7 | 93%, 53.3 | 94%, 54.9 | 46%, 86.4 |
| Alchemist | 94%, 51.0 | 88%, 60.5 | 95%, 50.2 | 93%, 53.5 | 70%, 64.0 | 86%, 69.2 | 14%, 95.4 |
| Depthswalker | 100%, 40.2 | 98%, 50.6 | 100%, 42.3 | 99%, 44.1 | 92%, 55.8 | 92%, 55.7 | 43%, 88.0 |
| Priest | 96%, 47.1 | 90%, 58.0 | 94%, 49.5 | 94%, 52.3 | 77%, 65.1 | 84%, 64.6 | 0% |
| Magi | 15%, 79.7 | 10%, 94.1 | 12%, 66.5 | 11%, 70.2 | 10%, 90.8 | 8%, 84.4 | 0% |
| Serpent | 18%, 70.4 | 11%, 80.3 | 18%, 73.3 | 16%, 77.0 | 10%, 74.2 | 18%, 80.8 | 0% |

KF equals ADAPT1B in every cell of both tables (it always counted SCOURGE closer).

The worst case of each ladder against the best fork of its row: ADAPT (phase 3) 6.7 s (Depthswalker, A) and 5 points
(Serpent, A); under B it is the best or within 0.9 s and 1 point. ADAPT1B 10.4 s (Depthswalker, B) and 7 points (Alchemist,
B).
ADAPTV 8.3 s (Depthswalker, A) and 10 points (Serpent, A).

**The incurable rule** (`--knob incurable=false` with `--knob sat=false`, forks voyria, adaptv, adapt1b): without it the
pure VOYRIA fork kills a Priest 4% of the time (65.3 s) and ADAPT1B 56%; with it, 94% (52.3 s) and 90%.

**No LATENCY against a passive (the v4.7.717 switch)** (`--sensitivity`, sand on): under A it changes nothing (Priest
100%, 29.5 s against 29.2); under B (the row "no LATENCY, SCOURGE waits a balance" against "SCOURGE waits a balance")
Priest 76% at 62.7 s against 94% at 48.2 s, Runewarden 84% against 98%, Alchemist 72% against 94%, Magi 6% against 13%.
So the switch no longer holds: removed.

**Sensitivity of ADAPT** (`python -B tools/pariah_sim.py --sensitivity`, reading A, sand on):
- Sand off: within 1.6 s of sand on, either way, on every row (also under B). Sand off with the exposure read as "every
  second trace": Monk 64%, Runewarden 36%, Priest 46%, the shielded rows 0%. Lay sand until live check 263.
- LATENCY in the SERPENT's moment: 1.0 s to 2.2 s slower, the shielded rows 6 to 8 points lower: keep the logged order.
- Two ACCELERATEs in the first moment: within 0.5 s, the shielded rows 1 to 2 points higher: no change.
- LATENCY hides voyria: within 0.5 s, the shielded rows 1 to 4 points higher. Voyria curable: within 0.6 s, the shielded
  rows 2 to 3 points lower (A); under B see above.
- Paid stings: mixed, no gain and the shielded rows 6 to 8 points lower; always, 2.6 s to 4 s slower and the shielded
  rows fall to 6-8%.
- Sting damage with healing: the shielded rows rise to 100% at about 55 s.
- The victim leaves: 5% a moment adds 2 s to 7 s and takes the shielded rows to 55%; 15% adds 12 s to 19 s.
- A victim who eats haemophilia and thinned blood first: 10 s to 16 s slower, kills held at 98-100%; the shielded rows
  fall to 19% (Magi) and 29% (Serpent).

**Darkshade** (`--fork darkshade --fork kf --fork adapt --knob outdoors=true`, and `--knob sat=false`): the darkshade
fork outdoors kills Monk 52% (83.4 s), Runewarden 18%, Alchemist 3%, Priest 4%, the shielded rows 0%; indoors
(`--fork darkshade --knob sat=false`) Monk 50%, Runewarden 16%: the darkshade kill itself rarely fires, the victim eats
it before 26 s. ADAPT kills every unshielded row at 25 s to 51 s in the same runs. Darkshade is pressure. (At the 60 s of 2026-12-17, `--knob dark=60`, the darkshade fork falls further: Monk 50%, Runewarden 16% in the BEST table; ADAPT is unchanged. MODEL, UNCHECKED.)

**Sanity** (`--sanity`, Claes's Runewarden, 180 s): VOYRIA with sand 100% at 51.7 s (logged 40.4 s and 52.4 s); with
LATENCY hiding voyria 46.1 s; SCOURGE 28.3 s (logged 145 s, by a Pariah who traced SCORPION early); ADAPT 30.4 s.

## Our code (phase 3, 2026-12-17)

`001` is `src_new/scripts/levi_ataxia/levi/levi_scripts/pariah/001_Pariah_Logic.lua`, `007` is
`src_new/scripts/levi_ataxia/levi/ataxia/ataxia/007_Pariah_things.lua`. Tests: `src_new/tests/test_pariah_dispatch.lua`
(44 cases), `test_pariah_arms.lua`, `test_pariah_group.lua` (47 cases), and `tools/test_pariah_sim.py`
(`ClassRowsInTheRound`: the class lists against `kb/classes/threat-matrix.json`).

**The round** (`pariah.dispatch`, `001`:599; the key `zz`). One press is one moment of the decision model above, ported
from `tools/sim/pariah.lua` `F.adapt` (equilibrium: `F.adaptv.eq`; traces: `F.adaptFinish.want`), with the same rung
names (`pariah.decide`, `001`:367):
- combatQueue's prefix is split on the separator (`pariah.splitPrefix`, :552) and every command goes as its own queue
  entry: `queue addclearfull free <first>`, then `queue add free <each>` (`pariah.queueAll`, :569). No `;` chain.
- Order of the entries: the prefix, `wield left knife`, `unwield right`, the equilibrium command, the trace.
- Rungs: `ensorcell` (no blood on the knife and no chain alive), `fissure` (a shield), `scourge` (its four AB
  conditions), `accelerate` (every moment while voyria is up; the row says the count and "incurable" from the second),
  `sand` (no sand in this room: `accursed eternity`), `latency` (burrow, three plagues, a chain of 3+, any class: then
  SCORPION), `burrow` / `sting` (only on an exposure, BURROW first), `trace` (the pressure ladder).
- The plague: the missing plague the victim cures last (`pariah.pickPlague`, :299), pyramides first while paralysis is
  up; the order is `pariah.cureOrder` (:290): the live opponent model's learned order at
  `ataxiaTemp.opponentOrder[target]` when one is there (written by the live opponent model `ataxiaOpponent`, ataxia/014, only while it is confident: `.claude/projects/opponent-model/README.md`, "The live layer"), else `ataxia_defaultCuringPrios()`.
- The ACCELERATE count: trigger `misc/013_Accelerate.lua` ("You raise your right hand, directing the arcane flows to speed
  the beating of X's heart.", UNVERIFIED, live check 265) calls `pariah.stampAccelerate` (:142) for our target only; it
  counts while voyria is up. The count starts again (0) on an ACCELERATE line with no voyria held, whenever
  `pariah.voyriaIncurable()` (:152) finds no voyria, on the target's sip that cures voyria (`394_Sipped_Something.lua`,
  through `pariah.stampVoyriaGone`, :150) and on his death (`401_Target_Has_Died.lua`), so a new voyria is never read as
  incurable (the review of 2026-12-17). ACCELERATE has no refusal reader: its refusal line is on live check 265's list. The trigger's old
  "Used too many times, duration reset!" is gone (changes 52 #28, 2021).
- The class rows: `pariah.PASSIVE_CLASSES` and `pariah.FITNESS_CLASSES` (:74-78) are the threat matrix's `own_cures`;
  a FITNESS target gets NEST; a passive-cure target gets LATENCY like any other, and the row says why.
- The kill factor (`pariah.killFactor`, :327) goes into every decision row.
- The chase, the sand windows, the guards and the decision log rows are as in phase 2 (the reviews and the stress test of
  2026-12-16): ENSORCELL once per target (done when the queue's "[System]: Running queued free command: ..." line shows
  it ran, CAPTURED: `kb/raw/logs/ours/2026-10-27_112717_Tabethys.log`:28, read in `clean-up/001` through
  `pariah.queueRan`, or 4 s after the send), sand kept by GMCP room number, confirmed by the sand line or an ARISE that
  brought us to him and now counted 180 s (classleads 79: 3 minutes; it was 120 s), assumed when the queue shows our
  ETERNITY ran (60 s), at most 2 sends per room in 60 s, a press while the last moment waits in the queue sends nothing,
  an exposure counts 6 s. `pariah sand on|off` (alias 212). Every window but the sand's 180 s is a model choice,
  UNVERIFIED (live checks 263, 265).

**Session state** (`ataxiaTemp.pariah`, `pariah.session`; a new target starts clean, the sand of the room stays). Each
field is written only by a game line through a `pariah.stamp*` function. Our first-person Pariah lines are not captured
in `kb/raw`, so each is UNVERIFIED until live check 265:

| Field | Stamp | Line (trigger) | Grade |
|---|---|---|---|
| `last`, `lastAt`, `links` | `stampTrace` | "Your knife moves in perfect harmony with your mind as you trace the image of X before Y" (`misc/010`), Y our target | UNVERIFIED |
| `links` | `stampEpitaph` | "Your epitaph now consists of N logographs." (`misc/011`) | UNVERIFIED |
| `exposed` | `stampExpose` | on: "You sense the weakness in X." (`misc/012`); off: `misc/008`, `plague_swarm_related/009` | UNVERIFIED |
| `burrowed` | `stampBurrow` | on: "You direct your swarm to burrow into X." (`misc/006`); off: `misc/007`, `plague_swarm_related/006` | UNVERIFIED |
| `latencyUntil` | `stampLatency` | "X looks suddenly nauseous, a ghostly pallor suffusing ..." (`misc/005`) + 13 s (AB 2891) | UNVERIFIED |
| `accels` | `stampAccelerate` | "You raise your right hand, directing the arcane flows to speed the beating of X's heart." (`misc/013`), X our target, voyria up | UNVERIFIED |
| `sand` (room, confirmed or assumed) | `stampSand` | "Sand swirls into existence, scattering outward." (`misc/014`) | the room line is CAPTURED from a victim's seat (`kb/raw/logs/2026-11-01_claes_runewarden-vs-pariah_loss_Vr.NkCGD.txt`:8); the caster's copy UNVERIFIED |
| bleeding | (the tracker's `tAffs.bleed`) | the existing bleed tracking (`ataxia/001_Miscellaneous_Aff_Tracking_Methods.lua`:36-40) | as before |

**Still open:** `007`:153-158 asks VIRULENCE for 3 of 4 plagues (the record: one pair), read by the arms-out branch;
our clumsiness is not held for (swarm commands are hindered by it since 2025); the swarm names are the plague names: our
SWARMS lists five swarms whose ID is the plague they carry (SOURCE, `kb/raw/live/other/swarms.txt`, 2026-12-17), so `swarm
sting pyramides` names a real swarm (live check 269 keeps only the VIRULENCE delay); darkshade is not a rung of the solo round (the model shows no
gain); the GMCP outdoors flag is not read by either round yet.

## Coming (classleads)

Approved or submitted changes that are NOT in the game yet (captured 2026-12-17, `kb/raw/classleads/reports/<n>.txt`). The
code fits the game as it is today; each plan below ships on the day its change goes live.

- **#456 VIRULENCE (APPROVED, "might get reverted"):** its equilibrium cost falls with fewer plagues (the same at 4 and
  5, progressively faster at 3 and 2); the cooldown stays. Plan: `tools/sim/pariah.lua` `virulence()` takes its cost from
  a table by plague count (the post gives no numbers: measure `Equilibrium used` at 2, 3 and 4 plagues); the group
  round's `virulence` rung then fires at the first pair (it already does), and `007`:153-158 drops its 3-of-4 gate for
  the arms-out branch. Re-run `--group` and the B table.
- **#427 Rebbies (APPROVED):** TRACE SUN also gives ablaze; on a rebbies target a cure strips deafness, then gives
  sensitivity. Plan: `P.GIVES.sun` adds ablaze; the solo and group pressure ladders add SUN (skein -> sun -> serpent)
  after rebbies when the target is deaf or sensitive, for WRACK damage; a live capture of the ablaze and sensitivity
  lines first.
- **#419 Charnel BESTOW (APPROVED, solution 2):** after a channel sped up by the target's plague count, pass our
  deathsickness to the target: a true kill that needs a lock. Plan: a `finish` rung of the group round after the
  truelock, when we carry deathsickness (EMBRACE, AB 2926) and the plague count makes the channel short; first `AB
  CHARNEL BESTOW` (or its name) for the channel time per plague.
- **#435 Flushings (SUBMITTED, not decided):** swap the cures of flushings and rebbies. Plan if approved: the victim
  model's herbs (rules), the buffer of the darkshade and ginseng forks, and the ginseng count in the kill factor.
- **#495 Epitaph (REJECTED):** nothing.

## Live checks (`docs/live-checks.md`)

263 the exposure off and on sand (#113); 264 the EPITAPH flow list and AB MEMORIUM EPITAPH, both captured 2026-12-17
(for the PM to move to Done); 265 our first-person lines (ACCELERATE included); 266 a passive tick inside LATENCY
(#110); 267 SCOURGE right after BEAR (#111); 268 our trace balance per link; 269 SWARMS and the VIRULENCE delay; 270
rebounding against a trace and a sting; 300 voyria incurable from the second ACCELERATE (#115); 301 darkshade's kill
outdoors and its clock (#114); 302 `AB MEMORIUM BLASPHEMY` and one BLASPHEME; 303 the group round's rungs with party
calls. Each has a `manual` entry in `docs/live-checks-proof.json`. Corrected 2026-12-17: this section said rows 256-270
and numbered them 256 to 263.

## Bashing (PvE)
```yaml
# The round that the basher sends (ataxiaBasher_pariahBashing, basher/002_Class_Bashing.lua:4079; corrected 2026-12-07:
# this block said "BATTLERAGE DRAIN <target>", which the code does not send). A ladder of three, battlerage first in each:
attack_round:
  - shielded: "trace fissure <target>"      # a denizen shield is up: fissure strips it
  - devour_ready: "swarm devour flushings <target>;<battlerage>epitaph advance <target>" (no free hand needed against a denizen: changes 361; v4.7.848)
  - default: "wield shield;<battlerage>epitaph advance <target>"
attack_skill: Charnel (epitaph advance); swarm devour; trace fissure
battlerage: "ataxiaBasher_assembleBattlerage(); its raze is ataxiaBasher.battlerage.Pariah.raze"
```

**The shield logograph** (`TRACE SHIELD ME`, 1.50 s of balance, one arm; `kb/raw/abadmin/memorium_shield_2862.txt`): less damage taken, more with intelligence, and "additional benefit vs the relevant damage types when fighting denizens" (BASE, Changes 39, 2021-02-02). "No longer strippable" (classleads, 2025). No code of ours has to send it (T111): the two saved lists `defup pariah` and `defup Pariah` hold `shieldlogograph` (OURS, the laptop's profile, 2026-12-24), and the lists of what is kept up do not. Nothing takes it off, so once is enough until a death (PLAUSIBLE: no log shows how long it stays).

## Against a Pariah (our defence)
- **Built 2026-12-18:** the set `pariahDefence` and the voyria window (see "Phase 4", "Our defence", at the end of
  this file). The bullets below are the reasons.
- **Voyria.** Sip immunity at once. A Pariah's voyria kills only inside LATENCY, and from his second ACCELERATE nothing
  cures it (the maintainer, 2026-12-17; `kb/CONFLICTS.md` #115). So the window is the moment between his SERPENT and
  his second ACCELERATE: a tree touch (keep paralysis off), a passive, or SHRUGGING then; after it, only leaving or
  killing him first.
- **The LATENCY window.** The Pariah needs a 3-link chain, three plagues and a burrowed swarm first. Two plagues at most
  denies LATENCY.
- **SCOURGE.** Cure haemophilia or thinned blood (both ginseng) and keep bleeding under 200.
- **Darkshade.** Go indoors, away from any lightwall: by day the ticks come every 6 s outdoors, every 2 s beside a wall, indoors too (`kb/afflictions/locks.md`). Our own curing
  prioritises darkshade at the 5th sunlight tick, backstop 11 s with a wall and 39 s by day (`ataxia/004_Aff_gains_losses.lua`, `ataxia_darkshadeThreshold`; until 2026-12-17 a saved 17 s).
- **Shield.** A shield raised between SCORPION and SERPENT breaks the voyria timing (the sim's hardest rows). FISSURE
  takes it down but costs a trace.
- **Sand.** On the Pariah's sand (ETERNITY, 3 minutes) every trace but SCORPION exposes, so a sting rides each one:
  leaving the sand costs him exposures (`kb/combat/pariah.md`, "Exposure").
- **Parry** does nothing: a Pariah aims at no limb.

## Implementation Notes

**Key:** `zz` runs `pariah.dispatch()` since 2026-12-16; `sr` runs the group round. Gate:
`src_new/tests/test_zz_class_routes.lua`. Sand is on by default (`pariah.config.sand`, `001`:82) until live check 263.

## Group round (`sr`)

### Design and installed route

The maintainer's standing rule A (2026-12-17): "Every PvP offense has a SOLO mode and a GROUP mode. In a group, a
truelock comes first: a group can reach it almost at once. Damage is the second option." The installed `sr` Pariah
branch calls `pariah_groupDispatch` and records the route as "truelock first, then voyria, then damage". If the function
is absent, it reports "sr: the Pariah group script (pariah/002) is not loaded"
(`src_new/aliases/levi_ataxia/for_levi/levi_062424/154_Group_(All_Classes).lua:142-151`).

In this section, `pariah/002` means `src_new/scripts/levi_ataxia/levi/levi_scripts/pariah/002_Pariah_Group.lua`. The
public entry is `pariah_groupDispatch` (`pariah/002:300`). Each press is one moment, as in the solo round: an
equilibrium command that rides an exposure, then a trace, each its own queue entry; VIRULENCE goes alone. It reads the
solo round's session state (`pariah.session`, the board helpers `pariah.boardExposed`, `boardLatencyReady`,
`boardChainAlive`, `boardPlagues`, `pariah/001`:354-364). It writes no game state; after a sent `finish`
moment it runs the solo round's send-side bookkeeping, `pariah.afterSend` (`pariah/001`:578: the moment, the one
ENSORCELL per target, the ETERNITY sends that count toward the sand cap), as the solo dispatch does (`pariah/002`:346).

**What the target holds, the group's hits included.** `haveAff` reads V3 (`ataxia/017_Affliction_Management.lua`:330),
which holds afflictions from the third-person lines (the "Third Person" trigger folder, 38 triggers, for example
`420_Paralysis.lua`:45 with `tarAffed` at :63), from the party calls (`426_Party_Afflictions.lua`:86,
`428_Double_Party_Affs.lua`:48, through `paAff`) and from the lines on the victim that name no attacker. A groupmate's
venom with no affliction line and no party call is not seen.

**The truelock** (`pariah.groupLock`, `pariah/002:154`) is our label (`tools/sim/victim.lua` `V.labels`): asthma, the
class blocker, slickness, anorexia, impatience (or sandfever), paralysis. The class blocker comes from
`ataxia_activeCureBlockers()` (`can(x)/003_Lock_breakers.lua`:357-376: weariness for the FITNESS classes and Serpent,
paralysis for Jester and Occultist, haemophilia for Magi, stupidity for Alchemist, recklessness for Depthswalker,
selarnia for Shaman); a class with no entry has no class cure to block.

**The piece table, and the group lock engine.** What our Pariah can give toward the lock is one table,
`pariah.GROUP_PIECES` (`pariah/002:128-136`): per affliction the logograph that gives it (`trace`), or the plague pair
that VIRULENCE turns into it (`virulence`), or the affliction that counts in its place (`instead`: sandfever for
impatience); the order is `pariah.GROUP_ORDER` (:138) with the class blocker put second by `pariah.groupLock` (once: a blocker that is also a piece, paralysis for Jester
and Occultist, moves up and is not listed twice). Every rung
reads only that table. The group lock engine (the script 012_Group_Lock_Engine in ataxia/ataxia and its doc in the projects folder
group-lock, on branch allclasses, not on main on 2026-12-17) holds a per-class piece table,
its own pick order (impatience, paralysis, asthma, slickness, anorexia) and a universal-routes table with darkshade. The
move, once it is on main: (1) register `pariah.GROUP_PIECES` as the Pariah row of the engine's piece table (the same
three fields, or a mapping to its fields); (2) let `pariah.groupLock` ask the engine for the missing pieces in the
engine's order instead of `GROUP_ORDER`, and keep our blocker rule only if the engine has none; (3) take darkshade from
the engine's universal routes for the `wrack` and finisher rungs. The two orders differ (ours: asthma, blocker,
slickness, anorexia, impatience, paralysis, from the simulator's F.group); re-run `--group` with the engine's order before
the switch. Until then pariah/002 does not depend on the engine.

### Rungs, first match wins

| Rung | Decision and command | Code |
|---|---|---|
| `fissure` | A shield: `trace fissure <target>`, a sting on an exposure. Hold if both arms are out. | `pariah/002:217-223` |
| `virulence` (arms out) | Both arms out: VIRULENCE alone when a pair or the 3-plague helper allows and its timer is clear, else hold. | `pariah/002:224-233` |
| `scourge` | SCOURGE's four conditions. | `pariah/002:234-237` |
| `accelerate` | Voyria up: `blood accelerate`, and the trace the lock lacks. | `pariah/002:248-251` |
| `finish` | The truelock stands: the solo ladder (`pariah.decide`): SCOURGE pieces, LATENCY and voyria. | `pariah/002:252-258` |
| `latency` | LATENCY ready (burrow, three plagues, a chain of 3+): LATENCY and SCORPION; while LATENCY runs, the trace `pariah.route` gives toward SCORPION and SERPENT (SERPENT after SCORPION; SERPENT, not SCORPION, on a dead chain: AB 2872 needs an epitaph of four). It kills in about 12 s and needs no more lock pieces. | `pariah/002:259-270` |
| `virulence` | A pair stands for a missing slickness (pyramides + rebbies) or anorexia (flushings + sandfever), timer clear: VIRULENCE alone. | `pariah/002:271-276` |
| `wrack` | Every piece we can give is held and the lock lacks only a blocker we cannot give (recklessness, stupidity, selarnia): `blood wrack` (more for each plague, AB 2856) and a sting on an exposure. | `pariah/002:292-295` |
| `lock` | The trace the lock lacks: JACKAL (asthma), the class blocker we can trace (weariness NEST, paralysis SERPENT, haemophilia BEAR), SKEIN (impatience), SERPENT (paralysis); on an exposure a sting toward the VIRULENCE pairs, else a BURROW, else the plague cured last. | `pariah/002:296-298` |

### What the simulation says (MODEL, UNCHECKED)

`python -B tools/pariah_sim.py --group` runs the fork `group` (the rungs above; the sim has no `wrack` rung) against
`lock` and `adapt`, with groupmates who each land one truelock affliction the target lacks every N seconds (knob
`mates`; a crude model: the victim's cures between our moments do not see it early; the group's damage is not
modelled). Each cell: kill share, median time to kill, median time to the engine's TRUE label (s); reading A.

| Mates | Fork | Monk | Runewarden | Alchemist | Priest | Magi | Serpent |
|---|---|---|---|---|---|---|---|
| none | group | 36%, 84.7, TRUE 76.1 | 18%, 91.7, 95.9 | 42%, 78.6, 72.3 | 44%, 83.4, 80.2 | 0% | 0% |
| none | adapt | 100%, 27.0 | 100%, 29.5 | 100%, 29.9 | 100%, 29.2 | 75%, 73.4 | 74%, 66.8 |
| every 3 s | group | 100%, 41.3, TRUE 30.5 | 100%, 47.2, 36.3 | 100%, 43.8, 31.1 | 100%, 45.6, 36.2 | 54%, 80.2, 75.2 | 86%, 70.2, 57.8 |
| every 3 s | adapt | 100%, 24.5, TRUE 25.0 | 100%, 27.4, 33.4 | 100%, 27.5, 32.8 | 100%, 27.9, 30.4 | 98%, 42.7, 67.9 | 99%, 41.5, 47.2 |
| every 1.5 s | group | 100%, 30.3, TRUE 20.4 | 100%, 32.7, 22.1 | 100%, 31.8, 21.1 | 100%, 33.5, 24.5 | 100%, 42.3, 32.9 | 100%, 37.4, 26.3 |
| every 1.5 s | adapt | 100%, 22.9, TRUE 19.9 | 100%, 23.7, 21.5 | 100%, 24.4, 20.2 | 100%, 23.6, 22.8 | 100%, 35.4, 32.8 | 100%, 31.8, 28.3 |

Read: in this model the lock-first round does NOT reach the truelock sooner than ADAPT once groupmates add lock pieces
(TRUE 20.4 s against 19.9 s on Monk at 1.5 s; 30.5 s against 25.0 s at 3 s), and our own kill comes later. The model
gives the lock no worth of its own (no group damage, no group kill after the lock), so it cannot test the maintainer's
premise; it says our Pariah's best own contribution is the kill pieces. The rule stands as built, with this flagged for
the maintainer, and a group log with party calls (live check 303) is the evidence that settles it.

### Guards, queue and state

The guard order is class, target, aeon, balance and equilibrium, target presence, rebound hold, prone-shield hold, then
`combatQueue()` (`pariah/002:300-337`). Deliverance and changed-target holds discard its prefix. Otherwise the prefix is
sent (stripped of its trailing separator) before the paralysis, missing-helper, arm or blade hold; the helper guard
needs `pariah/007` and `pariah/001` (`pariah/002:334-337`). Balance, equilibrium and rebound holds only record through
`wHold`; holds requiring player action still echo. Each pick records the rung, reason and commands, preserving a
`combatQueue` choice as a TAKEN skip. Each queue entry has its own send: `queue addclearfull free` first, then `queue add
free` (`pariah/002:343-346`). The knife setup follows solo's `wield left knife` and `unwield right`; VIRULENCE has no
wield entries. The round never gates on `bladePrepared`: a clean knife gets the refusal that trigger `767_Pariah_Let.lua`
answers with `crux let me` (3 s of equilibrium: `kb/raw/abadmin/memorium_let_2855.txt`), because a reload resets the flag
while the knife can still hold blood (Gemini fix review, 2026-12-09). Captured HELP says Free waits for Eqbal
(`kb/raw/help/4.6.1_queueing.txt:71`) and ADDCLEARFULL removes all queued commands (`:58`). The Virulence confirmation
trigger owns its ten-second timer (`plague_swarm_related/009_Virulence_Used.lua:45-46`), existing code, not an observed
game cooldown.

### Captured game facts and remaining live checks

The logs contain third-person shield removal: "Crimson fire trails the knife" through "shield explodes into translucent
shards." (`kb/raw/logs/2026-11-01_claes_runewarden-vs-pariah_loss_WKuEakBZ.txt:1116-1119`). They also contain a Sting hit:
"A great black cloud of buzzing humming bodies" through "plunge stingers into your flesh", followed by a Pyramides tracker
line (`kb/raw/logs/2026-11-01_claes_runewarden-vs-pariah_loss_4c_SeyaA.txt:120-122`). They do not show this group round
executing or establish its swarm setup.

| ID | Remaining UNVERIFIED fact and evidence limit | Live check |
|---|---|---|
| P1 | Fissure with this knife setup and no epitaph (the shield removal above does not show the blade state). | 76 |
| P2 | The swarms exist and carry the plague names the round uses (`swarm sting pyramides`). | 78, 269 |
| P3 | VIRULENCE converts pairs without exposure or blade preparation; its delay. | 77, 269 |
| P4 | WRACK damage scaling and use with no ENSORCELL first. | 303 |
| P5 | The lock rungs with party calls, `finish`, `wrack`. | 303 |

### Verification and review

The regression tests are in `src_new/tests/test_pariah_group.lua` (47 cases): the rungs (each new one broken back on
2026-12-17: the blocker in `pariah.groupLock`, its place second, the latency rung's order, the `wrack` test), a party
call read through the real trigger `426_Party_Afflictions.lua`, the guards and holds, the queue and decision log, and
the real `sr` alias. Run them with `C:/Python314/python tools/run_lua_tests.py src_new/tests/test_pariah_group.lua`.

## Phase 4: the opponent model and our defence (2026-12-18)

The overnight class build of 2026-12-17 (the maintainer: each class "adapts in its system to kill depending on what the
target is doing"). The live layer `ataxiaOpponent` is `.claude/projects/opponent-model/README.md`, "The live layer".

### What the round reads from the model (pariah/001)

| Read | Decision | Source in the row |
|---|---|---|
| his learned order (`ataxiaTemp.opponentOrder`, only while the model is confident) and the herbs of `ataxiaOpponentData.eat` | the plague to sting: the one whose HERB he eats last (`pariah.pickPlague`, `pariah.config.herbPick`, default on) | `cured last by the learned order (MODEL conf 0.71), by herb: not flushings, whose herb he eats sooner` |
| `ataxiaOpponent.rank` of haemophilia, scytherus and pyramides (source MODEL only) | two moments more on SCOURGE's kill factor when he cures haemophilia and thinned blood before pyramides (`pariah.modelGinsengFirst`); the kill factor still chooses nothing | `kill factor: SCOURGE n, voyria m moments (source MODEL conf 0.70: haemophilia 2, thinned blood 3, pyramides 9 ...)` |
| `ataxiaOpponent.habit(name, "unused:Fitness")` | no NEST against a FITNESS class that had 30 s of chances and never used it; NEST against one the model saw use it (`pariah.fitnessWanted`) | `no NEST: he had 30 s of chances and never used FITNESS (source MODEL habit unused:Fitness)` |

The plague by herb: one eat takes one of the herb's held afflictions at random (`kb/CONFLICTS.md` #107), so a plague
goes as soon as the soonest held affliction of its herb. All five plagues are eaten (`kb/afflictions/catalog.md`:100-126),
so the eat CLOCK cannot tell them apart (analysis item 3.4: not a route); the herb can. It works with the package's order
too (blind): asthma (kelp, 7) held moves rebbies (kelp) down.

**Not built, with the reason (MODEL, `pariah_sim.py --model --fork adaptr`):** the route switch on his order (voyria-led
traces when he eats ginseng first) and a stall detector (switch route after N landed traces with no new low of the
route's kill factor, N = 8, 12, 16, 24). Neither beat ADAPT: against a ginseng-first victim ADAPT3 already kills 100% of
its kills by voyria (the ginseng eats strip flushings, so LATENCY's three plagues are the slow part, not BEAR), and the
stall detector cost Magi and Serpent kill share (Serpent 76% to 71%). The shield habit (analysis 3.2) and LATENCY timed to
his tree clock (3.3) wait: STING/LATENCY through a shield is never logged (live check 270), and the model gives no time
of his last tree, only a median gap.

### The simulation (MODEL, UNCHECKED: no blind re-derivation)

`C:/Python314/python.exe -B tools/pariah_sim.py --model --runs 200 --fork adapt3 --fork adapt --fork adaptr` (200 seeds x 3
sets a cell; sand on). New knobs (`tools/pariah_sim.py`, KNOBS): `blind` (the attacker stings by the package's order and
never reads his), `learn` (s until the order is known), `stall` (ADAPTR), `herb` (the herb pick); order `defence` (our
set as the victim). The sim's attacker read the victim's TRUE order before this; `blind` makes the before/after honest.

| Row: KILL median, TTK median (s) | Monk | Runewarden | Sentinel | Alchemist | Depthswalker | Priest | Magi | Serpent |
|---|---|---|---|---|---|---|---|---|
| ADAPT3 (shipped before), order ours | 100% 27.0 | 100% 29.5 | 100% 27.1 | 100% 29.9 | 100% 26.9 | 100% 29.2 | 75% 73.4 | 74% 66.8 |
| ADAPT (herb pick), order ours, blind = learned | 100% 25.9 | 100% 28.7 | 100% 26.1 | 100% 29.6 | 100% 24.9 | 100% 29.0 | 72% 68.9 | 76% 64.5 |
| ADAPT3, haemo-first, blind or learned | 100% 37.0 | 100% 42.8 | 100% 37.1 | 99% 44.2 | 100% 37.2 | 98% 45.4 | 19% 76.3 | 29% 73.9 |
| ADAPT, haemo-first, learned@0 | 100% 37.1 | 100% 42.8 | 100% 37.1 | 98% 44.2 | 100% 37.0 | 98% 45.4 | 20% 71.2 | 27% 72.8 |
| ADAPTR (route + stall 8), haemo-first, learned@0 | 100% 37.7 | 100% 43.6 | 100% 37.2 | 98% 44.1 | 100% 37.7 | 99% 45.0 | 22% 67.1 | 30% 69.4 |

The Magi kill share 75% to 72% lies inside the seed-set spread ([70-76] against [72-74]); its TTK falls 4.5 s.
What the model buys for the Pariah, measured: about nothing on cure ORDER (blind and learned rows equal); the herb pick
gains with or without it.

### Our defence against a Pariah (built)

The maintainer's answer to board question ach-17 (2026-12-17): **"Yes but most pariah go straight for accelerate kill
instead"** (MAINTAINER). So the set is weighted to the ACCELERATE kill; SCOURGE is second. Each part DELAYS; you cannot
stop a class outright.

- `ataxia.prioritySwaps.pariahDefence` (`aconfig prios`; default on, migrated into an old save on the first gain):
  `Algedonic.pariahDefenceSwap` (`algedonic_defense_1.0/001_Anti_Priorities.lua`), against a Pariah only:
  voyria to 1 (SIP IMMUNITY first; a sip competes with no herb); with TWO plagues held every held plague to 4, so a
  third sting finds them cured and LATENCY (three plagues, AB 2891) does not stand; haemophilia and thinned blood to 4
  (SCOURGE). 4 stays behind paralysis (3): paralysis must stay off so the tree works. Each name goes back to the set's
  own value when it is cured (`RestoreSwaps`), also with the setting switched off meanwhile (review fix 2026-12-18).
- The voyria window, `Algedonic.pariahVoyriaWindow` (from `AntiPariah`, on each gain and loss while voyria is up), only
  after a Pariah's hit on us in 10 s: `touch tree` once per voyria (no paralysis, bind or dead tattoo), `killShield()`
  (once in 4 s; blocks his ACCELERATE and traces until a FISSURE), one box. LATENCY can block the sip: all at once.
- Kill limbs: none (no limb attack), so no pre-restoration row in `kb/classes/kill-limbs.json`; parry does nothing.

Sim of the set as the victim (order `defence`: plagues and haemophilia at 4 always, a simplification; no tree or shield
reaction in the victim model), MODEL, UNCHECKED, 200 x 3: ADAPT against Monk 25.9 s to 42.7 s, Runewarden 28.7 to 48.7
(98%), Alchemist 29.6 to 52.9 (96%), Priest 29.0 to 50.2 (97%), Magi 72% to 10%, Serpent 76% to 19%; the kills move from
SCOURGE to voyria (Monk: 456 of 600 SCOURGE to 60 of 600).

### Tests and break-backs (2026-12-18)

- `src_new/tests/test_pariah_dispatch.lua`, "pariah phase 4": the herb pick (break-back: no herb data, it stung
  flushings), the kill factor from MODEL only (break-back: the term removed), NEST by the FITNESS habit (break-back:
  the class row alone). The model is a stub of its contract; its own tests are `test_opponent_model_live.lua`.
- `src_new/tests/test_curingset_priorities.lua`, "pariahDefence": voyria to 1 and back; two plagues to 4, one stays
  (break-back: `>= 1`); haemophilia; not against another class or toggled off; an old save (break-back: no migration).
- `src_new/tests/test_kill_alarms.lua`, "pariah-accelerate-window": tree, shield, box on the real gain path; the tree once
  per voyria and the 4 s shield over repeated gains; paralysed; another class (break-back: the window branch removed).
- `tools/test_pariah_sim.py`, `OpponentModelKnobs`: ginsengFirst needs a known order (break-back), ADAPT with `herb=false`
  is ADAPT3 fight for fight, the herb pick changes stings, ADAPTR's stall only with `stall` > 0.

Live checks 510-516 (`docs/live-checks.md`).

### Review fixes (2026-12-18)

The review of f797535b9 found no HIGH. Fixed, each tested and broken back:
- MEDIUM: the pariahDefence restore was gated on the setting, so switching it off while a name stood raised left it
  raised until a set switch. The restore runs on every cure of a raised name; it sends nothing when the value is the
  set's own (test "switched off while voyria stands raised", `test_curingset_priorities.lua`).
- LOW: the window's tree refuses while entangled, webbed, impaled or transfixed (`Algedonic.TREE_BINDS`, which
  `killShield` now reads too) and with dead tattoos (`ataxiaBasher_tattoosDead`), and goes once per voyria
  (`ataxiaTemp.pariahTreeDone`, cleared at the voyria's cure), not every 2 s.
- LOW: with a Pariah as target and no hit, `facingClass()` names "Pariah" and any voyria fired the window. Now it needs
  a Pariah's hit on us in `Algedonic.PARIAH_HIT_WINDOW` = 10 s (a model choice): `classDetect.noteHit` stamps `hit.at`
  (class_detect/001), `Algedonic.pariahHitRecent` reads it (test on the real noteHit with a captured trace line).

The maintainer's rule of 2026-12-17 ("Yes for all classes": a piece fixed by an earlier rule may move when
`ataxiaOpponent.confident`), applied to the Pariah round's fixed pieces:
- Group lock order (`pariah.groupLock`, pariah/002): with his learned order the missing pieces go the one he cures
  LAST first; the row says `(pieces by his learned order (MODEL conf x))`. Sim (`--knob reorder=true`, fork group,
  100 x 3, mates 0/3/1.5): identical in every cell, because the modelled victims rank asthma, impatience and paralysis
  as the fixed order does. Shipped under the maintainer's rule; neutral in the MODEL.
- Solo pressure traces (BEAR, SERPENT, NEST, JACKAL after the kill pieces): NOT moved. Sim (`--knob reorder=true`,
  ADAPT, 200 x 3): no change with our order; against a ginseng-first victim slower on 7 of 8 rows (Monk 37.1 s to
  38.7 s, Runewarden 42.8 to 44.8; Serpent faster; MODEL, UNCHECKED). The knob stays in the sim, off.
- Already moved by the model: the plague (herb pick, from his learned order) and NEST (FITNESS habit). Pyramides first
  while paralysed is a game fact (AB 2880), not a rule, and stays.

## Pair across herbs (2026-12-18)

The rule and the census: `kb/mechanics/foundations.md`, "Pair across herbs". A moment gives two afflictions: the trace's and the
stung plague. JACKAL's asthma and REBBIES are both kelp, so while paralysis is under 0.70 `pariah.pairPlague` (`001`) stings the
next plague of the cure order instead (pyramides on the test board); with paralysis held rebbies stays. The trace's own affliction
counts as held at the rule's bar of 0.70 (`heldAtBar`), not at `has`'s 0.30: with asthma at 0.50 the trace may still land it, so the
rule is asked (the review of 2026-12-18). Every plague the target lacks is a candidate, in the order `pickPlague` gives them
(`pickPlague` takes a set to leave out), since mycalium and sandfever are both goldenseal. SERPENT is never asked:
bloodroot cures pyramides only after paralysis (AB 2880), so that pair is the deliberate buffer. In `sr` the sting toward a
VIRULENCE pair (`lockPairPlague`, `002`) is deliberate too and stays. `pariah.config.pairHerbs = false` gives the old plague.

**The simulation** (MODEL, UNCHECKED; `tools/pariah_sim.py --fork adapt --victim magi --victim serpent --runs 200 --knob
order=<order> --knob pairHerbs=0|1`, three seed sets, sand on), median kill share, old -> new. The other six victims die in every
cell (60 seeds a set).

| His cure order | Magi | Serpent |
|---|---|---|
| ours; ginseng first; goldenseal first | 74 -> 80 | 78 -> 80 |
| kelp first | 74 -> 70 (sets 69-77) | 74 -> 72 (sets 71-74) |
| bloodroot last | 94 -> 94 | 95 -> 94 |

With sand off kelp first reads 70 -> 72 and 72 -> 72, so that row is level within the spread of the sets. The simulator's port
covers JACKAL with rebbies only. The live table also names SKEIN's impatience (sandfever and mycalium are goldenseal), but the solo
route NEVER returns SKEIN (`want` in `pariah.decide` holds scorpion, bear, serpent, nest, jackal; `pariah.route` reaches skein only as
a step toward scarab or sun, which no list names, and `LOOP` never maps to it), so no solo round meets that row. Tests:
`src_new/tests/test_pair_herbs_classes.lua`. Live check 656.

## Dossier

The index `kb/classes/dossiers.json` reads this section (`tools/kb_dossiers.py`). Each bullet: text, then its source (Known/Believed/Unknown add `conf:` and, for Believed/Unknown, `ask:`).

### Strengths
- Two certain kills are built, solo and group: SCOURGE (thinned blood, haemophilia, pyramides and 200 bleeding at once) and voyria inside LATENCY (source: .claude/classes/pariah.md:42; kb/raw/abadmin/pestilence_scourge_2894.txt)
- VIRULENCE, LATENCY, BURROW, STING and INFEST say they bypass a shield (source: .claude/classes/pariah.md:23; kb/classes/shield.md)
- Aims at no limb, so parry does nothing against it (source: .claude/classes/pariah.md:423)
- Gives six truelock pieces (paralysis, asthma, impatience, weariness, slickness, anorexia) at 1.73 s a trace, one per action (source: src_new/scripts/levi_ataxia/levi/ataxia/ataxia/012_Group_Lock_Engine.lua)
- Most Pariahs go straight for the ACCELERATE kill (voyria inside LATENCY), not SCOURGE (source: .claude/classes/pariah.md:613)

### Weaknesses
- Needs one unbroken arm: most records say `Requires arms: 1`; with both arms out only VIRULENCE is left (source: .claude/classes/pariah.md:23; kb/classes/abadmin-vs-wiki.md)
- Voyria needs a 3-link chain, three plagues and a burrowed swarm first; two plagues at most denies LATENCY (source: .claude/classes/pariah.md:423)
- A shield raised between SCORPION and SERPENT breaks the voyria timing (source: .claude/classes/pariah.md:423)
- Cannot prone its opponent (classlead #419 quote), so no prone-based kill (source: .claude/classes/pariah.md:42)
- Its plagues are all eaten, and one herb eat takes one of the herb's afflictions at random: a victim who eats ginseng first strips flushings (source: kb/afflictions/catalog.md:100-126; kb/CONFLICTS.md)

### Delays it
- Eating ginseng for haemophilia or thinned blood, clotting, or a shield delays SCOURGE (source: .claude/classes/pariah.md:42)
- Leaving his sand costs him exposures, so each trace needs a sting less often (source: .claude/classes/pariah.md:423; kb/combat/pariah.md)
- Going indoors delays darkshade, which ticks only outdoors (source: .claude/classes/pariah.md:423; kb/combat/pariah.md)
- A passive cure, the tree or SHRUGGING before the second ACCELERATE delays voyria (source: .claude/classes/pariah.md:423; kb/CONFLICTS.md)
- Our set pariahDefence: immunity first, plagues cured before three stand, haemophilia early; in the simulator it slows ADAPT from about 26 s to about 43 s against a Monk (MODEL, UNCHECKED) (source: .claude/classes/pariah.md:628; src_new/scripts/levi_ataxia/levi/levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua)

### Known
- SCOURGE's record states `Pre checks: balance and equilibrium` (conf: BASE | source: kb/raw/abadmin/pestilence_scourge_2894.txt)
- VIRULENCE's record states `Requires arms: 0` with Pre checks, and bypasses a shield (conf: BASE | source: kb/raw/abadmin/pestilence_virulence_2883.txt; .claude/classes/pariah.md:23)
- The five plagues are each cured by an eaten herb: pyramides bloodroot, flushings ginseng, rebbies kelp, sandfever and mycalium goldenseal (conf: BASE | source: kb/afflictions/catalog.md:100-126)

### Believed
- Voyria is incurable from the second ACCELERATE (conf: MAINTAINER | ask: log:a Pariah ACCELERATE twice, then whether any cure takes voyria (live check 300) | source: .claude/classes/pariah.md:42; kb/CONFLICTS.md)
- Most Pariahs go for the ACCELERATE kill, not SCOURGE (conf: MAINTAINER | ask: log:our next fights against a Pariah, which kill he builds | source: .claude/classes/pariah.md:613)
- Darkshade held about 60 s outdoors by day kills, 22 s with a lightwall (conf: ANOTHER PLAYER | ask: log:a darkshade death with the time of each sunlight tick, by day and at night, live checks 301 and 570-573 | source: .claude/classes/pariah.md:42; kb/CONFLICTS.md)
- A passive cure takes voyria while LATENCY runs (conf: ANOTHER PLAYER | ask: log:a Pariah LATENCY on a target with a passive cure, voyria cured or not | source: kb/CONFLICTS.md)
- SCOURGE fired right after a BEAR trace in one prompt, though the record asks balance and equilibrium (conf: ANOTHER PLAYER | ask: log:SCOURGE sent straight after BEAR, and the kill line (live check 267) | source: kb/CONFLICTS.md; kb/raw/abadmin/pestilence_scourge_2894.txt)
- A learned cure order does not change the Pariah's best route: the route switch and the stall detector gained nothing in the simulator (conf: MODEL | ask: log:our Pariah fights with the model confident, kill time against a ginseng eater | source: .claude/classes/pariah.md:584)
- A shield blocks his ACCELERATE (conf: MODEL | ask: spar:voyria on us, shield up, his ACCELERATE line or its refusal (live check 513) | source: .claude/classes/pariah.md:156)

### Unknown
- Which trace exposes off sand (conf: NONE | ask: log:a Pariah trace chain off sand, which link exposes (live check 263) | source: kb/CONFLICTS.md)
- VIRULENCE's equilibrium cost at 2, 3 and 4 plagues after classlead #456 (conf: NONE | ask: game:AB PESTILENCE VIRULENCE | source: .claude/classes/pariah.md:377)
- BESTOW's channel time per plague (classlead #419, not live) (conf: NONE | ask: game:AB CHARNEL BESTOW | source: .claude/classes/pariah.md:377)
- Whether the victim's cures should weigh in the kill factor (conf: NONE | ask: spar:a Pariah round with a ginseng eater, SCOURGE vs voyria count | source: .claude/classes/pariah.md:42)
- When his tree was last used (the model gives a median gap only), needed to time SERPENT to it (conf: NONE | ask: maintainer:Should ataxiaOpponent give the time of his last tree and passive? | source: .claude/projects/opponent-model/README.md)
