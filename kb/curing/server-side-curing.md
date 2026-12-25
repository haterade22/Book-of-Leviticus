---
topic: server-side-curing
confidence: CONFIRMED (HELP 13.7.8) + CONFIRMED-in-code where marked
sources:
  - kb/raw/help/13.7.8_server-side-curing.txt
  - kb/raw/help/13.7.8_curing-scenarios.txt   # HELP CURING SCENARIOS, captured 2026-12-15
code:
  - src_new/scripts/levi_ataxia/levi/ataxia/ataxia/002_Prio_Management.lua   # ataxia_sendCuringPriority
  - src_new/scripts/levi_ataxia/levi/ataxia/ataxia/001_Default_Curing_Prios.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/ataxia/008_Bash_Curing_Profile.lua
  - src_new/scripts/levi_ataxia/levi/ataxia/ataxia/009_Curingset_State.lua
  - src_new/scripts/levi_ataxia/levi/levi_scripts/class_detect/001_Class_Detect_Engine.lua   # calls ataxia_switchCuringsetSend
  - src_new/scripts/levi_ataxia/levi/ataxia/login/001_Login_Function.lua   # ataxia_loginCuringsetNormal, the login read
last_verified: 2026-10-10   # Scenarios, rift eating and "What an order costs in time": 2026-12-15
---

# Server-side curing (SSC)

SSC is the game's built-in curing. It cures at a rate that simulates **average latency**, so
very low-latency players can be slightly faster client-side. **Our package does not cure
client-side. It configures SSC** (priorities, curingsets, toggles) and overrides it at the
right moments. The full command list is the raw HELP file. This page covers what matters for
our code.

## Toggles and thresholds

