--[[mudlet
type: script
name: Boon Seed Catalogue
hierarchy:
- Levi_Ataxia
- Ataxia
- Mnemosyne
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    ============================================================================
    MNEMOSYNE BOON SEED CATALOGUE
    ============================================================================
    More than 400 boons, seeded so the database is useful on day one instead of only for
    boons this character has personally been offered.

    SOURCE: the community catalogue at
    https://mediaresachaea.github.io/mnemosyne-boons/ -- captured in-game by the
    `mnemosyne.lua` Mudlet tracker (Achaea, Treyal), snapshot 2026-07-17 22:59 UTC.
    Not our data; credited here because it should be.

    MERGED, NEVER IMPOSED. This goes through M._boonDbMerge, which only fills
    fields that are empty -- so anything YOU have seen in-game always wins, a
    later in-game sighting can enrich a seeded row, and re-loading changes
    nothing. A seed that overwrote observed data would be worse than no seed.

    CHECKED AGAINST THE GAME'S WORDS (v4.7.847, 2026-12-24): each text was compared with our own library (the
    texts of the offer screens and of CONTEMPLATE). A row that said something else, or had no rarity, has the
    library's now, so "rarity not shown" in an older comment below is history. A row that says the same
    thing in other words was left. Existing saves get a corrected row through M._boonSeedRetcon.

    Descriptions and rarity only. The flavour quotes are ~50% of the source
    file's bulk and nothing reads them; echoDescription is kept where present
    because it says what a second copy of the boon does. Plus (v4.7.322) the
    ten combo boons, from the Mnemosyne run tracker's own catalogue -- see
    M.BOON_COMBO below.
    ============================================================================
]]--

ataxia.mnemosyne = ataxia.mnemosyne or {}
local M = ataxia.mnemosyne

