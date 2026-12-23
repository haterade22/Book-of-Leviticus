# Combat logs

Verbatim text of combat logs, kept as evidence. Never edited after they are filed; what each one
shows is written up in a curated page that cites it.

**The one exception (2026-12-23):** personal data of a real person is replaced in place, never the game text around it: the login host line
(`[removed]`), the rows of a private message list, and a user name in a path (`<user>`). The number of lines stays, because pages cite
lines. Gate: `tools/check_secrets.py` (kinds login-host, inbox, user-path, own-name).

| File | Fight | Whose log | Curated in |
|---|---|---|---|
| 2026-08-19_leviticus_blademaster-vs-sentinel_loss_Sentinel.txt | Our Blademaster dies to Grulk, a Sentinel, 123 s, by SKULLBASH. Copied unchanged from the user's desktop on 2026-11-01. Millisecond prompts | Ours, before the fight recorder existed | [.claude/classes/sentinel.md](../../../.claude/classes/sentinel.md), [docs/kill-paths.md](../../../docs/kill-paths.md) |
| 2026-10-11_shikudo-vs-runewarden-snb_attacker.txt | A Shikudo monk (staff "a twisted oaken staff") kills Claes, a Runewarden (sword and Shield of Absorption), by DISPATCH, about 86 s | The Shikudo's | [combat/shikudo.md](../../combat/shikudo.md), [combat/runewarden-snb.md](../../combat/runewarden-snb.md) |
| 2026-10-11_runewarden-snb-vs-shikudo_defender.txt | Claes kills Dominius, a Shikudo monk ("a dark ash wood staff"), by impale and DISEMBOWEL, Oniar Estate arena | Claes's (the Runewarden) | the same two pages |
| 2026-10-11_mystor_shikudo-vs-depthswalker_loss_EveP2TVe.txt | Mystor (Shikudo) loses to Belaziel, a Depthswalker: SHADOW DICTATE, about 49 s (Colosseum arena) | Mystor's (the Shikudo); he ran MIND SAPIENCE on the opponent in five of six | [combat/shikudo.md](../../combat/shikudo.md) |
| 2026-10-11_mystor_shikudo-vs-infernal-dwc_win_FceAmb0o.txt | Mystor (Shikudo) beats Agathon, an Infernal with two scimitars (DSL); finished with KAI CHOKE | Mystor's (the Shikudo); he ran MIND SAPIENCE on the opponent in five of six | [combat/shikudo.md](../../combat/shikudo.md) |
| 2026-10-11_mystor_shikudo-vs-apostate_win_LcJC-rJ5.txt | Mystor (Shikudo) beats Agathon as an Apostate (deadeyes, truestare, daegger, loyals) | Mystor's (the Shikudo); he ran MIND SAPIENCE on the opponent in five of six | [combat/shikudo.md](../../combat/shikudo.md) |
| 2026-10-11_mystor_shikudo-vs-infernal-dwc_win_c.iJVmpL.txt | Mystor (Shikudo) beats Agathon, Infernal DSL; finished with MIND SCYTHE | Mystor's (the Shikudo); he ran MIND SAPIENCE on the opponent in five of six | [combat/shikudo.md](../../combat/shikudo.md) |
| 2026-10-11_mystor_shikudo-vs-shaman_loss_t54WWU6b.txt | Mystor (Shikudo) loses to Agathon as a Shaman (curse, jinx, invoke), truelocked; no Sapience in this log | Mystor's (the Shikudo); he ran MIND SAPIENCE on the opponent in five of six | [combat/shikudo.md](../../combat/shikudo.md) |
| 2026-10-11_mystor_shikudo-vs-infernal-dwc_win_vNTjvghY.txt | Mystor (Shikudo) beats Agathon, Infernal DSL; finished with KAI CHOKE | Mystor's (the Shikudo); he ran MIND SAPIENCE on the opponent in five of six | [combat/shikudo.md](../../combat/shikudo.md) |
| 2026-11-03_shikudo-group-alias-2.txt | The same day, 10:21-10:26, the same party, on v4.7.471. We died to two Depthswalkers. It holds `ours/2026-11-03_102138_Tabethys` and about 100 s after it, so `kb_timing.SAME_FIGHT` keeps it out of every count. It holds other players' tells; the user chose to file it | Ours, screen log | [combat/shikudo.md](../../combat/shikudo.md), [docs/kill-paths.md](../../../docs/kill-paths.md) |
| 2026-11-03_shikudo-group-alias.txt | Our first alias-round fight with people attacking: a party led by Tabethys, 07:56-08:22, with no death for us. It holds the three recordings `ours/2026-11-03_080944_Lauryyn`, `081009_Froedine` and `081532_Tabethys`, so `kb_timing.SAME_FIGHT` keeps it out of every count. It holds other players' tells; the user chose to file it | Ours, screen log, with the echoes that a recording leaves out | [mechanics/balance-and-queueing.md](../../mechanics/balance-and-queueing.md), [combat/shikudo.md](../../combat/shikudo.md) |
| 2026-11-07_serpent-spar-saibel.txt | A spar on v4.7.478, 16:47:12-16:48:40: we are a Serpent, raw rounds (`zz`, then `sr` from the `say lol what` on), against Saibel, who only cured and never attacked. No death and no kill. The recording `ours/2026-11-07_164635_Saibel` holds all of it, so `kb_timing.SAME_FIGHT` keeps it out of every count. It shows the package's echoes that the recording leaves out: `(((( BALANCE: x ))))`, `[V3] States reset`, `[ClassDetect]`, and the typed `zz` and `sr`. It is from OUR seat, so it gives inputs about our seat only: Saibel's eat recovery is never printed | Ours, screen log | [.claude/classes/serpent.md](../../../.claude/classes/serpent.md), [sim/rules.md](../../sim/rules.md) (`attack.cost.own.*`, `attack.gap.own`) |
| 2026-10-19_tabethys_magi-group_kalys_o6UKnyyy.txt | Tabethys (Magi) leads a group (Agathon, Ryzant, Valkael, Naxx) on the World Tree and kills Kalys, a Serpent, with STORMHAMMER at about 50% health: magma, dehydrate, dehydrate, then two stormhammers | Tabethys's (the Magi) | [.claude/classes/magi.md](../../../.claude/classes/magi.md) ("In play"), `kb/CONFLICTS.md` Resolved 2026-10-19, #37 and #38 |
| 2026-10-27_shikudo-group-mhaldor.txt | A party of six against four (Sadey, Kutcher, Akri, Crixos), fought with `sr` (the lock offense) in Rain and Oak | The user's screen, converted from the Mudlet HTML export, blank rows removed | [kb/combat/shikudo.md](../../combat/shikudo.md) |
| 2026-11-20_mnemosyne-nightmare-death.txt | We die in a Mnemosyne explore sweep (swarm on) to a manifested nightmare, about 15,696 max HP. Recklessness hid our health (prompt read full until FITNESS cured it at 13:08:43:721); the shield rose and its hits still landed; the last row is the 1659 psychic kill | Ours (profile log) | [mechanics/mnemosyne-affixes.md](../../mechanics/mnemosyne-affixes.md), [afflictions/README.md](../../afflictions/README.md) |
| 2026-12-04_bravado-blazing-deaths.txt | We die three times in Mnemosyne ripple 45 (Blazing, Bravado) on v4.7.602, a Magi, 09:40-09:49: the inferno, then Celepharn twice. Bravado's perpetual recklessness keeps the prompt at full health from GO to the end, so every decision row says `hp=100`. Excerpts of `wades/deaths/2026-12-04_094543.txt` and `094736.txt`. Used by `test_hidden_health_2026_12_04.lua` and the hidden-health estimate (`basher/018`). |
| 2026-12-16_tabethys_magi-vs-magi_win_Xd6XzKWI.txt | Tabethys (Magi) drills Sprucebruce (Apostate) and then kills Aegoth (Magi, a clanmate who only cures) with MAGMA, DEHYDRATE x2, FULMINATE, MUDSLIDE, EMANATION WATER, FREEZE x2; death by healthleech. 5,980 lines | Tabethys's (the Magi), public paste `Xd6XzKWI` | [combat/fights](../../combat/fights/2026-12-16_tabethys_magi-vs-magi_win_Xd6XzKWI.md), [.claude/classes/magi.md](../../../.claude/classes/magi.md) |
| 2026-12-16_tabethys_magi-vs-misadventure_loss_Ab~4gsWF.txt | The next log of the same session: no fight; ends with her own SUICIDE ("slain by misadventure"). Holds the Deathsight dates (03:28-03:53) that time the Aegoth kills | Tabethys's, paste `Ab~4gsWF` | [combat/fights](../../combat/fights/2026-12-16_tabethys_magi-vs-misadventure_loss_Ab~4gsWF.md) |
| 2026-12-16_tabethys_magi-vs-misadventure_loss_y2H~LHFz.txt | The Death labyrinth and a second SUICIDE; no fight | Tabethys's, paste `y2H~LHFz` | [combat/fights](../../combat/fights/2026-12-16_tabethys_magi-vs-misadventure_loss_y2H~LHFz.md) |
| 2026-12-16_tabethys_magi-vs-denizen_nofight_wY2YzV.Z.txt | Labyrinth, shopping, arena commentary; one denizen kill (Dr. Kortoxian, 11,700 fire). No death although the sender called it a loss | Tabethys's, paste `wY2YzV.Z` | [combat/fights](../../combat/fights/2026-12-16_tabethys_magi-vs-denizen_nofight_wY2YzV.Z.md) |
| 2026-12-16_tabethys_infernal-vs-sentinel_loss_0qM6svmi.txt | Tabethys (Infernal) loses a Rampage 1v1 to Haeron (Sentinel, class inferred from his artefacts: no WHO row). 10,713 lines of a session, the fight from about line 4577 | Tabethys's, paste `0qM6svmi` | [combat/fights](../../combat/fights/2026-12-16_tabethys_infernal-vs-sentinel_loss_0qM6svmi.md), [.claude/classes/sentinel.md](../../../.claude/classes/sentinel.md) |
| 2026-12-16_tabethys_infernal-vs-priest_loss_Sm5kTj7i.txt | Tabethys (Infernal) loses a Rampage game to Atalkez (Priest, inferred from abilities): two mana drains, then ANGEL ABSOLVE. The first Priest fight filed | Tabethys's, paste `Sm5kTj7i` | [combat/fights](../../combat/fights/2026-12-16_tabethys_infernal-vs-priest_loss_Sm5kTj7i.md), [.claude/classes/priest.md](../../../.claude/classes/priest.md) |
| 2026-12-16_sprucebruce_apostate-vs-bard_loss_1cmdikIP.txt | A spar: Salisa, a Bard of Woe, kills an Apostate (Sprucebruce, read from "He is loyal to Sprucebruce" on his demons; the export says "Infernal profile") with RECITE SLITH after Sunset, at crescendo 4. Mudlet 5.1.2 export of 2026-12-16, converted by `tools/kb_log_import.py`, nothing removed (one tell each way and his own party calls stay, as in the earlier logs). No time in the prompts, so `kb_timing` and `kb_replay` skip it. `[AFF]:`, `[DEF]:`, `Damage Taken`, the 6-number limb tuple and `-- Target ... --` are his system's echoes | The Apostate's (victim side) | [combat/fights/2026-12-16_sprucebruce_vs-bard-salisa.md](../../combat/fights/2026-12-16_sprucebruce_vs-bard-salisa.md) |
| 2026-12-16_sprucebruce_apostate-vs-bard_loss_EP_u7Wfg.txt | The same two, the same route: nomos + punctuate strips shield and rebounding in one action, Sunset left, SLITH at crescendo 2. Converted the same way, nothing removed | The Apostate's (victim side) | the same page |
| 2026-12-17_sprucebruce_apostate-vs-serpent_loss_PmCcQWxy.txt | Sprucebruce (Apostate, inferred as in the 12-16 spars) loses a long arena fight to Archaeon (Serpent): 8,206 rows, no clock, killed by voyria after a full lock (8102-8187). Export `unlabelled_PmCcQWxy.html`, Mudlet 4.18.3, converted, nothing removed. Prompts carry no time | The Apostate's (victim side) | [combat/fights/2026-12-17_sprucebruce_apostate-vs-serpent_loss_PmCcQWxy.md](../../combat/fights/2026-12-17_sprucebruce_apostate-vs-serpent_loss_PmCcQWxy.md) |
| 2026-12-17_miz_runewarden-vs-apostate_win_zG-BBsqE.txt | Miz (Runewarden, dual cutting, falcon) kills Proficy (Apostate) by BISECT at about 21% health in an arena free-for-all, 2,145 rows, no clock. Export `unlabelled_zG-BBsqE.html` | Miz's (the Runewarden) | [combat/fights/2026-12-17_miz_runewarden-vs-apostate_win_zG-BBsqE.md](../../combat/fights/2026-12-17_miz_runewarden-vs-apostate_win_zG-BBsqE.md) |
| 2026-12-17_unknown_jester-monk-vs-serpent-knight_win_ZFg8NcfR.txt | "Pairs": a 2v2 party duel, a Jester (logger, name not printed) and Jarpa (Tekura Monk) beat Aodfionn and Kalys (Serpent) in 187 s. Centisecond stamps in every prompt. Export `pairs_ZFg8NcfR.html` | The Jester's | [combat/fights/2026-12-17_unknown_jester-monk-vs-serpent-knight_win_ZFg8NcfR.md](../../combat/fights/2026-12-17_unknown_jester-monk-vs-serpent-knight_win_ZFg8NcfR.md) |
| 2026-12-17_miz_runewarden-group-vs-serpent-group_noresult_Xp-k2Ckc.txt | A fragment of Miz's group fight against Crixos, Kalys, Armali and Salisa; no result. Export `unlabelled_Xp-k2Ckc.html` | Miz's | [combat/fights/2026-12-17_miz_two-fragments_Xp-k2Ckc_JNBNt3uS.md](../../combat/fights/2026-12-17_miz_two-fragments_Xp-k2Ckc_JNBNt3uS.md) |
| 2026-12-17_oowhu7_alchemist-vs-serpent_noresult_JNBNt3uS.txt | 127 rows, 5.5 s: Oowhu7 (Alchemist) against Sohl (Serpent); no result. Export `unlabelled_JNBNt3uS.html` | Oowhu7's | the same page |
| 2026-12-17_tabethys_apostate-vs-psion_win_4SX0tqDC.txt | Tabethys (Apostate) vs Ulvin (Psion): WIN, a full lock, a jaguar trample and BEHEAD. 7,205 lines. Mudlet HTML export pasted by the maintainer 2026-12-17, converted by `tools/kb_log_import.py`; no clock; the file date is the paste date, not the play date | Tabethys's (a Magi unless the name says otherwise), ANOTHER PLAYER | [combat/fights](../../combat/fights/2026-12-17_tabethys_apostate-vs-psion_win_4SX0tqDC.md), [combat/tabethys-as-magi.md](../../combat/tabethys-as-magi.md) |
| 2026-12-17_tabethys_apostate-vs-runewarden_loss_Os9e6eNs.txt | Tabethys (Apostate) vs Crixos (Runewarden): LOSS, blind from recklessness, then BISECT. 2,055 lines. Mudlet HTML export pasted by the maintainer 2026-12-17, converted by `tools/kb_log_import.py`; no clock; the file date is the paste date, not the play date | Tabethys's (a Magi unless the name says otherwise), ANOTHER PLAYER | [combat/fights](../../combat/fights/2026-12-17_tabethys_apostate-vs-runewarden_loss_Os9e6eNs.md), [combat/tabethys-as-magi.md](../../combat/tabethys-as-magi.md) |
| 2026-12-17_tabethys_infernal-vs-priest_loss_cbL3jC.txt | Tabethys (Infernal) vs Maylina (Priest) in a raid: LOSS, blind and locked, killed with no damage line. 5,612 lines. Mudlet HTML export pasted by the maintainer 2026-12-17, converted by `tools/kb_log_import.py`; no clock; the file date is the paste date, not the play date | Tabethys's (a Magi unless the name says otherwise), ANOTHER PLAYER | [combat/fights](../../combat/fights/2026-12-17_tabethys_infernal-vs-priest_loss_cbL3jC.md), [combat/tabethys-as-magi.md](../../combat/tabethys-as-magi.md) |
| 2026-12-17_tabethys_magi-vs-alchemist_loss_y0XCFCZH.txt | Tabethys (Magi) vs Naytorlin (Alchemist), arena Rampage: LOSS, AURIFY with both her health and mana under the line. 2,822 lines. Mudlet HTML export pasted by the maintainer 2026-12-17, converted by `tools/kb_log_import.py`; no clock; the file date is the paste date, not the play date | Tabethys's (a Magi unless the name says otherwise), ANOTHER PLAYER | [combat/fights](../../combat/fights/2026-12-17_tabethys_magi-vs-alchemist_loss_y0XCFCZH.md), [combat/tabethys-as-magi.md](../../combat/tabethys-as-magi.md) |
| 2026-12-17_tabethys_magi-vs-dragon_loss_uwg-Frev.txt | Tabethys (Magi) vs Antoninus (Dragon skills): LOSS, two own Holocausts and a DEVOUR. 2,178 lines. Mudlet HTML export pasted by the maintainer 2026-12-17, converted by `tools/kb_log_import.py`; no clock; the file date is the paste date, not the play date | Tabethys's (a Magi unless the name says otherwise), ANOTHER PLAYER | [combat/fights](../../combat/fights/2026-12-17_tabethys_magi-vs-dragon_loss_uwg-Frev.md), [combat/tabethys-as-magi.md](../../combat/tabethys-as-magi.md) |
| 2026-12-17_tabethys_magi-vs-dragon_win_8v-RNY28.txt | Tabethys (Magi) vs Arcturus (Dragon), raid log: he fled once, she caught him and a fire/water loop killed him. 10,917 lines. Mudlet HTML export pasted by the maintainer 2026-12-17, converted by `tools/kb_log_import.py`; no clock; the file date is the paste date, not the play date | Tabethys's (a Magi unless the name says otherwise), ANOTHER PLAYER | [combat/fights](../../combat/fights/2026-12-17_tabethys_magi-vs-dragon_win_8v-RNY28.md), [combat/tabethys-as-magi.md](../../combat/tabethys-as-magi.md) |
| 2026-12-17_tabethys_magi-vs-dragon_win_ZRskcmIb.txt | Tabethys (Magi) vs Belaziel (Dragon): eleven rounds of one opener against a target that leaves and heals; the kill is a stormhammer. 6,691 lines. Mudlet HTML export pasted by the maintainer 2026-12-17, converted by `tools/kb_log_import.py`; no clock; the file date is the paste date, not the play date | Tabethys's (a Magi unless the name says otherwise), ANOTHER PLAYER | [combat/fights](../../combat/fights/2026-12-17_tabethys_magi-vs-dragon_win_ZRskcmIb.md), [combat/tabethys-as-magi.md](../../combat/tabethys-as-magi.md) |
| 2026-12-17_tabethys_magi-vs-dragon_win_u7UW34N2.txt | Tabethys (Magi) vs Belaziel (Dragon), short kill: a conflagration at 35% and DESTROY at 21%. 4,210 lines. Mudlet HTML export pasted by the maintainer 2026-12-17, converted by `tools/kb_log_import.py`; no clock; the file date is the paste date, not the play date | Tabethys's (a Magi unless the name says otherwise), ANOTHER PLAYER | [combat/fights](../../combat/fights/2026-12-17_tabethys_magi-vs-dragon_win_u7UW34N2.md), [combat/tabethys-as-magi.md](../../combat/tabethys-as-magi.md) |
| 2026-12-17_tabethys_magi-vs-infernal_loss_3MTvnMAb.txt | Tabethys (Magi) vs Proficy (Infernal): LOSS, her own Holocaust and two burst rounds. 3,187 lines. Mudlet HTML export pasted by the maintainer 2026-12-17, converted by `tools/kb_log_import.py`; no clock; the file date is the paste date, not the play date | Tabethys's (a Magi unless the name says otherwise), ANOTHER PLAYER | [combat/fights](../../combat/fights/2026-12-17_tabethys_magi-vs-infernal_loss_3MTvnMAb.md), [combat/tabethys-as-magi.md](../../combat/tabethys-as-magi.md) |
| 2026-12-17_tabethys_magi-vs-magi_win_M4bvn9rZ.txt | Tabethys (Magi) vs Pharaus (Magi): the last duel of a Rampage finale, ended by a freeze and glaciate. 11,310 lines. Mudlet HTML export pasted by the maintainer 2026-12-17, converted by `tools/kb_log_import.py`; no clock; the file date is the paste date, not the play date | Tabethys's (a Magi unless the name says otherwise), ANOTHER PLAYER | [combat/fights](../../combat/fights/2026-12-17_tabethys_magi-vs-magi_win_M4bvn9rZ.md), [combat/tabethys-as-magi.md](../../combat/tabethys-as-magi.md) |
| 2026-12-17_tabethys_magi-vs-magi_win_mV9yn4uA.txt | Tabethys (Magi) vs Lyrin (Magi): an Arena duel, won by a pure fire ladder and DESTROY. 2,996 lines. Mudlet HTML export pasted by the maintainer 2026-12-17, converted by `tools/kb_log_import.py`; no clock; the file date is the paste date, not the play date | Tabethys's (a Magi unless the name says otherwise), ANOTHER PLAYER | [combat/fights](../../combat/fights/2026-12-17_tabethys_magi-vs-magi_win_mV9yn4uA.md), [combat/tabethys-as-magi.md](../../combat/tabethys-as-magi.md) |
| 2026-12-17_tabethys_magi-vs-monk_win_QiEV9NNT.txt | Tabethys (Magi) vs Ilsevar (Tekura Monk): a fire route that kills only after his shield and his healing are worn down. 2,325 lines. Mudlet HTML export pasted by the maintainer 2026-12-17, converted by `tools/kb_log_import.py`; no clock; the file date is the paste date, not the play date | Tabethys's (a Magi unless the name says otherwise), ANOTHER PLAYER | [combat/fights](../../combat/fights/2026-12-17_tabethys_magi-vs-monk_win_QiEV9NNT.md), [combat/tabethys-as-magi.md](../../combat/tabethys-as-magi.md) |
| 2026-12-17_tabethys_magi-vs-priest_loss_pG3d-L8a.txt | Tabethys (Magi) vs Torvald (Priest), arena free-for-all: LOSS, a long hold-out ended by WRATH and ABSOLVE at full health and mana. 7,832 lines. Mudlet HTML export pasted by the maintainer 2026-12-17, converted by `tools/kb_log_import.py`; no clock; the file date is the paste date, not the play date | Tabethys's (a Magi unless the name says otherwise), ANOTHER PLAYER | [combat/fights](../../combat/fights/2026-12-17_tabethys_magi-vs-priest_loss_pG3d-L8a.md), [combat/tabethys-as-magi.md](../../combat/tabethys-as-magi.md) |
| 2026-12-17_tabethys_magi-vs-psion_win_FgrEkMN2.txt | Tabethys (Magi) vs Ulvin (Psion), arena free-for-all: a fire/water loop, then Freeze, Freeze, Glaciate kills from about 60% (SINGLE). 36,171 lines. Mudlet HTML export pasted by the maintainer 2026-12-17, converted by `tools/kb_log_import.py`; no clock; the file date is the paste date, not the play date | Tabethys's (a Magi unless the name says otherwise), ANOTHER PLAYER | [combat/fights](../../combat/fights/2026-12-17_tabethys_magi-vs-psion_win_FgrEkMN2.md), [combat/tabethys-as-magi.md](../../combat/tabethys-as-magi.md) |
| 2026-12-17_tabethys_magi-vs-runewarden_loss_Uez6tOCQ.txt | Tabethys (Magi) vs Mizik (Runewarden): LOSS, a 1,300-prompt fight ended by head route, mana drain, truelock and BISECT. 5,558 lines. Mudlet HTML export pasted by the maintainer 2026-12-17, converted by `tools/kb_log_import.py`; no clock; the file date is the paste date, not the play date | Tabethys's (a Magi unless the name says otherwise), ANOTHER PLAYER | [combat/fights](../../combat/fights/2026-12-17_tabethys_magi-vs-runewarden_loss_Uez6tOCQ.md), [combat/tabethys-as-magi.md](../../combat/tabethys-as-magi.md) |
| 2026-12-17_tabethys_magi-vs-serpent_loss_94Frpqxo.txt | Tabethys (Magi) vs Sohl (Serpent): LOSS, anorexia shut the herbs, then the scytherus bomb. 1,032 lines. Mudlet HTML export pasted by the maintainer 2026-12-17, converted by `tools/kb_log_import.py`; no clock; the file date is the paste date, not the play date | Tabethys's (a Magi unless the name says otherwise), ANOTHER PLAYER | [combat/fights](../../combat/fights/2026-12-17_tabethys_magi-vs-serpent_loss_94Frpqxo.md), [combat/tabethys-as-magi.md](../../combat/tabethys-as-magi.md) |
| 2026-12-17_tabethys_magi-vs-serpent_win_4_mWCLES.txt | Tabethys (Magi) vs Gavai (Serpent): a Rampage finale won with timed holocaust globes. 4,485 lines. Mudlet HTML export pasted by the maintainer 2026-12-17, converted by `tools/kb_log_import.py`; no clock; the file date is the paste date, not the play date | Tabethys's (a Magi unless the name says otherwise), ANOTHER PLAYER | [combat/fights](../../combat/fights/2026-12-17_tabethys_magi-vs-serpent_win_4_mWCLES.md), [combat/tabethys-as-magi.md](../../combat/tabethys-as-magi.md) |
| 2026-12-17_tabethys_magi-vs-unknown_loss_idqy2V9N.txt | Tabethys (Magi) loses to Austere: three atlatl spears in a raid, then the wings escape fails. 11,517 lines. Mudlet HTML export pasted by the maintainer 2026-12-17, converted by `tools/kb_log_import.py`; no clock; the file date is the paste date, not the play date | Tabethys's (a Magi unless the name says otherwise), ANOTHER PLAYER | [combat/fights](../../combat/fights/2026-12-17_tabethys_magi-vs-unknown_loss_idqy2V9N.md), [combat/tabethys-as-magi.md](../../combat/tabethys-as-magi.md) |
| 2026-12-17_tabethys_magi-vs-unknown_loss_j-TjwlVv.txt | Tabethys (Magi) dies to Austere again: a full prep, then two atlatl spears. 139 lines. Mudlet HTML export pasted by the maintainer 2026-12-17, converted by `tools/kb_log_import.py`; no clock; the file date is the paste date, not the play date | Tabethys's (a Magi unless the name says otherwise), ANOTHER PLAYER | [combat/fights](../../combat/fights/2026-12-17_tabethys_magi-vs-unknown_loss_j-TjwlVv.md), [combat/tabethys-as-magi.md](../../combat/tabethys-as-magi.md) |
| 2026-12-17_tabethys_unknown-vs-group_loss_7l0FmiWY.txt | Tabethys vs a four-player raid (Dragon, Serpent, Monk-type, Jester): LOSS, a group truelock and an arrow. 403 lines. Mudlet HTML export pasted by the maintainer 2026-12-17, converted by `tools/kb_log_import.py`; no clock; the file date is the paste date, not the play date | Tabethys's (a Magi unless the name says otherwise), ANOTHER PLAYER | [combat/fights](../../combat/fights/2026-12-17_tabethys_unknown-vs-group_loss_7l0FmiWY.md), [combat/tabethys-as-magi.md](../../combat/tabethys-as-magi.md) |
| 2026-12-19_mystor_shaman-vs-serpent_loss_3f12b882.txt | Mystor (Shaman) dies to Pharaus, a Serpent (dirk + buckler, opened with a Lupine bow and anti-magic), Oniar Estate arena, 18:23:27-18:27:35 Central; "You have been slain by Pharaus." at 18:27:29. Converted from Mystor's own "Achaea Live" HTML recording (its `line` events, `started_at` + `offset_ms` as Central time); 3 chat rows left out | Mystor's (the Shaman); ANOTHER PLAYER | [.claude/classes/serpent.md](../../../.claude/classes/serpent.md) |

