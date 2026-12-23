---
topic: denizen-blows
confidence: OURS (counted from our wades)
generated_by: tools/mob_db.py export
---

# What a denizen of the Mnemosyne does, in numbers

GENERATED from `denizen-blows.json`. Do not edit. How it is measured: the head of `tools/mob_db.py`.

Damage at `Denizen levels increased by: 200`, to the maintainer's characters, after armour, resistances and boons: for another player the types and `x` (the blow against the usual blow of a denizen) stay true, the numbers do not. rough = from the totals of ripples; its attack line is not recorded, and a part can be another denizen's.

**The level row.** `Denizen levels increased by` is 40 x (ripple div 5) + (-10, 0, 5, 10, 15 for ripple mod 5 = 0, 1, 2, 3, 4). It is the same in every wade (OURS: all 507 WADE STATUS rows of ripples 2 to 48, 2026-12-15).

**Growth with the level** (blow = a x (1 + b x level), fitted inside one wade, OURS): b = 0.0032 for fire, cold, electricity, magical, psychic, poison and asphyxiation; b = 0.0 for cutting and blunt. That of cutting and blunt is UNVERIFIED: the totals of ripples give 0.0, single attacks of raw records 0.004. 0 = no growth is used.

**The speed row and the rhythm.** `Denizen speed increased by` is ripple div 5 (OURS: all 471 rows that have it). One denizen attacks every 2.5 s at +4, 2.0 s at +5, 2.1 s at +6, 2.0 s at +7, 2.0 s at +8, 2.0 s at +9, 1.5 s at +10, 1.5 s at +11, 1.5 s at +12 (OURS, raw record, one denizen in the room, the middle of 5 denizens or more at each speed). So from ripple 50 on the same denizen hits about a third more often. **CONFIRMED (OURS, Season 3, records of 2026-12-21 and 2026-12-22): 2.0 s in ripples 40-49 (20 medians of one denizen), 1.5 s from ripple 50.** In Season 2 the 1.5 s began at ripple 40; the game slowed the denizens of ripples 40-49 (classleads 179 (2026-12-19), BASE).

## The ongoing effects

The maintainer, 2026-12-15: "You need to also account for the wade ongoing effects because they denizens may just be afflicting us due to those". So "gives" below is what a denizen gives with no such effect to explain it. An effect has its own line; the afflictions that came with that line (OURS):

| effect | fires with | gives | a blow of its own | a denizen's blow |
|---|---|---|---|---|
| Agoraphobic | 17% of 564 hits | epilepsy, paralysis | 888 electricity (n 52) |  |
| Alchemical | 96% of 156 hits | temperedmelancholic, temperedcholeric, temperedphlegmatic, temperedsanguine |  |  |
| Blazing | 5% of 629 hits | burning | 808 fire, every 5.0 s (n 521) |  |
| Claustrophobic | 9% of 368 hits | concussion | 319 physical blunt (n 29) |  |
| Deluge | - |  |  | cold x1.45 |
| Iceblood | 99% of 225 hits | shivering, frozen |  |  |
| Khentimen's Enmity | 100% of 345 hits | sandfever, mycalium, flushings, rebbies, pyramides |  |  |
| Last Word | - |  | 1576 unblockable (n 96) |  |
| Meldscorned | 85% of 797 hits | retribution, depression, shadowmadness, hypochondria, parasite |  | psychic x0.84 |
| Mindworm | 96% of 181 hits | stupidity, epilepsy, dementia, hallucinations, pacified, confusion, lovers, recklessness |  |  |
| Suffering of Abbadon | - |  | 1214 physical cutting (n 33) |  |
| Venomous | 100% of 800 hits | haemophilia, asthma, paralysis, prone, clumsiness, disloyalty, sensitivity, dizziness |  |  |

## angel

| denizen | n | typical blow | biggest | x | every s | whole room | types (share) | gives |
|---|---|---|---|---|---|---|---|---|
| inquisitor angel | 14 | 1463 | 1725 | 1.4 | - | 1531 | magical 62%, physical cutting 20%, fire 18% |  |
| expulsor angel | 19 | 1059 | 2207 | 1.01 | - |  | physical cutting 62%, physical blunt 38% |  |
| muscular angelic razer | 32 | 994 | 1364 | 0.95 | - |  | psychic 64%, physical cutting 36% | prone, stupidity |
| lithe angelic razer | 19 | 957 | 1298 | 0.91 | - |  | psychic 55%, physical cutting 45% |  |
| terias, the observer (rough) | 147 | 1603 | - | - | - |  | fire 42%, psychic 41%, physical cutting 16% |  |

- **expulsor angel**: "a single beat of her wings carries <d> briefly aloft before she dives towards you in a silent blur, driving her javelin deep into the juncture of your neck and shoulder." (n 7, 1861 physical cutting) / "batting away your defences, <d> drives her javelin deep into your exposed body." (n 8, 845 physical cutting) / "gliding effortlessly through your defences, <d> smashes her buckler into your extremities with dreadful force." (n 3, 1059 physical blunt) / "<d> slams her buckler into your sternum with brutal force." (n 3, 1033 physical blunt)
- **inquisitor angel**: "<d> raises her palm and sends a wave of energy to slam painfully into you." (n 7, 1560 magical) / "<d> tilts her head slightly to the side and immediately a multitude of bleeding wounds open up on your body." (n 6, 842 physical cutting)
- **lithe angelic razer**: "taking a brisk step backwards, <d> glares piercingly at you with unseeing eyes, her movements filled with contempt. without warning, pain flares in your consciousness, radiating from your cranium to fill your body with rending agony." (n 8, 1204 psychic) / "<d> abruptly blurs into motion, leaping through the air and slicing into you with her longswords. an instant later, her full weight crashes into you as she plants one foot on your chest and kicks off, before floating to the ground a few paces away." (n 8, 838 physical cutting) / "advancing upon you swiftly, <d> swings her left-hand longsword in a powerful overarm arc, inflicting a withering strike that crushes your bones." (n 4, 916 physical cutting)
- **muscular angelic razer**: "taking a brisk step backwards, <d> glares piercingly at you with unseeing eyes, his movements filled with contempt. without warning, pain flares in your consciousness, radiating from your cranium to fill your body with rending agony." (n 16, 1242 psychic, gives stupidity) / "<d>'s wings flare powerfully, sending him colliding into you with his shoulder. the impact tosses you to the ground like a rag doll, and you can do naught but watch as his hands move in a blur, liberating from its sheath a bastard sword, and guiding it through the air to slice painfully into your exposed form." (n 10, 796 physical cutting, gives prone) / "closing with you briskly, <d> punches out with his sheathed sword, winding you with a hefty blow to the stomach. stepping back unhurriedly, he pulls the sword from its scabbard and slashes at you twice in quick succession." (n 11, 889 physical cutting)

## beast

| denizen | n | typical blow | biggest | x | every s | whole room | types (share) | gives |
|---|---|---|---|---|---|---|---|---|
| regal bloodhound | 27 | 1705 | 2023 | 1.63 | 2.0 |  | psychic 63%, physical cutting 20%, physical blunt 17% |  |
| shadowy basilisk | 32 | 1397 | 2698 | 1.34 | - |  | psychic 73%, poison 27% | paralysis |
| fungal toad | 9 | 1124 | 2415 | 1.07 | 1.8 | 1297 | unblockable 53%, physical blunt 26%, poison 21% | asthma |
| whisper spider outrider | 10 | 1028 | 3289 | 0.98 | 4.0 |  | asphyxiation 70%, physical blunt 30% |  |
| giant centipede | 35 | 849 | 1574 | 0.81 | 2.0 |  | physical cutting 100% |  |
| sinister glubber | 28 | 750 | 830 | 0.72 | 1.5 |  | physical cutting 100% | brokenleftarm, brokenleftleg |
| sleek dirangi | 93 | 718 | 1115 | 0.69 | 2.1 |  | physical cutting 83%, physical blunt 17% | prone |
| lean dirangi | 87 | 711 | 1092 | 0.68 | 2.1 |  | physical cutting 77%, physical blunt 23% | prone |
| school of bloodthirsty piranha | 10 | 656 | 692 | 0.63 | 1.0 |  | physical cutting 100% |  |
| savage boar (rough) | 31 | 2137 | - | - | - |  | unblockable 72% |  |
| massive swamp python (rough) | 81 | 2110 | - | - | - |  | asphyxiation 56%, physical cutting 28%, physical blunt 16% |  |
| diamond-back rattlesnake (rough) | 25 | 1701 | - | - | - |  | poison 62%, physical blunt 26% |  |
| fierce black panther (rough) | 38 | 1520 | - | - | - |  | unblockable 71%, physical cutting 29% |  |
| fearsome lion (rough) | 116 | 1452 | - | - | - |  | unblockable 43%, psychic 36%, physical cutting 21% |  |
| giant crow (rough) | 41 | 1440 | - | - | - |  | physical cutting 100% |  |
| mr. quackers, the duck (rough) | 148 | 1266 | - | - | - |  | psychic 55%, physical blunt 26%, physical cutting 20% |  |
| black-tongued lizard (rough) | 43 | 1256 | - | - | - |  | poison 55%, asphyxiation 36% |  |
| giant honey bee (rough) | 138 | 1254 | - | - | - |  | psychic 50%, physical cutting 48% |  |
| crimson pyrapede (rough) | 57 | 1232 | - | - | - |  | fire 100% |  |
| unholy praying mantis (rough) | 43 | 1156 | - | - | - |  | unblockable 47%, poison 27%, physical cutting 26% |  |
| ochre-necked oryx (rough) | 24 | 1154 | - | - | - |  | physical blunt 48%, physical cutting 29% |  |
| woolly mammoth (rough) | 129 | 1141 | - | - | - |  | unblockable 82%, physical blunt 18% |  |
| imposing cockatrice (rough) | 93 | 1102 | - | - | - |  | physical cutting 100% |  |
| grim, ebony vulture (rough) | 77 | 1091 | - | - | - |  | asphyxiation 65%, physical cutting 35% |  |
| savage morsuleus (rough) | 220 | 1052 | - | - | - |  | poison 45%, physical cutting 33%, physical blunt 22% |  |
| striped adder (rough) | 116 | 943 | - | - | - |  | poison 44%, asphyxiation 38%, physical blunt 17% |  |
| monstrous lycopod (rough) | 51 | 942 | - | - | - |  | poison 58%, physical cutting 37% |  |
| huge, ferocious manticore (rough) | 44 | 910 | - | - | - |  | physical cutting 65%, physical blunt 35% |  |
| massive polar bear (rough) | 63 | 909 | - | - | - |  | asphyxiation 60%, physical cutting 40% |  |
| giant spider (rough) | 53 | 899 | - | - | - |  | physical blunt 63%, physical cutting 37% |  |
| dyissan whelp (rough) | 63 | 842 | - | - | - |  | poison 52%, physical blunt 48% |  |
| moon bear (rough) | 26 | 840 | - | - | - |  | physical blunt 82% |  |
| large moor grouse (rough) | 76 | 815 | - | - | - |  | psychic 65%, physical cutting 24% |  |
| shaggy water buffalo (rough) | 34 | 813 | - | - | - |  | physical blunt 100% |  |
| vashnarian condor (rough) | 39 | 798 | - | - | - |  | physical cutting 72%, physical blunt 28% |  |
| lesser red treemite (rough) | 31 | 788 | - | - | - |  | fire 57%, physical cutting 43% |  |
| lesser blue treemite (rough) | 25 | 750 | - | - | - |  | poison 100% |  |
| ebon-hued prowler (rough) | 210 | 748 | - | - | - |  | physical cutting 75%, physical blunt 22% |  |
| ferocious manticore (rough) | 93 | 746 | - | - | - |  | physical cutting 66%, physical blunt 34% |  |
| cunning black wolf (rough) | 30 | 739 | - | - | - |  | physical cutting 59%, magical 34% |  |
| barrow bat (rough) | 66 | 731 | - | - | - |  | physical cutting 88% |  |
| mountain grizzly (rough) | 70 | 724 | - | - | - |  | physical cutting 84%, asphyxiation 16% |  |
| bighorn sheep (rough) | 53 | 685 | - | - | - |  | physical blunt 100% |  |
| large phocine flyer (rough) | 405 | 685 | - | - | - |  | physical blunt 81%, psychic 18% |  |
| muscular mountain lion (rough) | 96 | 678 | - | - | - |  | physical cutting 100% |  |
| lithic cave bat (rough) | 77 | 672 | - | - | - |  | physical cutting 53%, physical blunt 47% |  |
| jackalope (rough) | 138 | 654 | - | - | - |  | physical blunt 52%, physical cutting 48% |  |
| dark, lithe puma (rough) | 114 | 638 | - | - | - |  | physical cutting 97% |  |
| rockhide basilisk (rough) | 43 | 628 | - | - | - |  | physical cutting 69%, psychic 31% |  |
| monitor lizard (rough) | 34 | 627 | - | - | - |  | physical cutting 100% |  |
| lesser black treemite (rough) | 43 | 624 | - | - | - |  | physical blunt 55%, physical cutting 29% |  |
| plated fernbeast (rough) | 68 | 591 | - | - | - |  | physical blunt 72%, physical cutting 28% |  |
| wildcat servant (rough) | 95 | 554 | - | - | - |  | physical cutting 75%, physical blunt 25% |  |
| mature mountain wildcat (rough) | 65 | 540 | - | - | - |  | physical cutting 100% |  |
| lesser brown treemite (rough) | 27 | 518 | - | - | - |  | physical cutting 52%, physical blunt 40% |  |
| massive jade spider (rough) | 27 | 493 | - | - | - |  | physical blunt 64%, physical cutting 36% |  |
| giant quartz beetle (rough) | 41 | 484 | - | - | - |  | physical cutting 100% |  |
| giant bat (rough) | 47 | 363 | - | - | - |  | physical cutting 99% |  |

