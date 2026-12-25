# Blademaster

## FITNESS is the lock-breaker, and WEARINESS switches it off (confirmed 2026-08-19)

`ataxia_breakLock` (`can(x)/003_Lock_breakers.lua`) sends **`fitness`** for Blademaster -- shared
with Druid, Infernal, Monk, Paladin, Runewarden, Sentinel and Unnamable. `ataxia_canActive`
blocks it on **weariness**, and that is correct game mechanics, not a code assumption.

Measured from the Grulk death log (`Sentinel.txt`, 123 seconds):

| Fact | Value |
|---|---|
| Cooldown | **9.81 s** and **9.06 s** (rows 1130-1306 and 2105-2328; this table said 8.7 s, which no pair reproduces) |
| Success line | `You inhale deeply, purging yourself of your asthmatic condition.` |
| Cooldown refusal | `You may not purge your lungs again as of this time.` |
| Ready line | `You may purge your lungs once again.` |
| Cures | asthma (and weariness -- `onClassCureV3({"asthma","weariness"})`) |

**The command is INVISIBLE in logs.** `ataxia_breakLock` uses `send(cmd, false)`, which suppresses
the client echo, so only the server's replies appear. A first pass over that log concluded fitness
had never been sent; it had fired twice. v4.7.275 adds an explicit `[LOCK]` echo so a log can
answer the question directly.

**The deadlock this produced (v4.7.275 fix).** `blademaster.sendAttack` deferred unconditionally to
`ataxia_lockBreak()`. With weariness up, `ataxia_lockBreak` declines -- so the offense waited for a
cure that could never go out, and neither side echoed anything. **89 dispatch attempts, 10 outbound
actions, zero offense for 86 seconds.** `sendAttack` now defers only when `ataxia_canActive()` is
true; otherwise it swings, because standing still helps nobody.

**Use it pre-emptively.** `ataxia_needPreLockCure` fires at ONE lock component away
(asthma + any of slickness/bloodfire/anorexia/impatience/sandfever), never on a bare asthma. In
that log fitness sat ready and unblocked for **34.8 seconds** with asthma repeatedly up, because
the only caller gated on the *completed* triad. By the time the lock closed, weariness was back.

## PvP dispatch: every guard is silent, and the status block lies

`blademaster.run()` bails before the echo on `attackInFlight` / no target / aeon / `reboundHold`.
`blademaster.sendAttack()` bails after it on `needLockBreak` / `playersHere`. The `[BM ...]
Target:` block prints **between** them -- so a healthy-looking status display is not evidence that
anything was sent. v4.7.275 adds `blademaster.suppressed(reason)`, debounced per-reason.

**PvP offense is keypress-driven with no retry.** `ataxia_promptCommands` re-dispatches every
prompt only when `ataxiaBasher.enabled` (PvE). `blademaster.retryTick` (v4.7.275) keeps swinging
for `config.retryWindow` (12s) after the last **manual** press -- anchored to `markManual()`, not to
the last run, so it cannot sustain itself. `bmretry on|off|<seconds>` (kept over a restart since v4.7.807).

**`queue addclear freestand` requires STANDING.** An entry that cannot satisfy it sits until the
next dispatch's `addclear` *replaces* it -- so mashing the alias while prone does not queue ten
attacks, it queues one, ten times. Confirmed refusals in that log:
`Both of your legs must be free and unhindered to do that.` / `You must be standing first.`

**Rebounding/shield raised after we queue is eaten.** The raze-vs-attack choice is made at dispatch
time. `blademaster.onTargetDefenceUp` (v4.7.275, wired from triggers `430` and
`misc_alerts/002`) converts a pending swing to a raze -- `addclear` replaces, so it is one command.
Worth it: eating one rebound put **18.1% into our own left arm and was the hit that broke it**
(his six throws made 88.2%; ours took it to 106.3%, a break *and* a second restoration).

## Divine Thunder Cataclysm (Mnemosyne boon) -- thunderstorm as a crowd rider
```yaml
# ataxiaBasher_bmThunderstorm, basher/002. Flag mnemDivineThunder (trigger mnemosyne/054).
boon:     "Your Shindo thunderstorm ability now deals electric damage to all denizens in
           your location."
ability:  "SHIN THUNDERSTORM -- AB 314, Works on/against: Room, 4.00s of EQUILIBRIUM,
           30 Shin energy. Already a room ability; the boon is what makes it hit DENIZENS."
rides:    "EQUILIBRIUM, so it is prefixed ALONGSIDE the balance swing and costs no attack.
           Contrast the Runewarden Thunderclap bisect (4s BALANCE), which REPLACES the
           swing. Same crowd-AoE idea, wired oppositely because the resource differs --
           check the resource type first for any new AoE."
gate:     "3+ denizens (ataxiaBasher.thunderstormAt), higher than the 2+ used for the
           balance-spending crowd swings, because the binding resource is SHIN not balance:
           30 per cast from a pool infuse and SHIN AUGMENT also draw on
           (ataxiaBasher.thunderstormReserve keeps a buffer)."
cooldown: "Stamped at the first try and sent again for up to 3 s until it ran (pieceDue, v4.7.809), RE-STAMPED from the confirmed strike line (trigger
           highlighting/036 -> ataxiaBasher_bmThunderstormConfirm)."
fire_lines: |
  cast:   "Wind swells about your form as you build a tremendous galvanic charge..."
  strike: "A clap of thunder presages the unleashed storm, forks of brilliant lightning..."
  Highlighted cast=dark_sea_green (intent), strike=chartreuse bold (damage landing).
  NEAR-MISS: the Thunderclap bisect line also says "a clap of thunder" -- that one is
  "...heralding your strike." anchored on "Lightning follows the path of". Non-overlapping.
caveat:   "Shares the equilibrium slot with the Bladed Reflexes SHIN AUGMENT; on a round
           where both fire the storm queues behind it and can be wiped, self-healing inside
           the 4s window."
not_modelled: "'jangle the nerves' is presumably epilepsy on the denizens -- BR_AFFS has no
           epilepsy entry and the apply line is uncaptured."
```

## Metadata
- **Type**: Base Class
- **Combat Style**: Limb | Bleed | Affliction
- **Difficulty**: Hard
- **Lock Affliction**: Weariness (blocks Fitness passive cure)

## Skills
```
TwoArts: Stance-based combat with paired blades
Striking: Precise strikes with affliction delivery (pommelstrike)
Shindo: The Way - mental discipline, Shin resource, and special abilities
```

## Stances
```yaml
# Stances ordered by acquisition in TwoArts
doya:
  speed: "Slow"
  damage: "Highest (10% more than Arash)"
  accuracy: "Best"
  limb_damage: "Increased"
  defense: "Normal"
  notes: "Slow but accurate with high limb damage"

thyr:
  speed: "Fastest"
  damage: "Lowest"
  accuracy: "High"
  limb_damage: "Reduced"
  defense: "Normal"
  priority: "Primary 1v1 stance - speed and precision"

mir:
  speed: "Slowest"
  damage: "Just under unstanced"
  accuracy: "Normal"
  limb_damage: "Normal"
  defense: "Greatly increased"
  priority: "Defensive stance when targeted in groups"

arash:
  speed: "Medium (slower than Thyr, faster than Sanya)"
  damage: "Tremendous (+second highest)"
  accuracy: "Lowest"
  limb_damage: "Highest per hit"
  defense: "20% MORE damage taken"
  priority: "Burst damage when safe, group combat opener"
  warning: "Only use when you can survive shortly after"

sanya:
  speed: "Medium"
  damage: "Normal"
  accuracy: "Normal"
  limb_damage: "Normal"
  defense: "Normal"
  shin_gain: "12 per strike (vs normal 8)"
  priority: "Well-rounded, increased Shin generation"

# Priority Order
1v1_priority: [thyr, sanya, mir, arash, doya]
group_priority: [arash, thyr, mir, sanya, doya]
```

## Core Combat Mechanics
```yaml
primary_kill: "BrokenStar"
brokenstar_requirement: "700+ bleeding on target"

impaleslash:
  description: "Critical ability - makes clotting use more mana"
  importance: "Must stick this before any bleed strategy works"
  how_to_stick:
    - "Paralysis/prone/web removes dex-based dodging -> impale guaranteed"
    - "Pommelstrike/strike knees after they hit you, impale before they stand"
    - "Paralysis stacking (3x with lvl3 band, 4x with lvl0 band) beats herb balance"
    - "After they shield: raze/strike knees, get balance before them, impale"

shin_resource:
  generation: "8 per strike normally, 12 in Sanya stance"
  usage: "Powers special Shindo abilities"

parry_bypass:
  ability: "Airfist"
  effect: "100% parry bypass against all forms of parrying"
  usage: "Critical for breaking legs against smart opponents"
  cost: "20 shin (+ 5 for infuse = 25 total)"
  cooldown: "NONE - only shin requirement"
```

## Kill routes (all) (wave B2, 2026-12-17)

R7 of `docs/plans/all-classes-adaptive.md`: every route that ends in a certain kill, with its kill condition. The game will
change this class: announce 5863 (`kb/raw/announcements/announce_5863_2026-12-01.txt`, 2026-12-01): "We are going to be
reworking some mechanics of the class in December"; classleads #117, #149 and #267 wait on it (the finding
`blademaster-rework-is-coming`). `tools/class_fresh.py blademaster` said FRESH on 2026-12-17: the rework is not live yet.

| Route | Kill condition | Pieces and who gives them | Counters | Source | Status |
|---|---|---|---|---|---|
| BROKENSTAR (bleed) | bleeding 700 or more (DISCERN), the blade withdrawn or the target off it: BROKENSTAR (3.00 s BASE) | legs prepped, the double break with KNEES (prone), IMPALE (2.40 s), IMPALESLASH (2.00 s), BLADETWIST (1.00 s) to 700 | CLOT, writhing free, restoration on the legs (slickness blocks the salve), the stand; classlead #149 (coming: "make unartefacted consistently viable") changes the speed | records 256, 239, 254, 248; the route text below | **built**: `bmbs` (upper body first), and the finisher of `sr` (below) |
| truelock, then BROKENSTAR | the truelock held (paralysis, asthma, slickness, anorexia, impatience; weariness against FITNESS), then the bleed route while the target cannot salve, smoke, eat or focus | every piece by a strike (NECK, THROAT, UNDERARM, STOMACH; SHOULDER for weariness) on POMMELSTRIKE (1.50 s BASE); impatience only by CHEST's hypochondria, about 9.3 s later | a lobelia eat ends the hypochondria (classlead #12); FITNESS cures asthma until weariness holds; the tree until paralysis holds | records 243, 259-282; `kb/mechanics/foundations.md` "Timed effects" | **built for the group**: `sr` gives the engine's piece, then the finisher (wave B2, below). **Solo: not built** (`bmgroup` has a fixed pommelstrike order and no key; the reason is under "Solo", below) |
| damage (mangle) | the target's health to 0: not a certain kill | the double break, then legslash right to 200% (two restorations to heal), ice and sternum | healing, parry (AIRFIST bypasses), restoration | the route text below | **built**: `bmd`, `bmdq`; the damage round of `sr`. Not a kill route by R7 (no certain kill) |
| retardation or aeon bleed | prone or paralysed target, IMPALE, SHEATHE, about three BLADETWISTs to 700, BROKENSTAR | as the bleed route | escape from the slowed room | the route text below (no record, no log of ours) | **not built**: no code reads the target's retardation for this |
| DEATHSTRIKE | none that a text or log names: the game gives only its syntax and 2.00 s of balance (AB, 2026-12-24; no HELP file). It is a channel of three stages, about 10 s: ready, 5.0 s later a blow to the chest, 4 to 5 s after that the kill at any health ("Deathstrike, stage by stage" below) | nothing to prepare; the target must stay with us for 10 s | leaving or killing us (INFERRED: the channel ended 5.0 s after its target was dead) | record 283; ANOTHER PLAYER's win (`kb/raw/logs/2026-11-01_unknown_blademaster-vs-monk_win_KtdftABt.txt`), our fight log 2026-11-11_102750 | **not built**: which hits or afflictions stop it is not known |
| darkshade (universal) | darkshade held about 60 s outdoors by day, 22 s with a lightwall (ANOTHER PLAYER, `kb/afflictions/locks.md`) | the key: NO ability of ours gives darkshade (`kb/classes/venom-gaps.md`: "only by the weapon venom"); the ginseng buffer we DO give: addiction (KIDNEYS), and nausea and lethargy from the hypochondria chain | ginseng or ferrum, indoors, night (live check 296) | `kb/afflictions/locks.md`, "Universal kill routes" | **not built**: the engine offers a route only with the key (`handaxe = false`; whether a Blademaster throws a handaxe is live check 297) |
| voyria (universal) | voyria with the sip blocked | a gap (weapon venom) | SIP IMMUNITY | `kb/afflictions/locks.md` | **not built**: no sip blocker is known |