## How they were made

The user shared both as Mudlet HTML exports ("main console extract", Mudlet 4.19.1) from a public
log site. They were converted to text with one physical line per row: `<br>` to a newline, tags
dropped, entities decoded. Nothing else changed, except that **log 2 drops eight rows of public
channel chat** ((Order) herald, (Cyrene) city, (Market)), which had nothing to do with the fight.

Reading them:
- **Neither log is from this package.** Echo lines such as `Processed Affliction(Weariness)`,
  `[AFF]: ...`, `[Legacy]: Curing against SnB`, `YOU HIT PARRY!!`, `--- THEY TOUCHED TREE ---`
  and the `Envenomed:` / `Sliced:` / `Shield:` blocks are the loggers' own systems, not game text.
- **Log 1:** a trailing `..` after a line's final `.` is the logger's marker (a cyan span in the
  HTML), so `...thigh of Claes...` is the game line `...thigh of Claes.` A trailing ` (16.8%)` on
  a damage line is the logger's running limb total. The server wraps at about 150 columns.
- **Log 2:** the server wraps at 96 columns, so long lines arrive in two rows. The logger's system
  gags Claes's own attack lines and prints the `Envenomed:` / `Sliced:` summary instead.
- **Log 1 deletes one game line we wanted:** dawnkick's delayed epilepsy (an empty row stands
  just before `Processed Affliction(Epilepsy)`, about 2 s after the kick).

