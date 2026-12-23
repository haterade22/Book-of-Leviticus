# Attacks are evaded on both sides: "slips into the darkness"

**In one group fight about half of all our attacks were evaded, whoever the target was.** The lines (OURS, `2026-12-22_175548_Minkai.log`, a
fight of 16 people in Moghedu; the log is in the profile's `fightlogs/`, not filed):

    <name> slips into the darkness, evading your attack.
    <name> slips into the darkness, evading the attack of <attacker>.

- 150 of these lines in 2 minutes, on people of both sides and of many classes. So it is a rule of the place, not a defence of one
  person. No other fight log of ours has the line.
- **Cause (INFERRED):** the beacon condition *Errikale's Cunning* (`kb/raw/help/10.8.3_conquest.txt`): "able to evade blows from
  multiple foes who seek to strike them at once with supreme ease. However, a lone warrior is just as deadly as ever." The game's
  own summary: "Many people on one target are much less effective than single combat." The log does not name a beacon, and our own
  rounds do not show the crowd effect: with at most 3 other attackers on the target in the 2 s before, 4 of our 7 slices
  landed; with more, 8 of 17. (Counted by the names in the lines, so the number of attackers is rough.)
- **It is not EPITOMISE** (`../defences/epitomise.md`), which one person raises for 9 seconds and which has its own line.

## Our rounds in that fight (OURS, Runewarden, Sword and Shield)

| | Count |
|---|---|
| Rounds that the game ran | 27 |
| Both halves landed | 6 |
| One half landed | 6 (4 with the other half evaded, 2 with a trip at a target that was prone already) |
| Nothing landed: evaded | 12 |
| Nothing landed: the target was not here | 3 |

- An evaded round costs the full balance (`Balance used: 2.0s.`). A slice that is evaded uses no venom (no "You rub" line).
- A COMBINATION prints one or two evade lines. With one line and nothing else we do not know which half it was.

## What LEVI does with it (v4.7.826, `misc_scripts/059_Own_Attack_Result.lua`)

- Our evaded attack is bright, an ally's is grey, and the round's echo says `EVADED`.
- After six evades on two or more people in 20 s it says once that attacks miss here, and names the beacon as a possible cause.
- The group lock engine hears "stopped, not refused" (`ataxia_attackBlocked`, kind `evade`), so a venom does not rest because of it.

## Open

- Does a beacon show in the room or in a CITY command while we stand in its area? Then the hint could come before the first miss.
- The chance of an evade by the number of attackers: 24 rounds are too few. A second fight with this line decides it.
