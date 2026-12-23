# Sprucebruce (Apostate) vs Archaeon (Serpent): lost to voyria after a long paralysis grind

> Source: `kb/raw/logs/2026-12-17_sprucebruce_apostate-vs-serpent_loss_PmCcQWxy.txt` (8,206 rows; the maintainer's paste of 2026-12-17, export `unlabelled_PmCcQWxy.html`, Mudlet 4.18.3, "main console extract from Infernal profile"; converted by `tools/kb_log_import.py`, nothing removed). Row numbers below are rows of that text.
> Every figure of the two players is **ANOTHER PLAYER** (never ours). **No row has a time**: the prompts carry none (`kb_log_import`: 0 stamps), so `kb_timing` and `kb_replay` skip the log. Every "when" is a row order; the only clocks are the logger's own echoes (`Balance used: 1.7s.` is the game's line for HIS balance; `(( Herb Balance )) Eat (1.5)`, `Tree (13.923)` are his client's).
> The logger's system prints `[Archaeon][Tree][Focus] [Affs] ...` (his belief of the target), ` -- Target Gained X --`, ` -- Target Cured X --`, ` -- Target Used Tree --`, `[apoSTATE] ... | lock N/5` (his lock tracker: a belief, not game text), `[AFF]:` and `[DEF]:`. A cure line of the tracker names every affliction it thinks went, so it can over-count.

## 1. Who, how many fights, result

- **One fight**, one export, 8,206 rows, ending in the arena verdict "You have been defeated and are thrown out of the Arena." (8202). No other kill, death or arena line in it (`You have been slain by` 8187 is the only one). The room changes (Oniar estate, 2-130) are one continuous chase; no gap splits it.
- **Logger: Sprucebruce, an Apostate** (SINGLE, an inference: his demons print "He is loyal to Sprucebruce", 45, 129; evileye curses `[ Deadeye ] ... (Curse : ...)`, daegger, pentagram, Baalzadeen and nightmare demons; the export says "Infernal profile"). The same player and system as `2026-12-16_sprucebruce_vs-bard-salisa.md`. Play date UNKNOWN (2026-12-17 is the posting date).
- **Winner: Archaeon, a Serpent** (CORROBORATED: the logger's own system prints `[Legacy]: Curing against Serpent (Archaeon).` at 96; dirk "Thoth's fang" venoms, Wyvern's Lash whip, hypnosis snap, fangs). Archaeon is also the Serpent that Nikita killed on 2026-11-01 (`2026-11-01_nikita_depthswalker-vs-serpent_win_X8pRorzR`).
- **Result: loss for Sprucebruce, by voyria** (INFERRED: the death line "Your body can stand no more of this harsh punishment. You lose consciousness and embrace the darkness gratefully." 8186 is new in `kb/`; his health was 98% on the last prompt before it (8170, `H:5952 (98%)`), the prompt shows `VOYR` (8162) and "You begin feeling slightly flushed." stands at 8156, 31 rows before the slay line 8187. Nothing else is at work, but the death line itself is not tied to voyria by any capture: UNVERIFIED).
- **His health was never the story:** it stays 92-100% until the end except one dip to 78% (4035, about 4,730 of 6,013), and the one line of damage near the end is "Health lost: 601 (unblockable)" from retching (nausea, 8137-8138).

## 2. How the Serpent killed (route, order)

The log has no clock, so the route is an order of rows and counts of lines.

| Step | What Archaeon did | Rows | Count in the log |
|---|---|---|---|
| Open | Swaps to the whip, FLAYs rebounding, whip crack (paralysis), then back to the dirk and pricks | 72-98, 151-160 | whip wield 24, dirk wield 25 (swaps in pairs) |
| Hold paralysis | Every prick is two venoms ("quickly pricks you with his dirk", then "Striking like a snake ... follows the first attack with another"). Paralysis is the most common affliction | 153-160 and on | pricks 132; paralysis messages ("A prickly stinging overcomes your body") are in nearly every one |
| Add the soft pieces | Clumsiness (157), weariness (175), asthma (716), slickness (2512), impatience (4788), anorexia (5357); his tracker `lock N/5` is the logger's | see section 5 | first prompt with four lock pieces standing 5194 (AST IMP PAR SLCK), first with `ANO` 5677 |
| Hypnosis | SUGGEST ("fixes his gaze to yours and hisses a sharp command") then SNAP ("snaps his fingers in front of you"); the snap delivered masochism, disloyalty, impatience, shyness | suggest 4087, 5442, 5937, 6071, 6289, 6477, 6811, 6990, 7053; snap 345 ... 8075 | suggest 9, snap 16; fangs ("sinks his fangs") 8 (4090 ... 7056) |
| Strip defences | Whip FLAY: rebounding 19 times, shield 5 times; the logger's "Shield of Absorption" is the shield | rebounding 95, 501, 923 ... 7697; shield 2879, 5301, 5398, 7341, 7507 | 19 and 5 |
| Full lock | All five pieces at once on the prompt: paralysis, asthma, slickness, anorexia, impatience | 8102 (`ADD ANO AST ... IMP PAR SLCK`) | first and only moment the five stand together (the 10 prompts with five of the five pieces are all in the last 90 rows, by my count of the prompt brackets) |
| Voyria | Voyria lands; Baalzadeen's passive SYPHON takes it first ("Mercifully, the voyria venom has been cleansed", 8126); the dirk puts it back ("You begin feeling slightly flushed", 8156); dead at 8187 | 8125-8187 | one cure and one kill in 62 rows |
| Limb shrivels | Both arms and the left leg "shrivel" in the last 55 rows (8130-8148, "You cease to wield a Shield of Absorption"), so he could not wield | 8130-8148 | 3 |

Facts that matter for timing:
- The last SYPHON before the kill is 8125; the one before it is 8004 (121 rows earlier); there are 33 SYPHONs in all (7140, 7336, 7519, 7755, 8004, 8125 are the last six). Voyria went back on 31 rows after the cure and the death came 31 rows later. The kb says a passive cure fires about every 10 s and takes voyria first (`kb/afflictions/locks.md` "Passive cures and voyria"): this fight is consistent with a Serpent who re-sends voyria right after the passive cure used itself. The row counts are not seconds: UNVERIFIED as to the interval.
- Paralysis was cured every time: the tracker counts 118 `Target Gained Paralysis` and 95 `Target Cured paralysis` on ARCHAEON (these are the logger's curses); Archaeon "eats a magnesium chip" 118 times. That is the whole fight on his side (section 3).
- The tree was **blocked** at the end: the logger's own line "You may utilise the tree tattoo again. Tree (13.923)" is at 7451; of the 94 prompts from 7451 to the death, 54 show `PAR` (paralysis blocks the tree: `kb/mechanics/foundations.md`:41). The logger's last touch was 7208 and he never touched it again in the 736 rows to his death (7451 to 8187), with the tree ready for all of them.

## 3. The loser: offense and defence

**Offense (the Apostate).** 128 evileye pairs (`[ Deadeye ] Archaeon (Curse : a b)`): `clumsy paralysis` 38, `impatience paralysis` 37, `weariness paralysis` 23, `asthma paralysis` 17, `stupid confusion` 4, `sicken anorexia` 3, `paralysis sensitivity` 2, five others once each. So 117 of 128 pairs carry paralysis (my count of the printed pairs). Archaeon ate magnesium in the next balance every time; the logger's own lock counter was `lock 0/5` in 90 of its rows, `1/5` in 174, `2/5` in 95, `3/5` in 13, `4/5` in 2 (counts of `[apoSTATE]` rows with each `lock N/5`). The one 4/5 ("SOFT -> TRUE [soft]") is 4230, built from the `sicken anorexia` pair (4215-4230 region). Archaeon broke it in about 30 rows with no tree: "soft hiss" (SHRUGGING, 19 in the log; `kb/afflictions/class-cures.md`:48), a salve ("takes some salve from a vial", 4 in the log), aurum, a pipe drag, a quicksilver droplet (4235-4260). His tree was on cooldown: he touched it at 4191 and again at 4720.
- 29 evileye attempts "so clumsy that the malignant power unravels" (first 269, 695, 743, 989, 1033): Archaeon's clumsiness took the first curse of a pair 29 times. `kb`: "Clumsiness takes the first curse of a pair" (`.claude/classes/apostate.md` Dossier).
- Nightmare "Slay" 7, Baalzadeen Syphon 33, nightmare "Phase" 34 are his entities' echoes.
- The daegger (bypasses rebounding, `.claude/classes/apostate.md`:831) is wielded at 135-137 but not used as the main round.

**Defence (his cures and mistakes).**
- Cured with magnesium/aurum/etc. at every balance (herb balance 1.4-1.7 s by his client), passive SYPHON 33, quicksilver Fangbarrier (3 in the log, e.g. "The quicksilver hardens into a supple metallic shell", about 4100), Shield of Absorption wielded most of the fight.
- Tree: 14 touches (180, 477, 766, 1090, 1459, 1800, 2126, 2413, 2947, 3260, 3576, 4420, 4691, 7208). The prompt before each shows clumsiness and/or weariness standing in 11 of the 14, so the tree mostly cured clumsiness and weariness. No FITNESS line anywhere (`grep -i fitness` on the filed text: no match) and no Apostate FITNESS: that half of the maintainer's rule is not testable here.
- The rebounding was flayed 19 times and he re-applied it each time (quicksilver / "Rebounding" `[DEF]` rows), at a price of a balance each.
- **Mistake 1: paralysis-first pairs against a Serpent who eats magnesium at once.** 117 pairs, 95 tracked cures; the lock never exceeded 2/5 in 259 of the 374 tracker rows.
- **Mistake 2: the lock builder ran clumsy.** 29 curses lost to clumsiness.
- **Mistake 3: the passive cure did not keep up.** Syphon took voyria once; with anorexia (cure: epidermal, blocked by slickness; or focus mind, blocked by impatience: `kb/afflictions/afflictions.json`) and paralysis standing, no active cure of voyria was left; the logger never sipped immunity in the last 85 rows (the sips he did make, 7982 and 8053, are "Health", before ANO). What he could not do is not proved: no refusal line "repulsive" follows an attempted drink.

## 4. Tree, FITNESS and shield timing: do these fights support the rule?

The maintainer was told: spend the tree only when the lock pieces stand; FITNESS if the tree takes weariness. This log (one fight, both seats):

| Observation | Evidence | Supports the rule? |
|---|---|---|
| The WINNER touched the tree 22 times (253, 556, 856, 1156, 1440, 1758, 2076, 2374, 2649, 2913, 3221, 3528, 3843, 4191, 4720, 5017, 5525, 5854, 6235, 6584, 6878, 7739); the logger's tracker saw "Target Used Tree" only 15 times | tracker `lock N/5` at the touch: 0 in 8, 1 in 12, 2 in 2 | **No.** He spent it every time it was ready, with at most 2 of 5 lock pieces standing (his side's own count, ANOTHER PLAYER's belief of ANOTHER PLAYER) |
| It cost him nothing | the one 4/5 soft lock (4230) came 39 rows after a touch (4191) and he broke it with SHRUGGING, a salve, aurum, a pipe and quicksilver; the next touch was 4720 | Shows a Serpent holds enough non-tree cures that the tree is not what saves him against a SOFT lock |
| The tree took weariness at 11 of the 19 touches with a cure line | cured lists at 856, 1156, 1758, 2374, 2649, 3528, 4191, 4720, 5017, 5525, 5854 name weariness | Half of the rule's premise (the tree takes weariness) is seen. FITNESS is not seen on either side |
| The LOSER had the tree ready and unused for his last 736 rows | ready 7451, last touch 7208, dead 8187, `PAR` in 54 of 94 prompts | **Yes, in the other sense:** paralysis kept the tree out of reach exactly when the hard lock stood. Serpent dossier already says "Touching the tree on approach to the lock, before paralysis, delays the lock" (`.claude/classes/serpent.md`:2345) |
| He spent the tree earlier on clumsiness and weariness | 11 of 14 touches | Consistent with the rule being broken early; whether holding the tree would have saved him is UNVERIFIED (paralysis re-lands every pair of pricks) |

Verdict: the log **does not test FITNESS** and shows the winner ignoring "tree only when pieces stand" without penalty (he faced a soft lock), while the loser's one real problem was a tree he could not use through paralysis. The rule fits a defender facing a TRUE lock; it is not proved for a soft lock. Shield timing: the shield was flayed 5 times (2879, 5301, 5398, 7341, 7507) and rebounding 19, so neither held past the whip.

## 5. Lessons, marked against our data

Marks: COPY = do it, our kb agrees; BEAT = our data says we can do better; AVOID = do not copy.

| # | Lesson | Mark | Our data and source |
|---|---|---|---|
| 1 | The Serpent keeps paralysis up with curare on the first venom of every prick, so the tree and the sip stay out of reach | COPY (offense, Serpent) | Built: curare DSTAB until paralysis reads 0.90 (`.claude/classes/serpent.md`:189-196); `kb/mechanics/foundations.md`:41 |
| 2 | Finish with voyria at once after the passive cure fires, then re-send it | SUPERSEDED (see the correction below) | `.claude/classes/serpent.md`:863 says voyria is "not a route: no Serpent ability stops a sip"; this fight shows a top Serpent ending on it. The pieces that stood at the end were anorexia (no eating or drinking: `afflictions.json`), slickness, impatience and paralysis. `kb/afflictions/locks.md` already says to reapply before the next tick. The maintainer's ACCELERATE word of 2026-12-17 (`locks.md`:72) fits. Not proved that anorexia stops the immunity sip; send to live check (an Apostate with ANO trying `SIP IMMUNITY`) |
| 3 | Hypnosis SUGGEST then SNAP between venoms to add masochism, disloyalty, impatience | COPY | Built as the `zz`/`vv` chain and the `xx` lock chain (`serpent.md`:848 table) |
| 4 | Flay rebounding every time it is raised (19) and the shield (5); swap dirk and whip (24-25 swaps) | COPY (it works), AVOID (do not rely on a flayed defence) | Our Apostate: DAEGGER bypasses rebounding (`apostate.md`:831); defence: do not spend a balance re-raising rebounding after each flay |
| 5 | Take the tree on cooldown at 0-2 pieces | AVOID for our lock fights | `serpent.md`:2345 (tree on approach before paralysis delays the lock); against a hard lock paralysis blocks the tree. Not proved for a soft lock (section 4) |
| 6 | Pairs that all carry paralysis (117 of 128) | AVOID | A Serpent eats magnesium every balance (118 eats); `apostate.md`:407 "lower paralysis priority when curseward is up" and Dossier "Paralysis moves his next attack by about 0.9 s". BEAT: the 4/5 came from `sicken anorexia`, a pair no herb breaks in one eat |
| 7 | Let clumsiness stand on the lock builder | AVOID | 29 of 157 curses lost; Dossier "Clumsiness takes the first curse of a pair"; cure clumsiness first (aurum or tree) |
| 8 | A passive cure (Baalzadeen SYPHON) that takes voyria buys one cycle | COPY as defence | `locks.md` "Passive cures and voyria"; it did not prevent the second voyria |
| 9 | Quicksilver Fangbarrier | COPY as defence; ineffective alone | 3 raised; the Serpent still lands venoms after a SLICKNESS/FLAY strip (`serpent.md`:2343 "slickness or a bare FLAY strips it") |

**For our offense with a Serpent:** (2) is the most useful new fact: the kill came from the five pieces plus voyria, in about 85 rows after the first full lock, after 8,000 rows of soft lock. Our Serpent already holds voyria back to the finish (`serpent.md`:189-196), so the open question is the conflict above.
**For our defence against a Serpent:** keep the tree for the moment paralysis is gone and three or more pieces stand; keep a sip of immunity available BEFORE anorexia lands; treat clumsiness and impatience as the pieces that decide it.

## 6. Open

- Is the death line at 8186 the voyria death line? (`kb/raw/abadmin/venom_voyria_1297.txt` says only "a quick death".) Live check: needs an affliction-show or death-line capture; not yet asked.
- Does anorexia stop `SIP IMMUNITY`? `afflictions.json` says anorexia "prevents you from eating or drinking almost anything at all"; no capture of a refusal in this log.
- Row to seconds: this log has no clock; the fight length is UNKNOWN.

**Corrected by the maintainer (2026-12-17):** "Yes voyria is a kill route if truelocked but... at that point so is damage or anything else. People dont use voyria because there are faster ways to kill them after locking them." So this row is NOT a COPY and NOT a conflict with our Serpent doc: a truelocked target dies to anything, and the lesson is to take the class's FASTEST finisher after the lock (a finisher table per class is the build).