### Mystor's six arena logs (shared by the user, 2026-10-11)

**A name collision:** the user saved two DIFFERENT exports as `LcJC-rJ5.html`, Mystor's Apostate fight
(`Downloads/shikudo fights/`, filed here as `..._mystor_shikudo-vs-apostate_win_LcJC-rJ5.txt`) and Claes
vs Pharaus (filed 2026-11-01 as `2026-11-01_claes_runewarden-vs-apostate_loss_LcJC-rJ5.txt`). Cite Mystor's as "Mystor's Apostate log".

Mystor is a Shikudo monk; the user relayed his notes on them (`kb/raw/players/shikudo-2026-10-11.txt`).
Converted the same way (one row per `<br>`); they carried no channel chat, so nothing was removed.
His client runs its own system, which ADDS lines and GAGS (hides) others, printing a summary instead:
- The prompt is two rows: `[B|E] [CDBK] H:<hp> M:<mp> [<x>] [<Form>]:<kata> K:<kai>% [<his afflictions>]`
  then `HH:MM:SS (<n>) [<target>]: <the target's afflictions as his system believes, with %>`.
- `[Zax]: ...` (his afflictions and defences gained and lost, inventory, priority changes, the command
  it sends), `[Curing]: EAT MAGNESIUM` (his curing), `[Bal Spent: 2.1s]` / `[Eq Spent: ...]` /
  `[Eat Recov: ...]` and similar (timings his system measured).
