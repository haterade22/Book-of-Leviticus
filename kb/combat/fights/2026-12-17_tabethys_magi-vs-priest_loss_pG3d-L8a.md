# Tabethys (Magi) vs Torvald (Priest), arena free-for-all: LOSS, a long hold-out ended by WRATH and ABSOLVE at full health and mana

> Source: `kb/raw/logs/2026-12-17_tabethys_magi-vs-priest_loss_pG3d-L8a.txt` (Tabethys's own Mudlet log, 7,832 lines; filed 2026-12-17). Line numbers are lines of that file. Every figure is ANOTHER PLAYER's (Tabethys; her artefacts are not known), SINGLE (one log) and UNCHECKED (counted by me). **No clock in the file.** Her client rows (`You: Magma -> Torvald`, `Earth: ...`, `(||---) 1015 14%`, bracket rows, emoji tags, `[Curing]:`, `Justice ... -280 (fire)`) are her loggers' output, not game text. Lines 6040-6420 hold unrelated rows (a death-list dump with old dates from Deathsight, 6284-6400): not this fight.

## 1. Who, what, how long, result

- **Logger: Tabethys, a Magi** (casts Magma, Dehydrate, Fulminate, Bombard, Emanation, Shalestorm, Freeze, Firestorm, Holocaust; max health 6,280, mana 8,562 on full prompts). The file has no WHO class row for her.
- **Torvald: Priest.** "Oathsworn Torvald, the Watchful Student ... riding an alabaster pegasus" (89), a guardian angel (his angel strips her shield 2659 and 7461 and "raises a shield to protect him" 2359), mace smites ("utters a prayer and smites your left leg with an Auroran Mace", 134), RECITE verses (guilt 135, condemnation 499 and 7710, wrath 7790). Each of these is in `kb/classes/priest.md` (Spirituality 11; Zeal 203-244). No WHO row for him; CORROBORATED by the ability text, not by a class row.
- **Setting:** an arena event, "Current event: Free-For-All" (40, 55). Others die around her (Aegoth slain by Antoninus, 7643).
- **Result:** loss, "You have been slain by Torvald." (7798). The fight runs 114 (enemy line) to 7798: 7,684 lines, with 69 cast rows of hers (`You:` rows). Length in seconds UNVERIFIED (no clock). Torvald's maximum health is about 7,260 (53 percent at 3849, row 941; UNCHECKED).

## 2. His kill route, in order (Priest)

1. **Opening and stacking (135-136, 947-960).** RECITE GUILT ("A terrible guilt descends upon you", 135), a mace smite to a limb with 16.6 percent damage to it (136, 185, 244, SINGLE; 593-635 health per smite on the lines), and the mace's dark bolt that adds an affliction per hit (asthma 956; "Your nerves feel suddenly jangled", 7673, 7733). His RECITE verse "And see that which Evil reaps!" (7536) shows "Hellish images rise to plague you" (about 950) and the row "Demonic claws lash out from unseen holes, raking your flesh" repeats 26 times (470 first, 812, 975, 1234 ...); the affliction behind the claws is UNVERIFIED (hellsight, `kb/afflictions/database.md:111`, is a candidate).
2. **Justice makes her own fire rebound.** CONDEMNATION puts the justice aura on her ("A set of scales appears over your head", 499 first, again 7710). While it holds, her damage spells hit her back: "Justice is dealt out and your attack rebounds onto you" -280 (601), -210 (846), -280 (5201), -252 (5398), -226 (5587), and again at 7720 and 7782 (no number shown). `kb/classes/priest.md:234`.
3. **Limbs.** Right arm (7634), left arm (7670), right leg (7712), left leg (7351, 7393, 7539): by 7700 both arms and both legs are broken (the arm and leg icons on her prompt from about 7670; `.claude/classes/priest.md:18` names both legs in the kill path).
4. **Finish (7786-7798).** Her last action is a cast that failed: "You lack sufficient resonance with the Elemental Plane of Water to cast that spell." (7786). Then "Burn, blight upon Creation!" Torvald dictates ... holy fires" (7790) and "Torvald gives a grave nod to his guardian angel ... your soul is torn screaming from your body" (7792-7795): RECITE WRATH, then ANGEL ABSOLVE. Absolve needs the target on less than half of her maximum mana (`kb/classes/priest.md:91`; `.claude/classes/priest.md:25`). **Her last prompt before it reads 6,280 health and 8,562 mana (7771-7785)**: the file shows no mana line between Wrath and Absolve, so the drain from full to under half in one Wrath is UNVERIFIED. Nineteen-plus afflictions were on her (the tag row, 7781), and `.claude/classes/priest.md:33` says each affliction raises the Wrath drain.
5. **Her health was never the route.** She died at 6,280 of 6,280, so the kill took no health damage at all (UNCHECKED, the prompts before it).

## 3. Her health low points (UNCHECKED)

| Line | Event | Health |
|---|---|---|
| 982 | smite plus Hellsight claws (975) plus bolt in the span | 3,044 |
| 3656 | smite to the left leg | 3,288 |
| 6231 | her OWN Holocaust globe explodes (-2444 fire, 6191) | 3,088 |
| 7357 onward | Torvald's pegasus chase | 5,496 |
| 7798 | dies at full health and mana | 6,280 |

Three own-Holocaust explosions (6191, 6231, 6397, each -2444) and a Firestorm that ticks -514 on her (6077, 6134, 6212, 6572, 6904) are her doing: she cast `CAST FIRESTORM` at 6074 and `CAST HOLOCAUST 15` at 6009, 6122, 6207 after Torvald "jumps off to the northwest" (6070). `.claude/classes/magi.md:112` says the Firestorm has no caster immunity; the Proficy page (`2026-12-17_tabethys_magi-vs-infernal_loss_3MTvnMAb.md`) records the same -2444 on her.

## 4. Her offence, and the holes in it

- **The loop** (5 plane-matched casts repeated, ~69 rows): Magma (158, 845, 1328, 1920, 2560, 3089, 3939, 4822, 5397, 6418), Dehydrate, Fulminate, Bombard, Emanation Air. Limbs she broke: left leg (159), right leg (418, 1330), left arm (4823). A shield and rebounding on him each time ("A dizzying beam of energy strikes you as your attack rebounds off of Torvald's shield", 5936, 5965).
- **He never stayed under her threshold.** Lowest rows: 14 percent (1080, then he rode off west at 1095), 21 percent (1953, "Torvald tumbles out to the west", 1988), 28 percent (5809), 36 percent twice (5678, 5768). No Destroy was ever cast: her one Conflagrate (6729, "command that he burn") landed at 44 percent (6732) and his salve put it out at 6792. Destroy needs a conflagration AND 40 percent or less (`.claude/classes/magi.md:123`): the two conditions never met on a reading. CORROBORATED by the Proficy page, same cause.
- **Her kill chances were at a fleeing target.** The row at 1080 (14 percent) is followed by his vault on the pegasus (1089) and a jump away (1095): a fire hit in that gap would have been a kill range if the conflagration had been up.
- **Late phase (7172-7790):** she did not cast at him for about 1,100 lines (the last `You:` row is at 6670); the log shows STAND, mountjump, leap, FLY and `P MIRROR HERE` commands (7172, 7200, 7289, 7471, 7522, 7569) as she fled and was caught again by the pegasus (7253, 7307).

## 5. Defence habits (kb support)

- Shield of Absorption in one hand and the staff in the other, an aura of rebounding re-raised, "ELEMENTAL BULWARK ME" (6150 area, "a hulking stoneback ... magical shield"), tree tattoo, magnesium for paralysis (several, e.g. 7327), FOCUS MIND (191, 317, 427, 7530), a harmony vibration that "soothes your afflictions" (203, 7717). SUPPORTED by `.claude/classes/magi.md` and the Belaziel and Naytorlin pages.
- `Curing will now prioritise mana over health` (7398): she shifted curing to protect mana against ABSOLVE, but her mana read 8,562 at 7785; whether that setting held against Wrath's drain is UNVERIFIED.
- Escapes by mounted jump and flight (7172-7569) were followed by the pegasus each time (7253, 7307); whether a pegasus is faster than her jaguar is UNVERIFIED (SINGLE).

## 6. Lessons

1. AVOID: Holocaust and Firestorm in her own room cost about 7,300 health in three globes plus 514 ticks (6191, 6231, 6397; UNCHECKED), while Torvald had already left; the Proficy page has the same -2444. Keep both out of duels (`.claude/classes/magi.md:291`).
2. BEAT: against a Priest the lethal state is "broken legs plus many afflictions plus a Wrath"; mana at 8,562 gives no warning on her prompt. A defence that cures the leg breaks first (or keeps restore/tree ready) and treats 4+ broken limbs as the alarm would have changed it. UNVERIFIED how far; SINGLE.
3. COPY (his side, for our Priest offence): GUILT, condemnation (justice rebounds her fire), hellsight, smites, WRATH, ABSOLVE is a full chain that took no health: `.claude/classes/priest.md:18` matches.
4. BEAT: her conflagration at 44 percent (6729) fell on the wrong side of the 40 percent line; hold the conflagrate until the reading is within one hit of the line, so the burn is up when it crosses. SINGLE.

Open: how much mana Wrath took (no mana line between 7790 and 7795); the last cast's cause (the water resonance was gone after Hellsight and the Firestorm).
