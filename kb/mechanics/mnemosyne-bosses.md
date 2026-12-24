# The bosses of the Mnemosyne: what they cost us, and which player claims hold

Bosses stand on every fifth ripple. The numbers are OURS: the wade rows of 2026-12-03 to 2026-12-23 (one character: Magi, Runewarden, Serpent, with its artefacts and boons).
The claims come from a clan chat that the maintainer relayed on 2026-12-23, in our own words; the chat itself is not in git. The table was counted by hand on 2026-12-23 from the wade rows of that day: the store in `kb/minmax/` marks a boss ripple, not which boss.

## In a boss ripple the followers kill us more often than the boss

15 deaths stand in boss ripples. **Four name the boss as the killer: Celepharn twice (ripple 45, Bravado) and Wavel twice (ripple 25, 2026-12-23, below).** One more at Celepharn's ripple says "misadventure" (the burning room).
The other ten were ordinary denizens: Delosian guards 2 (Quackers, ripple 5), fire wyrms 2 (Wyrm Lord), manifested nightmares 2, and an expulsor angel, a haruspex of Life, an Arcadian archer and a wizened imp mage.
So clear the room before the boss, or meet the boss alone.

| Boss | Ripples seen | Fights | Damage in the whole ripple, % of full health a second of combat (median) | His share of it | His biggest blow, % of full health | Deaths in the ripple |
|---|---|---|---|---|---|---|
| Seasone | 10-60 | 11 | 3.5 | see note | 26 (poison) | 0 |
| Quackers | 5-25 | 6 | 3.3 | 31% | 16 | 2 |
| Terias | 5-75 | 9 | 3.2 | 20% | 22 (fire) | 2 |
| Wyrm Lord | 5-40 | 10 | 3.1 | 32% | 33 (fire) | 2 |
| Wavel | 10-25 | 8 | 3.1 | see note | 36 (cold) | 2 |
| Giacinto | 5-30 | 8 | 3.0 | 29% | 13 | 0 |
| Celepharn | 5-45 | 10 | 2.9 | 52% | 35 (magical) | 5 |
| Kortoxian | 5-45 | 11 | 2.9 | 22% | 20 | 0 |
| Great Mhunna | 10-15 | 2 | 2.9 | 52% | 15 | 0 |
| Lyaeus | 10-40 | 11 | 2.5 | 45% | 27 | 0 |
| Ironbeard | 5-40 | 15 | 2.5 | 35% | 24 | 0 |
| Ramean | 5-55 | 10 | 2.5 | 31% | 17 | 1 |
| Imp Lord | 5-70 | 16 | 2.4 | 17% | 11 | 1 |
| Hildabroom | 5-25 | 6 | 2.4 | 34% | 31 (psychic) | 0 |
| Beck | 10-20 | 4 | 2.3 | 34% | 16 | 0 |
| Hycanthus | 5-15 | 3 | 2.3 | 40% | 34 (fire) | 0 |
| Duke Semiro | 5-40 | 11 | 2.2 | 34% | 25 (blunt) | 0 |

Note: the rows hold Seasone's and Wavel's damage under a name that the boss's title does not match, so their share is not counted here. The ripples differ from boss to boss, and with them the denizens' level: read the table as a list, not as a ranking.

## Chief Inspector Wavel

OURS, `2026-12-23_125429_Serpent.log`, ripple 25, two fights and two deaths. Our maximum health was 11,305, our damage 1,357 a second, his health about 56,000.

- One attack each 2.04 s (median of 15). The arcane glyph "detonates in a fiery explosion" or "a glacial explosion": 2,365 to 4,120, up to 36% of our health, with no line before it.
  The others: his cane at the knee or head (1,142 to 2,195 blunt), a handful of sand (1,691 and 1,764, and it blinds), swirling light (transfixes).
- **He follows.** He was beside us 1.0, 0.6 and 0.4 s after three leaps.
- **The bloodshield does not stop the glyph** (3 of 3). It stopped a cane blow. **He breaks a shield tattoo** with his next attack ("A massive, translucent hammer rises out of ... tattoo"), and the tattoo costs 3.4 s of equilibrium.
- "He almost glows with nearly god-like power" is CONSIDER's answer for the bosses, and "It cannot be dealt a critical strike" stands under it.
- He heals about 0.2% a second while we are away (54% to 79% in 125 s).
- So: enter at full health, spend rage and cards at the start, attack to the end, and do not leap from room to room. Cold and fire resistance are worth more here than anywhere.

## Three tactics, measured

OURS, the raw records of 2026-12-21 to 23 (Runewarden and Serpent). A blow that we parried shows no damage, so it is counted apart.

- **The Wyrm Lord, one fight: 15 blows, 9,860 damage, one blow each 4.06 s (median), so about 160 a second.** Fire on the whole room 57% (10 blows, 567 each), claws 42% (5 blows, 836 each).
  The shield tattoo costs 3.4 s of equilibrium (OURS), and our own next attack ends it. It would save one blow of about 660 for 3.4 s without an attack: not built. Two deaths in his ripples were fire wyrms.
- **Duke Semiro, three fights: 44 blows that hurt, one each 2.05 s.** Head 8 (2,003 each, none parried), torso 10 (1,247 each) and 4 parried, legs 13 (1,096 each) and 5 parried, a strike from behind 13 (1,195 each, limb not named).
  With the parried blows at the same size: torso about 17,500, head about 16,000, one leg about 9,900. Torso or head, not a leg; the two are too close to order. LEVI sent 11 torso, 5 leg and 2 head parries.
- **Ironbeard, three fights: 75 blows, 90,759 damage.** His clothesline "as you leave" is 9 of them (1,114 each): each step out of his room can cost a blow, so stay in it. The axe over his head is the big one (18 blows, 1,692 each).

## The claims

| Claim (PLAYER) | Verdict | Why |
|---|---|---|
| Quackers' red attack is only damage; he bothers less than his followers | supported | his biggest blow is 16% of full health in 6 fights; both deaths in his ripples were Delosian guards |
| The Imp Lord is the easiest: low damage | supported | biggest blow 11%, the lowest of all 17, in 16 fights |
| ...and six or more torn tendons against him cost several restoration cures | OPEN | no torn tendons in any of our 16 rows with him |
| Seasone, Celepharn, the Duke and Terias are the hardest | mixed | Celepharn: supported (5 deaths in 10 fights; he and Wavel are the only bosses that killed us themselves). Terias: 2 deaths, by followers. Seasone: 0 in 11 (one death before these rows, 2026-11-23). The Duke: 0 in 11 |
| Parry the torso against the Duke | agrees with LEVI, no change | see "Three tactics, measured": torso and head cost about the same, and our rule already chose the torso in 11 of 18 orders |
| Hycanthus' holocaust can be tanked | true at full health only | 34% of full health in one blow at ripple 5 |
| The Wyrm Lord loses two thirds of his offence to a shield tattoo | OPEN as a fact, REFUTED as a gain for us | see "Three tactics, measured": he deals about 160 a second, and the tattoo costs 3.4 s of attacks |
| One immunity boon breaks Seasone's lock, or keep the tree tattoo for it | agrees with LEVI | the tree is held back for her burst (`M.reserveTreeForBoss`, `mnemosyne/004`) |
| Beck and Ironbeard are easy if you can wall them off | OPEN; not needed at our depth | no death in 19 fights with them. Ironbeard strikes as we leave, see "Three tactics, measured" |
| Kill first what calls others, then by the most dangerous afflictions, the boss last | OPEN: a strategy choice | the deaths above speak for "the boss last" |