**The venom gaps (R4), checked 2026-12-17.** `kb/classes/venom-gaps.md` listed asthma, anorexia and slickness as gaps
closed by kalmia, slike and gecko. They are not gaps: THROAT, STOMACH and UNDERARM give them (records 280, 281, 282, whose
texts say "unable to breathe", "unwilling to eat", "profuse degree of perspiration"; our own strike lines record them,
triggers `striking/003`-`005`). The generator now holds them (`tools/kb_venom_gaps.py` RECORD_GIVES). The Blademaster
envenoms nothing of its own. Impatience stays on the page as a gap (no venom gives it, and no record names it), but the
class gives it itself through hypochondria, slowly; in a group an ally's impatience is faster.

**Solo (R5, not built in wave B2).** The adaptive solo round (pick the route whose condition is closest) needs a Blademaster
simulator first: limb damage per hit, restoration, parry and the bleed curve. One fight of ours as a Blademaster is there
to fit it to (the 2026-08-19 death to a Sentinel, `kb/raw/logs/2026-08-19_leviticus_blademaster-vs-sentinel_loss_Sentinel.txt`),
and two of another player's (`kb/raw/logs/2026-11-01_unknown_blademaster-vs-monk_win_KtdftABt.txt`; the earthlord's side of
`kb/raw/logs/2026-11-01_unknown_earthlord-vs-blademaster_loss_OwkA-G99.txt`). With the class rework announced for December,
the decision of wave B2 is to build the group round now (it sits on the engine and on records) and the solo model after the
rework is live. The first step then: port `bmd`, `bmbs` and `bmgroup` into a Blademaster simulator folder beside
`tools/sim/apostate/`, built the same way.

## Kill Routes

### Primary Kill: BrokenStar (Bleed Kill)
```yaml
type: bleed
summary: Stack 700+ bleeding via impale/bladetwist, then BrokenStar

prerequisites:
  - Must stick Impaleslash first (makes clotting cost more mana)
  - Target needs 700+ bleeding minimum

basic_method_two_legs:
  description: "Easiest method, less effective vs experienced fighters"
  steps:
    1: "Prep both legs with legslash (alternate left/right)"
    2: "Legslash/strike knees to break BOTH legs simultaneously"
    3: "IMPALE (they can't dodge while prone)"
    4: "BLADETWIST x4 (time permits before writhe)"
    5: "They writhe - you get balance for BROKENSTAR before they stand"
  bleeding: "~700-800 from 4 twists"
  notes: "Breaking limbs simultaneously is CRITICAL vs experienced players"

two_legs_torso:
  description: "Burst bleeding method"
  steps:
    1: "Prep both legs for break"
    2: "Prep torso with centreslash or compassslash"
    3: "Break TORSO first"
    4: "Break LEGS immediately after (prone)"
    5: "IMPALE + IMPALESLASH on balance"
    6: "BLADETWIST x2"
    7: "They writhe - re-impale or BROKENSTAR based on bleeding"
  notes: |
    Broken torso increases bladetwist bleeding.
    This burst usually outstrips clotting.

head_torso_two_legs:
  description: "Salve balance manipulation (BMBS dispatch)"
  command: "bmbs / bmdispatchbs"
  phases:
    1_upper_prep: "Centreslash up/down to get torso+head to 90%+"
    2_leg_prep: "Legslash alternating to get both legs to 90%+"
    3_upper_break: "Centreslash up/down to break torso+head (100%+)"
    4_leg_break: "Legslash + KNEES to break legs and prone"
    5_impale: "Impale the prone target"
    6_impaleslash: "Slash arteries for bleeding"
    7_bladetwist: "Twist until 700+ bleeding (discern on 3rd)"
    8_withdraw: "Withdraw blade (or skip if writhed free)"
    9_brokenstar: "Execute instant kill"

  centreslash_direction:
    up: "Torso = primary (18.1%), Head = secondary (12.1%)"
    down: "Head = primary (18.1%), Torso = secondary (12.1%)"
    auto_selection: "System hits LOWER limb as primary (like getFocusLeg for legs)"
    reason: "Balances damage so both prep/break at same time"

  advantage: |
    - Broken torso increases bladetwist bleeding
    - Forces enemy to choose between healing head or torso
    - Ensures no salve balance to heal torso before leg break

  notes: |
    - Centreslash applies strikes (hamstring/paralysis during prep, clumsiness during break)
    - If target writhes free but is still prone: FREE RE-IMPALE
    - If target writhes free and stands with 700+ bleed: BROKENSTAR immediately

six_limb:
  description: "Hardest to execute, provides lock option"
  steps:
    1: "Prep both legs, head, torso, both arms"
    2: "Break HEAD + TORSO"
    3: "Break ARMS"
    4: "Break LEGS"
    5: "With broken arms, can go for LOCK or BROKENSTAR"
  timing_options:
    - "Fast: Break legs immediately after arms (they apply to legs after head)"
    - "Slow: Force them to apply to arms first, get extra bladetwist time"
  notes: "Enemies have many escape options - use arm breaks as decoys"
```

### Alternative Kill: Damage (Arash Burst)
```yaml
type: damage
summary: Use Arash stance for tremendous damage output

steps:
  1: "Prep both legs for break (any stance)"
  2: "LEAVE ROOM - switch to ARASH stance"
  3: "Return - enemy doesn't know you switched"
  4: "FLAMEFIST (negates rebounding, allows attack strings)"
  5: "Break legs"
  6: "Continue LEGSLASH RIGHT (curing is left>right)"
  7: "Mangle RIGHT leg (requires 2 restoration to cure)"
  8: "Keep them prone longer, deal massive damage"

ice_infuse:
  afflictions: [shivering, frozen, disrupt]
  benefits:
    - "Changes damage type to ice (less mitigated)"
    - "Bonus damage on frozen target"
    - "Throws off salve timing (they may apply caloric)"

fire_infuse:
  affliction: ablaze
  effect: "Small damage increase on each hit after ablaze"
  notes: "Inferior to ice"

engage:
  usage: "After multislash - if they survive and try to run, engage hits them"
```

### Alternative Kill: Affliction Lock
```yaml
type: affliction
summary: Use limb breaks to create affliction stacking window

method_arms_legs:
  steps:
    1: "Prep both legs"
    2: "Prep both arms"
    3: "Break LEGS first"
    4: "Break ARMS so they cure legs and stand before applying to arms"
    5: "9-10 SECONDS of unhindered affliction time"
    6: "Stack with POMMELSTRIKE (fastest affliction method)"

affliction_targets:   # the Striking records 259-282 (kb/raw/abadmin/striking_*); our strike lines: triggers striking/003-014
  chest: "hypochondria, NOT impatience: hypochondria gives impatience about 9.3 s later (corrected wave B2, 2026-12-17)"
  shoulder: weariness
  stomach: anorexia
  underarm: slickness
  throat: asthma
  neck: paralysis
  knees: "prone; a mounted target is pulled from the mount instead (STRIKE FEET is removed, user 2026-11-04)"

lock_strategy: |
  Hypochondria is the ONLY way Blademaster gives impatience: every 3.1 s it gives the first of nausea, lethargy,
  impatience the target lacks, so impatience comes about 9.3 s after it (kb/mechanics/foundations.md, "Timed effects",
  MEASURED in three Serpent logs). Since classlead #12 hypochondria is a LOBELIA cure, so a lobelia eat ends the chain;
  the finding blademaster-hypochondria-cover-is-lobelia (kb/classleads/findings.md) proposes GROIN (recklessness,
  also lobelia) beside it. Not built.
  "Break arms with Addiction affliction to eat away precaching": UNCONFIRMED, no log shows it, and classlead #348
  (a player) says addiction left the afflictions hypochondria gives.

paralysis_stacking:
  description: "Beat herb balance with repeated pommelstrikes"
  lvl0_band: "Every 4th pommelstrike beats herb balance"
  lvl3_band: "Every 3rd pommelstrike beats herb balance"
  example: "neck, neck, neck, throat -> asthma follows paralysis cure"
```

### Retardation/Aeon Strategy
```yaml
type: special
summary: Exploit slowed curing in ret/aeon

steps:
  1: "PRONE or PARALYZE target"
  2: "IMPALE"
  3: "SHEATHE BLADE (critical! attacks don't work without sheathed blade)"
  4: "BLADETWIST until ~700 bleeding (usually only 3 twists needed)"
  5: "BROKENSTAR"

notes: |
  Ret/aeon removes ability to clot effectively.
  Sheathing blade after impale is PARAMOUNT - takes balance.
  Use Striking abilities to keep paralysis and push hypochondria lock.

thunderstorm:
  skill: Shindo
  effect: "Gives hamstring to everyone in room"
  usage: "Prevents leaping out of retardation"
```