M.BOON_SEED = {
  ["Aarashi Tactics"] = { description = "The cooldown for commanding your eagle to rake a denizen is reduced by 66%.", rarity = "common" },
  ["Abundance"] = { description = "Defeating a denizen has a 10% chance of granting you the panacea defence for 25 seconds.", rarity = "common" },
  ["Academician"] = { description = "You are immune to the stupidity affliction.", rarity = "legendary" },
  ["Acidbreath"] = { description = "Your draconic blast attack is imbued with a Black Dragon's breath, granting it a 33% chance to afflict your foe with sensitivity.", rarity = "common" },
  ["Acrobat"] = { description = "Tumbling completes instantly but incurs a 50% increased balance cost.", rarity = "common" },
  ["Adroit"] = { description = "You are immune to the clumsiness affliction.", rarity = "common" },
  ["Aeonic Wisdom"] = { description = "Your endurance and willpower costs are reduced by 10% while you have aged yourself over 500 years through aeonics.", rarity = "uncommon", category = "Utility" },
  ["Aftershock"] = { description = "Your pulverise ability has a 20% chance to afflict the target with amnesia. This may only occur once every 15 seconds.", rarity = "uncommon", category = "Utility" },
  ["Alacritous"] = { description = "You are immune to the aeon affliction.", rarity = "rare" },
  ["Algiz Protect"] = { description = "While affected by Algiz, all damage you take is reduced by an additional 10%.", rarity = "common" },
  ["Aloofness"] = { description = "Your sireni heritage grants you immunity to transfixion.", rarity = "rare" },
  ["Ankh's Blessing"] = { description = "Gain the vitality defence when you begin a ripple.", rarity = "rare", category = "Defence" },
  ["Antidexterous"] = { description = "There is a 5% chance you make the denizen you are attacking clumsy for 5 seconds.", rarity = "rare", echo = "There is a 10% chance you make the denizen you are attacking clumsy for 5 seconds." }, -- S3: classleads 179 (2026-12-19), BASE; the game's own text is pending; rare (was uncommon)
  ["Argent Scales"] = { description = "Gain 25% resistance to electric damage.", rarity = "common", echo = "Gain 50% resistance to electric damage." },
  ["Army of the Dead"] = { description = "When summoning the hands of the grave, you will deal damage to all denizens in the location.", rarity = "rare" },
  ["Ascetic"] = { description = "You are immune to the addiction affliction.", rarity = "common" },
  ["Ashaxei's Mirror"] = { description = "When taking elemental damage greater than 20% of your health, gain 1 reflections.", rarity = "uncommon" },
  ["Aspect of Kkractle"] = { description = "Commanding a summoned ashbeast to surge now deals fire damage to all denizens in your location.", rarity = "rare", category = "Offence" },
  ["Assassin's Blade"] = { description = "When hidden from sight, your backstab will resolve instantly without a need to channel.", rarity = "uncommon" },
  ["Atheist"] = { description = "You are immune to the hellsight affliction.", rarity = "common" },
  ["Aurum Scales"] = { description = "Gain 25% resistance to psychic damage.", rarity = "common", echo = "Gain 50% resistance to psychic damage." },
  ["Azure Scales"] = { description = "Gain 25% resistance to cold damage.", rarity = "common", echo = "Gain 50% resistance to cold damage." },
  ["Baron's Bro"] = { description = "When you critically strike, there is a low chance that your attack will invoke Baron Balam Agab, summoning a squad of ogre goons to lay waste to your enemies. This may only occur once every 20 seconds.", rarity = "rare" },
  ["Battle-Scarred"] = { description = "The memory of the War Veil grants 10% physical resistance.", rarity = "common", echo = "The memory of the War Veil grants 20% physical resistance." },
  ["Battlemaster's Fury"] = { description = "Your balance recovers 30% faster while your are under 50% of your maximum health.", rarity = "rare" },
  ["Beeline"] = { description = "You may now utilise prism tattoos against non-boss denizens.", rarity = "common" },
  ["Berkana Surround"] = { description = "Berkana now additionally reduces your mana, willpower, and endurance costs by 5%.", rarity = "common" },
  ["Blade of Celestia"] = { description = "Smiting a denizen has a chance to invoke the wrath of Celestia, summoning forth an angelic manifestation to visit devastation upon your enemies.", rarity = "uncommon" },
  ["Bladed Reflexes"] = { description = "You take 20% reduced damage while your reflexes are augmented with Shin energy via your Shindo augment ability.", rarity = "uncommon" },
  ["Blood Feast"] = { description = "While you possess the leech logograph defence, you will heal 5% of your maximum health when you slay a denizen.", rarity = "common", category = "Defence" },
  ["Blood Omen"] = { description = "Your bleed curses deal 20% extra damage.", rarity = "uncommon", category = "Offence" },
  ["Blood Pact"] = { description = "You deal 25% more damage but all mana costs now cost health.", rarity = "uncommon" },
  ["Bloodscent"] = { description = "You sense out your prey upon entering a ripple.", rarity = "common" },
  ["Blossom of Pain"] = { description = "Your sternum strikes deal an additional 300% damage.", rarity = "common" },
  ["Bodybuilder"] = { description = "Each kill on a denizen grants you 2 additional maximum health.", rarity = "rare", maxEchoes = 0 },
  ["Boon of the Lord Dragon"] = { description = "Your firelash deals 100% increased damage against denizens.", rarity = "common", category = "Offence", echo = "Your firelash deals 200% increased damage against denizens." },
  ["Borrowed Power"] = { description = "Your critical hits can now reach plane-razing level without requiring paragons or the Psion class. This does not stack with those effects, however.", rarity = "rare" },
  ["Boulder"] = { description = "You can no longer move normally, but when tumbling into a room, you will deal significant damage to all denizens present.", rarity = "rare" },
  ["Brawler"] = { description = "Your basic punches, kicks, and headslams deal 1000% more damage.", rarity = "rare" },
  ["Candour"] = { description = "You are immune to the blackout affliction by the clarity of the Lightbringer.", rarity = "rare" },
  ["Careless Whisperer"] = { description = "You are immune to masochism, hallucinations, and paranoia, and you always walk with a zealous warding against the Outer Cold.", rarity = "rare" },
  ["Catastrophic Mixture"] = { description = "You will no longer die when under the effects of destructive serum, but failing to secure a kill within 30 seconds of your last will cause you to be blacked out and suffer a reduction of 10 to all stats for the remainder of the ripple.", rarity = "legendary" },
  ["Catlike Reflexes"] = { description = "Your rajamalan heritage grants you 10% faster balance recovery.", rarity = "rare" },
  ["Cavalry"] = { description = "When you are mounted, you deal 10% more damage.", rarity = "common", echo = "When you are mounted, you deal 20% more damage." },
  ["Celestial"] = { description = "While possessing the hunt heresy defence, you are blessed with a Celestial aura that strikes at denizens you do, dealing holy fire damage to them. This effect can only occur once every 5 seconds.", rarity = "legendary" },
  ["Ceylon's Resolve"] = { description = "Your Maya figurine is now effective on all critical hits.", rarity = "rare" },
  ["Child of Chaos"] = { description = "The Wayward Heir lends your attacks a 10% chance to deliver a random battlerage affliction to your target.", rarity = "rare" },
  ["Child of the Sky"] = { description = "Your atavian heritage allows you to fly without consuming, but still requiring, balance.", rarity = "common" },
  ["Cleave"] = { description = "Your attacks deal a small amount of splash damage to another random denizen in the location.", rarity = "rare", echo = "Your attacks deal a small amount of splash damage to another random denizen in the location." },
  ["Coarse Flesh"] = { description = "You are immune to the slickness affliction.", rarity = "rare" },
  ["Conductivity"] = { description = "When you take electric damage, your aqueous form will conduct the electricity to strike all denizens present.", rarity = "rare" },
  ["Conqueror"] = { description = "The unflinching will of Malevolence causes you to deal 15% more damage to enemies whose health percent is lower than yours.", rarity = "rare", maxEchoes = 3 },
  ["Convocation"] = { description = "You may now use brazier tattoos on non-boss denizens, but your brazier tattoo incurs a 1 minutes cooldown.", rarity = "rare" },
  ["Corrupted Blood"] = { description = "Your poison resistance is increased by 66% but you suffer permanent nausea.", rarity = "common" },
  ["Corrupted Breath"] = { description = "Your asphyxiation resistance is increased by 66% but you suffer permanent manaleech.", rarity = "common" },
  ["Corrupted Cold"] = { description = "Your cold resistance is increased by 66% but you suffer permanent indifference.", rarity = "common" },
  ["Corrupted Current"] = { description = "Your electric resistance is increased by 66% but you suffer permanent fulmination.", rarity = "common" },
  ["Corrupted Flesh"] = { description = "Your fire resistance is increased by 66% but you suffer permanent itching.", rarity = "common" },
  ["Corrupted Lineage"] = { description = "You may now select boons from any race, not solely those of your own race.", rarity = "rare" },
  ["Corrupted Mind"] = { description = "Your psychic resistance is increased by 66% but you suffer permanent guilt.", rarity = "common" },
  ["Crazy Horses"] = { description = "Commanding your steed to trample will deal massive blunt damage to all denizens present, but doing so will cause you to suffer a severe stun and lose 5% of your endurance.", rarity = "uncommon" },
  ["Creville's Legacy"] = { description = "You attack 20% faster but you have incurable dementia.", rarity = "common", echo = "You attack 25% faster but you have incurable dementia." },
  ["Crimson Scales"] = { description = "Gain 25% resistance to fire damage.", rarity = "common", echo = "Gain 50% resistance to fire damage." },
  ["Crusader"] = { description = "Empowered by your faith, your excision fervour defence grants you an additional 10% damage.", rarity = "common" },
  ["Crystal Blue Protection"] = { description = "Upon killing a denizen, you have a 10% chance of gaining the prismatic defence for 5 seconds.", rarity = "common" },
  ["Darkwalker"] = { description = "Defeating a denizen will render you hidden.", rarity = "common" },
  ["Death's Demise"] = { description = "Your maximum health is increased by 33%, but you can no longer benefit from the life-stealing effect of a death cape.", rarity = "common", maxEchoes = 3, echo = "Your health is increased to 166% of its normal maximum, but you can no longer benefit from the life-stealing effect of a death cape." }, -- S3: classleads 179 (2026-12-19), BASE; the game's own text (Season 3); +33% per echo (133, 166, 199, 232), 3 echoes (was 4; the old echoes read 155, 177)
  ["Deathmage"] = { description = "Your epitaph is permanently at the maximum speed.", rarity = "uncommon" },
  ["Deathstream"] = { description = "Your pervasion lifestream ability now deals poison damage to denizens instead of healing them." },
  ["Deathtempest"] = { description = "Your necromancy soulstorm ability deals additional cold damage when it profanes a denizen.", rarity = "rare" },
  ["Deliquesce"] = { description = "Commencing a new ripple will phase you out of reality for 20 seconds.", rarity = "rare" },
  ["Demagogue"] = { description = "You are immune to the disloyalty affliction.", rarity = "common" },
  ["Diagnostician"] = { description = "You are immune to the hypochondria affliction.", rarity = "uncommon" },
  ["Disciple of Celestia"] = { description = "Slaying a denizen shall restore 5% energy to your guardian angel's reserves.", rarity = "uncommon" },
  ["Disembowel"] = { description = "Your gut has a 50% chance to inflict your target with inhibit.", rarity = "uncommon" },
  ["Divine Thunder Cataclysm"] = { description = "Your Shindo thunderstorm ability now deals electric damage to all denizens in your location.", rarity = "rare" },
  ["Doom Inescapable"] = { description = "When you have sprouted tentacles, cowardly denizens will no longer be able to flee from your presence.", rarity = "common" },
  ["Dose of Prefarar"] = { description = "Your venoms have a 50% chance to afflict denizens with the sensitivity affliction.", rarity = "common", category = "Offence" },
  ["Dose of Slike"] = { description = "Your venoms have a 50% chance to afflict denizens with the inhibit affliction.", rarity = "common", category = "Offence" },
  ["Draconic Rampage"] = { description = "Your draconic trample ability now deals a large amount of cutting damage to all denizens in your location. This can only occur once every 40 seconds.", rarity = "uncommon" },
  ["Draconic Sweep"] = { description = "Your draconic tailsweep ability now deals a large amount of blunt damage to all denizens in your location. This can only occur once every 30 seconds.", rarity = "uncommon" },
  ["Dragonfire"] = { description = "Your draconic blast attack is imbued with a Red Dragon's breath, granting it a 33% chance to afflict your foe with inhibit.", rarity = "common" },
  ["Dragonsoul"] = { description = "Your dragon soul ignites, veiling you in draconic armour even when not a dragon.", rarity = "rare" },
  ["Dulkurio-ma"] = { description = "When you defeat a denizen, you have a 25% chance to immediately gain the favour of Matic Ridley, making your next attack guaranteed to be a high level critical hit.", rarity = "legendary" },
  ["Dulled Senses"] = { description = "Ignore the first instance of damage in a ripple that would deal more than 25% of your health.", rarity = "uncommon" },
  ["Dungeoneer"] = { description = "Your damage dealt is increased by 5% and your balance and equilibrium recover 5% faster.", rarity = "common" },
  ["Earthen Will"] = { description = "Gain 15% physical resistance, but lose 10% magical resistance.", rarity = "uncommon" },
  ["Earthquake"] = { description = "Your emulation upheaval ability deals significant blunt damage to all denizens in the location when it summons rubble.", rarity = "rare" },
  ["Echo of Nemuritoaure"] = { description = "You take 25% less physical damage, but falling below 35% health causes you to become transfixed and lose the benefit for 7 seconds. This can only occur once every 7 seconds.", rarity = "uncommon" },
  ["Echoing Hydra"] = { description = "When attuned to Arius, your attacks will trigger a terrible roar which strikes another random denizen in the location.", rarity = "legendary" },
  ["Elder Wisdom"] = { description = "The Jade Empress increases your intelligence by 1.", rarity = "common", echo = "The Jade Empress increases your intelligence by 2." },
  ["Elixir Addict"] = { description = "Your health and mana elixirs are 20% more effective but you gain no health or mana from moss or potash.", rarity = "uncommon", maxEchoes = 4 },
  ["Energetic"] = { description = "You are immune to lethargy and weariness.", rarity = "common" },
  ["Epidemic"] = { description = "When under the effects of death sickness, you deal 20% additional damage and your balance recovery is increased by 20%, but your ability to recover mana and health from elixirs is reduced by 30%", rarity = "rare" },
  ["Escape Artist"] = { description = "Non-boss denizens will no longer block your movements.", rarity = "uncommon" },
  ["Eternity"] = { description = "You deal 33% more damage when standing upon conjured sand or desert environments.", rarity = "uncommon", category = "Offence" },
  ["Evocation of Air"] = { description = "Your elementalism gust ability now deals cutting damage to all denizens in your location and afflicts them with sensitivity for 5 seconds. This can only occur once every 30 seconds.", rarity = "rare", category = "Offence" },
  ["Evocation of Earth"] = { description = "Your elementalism quake ability now deals blunt damage to all denizens in your location and stuns them for 3 seconds when cast. This can only occur once every 30 seconds.", rarity = "rare", category = "Offence" },
  ["Evocation of Fire"] = { description = "Your elementalism hellfumes ability now deals fire damage to all denizens in your location and afflicts them with inhibit for 5 seconds. This can only occur once every 30 seconds.", rarity = "rare", category = "Offence" },
  ["Evocation of Water"] = { description = "Your elementalism flood ability now deals cold damage to all denizens in your location and afflicts them with clumsiness for 5 seconds. This can only occur once every 30 seconds.", rarity = "rare", category = "Offence" },
  ["Expansive Mind"] = { description = "Each kill on a denizen grants you 2 additional maximum mana.", rarity = "rare", maxEchoes = 0 },
  ["Fae-Lapse"] = { description = "There is a 10% chance you give the denizen you are attacking amnesia. This may only occur every 5 seconds.", rarity = "legendary", maxEchoes = 4, echo = "There is a 15% chance you give the denizen you are attacking amnesia. This may only occur every 5 seconds." }, -- S3: classleads 179 (2026-12-19), BASE; the game's own text is pending; legendary; base 10%, +5% per echo to 25%; the game's row, 2026-12-21: "Maximum echoes: 4" (the announcement's "4 stacks")
  ["Falconer's Tactics"] = { description = "The cooldown for commanding your falcon to rake a denizen is reduced by 66%.", rarity = "common" },
  ["Falling Star"] = { description = "Your Saga of Ethian will now cause all non-boss denizens to flee in terror.", rarity = "common" },
  ["Feline Grace"] = { description = "Your rajamalan heritage grants you a permanent balancing defense.", rarity = "rare" },
  ["Feral Awakening"] = { description = "Your metamorphosis maul ability deals 100% additional damage. Unlocks four additional common boons that evolve your maul ability further.", rarity = "legendary", category = "Offence" },
  ["Flameheart"] = { description = "You are immune to the frozen affliction.", rarity = "uncommon" },
  ["Flashforward"] = { description = "You deal 20% bonus damage while you possess the chrono blur defence.", rarity = "common" },
  ["Flawless Sculpture"] = { description = "You are now permanently shaped to your maximum, and you recover balance 10% faster while an Earthlord.", rarity = "legendary", category = "Offence" },
  ["Flayer"] = { description = "When you garrote a denizen, you will strike out with your whip, dealing minor cutting damage to another denizen in your location.", rarity = "rare", category = "Offence" },
  ["Flow State"] = { description = "Your acrobatics defence now conveys a 10% chance to dodge denizen attacks outright.", rarity = "legendary" },
  ["Fluid Form"] = { description = "While maintaining your watery cohesion, you take 12% reduced damage and become immune to dehydration.", rarity = "uncommon" },
  ["Font of Life"] = { description = "The Earthmother empowers your tree tattoo to now cure two afflictions.", rarity = "rare" },
  -- SECOND-HAND WORDING (v4.7.287), EXISTENCE CONFIRMED (v4.7.288). The 2026-09-01 announcement
  -- names all three as new neutral boons, so the second-hand call was right about WHAT exists --
  -- but it says nothing about their TEXT, so these numbers are still a community window's
  -- hand-maintained amount table and not an offer screen we captured. Replace on first sighting.
  -- The four SIBLING masteries the same announcement names and we have not read (Physical, Cold,
  -- Electric, Psychic) are seeded BELOW with no description at all: extrapolating "15% damage / 10%
  -- resistance" from these rows is exactly the inventing this catalogue exists to avoid.
  ["Fire Mastery"] = { description = "Your fire damage is increased by 15% and you gain 15% fire resistance.", rarity = "common" }, -- S3: classleads 179 (2026-12-19), BASE; the game's own text (Season 3); mastery resistance 15% (was 10%)
  ["Furious Maul"] = { description = "Your metamorphosis maul ability costs 20% less balance.", rarity = "common", category = "Offence" },
  ["Garash's Grief"] = { description = "Your sculpting demolition ability will cause blunt damage to all denizens in the location.", rarity = "rare", category = "Offence" },
  ["Giantkin"] = { description = "Your trollish heritage lends your attacks a 5% chance to stun the opponent, but your mana is permanently reduced by 50%.", rarity = "common", category = "Utility" },
  ["Goat Legs"] = { description = "Your goat legs grant you immunity to being hamstrung.", rarity = "uncommon", category = "Utility" },
  ["Greater Air"] = { description = "You gain 4 bonus constitution and intelligence while in Air Elemental Form. Unlocks the common boon 'Western Wind' which increases your damage.", rarity = "legendary", category = "Defence" },
  ["Gruul's Resilience"] = { description = "You take 30% reduced damage while below 30% health.", rarity = "uncommon", category = "Defence" },
  ["Heavy Carapace"] = { description = "Your horkval carapace grants an additional 25% physical resistance.", rarity = "common", category = "Defence" },
  ["Hydra's Fury"] = { description = "While in hydra morph, you gain 4 bonus strength.", rarity = "uncommon", category = "Offence" },
  ["Insect Swarm"] = { description = "The cooldown for commanding a swarm to devour a denizen is reduced by 50%.", rarity = "common", category = "Offence" },
  ["Landslide"] = { description = "Your sculpting avalanche ability does 25% additional damage when striking denizens.", rarity = "uncommon", category = "Offence" },
  ["Lord of Flies"] = { description = "Chaining logographs together when attacking denizens now grants you exposure, removing the equilibrium cost of your next swarm sting ability but reducing its damage by 50%.", rarity = "legendary", category = "Offence" },
  ["Molten Eruption"] = { description = "Your sculpting eruption ability deals a minor amount of fire damage to all denizens in your location.", rarity = "common", category = "Offence" },
  ["Momentum"] = { description = "Your damage is increased 5% for each battlerage affliction on an enemy.", rarity = "rare", category = "Offence" },
  ["Passionate"] = { description = "You are immune to the indifference affliction.", rarity = "legendary", category = "Utility" },
  ["Philosopher's Focus"] = { description = "Your physiology wrack ability can now be used against denizens while off-equilibrium immediately following a symbology ability.", rarity = "legendary", category = "Offence" },
  ["Rivers of Blood"] = { description = "When using Crux Let upon yourself, you will deal significant damage to all denizens present, but you will also bleed for 3% of your health.", rarity = "rare", category = "Offence" },
  ["Rockform"] = { description = "Your strata defence now provides an additional 10% mitigation against all damage.", rarity = "common", category = "Defence" },
  ["Scaleflesh"] = { description = "Your xorani scales render you immune to the blistered affliction.", rarity = "common", category = "Utility" },
  ["Spirit and Soul"] = { description = "Your kai burst ability no longer has a cooldown.", rarity = "rare", category = "Utility" },
  ["Stoneform"] = { description = "Gain 10% cutting resistance and the stonefist defence, but you lose 5% blunt resistance", rarity = "common", category = "Defence" },
  ["Symbol of the Moon"] = { description = "While bolstered by the alchemy mercury defence, your mana elixirs are 10% more effective.", rarity = "common", category = "Defence" },
  ["Symbol of the Sun"] = { description = "While bolstered by the alchemy sulphur defence, your health elixirs are 10% more effective.", rarity = "common", category = "Defence" },
  ["Third Skin"] = { description = "While your second skin is active, a third layer of protection will lend you an additional 12% resistance to all damage.", rarity = "common", category = "Defence" },
  ["Vengeance of Starhome"] = { description = "Your xorani heritage causes your fire breath to deal 1000% more damage and cost 33% reduced balance.", rarity = "rare", category = "Offence" },
  ["Venom Mastery"] = { description = "Your poison damage is increased by 15% and you gain 15% poison resistance.", rarity = "common" }, -- S3: classleads 179 (2026-12-19), BASE; the game's own text (Season 3); mastery resistance 15% (was 10%)
  ["Asphyxiation Mastery"] = { description = "Your asphyxiation damage is increased by 15% and you gain 15% asphyxiation resistance.", rarity = "common" }, -- S3: classleads 179 (2026-12-19), BASE; the game's own text (Season 3); mastery resistance 15% (was 10%)
  -- READ IN THE GAME (the maintainer's paste of its boon text, 2026-12-04, kb/raw/live/2026-12-04_boon-library_arcane-mastery.txt;
  -- the screen showed "Utility common combo"). No "dealt", and "magic", not "arcane": 011 `_dmgBoostFrom` reads both.
  ["Arcane Mastery"] = { description = "Your magic damage is increased by 15% and you gain 15% magic resistance.", rarity = "common", category = "Utility" }, -- S3: classleads 179 (2026-12-19), BASE; the game's own text is pending; mastery resistance 15% (was 10%)
  ["Forgeweaver"] = { description = "You may wear any armour regardless of class, but you lose 10% magic resistance.", rarity = "rare", category = "Defence" },
  ["Frostbite"] = { description = "Your draconic blast attack is imbued with a Blue Dragon's breath, granting it a 33% chance to afflict your foe with aeon.", rarity = "common" },
  ["Fulcrum's Legacy"] = { description = "Your equilibrium recovers 20% faster.", rarity = "legendary", echo = "Your equilibrium recovers 25% faster." },
  ["Full Mettle Alchemist"] = { description = "While attuned to Aspar, critical strikes will restore 2% health and 2% mana.", rarity = "rare" },
  ["Furious Speed"] = { description = "The fury of the Skylord infuses you for 60 seconds at the start of each new ripple, granting you 30% increased damage, 5 additional celerity, and 20% resistance to all damage.", rarity = "legendary", echo = "The fury of the Skylord infuses you for 60 seconds at the start of each new ripple, granting you 60% increased damage, 5 additional celerity, and 20% resistance to all damage." },
  ["Fury of Ages"] = { description = "You can now use your fury ability for 45 minutes out of every hour, and it grants an additional 4 strength and 20% faster balance recovery, but endurance costs are quadrupled under its effect.", rarity = "legendary" },
  ["Gift of the Child Sorceress"] = { description = "Your deepfreeze spell can now be used against denizens and deals cold damage to all denizens in the location.", rarity = "uncommon", category = "Offence" },
  ["Glacial Tide"] = { description = "Your pervasion saturation ability now conjures a freezing rush of water, dealing cold damage to all denizens around you.", rarity = "rare" },
  ["Good Jera"] = { description = "Jera increases your strength and constitution by an additional 1.", rarity = "common" },
  ["Grace"] = { description = "Your Tsol'aa heritage grants immunity to entanglement and webbing.", rarity = "rare" },
  ["Gravedigger"] = { description = "Your death cape can now build up to +100% maximum health, twice its usual limit. You no longer lose this bonus on death.", rarity = "legendary" }, -- S3: classleads 179 (2026-12-19), BASE; the game's own text is pending; the full cape caps at 100% (was 200%) and a death no longer empties it (it still fades after a time without a kill); the second half is not in this text
  ["Hammer and Anvil"] = { description = "The Smith's raw strength allows your attacks to bypass denizen shields.", rarity = "rare" },
  ["Hammer and Nail"] = { description = "While a sowulu rune is present, your attacks will cause damage to another random denizen in the location.", rarity = "rare" },
  ["Hardened"] = { description = "You are immune to the sensitivity affliction.", rarity = "legendary" },
  ["Haskor's Bravado"] = { description = "Your attacks have a 5% chance to afflict the target with recklessness. This may only occur every 5 seconds.", rarity = "common", echo = "Your attacks have a 10% chance to afflict the target with recklessness. This may only occur every 5 seconds." },
  ["Hawk Eyes"] = { description = "The God of War increases your chance to critically strike by 1%.", rarity = "rare", maxEchoes = 3, echo = "The God of War increases your chance to critically strike by 2%." }, -- S3: classleads 179 (2026-12-19), BASE; the game's own text is pending; rare (was uncommon); 3 = the game's own number, 2026-12-20 ("its maximum echoes (5 -> 3)")
  -- CORRECTED 2026-08-12 from a live offer screen: the seed said 50%, the game says 25%. The
  -- capture is authoritative and the seed was presumably taken before a rebalance. Flagged rather
  -- than silently overwritten because it means other seeded NUMBERS may have drifted too -- the
  -- descriptions are what the offer-screen annotations reason over.
  ["Herald of Infirmity"] = { description = "Your aeonics degenerate and deteriorate abilities deal 25% bonus damage against denizens.", rarity = "uncommon", echo = "Your aeonics degenerate and deteriorate abilities deal 50% bonus damage against denizens." },
  ["Heroic Strength"] = { description = "The Patron of Heroes increases your strength by 1.", rarity = "common", echo = "The Patron of Heroes increases your strength by 2." },
  ["Hexweaver"] = { description = "You no longer lose swiftcurse charges, and your curses consume no willpower.", rarity = "rare" },
  ["Hidden Gem"] = { description = "You deal 1% bonus damage.", rarity = "common", echo = "You deal 10% bonus damage." },
  -- User-pasted 2026-10-16 (first-hand). The panel scales it by max mana, whole thousands (v4.7.427).
  ["Mana Powered"] = { description = "You gain 4% bonus damage for every 1000 maximum mana you have.", category = "Offence", rarity = "legendary" },
  ["Hoarder"] = { description = "All scaling gear effects are magnified by 15%.", rarity = "uncommon", echo = "All scaling gear effects are magnified by 30%." },
  ["Homebound"] = { description = "Returning to your raido cures you of all afflictions and restores you to 200% of your maximum health. Not effective in the same location. This effect can only occur once per ripple.", rarity = "uncommon" },
  ["Horror's Embrace"] = { description = "Flailing your tentacles deals damage to all denizens in your location and afflicts them with weakness. This effect has a 30 seconds cooldown before it can trigger again.", rarity = "uncommon" },
  ["Hot Springs"] = { description = "Casting bloodboil heals you for 25% of your maximum health and restore 5% of your willpower. This effect has a 30 seconds cooldown before it can trigger again.", rarity = "common", category = "Defence" },
  ["Hyperfixate"] = { description = "You are immune to the confusion affliction.", rarity = "common" },
  ["Icosse's Favour"] = { description = "Begin each ripple with 8 reflections.", rarity = "uncommon" },
  ["Impetuous"] = { description = "For 60 seconds after commencing a new ripple, the Sea God will grant you 25% reduced balance and equilibrium recovery, 25% increased healing from elixirs, and 5 additional celerity.", rarity = "legendary" },
  ["Implacable"] = { description = "You are immune to the effects of fear.", rarity = "common" },
  ["Indiscriminate"] = { description = "Your Arc is now effective against denizens.", rarity = "rare" },
  ["Indomitable"] = { description = "Gain 1 points of constitution.", rarity = "common", echo = "Gain 2 points of constitution." },
  ["Inevitable End"] = { description = "The Lord of Oblivion extends to you the ability to critically strike against otherwise immune denizens, but only at the lowest level.", rarity = "rare", maxEchoes = 0 }, -- S3: back since classleads 179; the game's text, OURS 2026-12-22
  ["Inhibitor"] = { description = "Your attacks have a 5% chance to inhibit a denizen's healing. This may only occur every 5 seconds.", rarity = "uncommon", maxEchoes = 5 }, -- S3: new; the game's text, OURS 2026-12-23
  ["Inflammable"] = { description = "You are immune to burning, but suffer permanent shivering.", rarity = "rare" },
  ["Inner Spiritfire Detonation"] = { description = "Your Shindo annihilation ability now deals fire damage to all denizens in your location.", rarity = "rare" },
  ["Iron Throat"] = { description = "Gain 25% resistance to asphyxiation damage.", rarity = "common", echo = "Gain 50% resistance to asphyxiation damage." },
  ["Patience of Mind"] = { description = "While you are above either 90% of your health or 90% of your mana, you deal 25% bonus psychic and asphyxiation damage and gain 20% resistance to psychic damage.", rarity = "uncommon" },
  ["Spiritguard"] = { description = "While you are in the kai trance, you gain 10% resistance to all damage.", rarity = "common" },
  ["Kinslayer"] = { description = "Your human heritage grants 10% more damage against other human races.", rarity = "common" },
  ["Knight's Resolve"] = { description = "While attuned to Garon, all damage you take will be reduced by an additional 10%.", rarity = "common" },
  ["Krenindalan Storm"] = { description = "Each tick of your breathstorm ability deals unblockable damage to all denizens in your location, so long as you remain within the same room.", rarity = "legendary" },
  ["Lady Luck's Legacy"] = { description = "The memory of Luckbinder grants you 3% increased critical strike chance.", rarity = "legendary", maxEchoes = 0 }, -- S3: classleads 179 (2026-12-19), BASE; the game's own text is pending; legendary (was rare); no echo (was 5% on the echo)
  ["Last Light"] = { description = "Your recital of Light shall now heal two afflictions from you, even when alone.", rarity = "uncommon" },
  ["Laurel and Stave"] = { description = "Your woeful recitation of Seleucar now lasts permanently and you deal 10% additional damage while affected.", rarity = "rare" },
  ["Legacy"] = { description = "Your attacks have a 10% chance to invoke the dazzling charisma of the Great Bard, stunning all denizens in the location for 2 seconds. This can only occur once every 5 seconds.", rarity = "legendary", maxEchoes = 4, echo = "Your attacks have a 15% chance to invoke the dazzling charisma of the Great Bard, stunning all denizens in the location for 2 seconds. This can only occur once every 5 seconds." }, -- S3: classleads 179 (2026-12-19), BASE; the game's own text is pending; legendary; base 10%, +5% per echo to 25%; 4 = the announcement's "4 stacks", as the game counts Fae-Lapse and Hawk Eyes; its own row is not seen
  -- Season 3 (classleads 179 #30 to #32), contemplated in our wades of 2026-12-19 to 22. What we really got from the two of health: 014 MAX_HEALTH.
  ["Health Reserves"] = { description = "Your maximum health is increased by 10%.", category = "Defence", rarity = "rare", maxEchoes = 10 },
  ["Mana Reserves"] = { description = "Your maximum mana is increased by 10%.", category = "Defence", rarity = "rare", maxEchoes = 10 },
  ["Legacy of Estach"] = { description = "Your maximum health is increased by 20%", category = "Defence", rarity = "legendary" },
  ["Legacy of Giacinto"] = { description = "You are always under the effects of an Alchemist petrifying compound, transforming your body to iron that resists an additional 5% damage.", rarity = "uncommon" },
  -- The shrine to Lupus (Season 3; kb/raw/live/2026-12-19_lupus_shrine_lycanthropy.txt). The preview says legendary, the BOONS list "divine".
  ["Claws of Lycanthropy"] = { description = "You can now CLAW denizens for a significant amount of cutting damage. Each use speeds up your other lycanthropy abilities for 10 seconds, stacking up to five times.", rarity = "legendary", shrineBoon = true, category = "Offence" },
  ["Fury of Lycanthropy"] = { description = "You can now FRENZY to strike out at all denizens in your location with lycanthropic fury, dealing multiple instances of cutting damage. You can only frenzy every 30 seconds.", rarity = "legendary", shrineBoon = true, category = "Offence" },
  ["Fangs of Lycanthropy"] = { description = "You can now DEVOUR denizens to deal a large amount of cutting damage. If this reduces a denizens health below 10%, you will slay them outright and restore 10% of your health, willpower, and endurance.", rarity = "legendary", shrineBoon = true, category = "Offence" },
  ["Legacy of the Scrula"] = { description = "Parrying a limb will now parry all limbs at once.", rarity = "rare" },
  ["Legacy of the Vigil"] = { description = "Reciting the woeful tale of Tiamenjiara will cause damage to all denizens in your location, chosen randomly from cold, fire, electric, and blunt types. This effect carries a cooldown of 20 seconds.", rarity = "rare" },
  ["Legacy of the Warrior-Poet"] = { description = "You may now hamstring non-boss denizens to reduce their movement speed in chasing or wandering.", rarity = "uncommon" },
  ["Legend of Man and Blade"] = { description = "You can now enter the demon stance of Lucaine Pyramides via the DEMON command, granting you more damage than Arash, the resistances of Mir, the speed of Thyr, and the shin bonuses of Sanya all at once.", rarity = "legendary" },
  ["Legion"] = { description = "The word of power Tooros now also lays waste to denizens.", rarity = "uncommon" },
  ["Lifeseeker"] = { description = "Your guardian angel will now inform you of denizens in the current ripple when you request the seeking of presences.", rarity = "common" },
  ["Lighter Than Air"] = { description = "Your tempest defence further reduces damage taken by 10%.", rarity = "common" },
  ["Lily Pad"] = { description = "Your grook heritage causes you to always be blessed by a frogskin bubble.", rarity = "common" },
  ["Lion's Wisdom"] = { description = "You generate twice as much shin when striking your foes, and you restore 3% of your willpower when slaying a denizen.", rarity = "uncommon" },
  ["Liquidinous"] = { description = "Your balance recovers 15% faster when in a watery location.", rarity = "common" },
  ["Lithe"] = { description = "You are immune to the paralysis affliction.", rarity = "legendary" },
  ["Loquacious"] = { description = "You are immune to the stuttering affliction.", rarity = "common" },
  ["Lucid Mind"] = { description = "You are immune to the dementia affliction.", rarity = "rare" },
  ["Lycanthan Frenzy"] = { description = "Your hound deals an additional 400% damage when mauling denizens.", rarity = "uncommon" },
  ["Maklak's Promise"] = { description = "Non-boss denizens can now be impeded by icewalls.", rarity = "rare" },
  -- Psion (user-pasted, 2026-09-25). No rarity given in the listing they came from, and the
  -- seed tolerates that -- the description is what the advisor and the contemplate screen read.
  ["Bloodletter's Fury"] = { description = "Your emulation rupture ability is now effective against denizens. While you possess the rupturesight defence, your weaving attacks against denizens will now deal unblockable damage and 50% increased base damage, and you will recover balance 20% faster.", rarity = "legendary" },
  ["Razor Clarity"] = { description = "You deal 50% bonus damage and have 2% bonus critical chance while benefitting from the emulation clarity defence." },
  ["Mindbreak"] = { description = "Your psionics shatter ability deals 500% increased damage.", rarity = "common" },
  ["Psiwave"] = { description = "Your psionics radiate ability now deals magic damage to all denizens in your location.", rarity = "uncommon" },
  ["Maliceborn"] = { description = "Slaying a denizen will now restore 5% of your life essence.", rarity = "common" },
  ["Master of Four"] = { description = "Casting simultaneity deals four elemental bursts of damage to all denizens in your location as fire, cold, electric, and blunt damage. There is a 30 seconds cooldown before this effect can occur again.", rarity = "legendary", category = "Offence" },
  ["Master of Harmony"] = { description = "When you defeat a denizen, you will gain a bubble of serenity for 5 seconds. This can only occur once every 10 seconds.", rarity = "legendary" },
  ["Matter Over Mind"] = { description = "Gain 15% increased damage but you are plagued with uncurable stupidity.", rarity = "uncommon" },
  ["Meathead"] = { description = "Your strength is increased by 5, but you suffer permanent confusion.", rarity = "common" },
  ["Midnight Snow's Icy Heart"] = { description = "Your Shindo blizzard ability now deals cold damage to all denizens in your location.", rarity = "rare" },
  ["Might of Minia"] = { description = "Your attacks have a 5% chance to afflict the target with weakness. This may only occur every 5 seconds.", rarity = "uncommon", echo = "Your attacks have a 10% chance to afflict the target with weakness. This may only occur every 5 seconds." },
  ["Might of Sycaerunax"] = { description = "Your draconic blast ability does 25% more damage, and your breath weapon persists and will not need to be resummoned upon use. Unlocks additional common boons that empower your blast further.", rarity = "rare", echo = "Your draconic blast ability does 50% more damage, and your breath weapon persists and will not need to be resummoned upon use. Unlocks additional common boons that empower your blast further." },
  ["Mind Palace"] = { description = "While protected by a curseward, you are immune to mental afflictions.", rarity = "rare" },
  ["Miracle"] = { description = "Your class-related active curing ability now cures an additional affliction.", rarity = "uncommon" },
  ["Model Child"] = { description = "Your dwarven heritage renders you immune to mental afflictions but at the expense of all your intelligence.", rarity = "uncommon" },
  ["Morudai"] = { description = "Returning to your fulcrum cures you of all afflictions and restores you to 200% of your maximum health. Not effective in the same location. This effect can only occur once per ripple.", rarity = "uncommon" },
  ["Mutated Jaws"] = { description = "The cooldown for commanding your hound to maul a denizen is reduced by 66%.", rarity = "common" },
  ["Name That Tune"] = { description = "Your tune defence now provides an additional 20% damage resistance.", rarity = "uncommon" },
  ["Negotiator"] = { description = "Every fifth boon you select will grant you Prospero's Fortune, allowing you to choose a second one.", rarity = "legendary" }, -- the game's own text, 2026-12-23 (kb/raw/live/2026-12-23_negotiator.txt). The 5 rerolls of an older classlead are gone, and since classleads 179 (2026-12-19) it does not open Renegotiate in every offering
  ["Nightwalker"] = { description = "You are immune to the darkshade affliction.", rarity = "common" },
  ["Oakskin"] = { description = "Barkskin now grants an additional 10% resistance to all damage types.", rarity = "common" },
  ["Offspring's Error"] = { description = "Your grook heritage grants 3 intelligence but a 10% weakness to psychic damage.", rarity = "uncommon" },
  ["Old as Humanity"] = { description = "Your maximum age is increased by 400%.", rarity = "rare" },
  ["One Step Ahead"] = { description = "Your muscles are almost as strong as Alynzar's, and you will automatically shrug off entanglement and ropes that would bind you.", rarity = "rare" },
  ["Onyx Scales"] = { description = "Gain 15% resistance to all damage.", rarity = "rare" },
  ["Oracle"] = { description = "The Moon grants you the gift of foresight: attacks against you have a 3% chance to fully miss.", rarity = "rare" },
  ["Organ Piercer"] = { description = "Your draconic rend ability now has a 3% chance to strike your target's vitals, dealing a large amount of unblockable damage.", rarity = "uncommon" },
  ["Ormyrr Claws"] = { description = "You deal 10% bonus damage on the ground but can no longer fly.", rarity = "uncommon", echo = "You deal 20% bonus damage on the ground but can no longer fly." },
  ["Outlaw"] = { description = "You are immune to the justice and guilt afflictions.", rarity = "uncommon" },
  ["Oxygenated"] = { description = "You are immune to the asthma affliction.", rarity = "rare" },
  ["Paean"] = { description = "Defeating a denizen has a 10% chance of granting you the battlesong effect for 25 seconds.", rarity = "uncommon" },
  ["Pain Procrastinator"] = { description = "When you take damage, you will instead receive a grievous wound.", rarity = "legendary" }, -- S3: classleads 179 (2026-12-19), BASE; the game's own text is pending; REMOVED in Season 3 (see M.BOON_REMOVED_S3)
  ["Panoply"] = { description = "The damage dealt by your weaving flurry ability scales directly to the number of strikes landed, randomly dealing 60% to 200% of its damage with each attack.", rarity = "rare" },
  ["Pavonian"] = { description = "Your physiology wrack ability now does unblockable damage and deals 25% more damage.", rarity = "uncommon" },
  ["Phalangite"] = { description = "Your horkvali heritage allows you to leap without using balance, but leaping costs 5% of your endurance.", rarity = "common" },
  ["Pinpoint"] = { description = "Your attacks ignore 10% of a denizen's resistances.", rarity = "uncommon", echo = "Your attacks ignore 20% of a denizen's resistances." },
  ["Plaguewalker"] = { description = "Your mhun heritage renders you immune to the effects of nausea.", rarity = "uncommon" },
  ["Plasmatic"] = { description = "You are immune to the haemophilia affliction.", rarity = "uncommon" },
  ["Poindexter"] = { description = "Your intelligence is increased by 5, but you suffer permanent dizziness.", rarity = "rare" },
  ["Pragmatic"] = { description = "You are immune to the recklessness affliction.", rarity = "legendary" },
  ["Predator"] = { description = "Cowardly denizens will no longer be able to flee from you.", rarity = "uncommon" },
  ["Preyseeker"] = { description = "Your Baalzadeen will now reveal the locations of denizens in your current ripple to you when you command it to seek out nearby presences.", rarity = "common" },
  ["Primordial Will"] = { description = "You are immune to your Elemental form's associated damage type (Fire Lords: fire, Water Lords: cold, Air Lords:asphyxiation, Earth Lords: blunt), but take 30% increased damage from the other forms' damage types.", rarity = "rare" },
  ["Prodigy"] = { description = "While wading, all of your skills are permanently transcendent.", rarity = "common" },
  ["Prophet of Creation"] = { description = "Your foresight ability now works against denizens and causes the next attack against you to miss.", rarity = "legendary" },
  ["Providence"] = { description = "Your strength, dexterity, constitution, and intelligence are each increased by 4.", rarity = "legendary" },
  ["Psiblast"] = { description = "Your draconic blast attack is imbued with a Gold Dragon's breath, granting it a 33% chance to afflict your foe with clumsiness.", rarity = "common" },
  ["Pure Mana"] = { description = "Your staffcasts cost 5% of your mana on use, dealing bonus damage equal to the amount drained.", rarity = "legendary", category = "Offence" },
  ["Purifying Salt"] = { description = "Your alchemy salt ability deals magic damage to all denizens in your location.", rarity = "rare" },
  ["Pustules"] = { description = "Your swarm sting ability now has a 50% chance to deal additional poison damage to all denizens in your location.", rarity = "uncommon" },
  ["Pyrrhic Victory"] = { description = "Your attacks against non-boss enemies always critically strike but you are now susceptible to being critically struck by denizens.", rarity = "rare" },
  ["Rage-Fuelled"] = { description = "When slaying a denizen, your next battlerage attack will cost no resource.", rarity = "rare" },
  ["Rat Catcher"] = { description = "Extispicy is now permanent and grants an additional 2% critical strike chance.", rarity = "uncommon" },
  ["Razor Clarity"] = { description = "You deal 50% bonus damage and have 2% bonus critical chance while benefitting from the emulation clarity defence.", rarity = "uncommon" },
  ["Razor Leaf"] = { description = "When touching your tree tattoo, razor-sharp leaves will descend upon the locale, dealing damage to all denizens present.", rarity = "uncommon" },
  ["Reckless Rage"] = { description = "Deal 10% more damage but you can no longer benefit from shields, prismatic barriers, or blood barriers.", rarity = "uncommon", echo = "Deal 15% more damage but you can no longer benefit from shields, prismatic barriers, or blood barriers." },
  ["Resilience of Lessers"] = { description = "While you are in lesserform (not a Dragon or Elemental Lord) gain an additional 20% resistance to all damage.", rarity = "common" },
  ["Resourceful"] = { description = "Your endurance and willpower costs are reduced by 10% and defeating a denizen restores 10% of your class resources.", rarity = "uncommon", echo = "Your endurance and willpower costs are reduced by 20% and defeating a denizen restores 20% of your class resources." },
  ["Restoral"] = { description = "You can no longer wake instantly, but when you are put to sleep, the Lady of Dreams will restore you to full health.", rarity = "rare" },
  ["Restoration"] = { description = "Restore your resources instead.", rarity = "common" },
  ["Revel in Slaughter"] = { description = "When you slay a denizen, a random affliction will be cured.", rarity = "common" },
  ["Righteous Brand"] = { description = "Your devotion penitence ability deals additional fire damage when it condemns a denizen.", rarity = "rare" },
  ["Robust Restoration"] = { description = "Your survival restoration ability restores 15% of your health and cures you of a random affliction.", rarity = "common" },
  ["Roll Hide"] = { description = "Tumbling out of a room will cause you to lose all pursuing denizens.", rarity = "rare", category = "Defence" },
  ["Rose of Pain"] = { description = "Your intelligence is increased by 3, and your equilibrium recovers 15% faster, but you suffer from permanent hallucinations, and your fire resistance is reduced by 20%.", rarity = "legendary" },
  ["Rust"] = { description = "Educe Iron now deals fire damage and afflicts your foe with sensitivity.", rarity = "rare" },
  ["Sapwise"] = { description = "Your Tsol'aa heritage grants you immunity to the voyria affliction and 10% bonus poison resistance.", rarity = "common" },
  ["Savant"] = { description = "Focusing your mind has no cooldown but costs 10% of your maximum mana.", rarity = "uncommon" },
  ["Scar of Creation"] = { description = "Your scream ability has a 20% chance to afflict the target with sensitivity.", rarity = "common" },
  ["Scout's Honour"] = { description = "Activating hypersight while in a ripple hub will reveal all denizens in the current ripple to you.", rarity = "common" },
  ["Second Wind"] = { description = "Gain 1 extra life when selecting this boon, up to the maximum.", rarity = "rare" }, -- S3: classleads 179 (2026-12-19), BASE; the game's own text is pending; the game no longer offers it with 3 or more lives
  ["Self-Preservation"] = { description = "You are immune to the masochism affliction.", rarity = "common" },
  ["Senseless Flurry"] = { description = "Your balance recovers 30% faster while you have the numbness defence.", rarity = "uncommon" },
  ["Serendipity"] = { description = "Your fayad heritage reduces mana costs by 25%.", rarity = "uncommon" },
  ["Serpent's Grace"] = { description = "Your weaving defence now conveys a 10% chance to dodge denizen attacks outright.", rarity = "legendary" },
  ["Serpentine"] = { description = "Gain 1 additional dexterity.", rarity = "common" },
  ["Shadow Tempo"] = { description = "Increase the bonus damage when striking denizens from the back position with bladedance attacks to 100%.", rarity = "rare" },
  ["Sharp Mind"] = { description = "Critical strikes restore 5% of your mana.", rarity = "common", echo = "Critical strikes restore 10% of your mana." },
  ["Shattered Glass"] = { description = "Defeating a denizen surrounds you in a magical shield for three seconds.", rarity = "uncommon" },
  ["Shimite's Blessing"] = { description = "While you have mutated tentacles, your attacks will cause them to strike at another denizen in the location, dealing blunt damage.", rarity = "rare" },
  ["Shin Enhanced"] = { description = "While in the Shin trance you gain an additional 10% resistance to fire, cold, electric, and magic damage.", rarity = "common" },
  ["Silvestri's Grace"] = { description = "You gain 25% more damage but you lose 1 constitution.", rarity = "uncommon" },
  ["Singed Flesh"] = { description = "Your attacks have a 5% chance to afflict the target with sensitivity. This may only occur every 5 seconds.", rarity = "rare", echo = "Your attacks have a 10% chance to afflict the target with sensitivity. This may only occur every 5 seconds." },
  ["Single Minded Focus"] = { description = "Gain 4% critical strike chance but you can no longer squint, glance, or observe.", rarity = "rare" }, -- S3: classleads 179 (2026-12-19), BASE; the game's own text is pending; rare (was uncommon), 4% (was 5%); the post spells it "Singled Minded Focus": capture the name
  ["Sinuosity"] = { description = "Your scales reduce physical damage by an additional 15%, but your ability to resist cold is reduced by 10%.", rarity = "uncommon" },
  ["Siren's Song"] = { description = "Your attacks have a 5% chance to charm the target. This may only occur every 5 seconds.", rarity = "rare", echo = "Your attacks have a 10% chance to charm the target. This may only occur every 5 seconds." }, -- S3: classleads 179 (2026-12-19), BASE; the game's own text is pending; rare (was uncommon)
  ["Sleuth"] = { description = "Your fullsense ability will reveal all denizens in your ripple.", rarity = "uncommon" },
  ["Snowflake"] = { description = "Your constitution is increased by 5, but you suffer permanent sensitivity.", rarity = "uncommon" },
  ["Social Anxiety"] = { description = "You are immune to shyness and loneliness.", rarity = "common" },
  ["Sohtanate's Suffering"] = { description = "Focusing your mind cures two mental afflictions, but all stupidity you labour under shall be muddled further.", rarity = "uncommon" },
  ["Songstep"] = { description = "Your dances gain additional bonuses. Hawkstep: Gain 25% resistance to damage. Wavedance: Ignore 75% of a denizen's resistance. Harrying: Deal 50% bonus damage.", rarity = "legendary" },
  ["Sow"] = { description = "Hatred's shadow empowers your scythe and arm, causing you to strike 1 additional times with reap and cull.", rarity = "legendary" },
  ["Spark Extant"] = { description = "Your incantation now hits all enemy denizens in the location and costs 33% less willpower.", rarity = "rare" },
  ["Star of Winter"] = { description = "Upon claiming this boon, a memory of Lifegiver will grant you 3 additional lives, even beyond your usual maximum.", rarity = "legendary" }, -- S3: classleads 179 (2026-12-19), BASE; the game's own text (Season 3); +3 lives once, on the claim, past the life cap; the old text was one life at each new ripple, up to the maximum
  ["Starving"] = { description = "You are immune to the anorexia affliction.", rarity = "rare" },
  ["Statuesque"] = { description = "You are immune to the epilepsy affliction.", rarity = "rare" },
  ["Stone Stomach"] = { description = "Your tash'la heritage increases the effects of potash (not moss) by 200% and potash has a 50% reduced cooldown, but you can no longer drink health or mana.", rarity = "uncommon" },
  ["Storm Anvil"] = { description = "Your skyhammer ability is now instant and deals a large amount of electric damage to all denizens in the location.", rarity = "rare" },
  ["Stormcleaver"] = { description = "Your bisect attack now executes denizens with less than 20% of their maximum health.", rarity = "legendary" },
  ["Stormkeeper"] = { description = "Your duress buffet ability now causes a bolt of lightning to strike a second nearby enemy.", rarity = "rare" },
  ["Stout"] = { description = "Your dwarven heritage grants you an additional 10% magic, fire, cold, and poison resistance.", rarity = "common" },
  ["Strength of Lessers"] = { description = "While you are in lesserform (not a Dragon or Elemental Lord) your constitution is increased by 5.", rarity = "common" },
  ["Strength of the Megalith"] = { description = "Your megalith tattoo will now additionally reduce endurance costs by 15%.", rarity = "uncommon" },
  ["Sun Sacrifice"] = { description = "Slaying a denizen shall restore 5% of your personal sunlight.", rarity = "common" },
  ["Sure-Footed"] = { description = "You are immune to the dizziness affliction.", rarity = "uncommon" },
  ["Sword of Creation"] = { description = "Your Dawnhand defence is now permanent and will always function as if it is dawn.", rarity = "common" },
  ["Tainted Grail"] = { description = "Healing elixirs heal for 10% more but any stupidity you labour under will be muddled further.", rarity = "uncommon" },
  ["Talons of Gold"] = { description = "Your eagle deals an additional 400% damage when raking denizens.", rarity = "uncommon" },
  ["Talons of Steel"] = { description = "Your falcon deals an additional 400% damage when raking denizens.", rarity = "uncommon" },
  ["Tantrum"] = { description = "Your first battlerage ability per ripple costs no rage.", rarity = "common" },
  ["Temporal Anomaly"] = { description = "The Genesis infuses your attacks with time-slowing magic, granting them a 5% chance to afflict the target with aeon. This may only occur once every 5 seconds.", rarity = "uncommon", echo = "The Genesis infuses your attacks with time-slowing magic, granting them a 10% chance to afflict the target with aeon. This may only occur once every 5 seconds." },
  ["Terror of the Skies"] = { description = "Your draconic heritage will prevent non-boss denizens from tracking or chasing you.", rarity = "rare" },
  ["The Frozen North"] = { description = "Manifesting effervescence will bring about a storm of icy vapour to assault your enemies.", rarity = "uncommon" },
  ["The Human Spirit"] = { description = "Critical strikes restore 2% of your health.", rarity = "uncommon" },
  ["The Justice That Is"] = { description = "Your confront ability has a 20% chance to afflict the target with sensitivity.", rarity = "common" },
  ["Thirst for Power"] = { description = "You deal 10% more damage when above 90% mana.", rarity = "uncommon" },
  ["Thorn of the Ithmia"] = { description = "You can now use the groves thornlash ability from any location.", rarity = "uncommon" },
  ["Thunderclap"] = { description = "Your bisect ability now strikes a third time, dealing bonus electric damage to all denizens in your location.", rarity = "rare" },
  ["Thunderspark"] = { description = "Your draconic blast attack is imbued with a Silver Dragon's breath, granting it a 33% chance to afflict your foe with recklessness.", rarity = "common", category = "Utility" }, -- Thundercry with fear until Changes 431 (2026-09-24)
  ["Timeless Speed"] = { description = "Upon killing a denizen, you have a 10% chance of gaining the blur defence for 5 seconds.", rarity = "common" },
  ["Timequake"] = { description = "Your aeonics distortion ability now deals magic damage to all denizens when distorting a location.", rarity = "rare" },
  ["Tireless"] = { description = "Defeating a denizen will restore 2% of your willpower and 2% of your endurance.", rarity = "common" },
  -- v4.7.381, from the user's boon screen. Rarity not shown there, so not recorded.
  ["Serpent's Maw"] = { description = "Your venoms now deal unblockable damage against denizens and deal 50% more damage. Unlocks additional common boons that increase the potency of your venoms.", rarity = "legendary" },
  -- v4.7.386, from the user's boon screen. Rarity not shown there, so not recorded.
  ["Thrice Cursed"] = { description = "Your swiftcurses now build jinx charges, and your jinxes deal one extra bleed curse when used.", rarity = "legendary" },
  ["Toxicologist"] = { description = "Your venoms now relapse against denizens, dealing damage again after a delay.", rarity = "rare" },
  -- CAPTURED LIVE 2026-09-02 from the boon screen. `Healing Metabolism` and `Thick Skull` were
  -- name-only holes declared in M.BOON_UNDESCRIBED; `Obligate Carnivore` and `Power Up` were not
  -- in the catalogue at all. Rarity is not shown on that screen, so it is omitted rather than
  -- guessed -- `_learnBoon` fills it from the next BOONS row.
  ["Healing Metabolism"] = { description = "Your health elixirs are 50% more effective while you possess the satiation defence.", rarity = "uncommon" },
  -- CAPTURED LIVE 2026-09-02 from the tarc HUD screenshot.
  ["Berserker's Edge"] = { description = "Your attacks deal 1% extra damage for each point of battlerage you possess, up to a maximum of 100 rage.", rarity = "legendary" },

  ["Obligate Carnivore"] = { description = "You can EAT corpses, restoring hunger and small amounts of endurance and willpower.", rarity = "common" },
  -- CAPTURED LIVE 2026-09-14 from the boon screen (pasted by the user); rarity not shown, so omitted.
  ["Deadly Flourish"] = { description = "Your bladedance flourish ability now deals additional cutting damage to all denizens in your location when used on a denizen. This can only occur once every 15 seconds.", rarity = "uncommon" },
  -- CAPTURED LIVE 2026-09-15 from the boon screen (pasted by the user); was a name-only hole in
  -- M.BOON_UNDESCRIBED until then. Rarity not shown, so omitted.
  ["Death Stare"] = { description = "CONSIDER now costs 3 seconds of equilibrium and instantly kills any non-boss denizen target. This can only be used once per ripple.", rarity = "legendary" },
  -- CAPTURED LIVE 2026-09-16 from the boon screen (pasted by the user); rarity not shown, so omitted.
  ["Searing Light"] = { description = "Conjuring a lightwall now deals fire damage to all denizens in your location.", rarity = "rare" },
  ["Thick Skull"] = { description = "Your survival headslam ability stuns denizens for 5 seconds. This effect has a cooldown of 40 seconds.", rarity = "uncommon" },
  ["Power Up"] = { description = "Gain 10% bonus damage.", rarity = "common" },
  -- CAPTURED LIVE 2026-09-01 from the in-game BOONS list: two of the 30 name-only holes below,
  -- filled with first-hand text. `Ogre's Defence` is the one that exposed the all-damage parser
  -- bug -- "You lose 2% ... but you gain 10% resistance to all damage" was being credited with 2%.
  ["Violent Impulse"] = { description = "Gain 30% bonus damage, but you take 10% additional physical damage.", rarity = "uncommon" },
  ["Ogre's Defence"] = { description = "You lose 2% critical strike chance, but you gain 10% resistance to all damage.", rarity = "uncommon" },
  -- RENAMED 2026-09-01 from "Trenchfoot", and the cost changed hamstrung -> clumsiness. Kept
  -- at the old alphabetical position deliberately: the rename is the fact worth seeing.
  -- CAPTURED LIVE 2026-09-02 from the boon screen. Rarity not shown in the capture, so it is
  -- deliberately omitted rather than guessed -- `_learnBoon` fills it from the next BOONS row.
  ["Spirit Rend"] = { description = "Your kaido enfeeble ability costs no kai and can target denizens, halving the target's current health. You can only use this ability against denizens every 30 seconds.", rarity = "legendary" },
  ["Sprightly"] = { description = "Your dexterity is increased by 5, but you suffer permanent clumsiness.", rarity = "uncommon" },
  ["Truther"] = { description = "You are immune to the paranoia and hallucinations afflictions.", rarity = "common" },
  ["Tough Crowd"] = { description = "Telling a bad joke will cause psychic damage to all denizens present, but your comedic flair is so horrific that doing so will cause you to become stupid and stunned.", rarity = "rare" },
  ["Elusive Foolery"] = { description = "While slippery, your dexterity is increased by 2, the defence allows you to shrug off webs, ropes, and other entanglements, but your constitution is reduced by 1.", rarity = "common" },
  ["Apostatic"] = { description = "Your priestess tarot now deals magic damage to denizens instead of healing them.", rarity = "uncommon" },
  ["Seclusion"] = { description = "Returning to a hermit cures you of all afflictions and restores you to 200% of your maximum health. Not effective in the same location. This effect can only occur once per ripple.", rarity = "uncommon" },
  ["Motley Bop"] = { description = "Your pranks bop ability has a 65% chance to strike another denizen in your location, dealing blunt damage.", rarity = "uncommon" },
  ["Truthseeker"] = { description = "The God of Darkness allows your eyes to perceive the truth of all hidden afflictions that may befall you.", rarity = "uncommon" },
  ["Unhurried"] = { description = "You are immune to the impatience affliction.", rarity = "legendary" },
  ["Verdant Scales"] = { description = "Gain 25% resistance to poison damage.", rarity = "common", echo = "Gain 50% resistance to poison damage." },
  ["Viridian Balm"] = { description = "While attuned to Daina, you will enjoy the effects of grove panacea, periodically healing afflictions from you.", rarity = "uncommon" },
  ["Visions of Hell"] = { description = "Laying a rite of demons deals significant psychic damage to all denizens in your location.", rarity = "uncommon" },
  ["Vitalising Tincture"] = { description = "Imbibing a nutritional formulation heals you for 33% of your maximum health. This effect has a 20 seconds cooldown before it can occur again.", rarity = "common" },
  ["Warmarch"] = { description = "Your paean refrain can now target denizens, dealing psychic damage. This damage is increased by 100%.", rarity = "common" },
  ["Way of The Long Staff"] = { description = "While in a shikudo form, all blunt damage you deal is increased by 25%.", rarity = "common", category = "Offence" },
  ["Western Wind"] = { description = "Gain 20% bonus damage while in Air Elemental Form.", rarity = "common", category = "Offence" },
  ["White Heaven's Shattered Star"] = { description = "Your multislash shall become a thing of legend, striking 3 extra times.", rarity = "legendary" },
  ["Wild Magic"] = { description = "You deal 12% increased damage, but the spells invoked by your staffcast will now be out of your control.", rarity = "uncommon", category = "Offence" },
  ["Winter Woe"] = { description = "Summoning a blizzard through your groves snowstorm ability will deal cold damage to all denizens in your location.", rarity = "rare" },
  ["Winter's Heart"] = { description = "Your deepfreeze spell can now be used against denizens and deals cold damage to all denizens in the location.", rarity = "common", category = "Offence" },
  ["Wisdom of Aeloratha"] = { description = "Your Viridian Form grants an additional 2 constitution and intelligence, but you take 20% more fire damage.", rarity = "rare" },
  ["Wisdom of the Ox"] = { description = "Your ox tattoo will now additionally reduce willpower costs by 15%.", rarity = "uncommon" },
  ["Worldreaver"] = { description = "Your plane-razing critical hits will now rend creation, dealing 128 x damage.", rarity = "legendary" },
  ["Wrath and Righteousness"] = { description = "When you would die, the power of Righteous Fire will allow you to restore yourself to full health and instantly slay the non-boss denizen that defeated you. This effect carries a cooldown of 1 hours.", rarity = "legendary" },
  ["Wyrmvenom"] = { description = "Your draconic blast attack is imbued with a Green Dragon's breath, granting it a 33% chance to afflict your foe with weakness.", rarity = "common" },
  -- NAMES THAT HAD NO TEXT HERE (M.BOON_UNDESCRIBED below), filled on 2026-12-24 with the game's own words from our library:
  -- each one contemplated by us in Season 3 (Phaestean Fortitude, which Season 3 removed, on 2026-12-15; Deadly Finesse on 2026-10-07).
  ["Antimagic Shell"] = { description = "Gain 10% magical resistance.", rarity = "common", category = "Defence", maxEchoes = 5 },
  ["Arcane Will"] = { description = "Gain 25% magical resistance, but lose 10% physical resistance.", rarity = "uncommon", category = "Defence", maxEchoes = 0 },
  ["Battle Frenzy"] = { description = "Your battlerage abilities recover 10% faster.", rarity = "common", category = "Offence", maxEchoes = 5 },
  ["Bloodquell"] = { description = "You gain the bloodquell defence which provides a chance to remove the willpower cost whenever you clot your wounds.", rarity = "uncommon", category = "Utility", maxEchoes = 0 },
  ["Brute Force"] = { description = "You gain 4% bonus damage for every point of strength you have.", rarity = "legendary", category = "Offence", maxEchoes = 0 },
  ["Cold Mastery"] = { description = "Your cold damage is increased by 15% and you gain 15% cold resistance.", rarity = "common", category = "Utility", maxEchoes = 0 },
  ["Deadly Finesse"] = { description = "You gain 4% bonus damage for every point of dexterity you have.", rarity = "legendary", category = "Offence", maxEchoes = 0 },
  ["Desperation"] = { description = "You deal 20% bonus damage while below 50% health.", rarity = "uncommon", category = "Offence", maxEchoes = 0 },
  ["Electric Mastery"] = { description = "Your electric damage is increased by 15% and you gain 15% electric resistance.", rarity = "common", category = "Utility", maxEchoes = 0 },
  ["Fired Up"] = { description = "You deal 25% bonus damage but suffer from permanent phlogistication.", rarity = "rare", category = "Offence", maxEchoes = 0 },
  ["Glass Cannon"] = { description = "You deal 25% bonus damage but suffer from permanent vitrification.", rarity = "rare", category = "Offence", maxEchoes = 0 },
  ["Heelbreaker"] = { description = "Your survival kick ability now executes denizens under 10% health.", rarity = "rare", category = "Offence", maxEchoes = 0 },
  ["Mental Prowess"] = { description = "You gain 4% bonus damage for every point of intelligence you have.", rarity = "legendary", category = "Offence", maxEchoes = 0 },
  ["Ogre's Speed"] = { description = "You lose 3% critical strike chance, but your balance and equilibrium recover 10% faster.", rarity = "uncommon", category = "Offence", maxEchoes = 0 },
  ["Ogre's Strike"] = { description = "You lose 1% critical strike chance, but you deal 25% more damage.", rarity = "uncommon", category = "Offence", maxEchoes = 0 },
  ["Phaestean Fortitude"] = { description = "You deal increasingly more damage as you become more drunk.", rarity = "legendary", category = "Offence", maxEchoes = 0 },
  ["Physical Mastery"] = { description = "Your physical damage is increased by 15% and you gain 15% physical resistance.", rarity = "common", category = "Utility", maxEchoes = 0 },
  ["Psychic Mastery"] = { description = "Your psychic damage is increased by 15% and you gain 15% psychic resistance.", rarity = "common", category = "Utility", maxEchoes = 0 },
  ["Rage Within"] = { description = "You generate 15% additional battlerage.", rarity = "common", category = "Offence", maxEchoes = 4 },
  ["Slow And Steady"] = { description = "You deal 25% bonus damage but your balance and equilibrium recover 5% slower.", rarity = "common", category = "Offence", maxEchoes = 0 },
  ["Training Arc"] = { description = "Gain 50% bonus damage. Unlocks the 'Power Up' boon which always appears in future boon offerings until fully echoed.", rarity = "legendary", category = "Offence", maxEchoes = 0 },
  ["Vigorous"] = { description = "You deal 20% bonus damage while above 90% health.", rarity = "rare", category = "Offence", maxEchoes = 0 },
  -- SHRINE BOONS (Season 3), from our library. A SANCTIFY takes every boon of the shrine: the four Enchained stood in one shrine to Agatheis
  -- (2026-12-21 11:46), Pacifist in one to Oneiros (2026-12-23 12:15). Bounty of the Sea and Mayhem: the run tracker's text, not seen by us.
  ["Bounty of the Sea"] = { description = "Whenever you enter a new ripple, you will gain a life and a boon reroll (up to your maximum).", rarity = "divine", category = "Utility", shrineBoon = true },
  ["Garash Enchained"] = { description = "Blunt damage you deal afflicts denizens with the weakness affliction for 5 seconds.", rarity = "legendary", category = "Utility", maxEchoes = 0, shrineBoon = true },
  ["Kkractle Enchained"] = { description = "Fire damage you deal afflicts denizens with the inhibit affliction for 5 seconds.", rarity = "legendary", category = "Utility", maxEchoes = 0, shrineBoon = true },
  ["Mayhem"] = { description = "Taking damage has a chance to cause one of many random effects.", rarity = "divine", category = "Utility", shrineBoon = true },
  ["Pacifist"] = { description = "While you have accumulated no battlerage, non-boss denizens will not initiate combat with you.", rarity = "divine", category = "Utility", maxEchoes = 0, shrineBoon = true },
  ["Sllshya Enchained"] = { description = "Cold damage you deal afflicts denizens with the aeon affliction for 5 seconds.", rarity = "legendary", category = "Utility", maxEchoes = 0, shrineBoon = true },
  ["Whiirh Enchained"] = { description = "Electric damage you deal afflicts denizens with the sensitivity affliction for 5 seconds.", rarity = "legendary", category = "Utility", maxEchoes = 0, shrineBoon = true },
  -- An ordinary boon of Season 3; the run tracker's text.
  ["Lucky Dice"] = { description = "Gain 5 additional boon rerolls, which can exceed your usual maximum.", rarity = "legendary", category = "Utility", maxEchoes = 0, since = 3 },
  -- FIFTY-SEVEN MORE (T107, 2026-12-24): the names that our code, the news or the tower knew and that had no row here. Every source and the two that nobody
  -- has a text for (Morbid Comedian, Mycorizael Toxin): kb/mechanics/mnemosyne-boon-texts.md. First: read by us in the tower, all but Dose of Voyria in Season 2.
  ["Daemonform"] = { description = "While you possess the truestare defence, your evileye becomes daemonic, causing your bleed curse to deal randomly increased fire damage and your balance to recover 20% faster.", rarity = "legendary", category = "Offence", maxEchoes = 0 },
  ["Dead Breath"] = { description = "Your belch will now cause significant damage to all denizens in the location, but drains 10% of your mana in the process.", rarity = "rare", category = "Offence", maxEchoes = 0 },
  ["Dose of Vernalius"] = { description = "Your venoms have a 50% chance to afflict denizens with the weakness affliction.", rarity = "common", category = "Offence", maxEchoes = 0 },
  ["Dose of Voyria"] = { description = "Your venoms have a 2% chance to slay non-boss denizens outright.", rarity = "common", category = "Offence", maxEchoes = 0 },
  ["Kai Unleashed"] = { description = "Kai choking a denizen deals a burst of magic damage to all denizens in its location, including itself. This effect has a 30 seconds second cooldown before it can trigger again.", rarity = "rare", category = "Offence", maxEchoes = 0 },
  ["Necrotic Aura"] = { description = "While you are empowered by an aura of death, your attacks will infect the body of your enemy, inhibiting them from healing.", rarity = "uncommon", category = "Utility", maxEchoes = 0 },
  ["Renegotiate"] = { description = "Gain 1 additional reroll instead.", rarity = "common", category = "Utility", maxEchoes = 0 },
  ["Unholy Despair"] = { description = "Your equilibrium recovers 20% faster while you are numbed by your Baalzadeen's apathy skill.", rarity = "rare", category = "Offence", maxEchoes = 0 },
  ["Wallop"] = { description = "Your pranks bop ability now deals 15% bonus damage.", rarity = "common", category = "Offence", maxEchoes = 0 },
  ["Way of The Empty Hand"] = { description = "While in a tekura stance, all blunt damage you deal is increased by 25%.", rarity = "common", category = "Offence", maxEchoes = 4, echo = "While in a tekura stance, all blunt damage you deal is increased by 50%." },
  -- From the run tracker's list of Season 3, another wader's capture. The seven divine ones come from a shrine.
  ["Autumn Equinox"] = { description = "When it is evening, you will deal additional asphyxiation damage with your attacks. This effect has a cooldown of 2 seconds.", rarity = "divine", category = "Offence", shrineBoon = true, since = 3 },
  ["Fluvialus"] = { description = "While in a watery location, clotting will restore your health and bleeding will restore your mana.", rarity = "divine", category = "Defence", shrineBoon = true, since = 3 },
  ["Insidious"] = { description = "Your battlerage attacks deal 500% increased base damage.", rarity = "divine", category = "Offence", maxEchoes = 0, shrineBoon = true, since = 3 },
  ["Redemption"] = { description = "Gain 50% damage for each missing life.", rarity = "divine", category = "Offence", shrineBoon = true, since = 3 },
  ["Spring Equinox"] = { description = "When it is morning, you will deal additional poison damage with your attacks. This effect has a cooldown of 2 seconds.", rarity = "divine", category = "Offence", shrineBoon = true, since = 3 },
  ["Summer Solstice"] = { description = "When it is afternoon, you will deal additional fire damage with your attacks. This effect has a cooldown of 2 seconds.", rarity = "divine", category = "Offence", shrineBoon = true, since = 3 },
  ["Winter Solstice"] = { description = "When it is night, you will deal additional cold damage with your attacks. This effect has a cooldown of 2 seconds.", rarity = "divine", category = "Offence", shrineBoon = true, since = 3 },
  ["Wyvern's Ferocity"] = { description = "While in wyvern morph, you gain 2% bonus critical hit chance.", rarity = "uncommon", category = "Offence", since = 3 },
  -- `single`: Season 2, one source, never read by us (M.boonTextSingle below). The words are the game's, the numbers can be old: the offer screen is right.
  ["Azmodian Frenzy"] = { description = "Your hyena deals an additional 400% damage when mauling denizens.", rarity = "uncommon", single = true },
  ["Basilisk's Guile"] = { description = "While in basilisk morph, your equilibrium recovers 20% faster.", rarity = "uncommon", single = true },
  ["Bellowing Fire"] = { description = "Your manifest torch ability now heals you for 30% of your maximum health.", rarity = "common", single = true },
  ["Crucible of Flame"] = { description = "Igniting your crucible in a location deals a significant amount of fire damage to all denizens present.", rarity = "rare", single = true },
  ["Cruelty"] = { description = "Your quash ability has a 20% chance to afflict the target with sensitivity.", rarity = "common", single = true },
  ["Curse of Time"] = { description = "Your aeonics aeon ability can target denizens, afflicting them with the aeon battlerage affliction for 8 seconds.", rarity = "common", single = true },
  ["Daemon Jaws"] = { description = "The cooldown for commanding your hyena to maul a denizen is reduced by 66%.", rarity = "common", single = true },
  ["Dark Heark"] = { description = "Your attend ability deals 250% additional damage.", rarity = "common", single = true },
  ["Empyrean Grace"] = { description = "Echoes of Celestia will heal you of an affliction and restore 5% of your maximum health every 10 seconds.", rarity = "rare", single = true },
  ["Entropic Unmaking"] = { description = "Your occultism cleanseaura ability now additionally afflicts your target with a long lasting sensitivity when stripping a denizen's defences.", rarity = "rare", single = true },
  ["Essence of Whiirh"] = { description = "Your duress buffet ability will trigger additional relapses of scour, zephyr, and choke when used against a denizen.", rarity = "legendary", single = true },
  ["Eternal Fire"] = { description = "Gain 20% bonus damage while in Fire Elemental Form.", rarity = "common", single = true },
  ["Eternal Spark"] = { description = "Your spark is now permanently fanned to its maximum, you deal 25% bonus fire damage and your attacks ignore 100% of your target's fire resistance.", rarity = "legendary", single = true },
  ["Firepower"] = { description = "Your ignition pyroflare ability is instant while you are ablaze, but also cures you of your ablaze affliction when cast.", rarity = "common", single = true },
  ["Fleshy Growth"] = { description = "Gain 1 additional constitution while you have mutated your bulk to greater proportions.", rarity = "common", single = true },
  ["Gaze of the Void"] = { description = "Your attacks ignore 75% of a denizen's resistances while you have mutated eyes upon your body.", rarity = "common", single = true },
  ["Gift of the Chaos Defender"] = { description = "Your chaos orb defence is now permanent.", rarity = "uncommon", single = true },
  ["Great Ocean"] = { description = "Gain 20% bonus damage while in Water Elemental Form.", rarity = "common", single = true },
  ["Greater Earth"] = { description = "You gain 4 bonus constitution and intelligence while in Earth Elemental Form. Unlocks the common boon 'Immovable Mountain' which increases your damage.", rarity = "legendary", single = true },
  ["Greater Fire"] = { description = "You gain 4 bonus constitution and intelligence while in Fire Elemental Form. Unlocks the common boon 'Eternal Fire' which increases your damage.", rarity = "legendary", single = true },
  ["Greater Water"] = { description = "You gain 4 bonus constitution and intelligence while in Water Elemental Form. Unlocks the common boon 'Great Ocean' which increases your damage.", rarity = "legendary", single = true },
  ["Grim Scholar"] = { description = "Slaying a denizen shall restore 5% of your karmic reserves.", rarity = "common", single = true },
  ["Hadal Touch"] = { description = "Your pervasion abilities deliver additional afflictions when used against denizens (blade: sensitivity; choke: weakness; drench: clumsiness).", rarity = "legendary", single = true },
  ["Half Shell"] = { description = "While in the turtle morph, you deal 75% less damage but receive 40% less incoming damage.", rarity = "rare", single = true },
  ["Heart of the Wild"] = { description = "While in reclaimed ground or a natural forest location, you recover balance 20% faster.", rarity = "rare", single = true },
  ["Heatshield"] = { description = "Your fireshroud defence grants an additional 10% resistance to all damage and immunity to being fully frozen.", rarity = "uncommon", single = true },
  ["Holy Consecration"] = { description = "Your excision hallowed ability deals fire damage to all denizens in your location when summoning a rite of piety.", rarity = "rare", single = true },
  ["Immovable Mountain"] = { description = "Gain 20% bonus damage while in Earth Elemental Form.", rarity = "common", echo = "Gain 40% bonus damage while in Earth Elemental Form.", single = true },
  ["Iniquitous"] = { description = "While channeling conqueror in your hellforged armour, slaying foe heals you for twice the amount and can overheal you to a small degree.", rarity = "uncommon", single = true },
  ["Jaguar's Fury"] = { description = "While in jaguar morph, you gain 4 bonus strength.", rarity = "uncommon", single = true },
  ["Mutilation"] = { description = "Your occultism warp ability will greatly mutilate its target, afflicting them with clumsiness and weakness. This effect has a 30 seconds cooldown before it can trigger again.", rarity = "uncommon", single = true },
  ["Onslaught"] = { description = "Your bushwhack ability deals 250% additional damage.", rarity = "common", single = true },
  ["Ruin"] = { description = "Your chaosrays ability will now choose randomly between dealing significant damage to all denizens present, curing an affliction from yourself, fully healing you, stunning you for a lengthy period, inflicting you with aeon, or causing you heavy bleeding.", rarity = "rare", single = true },
  ["Skullbreaker"] = { description = "Your skirmishing skullbash ability does 400% bonus damage against denizens, and restores your endurance by 10% when successfully landed.", rarity = "legendary", single = true },
  ["Smoke On The Slaughter"] = { description = "Conjuring eldritchmists will now cause significant damage to all denizens in the location, but drains 5% of your mana and karma in the process.", rarity = "rare", single = true },
  ["Spark of Kkractle"] = { description = "Increase the bonus damage when invoking your ignition flamewhip ability at maximum spark to 100%.", rarity = "rare", single = true },
  ["Symbiotic Swarm"] = { description = "While you have the wildgrowth defence, your attacks have a 50% chance to summon a swarm of devouring insects, damaging all denizens around you. This effect can only occur once every 20 seconds.", rarity = "legendary", single = true },
  ["Torrid Soul"] = { description = "Your bond with Kkractle increases your balance recovery by 15% while you are ablaze.", rarity = "uncommon", single = true },
  ["Vinewhip"] = { description = "When you thornrend a denizen, you will strike out with vines, dealing minor poison damage to another denizen in your location.", rarity = "uncommon", single = true },
}

-- ─────────────────────────────────────────────────────────────────────────────────────────────
-- NEW 2026-09-01 -- NAME ONLY, NO DESCRIPTION (v4.7.288)
--
-- SINCE v4.7.847 (2026-12-24) EACH OF THESE HAS ITS TEXT in the table above, read from the game. The list and its
-- test stay for the next announcement that names boons and does not say what they do.
--
-- The announcement lists these as new neutral boons and says nothing about what any of them does.
-- A name with no description is not a gap in the catalogue, it IS the entry: it makes the boon
-- KNOWN, so `mnem boondb` counts it in `total` but not in `described` and it shows up as an
-- explicit hole to go and fill, without asserting anything we have not read.
--
-- DECLARED AS A LIST, not written as empty rows inline, so the hole is auditable. The test suite
-- asserts BOTH DIRECTIONS but not a bijection: every undescribed entry must appear in this list
-- (an accidental omission fails) and every name in this list must exist in the seed (a stale
-- declaration fails). It does NOT assert that every name here is undescribed, because `Cavalry`
-- is on the announcement's "new boons" list and already had text -- so not every name on the list
-- is a hole (Arcane Mastery left the list on 2026-12-04, when its text was read). A comment claiming EXACTLY would invite a future reader to
-- "tighten" the check and delete the one entry that documents that "new" is not always new.
--
-- Deliberately NOT extrapolated. Fire/Venom/Asphyxiation Mastery above share one obvious sentence
-- shape (Arcane's differs: no "dealt") and it would take a single line to generate the other four masteries from it -- which is
-- precisely the hand-maintained name->amount table this module exists to replace (v4.7.287).
-- Numbers we invent would flow straight into the bonuses panel and be read there as measured.
--
-- One BOON CONTEMPLATE apiece fills any of these in; `_learnBoon` OVERWRITES a description, so a
-- real sighting always beats the seed and no migration is needed.
-- ─────────────────────────────────────────────────────────────────────────────────────────────
M.BOON_UNDESCRIBED = {
  "Physical Mastery",
  "Cold Mastery",
  "Electric Mastery",
  "Psychic Mastery",
  "Arcane Will",
  "Antimagic Shell",
  "Heelbreaker",
  "Ogre's Strike",
  "Ogre's Speed",
  "Brute Force",
  "Mental Prowess",
  "Deadly Finesse",
  "Training Arc",
  "Battle Frenzy",
  "Rage Within",
  "Glass Cannon",
  "Fired Up",
  "Vigorous",
  "Desperation",
  "Slow And Steady",
  "Bloodquell",
  "Cavalry",
  "Phaestean Fortitude",
}

for _, name in ipairs(M.BOON_UNDESCRIBED) do
  -- `or {}` so a description learned from a later source is never blanked by re-loading the file.
  -- It also matters immediately: `Cavalry` is on the announcement's "new boons" list and this
  -- catalogue already carried its text, so the announcement's "new" is not strictly new and a
  -- plain assignment would have destroyed a real description on the day it shipped.
  M.BOON_SEED[name] = M.BOON_SEED[name] or {}
end


-- ─────────────────────────────────────────────────────────────────────────────────────────────
-- REMOVED IN SEASON 3 (classleads 179, 2026-12-19, BASE: "Removed boons: Phaestean Fortitude (for now...),
-- Pain Procrastinator (at least in this form...)"). Their seed rows stay, so a Season 2 library and an old
-- wade log stay readable and the names stay KNOWN (the season detector must not call them new when they
-- return). `M.boonRemoved(name)` tells the advisor and the use advice that the game no longer offers one.
-- A file local behind a function, like SEASON2_NAMES: a table on M is saved with the settings.
local REMOVED_S3 = { ["Phaestean Fortitude"] = true, ["Pain Procrastinator"] = true }
function M.boonRemoved(name) return REMOVED_S3[name] == true end

-- ─────────────────────────────────────────────────────────────────────────────────────────────
-- RETCON: when the GAME changes a boon, "what you already have" is no longer the better answer
-- ─────────────────────────────────────────────────────────────────────────────────────────────
--
-- `_boonDbMerge` is FILL-ONLY by design -- it never overwrites a field the library already holds,
-- because observed data beats seeded data. That is right for ENRICHMENT and wrong for a RETCON:
-- on 2026-09-01 the game rewrote fourteen boons and deleted three, and every previous release of
-- this file had already merged the OLD text into every user's library. Without the pass below the
-- corrections in this file would reach nobody -- the merge would decline to overwrite, the library
-- would keep serving text the game no longer honours, and `_bonusDesc` prefers the library over
-- the seed, so the stale numbers would land straight on the `mnem bonuses` panel as fact.
--
-- `_learnBoon` DOES overwrite, so any of these self-heals the next time that boon is offered. That
-- is not good enough on its own: a boon may not come round for many runs, and a RENAMED one
-- (Trenchfoot -> Sprightly) never comes round at all under the old name.
--
-- Runs ONCE per epoch, the `controlMobsSeeded` / `panicAt35` shape (v4.7.198, v4.7.218): an
-- unconditional rewrite would undo a genuine in-game sighting on every single load, which is the
-- fill-only rule broken in the other direction.
--
-- WHAT THE PLAYER LEARNED STAYS (v4.7.847). A record that the game gave him (an offer screen: `gameText`; a CONTEMPLATE:
-- `contemplatedAt`, or `comboChecked` from before that field) or the tracker's list of this season (`trackerText`, 028) is newer than
-- this file or as new, so only a record that still holds an old seed's text is corrected. The seed's gaps correct nothing: a row with
-- no `maxEchoes` once wiped a learned count.
M.BOON_SEED_EPOCH = "2026-12-24b" -- the plain date was v4.7.847

-- Rows of this file that said something else in an earlier release (text, rarity, echo count or recipe), found by loading each committed
-- version of it. When you correct a row, add its name here and raise the epoch. A row that only GETS a text needs neither: the merge fills it.
M.BOON_RETCONNED = {
  "Acidbreath", "Ancient Will", "Antidexterous", "Arbiter of Justice", "Arcane Mastery", "Asphyxiation Mastery", "Assassin's Blade", "Astronomical",
  "Battlemaster's Fury", "Blood Prince", "Bodybuilder", "Cataclysm", "Cavalry", "Ceylon's Resolve", "Coarse Flesh",
  "Conqueror", "Corrupted Cold", "Crazy Horses", "Death's Demise", "Disembowel", "Draconic Rampage", "Dragonfire", "Dulled Senses", "Elixir Addict",
  "Endless Hunger", "Epidemic", "Expansive Mind", "Fae-Lapse", "Fire Mastery", "Flame of Sycaerunax", "Frostbite",
  "Fury of Ages", "Gravedigger", "Hawk Eyes", "Herald of Infirmity", "Homebound", "Horror's Embrace", "It All Ogre Now",
  "Lady Luck's Legacy", "Legacy", "Master of Harmony", "Meathead", "Might of Sycaerunax", "Morudai", "Motley Bop",
  "Name That Tune", "Negotiator", "Offspring's Error", "Old as Humanity", "Paramount of Air", "Psiblast", "Rat Catcher", "Reaper",
  "Robust Restoration", "Sapwise", "Serpent's Maw", "Shattered Glass", "Shimite's Blessing", "Silvestri's Grace", "Single Minded Focus", "Siren's Song",
  "Sohtanate's Suffering", "Spirit Rend", "Spirit of the Forest", "Sprightly", "Star of Winter", "Stormkeeper", "Thirst for Power",
  "Thunderclap", "Ultimate Wounding", "Venom Mastery", "Warmarch", "Wyrmvenom", "Yggdrasian Reserves",
}

-- Gone from the game. A catalogue of what EXISTS should not list what does not -- and "Trenchfoot"
-- is a name that can never be offered again, so it would sit in the library forever.
-- Reaper is back in Season 3 (kb/raw/live/2026-12-19_s3_reaper.txt): off this list since v4.7.769, a seed row again.
-- Thundercry is Thunderspark since Changes 431 (2026-09-24), which also took the Magi's Earthen Weights out. Changes 427 (2026-09-18): Halfthought
-- is Spiritguard now and Kevadrin's Patience is Patience of Mind, both with another effect.
M.BOON_DELETED = { "Reaped", "Reaver", "Trenchfoot", "Thundercry", "Earthen Weights", "Halfthought", "Kevadrin's Patience" }

-- SEASON 2 BOONS THAT THE SEED DOES NOT HAVE (review of v4.7.599). The season's change detector (007) calls
-- a boon NEW when the catalogue does not know it; a new install knows only the seed, so these 59 names,
-- offered to the maintainer in Season 2 (his catalogue, 2026-12-03), would all have come up as NEW in
-- Season 3. Names only: their text comes from the game. A file local behind a function: a table on M is
-- saved with the settings and merged back over the code at login (001), so a name taken out here would stay.
local SEASON2_NAMES = {}
function M.boonOfSeason2(name) return SEASON2_NAMES[name] == true end
for _, n in ipairs({
  "Ankh's Blessing", "Antimagic Shell", "Arcane Mastery", "Arcane Will", "Azmodian Frenzy", "Battle Frenzy",
  "Blood Omen", "Bloodquell", "Brute Force", "Cold Mastery", "Cruelty", "Daemon Jaws", "Daemonform",
  "Dead Breath", "Deadly Finesse", "Desperation", "Dose of Prefarar", "Dose of Slike", "Dose of Vernalius",
  "Dose of Voyria", "Electric Mastery", "Elementalist", "Evocation of Air", "Evocation of Earth",
  "Evocation of Fire", "Evocation of Water", "Fired Up", "Flayer", "Glass Cannon", "Heavy Carapace",
  "Heelbreaker", "Iniquitous", "Kai Unleashed", "Mental Prowess", "Momentum", "Necrotic Aura",
  "Ogre's Speed", "Ogre's Strike", "Passionate", "Patience of Mind", "Phaestean Fortitude",
  "Physical Mastery", "Psychic Mastery", "Rage Within", "Renegotiate", "Slow And Steady", "Spirit and Soul",
  "Spiritguard", "Stoneform", "Symbol of the Moon", "Third Skin", "Thunderspark", "Training Arc",
  "Unholy Despair", "Vigorous", "Wallop", "Way of The Empty Hand", "Way of The Long Staff",
  "Yggdrasian Reserves",
}) do SEASON2_NAMES[n] = true end

local function learned(rec) return M._boonTextRank(rec) > 0 end -- the game's text, or the tracker's list

-- All we have of this boon's text is a row of Season 2 with one source (`single` above): true until the game, or the tracker's list of this season, gave a text.
-- So a number in it is not a fact yet. The catalogue (`mnem boondb`) says so beside the text.
function M.boonTextSingle(name)
  local seed = M.BOON_SEED[name]
  if type(seed) ~= "table" or seed.single ~= true then return false end
  local lib = type(M.history) == "table" and M.history.boonLibrary
  local rec = type(lib) == "table" and lib[name]
  return not (type(rec) == "table" and learned(rec))
end

-- Such a row, as long as only the screen gave us words of the boon: the screen names no rarity and no echo count, so those are still the row's. nil once a
-- contemplate, a shrine's preview or the tracker's list gave them (002 _enrichOffer).
function M.boonSeedGuess(name)
  local seed, rec = M.BOON_SEED[name], M.boonInfo and M.boonInfo(name)
  if type(seed) ~= "table" or seed.single ~= true then return nil end
  if type(rec) == "table" and (rec.contemplatedAt ~= nil or rec.trackerText == true) then return nil end
  return seed
end

function M._boonSeedRetcon()
  local h = M.history
  if type(h) ~= "table" then return 0, 0 end
  if h.boonSeedEpoch == M.BOON_SEED_EPOCH then return 0, 0 end
  h.boonLibrary = h.boonLibrary or {}

  local fixed, dropped = 0, 0
  for _, name in ipairs(M.BOON_RETCONNED) do
    local seed, cur = M.BOON_SEED[name], h.boonLibrary[name]
    if seed and type(cur) == "table" and not learned(cur) then
      if seed.description then cur.description = seed.description end
      if seed.rarity then cur.rarity = seed.rarity end
      if seed.maxEchoes then cur.maxEchoes, cur.echoFloor = seed.maxEchoes, nil end
      if seed.unlocksFrom then
        cur.unlocksFrom, cur.unlockedBy = {}, nil -- copied: the saved catalogue must own its list
        for i, part in ipairs(seed.unlocksFrom) do cur.unlocksFrom[i] = part end
      end
      fixed = fixed + 1
    end
  end
  for _, name in ipairs(M.BOON_DELETED) do
    if h.boonLibrary[name] then h.boonLibrary[name] = nil; dropped = dropped + 1 end
  end

  h.boonSeedEpoch = M.BOON_SEED_EPOCH
  M._boonLibGen = (M._boonLibGen or 0) + 1 -- the combo index reads the catalogue (015)
  if M._historySave then pcall(M._historySave) end
  return fixed, dropped
end

-- COMBO BOONS (v4.7.322, user-directed). The tracker added `combo_boon` to its schema, and the only
-- evidence anywhere of which boons are combo boons is its own catalogue (GET /boons/export,
-- 2026-09-18): these ten have "Combo Boon?:        Yes" glued onto their descriptions. Seeded so
-- the field is sent from day one; fill-only like every seed field, so anything CONTEMPLATE shows
-- wins, and `mnem boonfill` contemplates these ten first to confirm them. No boon is seeded as NOT
-- a combo: the export never shows "No", so absence is not an answer.
M.BOON_COMBO = {
  "Abundance", "Azure Scales", "Cold Mastery", "Corrupted Blood", "Hyperfixate",
  "Indomitable", "Ogre's Defence", "Searing Light", "Serpent's Grace", "Sinuosity",
  -- The Psion pair (v4.7.360): the user's contemplate of Bloodletter's Fury reads "Combo Boon?: Yes",
  -- and the user names both as the parts of Roth.
  "Bloodletter's Fury", "Razor Clarity",
}
for _, name in ipairs(M.BOON_COMBO) do
  M.BOON_SEED[name] = M.BOON_SEED[name] or {}
  M.BOON_SEED[name].comboBoon = true
end

-- COMBO RECIPES (v4.7.329, user: "Combo Boons we can add manually to our database"). Every entry
-- below is a REWARD's own contemplate block, pasted from the game by the user and by other players
-- (2026-09-19/20): the `Unlocked By` line, the rarity, the category, the echo answer, the
-- description and the quote, verbatim.
--
-- WHY SEED THEM AT ALL. A recipe is only printed on a block we have to SPEND a contemplate to see,
-- and a combo reward is never offered -- so without this, a chain stays invisible until the reward
-- is already in hand, which is exactly too late to aim for it. Seeded, `mnem combos` can show what
-- is worth chasing from the first ripple, and the advisor can pay for a component that carries one
-- forward.
--
-- Fill-only, like every seed (`_boonDbMerge` merges field by field and never blanks): the game's
-- own contemplate always wins, and none of these is marked `contemplatedAt`, so the refresh cycle
-- still asks and a rewritten recipe corrects itself.
--
-- WHAT THESE 22 BLOCKS TAUGHT US, beyond the recipes:
--   * the separator is not always a comma -- Bloodsworn Gods prints "Candour and Wrath and
--     Righteousness", which is TWO names, not three: "Wrath and Righteousness" is itself a boon
--     (seeded, line ~377). The splitter re-joins fragments against the names it knows and read it
--     correctly while this table said three -- so the table was corrected, not the splitter;
--   * a recipe can name TWO components (Ancient Will, Sea and Sky) or SIX (Ivory Scales);
--   * a boon NAME can contain " and " -- "Sea and Sky" -- which is why `_splitBoonList` re-joins
--     fragments against the names it knows, and why seeding these names makes that work;
--   * a category can be "Unset" (It All Ogre Now), which `META_PLACEHOLDER` already refuses, so
--     none is recorded here either;
--   * every one of the 22 answers "Can echo: No", so a combo reward appears not to echo.
M.BOON_COMBO_RECIPES = {
  -- The user, 2026-09-26: "This is Psion's Combo Boons (Roth being the last one). Razor Clarity -
  -- Bloodletter's -> Roth". Rarity from the BOONS row ("Roth  1  legendary"); the category and the
  -- quote were not pasted, so they are not recorded (fill-only: the contemplate block fills them).
  ["Roth"] = {
    rarity = "legendary",
    maxEchoes = 0,
    unlocksFrom = { "Razor Clarity", "Bloodletter's Fury" },
    description = "Your emulation wrath ability now has a cooldown of 30 seconds, and only requires you to be under 75% of your maximum health.",
  },
  -- Contemplated live by the user, 2026-09-25. The end of the necromancy path: it turns the
  -- gravehands from a one-off cast into a room engine that fires while we stand in them.
  ["Graveborn"] = {
    rarity = "rare",
    category = "Offence",
    maxEchoes = 0,
    unlocksFrom = { "Army of the Dead", "Maliceborn", "Necrotic Aura" },
    description = "While standing in gravehands, your attacks will command them to ravage your enemies, damaging all denizens in your location. This can only trigger every 15 seconds.",
    quote = "Without your failure. Without your weakness. With pain.",
  },
  ["Lightning Soul"] = {
    rarity = "rare",
    category = "Defence",
    maxEchoes = 0,
    unlocksFrom = { "Argent Scales", "Electric Mastery", "Energetic" },
    description = "Gain immunity to electric damage for 60 seconds at the start of each new ripple.",
    quote = "Thunderstruck!",
  },
  ["Flame Soul"] = {
    rarity = "rare",
    category = "Defence",
    maxEchoes = 0,
    unlocksFrom = { "Crimson Scales", "Fire Mastery", "Flameheart" },
    description = "Gain immunity to fire damage for 60 seconds at the start of each new ripple.",
    quote = "Hotter!",
  },
  ["Frost Soul"] = {
    rarity = "rare",
    category = "Defence",
    maxEchoes = 0,
    unlocksFrom = { "Azure Scales", "Cold Mastery", "Nightwalker" },
    description = "Gain immunity to cold damage for 60 seconds at the start of each new ripple.",
    quote = "It can always be colder.",
  },
  ["Psychic Soul"] = {
    rarity = "rare",
    category = "Defence",
    maxEchoes = 0,
    unlocksFrom = { "Aurum Scales", "Hyperfixate", "Psychic Mastery" },
    description = "Gain immunity to psychic damage for 60 seconds at the start of each new ripple.",
    quote = "I've long since learned to ignore the horrors of my own mind.",
  },
  ["Vapour Soul"] = {
    rarity = "rare",
    category = "Defence",
    maxEchoes = 0,
    unlocksFrom = { "Asphyxiation Mastery", "Iron Throat", "Oxygenated" },
    description = "Gain immunity to asphyxiation damage for 60 seconds at the start of each new ripple.",
    quote = "One. Two. Three. Breathe!",
  },
  ["Ivory Scales"] = {
    rarity = "legendary",
    category = "Defence",
    maxEchoes = 0,
    unlocksFrom = { "Argent Scales", "Aurum Scales", "Azure Scales", "Crimson Scales", "Onyx Scales", "Verdant Scales" },
    description = "You take 25% less damage from attacks that deal UNBLOCKABLE damage.",
    quote = "The most ancient lineage of Krenindala.",
  },
  ["Chiliad"] = {
    rarity = "rare",
    category = "Defence",
    maxEchoes = 0,
    unlocksFrom = { "Aeonic Wisdom", "Herald of Infirmity", "Old as Humanity" },
    description = "While you have aged yourself over a thousand years, you gain 20% bonus damage and 10% bonus resistance to all damage.",
    quote = "History is in your hands, now. Live it. There is no more Logos to guide it. Dwell not upon failed Seleucar.",
  },
  ["Mental Stimulant"] = {
    rarity = "rare",
    category = "Defence",
    maxEchoes = 0,
    unlocksFrom = { "Expansive Mind", "Sharp Mind", "Thirst for Power" },
    description = "When sipping mana, you will cure yourself of a random mental affliction.",
    quote = "I normally prefer kawhe to focus my mind.",
  },
  ["Lifebloom"] = {
    rarity = "rare",
    category = "Defence",
    maxEchoes = 0,
    unlocksFrom = { "Abundance", "Font of Life", "Vigorous" },
    description = "While you possess the panacea defence your health elixirs will be 10% more effective.",
    quote = "With every footfall of the beast, every twitch of the vine, and every turn of the season does the world thrum in perfect unison with Her pulse.",
  },
  ["Mirror Calm"] = {
    rarity = "rare",
    category = "Defence",
    maxEchoes = 0,
    unlocksFrom = { "Ashaxei's Mirror", "Crystal Blue Protection", "Shattered Glass" },
    description = "Gain a bubble of serenity for 10 seconds when you enter a ripple for the first time.",
    quote = "Not a ripple upon the lake's surface.",
  },
  ["Bloodsworn Gods"] = {
    rarity = "rare",
    category = "Offence",
    maxEchoes = 0,
    unlocksFrom = { "Candour", "Wrath and Righteousness" },
    description = "You gain the dawnhand defence and deal 10% more fire damage.",
    quote = "I grant You My strength. I grant You a measure of My power. I take in return the blows of Your enemies. I bind Myself to You and name You Bloodsworn.",
  },
  ["Murderous"] = {
    rarity = "rare",
    category = "Offence",
    maxEchoes = 0,
    unlocksFrom = { "Conqueror", "Revel in Slaughter", "Violent Impulse" },
    description = "You deal 50% bonus damage to humanoid denizens.",
    quote = "Do not let weakness and mercy plague you.",
  },
  ["Alacrity of the Genesis"] = {
    rarity = "rare",
    category = "Offence",
    maxEchoes = 0,
    unlocksFrom = { "Alacritous", "Temporal Anomaly", "Timeless Speed" },
    description = "While you possess the blur defence you will recover balance and equilibrium 10% faster.",
    quote = "Forged from an amalgamation of Tsol'teth and essence harvested from the murder of the God of Death, Tlalaiad serves no Divine realm and has no grand design that spans all the planes of existence.",
  },
  ["Roaring Laughter"] = {
    rarity = "legendary",
    category = "Offence",
    maxEchoes = 0,
    unlocksFrom = { "Elusive Foolery", "Morbid Comedian", "Tough Crowd" },
    description = "Your bad jokes will now resonate with another round of uproarious laughter, dealing psychic damage again and stunning all denizens in your location for 3 seconds. This bonus hit can only trigger every 20 seconds.",
    quote = "Hahahahaha!",
  },
  ["Ragestrike"] = {
    rarity = "legendary",
    category = "Offence",
    maxEchoes = 0,
    unlocksFrom = { "Battle Frenzy", "Rage Within", "Rage-Fuelled", "Reckless Rage" },
    description = "You can now use the RAGESTRIKE battlerage attack which consumes your entire reserves of battlerage to damage all denizens in your location. It requires at least 15 battlerage and does more damage the more rage is consumed.",
    quote = "RAAAAAARGGH!",
  },
  ["Coda"] = {
    rarity = "legendary",
    category = "Offence",
    maxEchoes = 0,
    unlocksFrom = { "Deadly Flourish", "Shadow Tempo", "Songstep" },
    description = "Your bladedance will carry you in a much more lethal tempo around your foe. (Front: 1 Side: 1 Back: 4)",
    quote = "A final note to usher them into Ugrach's arms.",
  },
  ["Sea and Sky"] = {
    rarity = "legendary",
    category = "Offence",
    maxEchoes = 0,
    unlocksFrom = { "Furious Speed", "Impetuous" },
    description = "For 60 seconds after commencing a new ripple, the Divine conflict between Sea and Sky will empower you with 2% additional critical strike chance and 25% bonus critical strike damage.",
    quote = "Sky and Sea have been locked in a hate-filled conflict since the demise of Caspian - the original Elder God of Oceans and twin to Vastar.",
  },
  ["Trainwreck"] = {
    rarity = "legendary",
    category = "Offence",
    maxEchoes = 0,
    unlocksFrom = { "Meathead", "Poindexter", "Snowflake", "Sprightly" },
    description = "You gain 2% bonus damage for each point of strength, intelligence and dexterity you have, but you suffer from permanent stuttering.",
  },
  ["Ancient Will"] = {
    rarity = "rare",
    category = "Utility",
    maxEchoes = 0,
    unlocksFrom = { "Arcane Will", "Earthen Will" },
    description = "Your maximum willpower is increased by 50%.",
    quote = "The endless hatred and will of Parni deSangre both terrifying and pitiable. Such is the burden of his curse.",
  },
  ["Luck of Spades"] = {
    rarity = "rare",
    category = "Utility",
    maxEchoes = 0,
    unlocksFrom = { "Hidden Gem", "Lady Luck's Legacy", "Prodigy" },
    description = "When you first enter a ripple, you have a 10% chance to gain a free boon reroll up to your maximum of 3.",
    quote = "Winning the bet, He gained her godhood and took over her realm of Wanderers and Rogues - and now Luck more than ever.",
  },
  ["Spiritborn"] = {
    rarity = "legendary",
    category = "Utility",
    maxEchoes = 0,
    unlocksFrom = { "Full Mettle Alchemist", "Knight's Resolve", "Viridian Balm" },
    description = "You gain all the benefits of attunement for each spirit in Spiritlore.",
    quote = "By the Warrior, I call you! Ai-e al spiritas, I summon you! By the Wolf, I command you! Be here! Be of earth and sky, fire and ice. Be! I command you, BE!",
  },
  ["It All Ogre Now"] = {
    rarity = "legendary",
    maxEchoes = 0,
    unlocksFrom = { "Ogre's Defence", "Ogre's Speed", "Ogre's Strike" },
    description = "Your critical strikes deal 66% more damage.", -- S3: classleads 179 (2026-12-19), BASE; the game's own text is pending (was 100%). CONFLICT: the raw paste kb/raw/live/2026-12-19_s3_recipe_boons.txt reads 100%; kept 66% because tests pin the S3 text and the paste may be a tracker post that predates S3 (UNVERIFIED)
    quote = "Strength and idiocy, married in perfect union.",
  },

  -- SEASON 3 BOONS, added 2026-12-19 from kb/raw/live/2026-12-19_s3_recipe_boons.txt (the maintainer's paste of the game's
  -- BOON SHOW panels and of the run tracker's posts). Fill-only like every row here. `unlocksFrom` and `conflictsWith` are read
  -- by the loader; Class and Race are not (no field for them), so they stay a comment. "Lowest Ripple Seen" is the tracker's, not
  -- the game's, and is left out. maxEchoes = 0 only where the panel said "Can echo: No". Apollyon, Bal'met and Pazuzu head
  -- the first panels in the file and are not boons.
  -- kb/raw/live/2026-12-19_s3_served_cold_dawnbreaker.txt (Served Cold: Keresis's shrine).
  ["Etherwalk"] = { -- kb/raw/live/2026-12-19_s3_etherwalk.txt
    rarity = "legendary",
    category = "Defence",
    maxEchoes = 0,
    description = "You can now ETHERWALK <direction> to step through the ether into an adjacent room for a significant balance cost, bypassing barricades and room hinder. This will lose all pursuing denizens.",
    quote = "You surpass all My expectations, Hermes. Thank you. Because of You, my destiny is freedom at last.",
  },
  ["Reaper"] = { -- kb/raw/live/2026-12-19_s3_reaper.txt; deleted before Season 3
    rarity = "legendary",
    category = "Offence",
    maxEchoes = 0,
    description = "Each kill on a denizen has a 20% chance to permanently increases your damage dealt by 1%.",
    quote = "Power is sown in discipline and reaped only by those who can endure the cutting.",
  },
  -- kb/raw/live/2026-12-22_divine_boons.txt: five boons that the maintainer pasted (three of them "divine").
  ["Pure Harmony"] = {
    rarity = "legendary",
    category = "Defence",
    maxEchoes = 0,
    description = "When you defeat a denizen, you will gain a bubble of serenity for 10 seconds.",
    quote = "You hunger for reckless carnage and the slaughter of innocents. We shall not endure it.",
  },
  ["Arbiter of Justice"] = {
    rarity = "divine",
    category = "Offence",
    maxEchoes = 0,
    description = "You will strike back at attackers when struck, dealing damage based on your damage taken. This effect has a 5 seconds cooldown.",
    quote = "Treachery. Sedition. Murder. True justice demands iron, Proteus said. For Him I made Myself blind. The crowned glory of virtue. Was He right?",
  },
  ["Soulbleed"] = {
    rarity = "divine",
    category = "Offence",
    maxEchoes = 0,
    description = "Denizens you slay erupt in an explosion of soulbleed, damaging all other denizens in your location.",
    quote = "This is not Thoth's design. This is not Ayar's design. This is Ugrach's design.",
  },
  ["Font of Creation"] = {
    rarity = "divine",
    category = "Defence",
    maxEchoes = 0,
    description = "Damage dealt by denizens depletes your mana rather than health. If an attack reduces you to 0 mana, you die.",
    quote = "Love to move. Magic to firm.",
  },
  ["Sin Eater"] = {
    rarity = "divine",
    category = "Offence",
    maxEchoes = 0,
    description = "You deal 10% more damage for every affliction you suffer from.",
    quote = "See yourself for the sinner that you are. Tremble in terror of the truth.",
  },
  ["Served Cold"] = {
    rarity = "legendary",
    category = "Offence",
    maxEchoes = 0,
    description = "You deal 3% more damage for every 1% health you are missing.",
    quote = "Endure it you shall. My lash will render no quick mercies.",
  },
  ["Dawnbreaker"] = {
    rarity = "legendary",
    category = "Offence",
    maxEchoes = 0,
    description = "Every 8th denizen kill unleashes the might of the eight-point star, dealing massive room-wide damage.",
    quote = "Each step She took was like unto the coming of a second dawn, brilliant, dazzling. And terrible.",
  },
  ["Ultimate Wounding"] = { -- a shrine to Apollyon; our own preview of 2026-12-23 17:06:01 (Season 2, as Pain Procrastinator: 5 constitution)
    rarity = "divine", shrineBoon = true,
    category = "Defence",
    maxEchoes = 0,
    description = "When you would take damage, you will instead receive a grievous wound. Your constitution is reduced by 7.",
    quote = "Yes! Yes! Again! These wounds shall be proud trophies as we bask in your blood.",
  },
  ["Endless Hunger"] = {
    rarity = "divine",
    category = "Offence",
    maxEchoes = 0,
    description = "Your critical strikes deal 50% bonus damage and all damage you deal is UNBLOCKABLE, but whenever you critically strike you will lose some health.",
    quote = "HUNGER. THIRST. NEED.",
  },
  ["Blood Prince"] = {
    rarity = "divine",
    category = "Offence",
    maxEchoes = 0,
    description = "You deal 1% more damage for every 10 bleeding you suffer from (up to 1000 bleeding).",
    quote = "How do you not side with Me?! Am I not the New God? Do I not offer you all of Creation? I would raise you to be kings of all the worlds!",
  },
  ["Cataclysm"] = { -- a shrine to Artemis
    rarity = "divine", shrineBoon = true,
    category = "Offence",
    maxEchoes = 0,
    description = "You will periodically erupt with flame, dealing a burst of fire damage to all denizens in your location.",
    quote = "The Cataclysm does not forget your transgressions upon Nature and its Protectors.",
  },
  ["Corruption"] = {
    rarity = "legendary",  -- race fayad
    category = "Offence",
    unlocksFrom = { "Corrupted Blood", "Corrupted Breath", "Corrupted Cold", "Corrupted Current", "Corrupted Flesh", "Corrupted Mind" },
    description = "You deal 25% more damage for each permanent affliction you are suffering from.",
    quote = "Fear not the cost of power.",
  },
  ["Hot Mess"] = {
    rarity = "legendary",  -- class dragon, race dragon
    category = "Offence",
    unlocksFrom = { "Meathead", "Poindexter", "Snowflake", "Sprightly" },
    description = "You gain 2% bonus damage for each point of strength, intelligence and dexterity you have, but you suffer from permanent stuttering.",
    quote = "You might be a mess, but in time they will be too.",
  },
  ["Excellence"] = {
    rarity = "rare",
    category = "Defence",
    unlocksFrom = { "Elder Wisdom", "Heroic Strength", "Indomitable", "Serpentine" },
    description = "You gain 1 additional strength, intelligence, constitution and dexterity.",
    quote = "Simply perfect.",
  },
  ["Arcane Soul"] = {
    rarity = "rare",
    category = "Defence",
    unlocksFrom = { "Antimagic Shell", "Arcane Mastery", "Loquacious" },
    description = "Gain immunity to magic damage for 60 seconds at the start of each new ripple.",
    quote = "Magic isn't even real.",
  },
  ["Steel Soul"] = {
    rarity = "rare",
    category = "Defence",
    unlocksFrom = { "Battle-Scarred", "Physical Mastery", "Self-Preservation" },
    description = "Gain immunity to physical damage for 60 seconds at the start of each new ripple.",
    quote = "Harder!",
  },
  ["Venom Soul"] = {
    rarity = "rare",
    category = "Defence",
    unlocksFrom = { "Plasmatic", "Venom Mastery", "Verdant Scales" },
    description = "Gain immunity to poison damage for 60 seconds at the start of each new ripple.",
    quote = "A dose of voyria a day keeps the reaper away.",
  },
  ["Steel Uppercut"] = {
    rarity = "legendary",
    category = "Offence",
    unlocksFrom = { "Brawler", "Heelbreaker", "Thick Skull" },
    description = "Your basic punch ability has a 50% chance to be an unblockable uppercut instead, dealing 50% more base damage.",
    quote = "Sting like a bee. A kvkir-powered Yggdrasian bee.",
  },
  ["Tsol'teth Heart"] = {
    rarity = "rare",
    category = "Offence",
    unlocksFrom = { "Bloodquell", "Rose of Pain", "Temporal Anomaly" },
    description = "Empowered by echoes of the Tsol'teth, you permanently gain the Trusad precision defence and the Tsuura durability defence.",
    quote = "The dreams. They never stop coming. Filling your mind with madness, twisting you, changing you. All because of what you did. Because of that singularly arrogant choice.",
  },
  ["Physical Stimulant"] = {
    rarity = "rare",  -- class shaman, race fayad
    category = "Defence",
    unlocksFrom = { "Elixir Addict", "Healing Metabolism", "Tainted Grail" },
    description = "When sipping health, you will cure yourself of a random affliction. This effect can only occur once every 10 seconds.",
    quote = "It's not quite gleam, but its close.",
  },
  ["Deerstalker"] = {
    rarity = "rare",
    category = "Offence",
    unlocksFrom = { "Bloodscent", "Obligate Carnivore", "Resourceful" },
    description = "You deal 50% bonus damage to animals.",
    quote = "One more set of bones for the Hunting Grounds.",
  },
  ["Drunken Stamina"] = {
    rarity = "rare",
    category = "Utility",
    unlocksFrom = { "Dulled Senses", "Phaestian Fortitude" },
    description = "Your endurance reserves are increased to 150% of their maximum and you gain 10% resistance to damage.",
    quote = "Pour me another ale, I can keep going!",
  },
  ["Splendour"] = {
    rarity = "rare",
    category = "Defence",
    unlocksFrom = { "Miracle", "Prodigy" },
    description = "Your class-related active curing ability now heals you for 10% of your maximum health in additional to its other effects.",
    quote = "Beautiful. Splendorous. Without flaw.",
  },
  ["Paramount of Air"] = {
    rarity = "legendary",  -- class air_elemental, race elemental
    category = "Defence",
    unlocksFrom = { "Greater Air", "Lighter Than Air", "Western Wind" },
    description = "Your maximum health is increased by 20% and your attacks bypass denizen shields while in Air Lord Form.",
    quote = "Behold the terrifying storm of Whiirh's greatest pawn.",
  },
  ["Astronomical"] = {
    rarity = "rare",  -- class alchemist, race siren
    category = "Defence",
    unlocksFrom = { "Pavonian", "Symbol of the Moon", "Symbol of the Sun" },
    description = "Enhanced by astronomical energies, your maximum health and mana are increased by 10%.",
    quote = "Now, all that remained of the star was a desolate comet - the hard, burning core of a once-magnificent sun.",
  },
  ["The Abyssal Edge of Eternity"] = {
    rarity = "legendary",  -- class blademaster
    category = "Offence",
    unlocksFrom = { "Divine Thunder Cataclysm", "Inner Spiritfire Detonation", "Midnight Snow's Icy Heart" },
    description = "You can now unleash a SHIN VOIDSTORM for 30 shin, dealing a large amount of unblockable damage to all denizens in your location.",
    quote = "Abandoned by His creator to stand an eternal vigil upon the edge of Nothing.",
  },
  ["Dala'myrr Claws"] = {
    rarity = "legendary",  -- class dragon, race dragon
    category = "Offence",
    unlocksFrom = { "Disembowel", "Organ Piercer", "Ormyrr Claws" },
    description = "Your draconic GUT and REND abilities are transformed by echoes of the dreaded Dala'myrr of Krenindala. They now deal unblockable damage and their base damage is increased by 50%, and all unblockable damage you deal is increased by a further 50%.",
    quote = "While the cowardly dragons claimed the sky, we ruled the earth. Stone and soil our armour, gnashing teeth and monstrous claws our weapons. They flee and taunt us from the blinding light above, but we will eat and we will grow. We will adapt and we will devour. We will burrow through the air and tear scale and wing asunder!",
  },
  ["Flame of Sycaerunax"] = {
    rarity = "legendary",  -- class dragon, race dragon
    category = "Offence",
    unlocksFrom = { "Acidbreath", "Dragonfire", "Frostbite", "Psiblast", "Thunderspark", "Wyrmvenom" },
    description = "Your draconic blast attack is imbued with a White Dragon's breath, granting it a 6% chance to instantly slay any non-boss denizen target.",
    quote = "A dragon?\" \"Only a drag-",
  },
  ["Spirit of the Forest"] = {
    rarity = "legendary",  -- class druid, race satyr
    category = "Offence",
    unlocksFrom = { "Half Shell", "Hydra's Fury", "Wyvern's Ferocity" },
    description = "Suffused with the spirits of Nature, you gain 1% bonus critical chance, 10% bonus critical strike damage, 1 constitution, and your balance recovers 10% faster.", -- S3: classleads 179, 10% (was 25%); the tracker still reads 25% (CONFLICTS #118), and so does our library: an old seed text there, never read from the game
    quote = "Born of tree and root, flower and fruit.",
  },
  ["Paramount of Earth"] = {
    rarity = "legendary",  -- class earth_elemental, race elemental
    category = "Utility",
    unlocksFrom = { "Garash's Grief", "Greater Earth", "Immovable Mountain" },
    description = "Your maximum health is increased to 120% of its maximum and your endurance costs are reduced by 50% while in Earth Elemental form.",
    quote = "Behold the terrifying stature of Garash's greatest steward.",
  },
  ["Paramount of Fire"] = {
    rarity = "legendary",
    category = "Offence",
    maxEchoes = 0,
    unlocksFrom = { "Eternal Fire", "Greater Fire", "Torrid Soul" },
    description = "Your maximum health is increased to 120% of its maximum and you deal 33% more fire damage while in Fire Elemental form.",
    quote = "Behold the terrifying fury of Kkractle's greatest servant.",
  },
  ["Elementalist"] = {
    rarity = "legendary",  -- class magi, race grook
    category = "Offence",
    unlocksFrom = { "Evocation of Air", "Evocation of Earth", "Evocation of Fire", "Evocation of Water" },
    description = "As a master of the Elements, you deal 50% bonus elemental and physical damage.",
    quote = "A Master of Mannamot.",
  },
  ["Master of Body"] = {
    rarity = "rare",
    category = "Offence",
    maxEchoes = 0,
    unlocksFrom = { "Patience of Mind", "Senseless Flurry", "Spirit and Soul" },
    description = "You gain 1% bonus damage for every point of strength you have.",
    quote = "Mastery of the physical.",
  },
  ["Master of Mind"] = {
    rarity = "rare",
    category = "Offence",
    maxEchoes = 0,
    unlocksFrom = { "Patience of Mind", "Senseless Flurry", "Spirit and Soul" },
    description = "You gain 1% bonus damage for every point of intelligence you have.",
    quote = "Mastery of the mental.",
  },
  ["Master of Soul"] = {
    rarity = "rare",  -- class monk, race fayad
    category = "Utility",
    unlocksFrom = { "Patience of Mind", "Senseless Flurry", "Spirit and Soul" },
    description = "Fully restore your willpower at the start of each new ripple.",
    quote = "Mastery of the spiritual.",
  },
  ["Fiendslayer"] = {
    rarity = "rare",  -- class paladin, race troll
    category = "Offence",
    unlocksFrom = { "Crusader", "Holy Consecration", "Sword of Creation" },
    description = "Sworn as you are to defend Creation, you will deal 33% bonus damage against fiendish denizens.",
    quote = "By aegis of Flame, the undead will break themselves upon you. With sword of Light, you shall deny the undead any claim.",
  },
  ["Accursed Blood"] = {
    rarity = "rare",  -- class pariah, race fayad
    category = "Utility",
    unlocksFrom = { "Blood Feast", "Epidemic", "Rivers of Blood" },
    description = "While you bleed for more than 3% of your maximum health, you will blight all those around you when taking damage, afflicting denizens with the weakness and inhibit afflictions for 15 seconds. This effect can only trigger once every 15 seconds.",
    quote = "Once you hurt me you cannot undo it. It will be in the air, in your lungs - condemning you.",
  },
  ["Yggdrasian Reserves"] = {
    rarity = "rare",  -- class runewarden
    category = "Utility",
    unlocksFrom = { "Algiz Protect", "Berkana Surround", "Good Jera" },
    description = "Your maximum endurance and willpower are increased by 20%.",
    quote = "Inheritors of an ancient discipline, the practitioners of Runelore draw their strength from the original symbols etched upon Yggdrasil, the World Tree, by Ayar Himself.",
  },
  ["Desert Viper"] = {
    rarity = "rare",  -- class serpent
    category = "Utility",
    unlocksFrom = { "Searing Light", "Serpent's Grace", "Sinuosity" },
    conflictsWith = { "Nightwalker" },
    description = "You are immune to sandfever and darkshade.",
    quote = "Bask where others burn.",
  },
  ["Aberrant"] = {
    rarity = "rare",  -- class unnamable
    category = "Utility",
    unlocksFrom = { "Fleshy Growth", "Gaze of the Void", "Horror's Embrace" },
    description = "You are immune to fear, horror, and vertigo.",
    quote = "I was born in fear. Moulded by it.",
  },
  ["Paramount of Water"] = {
    rarity = "legendary",  -- class water_elemental, race elemental
    category = "Defence",
    unlocksFrom = { "Great Ocean", "Greater Water", "Liquidinous" },
    description = "Your maximum health is increased to 120% of its maximum and you heal 15% more health and mana from elixirs while in Water Elemental Form.",
    quote = "Behold the terrifying depths of Sllshya's greatest vessel.",
  },
}

for name, rec in pairs(M.BOON_COMBO_RECIPES) do
  local seed = M.BOON_SEED[name] or {}
  for k, v in pairs(rec) do
    -- `== nil` is belt-and-braces: none of these names is in the seed table above today, so it
    -- changes nothing now. It is here so that adding one of them there later cannot be silently
    -- overwritten from here. (Unobservable by design: no test can distinguish it until that day.)
    if seed[k] == nil then
      if k == "unlocksFrom" then
        local copy = {}
        for i, n in ipairs(v) do copy[i] = n end
        seed[k] = copy   -- copied: the seed literal must not be aliased into the saved catalogue
      else
        seed[k] = v
      end
    end
  end
  M.BOON_SEED[name] = seed
end

-- Merge at load. Guarded: the merge lives in 007, and a load-order change must degrade to
-- "no seed" rather than an error on every startup.
if M._boonDbMerge then
  local added, enriched = M._boonDbMerge(M.BOON_SEED)
  if added > 0 or enriched > 0 then
    M._seedAdded, M._seedEnriched = added, enriched
  end
end

-- AFTER the merge, so a name the merge has just added is present to be corrected.
if M.history then pcall(M._boonSeedRetcon) end

