# Rounds: survival first

Seats: Claude only (the PM's brief, 2026-12-07). No outside model is dispatched in this debate.

## Round 0

| Version | Model | Point | Verdict | Reason | Change |
|---|---|---|---|---|---|
| v0 to v1 | architect r0 plan 2 | One module with bias, line and danger split | AGREE | Same idea as plan 1, cleaner seams: wades read lines, PvP reads danger | v1 Goal and model use ataxiaGuard [B] |
| v0 to v1 | architect r0 plan 2 | Ramp from 10 | DISAGREE | The maintainer ties spare time to wade 30; 9 of 11 deaths at 21+; ramp is a setting the measure can move | from stays 20 [D] |
| v0 to v1 | architect r0 plan 2 | healScale 0.5 also within 30 s of a pool-heal line | AGREE | The pool line is CONFIRMED (kb/mechanics/mnemosyne-affixes.md:48-58); the affix alone misses a room without a pool | healScale has three sources [B] |
| v0 to v1 | architect r0 plan 2 | Group combat = a friend in the room or sr/srr, not 2+ attackers | AGREE | Plan 1 used groupFight(), which counts enemies: two enemies on us solo got no defence, the worst case | group test replaced [B] |
| v0 to v1 | architect r0 plan 2 | Lift values 50/45/95/2/3000 and hitRunFrom kept at 30 | AGREE | hitRunFrom 30 is the maintainer's own rule of 2026-12-01; plan 1 lowered it | lines table from plan 2 [B] |
| v0 to v1 | architect r0 plan 2 | Danger D = max of parts, hysteresis 0.6/0.3 | AGREE | A max names its reason in one word; plan 1's weighted sum could not | D table from plan 2 [B] |
| v0 to v1 | architect r0 plan 2 | Prompt tick while a hold is up, besides pvpPress | AGREE | Prompt- and timer-driven rounds (blademaster retryTick) bypass the aliases | seam 1 adds the prompt tick [B] |
| v0 to v1 | architect r0 plan 2 | Picker order with EPITOMISE, raze limit, Priest exception, 8 s bound | AGREE | Plan 1 had a 3 s bound shorter than one shield's 3.4 s eq | picker from plan 2 [B] |
| v0 to v1 | architect r0 plan 2 | Reactive regen cap first: two stalled cycles = cap 0 for the room | AGREE | Works with no data; plan 1's default cap 0.5 above 30 was a guess | reactive cap replaces the default [B] |
| v0 to v1 | Claude r0 | Drop plan 1's "leave the room" verdict | AGREE | The maintainer's hard limit is that we must still kill the mob; press at cap 0 meets it, skip does not | no leave verdict [B] |
| v0 to v1 | architect r0 plan 2 | Settings default ON for both arenas | DISAGREE | Other players install the package; the default waits for the maintainer's look and the A/B data | defaults off in the first release [D] |
| v0 to v1 | architect r0 plan 2 | G.cfg returns code defaults without writing them | AGREE | No one-shot migration needed, a later default change reaches every profile | settings mechanism from plan 2 [B] |
| v0 to v1 | Claude r0 | Serpent auto-evade ally filter, SLC both-arms flee group check | AGREE | Both fire in group combat today (class_detect/001:192, self_limb_tracking/004:234), against the ask | related fixes section and test 10 [B] |
| v0 to v1 | architect r0 plan 2 | Tests 1-9, measure plan with A/B per wade and wrong-if numbers | AGREE | Gives the off-identity gate and a falsifiable result | tests and measure plan from plan 2 [G] |
| v0 to v1 | architect r0 plan 2 | Edge cases Aeon, recoverAt clamp, target swap, group mid-hold | AGREE | Each is a test or a named limit | edge list merged with plan 1's lava and boss [W] |

Usage r0 architect plan 2: 1 run, exit 0, usable yes

## Round 1

| Version | Model | Point | Verdict | Reason | Change |
|---|---|---|---|---|---|
| v1 to v2 | seat r1 point 1 | PvP hit and rate parts are always 0 | AGREE | basher/001:613 and :631 return unless the basher is on (read) | PvP has no D [B] |
| v1 to v2 | seat r1 point 2 | No general PvP evaluator | AGREE | kb/mechanics/replay.md:25 RESULT FAIL, the maintainer's 2026-11-01 decision (read) | G.danger deleted; class rules scored by kb_replay [B] |
| v1 to v2 | seat r1 point 3 | hp part reads wade lines; limb map misses 0 | AGREE | Gone with point 2 | none [D] |
| v1 to v2 | seat r1 point 4 | Seam 1 breaks the decision log invariant | AGREE | ataxia/003:23-24 "never changes a send" (read) | tick from the vitals handler [B] |
| v1 to v2 | seat r1 point 5 | Hold has no bound and drops parry | AGREE | ataxia/003:731-737 keeps its start; the round carries stand and parry | reuse the prone-shield hold, send the prefix [B] |
| v1 to v2 | seat r1 point 6 | A shield fails a third of aggressive abilities | AGREE | 109 of 326 bypass; a turtle that is still hit is a half-fight | shield only vs a blocked kill ability [B] |
| v1 to v2 | seat r1 point 7 | No full retreat in solo PvP | AGREE | The maintainer's rule is pressure or retreat; the condition is his to give | open question 1 [B] |
| v1 to v2 | seat r1 point 8 | EPITOMISE step duplicates D.check | AGREE | 036:212-218 sends it already; a deletion | picker step deleted [B] |
| v1 to v2 | seat r1 point 9 | Group test reads a stale list | AGREE | 016:291 says gmcp.Room.Players is not updated (read) | ataxia.playersHere plus isFriend [B] |
| v1 to v2 | seat r1 point 10 | Heal cap gets no data; delete regen sampling | AGREE | entrySnap is written only at 009:1495 and :2541 (read); the predictive cap goes; the regen row stays because the PM agreed the measurement and it rides the same snapshot | escape-leave snapshot, _pullProgress stall cap, one regen row [B] |
| v1 to v2 | seat r1 point 11 | Lines buy margin, not time | AGREE | Same in/out ratio; retreats are a cost | keep escape and return lifts, panic under escape [B] |
| v1 to v2 | seat r1 point 12 | Threshold lift duplicates deepAt | AGREE | 009:414-416 exists; reuse beats a new knob | deepAt 25 / deepThreshold 2 behind guard.wade [B] |
| v1 to v2 | seat r1 point 13 | hitRunHit lift adds little | AGREE | hitRunFrom 30 = ramp already full; a deletion | lift deleted [B] |
| v1 to v2 | seat r1 point 14 | returnAt sweep misses 018 | AGREE | 018_Magi_Kite.lua:442 and :649 | sweep the whole tree [B] |
| v1 to v2 | seat r1 point 15 | ataxiaWades.note does not exist | AGREE | 020 writes through a local write; wade_db.py joins | name 020 and wade_db.py [W] |
| v1 to v2 | seat r1 point 16 | Measure plan cannot be falsified | AGREE | about 5 deaths per arm; minhp is one per ripple | minhp primary, Magi only, N = 40, stop rule [G] |
| v1 to v2 | seat r1 point 17 | Citation fixes | AGREE | incomingRate is at basher/001:672-701 | citations [W] |
| v1 to v2 | Claude r1 fixed item | The brief's link to boon synergy and the full plate result was missing | AGREE | A fixed item of the PM's brief (step 5) | Links section; A/B arms never mix armour, advisor or round changes [B] |

Usage r1 seat for Gemini, Codex, Kimi, Grok: 1 run, exit 0, usable yes

PM r1: continue until r2

## Round 2

| Version | Model | Point | Verdict | Reason | Change |
|---|---|---|---|---|---|
| v2 to v3 | seat r2 core 1 | Heal cap via _pullProgress cannot count escape stalls | AGREE | 009:1322 returns false unless S.pulls[cur] > 0; :1324 counts only hp lower; v2 reset on room change (read) | own comparator S._entryStall at each entry; reset on death, new fight room, ripple [B] |
| v2 to v3 | seat r2 core 2 | The prone-shield hold sends no shield and ends 1.5 s after a stand | AGREE | ataxia/003:713 and :777-779 (read); shield eq is 3.4 s | new PvP shield hold: prefix alone, touch shield, 4 s bound [B] |
| v2 to v3 | seat r2 core 3 | A health gate misses deaths at 90-99%; shield rows unconfirmed | AGREE | foundations.md:46-47; kb/classes/shield.md:16-18 | rule fires on the route tell; shield only after a confirmed row [B] |
| v2 to v3 | seat r2 core 4 | No single rule can pass G1/G2 | AGREE | The bars count across all rules | per-rule gate G4 at or under 0.647; UNTESTED ships off [G] |
| v2 to v3 | seat r2 core 5 | sr/srr are not group keys | AGREE | srr is scytherus/stormhammer; Monk sr is the solo lock | key test deleted [B] |
| v2 to v3 | seat r2 core 6 | A friend who LEFT stays a friend for 30 min | AGREE | trigger 007 matches joined and left alike (read) | group = current party member; a leave removes [B] |
| v2 to v3 | seat r2 slip 1 | Pool line seen only in the room | AGREE | healScale window cannot open while we heal next door | pool line counts for the fight room this ripple; edge case [B] |
| v2 to v3 | seat r2 slip 2 | Two enemies: which rule | AGREE | Undefined in v2 | earliest-firing rule wins [B] |
| v2 to v3 | seat r2 slip 3 | The lift starts Magi kites earlier | AGREE | 009:5254, 018:547, :632 read escapeLine | measure counts kites per arm [G] |
| v2 to v3 | seat r2 open b | Escape cycle bound: 2 stalled escapes per room per ripple, then fight in place, hovers counted | AGREE | MAX_PULLS 009:1457-1462 and LOCK_RETREAT_MAX 009:937-941 fight in place; leaving fails the maintainer's hard limit | escape bound shares S._entryStall; own change first [B] |
| v2 to v3 | seat r2 open a | Solo full retreat default warn, auto off | AGREE | The warn box exists (036:180-197); exits open in 2 of 6 lock deaths | guard.pvpLeave warn/auto/off, default warn [B] |
| v2 to v3 | seat r2 tests | Break-backs for tests 5-8 and the bound | AGREE | Each names the case that would pass by accident | tests 5-8 rewritten, test 6 added [G] |
| v2 to v3 | Claude r2 size | Growth limit | AGREE | v3 must stay within 10% of v2 | cut: Links shortened, citations trimmed, measure plan condensed [W] |

Usage r2 seat for Gemini, Codex, Kimi, Grok: 1 run, exit 0, usable yes

PM r2: freeze
