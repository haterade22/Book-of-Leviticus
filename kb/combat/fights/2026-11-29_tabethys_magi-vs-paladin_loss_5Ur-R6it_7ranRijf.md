# Tabethys (Magi) vs Itkovian, a Sword-and-Board Paladin (not a Runewarden): two losses to DAMNATION

> Sources: `kb/raw/logs/2026-11-29_tabethys_magi-vs-paladin_loss_5Ur-R6it.txt` (5,198 lines, **log A**) and `kb/raw/logs/2026-11-29_tabethys_magi-vs-paladin_loss_7ranRijf.txt` (4,083 lines, **log B**); the importer's text of the maintainer's HTML exports `runewarden_sb_5Ur-R6it.html` and `runewarden_sb_7ranRijf.html`, nothing edited. Grade: ANOTHER PLAYER, seen from the VICTIM's seat: the logger is Tabethys, a Magi (her `You: Magma -> Itkovian`, efreeti and staff lines). His commands and seconds are not in a log; the prompt has no clock, so durations are line distances.
> **The maintainer's guess ("Shield and board runewarden i think") is wrong: this is a PALADIN.** The kill text is "utters a holy curse ... your soul is consigned to damnation" (A 5164-5167, B ends the same), which `.claude/classes/paladin.md:149` ("kill_message: your soul is consigned to damnation") and its DAMNATION route (paladin.md:90-135) own; the pyre line "As fire surges about the righteous Itkovian, a terrible heat fills your chest" is `paladin.md:144`'s `pyre_applied`; "A shimmering curtain of golden light sweeps over Itkovian" is `paladin.md:222`'s golden-light passive cure (15 times in A). The Deathsight line names the class title: "consigned to eternal damnation by Vanquisher Itkovian Otanthalian, Silverveil Errant" (B 450). Specialisation: sword and board (a "mithril-banded ironwood shield" in the left hand, longsword or broadsword in the right, A 118-122, 1394-1396).
> Dates: A's death is the Deathsight row "2026/11/29 16:37:54 - Tabethys has died a heretic" (B 450; INFERRED that it is log A's, SINGLE). B is a later duel with the same killer (its own list shows that row, so it is after 16:37:54; its own time is not in the file).

## 1. Who and result

- **Itkovian**: rides "Veillantif, a noble destrier" (A 2032, "Your mind feels suddenly vacant as Veillantif ... levels its gaze at you" = amnesia, A 1413), a golden eagle follows him ("rips out a chunk of your flesh", A 1456, 5139), prays "to the Bloodsworn divine" for hallowed ground (A 1383). Fights in melee, not at range.
- **A**: duel from "Itkovian arrives from the north." (1276) to **5170** "You have been slain by Itkovian." Her health bar of him: 100% (1352) to 63% (5053); she did the most damage near the end and he is not close to dead. Her lowest health was 2382h of 6280h (3510, 38%); at the death she was on 4773h (76%) and 7891m of 8562m (92%). **Neither health nor mana was low: it is an execute.**
- **B**: the same route; death at 4083. Her health at the last prompt 2059h, then "-671 (unblockable)" from her own nausea vomiting (B last rows), lowest 1221h at 3254.
- **Afflictions when she died**: A: amnesia, anorexia, asthma, blindness, burning, clumsiness, damagedhead, damagedrightleg, deafness, dizziness, pyre, scrambledbrains, slickness, stupidity (A 5167-5169). B: anorexia, asthma, blindness, burning, clumsiness, damagedhead, dizziness, nausea, paralysis, pyre, scrambledbrains, slickness, stupidity.

## 2. How a Sword-and-Board Paladin kills (ANOTHER PLAYER)

**The round** (A 1399-1403, 1448-1451; B alike): `"The blade of Itkovian is a blur as he moves forward, slicing into <limb>." -488 (physical cutting)`, then `"quickly lunges to the side, bringing his shield around to smash into your spine." -110 (blunt)` (A 28 times, B 26): "Your muscles lock in painful contractions" = paralysis. Then "moves in to engage you" (6 times). The blade slices 6.4% of a limb per hit ("dealt 6.4% damage to your right leg", A 5086) and was seen on the head 11 times, the right leg 11, the torso 4 (A rows 1276-5170).

