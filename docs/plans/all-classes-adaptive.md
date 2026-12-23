# Every class: adaptive solo, group truelock, live-first (plan, 2026-12-17)

Owner: the PM session (`achaea-cf`). Claim: `all-classes-adaptive`. This page is the one home of the program; each class's
own facts stay in `.claude/classes/<class>.md` and `kb/`.

## Why

The maintainer, 2026-12-17: "Now apply all that logic to all classes, it will change all classes so make a plan, prioritize
and implement." "That logic" is what tonight's Pariah work taught. Each rule is the maintainer's words, with its date:

| # | Rule | Source |
|---|---|---|
| R1 | Every PvP offense is built twice: SOLO and GROUP. In a group, truelock first ("almost instantly with the right number of people"), damage second | maintainer, 2026-12-17 |
| R2 | Class work starts live. Pull the class's live data through the MCP, search its Changes and classleads, fix what changed at once, and keep that going | maintainer, 2026-12-17 |
| R3 | Classleads get implemented. Know the day, and change our systems to match the game at that time | maintainer, 2026-12-17 |
| R4 | A thrown envenomed handaxe ONLY fills a gap: an affliction the class cannot give with its own abilities but a weapon venom can. Only some venoms go on a weapon | maintainer, 2026-12-17 |
| R5 | A solo offense covers every fork and adapts. It is simulated before it is built | maintainer, 2026-12-16 |
| R6 | Use the maintainer's game knowledge as a graded source. Example: two ACCELERATEs make voyria incurable. Each such fact gets a live check | maintainer, 2026-12-17 |
| R7 | Every class builds ALL its routes to a guaranteed kill ("the kill factor"), not just two. Each moment the decision model picks the route whose kill condition is closest | maintainer, 2026-12-17: "in pariah class I would've done all routes that lead to a guaranteed kill" |
| R8 | Some kill routes are UNIVERSAL: they follow from an affliction, not from a class. Each class's route list includes every universal route whose pieces it can give, by its own abilities or by a weapon venom where it has a gap (R4). The first one: **darkshade stuck about 26 s kills** (2026-12-17: about 60 s outdoors by day, 22 s with a lightwall; `kb/afflictions/locks.md`). The record says outdoors ("Stay outside too long and you will surely die"), cure ginseng/ferrum; it is stuck with a "ginseng stack" of other ginseng afflictions. Our own defence already raises darkshade after 17 s (`004_Aff_gains_losses.lua`). The universal routes live in one table in the A1 engine | maintainer, 2026-12-17: "that applies to every class. Darkshade functions like that normally" |

The build rules from tonight's reviews apply to every class:
- one queue entry per round (`ataxia_roundDeliver`, `003_Queueing_Related.lua`);
- no hold that is silent or has no end: a time limit and one echo;
- a refused command never repeats without bound;
- a belief that changes our sends reads the tracker's state BEFORE another trigger of the same line has changed it (the Magi
  goldenseal fault, 2026-12-17).

## Stage A: shared groundwork (first; every class uses it)

