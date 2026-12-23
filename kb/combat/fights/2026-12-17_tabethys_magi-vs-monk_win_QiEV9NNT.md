# Tabethys (Magi) vs Ilsevar (Tekura Monk): a fire route that kills only after his shield and his healing are worn down

> Source: `kb/raw/logs/2026-12-17_tabethys_magi-vs-monk_win_QiEV9NNT.txt` (Tabethys's own Mudlet log, 2,324 lines; filed 2026-12-17). Line numbers below are lines of that filed file. Everything is ANOTHER PLAYER's (Tabethys; her artefacts and the allies in the room are not known), not ours. **The log has no clock.** Where a length is given it is a floor from her own prompt, graded UNCHECKED. The rows `You: Magma -> Ilsevar`, `Earth: Brokenrightleg -> Ilsevar`, the bracket `[wea 1.00 ...]` and the right-aligned vibe words are her client's output, not game text (see `2026-12-16_tabethys_magi-vs-magi_win_Xd6XzKWI.md` section header).

## 1. Who, what, how long, result

- **Logger and winner: Tabethys, a Magi** (health 6,280 on the first prompt, line 1; mana about 8,562). **Target: Ilsevar, a Tekura Monk.** No WHO row is in the file, so the class is read from his moves: snap kick, hammerfist, spear hand, moon kick (89-96, 409-413, 1313-1321) and the stances "of the dragon" and "of the Scorpion" (454, 1309), which `kb/classes/monk.md:99,105` lists under Tekura. SINGLE (inferred, no WHO row).
- **Where it sits.** The first bracket row of this file (lines 2-3) is the same string as the tracker bracket at the end of the Belaziel fight (`..._belaziel_ZRskcmIb.txt:6664-6685`), and the corpse of Belaziel is on the floor at 1144. So this log starts right after the Belaziel kill (CORROBORATED, two files). Allies of hers are in the room, not named: a whisper spider outrider hits Ilsevar (85, 100, 420, 492) and its tattoo hammer smashes his shield (643-644).
- **Two segments.** (A) 107-1083: Ilsevar becomes an enemy (107); he leaves by air ("quickly carried up into the skies", 1069; "flies away to the beyond", 1083). Between: she scries him (1124-1126, "located at A swaying talan"), swaps to the sword and fails to behead Belaziel's corpse (1134-1150), and drops to the staff again (1353-1356). (B) 1357-2223: she meets him again (1556) and kills him: "You have slain Ilsevar." (2223), 11,025 experience (2224).
- **Length.** No clock. The sum of the `(1.xx)` cast-time marks on her prompts is 44.4 s for A (25 marks) and 39.0 s for B (21 marks): a floor of her own equilibrium use, not the fight time. UNCHECKED.

## 2. The kill route (hers), segment B

One row per cast; the `(N%)` is the target row (`(|||...) HP N%`) that follows. The "burn" row is the game's text of a landed conflagrate.

| Line | Cast | What her echo and the game show |
|---|---|---|
| 1357-1360 | Magma | `Earth: Brokenleftarm`; temperance strip ("burns away", 1359); 77% |
| 1397-1399 | Bombard | `Air: Asthma`, `Earth: Paralysis` |
| 1432 | Shalestorm (start) | limb breaks follow as ticks (1648 right leg, 2097 right arm); 76% |
| 1456-1458 | staff Scintilla | "You sense a combustive spark take hold" (an ignite stack) |
| 1479-1482 | Dehydrate | `Fire: Scalded > Burning`, `Water: Frostbite` |
| 1566-1570 | Dehydrate | "You fan the heat ... into consuming flame": `Fire: Blistered`, `Water: Stuttering`; 45% |
| 1614, 1658 | Emanation Fire, Firelash | burning stacks; 82% then 61% (he cured in between: "diminish somewhat", 1579, 1605, 1698) |
| 1715-1717 | Fulminate | `Air: Asthma`, `Fire: Scalded > Burning`; 53% |
| 1753 | Conflagrate (landed) | "command that he burn"; 41% (1755) |
| 1786-1788 | Magma | `Earth: Brokenleftleg`, `Fire: Burning`; 31% (1789) |
| 1827, 1834 | Emanation Fire, Conflagrate (echo only) | no "command" line follows the echo: UNVERIFIED that it landed |
| 1855-1857 | Freeze | `Air: Sensitivity`, `Water: Stuttering` |
| 1895-1898 | pure meteorite | shield break; `Air: Healthleech`, `Earth: Paralysis`; "A meteorite smashes through the translucent shield" (1960) |
| 1935-1937 | frozen meteorite | `Water: Anorexia`; his shield again smashed (2005) |
| 1966, 1997, 2027, 2075 | Scintilla, Shalestorm, Dehydrate, Firelash | re-light after his cures (2038, 2176) |
| 2124-2126 | Conflagrate (landed) | 28% |
| 2150 | Destroy | **refused**: "Ilsevar is not yet prepared for the devouring flame." The row right after reads 41% (2151): he had healed from 28% |
| 2183-2192 | Conflagrate (echo), Shalestorm tick | the tick "shatters" his new shield (2184-2185); 32% (2192); "staggers and falls" (2195) |
| 2213-2219 | **Destroy** | "bar of bright beyond bright"; the kill |
| 2220-2223 | | "A blackened metal tank grows warm" (2220), the conflagration ends (2221), "You have slain Ilsevar." |

- **The kill is DESTROY at 32% with a conflagration up** (2192, 2213), the fire route F1 of `.claude/classes/magi.md` "Kill routes". The first try (2150) failed on a target that had healed above the line, then she re-lit and cast again.
- **Segment A is the same ladder and never gets there.** Magma 112, Bombard 145, Shalestorm 192, Scintilla 222, Dehydrate 249, landed conflagrate 300 (77%), Firelash 349, Emanation Fire 389, then the water ladder: Freeze 432, 477, 598, 805, 830 (`Water: Stuttering`, `Anorexia`, `Frostbite`; `Air: Asthma`, `Sensitivity`, `Healthleech`), Emanation Water 525, 754, and five frozen meteorites (628, 706, 874, 907, 935). The lowest row is 36% (526). No Destroy is cast; no `frozen`/`hypothermia` game line is printed (negative search, this file). UNVERIFIED which of her afflictions her tracker believed.

## 3. How the route forks

- **Burning cured.** He rubs salve on his body again and again: 15 "The fires consuming Ilsevar diminish somewhat" lines (count in this file, e.g. 465, 588, 657). She answers with sources that each add a stack: her efreeti ignites him on its own (16 "fiery efreeti spins into him" lines, e.g. 6, 270, 383), then Firelash, Emanation Fire, Dehydrate's fan line, Scintilla, Fulminate, Conflagrate. The conflagrate is cast again after each cure (six echoes, three landed texts: 300, 1753, 2124).
- **Shield up.** "A nearly invisible magical shield forms around Ilsevar." (614, 680, 850, 1008, 1876, 2002, 2170). She breaks it with a meteorite (frozen or pure), with a Shalestorm tick (2184) or with the ally's hammer (643). When she casts into it: "A dizzying beam of energy strikes you as your attack rebounds off of Ilsevar's shield." (1014). One log, one cost to her.
- **His healing.** The target rows swing: 40% (435) to 86% (480); 66% (592) to 89% (564); 28% (2126) to 41% (2151). He drinks, eats and touches the tree (68 lines with eats/drinks, count in this file). Her answer is to stack faster, not to deny the cures.
- **Frozen is never confirmed.** Five Freeze casts and five meteorites, but the file has no "frozen" status line for Ilsevar. The fork to glaciate never opens (compare `2026-12-16_tabethys_magi-vs-magi_win_Xd6XzKWI.md`).

## 4. Her defence

- **Rebounding by smoke.** 13 times "SMOKE MALACHITE" then "You feel an aura of rebounding surround you" (e.g. 32, 292, 513, 699). The malachite pipe is refilled from the rift (2115-2119).
- **Shield and parry.** Shield of Absorption held in one hand, the staff in the other; hands swapped at 1134-1140 and 1353-1356. The shield absorbs four hits ("completely absorbs", 98, 180, 262, 1322). `PARRY LEFT LEG` queued after his leg kicks (226).
- **The low point: 4,372 health** (line 125). One line takes 1,457 health and 2,108 mana: "You feel your body and mind ripped apart as you are enfeebled by Ilsevar." (124); she answers with SIP HEALTH and RIFTEAT POTASH in three lines (126-131) and is back at 6,215. His kicks put 13.8% to 18.3% on a limb each (90-96, 409-413); nothing in this file breaks her.
- **What she cures first.** The curing rows show no more than a single herb or sip between her casts; she casts every eq.

## 5. Lessons

1. For our Magi offense: the fork that kills is "re-light and re-conflagrate until he is under the line, then DESTROY", with shield breaks (meteorite, Shalestorm) in between; a destroy refused on a healed target is a normal event, not an error. SINGLE.
2. For our defence against a Tekura: his burst is two kicks and a spear hand on one limb (409-413); the one big hit here is the 1,457-health enfeeble line (124). Keep rebounding up by malachite and keep the absorption shield on; a Monk's flight (1069-1083) needs a scry and a chase, not a lock. SINGLE.

Open: what "swoons for a moment then rises again" means after the first Conflagrate echo (399); what the enfeeble line (124) is; whether the six conflagrate echoes without a "command" line landed.