- **fungal toad**: "with a resonant croak, <d> spews a breath of nocuous spores in your direction." (n 3, 2217 unblockable, gives asthma) / "leaping with her muscled hindlegs, <d> slams her bulk into you." (n 4, 803 physical blunt)
- **giant centipede**: "rearing up on its hind legs, <d> darts forward and bites a chunk of flesh from your abdomen." (n 18, 1315 physical cutting) / "<d> suddenly leaps up at you, sinking its tiny, razor-sharp teeth into your flesh." (n 16, 1024 physical cutting) / "whipping itself around in a coil, <d> strikes at you with tiny, razor sharp teeth." (n 10, 792 physical cutting)
- **lean dirangi**: "leaping forward, <d> savagely bites into your leg and clamps down." (n 53, 676 physical cutting) / "<d> rises up on her hind legs and viciously mauls you across the face." (n 30, 728 physical cutting) / "<d> leaps up into the air with blinding speed, bouncing nimbly off a wall before landing directly on top of you, knocking you to the floor." (n 18, 908 physical blunt, gives prone)
- **regal bloodhound**: "<d> rears its head and lets loose a blood curdling howl that reverberates throughout your skull, eliciting excruciating pain at the temples." (n 16, 1705 psychic) / "barking furiously, <d> lunges at you with unrestrained ferocity and sinks his teeth deep into your flesh." (n 9, 1253 physical cutting) / "<d> lunges towards you with bone shattering force, colliding into you and knocking you to the ground." (n 7, 1750 physical blunt)
- **school of bloodthirsty piranha**: "sharp teeth dig into your skin as a vicious piranha jumps out of the water and bites you." (n 5, 636 physical cutting) / "your blood runs freely as a vicious piranha swims past and slices into you." (n 3, 649 physical cutting)
- **shadowy basilisk**: "your thoughts scatter to the wind as <d> gazes into your mind." (n 11, 1733 psychic) / "your muscles begin to slowly petrify, locking in place as <d> stares into your eyes." (n 11, 1401 psychic, gives paralysis) / "<d> strikes at you with his fangs, injecting you with a strange venom." (n 10, 1166 poison)
- **sinister glubber**: "staring intensely at you, <d> causes his scales to fly off his body and into yours, painfully piercing the skin." (n 8, 710 physical cutting) / "<d> scrapes his nails across your eyes, leaving you unable to see." (n 6, 759 physical cutting) / "<d> claws viciously at your arm, severing the joints." (n 5, 790 physical cutting, gives brokenleftarm) / "<d> slashes his nails across your skin, leaving deep lacerations as he does so." (n 7, 695 physical cutting) / "<d> claws viciously at your leg, severing the joints." (n 4, 814 physical cutting, gives brokenleftleg)
- **sleek dirangi**: "leaping forward, <d> savagely bites into your leg and clamps down." (n 62, 714 physical cutting) / "<d> rises up on his hind legs and viciously mauls you across the face." (n 39, 688 physical cutting) / "<d> leaps up into the air with blinding speed, bouncing nimbly off a wall before landing directly on top of you, knocking you to the floor." (n 17, 966 physical blunt, gives prone)
- **whisper spider outrider**: "<d> sends one of his hands out to your throat. a triumphant look crosses his face as he grips tightly on your windpipe." (n 4, 3046 asphyxiation) / "<d> swings a quick jab at your face, connecting on the jaw." (n 7, 908 physical blunt)

## construct and plant

| denizen | n | typical blow | biggest | x | every s | whole room | types (share) | gives |
|---|---|---|---|---|---|---|---|---|
| vile aberration | 14 | 1814 | 2650 | 1.73 | 2.1 |  | psychic 41%, poison 37%, asphyxiation 22% | asthma |
| haskrovska vine | 9 | 1524 | 1767 | 1.46 | 2.1 |  | poison 38%, unblockable 35%, physical cutting 27% | slashedthroat |
| burning mutant | 17 | 1133 | 1564 | 1.08 | 2.1 | 1304 | fire 56%, physical cutting 24%, physical blunt 21% | brokenrightleg, burning |
| chimeric specimen | 15 | 1034 | 1425 | 0.99 | 2.1 |  | physical blunt 42%, poison 32%, physical cutting 26% | hypochondria, itching, paralysis |
| invar malagma | 18 | 846 | 883 | 0.81 | 2.4 |  | physical blunt 100% | prone |
| steel malagma | 25 | 751 | 859 | 0.72 | 4.0 |  | physical blunt 100% | brokenleftarm, brokenrightarm |
| iron malagma | 69 | 691 | 848 | 0.66 | 2.2 |  | physical blunt 73%, physical cutting 27% | brokenleftarm, brokenrightarm |
| swarm of shards (rough) | 83 | 2134 | - | - | - |  | unblockable 68%, psychic 18% |  |
| lumbering, ambulatory tree (rough) | 30 | 1322 | - | - | - |  | unblockable 49%, physical blunt 41% |  |
| leukaurum malagma (rough) | 80 | 1050 | - | - | - |  | physical blunt 59%, physical cutting 41% |  |
| tumbaga malagma (rough) | 180 | 946 | - | - | - |  | physical blunt 52%, physical cutting 48% |  |
| hepatizon malagma (rough) | 29 | 923 | - | - | - |  | fire 55%, physical blunt 45% |  |
| golden malagma (rough) | 260 | 658 | - | - | - |  | physical blunt 46%, physical cutting 28%, magical 26% |  |
| rope lichen (rough) | 34 | 511 | - | - | - |  | physical blunt 88% |  |

- **burning mutant**: "<d> tilts his head and begins heaving, flaming vomit flooding the room as he empties his stomach." (n 7, 1304 fire, gives burning) / "barely managing a choked gargle, <d> picks you up with sizzling chitin and crushes his claw around your leg." (n 7, 978 physical cutting, gives burning, brokenrightleg) / "<d> hefts his gargantuan arm and clobbers your skull with a scalding claw." (n 7, 1310 physical blunt)
- **chimeric specimen**: "<d> turns around, and with his back legs kicks a pile of toxic slime into your face." (n 10, 1291 physical blunt, gives itching) / "<d> canters up to you, its amphibious eyes full of rage as its serpentine tail bites you with venomous fangs." (n 4, 985 poison, gives hypochondria) / "staring at you with a blank, amphibian gaze, <d> begins rebbing incoherently as its tail thrashes and snaps at you angrily." (n 5, 893 physical cutting, gives paralysis)
- **haskrovska vine**: "<d> entwines itself about your arms in a painful embrace as you feel your vitality begin to drain away, your skin leeched of colour." (n 5, 1666 poison + unblockable) / "<d> strikes with whiplike speed, driving one edged vine through your throat." (n 3, 784 physical cutting, gives slashedthroat)
- **invar malagma**: "<d> lunges forward, ramming you with his shoulder and knocking you to the ground." (n 10, 800 physical blunt, gives prone) / "his strong, metal hands clamping around your elbows, <d> squeezes, slowly crushing the joint into uselessness." (n 7, 841 physical blunt) / "<d> sweeps a shovel above the ground with all his might, bringing it crashing into your leg and shattering the bone." (n 4, 865 physical blunt)
- **iron malagma**: "with all his might, <d> swings a partially rotted wooden shaft at your head." (n 53, 725 physical blunt) / "grabbing a pick from the floor of the mine, <d> swings sharply and embeds the rusted head into your arm." (n 26, 570 physical cutting, gives brokenleftarm) / "grabbing your arm in his vice-like hands, <d> snaps the bone in two." (n 16, gives brokenrightarm)
- **steel malagma**: "<d> sweeps a shovel above the ground with all his might, bringing it crashing into your leg and shattering the bone." (n 14, 756 physical blunt) / "<d> lunges forward, ramming you with his shoulder and knocking you to the ground." (n 10, 703 physical blunt) / "his strong, metal hands clamping around your elbows, <d> squeezes, slowly crushing the joint into uselessness." (n 4, 788 physical blunt, gives brokenleftarm, brokenrightarm)
- **vile aberration**: "<d>'s anguished visage twists into a rictus of horror, loosing a blood-curdling howl that sends waves of agony and terror coursing through your frail mortal mind." (n 6, 1814 psychic) / "<d> coughs and sputters, drawing a rattling breath before spitting chunks of black bile in your direction." (n 4, 2452 poison) / "<d> closes with you, reaching out with its spindly limbs to crush your throat." (n 4, 1386 asphyxiation, gives asthma)

## daemon

| denizen | n | typical blow | biggest | x | every s | whole room | types (share) | gives |
|---|---|---|---|---|---|---|---|---|
| ideryc demon | 21 | 2075 | 2573 | 1.98 | - |  | psychic 68%, physical cutting 32% | dementia, fear, paralysis, prone |
| razor-winged demon | 16 | 1607 | 2543 | 1.54 | - | 2396 | physical cutting 50%, physical blunt 50% |  |
| crimson-skinned daemon | 9 | 1572 | 1935 | 1.5 | 2.1 |  | physical cutting 85%, physical blunt 15% | brokenrightarm |
| flame-scarred imp | 263 | 1343 | 1545 | 1.28 | - |  | fire 100% | asthma, burning |
| towering black-skinned daemon | 10 | 1231 | 1796 | 1.18 | 2.1 |  | physical cutting 84%, physical blunt 16% | brokenrightarm, crackedribs |
| infernal hellspawn | 16 | 1063 | 2033 | 1.02 | - |  | physical cutting 40%, physical blunt 39%, unblockable 21% |  |
| speared daemon | 10 | 1024 | 2609 | 0.98 | 2.0 |  | physical cutting 40%, psychic 38%, poison 23% |  |
| wizened imp mage | 76 | 932 | 1720 | 0.89 | 2.0 |  | fire 46%, electricity 33%, physical blunt 20% | burning |
| chaos orb | 17 | 901 | 1365 | 0.86 | - |  | magical 100% |  |
| pit demon | 38 | 885 | 1794 | 0.85 | 2.1 |  | physical blunt 80%, physical cutting 20% | stuttering |
| hideous claw fiend | 30 | 803 | 1614 | 0.77 | 2.1 |  | physical cutting 75%, poison 25% | entangled |
| conniving imp guard | 47 | 658 | 973 | 0.63 | 2.0 |  | physical cutting 65%, physical blunt 35% | brokenleftleg, brokenrightleg |
| savage hellcat | 66 | 658 | 936 | 0.63 | 2.0 |  | physical cutting 100% | brokenleftleg, brokenrightleg, disloyalty, prone |
| slavering chaos hound | 17 | 636 | 1077 | 0.61 | - |  | physical cutting 66%, physical blunt 34% |  |
| imp lord | 44 | 564 | 669 | 0.54 | 2.0 |  | physical cutting 100% |  |
| rotskull demon (rough) | 54 | 1457 | - | - | - |  | poison 91% |  |
| undead daemon jaguar (rough) | 42 | 753 | - | - | - |  | physical cutting 100% |  |
| diminutive sarcuva demon (rough) | 34 | 665 | - | - | - |  | fire 75%, physical cutting 25% |  |

