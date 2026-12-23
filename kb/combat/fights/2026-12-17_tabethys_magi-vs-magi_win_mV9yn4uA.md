# Tabethys (Magi) vs Lyrin (Magi): an Arena duel, won by a pure fire ladder and DESTROY

> Source: `kb/raw/logs/2026-12-17_tabethys_magi-vs-magi_win_mV9yn4uA.txt` (Tabethys's own Mudlet log, 2,995 lines; filed 2026-12-17). Line numbers are lines of that filed file. Everything is ANOTHER PLAYER's (Tabethys and Lyrin; their artefacts are not known), not ours. **No clock in the file.** Her client rows (`You: Firelash -> Lyrin`, `Fire: ...`, bracket rows, vibe words, `[Curing]:`, the `(1.87)` cast-time mark) are her loggers' output, not game text. Lines 1-1640 are not this fight (a clanmate's death at 1617, scrying, chat); the fight is 1645-2973.

## 1. Who, what, how long, result

- **Logger and winner: Tabethys, a Magi** (6,280 health). **Target: Lyrin, a Magi**: the game's own honours text says "He is a member of the Magi class." (1663; the rank lines 1652-1667 name no other class), and his moves are Magi spells (erosion 1703, "weaves fire and water" 1839, "weaves Elemental Earth" 1735, a lightning bolt 1872, "weaves fire and earth ... magma" 2564). That is a mirror match. His mount is a Shala-Khulian jaguar and a djinn and a stoneback stand with him (1645-1647); SOURCE for the class (1663).
- **A duel, not a hostile fight.** The end is "Defeated, Lyrin is cast out of the Arena." (2974), "Your combat rating increases by 66." (2975), "You have been victorious and leave the Arena in triumph!" (2978). No corpse, no experience line. How she entered the Arena is not in this file: UNVERIFIED whether the whole 1645-2973 range is arena time.
- **Result:** win, "You have slain Lyrin." (2973). Lines 1645 (his arrival) to 2973: 1,328 lines. 20 cast-time marks on her prompts in 1718-2973 sum to 36.5 s: a floor of her equilibrium use, not the fight time. UNCHECKED, no clock.

## 2. The kill route (hers)

| Line | Cast | What her echo and the game show |
|---|---|---|
| 1725-1728 | Magma | `Earth: Brokenleftarm`; temperance strip (1727); 91% |
| 1765-1768 | Bombard | `Air: Asthma`, `Earth: Paralysis`; 84% |
| 1822 | Shalestorm (start) | limb tick 1933 (right arm), 2083 (left leg) |
| 1864-1866 | staff Scintilla | combustive spark |
| 1908-1912 | Dehydrate | `Fire: Scalded > Burning`, `Water: Frostbite`; 65% |
| 1969-1971 | Firelash | `Fire: Blistered`; 87% (he healed) |
| 2017 | Emanation Fire | 67% |
| 2094, 2152-2154, 2287-2288 | Firelash x3 | burn ladder: nothing, `Scalded > Burning`, `Burning` (73%, 63%) |
| 2364-2366 | Magma | `Earth: Brokenrightarm`; 68% |
| 2426 | Emanation Fire | 63% |
| 2479, 2561, 2656, 2801, 2871 | Firelash x5 | ladders `Scalded > Burning` (2562, 2872), `Blistered` (2657); rows 51%, 46%, 38%, 41% |
| 2731 | Emanation Fire | 48% |
| 2925-2927 | Conflagrate (landed) | "command that he burn"; 19% on the next row (from 41% at 2882) |
| 2965-2971 | **Destroy** | "bar of bright beyond bright"; 2972 the conflagration ends; 2973 slain |

- **The kill is DESTROY at 19% with a conflagration up** (F1 of `.claude/classes/magi.md` "Kill routes"). There is **no tank line** in this file (negative search: "blackened metal tank" does not occur), so that line belongs to a real kill, not an Arena one (the other three logs have it: QiEV9NNT:2220, ZRskcmIb:6689, u7UW34N2:4198). SINGLE.
- **No water ladder at all.** No Freeze, no Emanation Water, no meteorite, no Horripilation in the fight (negative search, this file: no "blast him with cold", no "bring forth a", no `Staffcast`). It is Magma, Bombard, Shalestorm, then burn stacks (Firelash 9 times, Emanation Fire 3, Dehydrate once) and a conflagrate.