## Offensive Abilities
```yaml
# TwoArts - Slashes
legslash:
  skill: TwoArts
  balance: bal
  effect: "Slash targeting leg"
  syntax: "LEGSLASH <target> LEFT/RIGHT"
  notes: "Alternate sides to prep, break both simultaneously"

centreslash:
  skill: TwoArts
  balance: bal
  effect: "Slash targeting torso"
  syntax: "CENTRESLASH <target>"

compassslash:
  skill: TwoArts
  balance: bal
  effect: "Alternative torso slash"
  syntax: "COMPASSSLASH <target>"

multislash:
  skill: TwoArts
  balance: bal
  effect: "Multiple rapid slashes"
  syntax: "MULTISLASH <target>"

# TwoArts - Impale
impale:
  skill: TwoArts
  balance: bal
  effect: "Impale target (prevents writhe for a balance)"
  syntax: "IMPALE <target>"
  notes: "Guaranteed balance of action before they writhe"

impaleslash:
  skill: TwoArts
  balance: bal
  effect: "Slash while impaled, makes clotting cost more mana"
  syntax: "IMPALESLASH <target>"
  notes: "CRITICAL - must stick this for bleed strategies"

bladetwist:
  skill: TwoArts
  balance: bal
  effect: "Twist impaled blade, causes heavy bleeding"
  syntax: "BLADETWIST <target>"
  notes: "~175-200 bleeding per twist, more with broken torso"

brokenstar:
  skill: TwoArts
  balance: bal
  effect: "Instant kill at 700+ bleeding"
  syntax: "BROKENSTAR <target>"
  requirement: "700+ bleeding minimum"

# TwoArts - Infuse
flamefist:
  skill: TwoArts
  balance: bal
  effect: "Negates rebounding, allows attack strings"
  syntax: "FLAMEFIST <target>"

# Striking
pommelstrike:
  skill: Striking
  balance: bal
  effect: "Fast affliction delivery"
  syntax: "POMMELSTRIKE <target> <location>"
  locations:
    chest: impatience
    shoulder: weariness
    stomach: anorexia
    underarm: slickness
    throat: asthma
    neck: paralysis
    knees: "prone; a mounted target is pulled from the mount instead"
  feet_removed: "The game removed STRIKE FEET, and KNEES does its job (user, 2026-11-04;
    kb/changes/2026-11-04_strike-feet-removed.md). What KNEES prints on a mounted target is uncaptured (kb/CONFLICTS.md #59)"
  broken_head: "Since 2026-10-23 (Striking 270): on a target with a BROKEN head, STRIKE EYES also gives
    hallucinations and STRIKE TEMPLE also gives dizziness. `striking/008` (temple) adds the dizziness since
    v4.7.451, `striking/009` (eyes) the hallucinations since v4.7.687, each only with a damaged or mangled head.
    What EYES gives on a whole head is not captured (docs/live-checks.md, 151), so nothing is recorded for it"

airfist:
  skill: Striking
  balance: bal
  effect: "100% parry bypass: the airfisted affliction, 15 s (AFFLICTION SHOW airfisted, 2026-12-16: \"A windy gale prevents parrying.\", SOURCE; the 2026-10 text said it only hindered parrying)"
  syntax: "AIRFIST <target>"
  cost: "20 shin (+ 5 for infuse = 25 total)"
  cooldown: "NONE"
  notes: "Critical for breaking limbs vs smart opponents. No cooldown, only shin requirement!"

# Shindo
thunderstorm:
  skill: Shindo
  balance: eq
  effect: "Hamstring to everyone in room"
  syntax: "THUNDERSTORM"
  notes: "Prevents leaping out of retardation"
```

## Defensive Abilities
```yaml
fitness:
  skill: Striking
  effect: "Passively cures asthma"
  cures: [asthma]
  blocked_by: [weariness]

mir_stance:
  skill: TwoArts
  effect: "Greatly increased defense"
  notes: "Switch to this when targeted in groups"

dodge:
  skill: TwoArts
  effect: "Dexterity-based dodging"
  removed_by: [paralysis, prone, web]

mindnet:
  effect: "Prints <Name> has entered/left the area for each player who crosses the net"
  notes: "Called to the party for non-citizens in any area (v4.7.472, kb/mechanics/mindnet.md); `raid mindnet` switches the call off"
```

## Passive Cures
```yaml
fitness:
  cures: [asthma]
  blocked_by: [weariness]
  trigger: "Passive, automatic on asthma gain"
```

## Limb Strategy
```yaml
enabled: true
primary_targets: [left_leg, right_leg, torso]
break_requirements:
  legs: "Prep both, break simultaneously"
  torso: "Break for increased bladetwist bleeding"
  arms: "Break for affliction window or extra twist time"

leg_curing_order: "LEFT leg cured before RIGHT"
strategy: |
  Prep both legs by alternating legslash left/right.
  Must break BOTH legs at once vs experienced players.
  Use Airfist for 100% parry bypass.
  Continuing to legslash RIGHT after break mangles it (2 restos to cure).
```

## Bashing (PvE)
```yaml
attack_command: "SLASH <target>" or stance-appropriate attacks
attack_skill: TwoArts
# Basher melee (ataxiaBasher_blademasterBashing, basher/002): "infuse lightning" once for each draw, then
# "drawslash <t> sternum" (v4.7.857). From v4.7.273 to v4.7.856 the element stood in the attack ("drawslash <t> infuselightning
# sternum", announcement #174), and the game's queue dropped it: see "The charge of the blade" under Shin Mechanics.
# LIGHTNING-first since v4.7.269 (BM_INFUSE_ORDER, user-directed), the element of a held Mastery boon before it (v4.7.857); it was fire only so
# that introducing ataxiaBasher_bmInfuse behaved identically to the hardcoded `infuse fire` it
# replaced, while the class's own PvP offense (blademaster/003_BrokenStar) had always used lightning.
# IN THE TOWER the infuse is SKIPPED below ataxiaBasher.bmInfuseAt (90) shin -- see the shin budget
# (razes first on a shielded mob). Mnemosyne "White Heaven's Shattered Star" boon buffs multislash
# (+3 strikes = 6 total); while bmShatteredStar is set the basher swaps the verb to
# "multislash <t>" with the infusion as a command before it (v4.7.855: ABADMIN 251, "MULTISLASH <target>", "not permit an
# accompanying strike"), and to DRAWSLASH for the hit of a pull (2.50 s against 4.50 s BASE before the step out). Flag set on boon claim / the BOONS-list row (trigger mnemosyne/012),
# cleared on Mnemosyne run start + confirmed run-end -- mirrors the Bard Warmarch boon (bardWarmarch).
# Shindo AUGMENT (AB verified 2026-07-24): "SHIN AUGMENT <ALL|amount>", resource Shin energy --
# channels shin into augmented reflexes (deflect limb blows even when prone; conjunction with
# parry). Lines: start "You focus inward, drawing upon your reserves of shin energy.", busy
# "You are already beginning the process of augmenting your body with shin energy.", complete
# "You channel your accumulated shin energy into enhancing your defensive bladework." Tracked
# as the `bodyaugment` defence (deffing keep-map, with the other Shindo defs blur/disperse/
# durability). Mnemosyne "Bladed Reflexes" boon = 20% reduced damage while augmented: with
# bmBladedReflexes set (claim alias / BOONS row trigger mnemosyne/019, reset each run) the
# basher prepends "shin augment <n>" (n = ataxiaBasher.bmAugmentAmount, default 20 since
# v4.7.269) whenever shin >= n, bodyaugment is down, the 7s attempt-hold
# (ataxiaTemp.bmAugmentAttempted) has cleared and the cooldown is over.
#
# ALL FIVE LINES OF THE CYCLE (captured 2026-08-12, triggers highlighting/050-054):
#   "You focus inward, drawing upon your reserves of shin energy."                  channel begins
#   "You are already beginning the process of augmenting your body with shin energy." REFUSED, busy
#   "You channel your accumulated shin energy into enhancing your defensive bladework." cover STARTS
#   "The shin energy enhancing your body dissipates."                                cover ENDS
#   "You may augment yourself with shin energy once again."                          cooldown OVER
# THE GMCP POLL IS A RESTRICTED BACKSTOP, NOT A SECOND OPINION (v4.7.280). `ataxia.defences.
# bodyaugment` is read once per assembled round, but it may only CLOSE a cycle it has itself seen
# OPEN. Without that, the cover-starts line opened the cycle and the very next round -- GMCP not yet
# caught up -- "ended" the augment 1.2s in, writing a junk (spend -> 1.2s) sample and a 1.2s cooldown
# over the real one. `bodyaugment` is a real key, but the place we have actually watched it work is
# Depthswalker's `intone mainaas`; whether the Shindo augment sets it at all is unconfirmed, and
# after this change it does not matter -- if GMCP never reports it, the poll never closes a cycle and
# line 053 does the whole job.
#
# ANY `bash shinprobe` SAMPLE COLLECTED ON v4.7.270-279 IS JUNK -- every augment in that window
# recorded a short phantom duration. `bash shinprobe clear` before trusting the curve.
#
# A sixth line exists and is NOT wired: "Regardless of your skill, augmenting yourself with shin
# energy so soon would be fatal." -- the COOLDOWN refusal, distinct from the busy one above.
#
# USER-STATED MECHANICS (2026-08-12): duration SCALES with the spend, ~10s to ~1.5min, and is
# explicitly NOT one shin per second; 4 seconds to activate in all cases; on ending it goes on
# cooldown EQUAL TO THE DURATION it was up for. Therefore uptime can never exceed 50%, and the 4s
# activation is a fixed tax a short augment pays proportionally more of.
#
# FOUR MEASUREMENTS, AND THEY DO NOT ALL AGREE -- which is why `bash shinprobe` exists:
#   2026-07-26 (Pinnacle, ~3k HP/s incoming): 1-shin augment DISSIPATED ~12ms later, twice;
#              3-shin augment lasted ~2.0s; re-up refused, recovery line ~6s later.
#   2026-08-12 (adjacent prompt timestamps): dissipate 10:25:09.886 -> ready 10:25:12.886 =
#              cooldown 3.0s EXACTLY; focus 10:25:15.257 -> cover 10:25:18.916 = activation 3.66s,
#              which corroborates the stated 4s.
# The activation is settled. The duration is not: a 3-shin augment lasting 2.0s cannot be squared
# with a floor of ~10s. The ABLATIVE hypothesis remains the only reading that fits both -- augment
# absorbs a POOL proportional to the shin spent and ends early when the pool is consumed, so ~10s
# is its unspent lifetime and 12ms is what 1 shin buys under boss-tier fire. It is now TESTABLE
# rather than idle: the probe brackets each duration between the cover-starts and dissipates lines,
# so a WIDE spread at one spend is evidence for ablative and a tight cluster is evidence against.
# Cooldown-equals-duration is also unconfirmed (2.0s up vs ~6s down contradicts it; 3.0s down is
# consistent with a 3s duration) -- which is exactly why the ready LINE is now the authority and
# the derived wait is only a backstop for a missed line.
# Battlerage kit (commands/costs verified vs basher/001 ataxiaBasher_blademasterBattlerage
# and _groups.yaml get_Battlerage Blademaster config). Blademaster OWNS its battlerage:
# it is EXCLUDED from the shared culling check and spends rage by priority so it never idles.
battlerage_abilities:
  - leapstrike:  { command: "LEAPSTRIKE <t>",   rage: 14, cooldown: "16s", role: "cheap damage filler / execute (yaml small)" }
  - shatter:     { command: "SHIN SHATTER <t>",  rage: 17, cooldown: "~global", role: "shield breaker (yaml raze)" }
  - nerveslash:  { command: "NSL <t>",           rage: 22, cooldown: "31s", role: "afflicts Weakness (yaml specialafflict)" }
  - headstrike:  { command: "STRIKE <t> HEAD",   rage: 25, cooldown: "23s", role: "CONDITIONAL bonus damage vs reckless/feared (yaml specialuse)" }
  - daze:        { command: "SHIN DAZE <t>",     rage: 26, cooldown: "33s", role: "afflicts Stun - key mitigation (yaml special)" }
  - spinslash:   { command: "SPINSLASH <t>",     rage: 36, cooldown: "23s", role: "big single-target dump (yaml large)" }
  - reap:        { command: "REAP <t>",          rage: 36, role: "Culling Blade AoE finisher (owned by this rotation, not the shared check)" }
  - provoke:     { command: "PROVOKE <t>",       rage: 32, cooldown: "20s", role: "level-100 taunt (inverse of charm); NOT wired into the basher rotation" }
