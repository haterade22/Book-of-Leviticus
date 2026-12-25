---
topic: limb-damage
confidence: CONFIRMED (HELP 13.9), partly dated, see notes
sources:
  - kb/raw/help/13.9_body-part-damage.txt
see_also:
  - docs/limb-damage-mechanics.md      # the established, detailed reference
  - memory/slc.md                      # our own limb tracking (Self Limb Counter)
last_verified: 2026-10-10
---

# Body part (limb) damage

There are six parts: **head, torso, left arm, right arm, left leg, right leg**. An attack aimed
at a part damages both your health and that part. The health damage is lower than an unaimed
attack's. Each part moves through states:

| Part | State 1 | State 2 |
|---|---|---|
| Head | stupidity | clumsiness and stuttering (HELP 13.9 of 2026-12-15; the copy before said "concussion". Not yet seen in a fight) |
| Body (torso) | minor bleeding | serious bleeding |
| Limbs | limb breaks | limb is mutilated and broken. **Restoration must be applied before mending works.** |

**Damage is not the same as a break** (HELP's own emphasis). A damaged limb has lost its ability
to heal: mending alone does nothing until restoration has been applied.

**Parrying:** with PARRYING (Weaponry) and a weapon that can parry wielded, attacks aimed at a
body part can be parried for no damage. Aiming at body parts needs TARGETTING (Weaponry).

**What beats a parry** (2026-12-16; the measures: `tools/pvp_scorecard.py`, section 10):

| Cause | What we see | Confidence |
|---|---|---|
| Nausea on us | `<T> bats your weak attempt to defend against his attack aside.` before his blade | OURS: 10 of 10 such lines with nausea on us (Arcturus log 2026-12-16, Mudlet profile `fightlogs/`, not filed in `kb/raw`); the same line in Mystor's log (`kb/combat/fights/2026-10-11_mystor_shikudo-vs-infernal-dwc_win_vNTjvghY.md`:758) |
| Paralysis on us | No line: the blade at the parried limb lands | OURS, one fight: 18 of 18 landings at the parried limb had paralysis on us, 0 of 27 parried blades did. The cause is a correlation; `.claude/classes/monk.md`:1085 says the same (PLAYER) |
| Enmesh | "unable to parry due to being partially bound" | `database.md` (AFFLICTION SHOW) |
| Airfisted (Blademaster AIRFIST) | "hinder their attempts to parry" | `database.md`; `kb/classes/blademaster.md`:137 (WIKI) |
| Vinewreathed (Sylvan VINEWREATHE) | no parry of a Viridian's thornrends | `database.md`; `kb/classes/sylvan.md`:58 |
| Monk HYPERFOCUS (half damage on that limb), Gaital form | "avoiding all attempts to parry strikes against that limb" | `kb/classes/monk.md`:183,189 (WIKI) |
| Priest UNFLINCHING | strikes through the next parry | `kb/classes/priest.md`:237 (WIKI) |
| Unnamable TONGUES | 50% chance to negate a parry | `kb/classes/unnamable.md`:219 (WIKI) |
| Tekura JAB ARMS | one hit through a static parry | classleads #89, #391 (`tools/kb_classleads.py show 89`) |

No line of the WIKI rows is captured in any log we hold. Skull fractures give periodic nausea (`database.md`), so a head
route also opens the parry.

**Pre-applying restoration** (MAINTAINER, 2026-12-17: "because restoration takes 4 seconds to heal a limb, you can
anticipate, because of the class and what is already prepped on you, when they will break level 2 the limb and apply it
before they break it and you will have it healed a little after they break it"). A restoration picks its limb when it
RESOLVES, 4.0 s after it goes on (OURS: `kb/raw/logs/2026-11-01_unknown_earthlord-vs-blademaster_loss_OwkA-G99.txt`, rows
470-573). So a restoration put on just before the opponent's break heals that limb shortly after it. The forecast comes from
his class (which limbs his kill needs, which rung breaks them) and the prep already on us (each limb's damage and his last
hit). The limb to forecast is the one his KILL needs, not always the legs (MAINTAINER, 2026-12-17: "Some classes need your
head or torso more than your legs (DWB, Runewarden DWC, Monk, etc)"); `kb/classes/threat-matrix.json` lists the limbs each
class aims at (`aims_at`), not which limb its kill needs first: that column is `kill_limbs`, hand-kept in `kb/classes/kill-limbs.json` (since 2026-12-17). The cost: a restoration with no
limb to heal is wasted, and the salve balance is gone for 4 s (OURS, 6 of 6 in our logs). Our code does only the narrowest
case (both legs one hit from a break): `.claude/projects/defense/README.md`, "Restoration before a double leg break". The
general, learned form is open work (`.claude/projects/opponent-model/README.md`). Opponents can punish a pre-restoration
(classlead #69, approved in principle).

## Moving on bad legs

| Action | One leg broken or damaged | Both legs out | Prone | Confidence |
|---|---|---|---|---|
| STAND | Refused: "Both of your legs must be free and unhindered to do that." | Refused (same line) | (needs the stand) | CONFIRMED: Mystor's logs (10 of 10, one leg), `kb/CONFLICTS.md` row 99 |
| Walk | Goes through | Not captured | Needs the stand first | One leg: CONFIRMED (same logs) |
| LEAP | Refused (same line) | Refused (same line) | Refused | CONFIRMED: our death log, v4.7.448 |
| TOUCH SHIELD | Standing: not captured (ABADMIN #1476: "Requires legs: 0") | Standing: not captured | Refused: "You must be standing first." A `freestand` entry is held until you stand | Prone: CONFIRMED live, OURS, `kb/raw/live/shield-touch-prone_2026-11-24.txt` (sitting). The ABADMIN record (`kb/raw/abadmin/tattoos_shield_1476.txt`) lists no standing check: its "Pre checks:" is empty, so its flags are data, not proof |
| TUMBLE | Goes through | Goes through | Goes through | ABADMIN Tumbling #1393 "Requires legs: 0" (`kb/raw/abadmin/survival_tumbling_1393.txt`); the user, 2026-11-23: "You can tumble with broken legs"; OURS, prone with `rl1`: `kb/raw/live/mnemosyne-tumble-loop_2026-11-09.txt` 12:52:30 (the stand refused, then "You begin to tumble agilely to the north.") |

**Prone on a bad leg, no shield can go up:** TOUCH SHIELD needs the stand, and the stand is refused on
any damaged, broken or mangled leg (rows above; reasoned from the two CONFIRMED rows, not captured as one
sequence). The basher therefore starts no last stand in that state and lets the retreat (the tumble) run
(`.claude/projects/basher/README.md`, the last stand, v4.7.521). Prone on sound legs, it queues
`queue prepend eqbal stand` after the shield (`ataxiaBasher_queueShield`, `basher/001_Bashing_Functions.lua`).

TUMBLE is refused when paralysed or entangled (ABADMIN: "Useable entangled: No", "Useable
paralysed: No"), and a move made during the tumble aborts it (`You cease your tumbling.`). So on bad legs or prone, the way out
is TUMBLE, and it needs no cure first. The Mnemosyne swarm tumbles on any bad leg since v4.7.513
(`.claude/projects/mnemosyne/07-explorer.md`, "After an escape, and when the legs give out").

**What happens to us DURING a tumble does not cancel it** (CONFIRMED from raw logs, OURS, read 2026-12-14). A tumble lands 3.91 to
4.09 s after `You begin to tumble` (21 timed ones; at once with Acrobat). These came inside the 4 s, and it landed on time:

| Inside the tumble | Log (start, landing) |
|---|---|
| A stun (`You are no longer stunned.` in between) | `<profile>/wades/deaths/2026-12-07_164429.txt` 16:44:24.096, 28.120; `2026-12-14_102918.txt` 10:25:28.068, 32.020 |
| A knockdown and a stun | `kb/raw/live/mnemosyne-tumble-loop_2026-11-09.txt`:72-115 and :339-377 |
| Impaled, prone, both legs out | `kb/raw/live/mnemosyne-tumble-back-in_2026-11-09.txt`:2-48 |
| Paralysis | `2026-12-04_135230.txt` 13:50:12.844, 16.88; 13:50:39.170, 43.15 |
| Transfixed | `2026-12-11_143519.txt` 14:35:12.011, 16.070 |
| Stupidity (the prompt tag `stu`) | `kb/raw/logs/2026-08-19_leviticus_blademaster-vs-sentinel_loss_Sentinel.txt`:2600-2720 |

Not captured: whether a queue clear (`clearqueue free`, `cq all`) stops a running tumble of ours. INFERRED no: the clear empties queues (HELP 4.6.1), and
AB Tumbling names only an attempt to move (one case of ours: the end of this page).

**GMCP steps a leg down by two messages:** `-aff damagedrightleg`, then `+aff brokenrightleg`, then "Your right leg feels stronger and healthier."
(OURS, `kb/raw/logs/ours/2026-11-25_094536_Ficus.log`:1250-1252; the last stage is `-aff brokenrightleg`, "The bones in your right leg mend.",
:1315-1318). So a removed `damaged...leg` is no mended leg.

A tumble can still be lost with no line: 2026-12-11_144044 at 14:40:36.469 (not landed at 40.965). The cause is NOT KNOWN. In
the decision logs of 2026-11-29 to 12-14 at least nine of 847 tumbles were lost that way. So only `You cease your tumbling.` or the time proves a loss.

## How this maps to our code

- Our affliction names use the current scheme: `broken<limb>` (mending), `damaged<limb>` /
  `mangled<limb>`, `damagedhead` / `mangledhead` (restoration), plus `concussion`,
  `crackedribs` and the trauma/fracture families. HELP 13.9's "State 1 / State 2" wording is
  older than these names. Treat it as the concept, and the catalog's code keys as the vocabulary.
- **Salve order is a real trade-off.** Mending/restoration share the salve balance with burning,
  crackedribs, fractures and traumas. See [cure-channels.md](cure-channels.md).
- Our own limb damage percentages are tracked by SLC (`selfLimbDamage`). Target limbs are tracked
  by `lb[target]`.

**What a change of parry costs** (OURS, 64 fight logs, 69 sends of `parry <limb>`, read 2026-12-18): it needs balance AND
equilibrium, and it uses neither. Off balance the game queues it: `parry left leg was added to your balance queue.` (24 of the
69 sends met that row or a refusal; `kb/raw/logs/ours/2026-12-02_104923_Harkon.log`:2341-2342). It is confirmed by
`You will now attempt to parry attacks to your <limb>.`, a median of 0.13 s after a send on balance. So the parry can change
once per return of our balance (about 2.1 s in the Arcturus fight of 2026-12-16), not at each prompt. A parried blade reads
`You parry the attack with a deft manoeuvre.` and names no limb: the limb is the one we parry.

## RESTORE: every broken limb at once (OURS, 2026-12-21)

RESTORE (Survival) heals all broken limbs in one use. It needs no boon and no arm: it ran with both arms and both legs broken.

| Broken limbs | Equilibrium | Seen |
|---|---|---|
| none (with the boon Robust Restoration) | 2.67 s | 7 of 7, 2026-12-16 |
| 1 | 2.14 s | once, 11:57:06 |
| 4 | 7.14 s | twice, 11:54:22 and 11:56:54 |

These are OURS (diadem worn); BASE is 3.00 s and 100 mana, and "these increase with 1/2/3/4 limbs broken" (`AB SURVIVAL RESTORATION`). Four limbs cost 266 mana at most.
Why no broken limb cost more than one is UNKNOWN. It needs balance as well. It does not heal a damaged or a mangled limb (`locks.md`, "Salvelock").
Evidence: `kb/raw/live/2026-12-21_mending-out_restore.txt`.

**With both arms broken** the game refuses each attack ("You cannot do that because both of your arms must be whole and unbound.", 204 times), and the server
curing ate no mineral from the rift, so every other affliction stayed. **With one whole arm** the Avatar's CLAW lands (38 times). What our code does:
`.claude/projects/mnemosyne/README.md`, "Broken limbs".

**What stops a tumble of ours: only a second move order.** In our 13 raw wade records of 2026-12-21 to 24, 556 tumbles landed and one stopped ("You cease your
tumbling."): our own second tumble order, sent in the moment of the landing (OURS, 2026-12-23 16:51:51.977). Not captured: an ability without a move, such
as the Blademaster's SHIN PHOENIX, inside the 4 s; INFERRED that it does not stop the tumble. At 25% health the full heal is worth more than the step.