| Step | What | Tier | State |
|---|---|---|---|
| A1 | **Group truelock engine.** One module with a per-class "piece table" (piece -> command, clock, cost, preconditions). It reads the target's afflictions, including those our groupmates give: check whether V3 records them, and add the intake if it does not. It picks the missing truelock piece, then the class blocker, then damage. It comes with a generic group simulator (N allies, each giving pieces at a rate). Every `sr` branch moves onto it, class by class, in stage B | Opus | released v4.7.720 |
| A2 | **Live-first gate.** A tool `class_fresh.py <class>` in tools (built, step A2) prints the `kbcapture` line for the class (AB of each skill, the class's own list commands, its classlead reports) and every Changes or classlead line since the last capture. A nightly in-game refresh (connected, idle, not in a wade) re-reads every ability record and classlead; the PM session imports | Sonnet | released v4.7.721 |
| A3 | **Classlead go-live tracker.** Each approved report that touches our code carries its planned change; when the game makes it live, the alert lists it | Sonnet | released 2257c37a |
| A4 | **Weapon-venom gaps.** A generated table `venom-gaps.md` beside the class pages in kb (to be built, step A4): for each class, the afflictions its locks need that no class ability gives but a weapon venom does (R4) | Sonnet | released v4.7.721 |

## Stage B: the classes, one wave at a time

Each class goes through the same steps:
1. live-first (A2);
2. forks from the records and our logs;
3. solo simulation;
4. group: its piece table on A1, plus venom gaps (A4);
5. coming classleads (A3);
6. build, with tests and break-backs;
7. the deep review;
8. release;
9. a page for the maintainer.

| Wave | Classes | Why this order |
|---|---|---|
| B0 (released) | Pariah phase 3, Magi review fixes (v4.7.718), Apostate phase 2 | already started tonight |
| B1 | Bard (group truelock; solo re-checked live), Magi group | the maintainer's priorities after Pariah |
| B2 | Serpent, Shaman, Runewarden (each spec), Blademaster | played often; locks with known kill routes |
| B3 | Monk (Tekura, Shikudo), Psion, Depthswalker, Dragon, Alchemist | played; have an `sr` today |
| B4 | Infernal and every class with no `sr` (Druid, Jester, Occultist, Paladin, Priest, Sentinel, Sylvan, Unnamable, Wildwalker, the elemental lords) | only if the maintainer plays them; otherwise only the defence side (threat matrix) |

Concurrency: at most four agents at once, and one full `ci_local` per agent.

**Cost:** one class wave took about 1.0 to 1.5 million agent tokens tonight (OURS: Magi phase 2 used 606 k and its four reviews
about 620 k; Apostate phase 1 used 452 k). That puts the program at roughly 15 to 25 million tokens across about 15 classes,
spread over several nights. The first time to verified value is A1 plus wave B1.

## What would change this plan

- A1 shows that V3 cannot see groupmates' afflictions and the intake is large. Then A1 becomes a stage of its own, before any
  `sr` moves onto it.
- The maintainer names the classes he actually plays now, or a different order.
- A classlead going live for a class lower in the list moves that class up.

## Progress

| Date | Step | Result |
|---|---|---|
| 2026-12-17 | plan written | this page |
| 2026-12-17 | A1 built (branch `allclasses`, not released) | the engine `ataxia/012_Group_Lock_Engine.lua`, the party-call caller intake (426, 428, 436), Serpent and Shaman on it (Apostate and Magi were in `apostfork`/`magifork`), the darkshade and voyria universal routes, the group model (its three adaptive rules built and OFF: the simulation found them slower), the simulator `tools/sim/group/`. V3 already saw party calls and symptom lines, so the intake was small: A1 did not become a stage of its own. `.claude/projects/group-lock/README.md` |
| 2026-12-17 | B0 Magi released | v4.7.718 (`xx` adaptive; RCA `docs/reviews/rca-magi-adaptive-2026-12-17.md`) |
| 2026-12-17 | B0 Pariah phase 3 released | v4.7.719 (voyria incurable after two ACCELERATEs, LATENCY for every class, lock-first `sr`, all kill routes) |
| 2026-12-17 | A3 released | classlead verdicts (211) and the go-live tracker, pushed 2257c37a |
| 2026-12-17 | A1 released | v4.7.720 (the group truelock engine, Serpent and Shaman on it; Shaman rounds one queue entry) |
| 2026-12-17 | A2 and A4 released | v4.7.721 (nightly refresh on the maintainer's character, `tools/class_fresh.py`, `tools/kb_venom_gaps.py`); live check 320 |
| 2026-12-17 | B0 Apostate | phase 2 in its last review (branch `apostfork`) |
| 2026-12-17 | B1 Bard built (branch `wave-b1`, not released) | every kill route listed (`.claude/classes/bard.md`, "Kill routes (all)"); `zz`/`xx` take the closest (the fill route, the Sunset's slot: the simulator found v4.7.716 had not built the phase 1 model); `sr` on the engine, one queue entry, the engine charged on the game's run line; live checks 330-336 |
| 2026-12-17 | B1 Magi group built (branch `wave-b1m`, not released) | `sr` on the engine: the Magi piece table `mage/008_Magi_Group_Lock.lua` (resonance gives the pieces; MUDSLIDE covers three), the engine's several-piece command (`covers`, cost a piece), the finisher, then damage; charged on sent rounds; the simulator's Magi seat runs the real table (`.claude/classes/magi.md`, "Group truelock (`sr`)"); no handaxe (R4); the Kill routes (all) list; live checks 340-345; the engine's UNREACHABLE_DAMAGE (ON, the PM's decision: damage when allies are known and a missing piece has no known giver) |
| 2026-12-17 | B2 Runewarden built (branch `b2-rw`, not released) | every kill route of the four specs listed (`.claude/classes/runewarden.md`, "Kill routes (all)"); `sr` of Dual Cutting, Sword and Shield and Two Handed on the engine (`dwc_runie/009` piece tables, charged on the game's run line); every Runewarden round one queue entry (`runewarden` in `ROUND_DEFAULT_ALIAS`); classlead #378 planned; live checks 370-376. NOT built: the solo rounds' closest-route choice (R7) and its simulation (R5): listed as next in the class doc |
| 2026-12-17 | B2 Serpent built (branch `b2-serp`, not released) | every kill route listed (`.claude/classes/serpent.md`, "Kill routes (all)"); the solo simulator `tools/sim/serpent/` (ports `serpent/002` lock and darkshade modes, loads the shipped route module); `zz`/`vv` take the route the room allows (outdoors darkshade first, else the lock; the kill factor's darkshade/buffer lead), pure module `serpent/004_Serpent_Kill_Routes.lua`, `srroutes`; group spec checked, unchanged; classlead #406's SUGGEST line taken in both forms ahead of its day; live checks 350-353 |
| 2026-12-17 | B2 Blademaster built (branch `b2-bm`, not released) | `sr` truelock first: the finisher, then POMMELSTRIKE with the engine's strike (`blademaster.GROUP_SPEC`, `blademaster/005`; impatience by CHEST's hypochondria chain, a `setup` piece; the engine's `spec.watch`), then the damage leg prep; charged on the game's run line; every Blademaster round one alias (`ROUND_DEFAULT_ALIAS`); CLASS_GIVES Blademaster corrected (five pieces by strikes, impatience `slow`); the venom-gap page corrected (asthma, anorexia and slickness are strikes, `RECORD_GIVES`); the Kill routes (all) list. Solo adaptive NOT built: the class rework is announced for December (announce 5863), and no simulator of the class exists yet. Live checks 380-386 |
| 2026-12-17 | B2 Shaman built (branch `b2-sham`, not released) | the solo simulator `tools/sim/shaman/` (the REAL 028 under lupa; the Apostate victim): the code before it killed 0% in every solo mode (MODEL); three fixes, each a simulated fork: the class blocker read by its affliction, slickness first in the invoke slot, the solo swiftcurse weave with a bound (plus our curse line counting the charge down) -> `lock` 48% (MODEL, UNCHECKED); the adaptive route pick (52%) NOT built until live check 361 (does a plain curse spend a swiftcurse charge); group: slickness by COAGULATION on the engine (`groupSpec`, `cannot`), the coagulation refusal ends the repeat; classlead #451's longer line matches. `.claude/classes/shaman.md`, "Kill routes (all)"; live checks 360-368 |
| 2026-12-17 | B2 Shaman built (branch `b2-sham`, not released; review fixes in) | the solo simulator `tools/sim/shaman/` (the REAL 028 under lupa; the Apostate victim; in CI) with the review's charge model (only SWIFTCURSE <t> <curse> spends a charge: Zax's log): the code before killed 0% in every solo mode; now `shtz` 46% (the weave), `shlock`/`shbleed` 12% (the seal, slickness first, the blocker by its affliction), MODEL, UNCHECKED; the adaptive pick between them (50%) NOT built. Group: slickness by COAGULATION on the engine (`groupSpec`, `cannot`); one handler of the coagulation refusal (403); classlead #451's longer line matches and its text stays on screen. `.claude/classes/shaman.md`, "Kill routes (all)"; live checks 360-369 |
| 2026-12-17 | B1 released | v4.7.723 (Bard), v4.7.724 (Magi group, UNREACHABLE_DAMAGE) |
| 2026-12-17 | B0 Apostate released | v4.7.722 (RCA `docs/reviews/rca-apostate-phase2-2026-12-17.md`) |
| 2026-12-17 | B2 released | v4.7.725 (Serpent, Shaman, Runewarden, Blademaster; the shared slowed-round pick; the coagulation-refusal handler with two strikes) |
| 2026-12-17 | B3 started (branch `wave-b3`) | live-first: `class_fresh.py` FRESH for Monk, Psion, Depthswalker, Alchemist and (after its fix for a class with no wiki page) Dragon; 15 live AB lists captured; no ability changed (every gap between an AB list and ABADMIN is a specialisation or a pointer record: `kb/README.md`, "What a live `AB <skill>` list hides") |
| 2026-12-17 | B3 Depthswalker built (branch `b3-depths`, not released) | every kill route listed (`.claude/classes/depthswalker.md`, "Kill routes (all)"); `sr` on the engine: the reap's venom slot and an impatience step on its instill slot (depression toward hypochondria; curare never with depression), charged on the game's run line; CLASS_GIVES Depthswalker impatience `slow`; the group simulator's Depthswalker seat runs the shipped table (MODEL, UNCHECKED: Infernal + Psion 0% to 70% truelock); solo: each command its own queue entry, TOOROS only with the target alone; the solo route pick (R7) NOT built (no damage or mana-drain numbers: live check 419); live checks 410-419 |
| 2026-12-17 | B3 Alchemist built (branch `b3-alch`, not released) | every kill route listed (`.claude/classes/alchemist.md`, "Kill routes (all)"); `sr` and the new `zz` truelock first on the engine (`class_things/007_Alchemist_Lock.lua`, pure, loaded by the group simulator's new Alchemist seat): TRUEWRACK pairs from two humours, INUNDATE phlegmatic at 8 (the simulation's choice), REAVE on a truelock; one alias a round (`alchemist` in `ROUND_DEFAULT_ALIAS`); charged on the game's run line; copper first into a shield (classlead #497); CLASS_GIVES Alchemist gives impatience and weariness. Simulation (MODEL, UNCHECKED): solo truelock 0% -> 58%, every group cell as fast or faster. Live checks 420-429 |
| 2026-12-17 | B3 Psion built (branch `b3-psion`, not released) | every kill route listed (`.claude/classes/psion.md`, "Kill routes (all)": DECONSTRUCT and EXCISE built, the bloodfire truelock in `sr`, FLURRY, darkshade and voyria not routes); the solo simulator `tools/sim/psion/` (the REAL 001 under lupa, the Apostate victim, in CI): the solo round now sends PSI TRANSCEND only at full transcendence (the old round fell from 70% to 11% kills if the game charges it below, MODEL; live check 403), excises on the fresh reading, and queues each command as its own entry (only the wield was queued); the route planner fork simulated and NOT built (faster at the default model, worse at a 6 s unweaving tick: live check 401). `sr` on the engine: `psion/003` (weave, preparation and free psionic slots; COMBUSTION's bloodfire for slickness, the engine's new `G.STANDS_IN`), charged on the weave's run line; CLASS_GIVES Psion corrected (impatience, weariness, anorexia, slickness); classlead #480 planned; live checks 400-409 |
| 2026-12-17 | B3 Monk built (branch `b3-monk`, not released) | every kill route of both specs listed (`.claude/classes/monk.md`, "Kill routes (all)"); `sr` of Tekura and Shikudo on the engine with an ally known (`ataxia/monk/005` piece tables; Shikudo's strikes by the form the round is in, Tekura's two MIND pieces; charged on the game's run line, alias path only); `CLASS_GIVES.Monk` stays paralysis and impatience (the review); a slowed Tekura round sends its attack (`unwield` skipped); every Monk round one queue entry (`monk` in `ROUND_DEFAULT_ALIAS`), the `bb` alias fixed; the group simulator's Monk seats (no cell slower, MODEL, UNCHECKED); classleads listed (none live). NOT built: the solo closest-route pick (no Monk simulator; the class doc says the first step); live checks 390-396; MIND IMPATIENCE waits for 2 afflictions stuck in a group too (the PM's ruling) |