## 3. How the route forks

- **He cures burning by salve, constantly.** 18 "The fires consuming Lyrin diminish somewhat" lines (count in this file; e.g. 1985, 2038, 2091, 2136, 2206, 2275, 2347, 2374, 2467, 2537, 2592, 2627, 2683, 2749, 2792, 2856, 2910, 2937) and 21 salve rubs on his body. Each cure takes one level off the ladder, so she casts Firelash again (nine times) and keeps his burn count at one to two. The efreeti adds one stack each time it spins in (8 lines, e.g. 1893, 2167, 2387, 2555, 2717, 2918).
- **He heals with elixirs.** 11 sips from an onyx vial; the target rows go up after: 65% (1912) to 88% (2051); 63% (2154) to 86% (2226); 51% (2481) to 82% (2545). She does not deny them. She out-stacks them until a row under the line coincides with a landed conflagrate.
- **Rebounding.** "Lyrin's aura of weapons rebounding disappears." (1702, 1838, 2120, 2502, 2822), and she sees it come back: "You suddenly perceive the vague outline of an aura of rebounding around Lyrin." (1836, 2107, 2460, 2808). She casts through it every time: Magi spells are not weapon attacks. UNVERIFIED that rebounding never reflects a spell (no rebound hit on her in this file: no "rebounds off" line).
- **No shield on him.** No "magical shield forms around Lyrin" line (negative search, this file); so no meteorite and no Shalestorm shatter is needed here, unlike the Ilsevar and Belaziel fights.
- **A conflagrate is the whole kill.** The row falls from 41% (2882) to 19% (2927) on the conflagrate; the Destroy follows in about 40 lines (2925 to 2965). She never reaches the line without it (lowest row before: 38%, 2803).

## 4. What he did to her, and her defence

- **His package (the mirror):** erosion that strips her chargeshield (1703-1704), earth hits with a limb break and an invisible noose (1735-1738), a wind hit and a stun (1799-1815), "weaves fire and water" for scalded, nausea, numbness (1839-1843, 1991-1996, 2438-2439, 2504-2506), a lightning bolt for fulminated (1872-1878, 2824-2826, 2888-2890), mud (2122, 2691), magma (2564), a wind sweep with a knock-down (1947, 2941).
- **Her low points:** 3,988 (1878), 4,532 (1997), **2,724 (2520)**. The last one is after "weaves fire and water" (2504-2506) and a nausea vomit of 671 unblockable (2516). She restores with SIP HEALTH then RIFTEAT POTASH (1881-1888 back to 6,042; again at 2028/2332, 2530/2533, 2679/2764, 2850/2957).
- **Cure rows:** the fulminated state is cured with plumbum ("no longer suffering from the ravages of fulminous energy", 2007-2008), nausea with ferrum (1859-1860), clumsiness with the tree (1848-1849) and aurum, dizziness with FOCUS MIND (2011-2012; 8 rows in the file), salve for scalded (1853-1854, 2001-2002). Malachite 10 smokes, each with a rebounding line (9 in the file).
- **Mount lost:** "You lose purchase on a phantom jaguar" (2125, 2694) after his mud hit.

## 5. Lessons

1. For our Magi offense: against a Magi who cures burning every few seconds, the fire route does not out-damage his sips; it has to keep one burn on him at all times (Firelash is the cheapest stack) and land Conflagrate the moment a healing sip is over, then DESTROY inside the 40% line. Our `xx` fire path (`.claude/classes/magi.md`: conflagrate at burns >= 2, destroy at 40% on a reading at most 2 s old) is the same plan; the new fact is how many Firelash casts she spends on the ladder before it works (nine). SINGLE.
2. For our defence against a Magi: his `weaves fire and water` and lightning rows are the large hits (577 to 952 on the damage lines); the two cures that matter are the potash/elixir pair (back to 6,042 in one round, 1881-1888) and plumbum for fulminated. SINGLE.

Open: how she entered the Arena; what the arena rule changes (no tank line, no experience); who Lyrin's allies are (a djinn, a stoneback, a jaguar: his).
