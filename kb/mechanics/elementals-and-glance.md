---
topic: elementals-and-glance
confidence: mixed (tagged per claim)
sources:
  - kb/raw/logs/2026-10-19_tabethys_magi-group_kalys_o6UKnyyy.txt
code:
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/009_Swarm_Tactics.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/008_Explorer.lua
  - src_new/triggers/levi_ataxia/for_levi/leviticus/denizen_attacks_misc_lines/010_Denizen_Clean-up_2.lua
last_verified: 2026-12-21
---

# Elemental denizens, and what GLANCE shows of a room's denizens

Greater elementals hit hard, and in a Mnemosyne wade the user fights only ONE at a time
(user doctrine, 2026-10-21). The package isolates them with the swarm tactics and uses GLANCE to
see them before it walks in.

## Facts

### Elemental denizen names
- Seen: `a greater earth elemental`, `a lesser earth elemental`, `a greater fire elemental`,
  `a lesser fire elemental`, `a greater water elemental`, `a lesser water elemental`,
  `an unbound frost elemental`, `a colossal magma elemental` (a boss objective).
  No air elemental has been seen.
- **Confidence:** CONFIRMED (live: attack lines in `010_Denizen_Clean-up_2.lua`, World Tree log).
- **Code:** `S.GREATER_PATTERNS = { "greater %a+ elemental" }` (009) matches every greater kind
  and no lesser one.

### Lesser water elemental attacks
- Three lines, each about a third of its attacks, one attack every 2.0 s (OURS, `kb/raw/live/2026-12-15_lesser_water_elementals.txt`, ripple 36, denizen speed +7):
  - "A lesser water elemental rears up and crashes down on itself like a roiling tide, sending a wave of freezing spray in all directions." 3,920 cold.
    **The line never says "you"**: a reader that asks for "you" misses the one blow that kills.
  - "A lesser water elemental lunges forward, enveloping you in its watery form and forcing water into your lungs." 1,398 to 1,685 asphyxiation, and asthma.
  - "A powerful surge of water erupts from a lesser water elemental, brutally battering your head and torso." 873 to 962 blunt, and amnesia, confusion and epilepsy.
- **The cold wave is its own, not Tundral's or Deluge's**: the wade log has its cold blows at ripple 21 (Fireproof, Iceblood, Prey; 12 hits, mean 2,737) and 32 (Blank Mind,
  Claustrophobic, Endless Wrath; 8 hits, mean 1,824) too. At ripple 36 (Blazing, Deluge, Tundral) the mean was 3,978. Its shivering (29 of 33) is probably its own: the line itself
  was seen under Tundral only, but 483 hits of other denizens under Tundral gave none. **Confidence:** CONFIRMED (lines), MEASURED (numbers: damage to OUR armour and boons).
- It regains health after we step out (up to 54 points of 100) and not while we stand with it. It came after us 5 of 32 times, without Prey; seen at ripple 36 only.
- Every denizen that we measured, in numbers: [denizen-blows.md](denizen-blows.md).

### Greater earth elemental attacks
- "A greater earth elemental breaks a large chunk away from its rocky form and hurls it at you..."
- "As a greater earth elemental wraps a massive hand around your torso and squeezes you tightly,
  you feel it draining away your will to live."
- **Confidence:** PROBABLE (our trigger patterns, written from live play; only the ash cloud line of the lesser
  fire elemental has a capture: `kb/raw/live/fire_elemental_hit_2026-12-01.txt:3`). **Source:** the full lines are
  in `src_new/tests/test_denizen_gags.lua`;
  the gag `010_Denizen_Clean-up_2.lua` matches their opening words, which name "you". No capture of them is in
  `kb/raw/`.
- **An attack on someone else keeps the opening and names the victim later** ("... as it lunges at you ..."
  and "... as she lunges at Sjeng ..."). So a pattern that stops before the victim also matches a
  groupmate's hit. **Confidence:** CONFIRMED (our logs: `kb/raw/logs/ours/2026-11-08_150356_Proficy.log:82`,
  `kb/raw/logs/ours/2026-11-23_083421_Xylarys.log:979`).

### Room prose for several denizens of one kind
- Two or more of the same denizen print as ONE sentence in the room prose, mid-paragraph:
  "There are 2 greater fire elementals here." / "There are 3 lesser water elementals here."
  A single denizen prints its long description instead of its short name.
- **Confidence:** CONFIRMED (live, World Tree log lines 15, 653).
- **Code:** `M._greatersInText` (008) reads this sentence from a GLANCE block. Rows are joined
  first, because the server wrap can split the sentence.

### GLANCE
- `GLANCE <direction>` prints "Glancing to the <dir>, you see:", the neighbour's room name,
  its prose (denizens included), and its exits line.
- **Cost:** 0.33 s of equilibrium (OURS, "Equilibrium used: 0.33s." after 451 of 451 answered glances, raw wade record of 2026-12-21).
  The answer comes 0.06 s after the send (median; 90% within 0.11 s). All 451 were sent with balance and equilibrium up.
- **The number of denizens** can be read from it: one sentence for each denizen, one "There are N <plural> here." for a group; the rest
  are weather, ground, pools ("An ichorous pool of blood sprawls across the ground."), walls and corpses. MEASURED against the room
  list on arrival, 285 glances of 2026-12-21: 280 the same number, 2 one short, 3 one over (before v4.7.786 a rune in the ground counted as a denizen, 4 cases in both parts of that record). Reader: `M._denizensInGlance` (008).
