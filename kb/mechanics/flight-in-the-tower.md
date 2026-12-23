# Flight in the Mnemosyne tower: what FLY gives and costs

Source: OURS, six raw wade records of 2026-12-21 to 2026-12-23 and nine decision logs, unless a row names another. Runewarden with a ring of
flying. The page began with advice from players on the Achaea Discord (2026-12-23); the maintainer's rule for it: "separate human emotion from
what we can prove using data". Each claim is a hypothesis: PROVED, REFUTED or OPEN, with the number.

## The facts

| Fact | Value | Confidence |
|---|---|---|
| Cost of FLY | 2.0 s of balance (once 4.0 s); it needs balance | OURS, 11 flights |
| Damage in the air | 0 in 9 of 11 flights (one had 76 of bleeding), after 1,000 to 19,000 in the 8 s before | OURS |
| Time in the air | 2.7 to 40.8 s, mostly 7 to 10 s | OURS |
| What ends it | `A tentacle shoots up from the ground, wraps itself around you, and drags you back to earth.`: 2 of 11, after 0.49 and 1.21 s | OURS |
| After a drag | 10,345 and 5,213 damage in the next 8 s | OURS |
| Who drags | an elite Quisalis assassin stood in the room both times; a third flight from one lasted 40.8 s | OURS, 2 of 3 |
| "It can fly." | does not mean that it follows: two Arcadian archers and two sentries stayed below for 8.6 s (2026-12-21 09:56) | OURS, one case |
| A flyer that followed us up | only under the affix Airborne (2026-12-10, a magma elemental) | OURS, one case |
| Where FLY is refused | indoors, under water (Deluge, Torrential), bound | game lines |

## When LEVI flies

- **To heal** (`S._beginEscape`, the hover): outdoors, not Airborne, not under water, the room not on fire, and no drag in this ripple.
- **To fight a group** (the fly-kite: land, hit, fly): the trailing `fly` waits for balance and the next round's `queue addclear` deletes it. For a
  class that attacks on every balance the kite stays on the ground (2026-12-21 10:32:56 to 10:33:15: more than 8 FLY sent, not one flight).
  13 kites in nine decision logs. It costs nothing while we are healthy.
- **At low health the kite becomes the hover.** Until v4.7.830 that sent no FLY: four kites changed over on the ground, and the first FLY went out
  2 s later (2026-12-10 13:25:12: 27% health, FLY at 13%, the death). Now it takes off at once, or takes the ground escape when flight is refused.

## The claims

| Claim | Verdict | Number |
|---|---|---|
| Few denizens can fly without an affix | PROVED | 17 of the 113 kinds that we considered outside Airborne (15%) |
| Most rooms are indoors | REFUTED for us | 3,266 of 6,279 room entries were outdoors (52%), and 69% of the time |
| Flying up again faster than the tentacle can save you | OPEN | LEVI does not fly again in a ripple after a drag, so there is no data |
| Ormyrr Claws is a better boon than flight without balance (Child of the Sky) | OPEN: a value judgement | 10% area damage against about two flights in a record; Child of the Sky still needs balance |
| Quackers did not chase during his special attack | supported | in both fights on record he followed on none of about 10 steps out; whether a later change matters is OPEN |

## The 17 kinds

Dream horror, lithic cave bat, manifested nightmare, shadowed wraithlord, aklan servitor, Arcadian archer, Arcadian sentry, armoured stormshaper,
errant firestorm elemental, errant frost elemental, expulsor angel, inquisitor angel, unbound dust elemental, unbound firestorm elemental, Ironbeard,
Ramean, the Wyrm Lord.