- **chaos orb**: "a spark of light flickers across the surface of <d> before a radiant pulse of energy bursts out and away from its incomprehensible depths." (n 6, 970 magical) / "a beam of argent energy lances forth from <d>, slamming into your chest." (n 8, 834 magical) / "strange patterns drift along the surface of <d> before radiating forth to strike you in a series of silver bursts given prismatic colouration in a bizarre, fractal light." (n 5, 888 magical)
- **conniving imp guard**: "crouching down into a fighting stance, <d> slashes viciously at your legs." (n 33, 631 physical cutting, gives brokenleftleg, brokenrightleg) / "<d> reverses his grip, driving the pommel of his sword into your temple." (n 28, 714 physical blunt) / "<d> brandishes his blade and quickly slashes it into your side." (n 24, 595 physical cutting)
- **crimson-skinned daemon**: "swinging his hellforged sword, <d> slices into your shoulder with ease." (n 4, 1604 physical cutting, gives brokenrightarm) / "pinning your arms to your sides, <d> rears his head back and immediately swings forward, his teeth digging into your chest as he seeks out your heart." (n 3, 1576 physical cutting) / "<d> beats his mighty wings powerfully as he hurtles towards you, finally crashing into you with bone-crunching force that sends you reeling." (n 4, 894 physical blunt)
- **flame-scarred imp**: "sweeping his wings wide as his flesh burns, <d> blows a cloud of acrid, sulphurous smoke towards you." (n 100, 1323 fire, gives asthma) / "cackling loudly, <d> claps his blistering hands in front of your face." (n 85, 1356 fire) / "with palms raised, <d> conjures a blast of hellish fire to scour your flesh." (n 80, 1343 fire, gives burning)
- **hideous claw fiend**: "<d> reaches out with its tremendous claws that rake across your flesh, cutting your skin into ribbons." (n 31, 794 physical cutting) / "a claw from <d> snaps onto your wrist and you feel a sickly poison leak into your veins." (n 6, 824 poison) / "an ugly tentacle lashes out from <d> and wraps around your torso, pulling you closer to its hideous form." (n 8, gives entangled)
- **ideryc demon**: "<d> lifts its bristling head and releases a horrific roar, setting your nerves on edge as you stumble backwards in pain." (n 7, 2221 psychic, gives prone) / "one by one, the six scarlet eyes of <d> independently rotate to focus on you." (n 5, 2211 psychic, gives dementia, fear, paralysis) / "<d> grabs you with its claws, rending your flesh as he tears into your neck with long, sharp teeth." (n 6, 1013 physical cutting) / "<d> closes its crushing jaws around your nearest limb, rending and tearing whole chunks from your flesh." (n 5, 1125 physical cutting)
- **imp lord**: "<d> brandishes his spear and quickly jabs it into your side." (n 34, 549 physical cutting) / "crouching down into a fighting stance, <d> slashes viciously at your legs." (n 14, 593 physical cutting)
- **infernal hellspawn**: "twisting into formation, <d> grabs ahold of your limbs and rips, tearing sinew and ripping flesh with fiendish abandon." (n 7, 1204 physical blunt) / "<d> lurches at you, its gnashing maw and needle-sharp teeth ripping apart flesh." (n 4, 974 physical cutting) / "skeletal limbs snapping and popping as they whirl, <d> impales you upon a jagged, bone-wrought appendage." (n 7, 905 physical cutting)
- **pit demon**: "spinning with impressive flexibility, <d>'s foot shoots out and snaps into your jaw." (n 17, 948 physical blunt, gives stuttering) / "<d> punches you in the gut with its gelatinous fist, sending shockwaves of pain rolling through you." (n 16, 942 physical blunt) / "<d> bites into you, shaking its head like a mad dog and spraying blood and spit everywhere." (n 14, 728 physical cutting)
- **razor-winged demon**: "spreading its metallic pinions wide, <d> slashes all around it as warm blood arcs through the air." (n 7, 2396 physical cutting) / "<d> holds you at the shoulders with two of its arms, while the other two rain a flurry of brutish, muscled blows into your abdomen." (n 7, 1607 physical blunt)
- **savage hellcat**: "<d> snarls angrily and leaps at you, sinking his saliva-coated fangs into your skin." (n 37, 687 physical cutting) / "with a quick swipe of his paw, <d> opens a gash on your leg." (n 30, 628 physical cutting, gives prone, brokenrightleg, brokenleftleg) / "tensing his muscles, <d> leaps high and tears his claws through the flesh and bone of your face." (n 23, 651 physical cutting, gives disloyalty)
- **slavering chaos hound**: "charging in a flurry of tooth and claw, the slaving jaws of <d> snap and devour your flesh in a series of great, tearing chunks." (n 9, 628 physical cutting) / "leaping forwards with a single great bound, <d> closes its maw about your arm." (n 7, 591 physical cutting) / "charging forwards in rabid fury, the full weight of <d> collides with your frame with unnatural force, sending you flying backwards." (n 8, 670 physical blunt)
- **speared daemon**: "tilting her head backward, <d> emits a deafening scream. the noise cuts through your senses, clawing at your sanity with persistent, grating agony." (n 3, 1536 psychic) / "rapidly swiping an extended limb toward you, <d> pierces your skin with its claws." (n 5, 852 physical cutting)
- **towering black-skinned daemon**: "<d> digs his claws into your arm and pulls sharply, causing your bones to snap and nearly separating it from your body." (n 4, 1741 physical blunt + physical cutting, gives brokenrightarm) / "blood sprays over your face as <d> rakes his claws through your flesh, separating your muscle from bone." (n 4, 1596 physical cutting) / "<d> sinks his fangs into your chest, tearing out a large chunk of skin." (n 4, 841 physical cutting, gives crackedribs)
- **wizened imp mage**: "<d> waves his hand dramatically before him, summoning a column of fire that scorches your flesh." (n 42, 914 fire, gives burning) / "<d> opens a tattered leather book and begins to chant ominously before a bolt of lightning flashes above him and tears painfully through your body." (n 23, 1249 electricity) / "holding his trusty book in both hands above him, <d> smashes it across the top of your skull with an intense ferocity." (n 33, 750 physical blunt)

## elemental

| denizen | n | typical blow | biggest | x | every s | whole room | types (share) | gives |
|---|---|---|---|---|---|---|---|---|
| greater earth elemental | 19 | 2618 | 3757 | 2.5 | - |  | poison 69%, physical blunt 26% | haemophilia, prone |
| unbound magma elemental | 11 | 2480 | 2834 | 2.37 | - | 2752 | fire 100% |  |
| errant frost elemental | 25 | 2124 | 2673 | 2.03 | - |  | cold 87%, physical blunt 13% | paralysis |
| lesser fire elemental | 143 | 1983 | 5231 | 1.9 | - |  | fire 55%, asphyxiation 35%, physical cutting 10% | asthma, burning |
| errant magma elemental | 34 | 1844 | 2685 | 1.76 | - |  | fire 85%, physical blunt 12% | burning |
| greater water elemental | 15 | 1683 | 2399 | 1.61 | 2.1 |  | physical cutting 45%, cold 40%, physical blunt 15% |  |
| errant firestorm elemental | 52 | 1486 | 3467 | 1.42 | 2.0 |  | fire 72%, asphyxiation 17%, physical blunt 11% | burning, sensitivity |
| unbound firestorm elemental | 135 | 1458 | 1695 | 1.39 | - |  | fire 95%, physical blunt 5% |  |
| greater fire elemental | 11 | 1427 | 2156 | 1.36 | - | 1025 | fire 100% | burning |
| lesser water elemental | 95 | 1374 | 2786 | 1.31 | 2.0 | 2371 | cold 60%, asphyxiation 26%, physical blunt 14% | amnesia, asthma, confusion, epilepsy |
| lesser earth elemental | 113 | 1068 | 1350 | 1.02 | - |  | physical blunt 100% |  |
| unbound mud elemental (rough) | 41 | 2544 | - | - | - |  | physical blunt 88% |  |
| unbound dust elemental (rough) | 63 | 2106 | - | - | - |  | unblockable 89% |  |
| errant mud elemental (rough) | 120 | 1530 | - | - | - |  | physical blunt 66%, cold 27% |  |
| unbound frost elemental (rough) | 62 | 1321 | - | - | - |  | cold 63%, physical blunt 34% |  |
| errant fog elemental (rough) | 136 | 1248 | - | - | - |  | psychic 48%, asphyxiation 32%, physical cutting 19% |  |
| errant dust elemental (rough) | 192 | 909 | - | - | - |  | physical blunt 62%, asphyxiation 33% |  |

- **errant firestorm elemental**: "with a sudden twist, <d> envelops you in a swirl of suffocating heat." (n 11, 2966 asphyxiation + fire) / "<d> erupts skyward then crashes down upon you, flame cascading over your body." (n 12, 2811 fire, gives burning) / "flames surge from <d>, singeing your flesh until it begins to char." (n 15, 1354 fire, gives sensitivity) / "a shrill howl echoes as <d> sends a cyclonic blast straight into your chest." (n 18, 693 physical blunt)
- **errant frost elemental**: "<d> exhales a freezing vapour that scorches your skin with biting cold." (n 11, 2194 cold) / "with a swirl of condensed mist, <d> whips a freezing tendril across your side." (n 9, 2082 cold + physical blunt) / "glacial vapour bursts from <d>, enveloping you in a freezing mist and paralyzing chill." (n 5, 1086 cold, gives paralysis)
- **errant magma elemental**: "with a sluggish lurch, <d> tears into its molten flesh and throws a handful of searing liquid stone at you." (n 13, 2111 fire) / "dragging itself forward, <d> latches onto you, pressing its molten body against your skin as flames erupt around you." (n 6, 1908 fire, gives burning) / "<d> rakes stony claws into your flesh, tearing open wounds that sizzle and burn." (n 9, 1366 fire + physical cutting) / "with a bubbling groan, <d> hammers its molten fist into your left leg with bone-cracking force." (n 8, 1076 physical blunt)
- **greater earth elemental**: "<d> extends one arm towards you as a mass of writhing vines surge forward, slicing into you with thorns dripping with violet toxins." (n 13, 2915 poison, gives haemophilia) / "<d> breaks a large chunk away from its rocky form and hurls it at you, the projectile connecting with stunning force." (n 13, 1840 physical blunt, gives prone)
- **greater fire elemental**: "<d> claws at you with its spindly arms, burning wounds deep into your torso." (n 4, 1783 fire, gives burning) / "<d> flares brightly as it emits a pulse of flame, scorching everything within reach." (n 5, 1025 fire, gives burning)
- **greater water elemental**: "the torso of <d> bursts open to reveal several vicious piranhas, flying at you with jaws open to bite and tear with vicious abandon." (n 6, 1806 physical cutting) / "raising its arm towards you, <d> sends a torrent of freezing water to batter your body." (n 3, 1235 cold) / "<d> rears back and slams into you with its massive frozen fists." (n 4, 1062 physical blunt)
- **lesser earth elemental**: "<d> cocks its arm back, hurling a massive stone directly at your head that connects with a loud crunch." (n 56, 1115 physical blunt) / "<d> sweeps at you in a low, heavy arc, dealing a damaging blow to your legs." (n 54, 813 physical blunt) / "<d> slams its rocky arms into either side of your head, leaving you to crumple and fall to the ground." (n 25, 1057 physical blunt)
- **lesser fire elemental**: "as <d> flares brightly, the area is blanketed with a thick cloud of ash and smoke, making it hard to breathe and causing your eyes to water." (n 58, 2837 asphyxiation + fire, gives asthma, burning) / "<d> swipes at you viciously, burning and cutting deep gashes across your torso." (n 49, 1652 fire + physical cutting) / "maw agape, <d> lets out a fierce roar, sending a scorching gout of fire and magma to sear your flesh." (n 41, 885 fire, gives burning)
- **lesser water elemental**: "<d> rears up and crashes down on itself like a roiling tide, sending a wave of freezing spray in all directions." (n 33, 2371 cold) / "<d> lunges forward, enveloping you in its watery form and forcing water into your lungs." (n 34, 1374 asphyxiation, gives asthma) / "a powerful surge of water erupts from <d>, brutally battering your head and torso." (n 33, 901 physical blunt, gives amnesia, confusion, epilepsy)
- **unbound firestorm elemental**: "a scorching wind sweeps over you, throwing you back and forth like a brittle rag-doll." (n 30, 1510 fire) / "jets of flame spiral out of <d>, engulfing you in a blaze of searing heat." (n 26, 1458 fire) / "a scorching wind sweeps over you, scraping hot against your skin like razors of sand." (n 24, 1433 fire) / "a scorching wind sweeps over you, bringing with it a roar of hungry flame." (n 21, 1458 fire) / "white-hot sparks whip out from <d>'s vortex, scraping hot against your skin like burning grit." (n 21, 1492 fire) / "a blast of scorching-hot air from <d> hammers your arm backward at an unnatural angle." (n 19, 568 physical blunt)
- **unbound magma elemental**: "<d> trembles violently before erupting in a blast of molten stone, flinging scalding arcs of lava in all directions." (n 4, 2752 fire) / "fire erupts from <d> as it contracts suddenly, throwing heat and pressure outward in a shockwave of flame." (n 5, 2353 fire) / "<d> flattens itself against the ground before erupting upward, shattering stone and kicking molten debris into the air." (n 3, 2480 fire)

