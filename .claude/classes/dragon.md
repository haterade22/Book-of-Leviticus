# Dragon

## Metadata
- **Type**: End-Game Class
- **Combat Style**: Damage | Limb | Affliction
- **Difficulty**: Hard
- **Lock Affliction**: Weariness (for lock route)

## Skills
```
Dragoncraft: Dragon-specific abilities and powers
Draconic Skills: Varies by dragon color (6 colors available)
```

**Elder Dragon (the maintainer, 2026-12-23): `DRAGONFORM <COLOUR>`** takes any colour. In LEVI `dra blue` does it and keeps the colour for the next `dra`. 3.40 s of equilibrium and
3.7 s of balance, `LESSERFORM` 4.25 s and 4.6 s (OURS). After a change of form LEVI raises the defence profile that the class used last; GMCP names the Dragon before the line "You are Dragon!" (OURS, 2026-12-23). Until v4.7.828 LEVI named fixed profiles ("bdragon",
"rdwb"), so Dragonform came up with no defences and a Sword and Shield Runewarden got the profile of Dual Blunt. The hoard (critical hits, experience): `kb/mechanics/dragon-hoard.md`.
Dragon-only traits: `kb/mechanics/traits.md`.

## Dragon Colors
```yaml
# Breath element per colour is code-confirmed (getDragonBreath(), deffing/005_Dragon_Breath.lua)
red:
  description: "Fire-focused dragon"
  breath_weapon: "Dragonfire breath"
  strength: "High fire damage, ablaze application"

black:
  description: "Acid-focused dragon"
  breath_weapon: "Acid breath"
  strength: "Damage over time, corrosion; dragonfear crowd control (battlerage)"

silver:
  description: "Lightning-focused dragon"
  breath_weapon: "Lightning breath"
  strength: "High burst damage"

golden:
  description: "Psi-focused dragon"
  breath_weapon: "Psi breath"
  strength: "Psychic damage + denizen control battlerage (Aeon/Amnesia -- see Bashing)"

blue:
  description: "Ice-focused dragon"
  breath_weapon: "Ice breath"
  strength: "Freezing, control"

green:
  description: "Venom-focused dragon"
  breath_weapon: "Venom breath"
  strength: "Affliction stacking, venoms"
```

## Core Combat Mechanics
```yaml
dragonbreath:
  description: "Resource that powers breath abilities"
  required_for: [blast, breathstream, breathstorm, breathrain]
  summon: "Must summon dragonbreath before using breath attacks"

primary_attacks:
  rend:
    description: "Balance-based attack with venom delivery"
    targeting: "Can target limbs OR deliver venoms"
    limb_damage: "4 hits to break any limb regardless of health"
    untargetted: "Slightly faster venom delivery"
    usage: "Primary PvP attack"

  gut:
    description: "Stronger, slower attack with venom"
    targeting: "Cannot target limbs"
    usage: "Primary hunting/bashing attack"
    notes: "Better for PvE, Rend better for PvP"

prone_combo:
  description: "Dragons deal massive damage to prone targets"
  key_ability: "Bite"
  amplifiers:
    - sensitivity: "Increases bite damage"
    - broken_torso: "Increases bite damage"
  notes: "Bite damage is negligible if target NOT prone"
```

## Kill routes (all)

Wave B3, 2026-12-17 (`docs/plans/all-classes-adaptive.md`, R1 and R7). The ABADMIN records (`kb/raw/abadmin/dragoncraft_*.txt`)
are the authority: Dragon has no wiki page in `kb/classes/`, and the live `AB DRAGONCRAFT` list is empty because our
character is not a Dragon (`kb/raw/live/other/ab_dragoncraft.txt`; `kb/README.md`, "What a live `AB <skill>` list hides").
The code: `dragon/001_Dragon_Kill_Routes.lua` (pure, simulated), `dragon/002_Dragon_Offense.lua` (the live round).

