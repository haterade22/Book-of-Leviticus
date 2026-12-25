---
topic: mnemosyne-boons
confidence: mixed (tagged per claim)
sources:
  - kb/raw/live/2026-12-10_boon_lines.txt
  - kb/raw/live/mnemosyne_resume_boons_list_2026-12-03.txt
  - kb/raw/live/boon_claim_refused_2026-12-03.txt
  - kb/raw/live/vampire_death_2026-12-03.txt
  - kb/raw/live/survey_silence_death_2026-12-03.txt
  - kb/raw/live/2026-12-04_boon-library_arcane-mastery.txt
  - kb/raw/live/tsoldasi_mystic_death_2026-11-30.txt
  - kb/raw/logs/2026-12-04_bravado-blazing-deaths.txt
  - the user's Mnemosyne history file (27,286 offers and 6,466 claims, read live through Mudlet MCP, 2026-12-03)
  - the maintainer, 2026-12-03 (the Season 3 date)
code:
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/015_Boon_Combos.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/010_Boon_Seed.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/011_Bonuses.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/014_Boon_Advisor.lua
last_verified: 2026-12-04
---

# Mnemosyne boons: what `Unlocked By` means, and what a pause keeps

The recipes are in `M.BOON_COMBO_RECIPES` (`010_Boon_Seed.lua`) and in the player's own catalogue; `mnem combos`
lists them. This page holds what the game does with them.

## `Unlocked By` prints on two kinds of boon

| Parts in the recipe | What happens when we hold them | Count in our history |
|---|---|---|
| Two or more (25 rewards) | The game GIVES the reward at once: "With every required boon now in hand, the mist of the Mnemosyne parts and bestows upon you another: <name>." It costs no pick | 0 of 27,286 offers named one; 20 were given |
| One (Power Up, Renegotiate, Dose of Slike, Dose of Voyria) | The reward is only OPENED: later boon screens can offer it, and it costs a pick (Season 3: Negotiator NO LONGER grants access to Renegotiate in every offering, classleads 179 (2026-12-19), BASE, `kb/raw/announcements/classleads_179_2026-12-19.txt`) | 742 offers; 24 claims, each one offered before |

**CONFIRMED (our history)** for the split. The part must be held first: 657 of the 742 offers came in a climb that had
claimed it, and Power Up was offered 364 times, always after Training Arc, which only 16 of 193 climbs had claimed. The
other 85 offers (Renegotiate) are in runs 142 to 145, whose ripples were recorded as 0, so they cannot be joined to a climb.

- It All Ogre Now ("Your critical strikes deal 100% more damage.", legendary; Season 3: 66%, classleads 179 (2026-12-19), BASE) needs THREE boons: Ogre's Defence, Ogre's
  Speed and Ogre's Strike. **CONFIRMED (contemplate block, `010_Boon_Seed.lua`; given to us once, in
  run 156)**
- 45 boons say `Combo Boon?: Yes` and are in no recipe we know (Indomitable, Elder Wisdom, Plasmatic and others). A recipe
  prints only on the reward's own block, so those rewards are **UNKNOWN**, not absent.

## How often each part is offered

The number of our 145 climb records that reached ripple 20 in which the part was on a boon screen at least once. A part with a
low number is the one that decides if the combo can be finished. **COUNTED (our history, 2026-12-03)**, with two limits: the
record has no class, and a climb that was split by a pause (before v4.7.564) counts as two or more records, so the true
share for a whole climb is higher.

| Final boon | Parts, and the records (of 145) that offered them |
|---|---|
| Flame Soul | Crimson Scales 82, Fire Mastery 44, Flameheart 78 |
| Lightning Soul | Argent Scales 82, Electric Mastery 45, Energetic 87 |
| Frost Soul | Azure Scales 87, Cold Mastery 43, Nightwalker 75 |
| Psychic Soul | Aurum Scales 84, Hyperfixate 71, Psychic Mastery 39 |
| Vapour Soul | Asphyxiation Mastery 48, Iron Throat 90, Oxygenated 53 |
| Ivory Scales | Argent 82, Aurum 84, Azure 87, Crimson 82, Onyx 65, Verdant 86 |
| Mirror Calm | Ashaxei's Mirror 74, Crystal Blue Protection 80, Shattered Glass 75 |
| Mental Stimulant | Expansive Mind 71, Sharp Mind 85, Thirst for Power 67 |
| Luck of Spades | Hidden Gem 88, Lady Luck's Legacy 56, Prodigy 68 |
| Alacrity of the Genesis | Alacritous 57, Temporal Anomaly 68, Timeless Speed 80 |
| Lifebloom | Abundance 73, Font of Life 58, Vigorous 33 |
| Ancient Will | Arcane Will 39, Earthen Will 70 |
| Murderous | Conqueror 63, Revel in Slaughter 76, Violent Impulse 37 |
| Trainwreck | Meathead 81, Poindexter 58, Snowflake 65, Sprightly 37 |
| Ragestrike | Battle Frenzy 50, Rage Within 39, Rage-Fuelled 56, Reckless Rage 71 |
| Bloodsworn Gods | Candour 52, Wrath and Righteousness 24 |
| It All Ogre Now | Ogre's Defence 30, Ogre's Speed 38, Ogre's Strike 39 |
| Sea and Sky | Furious Speed 23, Impetuous 18 |

The combos of class boons (Elementalist, Coda, Graveborn, Roth, Roaring Laughter, Spiritborn, Chiliad) are not in the table: only
some of the records are of that class, so a count over all of them says nothing.

## A paused climb (WADE STILL) keeps everything

- The wade resumes at the same ripple: "You silently slip beneath the water and the world is as it once was.", then the
  boon screen at once, before any wade status. Lives, rerolls and all boons are still there: the list had 41 rows at
  ripple 36, of claims from ripple 1 on. **CONFIRMED (live)**
- `Stilled time remaining` was "30 hours and 24 minutes" after two pauses of a 48-hour budget. **CONFIRMED (live)** that the
  row goes down. What happens at zero is **UNKNOWN**. The budget is 48 hours for each dungeon, refreshed on reaching every 5th floor (5, 10, 15, ...), and
  WADE STATUS shows what is left. **CONFIRMED (announcement)**: `kb/raw/announcements/changes_454_2026-11-30.txt`; the refresh is not seen live. **WADE STILL works at any shrine offering too**, not only at a boon screen (Changes 469, 2026-12-23). Then the climb opens on the shrine's offer, and LEVI counts that as the way in (v4.7.829). A rebuke gives the boon screen after it.
- `BOON CLAIMED` prints the echo count in the second column: "Death's Demise   2   common". **CONFIRMED (live)**

## BOON CLAIM: two answers, and the name that the game wants

From `kb/raw/live/boon_claim_refused_2026-12-03.txt` and the wade log of that day (48 claims: 45 taken, 3 refused, none without an answer).

- Taken: `A fulgent eddy falls still.`, at once. With a second pick, `Claim another boon.` follows, and no new screen: the next claim takes another option of the same screen (`kb/raw/live/mnemosyne_resume_boons_list_2026-12-03.txt:170-176`). **CONFIRMED (live)**. Trigger `mnemosyne/130` reads the line for the death cape's pick.
- Two picks after each fifth ripple, ONE after ripple 1: **OURS**. The wade journals (21 files, 2026-12-03 to 2026-12-21): after ripple 1, 17 of 17 screens had one claim; the screen at the start of a wade, 22 of 23 had one; after a fifth ripple, each of the 121 screens with a claim had two or more (13 had three, one had four), counted by visit, because the game prints the list again between two claims. (Until v4.7.808 this line said two at ripple 1, "185 of 206": `wades.db` writes the start screen and the screen after ripple 1 under the same number.) From `wades.db` of 2026-12-09, `offers`, counted by printing and not by visit, so too low: on ripples divisible by 5 without Negotiator, 631 of 771 had 2 and 19 had 3. The advisor uses two picks for the fifth ripples; it does not predict Negotiator's extra pick.
- Refused: `No such echo of power lingers for you to claim.` The screen stays open and nothing is spent. **CONFIRMED (live)**, for a wrong name.
- An option `(ECHO) Legacy` is claimed as `legacy`. **CONFIRMED (live)**
- The beginning of a name (`phys`) is refused. **INFERRED** from one refused claim that our code read as Physical Mastery; the typed text is not kept.
  Our alias sends the full name for it since v4.7.595.
- **Our history has no claim of an echo before v4.7.595** (938 echo offers, 0 claims). A count of how often a boon was taken misses them, also in the
  numbers of this page.

## An immunity boon prints each affliction that it stops

`Your immunity shields you from clumsiness.` comes right after the attack that would have given it, one line for each affliction. **CONFIRMED (live)**,
Magi, 2026-12-03 (`vampire_death_2026-12-03.txt:52-103`, `survey_silence_death_2026-12-03.txt:71`). It also comes when a shield took the damage: the affliction was
tried. One line has no name in it: `Your immunity shields you from that which would bring you harm.` What it stops is **UNKNOWN**. The wade log counts
both (trigger `mnemosyne/124`), so we know how often each affliction comes in the tower: `.claude/projects/mnemosyne/10-wade-log.md`.

## Echo of Nemuritoaure: the transfix below 35%

The catalogue text (`010_Boon_Seed.lua`): "You take 25% less physical damage, but falling below 35% health causes you to
become transfixed and lose the benefit for 7 seconds. This can only occur once every 7 seconds." (uncommon).

