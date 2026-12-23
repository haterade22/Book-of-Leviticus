# The dragon hoard: critical hits and experience for every dragon of our colour

The maintainer, 2026-12-23: "We are a blue dragon by color (we have elder dragon so we can be any) but our hoard is blue. before wading we should activate the hoard."
Since v4.7.828 `gowade` does it (`.claude/projects/mnemosyne/09-go-wade.md`, stage `hoard`). Sources: HELP 18.6.2 (`kb/raw/help/18.6.2_dragon-lairs.txt`), and our own visit
(OURS: `kb/raw/live/2026-12-23_dragon_hoard.txt`).

## What it is

| Fact | Source |
|---|---|
| The hoard is one pool of gold for all dragons of the same primary colour. Ours is **blue**: 340,685,161 gold on 2026-12-23 | HELP 18.6.2; OURS |
| It grows from gold that hunters of the colour lose to the hunting gold cap, and from `HOARD ENDOW <gold>` | HELP 18.6.2 |
| A boon is for all dragons of the colour. The price goes out of the pool, not out of our purse | HELP 18.6.2; OURS (the pool fell by 100,000) |

| Boon | Price | Gives | We buy it |
|---|---|---|---|
| Draconic fury | 100,000 | **+2% critical hits** (`DEF` went from 11% to 13%, OURS) | yes |
| Draconic intellect | not seen (it was active already) | **+10% experience** (the maintainer) | yes |
| Draconic will | 50,000 | willpower regeneration, in the lair only | **never** ("those are a waste", the maintainer, 2026-12-23) |
| Draconic fortitude | 50,000 | endurance regeneration, in the lair only | **never** |

HELP gives the four effects without names. Fury is proven by the line and by `DEF`; the names of the other three follow from the words (INFERRED).

**A bonus holds for every blue dragon, whoever paid.** On 2026-12-23 `DEF` listed all four at 11:44 and 12:53, and LEVI had bought none of them: its list of
what it may buy holds fury and intellect only (`G.HOARD_WANT`). Since v4.7.830 its line names will and fortitude apart, "not bought by LEVI".

## How to activate it by hand

1. `goto 38724` ("Watery heart of the crater", 69 steps from Mhaldor Road). We do not have to go through Ashaxei's Mirror.
2. `dragonform blue`. An Elder Dragon can take each colour: **DRAGONFORM <COLOUR>**. About 4 s; 3.40 s of equilibrium and 3.7 s of balance (OURS).
3. `roar`. We stand in the lair (room 55282, exits northeast, east and up; not in our map).
4. `hoard boons` lists what is for sale and, below it, what is active.
5. `hoard invest draconic fury`, then `hoard invest draconic intellect`, each only when it is not active. Each takes 8.50 s of equilibrium (OURS).
6. `up` (back in the crater), `lesserform` (4.25 s of equilibrium, 4.6 s of balance, OURS).

| Command | Does |
|---|---|
| `HOARD WEALTH` | the gold in the pool |
| `HOARD BOONS` | the boons for sale with their prices, and the active ones |
| `HOARD INVEST <boon>` | buys one: "An image of the blue dragon hoard overwhelms you, and when it fades, you feel empowered with a sense of critical focus." |
| `HOARD ENDOW <gold>` | gives our own gold to the pool. LEVI never sends it |

- **HOARD works only in the lair.** Elsewhere the game answers "I cannot fathom the meaning of "hoard".", as a Runewarden and in Dragonform (OURS).
- **`DEF` lists the active boons** at its end, after "You are protected by 31 defences." (OURS, in Dragonform, outside the lair). LEVI hid those rows until v4.7.828; now one line says them.
- What the change of form costs: the falcon flies "to a safe haven" (LEVI calls it back since v4.7.828), the defences of the class go down, resistance and weathering too.
  Astronomy and the three runes stayed up (OURS: `gowade` read both as up afterwards). The mount follows into the crater.

## Not known (live check 854)

- **How long a boon lasts.** LEVI writes down when it bought one, and says the age when a list no longer shows it.
- Whether `DEF` lists the boons, and whether they count, while we are in lesser form. HELP says "to all dragons of your colour".
  No evidence yet: `DEF` said 13% critical hits as an Alchemist at 09:30 and 11% two minutes later in another class, which the class can explain as well.
- What `DEF` and `HOARD BOONS` show when nothing is active, and the words and the price of Draconic intellect.
- Two rows of `DEF` that day have no known source: "You have a critical hit bonus lasting 6 hours and 50 minutes." and "You have a critical hit penalty lasting 1 hour and 22 minutes."