priority: |
  In Mnemosyne (no-flee): Culling -> Daze/Stun -> Headstrike/Spinslash -> Nerveslash/Weakness -> Leapstrike.
  Outside Mnemosyne: damage-forward, spending surplus rage down the list so it never idles.
  Respects the global ~1s battlerage cooldown (ataxiaTemp.brGlobalReadyAt).
see_also: |
  PvE battlerage usage and the denizen-affliction rotation are documented in
  .claude/projects/basher/battlerage-pve.md and .claude/projects/basher/denizen-lines-catalog.md.
```

### Deathstrike, stage by stage (2026-12-24, from two logs)

| Time | The Blademaster sees | The victim sees |
|---|---|---|
| 0 s | "Gathering your energy as you ready yourself for a deadly assault, you size up your Human opponent." (1.8 s of balance, ANOTHER PLAYER) | "Fists clenched, <name> focuses on you with a deadly look in <his> eyes." |
| 5.0 s | "Leaping forwards with lightning speed, you strike <target> in the chest with a single, precise blow." | "Leaping forwards with lightning speed, <name> strikes you in the chest with a single, powerful blow. ... your heartbeat begins to fluctuate erratically" |
| 9 to 10 s | "Completing your fatal assault, you thrust at a vulnerable point of <target>'s jugular ..." and the target is dead | not captured |
| stopped | not captured | "<name> returns to a relaxed position, ceasing <his> attack." |

- OURS, fight log 2026-11-11_102750: ready 10:27:51.604, blow :56.594 (4.99 s); ready :59.558, blow 10:28:04.558 (5.00 s); ready :05.313, we died to another player
  at :07.574, and the "ceasing" line came at :10.318, 5.0 s after the ready line. The first two never reached the third stage. Why is not in the log: the
  Blademaster began again 3.0 s and 0.8 s after the blow.
- ANOTHER PLAYER, the win over a Monk: ready 22:50:34, blow :39, kill after the prompt of :43. His target attacked him all the time.
- So the victim has two warnings and about 10 s. Our triggers warn at both (`leviticus/652`, `669`, `670`), and nothing of ours acts on them.
- The classlead #348 asked for a shorter channel for each damaged arm; it was rejected (it points to announce 5863, the rework).

## Fighting Against This Class
```yaml
priority_cures:
  - weariness: "Restores your Fitness"
  - broken_legs: "Prevent impale setup"
  - broken_torso: "Reduces bladetwist bleeding"
  - bleeding: "CLOT to stay below 700"
  - hypochondria: "Only way they give impatience (about 9.3 s later; a lobelia cure since classlead #12)"
  - paralysis: "Enables their impale"

dangerous_abilities:
  - brokenstar: "Instant kill at 700+ bleeding"
  - deathstrike: "Kill after a channel of about 10 s; the warnings are 'Fists clenched' and, 5 s later, the blow to the chest"
  - impaleslash: "Makes clotting expensive"
  - bladetwist: "~175-200 bleeding per twist"
  - airfist: "100% parry bypass"
  - simultaneous_breaks: "Both legs at once"
  - arash_stance: "Massive damage burst"

avoid:
  - "Reaching 700+ bleeding"
  - "Being prone without clotting"
  - "Static parrying (they use Airfist)"
  - "Letting both legs get prepped"
  - "Fighting in Arash without pressure"
  - "Staying in retardation"

clotting_strategy: |
  Clot aggressively - MUST stay below 700 bleeding.
  Impaleslash makes clotting cost more mana - watch mana.
  After they impaleslash, clotting is less effective.

parry_strategy: |
  Parry legs to slow prep.
  They WILL use Airfist for 100% bypass.
  Track which legs are prepped.

recommended_strategy: |
  Clot aggressively - 700 bleeding = death.
  Don't let both legs get prepped simultaneously.
  Apply weariness to block their Fitness.
  Watch for stance switches (Arash = incoming burst).
  If impaled, they get guaranteed balance - prepare to clot.
  In ret/aeon, they only need ~3 twists - escape immediately.
  Broken torso increases twist bleeding - prioritize resto.
```

## Implementation Notes
```
Triggers to watch for:
- "legslashes your *" - leg being prepped
- "Your * is damaged/broken/mangled" - track limb state
- "impales you" - incoming impaleslash/twist
- "twists the blade" - heavy bleeding incoming
- "stance shifts to *" - stance change (Arash = danger)
- "BrokenStar" - instant kill attempt
- "Airfist" - parry being bypassed
- "Flamefist" - rebounding negated
- Bleeding amount messages

GMCP considerations:
- Track gmcp.Char.Vitals for limb percentages
- CRITICAL: Track bleeding amount (700 = death)
- Parse stance change messages

Edge cases:
- Airfist gives 100% parry bypass
- Both legs must break simultaneously vs good players
- Leg curing order is LEFT then RIGHT
- Mangled right leg needs 2 restoration applies
- Impaleslash makes clotting cost more mana
- Broken torso increases bladetwist bleeding
- In ret/aeon, only ~3 twists needed (can't clot effectively)
- Sheathing blade after impale takes balance (in ret)
- Thunderstorm prevents leaping out of ret
- Arash stance = 20% more damage TAKEN by them

Stance Damage Order (highest to lowest):
Doya > Arash > Sanya > Mir > Thyr

Stance Speed Order (fastest to slowest):
Thyr > Arash > Sanya > Mir > Doya

Band Levels affect paralysis stacking:
- lvl3 band: Every 3rd pommelstrike beats herb balance
- lvl0 band: Every 4th pommelstrike beats herb balance
```

---

## Ice Dispatch System (005_CC_BM_Ice.lua)

### Overview
A double-prep dispatch system focused on breaking BOTH legs simultaneously, then switching to ice damage phase for the kill.

### Kill Route
```
Lightning prep → double-break both legs → Ice damage (mangle) phase
```

### Key Mechanics
1. **DOUBLE-PREP** - Alternate legs to keep both roughly equal until 90%+
2. **INFUSE LIGHTNING** - During prep phase (lightning gives clumsiness automatically)
3. **AIRFIST** - When target parries our leg (requires 25 shin: 20 + 5 for infuse, NO cooldown)
4. **HAMSTRING** - Always keep up to prevent fleeing (the game's 10 s; OURS 15 s with the ethereal lightning eagle feather, `enhanced_shin`, which we own: docs/artefacts-reference.md:378 says +5 s, the game's power record states no size (`kb/raw/artefacts/enhanced_shin.txt`), and the user accepted the +5 s on 2026-11-14. Since v4.7.501 our own strike line gives `ataxia_ourHamstringSeconds()` (`017_Affliction_Management.lua`) to the target clock and to `blademaster.onHamstringApplied`; another Blademaster's hamstring keeps 10 s, because their artefacts are not known)
5. **KNEES** - When ANY leg is about to break (will hit 100% on next hit), prone on same hit as break
6. **PARRY BYPASS** - AIRFIST is the only parry bypass (needs 25 shin); no centreslash-up fallback exists
7. **INFUSE ICE + STERNUM** - After ANY leg broken, switch to ice for damage
8. **MANGLE STRATEGY** - While PRONE, legslash RIGHT leg to 200% (mangle), then LEFT (curing applies left first)
9. **COMPASSSLASH** - Used to balance legs ONLY during prep (no broken legs)
10. **MOUNT-AWARE DISMOUNT** - When target is mounted + hamstrung + final prep hit, use KNEES to dismount BEFORE double-break

**Key Insights**:
- Breaking BOTH legs simultaneously is critical vs experienced players
- After double-break, stay in ICE phase even if one leg heals
- MANGLE (level 3 break) requires 2 restoration applications to heal = huge advantage
- Mangle order is fixed RIGHT-first to 200%, then LEFT (curing applies to left leg first)
- **MOUNTED TARGETS**: KNEES on mounted target DISMOUNTS but doesn't PRONE. Must dismount first, then double-break for prone.

### Commands
```yaml
# Strategy 1: Double-Prep (Legs Only)
bmd: Main dispatch attack - legs only (blademaster.dispatch.runDoublePrep())
bmstatus: Display status panel (blademaster.dispatch.statusDoublePrep())

# Strategy 2: Quad-Prep (Arms + Legs)
bmdq: Quad-prep dispatch - arms + legs (blademaster.dispatch.runQuadPrep())
bmstatusq: Display quad-prep status (blademaster.dispatch.statusQuadPrep())

# Strategy 3: Brokenstar (Upper + Legs + Kill)
bmbs: Brokenstar dispatch - upper + legs + impale route (blademaster.dispatch.runBrokenstar())

# Strategy 4: Group (Pommelstrike Lock)
bmgroup: Pommelstrike affliction-lock dispatch (blademaster.dispatch.runGroup()); no key runs it

# Strategy 5: Group (the `sr` key; 2026-12-08, the truelock first since wave B2, 2026-12-17)
sr / bmsr(): the finisher, then pommelstrike with the engine's lock strike, then legs, knees, impale, brokenstar
  (blademaster.dispatch.runGroupDamage(), mode "groupdmg")

# Reset
bmreset: Full state reset - mode->double, flamefist, prone timer, brokenstar state (blademaster.fullReset())
```

Each mode also exposes an equivalent global-function wrapper alias: `bmdispatch` (double),
`bmdispatchquad` (quad), `bmdispatchbs` (brokenstar) - thin wrappers that set the mode and call
`blademaster.run()`, same as `bmd`/`bmdq`/`bmbs`.

### Strategy 2: Quad-Prep (Arms + Legs) phase notes
6-phase `getPhaseQuadPrep()`: arm_prep -> leg_prep -> flamefist -> arm_break -> leg_break -> mangle.
- **FLAMEFIST gate**: arm_break is only entered after FLAMEFIST ran (`state.flamefistDone`, set by `ataxiaRoundMark`, ataxia/015, since v4.7.810; not at the build).
  When all 4 limbs are prepped and flamefist is not yet done, the phase is `flamefist` (send flamefist,
  raze if shielded) before any break.
- **Always RIGHT**: both `leg_break` and `mangle` always `legslash right` - curing applies to the left
  leg first, so the right stays broken longer. Mangle also adds STERNUM.
- Like double-prep, `mangle` is entered on PRONE alone.

### Strategy 5: Group (`sr`): truelock first (wave B2, 2026-12-17), damage second
The group key `sr` (alias 154) calls `bmsr()` (mode `groupdmg`, `blademaster.dispatch.runGroupDamage()`).
Until 2026-12-08 `sr` ran the solo double prep (`bmd`); from 2026-12-08 it was damage and holding the target ("our group
deaths were burst damage", `kb/mechanics/foundations.md`, "Limits"), with paralysis its one lock strike. Wave B2 follows
R1 of `docs/plans/all-classes-adaptive.md` (the maintainer, 2026-12-17: in a group, truelock first, damage second). The
round, the first that applies (`getPhaseGroupDamage`):
1. shield or rebounding up: `raze <t> <strike>` (the strike of the phase; nothing is charged to the engine)
2. the bmbs finisher (`getFinisherPhase`, shared with `bmbs` since 2026-12-08): BROKENSTAR (bleeding ready, blade
   out), WITHDRAW, BLADETWIST (`;discern` from the third), IMPALESLASH, and IMPALE when the target is prone (by
   anyone in the group) or both legs are broken. No mangle phase: a prone target is impaled at once
3. **lock**: the group lock engine (`ataxia/012`, `.claude/projects/group-lock/README.md`) with the piece table
   `blademaster.GROUP_SPEC` picks the missing truelock piece, or the class blocker: `pommelstrike <t> <strike>;assess <t>`,
   no infuse. The table: paralysis NECK, asthma THROAT, slickness UNDERARM, anorexia STOMACH (each 1.50 s, POMMELSTRIKE 243
   BASE); impatience CHEST, a first step (`setup`) costing 10.81 s (1.50 + the 9.31 s hypochondria chain), not sent while
   hypochondria holds (`needs`, read through the engine's `spec.watch`); the blockers weariness SHOULDER, recklessness
   GROIN, stupidity TEMPLE. At one cost the engine's order is paralysis, asthma, slickness, anorexia, then CHEST. With no
   ally known the engine says so once and keeps this order (the solo order). Every piece is ours, so the engine's
   UNREACHABLE_DAMAGE never fires for a Blademaster
4. both legs prepped, or the next hit double-breaks them: `infuse ice;legslash <t> <leg> knees` (the bmd break)
5. leg prep, the bmd way (the lower leg; lightning, ice on the final prep; AIRFIST through a leg parry at 25 shin;
   KNEES to pull a hamstrung rider off on the final prep), with the strike HAMSTRING until it holds (the target
   cannot leave the room; our own hamstring's timer is the backstop), then NECK (paralysis). This is the damage round:
   every piece held, or the engine not loaded (said once: `[BM Group] the group lock engine (ataxia/012) is not loaded`)

**Why POMMELSTRIKE carries the lock strike.** It is 1.50 s of balance against 2.50 s for the LEGSLASH (records 243, 237,
BASE). Another player's Blademaster log shows the strike riding it: `As you draw Saosh's Vow from its scabbard, you drive
the pommel into Kuririn's chin.`, `Balance used: 1.1s.`, then his system's `Struck Kuririn' Neck` and the paralysis
(`kb/raw/logs/2026-11-01_unknown_blademaster-vs-monk_win_KtdftABt.txt:119-160`, ANOTHER PLAYER; his own strike lines are
gagged there). Simulated (below): the strike on a LEGSLASH took 50.4 s to a truelock with one Serpent ally, against 19.5 s
on the POMMELSTRIKE. Not in a lock round: HAMSTRING (paralysis, the first piece, also stops the target walking; the
simulator has no flight, so this fork is not measured) and the infuse.

**The charge on the game's line** (build rule 1; the Bard's pattern, `bard/002`). A lock round that went out pends its
pieces (`blademaster.groupPend`, `ataxiaTemp.bmGroupPending`); the game's run line of that round (`clean-up/001`,
`blademaster.groupRan`: the alias name or the command) charges them once (`ataxiaGroupLock.charge`). A press that sends
nothing (attackInFlight, the target gone) pends nothing; a newer round replaces the pending one uncharged; a round that
ran on a target we left charges nothing. The CHEST step charges `hypochondria`, what it lands now (the review, F6): our chest line resets the count, so a target who
eats lobelia each time never rests it, and a CHEST whose hypochondria never shows rests (the impatience entry's `needs` reads
`view.resting.hypochondria`) with the echo `hypochondria went out 4 times and no line showed it land`. The said-once line
about a missing engine is said again in a new fight (`resetBrokenstarState`: a target change, a death, `bmreset`).
With no run line for three lock rounds (CONFIG SHOWQUEUEALERTS OFF) it says so once.

