# Flight in the Mnemosyne tower: what FLY gives and costs

Source: OURS, twelve raw wade records of 2026-12-21 to 2026-12-24 and nine decision logs, unless a row names another (the rows with "11 flights" are the first six records). Runewarden and Serpent with a ring of
flying. The page began with advice from players on the Achaea Discord (2026-12-23); the maintainer's rule for it: "separate human emotion from
what we can prove using data". Each claim is a hypothesis: PROVED, REFUTED or OPEN, with the number.

## The facts

| Fact | Value | Confidence |
|---|---|---|
| Cost of FLY | 2.0 s of balance (once 4.0 s); it needs balance | OURS, 11 flights |
| Damage in the air | at most 76 in 32 of 37 flights. More only in 5: three where a denizen came up (below), and 1,010 and 2,140 with nobody seen to come up | OURS |
| Time in the air | 2.7 to 40.8 s, mostly 7 to 10 s | OURS |
| What ends it | `A tentacle shoots up from the ground, wraps itself around you, and drags you back to earth.`: 7 of 37 flights, after 0.16 to 1.26 s | OURS |
| After a drag | 10,345 and 5,213 damage in the next 8 s | OURS |
| Who drags | It is an ability of the kind. An elite Quisalis assassin: 6 of 7 flights over one (the seventh lasted 40.8 s). An avid junior detective with an elderly constable: 1 of 1, which of the two is not known. The other 26 kinds: 0 of 29 flights (2.7 to 73 s; nobody was listed below in one) | OURS |
| How soon | A drag comes within 1.3 s of the take-off or not at all, in 37 flights | OURS |
| "It can fly." | does not mean that it always follows: two Arcadian archers and two sentries stayed below for 8.6 s (2026-12-21 09:56) | OURS, one case |
| Who comes up after us | A kind whose CONSIDER says "It can fly." can: `<name> flies up to your level from below.` A giant honey bee 2 of 2 flights (after 0.4 and 1.0 s), an expulsor angel 1 of 1 (0.3 s), dream horrors (an older log); archers and sentries of Arcadia stayed below. Those who came up also follow a step out, and LEVI does not fly from a crowd of nothing but such kinds (v4.7.853, `S._allComeUp`). Under the affix Airborne, all can | OURS |
| Under Prey a flyer comes up too | 2 of 2 flights: 2026-12-07 11:39:35 (ripple 19, lesser treemites, 0.38 s after we were up) and 16:00:55 (ripple 17, Arcadians, 0.85 s). LEVI landed each time and fought there: the flight gave nothing. Outside Prey the same Arcadian kinds stayed below | OURS, two decision logs |
| What it costs when one comes up | 7,404 health in 7.0 s, 10,895 in 73.1 s, and 58,695 in 66.7 s (down to 6,545). The sky is no rest beside a kind that can fly | OURS, 3 flights |
| Cost of LAND | It needs balance and equilibrium, and costs neither: a step queued behind it ran 0.10 to 0.37 s after the landing. So right after FLY it waits up to 2.0 s, and a `cq all` in that time deletes it | OURS |
| A leap in the air | refused: "You find no firm ground from which to launch." (20 times in one flight, 2026-12-23 12:40 to 12:41: our `land` was deleted by the escape's own `cq all`) | OURS |
| Where FLY is refused | indoors, under water (Deluge, Torrential), bound | game lines |

## When LEVI flies

- **To heal** (`S._beginEscape`, the hover): outdoors, not Airborne, not under water, the room not on fire, nobody here of the kinds that stood below when we were dragged down in this ripple (until v4.7.854: no drag in this ripple at all; a second drag, or a flyer who came up, ends it for the ripple), and not when
  everybody here can fly and follows (`S._allComeUp`, v4.7.853).
- **To rest from a boss who follows** (v4.7.854, `mnemosyne/034`): at 55% health, also from a room indoors when an open sky is at most two known steps away. Not when anyone here can fly or drags.
- **A rest gives the target nothing** (OURS, 19 flights with a health reading before and after): in the 16 hovers of 2.7 to 22.6 s no target had more health after it than before (Seasone 30% before, 26% after 22.6 s: what burned on her went on). So each rest keeps what we have dealt. A pause after a death is
  another thing: Wavel got 25 points back in 125 s.
- **Not from a crowd that follows on foot: counted, not built** (OURS, 12 raw records of 2026-12-21 to -24; one reader, UNCHECKED). At 55% health or less with two or more denizens here, every kind of them a tracker and none a flyer: 17 rooms in four days. The open sky was at most two known steps away in 4 of them, and in none of the
  two that ended in a death. The one drag by a crowd (a constable with a detective) was over such a crowd too.
- **The mark `indoors` in the room's GMCP details decides, not its environment:** 4 take-offs from rooms of "Constructed underground" without the mark, and no flight was refused for the place in 37 (OURS). HELP FLYING: "from any outdoor location".
- **To fight a group** (the fly-kite: land, hit, fly): the trailing `fly` waits for balance and the next round's `queue addclear` deletes it. For a
  class that attacks on every balance the kite stays on the ground (2026-12-21 10:32:56 to 10:33:15: more than 8 FLY sent, not one flight).
  13 kites in nine decision logs. It costs nothing while we are healthy.
- **At low health the kite becomes the hover.** Until v4.7.830 that sent no FLY: four kites changed over on the ground, and the first FLY went out
  2 s later (2026-12-10 13:25:12: 27% health, FLY at 13%, the death). Now it takes off at once, or takes the ground escape when flight is refused.

## The claims

| Claim | Verdict | Number |
|---|---|---|
| Few denizens can fly without an affix | PROVED | 35 of the 211 kinds that we considered outside Airborne (17%) |
| Most rooms are indoors | REFUTED for us | 3,266 of 6,279 room entries were outdoors (52%), and 69% of the time |
| Flying up again faster than the tentacle can save you | one case against it | 2026-12-23 17:35: up again beside the same assassin, dragged down again after 0.7 s |
| Ormyrr Claws is a better boon than flight without balance (Child of the Sky) | OPEN: a value judgement | 10% area damage against about two flights in a record; Child of the Sky still needs balance |
| Quackers did not chase during his special attack | supported | in both fights on record he followed on none of about 10 steps out; whether a later change matters is OPEN |

## A crowd that follows and cannot fly: not built (board q9)

v4.7.854 takes the rest in the air only from a BOSS who follows. For everybody else it would hardly ever go (13 raw records of 2026-12-21 to 24, 12.7 hours; OURS, one
reader, UNCHECKED). Our health fell to 55% or less in a room with denizens 119 times:

| Who stood there | Moments | All of them follow | And none flies or drags | And the open sky one or two known steps away |
|---|---|---|---|---|
| One | 40 | 29 | 17 | 7: Wavel 5 times (built), 2 others |
| Two | 39 | 22 | 11 | 2 |
| Three and more | 40 | 9 | 8 | 0 |

The 4 moments without a boss: an ogre brute and an ogre mage, then the brute alone (ripple 57), a pair of Tash'la interceptors (62), a feral vampire (24). Lowest health 37%, nobody died.
In most rooms the way fails at the sky: 19 of the 36 had none within two steps, and 8 stood under it already, where the ordinary hover goes.

## The 35 kinds (OURS, 12 raw records 2026-12-21 to 24, one reader)

Elementals: errant and unbound firestorm, errant frost, unbound dust, greater air. Arcadian archer, royal guard and sentry, Ramean. Fairy knight, lady and minstrel of Sidhe, fomori
and banshee of Unsidhe. Expulsor and inquisitor angel, aklan servitor, armoured stormshaper. Barrow bat, lithic cave bat, giant honey bee, large phocine flyer, the bird named
"Grim, ebony vulture". Dream horror, manifested nightmare, shadowed wraithlord, diminutive sarcuva demon, steel-encased death knight. The lesser treemites (black, blue, brown, red, yellow). Bosses: Ironbeard, the
Wyrm Lord.
