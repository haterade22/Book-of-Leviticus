# Mnemosyne Mod System

## Overview

Mnemosyne (the "tides of memory") is an endless tower-climb PvE mod in Achaea: each *ripple* is a fresh 4×4 room layout you fight through, choosing *boons* between waves, until you die or `WADE LEAVE` (there is no victory). This subsystem does four things as you play: (1) **reports run telemetry** — ripple depth, monsters, boss, ongoing effects, boons offered/selected, deaths — to an external community run tracker via HTTP POST; (2) draws a **per-ripple mini-map** built from the room exit graph, with click-to-walk; (3) keeps a **local run history** you can review in-client, plus an all-time affix library; and (4) can **auto-sweep the 4×4** — clearing each room and *pausing* (not stopping) at the boon screen with the basher left on, then **auto-resuming on `GO!`** once you pick a boon and wade, so a full climb runs hands-free. Everything lives under the `ataxia.mnemosyne` namespace and is driven by triggers on the game's Mnemosyne text.

This is distinct from the basher's Mnemosyne handling: the basher treats Mnemosyne as a **no-flee bashing area** (`ataxiaBasher.inMnemosyne`, trigger `351_Mnemosyne_Survey`), covered in the [basher safety-systems doc](../basher/05-safety-systems.md#no-flee-areas). This subsystem is the telemetry + mapping + history + auto-explore layer; the auto-explorer *drives* the basher (in manual mode) rather than replacing it.

## Key Files