OURS, one death record (`<profile>/wades/deaths/2026-12-11_144044.txt`, Serpent, ripple 48; not yet filed in `kb/raw/`):
- The line: `You are transfixed by the horror of Nemuritoaure.` (CONFIRMED, e.g. 14:35:15.524, 14:36:33.793, 14:39:03.201),
  right after a hit that took us below 35%. The prompt then shows `TFX`; we writhe ("You begin trying to wrest your
  mind free of that which has transfixed it."), and every action is refused with `You are transfixed and cannot do
  that. You must writhe to escape.`, followed for a weapon round by `You cannot do that because both of your arms must
  be whole and unbound.` with both arms whole.
- In ripple 48 it held us transfixed 21.65 s and stopped the escape tumble 3 s before death 3 (the analysing session's
  figures, INFERRED from the record).
- For us it is a liability: the 25% cut is of physical damage only, and the nightmares of that ripple hit mostly with
  cold and psychic. Our code (v4.7.662): the advisor scores it Costly (`014` `M.scoreBoon`), and while we hold it the
  escape line and the last stand act at 55% in the tower (`009` `S.escapeLine`; the flag `mnemNemuritoaure`), and DYING FAST counts down to 35% (`S.transfixAlarm`, 2026-12-14). `.claude/projects/mnemosyne/00-reference-from-claude-md.md`.
- UNVERIFIED: whether a shield or another defence keeps the transfix away; whether the 7 s count from the line or from
  the drop below 35%.

## Permanent confusion (Meathead): one disrupt locks equilibrium until death

The text (`010_Boon_Seed.lua`): "Your strength is increased by 5, but you suffer permanent confusion." (common).

OURS, two death records of one wade (`<profile>/wades/deaths/2026-12-10_154909.txt` and `2026-12-10_173612.txt`, Serpent, ripple 19; not yet
filed in `kb/raw/`), **CONFIRMED (live)**:
- `disrupted` "will keep you permanently off of equilibrium" and only CONCENTRATE cures it (`kb/afflictions/database.md`). While we are confused the
  game answers `You are too confused to concentrate properly.` (15:48:35.429, 15:48:40.354, 15:48:50.834, 17:35:27.774, 17:35:35.518): 5 of 5.
- A flame-scarred imp disrupted us at 15:48:25.209. Equilibrium came back only with the death, 44.3 s later. In the next life it was away for
  6,199.9 s, also until the death (17:36:11.929). Every queued leap, tumble and DISENGAGE waited for it.
- The death takes the disrupted and leaves the confusion (the rebirth's prompt shows only `con`).
- Hyperfixate ("You are immune to the confusion affliction.") should end it. UNVERIFIED: an immunity claimed AFTER the boon with the cost.
- UNVERIFIED: whether FOCUS (Sohtanate's Suffering, Savant) opens a moment in which CONCENTRATE works.

The advisor blocks such a boon while we lack the immunity: `.claude/projects/mnemosyne/README.md`, "Permanent confusion is blocked".

## Robust Restoration: when RESTORE pays

"Your survival restoration ability restores 15% of your health and cures you of a random affliction." (the boon screen, OURS, 2026-12-15.) RESTORE costs
100 mana, more with broken limbs, and 3.00 s of equilibrium BASE; not while entangled or paralysed; it needs no arms and no legs, and it is non-aggressive
(`kb/raw/abadmin/survival_restoration_1401.txt`). OURS, measured: 2.67 s with no broken limb (7 of 7, 2026-12-16), 2.14 s with one, 7.14 s with four (2026-12-21).

- **Our own lines:** "Energy wreathes itself about your body to heal your limbs.", with the boon also "Your restoration is robust, livening your body and purging your afflictions."
  Others see "X crackles with blue energy that wreathes itself about his limbs." (`kb/raw/logs/ours/2026-11-12_133225_Aegoth.log:4680`). It runs with no broken limb. It needs balance too: typed off balance, "restore was added to your balance queue." (OURS, `kb/raw/live/2026-12-21_mending-out_restore.txt`).
- **In a wait it is nearly free** (our code spaces two uses 10 s apart, so the equilibrium stays up most of a recovery). 21 of our wades recorded 386 recoveries of 6 s or more; in 143 of them health was at 90% or more and an affliction still held us. The random cure is
  worth as much there as the heal.
- **In a fight it costs an attack, for a balance class too**: an equilibrium action and a balance attack cost the sum of their times
  (`balance-and-queueing.md`, "An equilibrium rider is not free"). So the room's damage during 2.55 s must be less than the heal. COUNTED in two recordings of 2026-12-15 (one Runewarden,
  ripples 35 to 44): 28 s of fight between 35% and 60% health, and in 2 s of them the heal beat the damage by a quarter. At the health where one wants it, it is usually too slow:
  attack or leave.

What our code does with these facts: `.claude/projects/mnemosyne/README.md`, "The automatic use of a boon".

## Homebound and Morudai: a return to 200%

The game's own text of Homebound (OURS, the boon screen of our wade record of 2026-12-15, Runewarden, 11:23:12.765):

> Returning to your raido cures you of all afflictions and restores you to 200% of your maximum health. Not effective in the same location.
> This effect can only occur once per ripple.

The public catalogue gives Morudai the same words for the fulcrum (`010_Boon_Seed.lua` had "full health" for both until v4.7.693). Homebound's return is
SAY RIDE HOME, after SKETCH RAIDO ON GROUND (`kb/raw/abadmin/runelore_raido_1150.txt`); Morudai's is INTONE MORUDAI, then GO FULCRUM
(`kb/raw/abadmin/terminus_fulcrum_2468.txt`). **Homebound's return in the tower: CONFIRMED (OURS, 2026-12-21 11:54:52-54, the raw wade record).** SAY RIDE HOME was queued at 28%
health, off balance; the game: "You hear the distant whinny of a wild horse and are carried through the ether back to your rune.", then "As the rune fades, so too
does the burden and pain upon your body.": home, cured, at 54,330 health. A second sketch while one lies: "You already have a raido rune in the realms, thus a
second would have no magical powers." Morudai's return in the tower is not captured. What our code does:
`.claude/projects/mnemosyne/README.md`, "Stage 2". The landing, the refusal and 8 rides: "Homebound: the ride, measured", at the end of this page.

### Homebound and Seclusion: worth and cost (2026-12-15)

The maintainer, 2026-12-15: "the raido is one of the best defence items in the game, and well worth the cost. You should do that
analysis from now on." So a return home is weighed in numbers, and the decision follows them. Seclusion (Jester) has the same words for
the hermit: "Returning to a hermit cures you of all afflictions and restores you to 200% of your maximum health. Not effective in the
same location. This effect can only occur once per ripple."

**The worth (OURS, `wades.db` of 2026-12-15: 210 wades, 5,929 ripples, 44 deaths).**
- 40 ripples reached 35% health (the panic floor, `panicAt`), and **23 of them ended in a death**. Our way out at that floor is a
  tumble or a walk into the next room, at the health we had. A return leaves the room and heals to 200% with every affliction cured.
- 13 of the 44 deaths have a health record. In **10 of the 13, 2 s or more** passed between the last crossing of 35% and the death
  (0.3, 0.5, 0.8, then 2.4 to 4.8 s). A return waits in the free queue for the balance: 1,179 of 1,503 "Balance used" readings in our two
  Runewarden wades of 2026-12-15 were 2.0 s or less. So most of these deaths left time for it.
- Homebound was held in 89 Runewarden ripples (5 wades). 4 of them reached the panic floor, and 3 deaths came in them (wade 198,
  ripples 38 and 40). No raido was laid in any of them: the sweep compared `dir == "down"` and sends "d" (fixed in v4.7.696).
- **With the ride working (OURS, counted twice on 2026-12-24; one wade, one Runewarden): 8 rides sent, 6 landed** (wade 213, ripples 52, 57, 60, 61, 73, 75), at 3,245 to
  17,678 health before and 54,330 to 66,896 after, and none of these 6 ripples had a death. The other two: slain 1.2 s after the choice while it waited for the balance
  (ripple 64), and cancelled by our own code (ripple 76, the end of the wade). In a third ripple at 6% health no ride was sent (47: the 2 s emergency clock was running).
- **It is not proved the best way out:** with it held, 10 ripples reached the floor and 2 of them had a death (47, 55), a third ended the wade. Season 3 without it: 7 deaths in 15
  such ripples. All seasons: 66 ripples at 35% health or less, 33 with a death. It was on 33 screens in seasons 2 and 3 and taken 6 times.
- Seclusion was never picked in a recorded wade (0 picks, 2 Jester wades): its worth is the raido's, its cost lower.

**The cost.**
- SKETCH RAIDO: 10.00 s of balance BASE and 1 green ink (`kb/raw/abadmin/runelore_raido_1150.txt`), once a ripple. In the wade of 2026-12-21 it took 2.9 s (OURS). ACTIVATE HERMIT:
  2.00 s of equilibrium BASE (`kb/raw/abadmin/tarot_hermit_608.txt`), 1.70 s OURS (the diadem, calculated).
- **When it is paid:** in the holding room, right before the step down into the 4x4, so before the first fight of the ripple. **Once for each ride, not once a ripple:** the rune
  stays until a ride uses it. OURS, two records of 2026-12-21: 20 later sketches were refused, "You already have a raido rune in the realms, thus a second would have no
  magical powers." 7 sketches that finished took 2.3 to 3.1 s. So a ride costs about 3 s and one green ink.
- **The return itself:** SAY RIDE HOME has no listed cost, and it needs our balance and equilibrium; FLING HERMIT costs 3.00 s of balance BASE. The ride landed
  6 times of 8 (the end of this page); the hermit was never flung, and its lines are not known. A return that does nothing costs at most one balance: the panic tumble follows after the
  2 s emergency clock (`009`, `S.onVitals`), and the sweep and the player's ESCAPE wait `S.SECLUSION_WAIT` (3 s, one balance).

**Decision (v4.7.696):** both are laid by default, and both returns go at the panic floor by default. The worth (most ripples at that
floor ended in a death) beats the cost of a command that may do nothing (one balance, once a ripple). `mnem use homebound|seclusion
off|sketch` turns it down. The ride is proved (above); live check 206 (FLING HERMIT) is open. What would change it:
a return that the tower refuses, or a sketch that costs more than its balance (an ink stock that runs out).

**The advisor (2026-12-24):** a Runewarden whose ride is on sees Homebound one point under Legacy of the Scrula (`homeboundPick`; it was 44 points lower). Not above it: one wade is
no proof, and the maintainer placed Scrula. Every other class, `off` and `sketch`: unchanged.

## Revel in Slaughter: the cure line

**CAPTURED:** `Slaughter drives impurity from your body.` The line appears at
`kb/raw/logs/2026-12-04_bravado-blazing-deaths.txt:91` and `:103`, stamped `09:40:37.802` and `09:40:37.803`.
It appears again at `:842`. It names no affliction. The adjacent text at `:86-106` and `:836-848` contains no named cure.
This supports counting each line separately, including closely spaced kills.

**UNVERIFIED:** whether this line appears with no affliction to cure. These text excerpts contain no GMCP remove payloads
or affliction snapshots that settle it. The general GMCP ordering note (`.claude/AGENTS.md:1337-1339`) says GMCP came first
in one log and warns against depending on that order. It is not a capture of Revel's own remove and line together.

The recorder in `src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/020_Wade_Log.lua` pairs each exact line with the oldest
unused `Char.Afflictions.Remove` in its preceding 0.25 s (`REVEL_WINDOW`, an implementation choice, UNVERIFIED live).
Both orders pair: a line with no preceding remove waits for a later remove within the same window.
It writes `revel.lines`, `cured`, `none` and `affs` per ripple. `none` means no paired remove. Other cures or stack changes
within that window can be wrongly attributed, and late removes can miss the match. The report and offer row use these
paired counts; `.claude/projects/mnemosyne/10-wade-log.md`, "Revel in Slaughter", defines their denominator and limits.
The live check remains open in `docs/live-checks.md`.

## Songstep: the three dances, measured (2026-12-15)

The boon (legendary, Bard): "Your dances gain additional bonuses. Hawkstep: Gain 25% resistance to damage. Wavedance:
Ignore 75% of a denizen's resistance. Harrying: Deal 50% bonus damage." (boon text, `010_Boon_Seed.lua`; the AB of the
dances has no number, `.claude/classes/bard.md`, "Bladedance dances").

| Fact | Value | Confidence and source |
|---|---|---|
| GMCP defence names | `harrying`, `hawkstep`, `wavedance` | **CONFIRMED** live, the maintainer, 2026-12-15 |
| The list can hold two | at 13:44:53 `+def hawkstep` came under blackout with no `-def harrying`; `Char.Defences.List` at 14:06:47 and 14:29:41 held both; after a reload at 14:42:36 only `wavedance`. Read the LAST dance that landed | **OURS**, the wade record of 2026-12-15 |
| Cost of a dance | ABADMIN: 2.50 s of balance (Harrying 3166, Hawkstep 3193), 2.00 s (Wavedance 3242), BASE; "Balance used: 2.3s." OURS (Harrying, Hawkstep; 1.8 s Wavedance, 1.9 s a flick) | **ABADMIN** `kb/raw/abadmin/bladedance_*`; **OURS** 48 dances. (A note of 3.00 s BASE in the code and the request was not the ABADMIN's) |
| Off balance | a raw `dance <name>` is queued by the game ("dance harrying was added to your balance queue.") and runs at the balance; a later `queue addclearfull` wipes it ("[System]: All queued commands cleared.") | **OURS**: 41 of 139 sends wiped |
| Harrying | a swing on the same denizen kind, ripple band and swing: x1.43 (the middle of 15 pairs; crits make each pair noisy) | **OURS**, `tools/songstep_report.py` |
| Hawkstep | a blow of the same denizen, type and band: x0.75 (the middle of 11 pairs) | **OURS** |
| Wavedance | not measured: no boss was fought in another dance. It beats Harrying only when the target resists more than 40% ((1 - 0.25R) / (1 - R) > 1.5); no source gives a denizen's resistance in % | UNVERIFIED |
| Our health in that wade | the room's damage 4.0-4.3% of max health a second in Harrying and Hawkstep, healed 2.6-3.6%/s; under 50% twice (41%, 43%, ripples 25-26) | **OURS** |
| The mob database's room rate | 0.70 of it reached us (shield, evasion and dance) | **OURS** |
| The worst 2 s at ripples 25-28 | 6,740 (Wavedance, Duke Semiro) / 7,978 / 7,028 / 6,807 (Hawkstep): 49-57% of our maximum health (13.8k-13.9k); 12,863 -> 5,956 in 4 s at 14:46:39-43. No projection from our health's fall or the database foresaw one (`tools/songstep_report.py --projection`) | **OURS** |

How the Bard picks a dance from these: `.claude/classes/bard.md`, "Songstep: which dance".

## The Hunter's Avatar (shrine to Lupus): what CLAW speeds up

Source: `kb/raw/live/2026-12-21_lupus_avatar_timing.txt`. **OURS**, one Runewarden wade, ripple 39 and before; the boons' text is in
`kb/raw/live/2026-12-19_lupus_shrine_lycanthropy.txt`.

- **CLAW shortens the BALANCE of the Avatar's attacks, not FRENZY's 30 s.** CONFIRMED (count). The game's words are "Each use speeds up your
  other lycanthropy abilities for 10 seconds, stacking up to five times".

| Attack | Balance with no claw | with five claws |
|---|---|---|
| FRENZY | 1.8 s (23 uses) | 1.3 s (10) |
| DEVOUR | 1.8 s (32 of 35) | 1.3 s (28) |
| CLAW | 1.2 s (15 of 18) | 0.9 s (194 of 195) |

- FRENZY came back 27.5 to 29.7 s after its use (33 times), with 19 claws in between or with none.
- The speed ends 10 s after the last claw: "The bloodlust quickening your lycanthropic strikes subsides."
- **Damage over balance seconds:** FRENZY 26,586/s (32 uses), CLAW 17,946/s (268), the Runewarden's own attack 13,920/s (297), DEVOUR
  10,013/s (69). The median rounds have the same order for CLAW and the class (8,754/s, 7,163/s). The attacks were used against different
  waves, so it is a comparison of one wade and not a proof for each class. The last 20 uses alone said the reverse
  (class 18,027/s, CLAW 6,726/s): 20 uses are too few for a pick.
- The maintainer, 2026-12-21: "We should also use claw as it reduces the cool downs of the other Lupus abilities which is more DPS overall due to
  speed." Since v4.7.786 a BISECT kill comes before them (his order: "Free Attacks > Killing
  Attacks (Bisect) > Lupus Attacks > Runie normal attacks"), then FRENZY, DEVOUR to finish (it restores 10% only when it slays; not a heal), else CLAW: `.claude/projects/basher/README.md`, "The Hunter's Avatar round". Since v4.7.809 DEVOUR goes before BISECT and FRENZY at 15% or less (10% since v4.7.794). OURS, the same wade, by the target's health BEFORE the hit: 11% to 15% DEVOUR 18 of 19 in 1.8 s, BISECT 24 of 27 in 2.4 s; 10% DEVOUR 4 of 4; 21% to 29% DEVOUR 3 of 7, each a critical. A bite with no critical took 4 to 11 points (median 7, 31 bites), so from 16% only 19 of 31 would end below 10%. The count of v4.7.794 ("10% to 19% DEVOUR 8 of 16") read the health AFTER the bite: the game sends the new health above the text of the attack. The slaying bite prints "You finish your prey with a savage, killing bite, fresh vigour surging through you." The size of its heal is not measured (we were near full health each time).
- On the boon screen the game does not know DEVOUR ("I'm sorry, I don't know what "devour" does."). It is our queued attack, and harmless.

### Which class goes with the Lupus shrine (advice, 2026-12-22)

"Lupus" is its three divine boons: CLAW, FRENZY and DEVOUR. All three do **cutting** damage and take the balance, so a class adds what costs no balance of
its own: damage bonuses, runes, a pet, an execute. The boon texts are the tracker's list of 2026-12-22; no other class than the Runewarden is measured.

| Class | What it adds to the claws | Grade |
|---|---|---|
| **Runewarden** (the maintainer, 2026-12-22: "I dont think anyone beats runewarden boons and class skills") | Hammer and Nail: the nails fly on CLAW too (OURS). Fury of Ages: +4 strength and 20% faster balance. Uruz and dagaz on the ground, the falcon, BISECT | first choice |
| Bard | Songstep (legendary): Harrying +50% damage, Hawkstep 25% resistance, Wavedance ignores 75% of a denizen's resistance | the highest ceiling, but it needs that boon |
| Depthswalker | Flashforward (common): +20% damage under chrono blur | easy to get |
| Blademaster | Legend of Man and Blade (legendary): the stances' bonuses at once; Shin Phoenix | |
| Infernal | Fury, and the hyena beside the claws | no boon data |
| Monk | TRANSMUTE turns mana into health, needs balance and takes none (`.claude/classes/monk.md`, "Transmute, and Sharp Mind"); Sharp Mind (common) gives mana back at each critical | the best heal of the list (the maintainer names it for tight situations), little for the claws |
| Pariah, Psion | Eternity needs sand (2.5 s of equilibrium); clarity 2.30 s of equilibrium | weak: their bonus costs attacks |

NOT KNOWN: whether a "you deal N% more damage" boon counts for CLAW, FRENZY and DEVOUR. Denizens that resist cutting: 33% is common (servitors,
tash'la, buckawns), 66% the malagmas; CONSIDER shows it (`denizen-chase.md`).

## Legacy of the Scrula: one parry covers every limb

"Parrying a limb will now parry all limbs at once." The maintainer, 2026-12-21: "I can parry head and it parries ALL limbs, so I dont need to
change our parry." With the boon held our parry stays on the head (`self_limb_tracking/003`, `ataxia_parryCheck`; mode `manual` is left alone).

## Restoral: the text promises a full heal in sleep; our three sleeps ended at once

- **The game's text** (Season 3, read from our own catalogue and from the run tracker's list, 2026-12-21; the two agree): "You can no longer
  wake instantly, but when you are put to sleep, the Lady of Dreams will restore you to full health." Rare, no echo, no conflict.
- **What it means. TOLD (the maintainer, 2026-12-21), in CONFLICT with our records (`../CONFLICTS.md` row 121):** "this means
  that kola and insomnia will not wake you up automatically and instantly, but you will have full health." Then a denizen's sleep would be a
  full heal, and its price the time asleep.
- **What our records show (OURS, n=3, the boon held since 2026-12-21 10:33:57).** Each sleep was over in 0 to 74 ms, and no heal was seen:
  - 2026-12-21 10:44:57.620 "You feel incredibly tired, and fall asleep immediately.", 10:44:57.623 `[Curing]: WAKE` and "You open your eyes and
    yawn mightily." (raw wade record 2026-12-21_094634_Runewarden.log:112379-112383).
  - 2026-12-22 09:18:33.828 asleep, and in the same ms "You are jerked awake by the pain." (2026-12-22_090406_Runewarden.log:16160-16161).
  - 2026-12-22 09:18:37.170 "You close your eyes, curl up in a ball, and fall asleep.", WAKE at 09:18:37.243 (the same file, from :16378).
  So a WAKE command and damage both end the sleep at once. His words name kola and insomnia, which these three do not test. A sleep that stands
  is not tested either: do not count on the heal in a fight.
- Without the boon the server wakes us in 0.04 to 0.13 s (`../defences/README.md`, "Insomnia and sleep under server-side curing").
- The server's curing "will no longer spam cures while asleep. Particularly, this should improve when under the effect of the Restoral
  boon" (`kb/raw/announcements/old_changes_2026.txt`:1101). That is about cures: WAKE did go out, twice.
- **UNKNOWN** (live check 775): whether a sleep that stands heals us at all, and when; whether insomnia still stops the sleep
  itself, and with it the heal; whether our own SLEEP command counts as "put to sleep" (if so, a full heal in a clear room). LEVI does not send SLEEP by itself.

## The masteries

The texts of the boons that our shipped list does not have: [mnemosyne-boon-texts.md](mnemosyne-boon-texts.md).

Eight boons, one for each damage type, each with two halves: more damage that WE DEAL of that type, and resistance to it.

| Boon | Text | Source |
|---|---|---|
| Arcane, Asphyxiation, Cold, Electric, Fire, Physical, Psychic, Venom Mastery | "Your <type> damage is increased by 15% and you gain 15% <type> resistance." The type word is the boon's name, but `magic` for Arcane and `poison` for Venom | **CONFIRMED (live)**, all eight read by us in Season 3, 2026-12-19 to -21 (`raw/live/2026-12-24_boon-library_texts-not-in-seed.txt`) |
| In Season 2 | 10% resistance, not 15% (classleads 179 (2026-12-19), BASE). Fire, Venom and Asphyxiation said "damage dealt is increased" | Arcane: `raw/live/2026-12-04_boon-library_arcane-mastery.txt`; the other three: the old shipped list |

In Season 2 Arcane's text differed from the others: no "dealt", and "magic" where its name says "arcane". In Season 3 none has "dealt". The parser (`_dmgBoostFrom`, 011) reads both
forms since 2026-12-04; before that the boon screen read only its resistance half (v4.7.606: "+10% Magical resist", score 28).

**The words of the texts, and the types that the game prints on our hits** ("Damage dealt: N (<type>)"; every type seen in `kb/raw`:
poison, unblockable, psychic, physical blunt, cold, electricity, fire, asphyxiation, physical cutting, magical):

| Word in a boon | Our dealt type | Confidence |
|---|---|---|
| magic | `magical` (the Magi staffcast's acid stream: `raw/live/tsoldasi_mystic_death_2026-11-30.txt:100-101`) | **INFERRED**: the game never names the two together |
| electric | `electricity` | **INFERRED** (the only electric type) |
| venom, poison | `poison` | **CONFIRMED** for venom by Venom Mastery's own text ("poison damage") |
| physical | `physical blunt` and `physical cutting` | **INFERRED** |
| fire, cold, psychic, asphyxiation | the same name | by name |
| arcane | none: no boon text says "arcane damage"; 011 keeps an Arcane row of its own | -- |

`unblockable` has no mastery. The code maps the dealt types in `wade_stats.DEALT_KIND` and the words in 011 `RESIST_TYPES`.

**How the advisor weighs the damage half (2026-12-04).** The maintainer: "they also BOOST our magic damage and some classes use these
... these should state that and be prioritized based on the class we currently are and the damage we do." A boost of x% to one type is
worth x% of that type's share of the damage that we deal, for the class that we play now, from 10 recorded ripples of that class (the
wade log, `.claude/projects/mnemosyne/10-wade-log.md`, "Our hits"): one rule, `M.typeDamageGain` in `014_Boon_Advisor.lua`. A class
that deals none of the type gets only the resistance half.

## Resource boons and measured stat pools

The seed gives these effects. These are source texts, not measured refill results:

| Boon | Stated effect | Source |
|---|---|---|
| Tireless | Defeating a denizen restores 2% willpower and 2% endurance | `src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/010_Boon_Seed.lua:342` |
| Thirst for Power | Deal 10% more damage above 90% mana. It states no refill | `010_Boon_Seed.lua:336` |
| Sharp Mind | Critical strikes restore 5% mana; the echo text says 10% | `010_Boon_Seed.lua:298` |
| Indomitable | Gain 1 constitution; the echo text says 2 | `010_Boon_Seed.lua:191` |
| Elder Wisdom | Gain 1 intelligence; the echo text says 2 | `010_Boon_Seed.lua:127` |
| Strength of Lessers | Gain 5 constitution in lesserform, excluding Dragon and Elemental Lord | `010_Boon_Seed.lua:322` |
| Providence | Strength, dexterity, constitution and intelligence each +4 | `010_Boon_Seed.lua`, "Providence" |
| Legacy of Estach | "Your maximum health is increased by 20%" (legendary, no echo) | contemplated in our wades of 2026-12-19 to 22 |
| Health Reserves, Mana Reserves | "Your maximum health is increased by 10%.", "Your maximum mana is increased by 10%." (rare, 10 echoes) | the same |

**What we really got (OURS, the raw records of 2026-12-21 to 23: the jump of maximum health after GO!; a kill in the same window adds 0.6 to 0.7% through the cape):**

| Boon | Maximum health | Claims | Its text says |
|---|---|---|---|
| Legacy of Estach | +14.0%, +14.9% | 2 | 20% |
| Health Reserves | +5.4% | 1 | 10% |
| Death's Demise (first copy) | +14.1 to +17.9% | 5 | 33% |
| Indomitable (1 constitution) | +3.0 to +6.1% | 5 | - |
| Strength of Lessers (5 constitution) | +19.7% | 1 | - |

A boon of maximum health gives half to three quarters of its number. Why is not known (UNVERIFIED: a base without gear, cape and other boons). The advisor counts the measured percent as
the damage that it takes off (14.5% more health = each blow is 12.7% less of it), and a point of constitution as 20 (`M.BOON_WEIGHTS.constitutionPoint`; 5 until 2026-12-24).

`raw/help/4.20_character-statistics.txt:13-16` relates constitution to maximum health and endurance,
and intelligence to maximum mana and magical damage. It gives no amount of health per point.
Its lines 31-32 also warn of diminishing returns. A fixed health formula is **UNVERIFIED**.

The recorder now measures pool minima and combat seconds below 90% per ripple. At each kill,
Tireless's useful capacity is `min(2, 100 - percent at the pre-kill prompt)` for each of willpower
and endurance. The difference from its stated 2% is waste. This is an estimate from available
samples, not a captured restoration. Several kills before a prompt share a sample. Mana records
the deficit only; Thirst for Power supplies no refill to model. Strictly below 90% is exposure,
not exact Thirst downtime: exactly 90% also fails the boon's stated above-90% condition.

**A stat boon (Indomitable, Strength of Lessers) raises the maxima at the next ripple's GO!, not at the claim.** OURS, 2026-12-21: claimed at
09:52:29.884; STAT at 09:52:30.019 still showed 55340 endurance; `maxep=57350 maxhp=21523` (was 55340 / 20738) at 09:52:41.963, 2 ms before `GO!`
(`(ECHO) Indomitable`, Runewarden). Death's Demise does change maximum health within 2 s of its claim.

Confirmed claims record maximum health, mana, willpower and endurance before the command, at
the next vitals after the claim line, and (since v4.7.808) after the next GO!: at the first vitals until 2026-12-24, 2 s after it since
then, because the new maximum comes 0.70 to 0.86 s after GO! (OURS, 4 of 4 records of wades 215 and 216). Until then Strength of Lessers read "+0 health". Analysis
uses only the last one, and leaves out a maximum that did not change. It excludes overlapping claims and class changes. It measures every positive-stat
boon named in the seed, by class and boon. For boons that change several stats, change per point
means one point of all those stats together. The cape and other percentage-health boons can still
change maximum health in that same window. A causal stat-only effect is **UNVERIFIED**.

The boon screen uses these measured medians and the current GMCP maximum. Without observations it
says `health per point: not measured yet`, or `no data yet` for resource exposure. Scores stay as
they are. See `.claude/projects/mnemosyne/10-wade-log.md`, "Resource pools and stat claims", for
fields, coverage, denominators and echo increments.

**UNVERIFIED:** no action refusal for insufficient willpower or endurance was found in `kb/raw`
or `kb/afflictions`, including `kb/raw/help`. No refusal trigger was added. The next live check
must capture those lines and verify the vitals/kill/claim ordering before treating estimates as
exact refill or isolated health gain.

## Seasons

- **Season 3 starts with the reset of the rankings "shortly after Serenade on December 19th GMT", the evening of Friday 2026-12-18 in North America**, with the new
  Mnemosyne content. **CONFIRMED (announcement)**: `kb/raw/announcements/announce_5871_2026-12-11.txt` (Herald Edra, 2026-12-11). Earlier: the maintainer's word,
  2026-12-03 ("on the 18th of December Season 3 of the Mnem is coming out so there will be new boons and boons that change"). The Season 2 board is kept in its
  final state; the top 3 runs get an honours line; **a run still active OR stilled at the reset is ended at its current floor**. The post of 2026-12-01
  (`announce_5858_2026-12-01.txt`) says: "an entirely new boon archetype".
- Our code counts the season from 2026-12-19 00:00 GMT, the start of that day of the game (`SEASON_STARTS`, `mnemosyne/007_History.lua`). The HELP
  does not say the hour of Serenade, and "shortly after" is not a number, so the minute is **UNKNOWN**; the player can set the season (`mnem season`).
- The boons we know are Season 2 boons. **INFERRED** from the same words. When Season 2 began is **UNKNOWN**, so every climb in our history is
  counted as Season 2.
- What changes, and whether a season keeps any boon, a recipe or a conflict as it was: **UNKNOWN** until the day. How our code finds a change,
  and the checklist for the day: `.claude/projects/mnemosyne/06-history.md` ("Seasons and the change detector") and
  `docs/plans/mnemosyne-season-3.md`. File the game's own text about the season in `kb/raw/` and replace this list with it.

## The free battlerage charge and indifference (2026-12-21)

- **The GMCP defence `freerage`** is added when a free battlerage is banked and removed with its use (OURS, the
  maintainer's wade record of 2026-12-21, 150 added and 149 removed, read by a review; the record is not in `kb/raw`).
  Confidence: SINGLE.
- **Indifference** (AFFLICTION SHOW, `kb/raw/live/affliction_show/indifference.txt`): no battlerage can be used and
  none builds up. The game refuses with "You feel so indifferent to the rages of battle that you cannot use that
  ability." (`kb/raw/logs/2026-12-07_soldier-osterrych-death.txt:230`; 7 of them there, each with indifference in
  the prompt). The Apathetic ripple gives it for the whole ripple (`kb/raw/live/2026-11-23_mnemosyne-affix-library.txt:7`).

## Tagged boon lines (2026-12-10)

Source: our own client, Leviticus. The raw file preserves one clocked occurrence
from each profile death log. These are the TASK L mappings supplied by the lead,
checked against the death logs and boon holdings in `../boon-review/boon-lines.html`.
The recorded words are evidence of the line; the attribution is the lead's mapping.
Ankh's Blessing is PROBABLE because another vitality source prints the same words.

| Boon | Verbatim game line | Filed source |
|---|---|---|
| Master of Harmony | Your victory conjures a shell of absolute serenity about your body. | `kb/raw/live/2026-12-10_boon_lines.txt:10` (2026-12-03_194152.txt:108) |
| Tireless | Your kill infuses your bones with vigour and vitality, your mind and body refreshed for the next hunt. | `kb/raw/live/2026-12-10_boon_lines.txt:14` (2026-12-03_194152.txt:106) |
| Expansive Mind | Your triumph instills you with greater reserves of mana. | `kb/raw/live/2026-12-10_boon_lines.txt:18` (2026-12-03_194152.txt:105) |
| Bodybuilder | Your triumph instills you with greater reserves of health. | `kb/raw/live/2026-12-10_boon_lines.txt:22` (2026-12-03_194152.txt:107) |
| Rage-Fuelled | Triumph suffuses you with incredible rage. | `kb/raw/live/2026-12-10_boon_lines.txt:26` (2026-12-03_102442.txt:882) |
| Shattered Glass | A magical shield springs up around you in the wake of your triumph. | `kb/raw/live/2026-12-10_boon_lines.txt:30` (2026-12-03_141240.txt:1502) |
| Dulled Senses | You simply ignore the blow, dulled to the pain as you are. | `kb/raw/live/2026-12-10_boon_lines.txt:34` (2026-12-03_102117.txt:56) |
| Miracle | As if by miracle, you lift another affliction from yourself. | `kb/raw/live/2026-12-10_boon_lines.txt:38` (2026-12-07_095040.txt:918) |
| Ankh's Blessing (PROBABLE) | A pleasant warmth fills your belly as your vitality increases significantly. | `kb/raw/live/2026-12-10_boon_lines.txt:42` (2026-12-07_090217.txt:46) |
| Flow State / Serpent's Grace (shared line; 10% dodge of denizen attacks, `highlighting/082`) | You effortlessly evade the efforts of an haruspex of Life. | `kb/raw/live/2026-12-17_flow-state-dodge.txt` (the maintainer's paste, a Bard in a wade; also `kb/raw/logs/2026-11-20_mnemosyne-nightmare-death.txt:93`: "...of a manifested nightmare.") |

The exact whole-line triggers are `mnemosyne/133` through `141`, in the same
order as this table. `020_Wade_Log.lua` tags them in `R.BOON_LINES` and records
individual lines per ripple held. Ankh counts only from GO through the
`R.ANKH_WINDOW = 5` seconds in that file; this is an attribution rule, not a
measured game cooldown. It can still include vitality from another source inside
that window. Miracle uses the common Mnemosyne folder for all classes.

`tools/check_boon_lines.py` checks the registry, trigger calls and raw patterns.
Necrotic Aura, Full Mettle Alchemist and Timequake have old trigger comments
claiming captures but no matching line found in `kb/raw/` or the profile's death
logs. They are UNVERIFIED here and listed in `R.PROC_UNCAPTURED`, alongside the
inferred Evocation of Water and Air lines. They are not counted until filed.

## BOON CONTEMPLATE answers only for the boons on the current offer

Source: the maintainer, 2026-12-17: "I think we can only fill the boons that show up in boon options", after `mnem boonfill all` at a boon
screen. **CONFIRMED (live, his paste)**: every contemplate came back "You consider for a time, but no information comes to you on such a boon."
**OURS** (read from his profile): 0 boons contemplated in that hour, 121 names marked unknown (Mental Stimulant, Oakskin, Fluid Form, Iniquitous,
Morudai, Disembowel, Acidbreath, Frostbite, Aarashi Tactics and others). So the line means "not on offer now", never "a wrong name". Inside a wade
is necessary (`mnemosyne-entry.md`), not sufficient. A boon's text, rarity and recipe can be read only when the game offers it; the catalogue
therefore cannot be completed before a season starts, and 118 boons have only the seed's text (`docs/plans/mnemosyne-season-3.md`, step 3b).

## The mantle of the Hunter's Avatar: one cure on a beat of 16 s

Source: `kb/raw/live/2026-12-21_splendour-cards-mantle.txt`. **OURS**, one Runewarden wade of 2026-12-21, 10:20 to 11:59. The maintainer: it "should be highlighted and tracked and timed to
identify the cooldown".

- "Your mantle of power flares about you, annihilating the impurities of form." 80 flares. Each of the 79 gaps is a multiple of 16 s (the
  shortest 15.9 s, the farthest from its multiple 1.5 s). CONFIRMED (count).
- Each flare cures ONE affliction, also a broken limb, cracked ribs, aeon and voyria. In two flares GMCP took two away at once; the second had its
  own cause (we writhed free; an epidermal salve). Which one it takes is not known.
- **A beat with nothing to cure is silent**, so the gap between two lines can be long (784 s once) and is no cooldown.
- Code (v4.7.789): trigger `mnemosyne/158`, `M.onMantle` and `M.mantleNext` (004). The line is marked as a cure with its number and the beat, and
  `mnem status` shows the seconds to the next one.

## Splendour, Miracle and Oxygenated: the FITNESS pair

FITNESS cures only asthma, and Oxygenated ("You are immune to the asthma affliction.") ends asthma. So for a class whose cure is FITNESS, Splendour and
Miracle do nothing while Oxygenated is held (`kb/afflictions/class-cures.md`, "Splendour": 7 FITNESS, no heal). For Miracle it is INFERRED from its
text. Code (v4.7.789): `M._fitnessPair` (014) marks Splendour or Miracle as doing nothing when Oxygenated is held, and tells it on Oxygenated's row.

Rarities by the game's own list that day (same source): Lady Luck's Legacy and Mana Powered legendary; Splendour, Luck of Spades and Oxygenated rare;
Homebound uncommon (our seed said rare).

The BOONS list (OURS, 2026-12-22, ripple 53): a boon from a shrine has the rarity word "divine" there, while the shrine's preview calls the same boon "legendary".
A long list stops at "[Type MORE if you wish to continue reading. (88% shown)]" (58 boons); MORE shows the rest.

Hammer and Nail with the Lupus shrine (OURS, 2026-12-22): the Sowulu rune on the ground flares on CLAW too. "You rake your claws across Ramean, the Arcadian
gatekeeper, ..." (2930 physical cutting), "Your sowulu rune flares in a flash of earthen magic, causing ethereal nails to strike at Ramean, the Arcadian gatekeeper." (90 physical
cutting), "Balance used: 0.9s."

## Crystal Blue Protection: a barrier that is gone at once

Source: `kb/raw/live/2026-12-22_prismatic_barrier.txt`. **OURS**, two Runewarden wades of 2026-12-21 and 2026-12-22, ripples 40 to 64. The boon: "Upon killing a denizen, you have a 10% chance of
gaining the prismatic defence for 5 seconds."

- 87 barriers in 871 kills, 10% as the boon says, each right after a slain line. CONFIRMED (count).
- **None lasted its 5 s: 0.00 to 0.46 s, median 0.06.** PLAUSIBLE cause: our own commands. HELP 19.10.3 (the Lasallian lyre, the same barrier): "What you can do while in one is severely limited", and its list of what is
  allowed has no attack, no item and no cure. In 86 of the 87 our `put gold in tophat` was on its way when the barrier went up (in 59 of the 87 our record shows no command sent while it was up). UNVERIFIED: that it stays up when we send nothing.
- **More records, the same (OURS, 2026-12-24): 154 barriers in 7 records of a Runewarden (110) and a Serpent (44), median 0.063 s, longest 0.46 s.** It was on 4 screens of
  3 wades in season 3 and taken 3 times, each time as a step toward Mirror Calm.
- So for us the boon does nothing today. To use it we would have to stand still for 5 s after one kill in ten: no attack, no gold, and probably no cure. Not built.
- The advisor (014 `LITTLE_USE`, 2026-12-24): as a first or second step toward Mirror Calm it has only the points of that step, and band 0.5. The pick that COMPLETES the combo keeps all.
- "You may weave another barrier of prismatic light about your person." is the end of the barrier's cooldown, 2.0 to 3.0 s after the loss (87 readings). Trigger `highlighting/085` marks it.

## Mind Palace: our first attack ends the curseward

The boon: "While protected by a curseward, you are immune to mental afflictions." **OURS**, the Serpent wade of 2026-12-24 (raw record `2026-12-24_144354_Serpent.log`, 54 cursewards).

- **Our own first attack ends it, 54 of 54:** "The ward against curses surrounding you fractures as you disrupt it." (CAPTURED), a median 0.17 s after we came into the next room; once by a bite at a denizen that was gone already.
- CURSEWARD costs 4.50 s of equilibrium BASE, 3.4 s OURS, and 250 mana. Cast before the sweep's next step it held that step: 130 to 205 s of a wade of 2,644 s [checked: r-20261224161855-b1dfcd2e].
- "Warded from intrusion, your mind repels the mental malady." (CAPTURED) came 16 times under 4 of the 54, 12 of them in one visit in which two vampires held us and we could not swing.
- So LEVI does not cast it by itself any more (it did from v4.7.696 on), and the advisor (014 `LITTLE_USE`) gives the boon no points. By hand it helps only in a fight in which you do not attack.

## Five boons of 2026-12-22: Pure Harmony, Arbiter of Justice, Soulbleed, Font of Creation, Sin Eater

Source of the texts: `kb/raw/live/2026-12-22_divine_boons.txt`, pasted by the maintainer. BASE. Which shrine offers each one is not in the paste, and none of their fire lines is captured.
All counts below are **OURS**: the three raw records of the Runewarden wades of 2026-12-21 and 2026-12-22 (ripples 17 to 65).

| Boon | Rarity | What it means for us |
|---|---|---|
| Pure Harmony | legendary | Master of Harmony gives the same bubble for 5 seconds and says "This can only occur once every 10 seconds."; Pure Harmony gives 10 seconds and names no such pause. 525 of our 871 kills came within 10 s of the one before. What the bubble of serenity does is NOT known: no capture |
| Arbiter of Justice | divine (the paste said legendary; the tracker, 2026-12) | Works by itself, once in 5 s. The size of its damage is not known |
| Soulbleed | divine | Fires on each kill, so it needs 2 or more denizens in the room. Its damage, and if a denizen that it kills erupts too, are not known. Under Haemophiliac each kill gives us about 4,100 bleeding (`mnemosyne-affixes.md`), so a chain of kills is dangerous there |
| Font of Creation | divine | **Do not take it.** Our mana becomes our life, and FOCUS, clotting and attacks spend it. In the tower we had 11,893 maximum mana against about 27,000 maximum health, and our mana fell to 338 and to 612. INFERRED from its text: damage that is not a denizen's (bleeding, the ceiling) still takes health |
| Sin Eater | divine | 1.97 afflictions at each of 3,533 attacks, so +20%; 0.72 without insomnia, deafness and blindness, so +7%. UNVERIFIED if the boon counts those three |

Code (v4.7.819): the advisor blocks Font of Creation by its text (`mnemosyne/014`), and a shrine whose preview shows a boon that endangers us (mana is life, no more walking, an equilibrium lock) gets a warning (`mnemosyne/004` `M._shrineWarn`), because SHRINE SANCTIFY takes all its boons
(INFERRED, live check 774). Held all the same, `ataxia_manaIsLife` (`basher/016`) gives every escape and wait the lower of our two shares (a rule that heals health reads health only), and `ataxia_fontLines` (`misc_scripts/004`)
puts mana first and the mana line at 90. Its limits: the dying-fast alarm measures falls of health, so it can be blind to damage on mana; after a restart in the tower nothing of this works until the BOONS list; one blow is still compared with that share of our maximum HEALTH, which is too kind when the mana pool is the smaller one; and FOCUS and clotting are not held back.

**Ultimate Wounding (a shrine to Apollyon, "divine"), v4.7.847.** "When you would take damage, you will instead receive a grievous wound. Your constitution is reduced by 7." (OURS, the preview of
2026-12-23 17:06:01 at ripple 51; it was rebuked. The tracker author's paste of 2026-12-21 says 5 and "legendary".) Our health then does not show the danger: every escape and the panic floor read health. The cure is health applied to the torso
(`kb/raw/live/affliction_show/grievouswounds.txt`: "even the most stalwart adventurer will succumb to enough of them"). NOT KNOWN: how many wounds kill, and if the salve keeps up; so nothing proves the boon bad.
Code: no TAKE line and no DO NOT SANCTIFY; one plain line says why, and autopick waits for the player (`mnemosyne/004` `M._shrineWarn`, `mnemosyne/014` `woundsForHealth`). No escape counts wounds yet (13-boon-use, GAP).

**"divine" scores as legendary.** The maintainer's paste shows the word in the boon's own text, while the preview of the Lupus shrine said "legendary" for boons that the BOONS list calls "divine".

## Cavalry, and a mount that is left behind

"When you are mounted, you deal 10% more damage." Its echo: 20%. (OURS, the boon screens of 2026-12-22.) The older text also gave 2 celerity and took normal walking away; the screen of
2026-12-22 says neither. Raw lines: `kb/raw/live/2026-12-22_urn_and_whistle.txt`.

| Fact | Source |
|---|---|
| In the saddle the mount is in the room list of each new room within 1 ms | OURS, 1,353 room changes in three records of 2026-12-21 and 2026-12-22 |
| On foot it does not follow. A tumble, a fall or a drag out of the sky leaves it where it is, until we come back to that room; at the end of a ripple it has come to the landing by itself (10:15:36 on 2026-12-21) | OURS: of 1,451 absences that ended, all but three took at most 27.6 s; the three took 49, 232 and 885 s |
| Left in the sky, it never came back, not at the end of a ripple either: no owl from 09:27:37 to 10:32 | OURS, 2026-12-22 |
| While it is in the room and we are on foot, the server's curing sends VAULT by itself, at no balance cost with the mithril spurs | OURS, 207 `[Curing]: VAULT` lines |
| **RUB URN brings the same mount, with the same id, at once and from any place: 2.0 s of balance.** It worked from Mhaldor while the owl was "at a place beyond your perception" | OURS, 2026-12-22. Inside the tower: UNVERIFIED (live check 846) |
| WHISTLE MOUNT: 4.00 s of equilibrium, same continent only | BASE (`kb/raw/abadmin/riding_whistle_1508.txt`); 3.40 s OURS, and from Mhaldor it did not bring the owl |
| Riding costs something on ice: "Your mount slips and falls on the ice as you try to leave.", 24 times in 38 s on 2026-12-21 | OURS |

LEVI calls the mount by itself while Cavalry is held (v4.7.820): `.claude/projects/basher/README.md`, "The owl".

## Physical Stimulant: a health sip that cures (OURS, 2026-12-22)

Text: "When sipping health, you will cure yourself of a random affliction. This effect can only occur once every 10 seconds." It is the free boon of
Elixir Addict + Healing Metabolism + Tainted Grail.

- **Fire line:** "The health elixir drives afflictions from your body.", between "You take a drink from a stone vial." and "The elixir heals and
  soothes you." (`kb/raw/live/2026-12-22_physical_stimulant.txt`). It comes with nothing to cure too: the cure's own line follows only when it
  took something.
- **Rhythm:** no cure came within 9.4 s of the last one. The server's sips come each 4.5 s (OURS), so by itself the cure comes about each 13.6 s.
- **Worth:** the line came 55 times in the ripples 66 to 75 of one Runewarden wade, and 9 of them cured something: about 1 cure a ripple. The server
  sips by health, not by affliction. `M._stimSip` sips when two curable afflictions are on us in a fight, one with nobody here (v4.7.822).
- **Elixir Addict**, its last part in that wade: "Your health and mana elixirs are 20% more effective but you gain no health or mana from moss or
  potash." The server stops eating them by itself (Changes of 2026-01-13), so LEVI does nothing.
- **Mental Stimulant** should do the same with a mana sip. Its line is not seen yet, so LEVI does not use it.

## Willpower and endurance boons: little use with the regeneration artefacts (OURS, 2026-12-22)

The maintainer, of Yggdrasian Reserves (its parts: Algiz Protect, Berkana Surround, Good Jera): "this would be good for others without our artefacts but we rarely need
willpower or endurance ever." The game's text on the screen: "Your maximum endurance and willpower are increased by 20%."

- **Measured (OURS, Runewarden, all vitals rows of the five records of 2026-12-21 and 22):** the lowest endurance was 60.6% and the lowest willpower 67.4%. No row was under 50%. We wear a Band of
  Tenacity and a Circlet of Determination (both level 2) and the Sash of Eternal Battle (33% less endurance drain). Other classes and players without these artefacts: UNVERIFIED.
- **The advisor** (`M.poolIdle`, `mnemosyne/014`): Yggdrasian Reserves, Ancient Will, Master of Soul, Tireless, Wisdom of the Ox and Strength of the Megalith are "little use" (band 0.5, 0
  points) for a player who owns `endurance_regen` / `willpower_regen` of level 2 for each pool that the boon fills. Restoration at full health stands above them (band 0.75). Parts of a combo whose reward is one of them earn no combo points. Everyone else keeps the points.
- Not in the list, because they do more: Drunken Stamina (10% resistance), Resourceful (class resources), Berkana Surround itself (5% off mana costs too), Obligate Carnivore (food).

## Inevitable End: critical hits on bosses (OURS, 2026-12-22)

"The Lord of Oblivion extends to you the ability to critically strike against otherwise immune denizens, but only at the lowest level." Rare, Offence, no echo
(`kb/raw/live/2026-12-22_inevitable_end.txt`). The maintainer: "this boon is very significant for dps. Should be weighed higher."

- **The immune denizens are the bosses.** CONSIDER said "It cannot be dealt a critical strike." for each boss in our records, 7 of 7 (six bosses), and for no other denizen there. 301 hits of ours on them had 0 critical hits;
  on the other denizens 37% to 72% of the hits of a record had one. CONFIRMED (count).
- **MEASURED (OURS, 2026-12-22 17:52:28 to 17:53:14, record `2026-12-22_165823_Runewarden.log`, ripple 15, Ironbeard, 46 s):** 68 critical hits on the boss, every one "You have scored a CRITICAL
  hit!", the lowest level, although CONSIDER still said "It cannot be dealt a critical strike." A plain sword cut did 740 on average and a critical one 1,512 (x2.0); the shield 385 and 801 (x2.1). The
  damage was 44,048, of which 30,428 was critical: **+53% damage on the boss** against the same hits without critical hits. One boss, Runewarden (Sword and Shield).
  Yesterday's Ironbeard boss (ripple 25, 2026-12-21, without the boon) took no critical hit; as a visitor in ripple 23 of the same wade he took them at every level. So the immunity belongs to the boss of a ripple, not to the name.
- The estimates before it: 51% (critical chance x the attacks' share of our damage), then "13% to 42%" from a review; the first one was close.
- **Boss ripples are every fifth ripple and take long:** 5,165 s of 18,488 s (28%) in the five records of 2026-12-21 and 22 (14 boss ripples, 54 others), and 1,565 s of 3,215 s (49%) in the wade from ripple 65 to 75. These are the seconds
  of the whole ripple, waits and escapes included.
- More critical CHANCE helps there too while we hold it; more critical DAMAGE level (Borrowed Power, Worldreaver) does not: the level stays the lowest.

The advisor: `STRONG_PICKS` (+50, band 3) in `mnemosyne/014`. On the screen of ripple 10 it stood at 27, third; with the 50 it is first, above Argent Scales (67).

## Inhibitor

"Your attacks have a 5% chance to inhibit a denizen's healing. This may only occur every 5 seconds." Uncommon, Utility, five echoes, new in Season 3. **CONFIRMED
(live)**, `kb/raw/live/2026-12-23_inhibitor.txt`. Worth little: denizens healed 461% of one denizen's health over about 1,200 denizens (OURS, [denizen-behaviours.md](denizen-behaviours.md)).

## Boon rerolls: when we get one, and when one pays (OURS, 2026-12-21 to 23)

Source: our raw wade records and decision logs; selected rows in `kb/raw/live/2026-12-22_boon-rerolls.txt`. The rule: HELP 14.12.

- **The gain.** One for every five ripples done. The line `A fresh eddy of possibility coalesces - you have gained a boon reroll.` comes at the end of ripple 5, 10, 15 ...,
  just BEFORE that ripple's boon screen, so it can be used on that screen. Three is the most we can hold. **At three no line comes: the gain is lost** (ripples 20, 25 and 30 of the
  Runewarden wade of 2026-12-23). The boon Lady Luck's Legacy adds one by chance on entering a ripple (`With a stroke of luck, you gain a free boon reroll!`, then the line above).
- **`BOON REROLL`** costs no balance. It answers `The echoes of power shimmer and reform.` and prints a whole new set. The screen's footer says how many are left, and has no such row at 0.
  With none left: `You have no boon rerolls remaining.`
- **The second pick.** After ripple 5, 10, 15 ... a screen has five options beside Restoration at most, and two picks. **Claim the good one, then reroll: the new set is full again, and one pick is left**
  (2026-12-22 10:06:12 to 10:06:45).
- **When it pays.** 403 of our screens with band rows (2026-12-08 to 23; bands: `docs/plans/boon-bands.md`). A new set has a better best option than:

| What we have | Better in | Rule (`mnemosyne/014` `M.rerollAdvice`) |
|---|---|---|
| a best option of band 1, "other" (22% of the ordinary screens) | 88% | reroll; with one left only under 50 points |
| of band 2, an immunity (11%) | 72% | reroll with two or more left |
| of band 3, defence (47%) | 43% | keep |
| the second pick of a boss screen, any | 77% | reroll when it is under band 3 |

- **What it is worth.** Simulated on those screens, 35 ripples: never rerolling loses 4 gains and leaves 3 unused; rerolling each band 1 set uses 6, and the mean pick goes from 2.95 to 3.23 bands.
  The bands are the maintainer's order of kinds, so this measures his order, not the depth of a wade.
- **What keeps a set:** the boon that would be claimed is defence or better, fits our class or completes a combo; or the rarity of an option was not read. Not known: whether a new set keeps what a
  wade stone did to the screen.

## Negotiator: a second pick on every fifth claim

"Every fifth boon you select will grant you Prospero's Fortune, allowing you to choose a second one." (the game's text, 2026-12-23, `kb/raw/live/2026-12-23_negotiator.txt`.)
**CONFIRMED (OURS, the wade journals):** two wades with claims after it, 15 of 15 second picks at the 5th, 10th, 15th ... claim after Negotiator, and a second pick counts as a claim too.
5 more boons from ripple 12 to 31 (2026-12-04), 10 more from ripple 14 to 47 (2026-12-11). The older texts ("5 additional rerolls when claimed", then a reroll for each
boon, then Renegotiate in every offering) are gone: the text of today names no reroll.

## Cataclysm: the boon of a shrine to Artemis

"You will periodically erupt with flame, dealing a burst of fire damage to all denizens in your location." Divine, Offence, no echo; the only boon of that shrine.
Source: `kb/raw/live/2026-12-23_cataclysm_artemis.txt`, OURS (Serpent, 22 eruptions from 15:32 to 16:01, after the shrine of ripple 25).

- **The beat is 25 s and starts at GO!.** CONFIRMED (count): the first eruption came 25.1 to 25.3 s after GO! in five ripples, the next ones 25.1 to 25.3 s apart (or twice that: one was not seen).
- **Damage:** 11,635 to 17,152 with no critical (4 hits, on different denizens); 24,710 as a critical; 40,248 to 51,888 as crushing criticals. It can be a critical hit, so boons for criticals count for it.
- **It does not wait for a target:** 13 of 22 eruptions came with no denizen in the room (its last list, less the slain, was empty). A crowd is not measured.
- **The slain leave the list first:** in 5 of the 9 eruptions that hit, `Char.Items.Remove` of a denizen it slew came 0 to 7 ms before the line (one was a boss, Giacinto, at 16:00:25). A count of the room at the line is wrong then.
- LEVI marks the line in the divine pink and says when the next comes (trigger `mnemosyne/173`, v4.7.835). It does not wait for an eruption.

## One-way conflicts

A boon's `Conflicts With:` line names what THAT boon keeps off later screens. The other direction needs the other boon's own line.
Source: OURS, 6,739 boon screens of 216 climbs (the offers after a claim, against the number that the boon's overall rate gives), and a player's advice of 2026-12-23.

| Held | Boon | Offered after it | Expected | Whose line names the other |
|---|---|---|---|---|
| Self-Preservation | Careless Whisperer | 8 times in 6 climbs, claimed in 3 | 3.8 | only Careless Whisperer's |
| Careless Whisperer | Self-Preservation | 14 | 24.2 | the same |
| Careless Whisperer | Truther | 1 | 21.9 | both |
| Truther | Careless Whisperer | 0 | 4.3 | both |

- **CONFIRMED (count):** Self-Preservation does not keep Careless Whisperer off (one of the climbs is in Season 3, 2026-12-21). Truther and Careless Whisperer keep each other off.
  The one offer against that rule, and one of the claims of Careless Whisperer, are in a record that joins two climbs (it claims Careless Whisperer twice), so they prove nothing.
- **CONFLICT, open:** the advice says that Careless Whisperer takes Self-Preservation out of the pool. In Season 2 it still came 14 times, and the game took both claims of it that we made (climbs 6 and 40 of `wades.db`). In Season 3 we have too few screens after the claim to tell.
- **It may change:** an Achaean developer said on 2026-12-23 that these conflicts can be removed. LEVI uses the game's own line, and reads a boon that has one again after a day.
- **What to do:** Self-Preservation first, then Careless Whisperer. Self-Preservation is a part of Steel Soul.

## The Soul boons: 60 seconds without one damage type

"Gain immunity to <type> damage for 60 seconds at the start of each new ripple." Each is given by its three parts. The share of ALL the damage we take that each one stops, in percent.
OURS, ten raw records of 2026-12-21 to 23 (Runewarden and Serpent, 158 ripples); ripples in which that Soul was held are left out. Few ripples past 40.

| Soul | Type | 1-10 | 11-20 | 21-30 | 31-40 | 41-50 | 51+ |
|---|---|---|---|---|---|---|---|
| Steel | physical | 31.5 | 28.9 | 23.3 | 21.2 | 7.4 | 0.2 |
| Flame | fire | 2.4 | 1.7 | 3.0 | 2.6 | 5.2 | 5.3 |
| Frost | cold | 0.4 | 1.6 | 0.4 | 1.9 | 1.6 | 0.7 |
| Lightning | electric | 0.5 | 0.3 | 0.6 | 2.8 | 1.7 | 1.4 |
| Psychic | psychic | 0.1 | 1.1 | 1.6 | 2.8 | 2.4 | 3.3 |
| Vapour | asphyxiation | 1.2 | 1.1 | 0.5 | 1.9 | 4.6 | 0.0 |
| Venom | poison | 1.0 | 1.5 | 1.7 | 3.5 | 0.0 | 0.2 |
| Arcane | magic | 0.9 | 1.1 | 0.3 | 1.0 | 2.8 | 0.4 |

- **Steel Soul works as it says. CONFIRMED (count):** held from ripple 46 of one climb: 0 physical hits in the 60 s after GO!, 404 after them.
- **It does not stop most deaths:** 2 of 13 deaths in these records came in the first 60 s. So the advisor caps its points.

## Fae-Lapse: what the amnesia does to a denizen

"There is a 10% chance you give the denizen you are attacking amnesia. This may only occur every 5 seconds." (Season 3; legendary; four echoes.)
The line: "<name> blinks his eyes as he forgets what he was doing." It ends with "<name> shakes his head, clearing his amnesia.", 2 to 4 s later (4 seen).

- **It holds the next hit back. CONFIRMED (count, OURS, ten raw records of 2026-12-21 to 23):** time to the denizen's next hit on us, 6 s at most: 2.68 s after a proc (29), 1.60 s after a plain attack of ours in the same rooms (662).
  Difference 1.08 s, p 0.001 (permutation). Within 2.2 s it hit us 45% of the time after a proc, 77% after a plain attack.
- **It is not one hit for each proc:** about 0.6 (INFERRED: 1.08 s of a blow every 1.8 s). An imp guard hit on time, 2.0 s after the line (2026-12-23, 16:20:35).
- The advisor scores the share of hits that this stops as it scores resistance to all damage (v4.7.838). Its rarity counts in neither order: until 2026-12-24 the legendary band left
  the +40 out and kept the -40 (Serpent 4/-35, now 4/5; Runewarden 4/-17, now 4/23).

## Four effects with a number of our own (OURS, 2026-12-24)

- **Flow State and Serpent's Grace ("10% chance to dodge denizen attacks outright"): 7.7%.** 233 of 3,021 attacks in 29 ripples of one Bard wade with Flow State (`tools/wade_stats.py`
  `dodges`). The base is every hit that landed, a burn tick too, so it is a floor. Serpent's Grace has no count of its own. The report's "dodged 0 of 1213" for it was false: that
  wade (207) ran on client 4.7.665, and the line is counted since 4.7.730. The advisor: 69 points, only for a class with the defence (Serpent, Bard, Jester).
- **The Human Spirit ("Critical strikes restore 2% of your health"): it heals 16 to 31% of the damage we take.** Health that really came back, overheal left out, raw records of
  2026-12-22 and 23: Serpent 16% (41.6 of 266.7 health bars) and 19% while held, Runewarden 23% (30.2 of 130.8) and 31%. No crit, no heal: nothing on a boss without Inevitable End.
  **No survival gain is seen:** 54 wades held it, with 1.02 times the wade ends that their depth and class expect. So 18 points, and never above a physical resistance. Healing Metabolism
  (up to 12% by the same count, wade ends 0.98 in 28 wades): no change.
- **Furious Speed: its 20% resistance holds 60 s of a ripple, and 35 to 38% of our damage comes in them at ripples 1 to 40, 26% at 41 to 50, 12% deeper** (the table of the Soul boons, all types
  together). The advisor gave it 180 points at each depth; now 67 at ripple 1 and 21 from ripple 51. Wade ends while held: 1.00 of the expected number (22 wades).
- **Icosse's Favour ("Begin each ripple with 8 reflections"): our first attack ends them all.** Wade 213 (Runewarden), ripples 61 to 76: gone 0.10 to 1.98 s after they came in 16 of
  16 ripples ("All your reflections wink out of existence!"), and 5 or 6 of 128 took a blow. Offered 126 times, taken 9 times. The advisor: 0 points, band 0.5. INFERRED, not seen:
  Ashaxei's Mirror ("gain 1 reflections") has the same fault.

## Shattered Glass: the attacks that its shield wastes (OURS, 2026-12-23)

The maintainer: "the purpose of this boon is how many times a MOB had to waste an attack razing our shield". Text and lines: `kb/raw/live/shattered_glass_2026-12-23.txt`.
Season 3 dropped the bleeding from the text.

| How its shield ended (68 shields, 2 wades: 56 as Serpent, 12 as Runewarden) | Count |
|---|---|
| Our own attack dropped it | 33 |
| Ran out after 3 s | 21 |
| **A denizen razed it** | **10** |
| We walked | 4 |

- 3 more blows were struck in vain, so **13 attacks wasted on 68 shields: 0.19 a shield**. A shield comes with 83% of our kills (13.05 of 15.74 a ripple).
- **A raze costs the denizen its whole attack. CONFIRMED (OURS)**: 21 razes on any shield. In the 16 by a denizen alone of its name in the room, its next blow came
  1.45 s or more later. In the other 5 a blow came in the same instant, and 2 or 3 denizens of that name stood there.
- Two other razes are on file, both of firestorm elementals ("exploding your magical shield", "Your shield breaks into shimmering shards"); they are counted too.
- For a Serpent that is 2.3 attacks a ripple, 4 to 6% of the hits that we take (which ripples are counted moves it). Small sample: each wade adds to it from v4.7.840 on (`Shattered Glass wasted`).

## Homebound: the ride, measured (2026-12-24)

Read in our raw wade records of 2026-12-21 to 23 (OURS, Runewarden).

- 8 rides sent, 6 landed: 2026-12-21 11:54:54; 2026-12-22 09:36:30, 09:59:00, 10:08:35, 16:20:50, 16:34:03. The two that did not: 2026-12-22 10:28:46.480
  (another entry of our queue had just spent the balance; dead about 1.2 s later) and 16:42:34 (below).
- **The landing** is one packet: `gmcp.Room.Info` "Wading the Mnemosyne" first, then `Running queued free command: LVMOVE`, the room, "You see a single exit
  leading down.", the whinny line and the "burden and pain" line, the last ones 4 to 7 ms after the room message.
- **The holding room is "Wading the Mnemosyne"** and has one number for a whole wade (506 room messages, 4 numbers; no other room had the number in the same
  wade). In another wade the same number can be a room of the grid (70443), so only the number that this ripple's raido was laid under counts.
- **It needs balance AND equilibrium, and no stun. The refusal: "You must regain equilibrium first."** (2026-12-22 16:42:35.538, 2 ms after stupidity had spent the
  equilibrium). The game then HOLDS the words and runs them when the equilibrium is back, also into a stun, where they are lost (INFERRED: the row is cut)
  (`balance-and-queueing.md`, "Movement is one queue entry"). A refused ride is not spent: INFERRED from the boon's text ("Returning ..."), not tried.
- A raido lies on after the ripple that it was sketched in: most later sketches of a wade got "You already have a raido rune in the realms".
