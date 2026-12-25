# Infernal

## Metadata
- **Type**: Knight
- **Combat Style**: Limb | Affliction (depends on spec)
- **Difficulty**: Medium
- **Lock Affliction**: Weariness (blocks FITNESS, a typed command rather than a passive: 46 sends in one of Mystor's logs; "Your body is too weary to perform such a feat.")

## Skills
```yaml
Malignity:
  description: "Demonic hyena companion, archery, and aggressive combat abilities"
  components:
    - Hyena Companion: "Trainable demonic beast with Maul attack (30s cooldown)"
    - Archery: "Longbow, Crossbow, Darkbow for LOS (line of sight) combat"
    - Combat Buffs: "Battlecry (stun), Fury (+2 str), Fitness (cure asthma)"
  key_abilities: [Infestation, Belch, Battlecry, Fury, Putrefaction]

Oppression:
  description: "Hellforge system - profane weapons/armor with necromantic power"
  components:
    - Hellforge: "Core mechanic for channeling/investing abilities"
    - Armor Channels: "Max 2 active - Relentless, Conqueror, Bloodlust, etc."
    - Weapon Investments: "Replace venoms - Exploit, Torture, Torment, Punishment"
  resource: "Life essence (not personal health drain)"
  key_abilities: [Gravehands/Tyranny, Quash, Cripple, Vivisect, Agony]

Weaponmastery:
  description: "Combat with various weapon specializations"
  specs: [DWC, DWB, SnB, 2H]
  key_abilities: [DSL, Raze, Impale, Disembowel, Vivisect, Devastate]
```

## Specializations (Weaponmastery)
```yaml
DWC (Dual Wield Cutting):
  weapons: [scimitar, scimitar] or [longsword, longsword]
  style: Fast attacks, double venom application, limb breaking
  strength: Speed, venom stacking, faster limb prep
  kill_routes: [vivisect (primary), damage]

DWB (Dual Wield Blunt):
  weapons: [mace, mace] or [flail, flail]
  style: Limb breaking, double breaks per attack
  strength: Best limb prep, breaks through parry

SnB (Sword and Board):
  weapons: [longsword, shield] or [broadsword, shield]
  style: Impale/stun combos, defensive
  strength: Damage mitigation, reliable disembowel

2H (Two-Handed):
  weapons: [bastard sword] or [warhammer]
  style: Fractures, devastate, high damage
  new_2026_10_23: "RETALIATE (Weaponmastery 157); no detail or AB yet (kb/changes/2026-10-23_classleads.md)"
  strength: Best damage, passive para cure, strips rebounding/shield
  kill_routes: [vivisect, disembowel, damage, cleave/skullcrush]
```

## Two-Handed Mechanics (2H Spec)
```yaml
fracture_system:
  description: "2H relies on accruing fractures on opponent"
  types:
    torn_tendons:
      target: legs
      effect: "Less likely to leave room, periodic lethargy"
    wrist_fractures:
      target: arms
      effect: "Periodic clumsiness"
    cracked_ribs:
      target: torso
      effect: "Periodic sensitivity, reduced sip amount"
    skull_fractures:
      target: head
      effect: "Increased sip balance time (most deadly)"

skull_fracture_sip_times:
  0: "5s"
  1: "6s"
  2: "7s"
  3: "8s"
  4: "9s"
  5: "10s"
  6: "11s"
  7: "11s"

battlefury_focus:
  speed:
    effect: "More damage, quicker balance recovery"
    fractures: "Single fracture/tendon"
  precision:
    effect: "Less damage, slower recovery"
    fractures: "TWO fractures/tendons"

perceive:
  syntax: "BATTLEFURY PERCEIVE <target>"
  effect: "Shows fracture levels AND which limb is being parried"
  cost: "Requires battlefury balance but does not use it"
  usage: "Use every time you regain battlefury balance"

devastate_mechanics:
  description: "Converts fractures/tendons into limb breaks"
  wrist_fractures:
    2: "Level 1 break BOTH arms"
    4: "Level 2 break BOTH arms"
    6+: "Level 3 break BOTH arms"
  torn_tendons:
    2: "Level 1 break BOTH legs"
    4: "Level 2 break BOTH legs"
    6+: "Level 3 break BOTH legs"
  stacking: "If limb already broken, devastate raises it a level"
  example: "1 broken leg + 4 tendons + devastate = level 3 + level 2"

weapon_choice:
  bastard_sword:
    pros: ["Single venom strikes", "More damage"]
    cons: ["More hits to break limbs"]
  warhammer:
    pros: ["Faster balance", "Bonus limb damage", "3-4 hits to break"]
    cons: ["Less overall damage"]
    note: "Must learn proficiency in Hashan"
```

## Oppression Mechanics (Hellforge System)

### Core Concept
Hellforge allows Infernals to forge and profane weapons/armor at the Lord of Evil's temple, binding necromantic abilities to equipment.

```yaml
hellforge:
  location: "Lord of Evil's temple"
  resource: "Life essence (costs essence, not personal health)"
  types:
    channeled: "Armor-based abilities - max 2 active at once"
    invested: "Weapon-based abilities - replaces venoms"
```

### Armor Channels (Max 2 Active)
| Channel | Effect | Usage |
|---------|--------|-------|
| **Relentless** | Immunity to fear effects (affliction received but ineffective) | Always on for bashing |
| **Conqueror** | Balance and a surge of health at each adventurer we slay; health, and no balance, at each DENIZEN (ABADMIN 2837) | Always on for bashing |
| **Bloodlust** | Kills restore health/mana and cure afflictions | PvP sustain |
| **Pitiless** | Strike enemies upon your death; victims go to Halls of Finality | PvP revenge |
| **Anguish** | Causes periodic suffering to enemies; faster respawn via Halls | PvP pressure |

**Recommended Bashing Config**: Relentless + Conqueror

**Who sends them (v4.7.860):** the login (20 s later), and the start of a hunt when the game's two lines have not come since the last class change or
death (`ataxiaBasher_channelTry`, basher/005; trigger 843 reads `Your relentless drive for the dominion of the one true Lord consumes you.` and
`The weak shall serve beneath the whip and all shall bend the knee.`). It waits for a quiet room: a channel costs 3.00 s of balance (BASE). **It does not ask for
balance**, against ABADMIN 2837 ("Pre checks: balance, equilibrium"): PITILESS ran behind six ARCs that got "You must regain balance first." (ANOTHER PLAYER, the log
below, 3530-3545). It is not sent at
the class change: it is an aggressive act, and the game refuses a class switch for 8 minutes after one (HELP 4.4.6). DEF does not list a channel. One
queued chain raised both at one balance cost (ANOTHER PLAYER, `kb/raw/logs/2026-12-17_tabethys_infernal-vs-priest_loss_cbL3jC.txt:2423-2429`).
Only two can be active, and **a third one takes the place of one**: with both up, HELLFORGE CHANNEL PITILESS gave "Your relentless drive regresses to less extreme
levels." and "The pitiless fury of Evil descends upon you." (the same log, 3544-3545). Trigger 843 reads both, and the next hunt sends the two again. The line that
ends Conqueror is not captured. Whether a death, a class change or Dragonform ends one is not known (live check 985). For the maintainer only: which two is
each player's own choice.

### Weapon Investments
See [Venoms & Hellforge Investments](#venoms--hellforge-investments) section for full details.

| Investment | Affliction | Best Use |
|------------|------------|----------|
| **INVEST TORTURE** | Haemophilia | Builds bleeding; Agony heals at 100+ bleeding (it does not ask for haemophilia itself; the line "... feeds upon the blood of X" proves the bleeding, not the affliction) |
| **INVEST EXPLOIT** | Paranoia + Weariness | Softlock pressure, block Fitness |
| **INVEST TORMENT** | Healthleech (confusion when he already has it) | Each drain buys US a cure (AGONY), once in 12 s |
| **INVEST PUNISHMENT** | Scaling damage | Finish low-health targets |

**Since 2026-10-23 (Weaponmastery 101):** with dual blunt, an invest can be appended to the end of a relevant blunt attack, inline. The syntax is not given. Our DWB still sends `hellforge invest <x>` as its own command (`dwb/001`:424-432; kb/CONFLICTS.md #48). An invest counts before the expend of the same hit, and that stays (classlead 20, developer): so TORMENT plus a FLAIL expend on the head of a prone victim fractures the skull at once, because the flail asks for healthleech (ABADMIN 2101). Our prone loop uses two morningstars, which ask for an unblind victim. No alias calls the `idwb_*` functions today, so this is not built. **New Oppression ability: ACCUSATION** (Oppression 152), no detail yet.

### Passive Abilities (Oppression)
```yaml
relentless:
  effect: "Immunity to fear effects (affliction received but ineffective)"
  type: passive

unswayed:
  effect: "Damage resistance while wearing hellforged armor"
  type: passive

agony:                     # ABADMIN 2844; needs the hellforged weapon in hand
  strike: "heals us when the victim bleeds 100+; at 200+ it also cures one of our afflictions"
  healthleech: "when the healthleech WE gave drains its victim we lose one affliction, at most once in 12 s"
  early_torment: "so TORMENT early in a fight is a cure each 12 s, with no bleeding needed"
  against_one: "cure healthleech early; his cure line is in kb/afflictions/class-cures.md, Passive cures (trigger 030)"
  type: passive
```

### Hands and blades in a hunt (v4.7.860, the readiness check q37)

- **Dual Cutting needs two ids.** `wield left scimitar;wield right scimitar` names one blade twice, and the second is refused ("You are already wielding
  that."): one hand empty, half of the blows, each RAZESLASH refused (OURS, `kb/raw/logs/ours/2026-11-06_120238_Aegoth.log:1104-1138`).
  `ataxia.getWeapon` (misc_scripts/022) gives the saved slot, else two different ids from the inventory in GMCP, else from the last `levi setup weapons scan`.
- **A lost blade comes back.** Trigger 842 reads the two refusals ("You must be wielding two scimitars or battleaxes to use this ability.", "You have no
  scimitars or battleaxes in your hands!"); `ataxiaBasher_knightDisarmed` (basher/002) empties both hands, wields both and sends GRIP, on a hunt only, with both arms
  whole and balance and equilibrium up, once in 5 s. The other specs had theirs before: triggers 213, 377 and basher/015.
- **MASTERY is an ability of Dual Cutting** (ABADMIN 553): the login sends `mastery on` for that spec. `blademastery` in the defence profile is better: the game
  then raises it again by itself.
- **The hyena** stays where she was at a class switch. The start of the next hunt calls her in a quiet room (`ataxiaBasher_infernalStart`, basher/005).

## Hyena Companion System (Malignity)

### Training Stats
| Stat | Effect |
|------|--------|
| **Stamina** | Increases hyena health |
| **Speed** | Faster attacks and movement |
| **Strength** | More power and carrying capacity |

### Commands
```yaml
management:
  - HYENA ASSESS: "Check hyena status"
  - HYENA RECALL: "Call hyena to you"
  - HYENA SANCTUARY: "Send hyena to safety"
  - HYENA TRAIN <stat>: "Train Stamina/Speed/Strength"
  - HYENA REPORT: "Get status report"
  - HYENA FEED RAT: "Feed your hyena"

combat:
  - ORDER HYENA SLAY <target>: "Attack target"
  - ORDER HYENA MAUL <target>: "Direct attack (30s cooldown)"
  - ORDER HYENA HUNT: "Set to hunting mode"
  - ORDER HYENA FLEE: "Order retreat"

utility:
  - HYENA SEEK <target>: "Find target"
  - HYENA FOLLOW <target>: "Track someone"
  - HYENA TRACK: "Hunt down target"
  - HYENA SCENT: "Detect presence"
  - HYENA STARTLE <target>: "Interrupt target"
  - HYENA RETRIEVE <item>: "Fetch items"
  - HYENA DELIVER <item> TO <target>: "Bring items"
```

### Maul Attack

**It rides EVERY round (v4.7.152).** HYENA MAUL is a *pet order* -- it costs none of our
balance or equilibrium, so the only thing limiting it is its own cooldown. It used to be
baked INSIDE each spec's swing string, which meant every round that replaces the swing
silently dropped it: Tyranny rounds, Arc rounds, shielded-without-rageraze rounds, and
**Dual Blunt, which never had it at all**. It is now hoisted into its own rider prefixed
to every branch.

The single exception is a **shielded** denizen: the maul would splash off the shield and
burn the full 30s cooldown for nothing, so it holds the ~3s until the shield lapses --
skipping there is what *maximises* landed mauls.

**No hyena (2026-12-24)**: no answer for 30 s of rounds (12 or more) -> the order stays out for 300 s and we say so once (`ataxiaBasher_petAsk`,
`basher/001`; the Runewarden's FALCON RAKE the same). "Too far away" or one answer clears the count.

**Out of range**: `Your hyena is too far away for you to command like that.` -> trigger
`373_Hyena_Too_Far` recalls her when the fight is over (`basher/005`, `ataxiaBasher_petStrayed`: the falcon's recall took 2.97 s of
equilibrium, OURS, 2026-12-23; the hyena's is not measured) AND releases
the maul cooldown -- the order never landed, so charging a full 30s for it would waste
uptime.

**Highlighted** (v4.7.154, in trigger 367 itself -- these patterns already match there, so
a separate highlight trigger would be a duplicate-pattern trap). Three states, three
colours, none in the orange family (reserved):

| Line | Colour |
|---|---|
| `You command your hyena to maul <t>.` | dark_sea_green (intent, nothing landed yet) |
| `A daemonic hyena lets loose a wooping cackle as she lunges at <t>...` | **chartreuse bold** (the free damage) |
| `A daemonic hyena snarls as she hurls herself at <t>...` | **chartreuse bold** (same, other variant) |
| `You cannot yet order your hyena to maul another foe.` | dim_grey (still on cooldown) |

Cooldown starts from **our own command line** (`You command your hyena to maul <target>.`)
as well as the hyena's attack line, so a missed pet line cannot desync it; the safety
timer added in v4.7.148 is the final backstop.

```yaml
maul:
  cooldown: "30 seconds"
  syntax: "ORDER HYENA MAUL <target>"  # manual/pet-command form
  basher_form: "hyena maul <target>  # NO 'ORDER' prefix — prepended to the spec bash string when ataxiaBasher.hyenaMaulReady (002_Class_Bashing.lua:2078)"
  usage: "PVE ONLY - not effective in PVP combat"
  tracking: "Cooldown tracked in basher/005_Falcon_Cooldowns.lua (ataxiaBasher.hyenaMaulReady)"
  triggers:
    cooldown_start: "A daemonic hyena snarls as she hurls herself at"
    cooldown_end: "You may command your hyena to maul your foes once more."
    on_cooldown: "You cannot yet order your hyena to maul another foe."
```

## Archery (Malignity - LOS Combat)

Used for **Line of Sight** combat when not in the same room as target.

### Weapon Types
| Weapon | Characteristics |
|--------|-----------------|
| **Longbow** | Standard ranged, more accurate |
| **Crossbow** | Higher damage, less accuracy |
| **Darkbow** | Superior accuracy (preferred) |

### Usage
```yaml
syntax: "SHOOT <target> <direction>"
example: "SHOOT enemy north"
usage: "LOS combat only - when not in same room as target"
accessories: ["Quiver", "Aiming skill"]
```

## Universal Combat Concepts

### Salve Balance Pressure (Limb Combat)
```yaml
description: |
  Core mechanic for all limb-based kill routes.
  Like "lock" for affliction combat, salve pressure is the
  foundation of limb combat strategy.

salve_balance:
  cooldown: "4 seconds"
  shared_by: [Restoration, Mending, Caloric]

curing_limb_breaks:
  level_1_break: "Restoration (4s salve balance)"
  level_2_break: "Restoration (4s) + Mending (4s) = 8 seconds minimum"

victim_priority: |
  Most players prioritize restoration on legs (to stand up).
  This creates predictable salve usage we can exploit.

the_exploit: |
  Break leg → they restoration (4s balance down) → can't mending yet
  They're prone for at least 8 seconds while curing the leg.

  Use epteth/epseth venoms to inflict MORE level 1 breaks.
  Each break demands another restoration application.
  Stack salve demands faster than they can cure = overwhelm.

the_math: |
  8 second prone window ÷ ~2 second attacks = ~4 attacks
  That's enough attacks to break remaining limbs while they can't stand.
```

## Kill Routes

### Two-Handed: Vivisection
```yaml
type: execute
summary: Stack 6+ tendons and 4+ fractures, devastate, upset, vivisect

prerequisites:
  - All four limbs must be at least level 1 breaks
  - Target must be prone

standard_setup:
  tendons: "6+ torn tendons"
  fractures: "4+ wrist fractures"

steps:
  1: "Stack torn tendons by hitting legs"
  2: "Stack wrist fractures by hitting arms"
  3: "At 6+ tendons, 4+ fractures: DEVASTATE LEGS <target>"
  4: "BATTLEFURY UPSET <target> (prones them)"
  5: "Target now has level 3 leg breaks - lots of time"
  6: "DEVASTATE ARMS <target> (level 2 arm breaks)"
  7: "VIVISECT <target>"

alternative_setup:
  description: "With less tendons"
  tendons: "4 torn tendons"
  fractures: "4 wrist fractures"
  steps:
    1: "Break one leg with weapon"
    2: "DEVASTATE LEGS (makes level 3 + level 2)"
    3: "DEVASTATE ARMS"
    4: "VIVISECT"
```

### Two-Handed: Disembowel
```yaml
type: execute
summary: Use tendons + torso prep for double disembowel

prerequisites:
  - 6+ torn tendons for double disembowel window
  - Torso damage for kill confirmation
  - Target must be prone

mechanics:
  double_disembowel: "With 6+ tendons, can disembowel TWICE after devastate/upset"
  torso_requirement: "Experienced fighters watch for torso break - hide it"

steps:
  1: "Prep one leg and torso to near-break"
  2: "Stack 6+ torn tendons"
  3: "BATTLEFURY SPEED/HEW LEG with epseth venom"
  4: "Target cures shriveled limb, then applies restoration (extra time)"
  5: "Break torso with epseth"
  6: "DEVASTATE LEGS/UPSET"
  7: "IMPALE"
  8: "DISEMBOWEL"
  9: "IMPALE"
  10: "DISEMBOWEL"
  11: "If needed, follow with TAINT or ARC"

torso_hiding_tip: |
  Most will parry head, leaving torso open.
  Cracked ribs: 1) Decreases sip amount, 2) Ticks sensitivity.
  High cracked ribs = guaranteed kill (low sips + sensitivity).
```

### Two-Handed: Damage Kill
```yaml
type: damage
summary: Use high 2H damage output to kill through health

steps:
  1: "Stack cracked ribs (reduces sip effectiveness, gives sensitivity)"
  2: "Stack skull fractures (increases sip balance time)"
  3: "Continue dealing damage while they can't heal effectively"
  4: "Kill through sustained damage"

synergy: "Cracked ribs + skull fractures = can't sip enough, can't sip often enough"
```

### Two-Handed: Cleave/Skullcrush
```yaml
type: execute
summary: Head-focused route with skull fractures

steps:
  1: "Focus attacks on head"
  2: "Stack skull fractures"
  3: "CLEAVE or SKULLCRUSH when conditions met"

notes: "Most will parry head - may need to feint or outplay parry"
```

### Standard Kill: Disembowel (Limb-Based)
```yaml
type: limb
summary: Break both legs and an arm, then disembowel for instant kill

prerequisites:
  - Target must be prone
  - Both legs broken (level 2)
  - One arm broken (level 2)

steps:
  1: "Prep limbs - focus legs first, then arm"
  2: "Knock target prone"
  3: "DISEMBOWEL <target>"

required_limbs:
  left_leg: 2
  right_leg: 2
  left_arm: 2  # or right_arm
```

### Alternative Kill: Behead (Limb-Based)
```yaml
type: limb
summary: Break head to level 3 (mangled), then behead

steps:
  1: "Focus all damage on head"
  2: "Get head to 200% (level 3 mangled)"
  3: "BEHEAD <target>"

required_limbs:
  head: 3
```

### DWC: Vivisect (Primary Kill Path)
```yaml
type: limb
summary: Break all 4 limbs to level 1+ (withered), then vivisect

prerequisites:
  - All four limbs at level 1+ break (withered/damaged state)
  - Note: Does NOT require prone (unlike disembowel)

finisher:
  command: "VIVISECT <target>"
  cooldown: "4.00 seconds equilibrium"
  effect: "Instant kill, bypasses starburst tattoo resurrection"
```

#### DWC Dispatch & Systems
```yaml
# All gate on ataxia.vitals.knight == "Dual Cutting" (v4.7.102; was positional charstats[4] == "Spec: Dual Cutting")
systems:
  infernalDWCVivisect:
    alias: "zz (First Attack)"
    scope: "3-limb: both arms + focus leg"
    file: "dwc/001_Infernal_DWC_Vivisect.lua"
  infernalDWC2LVivisect:
    alias: "xx (Second Attack)"
    scope: "2-limb: right arm + left leg only (faster execute)"
    file: "dwc/002_Infernal_DWC_Vivisect_2L.lua"
    flee_gate: "Halts entirely when BOTH of the player's own arms are broken (ataxia_selfLimbBroken) so SLC handles fleeing/parry (002:933-935)"
  infernalGroupLockAttack:
    alias: "Group (154_Group)"
    scope: "Group true-lock: pure dsl v1/v2, class-aware final lock aff via getLockingAffliction()"
    file: "dwc/002_Infernal_Group_Lock.lua"
  infernalPFOffense:
    alias: "Prefarar (dwc/001_Prefarar alias)"
    scope: "Deafness/damage offense: RAZE -> UNDEAF -> KILL via rsl/dsl prefarar + battlecry/arc"
    file: "dwc/004_Infernal_Prefarar.lua"

# Main-dispatch priority order (infernalDWCVivisect, 001:955-1063) — fixed:
dispatch_priority:
  1: "VIVISECT - all 4 limbs broken (level 1+) -> dismount;vivisect"
  2: "DAMAGE KILL - target health <=40% -> quash <t>;arc <t> (config.damageKillThreshold=40, a fresh ASSESS of this target: ataxia_targetHealthRead, class_things/008; issue #179). With equilibrium down and no shield it is arc <t> alone on the balance queue (infernalDWC.finisher, 2026-12-18). Overrides EXECUTE/PREP/RIFTLOCK."
  3: "RIFTLOCK - target used RESTORE -> lock down (anorexia/slickness/addiction + curare)"
  4: "EXECUTE - undercut (prone+break) -> DSL right arm epteth/epseth"
  5: "PREP - build limb damage + PREP cascade afflictions"

rebounding_shield_razing:
  behavior: "Before any DSL, if target has rebounding or shield the system razes via 'rsl <t> <venom>' (or 'raze <t>' if no legal venom) and returns (001:1095-1160)"
  hellforge_rule: "RSL cannot carry hellforge investments (exploit/torture/torment) — falls back to a regular venom (usually curare)"

nausea_gated_prep:
  rule: "No limb is targeted during PREP until nausea is stuck (parry bypass). selectLimbTarget() returns nil without nausea."
  on_parry: "A parry (infernalDWC.onParry) clears nausea and re-selects the limb target (001:781-808,935-944)"

knight_send_helper:
  fn: "knightSendAttack(cmd) — shared knight send; gates on target being in ataxia.playersHere, appends ';engage <target>' until the game's line sets `engaged` (trigger 137; at most one that ran in 2 s, `ataxiaRoundMark`, ataxia/015), uses 'queue addclear freestand' (001, the one send site of every Infernal spec). The round shim (ataxia/003) makes the chain one server alias: 'Round delivery' below"
```

**The damage kill needs a reading (issue #179).** It fires on a health reading of the present target, not older than `ataxia_targetHealthRead` allows. The readings come from our ASSESS (with Health Inspector the round carries it), the hyena's scent and a party call. Without Health Inspector the round sends no ASSESS: type `assess <target>` yourself, or the kill waits for the hyena or the party.

**Artefacts and the damage kill (2026-11-13).** `damageKillThreshold = 40` (QUASH + ARC; `dwc/001`:167, :259, :892 and `dwc/002_..._2L`:165, :245, :851) is a damage finisher, not a game execute. It came with the first script (b1bfd12e, 2026-01-20) with no log, so it counts no artefact. Our Stygian pendant (+6% critical chance, reference size) can move it, and the Logosian Gauntlets (+3 STR) can if ARC scales with strength (not confirmed). Change it only from our own measured kill hits: `docs/my-artefacts.md`, "The damage-kill thresholds".

#### Understanding Break Levels
```yaml
level_1_break:
  sources:
    - "Epteth venom (arm break level 1)"
    - "Epseth venom (leg break level 1)"
    - "Epteth/epseth break the LEFT limb first, then the right, whatever limb the DSL aims at; one mending application (or the tree) cures each (Mystor's logs, 2026-10-11)"
  effect: "Limb is 'withered' - counts for vivisect requirement"
  cure: "Single restoration application (4s salve balance)"

level_2_break:
  sources:
    - "Physical limb damage reaching 100%+"
    - "Undercut on prepped leg"
  effect: "Limb is 'broken/crippled' - also counts for vivisect"
  cure: "Restoration (4s) + Mending (4s) = 8 seconds minimum"

key_insight: |
  Epteth and epseth venoms give level 1 breaks to non-targeted limbs!
  This means a single DSL with epteth/epseth can affect multiple limbs:
  - Physically breaks the targeted limb (level 2)
  - Applies level 1 break to opposite arm (epteth)
  - Applies level 1 break to opposite leg (epseth)
```

#### DWC Timing
```yaml
attack_balance: "1.8 - 2.1 seconds per DSL"
attacks_per_window: "~4 DSLs in 8 second prone window"
undercut_salve_lock: "4 seconds (forces restoration, blocks mending)"
```

#### Optimized Two-Attack Kill (Undercut + DSL)
```yaml
summary: |
  The fastest vivisect route - only 2 attacks after prep phase.
  Uses battleaxe undercut for prone + break, then scimitars for final break.

prerequisites:
  - Both arms prepped to 90%+
  - Left leg prepped to 90%+

execute_sequence:
  step_0:
    weapon: "Battleaxe"
    action: "UNDERCUT <target> left leg"
    investment: "HELLFORGE INVEST EXPLOIT"
    effects:
      - "Breaks left leg (level 2)"
      - "Prones target"
      - "4 second salve lock (forces restoration, blocks mending)"
      - "Target is effectively locked for 4 seconds"
    note: "EXECUTE step-0 undercut is treated as prone + break + 4s salve lock (code header 001_Infernal_DWC_Vivisect.lua:62; dispatch echo prints '[prone + break]')"

  step_1:
    weapon: "Scimitars (DSL)"
    action: "DSL <target> right arm epteth epseth"
    effects:
      - "Breaks right arm (level 2 from physical damage)"
      - "Epteth gives level 1 to LEFT ARM"
      - "Epseth gives level 1 to RIGHT LEG"
    result: "All 4 limbs now at level 1+ → VIVISECT"

  kill:
    action: "VIVISECT <target>"
    condition: "All 4 limbs at level 1+"

why_this_works: |
  1. Undercut breaks leg + 4s salve lock
  2. DSL with epteth/epseth on right arm:
     - Physically breaks right arm (level 2)
     - Epteth poisons left arm (level 1)
     - Epseth poisons right leg (level 1)
  3. Result: 4 limbs broken in just 2 attacks!

timing_window: |
  - Undercut: ~2s balance + 4s salve lock on target
  - DSL: ~2s balance
  - Total window: ~4s before they can mending
  - That's enough for DSL + vivisect
```

#### Strategy: Two-Limb Prep (vs weaker opponents)
```yaml
summary: Prep 2 limbs to near-break, then execute break sequence

prep_phase:
  1: "Prep leg to near-break (DO NOT BREAK YET)"
  2: "Prep other limb to near-break (DO NOT BREAK YET)"

execute_phase:
  3: "DSL leg with delphinium - breaks leg, prones target, forces restoration"
  4: "DSL prepped limb with epteth + epseth - breaks it + inflicts more lvl 1 breaks"
  5: "Continue DSL with epteth/epseth - overwhelm salve balance"
  6: "VIVISECT when all 4 limbs level 1"
```

#### Strategy: Three-Limb Prep (vs most opponents)
```yaml
summary: Prep 3 limbs to near-break, then execute break sequence

target_limbs:
  - left_leg: "Primary undercut target"
  - left_arm: "Prep for backup"
  - right_arm: "DSL target with epteth/epseth"

prep_phase:
  1: "Prep left leg to 90%+ (DO NOT BREAK YET)"
  2: "Prep left arm to 90%+ (DO NOT BREAK YET)"
  3: "Prep right arm to 90%+ (DO NOT BREAK YET)"

execute_phase:
  4: "UNDERCUT left leg - breaks leg, 4s salve lock"
  5: "DSL right arm with epteth/epseth - breaks + gives level 1 to left arm and right leg"
  6: "VIVISECT - all 4 limbs at level 1+"

why_three_limbs: |
  Provides redundancy if target mends during prep.
  With 3 prepped, undercut + single DSL is enough for vivisect.
```

#### RIFTLOCK Mode (Counter to RESTORE)
```yaml
trigger: "Target uses RESTORE ability (heals all limbs)"
detection: "<target> crackles with blue energy that wreathes itself about his limbs."

strategy: |
  When target uses RESTORE, all limb progress is lost.
  Switch to riftlock mode to punish them and prevent further use.

riftlock_goal:
  - "Break arms (prevents rifting herbs)"
  - "Stick anorexia (prevents eating)"
  - "Stick slickness (prevents applying salves)"
  - "Stick addiction (eating triggers cooldown)"
  - "Maintain paralysis (prevents tree)"

execute_sequence:
  # If left arm not broken yet: DSL left arm with kalmia/vardrax (break arm + asthma + addiction)
  # Once left arm broken: ALWAYS pair curare on v2, cycling v1 through the affliction_priority below.
  step_1:
    action: "DSL left arm with kalmia/vardrax"
    effect: "Break left arm + asthma + addiction"

  step_2_onward:
    action: "DSL with v1 = slike -> gecko -> vardrax, v2 = curare (always)"
    effect: "Stick anorexia, then slickness, then addiction; maintain paralysis"

affliction_priority:
  # Once left arm broken, v1 cascades (whichever is not yet stuck):
  v1_choices:
    - "slike (anorexia) - blocks eating"
    - "gecko (slickness) - blocks applying"
    - "vardrax (addiction) - eating triggers cooldown"
  v2_constant: "curare (paralysis) - always"

exit_condition: "Manual exit or target dead"
```

#### Parry Bypass (Knight Mechanic)
```yaml
method: "Stick nausea on target"
effect: "Nausea prevents effective parrying"
usage: "When target is parrying your prep limb, stick nausea first"
```

#### Limb Tracking
```yaml
# Uses lb[target].hits["limb"] format for limb damage tracking
# NOT tLimbs - use Romaen's limb counter format

access_pattern:
  left_leg: 'lb[target].hits["left leg"]'
  right_leg: 'lb[target].hits["right leg"]'
  left_arm: 'lb[target].hits["left arm"]'
  right_arm: 'lb[target].hits["right arm"]'
  head: 'lb[target].hits["head"]'
  torso: 'lb[target].hits["torso"]'

damage_percentage: "lb[target].hits['<limb>'] tracks 0-100%+"
break_threshold: "100% damage = level 2 BREAK/broken (config.breakThreshold=100; isArmBroken/isLegBroken return true at >=100)"
prep_threshold: "90% = prepped/ready (config.prepThreshold=90)"
near_break_detect: "infernalDWC.wouldBreakLimb(limb): damage + 2*slashDamage >= breakThreshold (treats near-break limbs as prepped to avoid accidental breaks)"

# NOTE: DWC's only limb kill route in code is VIVISECT (all 4 limbs level 1+).
# The disembowel route is a 2H/standard-limb path and is NOT part of the DWC dispatch.
```

## Combat Preparation
```yaml
infestation:
  skill: Malignity
  effect: "Afflicts ENEMIES with one affliction every 10 seconds (wiki: 'varying ailments', never a duplicate)"
  notes_2026_10_11: "NO LONGER GIVES IMPATIENCE (user). An Infernal has no impatience source at all now."
  usage: "Start of battle"
  notes: "Won't lock as 2H, but helps hinder opponent"

gravehands:
  skill: Oppression
  effect: "Sometimes stops non-Mhaldorians from leaving, balance penalty"
  usage: "FIRST action in group combat from any necromancer"
  syntax: "HANDS OF THE GRAVE"

belch:
  skill: Malignity
  effect: "Makes EVERYONE else in room weak from hunger"
  syntax: "BELCH"
  warning: "Very deadly - use chivalrously"
```

## Venoms & Hellforge Investments

**Sources:** [Venom (Skill)](https://wiki.achaea.com/Venom_(Skill)), [Oppression](https://wiki.achaea.com/Oppression)

### Standard Venoms (Weaponmastery ENVENOM)

#### Cure Herb Reference
| Herb | Afflictions Cured |
|------|-------------------|
| **kelp** | clumsiness, healthleech, weariness, asthma, sensitivity, parasite |
| **ginseng** | nausea, haemophilia, addiction, darkshade, flushings, lethargy, scytherus |
| **goldenseal** | stupidity, impatience, depression, sandfever, epilepsy, dizziness, dissonance, shyness |
| **lobelia** | recklessness, vertigo, spiritburn, tenderskin, loneliness, claustrophobia, masochism, agoraphobia, hypochondria |
| **ash** | confusion, hypersomnia, hallucinations, paranoia, dementia, crescendo |
| **bellwort** | timeloop, justice, lovers, peace, pacified, generosity, indifference, diminished |
| **bloodroot** | paralysis |

#### Venom → Affliction → Cure Reference
| Venom | Affliction | Cure | Combat Use |
|-------|------------|------|------------|
| **curare** | paralysis | bloodroot | Venomlock, prevent tree |
| **kalmia** | asthma | **kelp** | Softlock, block smoking |
| **xentio** | clumsiness | **kelp** | Kelp stack, 33% miss chance |
| **euphorbia** | nausea | **ginseng** | Block parry, enable limb prep |
| **gecko** | slickness | **kelp** | Softlock, block salves |
| **slike** | anorexia | **kelp** | Softlock, block eating |
| **prefarar** | sensitivity (or removes deafness) | **kelp** | Damage amplification |
| **vardrax** | addiction | **ginseng** | Riftlock helper, eating triggers cooldown |
| **delphinium** | sleep | wake/insomnia | Sleeplock, prone via leg break |
| **epseth** | crippled leg (level 1) | mending | Limb pressure |
| **epteth** | crippled arm (level 1) | mending | Limb pressure |
| **voyria** | voyria (sip damage) | antidote | Lock aff for healers |
| **eurypteria** | recklessness | **lobelia** | Lock aff for Depthswalker |
| **digitalis** | shyness | **goldenseal** | Mental stack |
| **larkspur** | dizziness | **goldenseal** | Mental stack |
| **monkshood** | disloyalty | **smoke valerian** | Hinder loyalty-based abilities |
| **aconite** | stupidity | **goldenseal** | Mental stack, focus bait |
| **darkshade** | darkshade (light allergy) | **ginseng** | Hinder targeting |
| **notechis** | haemophilia | **ginseng** | BITE ONLY: it cannot envenom a weapon (venom_notechis_1299); Agony synergy |
| **sumac** | none: DAMAGE only | n/a | (wiki Venom (Skill): "minor damage to adventurers and denizens"; it gives no affliction) |
| **vernalius** | weakness | **kelp** | Hinder physical actions |
| **oleander** | blindness | smoke | Hinder targeting |
| **colocasia** | blindness + deafness | smoke + deafness | Full sensory denial |
| **loki** | random affliction | varies | Unpredictable pressure |

### Hellforge Investments (Oppression)
Investments **replace venoms** on weapons with Oppression effects. Only the main hand weapon can be invested.

| Investment | Affliction | Cure | Notes |
|------------|------------|------|-------|
| **INVEST TORTURE** | haemophilia | **ginseng** | Builds bleeding for the Agony heal (100+ bleeding, kb/classes/infernal.md) |
| **INVEST EXPLOIT** | weariness + paranoia | **kelp + ash** | Two affs at once, blocks Fitness |
| **INVEST TORMENT** | healthleech | **kelp** | Sustained damage, confusion if already has healthleech; its drain cures US (Agony, above) |
| **INVEST PUNISHMENT** | scaling damage | n/a | More damage on wounded targets |

### Focus Lock Venom Strategy (PREP Phase)
Implemented cascade in `infernalDWC.selectVenoms()` / `selectVenomsV3()` (001_Infernal_DWC_Vivisect.lua:554-631,687-760). **Curare is always on v2**; v1 cascades. Nausea is FIRST (parry bypass gate — no limb targeting until nausea sticks). torture/haemophilia is NOT used in prep.

**PREP Cascade (v2 = curare always)** — v1 advances as each stalls:
1. euphorbia → nausea (target 51%)
2. xentio → clumsiness (target 33%)
3. torment → healthleech (target 33%) - hellforge
4. kalmia → asthma (target 33%)
5. gecko → slickness (target 50%)

**FOCUS LOCK (once slickness ≥50%)**
- v1 = slike (anorexia), v2 = exploit (weariness + paranoia, hellforge)

**STUPIDITY PUSH (once anorexia + weariness stuck)**
- v1 = aconite (stupidity, **goldenseal**), v2 = exploit

**GOLDENSEAL STACK (once stupidity stuck)**
- v1 = eurypteria (recklessness), v2 = larkspar (dizziness)

### Venom Strategy by Goal
```yaml
for_softlock:
  venoms: [kalmia, gecko, euphorbia]
  goal: "Block eating, smoking, salves"

for_venomlock:
  venoms: [curare, kalmia, gecko, euphorbia]
  goal: "Softlock + paralysis blocks tree"

for_truelock:
  venoms: [curare, kalmia, gecko, euphorbia, slike]   # sumac removed: damage only, no impatience
  goal: "Venomlock + the class lock affliction. An Infernal cannot give impatience (no venom does, and infestation no longer does), so focus stays open unless a teammate supplies it"

for_limb_pressure:
  venoms: [epseth, epteth, delphinium]
  goal: "Break limbs, prone with delphinium"

for_damage_amp:
  venoms: [prefarar, colocasia]
  goal: "Sensitivity + haemophilia for Agony healing"
```

### DWC Dual Blade Mechanics
```yaml
dual_blade_setup:
  left_hand: "MAIN sword - can use HELLFORGE INVEST"
  right_hand: "OFF-HAND sword - uses normal ENVENOM only"
  note: "Only the main sword (left hand) can be invested"

syntax: "DSL <target> <limb> <venom1> <venom2>"
```

### DWC DSL Venom Combinations
```yaml
# Limb Pressure Phase
for_breaking_legs:
  combination: [delphinium, delphinium]
  timing: "When both legs prepped and ready to prone"
  effect: "Break leg + force sleep (strips insomnia, then gypsum, then sleeps)"

for_limb_overwhelm:
  combinations:
    - [epteth, epteth]   # Double arm break
    - [epseth, epseth]   # Double leg break
    - [epteth, epseth]   # Mixed arm+leg break
  timing: "After first leg broken to overwhelm salve balance"
  effect: "Stack limb damage faster than they can restore"

# Affliction Building Phase
for_lock_building:
  combinations:
    - [curare, euphorbia]   # Paralysis + Anorexia (via nausea)
    - [curare, kalmia]      # Paralysis + Asthma
    - [gecko, kalmia]       # Slickness + Asthma
    - [aconite, slike]      # Stupidity + Weariness (mental stack + lock)
  timing: "When prepping softlock/venomlock"

for_truelock_finish:
  combinations:
    # (Two pairs built on "sumac = impatience" were removed 2026-10-11: sumac only does damage, and
    # no venom gives impatience. An Infernal has NO impatience source -- infestation used to give it
    # and no longer does (user, 2026-10-11).)
  timing: "When softlocked and pushing for truelock"

# With Hellforge Investments
investment_plus_venom:
  note: "Investment on MAIN sword + venom on OFF-HAND sword"
  per_dsl: "You get: Investment effect (main) + 1 venom (off-hand)"
  examples:
    - invest: exploit      # Main sword: Paranoia + Weariness
      venom: curare        # Off-hand: Paralysis
      result: "3 afflictions per DSL (para + paranoia + weariness)"
    - invest: exploit      # Main sword: Paranoia + Weariness
      venom: epteth        # Off-hand: Arm break
      result: "Limb damage + 2 afflictions (paranoia + weariness)"
    - invest: torture      # Main sword: Haemophilia
      venom: epteth        # Off-hand: Arm break
      result: "Limb damage + bleed for Agony healing"
    - invest: torment      # Main sword: Healthleech
      venom: prefarar      # Off-hand: Sensitivity
      result: "Damage amplification combo"

investment_decision_logic:
  use_exploit: "When softlocked (has anorexia + asthma + slickness) and no weariness"
  use_torture: "When target already has haemophilia (for Agony passive)"
  use_torment: "When focused on damage output"
  use_punishment: "When target is low health (scaling damage)"

no_investment_mode:
  note: "Without investment, both swords use normal venoms"
  syntax: "DSL <target> <limb> <venom1> <venom2>"
  example: "DSL enemy left_leg curare kalmia"
```

## Offensive Abilities
```yaml
# Weaponmastery - General
slash:
  skill: Weaponmastery
  balance: bal
  effect: "Basic attack with cutting weapon"
  damage_type: cutting
  syntax: "SLASH <target>"

raze:
  skill: Weaponmastery
  balance: bal
  effect: "Strip shield or rebounding"
  syntax: "RAZE <target>"

impale:
  skill: Weaponmastery
  balance: bal
  effect: "Impale target, prevents movement"
  syntax: "IMPALE <target>"
  notes: "SnB spec, also used in 2H disembowel combo"

disembowel:
  skill: Weaponmastery
  balance: bal
  effect: "Instant kill if legs and arm broken, target prone"
  syntax: "DISEMBOWEL <target>"

vivisect:
  skill: Weaponmastery
  balance: bal
  effect: "Instant kill if all four limbs at least level 1"
  syntax: "VIVISECT <target>"
  requirement: "All limbs level 1+ broken"

# Two-Handed Specific
battlefury_focus:
  skill: Weaponmastery
  balance: battlefury
  effect: "Set speed or precision for next attack"
  syntax: "BATTLEFURY FOCUS <SPEED/PRECISION>"
  inline: "since 2026-12-07 SPEED/PRECISION can be the last word of a weaponmastery attack (OVERHAND MAKARIOS CURARE SPEED); kb/raw/announcements/battlefury_inline_2026-12-07.txt. Our basher sends it inline only."
  speed: "More damage, faster balance, 1 fracture"
  precision: "Less damage, slower balance, 2 fractures"

battlefury_perceive:
  skill: Weaponmastery
  balance: battlefury
  effect: "See fracture levels and parried limb"
  syntax: "BATTLEFURY PERCEIVE <target>"
  notes: "Requires but doesn't consume battlefury balance"

battlefury_distract:       # record 2071 (kb/raw/abadmin/weaponmastery_distract_2071.txt)
  skill: Weaponmastery
  balance: "battlefury, 2.00 s; no other"
  effect: "Stops an act that takes intense focus, for instance a BEHEAD or a SHATTER. Not what the game calls unstoppable (a devour; classlead #100)"
  syntax: "BATTLEFURY DISTRACT <target>"
  ours: "Algedonic.distractChannel (algedonic_defense_1.0/003), v4.7.563: sent past the queue when somebody beheads or reaves us (triggers 659 and 692) while WE are a Two Handed knight. No log has a reave, or the game's answer to DISTRACT"

battlefury_upset:
  skill: Weaponmastery
  balance: bal
  effect: "Prone target"
  syntax: "BATTLEFURY UPSET <target>"

devastate:
  skill: Weaponmastery
  balance: bal
  effect: "Convert fractures/tendons to limb breaks"
  syntax: "DEVASTATE <LEGS/ARMS> <target>"
  conversion:
    2: "Level 1 both limbs"
    4: "Level 2 both limbs"
    6+: "Level 3 both limbs"

hew:
  skill: Weaponmastery
  balance: bal
  effect: "Two-handed attack targeting limb"
  syntax: "HEW <limb> <target>"

# Malignity
entropy:
  skill: Malignity
  balance: eq
  effect: "Causes damage over time"
  syntax: "ENTROPY <target>"

infestation:
  skill: Malignity
  balance: eq
  effect: "Afflicts enemies every 10 seconds"
  syntax: "INFESTATION"

taint:
  skill: Malignity
  balance: eq
  effect: "Followup damage"
  syntax: "TAINT <target>"

arc:
  skill: "Weaponmastery (general, every Knight spec; corrected 2026-12-02, it said Malignity)"
  balance: "4.75 s BASE; with a target 3.00 s BASE (kb/raw/abadmin/weaponmastery_arc_552.txt)"
  effect: "WITHOUT a target it damages everyone in the room, allies too. With a target, only that person."
  syntax: "ARC [<venom>] / ARC <target> [<venom>]"
  notes: >
    In a group use ARC <target>. On 2026-12-02 an ally's ARC ("Agathon swings his weapon in a wide arc.") came five times and hit
    us each time: 1,313, 1,313 and 1,599, and two that our Shield of Absorption took. It paralysed Titonus, Aegoth, Talo and
    Makaeyla on our side, as well as three enemies, and killed our leader at 11:04:03.91
    (kb/raw/logs/ours/2026-12-02_105932_Aegoth.log).

# Soulspears (Group)
soulspears:
  skill: Malignity
  balance: eq
  effect: "Instantly raises gravehands, shatters shield, deals damage"
  syntax: "SOULSPEAR <target>"
  notes: "Very useful in group combat"

# Oppression
tyranny:
  skill: Oppression
  balance: eq
  effect: "Summon gravehands, prones non-Mhaldorians"
  cost: "3% life essence"
  syntax: "HANDS OF THE GRAVE"

quash:
  skill: Oppression
  balance: bal
  effect: "Hand-strike removing magical shields + damage"
  syntax: "QUASH <target>"

cripple:
  skill: Oppression
  balance: bal
  effect: "Break two limbs simultaneously"
  syntax: "CRIPPLE <target>"
  notes: "Accelerates vivisect setup"

exterminate:
  skill: Oppression
  balance: eq
  effect: "Clear plant life from room"
  cost: "5% essence (scales on repeat)"
  syntax: "EXTERMINATE"

rampage:
  skill: Oppression
  balance: bal
  effect: "Chase fleeing enemies"
  syntax: "RAMPAGE <target>"
  notes: "Instant with gravehands present"

predator:
  skill: Oppression
  balance: eq
  effect: "Detect targets across planes via oppressive gaze"
  syntax: "PREDATOR <target>"

desecration:
  skill: Oppression
  balance: eq
  effect: "Sever devotional rites from locations"
  syntax: "DESECRATE"

# Malignity Combat
battlecry:
  skill: Malignity
  balance: eq
  effect: "Stun target"
  cooldown: "4s equilibrium"
  syntax: "BATTLECRY <target>"
```

## Defensive Abilities
```yaml
fitness:
  skill: Weaponmastery
  effect: "Passively cures asthma"
  cures: [asthma]
  blocked_by: [weariness]
  trigger: "Automatic when asthma is gained"

putrefaction:
  skill: Malignity
  effect: "Liquefies skin - increases blunt and cutting resistance"
  syntax: "PUTREFACTION"
  notes: "Always have this up"

weathering:
  skill: Malignity
  effect: "Adds one point of CON"
  syntax: "WEATHERING"

resistance:
  skill: Malignity
  effect: "Resistance to magical damage"
  syntax: "RESISTANCE"

gripping:
  skill: Malignity
  effect: "Hold weapons tightly"
  syntax: "GRIPPING"
  notes: "Also attach fist sigils for safety"

swiftmount:
  skill: Malignity
  effect: "VAULT without using balance"
  syntax: "VAULT <mount>"
  notes: "Access to MOUNTJUMP and FLY with legendary mounts"

# Oppression Passives
relentless:
  skill: Oppression
  effect: "Immunity to fear effects (affliction received but ineffective)"
  type: passive

unswayed:
  skill: Oppression
  effect: "Damage resistance while wearing hellforged armor"
  type: passive

agony:
  skill: Oppression
  effect: "See 'Passive Abilities (Oppression)' above: heal and cure by bleeding, and one cure in 12 s by our healthleech"
  type: passive

# Malignity Combat Abilities
fury:
  skill: Malignity
  balance: eq
  effect: "+2 strength temporarily"
  cooldown: "2s equilibrium"
  syntax: "FURY ON/OFF"

rage:
  skill: Malignity
  balance: none
  effect: "Cure pacifying afflictions"
  cost: "150 mana"
  syntax: "RAGE"

clotting:
  skill: Malignity
  balance: none
  effect: "Reduce bleeding"
  cost: "60 mana"
  syntax: "CLOT"
```

## Equipment Recommendations
```yaml
armor:
  best: "Fullplate armour"
  budget: ["Fieldplate", "Splintmail"]

weapons_2h:
  bastard_sword: "Default proficiency, more damage, single venom"
  warhammer: "Faster, bonus limb damage (3-4 hits vs 8), needs Hashan proficiency"

ranged:
  bow_types:
    longbow: "More accurate, less damage"
    crossbow: "Less accurate, more damage"
    darkbow: "Balanced accuracy/damage (preferred)"
  accessories: ["Quiver", "Aiming skill"]

falcon:
  abilities: "Knocks off balance, strips defenses (with talons)"
  usage: "Solo and group combat"
  commands:
    - "DROP FALCON"
    - "ORDER FALCON FOLLOW <target>"
    - "ORDER FALCON SLAY <target>"
  notes: "Attacks ENEMIES list - reorder after kills"

mount:
  benefits: ["Raises avoidance", "Harder for monks/blademasters to kill"]
  abilities: ["SWIFTMOUNT", "MOUNTJUMP", "FLY (legendary)"]
```

## Passive Cures
```yaml
fitness:
  cures: [asthma]
  blocked_by: [weariness]
  trigger: "Passive, automatic on asthma gain"

2h_paralysis_cure:
  cures: [paralysis]
  trigger: "When attacking with 2H weapon"
  notes: "2H spec only"
```

## Limb Strategy
```yaml
enabled: true

2h_strategy:
  fracture_targets:
    legs: "Torn tendons - hinders fleeing, gives lethargy"
    arms: "Wrist fractures - gives clumsiness"
    torso: "Cracked ribs - reduces sips, gives sensitivity"
    head: "Skull fractures - increases sip balance time"

  vivisect_setup:
    tendons: 6
    fractures: 4
    sequence: "Devastate legs -> Upset -> Devastate arms -> Vivisect"

  disembowel_setup:
    tendons: 6
    torso: "Prepped and broken"
    sequence: "Devastate/Upset -> Impale -> Disembowel -> Impale -> Disembowel"

standard_strategy:
  target_order: [left_leg, right_leg, left_arm]
  break_requirements:
    left_leg: 2
    right_leg: 2
    left_arm: 2
  finisher: "DISEMBOWEL <target>"
```

## Bashing (PvE)
```yaml
# Basher builds spec-specific attack strings (basher/002_Class_Bashing.lua:2082-2106)
# via ataxiaBasher_infernalBashing(), keyed on ataxia.vitals.knight (spec):
attack_skill: Weaponmastery
spec_bash_strings:
  Dual Cutting:
    raze: "razeslash <target>"   # v4.7.151: spelled out -- `rsl` is a personal
                                 # server-side alias, not a game command (same class of
                                 # bug as the old `st` vs `settarget` retarget failure).
                                 # Applied to every knight DWC branch in the basher
                                 # (Infernal/Paladin/knight/Runewarden). NOTE the PvP
                                 # dwc/ files still send `rsl <target> <venom>` -- left
                                 # alone deliberately, but verify they actually fire.
    bash: "dsl <target>"          # prepend "hyena maul <target>" when hyenaMaulReady
  Two Handed:
    raze: "splinter <target> speed"   # v4.7.452: carve when a bastard sword is wielded (basher/015); SPEED inline since 2026-12-07
    bash: "[wield <weapon>;]slaughter <target> speed"  # hyena maul rides ahead when ready
    # v4.7.455: an Indiscriminate arc round sends "wield bastard;arc" (arc needs a sword) unless
    # GMCP shows the bastard in hand. Normal rounds wield the weapon with the higher measured DPS
    # (ataxiaBasher_twoHandPick, basher/015; `bash twohand`). Since v4.7.457 crits
    # are taken out: a crit hit counts as an average non-crit hit of that weapon. Since v4.7.460
    # `(2H)` echoes report the pick, its reason and the sampling (ataxiaBasher_twoHandSay). Since v4.7.805 a knight with one of the
    # two weapons stays on it (ataxiaBasher_twoHandMissing), and the start of a hunt wields the sword when he has no hammer.
  Dual Blunt:
    raze: "fracture <target>"
    bash: "doublewhirl <target>"
  SnB (else):
    raze: "combination <target> raze smash"
    bash: "combination <target> slice smash"  # prepend "hyena maul <target>" when ready
# NOTE: there is no "BATTLERAGE SLASH"/rend path — battlerage is assembled separately
#       via ataxiaBasher_assembleBattlerage() and prepended/appended by shield state.

# Pre-Combat Legend Deck (ataxiaBasher)
# Automatically draws cards before attacking dangerous multi-target rooms
ldeck_draws:
  elite_mhun_keepers:
    count: "3+"
    cards: [Maran, Matic]
    note: "Both barrier and damage boost"
  mhun_knights:
    count_3: "Maran only"
    count_4_plus: "Maran + Matic"
  queue_command: "queue addclearfull freestand ldeck draw <card>: one rider round per card, after the class cure, replayed until its line, our balance's fall or 4 s; 0 charges or one silent hold = not drawn (since 2026-12-07, docs/legend-deck.md; the old queue add free entry was deleted by the next round)"

# Recommended Oppression Config
armor_channels:
  recommended: [Relentless, Conqueror]
  note: "Max 2 channels active at once"
  relentless: "Fear immunity - always useful"
  conqueror: "Regain balance/health on adventurer kills"

# PET SAFETY (v4.7.148, extended v4.7.169) -- the hyena must never be a target,
# but "hyena" is a SUBSTRING and not every hyena is ours
pet_safety:
  problem: |
    "a daemonic hyena" was NOT in the seeded ataxiaBasher.ownDenizens list, so it counted
    as a legitimate denizen: it appeared under "Denizens (1)" and the basher attacked it
    (seen live at 4% on the mob bar). A mauled pet turns on its owner --
    "A daemonic hyena snarls as she hurls herself at you, raking her claws across your face."
  fixes:
    - "`hyena` added to the ownDenizens default AND back-filled into existing saves
       (002_Check_For_Any_Missing_Variables), so it is excluded from targeting and auto-learn."
    - "Trigger 372_Hyena_Turned_On_Us: on the at-YOU line, while the basher is enabled,
       sends `order hyena passive` (10s debounce) -- an already-flipped pet keeps clawing
       even after the list is fixed."
    - "Trigger 367 (maul cooldown) gained a `(?!you,)` lookahead: the maul line for a real
       foe opens identically, so the at-you form was ALSO putting the maul on cooldown for
       a hit we never ordered."
  substring_collision: |
    THE KEYWORD IS A CASE-INSENSITIVE SUBSTRING (v4.7.169, ataxiaBasher_isOwnDenizen,
    basher/001_Bashing_Functions.lua:847-862). That is what lets one word cover every
    variant of a pet's name -- and it also means a REAL denizen whose name merely contains
    that word is silently shielded.

    "a slope-backed hyena" is exactly that: a genuine, killable mob protected by the `hyena`
    keyword seeded for the pet (user report 2026-07-30). Verified damage, all three ways:
      * search_targets will never pick it (genrunning/002_search_targets.lua:119,193).
      * auto-learn will never re-add it (update_stuff/003_ataxia_RoomContents_Update:108-113).
      * ataxiaBasher_purgeOwnFromTargets DELETES it from the learned target list across
        every area on the next `bash mine` add (001:368-382, called at 001:393).
    In the Mnemosyne the sweep also walks away from it: M._roomHasDenizens / M._denizenCount
    (mnemosyne/008_Explorer.lua:142-161) both skip own denizens, so a room holding only this
    mob reads CLEAR and the explorer navigates on, leaving a live aggressive denizen behind
    us. (The v4.7.169 commit message and CHANGELOG describe the symptom instead as the
    explorer COUNTING it and waiting forever while the watchdog nudges -- those two functions
    filter, so that mechanism is not what the code does. The exact stall path is UNCONFIRMED;
    the targeting damage above is not.)

    `ataxiaBasher.notOwnDenizens` is the exemption list. It is checked FIRST and WINS over
    the pet keywords (001:352-356), so "a daemonic hyena" stays protected while
    "a slope-backed hyena" is targetable. Manage with `bash notmine [add|rem] <name>`
    (aliases/.../lists/013_Not_Own_Denizens.lua), mirroring `bash mine`.

    Seeded by BACKFILL, not a default (002_Check_For_Any_Missing_Variables:163-179): existing
    saves already carry the bare `hyena` keyword, so a fresh-install default would have fixed
    nobody who hit this. Narrowing the seeded keyword to "daemonic hyena" was rejected for the
    same reason, and because it does nothing for the next collision -- the exemption list is
    general.

# Mnemosyne boons (v4.7.148)
mnemosyne_boons:
  army_of_the_dead:
    text: "When summoning the hands of the grave, you will deal damage to all denizens in the location."
    flag: infArmyOfDead   # trigger mnemosyne/039 + BOON CLAIM intercept
    basher: |
      For INFERNAL the ability is **TYRANNY**, not the literal "summon hands of the grave"
      (that phrasing is the APOSTATE branch -- see aliases/.../118_GRAVEHANDS, which
      forks on class). AB Tyranny: 3.00s of BALANCE, costs **3% life essence**, calls
      gravehands and prones non-Mhaldorians.
      Two consequences the first cut got wrong (fixed v4.7.149):
        * It spends BALANCE, so it REPLACES the swing that round -- it cannot ride
          alongside `dsl` the way an equilibrium ability can.
        * It is NOT a rotation cooldown (v4.7.148 re-cast every 20s, burning 3% essence
          each time).
      **With RESOURCEFUL held too (v4.7.162)**: that boon restores 10% of the class
      resource per denizen kill -- life essence for Infernal -- against Tyranny's 3%. The
      essence economy that justified saving it for a crowd stops applying, so the crowd
      gate drops to **1 denizen** (every room with anything in it) and the essence floor
      drops from 20% to 10%. `ataxiaBasher.infTyrannyAt` overrides both if set.
      **GRAVEBORN (v4.7.348)** -- the combo of Army of the Dead + Maliceborn + Necrotic Aura
      ("while standing in gravehands, your attacks will command them to ravage your enemies
      ... every 15 seconds") -- does the same from the other direction and applies to this
      TYRANNY path too: need 1, essence floor 10% (Maliceborn is in the recipe). The helper
      `ataxiaBasher_infGravehands` is shared with the Apostate, where the summon ALSO
      replaces the swing (it takes the equilibrium that the swing needs) and costs 350 mana;
      the mana gate and the one-shot unconfirmed-summon retry are Apostate-only. The per-room record is
      cleared at each ripple (v4.7.351): the tower reuses room numbers.
      **ITS LINES (OURS, kb/raw/logs/ours/2026-10-27_135412_Tabethys.log)**: `Raising <weapon> above your
      head, you channel the Lord's wrath through it before driving it down into the ground at your feet.`,
      then `Grisly skeletal hands thrust upwards ...` (another player's cast prints this one too). Where the
      hands stand already: `Undead hands already claw at the living in this location.`, and no balance is
      spent. It runs with the equilibrium down. Trigger 782 reads the first and the last.
      **v4.7.860 (the readiness check, q37)**: built off balance it stays in the round until our balance fell or
      one of the two lines came (`pieceDue`, 6 s); before, the next rebuild wiped it 0.3 s later and the
      room never got its hands. In a pull it goes only when its 3 s leave us above the escape line. A kept
      hit of the hit and run never carries it: the spec's swing goes (`ataxiaBasher_areaKept`).
      Cadence, corrected again in v4.7.161: **ONCE PER ROOM**. The gravehands belong to the
      room they were summoned in, so every new room can have its own -- neither once per
      session (the v4.7.149 cut used a 600s timer and skipped rooms) nor per-cooldown. The
      last-cast room number is the gate; walking somewhere new re-arms it, and a blind gmcp
      (no room num) collapses to a single "unknown" slot so we never cast every round.
      Gated on 2+ denizens (the boon's damage wants targets) and a life-essence floor
      (`ataxiaBasher.infEssenceFloor`, default 20%) -- Hellforge users regain essence at
      reduced rates, so 3% a cast is genuinely expensive.
  daemon_jaws:
    text: "The cooldown for commanding your hyena to maul a denizen is reduced by 66%."
    flag: infDaemonJaws   # trigger mnemosyne/040 + BOON CLAIM intercept
    basher: |
      The maul reset is line-driven (trigger 368), and the game simply sends that line
      sooner -- so the boon needs no help in the normal path. What DID need fixing: there
      was no safety timer at all, so a missed ready-line stranded hyenaMaulReady = false
      forever and we would silently never maul again. basher/005 now arms one
      (`ataxiaBasher.hyenaMaulCooldownSec`, 30s) and scales it to ~10.2s under the boon,
      so the backstop can never become the thing gating us. A saved `false` is made true at the login
      (001_Save_Load_Settings, v4.7.804): the timer that would end it died with the old session.

  indiscriminate:
    text: "Your Arc is now effective against denizens."
    flag: infIndiscriminate   # trigger mnemosyne/041 + BOON CLAIM intercept
    basher: |
      ARC (Weaponmastery, general -- all four specs) normally reads "Works on: Adventurers
      and room", so it is dead weight in PvE; this boon is what makes it hit denizens.
      AB: the UNTARGETED form damages everyone in the room for 4.75s of balance; naming a
      target hits only them for 3.00s -- we always want the room form.
      ataxiaBasher_knightArc swings it INSTEAD of the single-target attack (it spends the
      same balance) at 3+ denizens, tunable via `ataxiaBasher.arcAt` (the legacy
      `ataxiaBasher.infArcAt` is still read as a fallback).
      The crowd gate is the whole point: 4.75s of arc against a ~2s dsl is 2.375 normal
      swings, so at TWO denizens arc lands 2 hits where focused swinging lands ~2.4 -- a
      loss. Three is where it starts paying, and the margin widens per extra mob. The old
      default of 2 was one denizen short (corrected v4.7.244, user: "if denizens is more
      than 2 please use arc instead").
      NOT AN INFERNAL ABILITY: Arc is Weaponmastery, so this helper is called from all
      four knight bashing functions (Infernal, Paladin, Runewarden, generic/Unnamable).
      WHAT IT COSTS IN THE TOWER (OURS, 29 arcs of our Runewarden, wades of 2026-12-22 and 23): 4.40 s (7) and
      3.50 s (22, with a boon for speed), where his ordinary swing took 2.0 and 1.6 s: 2.2 swings. It dealt
      13,500 to 14,500 a use to the whole room, criticals divided back: 2.6 to 3.4 times the DPS of the swing.
      So it stays the round of a crowd, but NOT the hit of a pull or a trip that cannot pay for it (v4.7.860):
      the step out waits for its balance, in a deadly room that was 89% of our health. The rule is the one of the
      room riders, `S.hitMayCost`; on a trip the known blows of who was seen in there are asked.
      It was Infernal-only from v4.7.145 to v4.7.243 purely because Infernal was the class
      in the tower when the boon was captured -- three knights held a dead boon.
      Yields on shielded rounds (break the shield first).

  fury_of_ages:
    text: "You can now use your fury ability for 45 minutes out of every hour, and it grants an additional 4 strength and 20% faster balance recovery, but endurance costs are quadrupled under its effect."
    flag: infFuryOfAges   # trigger mnemosyne/043 + BOON CLAIM intercept
    basher: |
      Base FURY (+2 str, 500 willpower after the first daily use, 4 uses/Achaean day) is
      deliberately never automated. This boon changes the economics: 45 minutes of every
      hour, +8 more strength and 20% faster balance -- worth holding up almost permanently.
      ataxiaBasher_infFury watches ENDURANCE, since that is what the boon quadruples and
      what runs out on a long grind:
        ON  at EP >= ataxiaBasher.infFuryOnAt  (default 60%)
        OFF at EP <  ataxiaBasher.infFuryOffAt (default 25%)
      The gap is deliberate hysteresis and there is a 30s floor between toggles -- flapping
      would be worse than not using it, because each activation may cost 500 willpower.
      The game's lines confirm it (triggers highlighting/055 and 056) and GMCP says when it dropped; an
      unconfirmed on or off is asked again. The run end sends `fury off` only when the raise was OURS.
    live_capture_needed: |
      Whether the 500-willpower activation cost still applies under the boon -- if it does not,
      the 30s toggle floor could be relaxed. (The on lines are captured; the drop is GMCP's.
      The whole rule: runewarden.md, the FURY paragraph.)

  necrotic_aura:
    text: "While you are empowered by an aura of death, your attacks will infect the body of your enemy, inhibiting them from healing."
    flag: infNecroticAura   # trigger mnemosyne/042 + BOON CLAIM intercept
    basher: |
      The "aura of death" is the **DEATHAURA** defence (GMCP-tracked, raised by the bare
      `deathaura` command), so the boon turns an ordinary standing defence into a damage
      multiplier against every self-healing denizen -- exactly the mobs that otherwise
      out-heal a slow kill ("...ceases tending to his wounds").
      ataxiaBasher_infDeathaura re-raises it ONLY when GMCP says it dropped (sent again for up to 4 s
      until it ran, then a 10s hold; `pieceDue`, v4.7.809), prefixed to every round including shielded ones. Not danger-gated:
      unlike a word-balance buff it is what makes our attacks land harder and costs
      nothing per swing once standing.
    proc_line: |
      "Your sickening aura of death empowers your attack, denying vitality from suffusing
      your foe." -> trigger denizen_attacks_misc_lines/024: highlights it and records
      `inhibit` on the denizen (the same state Monk's Ripplestrike applies), so a second
      inhibit is never spent on a mob that already has one.

# QUASH -- the PvE shield answer (v4.7.149)
quash:
  works_against: "Adventurers and denizens"   # verbatim, Oppression wiki
  cost: "4.00 seconds of EQUILIBRIUM"
  effect: "Deals damage and strips magical shields"
  basher: |
    ataxiaBasher_infQuash (basher/002) fires it on shielded rounds only, with a 4s
    attempt-hold. It costs EQUILIBRIUM, so it strips the shield without spending rage (the
    standing doctrine: never use battlerage to strip shields). It is not free: the swing
    waits for its equilibrium (v4.7.553, `kb/mechanics/balance-and-queueing.md`, "An
    equilibrium rider is not free"). The balance razer (rsl for
    DWC) still runs in the same round. Toggle off with `ataxiaBasher.infQuash = false`.

# Hyena Usage
hyena:
  maul:
    cooldown: "30 seconds (~10s under the Daemon Jaws boon)"
    syntax: "HYENA MAUL <target>"
    behavior: "Free pet attack auto-prepended to the spec bash string when ataxiaBasher.hyenaMaulReady is true"
    tracking: "basher/005_Falcon_Cooldowns.lua (triggers 367-369, message-driven)"
  slay:
    syntax: "ORDER HYENA SLAY <target>"
    note: "Continuous attack mode"

# Optional Abilities
battlecry:
  usage: "Stun high-priority targets"
  cooldown: "4s equilibrium"
  syntax: "BATTLECRY <target>"

fury:
  usage: "+2 strength for tough fights"
  syntax: "FURY ON"
```

## Fighting Against This Class
```yaml
priority_cures:
  - paralysis: "Prevents tree, allows them to continue attacking"
  - weariness: "Restores your Fitness if you have it"
  - broken_limbs: "APPLY RESTORATION - prevent disembowel/vivisect setup"
  - sensitivity: "EAT KELP - from cracked ribs"
  - lethargy: "EAT GINSENG - from torn tendons"
  - clumsiness: "EAT KELP - from wrist fractures"

dangerous_abilities:
  - disembowel: "Instant kill if limbs broken"
  - vivisect: "Instant kill if all 4 limbs level 1+"
  - devastate: "Converts fractures to massive limb breaks"
  - impale: "Locks you in place"
  - soulspear: "Shatters shield, raises gravehands"

avoid:
  - "Letting both legs get broken"
  - "Being prone with broken limbs"
  - "Ignoring limb damage"
  - "Letting fractures stack (2H)"
  - "High skull fractures (sip time increases)"

vs_dwb_spec: |  # every knight with two blunt weapons: Infernal, Paladin, Runewarden, Unnamable
  PULP kills when we are PRONE with a mangled head OR five skull fractures (record 2103, 3.10 s of balance). A doublewhirl on a damaged head gives up to
  two (2098), and an expended morningstar one more when we are prone and not blind (2101). Combos came 2.30 and 2.65 s apart (an Infernal on us,
  kb/raw/logs/ours/2026-11-08_150356_Proficy.log).
  The cure is APPLY HEALTH TO HEAD: ONE fracture for an elixir balance of 4.4 to 5.9 s. So we lose that race: stand, and heal the head.
our_reaction: |  # Algedonic.skullGuard (algedonic_defense_1.0/003_Kill_Alarms), v4.7.563. Not yet seen in a fight
  From three fractures a box (one combo is left). The server applies health to the head only above 70% of our health, so between 40% and 70% (25% at five
  fractures) we put one `health to head` into its queue; under that the elixir is for our health, and an order that still waits goes out again. Prone with five, or with a mangled head: a red
  box, STAND. `.claude/projects/curing/README.md`, "A cure that the server holds back".

vs_2h_spec:
  watch_for:
    - "Fracture stacking - track torn tendons and wrist fractures"
    - "DEVASTATE incoming when fractures high"
    - "Torso prep for disembowel"
    - "Skull fractures increasing sip time"
  counters:
    - "Parry based on PERCEIVE tracking"
    - "Cure fracture effects (sensitivity, lethargy, clumsiness)"
    - "Watch torso - they're hiding prep for disembowel"
    - "2H cures paralysis when attacking - don't rely on para"

recommended_strategy: |
  Focus on keeping limbs healthy with restoration/mending.
  Parry legs to slow their prep.
  If they're 2H spec:
    - Track fracture counts (6+ tendons = danger)
    - Watch for DEVASTATE (converts fractures to breaks)
    - They cure para when attacking - don't rely on it
    - Skull fractures increase sip time dramatically
    - Cracked ribs reduce sip amount and give sensitivity
  If they're DWC spec:
    - Prioritize curing venoms quickly
  Apply weariness to block their Fitness.
```

## Implementation Notes
```
Fixed 2026-11-08, not yet run in Mudlet: the five S&B slice lines (snb/001, 006, 011-013) lost a dead paraslick
block that threw. The aliases `ila ira irl ill ito ihe isl ida ip tra bla dar` (Knight/RUNIE folder) call the retired
infernalprios* functions, and `kel` as an Infernal calls infernalpriosweariness: they are guarded, so they used to
throw and now send no attack. `ila` and `ihe` still set targetlimb and print the parry warning, and `ip` still runs its
two RUNIE Impale aliases.

Triggers to watch for:
- "You have been impaled" - need to writhe
- "Your * is damaged/broken/mangled" - track limb state
- Venom messages for DWC tracking
- Fracture messages (torn tendon, wrist fracture, cracked rib, skull fracture)
- "devastates" - major limb break incoming
- "perceives" - they're tracking your parry
- "BATTLEFURY" messages

GMCP considerations:
- Track gmcp.Char.Vitals for limb percentages if available
- Otherwise parse damage messages
- Track fracture counts via messages

Edge cases:
- 2H spec cures paralysis passively when attacking
- SnB has shield bash that can give random afflictions
- Devastate converts fractures: 2=lvl1, 4=lvl2, 6+=lvl3 BOTH limbs
- Devastate raises existing break levels
- Perceive shows parried limb - they'll adapt
- Soulspears raise gravehands instantly
- Belch affects EVERYONE in room (dangerous)
- Infestation afflicts every 10 seconds
- Falcon attacks enemies list - needs reordering after kills

Skull Fracture Sip Times:
0=5s, 1=6s, 2=7s, 3=8s, 4=9s, 5=10s, 6=11s, 7=11s

Devastate Thresholds:
- 2 fractures/tendons = Level 1 both limbs
- 4 fractures/tendons = Level 2 both limbs
- 6+ fractures/tendons = Level 3 both limbs
```


## PvE: Tyranny's room latch and shielded first contact (v4.7.193)

`ataxiaBasher_infGravehands` summons the Army of the Dead gravehands ONCE PER ROOM, keyed on
`ataxiaTemp.infTyrannyRoom`. That latch is only ever overwritten by a different room number and
is never reset -- so it must not be stamped on a round that does not actually send the command.
It now self-guards on `ataxiaBasher.shielded`, because `infernalBashing` calls it eagerly and
then discards the result on its shielded branch: before the fix, arriving in a room to a
shielded denizen meant Tyranny never fired there again for the rest of the session.


## The hyena: a recalled hyena is an ITEM on you (v4.7.284)

`HYENA RECALL` -> `You put your fingers to your lips and utter a shrill whistle.` -> the hyena
returns **to hand**. Redeploying takes two free commands, in order:

```
drop hyena
order hyena follow me
```

Both are free (no balance, no equilibrium), like `ORDER HYENA PASSIVE`.

**The four `hyena recall;order hyena follow me` pairings in the tree are INCOMPLETE** -- login 208
and 224, `genrunning/003_Engaged_Disengage.lua:271`, and the `127_HYENA_FOLLOW` alias. Each orders
an animal still sitting in inventory. Trigger `runie_dom/021_Pet_Recall_Redeploy.lua` fixes all of
them by side effect, because every one produces the whistle; it is class-keyed and shared with the
Runewarden's falcon.

Related lines already handled: the hyena maul cooldown (`basher/005_Falcon_Cooldowns.lua`, shrunk to
~10.2s by the Daemon Jaws boon) and trigger 372, our own hyena turning on us -> `ORDER HYENA
PASSIVE`.


## FURY state is confirmed, not assumed (v4.7.285)

```
Your eyes rage with fury.        -> it went up          (highlighting/055)
You're already raged with fury!  -> it was ALREADY up   (highlighting/056)
```

`ataxiaBasher_infFury` tracked fury optimistically from its own send, with a note saying to confirm
from a game line if one ever showed up. These are those lines, and both resolve to the same fact --
the second is a refusal only in wording. `ataxiaBasher_furyConfirmed` also stamps the 30s anti-flap
floor, so a confirmation cannot be followed a second later by the keeper toggling.

No fury-OFF line is captured: GMCP's defence list is the proof, and `fury off` is asked again while it shows FURY (v4.7.810).

**The keeper is shared with the Runewarden now** (v4.7.285) -- fury is that class's ability too, and
the helper had been reachable only from the Infernal round.

## Timings and our artefacts (v4.7.494)

Every equilibrium cost in this file is a BASE cost (AB or wiki) unless a line says whose. Ours is that
base x0.85 (the Aldar Diadem, worn at all times); the factors and our readings are in
`kb/mechanics/balance-and-queueing.md`, "Our speed factors", and the code reads them through
`ataxia_eqFactor` (`misc_scripts/033_Artefacts.lua`). Server-queued rounds already wait for the real
equilibrium, so only a comment, a doc or a timer that sizes a wait needs the factor.

---

> Moved verbatim from `CLAUDE.md` on 2026-11-13 (`docs/adrs/002-knowledge-delivery-tiers.md`). Until then every session loaded this text. It is not yet reconciled with the other documents of this subject: where they disagree, check the code or the game source, then correct the wrong one.

## Infernal DWC Vivisect Combat System

4-limb and 2-limb vivisect offense. Phases: DAMAGE KILL → KILL → EXECUTE → PREP → RIFTLOCK. Optimized 2-attack execute sequence using epteth/epseth cross-limb breaks.

**Full documentation**: See `memory/dwc.md` (phase progression, execute sequence, break prevention, riftlock, helper functions, config)

**Key files:** `dwc/001_Infernal_DWC_Vivisect.lua` (4-limb), `dwc/002_Infernal_DWC_Vivisect_2L.lua` (2-limb). **Namespace:** `infernalDWC` / `infernalDWC2L`. **Class docs:** `.claude/classes/infernal.md`

---

> **Sword and Shield, the slice records no venom (read in the code, 2026-12-15).** `snb/001`, `006`, `011`, `012` and `013` empty `envenomList` for an Infernal unless `invest == "agony"`, and nothing in `src_new` assigns `invest`. Not fixed: what each invest does to the venom is not captured.

## The maintainer's knowledge (2026-12-17, MAINTAINER grade)

- **Dual Blunt** (Infernal) differs from Runewarden Dual Blunt: "it can use flails for 0 momentum in certain conditions, so
  people like to apply affliction pressure while prepping with it". The condition is not in our records yet: find it in the
  Weaponmastery/Oppression records (kb/raw/abadmin/) before code or a guide relies on it. Dual Blunt is "more pulp than
  anything else but they can fork to torso assaults" (head first, torso fork).
- **Two Handed**: health pressure until the victim must choose between APPLY HEALTH (fractures) and SIP HEALTH (the maintainer).


## Round delivery: one server alias (2026-12-18)

Every Infernal round of every spec (Dual Cutting and its two-leg form, the group lock, the prefarar key) goes out through
`knightSendAttack` (`dwc/001_Infernal_DWC_Vivisect.lua`). It was a `;` chain behind `queue addclear freestand`, so the queue
held its first command alone and the attack went raw: an old attack fired in 33% of the Infernal attacks that followed a
queue run (OURS, `kb/mechanics/balance-and-queueing.md`). Now `setalias lvfreestand ...` + `queue addclear freestand
lvfreestand` carry the whole round. `aconfig rounds raw` gives the old lines back.

- **Prone.** A `freestand` entry never fires while we are down, so the round starts with `stand` and waits on `free`.
- **The damage kill.** QUASH costs 4.00 s of equilibrium (BASE), ARC 3.00 s of balance (BASE), and ARC needs no equilibrium.
  With equilibrium down and no shield on the target the ARC goes alone on the `bal` queue, with no ENGAGE.
- **Length.** A round with six-digit weapons is up to 188 characters (our own text, counted) and an alias takes 138. The shim
  shortens only such a round: it drops the wields when GMCP shows both items in hand, then names the items by number alone,
  then drops the ASSESS (said once a session). `wield left <number>` is seen in ANOTHER PLAYER's alias
  (`kb/raw/logs/2026-12-17_sprucebruce_infernal-vs-shaman_loss_LiMU2Pzb.txt:6`); `wipe <number>` is not seen yet.
- **Retardation.** One command a round: the hit, not the `hellforge invest`; QUASH or BATTLECRY only while equilibrium is up.

Test: `src_new/tests/test_infernal_rounds_2026_12_18.lua`. Paladin and Unnamable have no dispatcher of ours; their shared knight
keys (`ff`, `scc`, `ip`, `qa`) go by alias too. The Two Handed keys answer a Runewarden only.

## Dossier

The index `kb/classes/dossiers.json` reads this section (`tools/kb_dossiers.py`). Each bullet: text, then its source (Known/Believed/Unknown add `conf:` and, for Believed/Unknown, `ask:`).

Started 2026-12-17 from Tabethys's logs only (ANOTHER PLAYER); the rest of this class is not yet written.

### Strengths
- Black lightning backhand plus sweep rounds did -2097 each to a Magi (source: kb/combat/fights/2026-12-17_tabethys_magi-vs-infernal_loss_3MTvnMAb.md)

### Weaknesses
- Tabethys (Infernal) blind under recklessness with impatience and anorexia up: no sip, death with no damage line (source: kb/combat/fights/2026-12-17_tabethys_infernal-vs-priest_loss_cbL3jC.md)

### Delays it
- Curing impatience before a second recklessness lands lets FOCUS MIND clear it (source: kb/combat/fights/2026-12-17_tabethys_infernal-vs-priest_loss_cbL3jC.md)

### Known

### Believed

### Unknown
- Whether our PvP sip runs off the hidden-health estimate while reckless (conf: NONE | ask: spar:recklessness on us and the sip rows | source: kb/combat/fights/2026-12-17_tabethys_infernal-vs-priest_loss_cbL3jC.md)