**One queue entry** (build rule 2). Blademaster is in `ROUND_DEFAULT_ALIAS` (`ataxia/003`) since wave B2: every Blademaster
round (`bmd`, `bmdq`, `bmbs`, `bmgroup`, `sr`) was `queue addclear freestand g body;g gold;stand;<infuse>;<attack>;assess <t>`,
so only `g body` was queued and the attack went raw. Now the shim sends `setalias lvfree [stand/][g body/][g gold/].../assess <t>` (each only when it is needed, v4.7.800)
and `queue addclear free lvfree`. `aconfig rounds raw` gives the old delivery back. A slowed round (retardation) sends the
attack and skips the infuse (`ROUND_SLOW_SKIP`).

**What the simulator says (MODEL, UNCHECKED).** `C:/Python314/python.exe -B tools/sim/group/group_sim.py --seeds 100 --ours
Blademaster --policy fixed --policy engine --policy group` (our seat runs the LIVE `blademaster.GROUP_SPEC`; FIXED is the
`sr` before wave B2: every round a LEGSLASH with paralysis its one piece). Truelock share and median s / kill median s,
pooled over five victims:

| Allies | FIXED (before) | ENGINE (wave B2) |
|---|---|---|
| Serpent | 2% 47.6 s / 53.5 s | 80% 19.5 s / 27.0 s |
| Apostate + Shaman | 80% 5.0 s / 12.1 s | 80% 5.1 s / 11.1 s |
| Infernal + Psion (no impatience giver; before wave B3, whose Psion row gives impatience by OVERHAND) | 0% / 18.2 s | 11% 15.7 s / 16.5 s |
| Blademaster + Monk | 49% 11.9 s / 15.1 s | 80% 7.4 s / 11.5 s |
| Serpent + Apostate + Shaman | 80% 3.2 s / 8.7 s | 80% 3.2 s / 8.5 s |
| Serpent + Blademaster + Magi + Psion | 75% 6.5 s / 7.5 s | 76% 6.0 s / 6.7 s |
| Blademaster + Monk + Psion + Runewarden | 80% 3.9 s / 7.1 s | 80% 3.4 s / 6.4 s |

GROUP equals ENGINE in every cell (no group rule is on, and no Blademaster piece is unreachable). The priest's blocker
(voyria) is given by no seat, so 80% is the ceiling. The model's CHEST lands hypochondria and the victim runs the chain
(`tools/sim/fight.lua`), which is why Infernal + Psion reach 11%. Its limits: the strike always lands (no parry of the
pommelstrike, live check 381), no flight, every seat at BASE.