- `You: <Ability> <limb> -> <Target> <Limb>: <pct>%` REPLACES his own attack line (gagged);
  `<Opponent>: <Ability> <limb> -> You` replaces the opponent's; `My <Limb>: <pct>%` is his own limb
  model. ` Kata is N` is appended to game lines, and `[<Form>]: ` prefixed to the kata-chain line.
- `--> <Opponent>: <command>` is what MIND SAPIENCE shows: the OPPONENT's own typed commands. It is the
  most valuable thing in these logs.
- `[<Name>] HP: [====] (<hp>|<max>) (<pct>%)` replaces the game's ASSESS line.

### Tabethys's Magi log (shared by the user, 2026-10-19)

The user shared four Mudlet 4.11.2 HTML exports "from Magi". Only `o6UKnyyy` is a Magi fight, and it is
the one filed here, converted the same way (one row per `<br>`), nothing removed. The other three are
the same player on Apostate (corpse notes "This is the end of those who would trifle with Tabethys",
the same pipe 577156) and are not filed: `mWeyVmzu` (a Magi sparring dummy against a Depthswalker,
then Apostate against Kalys, a Serpent), `dQOamabI` and `Fw51FO2M` (Apostate against Kalys, killed by
vivisect). Their system's echoes, as it prints them (not game text):
- `You: <Spell> -> <Target>` in place of the cast line; `<Plane>: <Stage> -> <Target>` in place of the
  game's resonance lines, which it GAGS (`Earth: Brokenrightarm`, `Fire: Scalded > Burning`,
  `Fire: Blistered`, `Water: Frostbite`, `Water: Stuttering`). So this log does not show our
  `general/022_Resonance_Afflictions` patterns. It does show two game lines it leaves alone: the
  temperance strip and `You fan the heat of <T>'s body into consuming flame.`