| File | Purpose |
|------|---------|
| `mnemosyne/001_HTTP_Client.lua` | Serial POST queue, config helpers, gating (`_auto`/`_inRun`), health check |
| `mnemosyne/002_Reporter_API.lua` | One function per endpoint + in-memory run state (buffers, ripple, offered boons) |
| `mnemosyne/003_Commands.lua` | `mnem` command dispatch (config + manual endpoint overrides) |
| `mnemosyne/004_Parsers.lua` | Game-text parsers: block capture (force-finishes a wedged prior capture instead of dropping the new one), run pause/resume, `_extractMob`, monster capture, immediate boon-offer posting + enrichment |
| `mnemosyne/005_Ripple_Map.lua` | Per-ripple room graph (data model + movement/room hooks) |
| `mnemosyne/006_Ripple_Map_Window.lua` | Draggable grid widget, render, click-to-walk |
| `mnemosyne/007_History.lua` | Local per-run history + reports (boons/affixes/library) |
| `mnemosyne/017_Affix_Registry.lua` | `M.AFFIX_REGISTRY` (what our code does about each affix), the ripple's affixes with telemetry off, the spawn-on-kill hold, affix permanent afflictions (v4.7.511) |
| `mnemosyne/018_Magi_Kite.lua` | The Magi kite (v4.7.530): cast, step out (outdoors: fly, v4.7.531), come back below the escape line ([08-magi-kite.md](08-magi-kite.md)) |
| `mnemosyne/019_Go_Wade.lua` | `gowade` (v4.7.556): buffs from two other classes, the faceless coin, the portal and the wade, in one command ([09-go-wade.md](09-go-wade.md)) |
| `mnemosyne/020_Wade_Log.lua` | `wadelog` (v4.7.566): records each wade (class, stats, boons, ripples, limbs, what hit and killed us, the window's text of each death) for the analysis in `tools/wade_report.py` and `tools/wade_death.py` ([10-wade-log.md](10-wade-log.md)) |
| `mnemosyne/021_Death_Cape.lua` | `ataxiaCape` (2026-12-04): the death cape's last kill, count, stack (from GMCP `maxhp`) and reset time (180 s told, or measured); the `cape:` line on the boon screen; the pick that claims the RECOMMEND 60 s before the reset (`mnem capepick`). Rules and evidence: [kb/items/talisman-deathcape.md](../../../kb/items/talisman-deathcape.md) |
| `mnemosyne/027_Auto_Pick.lua` | `ataxiaAutoPick` (2026-12-17): `mnem autopick`, OFF by default: one `boon claim` of the advisor's RECOMMEND on each screen, or one line why it waits ("Autopick", below) |
| `mnemosyne/022_Wade_Stones.lua` | `ataxiaStones` (2026-12-14): WADE SKIP by itself (`mnem stones`): Lessers for Death's Demise on ripple 1, Classes, Legend on ripple 11; the stock from `ii stone` (trigger `mnemosyne/142`), the cast line (trigger `highlighting/059`), the run's uses on the run history ([12-wade-stones.md](12-wade-stones.md); the analysis: [kb/mechanics/wade-stones.md](../../../kb/mechanics/wade-stones.md)) |
| `mnemosyne/024_Boon_Use.lua` | `ataxiaBoonUse` (2026-12-15): the registry of the boons' own commands (RESTORE for Robust Restoration, and since v4.7.787 for broken limbs that no salve mends), the census of what each boon needs, the "no automatic use yet" line, `mnem use` ("The automatic use of a boon", below) |
| `mnemosyne/029_Cure_Watch.lua` | How much of each salve and elixir is left during the wade, and the alarm before one is gone (v4.7.787; [../supplies/README.md](../supplies/README.md), "The cure watch") |
| `mnemosyne/030_Wait_Sip.lua` | The sip in a wait for health or mana with no denizen here (v4.7.796; [07-explorer.md](07-explorer.md), "The sip in the wait"), the sip that cures with Physical Stimulant (`M._stimSip`, v4.7.822), and the sip for health that a recklessness hides from the server's curing (`M._hiddenSip`, v4.7.853; [the safety doc](../basher/05-safety-systems.md), "Told or not") |
| `mnemosyne/033_Basilisk_Gaze.lua` | `M.gaze`: a shadowy basilisk with four afflictions of the mind on us counts as a lock that forms (v4.7.853; `kb/mechanics/denizen-instant-kills.md`) |
| `mnemosyne/031_Room_Window.lua` | The Room window (v4.7.824, `mnem room on`/`off`): the rounds that we can take before the escape line, each denizen with its health, its known blow (`~`: from an earlier ripple) and what CONSIDER said of it, what each glance saw next door, and what is ready. `P.lines(width)` is its whole text |
| `mnemosyne/034_Sky_Rest.lua` | Against a boss who comes along at every way out: a walk to a room with an open sky and a rest in the air, and who it was that dragged us down (v4.7.854; [07-explorer.md](07-explorer.md), "A boss who follows") |
| `mnemosyne/023_After_Death.lua` | After a tower death (2026-12-14): curing on again after the rebirth, the CURING IS OFF warning, the first attack in the death room waits once; then a pause of 120 s in the rebirth's room and a glance down, and the sweep starts again, the rooms of the death last (`mnem explore afterdeath`, on by default since v4.7.801) ([07-explorer.md](07-explorer.md), "After a tower death") |
| `mnemosyne/024_Tender_Salve.lua` | A salve that hurts (2026-12-15): under a permanent tenderskin burning stays until its ticks cost one salve (a salve that takes one stack spends them), never below the escape line ([../curing/README.md](../curing/README.md), "Burning under a permanent tenderskin") |
| `mnemosyne/008_Explorer.lua` | Auto-sweep the 4×4 (drives the basher in manual mode); pauses at the boon screen with the basher left on, auto-resumes on `GO!` |

Script paths relative to `src_new/scripts/levi_ataxia/levi/ataxia/`. Triggers live in `src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/` (`001`–`016`, incl. `011_Ice_Slip` and `016_Run_Pause`); aliases in `src_new/aliases/levi_ataxia/for_levi/levi_062424/mnemosyne/` (`001`–`002`).

## Documentation

| Doc | Contents |
|-----|----------|
| [01-architecture.md](01-architecture.md) | Run lifecycle, event flow, run-state model, gating (`_auto`/`_inRun`) |
| [02-reporting.md](02-reporting.md) | HTTP client (serial queue, watchdog, error recovery) + Reporter API endpoints and payloads |
| [03-parsing-triggers.md](03-parsing-triggers.md) | Trigger→handler table, block capture, deterministic monster capture, `_extractMob`, boon claim/contemplate |
| [04-ripple-map.md](04-ripple-map.md) | Room graph build, grid placement, BFS pathfinding, the widget + click-to-walk |
| [05-commands.md](05-commands.md) | `mnem` subcommands and the `BOON CLAIM` intercept |
| [06-history.md](06-history.md) | Local run history, the affix library, and the `mnem boons/affixes/library/quiet` reports |
| [07-explorer.md](07-explorer.md) | The `mnem explore` auto-sweep: state machine, navigation, basher integration |
| [08-magi-kite.md](08-magi-kite.md) | The Magi kite (v4.7.530): below the escape line a Magi casts (stormhammer at 3+, staffcast at 1-2), steps out on the cast line (outdoors flies, sips, eats and lands, v4.7.531) and comes back; how it replaces the one-retreat rule and what it still obeys |
| [09-go-wade.md](09-go-wade.md) | `gowade`: the steps, the quiet wait before the 5 s wade, how curing comes back, the coin |
| [10-wade-log.md](10-wade-log.md) | The wade log, the local wade database, the report, the scheduled task, the review, and the way from a death to a tested fix (with "Release a fix"): what each row means, how pieces become one wade, what the numbers do not say |
| [../../../kb/minmax/README.md](../../../kb/minmax/README.md) | The min-max database (`tools/minmax_db.py`): attacks, boons and depth from our wades, kept in git; the page `min-max.html` |
| [11-class-synergy.md](11-class-synergy.md) | Boons that fit a class (GENERATED by `tools/boon_synergy.py` from `class-synergy.json`): the score part `fits <class>` of the boon screen, every row with its evidence, Forgeweaver by armour |
| [13-boon-use.md](13-boon-use.md) | What each boon needs from us and whether we do it (GENERATED by `tools/boon_use.py` from `boon-use.json`): the GAPS first, each use quoted from the code |
| [12-wade-stones.md](12-wade-stones.md) | The wade stones: the plan's rules, the send moment and its hooks, the state, what is not known yet |
| [00-reference-from-claude-md.md](00-reference-from-claude-md.md) | The 180 KB reference that was the Mnemosyne section of `CLAUDE.md` until 2026-11-13, moved verbatim. Not yet reconciled with the files above: where they disagree, check the code |

## Persistence

Config lives in `ataxia.settings.reporting` (`enabled`, `contemplate`, `token`, `url`, `debug`, `mapEnabled`, `quiet`) — saved inside the main `ataxia` settings file via `ataxia_saveSettings()`, no new disk file. **Run state is in-memory only** (`ataxia.mnemosyne.run`); on load it re-syncs via `/run_exists` (the server is the source of truth). That was aspirational until v4.7.299 — the table sits under `ataxia`, which is saved wholesale, so it really did come back from disk; `M._clearStaleRun()` (called from `ataxia_loadSettings`) is what makes the sentence true. The **local history** (`ataxia.mnemosyne.history`) is persisted to its own file, `<profile>/mnemosyne_history.lua`, which since v4.7.599 holds only the open climb: the closed climbs go to `<profile>/mnemosyne_archive_s<season>.jsonl`, one file for each season (see [06-history.md](06-history.md), "The archive"). The boon catalogue has its own file too, `mnemosyne_boons.lua`.

## The automatic use of a boon (2026-12-15)

The maintainer: *"I want all boons that we know about to be incorporated into our system to be used automatically when they should be
used."* The advisor had recommended Robust Restoration while no code sent RESTORE.

**Where a use lives.** A boon that changes a class's attack: that class's round (`basher/002`), behind its flag in `004` `M.BOON_FLAGS`. A boon
whose command belongs to no class round: one row of `U.RULES` in `024_Boon_Use.lua` (boon, flag, command, cost, mana reserve, blocking
afflictions, and `due(rule, kind)`, which says when it pays and why).

**The engine of a rule** (`024`). `U.ready` asks, in this order: the boon held, the tower, `mnem use`, a pause, refused in this ripple, resting
after lapses, an answer still open, 10 s since the last landed use (a wait or a step; 6 s in a fight), the blocking afflictions, the mana (100,
and 100 more for each broken limb: ASSUMED, plus the server curing's own floor of 45% of our maximum, below which it stops clotting and focusing), the escape (`ataxia_escapeOwnsEq`, all eight reasons), then `due`. Every
refusal is a `boon use` row of the decision log, once for each reason. Four places ask it:

| Kind | Where | How it goes out |
|---|---|---|
| `wait` | the ground recovery (with the explorer and by hand), the funnel's and the hit and run's wait (`009` `S._boonWait`); not on the tick that ends a recovery. Never in the hover above the swarm's room (a compromised hover's escape tumble waits on the equilibrium) and never behind a last stand's shield (its re-raise needs the equilibrium): tier 1 review, 2026-12-15. Not in lava, while a tumble lands or a retreat is queued, nor during the basher's phial, dissect or Magi-kite holds | `queue add eq <command>`, with balance and equilibrium up (`add`: an entry of somebody else stays) |
| `step` | a clear room before the sweep's step or the brazier pull (`008` `M._engageHold`, hold `boonuse`): at most 2 for each clear, 6 s for each | the same |
| `clear` | a clear room with the explorer off (`genrunning/004`) | the same |
| `round` | a fight (`basher/001` `ataxiaBasher_assembleAttack`): a rider round below the class cure | `queue addclearfull freestand <command>`, replayed until it ran, at most 5 s |

**Three answers, three handlers.** LANDED: the cost line within 0.5 s of the run line, the fire line, or our equilibrium down 0.5 s after the run
line; in a fight the round holds those 0.5 s (`U.answerOpen`), so that no attack of ours spends the equilibrium first. REFUSED: it ran and took no
equilibrium; two in a row and the rule rests until the next ripple (the map's number; a new run starts it again: `004` `M.clearBoonFlags`). LAPSED: no
run line within 3 s, and no resend before that; three in a row (or a round replayed for 5 s) and it rests 20 s. An answer whose timer was lost (a
reload) holds the rule 4.5 s at most. In a fight the line is the escape line + 20 (+35 with two afflictions), at most 70%, so Echo of
Nemuritoaure's raised line (55) does not make it 90. A lapse clears only our stamp; a RESTORE still queued then is judged when it runs, and it never outlives
an escape (each escape of 009 opens with `cq all`) or a fight (each attack round is `queue addclearfull`).
Other senders of RESTORE (the limb counter's `slc prerestore`, `self_limb_tracking/002`; the PvP lines of `004_Aff_gains_losses`) are not ours, but
their run line counts as a use while the boon is held. The numbers of RESTORE and why: `kb/mechanics/mnemosyne-boons.md`, "Robust Restoration".

**Broken limbs (v4.7.787): the one rule that needs no boon.** RESTORE heals every broken limb for anybody. On 2026-12-21 the mending ran out under Ricketts, both
arms were broken, and the game refused every attack and every RIFTEAT. The rule `U.RULES["Broken limbs"]` has a question (`held`) instead of a flag. In a fight
it goes ahead of every card and rider, as `queue addclearfull eqbal restore` (on a broken leg no `freestand` entry runs), when both arms are out or a broken leg
keeps us prone for 4 s; a damaged or mangled leg keeps us down whatever RESTORE does, so then it does not go. In a wait or a clear room any broken limb is
enough after 8 s. With no mending left (`029`, the cure watch) both wait 0.5 s. Mana reserve 5%, not 45%: without arms we do nothing else. Refused twice, it rests
15 s, not the ripple. The clocks (`ataxiaTemp.limbAt`) start at the game's affliction event (`U.limbClock`). **It asks the price first** (`limbsAfford`): 2.14 s for one limb to
7.14 s for four, times the damage rate (`ataxiaBasher_incomingRate`); at or under the escape line afterwards we leave instead, and with no way out (`noWayOut`: the
swarm is off, or `S._escapeRouteReady` says no) it goes at any health, also while DYING FAST. Nothing hits us: it goes. In a round with a salve left the game must have refused an attack (`ataxiaBasher_weaponRefused`): a class that attacks
without arms goes on. Two rules share the command: the newest stamp owns the answer (`ownerOf`), and it answers both. Numbers: `kb/afflictions/limb-damage.md`, "RESTORE".

**What the boon screen says.** `boon-use.json` has one row for each boon (`13-boon-use.md` is its page; the gate is `tools/boon_use.py --check`). An offered boon
that needs use and has none gets one line, `no automatic use yet: <what is missing>`, and the RECOMMEND line repeats it. Only a boon whose worth is truly
zero without a use that we lack (`loss: whole`, code `G`: an attack, a heal or a pull that a round must send) loses points; a boon with any passive or manual
worth (`loss: part`: a defence our profile keeps, a stance or armour the player sets, a one-off by hand) keeps them and gets only the line
(tier 1 review). `U.score` takes its positive points away (the category under its own name, so the bands count it once), keeps a cost and a combo's
points, and makes it Costly in the bands unless a combo is left in it. No line while its defence (`def`) is up, or while the spirit that it names is attuned. A boon with no row
(Season 3) says that nobody has checked it and keeps its points; so does one whose text the game changed in more than its numbers.

A boon that would stop us walking ("You can no longer move normally": Boulder) is BLOCKED in `014` (`r.noMove`, read from the text), never the
RECOMMEND, as the sweep and every escape walk. A boon whose use waits only for a setting of the player's counts as used once it is set (`024`
`SETTING`: Vitalising Tincture and `ataxia.mnemosyne.tinctureCmd`).

**Stage 2 (2026-12-15).** Mind Palace was the registry's second rule until 2026-12-24: our own first attack ends the curseward, so LEVI does not cast it
any more (`kb/mechanics/mnemosyne-boons.md`, "Mind Palace"). One gap of `WAIT_GAP` s holds every equilibrium spender in a wait (`024` `U._eqGap`). Homebound rides home at the panic
floor through the Seclusion path of `009` (`S._seclusionReady`, `S.homeReturn`: the hermit first unless spent; the same state, holds and
timeout; not in the raido's room; not speechless, petrified or with a lacerated or slashed throat, `S.SPEECH_BLOCKS`). Both are ON by
default (the maintainer, 2026-12-15; the numbers: `kb/mechanics/mnemosyne-boons.md`, "Homebound and Seclusion: worth and cost");
`mnem use homebound|seclusion off|sketch` (`ataxia.settings.homeboundReturn` / `seclusionReturn`: `false`, `"sketch"`, nil = on). A
return waits for our balance in the free queue, and while balance or equilibrium is down (`S.RIDE_MAX`, 8 s at most) and 1 s after, no
retreat, tumble or `cq all` of ours goes (`S.rideWaits`, v4.7.808; 2026-12-21 11:54:52); a stun, a web and a sleep count as the balance does, and the tick moves nothing meanwhile (`S.rideInFlight`, v4.7.846).
A move of ours that replaces it in the free queue ends it (`S.rideReplaced`, asked by `S._queueMove` and the explorer's `M._queueMove`).
**The landing is home, not the next room (v4.7.846; our death of 2026-12-22 16:42:52):** `S.onSeclusionRoom` takes a room as the landing when it is named "Wading the Mnemosyne", or has the number that the raido or the hermit was laid under (`S._homeHere`). The game's line of the raido (trigger `mnemosyne/175`) and the prose `You see a single exit leading down.` (005 `MAP.onExitsLine`) prove it too, and under dementia only they do. Any other room is an ordinary arrival, and a return that waits stays alive there.
**A refused return goes again (v4.7.846):** trigger 175 gives the game's lines to `S.onRideLine`. When our own entry ran and a refusal follows within 0.25 s, the return is queued again at once, at most 2 times (`S.RIDE_RESENDS`) and not after `S.RIDE_MAX` s. One that was refused, or never ran, is not spent (`S._rideGiveBack`, at most 2 times in a ripple; a hermit that may still wait stays spent, because its landing has no known line).
**What is laid** is `ataxiaTemp.raidoRipple` / `hermitRipple`, the number of the ripple. A package reload keeps it in the same ripple (`MAP.reset("load")`, 008 `M.onRippleReset`); a new ripple and a new visit clear it. A restart of Mudlet loses it: no return in the rest of that ripple.
One that does not land holds the sweep and the player's ESCAPE `S.SECLUSION_WAIT` (3 s, one balance), then
ends its own attack hold and escape mode (unless another escape armed its own since), and the panic tumble follows after the 2 s
emergency clock. The explorer lays the raido and the hermit on the descent (it is sent as `d`: the
check reads `MAP.normDir`), each as its own entry in the free queue, then the step; while the setup is queued the move timeout counts the
balance as waiting too, a retry re-sends the setup only if the game's `Running queued ... LVMOVE` line has not shown that it ran
(`ataxiaTemp.mnemSetupRan`), and `M.onRippleReset` arms them again (`008` `M._exploreMove`). An
immunity to an affliction that hurts only some classes scores nothing for the others (`014` `AFF_ONLY_FOR`: disloyalty and a loyal
creature; the screen says `disloyalty: Bard: no loyal creature`; `kb/afflictions/README.md`, "Disloyalty and our creatures").

**A new boon (the maintainer, 2026-12-19: "When you receive these, you need to automatically be updating our entire system for if we have these boons how does our bashing in wades change").** Each pasted boon gets, in the same release: its seed row, its raw text, and a `boon-use.json` row whose `why` starts "Bashing change:" and says what the boon changes in our wade bashing and whether we built it. A change we can build is built with its test (HANDLED); one that waits for a number or a decision of his is a GAP that names it.

**To add a use:** write the rule or the branch of the round, with its test; change the row in `boon-use.json` to HANDLED with the file and the words; run `tools/boon_use.py`.

## Autopick (2026-12-17, `027_Auto_Pick.lua`, `mnem autopick`)

The maintainer, 2026-12-17: "what is the command to have wades go on automatically (boon selection, etc?)", then "build the
autopick and keep it off by default". Until then nothing claimed a boon by itself but the cape's pick (which claims only to keep its stack).

**Off by default.** `ataxia.settings.mnemAutoPick` is `true` only when the player types `mnem autopick on`; unset (every save, every
new install) and `false` are off, and no migration sets it. Off, it sends nothing and prints nothing at a screen.

**The claim.** 004's offer capture opens autopick's screen (`A.onScreen`, beside the cape's). The advisor's summary (014
`M.offerSummary`, also its second pick) calls `A.onAdvice` with its ranking after its block; `mnem advise` (`noRecord`) never
claims. One tick later (`tempTimer(0)`: trigger 130 runs the advisor's second-pick summary BEFORE the cape re-arms, so the
decision waits for the rest of that trigger) `A.decide` takes 014 `M.recommendOf` of the advisor's own ranking (bands or today's
sort, Star of Winter, the health anchors: no order of its own) and sends one `boon claim <X>` through the BOON CLAIM alias, as a
claim by hand, with one line `AUTOPICK: claims X -- <the advisor's top three reasons> (score N)` or `(band N <kind>)`.

**It waits**, one line `autopick waits: <reason>` and one decision row (system `autopick`) per reason, when: a hit on us came less than `FIGHT_QUIET` (5) s ago AND a denizen is in the room (v4.7.793: `M._denizenCount() == 0` in the holding room or after the last kill ends the wait; basher/003
`bashStats.lastIncomingAt`, not our own bleeding) -- looked at again every `RECHECK` (5) s while the screen is open; no
clean RECOMMEND (every option `r.blocked`: a conflict, inert, band 0; or redundant); a permanent harm in the RECOMMEND (014
`M.harmOf`, the rule of every automatic claim of 2026-12-09); the advisor is not sure (no description of the RECOMMEND, or a tie with
the next option: the same band and inner points, or the same score and anchor in today's sort, where the alphabet decides); the
RECOMMEND is not an option of the open screen; a claim was already sent for it (by hand, by the cape, or ours).

**The cape's pick is the backstop (v4.7.857).** Until then the cape's timer owned the screen, and autopick waited until 60 s before the stack's reset: seven screens of 192 s,
22 of the 74 minutes of the Blademaster wade of 2026-12-24 (OURS). That wait gives a player time to read; with autopick on nobody reads, and a claim at once leaves about 235 s of the stack, not 59 s. So a clean RECOMMEND
is claimed at once, and the claim ends the cape's timer (021 `C.onClaimSent`). On each screen that autopick leaves (no ranking, all blocked, a harm, not sure, not on the screen, a refused
claim) the timer runs on and the cape claims as before. A second pick arms it again, and autopick's tick comes first. With autopick off nothing changed.

**What an early claim cuts short.** The game counts down from the claim: 11 to 13 s to GO! (OURS, 8 screens), so the wave starts about 17 s after the screen, as it always did without a cape stack.
Autopick does not look at health, mana or afflictions, and never did: at its 106 claims in our decision logs to 2026-12-24 health was 87% or more and mana 84% or more (OURS; afflictions are not in those rows). The
wade stones go between the claim and GO!, Forgeweaver's armour changes at GO!. One screen keeps the wait for the cape: a red `STILL THE WADE` banner (food, 014 `M.foodBanner`; a cure that is
out, 029) with a cape stack up. `WADE STILL` is for a boon screen or a shrine (not tried after a claim), so the player keeps those minutes (027 `redAlarm`). Without a stack autopick claims beside the banner, as before.

**Where a screen's ~5 s goes (log of 2026-12-21, OURS: screen up 10:26:18.7, `boon contemplate` 10:26:22.96, `boon claim` 10:26:23.58).** Not `FIGHT_QUIET` (the last hit was 6.9 s before the advice). It is the advisor's own `M.BOON_FILL_IDLE` = 4 s (004, `_offerAdvice`) plus one contemplate answer. A shorter idle with autopick on would save about 2.5 s a screen, but the idle guards the single capture slot; not changed.

**A reroll first (v4.7.832; the maintainer, 2026-12-23: "Sometimes I see one I like and select that and then boon reroll to get another set ... IF we dont have good boons try
a boon reroll. We tend to keep them a lot").** The advisor writes `ranked.reroll` and `ranked.rerollWhy` (014 `M.rerollAdvice`; it judges by the bands in both orders). When it is true, `A.reroll` sends
`boon reroll` instead of a claim or a wait, also on the second pick of a boss screen. Not in a fight, and not while the cape's stack is about to end. A claim by hand or by the cape while the reroll waits for its set ends autopick's part (v4.7.857). The new set opens a new screen with the
same pick number (`ataxiaTemp.mnemLastPick` tells the advisor that one pick is left, until GO!). No new set in 4 s, or `You have no boon rerolls remaining.` (170): the set that stands is
claimed from. The rule and its numbers: `kb/mechanics/mnemosyne-boons.md`, "Boon rerolls".

**One claim a pick, stamped on the answer.** The screen's state goes `open` -> `sent` at the send, and `claimed` only on the
game's `A fulgent eddy falls still.` (077; or no answer in 4 s, which 004 counts too). `No such echo of power lingers for you to
claim.` (126) for our claim makes it `refused` with one line, and nothing is sent again on that screen. A claim that is not ours
makes it `other`. A second pick (`Claim another boon.`, 130) is the game's own request: one more claim, of the options left. A new
screen (other names, or the same names after a claim) gets its own claim; a re-print of the open screen is the same one. GO!, a
pause, a run's start or end, and leaving the tower close the screen. Session state only: `ataxiaTemp.autoPick`.

**Not covered.** Nothing sends WADE after the claim: the wade goes on when the player wades (the explorer resumes at GO!). Tests:
`src_new/tests/test_auto_pick_2026_12_17.lua` (the live screen of ripple 10 from `kb/raw/live/boon_claim_refused_2026-12-03.txt`).
Live checks 480-482.

## The boon advisor's kind bands (v4.7.644)

`014_Boon_Advisor.lua` ranks an offer screen in one of two orders. **Today's sort**: the score of `M.scoreBoon`, highest
first, ties by name. **Kind bands** (decided by the boon debate and approved by the maintainer, 2026-12-08; the plan,
its replay and what was built: [docs/plans/boon-bands.md](../../../docs/plans/boon-bands.md)): the KIND of a boon sets its
band, and the score orders the boons inside one band.

| band | kind | who |
|---|---|---|
| 0 | Dead | conflicts with a held boon, inert, Death's Demise / Gravedigger beside the other, an immunity we already have with no other parsed benefit, a permanent confusion without its immunity (`eqLock`, below). Sets `r.blocked`, so it never takes the RECOMMEND |
| 6 | Lives | Star of Winter, above everything in both orders, also beside an echo of Death's Demise (the maintainer, 2026-12-15). Not when its text no longer says "additional life", and Costly with a permanent cost |
| 5 | Health | Death's Demise before ripple 15 (the maintainer, 2026-12-21: from ripple 15 the first copy is band 1 and -50, `DEMISE_BEFORE`), its echoes at any ripple, Gravedigger at any ripple, also after a death (the maintainer, 2026-12-22: "gravedigger is amazing at all levels") |
| 4.5 | Restoration, hurt | under `restorationLowAt` (50%) health |
| 0.75 | Restoration | not hurt: it restores once |
| 0.5 | Costly | a permanent affliction we are not immune to, no moss/potash healing, lost shields, a bad class fit |
| 4 | Legendary | rarity legendary |
| 3 | Defence | category Defence; Maklak's Promise with its escape-wall part |
| 2 | Immunity | an immunity that we do not have (or one that ends a permanent affliction of this run) |
| 1 | Other | the rest |

**The line of a top pick (2026-12-15, `M.anchorLine`).** Under the options the screen says the fact that decides Death's Demise (first
copy), Gravedigger or Star of Winter: the cape's stack and the chance of a second copy, or, after a death, the kills that the cape needs to
pass the boon's own number (133% in its text gives +33%). It reads `ctx.cape` = `ataxiaCape.outlook()` (021): the stack and our deaths in
this climb (`history.deaths`, one count a death from 023, forgotten at the confirmed end). Nil without a cape kill this session: then
nothing is said and the order is the same. The numbers of the comparison (the cut at ripple 15 is the maintainer's word, not theirs):
[kb/items/talisman-deathcape.md](../../../kb/items/talisman-deathcape.md), "Against Death's Demise". The cape's automatic pick (021)
claims the same RECOMMEND, and its row says so when that is Death's Demise, which ends the stack. The Lessers stone (022) stays as it
was: at ripple 2 Death's Demise is level with the cape over the wade and ahead at its end.

The tests run in this order (first match). **Inner** = the score less the category part and the Death's Demise /
Gravedigger top tier; in band 4 also less a legendary/divine/mythical rarity and its cancel. **Moves** (clipped -1..+1, any -1
wins; 0, 0.5, 0.75, 4.5, 5 and 6 never move): our wades' verdict (wade_stats, sure >= 0.90, held in >= 10 wades) good +1,
bad -1 (on band 1, which has no band below: -30 inner and no move, and its -1 still blocks every +1; not when the boon
ends a permanent affliction); Obligate Carnivore not held +1; an
immunity that ends a permanent affliction we carry +1; band 4 never enters band 5 (+30 inner instead). No stat band (the
maintainer, 2026-12-09: a stat boon moves up only through a good verdict).

**How the band is read.** From the `why` texts of the score's parts (`bandTag` in 014): the same texts that the debate's
replay classified. The category part is any of Defence, Offence, Utility, AOE, the empty category `""`, "category
unknown", or the text of the boon's own record category. Only a GAIN (`+N% ...`) is an other benefit; a weakness
(`-N% X weakness`) is not. The Lua and the Python reference agree on 5,426 of 5,442 replayed screens; the 16 others are
the category fix of the review of v4.7.644 (the reference keeps the 10 points of an empty or AOE category inside the band):
`docs/plans/boon-bands.md`, "Parity". A new score part whose text a band depends on needs a row in `bandTag` and a test
in `src_new/tests/test_boon_bands.lua`; the tests there also run the real scorer on real boon texts, one per band.

**A claim by hand of a boon that is a danger asks once (v4.7.859, `M.claimHeld`, `mnemosyne/004`, asked by the alias BOON CLAIM).** For `r.eqLock`,
`r.noMove` (Boulder) and `r.manaIsLife` (Font of Creation) the first claim is not sent; the same claim within `M.CLAIM_AGAIN` (10 s) goes. Any other
block holds nothing. Tests: `test_claim_held_2026_12_24.lua`.

**Permanent confusion is blocked (`r.eqLock`, 2026-12-14; deaths 2026-12-10 15:49 and 17:36, Meathead).** `M.scoreBoon` reads the
boon's own text (`M._permanentAffsFrom`), so any boon with that cost is blocked, not only Meathead. It is red, `DO NOT TAKE`, last in both
orders and never the RECOMMEND, and its flag names the lock: one disrupt, then no equilibrium until death
([kb/mechanics/mnemosyne-boons.md](../../../kb/mechanics/mnemosyne-boons.md), "Permanent confusion"). It is free again when a held boon gives the immunity
(Hyperfixate). With Hyperfixate on the same screen the PAIR still forms, the immunity first. With Meathead already held, Hyperfixate scores +35
("ends the permanent confusion of Meathead") and moves from band 2 to band 3: above the other immunities and beside Defence, below
Legendary. The order of the other boons did not change.

**The verdicts and pick counts** come from the analysis: `tools/wade_report.py` writes `bstat` into
`<profile>/wades/insights.json`, `020 R.boonStat` reads it. No analysis file: no moves, and no `taken N of M` on the rows.

**The setting.** `ataxia.settings.mnemBandRank`: `true` = bands, `false` = today's sort, unset = **the live trial**,
but only where the wade analysis runs: `M.bandRankOn` returns `false, "default"` (today's sort; no draw, no counter, no
`band` row, no "Boon bands trial" line) unless `insights.json` holds `bstat`; that test decides only a NEW draw, a wade's stored arm is read first; a wade whose first screen was "default" stays default (`history.bandNoTrial`, one decision a wade) (the maintainer's decision, 2026-12-08; only
his machine writes it, and another player who installs the package from GitHub has none). `mnem bands on|off|trial`;
`mnem bands` says which. Unset is the shipped state, so existing saves join the trial with no migration. In the
trial each wade draws its arm at its first offer screen, in pairs inside (class, season): on, off; then off, on (draws
0, 3, 4, 7, ... are on). ONE WADE, ONE ARM: the counters (`history.bandTrial`) and the wade's arm (`history.bandArm =
{ run, arm, rippled }`) are in the run history, and a draw writes the history file at once, so a crash or a reimport at
the first screen finds the same arm and counter. The arm belongs to the local run number. When that number changes with
no start line (004 `onRipple`: a resume whose pause ran out, a missed start line), 007 `_historyNewRun` asks
`M.bandArmCarry`, which moves the arm to the new number if this session's screen used it or if no ripple was seen under
the old number (`rippled`, set by `_climbMark`); a start line (002 `_startLocal`) never carries it. A resume (004
`onRunStart`) clears `M.run.bandRankRun`, so a screen of the paused climb does not count as `used`. `M.run.bandRank` is
the screen's copy (`_resetRun` clears it). The trial never writes the setting. The screen says the arm once a wade, and again after a reload
(`Boon bands trial: ...`). A cape claim (021) that runs before the summary draws the arm itself. A screen inside the tower with `run.active` still false (after a reload) is a wade too, and writes its row. `mnem advise` draws no arm, writes no band row and does not replace `M._lastAdvice` (the cape's path 1 reads it), and the wade database keeps a screen's first row and none after its claim. A summary writes its row only when its list is the open screen (`run.lastOffered`), so a summary that a BOON REROLL outlived writes none. The CONFIRMED end line (004 `onRunEnd` calls 014 `M.bandArmEnd`; `mnem end` / `_endLocal` and a WADE STILL are no end; `_endLocal` keeps `bandRankRun` through its reset, so the next ripple carries the arm) marks its arm `ended`: it is then absent, and the next screen with the same number (a start line missed) draws a new one. KNOWN, NOT FIXED (older than v4.7.644): with reporting off, a WADE STILL before the first GO! AND before any claim, then a restart, gives the same climb a second arm (since issue #180 a recorded claim opens the climb record at ripple 0, so a climb with a claim keeps its number and its arm). The other way round, a pause at ripple 0 (before the first GO!) followed by a WADE after the pause ran out, or after a missed start line, can file the new climb under the old run number, with reporting ON as well as OFF, and in the same session (`M.run.paused`), not only after a restart. (Since issue #180 a pause of more than 48 hours, or one over a season reset, is known to be over: 007 `M._climbExpired`.) A climb mark at ripple 0 with no claim would fix the first case but breaks the resume: `mnemResumedAt = 0` and `deep < 0` is never true, so a new climb is filed under the old (even an ended) run number and inherits its held boons (tried in e183acac, reverted) A resume whose pause ran out, with a screen before the shallower ripple, keeps the old climb's
arm for the new wade and draws nothing (no counter moves): one arm still, one pair slightly uneven. This holds with reporting OFF, where the screen comes before the ripple line and sets `bandRankRun` again; with reporting on the clear at the resume (above) draws a new arm.

**The record.** Each judged screen in a wade writes a `band` row to the wade log (arm, the band RECOMMEND, today's
RECOMMEND, trial or setting); `tools/wade_db.py` keeps the wade's arm (`wades.band_arm`) and `band_screens`, and
`tools/wade_stats.py band_trial` with the report's "Boon bands trial" section compare the arms: wade ends per 100
ripples (a death, or a WADE LEAVE end, whose ripple counts as faced), quits, override rates on trial screens where the
two RECOMMENDs differ (followed when ANY pick of the screen is the arm's RECOMMEND; an all-dead side is skipped), a bootstrap over wades,
and the looks at 40 and 80 wades. A look is the FIRST 40 (or 80) trial wades by their start, a fixed sample with its own
intervals; EVERY look that the count has reached is evaluated (`looks`, each with `per100_ci`, `override_ci`, `stop`), `stop` is
true if any of them stops and `stop_look` says which, so a stop at 40 does not vanish at 80. The table's other intervals are
the running numbers of all wades (shown, they decide nothing). The maintainer decides from that page; the client changes nothing by itself.

**The cape pick** (021) calls `M.rankOffer` with no order: it follows the arm that the screen drew. With bands on and every option band 0 there is
no RECOMMEND, but the cape does not give up its stack. THE CLAIM'S RULES (the release session, 2026-12-09; they are for the cape's
automatic claim only, the RECOMMEND on the screen stays as the advisor ranks it): an automatic claim never takes a permanent harm
or ends the cape's life-steal when a harmless option is on the screen. (1) With no clean RECOMMEND it claims the first option in
band order whose block is a band block only (`r.bandBlocked`; 021 `bandZeroPick`), never one that `scoreBoon` blocked (a conflict
with a boon we hold), and says "every option is band 0; <name> keeps the cape stack". (2) `bandZeroPick` skips a harmful option:
a band-0 reason "pointless beside ..." (Death's Demise beside Gravedigger or the reverse: Death's Demise ends the cape's
life-steal) or a cost that we are not immune to (a part "costs ... and you are not immune", or the Costly tag: Inflammable with
burning immunity held is band 0 by "nothing new" and still gives permanent shivering). (3) When the chosen name is band 0.5
(Costly) and a harmless band-0 option exists, the cape claims that option, with the reason. With only conflicts or harmful
options it claims nothing, as before. (4) The armed notice ("claims ... in N s") shows that pick and reason before the claim, or "no claim -- <reason>" with the time
left. The rules read what `scoreBoon` writes (a flag "pointless beside", a part "costs ... and you are not immune"), so they hold
with the band ranking OFF too (the cape claimed Death's Demise beside Gravedigger in that order, also before v4.7.644). The pick is
the RECOMMEND if it is neither blocked nor harmful, else the first row that is neither, else (bands on) a harmless band-0 option,
else no claim. The summary's advice (`_lastAdvice`, stamped with `getEpoch`) is used only when it is not older than the open
screen (it is saved with `ataxia` and comes back at load), and only when it was made in the order that is on now, by the same source (`_lastAdvice.bands` and `.how`; `mnem bands on` after the summary, or `off` then `trial` before a draw). A cost cures (`r.costCurable`) only on a positive sign, "muddled further" (Tainted Grail, Sohtanate's Suffering), with none of "permanent", "perpetual", "incurable", "uncurable": every other wording is harm (Creville's Legacy, Matter Over Mind, and any new Season 3 text). The held boons (004 `_heldBoons`, test `M._heldRunOn`, also read by 015) count also in the reload gap (inside the tower, `run.active` false, the climb open and not paused; `06-history.md`, "What a reload and a pause do"), so Death's Demise keeps its "pointless beside Gravedigger" flag after a reload. The harm test is ONE function, 014 `M.harmOf` (part texts as `bandTag` reads them; a bad class fit and a cost that still cures, `r.costCurable`, are no harm); `bandNoTrial` is `{ run, ended, rippled }` and follows the arm's rules; `_endLocal` keeps the arm only inside the tower.

**Known rare cases of the trial arm (not coded; each needs two or more rare events; reviews of 38886b46).** (1) `mnem end` OUTSIDE the
tower does not end the history's arm or `bandNoTrial` (only the confirmed end line does): if the next wade's start line is also missed,
its number is the same, and the ended wade's arm carries into it. (2) A "default" wade (no analysis at its first screen) that has
ripples, then `mnem end` inside the tower or a pause that runs out, then a new number: `bandNoTrial` has no "used" flag, so it stays
behind, and if the analysis file appears in that wade the next screen draws a trial arm mid-wade. (3) A pause at ripple 0 also with
reporting on, in the same session (the trial paragraph above). (4) The held boons in the reload gap (`M._heldRunOn`): a climb whose
end line was missed (a disconnect at the final death) stays open, so a new wade whose start line is ALSO missed sees the old boons
until its first ripple; and a reload outside the tower with the saved `inMnemosyne` lists the climb's boons until SURVEY answers
(no boon screen is open then, so only `mnem combos`/`mnem goals` show it). The older gaps of the run state (issue #180) are fixed:
`06-history.md`, "What a reload and a pause do". The cost of each: one wade with the other arm's order, or one wade
counted in the wrong arm; the trial's verdict uses 40 or more wades a side.
The Restoration band reads `ataxiaBasher_safeHpp()` (the health the safeties read, without recklessness and the numbness debt)
and the raw GMCP health only when that gives no number (0 is "unknown" there too).
