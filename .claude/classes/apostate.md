# Apostate

## Metadata
- **Type**: Base Class
- **Combat Style**: Affliction | Damage
- **Difficulty**: Medium
- **Lock Affliction**: Voyria (blocks immunity elixir sip, cured first by Demon Syphon)

## Skills
```
Evileye: Gaze-based affliction application (delivers ALL lock afflictions)
Necromancy: Death magic, corpse manipulation, and Daegger Hunt
Apostasy: Demon summoning (Baalzadeen) and unholy powers
```

Costs on this page are BASE (the game's records, `kb/raw/abadmin/`) unless a line names a player. Ours in equilibrium: base x `ataxia_eqFactor` (the Aldar
Diadem x0.85): FEED 5.00 -> 4.25 s, BELCH 4.00 -> 3.40 s, DISFIGURE 3.00 -> 2.55 s.

## Core Combat Mechanics
```yaml
combat_style: "Affliction-heavy momentum-based class"

evileye_afflictions:
  description: "Can deliver ALL lock afflictions via Evileye alone"
  lock_affs: [asthma, anorexia, paralysis, impatience]
  slickness_note: "Only SICKEN gives it, and only with manaleech up: manaleech first, then slickness, then damage (record 102)"
  kelp_curses: [asthma, clumsy, weariness, sensitivity]   # only an eaten kelp or aurum cures these; focus does not
  goldenseal_curses: [impatience, stupid, dizzy, epilepsy]  # focus also cures all but impatience, and impatience blocks focus
  balance: "BALANCE, not equilibrium: STARE 1.90 s, DEADEYES 2.30 s for two. It needs equilibrium UP, so an equilibrium spend delays it"
  shields: "TRUESTARE: a magical shield does not stop an evileye (record 113). CURSEWARD does, until BREACH"

instakill:
  name: "Catharsis"
  condition: "Target at 50% mana or below"
  counter: "Prioritize sipping mana over health"

passive_cure:
  name: "Demon Syphon"
  tick: "Every 12 seconds (Mystor's log, 2026-10-11)"
  priority: "Always cures voyria FIRST if present"
  counter: "Time voyria application to land right after syphon tick"
```

## Daemonic Entities
```yaml
baalzadeen:
  description: "Primary demon companion, always with Apostate"
  abilities:
    syphon: "Passive cure every 12 seconds (exactly 12 in Mystor's log, 2026-10-11; passive_syphon = 12.0)"
    restore: "Heal Apostate's health and mana (uses balance)"
    apathy: "Apostate takes no damage for 10 s, then 60% of the total in one blow (record 190)"
    trace: "Track target's movements (useful vs serpents)"
    strip: "Remove defenses"
    sear: "Fire damage"
    beckon: "Pull targets from adjacent rooms"
    catharsis: "Instakill at 50% mana"
  notes: "All abilities consume Baalzadeen's health"

bloodworms:
  description: "Summoned in room and adjacent rooms"
  afflictions: [masochism, dizziness, damage]
  trigger: "Activates when you are UNDEAF"
  counter: "Keep deafness up"

fiend:
  description: "Bleeding-focused entity (mutually exclusive with Nightmare/Daemonite)"
  effects:
    - "Applies bleeding"
    - "Applies haemophilia"
  synergy: "Combines with Daegger Hunt for massive bleed"
  danger: |
    Low bleeding builds up, then haemophilia applied.
    When you cure haemophilia, you've built up 600+ bleeding.
    Clotting drains mana significantly -> Catharsis range.
  counter: "Curseward or leave room when bleeding exceeds 500"

nightmare:
  description: "Sleep-focused entity (mutually exclusive with Fiend/Daemonite)"
  afflictions: [hypersomnia, dementia, hellsight]
  kill_route: "Opens sleep lock potential (rarely used, unreliable)"
  counter: |
    Put metawake up when afflicted with hypersomnia (if not low mana).
    Drop metawake when hypersomnia cured.
    Warning: Metawake has high mana drain.

daemonite:
  description: "Hinder-focused entity (mutually exclusive with Fiend/Nightmare)"
  effect: "Throws you off balance periodically"
  usage: "Mostly used as group combat hinder"
  counter: "Leave room"
```

## Kill Routes

### Primary Kill: Catharsis (Mana Kill)
```yaml
type: execute
summary: Drain mana to 50%, then Catharsis for instant kill

prerequisites:
  - Target must be at 50% mana or below
  - Baalzadeen must be present

steps:
  1: "Apply afflictions via Evileye to pressure curing"
  2: "Use Fiend + Daegger Hunt for bleeding pressure"
  3: "Target clots bleeding, draining mana"
  4: "Apply manaleech for additional mana drain"
  5: "When target at 50% mana, CATHARSIS <target>"

notes: "Primary kill method - always watch target's mana"
```

### Alternative Kill: Affliction Lock
```yaml
type: affliction
summary: Use Evileye to deliver all lock afflictions

steps:
  1: "Apply asthma via Evileye (blocks smoking)"
  2: "Apply anorexia via Evileye (blocks eating)"
  3: "Apply manaleech (required for slickness delivery)"
  4: "SICKEN again: slickness (blocks applying). With anorexia in the same round, as Pharaus did"
  5: "Apply paralysis via Evileye (blocks tree)"
  6: "Apply impatience via Evileye (blocks focus)"
  7: "Apply voyria for class-specific lock"
  8: "Damage to death or Catharsis"

required_afflictions:
  - asthma: "blocks smoking"
  - anorexia: "blocks eating"
  - slickness: "blocks applying (needs manaleech first)"
  - paralysis: "blocks tree"
  - impatience: "blocks focus"
  - voyria: "blocks immunity, but cured first by Syphon"
```

The order behind asthma that killed (Pharaus, ANOTHER PLAYER): impatience, manaleech, then anorexia with SICKEN, 7.1 s from asthma to the softlock. See
"Tempo" below.

### Alternative Kill: Corrupt Burst
```yaml
type: damage
summary: Stack afflictions then Corrupt for massive damage

prerequisites:
  - Target must have many afflictions
  - Works best with Int spec (Grook Apostates)

steps:
  1: "Stack afflictions via Evileye and entities"
  2: "Include afflictions from allies if in group"
  3: "CORRUPT <target>"
  4: "Damage scales with TOTAL afflictions (not just Evileye)"
  5: "Follow up with Catharsis if not dead"

mechanics:
  - "Removes only Evileye-given afflictions"
  - "Damage scales based on ALL afflictions target has"
  - "Example: 5 Evileye affs + 3 entity affs = damage scales on 8"

notes: "Risky but viable, especially for Int spec Grook Apostates"
```

### Alternative Kill: Bleed Out (Fiend + Daegger)
```yaml
type: damage
summary: Stack bleeding through Fiend and Daegger Hunt

steps:
  1: "Summon Fiend"
  2: "Use Daegger Hunt for additional bleeding"
  3: "Fiend applies haemophilia to prevent clotting"
  4: "Bleeding builds rapidly"
  5: "Target dies to bleed or mana drain from clotting -> Catharsis"

notes: "Synergy between Fiend and Daegger Hunt is very effective"
```

## Tempo

**The maintainer's rule (2026-12-03, PLAYER, `kb/raw/players/apostate-tempo-user-2026-12-03.txt`): paralysis is the SECOND curse,** "so it slows down their
offense to cure, everything in Achaea is timing and correct decision making, if I can slow you down just .01 I may throw off your kill path". Our engine does
so (`apostate.selectSecondaryCurse`), and it stays so.

