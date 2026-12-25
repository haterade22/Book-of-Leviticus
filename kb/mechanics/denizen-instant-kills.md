# Denizens that kill at any health

Which denizens of the tower kill by a rule and not by damage. No rule that reads our health can see such a kill coming. Written 2026-12-24 from our 67 death texts,
twelve raw wade records (2026-12-21 to 24), `wades.db` and the game's AB records; two readers, and a third who tried to refute them. Counts are UNCHECKED (one script)
where nothing else is said.

| Denizen | The rule | Evidence | What LEVI does |
|---|---|---|---|
| Corrupted priest (Heretical, Iconoclast; ripple 60+) | Our mana is under half | OURS, two deaths of 2026-12-24 at 44% and 48% mana; none of 227 other strikes killed | `mnemosyne/032`; [mnemosyne-affixes.md](mnemosyne-affixes.md), "The corrupted priest kills at once" |
| Shadowy basilisk (from ripple 26 on) | NOT KNOWN. What fits best: many afflictions of the mind stand together | OURS, one death, below | `mnemosyne/033`, a precaution |

Of the 67 deaths 15 have no damage that explains them: these three, and twelve with recklessness or a blackout on the game's own death list. There the health that we saw was
not the real one, so a rule kill could still hide among them. **SOUNDS like a rule, no proof** (texts of other players' deaths): ebon-hued prowler ("pinned to the ground and torn
into shreds"), lich of Nemuritoaure ("body frozen and mind warped"). The words prove nothing: since June 2026 "Various Mnemosyne denizens now have unique deathsights" (changes 387).
A Delosian guard "executes ... mid-battle", and both our deaths to him were plain damage; so were those to the manifested nightmare with readable health, and one to a Quisalis assassin.

## The shadowy basilisk

**The death.** 2026-12-09 13:56:37.224, ripple 31, Runewarden, affixes Blazing, Meldscorned, Alchemical. `A shadowy basilisk locks his unnatural gaze to yours, and a terrible
pressure begins to build behind your eyes.`, "you've been turned to stone", and slain, in one millisecond: the line is no warning. Our health was 13,528 of 15,519 (87%) on the last prompt. He had
55% health and had been with us for 12.6 s; we had summoned him with the brazier. Two other players were turned to stone by him in our records of 2026-12-23.

**What he does** (OURS, 33 attack lines in two death texts): he acts every 2.1 s. `Your muscles begin to slowly petrify`: paralysis (11 of 11). "Thoughts scatter": impatience (11 of 11) and
one more of the mind (agoraphobia, claustrophobia, lovers, dizziness, masochism, shyness, stupidity seen). A bite: two hidden venoms. His gaze goes through a shield.

**It is not the Sentinel's PETRIFY.** That one needs a victim without the blindness defence and five of hallucinations, dizziness, recklessness, confusion, paranoia, epilepsy, impatience
(SOURCE, `kb/raw/abadmin/metamorphosis_petrify_2135.txt`), makes a statue for a time and kills nobody: EXTIRPATE does. We were blind, and one of the seven stood.

| Candidate for the rule | Verdict |
|---|---|
| Mind afflictions of any source: 5 at the kill (agoraphobia, hallucinations, hypochondria, masochism, shadowmadness), at most 3 at each of the 32 other attacks | OPEN, fits best. Four or more never stood at an attack that we lived through in those two texts, so it was never tested again. Four stood BETWEEN his attacks at five moments of the first fight, which we won. With those only that FOCUS cures it is 3 against 2 |
| A small chance at each attack | OPEN. About 92 hits of his in six ripples of ours, one kill |
| Hallucinations, or masochism, alone; the sum of the tempered humours; three petrify lines in 8 s | OPEN, weak |
| His own gaze afflictions alone; the time since he saw us; his health; our health or mana; a count of ALL afflictions (11 stood at an attack that did not kill) | REFUTED as a rule that always fires |

**The time we had.** The third mind affliction stood 3.34 s before the kill; the fourth, fifth and sixth came together 2.13 s before it (one of the six was gone again at the kill). Our balance was back 1.5 s before it, and a FITNESS for the asthma took it for 2.8 s; the
escape was then refused. In the other fight a step out worked as soon as balance was back, and he did not follow at once.

**What LEVI does (v4.7.853, a precaution).** With him here and four or more mind afflictions on us it leaves as before a lock: at any health, at most twice for each room, cures next door
until at most one affliction of the mind is left, and goes back in. With Roll Hide it walks and does not tumble, unless somebody came along with the last step. FITNESS waits then, but not when two pieces of a lock stand or when the step was just refused. The brazier does not summon a kind that hit us hard or killed us in the same ripple (`008_Explorer.lua`, `_brazierHardNote`).
The next record with four or more at one of his attacks tests the idea: live check 920.