- **Confidence:** CONFIRMED (live sample in `008_Explorer.lua` header comment).

### A denizen's shield going up
- "A nearly invisible magical shield forms around Celepharn, High Priest of Life."
- **Confidence:** CONFIRMED (live, user, 2026-10-21).
- **Code:** trigger 336 sets `ataxiaBasher.shielded` and, since v4.7.431, calls
  `ataxiaBasher_shieldRaised()` so the swing already queued is replaced by the raze round.

### GLANCE while blind (live, user, 2026-10-21)
```
Glancing to the south, you see:
A corridor inside the Gnoll fortress. (indoors)
A mysterious entity abides.
You see exits leading north and east.
```
- Blind WITHOUT mindseye, the glanced room shows "A mysterious entity abides." in place of its
  denizens (the same line the MINDSEYE keeper notes for our own room).
- Blind WITH mindseye up, a glance reads the same as when not blind (user, 2026-10-21: "without
  blind and mindseye is the same thing" / "yes, so it would be the same").
- **Code:** since v4.7.432 `M._glanceWanted` (008) skips the glance only while blind AND mindseye
  is down. The keeper in `deffing/007` touches mindseye whenever we are blind.
- **Confidence:** CONFIRMED (live line; user statement for mindseye).

### SQUINT (live, user, 2026-10-21)
```
Narrowing your eyes, you squint off toward the southeast.
Upon broken cliffs.
The sky darkens with the onset of night. The ground is slick with ice. The area is ablaze! A half-formed elemental of
molten lava crawls slowly across the ground.
Atop a jagged ridge.
The sky darkens with the onset of night. The ground is slick with ice. The area is ablaze!
You can see no further.
```
- SQUINT walks a straight line: for EACH room in that direction it prints the room name and its
  prose, denizens included, until "You can see no further." Here: two rooms deep. No exits line, so
  trigger 063 is not fed. (An earlier sample, "A rock tunnel. (indoors)", was one empty room.)
- The first room's prose is the same as the GLANCE of that direction (sample below), minus the exits.
- **Confidence:** CONFIRMED (live). **Code:** not used.

- **`WHO <direction>` shares SQUINT's cooldown** (classlead [310](../raw/classleads/reports/310.txt), developer, live): while
  it runs both work in the SAME direction only, and walls and fog stop them. So a scan of all exits no longer works in
  a fight. Our old CHASE alias did that scan; it and its two triggers are gone since 2026-12-02.

### GLANCE prose also names room hazards (live, user, 2026-10-21)
```
Glancing to the southeast, you see:
Upon broken cliffs.
The sky darkens with the onset of night. The ground is slick with ice. The area is ablaze! A half-formed elemental of
molten lava crawls slowly across the ground.
You see exits leading northeast, southeast, and northwest.
```
- "The ground is slick with ice." and "The area is ablaze!" are in the glanced prose, before we enter.
  The code reads only the lava phrase today. The denizen sentence wraps mid-name (the reason
  `M._greatersInText` reads the joined rows).
- "A half-formed elemental of molten lava crawls slowly across the ground." is the long description
  of ONE denizen (short name not yet tied to it; it is not a "greater").
- **Confidence:** CONFIRMED (live).

### Lesser water elemental: its blows (2026-12-15)

Ripple 36, 280 levels up, Deluge, Tundral and Blazing. OURS: a Runewarden with 13,183 maximum health at most, with its own resistances.

| Line | Type | Our loss |
|---|---|---|
| `A lesser water elemental rears up and crashes down on itself like a roiling tide, sending a wave of freezing spray in all directions.` | cold | 3,574 to 4,606 |
| `A lesser water elemental lunges forward, enveloping you in its watery form and forcing water into your lungs.` | asphyxiation, gives asthma | 1,398 to 1,817 |
| `A powerful surge of water erupts from a lesser water elemental, brutally battering your head and torso.` | physical blunt | 691 to 1,059 |

- One of them acts about every 2.0 s. Two in a room land in the same packet (10:06:34.17: 3,755 and 1,759; 36.18: 1,694 and 4,357).
- The tattoo shield stopped two attacks and did not break (10:07:51.155 and 53.119: "hurls itself against your shield in a futile
  attempt to harm you."). Whether the wave passes it is not seen.
- They roam with nobody to chase: one that entered 68116 from the southeast stood in 68131 a minute later, while we were dead.
- **Confidence:** CONFIRMED (our wade record of 2026-12-15, outside git).

## Open

- The long description of ONE greater elemental (needed to see two greaters of DIFFERENT kinds in
  a glance) has never been captured.
- The package does not use SQUINT. It could see greaters two rooms out; not wired.

## A denizen's shield does not run out (2026-12-24)

- "The magical shield surrounding <name> fades away." comes when the denizen attacks: 191 of 192 such lines came with an attack of that same denizen (OURS, 13 raw wade records of
  2026-12-21 to 24, outside git, two readers). We know no time after which the shield goes by itself.
- Shields were still up 5.5 to 13.7 s after they formed, while we were next door (same records). So a wait next door does not help: what takes the shield is his own attack
  while we are in the room, or something of ours that breaks it (a raze, a battlerage of `kb/classes/battlerage.md`).
- **Confidence:** CORROBORATED (OURS, two readers of the same records). The one line of the 192 without an attack is not explained.
