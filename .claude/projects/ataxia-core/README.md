# The Ataxia combat core: the reference that was in CLAUDE.md

> Moved verbatim from `CLAUDE.md` on 2026-11-13 (`docs/adrs/002-knowledge-delivery-tiers.md`). Until then every session loaded this text. It is not yet reconciled with the other documents of this subject: where they disagree, check the code or the game source, then correct the wrong one.

### Ataxia Combat System
- **Affliction Tracking**: 100+ afflictions with color-coded display
- **Target Affliction Tracking**: V3 branching probability engine — single source of truth (see below)
- **Limb Tracking**: `selfLimbDamage` for own limb damage, `lb` for target limb tracking (per-target, event-driven, trigger-fed from actual game damage)
- **Fracture Management**: Two-handed combat tracking
- **Defense Management**: Automatic parrying, SSC integration
- **Basher**: `ataxiaBasher` for automated hunting (see details below)
- **Class Modules**: Serpent, Shaman, Blademaster, Infernal DWC, Apostate, Monk, and 12+ more
- **Shikudo (Monk)** (corrected 2026-10-11; the old list named files that never existed). Live:
  `shikudo/006_CC_Shikudo_Dispatch.lua` (`sk`; `zz`/`xx` when the monk has no stance),
  `011_Shikudo_Telepathy.lua` (`vv` with no stance: `shikudo.dispatchMind`, the dispatch with MIND rounds
  between its combos, v4.7.420), `007_CC_Shikudo_Lock.lua` (`sr` -> `shikudoLock.dispatch()`,
  `shikudolock()` only its fallback; status `sklstatus()`) and the strike ledger
  `010_Shikudo_Strike_Ledger.lua`. The old scripts (001-005, 008, 009) were deleted in v4.7.591; until then
  008 ran in place of 006. What is wrong and the three-phase rework:
  `docs/plans/shikudo-offense-review-2026-10-11.md`. Every real line from two fights, both sides, and
  Mystor's counted lock route: `kb/combat/shikudo.md`.
  - **Tracking** (v4.7.413-414, `test_shikudo_tracking.lua`): strike triggers 563-585 pair a strike
    line's START with the damage line up to two rows later (strike lines run to 147 columns);
    effect-line triggers (`3rd_person_shikudo/`, `calls/`) record what landed (nervestrike's own
    line, `3rd_person_shikudo/008`, since v4.7.415, so light nervestrikes count); 587 clears the
    `ignoreThirdPerson` dedupe flag at every strike, and the prompt does too. The strike triggers only run while our own queued
    command's output is on screen (`queue_Scan` opens "Affs Post Queue - Gated", a prompt closes it from 1.2 s after the run line,
    `ataxia_WINDOW_HOLD`, v4.7.858). The effect-line triggers are always on, for every class: an ally's staff on our target counts.
  - **The strike ledger** (v4.7.419, `shikudo/010` + trigger 789, `test_shikudo_ledger.lua`) gives an
    effect line that names no target (ruku to the arm) to the strike in flight: 587 opens an entry per
    strike line, 789 hands it every line that can end a strike, 318 expires it before closing the gated
    groups. It records only on a line, never at the boundary; misses are counted (`.unresolved`,
    `.refused`/`.lastRefused`) and echoed under `shikudoLedger.debug`. The duplicate recorder 586 is
    gone, and livestrike (`3rd_person_shikudo/001`) skips once after 576, like its siblings.
  - **GMCP shows the new form before the lines of its block (v4.7.475, one sample,
    `kb/raw/live/shikudo-bash_2026-11-03.txt`).** After an inline transition, `ataxia.vitals.form` read the next form one row
    above the form line, so the `[SK]` line printed `Willow:12` for an Oak combo. A trigger that reads `ataxia.vitals` in the middle of a
    block can see the state at the END of that block. `shikudostance` is the form lines' own value, but a stumble changes the form with no
    line we know, so it can go stale. `shikudoEcho` (012) therefore uses a form line since the last prompt, else GMCP's form at the last
    prompt. **The `[SK]` line says `MISS` only with a miss line for every strike**; zero hits with a strike that has no outcome line is
    `UNSEEN`.
  - **A strike line is not a hit:** it prints even when parried. `light` strikes and blows a
    Shield of Absorption swallows print no damage line but still land.
  - **Facts the offense must respect** (logs, 2026-10-11): at most three attacks, one a kick; SWEEP
    pairs only with a kick, and that round counts two kata actions (c.iJVmpL:3868-3872); flashheel
    BREAKS the leg; a TRANSITION needs a kata of 5+ (inline `combo ... transition <form>` works and is
    judged after the combo's strikes; ADOPT needs none but costs 4.1 s of balance, log 1's monk, ours unmeasured); ASSESS gives the
    target's health (`698_Assess` stores `ataxiaTemp.lastAssess`); SHATTER breaks the shield tattoo
    (seen in Willow; the wiki says it works in any form); Dispatch = prone + damaged head + crushed
    throat. Willow combos with a kick cost 1.9 s of balance (ours too: "Balance used" 1.9s x13, 2.1s x115; 2.1 s in the other forms, 2.8 s with
    dawnkick; a combo without a kick prints no reading); a standalone TRANSITION costs none, and a
    refused one keeps the kata chain.
  - **Telepathy** (the user and Mystor, 2026-10-11): **a mind lock is needed only for a target outside
    the room and certain skills such as Radiance and Sapience**; most Telepathy needs only the target
    present (the wiki's (*) abilities certainly; BLACKOUT and SCYTHE carry no (*), which is open,
    `kb/CONFLICTS.md` #7). **Rain speeds equilibrium**, so monks do their Telepathy there (not only
    there). **Blackout is critical**: 4 s, they usually tree it off, we give it again, and it hides the
    combo behind it. Since v4.7.420 every MIND command goes out as a round of its own (Mystor: none of
    his 274 combos carried a MIND affliction), with no lock first and no equilibrium gate (the `free`
    queue waits for it): since 2026-11-02, 007 sends MIND IMPATIENCE only with 2 or more afflictions on the target, MIND BATTER
    in Rain while under that (`shikudo.stuckCount`, 006; `kb/raw/players/shikudo-2026-11-02.txt`), and
    MIND PARALYSE to close the lock or as a Rain filler, and kills with MIND CONFUSE, MIND DISRUPT, then
    KAI CHOKE every round; `vv` (011) puts MIND rounds between 006's combos. MIND BLACKOUT and MIND
    SCYTHE are wired in 011 and switched off (`shikudo.tele.blackout`, `shikudo.tele.scythe`) until the
    lock question (#7), our own blackout line and a recorder for a mangled head are settled. Nothing
    records MIND BLACKOUT on the target: only Psion LIGHTSTEAL and Knight CONCUSS record blackout, both
    on a prone target, and since v4.7.419 hold it for the game's 4 s through `ataxia_tarAffTimed`, a
    repeat restarting the clock (`kb/combat/shikudo.md`).
  - **Shared monk state** (v4.7.419, `ataxia/monk/004_Kai_And_Kata.lua`): kai (`ataxia_kai()`, from
    `ataxia.vitals.kai`, stamped `ataxiaTemp.kaiAt` so a kai restored from disk is unknown), its costs
    (`ataxia_kaiAfford(ability, spent, tgt)`: surge 45; unknown kai is never enough for a paid ability,
    and choke on a denizen is free), the kata POLICY (`ataxia_KATA`, `skata`: from Mystor's play, not
    game limits) and `ataxia_assessAtMostHalf`. TK6, the kaido aliases and `skata` read it, and since
    v4.7.420 006, 007 and 011 do too (their own 12/24 caps and 007's surge 31 are gone). **Pitfall:**
    `kataAt` outlives the chain, so `ataxia_kataAtRisk` tests the kata (0 = no chain; a form change
    zeroes it).
  - **The lock (007, `sr`, v4.7.420)** follows Mystor's counted route (56 transitions, none into
    Tykonos): Rain -> Oak at a chain of 10 with weariness and clumsiness on, at 15, or as soon as legal
    once anorexia is on; Oak -> Willow only with asthma + slickness on and anorexia still off; Oak ->
    Gaital at 12. The transition goes FIRST (`transition to <form> form`, judged on the chain before the
    combo) and every round ends `;assess <t>`; flashheel goes to the leg 577 has not recorded as broken,
    Oak kicks `risingkick torso`, and Crescent needs prone plus a fresh raw ASSESS at half health or less.
  - **The dispatch (006, `zz`/`xx`/`sk`, v4.7.420):** `shikudo.buildRound()` returns cmd, kind and
    transition and never sends (011 reuses it); it picks the strikes first and judges the inline
    transition on their count (a sweep round counts 2). No leg for Dispatch; `shikudo.flashheelKick`
    picks the flashheel leg; one needle, a second only while the head is short; spinkick on a prone head;
    Gaital holds while she is prone and on the sweep round (`shikudo.gaitalSweeps`); combo and shatter
    rounds ASSESS; `skstaff` sets the staff (`shikudo.staffRef()`, default the bare keyword `staff`).
  - **`srd` (013) has no combos since 2026-11-02:** MIND CRUSH in Rain, KAI CHOKE if it cannot go, `adopt rain form` alone outside
    Rain. A combo needs equilibrium, and crush and choke need balance, so they cannot share a flush (CONFLICTS #56).
  - **`vv` (011, v4.7.420):** MIND rounds between 006's combos (impatience to close a softlock, disrupt
    on a confused target, a Rain burst from kata 9, at most 4, batter under 2 afflictions), none in a kill window (prone in Gaital,
    or prone at half health in Maelstrom); kill and shield rounds go to 006.
  - **007 and 011 move their round history on the queue's run line, not on the press** (Lessons
    Learned, "Counter Incrementing"; `.claude/AGENTS.md`). Until a run line has matched, a round counts
    when sent; queue alerts turned off after that freeze 007's history until a reload and vv's (on
    `ataxiaTemp`) until a client restart. Whether the line prints for a round that runs at once is open
    (`kb/CONFLICTS.md` #35).
- **Infernal DWC Vivisect System**: Full auto-combat for Infernal DWC spec
  - `dwc/001_Infernal_DWC_Vivisect.lua` - Undercut + DSL vivisect strategy
  - Commands: `infernalDWCVivisect()`, `infernalDWCStatus()`, `infernalDWCReset()`
  - Phases: DAMAGE KILL (highest) → KILL → EXECUTE → PREP
  - Kill routes: Vivisect (all 4 limbs broken) or Damage Kill (health ≤40%)
  - RIFTLOCK mode: Counter to RESTORE ability (anorexia + slickness + addiction lock)
  - Reads afflictions through `infernalDWC.hasAff()` (`haveAff`, the V3 tracker)

### A press that repeats the queued round (v4.7.700)

The maintainer, 2026-12-16: "Implement a less spammy PvP system when I press buttons manually but keep it as effective as it
needs to be." The send wrapper (`misc_scripts/031`) asks `ataxia_roundRepeat(line)` (`ataxia/003_Queueing_Related.lua`) for
every line, for every class. A `queue addclear`/`addclearfull` line is NOT sent when it is byte-for-byte the last round line
and, on the alias path, the body of the alias it names (`ataxia_roundSentText`) is the same as then (2026-12-17: every alias
round's line is `queue addclear free lvfree`, the change rides in `setalias`, so a line-only key skipped a CHANGED round, and the
classes that charge on a round that left kept the old one; `.claude/AGENTS.md`, "A skipped repeat hides a changed alias body"),
that one went out while we were off balance or equilibrium (`ataxia.vitals.bal`/`eq` false) and we still are, no run line
came since (`ataxia_attackQueueRan`), no clear line came that we did not send (`ataxia_attackQueueCleared`; each clearing send
we make waits for one), it is at most 1.5 s old, the basher is off, and `aconfig pvp repeat send` is not set. Any other
clearing line (`cq all;touch shield`) forgets the round. Nothing is lost: the game runs what it holds at the recovery.
- **A round of several lines** (`MAP.walkTo`, mnemosyne/006: `queue addclear free e`, then `queue add free n` per step;
  shikudo/011's blackout): a line that adds to a queue without clearing it (`queue add/prepend/insert`) forgets the round,
  so the next press clears and re-adds everything, as before. Without it a double-click queued e,n,n,n,n (tier-1 review).
  So the group `sr` rounds (Pariah, Psion, Depthswalker, DWC Runewarden) never skip: they send several
  lines (`queue addclearfull free <part>`, then `queue add free <part>`), and they send only with balance and
  equilibrium both "1" (pariah/002:154), so the skip is never armed for them. The Bard's `sr` is one queue entry since
  wave B1 (2026-12-17), and the Alchemist's `sr` and `zz` since wave B3 (class_things/006; raw delivery keeps the
  several lines), but they too send only with balance and equilibrium both "1", so the skip is never armed for them
  either: a held key sends the same round on every press (their engine charge waits for the run line, bard/002,
  class_things/006 `groupRan`).
- **UNVERIFIED, bounded by the 1.5 s cap:** the skip is armed at OUR send, not on the game's "[System]: Added ... to your
  <q> queue." line, so a round the game refused to hold is skipped until a run line, a clear or the cap; and "off" is
  balance OR equilibrium alone, so a round waiting on the other one only is treated as held.
- **Recorded:** the decision log's `dropped` field ("repeat round: ...", then an R run); an `R` row in the fight log.
- **The count (replay of `<profile>/fightlogs/2026-12-16_085948_Arcturus.log`, the same presses):** rounds 1,205 -> about 395, the game's queue lines
  12,095 -> about 3,788. 358 of the rounds left differ from the one before (a new curse pair or key) and go at once.
- **Who shares it:** every class whose press sends a `queue addclear(full)` line through `send` (`git grep` of `levi_scripts/`: apostate,
  bard, blademaster, dwb_runie, dwc, dwc_runie, mage, pariah, psion, shaman, shikudo, tekura). Serpent sends
  `queue addclear freestand` too, but already holds its next round until balance (`attackInFlight`).
- **Echo on a change - the whole system (v4.7.702):** a status or progress line that a press prints again with nothing changed
  prints only when its text changes (or after 60 s), for every class. ONE helper, `ataxia_echoOnChange(key, text, fn, force)`,
  and `ataxia_echoBlock(key, fn, force)` for a status of many `cecho` calls (both in `ataxia/003`; session state
  `ataxiaTemp.echoSeen`). Sites: Apostate `[APO]` and mode (`apostate/015`; 1,812 and 1,780 lines in the 2026-12-16 fight, 374
  and 38 after), Tekura `[TKD]`/`[TK6]`, Shikudo state and `vv` reason, Depthswalker `[DW:...]`, Shaman `[SHAM]`, Psion mode and
  `[PS]`, Infernal group lock, the six group rounds' `rung | reason` line, Serpent strategy and `[tAffs]`. The decision log's pick
  keeps the stuck list (`stuck: ...`). `aconfig pvp echo full` prints every press. A warning or an error is NOT wrapped: it
  prints every time ("No target set", "is not loaded", holds, "spent no balance").
- **The gate (v4.7.702):** `src_new/tests/test_press_echo_gate.lua` runs the real alias and dispatcher of every (key, class,
  knight, Monk stance or form) route ten times with the state unchanged, at 0.15 s and in rounds 4 s apart (the due timers run, the game's balance-back event is raised, and a route that sends nothing FAILS), and asserts that presses 2-10 make 0 calls of OUR
  to `cecho`/`echo`/`decho`/`hecho`/`ataxiaEcho`/`leviEcho`/`print`. It measures ONLY our own echo calls during a press: the
  game's lines, prompts and other triggers grow by themselves (the maintainer, 2026-12-16), so they are not counted; the
  warnings it excludes are listed in its `EXCLUDED`. A new class or key: add a row to `ROUTES`; the test reads the alias
  files and fails when a `class == "X"` branch has no row, or when a script fails to load. Not in the gate: `srd` (shikudo/013).
- **Switch:** `aconfig pvp` (settings and this session's counts), `aconfig pvp echo full|changes`,
  `aconfig pvp repeat skip|send` (`configs/041_PvP_Quiet.lua`; saved as `ataxia.settings.pvpEcho` / `pvpRepeat`, nil =
  the quiet default). Session state: `ataxiaTemp.roundRepeat` (`text` the line, `body` its alias body). Tests: `test_pvp_quiet.lua`,
  `test_press_echo_gate.lua`; a changed alias body under the same line: `test_shaman_wave_b2.lua`, `test_magi_group_lock_2026_12_17.lua`,
  `test_bard_rounds_2026_12_16.lua` (each runs the real `ataxia/003` and `misc_scripts/031`).
- **Not changed:** the `endure` / `endure stop` pair (`ataxia/004`; it costs nothing, `kb/mechanics/balance-and-queueing.md`):
  in that fight 143 + 144 sends and about 230 game lines. The `curing priority paralysis` swaps (`algedonic_defense_1.0/001`):
  69 sends and 69 answers.

### Party calls (every automatic call) - v4.7.516, widened v4.7.517

Own attacks in group fights (`highlighting/081_Own_Attack_Marker.lua`) get a bold chartreuse `>> ` prefix when a
known active attack phrase with `you` comes before a room player or our target. The phrases come from the existing
attack triggers and do not depend on our class. Perception, passive hits, chat and lines naming a player before
`you` are excluded. Room names come from `ataxia.playersHere`, which follows arrivals and departures; our own name
is excluded. The last GMCP snapshot is a fallback only when the live list is unavailable.
This marks an attempt, including a miss or rebound. The RESULT is `ownAttack` (`misc_scripts/059`, v4.7.826): one `[fight]` echo a round (`Ildiko: HIT slice asthma | EVADED`), NOT HERE, OLIVE BRANCH, DIVINE GRACE, and the answers of a target switch that say nothing are not shown. `levi attackmark on|off` saves `ataxia.settings.attackmark`;
unset means on (`016_Targeting_Functions.lua`, `levi_attackMarkCommand`). Only the prefix takes the colour.

Queued attacks on an old target (`ataxia/003_Queueing_Related.lua`): the existing held handlers (triggers 001/007)
record each automatic balance, class balance or equilibrium entry in `ataxiaTemp.attackQueue`, including repeats.
`mnemosyne/114` records `Added` and `Prepended` manual entries, including conditional and class balance queues.
It shares its existing `Added LVMOVE` observer with the recorder and keeps the escape watcher notification.
`switchTarget` passes the old and new names to the queue guard. If every observed entry names the old target,
it sends `clearqueue all` and one ALERT echo. A mixed queue stays intact with a warning, so an escape or cure
is not discarded. Known round aliases and a standing-shield hold also block that clear if they may own another
action. A one-command round of ours (`roundSend.single`) never blocks it, and a first queue line that is only a WIELD, a WIPE or a DEDICATION
(a Runewarden group round) is not remembered as such a round. A shield sent before its server reply also blocks the clear. An expired prone hold is checked through its
expiry function. The run-line trigger (`clean-up/001`) removes one matching entry, preferring the same queue and
then an automatic hold when the run says `free`. It warns if the command names another target. The alias fallback
also protects observed escapes and cures in a queue it would clear.
The queue observer (`clean-up/001`) drops cleared entries. The basher trigger (`clean-up/016`) only matches
free/all clears, so another queue's clear cannot consume its owed reply or reset its queued entry.
The existing `006_GAG` and `clean-up/002` deletion patterns still hide the system line.
The observations reset on connection, disconnection, `logged in` and script reload. Reload replaces event handlers.
This record depends on queue alerts. Entries already queued before observation, hidden server aliases and live
clear-versus-recovery races are not verified. The captured failure is `<scratch>/desitru (scratch log, not kept):2646,2720,2852-2860`.

Rebound damage (`limb/004_dealt_limb_damage.lua`): both damage patterns stop when the name is `yourself`, case
ignored. They send no party call, add no limb-counter hit and do not train target damage estimates. One DANGER
echo says `REBOUND: your <limb> took <amount>%`. The captured carve line and bad party call are
`<scratch>/desitru (scratch log, not kept):2856-2857`; the first pattern's self form is a defensive test fixture, not a captured line.
Queue and rebound echoes run after the trigger pass so a gag of the game line cannot remove them.

- **A party leader's call is relayed** (2026-12-02). `pl <name>` sets the leader. Their `Target:` call
  switches our target through the `t` alias, which sends `pt target: <name>`. `relay` turns that off,
  and the `t` alias no longer turns it back on. Retardation and aeon hold the relay off and put the
  player's choice back after (`misc_scripts/004`, `ataxiaTemp.relayBeforeSlow`).
- **One line for one hit (v4.7.797; the maintainer, 2026-12-21: "For everything we should try and send to party once").** Every trigger that
  calls an affliction hands it to `ataxia_partyAffs(who, words)` (`ataxia/016`, after its `ataxia_partyCallAllowed`). What comes for one
  person within 0.1 s of the first goes out as one line: `Titonus: paralysis and asthma` (spaces, one "and" before the last, paralysis
  first, a venom as its affliction when the readers know that name, so "delphinium" stays and is not "sleep"; each word once). A kill line (401) drops what waits for that person; aeon drops it too. The DSL relay
  (`dslPartyRelay`, 017) and the Magi call (`mage/004` ptRelay) use it. An event that is no affliction (PARRYING, Flying!, SHIELD DOWN,
  Transfixed, Slain) keeps its own line. Gate: `test_party_one_line.lua` fails on a trigger that sends an affliction call itself.
  Our reader (426) skips the "and" and reads five to twelve words when every one is a known affliction, or when the line has our shape
  ("... X and Y", Y known) and half its words are known: then an unknown word ("clumsy") is echoed and left out. An older LEVI reads one
  to four words, so it misses a merged call of four or more items and echoes "'and' is not a known affliction" on the others.
- **The shape (v4.7.559).** An affliction call is `<Name>: <aff> <aff>` with our affliction names, the shape of our allies
  (Titonus, Aegoth, Antoninus, Talo, 2026-12-02) and of our own reader (trigger 426). `magi.offense.ptRelay` turns a
  Magi call into it. A row that names no caster, or another caster, is not ours to call.
- **What we read from others:** afflictions (426), `<Name>: 41% (2351/5612).` for the target's health
  (`party_targetting/006`, `ataxia_targetHealthCalled`), and `Staffcast: <Name>.` as a Magi (`party_targetting/005`).
- **Who is with us (v4.7.559).** `ataxia_isFriend(name)` (`ataxia/016`): on the allies list, or spoke in our party, or in our
  group ("X has left the group."), in the last 30 minutes.
- **A typed `t NAME` (v4.7.559)**, `ataxia_typedTarget`: the target we hold, and it is here -> the name goes out again and the
  tracker stays; one of us -> a box and no switch; the same name again within 3 s -> the full switch. A leader's call, a
  denizen id and the basher pass.
- **PvE calls are off.** `ataxia_partyCallAllowed(target)` (`ataxia/016_Targeting_Functions.lua`) returns
  `allowed, reason`. PvE = the target is a denizen id (`tonumber(target)` is not nil) or `ataxiaBasher.enabled`. In PvE it is
  true only with `ataxia.settings.pvePartyCalls == true` (saved; nil = off, so existing saves need no migration).
  `ataxia_partyCallAllowed(nil)` tests the basher alone (a call that names no target).
- **No party, no call (v4.7.700).** PvP and PvE both ask `ataxia_inParty()` (same file): false after the game's "You are not the
  member of any party." (`clean-up/002` -> `ataxia_partyRefused`) until a party line (any "(Party): " line, ours too, and
  "You have joined X's party.", `007_Party_Friends`; GMCP `Comm.Channel.Text` on channel `party`, `misc_scripts/030`; each
  -> `ataxia_partySeen`) or a new `Comm.Channel.List` (`misc_scripts/030` clears both stamps);
  false when the channel list is read and has no `party`; true with `party` or after a party line; nil (call) when nothing is
  read yet. Session state: `ataxiaTemp.partyRefusedAt`, `ataxiaTemp.partySeenAt`. Before it, the Apostate fight of 2026-12-16
  sent 192 refused calls. The two other readers of "in a party", `ataxia_mindnetTellParty` (013) and `classDetect.inParty`
  (class_detect/001), ask it too. Live check: `docs/live-checks.md` row 221 (a party we form). Tests: `test_pvp_quiet.lua`.
- **The rule for new code:** every `pt` send that fires on its own (trigger, script, timer, offence routine) is written
  `if ataxia_partyCallAllowed(<the target it names, or nil>) then send("pt ...") end` (an affliction call: `ataxia_partyAffs(<who>, <words>)` in place of the send). Since v4.7.517 that is every such send:
  target, battlerage, block, affliction, parry, tumble, lock, SLC, Deliverance, runie pile-on, truelock, snipe, Fiend, party enter/leave,
  enemies and priority lists, fullsense (317 lines in 223 files). A suppressed call is silent.
- **Switch:** alias `pvecalls` (toggle), `pvecalls on`, `pvecalls off` (`combat_aliases/019_PvE_Party_Calls.lua`).
- **Block call:** trigger `805_Block_Exit_Call`: "You move over to block the northeast exit." sends `pt Blocking Northeast`; no target, so only the basher counts as PvE. `tcal` is still the separate target-call switch.
- **Never gated (the player typed the announce, or PvP only):** aliases `088_Composition`, `089_FURY`,
  `003_Target_Calling` messages, `locate_relay` aliases and their relay output (`to` and `top`, 037 and 052, ask `partyrelay` and aeon), the chat-window send (`013_Chat_Cmd_Prompt`), and
  `pt Slain <Name>` from `401_Target_Has_Died` (our own kill of an adventurer; a mob kill does not match; another's kill is not called).
- Test: `src_new/tests/test_pve_party_calls.lua`. The block line is the maintainer's paste of 2026-11-24 (no `kb/` page covers blocking).