## fae

| denizen | n | typical blow | biggest | x | every s | whole room | types (share) | gives |
|---|---|---|---|---|---|---|---|---|
| unsidhe wretch | 38 | 1646 | 3106 | 1.57 | 2.1 |  | asphyxiation 32%, poison 26%, psychic 22%, physical cutting 19% | hatred |
| unsidhe banshee | 49 | 1384 | 1784 | 1.32 | 2.0 |  | magical 44%, cold 33%, physical cutting 23% | paralysis |
| arcadian archer | 100 | 1214 | 2104 | 1.16 | 2.1 |  | physical blunt 60%, physical cutting 40% |  |
| fomori of unsidhe | 31 | 1140 | 2055 | 1.09 | 2.0 |  | magical 55%, physical blunt 29%, physical cutting 16% |  |
| swamp nymph | 9 | 1023 | 1124 | 0.98 | 2.1 |  | physical blunt 92%, physical cutting 8% |  |
| ramean, the arcadian gatekeeper | 38 | 1014 | 2169 | 0.97 | 1.8 |  | physical cutting 66%, physical blunt 34% | lethargy, nausea, skullfractures |
| arcadian sentry | 80 | 925 | 1486 | 0.88 | 2.1 |  | physical blunt 65%, physical cutting 35% | prone |
| lyaeus, the travelling bard | 20 | 854 | 1780 | 0.82 | 2.1 |  | psychic 58%, physical blunt 42% | dizziness, guilt, prone, stupidity |
| drunk bar patron | 39 | 754 | 1011 | 0.72 | 2.2 |  | poison 51%, physical blunt 30%, physical cutting 19% | confusion, dizziness, nausea |
| fairy knight of sidhe | 19 | 685 | 1143 | 0.65 | 2.9 |  | physical blunt 59%, physical cutting 41% |  |
| fairy minstrel of sidhe | 14 | 651 | 1157 | 0.62 | 2.0 |  | psychic 68%, physical cutting 27%, physical blunt 5% | dissonance |
| arcadian royal guard | 49 | 576 | 1080 | 0.55 | 2.0 |  | physical cutting 68%, physical blunt 32% | lethargy, nausea, skullfractures |
| fairy lady of sidhe | 40 | 485 | 644 | 0.46 | 2.0 |  | fire 66%, physical cutting 21%, physical blunt 13% | entangled |
| kelpie of the sidhe court (rough) | 42 | 1125 | - | - | - |  | physical blunt 72%, poison 28% |  |

- **arcadian archer**: "with a fierce cry, <d> smashes you over the head with a short truncheon." (n 92, 1000 physical blunt) / "<d> rapidly nocks and looses an arrow, striking true into your flesh." (n 39, 1547 physical cutting)
- **arcadian royal guard**: "<d> doesn't discriminate friend from foe as he swings his scimitar in a horizontal arc." (n 11, 984 physical cutting) / "<d> backhands you with a blow of his shield." (n 25, 607 physical blunt, gives skullfractures, nausea) / "with a scream of rage, <d> drives his scimitar deep into your vitals." (n 26, 494 physical cutting, gives lethargy, nausea) / "<d> strikes you sharply across the arms, forcing your grip to weaken." (n 7, 868 physical cutting)
- **arcadian sentry**: "<d> unsheathes his sword and hacks at you, opening a deep gash in your torso." (n 49, 805 physical cutting) / "<d> pummels you brutally with his truncheon." (n 32, 1144 physical blunt) / "gliding into the air and towards you, <d> kicks out, smashing his foot into your chin effortlessly and knocking you backwards." (n 34, 964 physical blunt, gives prone)
- **drunk bar patron**: "taking a large swig of his flagon, <d> spits the contents in your face." (n 13, 737 poison, gives confusion, dizziness) / "slurring a violent warning, <d> slams his fists into your stomach." (n 13, 859 physical blunt, gives nausea) / "stumbling forward, <d> stabs your neck with the jagged edge of a broken bottle." (n 10, 607 physical cutting) / "spewing up the contents his stomach, <d> coats you in a layer of alcoholic bile." (n 5, 795 poison)
- **fairy knight of sidhe**: "<d> swivels his weapon quickly and slams the edge of it into your solar plexus." (n 17, 633 physical blunt) / "<d> whirls his weapon expertly, almost slicing you in half before impaling you upon its razor-sharp edge." (n 7, 968 physical cutting)
- **fairy lady of sidhe**: "<d> crafts a globe of flame within her palm and throws it at you. as it explodes on you, serpentine ropes of fire snake from it, wrapping around you tightly." (n 25, 472 fire, gives entangled) / "<d> pulls a sharp crystal shard from her hair and punctures you with it." (n 15, 498 physical cutting) / "magic dances within <d>'s eyes as she stares at you." (n 5, 617 physical blunt)
- **fairy minstrel of sidhe**: "<d>'s voice rises in a sharp crescendo, the resonant tones shuddering through your body in waves of pain." (n 8, 626 psychic, gives dissonance) / "with a graceful flitter, <d> sweeps upward, his wings scything across your flesh in a single flowing motion." (n 4, 1094 physical cutting)
- **fomori of unsidhe**: "<d> utters a guttural word, causing gangrenous sores to burst over your flesh." (n 16, 1225 magical) / "<d> balls a meaty fist up and slams it into your jaw, making your head spin." (n 10, 1027 physical blunt) / "<d> sinks his rotting teeth into your arm, poisoning you as blood drips from his mouth." (n 8, 868 physical cutting)
- **lyaeus, the travelling bard**: "<d> strikes up a drinking song and your thoughts tumble off merrily with the tune, leaving your mind scattered and muddled." (n 4, 1655 psychic) / "lowering his voice to a grim baritone, <d> spins a tale of sorrow and consequence and you feel the burden of guilt settle heavily upon your shoulders." (n 4, 1452 psychic, gives guilt) / "lifting up a cloven hoof, <d> kicks you to the floor before stomping on your head." (n 7, 777 physical blunt, gives prone, stupidity) / "stepping joyously towards you, <d> slams his stubby horns into your forehead." (n 6, 723 physical blunt, gives dizziness)
- **ramean, the arcadian gatekeeper**: "<d> runs a foul-smelling cloth down his blade before slashing you across the chest." (n 20, 939 physical cutting) / "<d> backhands you with a blow of his shield." (n 12, 1166 physical blunt, gives skullfractures, nausea) / "with a scream of rage, <d> drives his scimitar deep into your vitals." (n 7, 961 physical cutting, gives nausea, lethargy) / "<d> doesn't discriminate friend from foe as he swings his scimitar in a horizontal arc." (n 3, 1632 physical cutting)
- **swamp nymph**: "raising one hand, <d> snaps his fingers as a torrent of swamp water bursts forth with immense pressure, scything across your body." (n 8, 1038 physical blunt)
- **unsidhe banshee**: "<d> circles you quickly as the edges of her dress touch your skin, causing numbing cold to invade your limbs." (n 13, 1649 cold) / "<d> floats towards you and touches your forehead. a jolt of revulsion seeps into you as hellish images fill your mind, paralysing you with horror." (n 16, 1334 magical, gives paralysis) / "razor-sharp claws grow from <d>'s fingers as she slashes you viciously." (n 15, 1198 physical cutting) / "pain and rage wells up in <d>'s eyes as she opens her mouth wide and emits a deafening and painful wail." (n 6, 1213 magical)
- **unsidhe wretch**: "<d> stumbles forward, grabbing onto you with rotting arms before squeezing tight." (n 11, 1857 asphyxiation) / "<d> locks eyes with yours, and soon your head begins to pound with a sudden, loathing hatred." (n 11, 1618 psychic, gives hatred) / "noxious gas spews from <d>'s mouth as he hacks and coughs, the mephetic vapour searing your skin on contact." (n 11, 1539 poison) / "hissing sharply, <d> claws manically at your flesh." (n 8, 2205 physical cutting)

## humanoid