| Command | What it does |
|---|---|
| `CURING ON/OFF` | The whole system |
| `CURING AFFLICTIONS / DEFENCES / SIPPING / TRANSMUTATION ON/OFF` | Each part separately |
| `CURING SIPHEALTH / SIPMANA <pct>` | Sip thresholds |
| `CURING MOSSHEALTH / MOSSMANA <pct>` | Moss/potash thresholds (their own clock, not the eat's: [CONFLICTS](../CONFLICTS.md), Resolved 2026-11-07) |
| `CURING PRIORITY HEALTH / MANA` | Which pool to favour when regenerating |
| `CURING FOCUS ON/OFF`, `CURING FOCUS FIRST/SECOND` | Use FOCUS, and whether before or after herbs |
| `CURING TREE ON/OFF` | Use the tree "when a normal cure is unavailable" (HELP of 2026-12-15). `CUSTOM` is in the HELP of 2026-10-10 only ([Scenarios](#scenarios-the-server-acts-on-a-condition)) |
| `CURING USECLOT ON/OFF`, `CURING CLOTAT <n>` | Clot bleeding above n. The maintainer's n is 100 (below); install sends 30. Read it with `ataxia_clotLine()` (`basher/018`), never assume it. Corruption on us sends 9999 and its end puts the number that stood before back, also after a restart (`.claude/projects/basher/05-safety-systems.md`, "The clot line"; until v4.7.682 the end wrote 30 for good) |
| `CURING FALLBACK ON/OFF` | Use the herb/mineral alternative when out of one |
| `CURING MOUNT <mount>`, `CURING USEVAULT ON/OFF` | Mount for the vault ability |
| `CURING KAIDOTRANSMUTE` | Monk TRANSMUTE; skipped while you know you have recklessness |
| `CURING BATCH ON/OFF` | Send several cures at once. We turn it **off under aeon/retardation**, one action at a time (`misc_scripts/004_Retardation_Management.lua` `retardationOn`). |
| `CURING HEALTHAFFSABOVE <n>` | Health threshold above which the health elixir is used for curing |
| `CURING STATUS` | Shows every setting above as one block, the title `Curing Status:` and 30 rows (26 settings, 4 empty) between two rules of dashes, with the rows `Sipping:                   Yes` and `Sip health at:             80%` (CONFIRMED live: `kb/raw/live/curing-status_2026-10-10.txt`, `kb/raw/live/2026-12-04_curing-status.txt`). It is the game's word on the sip line: the hidden-health sip floor (`basher/018` `floorLine`) reads those two rows through trigger `curing/003`, the tower's waits for a clot read `Clot at:                   100 bleeding` the same way, and either asks CURING STATUS itself when its line is not known (`.claude/projects/basher/05-safety-systems.md`, "Hidden health") |

## Priorities (the main lever)

| Command | Notes |
|---|---|
| `CURING PRIORITY LIST` | Show the affliction order |
| `CURING PRIORITY <aff1> <p1> [<aff2> <p2> ...]` | Several in one command (the MULTI-SET form: use it for bulk changes). **Writes a STORED priority into the ACTIVE curingset.** |
| `CURING PRIORITY INSERT <aff> <p> [all]` | Insert |
| `CURING PRIORITY RESET` | Back to the default |
| `CURING PRIORITY DEFENCE LIST` / `<name> <1-25>` / `<name> RESET` | Defence upkeep order. **No default is provided.** The list answers with the header `Your defence priorities for curing set <name>:` (the affliction list says "priority set" instead) and one row `<name> : <n>` per defence, names padded to a column (CONFIRMED live: `kb/raw/live/2026-12-16_curing-and-diagnose-answers.txt`, set `normal`, 23 rows, all 25). |
| `CURING PRIOAFF <aff>` / `NONE` | **Temporary** priority until cured. Writes nothing stored, so it is always safe. |

Rules from our code and history (CONFIRMED-in-code; details in CLAUDE.md, "Server-Side Curing"):
- **At most 5 `CURING PRIORITY` commands a second** (Announce #5450). Over it, the server answers "You have exceeded the spam threshold for curing priority. Please see Announce #5450 for details." and DROPS the write. Bulk changes must use the multi-set form; our table goes out as about 8 commands of 20 pairs (v4.7.403), and trigger 787 re-sends it if a refusal is ever seen.
- **Route every write through `ataxia_sendCuringPriority()`.** It throttles to 4 commands per
  second (the server allows 5) and refuses stored writes while the PvE `bash` set is active.
  A swap we will undo goes through `ataxia_setAffPrio` or `ataxia_sendPrioSwap`, which use it and record the swap.
  The one exception is the batch at a `classDetect` switch (below): it is one `send()` for the order it guarantees, charged to the same window.
- **Base and per-stack priorities** (announced 2026-08-19, not in HELP 13.7.8):
  `CURING PRIORITY BURNING 8` sets the base, and `BURNING5 2` overrides at exactly five
  stacks. A bare write never beats an existing per-stack entry.
- Priority 26 = never cure. We use it for blindness, deafness and insomnia, which are kept as
  defences.
- Nothing parses a rejected `curing priority` command. After changing names, check with
  `CURING PRIORITY LIST`.
- **Every stored swap trusts the cache of the active set.** `ataxia.curingprio` mirrors the ACTIVE set only, once a `classDetect` switch, a login read of a class set or a typed list has refreshed it
  (`719_Affliction_Set.lua`:39-40; a `classDetect` switch empties it, below; after a login it can hold another set's values, Limits below). Since 2026-11-08 `Algedonic.ApplySwaps` also tests it before
  WATER, paraAst, astWear and fratLock (`Algedonic.ApplySwaps`, `algedonic_defense_1.0/001_Anti_Priorities.lua`),
  so a gain no longer re-sends a write the server holds (the write throttle is the point).
  The swaps key on our TARGET's class, not our attacker's ([CONFLICTS](../CONFLICTS.md) #75).

### PRIOAFF names the herb, not the affliction

A herb that cures several of our afflictions takes ONE of them, and `CURING PRIOAFF` does not choose which. It only decides
which herb goes first. In the seven eats that our logs show with a prioaff for one affliction and another of the same herb
up, the named one left twice and another one left five times; a draw by chance would be 2.8 of 7. MEASURED, n = 7, a small number
(`raw/logs/2026-11-01_nikita_depthswalker-vs-serpent_win_X8pRorzR.txt`:1566, 1931, 1991, 6578, 6599;
`raw/logs/ours/2026-11-11_102108_Mizik.log`:7285; one row of 2026-11-19 that is not filed).

So:
- `curing prioaff asthma` with weariness up is "eat kelp now", not "cure asthma". To be sure of one affliction, the stack of
  that herb must be one deep, or another balance must take it (focus, smoke, salve, tree, the class cure).
- A rule that needs ANY of two afflictions of one herb gone can name either. `Algedonic.serpentBomb` does that with addiction
  and nausea (`.claude/classes/serpent.md`, "The bomb").
- The simulator's rule `ssc.phi` = 0.6 (the chance that the named one leaves) is an assumption from before this count.

## Curingsets

`CURINGSET NEW / LIST / SWITCH / DELETE / RENAME / CLONE <from>`, and `CURINGSET EXPAND`
(25 credits, non-refundable). Each set holds its own affliction and defence priorities.
**A switch works under aeon and asleep:** "CURESET and other variants of CURINGSET will now bypass aeon, sleep, and other restrictions" (BASE, Changes 29, 2021-01-03). **There is a hard cap.** A live capture showed 22 of 22 in use, so `CURINGSET NEW` can fail
silently. `ataxia/009_Curingset_State.lua` reads `CURINGSET LIST` before creating anything.
The list ends with `You are using a total of N of your allowed 22 curing sets.` 22 of 22 are in use (SOURCE, ours: `kb/raw/live/2026-12-16_curingset-list-and-stale-defences.txt`:28, 22 names listed at :6-27; 21 of 22 on 2026-10-10, `kb/raw/live/curingset-list_2026-10-10.txt`).
**`CURINGSET SWITCH <name>` with a name that is not a set answers `You have no such set.`** and changes nothing (CONFIRMED live: `kb/raw/live/2026-12-16_curing-and-diagnose-answers.txt`, `zzznoset`). A trigger that waits for a switch confirmation must treat this line as a refusal.
**Each set keeps its own defence list too.** The defence priorities are per set, as the affliction ones are (the list header names the set). A switch to a set whose defence list is stale makes the server keep up that list (SOURCE, ours: `kb/raw/live/2026-12-16_curingset-list-and-stale-defences.txt`:30-60, a Bard switching to `infernal`: `You will now cure using the infernal set.`, then `+ ( def groundwatch ) +`, `+ ( def selfishness ) +` and repeated `I cannot fathom the meaning of "conjure"`), so a defence dropped in `normal` can come back after a switch.

**Which set is active.** `classDetect` follows whoever hits us: a class line that names us picks the set. A change of target picks a set only while no one has hit us. With two or more attackers, or in a party, the set stays on `normal`. The stored swaps and `curing prioaff` reactions answer `ataxia_facingClass()`: the newest attacker's class, else the target's (`kb/CONFLICTS.md`, Resolved, was #75).

### One priority list per set (v4.7.480)

The user, 2026-11-08: "The purpose of curing sets is to set priorities based on the class you are facing. Classes through skills can only give specific afflictions. So we do curing  sets for them. If Infernal can never give impatience. no need for Impatience to be curing priority impatience 2"

So each class set keeps its own values. The code is `ataxia/ataxia/002_Prio_Management.lua` (:163-258), called by
`classDetect`. **None of this has run in Mudlet.** The tests are `src_new/tests/test_curingset_priorities.lua` (227), on a fake
server with one table per set and the real triggers 716-719. Fuzz runs on that fake server (scratch scripts, not in the repo; up to 1500 seeds a run, the last two 800 seeds each on the final code, over swaps, switches, lost replies, lag, reloads and refused writes) ended with no wrong value. What the real server does is under Limits.

- **What is tracked.** `ataxia.curingprio` mirrors the ACTIVE set, once a switch, a login read or a typed list has refreshed it (Limits). `ataxiaPrioSets` holds per set `baseline` (its own values, read from the game), `live` (swaps we wrote that the game has not confirmed back),
  `restoring` (a single restore on its way) and `seeded` (own values from the file, below). `echoes` holds the confirmation lines still to come, per name. `ataxiaPrioSets`
  is not saved with `ataxia`. A package reload or a connection keeps all of it but the reads in flight (`ataxia_prioSetsReset`, :234), because a swap that is up when
  the link drops is still up on the server. A later read treats those names, and names still on their way back, as stale and keeps the old baseline for them (`swappedNames`, :541; :555, :770-774). Names swapped after the read was asked count too (:773).
- **The switch is one send.** `ataxia_switchCuringsetSend(name, from)` (:595) sends `curing priority a 1 b 2` (the set we leave, back to
  its own values, while it is still active), then `curingset switch <name>`, then `curing priority list`. The server runs a
  send's commands in order, so the list cannot hold a later swap. The three `classDetect` sites call it through `switchSend`
  (`class_detect/001_Class_Detect_Engine.lua`:214). Queued stored writes are dropped at the switch and defence writes kept. If the
  throttle window has no room the read gives way. On a class set with no baseline `readAgain` (:562) asks again; on a repeat visit or on `normal` nothing does (Limits). The first switch after a login with the set unknown puts nothing back, because the set we would leave is a guess. With the bash profile active the switch goes out alone and `bashcuring.restoreTo` moves to that set (:603-608), so bash off leads where the server now is. Only the two-attackers path can get there (`class_detect/001`:356), because `switchCuringset` and `resetToNormal` return while the profile is active. The server then leaves the bash set while the profile still reads active, and that switch empties no cache and reads no list.
- **The cache empties at the switch,** so `ataxia_getPrio` answers 0 until the list arrives. `~= N` and `< 26` guards see 0 and send, and
  the write goes after the batch, so it lands after the list. The two `> N` guards (psionBleed, Magi dehydrated, in `001_Anti_Priorities.lua`)
  wait for the list and act on the next affliction event. If no list comes, they stay closed for that visit (Limits).
- **The read is hidden.** Trigger 716 now matches the real header, `Your affliction curing priorities for the priority set <name>:`
  (`raw/live/curing-priority-list_normal_2026-10-10.txt`). Its old exact pattern could not match that header, so the chain 716/717/718 could not open on it
  since at least that capture. That is one capture; `kb/raw` holds no banner line from 716 or 718, which fits but does not prove it. When the header names a set we asked about within 3 s (`LIST_TIMEOUT`, :226), the triggers and a temporary trigger delete
  the lines and fill that set's baseline (`ataxia_prioListHeader`, :729). A read that is cut off fills nothing. What the game prints for the restore and the switch is not hidden, and neither is the prompt after the list. A reply slower than 3 s is no longer expected: it prints and fills the cache, like a list the user typed.
- **A list the user types** prints the game's own lines and changes no baseline. The chain opens now, so it refreshes the cache and saves the
  settings (718), which it could not do since at least that capture. A wrapped continuation row is not read on that path. The one exception is under Limits.
- **The restore rule.** `ataxia_restorePrio` (:469) writes what `ataxia_defaultPrioAff` (:313) answers: that set's baseline value, else the value the file kept for a name left up at a restart, and no
  write at all if neither is known; since 2026-12-24 `normal` too (the table in `ataxia_defaultCuringPrios()` only for a name its list does not hold, or for a swap that is up with no list read); on the `bash` set the guard drops the write as before. While the set is unknown the answer is nil, and with no link nothing is sent.
- **A restore counts when the game confirms it.** The name stays live until trigger 719 prints that name with that value (`restoring`, :485-487; `ataxia_prioTuned`, :788). A write that was refused or dropped from the queue leaves the swap up, and the next switch puts it back. A new swap over a restore still on its way keeps its live mark.
- **What a line means** (:366-409). "You have set the 'x' affliction to the N priority." can arrive from the set we just left, at any lag. `echoes` lists the lines we expect, per name, so none is adopted by the set we are in, across a reload too. There are three kinds of entry. A **leaving** entry (`from`, `seq`) is a name leaving that set at a switch: its line takes it off for good, and if the batch's replies end without it (the header of the read sent after that batch, or 3 s), the name goes back to `live[from]`, because the restore did not land, and stays as a plain entry. A **cancelled** entry is a single restore overtaken by a newer swap: its line is old news and takes neither a leaving name nor a newer restore's token. A **plain** entry is a swap's own line, recorded when the swap is marked live (`markLive`, :412), or a line we no longer wait for.
  A line takes the oldest entry of its number (`takeEcho`; until 2026-12-25 a cancelled one first, then a leaving one): the answers come in the order of the commands (OURS: 771 answers in 38 fight logs, 0 out of order, 2026-12-25). A write that is 10 s old, or that was out when the game refused one (787), stands behind the others (`doubtful`). When one of our own reads is answered, the entries of the writes before it go, because no line of them can still come (`beginRead`). A name's list is trimmed to 8 by dropping its oldest entries that are not leaving, cancelled ones included; a leaving entry is never dropped (`addEcho`, :382). A line whose entry was dropped this way counts as a line with no entry. An entry that never gets its line (a refused swap, one dropped from the queue) costs at most one non-adoption of an equal value or one extra restore.
- **The quiet window.** Until `quietUntil` a line with no entry is not adopted (:803). It opens for 3 s when reads are overdue: a read that gave up, a read that gave way at a switch, a reload with a read due (`holdLateLines`, :230, which never shortens a longer window). It survives a reload. A bash install opens one for its whole length (`008_Bash_Curing_Profile.lua`:283-285), because the state still names the set we came from while those confirmations belong to the bash set.
- **A swap needs a baseline.** On a set whose list has not been read, `ataxia_setAffPrio` and `ataxia_sendPrioSwap` write nothing, and
  `ApplySwaps` sends again on the next gain. The same holds on any set while it is unknown (Login). A read that gave way or was lost is asked again, by direct send, at most 3 times (a wait for throttle room is no try), while that set is still active; after 30 s a wanted swap may ask again.
- **New stored swaps** go through `ataxia_setAffPrio` or `ataxia_sendPrioSwap` (:458), so a switch puts them back. `ataxia_sendCuringPriority` alone
  is for writes we never undo: the default table and the [+]/[-] links. A value the user types or clicks is adopted
  into the active set's baseline (`ataxia_prioTuned`, :788, from trigger 719), unless the line is one we expect, the set is unknown, a read is due, the quiet window is open or the name is live. `normal` has a baseline since 2026-12-24.
- **Timers across a switch.** `ataxia_sendDefaultPrios` stops at a `classDetect` switch or bash on (`ataxiaPrioGen`, bumped by `ataxia_switchCuringsetSend` and
  `ataxia_bashProfileOn`), and the table stays marked unsent. A typed switch stops it too since 2026-12-25 (`follow`). A login's switch or bash off does not. A write through `ataxia_sendCuringPriority` never passes the queue, the drain drops stored writes while the bash
  set is active, and the drain's armed flag is local, so a queue restored from a save cannot block later writes.
- **`reset prios` asks the game first** (`ataxia_resetPrios`, `001_Default_Curing_Prios.lua`:187), because the table belongs in `normal` and `classDetect`'s state does not follow a typed `curingset switch`. It writes only when the game says `normal` and no `classDetect` switch or bash on has gone out since the ask. Otherwise it writes nothing and prints "Priorities NOT reset: the active curing set is ...". While bashing it does not ask, and `ataxia_sendDefaultPrios` leaves the bash set first, as it always did (Limits). `ataxia_prioSyncCheck` (:156) has the same stop for a switch made during the ask.
- **Login.** `levilogin` first calls `ataxia_prioLoginStart` (:812): the link is back, and which set the server is on is not known. A new Lua state starts with the state on `normal`, whatever the server is on. Until the set is known (`ataxiaPrioSets.unknown`) no swap and no restore goes out, `ataxia_defaultPrioAff` answers nil, and no line is adopted.
  `levilogin`'s six switches to normal go through `ataxia_loginCuringsetNormal` (`login/001_Login_Function.lua`:19), which moves the state, makes the set known and, if the bash profile is active, moves `bashcuring.restoreTo` to `normal`, so bash off leads where the server now is.
  Last in `levilogin`, `ataxia_prioLoginRead` (:822) asks the game with `CURINGSET LIST` and sends no switch. The answer is adopted unless a switch went out since the ask or the bash profile holds the set: the state moves to the `(current)` set, the cache empties if that changed it, and the set gets a hidden read even when it has a baseline. While the set is still unknown, a lost reply asks once more, then prints "Could not read the active curing set. Priority swaps stay off until the next class switch.", and the set stays unknown until a `classDetect` switch or bash off.
  The login's list is hidden (`ataxia_curingsetRefresh(cb, quiet)`, `009_Curingset_State.lua`:157). Only list-shaped lines from the header through the total line are deleted, so a game line inside the window still prints. The flag is a local in 009, so it is never saved. A typed `curingsets` and `reset prios` still print the list, and so does a login capture that a caller joins without `quiet`.
- **A login during a hunt.** With the bash profile active the answer is not adopted and the set stays unknown. Bash off names the set it goes to, so `ataxia_prioBashReleased` (:862, called from `ataxia_bashProfileOff`, `008_Bash_Curing_Profile.lua`:388) ends unknown, moves the state to that set, empties the cache if the set changed, and asks for a hidden read. It sends no extra switch, and with no link it does nothing. If the server answers the bash set with the profile off, swaps stay off and one line says so, only while the set is still unknown: "The server is on the bash curing set. Priority swaps stay off until the next class switch."
- **A link drop.** `sysDisconnectionEvent` sets `offline` (`ataxia_prioLinkDown`, :265) and `levilogin` ends it. Until then a send would be lost, so `switchSend` moves no state (`class_detect/001`:216), a switch and a restore send nothing, and a confirmation that arrives after the event does not clear a name.
- **A Mudlet restart** loses `ataxiaPrioSets`, so the names left up and each one's own value go to `ataxia_curingset_swaps.lua` in the profile folder (:179; `liveSnapshot`, :331). A name on its way back counts until the game confirms it. The profile folder is synced by OneDrive, so a change arms one 1-second timer and the file is written only if its content differs. Only a Lua state with no `ataxiaPrioSets` reads it (:256). Those values (`seeded`) answer a restore or a switch until that set's first read. They are never a baseline, so they open no swap and do not stop that read. A missing or damaged file costs only what it would have restored, and prints nothing.
- **A save taken during a `CURINGSET LIST` read** kept `_csCallbacks` as an empty table, which `ataxia_curingsetRefresh` would take for a capture in flight, for good. `ataxia_loadSettings` drops the `_cs*` fields after the merge (`001_Save_Load_Settings.lua`:343).

**Limits.** **Nothing has run in Mudlet or against the real server.** Unproven there: `deleteLine()` from the temporary triggers in 009 and 002 (the login's hidden list, and the read's empty and continuation rows, checked only on the mock), the order of the server's lines, and refusal behaviour (the bench refuses only what a test tells it to). Not measured in game: whether the reply comes contiguous, whether `curing priority list` counts against the 5-a-second limit
(we count it), and how the temporary and permanent triggers order on one line (a test proves the read does not depend on it). A class-set restore with no baseline and no value from the file does nothing, and a swap needs a baseline. A one-shot swap (the third argument of `ataxia_sendPrioSwap`: a Fire Lord's burning, the tumble, `syl`) waits up to 10 s for the list since 2026-12-25; the others are dropped until the next gain. A swap left behind before this version reads as that set's own
value. A typed `curingset switch` is followed by the priorities since 2026-12-24 (trigger 815, `ataxia_prioSwitchSeen`), not by `classDetect`'s state. A swap of ours that is on its way at that moment lands in the new set (the answers come in the order of the commands): it is booked there and goes back to that set's own value, or, when that set was never read, LEVI says that the own value is not known. Our own read that answers with another set's name is followed too (a refused switch, 2026-12-25). A list the user types within 3 s of a lost read of the same set answers that read: it is hidden and fills the baseline, with the names swapped since kept at their own values. `reset prios` while bashing still lands the global table in the set it returns to, which can be a class set. Bash on switches with a raw send and leaves the cache and the state alone. Bash off ends an unknown set and, since 2026-12-25, empties the cache and reads the set it goes to, each time: the lines of the hunt went into the cache (719). The client's fixed
one-second window against the server's sliding one can still draw a refusal.

- **The set can stay unknown.** After two lost login replies, or a login that found the server on the bash set with the profile off, swaps and restores stay off until the next `classDetect` switch or bash off. In a party, `classDetect` stays on `normal`, so that switch may not come. The login's line says so.
- **The cache comes back from a save.** `ataxia.curingprio` is inside `ataxia`, which is saved whole (`ataxia/001_Save_Load_Settings.lua`:79), so a save during a class-set visit keeps that set's list. Since 2026-12-24 the login reads every set, `normal` too, so the list that arrives replaces it. Between the login and that list (or for good, when no list comes) it can hold another set's values: a `~= N` guard can then skip a swap, and
  `damnationStillEscalated` (`002_Damnation_Defence.lua`:170) can read a class value as a standing escalation. Read from the code, not seen in game.
- **A visit with no list.** `readAgain` asks only for a set with no baseline, or when a login or a typed switch forces it, and `giveUpReads` goes through it unforced. On a repeat visit, a read that
  gave way to the 5-a-second budget or a lost reply leaves the cache empty for that visit, filled only name by name from the confirmation line (719). `ataxia_getPrio` answers 0,
  so a `~= N` guard sends until the game confirms that name, a restore goes out only for a swap of ours that is up, the two `> N` guards stay closed, and the [+]/[-] links return early (:905, :917). Read from the code, not seen in game.
- **The reply to a multi-pair write.** The restore at a switch is multi-pair, and its leaving entries expect one `You have set the 'x' affliction to the N priority.` line per pair, which is what the fake server prints. The multi-pair sends we could find in `kb/raw` are another player's, for example `curing priority Paralysis 20 Clumsiness 26` (`raw/logs/2026-11-01_elmer_alchemist-vs-serpent_loss_Z5cyffxx.txt`:38), answered by `[Prio]: Paralysis (20)` and `[Prio]: Clumsiness (26)` (:40-41). That log has no `You have set` line at all, so that client seems to reword the game's line: it supports one reply per pair and says nothing about the text. If the real reply does not match trigger 719, each restored name settles back to live at the next header or after 3 s. It is sent again at every later switch from that set, and a value tuned on it is not adopted.
- **A stacked name on the confirmation line.** CAPTURED 2026-12-15 (`kb/raw/live/2026-12-15_curing-priority-stacked-name.txt`): the game names a stack `burning(5)` on the confirmation line, as the list does. Trigger 719 folds it to `burning5` (since v4.7.697; before, it stored `ataxia.curingprio["burning(5)"]`, a key nobody reads) and `ataxia_prioTuned` folds it again.
- **The cache takes every confirmation line.** Trigger 719 writes `ataxia.curingprio` (`719_Affliction_Set.lua`:40) before `ataxia_prioTuned` decides anything, whichever set the line came from. A bash install's lines and a late line from the set we left stay in the cache until the next list.
- **A restart within a second of a swap.** The file is written a second after the change (`LIVE_WRITE_DELAY`, :328), so a restart inside that second loses the name, and the next read takes the swap for the set's own value.

## Where SSC eats from

Since 2026-10-28 (game post, changes 442) SSC eats straight from the rift when it can, and from the inventory only under anorexia,
addiction, aeon or the retardation vibration, or when it cannot outrift. **CONFIRMED (OURS):** the row is `[Curing]: RIFTEAT MAGNESIUM`, first at
`raw/logs/ours/2026-11-02_135608_Mystor.log`:20; in our logs from 2026-11-02 on, 146 rows say RIFTEAT and 45 say EAT (15 of the 45 with one of the three
afflictions up; the rest were not explained). Code that reads the row `[Curing]: EAT ...` alone misses most eats.

**RIFTEAT is the server's word, not a command for us.** CONFIRMED (OURS, 2026-12-22, two sends): `rifteat potash` answers `I cannot fathom the meaning of "rifteat".`
Evidence: `raw/live/2026-12-22_rifteat_refused.txt`. By hand it is `outr potash` and `eat potash`; simpler is the server's own line, `curing mosshealth <n>` and `curing mossmana <n>`.

**One potash gives 8% of the maximum health and 8% of the maximum mana** (OURS, 185 eats of the Runewarden wades of 2026-12-21 and 2026-12-22, the most common value; less under Famine), on its own balance of 5.9 s
(`mechanics/clocks.md`). No cure needs that balance, so in the tower LEVI sets both lines to 90 (v4.7.818, `ataxia_mossLines`). Replay of our records, eats at a line of 70 / 80 / 90%:
ripples 17 to 43: 30 / 127 / 325 (the game ate 26); ripples 53 to 65: 251 / 360 / 498 (159). The replay is an UPPER bound: it does not see that the earlier eats keep us above the line, nor anorexia and slows.

## Scenarios: the server acts on a condition

A scenario runs `CURING` commands when a condition starts, and others when it ends. **Our package uses none**
(no match for `curing scenario` in `src_new`, 2026-12-15).

| Fact | Source |
|---|---|
| `CURING SCENARIO NEW <name> <command>`, `EXIT <name> <command>`, `AFFS <name> <conditions>`, `ENABLE <name>` | CONFIRMED (HELP 13.7.8, Curing Scenarios). The command prints also LIST, DELETE, SHOW, DISABLE and ENTER (live, `raw/live/2026-12-15_curing-status-scenario-goldcap.txt`) |
| The command is "what you would type after CURING". Up to five, joined with `/`, run in order. So `CURINGSET SWITCH` is not one by the text: it does not start with CURING + space | CONFIRMED (HELP); the curingset half is INFERRED |
| Conditions: afflictions with spaces = all of them; `a/b` = one of them; `burning3` = three or more stacks; AFFCOUNT = at least n afflictions; NOBAL = off a curing balance | CONFIRMED (HELP) |
| Conditions can also name a defence and a negative ("not this one") | CONFIRMED (changes 442, 2026-10-28). `def:` in front looks for a defence, `!` needs a condition to be absent: `prone mangledleftleg/mangledrightleg !def:rebounding`. CONFIRMED (live, `raw/live/2026-12-15_curing-status-scenario-goldcap.txt`) |
| An enter or exit command can change curing priorities. An enabled scenario can be edited | CONFIRMED (changes 442) |
| **"Scenarios are checked after the rest of your curing has run, so a change made by a scenario usually applies from your next cure onwards."** | CONFIRMED (HELP) |
| Limits: 20 scenarios; the enabled ones look for 15 afflictions between them; at most 10 in one | CONFIRMED (HELP). Whether a defence or a negative counts in the 15 is not said |
| With `CURING REPORTING ON` a message comes when one starts or ends. Ours is on (`raw/live/2026-12-04_curing-status.txt`, "Reporting commands: Yes") | CONFIRMED (HELP, live). The wording is **not captured** |

**Not in any source, so ask the game first** (the exact commands are in [CONFLICTS](../CONFLICTS.md) #104): whether a scenario belongs to one curingset or to all; what it does with an
affliction that is already up when it is enabled; whether it sees a predicted or a hidden affliction; whether its `PRIOAFF` is the same single slot that
our client uses; whether the exit command runs after a link drop or a death.

**What our code would do with a scenario's effects** (READ in the code, not run):
- **Never a stored `priority <aff> <n>` in a scenario while our swaps exist.** The line `You have set the 'x' affliction to the N priority.` would come with no
  entry of ours, and on a class set `ataxia_prioTuned` (`002_Prio_Management.lua`:788-807) takes such a line as the player's own tuning: it writes N into that set's baseline, and
  each later restore puts N back. It would also write into the `bash` set, which our own guard refuses.
- **`prioaff` shares the one slot.** The row `Now prioritising the X affliction.` reaches `ataxia_onPrioSlot` (`algedonic_defense_1.0/001`:232-247), which stores it as not ours:
  `ataxia_prioRelease` (:191) does not give it back, and paralysis takes it only in a group fight or by the tower's heartbeat (`ataxia_paralysisFirst`, :215). The HELP's exit, `prioaff none`, takes the slot away from any
  order of ours that stands in it. And our next order on an event takes the slot from the scenario, which does not fire again until its condition ends and starts.
- **Settings touch neither the baseline nor the slot.** Their trap is the exit, which writes a fixed number: the sip line has more writers (the `rage` alias sends 30,
  `basher/018_Hidden_Health.lua`:281-287), and so had the clot line until v4.7.682 ([CONFLICTS](../CONFLICTS.md) #101). Our own pairs today: guilt -> `focus off` / `on` (`ataxia/004`:305, :494), corruption -> `clotat 9999` / the number that stood before (`ataxia_clotHold`, `ataxia_clotRestore`), aeon -> five settings
  (`misc_scripts/004`:27, :46-58).

### Tree scenarios

The HELP of 2026-12-15 has only `CURING TREE SCENARIO - Customise when your TREE tattoo will be used.` The sub-commands below are from the HELP of 2026-10-10 (git history of the raw file), and
the general scenario does the same job with `queue add touch tree` (the HELP's third example). CONFIRMED (live, 2026-12-15): `CURING TREE SCENARIO` still prints
these sub-commands (`raw/live/2026-12-15_curing-status-scenario-goldcap.txt`).

`CURING TREE SCENARIO NEW / DELETE / LIST / SHOW / ENABLE / DISABLE <name>`, plus:
- `... AFFLICTIONS <name> <aff1> [aff2...]`: touch the tree when these are present
- `... NOBAL <name> <SALVE|HERB|SIP|FOCUS|SMOKE>`: touch the tree when off that balance
- `... AFFCOUNT <name> <n>`: touch the tree at n+ afflictions

These only took effect with `CURING TREE ON CUSTOM`. **Not used by our package.** Whether `CUSTOM` still works: live check 484.

**What `CURING TREE ON` touches the tree for (OURS, 2026-12-17).** Any one affliction whose normal cure is on its clock, not only a
blocked one. Our logs hold 21 touches of our own tree (`kb/raw/logs/ours/`); 20 follow the row `[Curing]: TOUCH TREE`, and in 1 of the 21
two or more of asthma, anorexia, slickness and impatience stood. Examples: nausea at `2026-12-02_104923_Harkon.log`:2416-2418, 0.53 s
before "You may eat another plant or mineral." (:2488); weariness with no lock piece up at `2026-10-27_112717_Tabethys.log`:12102.
Method: each row `You touch the tree of life tattoo.`, the `[Curing]: TOUCH TREE` row in the 3 rows before it, and the afflictions
up by the `+aff`/`-aff` rows (GMCP) before it; a scratch count, UNCHECKED. Whether to hold
the tree for a lock instead: the same page, section 5 (MODEL: no).

## What an order costs in time

**MEASURED (OURS, 2026-12-15, the seven logs of `raw/logs/ours/` with a `Now prioritising` row, 50 sends):** from our `> curing prioaff X` row to the game's
`Now prioritising the X affliction.`

| The order | n | Median | Range |
|---|---|---|---|
| Alone: no other send in the 0.15 s before it | 15 | 0.054 s | 0.045-0.148 |
| Another send at most 0.15 s before it, or in the same burst | 35 | 0.131 s | 0.047-0.219 |

So the line itself takes about 0.05 s, and a burst of our own sends adds about 0.08 s. The cause of the second step is not known (a wait in our own socket is
one candidate, the server's rate another). The 0.11 s of [foundations](../mechanics/foundations.md) item 13 lies between the two ([CONFLICTS](../CONFLICTS.md) #103).

**MEASURED (OURS, 2026-12-15, every fight log of the profile):** the same for `queue add ...` to `[System]: Added ... to your free queue.` (or another queue): median 0.097 s (n 2,577, 95 of 100
under 0.187 s). With every kind of order together: alone 0.076 s (n 2,125), in a burst of our own sends 0.137 s (n 675). A wait of more than 10 s counts as no answer. Since v4.7.684 each
recording measures this by itself (`misc_scripts/011_Lag.lua`).

**What that delay cost in those logs:** of 35 different orders, 11 went out in the same packet as an eat (that herb was gone for a server rule too: the next eat
came 1.5 s later). In 4 an eat came after our send and before the answer. One of the 4 ate another herb than the order asked for
(`2026-12-02_105932_Aegoth.log`:2568-2585, fulminated ordered, aurum eaten 0.051 s later); one was a limb, one had the anorexia cured by the
epidermal first, and one ate the right herb.

## Manual queue and predictions

| Command | Use |
|---|---|
| `CURING QUEUE ADD <cure>` / `INSERT <1-20> <cure>` / `REMOVE` / `RESET` / `LIST` | Force a cure ahead of all priorities |
| `CURING PREDICT <aff>` / `UNPREDICT` / `PREDICTIONS` | Tell SSC you think you have an affliction it cannot see (hidden afflictions, illusions) |

## Your live curing state (captured 2026-10-10)

Sources: `kb/raw/live/curing-status_2026-10-10.txt`, `curingset-list_2026-10-10.txt`,
`curing-priority-list_normal_2026-10-10.txt`, `curing-priority-defence-list_normal_2026-10-10.txt`.

**CURING STATUS** shows several settings HELP 13.7.8 does not document (CONFIRMED live). The command list that the game prints for `CURING` alone is fuller than that page (`kb/raw/live/curing_command_2026-12-24.txt`):

| Setting | Value | Notes |
|---|---|---|
| Curing Method | **Transmutation** | Uses minerals (aurum, ferrum, ...), not herbs |
| Fallback Curing | Yes | Switches to the herb when out of the mineral |
| Health/Mana Priority | Health | |
| Sip health / mana at | 80% / 75% | |
| Eat moss below health / mana | 70% / 70% | Moss and potash have their own clock, not the eat's (kb/CONFLICTS.md Resolved 2026-11-07, was #11) |
| Use focus / Focus over herbs | Yes / Yes | FOCUS is tried before herbs for mental afflictions |
| Use tree / Use clot | Yes / Yes | |
| Clot at / Clot to | 100 bleeding / 0 bleeding | `CURING CLOTAT <n>`, `CURING CLOTTO <n>` (the command list of 2026-12-24; not in HELP 13.7.8). Asked three times (2026-10-10, 2026-12-04, 2026-12-15): always 100 |
| Use insomnia | Yes | Keeps insomnia up |
| **Will cure fractures above** | 70% health | Below 70% it skips fracture cures. Set with `CURING HEALTHAFFSABOVE <n>` (HELP 13.7.8). Each application takes off ONE fracture and uses the elixir balance (log `2026-11-01_claes_runewarden-vs-runewarden_loss_CxxKSMq`, rows 334 to 338) |
| **Will use mana above** | 45% mana | Set with `CURING MANATHRESHOLD <percent>`: "the mana threshold below which you will not use mana-consuming curing abilities" (command list of 2026-12-24). OURS: the server's CLOT stopped at exactly 45.0% (5351 of 11893), and its FOCUS went from 48.6% and more. The price is not looked at: with the boon Savant (10% a FOCUS) one from 46% leaves 35%. LEVI raises it where corrupted priests come (`mnemosyne/032`) |
| **Will clot health until** | 20% health | `CURING CLOTHEALTH <percent>`: "the health threshold below which you will not use corrupted clot" |
| FOCUS with guilt, with fulminated | | `CURING FOCUS WITH\|WITHOUTGUILT`, `CURING FOCUS WITH\|WITHOUTFULMINATED` |
| Aeon as a retardation | | `CURING AEONLIKERET ON\|OFF` |
| Batch actions | Yes | |
| Use Kaido Transmute | No | |

**Curingsets:** 21 of 22 used (`normal` current, plus slowcuring, infernal, waterlord, general,
depthswalker, sentinel, occultist, alchemist, apostate, **bashing**, knights, paladin, serpent,
pariah, druid, shikudo, runewarden, priest, unnamable, blademaster). The PvE `bash` set was
created after that capture: `aconfig bashcuring status` later showed it installed, existing,
and **0 free slots (22/22)**.

**Priority drift.** `python tools/kb_prio_diff.py <capture>` compares a captured
`CURING PRIORITY LIST` with `ataxia_defaultCuringPrios()`. On 2026-10-10 the `normal` set held
**January's table**, not the current one: broken arms at 1 (ours 10), broken legs at 2 (ours 7),
weariness 7 (ours 6), horror 10 (ours 9), crescendo 6 (ours 9), healthleech 9 (ours 8),
scytherus 2 (ours 3). **Why:** the table is only sent by the `reset prios` alias
(`combat_aliases/008`). Nothing sent it at login (`ataxia_resetOnLogin` has no caller), so no
table change since v4.7.276 (2026-08-19) had reached the server. **Fixed in v4.7.397:** sending the
table stores a fingerprint (`ataxia.settings.prioSentSig`), and 20s after login
`ataxia_prioSyncCheck()` re-sends a changed table, but only after the game confirms the active
set is `normal`. In any other set it tells you to `reset prios` from `normal` instead of writing.
Since v4.7.480 `reset prios` asks the same question first. **Class sets** (serpent, apostate, ...) are copies and are never updated by this.
**Since the curing sync (2026-12-16) replaces that login step** (`ataxia/010_Curing_Sync.lua`; `.claude/projects/curing/README.md`,
"The curing sync"): it reads each set of its table (`normal`, the bash set) from the game and writes a release change only on a row the player
has not changed (a three-way merge).

**Orphan per-stack rows.** The live set still holds `horror2-5`, `burning2/3`, `pyre2`,
`unweavingbody2`, `unweavingmind2` from older tables. Deleting a key from our table never deletes
the server row (CLAUDE.md, base + per-stack). Each one equals or is close to its base today. Since 2026-12-16 the curing
sync writes a level row that has no entry of its own to its family's base value.

**Every curable affliction is now in our table (v4.7.402).** Of the 85 the game lists that the table never named, 71 cannot be cured by SSC (60 wear off, 11 have no cure). The other 14 are set: 11 at the server's own value, plus three changes: `tonguetied` 7 -> 18 (it only blocks the stuttering cure, and at 7 it took the head restoration ahead of a damaged head), `latched` and `icebound` 1 -> 2 (slot 1 is reserved for emergency swaps), and `dazzled` added at 7 (halves damage resistance; it had no priority). `kb/afflictions/database.md` reports this coverage after every capture.

**Live afflictions our table did not set** (before v4.7.402; they kept the server default): latched 1,
icebound 1, calcifiedskull 2, calcifiedtorso 2, grievouswounds 3, mindravaged 4, dazed 5,
kkractlebrand 5, frostbite 5, tonguetied 7, internalbleeding 8, fulminated 8, earworm 8,
burning2/3 9, horror2-5 9, pyre2 9, diminished 12, unweavingbody2 25, unweavingmind2 25.

**Defence upkeep (`normal`):** 27 defences at 25: insomnia, nightsight, ghost, lipreading,
boartattoo, grookbubble, density, blindness, lifevision, speed, coldresist, cloak,
electricresist, weaving, mindseye, temperance, groundwatch, insulation, fireresist, scales,
thirdeye, kola, moontattoo, deafness, fangbarrier, poisonresist, magicresist.
