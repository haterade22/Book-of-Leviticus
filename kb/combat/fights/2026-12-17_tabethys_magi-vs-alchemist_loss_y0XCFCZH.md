# Tabethys (Magi) vs Naytorlin (Alchemist), arena Rampage: LOSS, AURIFY with both her health and mana under the line

> Source: `kb/raw/logs/2026-12-17_tabethys_magi-vs-alchemist_loss_y0XCFCZH.txt` (Tabethys's own Mudlet log, 2,822 lines; filed 2026-12-17). Line numbers are lines of that file. Every figure is ANOTHER PLAYER's (Tabethys; her artefacts are not known), SINGLE (one log) and UNCHECKED (counted by me). **No clock in the file.** Her client rows (`You: Magma -> Naytorlin`, `Earth: ...`, `(|||---) 3216 53%`, bracket rows `[wea 0.57 ...]`, emoji and `tem` tags on her prompt, `[Curing]:`) are her loggers' output, not game text. The first 100 lines (WHO list, a scry at 257, loot rows) are not the fight.

## 1. Who, what, how long, result

- **Logger: Tabethys, a Magi.** "You are a full member in the Magi class." (245) and the WHO row "Tyndran Tabethys ... 6 On Magi" (80). Max health 6,280.
- **Naytorlin: Alchemist.** A homunculus "resembling Naytorlin" follows him (431) and drains her mana (672 first); his "glowers at you ... wracks your sanguine humour" lines (327 first, 18 times: UNCHECKED), "Your blood, body, and mind are wracked by residual energy" (2558 first), tin's "reflective barrier" (470, 2519, `kb/classes/alchemist.md:52`) and the death text "your flesh transmutates into gleaming gold" (2798). All are in `kb/classes/alchemist.md` / `.claude/classes/alchemist.md:97` (AURIFY). No WHO row for him in this file; CORROBORATED by the ability text.
- **Setting:** an arena event, "Current event: Rampage" (96). Naytorlin starts at "Junction in the arena" (102). She finds him with a scry (257) and targets him (452). An ally dies mid-fight (Belaziel slain by Maldrantus, 1589).
- **Result:** loss, "You have been slain by Naytorlin." (2802). 2,350 lines from the target line (452) to the death; 34 cast rows of hers (UNCHECKED). Seconds UNVERIFIED.

## 2. His kill route (Naytorlin)

| Line | What shows | Meaning |
|---|---|---|
| 327, 508, 569, 642 ... | "Naytorlin glowers at you ... wracks your sanguine/melancholic/phlegmatic humour" | WRACK on her humours; a "tem" tag appears on her prompt from the first prompt (`tem tem` already at line 1) |
| 672, 833, 1298, 1434, 1827, 2065, 2323, 2786 | homunculus stares, "your mana is drained away" -553 (psychic) (2583, 2787) | mana drain; her mana is 5,108 at line 1 and 1,811 at 2788 |
| 2519, 2631 | tin's reflective barrier returns her own cast: -880 electricity, -232 fire (also -313 cold 470, -166 magical 476) | her damage spells hit her back; two attacks per barrier (`kb/classes/alchemist.md:52`) |
| 2558, 2618, 2691, 2749 | "wracked by residual energy": -704, -704, -704, -468 (unblockable) | the repeating humour damage that took her from 5,400 (2522) to 2,976 (2749) |
| 2752 | "Naytorlin sends myriad russet streams towards you, shattering your shield" | her shield is stripped just before the kill |
| 2795-2802 | "Naytorlin stares intently ... your flesh transmutates into gleaming gold" then slain | **AURIFY**: `.claude/classes/alchemist.md:97` says health AND mana at or below 60 percent |

- **Her state at the cast:** 2,423 health and 1,811 mana (2788), that is 39 percent and 21 percent of 6,280 and 8,562 (UNCHECKED). She had been under the line on both since 2692 (3,444 health, 3,326 mana): 34 prompts (2692-2788, UNCHECKED). So the kill window was open for about 110 lines before he used it. The kb's AURIFY condition (WIKI/our record, `.claude/classes/alchemist.md:97`) is CORROBORATED by this log as sufficient; whether it is also necessary is not shown.
- **REAVE was not used** although four humours were tempered on her (the `tem tem tem tem` tag, 2740-2790; tag meaning is her tracker's, UNVERIFIED). `.claude/classes/alchemist.md:90` says REAVE kills on one tempered humour; he chose AURIFY instead. UNVERIFIED why.

## 3. Her health low points (her prompts, UNCHECKED)

| Line | Health | Mana | What |
|---|---|---|---|
| 1 | 5,576 | 5,108 | first prompt (she is already wracked) |
| 1435 | 4,663 | not read | mid-fight, after a Fulminate round |
| 2066 | 5,246 | 6,424 | second round starting |
| 2324 | 4,438 | 6,323 | before the third round |
| 2692 | 3,444 | 3,326 | both under the AURIFY line from here |
| 2788 | 2,423 | 1,811 | the last prompt before the cast |

## 4. Her offence and the openings she left

- **Casts (in order of first use):** Staffcast Horripilation + Glacial (468-469; the barrier returns -313), Magma (493, `Brokenleftarm`, temperance stripped 495), Dehydrate (545: `Scalded > Burning`, `Frostbite`; 591: `Blistered`, `Stuttering`), Fulminate (657: `Asthma`), Mudslide (708: `Paralysis`, `Anorexia`), Emanation Water (737), Freeze (781 `Sensitivity`+`Frostbite`; 820 `Healthleech`+`Stuttering`), **Glaciate (queued 831): "your magic cannot take hold" (846)**, Emanation Air (902), Mudslide (958), Hypothermia queued (988), then a second round from 1139 and a third from 1747.
- **The Glaciate failed because the freeze had been cured:** two Freeze echoes (781, 820), then the frozen tag in her tracker `fro 1.00` (about 826), then "Naytorlin takes some salve ... rubs it on his skin" (835 area) and the refusal (846). Same cause as the Torvald fire cure. Hypothermia (the kb's anti-cure for frozen, `.claude/classes/magi.md:110`) was queued at 988, 140 lines later, after the freeze was already gone.
- **His health was low several times and no kill was possible:** 31 percent (903), 40 percent (961), 25 percent (2460), 32 percent (2541), 39 percent (2633) (his rows, UNCHECKED). At 2460 the cast under the row is an Earth staff attack ("intangible wave of power strikes forth to smite him", 2458; the same text as `.claude/classes/magi.md:654`), not a Conflagrate or Destroy. No conflagration was ever up on him (no "command that he burn" in the file: search scope, whole file), so DESTROY (conflagrated and 40 percent or less, `.claude/classes/magi.md:123`) had one of its two conditions missing every time.
- **Alchemist healing:** he drank from the diamond vial and salved after every round; his reading goes from 25 percent (2460) to 59 percent (2657) in about 200 lines (UNCHECKED).

## 5. Defence habits and the decisive mistake

- Habits (same as the Belaziel and Torvald pages): staff and Shield of Absorption in hand, jaguar mount, a rebounding aura re-raised (about 2750), magnesium, plumbum, potash and aurum eaten from the rift as needed (2490, 2526-2536, 2574), malachite, clot (2480, 2560, 2620, 2693) and mana sip (2510).
- **Decisive mistake (hypothesis, ONE log): no health or mana sip in the last 290 lines.** The `[Curing]:` rows from 2511 to 2802 hold: SMOKE, RIFTEAT, CLOT, CONCENTRATE, and not one `SIP HEALTH` or `SIP MANA` row; the last sip is the mana one at 2510. The game said "You may drink another health or mana elixir." at 2638. Health went 6,280 (2501) to 2,423 (2788) with 6 damage rows (2558, 2618, 2691, 2749 and the -553 at 2583, 2787) and mana went 5,716 to 1,811. UNVERIFIED why no sip: the log shows no "You are not able" row; her curing set may have been on another priority.
- **Opening left:** equilibrium lock in the last stretch: "You must regain equilibrium first." / "You are already concentrating on regaining equilibrium." (2736, 2738, 2759, 2761, 2765, 2767, 2769, 2771): the homunculus's psychic strike (2583, 2787) throws her mind into disarray and costs equilibrium ("You begin intense concentration to restore your equilibrium", 2789). She cast nothing from 2673 to her death (2802).

## 6. Lessons

1. AVOID (our Magi defence): against an Alchemist, treat "health AND mana both under 60 percent" as the kill line, not health alone; sip mana as soon as either falls and never run a stretch of 100+ lines with no sip row. SINGLE (supported by `.claude/classes/alchemist.md:97` for the threshold).
2. BEAT: do not Glaciate on one frozen echo: the frost was salved in the same round (835-846). A freeze that the target can cure needs Hypothermia (anti-cure for frozen, `.claude/classes/magi.md:110`) first, or glaciate in the same balance as the second Freeze. UNVERIFIED which order is faster.
3. COPY (his side, our Alchemist offence): temper-wrack on every humour, the homunculus mana drain, a reflective barrier against her damage, and AURIFY when both bars are under the line: a kill that needs no lock. `.claude/classes/alchemist.md:97`.
4. BEAT: a Magi that cannot build a conflagration (his salve and the efreeti put it out) should not wait for Destroy; the water route kills Ulvin (`2026-12-17_tabethys_magi-vs-psion_win_FgrEkMN2.md`) without it. SINGLE each.

Open: why REAVE was not used; what the `tem` tag counts; his maximum health (3,216 at 53 percent gives about 6,100, UNCHECKED).
