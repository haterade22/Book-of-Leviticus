---
topic: gear
confidence: mixed (tagged per claim)
sources:
  - kb/raw/live/gear_list_probe_help_2026-12-15.txt
  - kb/raw/live/gear_probes_trinket_celerity_2026-12-15.txt
  - kb/raw/live/2026-12-21_gear_junk_restore.txt
  - kb/raw/help/14.10_gear-and-loot.txt
  - kb/raw/abadmin/armoursmithing_restore_3255.txt
code:
  - src_new/scripts/levi_ataxia/levi/levi_scripts/gear_system/001_Gear_Audit.lua
  - src_new/triggers/levi_ataxia/for_levi/leviticus/380_Gear_Rage_Threshold.lua
last_verified: 2026-12-21
---

# Gear: the pieces that denizens drop

How our audit reads and scores gear: `.claude/projects/gear-audit/README.md`.

## Facts

**CONFIRMED (game text)**, HELP GEAR (14.10) in `raw/live/gear_list_probe_help_2026-12-15.txt`, unless a line says otherwise.
"News" is ANNOUNCE #5873 (2026-12-14).

- Gear is not an item: it has its own ids and commands. Five slots: head, hands, feet, chest, trinket. A set has four pieces; a trinket has none.
- **Rarity**: common, rare, remnant. A rare effect is always at the top of the range, a remnant above it. A higher rarity always outclasses a lower one of the same kind. Rarity does not change the decay time.
- **Tags**: `GEAR TAG <gear> <tag>`, `GEAR UNTAG <gear...>`. `GEAR JUNK <gear...>` tags as junk. `GEAR DEDUP <gear|ALL>` tags as junk each untagged, unequipped, unpreserved piece that another one outclasses (same slot, set and constraint, same or lower rarity, same effects at the same or lower values); it skips pieces with more than one effect. None of the 52 pieces that we have probed has two (`test_gear_audit.lua`).
- **What destroys gear**: `GEAR SCRAP <piece>`, and `GEAR CLEANUP JUNK CONFIRM` for all junk. Without CONFIRM, the second one only shows. It skips equipped and preserved pieces. **A piece tagged junk scraps on its own with no confirmation.** `GEAR [UN]PRESERVE <tag>` protects from scrapping.
- **Ephemera**: scrapping gives it, by the months left; at most 999. Since the news it gives a third less. **CONFIRMED (live, 2026-12-21): the worth of a piece is its months left x 2/3, rounded down** (9 -> 6, 13 -> 8, 26 -> 17; three of three rows).
- **Restore** (`GEAR RESTORE <gear>`, Armoursmithing; the maintainer knows it): adds the full maximum months **on top of what is left**, only below the maximum, three times for a piece, and "charges for all the months it adds" (HELP). 3.50 s of balance (AB, a BASE figure); it needs balance, equilibrium and that you stand (ABADMIN 3255). **The price of a month is NOT known.** Restoring and then scrapping cannot make a profit (HELP), so a month should cost 2/3 ephemera or more (CALCULATED). **Transform**: a new effect in the same slot, or `INTO <slot>` in the same set; once for a piece, not for trinkets; 1% common to rare, 0.1% rare to remnant. `GEAR REVERT <gear>` undoes it within 60 seconds.
- `GEAR GIVE <gear> TO <person>` needs no trade; the piece must not be equipped.
- **From the news of 2025 and 2026 (CONFIRMED (announcement), BASE):**
  - `GEAR AUDIT [HERE] [AGAINST <target>]` shows the bonuses of our gear, in this area or against this target (Changes 324, 2025-08-04). Its answer is not captured.
  - Cooldowns of the effects: chain lightning (multistrike) 1 s, heal on a critical hit 1 s (Changes 327 and 328). The critical bleed ("temporal atrophy") ticks 4 times and has 4 s
    (`raw/announcements/old_changes_2026.txt:541`; it was 1 s). It uses no charge of the maya figurine (Changes 332).
  - A worn piece that decays gives a message (Changes 347, 2025-10-14). The words are not captured, so nothing of ours reads it.
  - The Dungeoneer set gives 20% resistance penetration, only in the Mnemosyne (Changes 400, 401), and its pieces do not drop there by themselves any more (437, 2026-10-17).

## The answers

