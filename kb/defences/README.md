---
topic: defences
confidence: CONFIRMED (live list); the mismatches below are unverified
sources:
  - kb/raw/live/def_all-defences_2026-10-10.txt
  - kb/raw/live/curing-priority-defence-list_normal_2026-10-10.txt
code:
  - src_new/scripts/_groups.yaml          # ataxiaTables.defences (client name -> server name)
  - src_new/scripts/levi_ataxia/levi/ataxia/deffing/002_Deffing_Up.lua   # systemDefup
last_verified: 2026-10-10
---

# Defences

Defences are the other half of curing. SSC keeps a defence up when it holds a
`CURING PRIORITY DEFENCE <name> <1-25>` (the game sets no default, see
[../curing/server-side-curing.md](../curing/server-side-curing.md)). Opponents strip defences,
and several curatives raise them (see [../curing/curatives.md](../curing/curatives.md)). Two of AVOIDANCE have a page: [EPITOMISE](epitomise.md) (many attacks miss for 9 s), [METABOLISE](metabolise.md) (a second giver of the trained affliction is resisted).

## The game's defence names (live, 279)

These are the server-side names the game listed on 2026-10-10. A few fight lines that were mixed
into the paste have been left out. Any name we send in `curing priority defence <name> ...` should
be one of these.

accursedresolve, acrobatics, affinity, agithtailegend, aiming, airpocket, alertness, alligatorlegend, amamaalierlegend, antiforce, arcaneshield, arctar, aria, arrowcatching, astralform, astronomy, auroragrace, avoid, balancing, barkskin, basking, battlesong, bedevilaura, belltattoo, blackboarlegend, blackwind, bladefire, blademastery, blessingofthegods, blindness, blocking, bloodquell, bloodscent, bloodshield, blunder, blur, boartattoo, bodyaugment, bodyblock, boostedregeneration, brains, bulk, chameleon, chargeshield, circling, circulate, clinging, cloak, cohesion, coldresist, consciousness, constitution, curseward, dawnhand, deafness, deathaura, deathsight, deflect, deliverance, demonarmour, demonfury, density, devilmark, devour, diamondskin, disassociate, disperse, distortedaura, dodging, dragonarmour, dragonbreath, dreyvoslegend, drunkensailor, durability, dustform, eaglelegend, earthshield, eavesdropping, electricresist, elementalpurity, elusiveness, embattled, encircling, enduranceblessing, endure, enhancedform, epitomise, evadeblock, evasion, extispicy, extrusion, eyes, faith, fangbarrier, fervour, firefly, fireresist, fireshroud, firstaid, flailingstaff, fleetness, freedom, frenzied, frostshield, fury, ghost, golgothagrace, greased, gripping, grookbubble, groundwatch, guidedstrike, guisecurse, harmony, haste, hawkstep, heads, heartsfury, heldbreath, heresy, hiding, hyperfocus, hypersense, hypersight, immunity, incandescence, indomitability, insomnia, inspiration, insufflate, insulation, ironform, ironwill, joints, kaiboost, kaitrance, karthweatherweaving, karthwisdom, knightsvigil, kola, laelegend, lament, lay, leechlogograph, levitating, lifebond, lifegiver, lifesteal, lifevision, lipreading, magicresist, maticlegend, megalithtattoo, mentalclarity, mercury, metawake, mindcloak, mindnet, mindseye, mindtelesense, mistral, moontattoo, morph, mosstattoo, mouths, nicatorlegend, nightsight, numbness, oxtattoo, pacing, painshift, panacea, phased, pinchblock, placement, poisonresist, potentiate, preachblessing, precision, prismatic, projectiles, promosurcoat, psibreakthrough, psicomprehend, psitranscend, psivanish, putrefaction, rebounding, reflections, reflexes, regeneration, resistance, retaliation, retribution, ruin, rupturesight, satiation, scales, scholasticism, scouting, seasonelegend, secondsight, secondskin, seleucarianinspiration, seleucarianmight, selfishness, setweapon, shadowveil, shield, shieldlogograph, shikudoform, shinbinding, shinclarity, shinperfection, shinrejoinder, shintrance, shipwarning, shroud, skysight, skywatch, slippery, softfocusing, songbird, soulbleedarmour, soulbleedcling, soulcage, speed, spinning, spinningstaff, spiritbonded, spiritwalk, splitmind, standingfirm, starburst, stealth, stonefist, stoneskin, strata, sulphur, susurrating, swiftcurse, sympathy, tekurastance, telesense, temperance, tempest, tempo, tentacles, thermalshield, thirdeye, tin, tongues, toughness, treewatch, tremorsense, truestare, tumors, tune, twoartsstance, unbowed, undeathvisage, unnamablepresence, vengeance, venomsacks, vigilance, vigour, viridian, vitality, ward, waterwalking, wavedance, weakvigour, weathering, weaving, wildgrowth, willpowerblessing, wisdomofages, wolflegend, xporb

