# Tabethys (Infernal) vs Maylina (Priest) in a raid: LOSS, blind and locked, killed with no damage line

> Source: `kb/raw/logs/2026-12-17_tabethys_infernal-vs-priest_loss_cbL3jC.txt` (Tabethys's own log, 5,611 lines, no timestamps; filed 2026-12-17). A group fight, not a duel: the kill is credited to Maylina but the log holds no line that shows how. Confidence: LOG for what the lines show. Every figure is ANOTHER PLAYER's (Tabethys), SINGLE (one log) and UNCHECKED (counted by me). Lengths are lines and prompts; seconds UNVERIFIED.
> Her client lines: `You: Raze (none) -> Valkya`, tags (`[par 1.00 imp 1.00]`), prompt icons (a row of emoji; names are mine, from the matching game lines) and `keneanung:` lines.

## 1. Who, where, how long, result

- **Her class: Infernal, group leader.** "You are now a member of the infernal class." (1295), "You are a full member in the Infernal class." (1743). Max health 6656 (prompt at 3600 on). Her swords are "a daemonic sword of flesh and bone" ("trembles in your hands as it feeds", 3327). She leads Aegoth (Magi), Harkon (a druid-style beast form), Pharaus and Sprucebruce: "You are leading a group consisting of: Aegoth, Harkon, Pharaus, and Sprucebruce." (2232, 2654); Pharaus leaves (2950). Classes of the group are by their lines (Aegoth: magma and bombard; Sprucebruce: "gives him the evil eye", Apostate): INFERRED.
- **The other side**, in front of the Jaru gate (3150-3250): Thelek, Anzerloi, Maylina, Valkya, Gaelyn, Ghi and others (3167-3250 room text).
- **Maylina: Priest (INFERRED).** She wields an Auroran Mace ("Legionnaire Maylina D'Ischai, Votary of Light", 3246), "utters a prayer and smites ... with an Auroran Mace" then "dark bolt of energy ... chastening" (3279-3282), has a guardian angel ("Your shield defence has been stripped by Maylina's guardian angel.", 4160) and recites ("And you shall be naught but cinders", 4261 and "Return to ash", 4346; both followed by "Your skin begins to grow uncomfortably hot", spiritburn). That matches `kb/classes/priest.md:23,43,47,207` (mace smite with CHASTEN, angel, ASH = spiritburn). No WHO row: UNVERIFIED as a label.
- **Other enemies named in the lines:** Ghi (Alchemist: a homunculus and "Ghi wracks your ... humours", 3866, 3975, 4080, 4220, 4339), Thelek (a Monk-style kicker, 3401), Gaelyn (hamstring strikes, 3907, 4240), Valkya (a Shaman-style "imperious finger" curser, 4306). INFERRED by their lines.
- **Length.** Raid fight from the first exchange at 3260 to the death at 5598: 511 prompts in 3150-5598 (UNCHECKED), about 2,350 lines. Her own offense is small: 2 RAZE (3261, 3782), 2 SLASH, a battlecry at Valkya (3323), the wide arc strike at everyone in reach (3325, 3522).
- **Result.** "You have been slain by Maylina." (5598). "You were afflicted with anorexia, asthma, clumsiness, confusion, dizziness, epilepsy, guilt, hallucinations, hellsight, homunculusmercury, hypochondria, impatience, justice, lethargy, masochism, nausea, paralysis, recklessness, slickness, spiritburn, stupidity, temperedcholeric, vertigo, and weariness when you died." (5592-5596): 24 names (counted).

## 2. The winner's route (Maylina, with Ghi and the others), in order

1. **Pressure on the group first.** Maylina smites our group's left legs with the chasten bolt (3279, 3381, 3462, 3668 at Pharaus; 4436, 4537, 4648 at Sprucebruce): she turns to Tabethys only at 3889.
2. **First hits on Tabethys (3889-4046).** "A set of scales appears over your head ... aura of justice" (3890, the justice curse); "Maylina ... smites your left leg" -517 and 16.6 percent by her line (3892-3895, 3962-3965, 4043-4046), each with a chasten bolt; guilt-like "Scenes of torture and violence" (4041).
3. **Shield and anorexia (4158-4263).** Angel strips her shield (4160); "Maylina clenches her jaw and glares at you. The temptation of sustenance flees." (4263 and again 4348): anorexia; "decrees ... cinders" gives spiritburn (4261, 4346).
4. **Ghi's recklessness (3865 and 4337).** "None may stand in your way! You are invincible!" is the recklessness gain line (`kb/afflictions/database.md:169`). Both gains sit on a line right before Ghi's "wracks your ... sanguine" (3865-3866, 4337-4339); the three wracks without sanguine (3975, 4080, 4220) bring no recklessness (SINGLE; the sanguine link is a hypothesis, UNVERIFIED). Recklessness hides her health: the prompt reads full and no damage line prints (`kb/afflictions/README.md:153-170`, OURS).
5. **No damage line after 4337.** For 1,260 lines (241 prompts, counted) the prompt says 6656 health and 6908 mana, a damage number never appears, and the only health message is "You bleed 9 health." (4430, 4741, 5067 ...). Maylina's own lines after 4348 name Sprucebruce or nobody (4433-4648; no "you" line by Maylina after 4350, search scope: lines 4350-5598). So the kill itself is not shown: UNVERIFIED which hit, tick or DoT (bleed, spiritburn, the homunculus bites at 5029 and 5539) took the last health.

## 3. Her state, and why nothing she did could change it

| Line | Event | Her health |
|---|---|---|
| 3328 | wide arc, then enemies cure ("eats a calamine crystal" x4) | 6492 |
| 3401-3410 | Thelek: torso -595, legs -430 and -430 (3 kicks) | 5037 |
| 3865-3874 | first recklessness; FOCUS MIND cures it ("Prudence rules your psyche once again.", 3872-3874) | hidden, then 6656 |
| 3892-4046 | three smites with chasten bolts (-517 each) plus Ghi's wracks | 6139 -> 3871 (4050) |
| 4200-4332 | anorexia, ash (spiritburn), shield stripped | 3242 (last readable value) |
| 4337 | second recklessness | hidden |
| 4352-5598 | 241 prompts of `6656h, 6908m` | UNVERIFIED (hidden) |
| 5598 | slain | UNVERIFIED |

- **The cures stopped.** Her last cure lines are APPLY MENDING TO ARMS (4028); then none until "No longer prioritising the asthma affliction." at 5597 (search scope: `^\[Curing\]` after 4028). In the last 1,260 lines her client only sends actions that print "You must regain balance first." (57 lines in the file) and stupidity emotes ("You give up a round of applause.", "OINK", about 5400-5590).
- **Why the cures stopped (the lock, from the prompt icons at 5540):** anorexia (eat and focus-free herbs gone), impatience (focus gone), asthma (smoke gone), slickness (apply gone), paralysis (tree and balance), stupidity (no ordering), hypochondria and a homunculus mercury (eat balance extended, `kb/afflictions/database.md:113`). Recklessness could only be cured by eat (lobelia, argentum) or FOCUS MIND (`database.md:169`), and both were closed. So health stayed hidden and no sip was ever sent: she was at 3242 at the last readable prompt, and the log holds no `SIP HEALTH` line at all (search scope: whole file).

## 4. Why she lost

- **Decisive:** the second recklessness at 4337 after impatience and anorexia were on. The first one was cured within 9 lines by FOCUS MIND (3865 -> 3874); the second could not be, so from 4337 she was blind to her health, her curing system had no trigger to sip, and she died at 5598 with no damage printed. Hypothesis: about 1,260 lines of DoT (bleeding, spiritburn, homunculus) took the last 3,242 health (UNVERIFIED: no damage line exists).
- **Contributing:** (a) six enemies and two of them (Ghi, Maylina) aimed at her curing lines (anorexia 3861, 4263, 4348; wracks 3866-4339); (b) Maylina's angel stripped her shield (4160) and justice was on her from 3890, so her hits on Maylina's side partly returned (UNVERIFIED how often: one line, "Justice is dealt out and Sprucebruce's attack rebounds onto him.", 4549, is about Sprucebruce).
- **What went right for her side:** her group killed Thelek ("Thelek has been slain by Sprucebruce.", 3918); the kill credit on her death goes to Maylina.

## 5. Lessons

**For our offense (Infernal group round).** (1) Her echoes show 2 RAZE and 2 SLASH in 511 prompts, while the gate defenders cured at once (calamine eaten by four of them together at 3350-3352, again 3548): in a group fight our Infernal round should pick one cure line and keep it shut instead of a wide arc: the arc ("Your blade clips ...", 3327-3345 and 3524-3537) hit nine named people each time, four of them her own group (Pharaus, Sprucebruce, Aegoth, Harkon), with a venom named "prefarar" on it ("Envenom: prefarar", 3326; UNVERIFIED what it does) (SINGLE). (2) Not an offense lesson for us otherwise: the log has no Infernal kill.

**For our DEFENCE vs a Priest and vs recklessness.** (1) Recklessness is the single worst gain in this log: it removed her health reading and every health sip for 241 prompts. Our rule `ataxia_prioRecklessness` (`kb/afflictions/README.md:164`) raises the cure priority but both cures are blocked by anorexia and impatience: cure impatience and anorexia first, or send FOCUS MIND the moment recklessness lands while impatience is still off (the first one at 3872 shows that works). (2) Priest ash and anorexia arrive in the same prayer window; do not rely on an eat cure after the prayer: use the tree or FITNESS for the next affliction and keep one non-eat answer ready (SINGLE).

**For our DEFENCE vs an Alchemist (Ghi).** Both recklessness gains came with a "wracks your ... sanguine ..." line (3866, 4339); do not leave focus mind for later when impatience is not on (the hypothesis needs a second log).

## Open (UNVERIFIED by this log)

- The cause and size of the final damage (hidden by recklessness).
- Maylina's class label (no WHO row), the classes of Ghi, Thelek, Gaelyn, Valkya.
- Which prayer gives the anorexia line (4263, 4348).
- Seconds of every step.