| denizen | n | typical blow | biggest | x | every s | whole room | types (share) | gives |
|---|---|---|---|---|---|---|---|---|
| robed dwarf | 22 | 2279 | 6187 | 2.18 | - |  | unblockable 43%, cold 36%, fire 15% | burning, prone |
| avid junior detective | 14 | 1762 | 3024 | 1.68 | 2.0 |  | physical cutting 56%, physical blunt 44% |  |
| tash'la interceptor | 49 | 1693 | 2435 | 1.62 | 2.1 |  | physical blunt 56%, physical cutting 44% | brokenleftleg, brokenrightleg, entangled, prone, stupidity |
| elite quisalis assassin | 175 | 1383 | 4692 | 1.32 | 2.1 |  | poison 45%, asphyxiation 40%, physical cutting 16% | asthma, haemophilia, paralysis, scytherus, slashedthroat, weariness |
| ogre mage | 33 | 1340 | 1924 | 1.28 | 2.1 |  | electricity 48%, fire 32%, cold 20% | burning |
| ogre brute | 8 | 1220 | 1439 | 1.17 | 2.1 |  | physical blunt 89%, physical cutting 11% | prone, stupidity |
| dutiful maid | 11 | 1208 | 2104 | 1.15 | - |  | physical blunt 100% |  |
| wild centaur | 25 | 1134 | 3331 | 1.08 | 1.4 |  | unblockable 56%, physical cutting 24%, physical blunt 20% | prone |
| centaur sage | 38 | 1113 | 2629 | 1.06 | 2.0 |  | magical 83%, physical blunt 11%, physical cutting 6% | brokenleftleg, burning, disloyalty, prone, webbed |
| dryad handmaiden | 204 | 1101 | 1625 | 1.05 | 2.1 |  | magical 53%, physical cutting 24%, asphyxiation 23% | brokenleftleg, entangled, prone |
| dwarf initiate | 13 | 1014 | 1238 | 0.97 | 2.1 |  | magical 53%, physical blunt 47% | webbed |
| muscular ormyrr | 20 | 979 | 1139 | 0.94 | - |  | physical blunt 47%, fire 32%, physical cutting 21% | burning, prone |
| rajamala slaver | 11 | 966 | 1374 | 0.92 | 1.9 |  | physical cutting 59%, physical blunt 41% | brokenleftleg, brokenrightleg, prone |
| blood-spattered jester | 10 | 955 | 1056 | 0.91 | 2.1 |  | magical 77%, physical blunt 23% |  |
| buckawn swordsman | 241 | 851 | 1223 | 0.81 | 2.1 |  | physical cutting 100% |  |
| trained dwarven sentry | 35 | 767 | 1629 | 0.73 | 2.1 |  | physical cutting 55%, physical blunt 42% | asthma, brokenleftleg, brokenrightleg, prone |
| elder centaur | 12 | 696 | 3422 | 0.67 | 2.0 |  | unblockable 71%, physical blunt 29% | asthma, nausea, stupidity |
| sneering psychopathic inmate | 8 | 696 | 957 | 0.67 | 2.1 |  | physical cutting 54%, physical blunt 46% |  |
| astrologer | 50 | 508 | 2562 | 0.49 | - |  | cold 55%, physical blunt 28%, physical cutting 17% |  |
| chief inspector wavel el-mellon cloussoi the third (rough) | 75 | 2005 | - | - | - |  | physical blunt 34%, fire 24%, cold 22% |  |
| frenzied wendigo (rough) | 89 | 1871 | - | - | - |  | physical blunt 57%, physical cutting 42% |  |
| house tsez water mage (rough) | 70 | 1607 | - | - | - |  | magical 52%, cold 48% |  |
| hildabroom, the wicked witch (rough) | 98 | 1577 | - | - | - |  | cold 30%, psychic 28%, fire 18%, electricity 17% |  |
| athuini cabalist (rough) | 26 | 1510 | - | - | - |  | fire 58%, psychic 42% |  |
| bloated cabin boy (rough) | 23 | 1300 | - | - | - |  | physical cutting 95% |  |
| house tsez earth mage (rough) | 72 | 1292 | - | - | - |  | physical blunt 71%, asphyxiation 29% |  |
| deranged assassin (rough) | 38 | 1186 | - | - | - |  | physical blunt 77%, physical cutting 23% |  |
| duke semiro (rough) | 182 | 1162 | - | - | - |  | physical blunt 100% |  |
| house tsez air mage (rough) | 69 | 1160 | - | - | - |  | asphyxiation 54%, magical 46% |  |
| rank pirate (rough) | 46 | 1158 | - | - | - |  | physical blunt 65%, physical cutting 35% |  |
| robed exemplar (rough) | 111 | 1155 | - | - | - |  | cold 67%, physical cutting 32% |  |
| armoured exemplar (rough) | 142 | 1095 | - | - | - |  | physical cutting 48%, asphyxiation 29%, physical blunt 23% |  |
| enormous two-headed ettin (rough) | 178 | 1091 | - | - | - |  | physical blunt 97% |  |
| house tsez fire mage (rough) | 48 | 1043 | - | - | - |  | fire 98% |  |
| ursu man (rough) | 176 | 1034 | - | - | - |  | physical cutting 81%, physical blunt 19% |  |
| tsol'teth scientist (rough) | 108 | 957 | - | - | - |  | physical blunt 67%, physical cutting 24% |  |
| infested vertani (rough) | 99 | 954 | - | - | - |  | physical blunt 65%, poison 34% |  |
| decrepit deckhand (rough) | 29 | 921 | - | - | - |  | physical blunt 100% |  |
| horkval drone (rough) | 20 | 912 | - | - | - |  | psychic 57%, physical cutting 22% |  |
| ravenous troll inmate (rough) | 69 | 888 | - | - | - |  | physical blunt 79%, physical cutting 21% |  |
| muscular merman (rough) | 44 | 866 | - | - | - |  | physical blunt 100% |  |
| great mhunna (rough) | 87 | 853 | - | - | - |  | physical blunt 70%, physical cutting 30% |  |
| theran villager (rough) | 53 | 824 | - | - | - |  | physical blunt 60%, physical cutting 39% |  |
| bow-wielding exemplar (rough) | 127 | 814 | - | - | - |  | physical cutting 51%, physical blunt 49% |  |
| house rakum enforcer (rough) | 95 | 792 | - | - | - |  | physical blunt 58%, asphyxiation 26%, physical cutting 16% |  |
| house jydav berserker (rough) | 146 | 783 | - | - | - |  | physical blunt 55%, physical cutting 35% |  |
| tash'la miner (rough) | 49 | 756 | - | - | - |  | physical blunt 100% |  |
| diligent monk (rough) | 30 | 751 | - | - | - |  | physical blunt 100% |  |
| sword-wielding vertani infantryman (rough) | 67 | 741 | - | - | - |  | physical blunt 75%, physical cutting 25% |  |
| master mhun miner (rough) | 33 | 738 | - | - | - |  | asphyxiation 58%, physical cutting 31% |  |
| elite mhun keeper (rough) | 58 | 737 | - | - | - |  | physical cutting 100% |  |
| hulking hobgoblin (rough) | 154 | 709 | - | - | - |  | physical blunt 52%, physical cutting 48% |  |
| slick-looking selkie (rough) | 61 | 708 | - | - | - |  | physical blunt 100% |  |
| young monk (rough) | 22 | 705 | - | - | - |  | physical blunt 100% |  |
| humble monk (rough) | 20 | 704 | - | - | - |  | physical blunt 100% |  |
| shambling slave (rough) | 20 | 704 | - | - | - |  | physical blunt 87% |  |
| masked ogre (rough) | 151 | 690 | - | - | - |  | physical blunt 57%, physical cutting 43% |  |
| master assassin (rough) | 113 | 688 | - | - | - |  | physical cutting 91% |  |
| tsol'teth berserker (rough) | 200 | 683 | - | - | - |  | physical blunt 60%, physical cutting 40% |  |
| reanimated cultist (rough) | 22 | 667 | - | - | - |  | physical blunt 53%, physical cutting 32% |  |
| massive wendigo (rough) | 309 | 666 | - | - | - |  | physical blunt 91% |  |
| disgusting goblin (rough) | 100 | 615 | - | - | - |  | physical cutting 52%, physical blunt 48% |  |
| mutated horkvali inmate (rough) | 92 | 612 | - | - | - |  | physical blunt 50%, physical cutting 50% |  |
| mhun demolitionist (rough) | 50 | 609 | - | - | - |  | physical blunt 93% |  |
| sturdy troll woman (rough) | 113 | 607 | - | - | - |  | physical cutting 70%, physical blunt 30% |  |
| flail-wielding gnoll sentry (rough) | 125 | 601 | - | - | - |  | physical cutting 61%, physical blunt 39% |  |
| hriddan hunter (rough) | 95 | 597 | - | - | - |  | physical cutting 53%, physical blunt 47% |  |
| quisalis assassin (rough) | 178 | 577 | - | - | - |  | physical cutting 72%, physical blunt 28% |  |
| apathetic gnoll sentinel (rough) | 89 | 534 | - | - | - |  | physical cutting 100% |  |
| cannibalistic lunatic (rough) | 90 | 489 | - | - | - |  | physical cutting 100% |  |
| mhun miner (rough) | 166 | 482 | - | - | - |  | physical cutting 93% |  |
| mhun labourer (rough) | 70 | 462 | - | - | - |  | physical cutting 100% |  |

- **astrologer**: "staring at you with icy blue eyes, <d> chants a brief incantation as you feel a sickly chill overcome your entire body." (n 13, 1810 cold) / "raising her staff high in the air, <d> brings it down fast upon your skull, smashing into your head brutally with one end." (n 34, 516 physical blunt) / "raising her slender hand in one fluid motion, <d> sends wickedly sharp shards of ice flying through the air to tear and lacerate your skin mercilessly." (n 27, 424 physical cutting)
- **avid junior detective**: "sharp pain radiates from your stomach as <d> stabs you with his quill and twists." (n 6, 2693 physical cutting) / "examining you thoroughly, <d> records his findings before striking you solidly in the chest." (n 7, 1671 physical blunt) / "<d> slams you on the head with his journal, the stiff spine cracking painfully against your skull." (n 4, 1607 physical blunt)
- **blood-spattered jester**: "cackling evilly, <d> incants a brief charm spell, when suddenly numerous scathing blisters break out upon your skin." (n 8, 973 magical) / "springing back and forth wildly, <d> suddenly lunges at you, striking you in the face with a set of rigid knuckles." (n 4, 901 physical blunt)
- **buckawn swordsman**: "<d>, with his sword at the ready, carefully takes aim and slices into you with a quick strike." (n 379, 851 physical cutting)
- **centaur sage**: "<d> unleashes an emerald torrent of magical strikes in your direction, each one striking true." (n 8, 2402 magical) / "<d> raises her staff and points it at you, unleashing a blast of magic that sweeps you off your feet and sets you ablaze." (n 14, 1190 magical, gives burning, prone) / "an imperious jade gleam erupts from <d>'s eyes as she levels her staff at you. there is no reaction at first, before verdant vines explode outwards to entangle you with a strangling hold." (n 13, 608 physical blunt + physical cutting, gives webbed) / "<d> canters in close and sweeps her staff at your legs, breaking one of them before taking the opportunity to bash you in the face with the butt of her weapon." (n 6, 616 physical blunt, gives disloyalty, brokenleftleg)
- **dryad handmaiden**: "<d> points at you and snaps her fingers. abruptly vines erupt from the earth, flailing and tearing at your skin." (n 90, 1225 magical, gives brokenleftleg) / "nocking an arrow to her bowstring, <d> draws and pulls in a series of smooth motions to send a flurry of arrows into your body." (n 118, 763 physical cutting) / "with a whispered prayer to the ladies of nature, <d> gestures in your direction as vines erupt from the earth, dragging you to your knees and pinning you in place." (n 38, 1341 asphyxiation, gives prone, entangled)
- **dutiful maid**: "sweeping her duster in a series of broad motions, <d> abruptly stomps on your foot with her sharp, heeled shoe." (n 7, 1354 physical blunt) / "<d> delivers a ringing, roundhouse slap to your face." (n 3, 696 physical blunt)
- **dwarf initiate**: "<d> raises her arm and unleashes a blast of magical energy into you." (n 6, 1098 magical) / "swinging her warhammer with intensity, <d> thumps you with the weapon." (n 9, 989 physical blunt) / "issuing a garbled chant, <d> points her warhammer at you and covers you with a sticky black film." (n 5, gives webbed)
- **elder centaur**: "<d> thrusts her spear deep into your belly, savagely twisting as she rips through vital organs." (n 4, 3302 unblockable, gives nausea) / "reversing her grip, <d> thrusts her weapon forward, driving the haft into your temple with a crack of pain." (n 9, 644 physical blunt, gives stupidity) / "<d> spins her spear over her head, bringing it around to slash a brutal wound across your throat." (n 5, gives asthma)
- **elite quisalis assassin**: "<d> sinks his fangs into you, injecting you with a potent dose of toxins." (n 93, 1423 poison, gives paralysis, scytherus, haemophilia) / "<d> slips behind you and garrotes you with his whip." (n 36, 3240 asphyxiation, gives asthma, weariness) / "<d> ducks behind you, and you feel the cold touch of steel before he slits your throat open in a crimson spray." (n 76, 866 physical cutting, gives haemophilia, slashedthroat)
- **muscular ormyrr**: "inhaling deeply, <d> belches forth a noxious, green flame that cooks your flesh." (n 6, 1007 fire, gives burning) / "charging at you at full speed, <d> grabs you with both arms, squeezing with extreme strength. bones audibly snap under the pressure, while blood begins to seep from your mouth." (n 7, 996 physical blunt) / "leaping at you with savage fury, <d> bites deeply into your flesh with his sharp teeth." (n 6, 820 physical cutting) / "lowering his head, <d> runs towards you, knocking you back with the impact of his alien skull." (n 4, 1031 physical blunt, gives prone)
- **ogre brute**: "<d> brings a heavy club smashing down on your head." (n 17, 1242 physical blunt, gives stupidity) / "<d> draws back his fist before slamming it into your side, knocking you to the floor." (n 9, 1272 physical blunt, gives prone) / "with a frenzied roar, <d> sinks his jagged teeth into your flesh." (n 10, 1091 physical cutting)
- **ogre mage**: "<d> gestures in the air and bolts of lightning spear down at his command, jagged forks that strike painfully at your body." (n 13, 1759 electricity) / "<d> rubs his palms together and whips up a roaring pillar of fire that rushes towards you, searing your skin." (n 12, 1309 fire, gives burning) / "<d> raises a hand and rumbles a guttural incantation. icy waves of cold fly from his fingertips and strike you in the chest." (n 8, 1146 cold)
- **rajamala slaver**: "moving with astonishing speed, <d> unleashes the power of his feline claws against your skin." (n 8, 1042 physical cutting, gives brokenleftleg, brokenrightleg, prone) / "<d> uses his massive bulk to slam your body to the ground." (n 8, 924 physical blunt, gives brokenleftleg, brokenrightleg, prone) / "with a sickening crunch, <d> collides with your body, knocking you to the ground." (n 9, gives brokenleftleg, brokenrightleg, prone)
- **robed dwarf**: "<d> gives a piercing whistle and the wind roars in response, buffeting you mercilessly." (n 8, 4362 physical blunt + physical cutting + unblockable, gives prone) / "<d> clenches her fist before you, wracking your flesh with frost." (n 6, 2552 cold + physical blunt + physical cutting) / "clapping her hands together, <d> sends a swirling tempest of flame to engulf you." (n 10, 644 fire, gives burning)
- **sneering psychopathic inmate**: "lowering his head, <d> runs towards you, knocking you back with the impact of his skull." (n 5, 840 physical blunt) / "<d> licks his lips hungrily and leaps for your arm, biting brutally into the tense, blood-filled musculature." (n 3, 627 physical cutting) / "lunging towards you, <d> shakes his jaw savagely as he sinks his wicked teeth into the flesh of your cheek." (n 4, 616 physical cutting)
- **tash'la interceptor**: "crying with outrage, <d> whips his crystalline hair at you, its hard lengths raking across your face and drawing blood." (n 25, 2002 physical blunt + physical cutting) / "with a fierce roar, <d> brings his spear into range and charges toward you. as the tip sinks into your flesh, he twists it cruelly with an awful smirk." (n 11, 1811 physical cutting) / "with a deft movement, <d> whips the blunt end of a spear toward your head with a sickening thud. a wet crunch alerts you to his boot landing hard on the side of your kneecap, and you yowl in pain." (n 13, 1282 physical blunt, gives stupidity, brokenrightleg, brokenleftleg) / "grabbing a long chain from his belt, <d> swings it over his head, launching it at your feet. as it makes contact, your legs give out and you hit the ground with a pained grunt." (n 18, gives entangled, prone)
- **trained dwarven sentry**: "in a flourish of deft footwork and offensive soldiery, <d>'s sword comes out of nowhere to carve across the back of your legs." (n 18, 673 physical cutting, gives brokenleftleg, brokenrightleg) / "cursing and praising malevolence in equal measure, <d> lunges at you with his shield, slamming you to the ground." (n 9, 863 physical blunt, gives prone) / "<d> thrusts his shield into your throat while his other hand brings about his sword, which soon opens long wounds in your flesh." (n 5, 1174 physical cutting, gives asthma) / "in a blur of motion, <d> feints, reappearing behind you whereupon he drives his boot into the back of your leg." (n 4, 924 physical blunt, gives prone)
- **wild centaur**: "<d> pins you beneath his powerful front legs and drags his barbed spear across your stomach, steaming guts falling free in a shower of blood." (n 10, 2894 unblockable, gives prone) / "rage in his eyes, <d> gallops in circles around you, drawing his wicked spear across the backs of your legs each time he passes by." (n 12, 1127 physical blunt + physical cutting) / "rising up, <d> snaps his legs out and kicks you, throwing you to the ground." (n 6, 664 physical blunt, gives prone)