**The shield attacks** (each one a named line of the SnB set; they match the Runewarden's shield-attack set in `.claude/classes/runewarden.md:78`, "paralysis, then asthma"):

| Line | Effect | Count (A) |
|---|---|---|
| "bringing his shield around to smash into your spine" | paralysis, -110 | 28 |
| "smashes the edge of a mithril-banded ironwood shield ... into your kneecaps" (A 1504-1506) | "You stumble clumsily off balance" = clumsiness, -161 | 21 |
| "swings his shield around, smashing your temple" (A 5127-5129) | dizziness + "Your brains feel scrambled" = scrambledbrains, damage to the head, -161 | 12 |
| "drives the edge of his shield into your throat, cutting off your air supply" (first at A 2279) | asthma, -115 | 4 |
| "ducks low and smashes his shield into your knees, causing them to buckle" (A 5093-5094) | prone, "You lose purchase on a phantom jaguar" | seen |
| "razes your magical shield" (broadsword, A 2278, 2416) / "razes your aura of rebounding" (longsword, A 1559) | strips shield / rebounding | 22 total |

**The weapon swap**: he swaps longsword and broadsword about 8 to 9 times each (A: "begins to wield an iridescent ebon steel broadsword/longsword" 8 and 9): the broadsword razes shield, the longsword carries the fire. "An iridescent ebon steel longsword flares with brilliant flame as Itkovian lunges for you!" ("Your skin begins to char from the bones" = burning; A 5090-5091) 5 times in A. This is the burning that Damnation counts.

**Pyre**: "As fire surges about the righteous Itkovian, a terrible heat fills your chest, a scorching pain that threatens to scour you from Creation." 7 times in A (first 1507), 13 in B (first 180). `pyr` stays in her prompt from A 1509 to the death at 5167 and from B 185 on: **she never cured it** (no `RIFTEAT CUPRUM` in either log; scope: both files).

**The limb route**: leg slashes (-488) with a shield hit to the knees give prone and `rl2`; the head is prepared last. In A the head tag first shows at 5130: "slicing into your head ... 6.4%" (5121-5123), "smashing your temple" (5127), then 5130 `🤕 ... scr`. **From the head tag to the kill is 34 lines (5130 to 5164)**; in B 4015 to 4083 (68 lines).

**The kill**: "Itkovian bows his head and, in a gesture of righteous indignation, utters a holy curse upon your name. Your head spins ... the conflagration manifesting to ignite your aura. You shriek in anguish as your body is consumed by sacred flame ... your soul is consigned to damnation." (A 5164-5167; B end). Conditions on her at that moment (prompts A 5146, B last): head broken (damagedhead), pyre, burning; **no guilt and no spiritburn**. `paladin.md` gives "head broken AND two of pyre, guilt, spiritburn, or level 5 burning"; with only pyre and burning showing, the second component was **burning, probably at its top level (UNVERIFIED: the prompt shows `bur`, not the level)**.

## 3. What delays him (ANOTHER PLAYER)

- **His curing** is heavy: salve 34 + 7 + 6 + 4 (body, skin, legs, arms) in A, "goldenseal" 19, "kelp" 11, "bloodroot" 5, sapphire vial 18, glass vial 7, irid moss 13, the golden light (15), efreeti burning on him 28 ("Itkovian bursts into flame as a fiery efreeti spins into him") and he cures it. He still reaches 63% only.
- **Her shield stops his rebounded attacks**: "Itkovian's attack rebounds off your magical shield." 16 times (A); he razes it with the broadsword (22 times). The shield broke 3 times in A (A "magical shield ... shatters" lines).
- **She cured paralysis each round** (magnesium, A 1406-1407, 5108-5109) and stood back up; the pressure needed all of the spine, knee and temple hits together.
- **He hits her head last, not early**: head hits happened (11 slices), but the head tag came only at A 5130 / B 4015. Her tree touch (8 in A) and restoration of the legs did not reach the head (no head cure line in either log: 0 matches for `RESTORATION|MENDING ... HEAD`).

## 4. Lessons

**For OUR defence against a Sword-and-Board Paladin** (and against any Paladin with Excision):
1. **Watch the head and pyre together.** The kill needs damagedhead the last 34 to 68 lines, and pyre was up from the start. Cure the head the first time it breaks ("Your mind feels suddenly dulled and slow", A 5123; B 4010) and cure PYRE with cuprum (`paladin.md` pyre cure) before the head goes: neither was done in 10,000 lines. This is the one log-supported delay: take away ONE of the two components.
2. **Burning is the second component when guilt and spiritburn are absent**: a Magi's efreeti or Serpent's own fire does not change that; his longsword flare adds burning each round. Mending to the body and shielding against the flare (his razer with the broadsword removes the shield first) are the levers; the log does not show a cured-burning case.
3. **The execute ignores health and mana**: 76% health, 92% mana at death. A defence that waits for low health will not trigger. The warning is the head tag (`🤕`/damagedhead) in the prompt.
4. **Do not rely on shield or rebounding as the only layer**: both are razed within the round (A 1559, 2278, 2416).

**For OUR own Runewarden offense** (`.claude/classes/runewarden.md:31-40, 76-78`; our SnB has a group round on `sr` and "no solo round", runewarden.md:56-57):
1. **The Paladin's shield set is the Runewarden's**: spine (paralysis), kneecaps (clumsiness/prone), throat (asthma), temple (dizziness, head damage). Our SnB `sr` round already lists "the shield attack (paralysis, then asthma)"; the kneecap and temple strikes are the two the log adds. Whether the Runewarden's shield attacks have the same names is UNVERIFIED (a `kb/classes` Runewarden page check would settle it).
2. **A prep-then-execute shape**: five legs and arms of prep, the head last, then the execute within about 40 to 70 lines. Our SnB routes (impale and club, bisect) follow the same shape, so no change is claimed; the Paladin evidence says an opponent who cures the head and pyre defeats it.
3. **Weapon swap for the job**: a broadsword to raze, a longsword to burn. If a Runewarden swap changes the same effects is UNVERIFIED; the repeated swap cost no visible time.

## 5. Not covered

His commands and exact timings; the burning level at the kill; whether log B follows log A on the same night (only the Deathsight row says "after 16:37:54"); a Runewarden SnB log (none was in these two files).

## 6. Evidence check against our data (COPY / BEAT / AVOID)

The maintainer's rule (2026-12-17): these players know what they know, and we may know more. Two logs of one player, CORROBORATED on the route, SINGLE on each number.

| Habit in these logs | What our kb says | Mark |
|---|---|---|
| Pyre on early and left up; head broken last; DAMNATION within 34 to 68 lines of the head tag | `paladin.md:90-135` (head broken plus two of pyre, guilt, spiritburn, or level 5 burning); `kb/afflictions/database.md:167, 392` (pyre blocks curing burning below its own level; cure bellwort or cuprum) | **COPY**: both logs follow the route in the doc, which also confirms it |
| Shield set: spine (paralysis), kneecaps (clumsiness/prone), temple (dizziness, head damage), throat (asthma) | `runewarden.md:78` (the Runewarden shield attack: paralysis, then asthma) | **COPY** for our SnB `sr` round, once the Runewarden names are checked (UNVERIFIED) |
| Razes shield with the broadsword, rebounding with the longsword; burns with the longsword's flare | `kb/mechanics/foundations.md:41` locks; nothing on weapon swap | **BEAT** for our SnB: strip with one weapon without swapping if both do the same; unverified cost of the swap |
| Execute at 76% health and 92% mana (a head-and-pyre kill) | `paladin.md` (Damnation is not a health or mana kill) | **COPY** (the execute needs no damage race) |
| Five thousand lines to start the route; 22 razes of her shield | none | **AVOID** the pace |
| Never put guilt or spiritburn on her; relied on burning being at its top level | `paladin.md:90-135`: two of pyre, guilt, spiritburn | **BEAT**: guilt or spiritburn gives a non-burning second component (a cure of burning would stop his route as it is) |

**His mistakes and openings.** (1) Pyre stayed on her for 3,600 lines without a cure from her: his route had no pressure on that. (2) The head tag appeared only about 34 lines before the kill in A: a head restoration queued at the first `🤕` (A 5130) would have ended the second component. (3) The golden-light passive cure (15) and his efreeti burning (28) show he was himself burning for most of the fight; `kb/afflictions` has no source that burning on him blocks Damnation. (4) He fights in melee with a mount (Veillantif) and an eagle: a ranged class has the first move.