| Route | Kill condition | Pieces and counters | Source | Status |
|---|---|---|---|---|
| **truelock, then DEVOUR** | impatience, paralysis, asthma, slickness, anorexia and the target's class blocker held (only a blocker we can give: against haemophilia or confusion the hardlock devours); DEVOUR (record 1561) cannot be cured or walked out of | the rend's venom (curare, kalmia, gecko, slike) and the delayed DRAGONCURSE (impatience, paralysis, asthma; record 1573) each round; the blocker by the curse (weariness, stupidity, recklessness) or a venom (vernalius, aconite, eurypteria, voyria) | SOURCE (records 1557, 1573, 1561); the round's shape is ANOTHER PLAYER (Zaphael, below) | **built**: `zz` (solo order) and `sr` (the engine) |
| **darkshade outdoors** (universal) | darkshade held about 60 s outdoors by day, 22 s with a lightwall (ANOTHER PLAYER, `kb/afflictions/locks.md`) | REND darkshade; the ginseng buffer by vardrax and euphorbia | ANOTHER PLAYER (60 s by day, 22 s with a wall; it was MAINTAINER 26 s) + SOURCE (the record says outdoors); `kb/afflictions/locks.md` | **built** as the darkshade lead outdoors and the filler of an empty venom slot; the simulation found it adds little (1 darkshade kill in 1,200 outdoor fights) |
| **voyria** (universal) | voyria held with the sip shut | REND voyria | SOURCE (cure); no sip blocker known | offered, never picked (the engine's rule); voyria IS sent as the passive classes' blocker |
| **devour by broken limbs** | torso and limbs broken: the devour is faster, and under six seconds it cannot be interrupted (record 1561) | REND <target> <limb> (556 reads the % damage line) | SOURCE for the rule; the devour's time per limb and the damage a limb rend does are NOT known | **planned**: needs a Dragon's live numbers (live check 434); the old "4 hits break a limb" and "10 s base" came from a guide, no source |
| **prone BITE** (damage) | bite on a prone target ("a much more damaging bite", record 1559), BREATHGUST knocks down (record 1546) | sensitivity by the curse amplifies it (a guide's claim) | SOURCE (prone); the damage is NOT known | **planned**: needs the bite's damage on a prone target (live check 434); not a guaranteed kill without a number |
| damage (BLAST, DRAGONROAR, INCANTATION, BREATHSTREAM) | none: no execute | - | records 1544, 1554, 1568, 1550 | not a route: damage only |

Every truelock piece is the Dragon's own: impatience only by the curse (no venom gives it, `kb/classes/venom-gaps.md`),
so no handaxe (R4). Of the class blockers of `getLockingAffliction` it gives weariness, stupidity and recklessness (curse or
venom) and voyria (venom), NOT haemophilia (Magi, Sylvan: notechis cannot go on a weapon) or confusion (Psion): against
those classes the hardlock devours (`dragonRoutes.blockerOurs`; the PM's ruling, 2026-12-17), said once a target. The engine's `CLASS_GIVES` has a Dragon row since wave B3
(an ally Dragon gives the five pieces and weariness, two a round).

## The PvP round (`zz`, `sr`)

`zz` = `dragonOffense.dispatch("solo")`, `sr` = `dragonOffense.dispatch("group")` (aliases 152 and 154; before wave B3 a
Dragon had no `zz` or `sr` branch, only the old `rag` alias of the Rageblade artefact folder and the limb REND aliases).

**The limb keys** `orl` `oll` `ora` `ola` `oah` `oat` = `dragonOffense.dispatch("solo", "<limb>")` since 2026-12-18 (aliases
105 to 110): the `zz` round with `rend <t> <limb> <venom>`, and never a devour. Before, each was its own copy that answered a
shield with TAILSMASH alone and stopped with an error when every curse or venom of its list was on the target. A rend at a
limb is slower than one without (record 1557: 2.50 s BASE of balance, "significantly faster" with no limb; no number there).

- **The round**, in this order: `stand` (we are prone) / `dragoncurse <t> <aff> 1` (the curse is ready; never on a devour
  round) / `summon <breath>` (the breath is down, a shield is up; SUMMON is off equilibrium for this player) / `blast <t>` (a
  shield: record 1544 strips shield and lyre on equilibrium) / `rend <t> <venom>` or `devour <t>` (a truelock) /
  `breathgust <t>` (no blast this round, the target is up). The curse goes first, as another player's Dragon sent it
  (`kb/raw/logs/2026-11-03_shikudo-group-alias-2.txt:240-241`, the curse line then the rend line); a slowed round skips it
  (`ROUND_SLOW_SKIP`, ataxia/003) and sends the rend. It is ONE queue entry: the six Dragon classes are in `ROUND_DEFAULT_ALIAS` (ataxia/003). Raw delivery
  (`aconfig rounds raw`, the basher on) sends each part as its own entry after one ADDCLEAR, without the breathgust: at most
  five (`D.RAW_MAX`), under the game's ten across every queue (`kb/raw/help/4.6.1_queueing.txt:58`).
- **Solo order** (`dragonRoutes.ORDER`): the curse takes impatience; the rend takes asthma, then slickness,
  anorexia (after impatience), and PARALYSIS LAST; then the blocker; a truelock devours. An empty curse slot backs up a
  truelock piece. The engine's group order (paralysis second) made the victim eat curare every round (the simulation).
- **Group** (`sr`): the engine's picks (`dragonRoutes.groupSpec`, every piece one round) go onto the two slots by
  `dragonRoutes.slots`: impatience to the curse, a venom piece to the rend, the next one the curse can give to the curse.
  A truelock devours; with no pick the solo round decides.
- **Charged on the game's lines, never on the press**: the run line (clean-up/001 -> `dragonOffense.ran`) reads the TEXT
  THAT RAN (the alias body, or in raw delivery the one command, so the curse is charged on its own run line), charges the
  engine (in `sr`) and counts the curse. Not the press: a later press rewrites the alias body behind the same
  `queue addclear free lvfree` line, which the repeat rule does not send again (the review's H1). The rend line ("You rip
  into <t> with your massive, deadly claws.", trigger 817; "... you tear into <t> ruthlessly.", 554; or the limb line of
  556) lands the venom of the round that RAN; 555 (curse set) and 438 (curse struck) move the curse's
  clock; dragon/009 and 010 (devour start and stop) hold the round.
- **Bounds**: a curse that ran three rounds with no set line or strike line rests 10 s (said); a started devour holds the
  round at most 12 s (said once), for its own target only: a target change, the target's death (401) and the time limit end
  it, and curing goes back on (dragon/009 turned it off; a successful devour prints no line of 010, and 401's paused block
  turns curing on at the death); every refusal says why.
- **Fixed on the way**: 554 and 556 handed `tarAffed` `envenomList[1]`, a list no Dragon code fills and a VENOM name, not its
  affliction; 554 with partyrelay on also sent `"pt <t>: " .. nil` (a Lua error).

**Another player's round** (ANOTHER PLAYER, Zaphael, an allied Dragon, `kb/raw/logs/ours/2026-10-27_135412_Tabethys.log`
rows 8017-8019, 8347-8349 and 17 more curse lines): "rips into X with his massive, deadly claws." / "draws himself up to his full
height, staring imperiously down at X." (the curse) / "Drawing an enormous breath, ... X is knocked over." (the gust), every
balance, the curse every round; the shortest gap between two curse lines 2.48 s (rows 9618 and 9986); the strike ("X
convulses under the influence of some invisible force.") 0.09 to 0.94 s after the curse line. On a prone target he bit
instead of the rend ("crushes X between his massive jaws").

## The simulation (MODEL, UNCHECKED)

`C:/Python314/python -B tools/sim/dragon/dragon_sim.py --seeds 100` (the shipped `dragon/001`; victims monk, runewarden,
sentinel, alchemist, depthswalker, priest; kill = the truelock and blocker held 6 s for the devour, or darkshade 26 s (the darkshade clock since 2026-12-17: 60 s by day, 22 s with a lightwall)
outdoors). Forks: `rag` (the old `rag` choice, given a devour it never had), `zz` (the build indoors), `kf` (the build with
the room read). Kill share within 60 s, mean of the six victims:

| REND clock | rag | zz | kf (outdoors) |
|---|---|---|---|
| 2.50 s BASE (record 1557) | 0% | 10% (depthswalker 62%, priest 1%, the rest 0%) | 10% |
| 2.00 s (`--set rend=2.0`) | 0% | 95% (monk 100% 30 s, runewarden 79% 44 s, priest 90% 36 s) | 95% |
| 2.50 s, the curse free-running every 1.5 s (`--set curse_free=1 --set curse_every=1.5`, 50 seeds) | - | 84% | - |

The order decided it: with the engine's order (paralysis second) every fork killed 0% at 2.5 s and at 1.6 s; the stack
order (paralysis last) 100% at 1.6 s. The rest decides on two numbers we do not have: how much faster the untargeted REND
is ("significantly faster", record 1557; another player's rounds were 2.48 s apart), and whether the curse can go between
rends (record 1573: "only periodically"). At BASE the solo lock is weak: a solo Dragon needs those numbers before the lock
is its first route. A devour of 10 s (`--set devour_after=10`, 2.0 s rend) gives 77%.

**Group** (`tools/sim/group/group_sim.py --seeds 100 --ours Dragon --policy fixed --policy engine`, the Dragon seat at two
pieces a round, an upper bound): truelock share and median s, FIXED (the old `rag` order) / ENGINE: one Serpent 80% 7.0 /
100% 7.0; Apostate + Shaman 80% 2.9 / 100% 2.9; Infernal + Psion 80% 5.1 / 100% 7.0; Blademaster + Monk 80% 7.4 / 100% 7.4;
four mixed 80% 3.5 / 96% 3.5; four damage 80% 2.7 / 97% 3.6. The 80% ceiling of FIXED is the priest's voyria, which the
engine's spec gives.

## Coming classleads

- **#360 TAILSMASH / SWIPE follow-up** (coming): no code of ours sends TAILSMASH any more (a shield is
  BLASTed, also on the limb keys since 2026-12-18), so nothing would use the follow-up; on the live day capture `AB TAILSMASH` and `AB SWIPE`.
- **#433 ENMESH on a prone target gives `enmeshed`** (coming): no change expected (the tracker maps it, 017).
- **#345 PIERCE THE VEIL**, **#358 PURSUIT**: no code of ours.

## The old guide's kill notes (no source; kept for the planned routes)

The three routes below came from a player guide, not the records. Their numbers ("4 hits break a limb", "Base devour time: 10 seconds", "Under 5 seconds") are UNVERIFIED; the record says a devour under SIX seconds cannot be interrupted (1561).


### Primary Kill: Prone Bite (Damage)
```yaml
type: damage
summary: Prep limbs, break torso and legs, bite prone target for massive damage

prerequisites:
  - Prep both legs and torso
  - Apply sensitivity via dragoncurse
  - Have breathstorm active for bonus damage

steps:
  1: "Prep torso and both legs with rend/dragoncurse/breathgust"
  2: "Apply sensitivity via DRAGONCURSE SENSITIVITY"
  3: "Place BREATHSTORM for additional damage"
  4: "Break TORSO (increases prone bite damage)"
  5: "Break LEG"
  6: "Break LEG (target now prone)"
  7: "BITE (massive damage to prone target)"
  8: "BITE again if needed"

damage_amplifiers:
  - sensitivity: "From dragoncurse"
  - broken_torso: "Increases prone bite damage"
  - breathstorm: "Ongoing room damage"
  - undeaf_roar: "If target undeaf, roar deals more"

notes: |
  Torso break is critical for maximizing bite damage.
  Sensitivity should be applied before biting.
  Breathstorm adds passive damage during combo.
```

### Primary Kill: Devour (Execute)
```yaml
type: execute
summary: Swallow target whole - speed based on broken limbs

prerequisites:
  - Multiple broken limbs reduce devour time
  - Base devour time: 10 seconds (a guide; UNVERIFIED)
  - Under SIX seconds it cannot be interrupted by paralysis or a knockdown (record 1561)

steps:
  1: "Prep torso, one arm, and both legs"
  2: "Break TORSO"
  3: "Break ARM"
  4: "Break LEG"
  5: "Break LEG"
  6: "DEVOUR <target>"

devour_mechanics:
  base_time: "10 seconds"
  reduction: "Each broken limb reduces time"
  unstoppable: "Under 5 seconds cannot be stopped except leaving room"
  preferred_vs: "Targets who don't die to damage easily"

notes: |
  More difficult and telegraphed than bite route.
  Preferred method vs high-health/artifact-tanky opponents.
  Execute properly and it's extremely difficult to avoid.
```

### Alternative Kill: Affliction Lock
```yaml
type: affliction
summary: Stack lock afflictions via dragoncurse and rend venoms

steps:
  1: "Apply asthma via rend venom"
  2: "Apply slickness via rend venom"
  3: "Apply anorexia via rend venom"
  4: "Apply paralysis via DRAGONCURSE PARALYSIS"
  5: "Apply impatience via DRAGONCURSE IMPATIENCE"
  6: "Apply weariness via DRAGONCURSE WEARINESS"
  7: "Once locked, BITE or DEVOUR as required"

required_afflictions:
  - asthma: "blocks smoking"
  - slickness: "blocks applying"
  - anorexia: "blocks eating"
  - paralysis: "blocks tree"
  - impatience: "blocks focus"
  - weariness: "blocks fitness (lock aff)"

notes: |
  Most difficult route to accomplish.
  Use rend for venoms and dragoncurse for afflictions.
  Once locked, finish with Bite or Devour.
```

## Group Combat Tactics
```yaml
primary_role: "Heavy damage dealer with lyre break capability"

standard_rotation:
  1: "DRAGONCURSE <target> or DRAGONCURSE <affliction> (sensitivity/impatience/paralysis)"
  2: "REND <target> (with curare or prefarar venom)"
  3: "BREATHGUST (prone after every balance attack)"

lyre_breaking:
  blast: "Primary in-room lyre break, requires dragonbreath"
  breathstream: "Line of sight lyre break, requires dragonbreath"

key_group_abilities:
  breathstorm:
    description: "Room attack hitting all on ENEMIES list"
    duration: "Stays for 2 ticks, then needs reapplication"
    priority: "Place when enemies coming to engage"
    notes: "Only one breathstorm per room - make sure it's YOURS"

  breathstream:
    description: "Line of sight attack"
    effects: "Breaks shields, breaks lyre, consistent damage"
    special: "Bypasses Timewell and Retardation defenses"

  roar:
    description: "Damage attack"
    effect_undeaf: "More damage if target undeaf"
    effect_deaf: "Less damage but undeafs them"
    blocked_by: "Magi vibe of silence"

recommended_venoms:
  - curare: "Paralysis for hinder"
  - prefarar: "Prefarar venom"
```

## Offensive Abilities
```yaml
# Primary Attacks
rend:
  skill: Dragoncraft
  balance: bal
  effect: "Attack with venom delivery, can target limbs"
  syntax: "REND <target>" or "REND <target> <limb>"
  limb_breaks: "4 hits to break any limb"
  notes: "Primary PvP attack"

gut:
  skill: Dragoncraft
  balance: bal
  effect: "Stronger slower attack with venom, no limb targeting"
  syntax: "GUT <target>"
  notes: "Primary hunting attack"

bite:
  skill: Dragoncraft
  balance: bal
  effect: "Massive damage to PRONE targets"
  syntax: "BITE <target>"
  amplified_by: [sensitivity, broken_torso]
  notes: "Negligible damage if target NOT prone"

# Affliction Delivery
dragoncurse:
  skill: Dragoncraft
  balance: eq
  effect: "Deliver affliction after short delay"
  syntax_unspecified: "DRAGONCURSE <target>"
  syntax_specified: "DRAGONCURSE <target> <affliction>"
  unspecified_effect: "A number of random masked afflictions (record 1573); 4.00 s equilibrium, 500 mana"
  delayed_form: "DRAGONCURSE <target> <aff> <1-10 s>: no equilibrium, only periodically, one awaiting curse a target (record 1573)"
  available_afflictions:
    - paralysis: "Max hinder option"
    - impatience: "Recommended"
    - sensitivity: "Recommended - amplifies damage"
    - asthma: "Lock component"
    - stupidity: "Disrupts curing"
    - weariness: "Lock affliction"
    - recklessness: "Blocks defensive abilities"

# Utility Attacks
roar:
  skill: Dragoncraft
  balance: eq
  effect: "Damage attack"
  syntax: "DRAGONROAR <target>"
  undeaf: "More damage"
  deaf: "Less damage, removes deafness"
  blocked_by: "Magi silence vibe"

tailsmash:
  skill: Dragoncraft
  balance: bal
  effect: "Break shield defense"
  syntax: "TAILSMASH <target>"
  notes: "Does NOT bypass prismatic barrier (lyre). Can combo with dragoncurse."

enmesh:
  skill: Dragoncraft
  balance: bal
  effect: "Parry bypass OR entangle"
  syntax: "ENMESH <target>"
  if_standing: "100% parry bypass"
  if_prone: "Entangles target"

# Breath Abilities (require dragonbreath summoned)
blast:
  skill: Dragoncraft
  balance: eq
  effect: "Break shields AND lyres, deals damage"
  syntax: "BLAST <target>"
  requires: "Dragonbreath summoned"
  notes: "Primary in-room lyre break"

breathstream:
  skill: Dragoncraft
  balance: eq
  effect: "Line of sight attack (the record names no shield or lyre strip)"
  syntax: "BREATHSTREAM <target> <direction>"
  requires: "Dragonbreath summoned"
  special: "Bypasses Timewell and Retardation"

breathstorm:
  skill: Dragoncraft
  balance: eq
  effect: "Room attack hitting all on ENEMIES list"
  syntax: "BREATHSTORM"
  requires: "Dragonbreath summoned"
  duration: "2 ticks"
  notes: "Only one per room - ensure it's yours"

breathrain:
  skill: Dragoncraft
  balance: eq
  effect: "Attack all on ground from flying"
  syntax: "BREATHRAIN"
  requires: "Dragonbreath summoned, must be flying"
  countered_by: "Shield, gives warning"

breathgust:
  skill: Dragoncraft
  balance: eq (2.50 s, 100 mana; record 1546)
  effect: "Prone target"
  syntax: "BREATHGUST <target>"
  notes: "Rides each round on the free equilibrium (dragon/002); another player's Dragon sent it every balance"

# Retardation Niche
tailsweep:
  skill: Dragoncraft
  balance: bal
  effect: "Swing tail at enemies list, chance to prone"
  syntax: "TAILSWEEP"
  notes: "Can fail, useful in retardation"

trample:
  skill: Dragoncraft
  balance: bal
  effect: "Trample all prone targets in room"
  syntax: "TRAMPLE"
  notes: "Indiscriminate - hits all prone"
```

## Defensive Abilities
```yaml
dragonflex:  # wired v4.7.134
  skill: Dragoncraft
  balance: bal (2.00s, AB 1534)
  effect: "Snap through bindings with sheer bulk"
  syntax: "DRAGONFLEX"
  automation: |
    On gaining entangled/webbed in any Dragon class, 004_Aff_gains_losses prepends
    "dragonflex" to the eqbal queue (the prone -> stand idiom) -- one action instead
    of repeated writhes; SSC writhing still backstops it. (Webbed coverage assumed
    from "snap through binds" -- confirm live.)

pierce_the_veil:
  skill: Dragoncraft
  effect: "Escape to Parthren Gare"
  syntax: "PIERCE THE VEIL"
  notes: "Primary escape method - compose yourself and return"

scales:
  skill: Dragoncraft
  effect: "Natural armor from dragon scales"
  notes: "Passive damage reduction"

flight:
  skill: Dragoncraft
  effect: "Aerial movement and evasion"
  syntax: "FLY"
  notes: "Can avoid ground-based attacks, enables breathrain"

regeneration:
  skill: Dragoncraft
  effect: "Passive health regeneration"
  notes: "Innate dragon ability"
```

## Passive Cures
```yaml
# Dragons have various innate resistances
# Specific passive cures vary by dragon color
# Generally high natural resistances as end-game class
```

## Limb Strategy
```yaml
enabled: true
primary_targets: [torso, left_leg, right_leg]

limb_mechanics:
  rend_targeted: "4 hits to break any limb regardless of health"
  torso_priority: "Broken torso increases prone bite damage"
  legs_priority: "Broken legs = prone = massive bite damage"

devour_prep:
  targets: [torso, arm, left_leg, right_leg]
  purpose: "Each broken limb reduces devour time"
  threshold: "Under 5 seconds = unstoppable"

strategy: |
  For Bite route: Prep torso and both legs.
  For Devour route: Prep torso, one arm, both legs.
  Use enmesh for parry bypass when target is standing.
  Breathgust after every attack to keep prone.
```

## Bashing (PvE)
```yaml
attack_command: "GUT <target>"
attack_skill: Dragoncraft
notes: "Gut is primary hunting attack, Rend for PvP"
battlerage_abilities:
  - gut: "Primary bashing damage"
  - rend: "Alternative attack"

golden_dragon_battlerage:  # v4.7.129 -- ataxiaBasher_goldenDragonBattlerage (basher/002, GDRAGON_BR)
  ab_data:  # Attainment, confirmed in-game 2026-07-27
    deaden:    { rage: 24, cooldown: 35.00, effect: "denizen AEON -- mental clamp, slows ALL their actions" }
    psidaze:   { rage: 28, cooldown: 41.00, effect: "denizen AMNESIA -- recurring forgets from psi sparkles" }
    psiblast:  { rage: 36, cooldown: 23.00, effect: "damage (psychic sear)" }
    overwhelm: { rage: 14, cooldown: 16.00, effect: "damage (body slam)" }
  rotation: |
    Timer-free send-side epoch stamps (ataxiaTemp.gdragonBrAt), the Psion v4.7.128 pattern.
    Priority: rage-conserve check -> in-flight pick replay -> culling reap (36+, off cd,
    not World Tree) -> DEADEN > PSIDAZE > PSIBLAST > OVERWHELM, each gated on rage floor
    + AB cooldown. CONTROL FIRST (user-directed): denizen aeon/amnesia gut incoming damage.
    BANKING rule: a control cast off cooldown but unaffordable returns "" -- the damage
    fillers are skipped so rage banks toward it (Overwhelm must not starve Aeon 14r at a time).
  stability: |
    Review-hardened (v4.7.129): (1) a pick stays PENDING (ataxiaTemp.gdragonBrPending,
    ~3s) and is replayed verbatim across the basher's 0.3s addclearfull re-queue loop --
    stamping per rebuild burned the rotation phantom-style with only the last rebuild's
    filler firing; the rotation advances only after the hold expires. (2) dragonBashing
    computes the battlerage LAZILY per branch -- the shielded+rageraze round spends rage
    on the raze and sends no battlerage, so an eager call burned a control stamp unsent.
    Both fixes are mirrored in the Psion rotation (psionBrPending + lazy brage in
    psionBashing).
  history: |
    Pre-4.7.129 Golden fell through to the generic small/large fallback: trigger 330 has no
    Golden Overwhelm fire-line, so battleRage_Timers.small never set -> Overwhelm re-sent into
    its own 16s cd every swing AND the elseif meant Psiblast NEVER fired; Deaden/Psidaze were
    wired nowhere. Same disease + cure as the Psion battlerage (class owns a timer-free rotation).
    Other colours still ride battleRage_Timers from triggers 330-332 -- audit fire-line coverage
    per colour when one becomes the active bashing class (Black keeps its dragonfear crowd branch
    in the assembler; only Golden bypasses it).
  fire_lines:  # all live-captured 2026-07-28; each landed line -> highlight + ataxiaBasher_gdragonConfirm
               # (restamps the cd from the LANDED moment, releases the in-flight pick hold).
               # v4.7.137: the control casts also record DENIZEN-STATE + emit the (BR) alert echo
               # (the battlerage-alert idiom): Deaden -> dsSetAff aeon + "AEON on <id> -- Deaden
               # landed"; Psidaze -> dsSetAff amnesia (BR_AFFS dur 30 backstop) + "AMNESIA on <id>";
               # the wear-off line resolves the mob name and dsClearAff's amnesia precisely.
    deaden: |    # trigger highlighting/030, bold gold (control family)
      "You psychically slam your mind into <target>'s, deadening his reactions."
    psidaze: |   # trigger highlighting/028, bold gold
      "You summon sparkles of psi energy around <target>, causing her to forget her
       actions as the sparkles distract her."
    psidaze_wears_off: |  # trigger highlighting/031, dim_grey + echoes the measured
                          # amnesia uptime vs the 41s cd (the coverage-gap question)
      "Sparkles of psi energy cease their distracting dance around <target>'s vision."
    overwhelm: | # trigger highlighting/032, bold orange_red (damage family)
      "You charge quickly at <target>, throwing your mighty form into him and sending
       him staggering back."
  crit_proc_dot: |  # trigger highlighting/029, bold deep_sky_blue (both lines; the
                    # user reserves orange -- v4.7.136; source unconfirmed: boon/affix/gear?)
    Critical strikes kindle an atrophy DoT:
    apply: "<target>'s form begins to atrophy as your attack kindles ethereal mist to
            consign him to only memory."
    tick:  "Time wreaks ruin upon <target>, deteriorating before your eyes."
  breath_echoes: |  # trigger highlighting/034 (live-captured 2026-07-28; source
                    # unconfirmed -- boon/affix?). Breath attacks echo with a rider:
    psionic (bold orchid, denizen CLUMSINESS): "An echo of psionic breath assails
      <target>, forcing him to stumble clumsily around."
    flaming (bold tomato, denizen heal-INHIBIT): "An echo of flaming breath strikes
      <target>, scorching him and inhibiting his natural healing."
    frigid (bold cyan, denizen AEON): "An echo of frigid breath chills <target>,
      slowing her movements to a crawl."
    venomous (bold green_yellow, plague of WEAKNESS): "An echo of venomous breath rots
      the corpse of <target>, afflicting her with a plague of weakness."
  trample_lines: |  # live-captured 2026-07-28
    action (flavor, untriggered): "Contracting your powerful hindquarters and extending
      your wings backward, you raise your front legs, towering over your surroundings.
      You slam your feet back upon the ground, recklessly crushing everyone in your path."
    rampage_proc: "Iron-sharp claws rip and tear into all around you as your draconic
      bulk tramples over your puny lessers in a monstrous frenzy."
      -> trigger highlighting/033: bold orange_red + ataxiaBasher_dragonRampageProc()
         restamps the 40s proc cd from the LANDED moment and releases the trample hold.
         The game wraps it before "frenzy."; until v4.7.436 the pattern ended in
         "frenzy\.$" and never fired. It now matches the first row's start only.
    rampage_damage: "Damage dealt: 7618 (physical cutting)." (barrow bat, 2026-10-22)
  tailsweep_lines: |  # live-captured 2026-10-22
    action (flavor, untriggered): "You whip your huge, sinuous tail in a circle, knocking
      your enemies off their feet."
    sweep_proc: "Your draconic muscles flex like steel coils as you continue your sweep,
      demolishing any puny foes who happen to be in the path of your rampaging tail."
      -> trigger highlighting/072 (v4.7.436): bold orange_red + ataxiaBasher_dragonSweepProc()
         restamps the 30s proc cd from the LANDED moment and releases the tailsweep hold.
         Wraps after "happen to be in"; the pattern is the first row's start.
    sweep_damage: "Damage dealt: 18970 (physical blunt)." (barrow bat, 2026-10-22)
  live_capture_wishlist:
    - "Organ Piercer vitals-strike line"
    - "Psiblast fire line (wire into ataxiaBasher_gdragonConfirm; 331_Battlerage_Large.lua:80's
       draconic-gaze psychic line is likely it -- verify in Golden form, then move it to a
       confirm trigger)"
    - "Deaden aeon wear-off line (measure aeon uptime like the psidaze recovery does)"
    - "RESOLVED: the atrophy DoT is gear, not class (depthswalker.md, 'The atrophy DoT is gear, not class'): ~178 a tick, decaying"
    - "RESOLVED: 332's 'rummage...deadening it' line is Psion's -- Golden's Deaden line differs
       (captured above), so 332's Psion dispatch stands"

basher_round:  # v4.7.438, user: "It should be Blast or Incantation or Jab or Rend or Gut"
  rule: "ONE attack per round -- the first that applies"
  order:
    - "breathstorm: Krenindalan Storm, once in each room, 400+ mana (summon first if the breath is down; v4.7.442)"
    - "incantation: Spark Extant claimed, 2+ denizens, willpower above 5% (v4.7.440; a tailsweep/trample still in its hold replays first)"
    - "tailsweep / trample: Draconic Sweep / Rampage proc ready at 2+ denizens (the whole round)"
    - "blast: the weave on (bash blast, or Might of Sycaerunax). Breath up: blast;summon (Might: blast). Breath down: summon;blast;summon (Might: summon;blast) -- SUMMON IS OFF-EQ (the user's trait, v4.7.439), so a downed breath never costs the blast"
    - "incantation: bash incant, willpower above 5%"
    - "wield dirk;jab: aconfig jab, or the incantation at 5% willpower or less (jab needs a dirk in hand)"
    - "whip: aconfig wot"
    - "rend: Organ Piercer claimed"
    - "gut: otherwise"
  shield_round: "the same blast command (summon first if the breath is down), then the battlerage; never the AoE"
  history: "v4.7.434-437 sent blast WITH a balance swing (blast;gut). Replaced by this rule."

basher_toggles:
  bash incant: "A TOGGLE (no argument; the wizard listed `<on|off>` until v4.7.446). Use INCANTATION (willpower, EQUILIBRIUM) instead of GUT. At 5% willpower or less a round JABS instead -- read per round since v4.7.437 (the old prompt code rewrote jabBash/dragonIncant and never undid it, so a character jabbed for good)"
  aconfig jab: "A TOGGLE. WIELD DIRK;JAB instead of gut (v4.7.438) -- see basher_round for the order"
  aconfig wot: "A TOGGLE. WHIP instead of gut; turns jab off"
  bash blast on/off:
    default: on
    effect: |
      The BLAST round (one attack per round since v4.7.438): breath up -> "blast <tar>;summon <ele>";
      breath down -> "summon <ele>;blast <tar>;summon <ele>" (summon is off-eq, v4.7.439). Might of
      Sycaerunax drops the trailing summon. Element per colour via getDragonBreath() (Blue = ice).
      Turn off for trash mobs / low willpower.
      Gate: ataxia.defences.dragonbreath. Shielded hits always blast to break the shield regardless of this toggle.
      Might of Sycaerunax overrides the toggle (and the jab/whip exclusion) -- see mnemosyne_boons.

mnemosyne_boons:
  might_of_sycaerunax:  # v4.7.130, dragonMightSycaerunax flag (M.BOON_FLAGS since v4.7.447 + BOON CLAIM intercept)
    effect: "Draconic BLAST does +25% damage and the breath weapon PERSISTS -- no resummon needed after use"
    ab_blast: "BLAST <target>: 4.00s of equilibrium, strips shield and/or lyre, requires summoned breath (AB 1544)"
    basher: |
      ataxiaBasher_dragonBashing drops the ";summon <ele>" from BOTH the blast weave
      (breath up -> "blast <t>;<primary>") and the shielded reblast ("blast <t>;<bal>")
      while the flag is up. Breath fully down still summons once -- the boon keeps it
      from there. Colour-agnostic (any dragon in the tower). Standard boon-flag
      lifecycle: claim intercept / BOONS-row trigger re-latch / cleared on run start+end.
  draconic_rampage:  # v4.7.133, dragonRampage flag (M.BOON_FLAGS since v4.7.447 + BOON CLAIM intercept)
    effect: "TRAMPLE deals a large amount of cutting damage to ALL denizens in the room; 40s proc cooldown"
    ab_trample: "TRAMPLE: room-wide, 2.75s of balance (AB 1564); off-proc it only hits prone targets"
    basher: |
      ataxiaBasher_dragonRampagePick (basher/002): at 2+ denizens (Mnemosyne
      _denizenCount, the Kai Choke gate) with the 40s proc ready, the round's balance
      swing becomes TRAMPLE -- the eq blast weave still rides beside it, the
      battlerage still rides, and shield-break rounds skip it (break the shield
      first). Send-side 40s stamp + the v4.7.129 in-flight hold; the proc line
      (trigger highlighting/033) restamps the cooldown from the LANDED moment.
  draconic_sweep:  # v4.7.434, dragonSweep flag (M.BOON_FLAGS since v4.7.447 + BOON CLAIM intercept)
    effect: "TAILSWEEP deals a large amount of blunt damage to ALL denizens in the room; once every 30s"
    basher: |
      ataxiaBasher_dragonSweepPick (basher/002): the Rampage shape -- 2+ denizens, 30s
      proc ready, send-side stamp + 3s in-flight hold, shield-break rounds skip it.
      ataxiaBasher_dragonAoePick owns the balance slot for both boons: a round in its
      hold replays first; when both are ready TAILSWEEP goes first (it can prone the
      room, and a plain trample also hits prone targets). The proc line (trigger
      highlighting/072, v4.7.436) restamps the cooldown from the LANDED moment.
  might_of_sycaerunax_blast_priority: |  # v4.7.434, user: "use blast as much as possible"
    With the boon up, the blast weave ignores `bash blast off` and rides beside EVERY
    round (jab and whip setups too). Since v4.7.438 the blast is the WHOLE round (see
    basher_round); v4.7.434-437 paired it with a balance swing. BLAST is equilibrium
    and the balance swing is balance, so both still go in the same round.
    INCANTATION ALSO USES EQUILIBRIUM (user, v4.7.435): a round that blasts (the weave
    with breath up, or the shield-break reblast) swings GUT in place of incantation.
    A round without a blast keeps the incantation.
  krenindalan_storm:  # v4.7.442, dragonKrenindalan flag (M.BOON_FLAGS since v4.7.447 + BOON CLAIM intercept)
    effect: "Each BREATHSTORM tick deals unblockable damage to all denizens in the room while we stay"
    ab_breathstorm: "BREATHSTORM (AB 1548): room, 3.50s of balance, 400 mana, requires summoned breath"
    basher: |
      User: "We should do this in every room". ataxiaBasher_dragonStormPick (basher/002): the
      first round in each room is BREATHSTORM (`summon <breath>;breathstorm` if the breath is
      down), before Spark Extant and the tailsweep/trample procs. Keyed on gmcp.Room.Info.num,
      stamped at send, 3s in-flight hold, and a 10s floor between casts (a tower room number
      can change on a LOOK -- the Depthswalker distortion lesson, v4.7.266). Needs 400 mana.
      Shield rounds blast first.
    lines: |  # trigger highlighting/073 (v4.7.443) -> ataxiaBasher_dragonStormMark(refused)
      cast (GOLDEN only; other colours differ, not captured): "Drawing a mighty breath to fill
        your lungs, you crane your neck backwards and send a screaming volley of psi-infused
        vapour into the air." -- matched up to "backwards"; releases the in-flight hold.
      refused (no colour word, should serve every colour): "Clouds of draconic fury already
        exist here." -- marks the room AND restarts the 10s floor (the room key may be wrong).
      Without a cast line the send stamp + 3s hold expiry still work. Open: the other colours'
        cast lines, and the tick line (damage per tick).
  terror_of_the_skies:  # v4.7.447, mnemTerrorSkies flag (M.BOON_FLAGS + BOON CLAIM intercept)
    effect: "Non-boss denizens cannot track or chase you"
    swarm_tactics: |
      User: "As dragon we can leave without them tracking which is like roll hide and maklak's
      promise". mnemosyne/009 treats it like Roll Hide (S._shedsPursuers): the panic at the panic
      floor, the recovery re-move, the pull step-out, and no indoor icewall. Its move is a plain
      step (S._shedCmd), not a tumble; ice still tumbles; a flying panic lands first. It does not
      shed the ripple's boss: S._bossHere() (a known M.run.boss in the room) switches it off.
  spark_extant:  # v4.7.440, dragonSparkExtant flag (M.BOON_FLAGS since v4.7.447 + BOON CLAIM intercept)
    effect: "INCANTATION hits all enemy denizens in the room and costs 33% less willpower"
    basher: |
      User: "Incantation (with boon) > Tail > Trample > Blast". ataxiaBasher_dragonSparkPick
      (basher/002): at 2+ denizens and willpower above 5% the round is incantation, before the
      tailsweep/trample procs and the blast. ataxiaBasher_dragonAoeHeld runs first, so a queued
      tailsweep/trample is never dropped with its cooldown already stamped. Shield rounds still blast.
  organ_piercer: |  # v4.7.438, dragonOrganPiercer flag (M.BOON_FLAGS since v4.7.447 + BOON CLAIM intercept)
    "Your draconic rend ability now has a 3% chance to strike your target's vitals,
    dealing a large amount of unblockable damage." User-directed: REND replaces GUT as the
    last swing in basher_round while it is claimed.
```

## Fighting Against This Class
```yaml
priority_cures:
  - sensitivity: "EAT KELP - reduces their massive bite damage"
  - paralysis: "EAT BLOODROOT - they dragoncurse this for hinder"
  - impatience: "EAT GOLDENSEAL - common dragoncurse target"
  - broken_legs: "APPLY RESTORATION - prevents prone setup"
  - broken_torso: "APPLY RESTORATION - reduces bite damage"
  - prone: "STAND - must avoid prone bites"

dangerous_abilities:
  - bite: "Massive damage when PRONE with sensitivity/broken torso"
  - devour: "Execute that speeds up with broken limbs"
  - breathstorm: "Persistent room damage"
  - breathstream: "LOS attack that bypasses Timewell/Ret"
  - blast: "Breaks shield AND lyre"
  - enmesh: "Parry bypass OR entangle"
  - breathgust: "Free action prone"

avoid:
  - "Being prone with sensitivity and broken torso"
  - "Having 4+ broken limbs (fast devour)"
  - "Standing in their breathstorm"
  - "Letting them build momentum"
  - "Static parrying (enmesh bypasses)"

devour_counter:
  under_5s: "Cannot stop except leaving room"
  over_5s: "Various counters available"
  prevention: "Don't let multiple limbs break"

recommended_strategy: |
  PRIORITY: Don't get prone with sensitivity + broken torso.
  Cure sensitivity immediately - it amplifies bite massively.
  Restore broken legs ASAP to avoid prone setup.
  Restore broken torso to reduce bite damage.
  Watch for dragoncurse - often delivers paralysis/impatience.
  If they prep 4 limbs, they're going for devour.
  Devour under 5 seconds is unstoppable - flee before that point.
  Breathstorm stays 2 ticks - leave room or accept damage.
  Their breathstream bypasses Timewell and Retardation.
  Blast breaks both shield AND lyre - have backup defense.
  End-game class with high power - be prepared for burst.
```

## Implementation Notes
```
Triggers to watch for:
- "rends you" - limb prep or venom
- "rends your *" - specific limb being prepped
- "guts you" - venom delivery
- "bites you" - DANGER if prone
- "dragoncurses you" - affliction incoming (delayed)
- "breathgust" - prone incoming
- "breathstorm" - room damage active
- "breathstream" - LOS attack
- "blast" - shield/lyre break
- "enmesh" - parry bypass or entangle
- "begins to devour" - EXECUTE starting, track time
- "roars" - damage attack
- "tailsmash" - shield break attempt

GMCP considerations:
- Track gmcp.Char.Afflictions for afflictions
- Track limb damage percentages
- Dragon color affects breath element
- Devour timing is critical to track

Edge cases:
- Rend takes 4 hits to break limb REGARDLESS of health
- Bite damage negligible if NOT prone
- Broken torso increases bite damage
- Sensitivity increases bite damage
- Devour under 5 seconds = unstoppable
- Breathstream bypasses Timewell and Retardation
- Blast breaks lyre, tailsmash does NOT
- Enmesh: parry bypass if standing, entangle if prone
- Breathgust is FREE action - use after every attack
- Only one breathstorm per room
- Roar blocked by Magi silence vibe
- Pierce the Veil = escape to Parthren Gare

Limb Break Count for Rend:
- 4 targeted rends = broken limb (any limb)

Devour Time Reduction:
- Base: 10 seconds
- Each broken limb reduces time
- Under 5 seconds = cannot be stopped

Attack Priority (1v1):
1. Dragoncurse sensitivity/impatience/paralysis
2. Rend with curare/prefarar
3. Breathgust after every attack
4. Break torso -> legs -> bite OR
5. Break torso -> arm -> legs -> devour
```


## RED DRAGON: SCORCH applies INHIBIT (v4.7.266)

`SCORCH <target>` -- **AB 2299 (Attainment), 18 rage, 25.00s cooldown, denizens only**, and the AB
states the effect outright: *"Gives denizen affliction: Inhibit."* Fire line captured live:

```
You blacken <target>'s flesh with a quick blast of flame, slowing <his/her> healing process.
```

Trigger `denizen_attacks_misc_lines/027` does two things with it, and both matter:

1. **Records `inhibit` on the denizen** (`ataxiaBasher_BR_AFFS.inhibit`, the same state Monk
   Ripplestrike and the Infernal Necrotic Aura proc apply). That stops a second inhibit being spent
   on a mob that already carries one -- and inhibit is one of the four PHYSICAL triggers for
   **Depthswalker `chrono degenerate`** (v4.7.265), so a scorching dragon sets up an aeonic cash-in
   for a Depthswalker in the party.
2. **Announces it on PT** when `ataxia.settings.raid.enabled`, because a healing-inhibit the party
   cannot see is a healing-inhibit the party re-applies.

**It is in no rotation.** `GDRAGON_BR` is Golden-specific, so there is no red-dragon battlerage
rotation to add it to and scorch remains a MANUAL cast. Building one is the open item.

### Answering a self-heal

```
Swallowing the morsel, a monstrous hellhound crouches low, seeming invigorated.
```

A denizen that eats a corpse **returns to full health** (user-confirmed), which is precisely what
inhibit is for. Trigger `denizen_attacks_misc_lines/028` scorches the healer by name on that line,
with a 25s cooldown of its own -- **not** the shared battlerage cooldown, which masked the check
when it was first written and let the break-back test pass against reverted code. Highlighted
`indian_red`, deliberately not the orange family (reserved).

## Timings and our artefacts (v4.7.494)

Every equilibrium cost in this file is a BASE cost (AB or wiki) unless a line says whose. Ours is that
base x0.85 (the Aldar Diadem, worn at all times); the factors and our readings are in
`kb/mechanics/balance-and-queueing.md`, "Our speed factors", and the code reads them through
`ataxia_eqFactor` (`misc_scripts/033_Artefacts.lua`). Server-queued rounds already wait for the real
equilibrium, so only a comment, a doc or a timer that sizes a wait needs the factor.

## Dossier

Not yet written. No strengths, weaknesses, delays or knowledge items have been summarised for this class: a summary here needs a reading of this doc and its `kb/` pages with a source on every bullet, and nothing is invented.