- `(||||||||----) 8207 82%` replaces the ASSESS line; `[par 1.00 wea 0.67 ...]` is its target tracker
  (three letters, the chance), sometimes with a trailing hot-springs character whose meaning is not known (it is missing on some lines with `bur 1.00`, e.g. :415-416).
- `=f PVP` / `+f PVP` and `Alias "stmpvp" will now execute: ...` are its queue and alias echoes.
- Apostate logs only (NOT filed, so not checkable here; the user's Downloads, 2026-10-19):
  `[DEYES]: <aff>+ <aff>+`, and a stage word after the tracker, `softpress`, `hardpress`, `lock`.
  v4.7.429 copied the cast and resonance echoes and the idea of a stage word into ours.
- **Two facts from this log that changed our code:** a body mending prints the application line
  AND "The fires consuming <T> diminish somewhat." (:412-413); and both stormhammers that hit went
  at a Kalys shown "here, hidden" (:525, :706), while both misses came after he had left (:482,
  :490, :683).

### The 2026-11-01 batch (shared by the user)

The user added 25 Mudlet HTML exports. `python tools/kb_log_import.py` filed 20 of them as text, and
`--check` matched each one row by row. The other 5 are not new: two are the 2026-10-11 Runewarden logs
(`Pk1qqH9I` is an exact match, `aJnS5zOu` is that log before the channel rows were removed), and three are
copies (`Vr.NkCGD (1)`, `Vr.NkCGD (2)`, `s98kPGv6 (1)`). The exports stay on disk and are git-ignored.

New files use LF line ends. The older files here use CRLF. Their rows are the same otherwise: the
converter reproduces all 2,733 rows of `2026-10-11_shikudo-vs-runewarden-snb_attacker.txt`.

| Id | Logger, class | Opponent, class | Result | Stamps | Notes |
|---|---|---|---|---|---|
| WO7tC3kL | Claes, Runewarden | Proficy, Apostate | win | ms | 1v1 hunt at Oniar, 403 s; impale, disembowel |
| azbErKcK | Claes, Runewarden | Thato, Serpent | loss | ms | truelock, then vomit "suffocating" with recklessness hiding health |
| 4c_SeyaA | Claes, Runewarden | Reyl, Pariah | loss | ms | SCOURGE |
| CxxKSMq | Claes, Runewarden | Blonk, Runewarden (two handed) | loss | ms | sweep, impale, 2700 unblockable |
| s98kPGv6 | Claes, Runewarden | Talo, Air Lord | loss | ms | pressure counter, clap at 6 |
| WKuEakBZ | Claes, Runewarden | Talo, Pariah | loss | ms | Latency, voyria |
| Vr.NkCGD | Claes, Runewarden | Talo, Pariah | loss | ms | Latency, voyria |
| LcJC-rJ5 | Claes, Runewarden | Pharaus, Apostate | loss | ms | truelock, ankheg trample, VIVISECT |
| J7Xnr_Jg | Claes, Runewarden | Sjeng, Runewarden | win | ms | BISECT |
| X8pRorzR | Nikita, Depthswalker | Archaeon, Serpent | win | cs | truelock, death by symptoms |
| kAQnlFAW | Nikita, Depthswalker | Anzerloi, Bard | win | cs | Degeneration capstone |
| L8LSw7xD | Nikita, Depthswalker | Anzerloi, Bard | win | cs | SHADOW DICTATE |
| 2N1HTSWZ | Elmer, Shikudo | Torvald, Runewarden | win | ms | DISPATCH |
| 3ys7NuHA | Elmer, Shikudo | Astarod, Air Lord | win | ms | DISPATCH |
| g-lD00-h | Elmer, Shikudo | Kalys, Serpent | no result | ms | Kalys left |
| Z5cyffxx | Elmer, Alchemist | Seurimas, Serpent | loss | ms | truelock, scytherus bites |
| KtdftABt | unnamed, Blademaster | Kuririn, Tekura monk | win | 1 s | a staged finisher |
| OwkA-G99 | unnamed, Earth Lord | Alyzar, Blademaster | loss | cs | leg breaks, "Planting his foot" rounds; class from ability lines, no HONOURS line |
| JDvzR7j7 | unnamed, Earth Lord | Vothaec, Sentinel; killed by Arcadian guards | loss | cs | |
| uW_VbgR | unnamed, Earth Lord | Vothaec, Sentinel | no result | cs | truelock, log cut |

All 20 are 1v1 by the party check, although people pass through some of them. Classes come from ability
lines and echoes, so a class here is a reading of the log, not a game record. The Blonk class was first read
as Unnamable; runes flash on the weapons (`CxxKSMq` rows 755, 1198, 1305, 1529). Nine logs share one
player's system and several were played within 30 minutes, so do not treat them as independent samples.

**Prompt stamps differ by family, and a row's time is the NEXT prompt's stamp:**
- Claes: `HH:MM:SS:mmm`. Nikita: `HH:MM:SS.cc`; a `.00` stamp prints one second early.
- Elmer: `SS:mmm`, which wraps at 60. Earth Lord: `MM:SS.cc`. Blademaster: `HH:MM:SS`.
- Treat a margin under 0.5 s as unresolved: lag bursts bundle rows.

**What is game text and what is not:**
- **`Balance used: 2.1s.` and `Equilibrium used: 3.40s.` are GAME text.** They have the same colour as
  `Health lost`, and they print before recovery, which a client cannot know. A victim also prints one for an
  imposed loss (`Balance used: 1.4s.`, `OwkA-G99` row 3141). Mystor's `[Bal Spent: 2.1s]` is this line, renamed.
  Claes's logs show `Equilibrium used` but never `Balance used`. No log of ours has either line.
- **These are loggers' echoes:** `Tree (13.916)` and `(4.38)` after a recovery line, `[INR]: 13 Ginseng (586)`,
  `Processed Cures(...)`, `aff+` / `aff-` (Nikita's tracker), and `AST44 clum44` (Elmer's chance that an
  affliction remains). `[Prio]` rows show the logger's live cure priority.

## Our own fight logs (`ours/`)

Since v4.7.418 the package records our own fights (`fightlog`, `misc_scripts/026_Fight_Log.lua`) to
`<profile>/fightlogs/<date>_<time>_<Opponent>.log`. `python tools/fightlog_import.py` copies them
into `ours/` **without the chat** (see "The chat exception" below) and prints a summary of each (opponent, length, how it ended,
the afflictions we got, the commands we sent). Add a log to the table above once it is written up.

### The chat exception: `ours/` holds no other player's words (2026-12-17)

**This is the one exception to "nothing under `kb/raw/` is edited".** The maintainer's standing rule (2026-12-17): other
players' chat (channels, tells, says, party/clan/city/market/web lines, any other player's words) stays out of git and out of
`kb/raw/`; it may live only in the local `.chat/` folder beside the worktrees. Our recorder keeps chat rows in the fight log (the
analysis tools once read party calls there), so the 58 logs of `ours/` filed until 2026-12-17 held 12,529 such rows. Privacy outranks the
evidence rule. Decision, method and consequences: `docs/adrs/003-chat-out-of-raw-logs.md`.

