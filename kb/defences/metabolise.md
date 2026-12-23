# METABOLISE

A defence of AVOIDANCE (a general skill, 55,999 skillpoints), so every class can have it. The game's record
(`kb/raw/abadmin/avoidance_metabolise_3275.txt`): `METABOLISE <affliction>` trains the body on ONE affliction. A first giver
afflicts as normal. When ANOTHER player gives the same affliction again inside "around two seconds", it is resisted. The
same player's second give still lands. Only an affliction that the tree cures, or that is cured by eating or smoking. Only
against players. BASE 3.00 s of equilibrium.

## The line

    Gritting <his|her> teeth, <name> drives off the attempt to afflict <him|her> with <affliction>.

- **It names no attacker.** It follows the hit whose affliction was resisted, and with two venoms it follows the SECOND hit
  line and can name the first venom (OURS, `2026-11-19_131350_Pharaus.log` 13:14:07.739: curare and kalmia on the dirk, both
  prick lines, then the drive-off of paralysis).
- **OURS, all 70 fight logs of 2026-10-27 to 2026-12-21, two counts agree:** 113 of these lines, 110 for paralysis and 3
  for asthma. So the players we meet train paralysis. 8 of them came right after a hit of ours. In 7 of the 8 the earlier
  paralysis was already cured, so the target had none; in the eighth (`kb/raw/logs/ours/2026-10-27_135412_Tabethys.log:2053`)
  an ally's paralysis of 0.25 s before was still there.

## What it means for a group

Two of us who give paralysis to one target inside 2 s waste the second one when he trained it. No class of ours chooses
another affliction for that yet: none of our 6 captured spine smashes was driven off (OURS), so the gain is not shown.

## What our code does (v4.7.800)

Trigger `832_Drives_Off_An_Affliction` calls `ataxia_drivenOff` (ataxia/017). It takes back only OUR newest give of that
affliction (under 0.05 s and 4 game lines old), and only when the line before the drive-off is ours: an ally's attempt can be driven
off 52 ms after our own hit (OURS, `2026-12-21_135420_Titonus.log` 14:00:43.349), and then ours stays. The other afflictions
of the hit stay, and so does one that he already had. The word also leaves the party call that waits its 0.1 s
(`ataxia_partyAffsDrop`, ataxia/016), and the opponent model forgets that one landing (`O.onBlocked`, ataxia/014). Details: `.claude/projects/affliction-tracking-v3/README.md`, "A blocked attack".

## Open

- An ally's attempt whose own hit line we do not see, driven off right after a line of ours: the two cannot be told apart.
- Which other afflictions players train.
