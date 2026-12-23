# Sylvan

## Metadata
- **Type**: Base Class
- **Combat Style**: Affliction | Damage
- **Difficulty**: Medium
- **Lock Affliction**: Haemophilia (prevents clotting, key for bleeding damage)

## Skills
```
Propagation: Plant growth and manipulation
Groves: Forest grove creation and manipulation
Weatherweaving: Weather and elemental manipulation
```

## Kill Routes

### Primary Kill: Thornrend Bleed
```yaml
type: damage
summary: Stack bleeding through thorns, kill through bleedout

prerequisites:
  - Must apply haemophilia to prevent clotting
  - Build bleeding through thorn attacks

steps:
  1: "Apply haemophilia (prevents clotting)"
  2: "Use Propagation thorn attacks"
  3: "Stack bleeding rapidly"
  4: "THORNREND for additional bleeding"
  5: "Target bleeds out and dies"

notes: "Haemophilia is critical - prevents them from clotting bleeding"
```

### Alternative Kill: Grove/Weather Lock
```yaml
type: affliction
summary: Use grove and weather for affliction stacking

steps:
  1: "Create and empower grove"
  2: "Use grove abilities for entanglement"
  3: "Apply weather effects for afflictions"
  4: "Stack toward true lock"
  5: "Apply haemophilia for lock"
  6: "Damage to death through lock"

required_afflictions:
  - asthma: "blocks smoking"
  - anorexia: "blocks eating"
  - slickness: "blocks applying"
  - paralysis: "blocks tree"
  - impatience: "blocks focus"
  - haemophilia: "prevents clotting (class-specific)"
```

### Alternative Kill: Weather Damage
```yaml
type: damage
summary: Use weather manipulation for sustained damage

steps:
  1: "Call weather effects (lightning, hail, etc.)"
  2: "Apply sensitivity"
  3: "Stack weather damage"
  4: "Kill through accumulated elemental damage"
```

## Offensive Abilities
```yaml
# Propagation
thornrend:
  skill: Propagation
  balance: bal
  effect: "Rend target with thorns, causes bleeding"
  syntax: "THORNREND <target>"
  notes: "Primary bleeding attack"

entangle:
  skill: Propagation
  balance: eq
  effect: "Entangle target in vines"
  syntax: "ENTANGLE <target>"

growth:
  skill: Propagation
  balance: eq
  effect: "Accelerate plant growth"
  syntax: "GROWTH"

thistles:
  skill: Propagation
  balance: eq
  effect: "Create thistles for damage"
  syntax: "THISTLES <target>"

# Groves
grove_create:
  skill: Groves
  balance: eq
  effect: "Create a grove"
  syntax: "GROVE CREATE"

vinetangle:
  skill: Groves
  balance: eq
  effect: "Tangle target in grove vines"
  syntax: "VINETANGLE <target>"
  notes: "Grove must be active"

groves_changes_2026_10_23: "LASTHARVEST removed; VIGOUR and similar drain sunlight only when there is enough to cast (Groves 234, 64)"

# Weatherweaving
call_weather:
  skill: Weatherweaving
  balance: eq
  effect: "Call weather effect"
  syntax: "CALL <weather>"
  weather:
    - lightning: "Lightning damage"
    - rain: "Water effects"
    - hail: "Ice damage"
    - wind: "Air effects"

lightning:
  skill: Weatherweaving
  balance: eq
  effect: "Strike with lightning"
  damage_type: electric
  syntax: "CALL LIGHTNING <target>"

sunbeam:
  skill: Weatherweaving
  balance: eq
  effect: "Focus sunlight for damage"
  syntax: "SUNBEAM <target>"
```

## Defensive Abilities
```yaml
barkskin:
  skill: Propagation
  effect: "Bark armor for damage reduction"
  syntax: "BARKSKIN"

grove_protection:
  skill: Groves
  effect: "Protection while in grove"
  notes: "Grove provides various benefits"

weather_defense:
  skill: Weatherweaving
  effect: "Weather-based defense"
  notes: "Can use weather for protection"
```

## Passive Cures
```yaml
# Sylvan relies on standard curing
# Haemophilia blocks their ability to clot
```

## Limb Strategy
```yaml
enabled: false
notes: "Sylvan is bleed/affliction-based, not limb-based"
```

## Bashing (PvE)
```yaml
attack_command: "THORNREND <target>"
attack_skill: Propagation
battlerage_abilities:
  - thornrend: "Basic damage + bleed"
  - lightning: "Weather damage"
```

