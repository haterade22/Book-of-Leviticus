# RCA: an Infernal's round in a wade (2026-12-24)

The readiness check of an Infernal before the maintainer wades with one (board row q37). Four readers searched the code, the raw records and the
decision logs (survival, attack, data, setup); after each one a second reader tried to refute the findings with the real files. 25 findings, 17 of
them different faults; none was refuted. This page holds the HIGH ones. Players had all of this code. No death is proven to come from one of them.

| # | Severity | What was wrong | Why it was missed | What prevents it |
|---|---|---|---|---|
| 1 | HIGH, all four knights | With the boon Indiscriminate, ARC was the hit of a pull and of each trip of the hit and run. The step out waits for its balance: 4.40 s (OURS, 7 arcs; 3.50 s with a boon for speed, 22 arcs), where the swing of the spec takes 2.0 and 1.6 s. In a room that costs 20% of our health a second that is 89% | The question "can this hit be paid?" (`S.hitMayCost`) came with the riders on the room (belch, deepfreeze). ARC stands in the place of the swing, so it was on no list of riders | `ataxiaBasher_knightArc` asks for 4.4 s; on a trip the known blows of who was seen in there are asked (`ataxiaBasher_areaKept`). `test_ready_infernal_2026_12_24`, "ARC in a deadly room" and the seven cases behind it |
| 2 | HIGH, Infernal with Army of the Dead | TYRANNY became the kept hit and was sent again on each trip into the same room. The game refuses the second one ("Undead hands already claw at the living in this location."), so a trip had no hit, and after three of them the fight went on in the deadly room | The rule "once in a room" stood in the builder of the round. The kept hit is a copy of a round that was built once, and nobody asked the rule again | A kept hit never carries it: the swing of the spec goes in its place. The same test, "TYRANNY is never sent again" |
| 3 | HIGH, Dual Cutting | With no saved weapon ids both slots gave the word `scimitar`. The second WIELD named the blade that was in the hand already ("You are already wielding that."), and one hand stayed empty: half of the blows, and each RAZESLASH refused (OURS, 2026-11-06) | The tests compared the text that we send. No test held the game's rule that one word names one item. The same fault was repaired for three fight systems in v4.7.12, and there only | `ataxia.getWeapon` takes two different ids from the inventory in GMCP, before that from the last scan; if it knows none, the word goes twice in one command (`wield X X`). The same test, "5. two blades in two hands" |
| 4 | HIGH, Dual Cutting | A lost blade was never wielded again. The game refused nine attacks in a row (OURS, 2026-11-06), and nothing read the two lines | Dual Blunt, Sword and Shield and Two Handed each got their answer after an incident of their own. Nobody asked which spec has none | Trigger 842 and `ataxiaBasher_knightDisarmed`. The same test, "a lost blade: both refusals bring both weapons back" |

Fixed with them, each with a test that fails when the fix is out:

- MEDIUM: Tyranny was stamped as cast when the round was built, so a round built off balance lost it for the whole visit (the pattern `pieceDue` of
  v4.7.809 had not reached it). Soulshield waited behind Ravage and Spike, and for the rage floor, while he was dying. The two channels of the armour
  (Conqueror gives health at each kill) went out after a login only. The min-max tables named no main attack of three specs.
- LOW: the same early stamp on FURY; Soulshield's own line cleared the flag of a denizen's shield; the branch that called the hyena at the start of a
  hunt could never run; `mastery on` went to the wrong spec at the login; one row for all weapon specs in the min-max tables, and three
  figures of the admin's DPSTEST with no class.

## What they have in common

- **A piece that takes the place of the swing is on no list of riders.** 1 and 2: each rule for "what rides along" missed the hit itself. The questions
  for each hit that stands in for the swing are: what does it cost, can we pay that in a pull, and may it be sent twice?
- **A copy does not know the rules of its builder.** 2: whoever keeps a round and sends it again must ask the rules again.
- **One word names one item.** 3: whatever wields two of a kind needs two ids.
- **A repair at one spec.** 3 and 4 were repaired before, for others. The table "spec against refusal line" would have shown the empty field.

## What the check itself got wrong