What the logs show (three Apostates, no log of ours; the numbers and their rows are in
[the two Apostates](../../kb/combat/fights/2026-11-01_claes_two-apostates_LcJC-rJ5_WO7tC3kL.md) and
[foundations, "Tempo"](../../kb/mechanics/foundations.md#tempo-what-a-delay-buys)):

- **Paralysis is a tempo piece, not a filler.** It costs the target a herb and moves the target's next attack by about 0.9 s (median, nine logs of one Runewarden).
- **The second place is the safe one.** While WE are clumsy, the first curse of a DEADEYES fails and the second never does (25 of 25). With paralysis second, a
  clumsy round still slows the target, and the lock piece is what we lose. Agathon and Proficy played it so. Pharaus, who won, mostly put paralysis FIRST and the lock piece
  in the safe place. That fight had one failed curse in 20 rounds, so it does not prove that order.
- **Cure your own clumsiness before the lock window.** Clumsiness took the first curse in 6 of the 21 rounds that Proficy began with asthma on the target.
- **Asthma opens a short window: send only lock pieces in it.** On Claes it lasted a median of 2.7 s (Proficy, 17 times), so about one round. Pharaus went impatience,
  manaleech, anorexia + slickness and had the softlock in 7.1 s. Proficy sent impatience, weariness and stupidity again, never slickness or anorexia, and lost.
- **Your own delay is worth a herb to the target.** When Proficy's gap to the next DEADEYES was over 2.6 s, Claes ate two or more herbs in 67% of the rounds. At 2.15 s or less
  it was 23%. So each equilibrium rider has a price:

| Command | Equilibrium, BASE / ours | What it does to the next DEADEYES |
|---|---|---|
| DISFIGURE (disloyalty, a smoke cure like manaleech and slickness) | 3.00 / 2.55 s | to 2.65 and 2.83 s in the log (n=2, ANOTHER PLAYER), against about 2.0 s. Worth it with asthma on, once for each asthma. Our engine sends it once, with the asthma |
| DEMON STRIP | 1.80 / 1.53 s | fits inside the 2.30 s |
| BELCH | 4.00 / 3.40 s | costs more than a round. Not in a duel |
| FEED | 5.00 / 4.25 s | costs about two rounds |

**Speed against others.** An Apostate's round is about 10% slower than a Serpent's (DEADEYES 1.95-2.04 s, DSTAB 1.83 s, both ANOTHER PLAYER's medians, [clocks](../../kb/mechanics/clocks.md)), and
paralysis uses one of the two places in most rounds (109 of 130 for Proficy). In return a shield does not stop it (TRUESTARE, record 113), rebounding should not stop it (a gaze is no weapon; inferred, not tested), and most of its other
pressure is passive (nightmare, bloodworms, daegger).

**Against a class that prepares limbs.** Afflictions are gone seconds after the target leaves, and limb damage stays, so the target can hit, leave and come back. It is
no lost matchup: the same sword-and-board Runewarden lost to Pharaus in 49 s and beat Proficy in 403 s. What we have against the walk: DEMON BECKON (next room only) and the hands of the grave.
Finish inside the first asthma window that holds, because a long fight is the other side's plan.

**Open in our engine (seen 2026-12-03):**
- **Our round was lost while we were paralysed** (`apostate.dispatch` built it and did not send it). FIXED in phase 2 (2026-12-17): the
  round is ONE queue entry through the round shim, and `freestand` waits for paralysis by itself ("Adaptive offense", below; live check
  288). `depthswalker.dispatch` still has the same guard and the same kind of chain.
- Our trigger 462 records each curse on our own stare line. The line can also come before a clumsy failure, so the tracker can believe in a lock piece that did not land
  ([CONFLICTS](../../kb/CONFLICTS.md) #86).

## What the developers say
- "apostate just doesn't really have a thing its missing that doesn't also tip it over the edge into crazy territory" (classlead #34, rejected; the same text agrees that the
  daemonite "just isn't very good").
- The nightmare "is very strong" (#240), and DISFIGURE "is very strong against certain classes" and stays (#284).
- So a report that says "Apostate is too slow" has little chance. A narrow one, for example on the daemonite, has more. Three of the four filed reports on its attack
  abilities ask for less (#114, #240, #284), and one asks for more (#34). Look them up with `tools/kb_classleads.py show <number>`.

## Offensive Abilities
```yaml
# Evileye
evileye:
  skill: Evileye
  balance: "balance, 1.90 s (STARE) or 2.30 s (DEADEYES, two curses). Paralysis stops it without a line"
  effect: "Apply affliction via gaze"
  syntax: "STARE <target> <curse> / DEADEYES <target> <curse> <curse>"
  curses:   # the word to type, where it is not the affliction's name
    - asthma, anorexia, paralysis, impatience, manaleech, weariness, sensitivity, vertigo, dementia, epilepsy
    - clumsy: clumsiness
    - stupid: stupidity
    - dizzy: dizziness
    - reckless: recklessness
    - vomiting: nausea
    - plague: voyria
    - sicken: "manaleech, then slickness"
    - sleep: "strips insomnia, then puts the target to sleep"
    - breach: "breaks a curseward"
    - bleed: "bleeding (record 85 names no haemophilia)"

# Necromancy
daegger_hunt:
  skill: Necromancy
  balance: "eq, 4.00 s"
  effect: "Causes bleeding, synergizes with Fiend"
  syntax: "DAEGGER LEVITATE, then DAEGGER HUNT <target>"
  notes: "A pass each 3 s, 12 passes, many miss (Agathon 18 hits of 43). Rebounding hinders this slightly"

soulspear:
  skill: Necromancy
  balance: "balance, 6.00 s"
  effect: "A spear made from an adventurer's corpse, thrown in a direction"
  syntax: "EVOKE SOULSPEAR FROM <target corpse> / THROW SOULSPEAR AT <target> <direction>"

# Apostasy
summon:
  skill: Apostasy
  balance: "eq, 4.00 s each"
  effect: "Summon daemonic entity"
  syntax: "SUMMON <entity>"
  entities: [baalzadeen, bloodworms, fiend, nightmare, daemonite]

catharsis:
  skill: Apostasy
  balance: "eq, 4.40 s, and 1000 Baalzadeen health"
  effect: "Instant kill below 50% mana"
  syntax: "DEMON CATHARSIS <target>"
  notes: "Main execute - watch target mana!"

corrupt:
  skill: Apostasy
  balance: "eq, 3.00 s, and 200 Baalzadeen health"
  effect: "Massive damage based on affliction count"
  syntax: "DEMON CORRUPT <target> [affliction]"
  notes: "Removes Evileye affs, damage scales on ALL affs"

beckon:
  skill: Apostasy
  balance: "eq, 4.00 s, and 300 Baalzadeen health"
  effect: "Pull targets from adjacent rooms"
  syntax: "DEMON BECKON [<target>]"
  blocked_by: [offbalance, prone, being_blocked]
  notes: "Can beckon everyone or specific target"

gravehands:
  skill: Necromancy
  balance: "BALANCE in the game (the maintainer, 2026-09-25), although the record says 3.00 s of equilibrium"
  effect: "Strong movement hinder"
  syntax: "SUMMON HANDS OF THE GRAVE"
  counters: [evade, swing, aerial, "move 2 rooms away"]
```

## Defensive Abilities
```yaml
demon_syphon:
  skill: Apostasy
  effect: "Passive cure every 12 seconds"
  priority: "Always cures voyria FIRST"
  notes: "Time voyria to land right after syphon"

apathy:
  skill: Apostasy
  effect: "Take no damage for 10 s, then 60% of the total when it ends"
  syntax: "DEMON APATHY"
  notes: "Trades immediate damage for reduced total"
```

## Passive Cures
```yaml
demon_syphon:
  cures: [various, voyria_first]
  tick: "Every 12 seconds"
  notes: "Always prioritizes curing voyria first"
```

## Limb Strategy
```yaml
enabled: false
notes: "Apostate is affliction/mana-based, not limb-based"
```

## Bashing (PvE)

The basher's round (`ataxiaBasher_apostateBashing`, basher/002). Since v4.7.553 the belch and the
soulstorm are NOT in it: each is its own round, alone, before it (`ataxiaBasher_riderRound`, basher/001;
`.claude/projects/basher/README.md`, "Rider rounds"):

```
belch                                    <- its own round at 2+ denizens (Dead Breath, basher/014)
soulstorm <t>                            <- its own round, once per soul (Deathtempest)
[deathaura;]                             <- boon-gated (Necrotic Aura)
[<battlerage>;] deadeyes <t> bleed bleed  <- the balance swing -- OR, on its round,
[<battlerage>;] summon hands of the grave <- Army of the Dead, which takes the balance instead
```

**Balance vs equilibrium** (user, 2026-09-24: *"Soulstorm takes eq and deadeyes take balance"*): the
swing spends balance; the belch and the soulstorm spend equilibrium. They rode the same round until
v4.7.553, but that was never free: deadeyes needs equilibrium up, so it waited for them (`kb/mechanics/balance-and-queueing.md`, "An equilibrium rider is not free").
The storm's cost against a denizen is "greatly reduced", which is why the pair looked like one balance.
**Gravehands blocks the swing** (user, 2026-09-25: "Gravehands takes balance"). What it spends is EQUILIBRIUM: "You have recovered equilibrium."
2.55 s after it in three logs of another player (`kb/CONFLICTS.md`, Resolved, 2026-12-24), as its AB block says; deadeyes needs both. So on its round
the summon REPLACES the swing, exactly like the Infernal's Tyranny. They do
not gate each other either (user: *"belch doesnt matter, shouldnt be a criteria. They are two seperate
attacks"*).

| Boon | Flag | What the basher does |
|---|---|---|
| Dead Breath | `mnemDeadBreath` | `belch` at 2+ denizens, 5s; 200 mana + 10% max, 50% mana floor; a FOULED room ("...cough and sputter...", trigger 779) is held 15s and forgotten on leaving |
| Deathtempest | `mnemDeathtempest` | `soulstorm <t>` ONCE PER DENIZEN (profane is a debuff on the mob); confirmed by 780, "still profanes" (781) = already done |
| Army of the Dead | `infArmyOfDead` | `summon hands of the grave` once per room at 2+ denizens (1 with Resourceful/Graveborn); 350 mana + 40% floor (25% with Graveborn); built off equilibrium it stays in the round until it ran (v4.7.860); ONE retry if the cast line (782) never confirmed; a kept hit of the hit and run never carries it; the room record is cleared at each ripple (room numbers are reused) |
| Graveborn (combo: AotD + Maliceborn + Necrotic Aura) | `mnemGraveborn` | gravehands in EVERY room: the hands become a 15s engine while we stand in them; essence floor 10% (Maliceborn refunds 5% per kill) |
| Necrotic Aura | `infNecroticAura` | keeps the `deathaura` defence up, every branch (a defence is not an attack) |

**Settled (v4.7.354):** the question here was whether a belch round could also carry the summon.
The real collision was the one nobody asked about: `deadeyes` waits for the summon, so v4.7.347-353 chained the summon ahead of the swing and the
swing was refused on every gravehands round.

**The lines all wrap.** The user's server wraps at 119-124 columns, and three of these lines are
longer: the gravehands cast (148), the belch refusal (128), the soulstorm cast (114 + the mob's name).
Each trigger matches an EARLY first-person phrase (v4.7.351); the gravehands one never fired before
that, so every room's summon was cast twice. Highlights: belch goldenrod, soulstorm medium_orchid,
gravehands cadet_blue, each with a short anchored tail pattern so the wrapped row is coloured too.

**Our Baalzadeen** is an own-denizen (`ataxiaBasher.ownDenizens`) -- it was in the default seed but not
the backfill until v4.7.348, and it inflated the swarm count. Tests: `test_basher_apostate_riders.lua`,
`test_basher_deadbreath.lua`, `test_trigger_wrap.lua`.

## Fighting Against This Class
```yaml
priority_cures:
  - paralysis: "Cure first to maintain offensive pressure: it moves our next attack by about 0.9 s, and it lands in most rounds"
  - asthma: "Critical for smoking ability"
  - manaleech: "Prevents slickness delivery + drains mana"
  - slickness: "Restore salve application"
  - anorexia: "Restore eating ability"
  - haemophilia: "Prevent bleed buildup (cure before 500+ bleeding)"

dangerous_abilities:
  - catharsis: "INSTANT KILL at 50% mana - prioritize mana sipping!"
  - gravehands: "Strong movement hinder"
  - corrupt: "Massive burst damage based on affliction count"
  - fiend_daegger: "Bleed + haemophilia combo"
  - beckon: "Pulls from adjacent rooms"

avoid:
  - "Being below 50% mana (Catharsis range)"
  - "Letting bleeding build above 500 with haemophilia"
  - "Being undeaf near bloodworms"
  - "Standing in gravehands when you can escape"
  - "Having too many mental afflictions vs Int spec Apostate"

slow_them_down: |
  Paralysis stops DEADEYES completely, and the Apostate sees no line for it. Agathon was silent for 2 to 9 s after a nervestrike.
  Clumsiness takes the first curse of the pair, and that is usually the lock piece. Proficy lost 19 of 130 rounds' first curses to it.
  Each extra second between two rounds gives us one more herb: spend it on asthma while asthma is on.

use_instead_of_shield: |
  CURSEWARD is better than shield when close to lock: the evileye goes through a magical shield (TRUESTARE, record 113).
  Shield is not useless but well-timed curseward hinders more.
  Lower paralysis priority when curseward is up.

escape_strategy: |
  Gravehands counter: Evade, Swing up into trees, Aerial, etc.
  Normal movement has low success chance but try anyway.
  Once out, move 2 ROOMS away to avoid Beckon (only works adjacent).

rebounding: "Keep rebounding up - hinders Daegger Hunt slightly"

disloyalty: |
  If stacked properly (behind asthma), disloyalty can disrupt
  their entity-dependent offense significantly. The developers want it so: "the major weakness of all
  powerful passive entities: disloyalty" (classlead #240). When WE are the Apostate, our curing puts it
  right after aeon and slickness (v4.7.563, `alchemist.md`, "when_we_are_the_alchemist").

recommended_strategy: |
  PRIORITIZE SIPPING MANA over health - Catharsis kills at 50% mana!
  Keep deafness up to avoid Bloodworm afflictions.
  Cure paralysis first to maintain pressure.
  Watch for asthma + manaleech combo (slickness incoming).
  Curseward when close to lock instead of shield.
  If bleeding builds with haemophilia active, curseward or flee.
  Move 2 rooms away when escaping gravehands to avoid beckon.
  Time voyria application right after Demon Syphon tick (12 s).
```

## Implementation Notes
```
Triggers to watch for:
- "Summoning up the curse of X, you stare at T" - our own curse (462_NEW_DEADEYES.lua)
- "X stares at you, giving you the evil eye." - Evileye affliction incoming (the line in three logs)
- "A frustrated frown crosses the face of X." - X is clumsy, and the first curse failed (425_Clumsiness_-_Missed_Attacks.lua)
- "X curses you with the visage of a rotting corpse." - DISFIGURE
- "A fiendish * appears" - demon summoned
- "A demonic crimson glow emanates from X." - Syphon, the passive cure tick (12 s cycle)
- "Gravehands burst from the ground" - movement hinder
- "beckons" - being pulled from adjacent room
- "corrupts you" - massive damage incoming
- "catharsis" - instant kill attempt (check mana!)
- "Bloodworms" - keep deafness up
- Fiend bleeding messages
- Daegger Hunt bleeding messages

Deadeyes Curse Mappings (462_NEW_DEADEYES.lua):
- clumsy → clumsiness
- stupid → stupidity
- dizzy → dizziness
- plague → voyria
- sicken → manaleech (first), slickness (if manaleech present)
- vomiting → nausea
- reckless → recklessness
- paralysis → paralysis
- sleep → hypersomnia
- bleed → haemophilia (what the trigger records; the game's record says only bleeding, not confirmed)

GMCP considerations:
- Track gmcp.Char.Afflictions for current affs
- CRITICAL: Track gmcp.Char.Vitals.mp for Catharsis threshold
- Demon presence via room items
- Bleeding amount tracking important

Edge cases:
- Evileye spends balance and needs equilibrium; entity orders vary
- Demon Syphon ALWAYS cures voyria first (12 s tick)
- Slickness requires manaleech to be present first
- Corrupt removes only Evileye afflictions but damage scales on ALL
- Beckon blocked by offbalance, prone, or being blocked
- Beckon only works on adjacent rooms - move 2 away to escape
- Curseward > Shield when near lock
- Apathy: No damage for 10 s, then 60% of total at end
- Fiend/Nightmare/Daemonite mutually exclusive (only one in room)
- Bloodworms only trigger when undeaf

Catharsis Threshold:
- INSTANT KILL at 50% mana
- Always prioritize mana sipping
- Clotting bleeding drains mana significantly
- Watch for Fiend + Daegger bleed -> clot -> mana drain -> Catharsis
```

---

## CC_Apostate System (015_CC_Apostate.lua)

### Architecture
The Apostate offensive system was consolidated into a single `apostate` namespace following the Blademaster pattern. `015_CC_Apostate.lua` is the **sole** file in the apostate script dir — there are no 001-014 files. Everything (namespace, state, V3 routing, curse engine, attack builder, dispatch, backward-compat wrappers, and daemon utilities) lives inside 015.

### File Map
| File | Purpose |
|------|---------|
| `015_CC_Apostate.lua` | Complete unified system — namespace, state, V3 routing, curse engine, attack builder, dispatch, backward-compat wrappers (from `leviclumsapo` on), daemon utilities (from `bloodworm` on). The only file in the dir. This page names functions, not lines: the line anchors of 2026-01 were all wrong by 2026-12. |

### Entry Point
```lua
apostate.dispatch()
-- 1. Validate target exists and is in room
-- 2. Check for aeon (don't act)
-- 3. Rebound hold gate (reboundHold.gate)
-- 4. Initialize pm (target mana) if not set
-- 5. Select curses via dual-slot engine
-- 6. Reset disfigure flag when asthma is no longer a curse
-- 7. Build attack (pre + main + post)
-- 8. Ensure baalzadeen is summoned (one summon every SUMMON_WAIT seconds: apostate.summonPending)
-- 9. Check for paralysis (don't send if paralyzed)
-- 10. Assemble and send via queue addclearfull freestand
-- 11. (The asthma evidence timer is armed on the manaleech landing line, trigger 462, not here)
```

### Namespace & State
```lua
apostate = apostate or {}
apostate.state = {
  mode = "lock",              -- "lock", "corrupt", "vivisect", "sleep", "group", "mental"
  corrupted = false,          -- corrupt has been fired (awaiting catharsis)
  lastCorruptTime = 0,        -- corrupt cooldown tracking
  daeggerhere = false,        -- daegger summoned
  freshblood = false,         -- fresh blood available for bloodpact
  fiendthing = "nightmare",   -- preferred lesser daemon
  wantDisloyalty = false,     -- disfigure toggle
  disfigureSent = false,      -- disfigure spam protection (once per asthma round and target)
  disfigureTrigger = nil,     -- one-shot tempTrigger ID for disfigure on deadeyes text
  pendingDisfigure = false,   -- flag: disfigure should fire with next deadeyes
  asthmaConfirmTimer = nil,   -- timer: weigh asthma up a little if target doesn't smoke after manaleech
  baalzadeenSummonedAt = nil, -- when our summon RAN (apostate.summonPending: 5 s)
  partyrelay = true,          -- relay to party
}

apostate.config = {
  corruptThreshold = 0.7,   -- V3 probability threshold for corrupt consideration
  lockThreshold = 0.3,      -- V3 threshold for "has affliction"
  catharsisThreshold = 50,  -- mana % for catharsis execute
  sapThreshold = 60,        -- mana % for sap consideration
  debugEcho = false,        -- not read by any code (the [APO] line follows `aconfig pvp echo`)
}
```

### Kill Routes (6 Modes)
| Mode | Command | Description |
|------|---------|-------------|
| **lock** | `apostate.setMode("lock")` | DEADEYES curse delivery with kelp stack + asthma-conditional branching toward truelock |
| **mental** | `apostate.setMode("mental")` | Flood goldenseal/lobelia mentals: impatience → stupid → dizzy → vertigo (all 25% deliver-once), paralysis-first on curse 2; transitions to lock selectors once `mentalReady()` (impatience 100% + 2 of stupidity/dizziness/vertigo at 25%). `selectPrimaryCurseMental` and `selectSecondaryCurseMental`, routed in `selectCurses` |
| **group** | `apostate.setMode("group")` | Pure lock pieces only — no hinder (clumsiness/weariness), no probability gates |
| **corrupt** | `apostate.setMode("corrupt")` | Stack afflictions → `demon corrupt` for damage / catharsis setup |
| **vivisect** | `apostate.setMode("vivisect")` | The lock curses; since 2026-12-18 the finish (trample or shrivel, then vivisect) goes in EVERY mode at the truelock ("The finish") |
| **sleep** | `apostate.setMode("sleep")` | Wrapper-only mode (`levisleepapo()`); `selectCurses()` has **no** sleep branch, so it falls through to the lock curse selectors (no hypersomnia/sleep-specific curse logic) |

### Dual-Slot Curse Priority Engine
DEADEYES delivers 2 curses per action (2.3s balance). Each slot has an independent priority chain.

**Curse 1 (`selectPrimaryCurse`)** — Truelock chain with asthma-conditional branching:
```
Without asthma (prob < 33%):
  clumsiness (if < 33%) → weariness (if < 33%) → asthma
  Kelp stack: both clumsy + weariness must stick before asthma.
  Both are kelp-cured → forces 2 kelp eats before asthma can be cured.

With asthma (prob >= 33%):
  manaleech → impatience → sicken (slickness, gated by impatience)
  → anorexia (gated by slickness) → weariness
  → class lock affliction → plague (voyria fallback)
  Skip clumsiness entirely — lock speed over hinder pressure.
```

**Curse 2 (`selectSecondaryCurse(c1)`)** — Paralysis-first, fill missing lock pieces:
```
anorexia+sicken pairing (when c1 == "anorexia", pair with sicken
  unless both slickness AND paralysis are confirmed at 100%)
→ paralysis → asthma → manaleech (gated by asthma >= 33%)
→ impatience → sicken (gated by impatience + asthma >= 33%)
→ anorexia (gated by slickness) → weariness
→ class lock affliction → plague fallback
```

**Key rules:**
- Curse 2 never duplicates curse 1 — the `c1` parameter is checked at every step; since 2026-12-17 the two curses never hold a lock piece and another affliction of its herb, either way round ("Pair across herbs", below)
- Sicken cascade: delivers `paralysis → manaleech → slickness` in order based on what target has
- Manaleech is smoke-cured — only delivered when asthma probability >= 33%
- Anorexia only delivered after slickness (no point blocking eating if they can still apply salves)
- Slickness delivered via sicken, gated behind impatience (blocks focus cure of anorexia)

**Group Mode (`selectPrimaryCurseGroup` / `selectSecondaryCurseGroup`):**
```
Curse 1: impatience → asthma → manaleech → sicken (slickness) → anorexia → class lock → plague
Curse 2: [anorexia+sicken pairing] → paralysis → fill remaining in same order
No probability gates, no hinder afflictions — pure lock pieces for coordinated group combat.
```

**Orchestrator (`selectCurses`):**
- Curseward detected → breach + secondary (all modes)
- Truelock >= 70% → class lock aff + secondary (all modes)
- Group mode → group curse selectors (no hinder)
- Mental mode → mental curse selectors (goldenseal/lobelia flood, then transition to lock: `apostate.mentalReady` wants impatience certain by `isAffCertainV3` and 2 of stupidity, dizziness, vertigo at 25%+)
- Lock mode → lock curse selectors (asthma-conditional branching)
- No `sleep` branch — sleep mode uses the default lock selectors.

**Class-lock curse mapping:** at every class-lock selection point the class affliction from `getLockingAffliction()` is passed through `toEvileyeCurse()` / `EVILEYE_CURSE_MAP`, which translates `paralyse` → `paralysis` (Jester/Occultist/Shaman) to match the Evileye curse name. `getLockingAffliction("name")` answers `paralysis` for a target who is not in the player database (since v4.7.747; before, the word, which nobody ever holds).

### Disfigure Integration
Disfigure is **NOT** inlined with `;`. The code deliberately avoids `;` (a server-side `;` would consume EQ before deadeyes fires: see the comment in `apostate.buildAttack`). Instead, on an asthma round `buildAttack` sets `pendingDisfigure`, and after the queued DEADEYES is sent, `dispatch()` arms a **one-shot trigger** on our own stare line (`"curse of asthma, you stare at <target>"`) that then sends `disfigure <target>` and self-kills:
- Only in lock (or mental) mode, once per asthma round and target (`disfigureSent`, `disfigureFor`); with the asthma check one trigger reads both of its words, manaleech and sicken (`apostate.disfigureWords`, v4.7.811)
- Acts as an **asthma probe**: if target smokes before next balance, asthma was cured → skip manaleech
- If they don't smoke → asthma a little more likely (weak evidence, see below), not confirmed
- Flag resets and the stale trigger is killed when asthma is no longer selected as a curse (`apostate.dispatch`); trigger is also killed on mode change (`apostate.setMode`)

### Asthma evidence timer (V3, `apostate.armAsthmaEvidence`)
When the DEADEYES line of a manaleech comes (trigger 462; not our send) while WE are not clumsy, and asthma is above 0 and
under 0.8. That line is not a confirmed landing: it can come before a curse that our clumsiness made fail (kb/CONFLICTS.md
#86), and no landing line is in kb/raw or our logs, so the clumsy gate is the stand-in (UNVERIFIED):
- Start a 2.5 s timer (its id on `ataxiaTemp.apoAsthmaTimer`, so a reload kills it); a new landing replaces a pending
  one (one step per landing), a target change kills it
- If the target smoked since the landing, nothing: the smoke already proved asthma absent (`onSmokeCureV3`)
- Else `weighAffV3("asthma", ...)` with ratio `apostate.NO_SMOKE_ASTHMA_LR`, capped so this sign alone never takes
  asthma past `apostate.NO_SMOKE_ASTHMA_CEILING` (0.8): asthma becomes a little more likely, never certain
- Why weak (2026-12-16): in our fight logs, replayed through the tracker, targets that V3 held free of asthma did not
  smoke within 2.5 s of a smoke-curable landing in 9 of 11 cases (OURS, n=11), so the ratio is about 1/0.82 = 1.2,
  UNVERIFIED. Until then the timer collapsed asthma to CERTAIN, and after a smoke it put asthma back into every branch.

### Lock Progression
```
softlock  = asthma + anorexia + slickness
hardlock  = softlock + impatience
truelock  = hardlock + paralysis
classlock = truelock + voyria (class lock aff)
```

### Attack Builder Priority
Since 2026-12-18 the fastest allowed kill goes (`apostate.chooseKill`, "The finish" at the end of this file). Its list:
1. `needVivisect()`: four limbs out at 70% each, or two tramples on a sleeper → vivisect, now
2. His shield is up and a kill that it stops is due → demon strip first (an allowed ELIMINATE goes before it); with no Baalzadeen here, or one with no power, that kill may not go
3. TRAMPLE: he sleeps (two a sleep), or he is truelocked; mounted, solo, nobody else in the room
4. `needCatharsis()`: a fresh target mana below `catharsisThreshold`, our Baalzadeen here → demon catharsis, now
5. `needCorrupt()`: our damage estimate >= his fresh health (`apostate.targetHealth`), or it pushes mana to catharsis range; our Baalzadeen here
6. `needEliminate()`: he sleeps, or is paralysed and truelocked; only when no kill with a known time may go (its time is in no record)
7. `venomGap()` — a Shaman near the lock: selarnia by DAEGGER PUNCTURE (phase 2)
8. SHRIVEL: truelocked, 600 mana, the next whole limb, any mode (it goes before 6 and 7: it has a known time; the puncture blocks it while due)
9. Default: DEADEYES dual-curse delivery (arms `pendingDisfigure` on asthma rounds — fired later via one-shot trigger, not inline — + CONTEMPLATE only when no fresh reading is there)

Before all of these, the opener (`apostate.opener`, phase 2) sends the pentagram and the daemon when the daemon is not in the room.

**Note:** `needSap()` / `sapThreshold` (60%) are defined but **never consumed** by `buildAttack` — a dead gate.

**Artefacts and the kill numbers (2026-11-13).** CATHARSIS at 50% mana is a game execute, so no artefact moves it. The CORRUPT estimate (`apostate.corruptDmg`: 7 per physical, 8 per mental, 9 per smoke affliction, each times its V3 probability) has no source, and no doc says what CORRUPT's damage scales with. So no artefact is counted in it. Change it only from our own measured CORRUPT hits: `docs/my-artefacts.md`, "The damage-kill thresholds".

### Corrupt Damage Calculator
```lua
function apostate.corruptDmg()
  -- Physical affs × 7 + Mental affs × 8 + Smoke affs × 9
  -- V3 mode: weights each affliction by probability (0.0-1.0)
  -- V1/V2 mode: binary 1.0 or 0 per affliction
end
```

### V3/V2/V1 Tracking Integration
Same routing pattern as Blademaster:
| Helper | Purpose |
|--------|---------|
| `apostate.hasAff(aff)` | Check affliction via V3 → V2 → V1 routing |
| `apostate.getAffProb(aff)` | Get affliction probability (V3: 0.0-1.0, V2/V1: binary) |
| `apostate.getTrackingSystem()` | Returns "V3", "V2", or "V1" |
| `apostate.getLocks()` | Returns `{softlock, hardlock, truelock}` probabilities |

### Commands
The maintainer's keys are the all-class keys `zz`, `xx`, `vv` and `sr`. As Apostate each one sets the mode and then calls `apostate.dispatch()`. The other aliases are older entries to the same engine.

| Alias | Regex | Action |
|-------|-------|--------|
| First Attack (All Classes) | `^zz$` | `setMode("lock")`, then `apostate.dispatch()` |
| Second Attack (All Classes) | `^xx$` | `setMode("mental")`, then `apostate.dispatch()` |
| Fourth Attack (All Classes) | `^vv$` | `setMode("group")`, then `apostate.dispatch()` |
| Group (All Classes) | `^sr$` | `setMode("group")`, then `apostate.dispatch()` |
| `cath` | `^cath$` | `apostate_lock()` → lock mode |
| `KELP STACK` | `^kel$` | class-conditional: `apostate_weari()` vs `apostate_kelp()` (Occultist/Pariah/Priest targets get weari branch) — lock mode |
| `apo` | `^apo$` | class-conditional: `apostate_weari()` vs `apostate_clumsy()` (Occultist/Pariah/Priest → weari) — lock mode |
| `MENTAL AFFS` | `^men$` | `apostate_mental()` → mental mode |
| `Illusion Curse` | `^kee$` | `apostate_clumsyillusion()` → lock mode |
| `Group Attack` | `^yy$` | `apostate_group()` (group mode) — **DISABLED** (`isActive: 'no'`) |
| `VIVISECT` | `^viv$` | `apostate_vivisect()` → vivisect mode (until 2026-11-08 it called `apostate_viviprio()`, deleted in 549c1798, and threw) |

> Note: `^ll$` is the **Monk LEFT LEG** alias (sets `targetlimb` + `dwcprep()`), not an Apostate lock command. No `^slee$` or `^corr$` aliases exist — sleep mode is reachable only via `levisleepapo()`, corrupt mode only via `corruptKill()` / `cathCorrupt()`.

### Backward Compatibility (in 015)
| Legacy Function | Mode Set |
|-----------------|----------|
| `leviclumsapo()` | lock |
| `leviweariapo()` | lock |
| `levisleepapo()` | sleep |
| `apostate_lock()` | lock |
| `apostate_lockattack()` | (current) |
| `apostate_lockImpale()` | lock |
| `apostate_sleepattack()` | sleep |
| `apostate_clumsy()` | lock |
| `apostate_vivisect()` | vivisect |
| `apostate_weari()` | lock |
| `apostate_mental()` | mental (`setMode("mental")`) |
| `apostate_kelp()` | lock |
| `apostate_group()` | group |
| `apostate_clumsyillusion()` | lock |

Legacy global wrappers kept: `corruptDmg()`, `corruptKill()`, `cathCorrupt()`

### Daemon Utilities (in 015)
**Presence-check predicates and a predictor**, not summoners. Global functions called by dispatch, the attack builder, and triggers:

| Function | Purpose |
|----------|---------|
| `bloodworm()` | Presence check: true if a bloodworm is in `ataxia.denizensHere` |
| `baalzadeen()` | Presence check: true if Baalzadeen is in `ataxia.denizensHere` |
| `apopentagram()` | Room-item check: true if "a floating silver pentagram" is in `zgui.roomItemList`. Always false after a normal start of Mudlet until v4.7.590: the script that keeps that list stopped with an error |
| `demon()` | Returns the **current** lesser-daemon type string ("daemonite"/"nightmare"/"fiend", else "") |
| `daemonite()` | Presence check: true if a daemonite is present |
| `fiend()` | Presence check: true if a razor fiend is present |
| `nightmare()` | Timer-based hellsight/dementia affliction **prediction** (not a summon) |

### Pre/Post Attack Actions
**Pre-attack:**
- Bloodpact setup (fresh blood + no pentagram active)
- Daegger summon only when DAEGGER ELIMINATE or the puncture is due and no daegger is here (2026-12-18; before, for any prone
  target and below the CATHARSIS mana, which use no daegger: 300 mana and equilibrium each time, record 159)

**Post-attack:**
- Bloodworm summon (when fresh blood available)
- Daemon resummon (when wrong daemon type present): another lesser daemon is in the room, and a pentagram. No daemon in sight
  sends nothing (v4.7.590). The wanted one is `apostate.state.fiendthing`: `fie`, `mare` and `dae` set it (until v4.7.590 they
  set a global that nothing reads). Not seen in a fight yet
- Disfigure for disloyalty (when asthma is held and `wantDisloyalty` enabled)

**Disfigure (one-shot trigger, NOT inline):**
- On asthma rounds, `buildAttack` sets `pendingDisfigure`; after the queued DEADEYES is sent, `dispatch()` arms a one-shot `tempTrigger("curse of asthma", ...)` that sends `disfigure <target>` (`apostate.dispatch`). A `;` separator is deliberately avoided (it would consume EQ before deadeyes fires).

**Design decision:** Daegger hunt was intentionally removed from commands — it slows offense when seconds matter.

### Filler Afflictions
When all lock pieces are applied, the system falls through to filler curses:
```
stupidity, dizziness, weariness, nausea, confusion, addiction,
epilepsy, dementia, vertigo, recklessness, masochism, agoraphobia,
claustrophobia, paranoia
```
These increase corrupt damage and add curing pressure.

### Baalzadeen Summon Dedup
`baalzadeenSummonedAt` prevents summon spam (until v4.7.747 a flag that only the two lines cleared, so it could latch for the session):
- Set to the time of the summon's run line; `apostate.summonPending()` is true for SUMMON_WAIT (5 s, MODEL CHOICE) after it
- Set to nil by the success trigger (025) and the failure trigger (014)

### Debug & Status
```lua
apostate.debugEcho([force])
-- Displays: current curses, stuck lock afflictions, tracking system
-- Format: [APO] Curses: c1 + c2 | Stuck(V3): asthma, impatience, ...
-- Since v4.7.700 only when the pair changes (or force, or `aconfig pvp echo full`); the mode line likewise.
-- The decision log's pick keeps the stuck list: .claude/projects/ataxia-core/README.md, "A press that repeats the queued round".

apostate.status()
-- Displays: mode, tracking system, corrupt damage estimate,
-- lock probabilities (soft/hard/true), current curse selections,
-- daemon type, corrupted state, target mana, last assess value
```

### Changelog
- **v1.0** (Jan 2025): Consolidated 14 files → single `015_CC_Apostate.lua`
- Integrated V3 affliction tracker (probability-based decisions)
- Dual-slot curse engine with sicken cascade
- Removed daegger hunt from attack commands
- Added corrupt damage calculator with V3 weighting
- Backward-compat wrappers (in 015) for all legacy function names
- **v1.1** (Mar 2025): Kelp stack + asthma-conditional branching
- Curse 1 rewritten: clumsy+weariness before asthma (kelp stack), skip clumsy once asthma lands
- Anorexia gated behind slickness (no point blocking eating if they can still apply)
- Slickness gated behind impatience (blocks focus cure of anorexia)
- Disfigure fired via one-shot `tempTrigger("curse of asthma")` after the queued deadeyes (probes asthma; `;` deliberately avoided so it doesn't consume EQ before deadeyes)
- Added asthma confirm timer (2.5s V3 collapse after manaleech delivery)
- Added baalzadeen summon dedup (then a `baalzadeenSummoned` flag; now a time, see "Baalzadeen Summon Dedup")
- Added group mode with pure lock pieces (no hinder, no probability gates)
- Added reboundHold gate to dispatch
- Anorexia+sicken pairing in Curse 2 (fills uncertain slickness/paralysis)

---

> Moved verbatim from `CLAUDE.md` on 2026-11-13 (`docs/adrs/002-knowledge-delivery-tiers.md`). Until then every session loaded this text. It is not yet reconciled with the other documents of this subject: where they disagree, check the code or the game source, then correct the wrong one.

## Apostate Combat System

Dual-slot curse engine via DEADEYES. 6 modes: lock (default), mental, group, corrupt, vivisect, sleep. Consolidated from 14 legacy files into `apostate` namespace with V3 integration.

**Full documentation**: See `memory/apostate.md` (curse priority engine, lock progression, corrupt calculator, kill routes, config)

**Key file:** `apostate/015_CC_Apostate.lua`. **Namespace:** `apostate`. **Class docs:** `.claude/classes/apostate.md`

---

## Adaptive offense: forks, decision model, simulation (phase 1, 2026-12-16)

The maintainer's goal: adaptive offenses for all his classes, every fork simulated; the Apostate is his showcase. Built after
the loss to Arcturus (Runewarden, dual cutting) that day. Phase 1 changed no shipped Lua. The simulator:
`tools/sim/apostate/apostate_sim.py` (`.claude/projects/simulator/README.md`, "Apostate forks"). Every number below the
records is MODEL unless it names a log; the sim numbers are UNCHECKED (no blind re-derivation yet).

### What the records and our log settle (graded)

| Fact | Source | Grade |
|---|---|---|
| DEADEYES costs us 2.0 s of BALANCE (BASE 2.30), a stare 1.7 s (BASE 1.90); it waits for equilibrium | `kb/mechanics/balance-and-queueing.md`, "Our Apostate's clocks" | OURS, CONFIRMED (159 of 159; 20 of 20) |
| SICKEN: manaleech, then slickness if manaleech is on, then damage; never paralysis | `kb/raw/abadmin/evileye_sicken_102.txt`:7-9 | SOURCE |
| SLEEP strips the sleep defences first; two in one DEADEYES strip and sleep, and the target falls prone | record 110; Claes log Lc 925-937 | SOURCE + ANOTHER PLAYER |
| Without hypersomnia the server's curing wakes a sleeper in 0.04-0.13 s and raises insomnia in 0.05-0.18 s | `kb/defences/README.md`, "Insomnia and sleep" | OURS, 4 of 4 |
| The nightmare gives hypersomnia (about every 4.1 s on Claes), and SUMMON NIGHTMARE needs a pentagram (CARVE PENTAGRAM, 1.00 s of balance, one per room) | records 212, 165; against Arcturus "That creature requires the presence of a pentagram to be summoned from Hell." 3 of 3 (09:05:32) | SOURCE + OURS |
| CATHARSIS kills under half mana; CONTEMPLATE (1.00 s eq, 100 mana) reads his mana | records 226, 221 | SOURCE |
| Disloyalty turns a loyal creature (his falcon) on its owner | `kb/afflictions/README.md`, "Disloyalty and our creatures" | OURS, CONFIRMED |
| Our attack drops our rebounding (and, presumably, our shield) | `kb/CONFLICTS.md` row 102; shield: 0 stares in 10 shield windows (it was razed first): UNVERIFIED | CONFIRMED / UNVERIFIED |
| A passive class cure (Dagaz 15.06 s, syphon 12 s, others about 10 s) takes voyria first | `kb/afflictions/class-cures.md`:22, `.claude/classes/runewarden.md`:239 | SOURCE + OURS |
| Army of the Dead is a Mnemosyne tower boon (gravehands as a room hit), not a PvP route | `.claude/projects/mnemosyne/11-class-synergy.md`:58 | SOURCE |
| Vivisect: the record says four WITHERED limbs; Pharaus vivisected after two tramples gave four BROKEN limbs (3 + 1) | record 157:9; Claes log Lc 960, 994, 1060 | CONFLICT, captured wins |

### The forks (each simulated; the table below)

| Fork | Prerequisites | Our timing | Suits | Counters | Switch signal |
|---|---|---|---|---|---|
| Truelock + voyria (today's lock mode) | asthma before the smoke pieces; anorexia after slickness; voyria held `voyria_kill_s` | 2.0 s a pair | classes with no passive voyria cure: Monk, Serpent, Psion, Depthswalker, Alchemist | a passive cure at or under `voyria_kill_s` (Jester sun, Magi harmony: 10 s); FITNESS; PHOENIX | his passive cure line seen: use the sleep finisher |
| Weariness before asthma (the FITNESS counter) | a knight, monk or Blademaster (class cure takes asthma) | weariness first, not while his FITNESS is spent (its line seen less than 9.8 s ago) | Runewarden, Paladin, Infernal, Monk, Blademaster | he eats weariness first; the kelp herb is random | FITNESS line seen = weariness was off |
| Sleep + nightmare + tramples + VIVISECT (Pharaus) | pentagram + nightmare in the room; hypersomnia on him; a trample mount; two sleeps in one DEADEYES | carve 1.0 s + summon 3.4 s once; sleep round 2.0 s; trample 3.74 s x2; VIVISECT 3.4 s | every class in the model, Runewarden included | he leaves the room (the pentagram stays behind), ash eaten before the sleep, hypersomnia not holding a sleeper | the first sleep ends in under 1 s: drop the route |
| Mana kill (manaleech, SAP, CATHARSIS) | his mana under half; CONTEMPLATE to see it | SAP 2.34 s rides each round | not shown: 0% at the assumed drain | mana sips; asthma off (manaleech smoked) | CONTEMPLATE under 60% |
| Corrupt burst | damage per affliction | 2.55 s eq | not simulated: no damage figure in kb | | |
| Daegger (PUNCTURE 2.15 s balance, bypasses rebounding, carries a venom) | a daegger | a balance round instead of DEADEYES | a target whose curseward is up | | not simulated |
| Shield / rebounding as tempo | standing; equilibrium | the shield: 3.40 s eq (DEADEYES waits); rebounding: 8.5 s with no attack | while we cannot curse anyway | his raze costs him one blade | not as a rider: it costs us 1.4 s a use |

### The decision model (built into the `adaptive` fork; phase 2 ports it)

```
each round (balance and equilibrium up):
  belief <- our landing lines, his cure lines (herb named, not the affliction), class-cure lines; each belief falls to 0
            when no line renewed it for 20 s; a curse sent with no landing line counts 0.35, at most 0.6
  if believed mana < 50%                          -> CATHARSIS
  if he is asleep (his sleep line, no wake line)   -> lock pieces two at a time; at the lock: trample, trample, VIVISECT
  if believed truelock                             -> finisher: two sleeps if hypersomnia and sleep has held, else
                                                      today's slots with voyria (voyria right after his passive tick)
  learn: the first sleep that ends in under 1 s    -> sleep_ok = false for this fight
  if hypersomnia believed and sleep_ok            -> DEADEYES sleep sleep
  if he cures asthma before paralysis (votes >= 2) -> the sleep route
  curse 1: asthma on (>= 0.33): manaleech (only if asthma is shielded: he holds a believed affliction he cures before
           asthma on another herb, or paralysis lands now and he cures paralysis first), impatience, sicken, anorexia
           (after slickness), the class blocker, weariness, the class lock if it is an evileye, plague
           asthma off: the class blocker (FITNESS / PHOENIX classes only, not while FITNESS is spent), else clumsy
           (kelp stack), else asthma
  curse 2: today's selectSecondaryCurse (paralysis first); paralysis also when his tree is due; never a non-evileye
  rider: DISFIGURE behind asthma against a falcon user (a model switch: it costs kill share in the model)
```

### Simulation (MODEL, UNCHECKED; 100 seeds a set, 3 seed sets; kill share / median s)

Correction (the tier 1 review, 2026-12-17): the "sleep holds" columns below rest on a premise that the source log contradicts
(the hypersomniac Claes woke 4 ms after the sleep). Read the "sleep does not hold" columns; the simulator's default is now
`hyp_holds_sleep` 0.

`apostate_sim.py --seeds 100` (with the nightmare, hypersomnia holding a sleeper), `--set hyp_holds_sleep=0`, `--set nightmare=0`.
The Runewarden row is calibrated so today's fork sends one DEADEYES every 3.25 s, as against Arcturus.

| Victim | today (`now`) | adaptive, sleep holds | adaptive, sleep does not hold | adaptive, no DISFIGURE, sleep does not hold | no nightmare: today / adaptive |
|---|---|---|---|---|---|
| Runewarden (Arcturus) | 19/13/18%, 82 s | 92/93/93%, 32 s | 9/16/18% | 20/26/24% | 10/21/5% / 14/9/18% |
| Monk | 99-100% | 100%, 24 s | 98-99% | | 99-100% / 97-100% |
| Blademaster | 52-57% | 94-97% | 47-58% | | 15-20% / 13-15% |
| Magi | 0% (haemophilia refused) | 82-85% | 0% | | 0% / 0% |
| Psion | 97-98% | 99-100% | 92-95% | | 79-84% / 63-74% |
| Jester | 0% | 82-87% | 0% | | 0% / 0% |

What it says: (1) the lever is the pentagram and the nightmare: without them nothing beats today's order against the
Runewarden; (2) whether a hypersomniac stays asleep decides the route, and the adaptive fork learns it in one try;
(3) the maintainer's rules taken literally (`rules`: paralysis every round, blocker first) killed the Runewarden 0-8%:
paralysis in every round spends half of each pair (push-back); weariness before asthma is right for FITNESS classes
(removing it, sleep not holding, 80 seeds: Runewarden 10% to 1%, Monk 98% to 89%, Blademaster 57% to 15%); (4) DISFIGURE and the shield cost kill share in the model (the
falcon's 67 hits, about 17,000 to 19,800 health against Arcturus, are not in it); (5) the mana kill needs a drain the
game has not shown us (0% at 1%/s; 14% at 3%/s). `--sweep-all` moves no conclusion except `nightmare` and
`hyp_holds_sleep`. Calibration gaps: paralysis lives 1.2 s on him in the model, 0.70 s in the log.

### Where the records contradicted our code (015_CC_Apostate.lua): fixed in phase 2 (2026-12-17)

Each was read in phase 1; each fix has a Lua test with a break-back (`src_new/tests/test_apostate_phase2_2026_12_17.lua`).

| Was | Now |
|---|---|
| The class lock `getLockingAffliction()` (`src_new/scripts/_groups.yaml`:322) gave `haemophilia` for a Magi or a Sylvan; no evileye gives it (records 80-113, 2940), so the round was refused (0% in the model) | `apostate.classLock()` sends the class lock only when it is in `apostate.EVILEYES`; else the chain goes on to PLAGUE (the curse that gives voyria), with the reason in the decision log |
| The anorexia + SICKEN pairing (lock and `sr`) waited for paralysis from SICKEN, which never gives it (record 102:7-9) | it pairs only while slickness is uncertain |
| The Sleep and Vivisect modes never sent a sleep curse (`selectCurses` had no sleep branch) | the sleep finisher (below) in every mode |
| `dispel pentagram` then `summon` (PLAUSIBLE that it removes what the summon needs); no code carved a pentagram; against Arcturus the summon was refused 3 of 3 | the opener carves and summons; the swap keeps `dispel pentagram` (what it removes is live check 286) but a refused summon (trigger `apostate/026`) counts, and two in one room stop it |
| The round was not sent while we were paralysed (it waited for a key press) | no guard: the round waits in the `freestand` queue, which waits for paralysis itself |
| The round was a `;` chain in `queue addclearfull` (only `wield shield` was queued; DEADEYES went raw) | ONE queue entry through the round shim (`ataxia_roundDeliver`, `ataxia/003`): Apostate is in `ROUND_CLASSES` and `ROUND_DEFAULT_ALIAS`; the pickups of `combatQueue` stay out (`apostate.roundPrefix`); with `aconfig rounds raw` the attack alone is queued (`apostate.sendRound`) |
| CONTEMPLATE rode every round raw (2 of 159 ran), so CATHARSIS read a stale `pm` | `apostate.targetMana()` reads a CONTEMPLATE under 10 s old (trigger 645's `ataxiaTemp.manaReading`); CONTEMPLATE rides only when none is fresh |
| The Baalzadeen summon went as `queue prepend`, wiped by the round's own `addclearfull` right after it | it rides inside the round |
| An unbounded `trample` on every prone, truelocked round | TRAMPLE only on a sleeper, two a sleep, never in a group |
| A comment said 2.3 s and a syphon every 10 s | 2.0 s ours, 12 s |

### GROUP (the maintainer's rule of 2026-12-17: every PvP offense for solo and group; a truelock first, damage second)

**The pieces an Apostate gives, and how fast.** Two per DEADEYES, one round each 2.0 s (OURS): impatience, asthma,
anorexia, paralysis by one stare each; slickness by SICKEN only with manaleech on (so two rounds from nothing, one with
manaleech held); the class blockers by stare (weariness, stupid, reckless, confusion; never haemophilia). A truelock from
nothing alone: three rounds at best (impatience + asthma, manaleech + paralysis, sicken + anorexia), 6.0 s. **No venom gives
impatience** (`.claude/databases/venoms.yaml`, 30 venoms), so in a group impatience is ours; curare, kalmia, gecko and slike
bring paralysis, asthma, slickness and anorexia from any weapon ally.

**Today's `sr` round.** `154_Group_(All_Classes).lua`:16-19 sets `apostate.setMode("group")` and dispatches; the round is
`selectPrimaryCurseGroup` (impatience, asthma, manaleech, sicken, anorexia, class lock, plague) and
`selectSecondaryCurseGroup` (paralysis first, then the same pieces), 015:509-576. It already skips the pieces the tracker
holds, so it gives the missing piece first. Its faults (fixed in phase 2, the table above): the class lock `haemophilia`
against a Magi or Sylvan; the anorexia + SICKEN pairing; the same `;` chain and paralysis guard as solo. Still today's: manaleech
sent without asthma (it won in the model). **The allies' afflictions reach our tracker** (read in code 2026-12-17): party calls
(`pt <t>: <venom>`, triggers 426, 428, 436) go through `paAff` into V3, and the paralysis line of anyone's curare ("Horror
overcomes X's face as his body stiffens into paralysis.", trigger 420) adds paralysis
(`src_new/tests/test_target_cure_lines.lua`, "H2: party calls reach V3" and "420"). So `sr` already skips the pieces the group
gave. Other venoms' own lines are not read (no trigger for kalmia's, gecko's or slike's symptom line was found in
`src_new/triggers`). Against Arcturus `sr` was pressed in a 1v1 (134 records; the fight's analysis).

**The simulation** (`apostate_sim.py --group 1.0`: allies land one venom affliction a second; a held truelock dies to the
group's damage in 8 s, ASSUMPTION; MODEL, UNCHECKED, 100 seeds x 3 sets):

| | today `sr` | `group` (today's order + evileye-only lock + sleep finisher) |
|---|---|---|
| Runewarden, allies' lines read | 98-100%, 33 s; first truelock 23 s | 99-100%, 19 s |
| Runewarden, allies' lines NOT read | 96-97%, 48 s | 100%, 19 s |
| Magi | 67-72% (refused rounds) | 100%, 18 s |
| other classes | 100%, 22-30 s | 100%, 18 s |
| sleep does not hold / no nightmare | same as above | Runewarden 97-99%, 40 s / identical to today except Magi 100% |

A reorder (impatience, asthma, slickness, anorexia, paralysis in the other slot) LOST to today's order in every row and was
dropped. So the group change is: the evileye-only class lock, read the allies' afflictions (worth about 15 s against the
Runewarden in the model), and the sleep finisher where it holds.

**Built (phase 2):** the evileye-only class lock, the sleep finisher (the two-sleep round; no trample or VIVISECT in a group:
TRAMPLE crushes anyone prone in the room, record 1531), and DEMON CORRUPT in a group only as the execute
(`apostate.needCorrupt`: the mana setup is solo only).

**Damage, second.** DEMON CORRUPT (3.00 s eq, 200 Baalzadeen health, record 224) "will cause all curses that have been laid
upon the person through the application of evileye to be lifted": it ends OUR lock pieces, so it is the execute only when it
kills, or when the allies' venoms hold the lock (their pieces stay). Its damage per affliction is in no kb record (not
simulated; the code's x7/x8/x9 weights, 015:287-310, are UNVERIFIED). Then CATHARSIS under half mana.

### Phase 2, built (2026-12-17; not yet in a fight)

All in `src_new/scripts/levi_ataxia/levi/levi_scripts/apostate/015_CC_Apostate.lua` unless named. Tests:
`src_new/tests/test_apostate_phase2_2026_12_17.lua` (55 cases, each with its break-back).

- **One queue entry** (the table above).
- **The opener** (`apostate.opener`): with our daemon (`apostate.state.fiendthing`, the nightmare by default) not in the room
  and no other daemon there, one round: `summon daegger` (if none), `wield daegger shield`, `carve pentagram` (if
  `apopentagram()` sees none), `summon <daemon>`. At most `OPENER_TRIES` (2) rounds a room; the refusal line ("That creature
  requires the presence of a pentagram to be summoned from Hell.", trigger `apostate/026`) counts, and `OPENER_REFUSALS` (2)
  in one room stop it, with one echo; the tries bound is said once too. A new room (`gmcp.Room.Info.num`) starts again. It goes
  AFTER the kill checks (a due finisher goes first). With no pentagram up it carves even when a wrong daemon is here (so a
  failed swap cannot stall it). `apoconfig opener on|off` turns it on or off (saved in `ataxia.settings.apostate`).
- **The adaptive solo order:** against a FITNESS class (`apostate.FITNESS_CLASSES`) weariness goes first, before the kelp
  stack, unless his FITNESS line was seen within its cooldown (`canTargetPassiveV3("passive_fitness")`). Manaleech goes
  only while asthma is shielded (`apostate.asthmaShielded`): he holds an affliction he cures before asthma, or paralysis
  lands with it and he cures paralysis first. "Cures before" is his learned order: since phase 3 (2026-12-18) the live
  opponent model (`ataxiaOpponent.rank`) while it is confident, else our package's priorities; the older V3 vote set
  (`ataxia_cureOrderObserve`, `ataxiaTemp.opponentVotes`) is deleted ("Phase 3" below says why). Nothing here writes
  `ataxiaTemp.opponentOrder`, which switches `pariah.cureOrder` (that is the Pariah's own decision).
- **The run line charges every counter** (the tier 1 review, 2026-12-17; the trap sheet's "Stamp on the confirmation line"):
  the opener's tries, the sleep tries and the tramples, VIVISECT on a sleeper, ELIMINATE and its hold, the punctures and the
  Baalzadeen's "summoned" latch move when the game RUNS our queued round ("[System]: Running queued <queue> command: ...",
  trigger `clean-up/001` -> `apostate.queueRan`), never on the key press (1,202 rounds in 532 s against Arcturus). The sleep,
  ELIMINATE and puncture counters are kept per target name and cleared on his death line (trigger 401, `apostate.forget`).
  The LAPSE (`apostate.lapse`): when no run line comes (queue alerts off, `CONFIG SHOWQUEUEALERTS ON|OFF`,
  kb/raw/help/4.6.1_queueing.txt:20; or a wording we do not read, live check 287), a pending charge older than `LAPSE_S`
  (6 s, a MODEL CHOICE: about 3 s to reach the game and run, plus our longest round) is committed anyway, once, and the
  player is told once per target to turn the queue lines on. One pending entry per round body: a held key's identical
  round keeps the older entry and its time, so it neither over-counts nor postpones the lapse. The review of b0f917a5:
  while the game holds the queue (we are paralysed, stunned, bound, off balance or equilibrium, or prone for a round that
  does not start with `stand`: HELP 4.6.1:68-72) the lapse clock restarts, but an entry is committed `LAPSE_MAX` (18 s,
  3 x LAPSE_S, a MODEL CHOICE) after its FIRST send whatever the pause did: our own round takes balance or equilibrium
  again at each recovery, so a held key keeps the queue "held" (the review of 8b3878c4b); a queue clear we did not send
  ("[System]: All queued commands cleared." with no clearing line in 003's list of lines really sent,
  `ataxiaTemp.roundRepeat.clears`, in the last 3 s) drops every pending entry uncharged; a raw rider (CONTEMPLATE, the
  summon) goes again `MANA_FRESH` after its first send; the sleep line's 3 s window runs from the latest REAL send of that
  round (a repeat-skipped press does not count); a lapsed entry leaves a tombstone, so its late run line
  (and the identical round queued since) commits nothing; a run line commits only the body it names EXACTLY (a bare STAND
  is not our `stand;...` round); another class drops the pending entries; with queue alerts off, a sleep line within 3 s
  of a PENDING sleep round commits that round. A lapsed ELIMINATE sets no hold, and the refusal line "Your daegger is not
  in your grasp." (trigger `apostate/020`) ends a hold. KNOWN LIMIT (F7): when a newer round replaces an older one while
  the older's run line is in flight, that line can commit nothing, or the newer round's charges if both bodies are the same.
  KNOWN LIMITS F5 and F6 of the review of 8b3878c4b stay as they are (their text is in that review).
  The review of ad36ddb11: the pending key is the body the send wrapper really put in the alias (`ataxia_traitFilter` runs
  before the round shim, 031, so ASSESS or CONTEMPLATE are left out without their trait); a raw round that really went
  out wiped the queued riders, so their entries go uncharged and the riders are queued again. KNOWN LIMITS of that review:
  F2: in alias mode a run line commits the body the alias holds NOW, so a round trip of misattribution is possible (a
  newer body rewrote the alias while the older one ran). F3: a change of rider (CONTEMPLATE in or out, the summon) makes
  a new round body and replaces a limited action's entry, so the sleep pair and the tramples can miss their bound. The
  sleep finisher ships OFF; fix F3 before it is turned on by default.
- **Raw round delivery** (`aconfig rounds raw`, or any press while the basher is on) queues the attack alone (since
  2026-12-18 with a `dismount` entry before a VIVISECT or a SHRIVEL when we are known to be mounted), so the
  puncture (its ENVENOM), the opener (its CARVE) and ELIMINATE (its daegger wield) are not sent then; said once a session.
- **The daegger is the global `daeggerhere`** (`apostate.daeggerHere`), which triggers `apostate/009`, 010, 011, 016 and 020
  write. Before the review the finishers read a state field that nothing wrote, so ELIMINATE and the puncture never went.
- **A round fits one alias**: over 138 characters it drops its riders (ASSESS, CONTEMPLATE, parry, the bloodworms, DISFIGURE),
  and else sends the attack alone (with `stand` when it had one); never the split delivery. With `aconfig rounds raw` (or the
  basher on) the attack alone is the round's entry, and the Baalzadeen summon and CONTEMPLATE go as their own `queue add eq`
  lines. CONTEMPLATE rides every round until a reading under 10 s old is there.
- **DAEGGER ELIMINATE** (`apostate.needEliminate`): since 2026-12-18 the LAST finisher (its time is in no record), when he sleeps, or he is paralysed for certain
  and truelocked; never while we are prone, paralysed, stunned or bound. Two tries a target, each said once; after each the dispatcher
  holds `ELIMINATE_HOLD` (4 s, one echo) so that no round replaces it while it closes in.
- **The sleep finisher, OFF by default** (`apoconfig sleep on` turns it on, saved). Its premise is a CONFLICT: the
  hypersomniac Claes woke 4 ms after Pharaus's sleep (kb/raw/logs/2026-11-01_claes_runewarden-vs-apostate_loss_LcJC-rJ5.txt:938-940;
  kb/defences/README.md), and the tramples hit a PRONE, truelocked target. Live checks 282-285 measure it. A sleep or wake
  line counts only for an Apostate and only after OUR sleep round ran; only the self-wake ("yawns mightily") judges the 1 s
  hold; no TRAMPLE while another player is in the room (it crushes anyone prone, record 1531). When on
  (`apostate.sleepWanted`): `DEADEYES <t> sleep sleep` with hypersomnia on him (the nightmare's line,
  trigger `apostate/003`) and truelock at 70% or more (sleep mode: asthma and impatience); then, solo, two TRAMPLEs and one
  VIVISECT while he sleeps. The sleep comes from "X's eyes close suddenly as he falls asleep." (trigger `apostate/027`), the
  wake from "X opens his eyes and yawns mightily." (`passive_active/021`). Bounds: two sleep rounds with no sleep line, or a
  wake within 1.0 s, end the route for this target with one echo; a sleep belief lasts 12 s at most. The record's syntax for
  this curse is `STARE <target> SLEEP` (record 110, live AB 2026-12-17), so whether DEADEYES takes it is live check 283: when a
  two-sleep DEADEYES brings no sleep stare line (trigger `apostate/018`) within 3 s, the route switches to `STARE <t> SLEEP`, once,
  with one echo, and gets two rounds for each pair (one strips insomnia, one sleeps). Against server-side curing that re-raises
  insomnia in 0.18 s (kb/defences/README.md) the stare form may never sleep him; the two-try bound then ends it.
- **The venom gap** (below): selarnia by DAEGGER PUNCTURE against a Shaman, near the lock, three tries a target, one every
  10 s.
- **CATHARSIS** on a fresh CONTEMPLATE; **DEMON CORRUPT** in a group only as the execute.
- **Every hold says why once** (`holdSay`: no target, not in the room, aeon), until a round goes out. The other bounds: the
  opener, the sleep route, the tramples, the punctures, the refused summon, each counted above. The rebound hold is the
  shared `reboundHold` module's (its own timer).
- **The adaptive picker:** since 2026-12-18 `apostate.buildAttack` takes the FASTEST kill allowed now (`apostate.chooseKill`, "The
  finish", at the end of this file), else the puncture, else the opener when
  it is due, else the curse round; the curse round builds toward the closest one (truelock, then the sleep pair when on).

### Kill routes (all)

The maintainer's rule (2026-12-17): every class builds all its routes to a certain kill. Each Apostate route:

| Route | Kill condition | Pieces | Counters | Source | Status |
|---|---|---|---|---|---|
| Truelock + voyria | voyria held on an anorexic target (no sip) long enough to kill | truelock, then PLAGUE | a passive cure takes voyria first (Dagaz 15 s, syphon 12 s, sun and harmony about 10 s); `voyria_kill_s` is not measured | records 103 (plague), afflictions.json (anorexia blocks drinking); simulator | built (the lock chains end in PLAGUE) |
| Sleep, tramples, VIVISECT (Pharaus) | four broken limbs on a sleeper, then VIVISECT | truelock, hypersomnia (the nightmare), two sleeps in one DEADEYES, two TRAMPLEs | waking (a non-hypersomniac wakes in 0.04-0.13 s), ash eaten before the sleep, leaving the room (the pentagram stays), no Riding TRAMPLE | Claes log Lc 925-1060; records 110, 157, 1531; kb/defences/README.md | built, OFF by default (`apoconfig sleep on`): the hypersomniac woke 4 ms after the sleep in the source log (CONFLICT); Pharaus's tramples hit a prone, truelocked target, so the prone, not the sleep, may be the key (live checks 282-285); its tramples need our mount, and with `trample` off its VIVISECT wants four limbs out; since 2026-12-18 a truelocked, awake target is trampled too ("The finish") |
| Vivisect by SHRIVEL (every mode) | four limbs out (record 157:9 "withered"; broken ones did, Claes log Lc 1060) | truelock, the class blocker, SHRIVEL x4 (2.10 s eq BASE, 1.79 OURS, 300 mana each), VIVISECT: 7.2 s from the lock (MODEL 10 s median) | mending (slickness shuts it), RESTORE and the tree (paralysis shuts them), leaving | records 129, 157; kb/raw/help/13.7.1_curatives-and-what-they-cure.txt (mending) | built 2026-12-18 ("The finish"); no SHRIVEL line is captured (live checks 690, 691) |
| CATHARSIS (the mana kill) | his mana under half (record 226:7) | a fresh CONTEMPLATE; manaleech and SAP drain | mana sips; the drain rate is not measured (the model: 0% at 1% a second) | records 226, 221, 184 | built (fresh reading only); live check 291 measures the drain |
| DEMON CORRUPT as an execute | its damage at or above his assessed health | many afflictions (it scales with all of them) and ASSESS | it lifts our evileye curses (record 224), so a miss ends our lock | record 224; damage weights not in kb | built (the kill branch); the damage per affliction is UNVERIFIED |
| A group's damage under the lock | the group kills a truelocked target | truelock; the group's hits | his escape before the lock | the `sr` round; simulator `--group` | built (`sr`) |
| Bleed out (fiend + daegger hunt) | bleeding past his clotting mana | the fiend (instead of the nightmare), DAEGGER HUNT | clotting, curseward, leaving | records 176, 162; .claude/classes/apostate.md "Bleed Out" | not a route yet: no kb figure for the fiend's bleed, and the fiend excludes the nightmare that the sleep route needs |
| DAEGGER ELIMINATE (the heart) | it lands: "plunge your daegger into your target's heart ... severing it" (record 204; live AB 2026-12-17: no health or affliction condition); it fails if WE are knocked over, paralysed or webbed while we close in | the daegger; 3.50 s of equilibrium; he cannot prone, paralyse or web us: he sleeps, or he is paralysed for certain and truelocked (70%) | prone, paralysis or web on us during it; the length of the close-in is not known | record 204 (live AB 2026-12-17) | built (`apostate.needEliminate`): since 2026-12-18 only when no kill with a known time may go; two tries a target, each said once, the dispatcher holds 4 s after each (one echo); its lines are live check 292 |
| SHADOWSTRIKE | none: an impale, damage while it lasts (record 192) | the daegger | writhing | record 192; classlead #383 (waiting) | not a route alone |
| Soulcage, apathy, fury | none (defences and a speed buff for others) | | | records 158, 190, 214 | not a route |
| Army of the Dead | none in PvP (a tower boon) | | | `.claude/projects/mnemosyne/11-class-synergy.md`:58 | not a route |

### The venom gap (the maintainer, 2026-12-17)

"Handaxe is only used for an affliction I cannot give in class abilities but can through weapons." Evileye gives all five
truelock pieces (slickness through SICKEN with manaleech on) and every class lock the package names except haemophilia
(Magi, Sylvan), and haemophilia comes from notechis, which no weapon takes (`.claude/classes/serpent.md`:162, "Notechis may not ride a DSTAB"). The one gap:
the Shaman's class cure DAINA is shut by **selarnia** (`kb/afflictions/class-cures.md`:49), a weapon venom
(`.claude/databases/venoms.yaml`, selarnia: `weapon: true`), and no evileye gives it. Built: DAEGGER PUNCTURE with selarnia
(record 202: 2.15 s of balance, it bypasses rebounding; ENVENOM DAEGGER, record 164), since the daegger is up for the opener
and nothing has to be picked up again; a thrown handaxe would need `get axe` after each throw (or several axes) and its
balance and its block by rebounding are not recorded. The fiend's haemophilia (against a Magi's bloodboil) is a class ability
but excludes the nightmare: not built. **The `para` alias** (`src_new/aliases/levi_ataxia/for_levi/levi_062424/017_PARALYSE.lua`,
curare by a thrown axe) is a general alias for every class; for an Apostate it gives what DEADEYES already gives, so the
round never sends it. It stays as it is.

### Live checks (docs/live-checks.md 282-292)

A hypersomniac sleeper against server-side curing; `DEADEYES <t> sleep sleep`; TRAMPLE from our mount and VIVISECT after it;
CARVE PENTAGRAM and its room item; DISPEL PENTAGRAM; the round as one alias and CONTEMPLATE inside it; the round while we are
paralysed; DAEGGER PUNCTURE with selarnia; our DEADEYES and our shield; manaleech's drain. Asking commands that would answer
some at once: `AB RIDING TRAMPLE`, `AB APOSTASY PUNCTURE`, `AB APOSTASY ELIMINATE`, `AB EVILEYE SLEEP`, `AB APOSTASY PENTAGRAMS`
(asked 2026-12-17: TRAMPLE is known, room-wide, 4.00 s of balance; ELIMINATE as above; SLEEP is a STARE, 1.90 s of balance, 55 mana;
PENTAGRAMS: CARVE and DISPEL, 1.00 s of balance, 0.25% life essence, one a room, our own blood; PUNCTURE: "Known: No" on the
class the character had then, so whether we hold it as an Apostate is open). DAEGGER ELIMINATE's lines and close-in: row 292.

## Phase 3: the asthma check and the LOCK/MENTAL loop (2026-12-18; not yet in a fight)

The maintainer's answers of 2026-12-17 (MAINTAINER; `E:/TAOM-handover/sessions/pm-achaea-tools/analysis/apostate.md`,
section 8): the ASTHMA CHECK ("If they smoke, asthma cured, if they didnt, sicken for gecko"), board question ach-12 (instead of
"switch to damage": "if they are curing out of asthma [and] manaleech then we can fork to mentals for corruption and once they
eat goldenseal we can stack for lock again"; stupidity with impatience "is devastating"), and ach-13 ("Absolutely!": paralysis
may leave its second slot when the opponent model is confident). All in `apostate/015_CC_Apostate.lua` (the block "PHASE 3")
unless named; tests `src_new/tests/test_apostate_phase3_2026_12_18.lua` (19 cases, each broken back) and the two updated cases
of `test_apostate_phase2_2026_12_17.lua`; the simulator's forks `shipped`, `probe_only`, `loop_only`, `para_only`, `para_rev`,
`fork`, `fork_para` (`tools/sim/apostate/apostate_sim.py`, tests `tools/test_apostate_sim.py`, class `Phase3`).

**The records behind it (verified in `kb/raw/abadmin` and `kb/raw/live/other/ab_*.txt`, 2026-12-17).** Slickness comes from SICKEN
with manaleech on (record 102:7-9; "gecko" is the weapon venom, which no Apostate ability uses). DISFIGURE is Necromancy, 3.00 s of
equilibrium (record 140), so it cannot go BEFORE the DEADEYES of the same round (DEADEYES needs equilibrium up,
`kb/mechanics/balance-and-queueing.md`:188-191): it fires on our own manaleech stare line, and both smokeables land in the same
fraction of a second. The daegger's impale-like attack is **DAEGGER SHADOWSTRIKE** (record 192: "the same effect as if the
daegger had impaled the target through his or her stomach ... damage for as long as he or she is impaled, and will have to
writhe", 4.50 s of equilibrium; our old alias `apostate/007_SHADOWSTRIKE.lua` levitates the daegger first). **DAEGGER HUNT**
(record 161: 4.00 s of equilibrium; the same record maps DAEGGER LEVITATE; int sets its power, weaponry its hit chance, more
passes with more Apostasy; an envenomed daegger gives one venom a hit, record 164). The NIGHTMARE (record 212) gives
hypersomnia, then dementia (a mental for CORRUPT), then hellsight; it needs our pentagram (the phase 2 opener carves it).
DEMON CORRUPT takes an optional affliction (`DEMON CORRUPT <target> [affliction]`, record 224); what the argument does is not in
the record (our code sends `paralysis`, unchanged). Both Hunt and Shadowstrike are in our live AB list
(`kb/raw/live/other/ab_apostasy.txt`).

**What is built.**

| Piece | Rule | Source of each read | Setting (default) |
|---|---|---|---|
| The asthma check | The round that curses manaleech (or SICKEN while manaleech is not on) with asthma at 33% or more, and no disloyalty, arms DISFIGURE on OUR line "Summoning up the curse of manaleech, you stare at <t>" (the old cue matched any "curse of asthma"). The manaleech landing (trigger 462, `armAsthmaEvidence`) opens a watch of his smoke clock + 0.5 s (1.5 to 4.0 s; 2.5 s while fewer than 3 smokes of his are known). His smoke in it = "cured": asthma at once, before the kelp stack; none = "stuck": SICKEN (slickness) before impatience. A result steers 6 s (`PROBE_LIFE`). Once per asthma | `ataxiaOpponent.clock(target, "smoke")` (MODEL); his smoke from V3's pipe balance (onSmokeCureV3) | `apoconfig check` (on). Off = the old DISFIGURE on the asthma round |
| The LOCK/MENTAL loop | Lock mode (`zz`) only. LOCK while asthma sticks; after `FORK_LOSSES` (2) "cured" results the MENTAL route: 015's mental selectors (impatience, stupid, dizzy, vertigo at 25%, paralysis in slot 2, then the lock pieces once impatience is certain and two mentals stick) feed DEMON CORRUPT (its execute check is phase 2's `needCorrupt`); his goldenseal eat after the switch (V3's eat line, `ataxiaTemp.tarLastEat`, written by `ataxia_noteTargetEat` in `affliction_tracking_core/007`) sends it back to LOCK; `MENTAL_MAX` (30 s) bounds a MENTAL route with no goldenseal eat; no stare of ours on him for `FIGHT_GAP` (60 s) starts a new fight at LOCK. One echo per switch (`[Apostate] Route MENTAL: ...`) | the check's results; his eat line; our stare lines (trigger 462 `apostate.noteStare`) | `apoconfig fork` (on) |
| "Cures before" | `apostate.curedBefore` reads `ataxiaOpponent.rank` while `ataxiaOpponent.confident(target)`, else the package's priorities. The older vote set (`ataxia_cureOrderObserve`, `ataxiaTemp.opponentVotes`) is DELETED: it shared one vote among the candidates of a herb, where the game's draw is random (kb/CONFLICTS.md #107), had no confidence gate (two votes moved a pair) and was lost at each restart; the model is the same idea with the draw rule, the gate, the saved record and smoke/apply/focus too. Two learners that can disagree would be two answers to one question | `ataxiaOpponent.confident`, `rank` | none |
| ach-13, the learned paralysis slot | With the model confident: paralysis goes FIRST when he cures it before curse 1's affliction (it soaks his eat) and the lock piece takes the safe second slot (our clumsiness fails only the first curse, 25 of 25, ANOTHER PLAYER); else today's pair, and the decision row says why | `ataxiaOpponent.confident`, `rank` | `apoconfig paraslot` (**off**: push-back below) |
| DAEGGER HUNT | Once per MENTAL route, last in the round (it spends the equilibrium ASSESS and CONTEMPLATE need; never when CONTEMPLATE rides), charged on the run line; the slowed pick still sends the DEADEYES | `daeggerhere` | `apoconfig hunt` (**off**: live check 554) |
| The decision log | The pick of each DEADEYES round ends `adapt: ...` with what the adaptive rules read: "asthma check: no smoke in 2.0 s after manaleech and DISFIGURE (his smoke clock 1.48 s (MODEL) + 0.5): asthma stuck, slickness next", "manaleech: ... (source MODEL conf 0.70: paralysis rank 2, asthma rank 9)", the ach-13 reason; a MENTAL round's route reads `fork: the MENTAL route (<why>)` | | |
| No stall trigger | Board question ach-12's "no truelock in 25 s" was simulated as a second trigger of the loop and LOST kill share (below), so it is not built | | |

**Simulation (MODEL, UNCHECKED; `tools/sim/apostate/apostate_sim.py --seeds 100 --fork shipped --fork probe_only --fork loop_only
--fork fork`; kill % per seed set 1/10001/20001, median s of set 1).** `shipped` is 015's lock mode as it ships after phase 2 (the
sim's `now_queued` ported again). Every kill in these runs is DEMON CORRUPT, because `corrupt_affs` (8, an ASSUMPTION: no record
gives its damage) is reached before voyria kills; the second table sets it to 12 (CORRUPT almost never), where voyria kills.

| Victim | shipped | probe_only (the check) | fork (check + loop, as shipped) |
|---|---|---|---|
| Runewarden | 15/14/8, 58 s | 13/8/16, 89 s | 11/9/16, 79 s |
| Monk | 99/99/99, 34 s | 98/96/96, 45 s | 99/98/98, 47 s |
| Blademaster | 30/25/24, 84 s | 34/28/39, 76 s | 39/31/33, 79 s |
| Serpent | 99/99/96, 26 s | 100/97/100, 33 s | 100/96/99, 33 s |
| Magi | 48/57/47, 46 s | 47/48/54, 57 s | 48/46/47, 57 s |
| Psion | 98/96/95, 32 s | 96/97/99, 42 s | 96/98/97, 42 s |
| Jester | 91/97/93, 49 s | 94/92/89, 48 s | 89/90/92, 48 s |

`--set corrupt_affs=12`: Blademaster 25/24/18 -> 31/25/37 (check) -> 33/28/31 (fork); Serpent 92/96/91 -> 96/92/95 -> 98/90/95;
Psion 94/93/92 -> 94/95/95 -> 95/95/92; Runewarden 10/10/5 -> 11/5/16 -> 8/6/14; Monk 98/96/96 -> 96/93/96 -> 99/96/97; Magi 5/7/6 ->
0/2/1 -> 1/0/3; Jester 2/1/1 -> about 0.

What it says: (1) the check raises the truelock share (set 1: Monk 4% -> 19%, Serpent 22% -> 44%, Jester 56% -> 70%) and the
Blademaster's kill share in both CORRUPT settings, and is otherwise inside the noise of three seed sets; its DISFIGURE costs time
(median kill 7-11 s later against Monk, Serpent, Psion). (2) The loop alone changes nothing (`loop_only` = `shipped` cell for
cell: only the check's "cured" results move it), and on top of the check it is neutral; it ships ON on the maintainer's word
(MAINTAINER breaks a MODEL tie; live check 552). (3) The 25 s stall trigger of ach-12 (100 seeds, `loop_only --set
fork_losses=99` with the stall at 25 s): Runewarden 8/10/13, Magi 45/37/39, Psion 93/91/86, Jester 84/91/88 against shipped (150 seeds)
15/17/9, 48/55/43, 98/96/95, 90/95/91: a loss, not built. (4) ach-13 at `p_fail1` 0.15 (100 seeds): shipped Runewarden 7/7/10,
Psion 86/85/80; `para_only` (the rule built) 3/9/2, 74/82/70; `para_rev` (the other way) 5/6/10, 83/86/80. Neither direction
gains; the built one loses, so **`paraslot` ships OFF: a push-back on "Absolutely!"** with these numbers. What would change it:
a fight log where our clumsiness takes the first curse often, and the learned order of that opponent.

**Group (`sr`) is unchanged**: the route and the check run in lock mode only (`apostate.route`: any other mode is LOCK). The
engine row (`ataxia/012` CLASS_PIECES Apostate) is as before.

**Kill routes added to "Kill routes (all)":**

| Route | Kill condition | Pieces | Counters | Source | Status |
|---|---|---|---|---|---|
| MENTAL route + DEMON CORRUPT (the fork) | CORRUPT's damage at or above his assessed health (`needCorrupt`) | impatience (blocks FOCUS, so only goldenseal cures stupidity), stupidity, dizziness, vertigo; the nightmare's dementia; paralysis (blocks the tree) | goldenseal eats (the loop returns to LOCK); CORRUPT lifts our curses when it misses (record 224) | MAINTAINER 2026-12-17; record 224; record 212 | built (phase 3); the damage per affliction is live check 553 |
| DAEGGER HUNT under the MENTAL route | damage only (int), or one venom a hit with ENVENOM | the daegger | 4.00 s of equilibrium = about two of our rounds | record 161, 164 | built, OFF (live check 554) |
| DAEGGER SHADOWSTRIKE | none alone: damage while impaled, and he must writhe (his balance) | the daegger, levitated | 4.50 s of equilibrium; classlead #383 (waiting: a cooldown or a condition) | record 192 | not built: no kill, and the tempo cost of two rounds is not measured |

**Our defence against an Apostate (built).** The Apostate row of `Algedonic.MANA_LINES`, `classMana` (`algedonic_defense_1.0/001_Anti_Priorities.lua`, on every
`gmcp.Char.Vitals`): an Apostate on us (classDetect, or our target an Apostate in the room) puts our MANA first at 65% or less
(health 35% or more), at 75% (85% with manaleech on us) with health 60% or more, and gives health back at 90% with no manaleech or
under 30% health: the CATHARSIS line is "less than half mana" (record 226:7). The Priest rule's numbers (our choice; no fight as an
Apostate's victim is filed: live check 556). It DELAYS the mana kill; a drain faster than our sips still wins. **Kill limbs:**
`kb/classes/kill-limbs.json` row `Apostate` (ANOTHER PLAYER, n=1): the tramples break three limbs, then the fourth, while we
SLEEP: no hit pace to forecast and no salve while asleep, so the pre-restoration forecast does not apply; the delay is the sleep
itself (insomnia, hypersomnia cured).

**Live checks 550-557** (`docs/live-checks.md`): the check's lines and decision rows (550), DISFIGURE's landing line (551), the
loop's echoes and his goldenseal eat (552), CORRUPT's damage (553), DAEGGER HUNT's syntax and cost (554), ach-13 when on (555), our
mana rule (556), the smoke clock in the window (557).

### Phase 3 notes for the dossier

Grades: SOURCE (a record), OURS (our logs), ANOTHER PLAYER, MAINTAINER, MODEL. The dossier generator that the overnight brief names does not exist in this
tree (2026-12-18), so this section is written by hand.

**Strengths.** DEADEYES: two curses per 2.0 s of balance (OURS, 159 of 159); the gaze passes a shield (TRUESTARE, record 113);
every truelock piece is the class's own (slickness by SICKEN over manaleech, record 102); impatience comes from no venom; CATHARSIS
kills under half mana (record 226); VIVISECT after tramples (ANOTHER PLAYER, Pharaus 48.9 s); the nightmare's hypersomnia and
dementia (record 212); a passive syphon cure every 12 s (ANOTHER PLAYER).

**Weaknesses.** Clumsiness takes the first curse (25 of 25, ANOTHER PLAYER); asthma windows are short (median 2.7 s, ANOTHER
PLAYER) and manaleech and slickness need them; curseward blocks a curse until BREACH (record 88); no evileye gives haemophilia;
a FITNESS class answers the kelp lock; long fights favour limb classes (Proficy 403 s, ANOTHER PLAYER; Arcturus 532 s, OURS);
DISFIGURE costs about 0.6 s of the next round (n=2, ANOTHER PLAYER).

**What delays it (our defence).** Paralysis cured first (`AntiApostate`); asthma dug when a kelp stack of 3 and no paralysis;
curseward at the late lock; mana first before CATHARSIS (phase 3, `classMana`); deafness against bloodworms (manual); leaving
the room (the pentagram stays behind, manual). Not built: a pre-lock curseward by his habit; tree timing.

**Knowledge.**
- Known: the costs above (records); DEADEYES 2.0 s (OURS); the summon needs a pentagram (OURS 3 of 3); slickness only by SICKEN
  over manaleech (record 102); SHADOWSTRIKE is the impale-like attack (record 192); HUNT and SHADOWSTRIKE are in our AB list
  (live, 2026-12-17).
- Believed: the asthma check reads asthma from his smoke (MAINTAINER; live check 550); the loop's switch points (MAINTAINER;
  552); paralysis second is the better slot (MAINTAINER; the model agrees, push-back on ach-13 above).
- Unknown: CORRUPT's damage per affliction (553); whether HUNT needs LEVITATE (554); DISFIGURE's landing line (551); whether a
  hypersomniac stays asleep (282-285); manaleech's drain (291).


## Apostate review fix round (fx-class, 2026-12-17)

Findings of `docs/reviews/rca-overnight-adaptive-2026-12-17.md` on `apostate/015` and `007`; tests in `test_apostate_phase3_2026_12_18.lua` (23).
- **HUNT marked done though it never left.** `hunted` was charged with the round, so raw delivery (only the DEADEYES queued), an over-length round (`fitRound` drops the hunt first) or a slowed round marked it done. DAEGGER HUNT is now a rider: its charge moves with its own command (the fitted round must still hold it; on raw delivery its own `queue add eq` entry's run line; never in a slowed round).
- **`disfigureSent` after its trigger was killed.** A curseward round killed the armed one-shot trigger and left the latch set, so the asthma never got its DISFIGURE. The latch opens when an unfired trigger is killed (`dispatch`, `setMode`).
- **`tarLastEat` kept one herb.** `ataxia_noteTargetEat` (`007`) also keeps the last 8 eats with times (`ataxiaTemp.tarEats`); `apostate.route` reads them, so a goldenseal eat that another herb followed before the next dispatch still ends the MENTAL route. `tarLastEat` is unchanged for other readers.
- **DEFERRED: the asthma check in curse 2 and SICKEN (`015:433-436`, `:509-512`).** Curse 2's manaleech and the SICKEN slickness are sent without the shield gate that curse 1 applies (`asthmaShielded`). The check itself is armed on the stare line of either slot (`disfigureCue` reads both curses), so the PROBE is asked; what is missing is the decision not to send it. A change of the curse order needs the simulator's forks (`probe_only`, `fork`) first; older code, no data that it costs kills.
- **Simulator.** The LOCK/MENTAL loop had no MENTAL timeout; `apostate.MENTAL_MAX` (30 s) is now `mental_max_s`. One cell moves: the `fork` policy against a Blademaster 39/31/33 -> 38/30/34 (MODEL, UNCHECKED, 100 seeds per set); every other cell and every `shipped`, `probe_only`, `loop_only` cell is unchanged.

## Pair across herbs (2026-12-17)

The rule: `kb/mechanics/foundations.md`, "Pair across herbs" (the maintainer, 2026-12-17: "asthma and clumsiness, they eat
kelp, 50/50 to move onto the next logic... you KNOW they will eat paralysis"; 2026-11-08: "Sending Asthma Weariness you now have
to try and figure out if they have asthma or weariness when they eat kelp"). In `015` `apostate.pairOk` asks
`ataxia_herbPairOk` (`affliction_tracking_core/007`) at each step of the three curse-2 chains (`selectSecondaryCurse`,
`...Group`, `...Mental`); a refused step says so in the decision log and the chain goes on. The Apostate runs the STRICT rule:
never a lock piece beside another affliction of its herb, in either slot; against a FITNESS class (`apostate.FITNESS_CLASSES`,
Shikudo and Tekura added 2026-12-17) weariness is a lock piece and asthma + weariness the sanctioned pair.
`apostate.config.pairHerbs = false` gives the old chains.

| Curse 1 | Old curse 2 | Now |
|---|---|---|
| `clumsy` or `weariness` (the kelp stack), paralysis up | `asthma` | `impatience` (the chain's next step) |
| `weariness` against a FITNESS class (the Monk specs too) | `asthma` | `asthma` |
| `asthma`, the rest up | `weariness` | the class lock (here `reckless`), then `plague` |
| `stupid` (the mental flood) | `impatience` | `dizzy` (the goldenseal stack) |
| `impatience` (the mental flood) | `stupid` | `vertigo` (lobelia) |
| the class blocker `weariness`, group mode | `asthma` | the next piece: `manaleech`, `sicken`, ... |

Paralysis always stays first. **The simulation** (MODEL, UNCHECKED; `tools/sim/apostate/apostate_sim.py --fork fork --fork
fork_pair --seeds 200`, three seed sets; `fork` is v4.7.738, `fork_pair` the rule): kill share per set, old -> new:
Runewarden 13/10/14 -> 14/10/15, Blademaster 34/34/32 -> 36/34/32, Magi 53/51/50 -> 50/56/50, Alchemist 97/95/97 -> 93/95/96,
Jester 88/92/90 -> 88/90/92, Monk 99/97/98 -> 98/98/99, the rest within a point or two. No loss beyond the noise. Not run in
Mudlet.

## The finish (2026-12-18)

The maintainer (2026-12-17): after a truelock take the FASTEST kill ("there are faster ways to kill them after locking them"; voyria
is not a route) and "Apostate can also vivisect and corrupt as kills too". Until v4.7.745 a locked target got two ELIMINATEs, the
class blocker, then PLAGUE for ever: no finisher with a known kill.

**What runs.** `apostate.kills()` (`015_CC_Apostate.lua`) lists each kill with allowed or not, the reason and the seconds to the
death; `apostate.chooseKill()` takes the fastest and the decision row names the runner-up. The same code serves solo and group.

| Kill | Allowed when | Seconds to the death |
|---|---|---|
| VIVISECT | 300 mana (BASE, record 157); four limbs out, each at 70%; or the sleeper's two tramples | now (3.40 s of equilibrium OURS after it; 4.00 BASE) |
| CATHARSIS | a CONTEMPLATE under 10 s old says under 50% mana; our Baalzadeen here | now |
| CORRUPT | our estimate >= an ASSESS of THIS target under 10 s old; our Baalzadeen here | now, if the estimate holds (UNVERIFIED, live check 553) |
| TRAMPLE, then VIVISECT | lock ready; mounted; solo; nobody else here; not off after 2 limbless tramples or 2 refused VIVISECTs | 3.7 (ANOTHER PLAYER, Pharaus 3.74, Tabethys 3.7) with a limb out, else 4.6: 3 of 4 captured tramples took all four limbs |
| SHRIVEL, then VIVISECT | lock ready; the mana of the whole plan: 300 (BASE, records 129, 157) for each limb still to take and for the VIVISECT, so 1500 with no limb out; not off after 2 SHRIVELs that spent no equilibrium or 2 refused VIVISECTs | 1.79 OURS (2.10 BASE) a limb, 7.2 for four |
| ELIMINATE | as before, and lock ready when he is awake | in no record, so it goes last |

- **Lock ready** (`apostate.lockReady`): the truelock at 70%, the class blocker on him, no puncture due.
- **The doubtful pieces** (`apostate.surePair`, solo): every piece believed but the truelock under 70%: the least certain piece again,
  paralysis second (the maintainer, 2026-12-03), never one curse twice. Certain = `isAffCertainV3` (every branch holds it), not a
  probability of 1. The chains sent PLAGUE there until the tracker changed its mind.
- **SHRIVEL's limb, three signs, the first one counts** (`apostate.shrivelLine`, `costLine`, `onVitals`): its own line (trigger
  `various_salve_lines/003`; no capture, live check 691); "Equilibrium used: 1.3 to 2.2 s" (trigger `curing_bals/014`; only with
  CONFIG SEEBALANCES, off by default); GMCP equilibrium down within 1 s of the run line. Equilibrium that stayed up is a refusal: a
  miss and no limb. A loss under 0.1 s old (MODEL CHOICE) at the next run line is that round's: GMCP can come before its text. Still open: something else of ours that spends equilibrium in that second gives a false limb, and two refused
  VIVISECTs end it.
- **Trample and VIVISECT.** Our whip line (`apostate/028`), then each limb line at our target (`apostate/029`); the old trigger
  `targeted_strikes/008` wants all four lines and missed Pharaus's first trample (three). VIVISECT that leaves him alive for 1 s
  forgets the limbs and counts. The FIRST run with no answer keeps its time: a held key does not renew the wait.
- **What is no miss:** a block line of ours since the run (a shield: `ataxia_blockedSince`), or a target who left the room. Two misses
  end a route; a new fight with the same name opens it again (`apostate.perTarget`, `apostate.forget`, STARBURST).
- **No run line (queue alerts off).** The lapse (6 s, MODEL CHOICE) sets no stamp: the route's own line since the send = it landed, a
  block line or an empty room = nothing, neither = one miss, so every route keeps its bound.
- **His shield.** Our "You are prevented" line and the shield lines give it to OUR target only (167, 275, `serpent/004`). Our DEMON
  STRIP takes it off: "You bid your Baalzadeen to strip a defence from <him>.", then "His shield defence is stripped." within 1 s
  (`apostate/030`). Two strips with no such line and no new block line: the belief is dropped, and the strip pauses 20 s (MODEL
  CHOICE): if an attack then finds the shield after all, the round is curses. A block line between the strips keeps the belief, with
  the same pause. An allowed ELIMINATE goes before the
  strip (record 204: "penetrate any defences"). CORRUPT goes through the shield.
- **Our Baalzadeen.** A summon waits 5 s (MODEL CHOICE; the summon is 2.00 s BASE, record 166), then it may go again. "Your Baalzadeen
  lacks the power to do your bidding." (`apostate/019`, no capture) stops CATHARSIS, CORRUPT and the strip for 20 s (MODEL CHOICE).
- **A slowed round (retardation)** sends one command, and the counter that moves is that command's (`roundSend.lastDelivered`; a
  `dismount` or a `wield daegger shield` that had to go first, since 2026-12-18, moves none). It
  acts about 1.05 s after its run line (OURS, inferred from one log), so every wait for an answer is 2.2 s in place of 1 s
  (`waited`). The slowed opener counts its daegger, carve and summon apart; the highest count is its tries (2).
- **A kill round carries no summon** (Baalzadeen, daegger, daemon swap): each spends the equilibrium that the kill needs.
- **No-send points.** The dispatcher sends nothing with no target, a target not in the room, aeon, the rebound hold, and the 4 s
after
  an ELIMINATE; each says why (`holdSay`, the rebound hold in the decision log). What looked like silence was a refusal: a finisher
  behind a summon, CATHARSIS or CORRUPT with no Baalzadeen, VIVISECT repeated without a bound. Fixed.
- `apostate.config.shrivel = false` and `apostate.config.trample = false` turn a route off (no command for it).

**Kill routes added to "Kill routes (all)":**

| Route | Kill condition | Pieces | Counters | Source | Status |
|---|---|---|---|---|---|
| Truelock, TRAMPLE awake, VIVISECT | four broken limbs | truelock, a mount, nobody else in the room | leaving, a trample that breaks three (1 of 4) | record 1531; Tabethys 3 of 3 on awake, paralysed targets (4SX0tqDC:7099, Y1syXmjD:8642, 0Ti9rgZs:11421); Pharaus, Claes log Lc 960, 994, 1060 | built 2026-12-18 (solo); OUR trample on a paralysed target is live check 692 |
| BEHEAD (Weaponry, a general skill) | a prone or paralysed target who stays in the room | a sword or battleaxe wielded | leaving, standing up | record 1472; live AB WEAPONRY list 2026-12-17 | not built: about 10 s from swing to death (ANOTHER PLAYER, Agathon, n=1) against VIVISECT at once after the same trample |

**The logs of Tabethys against Kalys, judged** (ANOTHER PLAYER;
`kb/combat/fights/2026-12-17_tabethys_apostate-vs-serpent_five-fights.md`):

| Item | Verdict | Why |
|---|---|---|
| TRAMPLE on a paralysed, anorexic, slick target | COPY | all four limbs, 3 of 3; solo and mounted only (record 1531 crushes anyone prone) |
| BEHEAD after it | BEAT | VIVISECT needs no swing: 0 s against about 10 s |
| Impatience again, then anorexia + sicken | BEAT | the chain already does both; `surePair` sends the piece that is in doubt, not always impatience |
| DISFIGURE on anorexia + sicken against a Serpent | AVOID for now | 7 pet bites, but after 3 of 9 DISFIGUREs only, and the pet's presence is not known; our asthma check already sends one DISFIGURE an asthma. The model has no pet: UNVERIFIED (live check 695) |
| DEMON BECKON after a target who left | no build | 4.00 s of equilibrium BASE (record 194); the chase is the player's choice |

**The simulation** (MODEL, UNCHECKED; `tools/sim/apostate/apostate_sim.py`, 100 seeds x 3 sets, 11 victims; before = `fin_today` /
`grp_today`, after = `fin_block` / `grp_block`). Mean kill share in percent.

**Read the first row with care (MODEL, UNCHECKED).** 0.0 to 65.6 is the finish ALONE: its two switches turn the other kill routes off
(`corrupt_affs=99`: CORRUPT never kills; `voyria_kill_s=1e9`: voyria never kills), so "before" has no way to kill. **The default result
shows no gain: 71.4 before, 71.1 after.** The commands (run again on 2026-12-18, the same four numbers):

```
C:/Python314/python -B tools/sim/apostate/apostate_sim.py --seeds 100 --fork fin_today --fork fin_block --set corrupt_affs=99 --set voyria_kill_s=1e9
C:/Python314/python -B tools/sim/apostate/apostate_sim.py --seeds 100 --fork fin_today --fork fin_block
```

The fixes of the two reviews (v4.7.747) change nothing here: the model has no shield on the target, no held key, no refused command, no
leaving of the room, no mana of ours and no retardation, and `fin_block` sends no ELIMINATE.

| Case | Before | After |
|---|---|---|
| solo, neither CORRUPT nor voyria kills (the finish alone) | 0.0 | 65.6 |
| solo, the same, ELIMINATE always lands | 62.6 | 65.6 |
| solo, the defaults (CORRUPT kills at 8 afflictions) | 71.4 | 71.1 |
| solo, CORRUPT at 12 afflictions, no voyria | 26.6 | 65.7 |
| solo, voyria kills, no CORRUPT | 55.6 | 65.6 |
| solo, no RESTORE | 0.0 | 67.2 |
| solo, a trample always breaks four | 0.0 | 67.6 |
| solo, SHRIVEL takes two limbs | 0.0 | 68.7 |
| solo, cure order bloodroot-last | 0.0 | 45.2 |
| solo, cure order goldenseal-first | 0.0 | 41.1 |
| solo, cure order ginseng-first | 0.0 | 65.6 |
| solo, cure order kelp-first (no lock ever comes) | 0.0 | 0.0 |
| group, 0.5 ally venom/s, the group kills a held lock in 8 s | 96.5 | 97.1 |
| group, the same, in 20 s | 94.9 | 96.4 |
| group, the same, 20 s, allies unseen | 91.5 | 92.5 |
| group, 1.0 ally venom/s | 99.8 | 99.8 |

Per victim, the finish alone (kill share of the three sets): Runewarden 0/0/0 -> 8/8/14; RW-asthma1st 0/0/0 -> 0/1/0; Monk 0/0/0
-> 95/96/94; Blademaster 0/0/0 -> 36/28/29; Serpent 0/0/0 -> 95/97/97; Magi 0/0/0 -> 26/10/21; Apostate 0/0/0 -> 100/100/100;
Psion 0/0/0 -> 97/92/97; Depthswalker 0/0/0 -> 99/100/100; Alchemist 0/0/0 -> 91/90/95; Jester 0/0/0 -> 82/86/82.
Median from the truelock to the death (set 1): 10 s for nine victims, 12 s for the Depthswalker; no kill on the Runewarden who
cures asthma first. Two ELIMINATEs before the finish: 61.8 if they never land, 67.1 if they always land, against 65.6, so
ELIMINATE waits for its live check (292). **What the model assumes:** SHRIVEL works on an awake target, standing or lying;
VIVISECT takes shrivelled limbs; he does not leave the room. At the defaults nothing changes (71.4 and 71.1 are the same within
the noise): CORRUPT at a guessed 8 afflictions ends the fight before the lock.

**Live checks 690-695** (`docs/live-checks.md`; owner PM Achaea). Not run in Mudlet. Tests: `src_new/tests/test_apostate_finish_2026_12_18.lua`.

## Dossier

The index `kb/classes/dossiers.json` reads this section (`tools/kb_dossiers.py`). Each bullet: text, then its source (Known/Believed/Unknown add `conf:` and, for Believed/Unknown, `ask:`).

### Strengths
- Truelock then PLAGUE (voyria on an anorexic target) is built, and the sleep, TRAMPLE, VIVISECT route is built (source: .claude/classes/apostate.md:1028)
- CATHARSIS kills at his mana under half (source: .claude/classes/apostate.md:1028; kb/raw/abadmin/apostasy_catharsis_226.txt)
- DEMON CORRUPT bursts by the number of afflictions held (source: .claude/classes/apostate.md:377; kb/raw/abadmin/apostasy_corrupt_224.txt)
- DAEGGER ELIMINATE lands on the heart with no stated health or affliction condition (source: .claude/classes/apostate.md:1028; kb/raw/abadmin/apostasy_eliminate_204.txt)
- Gives six truelock pieces, two per 2.3 s round (source: src_new/scripts/levi_ataxia/levi/ataxia/ataxia/012_Group_Lock_Engine.lua)
- DEADEYES rounds with paralysis as the second curse, a lock, a jaguar trample and BEHEAD beat a Psion (source: kb/combat/fights/2026-12-17_tabethys_apostate-vs-psion_win_4SX0tqDC.md)
- TRAMPLE on a paralysed, anorexic, slick Serpent broke all four limbs in both of Tabethys's wins, and BEHEAD finished 27 to 49 rows after (source: kb/combat/fights/2026-12-17_tabethys_apostate-vs-serpent_five-fights.md; kb/raw/abadmin/weaponry_behead_1472.txt)
- DAEGGER PUNCTURE with curare, then DEMON BLOODPACT FOR NIGHTMARE in one queue, brings a nightmare past rebounding (source: kb/combat/fights/2026-12-17_tabethys_apostate-vs-serpent_five-fights.md; kb/raw/abadmin/apostasy_puncture_202.txt; kb/raw/abadmin/apostasy_bloodpact_319.txt)

### Weaknesses
- Paralysis stops DEADEYES completely and the Apostate sees no line for it (source: .claude/classes/apostate.md:377)
- Clumsiness takes the first curse of a pair, usually the lock piece (source: .claude/classes/apostate.md:377)
- Disloyalty turns his entities on him, a weakness the developers call by design (source: kb/classleads/findings.json)
- ELIMINATE fails if he is knocked over, paralysed or webbed while closing in (source: .claude/classes/apostate.md:1028; kb/raw/abadmin/apostasy_eliminate_204.txt)
- CORRUPT lifts his own evileye curses, so a miss ends his lock (source: .claude/classes/apostate.md:1028; kb/raw/abadmin/apostasy_corrupt_224.txt)
- Led 117 of 128 curse pairs with paralysis against a Serpent who ate magnesium every balance, so his lock tracker stayed at 2 of 5 or less in nearly every row; the one 4/5 came from the `sicken anorexia` pair (source: kb/combat/fights/2026-12-17_sprucebruce_apostate-vs-serpent_loss_PmCcQWxy.md; kb/raw/logs/2026-12-17_sprucebruce_apostate-vs-serpent_loss_PmCcQWxy.txt)
- Clumsiness from the Serpent's dirk took 29 evileye attempts ("so clumsy that the malignant power unravels") (source: kb/combat/fights/2026-12-17_sprucebruce_apostate-vs-serpent_loss_PmCcQWxy.md; kb/raw/logs/2026-12-17_sprucebruce_apostate-vs-serpent_loss_PmCcQWxy.txt)
- Under recklessness the prompt reads full, no sip ran for 500 rows, and BISECT killed (source: kb/combat/fights/2026-12-17_tabethys_apostate-vs-runewarden_loss_Os9e6eNs.md)
- A wings escape was stopped by a back blow (source: kb/combat/fights/2026-12-17_tabethys_apostate-vs-runewarden_loss_Os9e6eNs.md)
- A target who walks out resets the lock: Kalys left 20 times in one fight and each restart cost about eight rounds (source: kb/combat/fights/2026-12-17_tabethys_apostate-vs-serpent_five-fights.md)
- A hypnosis sleep with BEHEAD, and an uncured fratricide relapse, killed Tabethys three times while she was paralysed or had not cured it (source: kb/combat/fights/2026-12-17_tabethys_apostate-vs-serpent_five-fights.md)

### Delays it
- Paralysis moves his next attack by about 0.9 s (source: .claude/classes/apostate.md:377)
- Curseward goes through better than a shield, since the evileye passes a magical shield (source: .claude/classes/apostate.md:377)
- Mana sips keep mana above 50 percent against CATHARSIS (source: .claude/classes/apostate.md:377)
- A passive cure (Dagaz, syphon, sun, harmony) takes voyria before it kills (source: .claude/classes/apostate.md:1028)
- Rebounding hinders DAEGGER HUNT slightly; waking fast and ash delay the sleep route (source: .claude/classes/apostate.md:377; .claude/classes/apostate.md:1028)
- Our mana goes first while an Apostate is on us: CATHARSIS kills under half mana (record 226) (source: .claude/classes/apostate.md:1164; src_new/scripts/levi_ataxia/levi/levi_scripts/apostate/015_CC_Apostate.lua)
- With paralysis up every second pair of pricks, the tree went unused for his last 736 rows although it was ready (source: kb/combat/fights/2026-12-17_sprucebruce_apostate-vs-serpent_loss_PmCcQWxy.md; kb/raw/logs/2026-12-17_sprucebruce_apostate-vs-serpent_loss_PmCcQWxy.txt)
- A Runewarden's longsword-and-shield swap warns of BISECT; shield early (source: kb/combat/fights/2026-12-17_tabethys_apostate-vs-runewarden_loss_Os9e6eNs.md)
- One magnesium per round answers the paralysis curse (123 eats in 128 rounds), so it costs a herb balance and no more (source: kb/combat/fights/2026-12-17_tabethys_apostate-vs-serpent_five-fights.md)
- Leaving the room after each lock round, with salve, plumbum, a sip and focus within about 40 rows (source: kb/combat/fights/2026-12-17_tabethys_apostate-vs-serpent_five-fights.md)

### Known
- CATHARSIS needs his mana under half (conf: BASE | source: kb/raw/abadmin/apostasy_catharsis_226.txt)
- DAEGGER ELIMINATE: `plunge your daegger into your target's heart` (conf: BASE | source: kb/raw/abadmin/apostasy_eliminate_204.txt)
- BEHEAD kills a prone (paralysed, sleeping, frozen) target who stays in the room (conf: BASE | source: kb/raw/abadmin/weaponry_behead_1472.txt)
- A shrivelled limb is cured by mending, which slickness blocks (conf: BASE | source: kb/raw/help/13.7.1_curatives-and-what-they-cure.txt)

### Believed
- Paralysis keeps DEADEYES silent for 2 to 9 s (conf: ANOTHER PLAYER | ask: log:an Apostate round after a nervestrike, the gap to the next curse | source: .claude/classes/apostate.md:377)
- A passive cure takes voyria in roughly 10 to 15 s (conf: ANOTHER PLAYER | ask: log:voyria applied and the passive cure line | source: .claude/classes/apostate.md:1028)
- A non-hypersomniac wakes in 0.04 to 0.13 s from a sleep (conf: ANOTHER PLAYER | ask: log:a sleep and the waking line | source: .claude/classes/apostate.md:1028)
- The asthma check reads asthma from his smoke: a smoke inside his smoke clock after DISFIGURE means asthma was cured (conf: MAINTAINER | ask: log:our Apostate fight with the check on, DISFIGURE then his smoke (live check 550) | source: .claude/classes/apostate.md:1073)
- Baalzadeen SYPHON took voyria first (33 syphons in the fight) and the Serpent sent it again 31 rows later (conf: ANOTHER PLAYER | ask: log:a syphon line and the next voyria with a clock | source: kb/combat/fights/2026-12-17_sprucebruce_apostate-vs-serpent_loss_PmCcQWxy.md; kb/raw/logs/2026-12-17_sprucebruce_apostate-vs-serpent_loss_PmCcQWxy.txt)
- DISFIGURE on the anorexia + sicken round turns a Serpent's pet snake on him (conf: ANOTHER PLAYER | ask: log:a DISFIGURE that held and the pet's bite on its owner | source: kb/combat/fights/2026-12-17_tabethys_apostate-vs-serpent_five-fights.md; kb/classleads/findings.json)
- A paralysed, anorexic target counts as prone for TRAMPLE (conf: ANOTHER PLAYER | ask: spar:TRAMPLE on a paralysed, anorexic target | source: kb/combat/fights/2026-12-17_tabethys_apostate-vs-serpent_five-fights.md; kb/raw/abadmin/riding_trample_1531.txt)

### Unknown
- The mana drain rate that makes CATHARSIS reachable (conf: NONE | ask: log:manaleech and SAP drain over time (live check 291) | source: .claude/classes/apostate.md:1028)
- CORRUPT's damage per affliction (conf: NONE | ask: log:CORRUPT damage against a known affliction count | source: kb/raw/abadmin/apostasy_corrupt_224.txt; .claude/classes/apostate.md:1028)
- Whether SHRIVEL works on an awake, standing target, and its line (conf: NONE | ask: spar:SHRIVEL LEFT LEG on a standing target (live check 690) | source: kb/raw/abadmin/necromancy_shrivel_129.txt; .claude/classes/apostate.md:1028)
- The fiend's bleed rate (conf: NONE | ask: log:a fiend and DAEGGER HUNT bleed per tick | source: .claude/classes/apostate.md:1028)
- The Apostate's voyria kill time after PLAGUE (`voyria_kill_s`, not measured) (conf: NONE | ask: maintainer:How many seconds does voyria take to kill once it sticks on an Apostate's target? | source: .claude/classes/apostate.md:1028)
- DEMON CORRUPT damage per affliction (conf: NONE | ask: spar:two ASSESS readings around one DEMON CORRUPT (live check 553) | source: .claude/classes/apostate.md:1164)
- Whether DAEGGER HUNT needs DAEGGER LEVITATE first (conf: NONE | ask: game:AB APOSTASY HUNT (live check 554) | source: .claude/classes/apostate.md:1164)
- Whether VIVISECT or BEHEAD kills sooner after a trample (conf: NONE | ask: spar:rows to death after a trample, each finisher | source: kb/combat/fights/2026-12-17_tabethys_apostate-vs-serpent_five-fights.md)
