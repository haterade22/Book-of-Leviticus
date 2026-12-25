# Afflictions, locks and server-side curing: the reference that was in CLAUDE.md

> Moved verbatim from `CLAUDE.md` on 2026-11-13 (`docs/adrs/002-knowledge-delivery-tiers.md`). Until then every session loaded this text. It is not yet reconciled with the other documents of this subject: where they disagree, check the code or the game source, then correct the wrong one.

### Afflictions
- Negative status effects applied during combat (~55+ different afflictions)
- Must be cured in correct order (priority-based)
- Some afflictions hide or fake others (diagnosis required)
- GMCP provides: `gmcp.Char.Afflictions.List`, `.Add`, `.Remove`
- **A stack comes as `burning (1)`, `burning (2)`, also at one** (`crackedribs (1)`, `unweavingmind (1)`; 21 gains in our fight logs,
  which record the raw name). A change is a Remove of the old level and an Add of the new one
  (`kb/raw/logs/ours/2026-12-02_105932_Aegoth.log`, rows 3567-3629). `ataxia_stackAff` (`ataxia/004`) is the one decoder; it also reads
  `burning5`, the form of CURING PRIORITY. From v4.7.276 to v4.7.561 it read only that second form, so no count of ours
  was ever set and every rule on a count was dead: crescendo, pressure, the humours, the unweavings, burning and pyre in the
  Damnation alarm, horror. **So none of these rules has run in a real fight yet.**
- **0 is a cured stack, and 0 is true in Lua.** Ask `affed("burning")`, not `ataxia.afflictions.burning`. A new target does not touch
  our counts (`setafflictionstackslevi` fills in what is missing; it cleared them until v4.7.562).