- The first repair of 1 held the ARC on hidden health only in the comment: `hidden and nil or health` gives the health in both cases. The new case found it.
- The first repair of the hyena and of the channels sent both at the start or 20 s after the class change. The second reader named what that costs: the
  recall about 3 s of equilibrium in a room full of denizens, and the channel is an aggressive act, after which the game refuses a class switch for 8
  minutes. Both now wait for a quiet room in a hunt, by the rule that the recall of a strayed pet had already.

## What the review of the correction found (the same night)

Five readers, one checklist each, then a refuter. No finding was HIGH. The refuter read 14 findings above LOW: 13 hold (some name one fault twice, two were
only LOW), one was refuted, and it found one that the five had missed. All corrected, each with a test that fails without the correction (49 of 49 break-backs caught, with the second look below):

- **The correction asked our records, and "no record" counted as "no damage".** ARC still went into a room of denizens that nobody has measured. Such a denizen
  now costs what the usual one of this ripple costs; and no ARC when the trips began for one big blow or for the measured rate of that room.
- **It read the health bar that recklessness falsifies.** Soulshield now reads our estimate. The rage raze and the setting for nearly dead targets
  no longer take its 20 rage.
- **It gave the Infernal a swing for his kept TYRANNY and forgot the Apostate**, whose summon is a whole round. The test used a round that his builder never makes.
- **TYRANNY behind DEATHAURA or FURY in one round was still lost** (the refuter's own): their equilibrium held it, our balance stayed up, and 1 s of that
  reads as "the game refused it". They go in the next round now. An Apostate has one retry for the same case.
- **FURY:** the hold of 30 s wrote "it is up" although the game had just said that it dropped.
- **Two ids:** a spare third blade changed the pair in the hands; a saved id that is gone was wielded for ever; one item that came in after the import looked like
  the whole inventory; scimitars with names of their own were not found. **A lost blade:** both hands were emptied also when LEVI had nothing to put into them.
- **The channels:** nothing read the line that says that one ended.

Refuted: that the second channel waits for the balance of the first and falls on us later. Both ran at once in three captured rows of another player.

**The second look** (one reader and a refuter on the correction itself): three points, two LOW and one MEDIUM, all corrected. The rage raze stood back
for a Soulshield that the normal order had picked at full health: the code compared the text of the piece and not the reason for it. With ONE saved weapon the
hands were still emptied for a word. And a knight with two battleaxes (DSL takes them) lost both at the start of a hunt, a fault older than this branch: LEVI now
sees the two in his hands. Our own CONQUEROR can push out an older RELENTLESS; that no longer ends the tries (LOW, not seen in the game).

What these have in common: each correction was tested with the state that its author had in mind. The states that broke it were "not known", "falsified",
"another class" and "something else in the same round".

## Left open

- The game has not run this code. Live checks 985 to 993.
- QUASH stays as it was (LOW). Sent again until it lands it would hold the swing for about 3.4 s, longer than the shield stands. Whether FRACTURE
  strips the shield of a denizen for Dual Blunt is live check 990.
- Soulshield in an escape (the round is empty there): 90% of what it took comes back in 10 s, in the next room. Not built before live check 987 says when.
- An Infernal who has not learned SOULSHIELD sends it in each round while he is dying, and no other battlerage (LOW). Not held back after a silence: a stun or a
  paralysis is silent too, and then the hold would cost the one who has it his life. The refusal line is not captured.
- The three offences of an Infernal against a player read the weapon slots themselves and still name one word for both hands (LOW, older): `dwc/001`, `dwc/002`,
  `dwc/002_Infernal_Group_Lock`.
- The setting for nearly dead targets (`rageConserveThreshold`, off by default) still holds back a Runewarden's Bulwark while he is dying (LOW, older).
- Before the first inventory list a pair comes from the last scan, which can name a sold blade (LOW): the list is asked for in the same moment.
- The boon advisor has no class row for Necrotic Aura, Azmodian Frenzy, Daemon Jaws and Iniquitous (MEDIUM): for the owner of `mnemosyne/`.
- `gowade` raises the profile idwc for each spec of an Infernal when its own memory is empty (LOW, `mnemosyne/019` profileFor): for the same owner.
