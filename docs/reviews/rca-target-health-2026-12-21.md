# Root cause: a finishing blow at a denizen with full health, v4.7.794, 2026-12-21

**Found by** the independent review of the joined release (Opus), before the push. Severity HIGH.

**What.** `ataxiaBasher_lycanRound` read `gmcp.IRE.Target.Info.hpperc` without its `id`. After a kill the game sends the row of the next target about
0.15 s later (median; UNCHECKED count of the reviewer), and `SETTARGET` and our round go out at once. So "the target is at 7%" was the dead
denizen, and the new DEVOUR rule (at 10% or less, before FRENZY and BISECT) would have opened a new room with DEVOUR in place of FRENZY. 42 rounds of the wade of
2026-12-21 went out in that gap; 14 of them were already a BISECT.

**Why it was not seen.** Each test builds `Target.Info` without an id. `010_Prompt_Running.lua` compares the id and says why; ten other readers did not.

**Fix.** One reader, `ataxiaBasher_infoHp()` (basher/001): nil for another id, for "-1" and for no row. All readers of the basher, the cards and RESTORE use it; `S._targetHp`
(mnemosyne/009) asks the id in its fallback. Not changed: the three attack echo triggers 337 to 339 and the HUD (display only).

**Tests.** `test_lupus_avatar_2026_12_19.lua`, `test_basher_runewarden.lua`, `test_card_draw_wait_2026_12_21.lua`, each with another id.

**Second finding (LOW, fixed).** A pending card of any kind held back Maran and the bloodshield in the bleed stand and the death room for up to 1.2 s.
