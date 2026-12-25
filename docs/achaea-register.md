# The Achaea register

The one list of open Achaea cases: each has a stable id, one owner, a date to judge it, and its next step. PM Achaea
keeps it (the maintainer's standing PM instruction, 2026-12-14). Other records keep their detail and point here: live checks
(`docs/live-checks.md`), deaths (`.wades/state.json`, `wade_report.py done`), claims (`tools/claim.py`), decisions
(MKW scope `achaea`), issues (GitHub). The maintainer's board ledger belongs to the TAOM
PM and is not written from here.

**Rules.**
- A case with no event for 5 days is listed in the PM's daily report (management by exception).
- "Released" and "proven" are separate states. A fix is proven only by a live-check row moved to Done with a quoted
  game line.
- Each death fix names, BEFORE its tag, the case it prevents and the line that proves it (its live-check row).
- Work in progress: while more than 130 live-check rows are open, no NEW feature or system starts. Death fixes,
  data-loss fixes and the maintainer's explicit asks are exempt; each exemption is written in its case row. Since 2026-12-24 (PM Achaea) a row that
  only a fight with one class, or a wade, can show is PARKED and does not count: it stays in the Open table, and `tools/live_proof.py parked` lists it by class.
- A case is closed only with evidence at its destination (a tag, a Done row, a closed issue with its commit).
- A number that backs a decision in a report to the maintainer carries `[checked: <run>]` from one blind re-derivation, or says UNCHECKED and
  backs nothing (a SOFT control; the procedure is `docs/ai-includes/agent-brief.md`, "Numbers that back a decision"). The repeat-fault
  measure of debate A is `tools/repeats.py report`; its weekly read is `docs/processes.md` row `repeats-read`.

## Open cases

| Id | Case | Owner | Opened | Judge by | State and next step |
|---|---|---|---|---|---|
| A-001 | Issue #177: a profile-backup restore replaces live namespaces with data-only copies (data loss) | PM Achaea | 2026-11-14 | 2026-12-17 | No owner for 30 days until now. Next: reproduce in a test, fix, deep review, release. 2026-12-18: reproduced and fixed on branch `old-issues` (`test_settings_damaged_file.lua`); released in v4.7.749 (issue closed). CLOSED; a live restore has not been seen. |
| A-002 | Live-check debt: 117 open rows on 12-14 before the death fixes, 133 after them (16 new rows, all death fixes); 1 moved to Done in 7 days | PM Achaea | 2026-12-14 | 2026-12-21 | OVER THE CAP of 130: no new feature or system starts (death fixes, data-loss fixes and the maintainer's asks are exempt). The live-proof job reads each new wade (since 37fe5d7b). Next: close what read-only queries can prove; rows older than 14 days with no evidence move to "Archived, unproven" (kept in the file; never rows tied to a trigger that may never fire). Target: >= 10 Done on 12-21. 2026-12-18: 469 open rows (133 on 12-14). `tools/live_proof.py missing` prints the count from now on. 2026-12-21: 552 open rows (`tools/live_proof.py check`), after 9 rows closed from log lines and 4 narrowed that day; still about four times the cap. EXEMPT as the maintainer's asks: the class program of 12-17 and 12-18, adaptive parry, the task ledger. Next: the triage of the rows older than 14 days, after the branches that add rows are on main. |
| A-003 | The 13 open death changes: every one has a disposition (list below) | PM Achaea | 2026-12-07 | next wades (proof) | Released in v4.7.678, v4.7.679 and v4.7.680 on 2026-12-14. Next: live-check rows 120-134; the live-proof job reads them. |
| A-004 | Claim group-offense-all (group rounds for every class): no release since 12-09; its 16 live checks (rows 64-79) open | PM Achaea | 2026-12-08 | 2026-12-21 | Claim released 2026-12-14 (no progress 6 days). Parked. Resume after Codex returns (12-15 21:11) only if A-002 allows a new start; else drop with a reason. |
| A-005 | MKW records: achaea-autonomy-20261214 REOPEN (F2, check 12-21); achaea-roles-20261214 HOLD; achaea-roles-20261214-r2 REOPEN (post-hoc, cost not measured) | PM Achaea | 2026-12-14 | 2026-12-21 | Every new event is checked first with pm-achaea-tools/mkw_check.py. The outcome check of 12-21 is the real forecast. |
| A-006 | Issues #179, #180, #181 (stale health read; run state in the reload gap; cheese shield and attack in one press) | PM Achaea | 2026-12-08/09 | 2026-12-21 | No owner until now. Next: triage each (severity, a test that reproduces it). 2026-12-18: each reproduced by a test and fixed on branch `old-issues`, with #182; released in v4.7.749 (issues closed). CLOSED; live checks 720-721 open. |
| A-007 | About 20 LOW review findings of the group-offense waves, not ticketed | PM Achaea | 2026-12-09 | 2026-12-21 | Ticket each or drop it with a reason. |
| A-008 | Strategy advice of week 2026-12-14: play Runewarden in the tower (about ripple 32 vs Serpent 23) | The maintainer (his play choice) | 2026-12-14 | none (advice) | Record his word with `wade_report.py strategy acted|declined class:Runewarden>Serpent`. |
| A-009 | v4.7.677 nightmare forms trigger (tag 4706696209): proof | PM Achaea | 2026-12-14 | next Dreambound/Dreamcursed wade | Live-check row 119. The follow-up (an away kill while we hover) is released in v4.7.679. |
| A-012 | A walk may leave an icy room sooner than a tumble: in our logs 47 of 176 walks landed, no balance used, next try after about 0.14 s; a tumble lands after about 4 s. All those walks left cleared rooms | PM Achaea | 2026-12-14 | 2026-12-28 | Measure first: what a slip does in a fight (prone, balance). No change of the maintainer's tumble rule without that evidence. |
| A-013 | A hurt leg refuses a walled door, because we believed that a tumble cannot pass an icewall. One log line (2026-12-07 13:18:43, with Acrobat) shows that it can | PM Achaea | 2026-12-14 | next such tumble | Live-check row 130 asks for an ordinary tumble through a wall; then change `S._backDir`, `S._panicDir`, `S._clearedDoor` and `resendLegEscape`. |
| A-014 | `004_Aff_gains_losses.lua` orders recklessness outside the paralysis-first rule; about 8 other plants were eaten while paralysed under that order (builder's count, not checked by the PM) | PM Achaea | 2026-12-14 | 2026-12-17 | CLOSED 2026-12-18: the order goes through `ataxia_prioAff` since d42e6fd52 (2026-12-16, audit finding 6) and waits while we are paralysed (`004_Aff_gains_losses.lua:97`). The builder's count of 8 plants was never checked. |
| A-011 | The monthly structure review has no existing schedule | PM Achaea | 2026-12-14 | 2027-01-14 | Run it by hand on 2027-01-14 from this register: owners, the WIP cap, the review-round count per release; then decide whether a schedule is worth it. |
| A-010 | Death fixes of v4.7.676 (deaths 14:55, 15:25, 15:38, 15:44): proof | PM Achaea | 2026-12-14 | next wades | Live-check rows 115-118; the live-proof job reads them. |

### A-003: the disposition of each death change (2026-12-14)
- v4.7.678: 151254 (paralysis first in the tower); 154909 and 173612 (permanent confusion blocked); 173656 (curing back after a
  rebirth); 103943 (the death room; it helps only a player who leaves within about 2 s).
- v4.7.679: 102918 (Tundral: icy everywhere); 135637 and 151509 (the brazier); 132522 (Airborne was already covered by v4.7.655; no
  fly-kite starts in a burning room); 132307 (cause already fixed in v4.7.669; the door check is new).
- v4.7.680: 143519 (DYING FAST counts down to the transfix; the 55% line of v4.7.662 would not have saved it); 133835 (a mended leg; the
  summoner); 095124 (the pull's wall); 101622 (already prevented by v4.7.676; two gaps closed).
- No fix, the analysis was wrong: 144044. The prompt's `stu` is stupidity, not a stun, and a stun does not cancel a tumble. Why that
  tumble was lost is not known: live-check row 126.
- Reviews: 2 reviewers for each branch, then narrow reviews: 678 had 2 rounds, 679 had 2, 680 had 3.

## Closed today (2026-12-14), with evidence
- Deaths 145525, 152538, 153804, 154419: released in v4.7.676 (tag acca25db); replays pass.
- Deaths 101742 (v4.7.665), 143635 (v4.7.662), 103908 (v4.7.669), 132043 and 140702 (v4.7.635, same as 140913),
  170504 (v4.7.635, same as 164429): reconciled from the CHANGELOG by the PM.
- Live-check row 101: Done (decision log 2026-12-14_115251_Serpent.log, 14:30:50).
- v4.7.677 released: tag 4706696209, Build & Validate run 49430574737 success, local build 18:36 (`version = [[4.7.677]]`). Review rounds: 3.