## Satiation (Healing Metabolism)

`satiation` (in the list above) is raised by the Survival ability SATIATION alone. It is NOT a full
stomach, and it needs no food. Sources: AB 1390,
[../raw/ab/survival_satiation_1390.txt](../raw/ab/survival_satiation_1390.txt) (CONFIRMED: 4.00 s of
equilibrium, 100 mana), and the user's screen, 2026-10-26 (CONFIRMED):

```
+ ( def satiation ) +
You begin concentrating on efficient digestion.
...
- ( def satiation ) -
Your digestive efficiency returns to normal.
```

GMCP adds the defence with the activation line, before any eat. It is timed: about 11.3 s
(12:22:21.449 to 12:22:32.744, no food eaten). Whether eating in the window lengthens it is UNKNOWN.
The Mnemosyne boon Healing Metabolism ("health elixirs 50% more effective while you possess the
satiation defence") is what makes it worth casting; `ataxia_satiationTick`
(`misc_scripts/022_Horn_Of_Plenty.lua`) casts it below an HP threshold (v4.7.454).

## Reflections (Magi CAST REFLECTION)

`reflections` (in the list above) is the defence of CAST REFLECTION AT ME (Elementalism, ABADMIN 703,
[../raw/abadmin/elementalism_reflection_703.txt](../raw/abadmin/elementalism_reflection_703.txt):
air and fire, BASE 3.00 s of equilibrium, 50 mana, "absorb one attack before being destroyed. You may
only have one reflection at a time", not usable paralysed or entangled). The wand of reflection and
some boons (Icosse's Favour: 8 at the start of each ripple) give the same defence.

- **Cast line, OURS** (CONFIRMED, the user's client 2026-11-28,
  [../raw/live/reflection_attack_2026-11-28.txt](../raw/live/reflection_attack_2026-11-28.txt)):
  `You cast a spell of reflection over yourself.` then `Equilibrium used: 2.34s.` (OURS; see
  [../mechanics/balance-and-queueing.md](../mechanics/balance-and-queueing.md), "Our speed factors").
- **OUR OWN ATTACK ENDS IT** (CONFIRMED, same capture): `All your reflections wink out of existence!`
  comes just before our own Stormbolt (a battlerage) lands. So a reflection protects only while we do
  not attack, battlerage included. The same line ends all of them on a dispel (other players' logs).
- **A blow it absorbed**: another player's client shows `One of your reflections has been destroyed!
  You have 0 left.` against an adventurer's attack
  (`kb/raw/logs/2026-11-01_nikita_depthswalker-vs-serpent_win_X8pRorzR.txt`:714). A DENIZEN's blow on our
  reflection prints the same line (OURS, CONFIRMED: the raw wade records, first 2026-12-22 09:23:24).
- **gmcp**: Char.Defences.Add and Remove with the name `reflections`, 1 to 5 ms ahead of the text (OURS, CONFIRMED: the
  raw records; another player's log, :693 and :713, shows the same).
- **What a drawn Icosse card gives in the tower** (OURS, all 18 draws in the raw records of 2026-12-21 to 12-24): as Serpent 8 of 8 reflections took a blow, 0.1 to 1.7 s after the draw, which costs 2.8 s of balance. As Runewarden 5 of 10 did (1.4 to 1.8 s); our own next attack ended the other 5 after 0.1 to 1.4 s, because a reap, a frenzy or the falcon needs no balance.

How the basher uses it: the Magi reflection stand, `.claude/classes/magi.md` ("The reflection stand").

## Bloodshield (the Blood Maiden cloak, ACTIVATE BLOODSHIELD)

`bloodshield` (in the list above) is the defence of ACTIVATE BLOODSHIELD, a power of the cloak of the
Blood Maiden (a talisman, so any class can use it). TALISMAN INFO QUISALISCLOAK, as quoted in
`basher/001` (the raw text is not filed in `kb/raw`): "Once it has drunk in enough blood (5 deaths,
player kills are worth double) the cloak will allow the owner to ACTIVATE BLOODSHIELD, providing a
shield that will block THE NEXT ATTACK against you", and "failing to make a kill within 3 minutes will
cause the blood reserves to deplete".

- **It is REUSABLE while the cloak is full** (CONFIRMED, OURS, 2026-12-22,
  [../raw/live/2026-12-22_bloodshield_reusable.txt](../raw/live/2026-12-22_bloodshield_reusable.txt)): a raise takes no blood. It rose at each try, 18 to 101 s after
  the one before, once with no kill between. The line `A cloak of the Blood Maiden seems to grow hot against your skin.` comes only when the blood goes from empty to
  full (the 5th kill); a kill within each 3 minutes keeps it full. Until v4.7.815 we read the cloak as one charge for five kills and raised it 3 times in 728 kills.
- **Our own attacks do not end it; one attack of theirs does** (CONFIRMED, same file: 13 raises, all ended on a denizen's attack, after up to 30 hits of ours). That is
  unlike TOUCH SHIELD, which drops when we attack. The game says `<denizen> rages, seeing his attack fall on your reflection.`, or shows only the attack. UNVERIFIED:
  whether what rides an attack (a broken limb, a venom, an entanglement) is blocked too. A player says yes (classlead 95, `../raw/classleads/reports/95.txt`); in our
  file `Your left leg breaks` and `You are confused as to the effects of the venom` follow the loss line in the same packet, but a second denizen's attack can be their
  cause.
- **It goes with us from room to room**: up for 69 s through five rooms (same file).
- **It costs EQUILIBRIUM: 0.71 s OURS** (14 readings of 0.66 to 0.71 as a Runewarden, same file; 0.78 s as a Magi, the maintainer's screen 2026-12-01,
  [../raw/live/bloodshield_eq_2026-12-01.txt](../raw/live/bloodshield_eq_2026-12-01.txt)). No `Balance used:` line, but it needs balance too: off balance the game puts
  it in the balance queue. No AB or wiki cost is filed. The factors: [../mechanics/balance-and-queueing.md](../mechanics/balance-and-queueing.md), "Our speed factors".
- **So nothing that needs equilibrium can follow it in one send.** A balance attack needs equilibrium too: our `touch tentacle` took it, and `wield` and the balance
  `combo` behind it drew `You must regain equilibrium first.` and were held (`../raw/logs/ours/2026-11-03_081009_Froedine.log`:406-411); a move draws `You are
  recovering equilibrium and cannot move yet.` (`../raw/live/mnemosyne-frost-elemental-laststand_2026-11-11.txt`:125). OURS, 2026-12-22 09:50:37: the pieces of the
  entry behind a raise (stand, the step, the hit, the tumble) were each refused with that line, held, and run together 0.8 s later.
- **Raise line, OURS** (CONFIRMED, same capture): `A crimson shield springs into existence around you, encasing your entire body.` **Loss line:** `The crimson shield
  surrounding you winks out of existence.` (trigger `highlighting/039`; its source is not filed).
- **Empty, it refuses, OURS:** `You have not shed enough blood to activate your cloak's power.` (`../raw/live/2026-12-15_tenderised_flesh_salve_death.txt`:559; trigger 840).
  GMCP lists the defence as `bloodshield`. NOT captured: how long it lasts with no attack (longest: 69 s). UNVERIFIED: prone or under an aggression aura it can refuse.

How the basher uses it: `.claude/projects/basher/05-safety-systems.md`, "Blood Maiden Cloak".

## Our names that are not in this list

`ataxiaTables.defences` (inline in `_groups.yaml`) maps a client-side name to the SERVER-SIDE name
(`.claude/projects/basher/00-reference-from-claude-md.md`, "Defence tables"). Checked against the list above, 9 of its 153 values are missing:

| Client name | Our server-side value | Game list has | Likely meaning |
|---|---|---|---|
| tune | `blade tune` | tune | A command, not a name |
| acrobatics | `acrobatics on` | acrobatics | A command, not a name |
| harrying | `dance harrying` | (absent) | A command; also not an SSC defence |
| avoid | `avoid ` (trailing space) | avoid | A typo |
| boostedregeneration | `boosting` | boostedregeneration | Wrong name |
| parrying | `parrying` | (absent) | Not an SSC defence |
| compoundmask | `compoundmask` | (absent) | Not an SSC defence |
| simultaneity | `simultaneity` | (absent) | Not an SSC defence |
| clarity | `clarity` | (absent) | Not an SSC defence |

**Traced: none of these values reaches SSC.** The table is MIXED: most values are server
names, but four are the commands that raise the defence (`blade tune`, `acrobatics on`,
`dance harrying`, `avoid <type>`). Every reader tries the client KEY first:
`supportedDefence` matches either side, and `defs valid` checks `ataxia.defences[key] or
ataxia.defences[value]`. `systemDefup` builds its `curing priority defence ... 25` command from
the defup PROFILE's keys. So the values above are harmless.

**Tested 2026-10-10: one bad name does not sink the batch.** The defup command is ONE batched
command, and some keys our tables accept are not SSC defences (parrying, compoundmask,
simultaneity, clarity, harrying). `curing priority defence harrying 25 grookbubble 25` answered
"You may not set a priority for the 'harrying' defence." and still set grookbubble
(`kb/raw/live/defence-batch-test_2026-10-10.txt`). That refusal line is how to spot a bad name.

The four wades of 2026-12-15/16 (`D:/LEVI-Data/.wades/raw/`, OURS) refused `harrying` (3), `lifesteal` (3) and `hawkstep` (1)
the same way; `ataxia_defenceTakesPriority` (`deffing/002`) leaves them out since v4.7.708.

## What some defences do NOT stop in the tower (OURS, 2026-12-16)

From the same four wades, with the `+def`/`-def` rows of the record giving the state at each line (SINGLE: one player, one
week; the counting script was not kept in git):

- **Levitation stops no slip on the ice.** "You slip and fall on the ice as you try to leave." came 58 times while
  `levitating` was up (36 while down); "Your mount slips and falls on the ice as you try to leave." 228 times, all up.
- **Levitation stops no earth launch.** "The earth heaves, violently launching you skyward where your head collides
  painfully with the ceiling." 18 times, all while levitating.
- **Blindness with mindseye did not stop a basilisk's petrify** (`.wades/deaths/2026-12-09_135637.md`; whether blindness
  without mindseye stops it is open there).
- **The cloak against a denizen's summons is not known.** A manifested nightmare summoned us back into its room twice
  (`kb/raw/live/survey_silence_death_2026-12-03.txt`, "You've been summoned by the power of a manifested nightmare.");
  whether the cloak was up then, and whether it would stop it, is live check 248.

The PvE keep-list built on these: `.claude/projects/defense/README.md`, "The PvE keep-list".

**Astronomy's GMCP description does not name the body.** `ataxia.defenceDescs.astronomy`, read 2026-12-16 through Mudlet's
MCP (OURS): "The celestial bodies can provide some beneficial conditions depending on which one your city is resonating
with." So the city's focus (sun, moon, nebula, Ethian; ABADMIN `alchemy_astronomy_16`) cannot be read from GMCP; ASTRONOMY
STATUS may name it (live check 249).

## Insomnia and sleep under server-side curing (OURS and ANOTHER PLAYER, 2026-12-16)

- **The server's curing raises insomnia again at once, and wakes us at once.** Against Arcturus
  (`<profile>/fightlogs/2026-12-16_085948_Arcturus.log`, not in git: it holds chat) our insomnia was stripped 5 times. The first four times it was
  back 0.05 to 0.18 s later (the fifth was 4 s before our death) (`-def insomnia` to `+def insomnia`: 09:02:26.241 to .370, 09:04:44.441 to .625,
  09:06:01.922 to .969, 09:08:03.748 to .894). Four of the strips put us to sleep in the same instant ("You feel incredibly
  tired, and fall asleep immediately."), and `-aff sleeping` came 0.04 to 0.13 s later. CONFIRMED (count), SINGLE (one fight).
- **Two sleep curses in one DEADEYES strip and sleep; a hypersomniac does NOT stay asleep. CONFLICT (corrected 2026-12-17).** Claes had
  insomnia up; Pharaus's first stare cleared it, the second slept him, and he fell prone (`kb/raw/logs/2026-11-01_claes_runewarden-vs-apostate_loss_LcJC-rJ5.txt`:925-937).
  He had hypersomnia (the nightmare's, given at 22:06:16.6, 20.5 and 24.8: about every 4.1 s, rows 372, 463, 545), yet his curing sent WAKE and he woke 4 ms
  later ("You open your eyes and yawn mightily.", :938-940, 22:06:44.042); the tramples hit a PRONE, truelocked target. An earlier text here said he slept 8.3 s.
  ANOTHER PLAYER, SINGLE. Live checks 282-285 measure it; the Apostate's sleep finisher is off by default: `.claude/classes/apostate.md`, "Kill routes (all)".
- With the boon Restoral we do not wake at once: `../mechanics/mnemosyne-boons.md`, "Restoral".