## life and priests

| denizen | n | typical blow | biggest | x | every s | whole room | types (share) | gives |
|---|---|---|---|---|---|---|---|---|
| ormyrr priest | 33 | 1999 | 2682 | 1.91 | - |  | asphyxiation 41%, fire 38%, magical 21% | healthleech |
| haruspex of life | 105 | 622 | 2824 | 0.59 | - |  | fire 51%, physical blunt 38%, physical cutting 11% | spiritburn |
| priestess of life | 19 | 533 | 1433 | 0.51 | - |  | physical blunt 100% | prone |
| acolyte of life | 52 | 443 | 2254 | 0.42 | - |  | magical 42%, fire 36%, physical cutting 22% | burning, prone |
| xorani priestess (rough) | 40 | 2309 | - | - | - |  | poison 96% |  |
| celepharn, high priest of life (rough) | 339 | 2048 | - | - | - |  | magical 45%, psychic 22%, electricity 20% |  |
| dwarven priest (rough) | 87 | 990 | - | - | - |  | physical cutting 60%, electricity 26% |  |
| one-eyed, convulsing priest (rough) | 25 | 525 | - | - | - |  | physical cutting 72% |  |

- **acolyte of life**: "muttering wildly beneath his breath, <d> summons a sword of spiritual energy into his outstretched hand, lashing out at you with it in one smooth motion." (n 26, 1124 magical + physical cutting) / "tossing his head back and chanting an incantation to the heavens, <d> summons down a pillar of holy fire from above, striking you to your knees." (n 47, 300 fire, gives burning, prone)
- **haruspex of life**: "ripping the jade talisman from around his neck in desperation, <d> wallops you over the head with it." (n 85, 545 physical blunt + physical cutting) / "grasping the blade of fire by the hilt, <d> slashes into you." (n 16, 1309 fire + physical cutting, gives spiritburn) / "grasping his blade of fire in both hands, <d> brings it up over his head to bear upon you, the force of the blade's fiery impact causing it to disperse into thousands of motes of light." (n 38, 490 fire + physical cutting)
- **ormyrr priest**: "<d> flings a handful of metallic dust at you. the fine particulates infiltrate your lungs, cutting them to bloody ribbons within your chest." (n 12, 2281 asphyxiation) / "beckoning to the earth, <d> calls forth a plume of lava that consumes and burns you." (n 9, 2102 fire) / "rasping out a guttural string of syllables, <d> points a talon at you, and your heart stutters in response, sending a sharp pain through your chest." (n 8, 1600 magical, gives healthleech) / "inhaling deeply, <d> belches forth a noxious, green flame that cooks your flesh." (n 4, 1030 fire)
- **priestess of life**: "manipulating and compressing the air around her, a priestess of life sends it whistling towards you. the gust of wind makes contact with your arm, nearly tearing it completely from the joint." (n 10, 533 physical blunt) / "with a single, smooth motion, <d> extends both arms in your direction as a wave of sheer, invisible force impacts your solar plexus, sending you flying." (n 14, 535 physical blunt, gives prone)

## logosmas

| denizen | n | typical blow | biggest | x | every s | whole room | types (share) | gives |
|---|---|---|---|---|---|---|---|---|
| ironbeard, the magnanimous | 62 | 967 | 1849 | 0.92 | 2.0 |  | physical blunt 68%, physical cutting 32% | brokenleftarm, brokenrightarm, clumsiness, prone, stuttering, torntendons |
| hahaha lancer | 59 | 932 | 1086 | 0.89 | 2.0 |  | physical blunt 91%, physical cutting 9% | brokenleftarm, brokenrightarm, impaled, prone |
| seasone the industrious | 21 | 884 | 2066 | 0.85 | 2.2 |  | poison 75%, physical cutting 25% | itching, nausea |
| hohoho halfling | 22 | 760 | 1566 | 0.73 | 2.0 |  | cold 68%, psychic 20%, physical cutting 11% | disloyalty |
| halfling semi-soldier | 29 | 727 | 2340 | 0.7 | 2.0 |  | physical cutting 56%, unblockable 44% | brokenleftleg, brokenrightleg |
| giacinto, the golden (rough) | 383 | 935 | - | - | - |  | magical 46%, physical cutting 42% |  |

- **hahaha lancer**: "hooves flail as <d>'s reindeer mount tramples into you with bone-breaking force." (n 34, 979 physical blunt, gives brokenrightarm, brokenleftarm) / "<d> whistles loudly and pivots on her mount, using the momentum to strike you upside the head with her lance." (n 26, 898 physical blunt) / "charging forward, <d> impales you solidly through the stomach with her candycane lance." (n 7, 802 physical cutting, gives impaled, prone)
- **halfling semi-soldier**: "marching forward, <d> drives his shortblade into your stomach, impaling you." (n 6, 2177 unblockable) / "<d> draws his shortsword, pivots, and slashes into your leg." (n 13, 730 physical cutting, gives brokenrightleg, brokenleftleg) / "with a skilled pirouette, <d> flenses your skin with his gleaming blade." (n 11, 666 physical cutting)
- **hohoho halfling**: "scooping up a handful of snow, <d> pelts you in the face with a freezing snowball." (n 10, 1460 cold) / "<d> voices rises to an ear-bleeding pitch as he sings an all-too-cheery logosmas tune." (n 8, 518 psychic) / "glass splinters into your skin as a logosmas bauble shatters against your face, thrown by <d>." (n 6, 690 physical cutting, gives disloyalty)
- **ironbeard, the magnanimous**: "<d> reaches back and grabs an iron-link giftbag from his satchel, swinging it around to crash into your head with a resounding clang." (n 19, 970 physical blunt) / "producing a pewter flagon from his satchel, <d> roars at you in anger and strikes you square across the jaw." (n 19, 955 physical blunt, gives stuttering) / "<d> lifts his battleaxe with surprising swiftness and raises it above his head. with a downward swing, <d> smashes the blade into your shoulder, nearly taking off your arm." (n 16, 1566 physical cutting, gives brokenleftarm, brokenrightarm) / "with a great cry, <d> rushes forward and rams into you with his expansive stomach." (n 7, 962 physical blunt) / "sturdy as a logosmas tree, <d> clotheslines you as you leave, slamming you painfully into the ground." (n 9, 900 physical blunt, gives prone) / "<d> hefts his axe and slams it into your leg, driving the steel deep into your flesh." (n 8, 774 physical cutting, gives torntendons, clumsiness)
- **seasone the industrious**: "barely within the range of normal hearing, <d> utters a buzz-like hum from deep within her throat." (n 6, 1847 poison) / "<d> stabs the sharpened point of her quarterstaff into your stomach." (n 12, 796 physical cutting, gives nausea) / "uncorking an oaken vial, <d> splashes you in the face with a potent venom." (n 6, 920 poison, gives itching)

## nightmare

| denizen | n | typical blow | biggest | x | every s | whole room | types (share) | gives |
|---|---|---|---|---|---|---|---|---|
| manifested nightmare | 275 | 1382 | 3772 | 1.32 | 2.1 |  | cold 44%, psychic 41%, physical cutting 15% |  |
| pestilent horror | 16 | 1259 | 2716 | 1.2 | 2.0 | 1229 | poison 77%, asphyxiation 23% |  |
| dream horror | 145 | 969 | 1988 | 0.93 | 2.0 |  | poison 27%, physical blunt 26%, psychic 19%, unblockable 15%, physical cutting 12% | fear, prone, webbed |

- **dream horror**: "<d> strains heavily, a thick noxious fog pouring from its pores and covering your skin in a burning, sticky liquid." (n 35, 907 poison, gives webbed) / "with a bellowing howl, <d> fills your mind with the images of horrific nightmares." (n 18, 1691 psychic, gives fear) / "wrapping a tentacle around your head, <d> begins to sap your life energy with a satisfied slurp." (n 24, 1026 unblockable) / "raising its bulky mass to full height, <d> unleashes a flurry of punches at you." (n 33, 796 physical blunt) / "<d> swipes at you with one of its tentacles, sending you sprawling to the ground." (n 29, 791 physical blunt, gives prone) / "focusing its eyes upon you, <d> paws at you with its diseased claws." (n 17, 1226 physical cutting)
- **manifested nightmare**: "a dozen mouths tear open across <d> shifting form and unleash a maelstrom of shrieking voices that crashes into you." (n 108, 1808 psychic) / "cold radiance flares from deep within <d>, illuminating countless malformed figures that surge outward and pass straight through you, leaving you chilled to the core." (n 113, 1421 cold + physical cutting) / "the nightmare convulses and a forest of grasping hands erupts from its body, clawing across your torso before dissolving into pale vapour." (n 80, 864 physical cutting)
- **pestilent horror**: "one of <d>'s writhing tendrils slithers around your neck, choking the life from you even as your flesh withers." (n 4, 2611 asphyxiation + poison) / "a ghastly shriek emanates from <d> as the monstrous creature oozes a barrage of slime and rancid fluid into the air." (n 6, 1229 poison) / "<d> explodes into a cloud of pus and slime as it expires." (n 3, 1094 poison)