## Fighting Against This Class
```yaml
priority_cures:
  - haemophilia: "EAT GINSENG - restore clotting ability"
  - entanglement: "WRITHE out of vines"
  - bleeding: "CLOT to reduce bleeding"
  - asthma: "Restore smoking ability"

dangerous_abilities:
  - thornrend: "Rapid bleeding application"
  - haemophilia: "Prevents clotting"
  - lightning: "High burst damage"
  - entangle: "Locks you in place"

avoid:
  - "Standing in their grove"
  - "Letting haemophilia stick"
  - "Ignoring bleeding (will bleed out)"
  - "Being entangled"

recommended_strategy: |
  Cure haemophilia immediately - it's their key affliction.
  Clot bleeding regularly when able.
  Leave their grove if possible.
  Writhe out of entanglement quickly.
  Apply haemophilia back to disrupt their curing.
  Pressure them before bleed can stack.
```

## Implementation Notes
```
Fixed 2026-11-08, not yet run in Mudlet: our own thornrend (sylvan/014) threw on every match. It read a capture its
one-capture pattern does not have, and sylvan_propagateAff was deleted in 3c312975 (restored in limb_management/011;
it returns false when nothing is propagated, so only a real affliction is passed on).

How we see that a Sylvan is on us (class grab 023, since v4.7.562): "The thorny vines of the Viridian Murray lash out and rip
into your flesh." (kb/raw/logs/ours/2026-12-02_105932_Aegoth.log, three times on that day).

Triggers to watch for:
- "rends you with thorns" - thornrend
- "You are entangled" - entanglement
- "blood flows" or bleeding messages - bleeding stacking
- "calls lightning" - weather attack
- Grove activation messages

GMCP considerations:
- Track gmcp.Char.Afflictions for afflictions
- Bleeding amount tracking important
- Haemophilia in afflictions

Edge cases:
- Haemophilia blocks clotting (their key affliction)
- Grove provides bonuses in that room
- Weather effects can vary by outdoor/indoor
- Thornrend causes rapid bleeding
- Entanglement requires writhe
- Bleeding can stack very high with haemophilia
```

## Dossier

The index `kb/classes/dossiers.json` reads this section (`tools/kb_dossiers.py`). Each bullet: text, then its source (Known/Believed/Unknown add `conf:` and, for Believed/Unknown, `ask:`). Written 2026-12-17 from one ANOTHER PLAYER log, seen from a Serpent victim's seat: Xarya.

### Strengths
- A weather round every balance gives a lock piece per cast: static paralysis, a cyclone for dizziness then impatience, a razorwind for healthleech; the five-piece truelock stood 149 rows after her first round (source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-sylvan_loss_Z9yFAnzi.md; kb/classes/sylvan.md:262)
- One thornrend gave slickness and anorexia and took 1512 health (27 percent) in the same hit (source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-sylvan_loss_Z9yFAnzi.md)
- One stormhammer took 2084 health (about 37 percent of a 5650 maximum) from a locked target (source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-sylvan_loss_Z9yFAnzi.md; kb/raw/abadmin/weatherweaving_stormhammer_2174.txt)
- The primary route in the log is the weather lock plus a burst, with no haemophilia and no bleed (213 is the only bleed row), unlike the Thornrend Bleed route this page teaches (source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-sylvan_loss_Z9yFAnzi.md; .claude/classes/sylvan.md:16)

### Weaknesses
- Her aura of weapons rebounding disappears each time she thornrends (the logger's tracker, two rows) (source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-sylvan_loss_Z9yFAnzi.md)
- The burst waited 68 rows after the lock (164 to 232) and the kill 56 rows after the burst, while she healed; health alone did not kill (source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-sylvan_loss_Z9yFAnzi.md)

### Delays it
- Each Serpent paralysis (DSTAB rows 41, 82, 120) was cured by a bloodroot leaf 8 to 13 rows later (49, 95, 132) (source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-sylvan_loss_Z9yFAnzi.md)
- She put on a sileris berry shell (230) before the burst, so a Serpent's venom bite would be met by it (source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-sylvan_loss_Z9yFAnzi.md; kb/curing/curatives.md:37)

### Known

### Believed
- Which plant in her arms or head gives slickness and anorexia with the thornrend is not in the log (conf: ANOTHER PLAYER | ask: game:AB PROPAGATE and a second Sylvan log | source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-sylvan_loss_Z9yFAnzi.md)
- Static is the paralysis line 'Your body locks in paralysis as a burst of arcane power floods your system, directed by <name>' (conf: WIKI | ask: game:AB STATIC | source: kb/classes/sylvan.md:262; kb/combat/fights/2026-12-17_unnamed_serpent-vs-sylvan_loss_Z9yFAnzi.md)

### Unknown
- Which spell gives asthma ('You feel something invading your lungs') and the 'Electricity courses through you' line (conf: NONE | ask: game:AB WEATHERWEAVING | source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-sylvan_loss_Z9yFAnzi.md)
- What removed seven afflictions at once at rows 267-273 with no cure line (conf: NONE | ask: maintainer:What did the Serpent's system do at the 12 percent mark? | source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-sylvan_loss_Z9yFAnzi.md)