- **The filter** is `tools/chat_filter.py`, a Python port of the chat rules of the fight-log Share cleaner (`S.clean`,
  `misc_scripts/053_Fight_Share.lua`): the rows a GMCP `C` mark tags, channel lines, quotes, words of speech, the words of a quote
  that goes on, the wrapped speaker, `Name: words`, bracket tags. The game's answers to our own configuration stay.
- **New logs:** `tools/fightlog_import.py` files the log through the filter and writes `# chat rows removed: N` as the third header
  row (a count, never the words). The copy in the Mudlet folder keeps everything.
- **The one-time rewrite (2026-12-17):** `python tools/chat_filter.py --rewrite` ran over the 60 filed logs (58 held chat). Every other row is
  byte for byte the original (the diff of each log only removes rows and adds the header line). Line numbers moved, so every
  `ours/<log>:<line>` citation in the repository was remapped by the same row map, and the generated pages were rebuilt.
- **The gate:** `python tools/check_chat_in_raw.py --check` (CI step `chat-in-raw`) fails when a row of `ours/*.log` is chat by the filter.
  A branch that files its own logs with an older importer fails there at the merge: run `python tools/chat_filter.py --rewrite`.
- **Not covered:** the screen logs of the table above (`*.txt`) are other players' and our own client logs; two of them are marked "holds
  other players' tells". They are outside this change.