Party calls with party relay on, not in aeon, for our target only: our KNEES line (trigger 429, "Sweeping out
with a blade hand, you strike at the back of <t>'s knee.") sends `pt <t>: prone`; our IMPALE line (trigger 552)
sends `pt <t>: impaled`; every strike line of `striking/003`-`014` sends its affliction. 429 echoes why it held the call: the mount flag up for this target (`tmounted`, counted
only when trigger 265 recorded no owner or this target in `ataxiaTemp.mountedWho`: the exact name when the owner is
a player in the room, else a prefix of a typed part of a name), or aeon; 552 echoes aeon too.
The finisher state (deep review 2026-12-08) follows the game: only OUR target writhing free clears our impale
(005's writhe temp trigger checks `isTargeted`; captured line `kb/raw/logs/ours/2026-11-03_081532_Tabethys.log:1535`),
a bleed reading under 700 clears `bleedingReady` (the DISCERN band triggers `discern_levels/001-008` pass their
band's value to `onBleedingUpdate`, 009-011 theirs), and our target's death (trigger 401) resets the finisher
(`resetBrokenstarState`), so a rematch with the same name does not start at BROKENSTAR. `bmsr` is an entry like `bmd`: `markManual()` (the retry window) and `warnModeFlap()`, which
says nothing between `bmd` and `bmsr` (both prep the legs). The decision log picks the phase (`bmWhy`, mode
`groupdmg`): the legs, hamstring, paralysis, impaled, bleeding and the engine's plan line, and each higher phase as a skip
with its need (the lock phase: "a truelock piece (or the class blocker) missing that a strike gives").
Not seen live: our first-person strike and KNEES lines (only another Blademaster's third-person lines are in our logs),
whether a POMMELSTRIKE is parried and whether its strike then lands, and whether IMPALE also lands on a paralysed target
that stands (this round impales only prone or with both legs broken). Live checks 380-389.
Tests: `src_new/tests/test_blademaster_group_lock_2026_12_17.lua` (19, each broken back; the review of wave B2 added the target check of the run line, the same-round return, a refused press, lock before the break, the CHEST charge both ways and the said-once reset), `test_group_bm_tekura.lua`
(the round without the engine), `test_decision_log_stage4b_rest.lua`.

### Strategy 4: Group (Pommelstrike Lock)
No key runs it since 2026-12-08 (`sr` is Strategy 5); `bmgroup` still does.
Affliction-lock mode driven entirely by POMMELSTRIKE + `infuse ice`. `selectStrikeGroup()` picks the
strike by fixed priority (fill the first missing lock aff):
1. hamstring
2. paralysis (neck)
3. asthma (throat)
4. slickness (underarm)
5. anorexia (stomach) - only if impatience AND slickness already present
6. class locking affliction via `getLockingAffliction()` mapped through `blademaster.lockAffToStrike`
   (paralyse->neck, weariness->shoulder, plague->eyes, stupid->temple, reckless->groin).
   Since 2026-10-23 eyes and temple also give hallucinations and dizziness on a broken head; this order does not use that yet
7. hypochondria (chest)
8. sternum (all lock affs present - pump damage / maintain lock)

### Shared Dispatch Plumbing (all modes)
`blademaster.run()` is the single entry point; every mode passes through the same guards before
delegating to its `run*` function:
- **attackInFlight gate**: re-dispatch blocked until the previous attack resolves. The flag is set in
  `sendAttack()` and cleared by a `gmcp.Char.Vitals` handler when balance returns (`bal == 1`).
- **Aeon gate**: returns early while `ataxia.afflictions.aeon` is set.
- **Rebound hold**: `reboundHold.gate(blademaster.run)` delays the attack until rebounding drops.
- **Target-change reset**: on a new `target`, clears `flamefistDone`, brokenstar state, and prone timer.
- **Lock-break shortcut**: `sendAttack()` defers to `ataxia_lockBreak()` when `ataxia_needLockBreak()` is true.
- **Echo debounce**: `shouldEcho()` throttles status echoes to once per 0.3s during rapid mashing.

### Combat Phases

#### Phase 1: Lightning Prep
```
- INFUSE LIGHTNING (gives clumsiness automatically!)
- LEGSLASH alternating (always hit LOWER damage leg)
- COMPASSSLASH if gap between legs is too big
- Strike: HAMSTRING > NECK (para) > CHEST (hypo) > SHOULDER (weary) > EARS (clumsy fallback)
- Goal: Get both legs to 90%+
```

#### Phase 2: Double-Break
```
- Both legs at 90%+
- LEGSLASH + KNEES = break BOTH legs + prone in one hit
- Transition to Ice phase
```

#### Phase 3: Ice Damage / Mangle
```
- Mangle phase is entered on PRONE alone (getPhaseDoublePrep returns "mangle" whenever prone,
  no leg-broken condition)
- INFUSE ICE only while PRONE (switch to lightning when they stand)
- While PRONE: LEGSLASH RIGHT leg to 200% (mangle), then LEGSLASH LEFT + STERNUM
- Goal: MANGLE (level 3 break) = 2 restoration applications to heal
- If they STAND UP: Switch to LIGHTNING, continue hitting broken leg
- Target is frozen + leg broken = massive damage
```
(Note: `killHealthThreshold = 30` is defined in config but never read - there is no low-HP
MULTISLASH burst branch in the dispatch.)

**Mangle Strategy**: While PRONE:
- Stay in ICE phase; legslash RIGHT leg until 200% (mangle), then legslash LEFT + STERNUM
- Fixed right-first order because curing applies to the left leg first, so the right stays broken longer
- If they STAND UP: Switch to LIGHTNING, continue hitting broken leg

### Strike Priority (All Phases)
| Priority | Strike | Affliction | Condition |
|----------|--------|------------|-----------|
| 1 | AIRFIST | Parry bypass | When parrying our leg (needs 25 shin, NO cooldown) |
| 2 | STERNUM | Max damage | PRONE (they're locked down, use ice infuse) |
| 3 | KNEES | Dismount | Mounted + hamstrung + final prep hit (dismount before double-break) |
| 4 | KNEES | Prone | Double-break imminent (both legs will break) |
| 5 | KNEES | Prone | Single leg about to break |
| 6 | HAMSTRING | Prevents flee | Always keep up (the game's 10 s; ours 15 s with the eagle feather, v4.7.501; timestamp-tracked) |
| 7 | NECK | Paralysis | Lightning gives clumsy, so strike para |
| 8 | CHEST | Hypochondria | Blocks focus curing |
| 9 | SHOULDER | Weariness | Blocks Fitness passive cure |
| 10 | EARS | Clumsiness | Fallback |

### Sword Attack Selection
| Condition | Attack | Direction |
|-----------|--------|-----------|
| Shield/Rebounding | RAZE | - |
| Mangle (PRONE), right leg < 200% | LEGSLASH | RIGHT (mangle to 200%) |
| Mangle (PRONE), right leg >= 200% | LEGSLASH | LEFT |
| Normal prep | LEGSLASH | Lower leg (getFocusLeg) |

**NOTE**: BALANCESLASH is never used - always LEGSLASH in ice phase for mangle.
**NOTE**: In the mangle (prone) phase the dispatch hits the RIGHT leg to 200% then the LEFT - a fixed
right-first order (curing applies left first). `selectAttackDoublePrep()` only ever returns airfist or
legslash; there is no centreslash-up parry-bypass fallback in the double-prep path.

### Shin Mechanics
- **Generation**: 8 per strike normally, 12 in Sanya stance
- **Infuse cost**: 5 shin (BASE, ABADMIN 242, 247, 250, 253). The PvE shin budget (v4.7.269) does NOT compute its threshold from this number.
- **The charge of the blade**: INFUSE charges the blade for its next draw (ABADMIN 247), one element at a time. It needs no balance and stays until the
  draw (OURS, `kb/raw/logs/2026-08-19_leviticus_blademaster-vs-sentinel_loss_Sentinel.txt`: slash at row 302, infusion at row 309, balance back at row
  338, and the next slash at row 398 struck as lightning). A second one is refused: "Your blade is already empowered with that infusion."
  A retaliation strike ("With a swift turn, you draw your blade from its scabbard ...") keeps the charge (the same log: rows 25, 193, 231, then 306).
- **The game's queue drops the word `infuse<element>` out of an attack** (OURS 2026-12-24, a wade of 13 ripples): "drawslash 1 infuselightning sternum"
  sent off balance came back as "drawslash 1 sternum was added to your balance queue.": 1,940 such answers, none with the infusion. 203 of the 930
  swings were infused, those that ran at once. So LEVI sends `infuse <element>` as its own command, once for each draw.
- **What a swing does** (OURS 2026-12-24, base damage without crits, its ripples 1 to 9, UNCHECKED by a second wade): the whole DRAWSLASH round 1,074
  plain and 1,247 infused (+16%); STERNUM is 8.4% of our base damage; a swing in Sanya gives 3 or 4 shin back; balance 2.0 s.
- **Our first recorded Blademaster wade** (OURS 2026-12-24, v4.7.854, race and boons of that day, one wade): ripples 1 to 13 without a death, lowest
  health 61%, on average 210 s for a ripple, 15 kills and 450 base damage a second in the fights. The slowest was ripple 10 (533 s, a boss and a
  hit-and-run of two minutes against four malagmas); 22 of the 74 minutes went by on boon screens (`mnem autopick`, mended in v4.7.857).
- **Augment** (user-confirmed 2026-08-12, none of it in AB 316): duration **SCALES** with the shin
  spent, ~10s to ~1.5min, and is **NOT** 1 shin per second -- the curve is UNKNOWN and `bash
  shinprobe` measures it. Takes **4 seconds to activate** in all cases, and on ending goes on
  **cooldown equal to the duration it was up for** -- so uptime can never exceed 50%. `bmAugmentAmount`
  defaults to 20 as a provisional middle. Lines captured: `You focus inward, drawing upon your
  reserves of shin energy.` (accepted), `You are already beginning the process of augmenting your
  body with shin energy.` (refused -- already channelling; seen 5x in 0.45s because `shin augment`
  costs no balance and so executes on every re-queue), `You channel your accumulated shin energy
  into enhancing your defensive bladework.` (cover starts), `The shin energy enhancing your body
  dissipates.` (cover ends), `You may augment yourself with shin energy once again.` (**cooldown
  over** -- so v4.7.271 stopped predicting the cooldown and waits for this instead; the derived
  wait survives only as a backstop for a missed line). Still uncaptured: the COOLDOWN refusal
  ("...so soon would be fatal"), which is a different line from the already-channelling one.
  **Measured, and not yet consistent** -- cooldown 3.0s on 2026-08-12 vs ~6s on 2026-07-26, and a
  3-shin augment lasting ~2.0s cannot be squared with a ~10s floor; see the augment block above for
  the ablative hypothesis the probe can now test.
- **SHIN PHOENIX** (AB 321): requires 80 shin, **consumes ALL of it**, cleanses almost every
  affliction **and restores full health** (the heal is user-confirmed and NOT in the AB text). The
  strongest button in the kit, and what the PvE infuse budget exists to protect. LEVI sends it itself
  with 80+ shin at 10% health (`ataxiaBasher.phoenixAt`), in the tower at **25%** (`ataxiaBasher.phoenixTowerAt`,
  since v4.7.855), and since v4.7.855 at once, outside the round (`ataxiaBasher_bmPhoenixNow`, basher/002): before
  that only the class round held the order, so an escape, the swarm hold or a last stand shut it out. Prone stops it, so
  a `stand` goes first. That it costs no balance is UNVERIFIED (live check 951). Our own cast line is uncaptured -- the
  only phoenix trigger in the tree is the opponent-side line.
- **Airfist cost**: 20 shin
- **Total for Airfist**: 25 shin (20 + 5 for infuse)
- **Airfist cooldown**: NONE (only shin requirement)

### Damage Tracking
The system dynamically captures damage values from combat:
- **Primary damage**: ~17.3% to focused leg
- **Secondary damage**: ~11.5% to off-leg
- **Compassslash damage**: ~14.9% to single leg

These values update automatically from combat triggers.

### Limb Tracking
Uses `lb[target].hits["limb"]` format to match the rest of the BM offense system.
**NOT tLimbs** - use Romaen's limb counter format:
- `lb[target].hits["left leg"]` - Left leg damage %
- `lb[target].hits["right leg"]` - Right leg damage %

Helper functions:
- `blademaster.getLimbDamage(limb)` - Get damage % for any limb
- `blademaster.getLL()` - Shorthand for left leg
- `blademaster.getRL()` - Shorthand for right leg
- `blademaster.getLA()` - Shorthand for left arm
- `blademaster.getRA()` - Shorthand for right arm
- `blademaster.getTorso()` - Shorthand for torso
- `blademaster.getHead()` - Shorthand for head

Affliction tracking helpers (V3-only):
- `blademaster.hasAff(aff)` - Check if target has affliction (calls global `haveAff(aff)`)
- `blademaster.getAffProb(aff)` - Get affliction probability 0.0-1.0 (via `getAffProbabilityV3`, else 0)
- `blademaster.getTrackingSystem()` - Always returns "V3"

Leg check functions:
- `blademaster.checkBothLegsPrepped()` - Both legs effectively prepped (90%+, or would break on next hit)
- `blademaster.checkBothLegsBroken()` - Both legs at 100%+
- `blademaster.checkAnyLegBroken()` - At least one leg at 100%+
- `blademaster.checkWillDoubleBreakLegs()` - BOTH legs will break on next hit (causes prone)
- `blademaster.checkWillPrepBothLegs()` - BOTH legs will reach 90%+ on next hit
- `blademaster.getFocusLeg()` - Returns "left" or "right" based on which leg is lower

Upper body check functions (Brokenstar):
- `blademaster.checkUpperPrepped()` - Both torso AND head at 90%+
- `blademaster.checkUpperBroken()` - Both torso AND head at 100%+
- `blademaster.checkWillPrepUpper()` - BOTH torso and head will reach 90%+ on next centreslash
- `blademaster.checkWillBreakUpper()` - BOTH torso and head will break on next centreslash
- `blademaster.getCentreslashDirection()` - Returns "up" or "down" based on which limb is lower

### Status Display
```
+============================================+
|     BLADEMASTER DOUBLE-PREP DISPATCH      |
+============================================+
| Target: <name> (HP: X%) | Track: V3
| Phase: LIGHTNING (prep) / ICE (damage)
| Focus Leg: left/right (alternating to keep even)
| Parried: <limb>
| Damage: P=17.3% S=11.5% C=14.9%
+--------------------------------------------+
| DOUBLE-PREP STATUS:
|   L Leg: XX.X% [##########]
|   R Leg: XX.X% [##########] <-
|   Double-Break: YES/NO (need both 90%+)
|   Path: X hits to double-break (sequence: LRLR)
+--------------------------------------------+
| AFFLICTIONS:
|   Hamstring:  YES/NO/EXPIRING
|   Clumsiness: YES/NO
|   Paralysis:  YES/NO
|   Prone:      YES/NO
|   Frozen:     YES (ICE BONUS!)
|   Shin:       XX (25 needed for airfist+infuse)
+--------------------------------------------+
| KILL CONDITIONS:
|   Both Legs Broken: YES/NO
|   Target Low HP: YES/NO (< 30%)
+============================================+
```

### Hamstring Tracking
The dispatch uses timestamp-based tracking to prevent hamstring reapplication:
- `blademaster.state.lastHamstringTime` - Timestamp of last hamstring application
- `blademaster.onHamstringApplied()` - Callback from hamstring trigger (002_Hamstring.lua)
- `blademaster.config.hamstringDuration` - 10 seconds, the game's base. `blademaster.state.lastHamstringSeconds` (set by `onHamstringApplied(seconds)`, v4.7.501) wins when our own strike gave it: 15 s with the eagle feather

The hamstring trigger (002_Hamstring.lua) calls `blademaster.onHamstringApplied()` to update the timestamp.

---

## Changelog

### 2026-01-29 - V3 Affliction Tracker Integration

**Files Modified:**
- `005_CC_BM_Ice.lua` - Main dispatch

**New Features:**

1. **V3 Affliction Tracking Support** - All affliction checks now route through V3/V2/V1
   - Added `blademaster.hasAff(aff)` - Routes V3 → V2 → V1 based on active tracking system
   - Added `blademaster.getAffProb(aff)` - Returns probability (0.0-1.0) for V3, binary for V2/V1
   - Added `blademaster.getTrackingSystem()` - Returns "V3", "V2", or "V1"
   - Replaced all 22 direct `tAffs.xxx` reads with `blademaster.hasAff("xxx")` calls
   - Follows identical pattern to `infernalDWC.hasAff()` in DWC Vivisect reference

2. **Tracking System Status Display** - Status panels now show active tracking system
   - All 5 status displays (runDoublePrep, runQuadPrep, runBrokenstar, statusDoublePrep, statusQuadPrep) show `| Track: V1/V2/V3`

3. **Nil-Safety Guards** - Defensive coding for V3 module load order
   - `blademaster.hasAff()` checks `haveAffV3` exists before calling (graceful V2/V1 fallback)
   - `blademaster.getAffProb()` checks `getAffProbabilityV3` exists before calling

4. **Dual-Check Shield/Rebounding** - Belt-and-suspenders for critical defenses
   - All 3 shield/rebounding checks (`selectAttackDoublePrep`, `selectAttackQuadPrep`, `selectAttackBrokenstar`) use dual-check pattern matching DWC reference
   - Pattern: `blademaster.hasAff("shield") or blademaster.hasAff("rebounding") or (tAffs and (tAffs.shield or tAffs.rebounding))`
   - Ensures defenses are never missed even if V2/V3 desyncs with V1 table

**Afflictions Migrated (22 total):**
- `airfisted`, `hamstring` (5 locations), `paralysis` (2), `hypochondria`, `weariness`, `clumsiness` (2), `prone` (7), `shield` (3), `rebounding` (3)

**Not Changed (intentional):**
- `tmounted` (4 locations) - mount tracking, not affliction system
- `tparrying` / `ataxiaTemp.parriedLimb` - parry tracking, not affliction system
- `tAffs = tAffs or {}` initializations (5 locations) - kept for V1 fallback safety

---

### 2026-01-02 - Brokenstar Upper Body Prep & Trigger Fixes

**Files Modified:**
- `005_CC_BM_Ice.lua` - Main dispatch

**New Features:**

1. **Dynamic Centreslash Direction** - Upper body prep now balances torso/head damage
   - Like `getFocusLeg()` for legs, `getCentreslashDirection()` chooses UP or DOWN
   - **UP**: Torso primary (18.1%), Head secondary (12.1%)
   - **DOWN**: Head primary (18.1%), Torso secondary (12.1%)
   - Always hits the LOWER limb as primary to balance damage
   - Prevents torso breaking before head is prepped

2. **Strikes During Upper Prep/Break** - Centreslash now applies afflictions
   - Upper Prep: Uses `selectPrepStrike()` (hamstring > paralysis > hypochondria, etc.)
   - Upper Break: Uses `selectIceStrike()` (clumsiness > paralysis)
   - Command format: `centreslash <target> <up|down> <strike>`

**Bug Fixes:**

3. **Bladetwist Count on Button Spam** - Fixed count incrementing on every button press
   - Removed increment from `buildComboBrokenstar()` (was called on each press)
   - Added `onBladetwistSuccess()` callback triggered when bladetwist actually fires
   - Added trigger: `BLADETWIST [|] BLADETWIST [|] BLADETWIST`
   - Count now only increments when the triple-bladetwist actually executes

4. **Bleeding Trigger Not Capturing** - CORRECTED 2026-12-08: this fix never worked
   - The pattern `You observe .+ \\[(\\d+)\\]` matched our own `cecho` of `[N]` after the game's DISCERN line,
     which no trigger sees, so it never fired. The temp trigger is deleted; the DISCERN band triggers
     (`discern_levels/001-011`) call `blademaster.onBleedingUpdate` with their band's value, and a band under
     700 clears `bleedingReady` (`.claude/AGENTS.md`, "A trigger never sees our own cecho text")

5. **Brokenstar at 900 Bleeding** - System should now properly go to brokenstar phase
   - When target writhes free at 900 bleeding: `isImpaled = false`, `bleedingReady = true`
   - Phase check: `bleedingReady and not isImpaled` → returns "brokenstar"
   - No longer falls back to upper_prep when bleeding threshold met

**New State/Functions:**
- `blademaster.getCentreslashDirection()` - Returns "up" or "down" based on which limb is lower
- `blademaster.onBladetwistSuccess()` - Callback for bladetwist trigger
- `blademaster.state.torsoDamage` / `headDamage` - Separate damage tracking for torso/head

**Upper Body Damage Values:**
```lua
torsoDamage = 18.1  -- Primary damage from centreslash
headDamage = 12.1   -- Secondary damage from centreslash
```

---

### 2026-01-02 - Mount-Aware Dismount & Brokenstar Prone Fix

**Files Modified:**
- `005_CC_BM_Ice.lua` - Main dispatch

**Bug Fixes:**

1. **Mount-Aware Dismount** - Added dismount logic before double-break
   - KNEES on mounted target DISMOUNTS instead of PRONING
   - When mounted + hamstring + final prep hit → use KNEES to dismount first
   - Then KNEES on double-break will properly prone the target
   - Added status message: "*** DISMOUNT - KNEES to dismount before double-break! ***"
   - Applied to both `selectStrikeDoublePrep()` and `selectStrikeBrokenstar()`

2. **Brokenstar KNEES Missing** - Fixed brokenstar route not proning target
   - `selectStrikeBrokenstar()` was returning `nil` for leg_break phase → now returns "knees"
   - `buildComboBrokenstar()` wasn't appending strike for leg_break phase → now appends strike
   - Target dodged impale because they weren't prone
   - Command now outputs: `infuse ice;legslash <target> <leg> knees`

3. **Writhe Escape Detection** - Fixed brokenstar getting stuck after target writhes free
   - Added trigger to detect: "manages to writhe \w+self free of the weapon which impaled"
   - Calls `onTargetUnimpaled()` which now fully resets brokenstar state via `resetBrokenstarState()`
   - System returns to leg_prep phase after writhe escape

4. **Bleeding Value Tracking** - Now tracks actual bleeding value instead of just 700+ boolean
   - Added `blademaster.state.targetBleeding` to store actual value
   - Added trigger to capture bleeding from: "You observe ... [280]"
   - Status display now shows actual value with color coding (red <300, yellow 300-699, green 700+)
   - Helps track bladetwist progress even if target escapes

5. **Removed Impale2 Phase** - Skip second impale, go directly to bladetwist after impaleslash
   - After impaleslash, target is still impaled - no need to re-impale
   - Reduces window for target to writhe free
   - New flow: Impale → Impaleslash → Bladetwist (skip impale2)
   - Bladetwist message now shows bleeding progress: "Building bleeding (280/700)"

### 2024-12-30 - Bug Fixes and Improvements

**Files Modified:**
- `005_CC_BM_Ice.lua` - Main dispatch
- `002_Hamstring.lua` - Hamstring trigger
- `001_Anti_Priorities.lua` - Defense priorities

**Bug Fixes:**

1. **Limb Tracking Mismatch** - Fixed dispatch using `tLimbs` instead of `lb[target].hits`
   - Added `blademaster.getLimbDamage()`, `getLL()`, `getRL()` helper functions
   - Now correctly reads from `lb[target].hits["left leg"]` / `lb[target].hits["right leg"]`

2. **Lightning + Clumsiness Redundancy** - Fixed striking clumsiness (ears) during lightning prep
   - Lightning infusion ALREADY gives clumsiness automatically
   - New priority: Paralysis > Hypochondria > Weariness > Clumsiness (fallback)

3. **Hamstring Reapplication** - Fixed hamstring being applied multiple times within 10s
   - Added timestamp-based tracking via `blademaster.state.lastHamstringTime`
   - Hamstring trigger calls `blademaster.onHamstringApplied()` callback

4. **Quicksilver Application** - Fixed "I don't see the container" error
   - Changed to `outr 1 quicksilver;apply quicksilver to skin`

5. **Knees Priority** - Fixed knees only triggering on double-break ready
   - Now triggers when ANY leg is about to break (100% on next hit)
   - Added `blademaster.checkLegAboutToBreak()` function

6. **Parry Bypass** - Added centreslash up option when can't airfist
   - When parrying a leg and no shin for airfist and other leg is prepped
   - Uses CENTRESLASH UP to hit torso/head instead of wasting damage

7. **Airfist Cooldown** - Removed non-existent cooldown check
   - Airfist has NO cooldown, only shin requirement (25 shin)
   - Removed `airfistCooldown` config and `lastAirfist` state tracking

### 2024-12-31 - Ice Phase and Double-Break Overhaul

**Files Modified:**
- `005_CC_BM_Ice.lua` - Main dispatch

**Bug Fixes:**

1. **ICE Infuse on Double-Break** - Switch to ICE when double-break imminent
   - `getPhase()` now returns "ice" when `checkWillDoubleBreak()` is true
   - Get frozen damage bonus on the double-break hit itself

2. **KNEES on Double-Break** - Use KNEES (not STERNUM) when both legs will break
   - Prone on the same hit as double-break
   - Changed `selectStrike()` to return "knees" for `checkWillDoubleBreak()`

3. **STERNUM in Mangle Phase** - Use STERNUM when prone + any leg broken
   - No need for KNEES if already prone - just pump damage
   - Added `checkAnyLegBroken()` check with prone gate

4. **KNEES Safeguard** - Only use KNEES when target is NOT prone
   - KNEES is wasted on already-prone targets
   - Added `and not tAffs.prone` gate to single-leg break KNEES check

5. **Removed BALANCESLASH** - Never use BALANCESLASH
   - In ice phase with broken legs, always LEGSLASH for mangle
   - Removed BALANCESLASH from `selectSwordAttack()` and combo builder

6. **Phase Reset After Partial Heal** - Fixed system reverting to COMPASSSLASH when one leg healed
   - Updated `getPhase()` to return "ice" when ANY leg is broken (≥100%)
   - No longer falls back to prep phase after double-break

7. **Mangle Strategy** - Proper post-double-break attack selection
   - Both legs broken: Hit OFF-LEG (targeted second, got secondary damage)
   - One leg broken: Continue hitting broken leg
   - COMPASSSLASH catch-up only used during prep (no broken legs)

**New Helper Functions:**
- `blademaster.checkWillDoubleBreak()` - BOTH legs will break on next hit
- `blademaster.checkAnyLegBroken()` - At least one leg at 100%+

**Strike Priority (Updated):**
1. AIRFIST (parry bypass)
2. STERNUM (both legs broken - ice phase)
3. KNEES (double-break imminent - prone on break)
4. STERNUM (prone + any leg broken - mangle phase)
5. KNEES (single leg about to break AND not prone)
6. HAMSTRING → NECK → CHEST → SHOULDER → EARS

### 2024-12-31 - Phase and Damage Tracking Fixes

**Files Modified:**
- `005_CC_BM_Ice.lua` - Main dispatch

**Bug Fixes:**

1. **ICE Phase Only When Prone** - Fixed ice phase triggering when target stands up
   - `getPhase()` now requires PRONE + any leg broken for ice phase
   - When they stand up, switches back to LIGHTNING (clumsiness)
   - Double-break imminent still triggers ice phase

2. **COMPASSSLASH When Leg Broken** - Fixed compassslash triggering with broken leg
   - `needsCompassslash()` now returns false if any leg is broken (≥100%)
   - COMPASSSLASH only used during prep phase with no broken legs

3. **Damage Tracking Pattern** - Fixed pronoun pattern not matching "faes"
   - Changed trigger pattern from `(?:his|her)` to `\w+`
   - Now matches all pronouns: his, her, its, faes, etc.
   - Damage values should now update correctly from combat

**Phase Logic (Updated):**
- **ICE phase**: PRONE OR double-break imminent
- **PREP phase**: Lightning - all other cases (standing)

**Strike Logic (Updated):**
- **PRONE** → Always STERNUM (maximize damage with ice)
- **Double-break imminent** → KNEES (prone on break)
- **Leg about to break** → KNEES (prone on break)
- **Otherwise** → HAMSTRING > afflictions

### 2025-01-02 - Mount-Aware Dismount Logic

**Files Modified:**
- `005_CC_BM_Ice.lua` - Main dispatch

**Bug Fix:**

1. **Mounted Target Not Proning** - Fixed double-break on mounted target only dismounting, not proning
   - **Problem**: KNEES on a mounted target DISMOUNTS instead of PRONING
   - So double-break + KNEES while mounted = dismount only, target still standing
   - **Solution**: Use KNEES on final prep hit to dismount BEFORE double-break
   - Conditions: `tmounted + tAffs.hamstring + checkWillPrepBothLegs()`
   - Result: Dismount on prep hit, then KNEES on double-break prones them

**Updated `selectStrikeDoublePrep()` logic:**
```lua
if phase == "leg_prep" then
  -- Dismount during final prep hit if mounted + hamstrung
  if tmounted and tAffs.hamstring and blademaster.checkWillPrepBothLegs() then
    return "knees"  -- Dismount now, so KNEES on double-break will prone
  end
  return blademaster.selectPrepStrike()
end
```

**Attack Sequence (Mounted Target):**
- Hit 1-N: Prep legs with hamstring/afflictions
- Hit N+1 (final prep): KNEES dismounts (mounted + hamstrung)
- Hit N+2 (double-break): KNEES prones (now dismounted)


## PvE: shin is a contended pool (v4.7.193)

`SHIN AUGMENT` (Bladed Reflexes boon) and `SHIN THUNDERSTORM` (Divine Thunder Cataclysm boon)
both take the equilibrium and both draw on shin, so the basher sends at most ONE of them per
round -- augment first, storm on the following round. The storm's helper is not called at all
on an augment round, because `ataxiaTemp.bmShinStormAt` is stamped inside it and a
discarded return value would still buy a 4s lockout. See `ataxiaBasher_blademasterBashing`,
basher/002.

**`INFUSE` was the unpriced one until v4.7.269** -- the only shin spender in that function with no
cost check, no hold, no cooldown and no place in the one-spender rule, and the only one that fired
on EVERY round. Its cost is 5 shin (see Shin Mechanics). In the tower it requires
`shin > ataxiaBasher.bmInfuseAt` (**90**), a threshold DERIVED rather than tuned: SHIN PHOENIX needs
80, so infusing only above 90 leaves more than 80 afterwards, and an infuse can never be the action
that takes Phoenix off the table.

Four spenders, and the priority is hardcoded POSITION in the round, not a planner:
**SHIN PHOENIX (whole pool) > SHIN AUGMENT > storm > infuse.** v4.7.269 learned why that matters --
the augment block had no `shinSpent` check and wrote `command = "shin augment "..` as an ASSIGNMENT,
both correct-by-accident while it was first in the round, and both silently destroyed the Phoenix
the moment something was placed above it. **A one-spender rule enforced by ordering makes every
insertion into that order a breaking change.**


## PvE: the shin room-nuke is one slot with two damage types (v4.7.195)

Two Mnemosyne boons grant a Shindo room nuke, and they are mechanically identical:

| boon | ability | damage |
|---|---|---|
| Divine Thunder Cataclysm | `SHIN THUNDERSTORM` (AB 314) | electric |
| Midnight Snow's Icy Heart | `SHIN BLIZZARD` (AB 315) | cold |

Both are "Works on/against: Room", **4.00s of equilibrium, 30 Shin energy**. Identical cost
means they share one slot -- `ataxiaBasher_bmShinStorm` casts exactly one per round (stamp
`ataxiaTemp.bmShinStormAt`), and it still yields the round entirely to `SHIN AUGMENT`.

Holding both is a genuine advantage rather than a redundancy: the ripple's suppression affix
names a damage *type*, so the picker takes whichever is not nulled (Iceproof -> thunderstorm;
an electric-nulling ripple -> blizzard; both -> cast anyway). Tune with
`ataxiaBasher.bmStormPrefs` (default `{lightning, ice}`) and `ataxiaBasher.blizzardAt`
(defaults to `thunderstormAt`, 3+).

Blizzard's fire line is **uncaptured** -- no confirm trigger exists yet, so the send-side
stamp is the only cooldown source. Its AB also leaves "a temporary obscuring snowstorm" in
the room, which nothing models; check it first if mob tracking degrades after a blizzard.


## DEAF / BLIND self-senses -- the keeper is a TIMER, not a reply (v4.7.315)

Both classes self-apply **deafness** and **blindness** as DEFENCES, kept up automatically by
`deffing/007_Sense_Keepers.lua` (called once per prompt from `318_Prompt_Trigger.lua`).

**The ability itself is Kaido (AB Deaf 875), which is a MONK skill** -- Blademaster has TwoArts,
Striking and Shindo, and `deaf`/`blind` appear nowhere in this file's Shindo ability list. The
class gate (`Monk` or `Blademaster`) is inherited from code that predates v4.7.315, so the package
has always believed a Blademaster can do this, but **no Blademaster-side AB or live capture exists
in the tree**, and the 2026-09-17 live captures do not record which class produced them. Treat the
Blademaster half as UNCONFIRMED until an AB or a class-attributed log is pasted -- see monk.md for
the Kaido text. What is NOT in doubt is the cost: the AB lists no balance and no equilibrium.

Lines, live-captured 2026-09-17:

| Line | Meaning |
|---|---|
| `You stare straight ahead and concentrate on a distant focal point.` | deaf attempt in flight (trigger 763) |
| `The world about you falls silent as the deafness trance sinks upon you.` | deaf trance LANDED (trigger 773) |
| `Your hearing is suddenly restored.` | defence lost -- GMCP Removes it, and that is what re-arms the keeper |
| `You close your eyes for a moment.` | blind attempt in flight (trigger 762) |
| `You open your eyes once more, and the world about you is darkness.` | blind trance LANDED (trigger 772) |
| `You are already deaf.` | DEAF refused, already up (trigger 774) |
| `You are already blind.` | BLIND refused, already up (trigger 775) |

**All six lines are live-captured** (2026-09-17): attempt, landed and refusal for each sense. No
wording here is inferred.

**The refusal is a free state probe** -- the reasoning that wired the Fury refusal ("You're already
raged with fury!") and the shin-augment already-channelling line. It says two things: no trance
started, and the defence IS up. It takes the FULL hold (not the landed line's grace), because a
refusal means our picture is already wrong somewhere and backing off properly is the right response.
**It deliberately does NOT write `ataxia.defences`**, even though the game just stated the state --
this is the one place that rule is genuinely tempting. If GMCP disagrees with the game here then
GMCP is not tracking the defence, and something GMCP never Added it will never Remove, so the write
would be a belief nothing can ever clear: the v4.7.280 livelock reached from the opposite direction.
It warns once per session instead and lets the hold re-probe.

BLIND is no longer unconfirmed: the command `blind` works, trigger 762's line is right, and the
trance has a landing line of its own.

**The trance duration, measured once.** The blind capture brackets it: the attempt echoed before
the `13:59:29.740` prompt and the landed line fell between the `13:59:32.925` and `13:59:35.679`
prompts -- so **3.2s at minimum, 5.9s at most**. That sample spans a `GO!` into a ripple, so treat
the slow end as soft. It is still enough to condemn the old 6s hold, which was inherited from a
`tempTimer(6, ...)` and sat right on the boundary: a slow trance would have drawn a duplicate at
almost the moment it landed. The hold is 10s now, and the landed line collapses it to a 1.5s grace,
so a long hold no longer costs anything -- an opponent stripping the defence is answered in ~1.5s
rather than ~10s. The grace exists because GMCP's `Char.Defences` Add can lag the landed line, and
a fully cleared stamp would re-send into a defence that is already coming up.

**Why it needed fixing:** the old guard was `incomingdeafness`, set by the trigger matching the
ATTEMPT ECHO -- a guard fed by the game's reply, which cannot close until our command has made the
round trip. Six DEAF went out in 0.15s for one trance. The hold is now stamped at SEND time, and
again on the attempt echo so a **manually typed** DEAF is not answered with a duplicate. GMCP owns
whether the defence is up (`ataxia.defences.deafness` / `.blindness`); the client only owns whether
an attempt is in flight. See CLAUDE.md's Defense Systems section for the four rules this produced.


**A character without the skill (2026-12-24).** Three tries with no answer of the game give one line, then one try in ten minutes (`deffing/007`, `senseAnswered`). The
attempt echo, the landed line, the refusal or the defence itself, once a session, switches this off.

### Why the skill route matters: HERB BALANCE

DEAF and BLIND are **defences we want UP**, and they are TIMED -- they lapse on their own, and a
mob or a venom can strip them. There are two separate ways the eating balance can be wasted on
them, and they need different answers:

1. **SSC eating a herb to CURE them off** -- to *undeafen* us. Prevented by the AFFLICTION priority
   `26`, which means "ignored": `curing priority deafness 26` / `curing priority blindness 26`.
   Already set for every class in `ataxia/001_Default_Curing_Prios.lua:505-507`, and correct there
   -- the whole tree treats these two as kept defences (`004_Aff_gains_losses.lua` ignore lists,
   `mnemosyne/009` `AFF_IGNORE`). **Nothing to change; do not "fix" it per class.**
2. **SSC eating a herb to put the defence back UP** after a mob or venom strips it. This is what
   the SKILL keeper exists to prevent: the trance costs no herb balance, so raising it ourselves is
   free where the curative is not.

**So the keeper is the herb saving**, and it only had to be made to behave: the defence being TIMED
is exactly why it re-fires, and the pre-v4.7.315 guard was fed by the game's attempt echo, so it
could not close until the command had made the round trip -- six DEAF in 0.15s for one trance.

---

> Moved verbatim from `CLAUDE.md` on 2026-11-13 (`docs/adrs/002-knowledge-delivery-tiers.md`). Until then every session loaded this text. It is not yet reconciled with the other documents of this subject: where they disagree, check the code or the game source, then correct the wrong one.

## Blademaster Combat System

3 modes: double-prep (`bmd`), quad-prep (`bmdq`), brokenstar (`bmbs`), plus group (`bmgroup`, the pommelstrike lock) and the
group damage round on `sr` (`bmsr`, 2026-12-08: Strategy 5 above). Lightning/Ice phase system for damage kills.

**PvP offense is keypress-driven.** `ataxia_promptCommands` re-dispatches every prompt only when
`ataxiaBasher.enabled` (the PvE basher). `blademaster.retryTick` (v4.7.275) keeps swinging for
`config.retryWindow` (12s) after the last **manual** press — anchored to `markManual()`, not to the
last run, so it cannot sustain itself. Toggle: **`bmretry on|off|<seconds>`**.

**`queue addclear freestand` requires STANDING.** An entry that cannot satisfy it sits until the
next dispatch's `addclear` *replaces* it — mashing the alias while prone queues one attack ten
times, not ten attacks.

**Full documentation**: See `memory/blademaster.md` (strategies, phase system, helper functions, config, brokenstar kill route, the FITNESS/weariness deadlock)

**Key file:** `blademaster/005_CC_BM_Ice.lua`. **Namespace:** `blademaster`. **Class docs:** `.claude/classes/blademaster.md`

---

## Dossier

Not yet written. No strengths, weaknesses, delays or knowledge items have been summarised for this class: a summary here needs a reading of this doc and its `kb/` pages with a source on every bullet, and nothing is invented.