## other

| denizen | n | typical blow | biggest | x | every s | whole room | types (share) | gives |
|---|---|---|---|---|---|---|---|---|
| roaming bubonis | 18 | 1029 | 1818 | 0.98 | - |  | poison 80%, physical blunt 20% |  |
| dr. kortoxian (rough) | 147 | 1499 | - | - | - |  | unblockable 40%, poison 30%, asphyxiation 29% |  |
| ravager of the infernal legion (rough) | 82 | 1370 | - | - | - |  | unblockable 58%, physical cutting 24%, physical blunt 18% |  |
| blade-ravaged ghoul (rough) | 34 | 1178 | - | - | - |  | poison 50%, physical cutting 39% |  |
| fairy mistress (rough) | 25 | 1107 | - | - | - |  | magical 55%, asphyxiation 45% |  |
| wild kelpie (rough) | 92 | 1060 | - | - | - |  | poison 56%, physical blunt 44% |  |
| ghast (rough) | 96 | 1044 | - | - | - |  | psychic 51%, cold 49% |  |
| lake fairy (rough) | 81 | 887 | - | - | - |  | magical 58%, physical blunt 42% |  |
| revolting ghoul (rough) | 40 | 725 | - | - | - |  | asphyxiation 65%, physical blunt 18%, physical cutting 18% |  |
| cat wearing a hat (rough) | 96 | 685 | - | - | - |  | physical cutting 55%, physical blunt 45% |  |

- **roaming bubonis**: "the eyes of <d> burn with madness as he opens his mouth to vomit forth a sickening black sludge onto you with the force of a projectile." (n 8, 1172 poison) / "leaping forwards, <d> clamps his jaws down upon you with a vicious bite." (n 8, 1131 poison) / "chittering with fury, <d> hurls himself atop you in a flurry of twisting, flailing motions." (n 6, 754 physical blunt)

## soldier

| denizen | n | typical blow | biggest | x | every s | whole room | types (share) | gives |
|---|---|---|---|---|---|---|---|---|
| tash'la warrior | 19 | 2268 | 2854 | 2.17 | 2.1 |  | physical blunt 91%, physical cutting 9% | brokenleftleg |
| elderly constable | 59 | 1695 | 2451 | 1.62 | 2.0 |  | psychic 51%, physical blunt 49% | guilt, stuttering |
| cowled researcher | 13 | 1210 | 1732 | 1.16 | 2.0 |  | poison 87%, physical cutting 13% | asthma, darkshade, nausea, slickness |
| buckawn royal guard | 151 | 992 | 4444 | 0.95 | 2.1 |  | physical cutting 74%, unblockable 18%, physical blunt 8% | blackout, prone |
| tsol'dasi warrior | 10 | 936 | 1099 | 0.89 | 4.0 |  | physical blunt 92%, physical cutting 8% |  |
| soldier of nemuritoaure | 13 | 807 | 1993 | 0.77 | 2.1 |  | physical cutting 77%, physical blunt 23% | sensitivity |
| ormyrr scout | 44 | 792 | 1880 | 0.76 | - |  | physical blunt 68%, physical cutting 32% |  |
| delosian guard | 166 | 720 | 940 | 0.69 | - |  | physical cutting 60%, physical blunt 40% |  |
| royal guard of zanzibaar | 65 | 694 | 764 | 0.66 | 1.3 |  | physical cutting 100% |  |
| house hasii guard (rough) | 20 | 1520 | - | - | - |  | physical cutting 79% |  |
| chief constable beck (rough) | 64 | 1114 | - | - | - |  | physical blunt 54%, physical cutting 46% |  |
| burly ioje guard (rough) | 74 | 1048 | - | - | - |  | physical cutting 98% |  |
| merman guard (rough) | 143 | 1016 | - | - | - |  | unblockable 51%, physical blunt 47% |  |
| arachnoi warrior (rough) | 43 | 989 | - | - | - |  | physical cutting 100% |  |
| mummified troll guardian (rough) | 154 | 907 | - | - | - |  | physical blunt 100% |  |
| dark hulking ettin guard (rough) | 144 | 828 | - | - | - |  | physical blunt 100% |  |
| dyissan archer (rough) | 387 | 794 | - | - | - |  | physical cutting 38%, psychic 35%, poison 27% |  |
| qurnok warrior (rough) | 104 | 779 | - | - | - |  | physical cutting 57%, physical blunt 43% |  |
| burly troll guard (rough) | 125 | 776 | - | - | - |  | physical cutting 74%, physical blunt 21% |  |
| ormyrr guard (rough) | 29 | 766 | - | - | - |  | physical cutting 71% |  |
| hybrid tsol warrior (rough) | 147 | 761 | - | - | - |  | physical cutting 40%, poison 40%, physical blunt 20% |  |
| xorani temple guard (rough) | 197 | 759 | - | - | - |  | physical cutting 78%, fire 17% |  |
| qurnok guard (rough) | 166 | 707 | - | - | - |  | physical cutting 83%, physical blunt 17% |  |
| tsol'teth guard (rough) | 150 | 697 | - | - | - |  | physical cutting 83% |  |
| sword-wielding vertani soldier (rough) | 40 | 674 | - | - | - |  | physical cutting 66%, physical blunt 34% |  |
| horkval guard (rough) | 219 | 667 | - | - | - |  | physical blunt 72%, physical cutting 28% |  |
| stout footsoldier (rough) | 485 | 608 | - | - | - |  | physical cutting 100% |  |
| knight of the siroccian order (rough) | 238 | 604 | - | - | - |  | physical cutting 53%, physical blunt 44% |  |
| wildcat soldier (rough) | 115 | 595 | - | - | - |  | physical blunt 59%, physical cutting 41% |  |
| vicious gnoll soldier (rough) | 81 | 589 | - | - | - |  | physical cutting 65%, physical blunt 35% |  |
| scimitar-wielding vertani soldier (rough) | 21 | 588 | - | - | - |  | physical blunt 63%, physical cutting 37% |  |
| alert dwarven guard (rough) | 100 | 580 | - | - | - |  | physical blunt 53%, physical cutting 47% |  |
| vertani guard (rough) | 35 | 569 | - | - | - |  | physical cutting 62%, physical blunt 38% |  |
| hriddan warrior (rough) | 70 | 540 | - | - | - |  | physical cutting 64%, physical blunt 36% |  |
| sneering gnoll guard (rough) | 160 | 494 | - | - | - |  | physical cutting 100% |  |

- **buckawn royal guard**: "<d> lowers his massive pike, and jabs the heavy weapon into your body with a quick strike, causing a deep gash in your side." (n 192, 946 physical cutting) / "<d> takes a few steps backwards and lowers his pike, then screams darkly and runs at you skewering you. you shudder with the massive weapon embedded within your body, and try to writhe as quickly as you can off the weapon. the little buckawn pulls with all his might and you slump to the floor, gushing blood." (n 28, 2079 physical cutting + unblockable, gives prone) / "<d> picks up his pike and slams the butt of it into your gut, pushing you down, slamming you into the floor, and stunning you." (n 26, 1805 physical blunt + unblockable, gives blackout, prone)
- **cowled researcher**: "<d> glowers at you in disgust, uncorking a glass phial and hurling it in your direction." (n 6, 1223 poison, gives asthma) / "holding his hand out palm up, <d> blows a fine powder onto you, and your skin begins to burn." (n 4, 1297 poison, gives darkshade, nausea, slickness) / "<d> drags his elongated nails across your flesh, opening painful wounds." (n 5, 677 physical cutting)
- **delosian guard**: "rushing in close, <d> smashes you in the face with the pommel of his sword, sending a sharp pain radiating through your skull." (n 70, 803 physical blunt) / "<d> twists, slicing his sword upwards in quick uppercut and scoring a deep gash across your torso." (n 64, 675 physical cutting) / "with a deft flick of the wrist, <d> steps past you and slices deeply into your leg." (n 67, 672 physical cutting)
- **elderly constable**: "glancing towards you, <d> scribbles something into his journal with a pithy shake of his head." (n 27, 1833 psychic, gives guilt) / "<d> delivers a blow to your jaw with his cudgel, sending you reeling back." (n 22, 1615 physical blunt, gives stuttering) / "<d> draws a studded cudgel from his belt and clubs you over the head." (n 20, 1671 physical blunt)
- **ormyrr scout**: "wrapping his arms around around you, <d> squeezes your torso, cracking your ribs and crushing your lungs." (n 24, 1618 physical blunt) / "leaping at you with savage fury, <d> bites deeply into your flesh with his sharp teeth." (n 18, 660 physical cutting) / "snarling viciously, <d> rakes you with his razor-sharp claws, cutting your face to bloody ribbons." (n 14, 717 physical cutting)
- **royal guard of zanzibaar**: "<d> slashes his scimitar across your body, leaving a gaping wound behind." (n 32, 672 physical cutting) / "turning to the side swiftly, <d> slices through your middle with the blade of his scimitar." (n 23, 697 physical cutting) / "raising his scimitar above his head, <d> brings the blade down with a forceful blow, hacking through your chest." (n 21, 704 physical cutting)
- **soldier of nemuritoaure**: "first bashing you with his splintered shield, <d> thrusts his weathered longsword between the cracks of your armour and deep into the unguarded softness beneath." (n 9, 799 physical cutting, gives sensitivity) / "<d> looses a shrill, unpleasant cry that is promptly answered by others in the vicinity." (n 3, 1769 physical blunt + physical cutting) / "tearing a half-buried spear from his body with the sickening, scraping sound of steel on bone, <d> immediately lashes out and skewers you with it." (n 4, 754 physical cutting)
- **tash'la warrior**: "bending his arm, <d> leaps into the air and brings his geode-encrusted elbow down upon you with a sickening crunch." (n 9, 2331 physical blunt, gives brokenleftleg) / "with a deft movement, <d> grabs an envenomed mace from his belt. as he swings it toward you, its spine-covered surface leaves small puncture wounds." (n 10, 2362 physical blunt) / "crying with outrage, <d> whips his crystalline hair at you, its hard lengths raking across your face and drawing blood." (n 6, 2132 physical blunt + physical cutting)
- **tsol'dasi warrior**: "moving with sudden speed, <d> slams the hilts of his weapons into your face, a sharp pain the hallmark of your newly missing teeth." (n 9, 940 physical blunt)

## undead