Each row is `<HH:MM:SS.mmm> <kind> <text>`, so unlike a client log every row has its time. The kinds:

| Kind | Row |
|---|---|
| `\|` | a game line, as the game sent it, even when the package gags it |
| `P` | a prompt |
| `>` | a command we sent: every one, including those sent without an echo (`send(cmd, false)`) |
| `+aff` / `-aff` | an affliction we gained or lost, from GMCP |
| `+def` / `-def` | a defence we gained or lost, from GMCP |
| `+tar` / `-tar` | an affliction our tracker gave the target or took away (its "tar afflicted" and "target cured aff" events), so what we believed can be checked against the lines |
| `#` | a note: the header (version, opponent, our class, why it started, a Serpent's attack-first setting, round delivery) and the stop line (why, rows, seconds) |

Lines the package echoes itself (`(LEVI): ...`) are not recorded, because echoes do not reach triggers.

**Round delivery.** The header ends with `rounds raw` or `rounds alias`, so a control fight can be told from a test
fight. Logs from before that field are `raw`. A Serpent's header has ` | serpent attackfirst on` or `off` just before it
(`aconfig serpent attackfirst`, `026_Fight_Log.lua`:276-284); the Serpent logs from 2026-11-11 (10:21) on have it, all `off`. `rounds` stays the last
field, and `tools/kb_timing.py` reads it wherever it sits (`ROUNDS_FIELD`, :329). With `alias` (`aconfig rounds alias`, Monk only),
the `>` rows hold `setalias lvfree a/b/c` when the text changes and `queue addclear free lvfree` for each press. A
`# alias lvfree holds: ...` row after the header gives the text at the start. We expect the game's run line to name the
alias: `Running queued free command: LVFREE` (first seen 2026-11-02).

When it records: on its own when a player attacks us (the class detector's event), or when we send
a queued command or a raw attack (dstab, doublestab, flay, impulse, bite, behead, execute) naming our target while
that target is a player in the room. A Serpent round queues only `purge`, or the wield with attack-first on, and sends the
attack raw (`ours/2026-11-07_164635_Saibel.log`:276-282). By hand with
`fightlog on [name]`. It stops 3 s after a kill, our death or an arena verdict, after 60 s with
nothing naming the opponent (automatic recordings only), at 50,000 rows, on disconnect, or with
`fightlog off`.

### Tabethys's six pastes (ada-young.com, filed 2026-12-16)

Text conversion of the Mudlet HTML exports like the others (one row per `<br>`, tags dropped, entities decoded). **The play date is 2026-12-16 server time for the four pastes that carry Deathsight dates (03:28-07:11); for `0qM6svmi` and `Sm5kTj7i` it is UNKNOWN, 2026-12-16 is the posting date.** None has a clock, so a duration needs a Deathsight anchor.
**Chat was stripped by us with a script** (the posting package had removed the say, tell and channel heads but left their wrapped tails): the "Most recent tells" blocks, and orphan rows that follow a prompt and either start in lower case or end in a closing quote with no opening one (198 rows over the six files). A capital-start middle row of a long channel line may remain. The pastes carry no player's channel text that we found; a few NPC announcement tails went with them. The pastes link each other ("Post successful! Link: ..."): Xd6XzKWI, Ab~4gsWF, y2H~LHFz, wY2YzV.Z are one session in that order. Her client is not ours: `keneanung:`, `[Curing]:`, `[System]:`, `You: <Spell> -> <Target>`, the bracket tracker rows and the right-aligned vibe words are her loggers' output.
**No parser takes them.** `tools/kb_timing.py --score`, `tools/opponent_model.py` and `tools/pvp_scorecard.py` need our fight-log format (timestamps, `# LEVI fight log` header): all six answer "not one of our recordings" or "no opponent or no rows; skipped". `tools/kb_events.py` and `tools/kb_replay.py` take no log argument; `kb_replay.py` lists the six as "not read" and `kb_timing.py` as "skipped: no prompt family reads it" (generated pages `kb/mechanics/replay.md` and the clocks page were regenerated for that).