`GEAR LIST ALL`, **CONFIRMED (live, 48 pieces)**. No name any more. `*` = equipped, `-` = no constraint, the constraint is cut at 14 characters, the last column is months left / maximum. The last line is `You possess 3/999 arcane ephemera.`

```
ID      Effect                       Constraint     Slot     Set        Months
5057    [Buckawn] damage 7%          -              hands    adventurer 44/47
*16085  (rare) cauterise 24%         mnemosyne      feet     dungeoneer 136/155
9916    celerity 2                   moghedu underg feet     moghedu    2/66
```

HELP: the list is grouped by tag, then untagged, then junk. **CONFIRMED (live, 2026-12-21):** as soon as one piece has a tag, the list has the headings `Untagged:` and
`Junk (GEAR CLEANUP JUNK to scrap):`, each on its own line above its rows; a junk row looks like any other. `GEAR LIST RESTORABLE` gave the same 46 rows as `ALL` (each piece was below its maximum).
The heading of a tag of the player's own, and how a preserved piece looks: not captured.

`GEAR CLEANUP JUNK` (without CONFIRM), **CONFIRMED (live, 2026-12-21)**:

```
Cleaning up your junk would scrap 3 pieces of gear:
   fallen adventurer's boots of the blighted traveller (#126), worth 6
   ...
Together they are worth 31 arcane ephemera.
Enter GEAR CLEANUP JUNK CONFIRM to scrap them.
```

Not captured: the same for one piece, its warning at the cap, and the answers to `GEAR JUNK`, to `GEAR CLEANUP JUNK CONFIRM` and to `GEAR RESTORE`.

A piece with the junk tag in its probe (126): `(JUNK):` behind the name, the field `Tagged as:               junk` below `Transformations made:`, and only the link `[Equip]`.

`GEAR PREVIEW <set>` names the bonus of a whole set: "One who completes Dungeoneer's Accoutrements of the Mnemosyne can expect: Your attacks will ignore 20% of a denizen's all resistance."

`GEAR PROBE <id>`, **CONFIRMED (live, two pieces)**: the name with a colon, a rule, the description, then `Set:`, `Status:` (`equipped` / `unequipped`), `Slot:`, `Rarity:`, `Decay time:`, `Restorations made:`, `Transformations made:`, `Effects:`, a rule, the effect, a rule, and the links `[Equip] [Mark as junk]`. It does not print the id.

| In the list | In the probe |
|---|---|
| `cauterise 24%`, `mnemosyne` | `When sustaining bleeding from a denizen, you will automatically clot 24% of it.` + `This effect persists only within the waters of the Mnemosyne.` |
| `rage damage (40+) 23%`, `mnemosyne` | `Your attacks will deal 23% bonus damage so long as you have 40 battlerage or more.` + the same second line |

The sentences of 52 pieces, one for each of the 26 kinds of effect that we have held: `raw/live/2026-12-21_gear_junk_restore.txt`, second half. Among them, **CONFIRMED (live, 2026-12-21)**:

| In the list | In the probe |
|---|---|
| `berserker 6%` | `Your attacks against denizens deal 6% bonus damage, but you also take 6% increased damage.` |
| `low-health damage 22%` | `When below thirty percent max health, you will deal 22% more damage.` |
| `stagger 7%` | `7% of upfront damage taken will instead be taken over time.` |
| `heal on kill 4%` | `When you slay a denizen, you will heal for 4% of your maximum health.` |
| `afflict weakness 2%` | `When struck by a denizen, you have a 2% chance to afflict them with the weakness affliction. This effect has a 20 second cooldown before it can trigger again.` |
| `entangle resist 16%` | `Provides a 16% chance to avoid becoming entangled by a denizen.` |
| `loki insight 11%` | `When suffering the loki venom from a denizen, you have a 11% chance for the affliction to not be hidden.` |
| `cutting burst 11%` | `Your attacks will deal an additional burst of 11% physical cutting damage. This effect has a 10 second cooldown before it can trigger again.` |
| `woodland` (a constraint) | `This effect is only active in woodland environments: forest, grasslands, hills, jungle, trees, valleys, and Tsol'aa cities.` |
| `kelstaad` (a constraint) | `This effect requires you to be on the Bjarndyr Plane or within the Etheric Manifestation of Yggdrasil.` |