| denizen | n | typical blow | biggest | x | every s | whole room | types (share) | gives |
|---|---|---|---|---|---|---|---|---|
| vampire guard of cor triphyn | 34 | 2047 | 3636 | 1.96 | 2.1 |  | physical cutting 56%, unblockable 44% | clumsiness, sensitivity |
| nascent vampire | 81 | 2040 | 3797 | 1.95 | 2.1 |  | psychic 79%, unblockable 13%, physical blunt 8% | haemophilia, impatience, paralysis, stupidity |
| soldier of osterrych | 76 | 1651 | 2969 | 1.58 | 2.1 |  | psychic 100% | confusion, paralysis, prone |
| lich of nemuritoaure | 20 | 1582 | 2441 | 1.51 | - |  | psychic 42%, magical 34%, cold 25% | clumsiness, confusion, epilepsy, fear, paralysis, slickness, stupidity |
| shade of magic | 16 | 1410 | 4314 | 1.35 | - | 3234 | magical 33%, electricity 32%, cold 14%, fire 11%, physical cutting 10% |  |
| vampire noblewoman | 26 | 1402 | 2520 | 1.34 | 2.1 |  | psychic 56%, magical 32%, unblockable 12% | brokenleftarm, brokenrightleg, confusion, prone, stupidity |
| disfigured ghost | 14 | 1357 | 2773 | 1.3 | - |  | cold 58%, psychic 42% | fear, masochism, nausea, sensitivity |
| veteran death knight commander | 24 | 1163 | 3059 | 1.11 | 2.1 |  | physical blunt 85%, physical cutting 15% | concussion, dizziness, paralysis, prone, sensitivity |
| undead colonel | 64 | 1026 | 4339 | 0.98 | 2.0 |  | unblockable 69%, physical blunt 16%, physical cutting 15% | confusion, dizziness, fear, nausea, sensitivity, stupidity |
| undead knight | 103 | 1002 | 1335 | 0.96 | 2.1 |  | physical blunt 60%, physical cutting 40% | brokenrightarm, fear |
| shade of nature | 16 | 946 | 2018 | 0.9 | - |  | physical cutting 56%, cold 22%, electricity 22% |  |
| shade of might | 9 | 914 | 1146 | 0.87 | - |  | physical cutting 61%, physical blunt 39% |  |
| monstrosity of flesh | 11 | 849 | 1529 | 0.81 | 2.0 | 809 | asphyxiation 62%, physical cutting 38% | prone, slickness |
| accursed skeleton | 73 | 818 | 964 | 0.78 | 2.1 |  | physical cutting 100% | fear |
| ghostly deckhand | 16 | 758 | 1393 | 0.72 | 2.0 |  | physical blunt 94%, physical cutting 6% | blackout, nausea |
| small zombie | 21 | 657 | 898 | 0.63 | - |  | physical blunt 96% |  |
| spectral shipmate | 11 | 650 | 964 | 0.62 | - |  | physical cutting 66%, physical blunt 34% |  |
| mindless thrall | 43 | 525 | 1210 | 0.5 | 2.6 |  | physical cutting 100% | haemophilia |
| shadowed wraithlord (rough) | 68 | 1726 | - | - | - |  | cold 72%, psychic 19% |  |
| aristocratic vampiress (rough) | 32 | 1448 | - | - | - |  | asphyxiation 86% |  |
| wraith (rough) | 37 | 1046 | - | - | - |  | psychic 73%, cold 26% |  |
| flame-charred skeleton (rough) | 37 | 986 | - | - | - |  | fire 70%, physical cutting 28% |  |
| ghostly troll senator (rough) | 111 | 982 | - | - | - |  | cold 100% |  |
| steel-encased death knight (rough) | 49 | 795 | - | - | - |  | physical blunt 82%, physical cutting 18% |  |
| vampire (rough) | 83 | 536 | - | - | - |  | physical cutting 85% |  |

- **accursed skeleton**: "joints clattering as he lunges forward, <d> pierces your stomach with two rust-eaten rapiers." (n 38, 841 physical cutting) / "<d> slashes brutally with his weapon, sending pain and horror along it toward you." (n 33, 808 physical cutting, gives fear) / "putting all his bony strength in the movement, <d> stabs you through the heart with a chipped rapier." (n 32, 826 physical cutting)
- **disfigured ghost**: "with a startlingly icy grip, <d> latches onto you, screaming for help with nearly mindless horror as it once more relives its monstrous torture." (n 7, 1444 cold, gives fear) / "you feel yourself sinking into the black, endless pits of <d>'s eyeless sockets, momentarily reliving in your own flesh the anguish of its suffering." (n 6, 1049 psychic, gives masochism, nausea, sensitivity)
- **ghostly deckhand**: "sharp pain erupts in your gut as <d> jabs his stiffened fingers into your stomach, doubling you over." (n 12, 702 physical blunt, gives nausea) / "<d> closes in with his arms held wide to catch you in a crushing grip before dropping you to the floor." (n 13, 727 physical blunt + physical cutting) / "lurching forward abruptly, <d> throws a wild haymaker, his bony fist impacting solidly on your jaw." (n 8, 796 physical blunt, gives blackout)
- **lich of nemuritoaure**: "<d> turns its eyeless gaze upon you, shrieking maniacally such that all your thoughts are turned to dread horror." (n 8, 1570 psychic, gives epilepsy, fear, stupidity, confusion) / "robes billowing wide as it rises, <d> hisses a sibilant incantation and instantly your flesh warps and withers beyond recognition." (n 8, 1574 magical, gives clumsiness, slickness, paralysis) / "a sickly rattling noise drowns out all else as <d> raises a rotten hand, sending a wave of merciless cold to assault you." (n 5, 1771 cold)
- **mindless thrall**: "<d> gnaws at your flesh and opens a festering wound." (n 53, 525 physical cutting, gives haemophilia)
- **monstrosity of flesh**: "with a rattled breath, <d> looms high and collapses his gross, rotted bulk upon you." (n 5, 1430 asphyxiation, gives prone) / "lumbering over you, <d> rakes your flesh with the vile, rotted claws of its multitudinous limbs." (n 5, 781 physical cutting, gives slickness)
- **nascent vampire**: "scythe and dagger coalesce in <d>'s hands as he hurls himself forward, your every motion and manoeuvre utterly preempted by an unnatural swiftness as his cuts and slashes send spasms of agony through your body." (n 24, 3146 psychic, gives paralysis) / "shadow and blood entwine about the hand of <d>, giving shape to a fearsome ethereal scythe moments before its wicked blade descends upon you, rending your mind and setting fire to your skull even as it passes harmlessly through the rest of your body." (n 37, 1653 psychic, gives stupidity, impatience) / "doubling over with frame-wracking spasms, the light of reason abruptly vanishes from <d>'s eyes. a moment later, he madly charges you, headbutting you with such force as to knock the breath off your chest and your feet off the ground before desperately sinking his fangs into you and feeding on your blood." (n 21, 2966 physical blunt + unblockable, gives haemophilia)
- **shade of magic**: "seven rays of different coloured light spring out from the outstretched hands of <d>, irradiating the location with blinding strobes." (n 6, 3234 cold + electricity + fire + magical) / "the sky above grows dark as <d> calls upon powerful magics. raising his hands balefully, he causes lightning bolts, the hammer of the storm, to shoot from his hands and slam into you." (n 7, 1307 electricity) / "his eyes gleaming, <d> smiles and quickly sings a jaunty limerick at you." (n 3, 1133 physical cutting)
- **shade of might**: "<d> launches a powerful uppercut at you." (n 4, 1106 physical blunt) / "<d> slashes into you with a bone scimitar." (n 4, 828 physical cutting)
- **shade of nature**: "<d> opens his maw and exhales a blast of frigidly cold air on you." (n 3, 1855 cold) / "<d> springs forwards and mauls your torso." (n 5, 878 physical cutting) / "<d> fashions a sphere of crackling electricity and arms it." (n 3, 1121 electricity) / "turning with the motion of his strike, <d> comes back around to slam the haft of his weapon into your temple." (n 3, 703 physical cutting)
- **small zombie**: "<d> lashes out at you with a rotting arm, smashing into your gut." (n 23, 658 physical blunt)
- **soldier of osterrych**: "leaping back and turning her attention to her instrument, <d> strums an enchantingly foreign melody." (n 31, 1643 psychic, gives confusion) / "in response to <d>'s whistled tune, a skeletal bird starts fluttering about you, distracting you long enough for her to skewer you with a ghostly rapier coalesced in her hand." (n 23, 1668 psychic, gives paralysis) / "grabbing her spectral mandolin by the neck, <d> runs up to you, crouching moments before delivering a terrible upswing that sends you flying upward." (n 25, 1612 psychic, gives prone)
- **spectral shipmate**: "lifting a ship axe high, <d> brings it crashing down into your shoulder, the ghostly weapon nearly cutting you in half." (n 6, 611 physical cutting) / "raising his fists, <d> unleashes a flurry of phantom punches that overwhelms you and sends you sprawling." (n 5, 895 physical blunt) / "<d> draws a cutlass and steps in with a trio of quick slashes, the incorporeal weapon delivering despair with every cut." (n 4, 650 physical cutting)
- **undead colonel**: "combining unarmed and spear techniques, <d> swiftly alternates between jabs and kicks aimed at your weak points, using the motions of your own body against you before finally catching you off-balance and impaling you." (n 27, 3045 unblockable, gives confusion, dizziness) / "feinting with the tip of his spear, <d> closes in on you and rams his knee against your mid-section before bringing his staff crashing down against the side of your head." (n 28, 602 physical blunt, gives stupidity, nausea) / "in a demonstration of breathtaking speed, <d> thrusts his spear faster than the eye can follow, cutting and slicing you numerous times before you can clear out of his reach." (n 28, 548 physical cutting, gives fear, sensitivity)
- **undead knight**: "swatting at you in annoyance, <d> brings the pommel of his sword crashing down on your head." (n 52, 1118 physical blunt) / "<d> slashes brutally with his weapon, sending pain and horror along it toward you." (n 45, 884 physical cutting, gives fear) / "aiming his swing towards your upper body, <d> shatters your arm with a skilled shot." (n 23, 1114 physical blunt, gives brokenrightarm) / "<d> swings his sword into your arm with terrifying force, cleaving flesh and bone in a single blow." (n 18, 914 physical cutting)
- **vampire guard of cor triphyn**: "grabbing your wrist with unnatural speed, <d> yanks you close before savagely sinking his teeth into the side of your neck, draining you of your lifeblood." (n 16, 2770 physical cutting + unblockable) / "freeing two rusty hatchets from their loops, <d> comes at you with untamed savagery, blow after blow raining with the expertise gathered from untold centuries of practice." (n 14, 2300 physical cutting, gives sensitivity) / "<d> rushes you with a weathered and dirty dagger in hand, biting and tearing at your face while repeateadly gutting you." (n 14, 1081 physical cutting, gives clumsiness)
- **vampire noblewoman**: "<d> raises her hands and utters a hellishly terrifying chant in an ancient tongue." (n 10, 1130 magical) / "raising her hands above her head, <d> speaks a word of power that causes inky darkness to descend upon your surroundings." (n 6, 2031 psychic, gives prone, brokenleftarm, brokenrightleg) / "black shadows spin around <d>'s gaunt form in a malevolent whirlwind that abruptly lashes out to engulf you." (n 5, 2306 psychic, gives confusion, stupidity) / "<d> transfixes you with a steely glare, and you feel your life force draining rapidly into that dread gaze." (n 5, 1086 unblockable)
- **veteran death knight commander**: "stepping in close, <d> weaves around your defences with an agility that belies her size. missing not a moment, her gauntleted fists find their mark, each bone-crunching blow threatening to grind your innards to paste." (n 14, 1292 physical blunt, gives sensitivity) / "foregoing one of her monstrous blades, <d>'s gauntleted hand swiftly closes about your skull with a vice-like grip, holding you in place while she brutally and repeatedly skewers you, before finally hurling you away." (n 9, 583 physical blunt, gives prone, concussion) / "striding towards you with a monstrous claymore in each hand, <d> delivers an unforgiving series of devastating slashes with a consummate, inescapable swiftness." (n 9, 468 physical cutting, gives dizziness, paralysis, sensitivity)

## wyrm

| denizen | n | typical blow | biggest | x | every s | whole room | types (share) | gives |
|---|---|---|---|---|---|---|---|---|
| lava wyrm | 46 | 1331 | 2128 | 1.27 | 2.1 | 1031 | asphyxiation 43%, physical blunt 30%, physical cutting 24% |  |
| fire wyrm | 24 | 1312 | 2780 | 1.25 | - |  | physical cutting 91%, fire 9% |  |
| wyrm whelp | 10 | 1169 | 1451 | 1.12 | - |  | physical cutting 76%, physical blunt 24% |  |
| wyrm lord (rough) | 198 | 1333 | - | - | - |  | fire 85% |  |
| earth wyrm (rough) | 101 | 938 | - | - | - |  | physical cutting 83%, physical blunt 17% |  |

- **fire wyrm**: "kicking his hind leg out, <d> slashes across your chest with his massive talons." (n 15, 2423 physical cutting) / "<d> clamps his jaws into you, causing a trickle of blood to ooze from the fresh wound." (n 9, 1223 physical cutting) / "<d> rears his head back and exhales as fire races from his mouth to engulf you." (n 6, 454 fire)
- **lava wyrm**: "with speed belying its ponderous shape, <d> strikes at you, sinking its teeth into your neck." (n 17, 1640 asphyxiation) / "<d> opens its gaping maw and latches on to your arm." (n 19, 1482 physical blunt) / "<d> charges towards you, its massive maw opening and slicing into your side." (n 18, 1295 physical cutting)
- **wyrm whelp**: "springing towards your face, <d> rips into you with sharply curved talons that protrude threateningly from his leathery feet." (n 5, 1178 physical cutting) / "pitching his bloated, serpentine body headlong towards your leg, <d> clamps down upon the appendage and grinds his sharply serrated teeth into your flesh." (n 5, 1085 physical cutting)
