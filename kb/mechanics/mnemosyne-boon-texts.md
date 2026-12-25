---
topic: mnemosyne-boon-texts
confidence: mixed (tagged per section)
sources:
  - kb/raw/live/2026-12-24_boon-library_texts-not-in-seed.txt
  - kb/raw/guides/mnemosyne-boons-catalogue_2026-12-24.txt
  - kb/raw/announcements/old_classleads_2026.txt
code:
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/010_Boon_Seed.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/007_History.lua
last_verified: 2026-12-24
---

# Boon texts that our shipped list did not have: where each one comes from

The shipped list is `M.BOON_SEED` (`010_Boon_Seed.lua`). Of the boon names that our code, the news and the tower's lists know, **59 real boons had no text there
on 2026-12-24 (v4.7.848)**. 57 have a text below and are in the list since ledger task T107, 2 were not found. The texts are the game's words. A text of Season 2 can have other numbers now:
`BOON CONTEMPLATE` in a wade, on a boon that is on offer, is the only proof. The game answers for no other boon.

| Where the text comes from | Boons | Confidence |
|---|---|---|
| Our own reading in the tower | 10 | **CONFIRMED (live)** for the season of the date |
| The shared run tracker, Season 3: another wader's capture | 8 | **SINGLE** |
| Our library with no mark of who read it; the public catalogue has the same words | 4 | **SINGLE** (it may be one capture) |
| Only the public catalogue (a player's site), all seen last in Season 2 | 35 | **SINGLE** |
| Not found | 2 | -- |

In the shipped list a text of the last two groups has the mark `single = true` (39 rows): `mnem boondb` says it beside the text, and nothing of the row goes to the run tracker, until the
game or the tracker's list of this season gave a text (`M.boonTextSingle`). The nine boons that came with Season 3 have `since = 3`, so they are announced as NEW.

## Read by us in the tower

| Boon | Rarity | Text | Read on |
|---|---|---|---|
| Daemonform | legendary | While you possess the truestare defence, your evileye becomes daemonic, causing your bleed curse to deal randomly increased fire damage and your balance to recover 20% faster. | 2026-09-25 (Season 2) |
| Dead Breath | rare | Your belch will now cause significant damage to all denizens in the location, but drains 10% of your mana in the process. | 2026-09-24 (Season 2) |
| Dose of Vernalius | common | Your venoms have a 50% chance to afflict denizens with the weakness affliction. | 2026-12-14 (Season 2) |
| Dose of Voyria | common | Your venoms have a 2% chance to slay non-boss denizens outright. | 2026-12-24 (Season 3) |
| Kai Unleashed | rare | Kai choking a denizen deals a burst of magic damage to all denizens in its location, including itself. This effect has a 30 seconds second cooldown before it can trigger again. | 2026-10-03 (Season 2) |
| Necrotic Aura | uncommon | While you are empowered by an aura of death, your attacks will infect the body of your enemy, inhibiting them from healing. | 2026-09-25 (Season 2) |
| Renegotiate | common | Gain 1 additional reroll instead. | 2026-10-04 (Season 2) |
| Unholy Despair | rare | Your equilibrium recovers 20% faster while you are numbed by your Baalzadeen's apathy skill. | 2026-09-24 (Season 2) |
| Wallop | common | Your pranks bop ability now deals 15% bonus damage. | 2026-10-07 (Season 2) |
| Way of The Empty Hand | common | While in a tekura stance, all blunt damage you deal is increased by 25%. | 2026-10-03 (Season 2) |

`Renegotiate`: since Season 3 Negotiator no longer opens it at every offering (classleads 179 (2026-12-19), BASE).

## From the shared run tracker, Season 3

| Boon | Rarity | Text | Seen by a wader of class, at ripple |
|---|---|---|---|
| Autumn Equinox | divine | When it is evening, you will deal additional asphyxiation damage with your attacks. This effect has a cooldown of 2 seconds. | runewarden, 26 |
| Fluvialus | divine | While in a watery location, clotting will restore your health and bleeding will restore your mana. | magi, 51 |
| Insidious | divine | Your battlerage attacks deal 500% increased base damage. | dragon, 26 |
| Redemption | divine | Gain 50% damage for each missing life. | pariah, 26 |
| Spring Equinox | divine | When it is morning, you will deal additional poison damage with your attacks. This effect has a cooldown of 2 seconds. | runewarden, 26 |
| Summer Solstice | divine | When it is afternoon, you will deal additional fire damage with your attacks. This effect has a cooldown of 2 seconds. | runewarden, 26 |
| Winter Solstice | divine | When it is night, you will deal additional cold damage with your attacks. This effect has a cooldown of 2 seconds. | runewarden, 26 |
| Wyvern's Ferocity | uncommon | While in wyvern morph, you gain 2% bonus critical hit chance. | druid, 13 |

Seven of the eight are divine, the rarity word of a boon from a shrine ([mnemosyne-boons.md](mnemosyne-boons.md)).

## In our library with no mark, and in the public catalogue

| Boon | Rarity | Text | Seen last (catalogue) |
|---|---|---|---|
| Azmodian Frenzy | uncommon | Your hyena deals an additional 400% damage when mauling denizens. | 2026-11-23 |
| Cruelty | common | Your quash ability has a 20% chance to afflict the target with sensitivity. | 2026-11-24 |
| Daemon Jaws | common | The cooldown for commanding your hyena to maul a denizen is reduced by 66%. | 2026-11-24 |
| Iniquitous | uncommon | While channeling conqueror in your hellforged armour, slaying foe heals you for twice the amount and can overheal you to a small degree. | 2026-11-24 |

## Only in the public catalogue (Season 2)

| Boon | Rarity | Text | Seen last |
|---|---|---|---|
| Basilisk's Guile | uncommon | While in basilisk morph, your equilibrium recovers 20% faster. | 2026-09-17 |
| Bellowing Fire | common | Your manifest torch ability now heals you for 30% of your maximum health. | 2026-09-30 |
| Crucible of Flame | rare | Igniting your crucible in a location deals a significant amount of fire damage to all denizens present. | 2026-09-28 |
| Curse of Time | common | Your aeonics aeon ability can target denizens, afflicting them with the aeon battlerage affliction for 8 seconds. | 2026-09-01 |
| Dark Heark | common | Your attend ability deals 250% additional damage. | 2026-10-21 |
| Empyrean Grace | rare | Echoes of Celestia will heal you of an affliction and restore 5% of your maximum health every 10 seconds. | 2026-09-20 |
| Entropic Unmaking | rare | Your occultism cleanseaura ability now additionally afflicts your target with a long lasting sensitivity when stripping a denizen's defences. | 2026-10-19 |
| Essence of Whiirh | legendary | Your duress buffet ability will trigger additional relapses of scour, zephyr, and choke when used against a denizen. | 2026-11-15 |
| Eternal Fire | common | Gain 20% bonus damage while in Fire Elemental Form. | 2026-09-26 |
| Eternal Spark | legendary | Your spark is now permanently fanned to its maximum, you deal 25% bonus fire damage and your attacks ignore 100% of your target's fire resistance. | 2026-09-27 |
| Firepower | common | Your ignition pyroflare ability is instant while you are ablaze, but also cures you of your ablaze affliction when cast. | 2026-09-26 |
| Fleshy Growth | common | Gain 1 additional constitution while you have mutated your bulk to greater proportions. | 2026-10-30 |
| Gaze of the Void | common | Your attacks ignore 75% of a denizen's resistances while you have mutated eyes upon your body. | 2026-10-30 |
| Gift of the Chaos Defender | uncommon | Your chaos orb defence is now permanent. | 2026-10-21 |
| Great Ocean | common | Gain 20% bonus damage while in Water Elemental Form. | 2026-09-26 |
| Greater Earth | legendary | You gain 4 bonus constitution and intelligence while in Earth Elemental Form. Unlocks the common boon 'Immovable Mountain' which increases your damage. | 2026-10-03 |
| Greater Fire | legendary | You gain 4 bonus constitution and intelligence while in Fire Elemental Form. Unlocks the common boon 'Eternal Fire' which increases your damage. | 2026-09-26 |
| Greater Water | legendary | You gain 4 bonus constitution and intelligence while in Water Elemental Form. Unlocks the common boon 'Great Ocean' which increases your damage. | 2026-10-02 |
| Grim Scholar | common | Slaying a denizen shall restore 5% of your karmic reserves. | 2026-10-21 |
| Hadal Touch | legendary | Your pervasion abilities deliver additional afflictions when used against denizens (blade: sensitivity; choke: weakness; drench: clumsiness). | 2026-12-08 |
| Half Shell | rare | While in the turtle morph, you deal 75% less damage but receive 40% less incoming damage. | 2026-12-06 |
| Heart of the Wild | rare | While in reclaimed ground or a natural forest location, you recover balance 20% faster. | 2026-12-06 |
| Heatshield | uncommon | Your fireshroud defence grants an additional 10% resistance to all damage and immunity to being fully frozen. | 2026-09-27 |
| Holy Consecration | rare | Your excision hallowed ability deals fire damage to all denizens in your location when summoning a rite of piety. | 2026-12-10 |
| Immovable Mountain | common | Gain 20% bonus damage while in Earth Elemental Form. With an echo: "Gain 40% bonus damage while in Earth Elemental Form." | 2026-10-01 |
| Jaguar's Fury | uncommon | While in jaguar morph, you gain 4 bonus strength. | 2026-11-21 |
| Mutilation | uncommon | Your occultism warp ability will greatly mutilate its target, afflicting them with clumsiness and weakness. This effect has a 30 seconds cooldown before it can trigger again. | 2026-10-21 |
| Onslaught | common | Your bushwhack ability deals 250% additional damage. | 2026-09-14 |
| Ruin | rare | Your chaosrays ability will now choose randomly between dealing significant damage to all denizens present, curing an affliction from yourself, fully healing you, stunning you for a lengthy period, inflicting you with aeon, or causing you heavy bleeding. | 2026-10-19 |
| Skullbreaker | legendary | Your skirmishing skullbash ability does 400% bonus damage against denizens, and restores your endurance by 10% when successfully landed. | 2026-09-10 |
| Smoke On The Slaughter | rare | Conjuring eldritchmists will now cause significant damage to all denizens in the location, but drains 5% of your mana and karma in the process. | 2026-10-19 |
| Spark of Kkractle | rare | Increase the bonus damage when invoking your ignition flamewhip ability at maximum spark to 100%. | 2026-09-27 |
| Symbiotic Swarm | legendary | While you have the wildgrowth defence, your attacks have a 50% chance to summon a swarm of devouring insects, damaging all denizens around you. This effect can only occur once every 20 seconds. | 2026-12-06 |
| Torrid Soul | uncommon | Your bond with Kkractle increases your balance recovery by 15% while you are ablaze. | 2026-09-29 |
| Vinewhip | uncommon | When you thornrend a denizen, you will strike out with vines, dealing minor poison damage to another denizen in your location. | 2026-09-24 |

## Not found

| Boon | What is known |
|---|---|
| Morbid Comedian | Jester, legendary. The catalogue has only its motto ("A jest for the hangman, a grin for the grave.", seen last 2026-09-19). It is one of three parts of Roaring Laughter, with Elusive Foolery and Tough Crowd (`M.BOON_COMBO_RECIPES`) |
| Mycorizael Toxin | Sylvan, legendary. Only the name, in classleads 174 (2026-09-01) |

**Where we looked (2026-12-24):** `kb/raw/` (all of it), our raw wade records and decision logs, the Season 2 and Season 3 archives of our history, our boon library, the run
tracker's list, the public catalogue, the news boards of the game (Announce, Changes, Classleads), the search of the game's site, and web searches.
Not looked at: Discord, and the game's wiki (its search refused us).

## Names that are not boons, or not any more

- **Renamed:** Halfthought is Spiritguard, Kevadrin's Patience is Patience of Mind, Thundercry is Thunderspark, Trenchfoot is Sprightly. The old texts are in the raw file.
- **Gone:** Earthen Weights, Reaped, Reaver; Phaestian Fortitude is an old spelling of Phaestean Fortitude, which Season 3 removed.
- **Never boons:** An unbreakable stone, the dungeoneer pieces, a keepsake and a robe are items that a client filed as boons. Endless Wrath and Exsanguinate are affixes.

## Other words in Season 3, same effect

14 more boons, and the masteries of Fire, Venom and Asphyxiation, print other words in our library than in the shipped list ("Your maximum health is increased by 33%" for "Your health is increased to 133% of its
normal maximum"). No number differs. Not checked: whether the parsers of `011_Bonuses.lua` read both forms. The rows are in the raw file, last two sections.