**TRUTHSEEKER makes the `?` markers phantoms (v4.7.257).** The boon (uncommon) reads "The God
of Darkness allows your eyes to perceive the truth of all hidden afflictions that may befall
you" -- so while it is held there are no hidden afflictions and every `?` in the prompt is
false. **The prompt is the least of it**: `ataxia.afflictions.unknown` is a counter that goes UP in
`gotUnknownAff`; a full `Char.Afflictions.List` (`afflictionList`) and, since 2026-12-16, the DIAGNOSE answer's text
reset it, `unknown_checks/001` and `003` take one off, and since 2026-12-16 so does the gmcp Remove of each hidden
affliction that SSC cures (`ataxia/022_Hidden_Afflictions.lua`; `.claude/projects/basher/README.md`, "The hidden
count"). The prompt shows it as `N?`. The Mnemosyne recovery gate reads
`unknown > 0` as a real affliction -- so a phantom count makes `S._afflicted()` permanently
true, `S._reenterReady()` can never pass, and every hover burns its full 60s cap. A live
screenshot showed ~20 banked. It also spammed `diagnose` via the `>= 2` branch. Refused at the
SOURCE (`gotUnknownAff` returns before even arming the next-line capture) rather than filtered
at each reader, because the boon means the INPUT is wrong; and the flag-setting paths (trigger
`mnemosyne/067`, the `BOON CLAIM` intercept) also CLEAR what is already banked, since they are
how the flag returns after a reload or mid-run re-latch -- by then the phantoms exist and
stopping new ones would leave the old ones forever.

#### Cure Types
| Action | Description | Examples |
|--------|-------------|----------|
| **Eat** | Consume herb or mineral | Bloodroot (paralysis), Kelp (asthma) |
| **Apply** | Apply salve to body part | Epidermal (anorexia), Mending (crippled) |
| **Smoke** | Smoke from pipe | Elm (aeon), Valerian (slickness) |
| **Sip** | Drink elixir | Immunity (voyria) |
| **Writhe** | Escape bindings | Entangled, Transfixed, Webbed |
| **Clot** | Stop bleeding | Bleeding |
| **Focus** | Mental cure | Breaks some locks |
| **Tree** | Tree tattoo | Cures random affliction |

#### Herb/Mineral Groupings
**Authoritative, code-checked version: `kb/afflictions/catalog.md`** (generated from the game's HELP 13.7.2 joined to our cure and priority tables). The lists below are a quick summary.

Each herb has an alchemical mineral equivalent (same cure balance):
- **Ginseng/Ferrum**: Addiction, Haemophilia, Lethargy, Nausea
- **Kelp/Aurum**: Asthma, Clumsiness, Sensitivity, Weariness
- **Goldenseal/Plumbum**: Epilepsy, Impatience, Stupidity, Dizziness
- **Bloodroot/Magnesium**: Paralysis, Slickness (alt)
- **Lobelia/Argentum**: Agoraphobia, Recklessness, Vertigo
- **Bellwort/Cuprum**: Generosity, Pacifism, Peace
- **Prickly Ash/Stannum**: Confusion, Dementia, Paranoia

#### Complete Cure Herb Reference
**Sources:** [Venom (Skill)](https://wiki.achaea.com/Venom_(Skill)), [Oppression](https://wiki.achaea.com/Oppression)

| Herb | Afflictions Cured |
|------|-------------------|
| **kelp** | clumsiness, healthleech, weariness, asthma, sensitivity, parasite |
| **ginseng** | nausea, haemophilia, addiction, darkshade, flushings, lethargy, scytherus |
| **goldenseal** | stupidity, impatience, depression, sandfever, epilepsy, dizziness, dissonance, shyness |
| **lobelia** | recklessness, vertigo, spiritburn, tenderskin, loneliness, claustrophobia, masochism, agoraphobia, hypochondria, horror, whisperingmadness, fratricide |
| **ash** | confusion, hypersomnia, hallucinations, paranoia, dementia, crescendo |
| **bellwort** | timeloop, justice, lovers, peace, pacified, generosity, indifference, diminished |
| **bloodroot** | paralysis |

#### Venom → Affliction → Cure Reference
| Venom | Affliction | Cure | Combat Use |
|-------|------------|------|------------|
| **curare** | paralysis | bloodroot | Venomlock, prevent tree |
| **kalmia** | asthma | kelp | Softlock, block smoking |
| **xentio** | clumsiness | kelp | Kelp stack, 33% miss chance |
| **euphorbia** | nausea | ginseng | Block parry, enable limb prep |
| **gecko** | slickness | bloodroot (or smoke valerian) | Softlock, block salves (smoking valerian only works without asthma) |
| **slike** | anorexia | apply epidermal (or FOCUS) | Softlock, block eating |
| **prefarar** | sensitivity (or removes deafness) | kelp | Damage amplification |
| **vardrax** | addiction | ginseng | Riftlock helper, eating triggers cooldown |
| **delphinium** | sleep | wake/insomnia | Sleeplock, prone via leg break |
| **epseth** | crippled leg (level 1) | mending | Limb pressure |
| **epteth** | crippled arm (level 1) | mending | Limb pressure |
| **voyria** | voyria (sip damage) | antidote | Lock aff for healers |
| **eurypteria** | recklessness | lobelia | Lock aff for Depthswalker |
| **digitalis** | shyness | goldenseal | Mental stack |
| **larkspur** | dizziness | goldenseal | Mental stack |
| **monkshood** | disloyalty | smoke valerian | Hinder loyalty-based abilities. "Disfigurement" is the OLD name: the game still accepts it but answers with Disloyalty, and our code must record `disloyalty` |
| **aconite** | stupidity | goldenseal | Mental stack, focus bait |
| **darkshade** | darkshade (light allergy) | ginseng | Hinder targeting |
| **notechis** | haemophilia | ginseng | BITE ONLY: it cannot envenom a weapon (venom_notechis_1299); Agony synergy |
| **sumac** | none: DAMAGE only | n/a | Not an affliction venom (wiki Venom (Skill): "minor damage to adventurers and denizens"; it gives no affliction). No venom gives impatience. |
| **vernalius** | weakness | kelp | Hinder physical actions |
| **oleander** | blindness | apply epidermal | Hinder targeting |
| **colocasia** | blindness + deafness | apply epidermal (each) | Full sensory denial |
| **loki** | random affliction | varies | Unpredictable pressure |

#### Hellforge Investments (Infernal Only)
| Investment | Affliction | Cure | Notes |
|------------|------------|------|-------|
| **INVEST TORTURE** | haemophilia | ginseng | Enables Agony passive healing |
| **INVEST EXPLOIT** | weariness + paranoia | kelp + ash | Two affs at once, blocks Fitness |
| **INVEST TORMENT** | healthleech | kelp | Sustained damage, confusion if already has healthleech |
| **INVEST PUNISHMENT** | scaling damage | n/a | More damage on wounded targets |

#### Affliction Locks

**See also**: `.claude/classes/lock_types.md` for comprehensive documentation.

##### Softlock (3 affs)
```yaml
afflictions:
  asthma: "Prevents smoking pipes - cured by eating Kelp"
  anorexia: "Prevents eating herbs - cured by applying Epidermal or Focus"
  slickness: "Prevents applying salves - cured by eating Bloodroot or smoking Valerian"
escape: "FOCUS to cure anorexia, then eat bloodroot, then eat kelp"
```

##### Venomlock (4 affs)
```yaml
afflictions: [paralysis, asthma, anorexia, slickness]
paralysis: "Prevents Tree tattoo - cured by eating Bloodroot"
escape: "FOCUS to cure anorexia, then eat bloodroot (cures para OR slick)"
```

##### Truelock / Hardlock (5 affs)
```yaml
afflictions: [paralysis, asthma, anorexia, slickness, impatience]
impatience: "Prevents using Focus - cured by eating Goldenseal"
escape: "None without external help"
requires: "Class-specific affliction to block passive cures"
```

##### Focuslock (Alternative to Truelock)
```yaml
afflictions: [paralysis, asthma, anorexia, slickness]
strategy: "Stack mental afflictions (goldenseal cures) instead of impatience"
mental_affs: [stupidity, dizziness, epilepsy, shyness, depression]
escape: "Focus may randomly cure anorexia instead of mental aff"
```

##### Riftlock (Limb-based)
```yaml
afflictions:
  broken_arms: "2 broken arms - prevents rifting herbs"
  slickness: "Prevents applying mending salve"
  asthma: "Prevents smoking valerian"
helper: "Addiction (Vardrax) forces eating held items"
escape: "Smoke valerian → mend arms → rift herbs"
```

##### Salvelock (Enhanced Riftlock)
```yaml
afflictions:
  mangled_arms: "Level 2+ breaks - prevents Restore ability"
  slickness: "Prevents applying mending"
  asthma: "Prevents smoking"
escape: "Very difficult - requires multiple mending applications"
```

##### Sleeplock (Timing-based)
```yaml
steps:
  1: "First Sleep/Delphinium strips Insomnia defence"
  2: "Second strips Gypsum/Kola defence"
  3: "Third puts opponent to sleep"
timing: "All three must hit in rapid succession"
```

##### Aeonlock (Time-manipulation)
```yaml
afflictions:
  aeon: "Only one action at a time on lengthy balance"
  asthma: "Prevents smoking Elm to cure aeon"
strategy: "Stack kelp affs to keep asthma stuck"
kelp_stack: [asthma, clumsiness, sensitivity, weariness, healthleech]
```

**`getLockingAffliction()` returns a CURSE NAME, not an affliction (2026-10-11).** It is inline in `_groups.yaml`. Called with `"name"` it returns the target class's lock AFFLICTION (`voyria`, `recklessness`, `haemophilia`, ...; `paralysis` for a target who is not in the player database, since v4.7.747). Called any other way it returns the SHAMAN `CURSE <target> <name>` word: `plague`, `reckless`, `stupid`, `weariness`, `paralyse`, `haemophilia` (wiki Curses). An Apostate's DEADEYES takes AFFLICTION words, `paralysis` among them, and SICKEN gives MANALEECH first, then slickness, not paralysis (Mystor's log, 2026-10-11; `kb/CONFLICTS.md`). There is no haemophilia stare, so that word is not valid for every class. The Infernal group lock sent the curse word as a VENOM ("plague") until v4.7.407. Ask for `"name"` and map the affliction to your own class's delivery.

#### Class-Specific Lock Afflictions
| Classes | Extra Affliction | Blocks |
|---------|-----------------|--------|
| Knights, Monk, Serpent, Sentinel, Druid, Blademaster, Elemental Lords | Weariness | Various passive cures |
| Apostate, Pariah, Bard, Priest | Voyria | Sip-based healing |
| Magi, Sylvan | Haemophilia | Blood-based cures |
| Alchemist | Stupidity | Transmutation cures |
| Depthswalker | Recklessness | Shadow cures |
| Psion | Confusion | Mental cures |
| Jester, Occultist, Shaman | Paralysis | Already in base lock |

#### Server-Side Curing (SSC)
Achaea provides built-in curing that simulates average latency. Custom systems can integrate with or replace it.

**Core Commands:**
| Command | Description |
|---------|-------------|
| `CURING ON/OFF` | Enable/disable the system |
| `CURING STATUS` | Show current curing status |
| `CURING AFFLICTIONS ON/OFF` | Toggle affliction curing |
| `CURING DEFENCES ON/OFF` | Toggle defence upkeep |
| `CURING SIPPING ON/OFF` | Toggle health/mana sipping |
| `CURING SIPHEALTH/SIPMANA <percent>` | Set sip thresholds |
| `CURING FOCUS ON/OFF` | Toggle FOCUS ability usage |
| `CURING TREE ON/OFF` | Toggle TREE tattoo usage |
| `CURING BATCH ON/OFF` | Send multiple cures at once |

**Priority Management:**
| Command | Description |
|---------|-------------|
| `CURING PRIORITY LIST` | List affliction cure priority |
| `CURING PRIORITY <aff> <priority>` | Move affliction priority |
| `CURING PRIORITY <aff><N> <priority>` | Priority at exactly N stacks (e.g. `BURNING5`) |
| `CURING PRIORITY RESET` | Reset to default priority |
| `CURING PRIORITY DEFENCE LIST` | List defence upkeep priority |

<a id="prioaff"></a>
**ONE `curing prioaff` SLOT, AND PARALYSIS FIRST (v4.7.559).** HELP CURING: "CURING PRIOAFF <affliction> - Temporarily
prioritise an affliction until said affliction is cured." The game holds one such affliction. The newest command replaces
it, and the replaced one gets no `No longer prioritising` row (OURS, the logs of 2026-12-02). While it is held, the eating
balance goes to it before paralysis, whatever the curingset says. That cost two impales and one death in one day.
- **The one door:** `ataxia_prioAff(aff, yields)` in `algedonic_defense_1.0/001_Anti_Priorities.lua`. Never write a bare
  `send("curing prioaff ...")` for an eaten cure in a new reaction. `yields = true` is for a reaction that its handler sends
  only while we are NOT paralysed: the GMCP events of one hit come one by one, so the paralysis can be the next one.
- **`ataxia_paralysisFirst()`** runs in `gotAff` (`ataxia/004`) after the class handler. It sends `curing prioaff
  paralysis` when a yielding, eaten reaction holds the slot, and always with two or more attackers
  (`ataxiaDanger.groupFight`, 2 people in 6 s).
- **In the tower the prompt heartbeat orders paralysis first** (2026-12-14, death 2026-12-09 15:12). `ataxia_preLockEscalate` passes
  `yields` and `order` while `ataxiaBasher.inMnemosyne` is true: with paralysis up and an eaten choice (asthma, slickness) it sends `curing prioaff
  paralysis`, once, also when the slot is free. `groupFight` counts people, so three denizens did not make the asthma yield: it was ordered
  four times, and the magnesium went down 11 s after the paralysis. The order is sent and not only left to the set, because with the slot free
  the server ate aurum for sensitivity at 15:12:44.541 (cause UNKNOWN: the bash set ranks paralysis 2 and sensitivity 6). Outside the tower
  nothing changed. Tests: `test_group_danger.lua`.
- **While we must LEAVE, every asthma and slickness order of ours gives way to paralysis** (2026-12-21, death 2026-12-18 13:40:34,
  `docs/reviews/rca-leave-paralysis-2026-12-21.md`). `ataxia_mustLeave()` = the advice says LEAVE (`misc_scripts/054`) or a `pvpleave` waits
  (`055`). The rule is in the one door: `ataxia_prioAff` sets `yields` AND `order` for asthma and slickness (with `yields` alone an asthma
  order from before the LEAVE keeps the slot), so the heartbeat, its pick and the class handlers all obey it (the Occultist's, the Apostate's
  and the Alchemist's order asthma over paralysis on each event), and `ataxia_paralysisFirst` asks it about the order in the slot when a
  paralysis comes. No order is marked: the rule ends with the LEAVE. `ataxia_leaveParalysisFirst()` takes the slot back at once (our own
  order; also with anorexia up, because the server eats in the moment anorexia is cured) when the state becomes LEAVE and at each press of `pvpleave`: with one lock piece up the heartbeat is silent. Not against a Psion with unweaving spirit 2
  or more (`ataxia_leaveYields`). In a duel without a LEAVE asthma still stands over paralysis: "yield with two or more kelp afflictions" is the
  maintainer's open choice (`docs/reviews/review-740-fights-2026-12-17.md`, B-5). Tests: `test_leave_curing_2026_12_21.lua`.
- **What stays:** alone against one person, a handler that chose another cure over paralysis on purpose keeps it. Under
  aeon (the affliction) nothing changes. A cure that is not eaten (prone, the head, anorexia) keeps the slot while we have that affliction: it uses
  another balance, and the set eats for paralysis by itself then.
- **The stack counts** (`Algedonic.stackOf("kelp")`) read `Algedonic.whatcures` in `scripts/_groups.yaml`. That table must
  name every eaten cure with the game's own affliction name: until v4.7.559 it had "dminished", it kept horror under
  goldenseal, and it missed ten afflictions, so a stack was counted too small. `test_classlead_fixes.lua` compares it with
  `kb/afflictions/afflictions.json`. `gotAff` and `lostAff` count BEFORE the class handler runs (v4.7.560). Since 2026-12-18 it has a
  `ginger` row (the four tempered humours, eaten as ginger or antimony): without it an order for a temper was not "eaten" to the door,
  and it would have stood over paralysis.
- **The prompt heartbeat asks the class handler.** `ataxia_preLockEscalate` runs on every prompt while two of the three lock afflictions are
  up, and its own choice is anorexia when it can be cured, else asthma. `Algedonic.preLockPick()` gives the handler's choice first
  (Bard: diminished; Magi: slickness; Druid: a limb from three hurt limbs on; Occultist: slickness, asthma or paralysis). A new rule that can
  stand beside two lock afflictions belongs in `Algedonic._preLock`, or the heartbeat takes the slot back.
- **With anorexia and one more lock affliction the handler is silent** (`heartbeatHolds()` in `algedonic_defense_1.0/001`): nothing can be eaten,
  and the heartbeat asks for anorexia. `test_classlead_fixes.lua` runs about 300 to 650 orders of two and three afflictions for each of Bard, Magi,
  Druid and Occultist through the game's event and the prompt, and no order lets the two change the slot for ever. Other classes have no such test.
- **To give the slot back:** `ataxia_prioRelease(aff)` (v4.7.562) sends `curing prioaff none` when the danger that a reaction was for is
  over and its affliction is still up. Without it the server goes on with that affliction first. It does nothing when the slot
  is for another affliction, or when the player typed the order (`prioSlot.ours`).
  For 0.5 s after it the game's late `Now prioritising` row for that affliction is not believed.
- **A rule on a level** ("pressure at three") goes through `Algedonic.prioWhile(aff, on, yields)` (v4.7.562). On: one order while the level
  lasts, and none under aeon, whose cure goes first. Off: the slot goes back while some of the affliction is left. Users: pressure 3,
  crescendo 4, an unweaving at 2, the Alchemist's phlegmatic 6 and his tempers, a Psion's haemophilia, horror, and the orders of the kill alarms. The Druid's fire goes back when our
  health is more than 25 points above the kill line (it starts at 15), so that health at the margin does not turn it on and off.
- **Aeon with free lungs owns the slot** (v4.7.562): whatever a handler or the heartbeat asks for, `ataxia_prioAff` orders aeon. With asthma the
  choice of the heartbeat is the way to the elm, and `lostAff` orders aeon when the asthma goes. Until then the Depthswalker, Shaman, Pariah and Waterlord
  handlers took the slot in the same event that gave it to aeon.
- **Ask `Algedonic.aeonUp()`, not `ataxia.afflictions.aeon`.** A Magi's vibration of retardation slows us too, and `retardationOn()` puts the same flag up,
  but no elm cures a room. `ataxiaTemp.aeonGiven` is the game's own event. In such a room every rule here goes on, paralysis first too.
- **Rows that come late.** GMCP comes before the text, so `No longer prioritising X` can come after X is on us again. `ataxia_onPrioSlot` then keeps an
  order that is on its way, or asks the handler again. An order that we sent in the last 3 s stays ours when its answer is late or the answers cross.
- **Who else is in `_preLock` since v4.7.562:** Druid (a limb from three hurt limbs on, then the fire near INCINERATE), Unnamable (a mangled
  limb, when CATASTROPHE is ready), Monk and Shikudo (the throat, when DISPATCH is ready), Psion (two unweavings at 2 or more: DECONSTRUCT
  needs two at 3). `test_kill_alarms.lua` runs eight prompts for each and checks that the slot does not change.
- **With two lock afflictions up the heartbeat owns the slot** (`Algedonic.lockGrows()`). A handler that sends its own choice on each event takes it,
  and the heartbeat takes it back on the next prompt. It is false while the heartbeat is silent for a lock breaker and a herb still goes down (whispering
  madness or slime with asthma): the handler speaks then. Bard, Air Lord, Alchemist, Psion, Serpent, Priest, Unnamable, Druid, Monk, Jester and Fire Lord ask this, and since v4.7.563
  Apostate, Depthswalker, Pariah, Sentinel and Shaman (`slotFor()`). Those five still do all that is not a prioaff then: CURSEWARD, the shield
  against timeloop, the ginseng against the scourge, ENDURE, FITNESS and the boxes. A Sentinel is also in `_preLock`: weariness before the
  asthma, over paralysis, while FITNESS is ready. Its handler makes one choice in each pass (it made two).
  A random search (25,200 states, 21 classes, with and without events, a second attacker, a group; same seed) found 27 such changes in those
  five on 2026-12-02 before the correction, and none in any class after it.
- **A rule for a slot that nobody holds:** `Algedonic.loyalFirst()` (v4.7.563) runs after the class handler and sends nothing while
  `ataxia_prioSlot()` has an owner, so it cannot fight one.
- **One step from a finisher** a stack keeps the slot while we are paralysed: crescendo 4, unweavingmind 2, unweavingbody 2 (`prioNearFinisher`).
- **The slot's state** is `ataxiaTemp.prioSlot`; trigger `curing_bals/012_Prioaff_Slot` corrects it from the game's rows.
- **Senders outside that file:** `ataxia_preLockEscalate` (`can(x)/003`) uses the door. Since the 2026-12-16 audit `ataxia/004` (darkshade,
  recklessness while bashing), `curing/004` (confusion) and `dwb_runie/001` (impatience) also call `ataxia_prioAff(aff, true)`, so they yield to
  paralysis (gate `test_prioaff_door_2026_12_16.lua`). A yield is DEFERRED: `ataxia_prioAff(..., {defer=true})` records the order and
  `ataxia_prioDeferredCured` (from `lostAff`) sends it when paralysis is cured, if the affliction is still on and the wait was under 30 s.
  `ataxia_prioAffChosen` (darkshade, confusion, impatience: deliberate choices) yields only while bashing or in the tower; against a player
  it keeps the old bare send. The rule of PvE there is `ataxia_pveListOn` (v4.7.708, `deffing/008`: bash set active, not away, known to exist), also at the deferred send. At send time the order is checked again (still PvE, slot not taken by a class rule; `ataxia_prioDeferredCured` runs after `Algedonic.Prioritize`) and death, login and reload clear it. The Bravado line (`onBravadoSeen`) drops a waiting recklessness order and releases a sent one, also a predicted recklessness (`ataxia_prioRelease(aff, true)`). `self_limb_tracking/004` (limbs) still sends bare: not touched, it is a salve cure.
  The slot trigger sees it.
- **The Magi's pre-lock bloodboil** waits for a ready tree tattoo for 2 s at most (`ataxia_needPreLockCure`): it costs 3.12 s of
  equilibrium (OURS), and the tree costs none. A complete lock breaks at once.

**KILL ALARMS (v4.7.562, more in v4.7.563), `algedonic_defense_1.0/003_Kill_Alarms.lua`.** One handler for each instant kill whose conditions are on us, from the
game's own records (`kb/raw/abadmin/`). The kills and what stops them: `docs/kill-paths.md`, "From the game's records". The margins are in
the class pages (`unnamable`, `druid`, `monk`, `jester`, `priest`, `serpent`, `earthlord`, `magi`, `firelord`, `infernal` for the
PULP of every knight), under "our_reaction"; `psion` for FLURRY (its box is in `Algedonic.AntiPsion`, 001, "Defending the unweave kill"). The parts that a new alarm can use:
- `Algedonic.killBox(key, text, colour, every)`: one box for each key, at most once in `every` seconds.
- `Algedonic.killShield()`: a shield against a kill that a shield blocks, once in 4 s. It refuses with a reason (paralysis, a binding, aeon, the
  lock breaker goes first, the shield is up), and prone or off balance it goes through the basher's queue helper.
- `Algedonic.classHere(class)`: a person of that class is on us, or is our target in this room.
- `Algedonic.canTree()`, `Algedonic.vitalPct("hp", "maxhp")`.
- `ataxia_silenceFilter(cmd)`: the send wrapper (`misc_scripts/031`) asks it for each command. It drops automatic speech while we stutter with
  a Jester on us. `tell <our mount> ...`, PARTY JOIN and the like pass. It must never throw: every command of the package passes it.
No fight with these kills is recorded, so nothing here has run in a real one (FLURRY killed us in the Veera spars of 2026-12-17, before its box existed).

**A CURE THAT THE SERVER HOLDS BACK (v4.7.563).** `APPLY HEALTH TO HEAD` (and torso, arms, legs) is used only above the health of `CURING
HEALTHAFFSABOVE`, 70% (`kb/raw/live/curing-status_2026-10-10.txt`, line 28), and no priority changes that. For the one case that kills, skull fractures
against a knight with two blunt weapons, `Algedonic.skullGuard()` puts one `health to head` into the server's queue (`curing queue insert 1 ...`) and takes it
out again at 75% health (in at under 70%, so no back and forth), when one fracture is gone, under 40% health (25% with five fractures: the elixir is for
a sip then) or after 6 s. `Algedonic.AntiEarthlord()` does the same with `restoration to head`. Each order has an end: an
entry that stays in the queue is used at a wrong moment later. The setting itself is not touched, because it stays on the server after the fight.

**The elixir: a fracture or our health (v4.7.830, `ataxia/016_Fracture_Cure`).** The maintainer, 2026-12-23: "if we have skull fractures and our health is
good, cure skull fractures", skull first, then ribs, "the other ones are just annoying"; "PVP is different". One application costs one sip
(`kb/afflictions/cure-channels.md`). The server applies above 70% and sips under 80%, so in between a fracture took the sip of a hard fight. On the bash set
only, on each prompt with a fracture on us:

| Where | Skull and ribs | Tendons and wrists |
|---|---|---|
| No denizen here and no swarm tactic | cured (20, 21) | cured (22) |
| A fight | at 80% health and 15 s to live or more; until 75% or 12 s | at 90% and 30 s; until 85% or 25 s |
| Else | 26 ("ignored"): the elixir heals | 26 |

The write goes through the bash set's door for passing values (`ataxia_bashSetSwap`, `ataxia_bashSetRestore`), so leaving the set puts the values back. The lines are
ASSUMED, live check 862. The bash set's own order came with revision 4 (`ataxiaBashProfile.PRIO_REV`); the PvP table is untouched.

**Disloyalty (v4.7.563)** is at 15. While WE are an Alchemist or an Apostate, against a person and not while bashing, `ApplySwaps` writes 4 (behind aeon 2 and
slickness 3, the others on the pipe) and `RestoreSwaps` puts it back with the cure.

**The horror levels (v4.7.562).** horror 9, horror4 6, horror5 5 (`001_Default_Curing_Prios.lua`); 25 each in the bash set. It was flat, from the
belief that horror does not get worse with each stack; EXTINCTION says that it does (record 3064).

**A SIP ORDER FOR ONE FIGHT (v4.7.560).** `curing priority mana|health` is one setting on the server, and `ataxia.settings.priohealth` is the
PLAYER's choice, which is saved. Never send the order from a reaction: call `Algedonic.sipMana(reason, true|false)`. It sends when the first
reason starts and when the last one ends, and it sends nothing to a player who sips mana first by choice. Trigger 720 asks
`Algedonic.sipAnswer`, so the game's answer to our own order does not become the player's choice. `settings.sipOurs` is saved on purpose:
the server keeps the order over a restart of Mudlet, and `Algedonic.sipPutBack` then ends it. An order that the game does not answer in 10 s
goes out again, three times in all (`Algedonic.sipCheck`, on the vitals event): the link can drop while it is on its way. The alias `hh` calls
`Algedonic.sipToggle`: while mana first is ours it gives health back, keeps the saved choice and stops our orders for 60 s; at any other
time it is the plain switch. Users: the Priest rule, the class rows (next paragraph) and the mindravaged swap. Not proven: that the order is one for all curing sets. HELP says that a set holds "curing and defence priority lists", and
CURING STATUS shows one "Health/Mana Priority"; nobody has switched a set with the order changed and looked again.

**MANA FIRST AGAINST A CLASS THAT READS OUR MANA (2026-12-18).** The maintainer, on the lock whose last piece was a kena: "we should've
switched to mana until our health was in a danger zone then switch back." `Algedonic.classMana(class)` on each vitals event, one row per
class in `Algedonic.MANA_LINES` (`algedonic_defense_1.0/001_Anti_Priorities.lua`); the class is on us for 20 s after its last sign.

| Class | What reads our mana | Line | Source |
|---|---|---|---|
| Priest | ABSOLVE kills | under 50% | BASE, record 1039. His own rule (`Algedonic.priestMana`), with the sap |
| Apostate | CATHARSIS kills | under 50% | BASE, record 226 |
| Depthswalker | DICTATE kills | under 40%, +5 for each of depression, madness, retribution, parasite on us | BASE, record 2402 |
| Psion | EXCISE kills | under 30% | BASE, record 2725 |
| Runewarden | KENA gives impatience (a lock piece) | 40%: fits all we have, the exact number is UNPROVEN | classlead #201 (a decision of the developers, live) against AB RUNELORE KENA, 2026-12-21: 20% or less. ANOTHER PLAYER: 4 kenas, two of them at 28.5% and 25.8% (of 8562) with the same mana before and after, so 20% does not hold there. OURS (Arcturus, 2026-12-16): 4 kenas at 15 to 20% mana and none in two rounds with 36 to 37% beside them, which does not decide it. `kb/CONFLICTS.md` #119 |
| Occultist | CLEANSEAURA opens our truename through Glaaki (aeon and damage) | 40% | BASE, records 972 and 2342 |
| Alchemist | AURIFICATION kills | health AND mana at 60% or less | BASE, record 23. NO rule: health above 60% alone denies it, and health first does that |

Read and left out: no other record in `kb/raw/abadmin/` states a level of the victim's mana. A drain without a line (a Shaman's SOULREND, the
CONSUME of a Depthswalker) gets no rule. Mana first starts at line + 25 (+ 35 with a drain on us: manaleech, and against a
Runewarden a damaged head, where PITHAKHAN drains with each hit) with health 60% or more, and ends at line + 40 (90 at most). **The danger zone:**
under 50% health the health goes first again, and mana waits for 60%. Against a class that KILLS at the line, with mana within 15 of it, the
numbers are 30% and 35%; once mana was that near, the 30% stays until mana is 25 above the line (10 more than at the start), so that mana
on the edge does not turn the order at each prompt. These distances are ours (the Priest rule's), not the game's. **The proof so far (MODEL, `tools/pvp_scorecard.py`, section 7,
the Arcturus log):** 22 health sips went down at Healthy or Full; as mana sips they keep our mana above Low, and 4 of 4 kenas do not come. The
price is those 22 health sips. It cannot beat a fast drain: ANOTHER PLAYER's mana fell from 54% to 1% in three head hits
(`kb/combat/fights/2026-12-17_tabethys_magi-vs-runewarden_loss_JzCW3K8c_xgtPlJQX.md`), so the damaged head is still cured first. Live checks 733 and 734.

**BASE + PER-STACK, and a bare write is the BASE (announcement 2026-08-19, v4.7.278).** A bare
`CURING PRIORITY BURNING 8` answers every stack count with no entry of its own; `BURNING5 2`
overrides at exactly five. The two used to conflict, which is why our table carried a value for
EVERY level of every stacking affliction -- and why its bare entries were **unreachable**, along with
every runtime write that targeted them. **The Damnation defence was one of those**: it raised
`curing priority burning 1`, the one value the per-stack entries override, so the response to the
Paladin kill condition had never taken effect. Rules that follow:
- **Never write a bare stack name to escalate** -- a bare write is the base, and the base is what the
  overrides beat. `002_Damnation_Defence.lua` and the anti-Magi/Firelord swaps all write the LEVEL.
- **Only escalate a level that has a static entry** in `ataxia_defaultCuringPrios()`, so
  `ataxia_restorePrio` has an exact value to put back on `normal`. On a class set the value is that set's own, and an
  unknown one writes nothing (v4.7.480, below). `ataxia_defaultPrioAff` falls back to
  the family base for a level with no entry of its own; without it the restore concatenated nil.
- **Escalate the STATIC table, not just the dynamic swap.** `Algedonic.AntiPaladin` only runs once
  the target is KNOWN to be a Paladin, so a missed class read used to cost the entire response.
  `burning5 = 2` in the table answers the same threat with no detection at all.
- **A family's escalation must be re-flattened in the PvE delta whenever the cure shares a contended
  balance.** Burning is salve-cured, so `burning5 = 2` would outbid every limb for mending -- the
  exact failure the bash profile exists to fix. See `008_Bash_Curing_Profile.lua`.
- **A stacking aff with a BARE-ONLY entry is correct** (pressure, the fracture family, `tempered*`):
  one base covers every count. Do not "complete" them. Two of them do kill by the count (skull fractures at five: PULP; pressure),
  and a class rule watches that count.
- Nothing parses a **rejected** `curing priority`. After adding any suffixed name: `reset prios`
  from `normal` (since v4.7.480 it writes nothing on any other set), then `CURING PRIORITY LIST`, and confirm it came back. Silence is not success.
- **Deleting a key from the Lua table does NOT delete the row from the server-side curingset.**
  `ataxia_sendDefaultPrios` only writes what the table holds; it never sends
  `CURING PRIORITY RESET`. Orphaned per-stack rows persist at their old values, so a base changed
  without accounting for them produces a value that never applies -- the same class of bug the
  base/override change fixed.
- **Bulk writes use the MULTI-SET form** (v4.7.403): `curing priority a 1 b 2 ...`, built by `ataxia_prioMassCommands` (20 pairs a command), one command a second. One affliction per command in bursts of 5 sat exactly at Announce #5450's 5-a-second limit, and a live login drew seven "You have exceeded the spam threshold for curing priority" refusals, each a DROPPED write. Trigger 787 now catches that line: `ataxia_prioSpamRejected` forgets the recorded send and retries once (at most once a minute).
- **The throttle counts COMMANDS, not calls** (`ataxia.prioThrottle`, v4.7.276). Semicolon batches
  are charged for every command in them; the server cap is 5/sec and several sites batch three.
- **A swap that WRITES needs a restore designed with it.** `Algedonic.AntiPaladin` wrote stored
  priorities for years with no restore anywhere -- survivable only because the writes were
  unreachable. A restore also has to answer two questions the write does not: can it actually send
  right now (the bash-set guard drops these), and how does it recover if its latch is lost to a
  reload.

**The table only matters once it is SENT (v4.7.397).** Editing `ataxia_defaultCuringPrios()` changes nothing on the server by itself: until v4.7.397 only `reset prios` sent it, and a live capture found the `normal` set two months behind. `ataxia_sendDefaultPrios()` stores a fingerprint (`ataxia.settings.prioSentSig`) after its LAST batch. Since the curing sync (2026-12-16) the login runs it (below), and `ataxia_prioSyncCheck()` (the whole table into `normal`, only when the game says `normal` is active) is only its fallback when `010` is not loaded. Verify with a captured `CURING PRIORITY LIST` and `python tools/kb_prio_diff.py <file>`.

#### The tree tattoo: when we touch it (2026-12-17)

**Today, in PvP, the server touches it.** Our package never sends `curing tree` outside the tower (no match in `src_new` outside
`mnemosyne/004_Parsers.lua`, which turns it off for Splinterbark and a boss phial lock and on again), so `CURING TREE ON` (CURING STATUS:
"Use tree: Yes") touches the tree on any one affliction whose normal cure is unavailable, a cure merely on its clock included
(`kb/curing/server-side-curing.md`, "What `CURING TREE ON` touches the tree for"). Our own sends of `touch tree`:
- `Algedonic.AntiSerpent` (`algedonic_defense_1.0/001_Anti_Priorities.lua`:1317-1327): asthma + slickness + (impatience or anorexia),
  before paralysis, against a Serpent only. `Algedonic.canTree()` (:1268): no paralysis, not both arms broken, our tree ready.
- `Algedonic.AntiShikudo` (`003_Kill_Alarms.lua`:193-195): DISPATCH is set up (prone, head, throat).
- The basher's blackout tree (`ataxia/004_Aff_gains_losses.lua`:399-401) and the tower's rules (`mnemosyne/004_Parsers.lua`).
- `Algedonic.AntiShaman` (:1378) has no tree rule.

**FITNESS after a tree that takes weariness is already automatic:** `ataxia_lockBreak` (`can(x)/003_Lock_breakers.lua`:223) runs on
every prompt (`010_Prompt_Running.lua`:68) and fires once asthma and a partner stand (`ataxia_needPreLockCure`, :73) and the blocker is gone.

**FITNESS waits under the basilisk's gaze (v4.7.853):** with a shadowy basilisk here and four afflictions of the mind on us the balance is for the step out
(`M.gaze.holds`). It goes as always when two pieces of a lock stand, when our tactics are off, and for 3 s after the retreat was refused in this room (`mnemosyne/033`; `kb/mechanics/denizen-instant-kills.md`: there a FITNESS held the step out until he killed us).
**FITNESS leaves a new asthma to the aurum, while bashing (v4.7.810).** In the wade of 2026-12-21 (OURS) asthma stood a median of 0.6 s
(n = 21): the server's next mineral took it. FITNESS sent in the same instant ran on nothing in 3 of 9 ("You are already quite fit.", 1.8 s
of balance each). So the asthma must have stood 1 s (`fitnessWaits`; the clock `ataxiaTemp.asthmaSince` runs on the prompt). It does not wait
when the lock is complete, with anorexia, with both arms out, when Splendour wants the 10% heal, or outside bashing. It is not a wait for our
balance: the next attack is queued before the balance is back, so such a FITNESS would never go.

**Tested and not built: hold the tree for the lock.** A top player's advice on a Shaman death (via the maintainer, 2026-12-17): keep the
tree until impatience, anorexia, slickness and asthma stand, then tree, and FITNESS if it takes weariness. The log bears it out for that
death; as a rule the model does not (`kb/combat/fights/2026-12-17_sprucebruce_vs-shaman-amranu.md`, sections 4 and 5).
`tools/sim/shaman/shaman_sim.py --victim-tree` (MODEL, UNCHECKED, mean kill% of the victim over 10 victims, 300 fights a cell): against the
adaptive Shaman, tree at once 50, held for three or four pieces 68-69; against tzantza 46 against 58; two pieces (near) 49 and 46, the same
as tree at once. A held tree seldom goes at all, because paralysis shuts it when the lock stands. The forward sim says the same of the
soft-lock hold against a Serpent (`kb/sim/forward.md`). So the tree stays on `CURING TREE ON`. What would reopen it: our own Shaman fights
in which the tree went within 14 s before a lock formed with paralysis off, or a Shaman model that lands paralysis last.

**Against a Psion too (2026-12-18), tested and not built.** In F1 of the Veera spars the server touched the tree on dizziness 2.0 s
before her one-hit lock (`kb/combat/fights/2026-12-17_leviticus_serpent-vs-psion-veera_three-losses.md`), but that lock came with
paralysis on the same blade, which shuts the tree. The Veera-like model below (MODEL, UNCHECKED): her bloodfire route killed 100% with
`CURING TREE ON` and 96% with the tree held while haemophilia or 60 bleeding stood (400 fights); with haemophilia first, 0% either way.
The lever is the haemophilia, not the tree.

#### A Psion's bloodfire lock: haemophilia first (2026-12-18)

EXSANGUINATE gives anorexia "if they're already bleeding significantly" (record 2703); COMBUSTION sets the blood aflame "if someone is
bleeding sufficiently", a bloodfire "cured once all bleeding is clotted away" (record 2724); haemophilia stops the clot. OURS, the three
Veera spars of 2026-12-17: four EXSANGUINATEs gave no anorexia while the server clotted at our clot line (100); each one with haemophilia
held did (bleed ticks 180 and 185 before the hit); haemophilia stood 42% of F1 and 65% of F2, at 11 in the normal set behind every piece
she gives, and her paralysis on each weave took the eats. After a haemophilia cure the server clots at once ("Your blood regains its
ability to clot." then "[Curing]: CLOT 500", F1 20:01:16).
- **The rule** (`Algedonic.AntiPsion`, `psionHaemophilia`, `algedonic_defense_1.0/001`): against a Psion, while haemophilia is held, it
  takes the slot through `Algedonic.prioWhile("haemophilia", true, true)`: it YIELDS to paralysis, and the DECONSTRUCT pair and the
  FLURRY asthma order go before it. It takes only a slot that `Algedonic.slotFreeFor` gives it (below). One echo a haemophilia ("PSION:
  HAEMOPHILIA FIRST", in the decision log's E rows). Ends: the cure,
  another class (`Algedonic.Prioritize` releases it), death, login and reload (`ataxia_prioDeferredClear`). No set is written.
- **The simulation** (a scratch fork of `tools/sim/psion/psion_sim.py`: a Veera-like attacker, a weave each 2.09 s with paralysis on
  every weave but the DEATHBLOW that gives haemophilia, COMBUSTION with EXSANGUINATE once the bleeding is enough, FLURRY at spirit 4;
  our curing is the package's set with the AntiPsion slot; bleed-out by health with sips that anorexia stops. MODEL, UNCHECKED, 400
  fights a cell): her bloodfire route killed 100% with the shipped order, 0% with haemophilia first, the same when it yields to
  paralysis or stands over it, and the same with the FLURRY order before it or after; her FLURRY route killed 0% under every policy
  (the model cannot rank the two orders there, so the FLURRY order keeps its place). Robust to `bleed_enough` 150, maximum health
  10000 and our paralysis on her at 0.30 a second. **The clot line is not the lever:** a clot line of 30 left the shipped order at 100% of 300
  (haemophilia stops every clot, and without it the server already clots at 100). Not built.
- **Live check:** `docs/live-checks.md` 643.

#### Antimony against an Alchemist: the tempers take a slot no other system holds (2026-12-18)

In the `alchemist` set the four tempers sit in tier 3, below asthma, slickness and impatience
(`kb/raw/logs/ours/2026-12-17_194826_Arcturus.log`:1194-1199): 12 antimony eats in the Arcturus fight, all in lulls, phlegmatic held 8
for 8.9 s, and the second INUNDATE locked us. One antimony eat takes 1 to 3 tempers from the highest humour (OURS, 12 eats).
- **The rule** (`Algedonic.alchemistTempers`, called by `Algedonic.AntiAlchemist` when none of its orders stands): the most tempered
  humour takes the slot, yielding to paralysis; a temper already in the slot keeps it (the eat takes the highest whichever is named).
  The orders above it stay: impatience at phlegmatic 6+, asthma at phlegmatic 6+ (yielding with a kelp buffer), asthma with slickness.
  No set write: the set keeps its own values. Ends: the cure, another class (`Algedonic.Prioritize`), an order above it.
- **A standing fallback takes no one else's slot** (`Algedonic.slotFreeFor(own)`, review of 51f566571, M2). The temper order and the
  Psion's haemophilia order stand while their affliction is held, and `Prioritize` runs on every gain and loss. So each takes the slot
  only when it is free, holds paralysis, names an affliction that is gone, or holds one of its handler's own orders (Alchemist:
  impatience, asthma, a temper; Psion: asthma, the unweavings of mind and body, haemophilia). The PvP confusion-with-disrupted order
  (`curing/004_Confusion_Disrupted.lua`), `Algedonic.loyalFirst`, the deferred orders and the limb pre-orders keep theirs. The marker
  of the temper order survives an eat, which is Remove(old level) and then Add(new level) (M1).
- **The simulation** (a scratch Alchemist model on `tools/sim/apostate`'s victim: a TEMPER and a TRUEWRACK each 2.0-3.0 s, sanguine to
  2, melancholic 1, phlegmatic to 8, INUNDATE with a SHRIEK of 2.4 s, REAVE from a truelock with a tempered humour; our curing is the
  alchemist set as the log printed it, with AntiAlchemist's slot. MODEL, UNCHECKED, 600 fights a cell). Deaths, shipped -> this rule:
  his phlegmatic route 25% -> 6% (inundates 3.7 -> 1.2 a fight); a choleric-first route 69% -> 65%; an inundate at 6 0% -> 0%. The
  same as moving the tempers to just after paralysis in the set (6%, 59%, 0%), without a write into a class set. **Refuted by the model:**
  antimony at phlegmatic 6+ over asthma (the fight page's lesson 3): 74%, and 45% against the inundate at 6. The tempers OVER paralysis
  from the first temper gave 0% on all three routes, but the model charges nothing for being paralysed (no offence, no escape, no tree),
  and paralysis first is the standing rule: not built; a question for the maintainer.
- **Not proven:** that the game accepts `curing prioaff temperedphlegmatic`, and when it ends the order (a partial cure, or the last
  temper). `docs/live-checks.md` 644. If it refuses, nothing changes from the shipped behaviour.

**The Syvis RELAPSE line is read and recorded, and orders no cure** (2026-12-18; triggers 822 and 823, `Algedonic.relapseSeen`). "The lips of X
turn up in a sinister smile as he gestures deliberately in your direction." does say what comes back: in 20 of 20 filed returns (ANOTHER PLAYER,
five logs; trigger 822 matches the arming line of 15, and in the other 5 the logger's client had replaced it) it was the affliction that the curse gave in the same round, 2 to 4 s later. 15 of the 20 were paralysis, which goes first in any case:
to hold its cure for 3 s saves one herb and costs the tree, the class cure and our attacks. For the other 5 (impatience 3, vertigo 1, weariness 1)
no log says whether an affliction that we still hold makes the relapse void. The decision log has `relapse expect <aff>` and `relapse back <aff>`
(live check 483). Three returns are in our own logs (OURS, 2026-11-02, all paralysis), each at the start of the log, so without the arming
line. The record is `ataxiaTemp.theirRelapse`; `ataxiaTemp.relapse` is the cooldown of our own Shaman. What would change it: a log in which the affliction was still up when the relapse came, and nothing came back after its cure.

**Open:** the salve choice under a charged jinx (`kb/CONFLICTS.md` #116); whether `CURING TREE ON CUSTOM` and the tree scenarios
still work, the cheapest way to build any hold (live check 484).

<a id="sync"></a>
### The curing sync: one table for every set (2026-12-16, `ataxia/ataxia/010_Curing_Sync.lua`)

The maintainer, 2026-12-16: "We will need a way for you or the system to automatically update all of the curing sets."
A value in Lua reached a player's set only through a hand-made migration (the bash set's values were written ONCE, by its
install). Now a release that changes a priority reaches every installed profile at its next login, and never over a value
that the player set himself.

- **The table** (`ataxia_curingDesired()`, built at each call): per set, every name with its value and its source.
  `normal` = the default table (source `default (001)`). The bash set, when installed = the default (`default (001), cloned`)
  plus `ataxia_bashCuringPrios()` (`bash table (008)`); cloned from a class set (`clonedFrom`), only the bash table. A class
  set is in the table only through a layer in `ataxiaCuringSync.classLayers` (`{ name =, rows = function(set) }`; a row is a
  value or `{ value =, source = }`). The first layer is `011_Curing_Class_Rows.lua` (below). The class threat matrix (its
  plan, step 2, is on the branch `threatmatrix`, not yet on main) is the next one. A class row whose source starts with
  `default` stops that set (`ataxia_curingSyncCheck`).
  One hash per set (`ataxia_curingSyncHash`, tag `sync2`), stored in `ataxia.settings.curingSync.hash[set]`.
- **When it saves (2026-12-21).** A settings save stops the client (1.34 s once, OURS, 0.2 to 0.45 s as a rule), and until then one ran for each set while the server still cured with that set. Now:
  one save before each switch out (it stores `settings.curingSync.visiting`, by which a crash on the wrong set is repaired at the next login), none between the read of a visited set and
  the way back, and one save `CS.SAVE_DELAY` (1 s) after the end, also after a stop or an error (`saveSoon`). A run also stops because a fight or a hunt starts: then
  the save looks again every `CS.IDLE_POLL` (30 s) until `ataxia_curingSyncIdle` says yes. A new run takes the waiting save over. A crash before that save costs one more read of those sets.
- **Which sets.** Only sets the game lists in `CURINGSET LIST` (read once per run, hidden, `009`), and of the class sets only
  those on classDetect's allowed list (`classDetect.validCuringsets`, `class_detect/001`) as well as in its map. The audit
  of 2026-12-16 found 11 mapped sets that the game does not have, and `blademaster`, which it has and classDetect never
  uses: neither is visited. The account is at 22 of 22 sets, so the sync NEVER creates one: a missing set is one line
  (`MISSING`) in the status.
- **THE THREE-WAY MERGE, per row** (`ataxia_curingSyncMerge`; the coordinator's decision of 2026-12-16, after the tier-1
  review found that the first version overwrote the player's own tuning). BASE = the value we last wrote or adopted for
  that set and name (`ataxia.settings.curingSync.base[set][aff]`, saved); OURS = the table now; THEIRS = the server now.
  - THEIRS == OURS: nothing to write; it becomes the BASE.
  - THEIRS == BASE and OURS ~= BASE: a release change on a row the player did not touch. It is written.
  - THEIRS ~= BASE: the player (or another tool) changed it. It is kept and nothing is written; the status lists it as
    "yours (kept)". A `[+]`/`[-]` click or a typed `curing priority` changes nothing in BASE, so it is always "yours".
  - No BASE (the first run, or a new row): NOTHING is written. The status lists "differs from the package: <aff> yours N,
    package M", and one line says so after the run.
  - PINNED (`levi curing sync keep [<set> [<affliction>]]`, the second review of 2026-12-16): every row that differs by
    the last read ("yours" and "differs") becomes the player's for good (`ataxia.settings.curingSync.pinned[set][aff]`, with
    the package's value at that moment). It sends nothing. A pinned row is never written by itself, and a whole-set apply
    skips it too; when the package later changes it, the status says "package changed, yours kept: <aff> yours N, package
    M". Only `levi curing sync apply <set> <affliction>` writes the package's value over it, and that unpins it.
  - Only the player writes over his values, and never in one word for every set: `levi curing sync apply` alone is a
    PREVIEW (it reads and shows, per set, each row "yours -> package" and the command to run; it writes nothing);
    `apply <set>` writes that set's differing rows that are not pinned; `apply <set> <affliction>` writes one row.
    Before an apply writes, the player's values go to the record file as "before apply", and the status keeps them
    ("applied: <aff> yours was N, now the package's M"). The report is replaced only when every write is confirmed.
    Consent is never inferred.
  - A lost line: a write whose 719 line never came stores no BASE. The next read adopts the server's value as BASE only
    when it equals OURS (the write landed); a value equal to the old BASE is written again (it did not land); any other
    value is "yours".
  - A row a live swap holds (`ataxiaPrioSets.live[set]`) is not written, and that set keeps no hash (`held`).
- **A stack level with no row of its own follows its family's base** (`ataxia_curingSyncWant`), the value SSC uses at that
  count, so an old level row on the server (`horror(2)` at 10 under a base of 9) is under the table too.
- **The run** (`ataxia_curingSync{dry, force, mode, set, only, why}`): the sets whose hash differs (`force`, `dry`: every
  set; `mode = "apply"`: the one `set`, or its one row `only`). A set is read with `curingset switch <set>;curing priority list` in one send; the read is 002's hidden read
  (`ataxia_prioReadFor`), and its header names the set, so a refused switch is a read that never comes, never the wrong
  list. The writes go out as multi-set commands, one a second, inside the priority throttle (the sync never queues). A row
  counts as written only on trigger 719's line, and only then is it BASE; a pair with no line is sent once more, then the
  set stops with the names. The hash is stored when every write came back. Then the run switches back to the set it
  started on and reads it (the header confirms it). Each of its switches ends with `ataxia_reapplyDefencePriorities`
  (`.claude/AGENTS.md`, "A curingset switch brings back that set's own defence list").
- **`dry`** reads (it switches and comes back), prints the release changes, what is yours, what differs, what is kept
  though the package changed, and EXACTLY what `apply <set>` would write (the same merge in apply mode); it writes no
  priority and stores nothing. It also reads every allowed class set that the game has, and APPENDS what it read to
  `<profile>/curing_sets_read.tsv` (columns time, set, affliction, priority, kind: `read` or `before apply`; the newest 2,000
  rows are kept; never in git), for an audit: the contents of
  13 class sets had never been recorded. The status names the file.
- **Holds while it runs.** It sets `ataxiaPrioSets.unknown`: no swap, restore or adoption (002) while the server stands on
  a set that the state does not name. A player's `[+]`/`[-]` (`ataxia_prioPlayerRefused`, 002) and `reset prios`
  (`ataxia_sendDefaultPrios`, 001) are refused with one line, and trigger 719 keeps a visited set's lines out of the mirror
  `ataxia.curingprio` (`ataxia_curingSyncVisiting`). It bumps `ataxiaPrioGen` at its switches. A switch by anything else
  (002 `ataxia_switchCuringsetSend`, 008 `ataxia_bashProfileOn`) bumps it too, and the run stops with no further send.
- **When it cannot get home.** No list after the switch back: the server's set is UNKNOWN. `unknown` stays set (no swap)
  until a hidden `CURINGSET LIST` names it, or a caller of `ataxia_curingSyncSettled(set)` (for a future trigger on the
  switch line "You will now cure using the X set."). The status says so.
- **A fault.** Every step runs in `pcall`: an error ends the run (`SYNC ERROR`), goes back to the set it started on when it
  can, else clears the run and leaves the set unknown as above. A run never stays "already running": a reload of the
  package during a run ends the old run (its timers too), and the automatic run 30 s later takes over (`visiting` brings
  the server back; with nothing left to do it settles the server's set with a hidden list).
- **When.** At login (20 s, `login/001`), 30 s after a reload of the package while logged in, 10 s after a spam refusal
  (`normal` is read again), and on `levi curing sync`. Never while `ataxia_curingSyncIdle()` says no: the link is down, the
  bash set is active, a wade, the basher runs, class detect has an attacker or its combat timer, the state names a class
  set, a group fight (the ANSWER of `ataxiaDanger.groupFight()`: from v4.7.713 the check read the function as a value, so
  it was always true and no automatic sync and no nightly refresh ran; fixed 2026-12-17, test in
  `test_curing_sync_2026_12_16.lua`), a player hit in the last 60 s (`classDetect.attackerRecent`, the clock of
  `deffing/008` that every player hit stamps, also one whose lines name no class, and the login), or an affliction (a boon's permanent one does not count, `ataxia_permanentAff`). The automatic run
  then looks again every 30 s; a failed run pauses it 300 s, and after 3 failed runs in a session only the command starts
  one. A run that finds the moment over (or that another switch stopped) goes back to the set it started on, or sends
  nothing when another part moved the server, and looks again 30 s later; that is not counted as a failure.
- **A refusal.** The spam line (787) stops the set and the run goes back. "There is no such affliction." stops the set
  (UNVERIFIED that the game answers a bad name in `curing priority` so: it is AFFLICTION SHOW's answer). Every stop prints
  the set, `REFUSED` and the reason; `levi curing sync status` keeps the last reason per set.
- **A disconnect.** The run stops at once (`sysDisconnectionEvent`), and `ataxia.settings.curingSync.visiting` keeps the set
  it stood on and the one to go back to. The next login's run finds the server on that set, finishes, and goes back.
- **Every write and every result is a decision row** (system `curing`: `sync start`, `sync write`, `sync current`,
  `sync written`, `sync stop`, `sync skip`, `sync held`, `sync wait`, `sync dry`, `sync read`, `sync abort`, `sync error`).
- **The command:** `levi curing sync` (the sets that changed), `dry`, `force`, `apply [<set> [<affliction>]]`,
  `keep [<set> [<affliction>]]`, `status`, `auto on|off`.
  Lesson: `start.curing` (`docs/tutorial.md`).
- Tests: `src_new/tests/test_curing_sync_2026_12_16.lua` (a fake server with one table per set and the real triggers 716 to
  719 and 787); 34 break-backs of 2026-12-16, each failed a test (the dry guard in `setDone` is a second line of defence: a
  dry run never reaches it).
- **Not proven in the game:** that a multi-set command prints one 719 line per pair (only single writes are captured,
  `kb/raw/live/2026-12-15_curing-priority-stacked-name.txt`), the refusal line for a bad name, the answer to a switch to a set
  that does not exist, and the first live run. Live checks 252 and 253.

**The first class layer (2026-12-16, `ataxia/ataxia/011_Curing_Class_Rows.lua`, `ataxiaCuringSync.auditRows`).** The PvP
curing-set audit of 2026-12-16 (the question "Are all of our curing sets correct for the classes they fight against?",
read against the threat matrix and the live read of all 21 sets that day) proposed 28 rows for 7 sets that exist and are
allowed: `depthswalker` 6 (the SHADOW DICTATE amplifiers, recklessness, manaleech, disrupted), `serpent` 6 (the truelock
keys asthma 2, anorexia 1, impatience 2; the bomb's haemophilia, addiction, nausea 5), `shikudo` 6 (asthma 2, the damaged
limbs 4/6, confusion 8), `knights` 1 (asthma, then 2), `waterlord` 1 (haemophilia 5), `unnamable` 2 (the head 4), `infernal` 6
(the damaged limbs 4/6 against VIVISECT, haemophilia 6, confusion 8). Each row's source holds its reason, its grade and the
value the set held that day; the 28 values were checked against the live read (all equal). Under the merge none is written
by itself: the class sets have no BASE yet, so the first run lists every row (28 then, 30 since 2026-12-21, below) as "differs from the package" and the player
chooses `apply <set>` (after the preview of `apply`) or `keep`. The rest of each class set is never touched. Open, from the audit: whether the `shikudo` limb
values were set for our own Shikudo play, and whether VIVISECT's "withered" means a damaged or a broken limb. No second layer: "lower what the class cannot give" and "nausea up against limb classes" were measured on our logs and rejected (2026-12-18, `docs/plans/class-threat-matrix.md`, "Item 2").

**Paralysis alone on top (2026-12-21, `docs/reviews/rca-knights-set-tie-2026-12-21.md`).** Two eaten afflictions at one priority: the server
picks. On `knights` paralysis and nausea both stood at 3, and it ate for nausea 13 times of 15 with both on us (OURS, UNCHECKED, 2026-12-16,
Arcturus). So the package's rows are 30 now: `knights` paralysis 2 and asthma 3 (the audit's 2 would tie with paralysis), `waterlord` paralysis 2
(it held 4, with nausea, under four kelp afflictions; no Water Lord fight measured). The other sets keep their own value. The game's list of
all 21 sets of 2026-12-16 is filed: `kb/raw/live/2026-12-16_curingsets-read.txt`; `test_curing_rows_tie_2026_12_21.lua` lays the rows over it and
fails when an eaten affliction that the class gives shares or beats paralysis there. A swap back (`ataxia_defaultPrioAff`) restores the set's own
value, so the 2 survives `paraAst`. The rows change nothing until the player runs `levi curing sync apply knights` (and `waterlord`). **How he is told:**
the run that reads the set names each waiting row with its two values and that command; a later session in which no set has to be read says once which
sets still wait (`remindWaiting`), until `apply` or `keep`.

**PROPOSAL for the maintainer: sets for the Air Lord, Jester, Magi and Shaman (no code; not built).** These four classes
fight us on `normal` today: their names are in `classDetect.curingsetMap` but not on the allowed list, and the server is at
22 of 22 sets, so a new set needs a slot. Four sets are on the server and on the allowed list, and no code switches to them
(the audit, scope `src_new`): `slowcuring`, `general`, `bashing`, `runewarden` (`bashing` is not the bash profile's `bash`).
Whether the maintainer uses one of them by hand is not known. The rows the audit proposes:

| New set (reuses) | Affliction | On `normal` | Proposed | Reason (the audit's source) |
|---|---|---|---|---|
| `airlord` (`runewarden`: the Runewarden fights on `knights`) | manaleech | 13 | 3 | CLAP's pressure gain (`docs/kill-paths.md`, CONFIRMED KILL n=1) |
| | deadening | 14 | 3 | the same |
| | pressure | 25 | 4 | the Air Lord gives no other eaten affliction (matrix); 001 calls it a smoke cure, which is wrong |
| `jester` (`general`) | tonguetied | 18 | 4 | blocks the stuttering cure (record 2824) |
| | stuttering | 19 | 5 | LIBERATE (record 2823) |
| `magi` (`slowcuring`) | dissonance | 14 | 6 | Convergence at 4 (`.claude/classes/magi.md`) |
| `shaman` (`bashing`) | weariness | 6 | 4 | blocks FITNESS before BEHEAD (`docs/kill-paths.md`); the gain is UNVERIFIED (kelp is random within the herb) |
| `dragon` (no free set: a fifth slot; the maintainer picks which set gives it up) | asthma | 7 | 2 | the Dragon's kill route is the truelock (impatience, paralysis, asthma, slickness, anorexia) plus our class blocker, then DEVOUR, which cannot be cured or walked out of (`.claude/classes/dragon.md`, "Kill routes (all)"; records 1557, 1561, 1573): the same five pieces as a Serpent's, so the `serpent` set's truelock keys (A11, 2026-12-18) |
| | anorexia | 4 | 1 | the same |
| | impatience | 4 | 2 | the same; only his DRAGONCURSE gives it (no venom, `kb/classes/venom-gaps.md`) |
| | weariness | 6 | 4 | his blocker for a Serpent, Monk, Blademaster or knight (`getLockingAffliction`, `src_new/scripts/_groups.yaml`; his curse or vernalius): it shuts our SHRUGGING or FITNESS before the DEVOUR; the gain is UNVERIFIED (kelp is random within the herb) |

The steps, in the game, one set at a time, when idle: `curingset switch runewarden`, `curingset clone normal` (the set
then starts as `normal`, not as the old set's order), `curingset rename runewarden airlord`, `curingset switch normal`.
In the code: on the allowed list in `class_detect/001` (`classDetect.validCuringsets`, lines 94-101) remove `runewarden`,
`general`, `slowcuring`, `bashing` and add `airlord`, `jester`, `magi`, `shaman`; add the seven rows above to
`ataxiaCuringSync.auditRows`. The sync then lists them at its next run, under the same merge.
My recommendation: do the Air Lord and the Jester first (each has a kill route on a row that `normal` holds at 13 to 19),
after the maintainer says that `runewarden` and `general` are not his own; the Magi and Shaman rows are medium to low and
can wait. Reversible: a rename back and the old allowed list. My prediction of the maintainer's choice: all four at once
(memory `decide-and-build.md`); confidence medium.

**The writers of `curing priority`, and what the sync does with each** (census of 2026-12-16, `git grep "curing priority"`
in `src_new/scripts`, `src_new/triggers`, `src_new/aliases`: 22 files hold the literal, 17 files call the swap doors, some both):
- **Whole-table writers that the sync duplicates.** `ataxia_prioSyncCheck` (001): login fallback only; remove when the sync
  has run live (check 253). `ataxia_sendDefaultPrios` via `reset prios` (001, alias `combat_aliases/008`): stays as the
  player's command (a blind write of the table into `normal`, pinned rows too; refused while a sync runs); plan: `reset
  prios` = `levi curing sync apply normal`. The bash install's delta writes (`bashInstallWrite`, 008): the install keeps
  `curingset new` and `clone`; plan: the sync writes the delta after the clone. The branch `lv-bashcure`'s one-shot
  migration of the bash set (`ataxia_bashMigrationCmds`, `PRIO_REV`): it writes without the merge; plan: remove it once
  both are on main, so that a bash change goes through the merge.
- **Live, temporary moves (they stay; the sync never runs while one is up):** the swap doors `ataxia_setAffPrio`,
  `ataxia_sendPrioSwap`, `ataxia_restorePrio` (002) and their callers (the Anti handlers and `ApplySwaps`/`RestoreSwaps` in
  `algedonic_defense_1.0/001`, Damnation `002`, heartseed `swaps/004` and its alias, the fracture triggers 574-577 and
  `increase_fracture_count/001-004`, `runie_dom/011`, tumbling `misc_alerts/004`, the burn park
  in `genrunning/003`); the bash-set door `ataxia_bashSetSwap`/`Restore` (008) and its caller `mnemosyne/024_Tender_Salve`.
- **The player's own tuning:** the `[+]`/`[-]` links (`ataxia_raisePrio`/`lowerPrio`, 002) and typed commands. They change
  no BASE, so the merge keeps them ("yours").
- **Not priorities of afflictions (outside the table):** the defence list (`ataxia_reapplyDefencePriorities` at every
  switch, `deffing/001`, `002_Deffing_Up`, the keepup aliases, prompt 318, `mnemosyne/004`, the fire triggers
  `unknown_checks/005-006`, `dragon/007`, `genrunning/003`); the sip order `curing priority health|mana`
  (`003_Install_System`, `Algedonic.sipMana`).
- **A bare write outside every door:** the alias `defence/001_Sylvan.lua` sends `curing priority damagedrightleg 26` and
  `4` into the active set with no restore. Not examined further.

**Curingsets** (save/load priority configurations):
| Command | Description |
|---------|-------------|
| `CURINGSET NEW <name>` | Create new curingset |
| `CURINGSET SWITCH <name>` | Switch to a curingset |
| `CURINGSET LIST` | List all curingsets |
| `CURINGSET CLONE <from>` | Clone into current setup |

**KNOW WHAT SETS EXIST BEFORE TOUCHING THEM (v4.7.247).** `ataxia/009_Curingset_State.lua`
parses `CURINGSET LIST` into `ataxia.curingsets` (ordered list, per-name COUNTS so duplicates
stay visible, the `(current)` marker, used/allowed) via TEMP triggers armed only when we asked
-- a set-name row is a bare lowercase word and would be a catastrophic permanent trigger.
Queries answer **nil = unknown** as a third state; a caller reading unknown as "no" creates a
set that already exists (burning one of a hard-capped 22) or refuses one that does. This exists
because `ataxia_bashProfileInstall` used to send `curingset new`/`switch` and then write ~55
`curing priority` commands on timers ASSUMING both worked -- at the cap (live capture: 22 of 22)
both fail, the PVP set stays active, and those writes rewrote it, while `installed = true` was
set regardless. It is the one path that bypasses `ataxia_sendCuringPriority`'s guard by calling
`send()` directly. Now: `ataxia_bashInstallDecide` (pure, tested) returns proceed/create/abort,
**an unreadable list ABORTS rather than falling through to create**, `create` re-reads the list
to VERIFY the set appeared before writing, `bashProfileOn` refuses a set proven absent, and
`aconfig bashcuring status` reports what the GAME says instead of the old `installed` flag
(which only ever meant "we ran the installer"). `classDetect.setup()` was equally blind --
`curingsetMap` names 27 sets against a cap of 22 and it sent every `curingset new` silently
(`send(..., false)`), so it could never succeed and never said so; it now plans against free
slots (`classDetect.planCuringsets`, pure + sorted so drops are deterministic) and reports what
it could not create. Command: `curingsets`.

**`classDetect` stays on `normal` while in a party (v4.7.474).** `classDetect.inParty` reads `ataxia.channels.party` (GMCP `Comm.Channel.List`). The target is who the leader calls and many people attack us, so one class says little: the 2026-11-03 group fight switched sets 77 times in 19 minutes.

**The login's placeholder target is no opponent (2026-12-21).** `ataxia_loginTarget` (`login/001`) sets the maintainer's first target under `ataxiaTemp.loginTargeting`: class detect looks the class up and stops there, with no set switch and no attacker state, also when the API answers later (`ataxiaTemp.placeholderTarget`, cleared by the next target change, and by a typed `t <name>` of that same man, which raises no "changed target": `switchTarget`, ataxia/016). Before, his stored class held the curing sync as "a fight: Blademaster attacks" with nobody there (2026-12-18 and 12-20).

**A target change switches the set only while no one is hitting us** (`classDetect.facingClass`, `class_detect/001`). A hit is a class line that names us (`classDetect.noteHit`).

**A stored class ages; a class seen tonight wins (2026-12-17, the Antoninus spar).** Every class we learn goes through
`classDetect.observeClass(name, class, source)` (`class_detect/001`, "A STORED CLASS AGES"): the HONOURS class line
(`additional_information_ndb/007`, at once, not at the closing prompt), a class ability of his that is no attack on us
(the Dragonheal keening, `passive_active/005`), and the web API (classDetect's own lookup and the NDB's, `ataxia_ndb/006`).
It writes the class into the NDB with `classAt` (epoch seconds) and `classHow` (`line` or `api`), raises
`"player class observed"` (the opponent model hears it), and moves the set when he is the one we face (the attacker of the
newest hit with one attacker, else our target while nobody hits us). A class line that hits us (`setAttackerClass`) stamps
the class too. A class older than `classDetect.CLASS_FRESH_S` (one day) or with no stamp is a GUESS: the target change still
uses it (the echo says "a guess: stored N day(s) ago") and asks the API at once. An API answer never overwrites a class a
game line gave within the day (the API can lag a class change), and one that agrees leaves the line's record as it is.
A parent class never replaces its spec (`classDetect.SPEC_PARENT`: Shikudo and Tekura under Monk): HONOURS and the API
say only "Monk", so a Shikudo that a staff line or the record named stays a Shikudo while its OWN stamp is under `classDetect.SPEC_KEEP_S` (7 days; a Monk answer never restamps it, so an old spec
ages out into a Monk guess) and the
set stays `shikudo`; a spec of the fight counts only from a hit under `SPEC_FIGHT_S` (60 s) old (review of f994aa15e, HIGH 1, `docs/reviews/rca-class-freshness-2026-12-17.md`). Each return that
moves nothing writes a `class detect` hold row with the reason (the decision log). An API question that failed
(`sysDownloadError`) or got no answer in 60 s (`classDetect.API_RETRY_S`) is asked again. Why one day: a player can own several classes and switch
between fights, and the check costs no game send and no balance. The case: the NDB held Antoninus as a Runewarden from
November; the spar's target change switched to `knights`; his HONOURS said Dragon and the NDB took it, but nothing told the
curing set, which stayed `knights` (live state read after the fight). `kb/combat/fights/2026-12-17_penwize_serpent-vs-dragon-antoninus_spar.md`.
Tests: `test_class_freshness.lua`. A Dragon is fought on `normal` (no `dragon` set on the allowed list; the rows a `dragon` set would hold are in the PROPOSAL table above, A11).

**An automatic shield waits for a due lock-breaker, for at most 4 s** (`ataxia_shieldWaitsForLockBreak`, `can(x)/003_Lock_breakers.lua`; the user, 2026-11-09: "Lock breaker and then shield"). A new automatic `touch shield` must ask it, unless it answers a blow that lands now.

**CRITICAL: `CURING PRIORITY <aff> <n>` writes a STORED priority into whichever curingset is
ACTIVE.** Any code path that writes priorities while a non-default set is selected mutates
that set permanently. Until v4.7.480 `ataxia_restorePrio()` then wrote the *default* table's value
into the *other* set, rotting it one affliction at a time; it now writes that set's own value (below). Route every priority write through
`ataxia_sendCuringPriority()` (`ataxia/ataxia/002_Prio_Management.lua`), which throttles to
4/sec (server limit 5/sec, Announce #5450) **and** drops stored affliction writes while the
PvE bash set is active. The one exception is the batch at a `classDetect` switch, one `send()` charged to the same window.
A swap we will undo goes through `ataxia_setAffPrio` or `ataxia_sendPrioSwap`, which call it and record the swap. Its classifier matched **letters only** until v4.7.278, so every
stack-suffixed write (`curing priority burning5 9`) slipped the guard into whatever set was
active. The [+]/[-] links in `ataxia_showPrios` write any name in `ataxia.curingprio`. Trigger 717 only fills that cache, and the chain it belongs to could not open on the game's header (716's pattern) since at least the 2026-10-10 capture (fixed v4.7.480), so which names reached those links before then is unproven. `CURING PRIOAFF <aff>` is a *temporary* prioritisation, writes nothing
stored, and is always safe.

**One priority list per curingset (v4.7.480, `ataxia/ataxia/002_Prio_Management.lua`:163-258, tests `src_new/tests/test_curingset_priorities.lua`, on a fake server;
not run in Mudlet; design and limits in `kb/curing/server-side-curing.md`).** The user: "The purpose of curing sets is to set priorities based on the class you are facing. Classes through skills can only give specific afflictions. So we do curing  sets for them. If Infernal can never give impatience. no need for Impatience to be curing priority impatience 2". So a class set's values are its own:
- `ataxia.curingprio` mirrors the ACTIVE set only, once a `classDetect` switch, the login read, a typed switch or a typed list has refreshed it. `ataxiaPrioSets.baseline[set]` holds a set's own values, read from the game, and `ataxiaPrioSets.live[set]` names the swaps the game has not confirmed back.
  `ataxiaPrioSets` is not saved with `ataxia`; a package reload or a connection keeps all but the reads in flight (`ataxia_prioSetsReset`, :234). For a Mudlet restart the names left up and their own values go to `ataxia_curingset_swaps.lua` in the profile folder (:179).
- **The switch is one send** (`ataxia_switchCuringsetSend(name, from)`, :595; `classDetect` calls it through `switchSend`, `class_detect/001`:214): the set we leave goes back to its own values, then
  `curingset switch <name>`, then `curing priority list`. Queued stored writes are dropped, and defence writes are kept. The cache empties, so `ataxia_getPrio` answers 0 until the list arrives. A read lost on a repeat visit or on `normal` is not asked again, so that visit's cache stays empty (Limits in the kb page).
- **The read is hidden.** Trigger 716 now matches the real header (`Your affliction curing priorities for the priority set <name>:`). Its old exact pattern could not match that header, so 716/717/718 could not open on it since at least the 2026-10-10 capture.
  A list the user types still prints the game's own lines and changes no baseline, and it now refreshes the cache and saves.
- **The restore rule.** `ataxia_restorePrio` (:469) on a class set writes that set's baseline value, else the value the file kept for a name left up at a restart, and nothing when neither is known. **`normal` is a set like the others since 2026-12-24** (`ownSet`, `restoreValue`): its own values are the ones that the game listed in this session, and the table in `ataxia_defaultCuringPrios()` answers only for a name that the list does not hold. Before that list no swap goes out and nothing is put back. The login reads it, hidden (one `curing priority list`); after a load in the middle of a session the first wanted swap asks for it. Until then the table answered for every row: one cure of anything wrote impatience and slickness over the player's own values, with no swap up (`docs/reviews/rca-own-curing-values-2026-12-24.md`). Nothing in the save answers a restore: the sync's report can be old. The name stays live until trigger 719 confirms that value, so a refused or dropped restore goes back at the next switch.
- **A swap needs a baseline.** `ataxia_setAffPrio` and `ataxia_sendPrioSwap` (:458) write nothing on a set whose list has not been read (they ask for it when no read is on its way), or on any set while it is unknown; a read that gave way is asked again, up to 3 times, and after 30 s a wanted swap may ask again. A wait for room in the throttle is no try.
- **A typed `curingset switch` is followed (2026-12-24, `ataxia_prioSwitchSeen`, `follow`).** Trigger 815 names the set; when none of our switchers sent it, `ataxiaPrioSets.typed` holds that set, and swaps, restores and typed values belong to it. `classDetect`'s own state does not move: its rules decide when a fight changes the set. The set is read 1.1 s later, hidden, and a `reset prios` still on its timers stops. Our next switch, a login or the sync's answer ends it. Until then values of `normal` went into that set. A typed switch to the bash set with the profile off: nothing of ours goes in.
- **The answers come in the order of the commands (2026-12-25), and a command can go out between two answers.** These rules follow, all in `002` and `deffing/001`:
  - *Every* switch of ours has its own mark until its answer (`ataxia_expectSwitch`, `ataxiaTemp.switchExpect` is a list). `classDetect` sends two inside one round trip (`kb/raw/logs/ours/2026-12-17_194826_Arcturus.log`:4279-4378, 4678-4786); with one mark our own first line counted as typed, and a swap in the gap was booked on the set that we had left and then taken for the other set's own value.
  - A write with no answer yet, when the line of a typed switch comes, was carried out after that switch, so it stands in the new set (`landedIn`): there the name is a swap of ours, never that set's own value. If that set was never read, the own value is lost: LEVI says so once (`sayUnknownOwn`), and the number that the player types then counts.
  - The header of our own read names the set that the server is on. Another name than we asked for means that our switch was refused (trigger 844, "You have no such set.") or that the server was moved before the package listened: LEVI follows it (`ataxia_prioListHeader`). Before, each wanted swap asked again and printed the list.
  - A line that names the set of our switch is not ours while no restore that left with that switch has an answer (`ataxia_prioBatchDue`, the `batch` of the mark): the player typed the same switch just before. A refusal (trigger 787) counts as an answer (`ataxia_prioWriteRefused`).
  - When our own read is answered, each write before it has had its line or gets none, so the expected lines go (`beginRead`). A name that the list shows at its own value, with no line due, has no swap up, and its mark ends (`ataxia_prioListEnd`). A mark left behind undid the next number that the player typed, once. A marked name with no known own value whose listed value we never wrote in this session (`sentValues`) shows the player's own.
- **With an empty cache only a swap of ours is put back** (2026-12-25, `ataxia_restorePrio`). After a switch the cache is empty until the list comes, and each cure in that gap wrote its row. A restore also goes out when the cache shows the own value but a swap is still on its way (`swapDue`).
- **A switch that the player types while something else holds the server** (2026-12-25, `ataxia_prioSwitchSeen`). During a curing sync the run ends and sends nothing more (`ataxia_curingSyncForeign`); until then the rest of its rows went into the typed set. During a hunt the bash profile counts as `away`: at its end no value of the bash set goes into the typed set, and the bash set's own values go back at the next hunt. A row command of the sync that is already on its way still lands in the typed set.
- **A one-shot swap waits for the list** (2026-12-25, third argument of `ataxia_sendPrioSwap`): the parked burning of a Fire Lord, the tumble and `syl` send once and never again. It waits 10 s at most; a restore of the name or a switch ends the wait. A caller that takes nil for "not up" and does not put the swap back must not use it (the tender-salve rule).
- **A class set that the player does not have** (2026-12-25, `classDetect.setFor`): the allowed list is the maintainer's. When the game's own list has no such set, the fight stays on `normal`, with one row in the decision log. Until then each such fight sent a refused switch, the whole defence list once more, and said "Switched curingset to". A line of trigger 815 that names a set adds it to the list, and a `curingset new` that goes out makes LEVI ask for the list once more, hidden (`ataxia_curingsetMade`).
- **A swap to the value that the row has anyway leaves no live mark** (impatience 4 against an Infernal): no restore would ever end it, and a number typed later would not count as the player's own. The same when a line that no write of ours explains brings a raised name to its own value (`reset prios`, or typed).
- **The Sylvan park has its own end (v4.7.805).** Facing a Sylvan, `ataxia_heartseedDisable` (`swaps/004`) puts the eight damaged and mangled arm and leg names at 26 (ignored). `ataxia_heartseedWatch` looks every 5 s while one of them is a live swap (`ataxia_prioLive`, 002) and restores them when no Sylvan is among those who hit us or is our target in this room. A cured heartseed restores them at once. `docs/reviews/rca-sylvan-park-2026-12-22.md`.
- **The sip, moss and batch lines of a slow** (`misc_scripts/004`) are no priorities, and the sync does not know them. `ataxia.slowLinesOwed` (saved) stands from `retardationOn`; after any slow the next login sends the normal lines once more (`ataxia_slowLinesAtLogin`), because Mudlet can report a drop seconds after it, so nobody knows whether the first ones arrived.
- **The potash lines in the tower (v4.7.818).** `ataxia_sipLine("mosshealth" / "mossmana")` answers 90 in the Mnemosyne (also on a guessed leave), else 70; the player's own `sip.chosen` wins. `ataxia_mossLines()` sends the pair when
  it differs from what we sent (`ataxiaTemp.mossSent`): on "mnemosyne entered", at each "mnemosyne confirmed", from `ataxiaBasher_mnemOutside`, and at login. `ataxia.mossRaised` (saved) lowers a line that a restart left up.
  Not raised with Elixir Addict or with under 400 potash and irid moss in the rift. A slow owns the lines until `setNormalSip`. Not covered: under aeon alone the server spends its one command at a time on it as well,
  now from 90% down. Tests: `test_tower_potash_2026_12_22.lua`.
- **Font of Creation (v4.7.819): mana is our life.** While the boon is held in the tower, `ataxia_sipLine("sipmana")` answers 90 or the player's own higher line, and `ataxia_fontLines()` (called by `ataxia_mossLines` and at login)
  sends it and asks `Algedonic.sipMana("font of creation", on)` for the order. `ataxia.fontRaised` (saved) lowers a line that a restart left up. The boon flag is not saved: after a restart in the tower the lines are normal until the BOONS list.
  Tests: `test_font_of_creation_2026_12_22.lua`.
- **The mana line where corrupted priests come (v4.7.849, `mnemosyne/032`).** Under it the server uses no CLOT and no FOCUS (`curing manathreshold <n>`, 45 in every CURING STATUS of ours). While a corrupted priest can come it is 56, or 65 with Savant: his blow kills at once under half mana.
  `P.sync()` sends it on the vitals when it differs. A slow owns the curing until it ends (a line chosen in it goes with `setNormalSip`). Afterwards the player's own line comes back: `levi setup sipping manathreshold <n>` (`sip.chosen`),
  else the one that he typed (`curing manathreshold <n>`, read by `ataxia_hiddenHpSent` -> `P.typed`) or that CURING STATUS showed (`P.statusRow`, trigger `curing/003`), both in `sip.manaSeen`, else 45. A line typed while ours is up is kept for later, and the newer word wins over `sip.chosen`. Each order of our own is marked (`ataxiaTemp.statusSendingOurs`: `P.sync`, `setNormalSip`, `levi setup sipping`), so also a typed number that equals our raised line is known as the player's; each new number is saved at once.
  When his line is not known, `P.sync` asks CURING STATUS before it raises (the game answers in order, so the row of THAT ask is still his, a 56 or 65 too; basher/018 counts what was sent, and a row that was asked for before he typed a number is older than his word), but not with a denizen here (`askBusy`, basher/018): then his line stays unknown, 45 comes back at the end and LEVI says so. Before ours is up a quiet moment asks too (`ataxia_curingStatusWanted`).
  **The game's row outranks our note.** Two saved notes: `ataxia.priestFloor` (the line that stands while ours is up) and `ataxia.priestOwed` (a raised line whose order back no row has confirmed). A 56 or 65 in the game is ours only while `priestOwed` says so; without it that number is the player's own.
  Both notes are on the disk before the order goes out, so a crash of the client between the two leaves no raised line that nobody knows; `P.atLogin()` sends the line of now once more. A row less than 10 s after an order of ours can be older than it and decides nothing.
  The order of the sips goes through `Algedonic.sipMana("corrupted priest", on)`: on under 60% mana, off over 66%; not at health under 50% (once on, it stays until health is under 40%), but at 52% mana and less at any health, because his next blow kills (then it stays on while mana is 55% or less). A CLOT that the player types ignores the line. Tests: `test_priest_mana_2026_12_24.lua`.
  *Who took our mana under the line* (OURS, 12 raw records of 2026-12-21 to 24, before v4.7.849; one reader, UNCHECKED): in the 10 minutes after each sight of a corrupted priest 131 drops of mana ended under 56%. 112 of them were the server's CLOT (3,028 points of the maximum together), 3 its FOCUS (33 points); 1 was a CLOT that the player typed (19 points, the priest seen 305 s before), and the rest were single
  costs of 1 to 9 points (satiation, a rage ability). So the raised line covers what happened, and nothing else was built. All 17 typed `clot 1000` of those days came at 45% mana or less, where the server had stopped; none with a priest in the room.
- **A value the user tunes is adopted, on every set** (`ataxia_prioTuned`, from trigger 719), but not for a name whose swap is up at that moment. What the sync writes (`apply`) counts row by row as the game confirms it, and `reset prios` command by command as it goes out (`ataxia_prioOwnWritten`). `ataxia_sendDefaultPrios` stops at a `classDetect` switch, a typed switch or bash on (`ataxiaPrioGen`). No write passes the queue, except the one send at a switch, which drops the queued stored writes first.
- **A confirmation line is never adopted by the wrong set.** The line can arrive from the set we left at any lag. `echoes` (:366-409) lists the lines we expect per name: leaving (a name going back at a switch), cancelled (a restore overtaken by a newer swap) and plain (a swap's own line). A line takes the oldest entry of its number (2026-12-25: the answers come in the order of the commands; before, a cancelled one first, then a leaving one); a name's list is trimmed to 8 by dropping its oldest entries that are not leaving. A line with no entry is not adopted during the quiet window while replies are overdue (`quietUntil`).
- **Login does not know which set the server is on.** `ataxia_prioLoginStart` (:812) marks it unknown first: no swap, no restore and no adoption until it is known. A six-class `ataxia_loginCuringsetNormal` (`login/001_Login_Function.lua`:19) makes it known and moves a bash session's `restoreTo` to `normal`. `ataxia_prioLoginRead` (:822), last in `levilogin`, asks with a hidden `CURINGSET LIST` and sends no switch; it also reads the list of that set, hidden. With the bash profile active the set stays unknown until bash off names it (`ataxia_prioBashReleased`, :862). A link drop sets `offline` (:265): no switch, no restore, and no state change until `levilogin`.
- **`reset prios` asks the game first** (`ataxia_resetPrios`, `001_Default_Curing_Prios.lua`:187): it writes only on `normal`, and otherwise prints one line and writes nothing. While bashing it does not ask and leaves the bash set first, as before, so the global table lands in the set it returns to.

**PvE bashing curing profile** (`ataxia/ataxia/008_Bash_Curing_Profile.lua`, v4.7.172): the
default table (`001_Default_Curing_Prios.lua`) is tuned entirely for PvP, which loses bashers.
Its stated reason named two contended balances that the PvP ordering spends on afflictions that do
nothing to a denizen. **The first is WRONG: potash/moss does NOT share the eating balance.** It has its own
clock (settled 2026-11-07, `kb/CONFLICTS.md` #11, now Resolved): in our Serpent spar all 4 of Saibel's potash
eats fell inside her herb eat-to-eat, one 0.001 s after a magnesium (`kb/raw/logs/ours/2026-11-07_164635_Saibel.log`
rows 415, 418), and her herb eats stayed 1.506 s or more apart around them; Mystor's client already timed moss on its
own `[Moss Recov]`, and an Apostate ate plumbum and potash in the same second. So moss costs the basher no cure-mineral.
The second stands: **mending/restoration shares the SALVE balance with crackedribs/fractures/traumas**. So the PvE table
inverts it — cure-channel blockers (anorexia/slickness/paralysis) > limbs at 4-6, broken legs (4) before broken arms (5) since v4.7.775 (a broken leg refuses STAND: prone, no attack and no shield; arms gate
the attack, legs gate every escape) > damage math > salve competitors parked at 20 > junk
mental spray parked at 25. It also **re-flattens the PvP burn escalation** (`burning4`/`burning5`
back to the base): burning is salve-cured, so the PvP `burning5 = 2` -- which exists because broken
head + burning 5 IS Damnation -- would outbid every limb for mending, and a denizen cannot perform
Damnation. Held in a server-side `bash` curingset so the swap is ONE command
rather than ~55 throttled pushes (~15s). Switched on `"basher enabled"` / `"basher disabled"`;
opt-in via `aconfig bashcuring install`. A priority at/above `ataxiaBashProfile.PARKED` (20)
means SSC will not cure it, so it stays up for the whole fight — **anything testing
"affliction-free" must treat a parked aff as not-an-affliction** (see `S._afflicted` in
mnemosyne/009, whose recovery hover would otherwise never land). Full detail in
`memory/curing.md`.

<a id="tender-salve"></a>
**Burning under a permanent tenderskin (2026-12-15, `mnemosyne/024_Tender_Salve.lua`).** Under Tenderised Flesh every salve
costs about 5.6% of our maximum health ("The pain of your burned skin meeting salve makes your head spin.", three deaths in
ripple 52; the facts: `kb/mechanics/mnemosyne-affixes.md`, "Tenderised Flesh: every salve hurts"), and burning left alone
ticks for under 1% every 10 s (`kb/afflictions/README.md`, section 5). While `ataxia_permanentAff("tenderskin")` names a boon
or an affix (only in the tower), on every `gmcp.Char.Vitals`:
- **Burning stays:** `burning burning2 burning3 burning4 burning5` at 26 ("ignored"). It is cured again only when its ticks
  since it began (each "Flames lick around you - you are on fire!" and the `Health lost: N (fire).` row after it, trigger 148
  through 351) have cost at least one salve's pain (rent until the rent equals the price), AND that pain leaves us at or
  above the escape line (`S.escapeLine`) and alive. The pain is the largest share measured on its own line (151 through 351),
  never below 5.59%. Once SSC has cured it, the count starts again and burning is parked again.
- **One salve takes one stack.** On burning of two stacks or more a salve takes one ("The fires consuming you diminish
  somewhat.", trigger 150; the raw wade record 2026-12-15_105006 at 11:25:05.791: `-aff burning (4)`, `+aff burning (3)`), so
  the ticks that paid for it are spent: `burnCost` drops by one salve's pain. "The raging fire about your skin goes out." ends
  the count. Without this, a denizen that adds a stack each tempest kept the count above the price and SSC salved on.
- **Not insulation** (review of 2026-12-15, M5): with insulation off a frost hit gives shivering, the next one frozen, which
  caloric cures with the same pain and which slows every move. Which is cheaper during an escape is not in the data, so the
  caloric keep-up stays as it is (live check 213).
- **Not touched:** limbs and restoration (a broken leg gates every escape), caloric, frozen and shivering.
- **Waits on the game:** each burning write expects "You have set the '<name>' affliction to the <n> priority." (trigger 719)
  within 3 s; without it the write goes again, three tries in all. A write in the other direction never waits for the last
  one's answer (re-review N1: with only the base confirmed, a re-park waited 3 s while the salve came back each second). A write whose base `burning` came back stands even when the
  stacked names print nothing (the game names them `burning(5)`, captured 2026-12-15, live check 211; 719 folds that to `burning5`). Every change and every refusal is a
  decision row, system `curing`.

**The bash set values of the 2026-12-16 audit (`E:/TAOM-handover/sessions/achaea-bash-curing-audit-2026-12-16.md`; every count is OURS, UNCHECKED).**
shivering 15 -> 8, frozen 15 -> 8, confusion 12 -> 7 (the game: "Confusion extends your equilibrium recovery rates by 100%",
`kb/afflictions/database.md:278`; the old comment "costs the odd round" was wrong), flushings 5 -> 12, pyramides 6 -> 12, rebbies 7 -> 9;
sandfever 4 and mycalium 5 stay. The set lives on the SERVER, so a saved install is migrated once: `ataxiaBashProfile.PRIO_REV` (now 3) against the
saved `bashcuring.prioRev`; `ataxia_bashProfileOn` asks `curingset list` after the switch and sends the moved values (`ataxia_bashMigrationCmds`, `MIGRATE[rev]`) only when the
list shows the bash set as `(current)` (719's line names no set; the switch's own answer line is NOT captured: UNVERIFIED, live check 251); the marker is
stamped only when trigger 719 has answered every line with its value while the set is active (`bashMigrationConfirmed`); after 20 s without
it one echo says which names were not confirmed and the next activation sends again. A fresh install stamps it at its end. The next change of a value adds a revision and its names to `MIGRATE`. Live proof
pending: the next wade after the reimport must echo "brought up to revision 3" once. A recklessness order sent before the Bravado line is released by that line.

**Revision 3 (v4.7.787, 2026-12-21): hypochondria, shadowmadness and depression at 3, right below paralysis (2).** The maintainer: they "need to be cured or
else we keep gettin afflictions". The game agrees (`AFFLICTION SHOW`): hypochondria gives others, shadowmadness gives "various madnesses", and depression
turns each symptom of a madness into health and mana damage. Meldscorned gives all three. Shadowmadness and depression were parked at 25 as "junk mental spray"
until then, and hypochondria stood at 6. Paralysis is in the migration too, because the server's set held it at 3 (`CURING PRIORITY LIST`, OURS). The game's
answers to the four writes: `kb/raw/live/2026-12-21_mending-out_restore.txt`, part 5. Retribution and parasite, also of Meldscorned, stay where they were.

**A swap on the bash set (2026-12-15, `008_Bash_Curing_Profile.lua`).** The bash guard still drops every other stored write
on that set. `ataxia_bashSetSwap(names, value)` and `ataxia_bashSetRestore(names)` are the one door: they pass the guard
(`ataxia_sendCuringPriority(cmd, silent, true)`), go now or not at all (never queued, so they cannot drain onto another set),
and put back THE BASH SET's own value (`ataxia_bashSetOwn`: the delta, else the values of the set the install cloned, else
the family's base). The install records that set (`clonedFrom`): `normal` means the table in 001; a class set means its
baseline as 002 read it, and a name with no known value gets no swap. An install before the field is taken to be from `normal`. `ataxia.settings.bashcuring.swaps` is saved on purpose (the server keeps a swap over a restart) and a
name leaves it only when trigger 719 confirms its own value. Leaving the set (`ataxia_bashProfileOff`, and a classDetect
switch while bashing) puts the swaps back IN THE SAME SEND, before the switch; coming back puts back what a lost restore
left; a class switch while bashing, and the login's switch to `normal` (`away`; review H1) shut the door until the profile
is switched on again. The answers to the restore sent with `ataxia_bashProfileOff` come from the set we return to: a 3 s quiet
window keeps them out of a class set's baseline (review H2; 002 `ataxia_prioTuned`). A classDetect switch while bashing needs
none: no set adopts a line while the bash profile is active (`classSetActive`). The install's clone
clears the list. Tests: `src_new/tests/test_tender_salve_2026_12_15.lua`, the three replays `2026-12-15_115625`, `_115859`,
`_120943`.

**Manual Queue:**
| Command | Description |
|---------|-------------|
| `CURING QUEUE ADD <cure>` | Add manual cure to queue |
| `CURING QUEUE LIST` | List queue contents |
| `CURING PREDICT <aff>` | Tell system you have an affliction |
| `CURING PRIOAFF <aff>` | Temporarily prioritise an affliction |

**Example Pattern (Ataxia style):**
```lua
ataxia.afflictions = ataxia.afflictions or {}

local function affsAdd()
  local aff = gmcp.Char.Afflictions.Add.name
  ataxia.afflictions[aff] = true
  raiseEvent("aff gained", aff)

  -- Special handling
  if aff == "amnesia" then
    send("touch flaws")
  elseif aff == "aeon" then
    send("curing batch off")
  end
end

registerAnonymousEventHandler("gmcp.Char.Afflictions.Add", affsAdd)
```

#### The equilibrium watch (2026-12-07)

`ataxia_eqWatchTick` (`ataxia/014_Balance_Timers.lua`), called on every GMCP `Char.Vitals`
(`update_stuff/004_ataxia_Vitals_Update.lua`, in `pcall`), in and out of the tower.

- **Why.** In a Mnemosyne wade (`kb/raw/live/2026-12-07_disrupted_eq_stuck_margam.txt`) a blackout ended with
  equilibrium down; `004_Aff_gains_losses` sent `curing predict disrupted` and SSC concentrated once. From 12:35:17
  the equilibrium stayed down three minutes, and nothing of ours noticed. Only the maintainer's own `diag` at
  12:38:18 was followed by "You begin intense concentration to restore your equilibrium." (the line of
  CONCENTRATE; no trigger of ours sends it on "You must regain equilibrium first.", searched in `src_new`, so
  that one is SSC's or the game's, UNVERIFIED which). The maintainer: "We didnt notice EQ never came back and
  didnt try and figure out why". Disrupted "will keep you permanently off of equilibrium"; its only cure is
  CONCENTRATE (`kb/afflictions/database.md`, `disrupted`).
- **When it runs.** Only on a GMCP `Char.Vitals` update (every prompt). It has no timer of its own: when the
  game sends no prompt, it does not run and nothing retries.
- **The bound.** A game cost line of ours ("Equilibrium used: 1.53s.", trigger Recovery Used ->
  `ataxia_noteRecovery`) that ends after the loss began: its time + 3 s. A loss with no such line: 10 s (the
  longest cost line in `kb/raw` is 6.25 s). No cost line seen at all this session: 30 s, because CONFIG
  SEEBALANCES is OFF by default (`002_Check_For_Any_Missing_Variables.lua`, `ataxia.settings.seebalances = false`;
  `login/001` sends `config seebalances yes` only when it is on). A long action of ours (base costs of 10 and
  20 s exist in `kb/classes`) prints its own line and moves the bound.
- **The loss ends on the game's line.** "You have recovered equilibrium." (`balances/007_EQ` ->
  `ataxia_eqWatchRecovered`) ends it, as eq "1" in GMCP does: a queued attack runs right after that line with
  no prompt between (the raw file, Part B), so GMCP may never show eq up between two rounds.
- **What it does.** `concentrate`, at most 3 tries, 5 and 10 s apart; each try one `[cure] EQ STUCK` line and one
  decision row (`eq watch`). The line says "the cure of disrupted" only when `ataxia.afflictions.disrupted` is
  set; else "unexplained, in case we are disrupted". After the third, one line that says to `diagnose`; when
  the equilibrium returns, `EQ BACK` with the time. Paused: no send, one line. Dead: nothing. Every return
  names its reason. It does not DIAGNOSE (that spends the equilibrium an escape may be waiting for). A fault of
  the watch is said once by the vitals handler. The state is `ataxiaTemp.eqWatch`, cleared at load and at each
  login (`gmcp.Char.Name`, handler id `ataxiaTemp.eqWatchLoginH`).
- **A stall of the line is no loss (v4.7.808).** On 2026-12-17 19:59:49-55 (OURS) nothing came from the game for 6 s; the first packet of the
  backlog still said eq "0", CONCENTRATE went, and "You have recovered equilibrium." stood 3 ms behind it. When no vitals came for more than 1 s
  (`EQW_STALL`) the watch looks again 0.5 s later (`EQW_LOOK`, `W.lookAt`) and sends only if the equilibrium is still down.
- **Never over a running CONCENTRATE.** "You begin intense concentration to restore your equilibrium."
  (`curing_bals/015_Concentrate_Begun`, ours, SSC's or by hand) holds the watch 4.5 s (its cost, 1.53 s OURS in
  the raw file, + 3). And when trigger 348 ("You are already concentrating on regaining equilibrium.") comes
  within 3 s of the watch's own CONCENTRATE, `ataxiaBasher_onConcentrateLine` holds its `cq all` + DIAGNOSE:
  SSC's belief is not wrong then, and the `cq all` would wipe the queued step or attack.
- **Not seen live yet:** what the game answers to CONCENTRATE when we are not disrupted.
- Tests: `src_new/tests/test_eq_watch_2026_12_07.lua`.

**The Pariah defence set `pariahDefence` (2026-12-18).** Against a Pariah: voyria to 1, held plagues to 4 once two stand (LATENCY needs three), haemophilia and thinned blood to 4, all behind paralysis 3, each restored at its cure; plus the voyria window (tree, shield). Weighted by the maintainer's answer to ach-17. Its home: `.claude/classes/pariah.md`, "Phase 4" (`Our defence against a Pariah (built)`).

#### Class rules against a Magi (the Magi wave, 2026-12-17)

Tabs's three rules ("Tabs, via the maintainer, 2026-12-17"; she is evidence, not authority), all in `algedonic_defense_1.0/001_Anti_Priorities.lua`.
The two new ones run from `Algedonic.AntiMagi` (only while we face a Magi) and only while the Magi swap is on (`ps.magi`, `aconfig prios`).

| Class | Rule | Code | What gives it back |
|---|---|---|---|
| Magi | Asthma before fulminated (since before 2026-12-17) | `Algedonic.AntiMagi`, the prioaff slot | the slot rules |
| Magi | Frozen over burning, UNLESS conflagrated: a conflagration ends only with every ablaze stack cured (`kb/afflictions/class-cures.md`, the conflagration row), and it is DESTROY's condition. Conflagration on us: `burning`, `burning4`, `burning5` to 1, over frozen's 2 (the Magi swap). Frozen or shivering with no conflagration and the burning family at or over frozen's slot (the dehydrated swap puts it at 1): the family to frozen's value + 1 | `Algedonic.magiBurnOrder` | the condition gone (to 1 while dehydrated stands, else the set's own value through `ataxia_restorePrio`); handlers on `aff cured` (when we face another class), `changed target`, `player death`, `gmcp.Char.Afflictions.List`, and the file's reload. Owner: `ataxiaTemp.magiBurnOrder` = the kind and the value WE SENT: a release within one round trip of our write restores by that value, not by the confirmed mirror, which still holds the old one (review 735, C4). The swap's write "in this pass" is a `gainedAt`/`lostAt` stamp under 0.5 s old, never `==` on `getEpoch()` (C2) |
| Magi | FOCUS without fulminated by default, WITH it while anorexia or stupidity stands (a successful focus while fulminated paralyses: `kb/raw/live/affliction_show/fulminated.txt`) | `Algedonic.magiFocusOrder`: `curing focus withfulminated` / `withoutfulminated` (syntax UNVERIFIED: live check 615) | the same paths; the owner `ataxia.settings.magiFocusOurs` is saved on purpose (the server keeps the setting over a restart, as `sipOurs`). The answer to the command is not captured, so the CURING STATUS row "Focus with fulminated: Yes|No" (trigger `curing/003`, `Algedonic.magiFocusStatus`) settles it: No clears the flag, so a refused syntax does not block the next try (review 735, C5) |

Known cost (MODEL, not measured): with frozen, dehydrated and burning on us, the dehydrated swap in `ApplySwaps` writes the family to 1 on each
burning gain and this rule writes it back on the same pass (`ataxia_sendPrioSwap`, after the `gainedAt` stamp): two writes of three names
each such event. The fix that removes it is one test in the `ps.magi` branch of `ApplySwaps` (no raise while frozen or shivering stands
without a conflagration), left until the defence review branch `fx-def` that edits the same file is merged.
Tests: `src_new/tests/test_magi_wave_2026_12_17.lua`.
