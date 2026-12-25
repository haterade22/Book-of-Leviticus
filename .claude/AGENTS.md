# Agent Instructions for LEVI-Achaea Combat System

- **A boon line is tagged to its boon, or it is lost data**. `tools/check_boon_lines.py` checks the registry, trigger callers and filed raw lines.

## A trigger with two patterns looks at its line (2026-12-23)

Trigger `serpent/001` matches a lightwall that went up and the refusal "There is already a lightwall in that direction.", and called the refusal handler
for both. So every success re-opened the room: 93 of 217 casts of one wade were repeats (316 s of equilibrium), from v4.7.310 on, against the maintainer's
rule of one per room. The tests called the handlers by hand and passed. **A trigger whose patterns mean different things tells them apart by `line` or
`matches`, and its test runs the REAL trigger on each real line** (`test_searing_light.lua`).

## A pronoun is any pronoun: never he/she only (2026-12-17)

The game has three genders, and its own emote table gives every form (`kb/raw/help/3.6_emoting-and-the-emote-command.txt`, lines 74-78):
he/she/fae, him/her/faen, himself/herself/faenself, his/her/faes. A line about another player that a trigger writes as `(his|her)` never fires for
a fae player, and fails without a sound. 72 trigger patterns and 93 Lua line comparisons did it (`== person .. " twists his body ..."`, in 40 files;
some sibling lines wrote `fae body`, which is not the game's `faes`). The maintainer asked for "he, she and they" (2026-12-17); the game sends no
"they" (UNCAPTURED), so the convention is the game's own set, not `\w+` (it would match any word).

- **Every pronoun slot lists the three forms, in the group that was already there.** `(his|her)` becomes `(his|her|faes)`, `(?:he|she)` becomes
  `(?:he|she|fae)`, so every later capture keeps its number. `s?he` is `(?:s?he|fae)`, `h(?:is|er)` is `(?:h(?:is|er)|faes)`. A bare `him` in a regex
  is `(?:him|her|faen)`. Types 0, 2 and 3 are plain text and cannot hold alternation: a pattern about a denizen stays plain; a pattern about a player
  becomes type 1 with the same words escaped.
- **In Lua there is no alternation:** compare with `tostring(line):match("^" .. person .. " twists %a+ body out of harm's way%.$")`, never one `==`
  line per pronoun.
- **Fixed text is not a player line.** A denizen's line ("A moon bear rears onto his back paws"), a deity ("His name") and a named character are
  counted by the gate as FIXED, not flagged.
- **Gate:** `tools/check_pronouns.py --check` (CI step `pronouns`; its test is `pronouns-test`; Lua proof `src_new/tests/test_pronoun_slots.lua`).
  It fails on a NEW slot that names he/she only. A reviewed exception is a row of `EXEMPT` with its reason.

## A review that nothing starts does not run (2026-12-03)

The skill `deep-review` existed from 2026-04-10. In 59 sessions with a transcript it ran zero times, and it always asked the same four lists,
which named neither this file nor `kb/`. In the same time a new sender broke a rule that an older release had made (v4.7.566, the rule
of v4.7.543), and the maintainer found most defects in a log or a death. Two rules follow:

- **A duty needs a place where each session passes.** `tools/ci_local.py` runs before each push, so its last rows name the review that the
  branch owes (`tools/review_scope.py`). When you add a duty, name the command that says it. A skill alone is an offer.
- **A checklist is fed by our own defects, or it goes stale.** A check in `.claude/skills/deep-review/lenses/` names the release that paid
  for it; a check without one is the first that a refresh cuts. `docs/ai-includes/review-refresh.md` says how they stay up to date.

## Pitfalls learned 2026-09-19 -- 2026-09-25 (v4.7.326 -- v4.7.356)

- **Count a game line before you anchor on it.** The author's server wraps at 119-124 columns;
  a longer line reaches Mudlet as separate rows, and a pattern that runs past the break -- or a
  SHORT fragment that happens to straddle it -- never matches, silently. Three triggers from one week
  did it (the gravehands confirmation cast every Apostate room's summon twice). **Chat pastes arrive
  UNWRAPPED**, so a paste is not evidence of a line's length. Match an early phrase;
  `tools/check_wrap.py` (CI) and `tests/test_trigger_wrap.lua` now guard it.
  **Since v4.7.441 the game does not split lines (`CONFIG SCREENWIDTH 0` at login), so the one-row rule is
  defence in depth. Do not cut a working whole-line pattern to its first words:** the game names a victim
  late in a denizen's line, and a phrase that stops before it also matches a hit on a groupmate (v4.7.603 to
  v4.7.609 did this to 10 patterns; v4.7.611 put them back).
- **Assert on the pattern, not the file.** A test that searches a trigger FILE for a phrase passes on
  the comment -- the gravehands test kept passing on the comment that explained its own fix.
- **A helper named for one class, whose body is not, is gated by its CALL SITE.**
  `ataxiaBasher_infGravehands` had the Apostate branch from day one and only the Infernal round
  called it; `ataxiaBasher_infDeathaura` likewise. Two boons were inert on a class for months. Grep
  the callers, not the branch.
- **A seeded default is not a backfill.** A default list only runs on a fresh install; the backfill
  is what reaches existing saves. `baalzadeen` sat in the default for months and no user got it -- and
  its absence inflated the swarm count.
- **A table whose comment names two sources, with a caller for one, reads as complete from either
  end.** `M.BOON_FLAGS` "latched from the claim and the BOONS list" -- only the claim was wired, so 15
  boons were lost on every reimport.
- **Latch state in the context it belongs to.** The row latch had no in-tower check and 19 of 20
  consumers do not check either; gate at the latch.
- **One equilibrium-spending action per queued round** -- the chain runs back to back. And an action
  that REQUIRES equilibrium without spending it must go BEFORE the ones that spend it.
- **A cost nobody captured is not a free cost (v4.7.550).** ACTIVATE BLOODSHIELD rode FIRST in the
  basher's round, the Magi reflection cast and the hit and run's alias for its whole life on the note
  "cost UNVERIFIED, so treated as free"; one screen showed `Equilibrium used: 0.78s.`, and everything
  behind it had waited for that (`kb/defences/README.md`, "Bloodshield"). Until a cost is captured,
  place the action as if it costs both balance and equilibrium: alone, or last.
- **An equilibrium rider is not free, in either order (v4.7.553).** Death Stare, the belch, the
  soulstorm and the card rode in front of the basher's swing on "3s of eq rides free beside every
  balance swing"; the game held the swing behind an equilibrium action and an equilibrium action
  behind a swing (`kb/mechanics/balance-and-queueing.md`, "An equilibrium rider is not free"), and a
  card draw costs balance. A rider costs its time before the next swing; decide whether it is worth
  that, then send it as its own round (`ataxiaBasher_riderRound`). Gate:
  `src_new/tests/test_basher_eq_riders_2026_12_01.lua`.
  Measured for the Serpent (same kb page, v4.7.563): HYPNOTISE in front of a DSTAB holds nothing, and SUGGEST, SEAL and SNAP do, so they go after it.
  It was found by a count of what enemy Serpents do in our logs, and one of our own logs refuted our first order.
- **A flag that nothing downstream reads is tested by nothing.** A Psion keeper never marked the
  round's equilibrium spent; harmless until shatter came after it.
- **If one refusal recovers the lost move, its mirror must too.** The mounted refusal re-sent the jump;
  the "no mount" refusal did not, so a stale mounted belief lost an escape.
- **A move that failed by chance is not a lost move.** A dizzy throw (or the hands of the grave) ran the
  move and spent its balance; the kite treated it as lost and re-sent it as a 6.3 s tumble, and died in
  the room (2026-12-04, the fire elementals death). Re-send the SAME move (`S.onMoveTripped`,
  `mnemosyne/009`); keep the costly fallback for a move the game really lost.
- **A plan's next step must sit above the ladder's opportunistic rungs.** The kite's one cast came back
  in on a round whose Hot Springs bloodboil rung sat above it, so the heal replaced the cast, no cast
  line came, and the kite never stepped out (2026-12-04). When a multi-round plan owns the round, the
  rungs above its step skip with a reason (`kiteCast`, `basher/002`).
- **Mudlet's global `command` is the last line the player TYPED, not the last line we SENT.** The wall
  handler used it as the walked direction and sent `leap t Kushy`, `leap follow Tabethys` and `leap l`,
  each with an `addclearfull`. A step of the mapper, a trigger or a script never sets it. Take what went
  out from `sysDataSendRequest`, with its room and time (v4.7.558, `ataxiaBasher_walkSent`).
- **Trust the captured behaviour (and the player) over the wiki -- and over the AB block.** The wiki
  says the free transcendence action works "while off equilibrium"; in game it requires equilibrium.
  Gravehands' AB block says "3.00 seconds of equilibrium"; in game it takes BALANCE, so the Apostate
  summon collided with the deadeyes swing for seven releases (v4.7.354). The AB block said shatter was
  a 3.10s-equilibrium action usable any time; the package had only ever used it at full transcendence.
- **An AB or wiki cost is a BASE cost, and another player's reading is theirs (2026-11-13).** Our
  equilibrium is the base x `ataxia_eqFactor` (the Aldar Diadem x0.85, Rain about x0.85 more). The KB
  cited Mystor's 0.85 table as our speed-up with the cause "unknown". Name whose number a doc gives, and
  read an artefact size in code only through `misc_scripts/033_Artefacts.lua`, from the player's own list
  (`kb/mechanics/balance-and-queueing.md`, "Our speed factors").
- **A retreat must check that it worked.** The escape ladder retreated from a swarm that followed
  every time, and each retreat held the attacks while it tried to leave -- half the fight spent
  attack-held, while the fighting that did happen was winning (v4.7.370). An action whose premise
  is "this gets us somewhere better" has to look at where it got us, and stop repeating when it
  didn't.
- **A chain alias's last word is not the move that lands first.** The send capture took the last word of each
  sent line as the direction of the next arrival. The hit and run's way in is `setalias lvmove stand/leap w/<hit>/
  stand/leap e`: the leap west was recorded as a move east, the map wrote a phantom edge, and the low-health
  retreat went "back the way we came" into an unexplored room and died there (2026-12-14, v4.7.669). A command that
  only names moves for later (an alias, a queue) is read by what runs first; `point <item> <dir>` is no move
  (`MAP._captureSend`, test `test_send_capture_2026_12_14.lua`).
- **A class moved onto the round alias: every reader of the run line reads the chain.** Once a class's round goes as one
  alias, the run line names `lvfree` and `queue_Scan` gets the alias's chain back (`ataxia_roundRan`), so a command that
  was its own queue entry is now somewhere in the middle. The Alchemist's INUNDATE reader matched `^%s*inundate`, and
  behind `evaluate <t>;` it would have missed every drain (wave B3, 2026-12-17; `misc_scripts/001`, test
  `test_alchemist_wave_b3.lua`, "an INUNDATE in the middle of the alias"). Before adding a class to `ROUND_DEFAULT_ALIAS`,
  grep `queue_Scan` and the run-line trigger (`clean-up/001`) for every pattern of that class's commands anchored at `^`.
- **A status line printed before its gates is a lie on every prompt a gate stops it.** "DYING FAST
  ... leaving." printed five times with nothing leaving (v4.7.370; the same shape as v4.7.314's
  escape banner). Print after the decision, or say what stopped it.
- **A boon's name is not an ability's syntax.** The Psion heal sent `enact roth` for its whole life
  -- Roth is the Mnemosyne boon; the ability is WRATH, and the package's own alias said so. Every test
  asserted `enact roth`, so every test agreed with the bug (v4.7.360). When a command comes from a
  boon or wiki text, check it against the AB block's Syntax line or an existing alias.
- **A per-cast damage comparison is not a rotation comparison.** v4.7.352 made a paid Psion shatter
  "the main tool" on every idle equilibrium because one Mindbreak shatter out-hit single deathblows.
  But the queued round waits for equilibrium AND balance, so the 3.10s shatter held every weave back
  -- and the weaves are what BUILD transcendence, which paid for the free shatters. The user: *"you
  keep using Psi shatter when we should be using weavings"* (reversed v4.7.356). Before adding an
  action to the round, count what it delays and what the delayed action was feeding.
- **A belief that must not survive a reload lives in `ataxiaTemp`.** `ataxiaBasher` and `ataxia` are
  saved; a saved `mounted = true` would outlive the reload that dismounted us.
- **Pick a free version number AFTER fetching main.** A concurrent PR took v4.7.336 while a feature was
  in flight; merging the duplicate published a package without the feature (fixed as v4.7.337).

## Pitfalls learned 2026-07-31 / 2026-08-02

- **Do not overload an existing flag key with a second meaning.** `control` already meant
  "BANK rage until affordable" in two rotations; reusing it for "prioritise this ability"
  silently restored banking that v4.7.145 had MEASURED and rejected (aeon ~5.6s against a 35s
  cooldown). A new meaning gets a new key (`slows`). The existing test caught it in one run --
  which is the argument for writing the behaviour-pinning test when you make the measurement.
- **An ordering test must exercise a case where the order actually differs.** Chrono Curse is
  second in its table, so at full rage it fires with or without the new priority -- the test
  proved nothing until it was rewritten around the Rage-Fuelled descending-cost sort, which is
  the only thing that reorders that table. Before asserting on priority, check the baseline
  would genuinely have picked something else.

- **Clearing the state does not retract the COMMAND.** `queue addclearfull` means the basher's
  attack is already sitting server-side waiting on balance. Setting the flag that produced it
  (`ataxiaBasher.shielded = false`) only changes the NEXT rebuild -- and the rebuild is
  prompt-driven, so the stale command gets a full balance round to fire. A wasted raze into a
  dead shield costs a swing and 17+ rage. Anywhere a conditional action is pre-queued (raze,
  shield-swap, card draw), the condition changing mid-flight needs an explicit re-send. Send it
  through `ataxiaBasher_attack`, never `assembleAttack` -- the gates (swarm hold, danger level,
  player-flee) live in the former, and a swarm pull chain is one queue entry that any
  `addclearfull` would wipe.
  **A flush also deletes the prerequisites other code queued (v4.7.521).** The prone handler queued
  ONE `queue prepend eqbal stand`; the last stand's `cq all` deleted it, and the `freestand` shield
  then waited for a stand that never came (two tries, the stand gave up at critical health;
  `kb/raw/live/shield-touch-prone_2026-11-24.txt`). Whoever clears the queue re-queues what its own
  command needs, after the clear: `ataxiaBasher_queueShield` sends the stand itself.

- **The first command of a raw chain runs LAST under a held key (2026-12-21, v4.7.800; the rule corrected 2026-12-22).** Off balance the game holds
  the raw commands. It runs them and the queue as ONE list in the order of addition, and each new press adds the queue entry again, at the end. When the three refused idle commands left the prefix of a round, the setup took their place in the queue: the infuse ran after its slash, the
  shield key was one press from being cleared, and a round of one command was unknown to the target switch. A command that does nothing can still
  hold a place. The one rule is where the delivery is known (`ataxia/003`, `rawFilled`), not in the callers.
  **A mark for "the next line" must die with its press (the review of the same day).** `combatQueue` left the mark, the prone-shield hold dropped the
  round, and the basher's shield 0.1 s later took the filler and was refused. Two ends: `dropped` in the send wrapper, and a 0 s timer for a
  dispatcher that sends nothing. The same review: the first line of a group round is only `wield ...`, so it is not a round of one command.
- **A `;` chain is NOT one queue entry (corrected 2026-11-01).** Mudlet splits `;` before sending, so
  `queue addclearfull stand;<a>;<b>` queues only `stand`; `<a>` and `<b>` go raw and the game's
  auto-queue re-adds refusals (`kb/mechanics/balance-and-queueing.md`, CONFLICTS #53). One spender per
  round is still the rule: `<b>` gating on "do I have equilibrium / word balance / shin *right now*?"
  is reading a moment before `<a>` ran. Both pass, only the first
  pays, the second is REJECTED -- after stamping its cooldown. Three live instances (Blademaster
  shin, Depthswalker word, and the shin arithmetic that fails even when the eq would not). When
  you add an ability to a rotation: name its resource, then grep the same function for anything
  else spending it. Helper-by-helper correctness proves nothing. Fix by passing a flag
  (`wordUsed`, `shinSpent`) -- no current-state read can substitute.
- **A window that the next prompt shuts misses what a `;` chain sends (2026-12-24).** The run line opened "Affs Post Queue -
  Gated" and 318 shut it at the next prompt; the strikes behind the first command came after that prompt, and no recorder saw
  them: 66 afflictions lost beside 371 recorded, in 25 Monk, knight and Alchemist fights (OURS). UPSET, IMPALE and the petrify line had each been moved out of the folder
  one by one. A window needs a time from its opening line (`ataxia_ourWindow`, misc_scripts/001), and a longer window needs a
  second look at each line in it that an ally's blow prints too (the parry line: `ataxia_ownLine(ataxiaTemp.prevLine)`).
- **A time limit taken from a median is wrong on both sides of it (2026-12-24).** "A party call names a hit from before his cure when
  the cure is under 0.25 s old" came from the median delay of a call. The review asked for the order itself, and the logs had it: the
  calls whose hit line we read as well. At 0.20-0.25 s the hit stood in front of the cure in 5 of 11. A share that falls with the time
  scored 16.9 where the best limit scored 25.0 (squared error, each fight left out once). Look for the cases in which the truth is in
  the log before you set a limit, and judge a rule that takes beliefs away by them, not by a score that rewards fewer beliefs.
- **In one alias, a failed move leaves the rest of the alias running in the wrong room (2026-12-01).**
  The hit and run's way back in is one entry, `stand/<in>/<hit>/stand/<out>`: if `<in>` fails (a wall, a
  slip), `<out>` still runs, from the room we never left, through a door that may lead anywhere. So the
  entry is sent only when that door leads nowhere or to a cleared room, and never with a tumble in it
  (any later move cancels a tumble). Before putting a move and anything after it in one alias, ask
  where the rest runs if the move does not go (`mnemosyne/009` `S._hitRunEntry`).
- **Skip the CALL, not the result.** When a helper stamps its own cooldown, discarding its
  return value still burns the stamp. `bmThunderstorm` bought a 4s lockout on rounds whose
  output was thrown away.
- **A helper that STAMPS must refuse on exactly the conditions its caller refuses on.**
  `infGravehands` latched `infTyrannyRoom` and was then discarded by the shielded branch dozens
  of lines later -- and that latch is only overwritten by a different room, never reset, so one
  shielded first contact killed Tyranny in that room for the session. Its four sibling helpers
  all self-guard on `shielded`; the exception is what breaks.
- **Store the KEY in a replay record, never the command.** `basher/011` releases a held pick on
  `pend.verb == <map key>`. Psion stored `"weave barbedblade"` and was never released; Golden
  Dragon works only by the coincidence that its commands equal its keys. A coincidental match
  between identifier and display string is a latent bug in whichever twin lacks it.
- **Guard on the property that makes the cache wrong, not a correlated one.** The legend-deck
  replay goes stale only for cards whose TEMPLATE contains `<t>`; keying the guard on the
  `target` field (which every pending record carries, for `stampAff` attribution) also dropped
  the four untargeted cards.
- **A sweep finds the sites that LOOK like the others.** "The seven culling gates" were eight;
  the missed one compares raw rage instead of calling `rageAfford`, which is exactly why the
  shape-based sweep skipped it. Third count error this arc (37 not 40, 29 not 28, 8 not 7).
  Count call sites, do not estimate them -- and expect the outlier to be the one that matters.

- **Mudlet `type: 3` is EXACT WHOLE LINE.** A type-3 pattern that is a FRAGMENT never fires,
  silently. Two triggers shipped dead this way, one of them a boss safety inert for 60+
  releases. Fragments are `type: 2` (line start) or `type: 0` (anywhere). Enum: 0 substring,
  1 regex, 2 begin-of-line, 3 exact, 4 lua, 5 spacer, 6 colour, 7 prompt.
- **When you make a READ global, audit the WRITE globally.** Rage-Fuelled put its check in one
  predicate used by 37 call sites, but wired the spend only where an existing line happened to
  be replaced -- seven rotations then read a charge they never cleared. **A migration that
  works by replacing an existing line silently skips every site that never had that line.**
- **Spend/consume logic belongs at a wrapped consumption point, not at each `return`.**
  Multi-exit functions guarantee an eventual miss.
- **Transient state goes on `ataxiaTemp`, never `ataxia`.** `ataxia` is serialized wholesale
  and `deepMerge` lets a disk value overwrite unconditionally, so a run-scoped guard stored
  there survives a reload while the non-persisted globals it guards do not -- defeating itself
  on exactly the path it exists for.
  **A handler id there does worse: `killAnonymousEventHandler` takes a number, and after a load the number is from an earlier session, so it
  removes a handler of another script.** The updater did this at each update until v4.7.585. For a handler that a reload replaces, use
  `registerNamedEventHandler(user, name, event, fn)`: Mudlet keeps the id and replaces the old one. (`tools/check_orphans.py`, check 3, lists the other sites.)
  **Check 3 does not see an id behind `M.` or `S.` (v4.7.831):** `M._explRoomH` and `M.map._roomHandler` were saved with `ataxia.mnemosyne`, so 8 events ran
  twice after each import, and the second run of the arrival handler set the 0.5 s settle again. The loader drops such ids now (`dropIds` in
  `001_Save_Load_Settings.lua`): a number under `_...T`, `_...H`, `_...Timer`, `_...Trig` or `_...Handler`. Give a new id field such a name, or keep it on `ataxiaTemp`.
- **A passing test in the wrong `describe` is invisible.** It inflates the count, exercises the
  right function, and proves nothing about the block it claims to cover. When a helper name
  recurs across blocks in a file, anchor edits on something unique to the block.
- **Appending to a test file means moving the teardown.** Several files end with shared-state
  restoration; describes appended after it run with the teardown already applied.
- **Unit-testing primitives in isolation proves nothing about composition.** `brFree`,
  `rageAfford` and `brSent` each had passing tests while the callers leaked the charge.
- **Check the resource type first for any new AoE.** Equilibrium / word-balance / pet-order /
  free-queue abilities RIDE alongside the swing; balance ones REPLACE it. Two crowd abilities
  shipped days apart are wired oppositely for exactly this reason.
- **Look for an existing damage-type branch before building a new one.** A suppression affix is
  the same question a mob-resistance toggle already asks.
- **Match the effect TEXT, not the affix NAME -- but pin only the frame.** Affix names vary per
  member; the sentence carries the datum. The sentence varies too ("damage you deal" vs
  "damage dealt"), so leave the middle loose.
- **Verify counts, never `grep -c` them.** Claimed 40 rageAfford sites (really 37) and 28 boon
  flags (really 29 -- the naive grep returns 31 because two `mnem*` flags are affixes).

## Before Coding Offensive Systems

**You MUST read these files first:**

0. **[../kb/afflictions/README.md](../kb/afflictions/README.md)** - How afflictions and cures work from both sides, the cure catalog (joined to our code), class cures with their blockers and fire lines. `kb/CONFLICTS.md` lists known mismatches.
1. **[classes/lock_types.md](classes/lock_types.md)** - All lock type definitions (Softlock, Venomlock, Truelock, Focuslock, Riftlock, Salvelock, Sleeplock, Aeonlock)
2. **[classes/<target_class>.md](classes/)** - Class-specific kill routes, gating requirements, lock afflictions
3. **[classes/README.md](classes/README.md)** - Affliction stacking by herb, class-specific lock affliction table

## Before Coding Defensive Systems

Read the **`kb/afflictions/`** (cure channels, catalog with our SSC priorities, class cures) and the **attacker's class documentation** in `.claude/classes/<class>.md` for kill routes to counter, gating requirements, priority cure recommendations, and class-specific lock afflictions to prevent.

---

## Combat Systems Quick Reference

| System | Namespace | Dispatch | Key File(s) |
|--------|-----------|----------|-------------|
| **Serpent** | `serp_*` globals | `zz`/`xx`/`vv`/`sr`/`srd` set a mode and attack; `ek` → `serp_ekanelia_offense()` | `serpent/002_Serpent_Offense.lua` |
| **Shaman** | `shamanOffense` | `zz`/`sr` → `shamanOffense.dispatch()` | `shaman/028_Shaman_Offense.lua` |
| **DWC Infernal** | `infernalDWC` | `zz` → `infernalDWCVivisect()` | `dwc/001_Infernal_DWC_Vivisect.lua` |
| **Blademaster** | `blademaster` | `bmd`/`bmdq`/`bmbs` → `blademaster.run()` | `blademaster/005_CC_BM_Ice.lua` |
| **Apostate** | `apostate` | `zz`/`xx`/`vv`/`sr` → `apostate.dispatch()` (`ll` and `corr` are no aliases: checked 2026-12-03 against the active ones) | `apostate/015_CC_Apostate.lua` |
| **Psion** | `psion` | `zz` → `psion.dispatch()` | `psion/001_Levi_Psion_Logic.lua` |
| **Shikudo Dispatch** | `shikudo` | `sk`, and `zz`/`xx`/`vv` with no Tekura stance → `shikudo.dispatch()` | `shikudo/006_CC_Shikudo_Dispatch.lua` (the old 008 ran in its place until v4.7.591) |
| **Shikudo Lock** | `shikudoLock` | `sr` → `shikudoLock.dispatch()` (`shikudolock()` only wraps it) | `shikudo/007_CC_Shikudo_Lock.lua` |
| **DWB Runie** | `dwbRunie` | `dwbRunie.dispatch()` | `dwb_runie/001_DWB_Runie_Logic.lua` |
| **Magi** | `magi.offense` | `zz`/`xx`/`vv`/`cc`/`sr`/`mm` | `mage/004_Magi_Offense.lua` |
| **Tekura 6L** | `tekura6` | `tk6()` | `tekura/002_Tekura_6Limb_Offense.lua` |
| **Snipe** | `snipe` | `snt` → `snipe.fire()` | `snipe/001_Snipe_System.lua` |
| **Basher** | `ataxiaBasher` | Prompt-driven | `genrunning/004_Autobashing_Functions.lua` |

All script paths relative to `src_new/scripts/levi_ataxia/levi/levi_scripts/`.

**For detailed system docs**, see the corresponding memory files:
- Serpent → `memory/serpent.md` | Shaman → `memory/shaman.md` | Magi → `memory/magi.md`
- Apostate → `memory/apostate.md` | Blademaster → `memory/blademaster.md` | Tekura → `memory/tekura.md`
- Snipe → `memory/snipe.md` | DWB Runie → `memory/dwb-runie.md` | SLC → `memory/slc.md`
- Basher → `memory/basher.md` | Basher Overhaul → `memory/basher-overhaul.md` | Affliction Tracking → `memory/affliction-tracking.md`
- Bug Patterns → `memory/bug-patterns.md` | Codebase Structure → `memory/codebase-structure.md`

---

## Class-Specific Lock Afflictions

| Classes | Lock Aff | Blocks |
|---------|----------|--------|
| Knights, Monk, Serpent, Sentinel, Blademaster, Elemental Lords | Weariness | Passive cures |
| Apostate, Pariah, Bard, Priest | Voyria | Sip healing |
| Magi, Sylvan | Haemophilia | Blood cures |
| Alchemist | Stupidity | Transmutation |
| Depthswalker | Recklessness | Shadow cures |
| Psion | Confusion | Mental cures |

---

## Lock Types Quick Reference

| Lock | Afflictions | Escape |
|------|-------------|--------|
| **Softlock** | asthma + anorexia + slickness | Focus → eat bloodroot → eat kelp |
| **Venomlock** | + paralysis | Focus → eat bloodroot |
| **Truelock** | + impatience + class aff | None without help |
| **Focuslock** | mental aff stacking | Hope Focus cures anorexia |
| **Aeonlock** | aeon + asthma + kelp stack | Must cure asthma first |

---

## Code Header Template

When creating/modifying offensive Lua files, include:

```lua
--[[
  OFFENSIVE SYSTEM - <Class Name>

  REQUIRED READING before modifying:
  - .claude/classes/lock_types.md (lock definitions)
  - .claude/classes/<class>.md (class mechanics)

  Lock progression: Softlock → Venomlock → Truelock
  See lock_types.md for affliction requirements and escape routes.
]]--
```

---

## Setup Wizard Coding Conventions

When modifying `leviSetup` (misc_scripts/020_Setup_Wizard.lua):
- Follow the existing `cecho()` color pattern (dark_orchid headers, green values, light_slate_blue labels)
- Namespace: `leviSetup` — all functions under this table
- Dispatch: `leviSetup.dispatch(cmd, rest)` from `ataxia setup` alias

---

## Key Files Reference

| Path | Purpose |
|------|---------|
| `.claude/classes/lock_types.md` | Comprehensive lock definitions |
| `.claude/classes/README.md` | Class index and combat concepts |
| `.claude/classes/<class>.md` | Per-class kill routes and mechanics (26 classes) |
| `CLAUDE.md` | Main project documentation |
| `docs/ai-includes/agent-teams.md` | Multi-agent team coordination guide |

---

## Basher Pitfalls (learned the hard way)

### Reload-safety: login-only globals crash the always-live path
Many combat globals are created **only inside `levilogin()`** (`login/001_Login_Function.lua`), which fires on the "logged in" event. A **package reinstall/reload (SYSUPDATE) does NOT re-fire login**, so those globals stay nil — and always-live code (prompt triggers, `gmcp.Char.Vitals` handlers, the attack loop) then indexes/arithmetics them and crashes. Confirmed victims: `bashStats`, `battleRage_Timers`, `tBals`, `shape` (an Earth Lord magma-seethe trigger did `shape = shape + 1`).

**Rule:** any global a prompt/combat trigger or the bashing path reads must have a **load-time (module-scope) idempotent init** — `X = X or <default>` at the top of a script that loads at package load (see the block at the top of `basher/001_Bashing_Functions.lua`). Use `or` so a live value survives mid-session; use the **full shape** when subfields are indexed (`tBals.timers`), not bare `{}`. To find siblings, grep `levilogin` for its assignments and check each against unguarded index/arith on an always-live path — don't trust that "it's set at login."

### Battlerage double-call: pre-call arming eats the real fire
`ataxiaBasher_magiBashing` (and any class whose autobash loop pre-calls its bashing function for setup) is invoked **twice per cycle** — once discarded (stormhammer/GUI prep in `genrunning/004`), once for the real send. This was harmless while the class used `standardBattlerage` (a pure read), but a **custom `*Battlerage` that ARMS cooldowns on fire** will arm them on the discarded pre-call, so the real call returns `""` and **no battlerage is ever sent**. Fix: the pre-call must run setup ONLY (e.g. `ataxiaBasher_magiStormPrep()`), never the battlerage.

### eq/balance timers: nil stopwatch aborts the EQUILIBRIUM trigger
`stopStopWatch(nil)` throws. On a fresh session the eq/bal stopwatch globals are nil, so `endEQTimer`/`endBalTimer` threw and aborted the EQUILIBRIUM trigger **before `EQHighlight()` ran** — the on-screen eq/bal bars silently vanished. Guard stopwatch stops with `if <id> then ... end`.

### GMCP field shapes (2026-07-23 audit — see [[gmcp-backlog]])
- **`gmcp.Char.Name` is an OBJECT `{name, fullname}`, not a string** — compare `gmcp.Char.Name.name`. A string-vs-table compare silently never matches (bug: Stormhammer could self-target; Magi-coord self-check never fired).
- **`Char.Items` item `attrib` is a flag-SET string** (`m`=monster, `d`=dead, `t`=takeable, `x`=should-not-be-targeted/loyal) — test membership (`attrib:find("x")`), never whole-string equality. Brittle exact matches leaked loyal NPCs + corpses into `denizensHere`.
- **Knight weapon spec: use `ataxia.vitals.knight == "X"`** (parsed unprefixed by `ataxia_Vitals_Update`), NOT positional `charstats[3]/[4] == "Spec: X"` (order isn't guaranteed: RW at `[3]`, Infernal at `[4]`). **`levilogin` gotcha:** it resets `ataxia.vitals = {}` and runs wield branches SYNCHRONOUSLY before the parser repopulates `knight` — seed it from live `charstats` first (login does an inline `^Spec: (.+)$` scan). Same trap for any parser-derived `ataxia.vitals.*` read inside `levilogin`.
- **GMCP consumers**: passive server-data handlers live in `misc_scripts/030_GMCP_Consumers.lua` (reload-safe kill-before-register). Register new ones there.

---

## Game Lines vs Optimistic State (learned the hard way)

The v4.7.165–169 legend-deck work and the live-log audit that followed it turned up the same
family of fault over and over: client-side belief running ahead of what the game had actually
said. Each entry below generalises a shipped fix; none of them is a style preference.

### AB's "Known: No" is not "we lack the ability" (2026-12-16)

The maintainer's single-ability AB answers said "Known: No (127 lessons required)" for PAEAN, which he composes, and
"Known: No (4110 lessons required)" for ENDBRINGER, while his SKILLS shows Sagas at 100% Transcendent (`AB SAGAS`
lists every ability of the skill, so it proves nothing either)
(`kb/raw/live/2026-12-16_ab_paean_sunset_sagas.txt`:6, :67; `kb/raw/live/2026-12-16_ab_finale_fitness_endbringer.txt`:45).
Decide what a character has from SKILLS (or GMCP Char.Skills) and its percent, never from that field or `AB <skill>`. The
short AB text also leaves out lines the ABADMIN record has (PAEAN's "When refrained" and "Finale"): a line missing
from AB is no evidence that the ability lacks it.

### A resource counter that defaults to FULL is not evidence
`ldm.initDeck` seeds every card it has never seen at its **max**, so a deck that has never
been `LDECK LIST`ed reports full charges for everything. The Mnemosyne card layer read
"Xylthus: 3" and drew into a wall, echoing "3 charge(s) left" on a card the game refused in
the same breath. It stayed hidden because the feed that would have corrected the count was
itself broken: `ldm.matchFullName` (`legend_deck/003_Legend_Deck_Functions.lua:579`) took
`fullName:match("^(%S+)")`, so `"Xylthus, the Outcast"` yielded the token `"Xylthus,"` —
with the comma — which matches no key, so `ldm.deck[card].charges` was never updated from
the game at all. Cards whose key is the first bare word (Maran, Matic, Covenant) worked,
which is exactly why nobody noticed.

**Rule:** treat the game's refusal line as ground truth and an optimistic local counter as a
hint. A counter whose unknown state is "full" must never be the sole gate on a spend — wire
the refusal line first and let it zero the counter (`ataxiaBasher_mnemLdeckRejected`,
`basher/010_Mnemosyne_Legend_Deck.lua:379`, off trigger
`legenddeck_cards/008_LDeck_No_Charges.lua`). Corollary: a key-resolution helper that
silently returns nil turns every downstream guard into a no-op, so unit-test it against the
punctuated names, not the easy ones.

### Stamp on the confirmation line — and a lapse is not a confirmation
v4.7.165 recorded the affliction a card plants at *build* time, in the same queued line as
the battlerage that cashes it in. When the draw failed the stamp was a lie and Etch spent 25
rage on a phantom stun — twice in one 90-second log, while the rotation was rage-starved.
The affliction is now recorded in `ataxiaBasher_mnemLdeckConfirm` (`basher/010:317`), fed by
the game's own draw lines, so the exploiting battlerage fires on the *following* round
against a denizen that really carries it.

v4.7.166 then re-opened the same hole from the other end: the pending-window lapse path
called Confirm, so an *unacknowledged* draw stamped the affliction anyway. A lapse means "we
do not know", which is not "it landed" — `ataxiaBasher_mnemLdeckLapse` (`basher/010:335`)
holds the card's interval and releases the replay, and stamps nothing.

**A warning beside a send-time stamp is not the fix (v4.7.595).** A boon claim was recorded, armed and reported when the command went out. v4.7.278 knew that a
refusal leaves a boon that we do not hold, and only warned, because the confirmation line was second-hand. The line then came 45 times in one day and nobody went
back, until a refused claim made "2 echoes" of one boon. When a guard says "until this line is confirmed", the first capture of the line is the task. The same
look at the live data showed the other half: an `(ECHO)` option was never matched by its plain name, 938 offers with 0 claims. A count of zero in a place that
must have some is a fault, and one query finds it.

**Rule:** never let an optimistic state stamp authorise a resource spend in the same round.
Confirmation, lapse and rejection are three different facts about the world and need three
different functions; sharing one is how the fix re-introduces the bug.

### Every owned timer-free rotation needs a fire line AND a refusal line
Runewarden Etch was the one ability in `RW_BR` (`basher/002_Class_Bashing.lua:3635`) with no
fire-line trigger, so its in-flight pick had nothing to release it: after the queued etch
actually fired, the next two rebuilds re-queued the *same* etch and the server rejected both
("You must wait a short time before you can use a battlerage ability again.") — two wasted
cycles back to back. `375_Runewarden_Etch_Landed.lua` captures the fire text and calls
`ataxiaBasher_rwConfirm("etch")`; the mirror is `329_Battlerage_Global_Cooldown.lua`, which
now clears the in-flight hold on **every** owned rotation, because a *rejected* battlerage
did not land and replaying the held pick is exactly wrong.

Better still, the game names the ability coming off cooldown outright — `You can use Collide
again.` and `Your Collide ability could be used again but you lack the necessary Rage.` (the
same event seen through an empty rage bar). Every owned rotation instead *guessed*, with a
send-side epoch stamp plus a hardcoded `cd`, which is wrong in both directions: too slow when
a boon or gear shortens the real cooldown, too fast when a stamped pick never executed. Those
lines are now consumed class-agnostically in `basher/011_Battlerage_Ready_Lines.lua`
(trigger `328`), verb captured from the line, unknown verbs ignored.

**Rule:** an ability holding an in-flight replay needs both a fire line to confirm it and a
refusal line to cancel it. With neither it burns cycles invisibly. Where the server emits a
ready or refusal line, prefer it to any client-side timer.

### Refusal lines are state data, not noise
Three were unhandled or handled destructively in a single log. `You cannot do that because
both of your arms must be whole and unbound.` (`344_Broken_Arms.lua`) fired an *unthrottled*
`diag` — and nothing in the package parses our own DIAGNOSE output, so the only effect was
six lines of console spam at the worst possible moment, three times in 0.8s. What the line is
actually worth is an authoritative "the queued round did not execute", so it now rolls back
every owned rotation's in-flight replay. `Both of your legs must be free and unhindered to do
that.` had no handler at all (`345_Broken_Legs_Block.lua`), and its expensive victim is not a
lost swing but **`leap`**: the swarm escape ladder moves with `stand;leap <dir>`, so a silent
refusal stalled the low-HP escape until the move timeout expired — the handler now rolls the
replay back *and* calls `M._disarmMove()` so the explorer re-decides on the next tick. `You
must be wielding both a sword and a shield to execute such an assault.` was the worst of the
three, because nothing re-wielded and so every subsequent round was refused forever; it is the
one where the rollback alone is not enough, and `377_Sword_And_Shield_Lost.lua` sends the
repair (`wield left <sword>;wield right shield;grip`, 5s debounce; the hands are named because a runeblade's configuration works only in the left hand).

**Rule:** for each refusal line, ask two questions — what state does it prove, and who else
was waiting on that command? The answer is usually a rollback plus a wake-up for some other
machine, never a diagnostic dump.

### A convenience-widening match needs an explicit deny list from day one
`ataxiaBasher.ownDenizens` matches by case-insensitive substring, which is precisely what
lets the single keyword `falcon` cover "a razor-beaked falcon" and every variant. The same
widening silently shielded **"a slope-backed hyena"** — a real, killable denizen — behind the
`hyena` keyword seeded for the Infernal pet, and `ataxiaBasher_purgeOwnFromTargets` deleted
it from the learned target list across every area. `ataxiaBasher.notOwnDenizens` is the
escape hatch, checked **first** and winning over the pet keywords
(`basher/001_Bashing_Functions.lua:847`). Note how it was seeded: by **backfill**
(`002_Check_For_Any_Missing_Variables.lua:240`), not a fresh-install default, because
existing saves already carried the bare keyword and a default would have fixed nobody who
actually hit the bug. Narrowing the seed to `daemonic hyena` was rejected for the same
reason — it helps only new installs, and does nothing for the next collision.

**Rule:** any convenience-widening match — substring, prefix, fuzzy, first-word — ships with
an explicit deny list and a user command to extend it. The widening that serves the 95% is
exactly what makes the 5% fail invisibly. And when the bad state is already persisted in
users' saves, fix it with a backfill; a changed default reaches only new installs.

### An optimistic flag needs a third input: "this can never happen"
The Mnemosyne recovery hover keeps `S.flying` optimistically true until a flight line
confirms — a deliberate guard, because stupidity can eat a queued `fly`. Then a denizen
dragged us out of the air ("A tentacle shoots up from the ground, wraps itself around you,
and drags you back to earth.") and the confirmation never arrived, so the hover re-sent `fly`
every tick while the tentacle yanked us straight back down, holding us attack-**gated** at
crash HP with the swarm still on us until `RECOVER_MAX` expired — strictly worse than never
having flown. `S.onDraggedDown` (`mnemosyne/009_Swarm_Tactics.lua:2779`, trigger
`mnemosyne/050_Dragged_From_Sky.lua`) latches `S.grounded`, which `S._canFly` (`009:1688`)
honours alongside `mnemDeluge`, so both the escape ladder's outdoor branch and the fly-kite
fall through to the grounded route.

**Rule:** a flag cleared only by its confirmation line has two inputs (confirm, time-out) and
needs three — the line that says the thing can *never* happen. Scope that third input to the
right lifetime: `grounded` is per-ripple (`S.onRipple` clears it, `009:2895`) because the
denizen that dragged us lives on this ripple, and the next ripple is a different room set.
(v4.7.854: a ripple was still too wide. The denizen that dragged us was dead 10 s later, and the latch took the
only rest of a fight 88 s after it. Lay a "never again" on whom it is about, and end it with him: `S._dragClear`.)

### Prefer the game's own fire text to an affliction-name lookup
`Your <limb> breaks with a loud crack.` had no handler anywhere — ~25 of them in 90 seconds
of one live log. `ataxia_brokenLimbFound` (`self_limb_tracking/002_Track_The_Damage.lua:353`)
only branches on the `damaged*`/`mangled*` affliction families, so a level-1 break never reset
the accumulator: damage kept climbing past the real break, `ataxia_selfHitsToBreak` pinned at
0, the threshold latched `critical` forever, and every one-shot reaction latch stayed set.
Trigger `038_Limb_Broken_L1.lua` uses the game's own words, which name the limb **and** the
side, and needs no GMCP key, no SSC affliction name and no telemetry.

**Rule:** when the game names the thing directly, capture its fire text rather than inferring
the state from an affliction-name lookup. It sidesteps the whole `crippled*` vs `broken*` vs
`damaged*` naming question instead of picking a side in it.

---

### A flag set by a REFUSAL line needs a failsafe (v4.7.219)

`ataxia.afflictions.stun` gated the whole basher. Two of its three setter patterns were
mob-specific, so the real setter was the refusal line ("You are too stunned...") -- which fires
for ANY stun source, because it only appears when we tried to act. Exactly ONE line cleared it,
with no timeout. Miss that line (different wording, split line, lost packet) and the basher was
blocked until the next stun happened to print it. That is a STALL, and from the keyboard it is
indistinguishable from lag.

**Rule:** when a client-side gate is set by a line whose sources you cannot enumerate, and
cleared by exactly one line, give it a self-expiring timer sized to the game mechanic. Worst
case becomes N seconds instead of forever. Have the failsafe do the same follow-up work the
real clear does -- if the line never came, nothing else is going to.

**Corollary: a throttle armed before a blocking state outlives it.** `ataxiaBasher_atk` (the
0.3s re-queue window) was armed by the last dispatch before the stun latched, and its clearing
timer ran through the stun while nothing consumed it -- so the first dispatch after the stun
could serve out a window armed for an unrelated reason. Clear throttles when LEAVING a blocking
state, and kill their timers too, or a stale timer fires later and clobbers a fresh one.

### The health in a packet is the health AFTER its blow (v4.7.809)

"From 10% to 19% DEVOUR killed 8 of 16" kept a finishing bite off targets that it kills 18 times in 19. The game sends GMCP above the text of the same
packet, so the last health row before the line of a bite is what the bite LEFT. The same mistake made 5,890 of lava "54% of the pool": the prompt
showed the health left, not the maximum. Take the value from the packet BEFORE, and check it on one case where the target died.
(`docs/reviews/rca-recount-2026-12-22.md` has the other six numbers of that recount.)

### A count by a number that two things share (v4.7.808)

"Two picks at ripple 1: 185 of 206 screens" stood in the code, in `kb/` and in a live check for two weeks. `wades.db` writes the screen at the start of a wade
and the screen after ripple 1 under the same ripple, so a count by ripple added one claim of each. The wade journals keep them apart: 17 of 17 screens after ripple
1 had one claim. Nobody asked how the count was made, because it looked like measured evidence.

**The rule:** before a count becomes a rule, take one case and see its rows with your own eyes. A share near 100% for "two of them" is the picture of a merged key.
Name the key of the count beside the number.

### A belief that switches something OFF asks the game again (v4.7.808)

On 2026-12-20 a boon was claimed and we sketched the hugalaz rune on a blade that had it. The game's answer was not one we know, two tries went
unanswered, and `rwHugalaz.off` kept BISECT away for two whole wades: nothing could end the belief but the one line that never came. On our side
a wrong "it works" costs one refused attack; a wrong "it does not work" costs the attack for good.

- **A state that stops an attack, a cure or an escape has an end by time**, after which ONE try asks the game: refused, it is off again with no
  second echo; it ran, the belief goes.
- **Do not prepare for a refusal that did not come.** The claim of the boon started the sketch; the first bisect would have told us.
- **A measurement needs the moment at which the game applies the change.** The same review of the logs found every stat boon measured as "+0":
  the sample was taken within 2 s of the claim, and the game raises the maxima at the next GO!. A row of zeros is a finding, not a result.

### Changing a config DEFAULT needs a one-shot migration (v4.7.218)

(Curing PRIORITIES need none since the curing sync of 2026-12-16 (`ataxia/010`): a changed table reaches every set of its
table at the next login, by a three-way merge that keeps the player's own values. `.claude/projects/curing/README.md`, "The curing sync".)

`_cfg()` WRITES its defaults into the saved settings table, and `ataxia` is serialized
wholesale -- so the old default is already stored literally in every config and changing the
`or 40` to `or 35` changes nothing at all. **The same holds for a new ROW of a default list** (`ldeckRules`): since 2026-12-18
a saved list takes the place of the default list at load (`persistence/README.md`), so a new row needs its own migration.

Migrate behind a **persisted one-shot marker**:

```lua
if not s.panicAt35 then
  s.panicAt35 = true
  if s.panicAt == 40 then s.panicAt = 35 end
end
```

An UNCONDITIONAL rewrite is wrong whenever the key is user-settable (`mnem swarm panic <n>`):
`_cfg()` runs on every tick, so the old value becomes permanently untypeable -- dragged back
seconds after the user sets it. (The `recoverAt == 75` precedent had no marker only because
that default was short-lived and never typeable.)

**Run it where the value is READ, never at script load (2026-12-07).** A script's top level runs at
the start of Mudlet, BEFORE `sysLoadEvent` merges the save (`001_Save_Load_Settings.lua`, deepMerge
`dst[k] = v`). A migration there spends its marker on the install default, and then the merge brings
the saved old value back, with the marker spent. The vulture talon's 180 -> 300 did that on the branch
(the maintainer's profile still held 180); it now runs in `ataxia_vultureTalonReady`, the one reader.
A test loads the script FIRST, then merges the save, then reads (`test_card_faults_2026_12_07.lua`).

### Read the API schema; do not infer field names from prose (v4.7.220)

Told that "race and class are now optional arguments for the boons_offered endpoint", the
natural guess is that they join `BoonInfo` alongside `name`/`rarity`. They do not -- they are
**top-level on `BoonsOfferedRequest`**, next to `token` and `offered`. `curl`
`http://104.128.56.238:8000/openapi.json` settles it in one call; guessing produces a request
that posts happily and drops the fields.

**And when you send data for someone else to query, decide normalisation deliberately.**
Normalise where a known distortion would fragment the results ("Earth Lord"/"Earth Lady" are
one class and would halve every per-class count). Do NOT normalise against a vocabulary you
cannot verify -- that corrupts data more quietly than leaving it raw. OMIT missing values
rather than sending `"unknown"`, which becomes its own cohort in the queries.

### A direct order beside the queue waits until the queue has run (v4.7.858)

A rescue that goes with a plain `send`, beside the queue, is not free to act at the first `bal=1`. GMCP says it some ms before the game runs what waits in its queue, and that command takes the balance again (OURS, 2026-12-22 16:42:45: `bal=1` at .467, the queue at .470, `eq=0` at .566). The order is then refused and kept, or goes a second time.

- Ask `ataxiaBasher_queueRested()` (basher/024): both balances up and the body free for 0.5 s. The end of a web counts as the return of the balance: the free queue runs in that moment too.
- While rounds go, let the round carry the order. The direct copy is for the holds.
- A wait that only a game line can end needs a timer: in a quiet hold the next line is the next blow.
- Refused, eaten by stupidity and landed are three facts. "No answer" to a direct order leaves no interval behind: a second web refused one Morimbuul draw in the first cut, and the card was shut for 300 s with its charge still there. The fix of that one site left the same fault in the round's own draw, which a `cq all` deletes: grep every place that ends the record.
- Record: `docs/reviews/rca-rescues-now-2026-12-24.md`.

### Anything queued that is NOT an attack must hold the dispatcher (v4.7.232 / v4.7.235)

Every attack sends `queue addclearfull`, which clears the **full** server queue. So any
multi-command setup we queue -- an escape move, tree + shield, an instrument swap -- races the
attack dispatcher and loses. This has now caused two deaths and one silently-broken feature:

* the Bard compose (`remove lyre;wield lyre;compose`) had the lyre pulled back out by the next
  attack re-wielding the shield, and the echo still claimed success;
* `_beginEscape`'s indoor pull queued `stand;<jump> <dir>` with no hold, and a Seasone log shows
  **three complete attack rounds** between the disengage and `pull move lost`.

The fix is always the same shape: one queued line for ordering, plus a bounded hold on
`ataxiaBasher_attack` (gate it THERE, not only in `tryAttack` -- several triggers call
`attack()` directly). **When a queued action "mysteriously" does not happen, check this first.**
When the guarded entry must survive PvP offences too, gate the send wrapper (`misc_scripts/031`),
the one place every line passes: v4.7.524's prone shield (a `freestand` shield + `queue prepend
eqbal stand`) was deleted by the next press of any class, and `ataxia_proneShieldFilter` now drops
rounds that clear those queues until the shield forms or 9 s pass (`queue addclear freestand|eqbal`
clears them as surely as `addclearfull`).
The basher's own DIAGNOSE had the same fault (2026-12-04): a 3 s re-send timer and no hold, so the next
round deleted it while it waited for equilibrium, no answer came, the hidden count never fell, and it was
picked 294 times in one day. A re-send timer is not a hold: `ataxiaBasher_diagnoseWaiting` (basher/001) holds
the round until the answer (.claude/projects/basher/README.md, "The bashing DIAGNOSE").

### "Nothing followed" is not "we are ready" (v4.7.242)

A decision that reads one fact and acts on a different one. `_beginReenter` went back into the
boss room because the follower trickle had stopped -- at 28% HP, still locked. Zero followers
means the retreat *worked*, which it took as permission to undo it.

Before acting on a signal, ask what it actually measures. If the action needs a readiness
condition, gate on the readiness condition -- and prefer REUSING an existing gate (the recovery
hover's `recoverAt`% + affliction-free) over inventing a second opinion that will drift.

### A retry window must outlast the action it guards (v4.7.234)

The tumble-retry shipped with a 2s window against an action that takes **4.0s** -- it would have
re-sent a tumble that was working. Time the action from a log before choosing the number; a
safety net with a shorter fuse than the thing it protects is a second bug. And prefer the game's
own completion line to inferring completion from state.

### A fixed delay is a guess about a fast PC: wait for the client's event, and test in the real client (v4.7.582)
(The updater of this entry was removed in v4.7.729: the repo is private and the maintainer imports the local build. The lesson stands for any install, save or load.)
`sysupdate` judged its install 6 seconds after the uninstall. The mock of Mudlet has no such duration, so each test passed. In a real Mudlet the event came, in a good run, 0.3 s
before the judgement, and 3 of 4 runs printed "did NOT complete" after a good update. `mudlet_install_test` (deleted 2026-12-18, in git history) started a real, separate Mudlet; copy its way for
whatever depends on the order or the duration of Mudlet's own work: an install, a profile save, a load.

### Read the answer of a client call: a dropped return value is a silent failure (v4.7.639)
`sysupdate` called `installPackage` from a string timer and dropped its answer. Mudlet gives a script's install failure only as `nil, reason` (no console
line), and refuses an install while a profile save has not ended. On the maintainer's 10 MB profile the update uninstalled the package, installed nothing and named
no reason (2026-12-08); which refusal it was is not known, because the answer was gone. The real-client test passed, because its small profile saves at once.
Keep each answer of `installPackage`, `uninstallPackage` and `saveProfile`, retry a refusal that names a "profile save" (a few tries: each one can hold the
screen for 1 s), and show any other reason to the player.

### When a corpus exists, audit against it (v4.7.240)

Five consecutive releases each fixed a boon-parsing gap found when an offer screen happened to
show an unanticipated shape. Running the REAL parser over all 294 boons in the community
catalogue found everything remaining **in one pass**: one under-read grant, three missing
affliction names. Do not wait for the next live example when the whole corpus is fetchable.

### Test the RELATIONSHIP between two pattern sets, not just each one (v4.7.228)

The gear crit-DoT bug lived in the gap between the summariser and the scorer: the audit table
showed the effect, so it looked handled, while the ranker read it as worthless -- and
`gearaudit scrap` destroyed what ranked low (since 2026-12-21 only `gearaudit scrap go` does, and it never takes a piece with an effect that the scorer cannot read). Neither pattern set was individually wrong.
The invariant *"any effect the summariser labels must also produce a non-zero score"* catches
the whole class; per-pattern tests cannot.

### Assert what should be ABSENT, not only what should be present

Three times this project has had a test pass on half an answer: a boon reported as a grant while
its cost was silently dropped; a partly-blocked boon reported as "free"; an attack gate with no
coverage at all because the test only checked the flag. **Break the code back after writing a
test** -- if nothing fails, the test is decoration.

## A long action needs a LOCK, not just a retry (v4.7.243)

A tumble takes ~4 seconds and any other movement inside that window cancels it. Five separate
code paths in one module could send one, and the prompt-driven `S.onVitals` did so routinely --
each path individually correct, the combination lethal. When an action spans time and a second
action of the same KIND aborts it, a retry window is not enough: serialise it. Read the state
that already exists (`ataxiaTemp.tumbleDir` was already armed and released by real triggers)
rather than inventing a second lifecycle to keep in sync.

And decide explicitly what is NOT covered: `_maybeTincture` sits outside the lock because
healing is not movement, and mid-tumble at crash HP is when it is worth most.

## A "protect this queued command" flag is not a "we are leaving" flag (v4.7.243)

Three ad-hoc holds existed (`swarmHold` 8s, `bardComposeHold` 3s, `phialHold` 4s), each armed
where someone remembered to and each meaning "do not wipe my one queued line". Two escape paths
armed nothing at all. The general answer is ONE flag with a real lifecycle: armed at the choke
point every instance passes through, cleared by the EVIDENCE the situation ended (the room
number changing), plus a hard cap so it can never wedge.

Watch the arming point, though: escape mode arms at `_onPullSent`, not `_beginPull`, because a
pull's escape RIDES the next attack. Gating attacks at arm time would have starved the very
swing carrying the step-out -- a correct-looking guard that disables the feature it protects.

## A retry must re-send the ACTUAL command, not the generic one (v4.7.243)

The ice-slip recovery re-sent movement via `_exploreMove`, which emits a bare `stand;<dir>`
walk. For a sweep step that is right; for a tactical retreat it silently discarded the
`leap`/`backflip` the move was -- and a walk into our own icewall fails without saying so. The
recovery path must go back to whoever OWNS the action, not re-derive it from the direction.

Budgets need the same treatment: `MAX_ICE_SLIPS = 15` is fine for an idle sweep and is thirteen
seconds of standing still under fire. The same constant serving both contexts is a bug.

## An alarm evaluated inside the thing it guards cannot fire (v4.7.243)

`ataxiaBasher_isDamageRateExtreme` lived inside `ataxiaBasher_attack`, below the holds -- so it
went quiet precisely when an escape was in flight, which is when "is this killing us faster than
we can leave?" matters. Emergency checks belong on an unconditional feed (`gmcp.Char.Vitals`
runs every prompt and reads no holds).

Two more general points from the same rewrite. **A metric computed from a NET figure is not
measuring what its name says**: net HP delta made healing subtract from incoming damage, so the
harder we cured the safer we looked. **An absolute threshold does not survive a changing pool**:
`maxhp * 0.6` in 5s was reachable at 5,000 HP and unreachable at 18,700. Prefer a projection
(time-to-death) whose units mean the same thing at every scale.

## When a source can lie, check the invariant it cannot violate (v4.7.249-251)

Dementia feeds the Mnemosyne map a fake room name, a fake room NUMBER, fake NPCs and fake
exits, all through the same gmcp channel as the truth. There is no field to test for "is this
real". But every ripple is a 4x4, so an exit that would make the layout 5 wide is provably not
an exit of this ripple; and our own movement is something the game cannot fake, so position
dead-reckoned from the directions WE sent is a key nothing can forge.

Three things made it work rather than merely sound clever:
1. **Reject only what is PROVABLE.** Unplaced room, unknown room, non-planar direction, box
   still smaller than the grid -- all pass. A check that rejects on ignorance makes a
   half-mapped ripple refuse its own real exits, which is worse than the bug.
2. **Apply it where the lie ENTERS the model.** Bounding `relayout`'s BFS keeps the fake link
   out of the coordinates entirely; filtering only the navigation choice would have left the
   map corrupt but the sweep polite.
3. **Swap the KEY, do not build a parallel model.** Everything downstream already treated the
   room key as opaque, so dead reckoning cost one function instead of a second navigation layer.

Corollary: the 4x4 was hardcoded in the RENDERER and nowhere else. **A constant that describes
the DOMAIN belongs where decisions are made, not only where pixels are drawn.**

## "Is this the event I am waiting for?" needs a token, not a predicate (v4.7.251)

Two successive releases got the arrival test wrong the same way. "The room number changed" is
useless when the number is re-invented; "any room event while a move is in flight" is useless
when several events land inside one move's window. Both are predicates over current state, and
both fire every time.

The fix is a token that gets SPENT: armed when the move is sent, consumed by the first event
after it. Still armed = not yet credited = this is the one.

Watch for the second-order damage too. Ending the move early was visible (a move loop); the
same events silently advancing the dead reckoning left the map confidently wrong, which is
worse than blank. **When a bug makes something fire N times, check what else that path
increments.**

## A falsy guard carries a REASON -- do not let the fall-through flatten it (v4.7.252)

```lua
local dir = (not S.moveLocked()) and (spent < budget) and mnemRollHide and S._panicDir()
if dir then ... end
-- fall through: "nowhere to go -- hand back and fight"
```

Four conditions collapse into one falsy value and the else-branch gives them all one meaning.
But "a tumble is already in flight" means WAIT while "no route" means GIVE UP -- opposite
actions. The recovery was abandoned and the basher released mid-escape.

When several conditions are `and`-ed into one value and the else-branch does something
irreversible, check whether every one of them really implies that branch. If any means "not
yet" rather than "never", it needs its own early return.

## A burst is not a rate, and an unreadable alarm is not an alarm (v4.7.253)

A damage watchdog divided its window total by the span between oldest and newest sample,
clamped to a MINIMUM of 1s so a young fight would not read low. Blows landing together were
then reported at several times the sustained rate, and the alarm fired at 83% health on every
prompt. **When converting a sum to a rate, the divisor must be a real measurement window, not
the incidental spacing of the samples** -- clamp it UP, which damps a burst while leaving
genuinely sustained damage untouched.

Its echo sat above the action's cooldown, so it printed whenever the condition held rather than
when we acted -- dozens of identical lines burying everything else in the log. **Put the
notification behind the same gate as the action it announces.**

## An affliction whose cost is a DRAIN should not gate WAITING (v4.7.252)

`_afflicted()` gates the Mnemosyne recovery: do not go back in until healed and clean. It
treated manaleech like any other affliction, so a hover with manaleech up could never pass and
always ran to its 60s cap -- while manaleech drained the whole time.

The direction of the cost is the test: blindness or a broken limb is a state that WAITING
fixes; a leech is a state that waiting PAYS FOR. Only the first belongs in a gate whose action
is "stand still longer".

## Assuming a setup command worked is how you corrupt user data (v4.7.247)

`curingset new X` -> `curingset switch X` -> 55 `curing priority` writes, on timers, with no
check between them. At the account's set cap the first two fail and the writes land in whatever
set was already active -- the user's real PvP priorities -- and the installer reported success.

1. **Verify the precondition before the irreversible part**, and re-read to confirm a `create`
   actually took.
2. **Unknown is a third answer.** "Could not read the list" must not collapse into "does not
   exist" (-> create) or "exists" (-> write).
3. **Success flags must mean what they say.** `installed = true` meant "we ran the installer",
   not "the profile exists", so the status screen lied for as long as it was wrong.

Corollary: a command sent with `send(cmd, false)` is invisible, so its rejection is invisible
too. If you silence a command, you owe the user an explicit report of what happened.

## A guard that evaporates on missing config fails in the wrong direction (v4.7.255)

```lua
local esc = s and s.swarm and tonumber(s.swarm.escapeAt)
if esc and hp and hp <= esc then return "too hurt" end   -- no esc -> NO GUARD
```

The "do not chase a fleeing boss at low HP" check silently disappeared when the config lacked
the key, so on a fresh profile it would chase at crash HP. Defaulting the threshold (`or 35`)
rather than conditioning on its existence keeps the guard present always.

When a guard reads a tunable, ask what happens when the tunable is absent. If the answer is
"the guard does not run", default the value instead of guarding on it.

## Mark the EDGE, not the node, when the node id may be unknown (v4.7.256)

A room was recorded as lethal by its room id. Useless from the room next door: the exit table
carries a destination id only for neighbours the server already knows, so for an unvisited
neighbour there is nothing to compare against and the guard silently passed. What we DO know at
the moment of harm is which room we came from and which direction we walked -- an edge
`(fromRoom, dir)` needs no id from anyone.

Two corollaries that cost a death between them:
- **Fix every consumer, not the one you were looking at.** The first pass filtered the
  unexplored-exit chooser; the PATHFINDER, the escape ladder and the panic tumble all still
  routed in. Grep for every place that picks a destination.
  The same fault came back for walls (v4.7.605): `explore.failed` was read by the room's own pick
  only, and `MAP.pathKnown` rebuilt the refused exit from a neighbour's opposite exit, so the
  explorer sent one wall without end. A comment said the mark "self-corrects"; no code read it.
  A claim that a loop ends needs a test that runs the loop twice. And route around only what the
  SERVER refused: the first fix also blocked routes on move-timeout marks, which can stand on a
  real exit; the deep review showed one timeout on a walked edge cutting off part of the grid.
  The root was the inference itself (v4.7.606): a neighbour's report may say where a door leads, but
  only the room's own exit list says which doors exist. And a loop guard that stops and asks the
  player to move by hand is not a fix: read the room again (`ql`) and leave by a real door.
- **A "first step only" check is enough for a re-decided walk.** Each arrival re-plans, so
  refusing to ENTER a hazard is equivalent to refusing to traverse it, and far cheaper than
  filtering whole paths.

Guard the recording too: `explore.fromRoom` is current only after a sweep step. After a tumble
or a chase it is stale, and an edge recorded out of a non-adjacent room refuses a good exit
forever.

## pairs-order roulette hides bugs from your tests (v4.7.254, again v4.7.256)

Two "return the first acceptable X" scans iterated `pairs`. Deliberate breaks of the guards
inside them left the suite GREEN, because which candidate came out first was chance and the
tests happened to get the answer they wanted. Sorting fixed the tests *and* the behaviour: an
unordered choice means the same room picks a different door on different runs, unreproducible
exactly when the log most needs to be readable.

**If a function returns "the first acceptable X" out of an unordered container, sort it.** And
when writing the test, make the WRONG candidate sort first -- otherwise the assertion passes
whether or not the guard exists.

## A counter that only goes UP is a latch with extra steps (v4.7.257)

`ataxia.afflictions.unknown` counts hidden afflictions; nothing decremented it (until 2026-12-16: the cure's gmcp
Remove and the DIAGNOSE answer lower it now, `ataxia/022_Hidden_Afflictions.lua`), and a recovery
gate reads `> 0` as "we are afflicted". Under a boon that reveals hidden afflictions every
increment is a phantom, ~20 banked, and the gate was wedged shut for the rest of the run.

- **Read the game's own signal before you call a count one-way** (2026-12-16). "SSC cures it silently" was
  written into the basher doc and a comment, and was false: the game sends a Remove for each hidden cure (798 in
  6 raw wade records), with no Add before it. A grep of the raw record for `-aff <name>` of names never added
  would have shown it; the count showed 24 for 4 real.
- **Refuse bad input at the SOURCE, not at each reader.** Filtering it in the recovery gate, the
  prompt and the diagnose trigger separately would have been three chances to miss one.
- **When a flag can be set LATE** (claimed mid-run, re-latched after a reload), stopping new bad
  data is not enough -- clear what already accumulated, in the flag-setting path too.

## Two test-hygiene faults worth naming (v4.7.257)

**An errored test never reaches its own cleanup.** A deliberate break hit an unmocked API,
threw, skipped `restore()`, and leaked an overridden `send` into every later file: 15 unrelated
failures from one real one. Stub the APIs the path under test touches, and restore defensively
at the START of each test as well as the end.

**Assert on the observable the function actually produces.** `gotUnknownAff` does not increment
its counter -- it ARMS a line trigger that increments later, so asserting on the counter passed
whether or not the guard existed (nil in both worlds at that moment). Count the ARM instead. If
a test cannot distinguish the two worlds, it is not testing the change.

## An offence's one-shot counts when it RAN: use `ataxiaRoundMark` (v4.7.810)

FLAMEFIST, the Shaman's doll, BATTLEFURY OVERWHELM, the rune priority and ENGAGE were marked as done when the round was built or sent. A second
press before the balance is back replaces the waiting round, so the ability was marked and never went out (a quad without its FLAMEFIST, a BRAIN
without its OVERWHELM). `ataxiaRoundMark` (`ataxia/ataxia/015_Round_Marks.lua`) is the one place that knows whether a command of a round ran:
the run line, a raw chain, or our balance going down when the game shows no run lines. A sender calls `before()`, sends, and hands `sent()` its
commands with what each one changes. Off balance the game HOLDS about five of the raw commands behind the first one and drops the others. "X was added to
your ... queue." is the proof: `queue addclear` leaves a held command (it counts then), `addclearfull` deletes it (it waits for its run line). Two
fixes in a row guessed this ("refused", then "always held"), and each reader found the case that broke it. Do not set a "done" flag in a builder. The Shaman's jinx and swiftcurse and the Serpent's DISPEL, opener and
impulses followed in v4.7.811. Known site that still does: `dwc/003` `runeGroupLock.state.firstAttack` (its dispatch has no caller today).

## "Once per N kills" is a guess until a second press was refused (v4.7.815)

The bloodshield was coded as one charge for five kills, because the "grows hot" line did not come again after a raise. A missing line is not a refusal. In 728 kills we raised it 3 times; seven presses between fights
(5 minutes) showed that it rises each time. Before you code a cooldown or a charge that no text states, press it twice in the live game, and file what the second press says.
A refusal also has a line of its own, and it was in `kb/raw` all the time with no trigger (`You have not shed enough blood to activate your cloak's power.`): grep `kb/raw` for the
ability's nouns before you write "not captured". The first version of this change wrote it in three documents.

## A new hold on an attack does not reach what is already queued or kept (2026-12-24)

A rule "do not do X while Y" that is asked when a round is built says nothing about the round that was built before Y began. The game runs that one: OURS, 2026-12-21, a round
was queued at 10:07:23.397, Ironbeard walked in at .496, our next round went out at 10:07:24.359, and the old one ran at .365. The first cut of "no attack on the whole room while he is our guest"
had a test that put him in the room first and then built a round, so it was green. For each new hold, look at four places:

- the server's queue: build the round again when Y begins (`ataxiaBasher_requeueNow`), after the state is set, and give back what the deleted round had stamped as done
  when it was picked (`ataxiaBasher_guestCame`: a storm that never ran counted as this room's storm);
- a hit that is kept for later (`ataxiaBasher_refreshHit`, `ataxiaTemp.mnemLastHit`), which can run in another room than the one whose state you read;
- a rider that is replayed until its line comes (BELCH, DEEPFREEZE, Death Stare): the question stands before the replay;
- a chain that holds the dispatcher (`ataxiaTemp.swarmHold`): it cannot be built again, so say what it can still do.

And search by the EFFECT, in a list that is complete, not by the callers of an older rule. We send 29 attacks that hit the whole room. The first cut asked in the 7 places that the older rule (Haemophiliac) and
the incident named; two reviews named 5 more, a grep by hand 9 more, and the last 8 came only from the texts of the boon census (`boon-use.json`). The test reads that census now, so the next one fails there
(`test_guest_hold_2026_12_24.lua`).

## `queue addclearfull` decides between a HOLD and a REPLAY (v4.7.267)

Every assembled round sends `queue addclearfull ...`, which **wipes the entire server-side queue**.
So the two obvious ways to stop a command being sent twice are not equivalent:

* a **HOLD** ("do not emit this again for N seconds") lets the next rebuild DELETE the queued command
  while the hold prevents re-adding it -- the ability announces and never fires;
* a **REPLAY** (re-emit the same command **byte-for-byte** until a fire line releases it) survives the
  rebuild loop, which is why every owned battlerage rotation is built that way.

In the basher use `pieceDue(key, at, hold, channel, window)` (`basher/002`, v4.7.809) for a one-shot piece with a lockout: it replays the piece until its
balance fell, a confirm line came or 4 s are over, and only then the lockout holds it. Eleven pieces were stamped when the round was BUILT; a Psion's
ENACT WRATH that the next rebuild deleted was not tried again for 2 minutes.
**A balance that fell is proof only for the round that carried the piece.** The first build of `pieceDue` credited the balance of a RESTORE to a
wrath that the RESTORE round had deleted. So a round without class pieces calls `ataxiaBasher_piecesNoteSent` (every send that goes through
`ataxiaBasher_diagnoseNoteSent` does), and after each build `ataxiaBasher_piecesNoteBuilt` treats every piece that did not ride it as left out.
The first repair told the pieces caller by caller, and the second reader found four callers without the call: one rule at the one place that
knows the round, not a call in each branch.
**And not for the equilibrium that an order beside the round took (v4.7.859).** SATIATION or a DIAGNOSE can run first, and the equilibrium that falls was read as
"the piece ran": a Monk's kai was left out for 6 s, a Psion's ENACT WRATH for 2 minutes. The game's line of such an order says who took it: call `ataxiaBasher_eqTaken` there.
**Count what must have happened, do not bound it with a clock.** The first build said "the piece was seen waiting less than 0.9 s before the line". The review broke it three
ways: GMCP tells the fall BEFORE the line, a DIAGNOSE of our own holds the rounds for up to 4 s, and the cheapest piece can cost less than 0.9 s. A piece that ran spent the
equilibrium, so it came back once more than the piece had to wait for. One number is left, 0.3 s, for a return that GMCP did not show (122 of 1,378), and one case the count
does not see (the comment at `pieceDue`). And the tests of the first build had the order of the messages wrong, which one look into a raw record shows.

Byte-stability is part of the contract: a command that differs between rebuilds is a new queue entry,
not a replay. And **an INSTANT ability in a re-queued round executes on every re-queue** -- there is no
balance for it to wait on -- so for those, only the game's own refusal line can stop a respam. A
send-time flag cannot: `shin augment` was observed refused **five times in 0.45s** behind one.

**READ THAT NARROWLY -- IT IS ABOUT THE QUEUED ROUND, NOT ABOUT SEND-TIME FLAGS (v4.7.315/316).**
The reason a send-time flag could not save `shin augment` is that the command lived INSIDE a round
rebuilt by `queue addclearfull` roughly three times a second: the flag was set once, and the
SERVER re-executed the balanceless command on every rebuild regardless of what the client believed.
The flag was never consulted again. A command sent DIRECTLY, once per prompt, is the opposite case
-- there is no round re-executing it, so a send-time stamp is consulted before every send and does
hold. Monk/Blademaster `DEAF` went out **six times in 0.15s** for one trance precisely because its
only guard was fed by the game's ATTEMPT ECHO, which cannot close until the command has made the
round trip; a send-time stamp fixed it (`deffing/007_Sense_Keepers.lua`). So: **inside a re-queued
round, listen for the game's line; outside one, stamp at send.** Getting this backwards costs you
either a respam or a feature that never fires. (The game's line is still worth capturing where it
exists -- v4.7.271 -- but as the thing that RELEASES a hold, not as the thing that creates it.)

## The game's word outranks our bookkeeping -- and the poll outranks nothing (v4.7.266-271)

Wherever the game states its own state, that line is the authority and anything we derive is the
fallback: the augment refusal over a send-time flag, `You have already distorted time in this
location.` over a room-keyed guard (which dementia renumbers anyway), the legend deck's rejection over
`ldm`'s charge count, `You may augment yourself with shin energy once again.` over a computed cooldown.

Two constraints on doing that:

1. **Never DELETE the derived value -- demote it.** A flag cleared only by a confirmation is a
   livelock the moment the confirmation cannot arrive. Keep the derivation as a backstop and let
   whichever arrives first win.
2. **Where a LINE and a POLL cover the same edge, the poll can UNDO the line.** GMCP still reported
   `bodyaugment` for a prompt after the dissipate line, and the poll read that trailing state as a
   fresh cover starting -- a near-zero sample overwriting the real cooldown. Any line+poll pair needs
   a grace on the poll, sized so it provably cannot hide a real event.

## A script switched off does not switch off its callers (v4.7.261)

`isActive: 'no'` on a script leaves every trigger that calls into it LIVE, calling a nil global once
per matching line -- and where the pattern is `^.*$`, that is every line of game output. **108 such
call sites existed across four superseded scripts.** Every gate was blind by construction: the syntax
check passes (the code is valid, the callee merely does not exist), tests never load triggers, and the
build ships disabled scripts happily. (Since 2026-12-03 we know that Mudlet also RUNS them: "A switched-off script still runs".
Why `SLC_blocked` was nil that day is not known. The rule stays: live code must not need a script that is meant to be dead.)

`tools/check_orphans.py` now fails CI on it. The fix has **two shapes and choosing is the point**: a
trigger that does nothing but call dead code is disabled to match its script; a trigger that does live
work and merely contains one dead call has that CALL guarded (`if NAME then NAME(...) end`) -- 27 of 62
were the second kind, and disabling those would have taken real logic with them.

Sibling case the checker cannot see (v4.7.264): five always-active triggers INDEXED a global (`zgui`)
defined by a group's inline script, so the whole family throws whenever that group is off. The checker
finds *calls* to globals defined by inactive *scripts*, not *indexes* of tables defined in group
scripts.

## A switched-off script still runs (v4.7.590, gate v4.7.591)

**Mudlet reads `isActive` of a script only for the TOP item of a package.** Below it, `isActive: 'no'` stops the script's event
handlers (`TScript::callEventHandler`) and not its code: `TScript::compileAll` runs each child, at the install and at each
start of Mudlet. Read in the source (`TScript.cpp` of 4.20.1 and 5.1.1, `ScriptUnit.cpp` of 5.1.2); seen in 5.1.1, in an empty profile and in the maintainer's
client (2026-12-03: `debug.getinfo(levishikudodispatch, "S").source` is `Script: CC_Shikudo_Offense_ALL`). Until then this
repository said "a disabled script ships, it just never runs". (An alias, a trigger, a timer or a key that is off does not run.)

- **The later definition wins, switched off or not.** `shikudo/008_CC_Shikudo_Offense_ALL` was off, loaded after 006 and 007, and
  replaced 28 of their functions. So the Shikudo dispatch of 006, rebuilt and tested in v4.7.420, never ran in a fight.
  The tests load 006 without 008, so they were green.
- **To retire a script, delete it** (git keeps it; the maintainer's rule of 2026-12-03). `tools/check_load.py` fails on a
  switched-off script. A function of a dead script also makes a guard true: `if NAME then NAME() end` calls it. The same holds for
  an alias whose engine is gone: delete it, do not guard it.
- **To see which script a function comes from:** `debug.getinfo(NAME, "S").source` through the Mudlet MCP.

## One function, one script (v4.7.591)

**A second definition of a global function replaces the first, in silence, and both scripts are switched on.** The whole package
shares one Lua state, so it is the load order that chooses. After the Shikudo case we looked for every other one (the gate is
`tools/check_load.py`). Two of them were live faults, and a test of either file alone was green:

- **`ataxiaBasher_bardBackBonus`.** basher/001 used it as "is the doubled back bonus on?" (true or false). v4.7.562 wrote a new
  function with that name in basher/002, which gives the SIZE of the bonus. A number is true in Lua, so the bard never used charm
  or trill again.
- **The charge count of the Legend Deck.** The old table script loaded last, so its reset replaced the reset of the deck manager and
  wrote a fixed list of counts at each login.

Before you name a global function, `git grep` the name. The gate names the script that loses and the function. A test that loads
one file cannot see this: load both, in the order of the package.

**The same inside one script (2026-12-24, before the push of v4.7.848).** `mnemosyne/009` has more than 9,000 lines. A new helper
`S._idsHere` took the name of an old one 900 lines above it: number keys became text keys for five callers, and the hit and run
stopped going back in. The gate now fails on a function that one script defines twice, with both lines. A `local function` and an
indented definition are not counted: the first hides only what is below it, the second is a choice.

## Nine scripts stopped at load, and no one saw it (v4.7.590)

Mudlet runs each script once, from top to bottom. An error skips the REST of it and the other scripts go on, so the package
looks healthy. Nine scripts read something at their top level that was not there yet, and each did so at every start:

- a table that a LATER script or group makes (`zgui`, `ataxiaNDB`, `blademaster`, `ataxia.chat`), or a later function (`shecho`);
- a value of the login (`tAffs`), or GMCP data (`gmcp.Char.Vitals`).

What it cost: no room items window; `apopentagram()` always false, so the Apostate never replaced a wrong daemon; no channel on the
command lines of the chat tabs; no highlight for a player that the database learned after the login. Five values of the Global
script cost nothing, because the login sets them too.

**An update inside a session hides all of it**, because the tables of the old copy are still there: the functions exist until the
next start of Mudlet. So a check in the live client just after an update proves nothing about a normal start.

**Such a fix also switches code on that never ran.** The pentagram check made a branch of the Apostate live, and that branch was wrong
in two ways: no daemon in sight counted as a wrong one, and the aliases `fie`, `mare` and `dae` set a global that it does not read.
So read each user of what exists now.

Make what you read first (`X = X or {}`), or put the code into a function that runs when the thing is there. The gate is
`tools/check_load.py`; in a real client, the second value of `installPackage` holds each error of the load.

**A handler id in a saved table is a number of another handler after a restart.** For a function NAME as a string,
`registerAnonymousEventHandler` returns the handler that it has, so nothing needs the id or the kill.

## A save in a row trigger freezes the client (v4.7.596)

`ataxia_saveSettings` writes every file of the profile, and Mudlet does nothing else until it returns. The maintainer, 2026-12-03:
"aconfig artefact scan froze mudlet". The row trigger of that list called it 75 times. The comment beside the call said why: the list has no
end marker, so "saved with every row". In November, when it was written, a save was short. The run history grew, and nobody measured it again.

**No end marker does not mean a save for each row.** Each row kills the timer and starts it again, and the timer saves (`misc_scripts/033`).
Memory gets the row at once, so a reader waits for nothing. The sister was found by its comment: `misc_scripts/031` (traits) had the same words.

**A freeze with a busy processor is not always an endless loop.** Look at the write times of the profile files before you stop Mudlet: they moved during
the freeze, so it was work that ends. A client that is stopped in the middle of a save leaves a cut file.

**Size the store, not only the call.** The save was long because a table that has its own file also sits under `ataxia`
(`.claude/projects/persistence/README.md`, "A BIG TABLE UNDER").

## A prefix event is not the event you registered for (v4.7.263)

`gmcp.Room` fires for `Room.Players`, `Room.AddPlayer`, `Room.RemovePlayer` and `Room.WrongDir` too.
Acting on all of them off a stale `Room.Info` meant another player walking in rebuilt our exits, and
`Room.WrongDir` **credited a movement step for a move the server had just refused**. Register on the
specific event (`gmcp.Room.Info`).

**The obvious guard is a trap:** `if not gmcp.Room.Info then return end` tests whether the TABLE
EXISTS, not which event fired -- and that table persists after the first room push, so it is dead code
from the second room onward.

## Zero is an answer; silence is not (v4.7.263)

`There are no obvious exits.` was unparsed, so an empty exit table meant both "none" and "not told"
and the explorer re-asked forever. Two rules came out of it:

* **An empty push is silence, not a denial.** Rebuilding state from a payload that arrives empty
  erases what a better source just supplied -- including the answer to our own question, which is how
  a boon-screen `ql` storm became self-sustaining.
* **Record the told-zero, but keep it INERT.** "No *obvious* exits" is not "no exits" (the holding
  room prints it and still has the `down` we descend by), so the fact stops the asking and nothing
  else reads it.

Corollary from the same version: **capping a loop whose engine still runs is not a fix.** The cap
hides the symptom and the wipe/re-ask cycle continues.

## A pause is three questions, not one (v4.7.263)

`pausedAtBoon` was consulted in 2 of the 8 paths that could still act. Classify every site:
**INITIATION** (start a sweep, a pull, a chase) suspends; **COMPLETION** (a move already in flight
landing, failing, retrying) never does, or you strand the in-flight state; **SELF-PRESERVATION**
(escape, panic, healing, forced disengage) never does. Two traps: the shared `_enabled()` predicate
gates self-preservation *and* initiation together, so guarding it kills the escape ladder; and the
gate's PLACEMENT matters -- above the state-machine delegation it froze the recovery loop, which
self-ticks through the same scheduler.

## A one-spender rule enforced by POSITION breaks when the positions move (v4.7.269)

Blademaster's shin economy allowed one spender per round, and the mechanism was that `shin augment`
happened to be written first: it had no `shinSpent` check (nothing could precede it) and it wrote
`command = "shin augment "..` -- an ASSIGNMENT, destroying whatever was already in the buffer. Both
were correct-by-accident. Inserting SHIN PHOENIX above it broke both at once: the phoenix was built,
then silently overwritten, and the round went out with the augment alone.

**When a rule is implemented as an ordering, adding to the order is a breaking change.** The two tells
are a guard the first element does not need, and an assignment where every later element appends.

## An intent is not a fact, and a witness beats both (v4.7.262)

The explorer recorded the move it **ARMED** and nothing corrected it on arrival, so any unarmed room
change -- a tumble, a drag, a forced move, an escape -- left it naming a room we were not next to, and
the next hazard tick condemned an edge out of THAT room permanently. The map already resolved the
truly-traversed direction for every arrival however caused, and proved adjacency by writing the edge;
it simply never published it. **Read the value the EVENT wrote, not the one the REQUEST wrote** -- and
have the resolver return a REASON when it cannot corroborate, rather than a bare falsy.

## Measure it rather than argue about it (v4.7.270)

When an ability's numbers are not in its AB text and a stated mechanic does not fit the logs, the
answer is a probe, not a better estimate. `basher/009` (rage threshold) and `basher/012` (augment
duration) both accumulate live samples on the SAVED namespace, because a curve needs collecting across
sessions. Two things that made it cheap: **some questions do not need the curve at all** (a cooldown
stated as "equal to the duration" is directly observable), and **capture the EDGES** -- timing from
the send was 4s early, timing from the first prompt that noticed the defence was up to a prompt late.

## Test-hygiene faults, all four found live (v4.7.268-271)

* **A test file that never loads its subject** tests whatever leaked in from the file before it.
* **A file-scope redefinition of a helper** (`dsSetAff`) silently replaces it for every later test.
* **`X = nil` inside a test** deletes the global for the rest of the run -- restore in scope instead.
* **A failing expectation THROWS, skipping the teardown below it** -- so a leaked boon flag turns one
  real failure into three, in a different file. Collect results, reset state, *then* assert.

And a rule about break-backs themselves: **one gate can mask another.** Five deliberate breaks this
session passed on the first attempt because a second guard (a shared cooldown, an earlier `shinSpent`,
a guard living inside a trigger where a unit test cannot see it) already prevented the failure. If a
break passes, find out which gate saved it before believing the code is covered -- and if a change is
genuinely unpinnable, record it as such rather than writing a test that would not fail.

## Before declaring a game line "uncaptured", grep the docs (v4.7.271)

v4.7.270 told the user the augment cooldown-recovery line was uncaptured. It had been in
`.claude/classes/blademaster.md` since 2026-07-26, with a timing beside it, read by no trigger. Third
instance of this shape: `ataxiaTemp.realExits` was captured from v4.7.75 and read by nothing until
v4.7.260; an arc fire-line "next step" sat unwired for versions. **Dead output is indistinguishable
from a missing feature.** Grep `.claude/classes/` and the trigger tree for the wording first -- and
when capturing a line nothing consumes yet, say so where it is written down.

## One example is not a sample -- generalise on the AXIS, not the instance (v4.7.272)

v4.7.255 reasoned correctly that enumerating a denizen's exit VERBS ("strolls out to", "prowls out
to") gives a trigger that works for one boss and misses the next, so it matched the fragment they
share and enumerated the DIRECTIONS instead. Then it took `out to the <direction>` from the single
boss it had seen. The next boss used a different **syntactic frame** -- `departs <direction>` -- and
the trigger designed to survive new wordings did not survive the first one after it.

The lesson is not "be more general". It is that **choosing an invariant from one observation gives you
the shape of a rule with the content of an example.** When you catch yourself writing "this is the
part they all share", say out loud how many you have seen. One means you have a hypothesis.

Corollary, the v4.7.262 rule again: **widening a parser obliges you to say what it must still
refuse** -- and sometimes the honest answer is "nothing new", which still has to be reasoned to rather
than assumed. Here the departure line's NAME looked like a free tightening, until the asymmetry
surfaced: one boss's departure names him, the other's says only "a satyri bard". So the name can only
STRENGTHEN identity, never veto it. Implemented as a veto to check, it failed four tests including the
case the feature was originally built for.

## A test that re-implements a trigger's pattern cannot catch a revert of it (v4.7.272)

Triggers hold perl regexes; the Lua suite cannot execute one, so grammar tests re-implement the
pattern with Lua patterns. That tests the GRAMMAR and pins nothing about the trigger -- the same blind
spot as v4.7.260's guard-inside-a-trigger, which cost a live bug. Where a trigger's pattern IS the
fix, have a test read the file and assert the pattern still contains what matters.

## A write to the wrong key is indistinguishable from one that works (v4.7.276)

Achaea changed `CURING PRIORITY` so a bare `<aff> <n>` sets a BASE that answers any stack count with
no entry of its own. Our table already carried an explicit entry at every level of every stacking
affliction, which meant the bare entries were **unreachable** -- and so was every runtime write that
targeted one. The Damnation defence had been raising `curing priority burning 1` for its entire
existence and had never once taken effect.

Nothing in the package parses a rejected or ineffective `curing priority`: no error, no echo, and
trigger 719 simply never confirms. So the failure had no symptom at all.

Three rules fell out, and they generalise past curing:

- **Never write a bare name to escalate a thing that has levels.** The bare value is the fallback;
  the levels beat it. Write the level.
- **Only escalate a level that has a static entry**, so the restore has an exact value to put back.
  A fallback that *computes* the restore value can mint an entry the design does not want.
- **Put the escalation in the STATIC table, not only in the dynamic swap.** The swap here ran only
  once the target's class was known, so a missed class read cost the entire response. A table entry
  answers with no detection at all.

## A swap that WRITES needs its restore designed with it (v4.7.276)

`Algedonic.AntiPaladin` wrote stored curing priorities for years with no restore anywhere in the
file. That was survivable only because the writes were unreachable (above). The moment they landed,
one Damnation scare would have left burning ahead of paralysis in the active curingset permanently.

A restore has to answer two questions the write never does:

- **Can it actually send right now?** `ataxia_sendCuringPriority` drops stored affliction writes
  while the PvE bash set is active. Clearing the "we escalated" latch anyway strands the escalation.
  Hold the latch until the writes can leave.
- **What happens if the latch is lost?** Transient state belongs on `ataxiaTemp`, which does not
  survive a reload -- so a reload mid-escalation needs a second source of truth. Here it is
  `ataxia.curingprio`, which IS persisted: a recorded value that disagrees with the table is an
  escalation nothing is left to undo. The comment that claimed `ataxia_resetOnLogin` was the
  backstop was wrong; that function has no callers.

## Fixing an argument switches on everything downstream of it (v4.7.276)

`lostAff` had been handing `Algedonic.Stack_My_Affs` the gmcp **table** instead of the affliction
name, so `table.contains` never matched and the herb-counter decrement had **never run**. Correcting
the argument was a one-word change that turned on a code path with years of unexercised assumptions
behind it, and it broke immediately: a `whatcures` herb (`pear`) that `mystack` had no counter for
threw on arithmetic, and the counters could walk negative because `afflictionList` rebuilds the
affliction table wholesale without rebuilding what is derived from it.

**Treat a newly-reachable path as new code**, with the same review it would get if you had written
it today. The same session found `magi_addBurns()` called at two sites and defined nowhere, and a
Sentinel trigger reading `multimatches[1][4]` on a two-group pattern -- both invisible for the same
reason: nothing downstream was ever asked to be correct.

Corollary on the read side: **0 is truthy in Lua.** Zeroing a cured stack rather than nilling it is
right (the prompt renderer and the alarm both want a number), but `affed()` was a bare truthiness
test and began reporting burns we had just put out.

## A priority is a claim on ONE balance (v4.7.276)

`pyre3 = 2` read as a sensible emergency until you notice pyre is bellwort/cuprum -- an **eat** --
and 2 puts it above paralysis at 3, whose own comment in the same table says "Bloodroot has NO herb
competition". The entry's comment said "Salve", inherited verbatim from the line it replaced.

Priorities only mean anything relative to the other afflictions cured on the same balance. **Check
the cure channel from the code (the herb/salve tables, the class doc), never from the neighbouring
comment**, and when a number changes, list what else competes for that balance at that rank.

## A backstop must not overrule the thing it backs up (v4.7.271, v4.7.280)

Where a captured LINE and a polled STATE cover the same edge, the line is the authority and the poll
is the fallback. That obliges two guards, and shipping only one is how the same bug arrives twice
with its sign flipped:

* **The poll must not OPEN what the line already closed.** GMCP kept reporting `bodyaugment` for a
  prompt after the dissipate line, and the poll read that trailing state as a fresh cover starting --
  a near-zero sample written over the real cooldown. Fixed with a grace window (v4.7.271).
* **The poll must not CLOSE what the line just opened.** The cover-starts line opens the cycle
  immediately; the next round polled the defence, GMCP had not caught up, and the poll ended the
  augment 1.2s in -- junk sample, junk cooldown (v4.7.280). Fixed by requiring the poll to have
  OBSERVED the state before it may act on not observing it.

The second form generalises: **before code may act on an absence, make it prove it can perceive the
presence.** If it never can -- if GMCP simply does not report that defence -- the correct behaviour
is for the backstop to stay silent forever, because the line it backs up is already exact.

## `queue addclearfull` is why one command beats two (v4.7.273)

Every assembled round rebuilds the whole server queue, and **a command in that chain that does not
wait on balance executes on EVERY rebuild** rather than once per swing. That is the mechanic behind
`shin augment` being refused five times in 0.45s, and it applied equally to `infuse` -- a separate
command firing on every prompt, whose real consumption nobody had measured.

So when the game offers a way to fold a rider INTO the balance-gated attack (announcement #174:
`drawslash <t> infuselightning sternum`), the rider can only happen when the attack happens.

**But read what the queue keeps (v4.7.857).** That word was lost for 583 versions: the game answered "drawslash 1 sternum was added to your balance queue."
to our "drawslash 1 infuselightning sternum", 1,940 times in one wade, and never with the infusion. The answer line stood in every log; no
test and no reader compared it with what we had sent. A new syntax is proved by its EFFECT in the game (the infusion's own line before the draw), off
balance as well as on it. The other cure for a rider that runs on every rebuild is a memory of its state, read from the game's lines.

Two things to check before taking such an offer:
* **The failure modes are rarely symmetric.** A malformed separate command costs the rider; a
  malformed inline attack is rejected WHOLE and costs the swing. That asymmetry is what justifies a
  toggle, and the toggle must be a real alias, not a documented one (v4.7.271).
* **The queue type matters.** The same change was NOT made to the PvP paths, which use
  `queue addclear FREE` -- that accumulates rather than being wiped, so the re-execution argument
  does not transfer.

## A repeated press is not a new round: skip it, and say so (v4.7.700)

The 2026-12-16 Apostate fight (`<profile>/fightlogs/2026-12-16_085948_Arcturus.log`) sent 1,202 rounds for about 160 balances: each press of
a held key re-sent the same `queue addclearfull` round, and each re-send cost about 10 game lines (a clear, an "Added", and two
lines per raw piece) and changed nothing. The skip (`ataxia_roundRepeat`, `ataxia/003`) is safe only while the game still
HOLDS the round: we sent it off balance, we are still off, no run line and no clear we did not send came since. Each of those
is a game line, so the skip ends on the game's word, and a 1.5 s cap covers a clear we cannot see. A skip is a decision: it
goes into the decision log (`dropped`) and the fight log (`R`). Test: `test_pvp_quiet.lua`. The same holds for an echo: print
a change, not a press (`[APO]`, the mode line), and keep the fact in the record.

## A skipped repeat hides a changed alias body (2026-12-17)

The repeat rule (`ataxia_roundRepeat`, `ataxia/003`) keyed a round on its queue line alone. On the alias path that line is the
same for every round (`queue addclear free lvfree`); what changed went out before it as `setalias`, through `ataxia_rawSend`,
past the wrapper. So when the round CHANGED between two presses 0.43 s apart off balance, the queue line was skipped as a repeat
and `ataxiaTemp.sendSerial` (`misc_scripts/031`) did not rise. The game ran the NEW body (the alias is read when it runs); every
class that gates its pending round on the serial kept the OLD one: a Shaman probe charged asthma while the game ran paralyse
(`shaman/028`), a Magi ahead round charged a mudslide never cast (`mage/004` `groupPending`), and a Bard ENDBRINGER set no hold
and no voice clock (`bard/001` `bard.sendCounted`). The fix: the key is the line PLUS the alias body (`ataxia_roundSentText`).
* **A dedup key must hold everything the receiver acts on**, not the visible line: a command that names state stored elsewhere
  (an alias, a variable, a file) changes when that state changes.
* **Charge on the run line, not on "it left".** Even a correct serial charged a round that a later press replaced before it ran;
  Shaman now pends at the send and charges on "Running queued ... LVFREE", reading the alias body that ran (the Bard's,
  Blademaster's and Psion's pattern).
* Tests run the REAL `ataxia/003` + `misc_scripts/031` with the class code: `test_shaman_wave_b2.lua`,
  `test_magi_group_lock_2026_12_17.lua`, `test_bard_rounds_2026_12_16.lua`, each with presses 0.43 s apart and a changed board.

## Timing IS the attribution when the payload has no field for it (v4.7.279)

`/boons_offered` carries `token`, `offered`, `class`, `race` -- and no ripple. The server files the
offer under whatever the last `/ripple_level` said, so WHEN we post decides WHERE it lands. Ours
posted at the boon screen while `/ripple_level` had last been sent at the start of the wave we had
just finished, and the very first offer of a run posted before any `/ripple_level` at all.

**When an endpoint has no field for a dimension, find out what the server infers it from, and order
the calls accordingly.** The serial queue makes ordering sufficient: enqueue the context first, the
payload behind it.

## A shared single-slot timer cannot hold a deadline (v4.7.282)

`M._scheduleTick` kills the pending timer and arms a new one, so every caller silently assumes it
owns the schedule. A funnel window of 2s measured EIGHT, because unrelated callers re-armed the
shared tick at 1.5s and 3s -- and because the state that owned the deadline never scheduled anything
at birth, relying on an event that a quiet room never produced.

**A state with a timeout must own a clock for that timeout.** Prefer a dedicated timer over changing
shared-tick semantics to "earliest wins": the latter lets an early tick undercut every deliberate
deferral elsewhere in the system.

## The nil callee has four shapes; a gate that knows one is not a gate (v4.7.281, v4.7.419)

1. an ACTIVE trigger calling a global only an INACTIVE script defines (v4.7.261)
   1b. an ACTIVE SCRIPT doing the same (v4.7.419). Check 1 had only ever read triggers, aliases,
   timers and keys as callers. Its first run over scripts found `misc_scripts/001_Queue_Scanning`
   calling `shikudo_findCombo` on every queued monk combo, defined only by the switched-off
   `shikudo/008`, so `queue_Scan` threw and skipped its own later work for monks (the call is
   removed in v4.7.419).
   1c. ACTIVE code calling, or since v4.7.591 INDEXING, a global that NO file defines (2026-11-08). Checks 1 and 1b need an
   inactive definer, so this passed everything; its first run listed 41 names at 59 call sites.
2. a trigger INDEXING a table built by a group script that may be off (v4.7.264)
3. a namespace FIELD called but never assigned anywhere (v4.7.281)
4. a namespace FIELD called from active code that only a SWITCHED-OFF file assigns (v4.7.419).
   The shape-3 check counts a definition in a switched-off file as a definition, so it was blind to
   `vv` calling `shikudo.setMode`, defined only in the switched-off `shikudo/008`: every press on a
   Shikudo threw.

`ataxia.echo` is shape 3 and does not exist -- the helper is the global `ataxiaEcho` -- which left 17
dead call sites, including every echoing branch of `bash shinprobe` and all nine in `ataxiabars`.
`tools/check_orphans.py` covers shapes 1, 1b, 1c, 3 and 4 (checks 1, 1b, 1c, 2 and 2b), and all five
fail CI. 1b, 2b and 1c were built report-only and made strict (`STRICT_SCRIPT_CALLERS`,
`STRICT_INACTIVE_FIELDS`, `STRICT_UNDEFINED_GLOBALS`) once their reports were clean. 1c had a list
(`NEVER_RUN`) of calls in switched-off group folders; v4.7.591 deleted those aliases and the list. The index half found about
twenty places that used the tables of other curing systems (`svo`, `wsys`, `ak`, `affstrack`); most of them threw when they ran. 1b reads a script as long code: it strips comments, reads
`obj.NAME(` as a field call, skips names the file binds itself, and accepts a guard on the line or
the two above. A field check sees only the namespaces listed in `NAMESPACES`, so a new namespace
must be added there before its calls are checked.

What made shape 3 checkable was keeping it quiet: **exclude external packages** (`mmp` alone
produced hundreds of hits), **strip comments** (prose naming a config field parses as a call), and
**widen the guard window to two lines**, because the idiom for optional fields here puts the test on
its own line. Per-line strictness reported six safe sites in one file. **A gate that cries wolf gets
switched off, which is how a guard becomes decoration.**

Corollary: **when writing a helper call, grep for its DEFINITION, not for other callers.** All 17
sites were copied from a sibling that was equally wrong.

## Break-backs that pass: three more shapes (v4.7.279-282)

The rule is already here -- if a deliberate break passes, find out which gate saved it. These are
the shapes that keep recurring:

* **The test never crosses the seam the bug lives in.** Five tests called `_offerAfterRipple`
  directly, so reverting the caller to post immediately -- the exact bug -- passed all of them.
  Closed by driving the real offer screen through the real capture.
  Again on 2026-12-24, three times in one change (`docs/reviews/rca-monk-ready-2026-12-24.md`): the login test filled `ataxia.vitals`, which the login empties
  140 lines above; the wade log's test called `closePrompt`, but trigger 318 calls `onPrompt`. **Start a test at the trigger, the event or the first line of the
  function that the game calls. When you move a reader from the game's rows to our copy of them, ask when that copy is empty.**
* **The assertion checks EXISTENCE, so it cannot see the wrong thing having created it.** Reverting
  the funnel to the shared tick passed, because the birth-armed timer was still pending and the test
  only asked whether *a* timer existed. Compare against the id you expect to be replaced.
* **Another path already clears the state.** Deleting a flag reset passed because every other route
  cleared it anyway; it was load-bearing on exactly one sequence. Find that sequence and pin it.

## Tests can assert the bug (v4.7.280)

Three tests drove the augment poll to close a cycle **without ever letting it see the defence up** --
precisely the sequence that failed live. They passed for years and would have gone on passing.

**A test that never performs the real sequence will happily pin the wrong behaviour.** When fixing a
live bug, check whether the existing tests describe the world as it is or as the bug made it.

## A test that invents the game's input proves only itself (v4.7.562)

Two faults that all tests passed, found by a reviewer who opened the fight logs:
- The stack decoder read `burning3`. The game sends `burning (3)`. v4.7.276 replaced a decoder that was right with a pattern for a form that
  nobody had captured, and wrote tests with the same form. From then to v4.7.561 no stack of ours had a count, and every rule on a
  count was dead. Its changelog said how to see that ("if the prompt shows a raw suffixed word, this rests on a wrong premise"); the
  prompt showed `burning (1)` in a capture that we filed, and nobody compared.
- The salve balance flag came from two patterns with old wording: 0 matches in 312 rows. The tests of a new rule set the flag by hand.

**The input of a test is a row of a log, with its path, through the real trigger or the real event.** Before you write a rule on a flag or a count,
count the rows that set it: `grep -c` in `kb/raw/logs/` for the pattern, or the `+aff` rows of our fight logs for a GMCP name. A count of 0 is the finding.
**When a dead input starts to work, everything behind it wakes up together.** List its readers and test them in the same release: here a target
change cleared our own counts, the handlers on a count took the priority slot from the prompt heartbeat, no order was given back when the
count fell, and the Alchemist's first warning had hidden the rest of that handler. The second reader found the last two.
**One flag for two facts.** A guard "not under aeon" read `ataxia.afflictions.aeon`, which a slowing room sets too, so in that room it stopped every new rule. Before
you guard on a flag, grep every place that SETS it, not only its readers. The third reader found this, in corrections that had tests for each line.
**A test that loads part of the package takes the fallback paths (v4.7.607).** `ataxiaBasher_safeHpp` (basher/001) reads `ataxia_effHpp`
(basher/016) when it exists, and the raw prompt percentage when not. A test that loaded 001 and 018 but not 016 passed alone with the raw 12%,
and failed in the suite, after `test_numb_debt.lua` had loaded 016: the live path (the estimate) read 100%, because the fixture skipped the
prompt's tick. Load each script whose function a guarded call (`if f then f() end`) can reach, and give the fixture the ticks the prompt gives.
To find the file that changes the state, `tools/run_lua_tests.py` takes several files in one argument, one per line.

## Round history moves when the GAME RUNS the round, not on the press (v4.7.420)

A key-driven offense that plans the next round from earlier rounds (the kind of the last round, a run of
MIND rounds, a prelude count, a latch, an alternating side) must move that history when the game RUNS a
round, never when the key is pressed. Each press sends `queue addclear free ...`, which REPLACES a round
still waiting on equilibrium, balance, a binding, paralysis or a stun (HELP 4.6.1), so history kept per
press makes the round that runs depend on how often the key was pressed. Found in review of the rebuilt
Shikudo lock (`shikudo/007`, `sr`): with two presses per recovery, Rain ran the same kind of round every
window; the third press of a critical MIND IMPATIENCE turned it into a combo that landed hiraku first;
and in a truelock the fourth press jumped to KAI CHOKE, so the confuse/disrupt prelude never went out.
It is "Counter Incrementing (Button Spam Issue)" (below, in this file) with the server queue doing the replacing.

How 007 and `vv` (`shikudo/011`) do it:
- the round sent is kept PENDING with what it would change (007: its kind, the sides it alternated to,
  whether it was a prelude round; vv: whether it was a blackout);
- a session temp trigger reads the run line, `[System]: Running queued <q> command: <cmd>`, with the
  pattern `clean-up/001_Queue_Scanning.lua`:34 uses (`queue_Scan` raises no event to subscribe to; no
  capture of the line is in kb/raw), and commits the pending round when the run line's FIRST ROW is a
  prefix of it, both lower-cased with whitespace dropped: a combo's run line is about 134 columns with
  `combatQueue()`'s prefix and wraps at this user's 119-124, so only its first row is ever captured;
- in 007 another command's run line moves nothing; vv also ends its burst on any run line whose first
  row carries a whole-word `combo` (006's, 007's or one typed by hand). A later press replaces the
  pending round, as the server replaced the queued one;
- until a run line has matched one of our rounds (in vv, also any run line carrying a combo), a round
  counts when it is sent, so the caps still hold with queue alerts off (`CONFIG SHOWQUEUEALERTS`);
- the trigger id lives on `ataxiaTemp` (never saved) and a reload kills the old trigger first.

The same root decides the other press-time read: on a `free`-queue round, equilibrium at the press says
nothing about what will run (the queue waits for equilibrium AND balance whatever the round is), so 007
and 011 dropped that gate too; it only swapped a critical MIND round for a combo that ran at the same
moment. Known limits: whether the run line prints for a round that runs at once is unconfirmed (the
package's gated tracking groups already assume it does; if it does not, such a round is never counted,
because the next press replaces its pending record); a press that crosses a run line in flight can lose
one round's count, which the caps bound; and queue alerts turned off mid-session FREEZE the history,
007's until a reload (`shikudoLock.state` is rebuilt when 007 loads) and vv's until the client restarts
(`ataxiaTemp.shikTele` survives a reload). A frozen history no longer moves the caps, so they bound
nothing: frozen below a cap, MIND rounds can go out on every press until the lapse guard or the
afflictions landing stop them; frozen at a cap, none goes out. Test it by feeding the real trigger
callback the run line wrapped at several widths (`trigger_lib.wrap`, as `test_shikudo_offense.lua` does
at 100/119/124/200). 006 needs none of this: the only cross-round state it reads,
`ataxiaTemp.lastFrontkickArm`, changes only when the target parries that arm; `kickTarget` and
`slot1Target` are rebuilt every round, and `lastFlashheelLeg` is written but read by nothing live.

## One event's handlers run in registration order, so a fact needs one recorder (v4.7.482-483)

A latch armed by one reader is only as early as that reader. v4.7.482 armed the one-retreat latch in
`S._checkPursuit`, and the basher's `gmcp.Char.Vitals` handler (`genrunning/004_Autobashing_Functions.lua`,
registered first) runs before the swarm's. At the landing the basher's `S.disengage` read the latch
unarmed, its `S.reset` released the move lock, and its `_noteRetreat` wrote over the record of the tumble
that had just landed. Our own handler then saw no landing, and the panic tumbled back into the room we had
left (`kb/raw/live/mnemosyne-tumble-back-in_2026-11-09.txt`, lines 41-48).

- **Every reader and writer records the fact first.** `S._noteLanding()` is safe to call twice, and
  `_retreatSpent`, `_noteRetreat`, `_forgetUnlandedRetreat` and `_checkPursuit` all call it before they
  do anything else, so the order of the handlers stops mattering.
- **Do not depend on the order of GMCP and text.** In that log the GMCP came first (see
  `kb/mechanics/balance-and-queueing.md`). The swarm's ice code treats the order as open. Either way, a
  reader must detect the fact from the state it can see, and must not wait for a line.
- **Cap the total, not each path.** Three retreat paths with their own gates sent seven retreats in 35 s,
  and the budget on one of them never bounded the sum. A limit on a behaviour lives where every path that
  performs it must read it (`S._retreatBlock`).
- **A replay test can pass for the wrong reason.** The first replay used an escape, and an escape's
  U-turn refusal (`S._fled`) hid the hole. Replayed with a pull, all seven tests failed on the old code.
  Before you trust a replay, run it on the old code and read which guard stopped it.

## Quality Gates

Eight hook scripts live in `.claude/hooks/` and are registered in `.claude/settings.local.json`. **None of them runs today.** Claude Code reads settings only from the folder a session starts in, and sessions start in the parent folder. Three of them (`block-git-bypass.sh`, `lint-before-commit.sh`, `protect-config.sh`) also read `$TOOL_INPUT`, while hook input arrives on stdin, so they could not block. The facts and their sources are in `docs/reference/harness-facts.md`. Do not rely on a hook. The gates that work are `tools/ci_local.py` before a push and CI after it.

Never bypass a gate (`--no-verify`, `git push --force`): correct the cause.

---

> Moved verbatim from `CLAUDE.md` on 2026-11-13 (`docs/adrs/002-knowledge-delivery-tiers.md`). Until then every session loaded this text. It is not yet reconciled with the other documents of this subject: where they disagree, check the code or the game source, then correct the wrong one.

## Lessons Learned (Combat System Development)

### Silent gates: four rules from the 2026-08-19 Grulk death (v4.7.275)

A 123-second PvP loss took two full analysis passes to explain. Both passes were slowed by the
same class of problem, and all four rules generalise well beyond that fight.

**1. A status display that prints BEFORE the send is not evidence of a send.**
The `[BM ...]` block prints inside `runDoublePrep`, after `blademaster.run()`'s guards but before
`sendAttack`'s. It reported healthy prep **89 times while 10 commands reached the server**.
Instrument every `return` in a guard chain — debounced per-*reason*, so a change of reason still
prints immediately (that transition is the interesting part).

**2. `send(cmd, false)` makes a command invisible in the log.**
`ataxia_breakLock` sends `fitness` that way, so a log shows only the server's replies. The first
analysis pass concluded fitness had never been sent; it had fired twice, and the cooldown refusals
were sitting right there in the log. **Before concluding a command was never sent, check the
sender's echo flag.**

**3. Two components can each correctly defer to the other and produce total inaction.**
`blademaster.sendAttack` deferred to `ataxia_lockBreak()`; `ataxia_lockBreak` declines when
`ataxia_canActive()` is false. With weariness up, neither did anything — for 86 seconds, silently.
**When A defers to B, A must verify B can actually run.**

**4. A gate can INVERT — get stricter exactly as the threat gets worse.**
`canParry()` blocked on prone, paralysis and limb damage: every one a state a limb-prep class
manufactures on purpose. The parry froze precisely as the opponent closed in (2 parries in 44
throws). The identical reasoning error had already been found and fixed in the PvE *selection*
path in v4.7.221 and never checked in the *send* gate. **When you fix a reasoning error in one
layer, grep for the same reasoning in the others.**

**Corollary on precedence:** `if A or B and not C` parses as `A or (B and not C)`. This was live in
`Algedonic.AntiSentinel`, making a single damaged left arm trigger a rift-lock panic ~20 times a
fight. Parenthesise mixed `and`/`or` conditions.

**Corollary on affliction decoding:** our prompt abbreviations come from
`ataxia/008_Affliction_Colouring.lua`, and some are one letter apart in meaning. `par` is
**paranoia**; `PAR` is **paralysis**. `dar` is darkshade, `ver` vertigo, `stu` stupidity.
**Never infer an affliction from its abbreviation -- look it up.** Also: the prompt WRAPS across
two lines when the affliction block is long, so a naive log parser silently drops exactly the
most-afflicted (i.e. most interesting) prompts.

**Timed afflictions on the target expire through `ataxia_tarAffTimed(aff[, seconds])` (v4.7.405)**, which adds the affliction and removes it after the game's `Default time` (`ataxia_TARGET_AFF_SECONDS`, `017_Affliction_Management.lua`). A third-person fade line calls `ataxia_tarAffFaded(aff)` to remove it now and cancel the clock. **Never expire a target affliction with `tAffs.x = nil`:** V3 copies its own belief back over `tAffs` on the next sync, so it never expires (hamstring, airfist and voidfist were all broken this way). And make sure the fade line removes the SAME key the add used: `vinewreathe` vs `vinewreathed`, `bonds` vs `waterbond`, and `airfisted` vs `airfist` were all silent no-ops. Lines collected in `kb/afflictions/expiry-lines.md`. Since v4.7.419 blackout uses it (4 s: Psion LIGHTSTEAL 525, Knight CONCUSS `snb/008`), and MIND DISRUPT gives `disrupted` a 10 s BACKSTOP (`telepathy_tekura/007`; the game gives it no duration, only Concentrate cures it) that the target's CONCENTRATE line (788) cancels through `ataxia_tarAffFaded`. **Every belief about a target needs a way out that does not need the game's cure line** (v4.7.687): since 2026-10-23 the cure lines of 25 afflictions show only to the class that gives them, so it is a cure table of V3, a proof, or a clock here. The table and the replay behind it: `kb/afflictions/class-cures.md`; `test_hidden_cures_2026_12_15.lua` fails when one has none. Since v4.7.687 `tarAffed` and its siblings start the table's clock themselves, and `erAff` and `resetStatesV3` stop it: several triggers (blade_dance/006, apostate/003, priest/016, enamation/002) gave a timed affliction without its clock, and a clock that outlived a death ran into the next fight. **Test a line, not a body:** the two outside reviewers of that release found the petrify fade line in a closed folder (`Affs Post Queue - Gated`) while its test passed; `trigger_lib.lua` `isLive(file)` reads the folder state.

**Enemy salve applications are one cure each (v4.7.404).** "X takes some salve from a vial and rubs it on his <spot>" names the spot, not the salve, so `salveCureTableV3` lists everything a salve at that spot cures (from live WHATCURES) and the tracker BRANCHES to one cure. Only PROOFS are erased outright: an application is impossible while slick or under bloodfire (the slickness proof goes through `proveAffAbsentV3` first since v4.7.479, so the branches it rules out go too). A trigger that owns a cure with its own timing (393's delayed restoration for hypothermia/calcified torso, 392's head damage and crushed throat) keeps it, and the branching is skipped for that application so nothing is cured twice. `test_target_salve_tracking.lua` drives the real triggers through the real tracker.

**Corollary on our own afflictions:** they come from **GMCP `Char.Afflictions.Add`** (`gotAff`
in `004_Aff_gains_losses.lua`), not from text triggers. If an affliction never appears in the
prompt, the question is whether GMCP surfaces it at all -- and adding a text trigger to "fix"
it strands a phantom affliction unless GMCP also sends the matching Remove.

**Corollary on log forensics:** when reading a combat log, count what *didn't* happen. Consumption
totals, cure confirmations per eat, and outbound-command counts are all recoverable from a log and
are usually more informative than the lines that did fire.

### A guarded start with an unguarded stop is not a pair (v4.7.292)

The balance banner printed `BALANCE: 0.000` constantly. **Two triggers stop one stopwatch** --
`balances/001_Limb_Balance` ("...on your legs.") and `balances/006_All_Limbs` ("...on all limbs.")
both call `endBalTimer()` + `balanceHighlight()`, and both lines arrive in the same round. The first
stopped and RESET the watch; the second stopped an already-reset watch, read ~0, and printed it as a
measurement. `timerOnBalUsed` had always refused to start a running watch; nothing ever refused to
stop a stopped one.

Two rules generalise:
- **Guard both ends or neither.** EQ was corrected at the same time despite having only one stopper:
  the asymmetry was the defect, and fixing only the half that bites leaves the other waiting for a
  second trigger to be added.
- **"Zero" and "nothing was running" are different answers.** The fabricated 0.000 was written into
  `bashStats.lastBalanceTime` and zeroed `currentBalanceDamage` a second time, so a round's damage
  was attributed to a balance of no length -- a display bug that was quietly corrupting DPS.

### Mudlet Trigger Patterns

**A trigger that is made on a line reads that line too (2026-12-24, seen in the live client).** A temp trigger A matched a line and made a temp trigger
`^`: the new one fired on the same line (`ataxiaTemp.gameLine` was equal for both). So a reader that asks its next question inside the line that ended the last
answer shows that end line to the next question. `levi talismans` lost its answers that way for ten days ("no TALISMAN INFO for: ..."), and the tests passed,
because their helper ran only the triggers that stood before the line. Ask the next question from a timer (the KB capture, the gear audit), or let an answer
begin only with its own first line. In a test, feed a line to the triggers that are made on it as well (`gameLine` in `src_new/tests/test_talismans.lua`).

**A trigger never sees our own cecho text (second review, 2026-12-08).** `blademaster/005` had a temp trigger on
`"You observe .+ \\[(\\d+)\\]"` to read the bleed for the BROKENSTAR finisher. The `[N]` on that row is the
`cecho(" [N]")` the DISCERN band triggers (`discern_levels/001-011`) print after the game's line: not game text,
so the trigger never fired, and `bleedingReady` never cleared on a falling bleed. An earlier fix here dropped the
`^` and `$` anchors and called it captured; the anchors were never the cause. The bleed now comes from the band
triggers, which call `blademaster.onBleedingUpdate` with their band's value. Match the game's own words, and test
the real pattern against a captured game line (`src_new/tests/trigger_lib.lua`), never against our display.

### Counter Incrementing (Button Spam Issue)

**Problem**: Incrementing counters in dispatch/combo builder functions causes them to increment on every button press, not just when the action fires.

```lua
-- BAD: In buildComboBrokenstar() - called every button press
blademaster.state.bladetwistCount = blademaster.state.bladetwistCount + 1
combo = "bladetwist;discern " .. target

-- GOOD: Use trigger to increment when action actually fires
blademaster.bladetwistTriggerID = tempRegexTrigger(
  "BLADETWIST \\[\\|\\] BLADETWIST \\[\\|\\] BLADETWIST",
  function()
    blademaster.state.bladetwistCount = blademaster.state.bladetwistCount + 1
  end
)
```

**The server queue does the same to a planner's history (v4.7.420).** An offense key sends `queue addclear
free ...`, which REPLACES a round still waiting on equilibrium or balance, so history kept across rounds (the
last round's kind, a MIND run, a prelude count, a latch, an alternated side) must move when the GAME RUNS the
round. Counted per press, `shikudo/007` (caught in review) ran the same kind of round twice per recovery,
turned a critical MIND IMPATIENCE into a combo and spent its KAI CHOKE prelude unsent. 007 and 011 commit a
pending round on the queue's run line, matched on its FIRST row since it wraps (`.claude/AGENTS.md`).

### Limb Balancing Strategy

**Problem**: When attacking two limbs with asymmetric damage, one limb reaches threshold before the other.

**Solution**: Always hit the **LOWER damage limb as primary** to balance progression.

```lua
function blademaster.getFocusLeg()
  local LL = blademaster.getLL()
  local RL = blademaster.getRL()
  return (LL <= RL) and "left" or "right"
end

function blademaster.getCentreslashDirection()
  local torso = blademaster.getTorso()
  local head = blademaster.getHead()
  return (head <= torso) and "down" or "up"
end
```

### Mounted Target Handling

**Problem**: KNEES on a mounted target DISMOUNTS instead of PRONING.

**Solution**: Dismount on the final prep hit (before double-break), then KNEES on double-break will properly prone.

```lua
if phase == "leg_prep" then
  -- Dismount during final prep hit if mounted + hamstrung
  if tmounted and blademaster.hasAff("hamstring") and blademaster.checkWillPrepBothLegs() then
    return "knees"  -- Dismount now
  end
  return blademaster.selectPrepStrike()
end
```

### Phase Transition Triggers

**Problem**: State-based phase transitions fail when triggers don't capture values correctly.

**Best Practices**:
1. Use simple, robust trigger patterns for critical state updates
2. Log trigger fires during debugging to verify they're matching
3. Have fallback phase logic when triggers miss
4. Always update both state flags and values (e.g., `bleedingReady = true` AND `targetBleeding = value`)

### Writhe/Escape Handling

**Problem**: Target escaping (writhe from impale, standing from prone) should preserve progress.

**Best Practices**:
1. On writhe: Keep `bleedingReady` and `targetBleeding` - don't reset progress
2. Check if target is still prone after writhe (free re-impale!)
3. If bleeding >= 700 and not impaled, can go directly to brokenstar

```lua
function blademaster.onTargetUnimpaled()
  blademaster.state.isImpaled = false
  -- Keep bleedingReady and targetBleeding - we built that progress!

  if blademaster.hasAff("prone") then
    cecho("[BM] Target writhed free but STILL PRONE - FREE RE-IMPALE!")
  elseif blademaster.state.bleedingReady then
    -- Go to brokenstar phase (checked in getPhaseBrokenstar)
  end
end
```

---

---

> Moved verbatim from `CLAUDE.md` on 2026-11-13 (`docs/adrs/002-knowledge-delivery-tiers.md`). Until then every session loaded this text. It is not yet reconciled with the other documents of this subject: where they disagree, check the code or the game source, then correct the wrong one.

## Common Pitfalls & Solutions

### Pitfall: Trusting Combat Messages
```lua
-- BAD: Assuming affliction was applied
if matches[1]:find("You jab") then
  target.affs.paralysis = true  -- They might have shrugging!
end

-- GOOD: Track attempts, confirm with diagnose/death messages
if matches[1]:find("You jab") then
  target.affAttempts.paralysis = true
end
```

### Pitfall: Not Handling Blackout
```lua
-- BAD: Assuming vitals are accurate
if ataxia.vitals.hp < 1000 then
  sip health
end

-- GOOD: Check for blackout first
if not ataxia.afflictions.blackout and ataxia.vitals.hp < 1000 then
  sip health
end
```

### Pitfall: Hardcoded Timing
```lua
-- BAD: Assuming 2s balance
tempTimer(2.0, function() doNextAttack() end)

-- GOOD: Use stopwatches and balance regain events
function ataxia.balance.regained("bal")
  doNextAttack()
end
```

### Pitfall: `os.clock()` is CPU time, not a clock
Lua 5.1 defines `os.clock()` as CPU time; it equals wall time only under Windows' C runtime, so on
Linux and macOS a game timer built on it barely advances. Time game events with `getEpoch()`, and move
every stamp and every comparison of one timer together. v4.7.419 replaced the last `os.clock()` calls
(the rebound-recovery prediction, the crushed-throat apply window, the balance-time display and the
Serpent offense's `now()`); `test_serpent_notes.lua` holds `os.clock` still, so a Serpent timer that
reads it again fails its test.

### Pitfall: a bare weapon keyword can wield the wrong item (v4.7.456)
`wield staff` matches every item that answers to "staff", and artefacts do not look like their
keyword: the user's Shar'ilian lightspire is an illusion staff. In the 2026-10-27 group log the game
took it on about half the Shikudo rounds and refused each combo. Wield by ITEM ID (`staff489282`),
resolved from a setting or from GMCP `Char.Items` by the item's NAME (`shikudo.staffRef`,
`shikudo/006`; the Two Handed basher does the same, `basher/015`). A bare keyword is a last resort,
and it should say so once.

### Pitfall: ASSESS and CONTEMPLATE cost balance without their trait (v4.7.456)
ASSESS is free only with the HEALTH INSPECTOR trait, CONTEMPLATE only with MIND WARDEN (the user).
`misc_scripts/031_Traits.lua` reads TRAIT LIST KNOWN and answers `ataxia_assessFree()` /
`ataxia_contemplateFree()`; an unread trait list answers no. For EVERY class it wraps `send` once:
`ataxia_traitFilter` removes each whole two-word `assess <x>` / `contemplate <x>` command whose
trait we lack (split on our separator and on `;`, a `queue ...` prefix kept, an empty command not
sent). So an offense may keep writing ASSESS into its rounds; it simply does not leave the package.
Read the target's health some other way when it matters. To send one on purpose (the `assess`
alias), call `ataxia_rawSend`. Mnemosyne's "boon contemplate <name>" is three words and passes.

### Pitfall: two triggers on one party line run the action twice (v4.7.456)
`highlighting/011_Party_Leader` had the same four patterns as `party_targetting/002`, and both ran
`t NAME`, so every leader call switched target twice and, through `partyrelay`, said the target back
to the party. Before adding a trigger, grep for one on the same line (the same rule as the cure
triggers in memory affliction-tracking.md).

### Pitfall: a second trigger on a line reads the state the first one already changed (v4.7.718)
Magi's dissonance counter (`magi_offense_tracking/042`) asked V3 whether the target still held another
goldenseal affliction when he ate plumbum. But `herbs/002` matches the same eat line, runs first in tree
order, and had already removed the cured affliction. So the guard saw nothing left and wiped the count.
A new trigger on a line that another trigger also handles must read the state from BEFORE that trigger
ran: for an eat, `ataxiaTemp.lastRandomCure.before`. Its test must run both real triggers in their tree
order (`docs/reviews/rca-magi-adaptive-2026-12-17.md`, fault 1).
The same with the Serpent flay (2026-12-21): 010 tested beliefs that 400 and `serpent/003` had cleared on the
line before, so every flay called "Rebounding Down" and "Shield Down". The trigger on the strip line now makes the
call itself; a stamp for 010 to read lost each strip that no second-assault line follows.

### A shield that rose is not a shield that blocks (v4.7.506)
The last stand shields at critical health and holds every attack until 70%. It trusted the shield
because no shield-break line came. A manifested nightmare (Mnemosyne, death 2026-11-20,
`kb/raw/logs/2026-11-20_mnemosyne-nightmare-death.txt`) never prints one: 3413 psychic, 1001
cutting, three colds of 2755-2925 and the killing 1659 psychic landed with the shield up, while the
stand waited for 70%. The game line that proves a shield fails is a `Health lost:` line while it is
up. `ataxiaBasher_lastStandHit` (`basher/001`) counts two blockable ones, ends the stand and bars
shields in that room. **Rule:** a defence that the game confirms up is not confirmed to work. Look
for the line that proves it fails, and do not wait for a line the game may never send.

### A defence judged on one attacker is judged on the wrong unit (v4.7.514)
v4.7.506 ended the last stand on two hits through the shield. In the oryx death (2026-11-24) those
hits were the oryx's, while the shield was blocking the rattlesnake ("hurls itself against your
shield in a futile attempt"); ending the stand dropped the shield and the rattlesnake's trips
landed. The same death had the one-retreat rule hold us below one oryx charge, and the swarm's
"leaving the moment we are free" promise contradicted by the free prompt. **Rule:** weigh a
defence's failure against its successes in the same room, per attacker; and an echo that promises
a later action asks the same reader that later action asks (`ataxiaBasher_lastStandHit`,
`S._retreatBlock`, `S._spentExemption`).

### A defence that works is evidence too: learn whom it stops (v4.7.519)
v4.7.486-514 learned only failures: a shield-break line, hits through the shield. In the 2026-11-24
log (`kb/raw/live/mnemosyne-shield-safe-mobs_2026-11-24.txt`) a boar and a lion hit only the shield
for 6 s, and the stand still let go at 70% and our attack dropped it. **Rule:** count the game's
success line per attacker too (`ataxiaBasher.shieldRecord`, saved), and let a proven-harmless room
change the decision (shield, not retreat; hold to the recovery gate). Never lay one attacker's
failure on the whole room: one wrong mark bars a denizen for good (`ataxiaBasher_shieldHitWho`).

### Vitals read full under recklessness, so every HP gate is blind (v4.7.506)
The same death: the prompt and GMCP read 15696 HP while real health was about 2743, and the game
printed no `Health lost:` lines. The stand, the escape ladder and the flee check all read those
vitals, so none could fire until FITNESS cured it. SSC cured pacifism (bash set priority 3) before
recklessness (6). `ataxia_prioRecklessness` now raises it, and for 6 s after the cure the swarm may
make one more ground retreat at critical health (`mnemosyne/009`, `S._recklessReveal`). **Rule:**
an HP-gated safety needs a "my health reading is not trustworthy" state. While we hold an
affliction that hides health, cure it first. Facts: `kb/afflictions/README.md`, section 5.

### An affliction that cannot be cured hides health for the whole ripple; read health through the helper (2026-12-04)
The rule above assumed that the cure would come. In ripple 45 the affix Bravado ("You are
**perpetually** reckless ...") kept the prompt at 100% for 307 s, and we died three times. These are
the three failures:

1. **The parser missed the word.** `M._permanentAffsFrom` matched only "permanent <aff>", so the
   swarm held each recovery until "afflictions not clearing (recklessness)" (10 times, 114 s).
2. **The heal read the raw reading.** The Hot Springs heal said "health 100% is above 75%" while we
   burned.
3. **Raw reads bypassed the helper.** 17 health reads in 7 files of `basher/` and `mnemosyne/` read
   `ataxia.vitals.hpp` instead of `ataxiaBasher_safeHpp()`, so the numbness debt (v4.7.512) never
   reached them either.

**Rule:**

- Read every health decision through `ataxiaBasher_safeHp/safeHpp`, which apply the debt and the
  hidden-health estimate (`basher/018`). Before you add a health gate, grep
  `vitals\.hpp\|vitals\.hp[^p]` in `basher/` and `mnemosyne/`. Every hit must be a fallback after a
  helper.
- Read an affix's sentence for every word that means "forever", not only "permanent". Two affixes use no such word
  (2026-12-21: Apathetic "plagued with indifference", Rimewrought "Perpetual ice"), so also look at the raw wade record: an
  affliction gained with `GO!` and lost with the last kill is the affix's (`wholeRipple`, `mnemosyne/017`).
- A rule that waits for a `Health lost:` line (the hit and run's 4000 bar, the room rate) never
  fires under Bravado. Give it a trigger that needs no hit: v4.7.619 uses 10 s in the room
  (`S._hitRunApplies`, `mnemosyne/009`), after the third Bravado death fought one boss in place.

Facts: `kb/mechanics/mnemosyne-affixes.md`, "Bravado and Blazing".

---

### A record that only telemetry writes blinds the combat code (v4.7.511)

`M.onEffectsHeader` returned on `not M._inRun()`, and `_inRun()` is false without a tracker token,
which is the default install. So `M.history.affixes` was empty for those players, `M.hasAffix` was
always false, and the Prey retreat block and the Monk's Sanguine Restoration Inhibit never ran. A
test that writes `M.history.affixes` by hand cannot see this. **Rule:** state that combat code reads
is written with telemetry off; gate only the POST and the telemetry history. Grep `_inRun()` and
`_auto()` in a handler before a combat reader depends on what it writes.

---

### A raw split move whose refusal is gagged is a silent escape failure (v4.7.515)

The malagma death (2026-11-24): `queue addclear free stand;leap ne` queued only `stand` (Mudlet
splits `;`), so the leap went out raw, was refused off balance or held where a stun could eat it,
and every answer was deleted by a gag (`006_GAG` takes every `[System]` line and both "must regain"
refusals). Three sends in 8.7 s, nothing on screen, "the escape already under way has it", and the
5 s move timeout as the only detector. **Rule:** a command that must happen goes as ONE queue entry
(`ataxia_queueChain`, alias `lvmove`); anything that waits on it watches for its start with a short,
able-aware deadline (`S._checkMoveWatch`), never only a long timeout; and a gag must not be the only
reader of a refusal of our own critical command (`mnemosyne/114` says it while a move is watched).
Before you call a send "lost", count the answers a gag deleted.

### A curingset switch brings back that set's own defence list (v4.7.520)

2026-11-24: a Blademaster stopped the basher after a wade. The bash profile switched to `normal`,
which still held a Serpent defence list, and SSC sent `lipread`, `weaving` and `scales` on every
prompt. SSC keeps a defence list per curingset, and only `classDetect.switchCuringset` re-applied
ours: the bash profile on and off, `classDetect.resetToNormal` and the login switch did not. Five
sites send `curingset switch`; one was fixed and four were missed. **Rule:** every switch ends with
`ataxia_reapplyDefencePriorities` (`deffing/001`). Before you add a switch, `grep -rn "curingset
switch" src_new` and count the sites. Detail: `.claude/projects/defense/README.md`.

### An escape waits for equilibrium: nothing may spend it while an escape waits (2026-11-30)

Two deaths on 2026-11-30 (`kb/raw/live/dyissan_swarm_death_2026-11-30.txt`,
`kb/raw/live/tsoldasi_mystic_death_2026-11-30.txt`). In both, a last stand's `touch shield` was
queued and never rose. Senders that knew nothing of the escape took the equilibrium it waited for:
the class-cure heartbeat's raw `cast bloodboil` (3.12 s OURS), a swarm DIAGNOSE and trigger 348's
DIAGNOSE (0.78 s OURS), a stormhammer as a pull's hit (4.69 s OURS). Two `cq all` deleted the queued
shield: the panic tumble's, and trigger 348's. The bloodboil left no trace: `send(cmd, false)` prints
nothing, and its decision record folded into a twin 67 minutes older. **Rule:** every optional
equilibrium spender asks the one predicate `ataxia_escapeOwnsEq` (`mnemosyne/009`) before it sends.
No `cq all` goes out while a queued shield or move owns the moment. Every automatic send of a cure
echoes and writes a decision row. Before you add a sender of a spell, a cure or a DIAGNOSE, grep
`ataxia_escapeOwnsEq` and add the new sender to the table in
`.claude/projects/basher/05-safety-systems.md`, "Nothing spends the equilibrium while an escape
waits". Gate: `src_new/tests/test_swarm_death_2026_11_30.lua`.

### A yield to a path that cannot act is an attack (2026-11-30)

The Tsol'dasi death (`kb/raw/live/tsoldasi_mystic_death_2026-11-30.txt`, Magi, the explorer off).
The reflection stand saw a lethal hit and ENDED itself, handing the room to "the flee, the ladder or
the kite". The flee does not run in the tower; the disengage and the kite both refused with "the
explorer is off". Nobody took the room, so the class round attacked: 11 staffcasts from 39% to 13%,
each one with the reflection down. **Rule:** a guard that yields, ends or hands off asks first
whether the receiver can act NOW (`liveEscape` in `basher/017`; `K.movable`, `K.ladderLive` in
`mnemosyne/018`; `S._enabled`, `S._retreatBlock`, `ataxiaBasher_lastStandWanted`). When none can, it
keeps the room and says why ("nothing else can act"); a stand that stops must name who decides next.
Check each receiver's own gates, not its name: a step that "exists" can still need the explorer.
Gate: `src_new/tests/test_tsoldasi_death_2026_11_30.lua`.
The same shape, 2026-12-04 (v4.7.614, ripple 33, live profile): the Convocation brazier had one caller,
the explorer's tick, and the maintainer waded with the explorer off, so the boon was never used. A
feature the player expects in every mode needs a caller in every mode (`mnemosyne/008` `M.tryBrazier`:
the tick and the basher's room-clear point). Gate: `src_new/tests/test_mnem_brazier.lua`.
And its sequel (review 2026-12-04, HIGH): the new caller kept the explorer's per-room stamp, which only
a room change ended. The explorer always moves on; the basher stays, so a room gave one pull per ripple,
and the test the brief asked for asserted it. A new caller re-reads every stamp it inherits: what ends
it, and does that event come in the new mode? `docs/reviews/rca-brazier-2026-12-04.md`.

### The server has one `prioaff` slot, and the newest send wins (v4.7.559)

Two impales and a death on 2026-12-02 (`kb/raw/logs/ours/2026-12-02_104923_Harkon.log`, `kb/raw/logs/ours/2026-12-02_105932_Aegoth.log`). Every
anti-class handler tested "not paralysed" before it sent `curing prioaff asthma`, and every one was still wrong: GMCP sends one
event per affliction, so the handler ran on the asthma 0 ms before the paralysis of the same hit. Nothing took the slot back, and
the eating balance went to the asthma with the paralysis up. **Rule:** a guard that is read once is not a guard on a state that the
server keeps. When a send changes a server slot that stays (prioaff, a queue entry, a curingset), name who takes it back when the
guard turns false, and do it on the event that turns it. Keep one door for the slot. Detail: `.claude/projects/curing/README.md`.

### A count from a pattern list is only as good as the list (v4.7.559)

The class triggers named 6 of about 22 enemy attacks in the second fight of 2026-12-02, and 4 of 51 in the Grulk log of 2026-08-19
(v4.7.275). Nobody saw it, because a trigger that does not match prints nothing. The anti-class defences, the parry, the curing set
and the two-attacker count all read that one list. **Rule:** after a fight log is filed, list the rows with an enemy name and "you" that no
trigger matched, and add them, before you tune anything that reads the count. A row that names an attacker and proves no class goes
into `determine_class/032_Someone_Hit_Us`.

### The game's answer to our own command can rewrite the setting that says whose choice it was (v4.7.560)

The Priest rule (`Algedonic.priestMana`) switches SSC to mana first and must switch back later, but only when the switch was ours.
The first version asked `ataxia.settings.priohealth`: is the player's own choice health first? Our `curing priority mana` makes the
game print "Curing will now prioritise mana over health.", and trigger 720 writes `priohealth = false` on that row. So a moment after
our own switch, the setting said that the player wanted mana first, and the rule never switched back. The second version kept the
owner in session state, and a restart of Mudlet in the fight still left the player on mana first for good, because the setting is saved.
**Rule:** a setting that a game row writes cannot remember who asked. The handler of the row must know which answers are ours
(`Algedonic.sipAnswer`), so that the setting holds the player's choice and nothing else. Play the answer row through the real trigger in the test.
The third version kept the two apart, and then the player's own toggle (`hh`) was wrong: it flips the SAVED choice, which said "health" while the
server was on mana, so the key for health sent mana again and saved it. **Rule:** when a setting and the state of the server can differ, find every
reader of the setting, and let a toggle act on the state that the player sees. A command is done when the game answers it: a link that drops, and a
queue that holds it for 6 s, both broke a fixed time window. A reviewer found this with 4,000 random runs against a small model of the server.

### A rule in a class handler loses to the prompt heartbeat (v4.7.560)

Two new rules put slickness (Magi) and diminished (Bard) into the one `prioaff` slot. Their tests called the handler and passed. In the whole
path `ataxia_preLockEscalate` runs on the next prompt, sees asthma with slickness, and sends asthma 0 ms later and then every 1.5 s. A reviewer
who ran `gotAff`, the prompt and the timers together found it. The same run showed that the herb stacks were counted after the handlers, so each
"two or more" rule was one event late. **Rule:** a test of a curing reaction drives the game's event and some prompts, and then asks which
affliction HOLDS the slot, not which one was sent. Run all short orders of the afflictions, not three chosen ones: the second version still let two
hurt limbs (Druid) and whispering madness (Occultist) change places with anorexia on every affliction. "Who is on us" is not "who hit us last": the first Priest rule changed the sip order each
second in a group fight.

### A new state that the code knows has readers written before it (2026-12-21, death 2026-12-18 13:40:34)

The advice said LEAVE; the heartbeat, written before the advice existed, kept the one herb order on asthma, and seven moves were refused as
paralysed. The first fix passed `yields = true` to `ataxia_prioAff` and changed nothing: the OLDER asthma order in the slot was still marked "does
not yield". **Rule:** when the code learns a new fact ("we must leave"), grep what else decides on the same resource and ask each whether the
fact changes its answer; put the rule in the ONE door of that resource, not in one caller (the review found three class handlers that still
ordered asthma); and test a changed `yields` with the old order already in the slot. `docs/reviews/rca-leave-paralysis-2026-12-21.md`.

### `send()` does not run an alias (v4.7.560)

`send("cq all;goto 11090")` was our answer to a Druid's EMBRACE until v4.7.560. `goto` is an alias of the mapper, and
`send` writes to the game and does not look at aliases. So the only effect was `cq all`: it cleared our own attack. Nobody saw it,
because a run that does not start looks like a run that was not needed. **Rule:** to walk, call `mmp.gotoRoom(num)`. To use an
alias, call `expandAlias`. A reaction to a rare event needs a test that looks at its effect, not at its send.

### A bystander's row proves the action, not its effect (v4.7.563)

A target can apply a salve while a restoration still runs. The game spends it, cures nothing, and shows us the ordinary row. Our tracker took
each such row as a cure, cleared the limb and cancelled the restoration timer, so one false salve removed afflictions and breaks that were still there.
**Rule:** before a third-person row changes a belief, ask if the same row can come without the effect: a salve inside a restoration, an eat with
nothing to cure, a strike into a reflection. If it can, look for what the bystander DOES know (here: the time since the first salve) and change the belief by how
often the row was real in the logs. Count first: our first idea, "a second row under 0.6 s is false", would have been wrong in each case that we can check,
because the network delivers rows in bursts.

### A tower flag ends at every way out of the tower, not only at the run's end (2026-12-16)

The boon flags were cleared at the run start and at the confirmed run end. WADE STILL then WADE LEAVE is a way out with no end line
(`The Mnemosyne relinquishes memory's grip upon you.`), so in Tasur'ke the basher danced Hawkstep for "the ripple-25 floor" and flicked
for "the Warmarch boon" (the Bard record of 2026-12-16, decisions 2564-2565). The two clears were also two hand-written lists that differed.
**Rule:** a state that is true only in a place is cleared where we LEAVE the place (`ataxiaBasher_mnemLeft`, the one way out), from ONE
list (`M.clearTowerFlags`: `M.TOWER_FLAGS` + `M.BOON_FLAGS`). Ask of every exit, not only the normal one: a pause, a death, a disconnect.
Gate: `test_bard_songstep_2026_12_15.lua`, "every flag a boon line raises is on the one list".

### A wipe at load needs a list of what must survive it (v4.7.564)

`_clearStaleRun` (v4.7.299) empties the whole of `M.run` on load, because a saved ripple or boss is a wrong belief in the next session. The pause flag
was in the same table, and it is the one fact that exists FOR the next session. So each WADE STILL that a restart followed started a new run: one climb was stored as
three, and each reader of "this run's claims" (conflicts, immunities, permanent afflictions, the advisor) began from nothing. No test failed: one test even asked that
the flag be empty after the wipe. Nobody saw it for 265 releases, because an empty list gives no error, only fewer warnings.
**Rule:** when you wipe a table, ask of each field "who needs this after a restart?", and keep that one elsewhere. When a list can be empty for two reasons (we hold nothing; we
forgot), compare it with the game's own list at the first chance. The proof here was on the maintainer's screen: 41 rows from the game, and "1/3" from us 20 rows below.

### A row that is read a second time must undo everything that the first reading started (v4.7.563)

A salve row starts as "probably a restoration", and the next row can show that it was a mending. The correction gave back the salve balance and
the affliction, but three timers of the first reading still ran: the one for the limbs, the one for the head (trigger 392) and the limb counter's own.
Each of them reported a limb as restored that was still broken, 4 s later. Three reviews found them, one timer at a time.
**Rule:** when a guess can be taken back, list what it started (timers, flags, counters in ANOTHER module) and end all of it in the one place that takes it back.
The same list is the test: one case for each entry.

### A model that leaves out one rule of the game can give the opposite answer (v4.7.563)

The first model of the Serpent's hypnosis chain let a DSTAB go out while equilibrium was down, because our own finding said so. It gave a true lock in 69 of 100 fights with
each step IN FRONT of the attack. Our own log (`kb/raw/logs/ours/2026-11-11_102108_Mizik.log`:7000-7004) has the game's answer: the DSTAB "was added to your equilibrium queue".
With that rule in the model the same order gives 0 to 18, worse than no chain (29), and the steps AFTER the attack give 34 to 64. No reviewer saw it, because the code did what the model said.
**Rule:** before a model decides a design, write down each rule of the game that it uses, and find for each one a raw row that shows it, or a row that shows the opposite.
A cost that nobody knows gets several guesses, and the design must be the best one for all of them.
The same holds for the line that the model does not see: its round was "attack + step", and the real one has six to eight pieces. With equilibrium down the game holds about five refused
commands and drops the rest, so "g body" and "g gold" pushed the DSTAB out. Our test had an empty prefix and passed. **Test a round with the real prefix, and count its pieces.**

### A plan from a good player is a hypothesis about each of its parts (v4.7.563)

Our hypnosis mode, and the finding that asked for more hypnosis, had three suggestions before the snap. In the model the plan with ONE word gave a
true lock by 30 s in 53 to 64 of 100 fights, with two words 52 to 57 and with three 25 to 49, because each more word holds the snap back by one round. A second idea
(more lobelia to hide the hypochondria) gave nothing. **Rule:** when the clocks are measured (`kb/mechanics/clocks.md`), run the smallest version of a plan, then add one
part at a time, and keep a part only when it earns its place. Write down that it is a model, and what the first live fight must log.

### A test behind a broader branch never runs (v4.7.563)

The Sentinel's WRENCH does damage by our bleeding, and it needs us impaled, so prone. The rule that cures haemophilia stood in an `elseif` behind
`if prone`, so it was silent in the one state where it counts. Its test called it without prone, and passed. **Rule:** for each branch of a
handler, write the state of the KILL that it stops, with everything else that is true in that moment, and see that the branch runs in that state.

### A flag that becomes a count makes every plain truth test true at 0 (v4.7.563)

The Fire Lord's brand was a flag and is now a stacking affliction, so our table holds a number, and 0 when it is gone. `if ataxia.afflictions.kkractlebrand then`
in `balances/003_Sip_Gained` was right for the flag. With the count it is true for ever, because 0 is true in Lua: the trigger would have sent `sip health` at each elixir balance for
the rest of the session. A census of every reader found it (422 rows, by an outside model, checked by a script). **Rule:** when a value changes its type, list every
reader of the name in scripts, triggers and aliases before the change, and use `affed("name")` for an affliction that can be counted.

### A command past its time limit still runs (v4.7.563)

Three commands of this job (two from subagents) gave `python -` an empty or a nested heredoc. Python then waited or looped without end, the tool call returned at its time limit, and
the process kept one processor core for 2 to 3 hours and kept three worktrees locked. The maintainer had to report it. **Rule:** `CLAUDE.md`, Rule C: write Python to a file and run it with
`</dev/null` and `timeout`, look for what still runs after a time limit, and end a job with a look at your own processes, temp folders and worktrees.

### `x ~= y and x > y or <tie-break>` is no order, and `table.sort` then reads past the end (v4.7.580)

The wade log sorted its damage rows by the sum and, for equal sums, by the name: `a[4] ~= b[4] and a[4] > b[4] or names(a) < names(b)`. When the first sum is
SMALLER, the `and` is false and the line falls through to the names, so `a` comes before `b` and `b` before `a`. Lua 5.1 answers with
"invalid order function for sorting" or, as here, gives the function a nil ("attempt to index local 'b'"), and only for some inputs: the tests had two
rows, the live ripple had a dozen. The recorder also stopped for the whole session at its first fault, so one bad line lost nine ripples. **Rules:**
(1) write `if a.x ~= b.x then return a.x > b.x end return <tie-break>`. (2) Test a sort with many rows in which the two keys disagree, and check the order, not only that it
runs. (3) A guard that switches a recorder off for good must be as rare as the damage it prevents: allow some faults, and say each one.

### The default install is a different program from ours (v4.7.568)

The tutorial had to be true for a player who is not Leviticus, so each command it teaches was followed through the code with that
player's state: no tracker token, no artefacts, no city, an empty target list, no mapper. That reading found about twenty faults, and
no test or fight of ours could show one. With no token a run was never tracked, so the depth was 0 for the whole climb, hit and run
never started and the boon advisor judged each boon as if none was held. Each indoor pull sent `point bracers417868 <dir>`, a refused command.
F1 in a new area did nothing and gave no reason. `bash threshold` set a number that nobody read. `ataxia setup guide` named
commands that did not exist. The flee from a player walked everybody to Mhaldor. Then two fresh readers checked the finished lessons against the
code and found about thirty wrong statements under a green gate. **Rules:** (1) a player's item, city or name is a
question in `misc_scripts/038_Own_Items.lua`, never a constant. (2) Read a new gate with the shipped defaults: reporting off, no
list, no artefact. (3) A text that tells a player what to type is checked by a machine (`tools/tutorial_pages.py --check`). That proves that the
command exists, not that it does what the sentence says: a reader who did not write it checks each sentence. (4) A test profile is a
stranger, and a file that needs the maintainer's items says so.
**The second walk, 2026-12-24, found as many again.** The first one looked for item ids. What it missed had no digits: the NAMES of his defence profiles in the login, his
city in four combat decisions (a Monk of another city never dispatched a Mhaldorian), his clans, his tutor, his `config` lines, and triggers that answer the
game by themselves. **Rules:** (5) run the whole login, install and first hunt for each class with an empty profile and read EVERY command that goes
out; a grep finds only the form you thought of. (6) What a player can lack (a pet, a skill, an item) is asked for a bounded number of times,
then said once. (7) Break back each change by itself: 38 of 119 code changes had no test while the test file was green. (8) "Something else answers that line"
is a claim about a trigger that RUNS: read `isActive` of each parent too. The first fix took CONFIG PAGELENGTH away and trusted triggers 752 and 756, which stand under a
switched-off parent (750): each `locate` of another player would have waited for ever (`docs/reviews/rca-new-player-2026-12-24.md`).
**The review found six more kinds that no walk shows**, because a walk follows what the player does and reads what goes out: a row that ANOTHER player causes (a tell "Locate X"
cleared the queue), the author's words on a party channel, a gag that eats somebody's city channel, a list in the save that each login fills again, a pattern with one
named weapon (nothing happens, and nothing says so), a pull at an ally. **Rules:** (9) for each trigger ask who can cause the row, and for each text whose words they are.
(10) A gate names each excused file with its count, and is tried on bad lines of every spelling before it is trusted.
**Play the ROW through the whole package, not the function (the third round).** A snap of the fingers was reported HIGH from a probe that called the trigger's function: "the next round goes at the player". In the package another reader of the
same row turns the basher off first. A stranger's class line was reported LOW, "a wrong class in a table", and the package walked us home from the hunt. **Rule:** (11) a severity is what the whole package does with the game's row, so measure it there before you pass it on.
(13) A sentence such as "an attacker's next line says you" is a claim about every class: count it for each class in `kb/raw/logs` before the code leans on it (a Psion's class rows never do).
(12) A gate that looks for spellings is passed by the next spelling, also after its repair (twice here). Count every occurrence and keep a list with the number for each file.

### A bound counts the goal, not the step before it (v4.7.820)

The call of a lost mount stopped after two calls "that brought no mount". The owl came each time, the counter was cleared, and with `curing usevault no` nobody got into the saddle: 18 calls in ten minutes (the reviewer's probe).
The goal was the saddle, so the bound counts that: an open call (`ataxiaTemp.mountCallOpen`) is ended by the vault line only. Ask of each retry limit: which success clears it, and can that success come while the goal does not?
The same call read a mount with an unknown id as lost while we rode it: absence is a loss only for a thing that we saw before.

### One reading, two questions: sort the readers before you change what it means (v4.7.819)

Font of Creation makes our mana our life, so `ataxia_effHpp` got the lower of health and mana. Its readers ask two questions: "how near is death" (an escape: right) and "how much health is missing" (a heal: wrong). The Monk would have
turned mana into health that was full. And the swarm's ladder never read that function (`hppFresh`). List the readers with `git grep`, sort them, and test one of each kind. `docs/reviews/rca-font-of-creation-2026-12-22.md`.

### A fact with two sources: one consumer moved to the good one, the others stayed (v4.7.594)

`explore.fromRoom` is written when a move is SENT. The lava code found out in v4.7.262 that this is wrong while a move waits, and it got `M._inbound()`, which reads the
arrival that the game confirmed. `S._backDir`, the way back of every retreat, kept the old field for 330 releases. A pull writes the field itself, so 21 of 24 emergencies in seven sessions
said "NO VALIDATED ROUTE" with a cleared room behind us. A comment in the code called this "NORMAL after a pull", and the last resort was built on top of it. The test fixture replaced
`_tacticalArm` with an empty function, so no test could see it. **Rules:** (1) when you write a better source for a fact, list each reader of the old one and move it, or write why not.
(2) A comment that explains why a fallback fires often is a fault report: count how often, and ask why. (3) A fixture that empties a function must not empty the one that writes the state under test.

### An analysis that has no record must say "not known", never "we had none" (v4.7.594)

The death analysis (a model that reads our facts) wrote that a build had no boon against followers. The wade held Maklak's Promise since ripple 28; the
death had no row in the database, so the list of boons was empty. An empty list reads like an answer. **Rule:** a tool that gives facts to a model names each fact
that it does NOT have (`not_recorded` in `tools/wade_death.py`), and the question says that what is not in the facts is not known.

### A state that the game sends again and again needs an OFF as well as an ON (v4.7.597)

WADE STATUS prints the affixes of the ripple after each `GO!`. Six triggers and one table switched an affix ON from its row, and only the end of the run switched it off, because
the first of them was written as "run-wide" and each next one copied its shape. Nobody had compared two lists. The damage-suppression affixes were the one
exception: their game text says "this ripple", so that handler did reset. So at ripple 32 the code believed in 24 affixes when three were up. No flight, no shield, no tree,
no retreat and a wait for 90% health after each room were all possible answers to an affix that was gone for ten ripples, and each one had its own correct reason in the log.
**Rules:** (1) when a block of the game is a full list, what is NOT in it is also a fact: take the old state away at the first line of the block. (2) Before you write how long a state lasts,
compare two captures. (3) When one member of a family is reset at another moment than the others, one of the two is wrong. (4) The recorder showed it in one query: one list for each ripple.

### An average hides a delay that crosses a clock (2026-12-03, Apostate)

A clumsy Apostate can lose the first curse of a DEADEYES. I advised the maintainer to put paralysis there, because I took it for the less valuable of the two, and I called the delay from
a paralysis "only about 0.3 s". The maintainer: "They put paralysis second so it slows down their offense to cure", and "if I can slow you down just .01 I may throw off your kill path". The
logs agree. A cure balance comes back at a fixed time, so a small delay is worth nothing in most rounds and a whole cure in some: the target ate two or more herbs in 23% of the rounds of
2.15 s or less, and in 67% of the rounds over 2.6 s. The median hid it (2.06 s in the rounds where the attacker cured a paralysis, 2.00 s in the others); the p90 did not (3.15 against 2.24 s).
**Rules:** (1) Judge a delay by the cures and the attacks that it lets in, and give the distribution (median, p90), never only the mean. (2) Ask which JOB a move does before you call it the
less valuable one: the second curse never fails, so the move that must land belongs there. (3) Count the order in the data before you write "they all do it". I said it of three
Apostates, and one of them did the opposite (10 of 14 rounds). The measurement: `kb/mechanics/foundations.md`, "Tempo".

### Two fixes of one release can cancel each other: test them in the state the client makes (2026-12-04, v4.7.602)

The review of v4.7.599 asked for two guards of the tower's run history: a floor (a history older than its archive goes on above the archive's highest run) and a backup guard (an older history
does not replace a newer `.bak`). Both were written in one sitting, each with its own passing test. Together they lost the open climb after a file sync: the floor raised the older file to the
run of the backup, and the guard then saw no older run. The guard's test built its history with a helper that never starts a climb, so its archive was empty and the floor never ran.
Two reviewers found it with a probe (`docs/reviews/rca-mnemosyne-history-2026-12-04.md`).
**Rules:** (1) When one change adds two guards on the same value, ask what the second does to the state that the first reads, and test them in one run. (2) Build a test's state through
the calls that the client makes (`_historyNewRun`, not a helper that writes the fields), or say why not. (3) A guard that reads its reference value late can be cancelled by any code that
runs before it: read the reference before anything changes the value.

### An echo in a deleted line's pass (2026-12-04, v4.7.603 and v4.7.608)

- **Incident.** Trigger 348 deletes its own line, and the "SHIELD HOLD ends" echo made in that trigger pass
  never showed (v4.7.603). Then the gag Denizen Clean-up 2 began to delete the fire elemental's scald and
  ablaze lines, whose triggers can print "DIAGNOSE held" in the same pass (v4.7.608).
- **Rule.** An echo that can be made in the pass of a game line that some trigger deletes (`deleteLine`,
  `deleteFull`) is printed after the pass: `tempTimer(0, function() ataxiaEcho(text) end)`. Build the text
  and set any throttle state before the timer. Examples: `proneHoldSay` (`ataxia/003`), `ataxiaBasher_cqDiagnose`
  and `ataxiaBasher_onConcentrateLine` (`basher/001`).
- **Test.** Reset `mock.active_timers`, call, expect no echo, run `mock.fire_timers()`, expect the echo.
  Not seen live: whether Mudlet keeps an echo made in the pass of a deleted line.

### A test that defines a global the client does not have hides a guard that always fails (2026-12-04, v4.7.617)

- **Incident.** `ataxia.bars.buildAll` and `resetPositions` refused unless a global `main` existed. Mudlet has no
  global `main` (a nil parent is the main window; the Limb Counter, Bonuses and chat already pass nil). Four test files
  of the release set `main = {}`, so each guard passed in the suite and `levibars on/off/<name>/reset` failed in every
  real profile. Found by a reviewer who read `type(main) == "nil"` in the live profile
  (`docs/reviews/rca-ui-look-stage2-2026-12-04.md`).
- **Rule.** A test sets only the globals that the client has. Before a guard such as `and main`, grep `src_new` for
  an assignment of that global: none means the guard always fails in Mudlet. A guard on a Mudlet-owned global that the
  client does not set is a fault, whatever the tests say. The tests of the six windows now run with `main = nil`.
- **Test.** The same release made a second miss of this family: `ataxia.bars.update()` was tested by a direct call, and its
  only caller sat inside `if ataxia.usegui ...`, which is false by default. Drive the real caller with the default
  settings (`test_ui_bars.lua`, "H2").

### A worktree branch made from `origin/main` tracks main: one Sync click pushes it (2026-12-04, v4.7.617)

- **Incident.** `git worktree add -b ui-look-stage2 ../lv-uilook2 origin/main` set the branch's upstream to
  `origin/main`. At 23:32:08Z the commit f75b119d reached `origin/main` (reflog: "update by push") while its review
  was still running; the review then found two HIGH defects. No session and no agent ran a push (the four other
  Achaea sessions replied; the agent transcripts have no push). The probable cause is the VS Code "Sync Changes"
  button on the worktree's row in Source Control, which pushes a branch to its upstream. NOT CONFIRMED.
- **Rule.** Make a worktree branch with `--no-track` (`git worktree add --no-track -b <name> ../lv-<name> origin/main`),
  or run `git branch --unset-upstream <name>` at once. Then nothing but `git push origin HEAD:main` sends it to main.
- **Check.** `git config branch.<name>.merge` prints nothing for a branch that tracks no upstream.

### A spec wired on one key only: `zz` had Two Handed, `sr` never did (2026-12-08)

- **Incident.** The maintainer: "Why dont we have a runewarden two handed group combat set up?" The 2H offence (v4.7.465)
  went onto `zz` (152) only. `sr` (154) kept its one Runewarden branch, Dual Blunt, so a Two Handed press of `sr` did
  nothing for six weeks (the `why` record: "sr has no route"). A group script for Runewarden (`dwc/003`) existed since 2026-02-12
  with no alias at all.
- **Rule.** A new class or spec route names which of the keys (`zz xx cc vv sr srr`) it takes and which it does not, in its
  class page. Grep the six aliases for the class before you close.
- **The same release found the stale health read.** A target switch resets `php` but not `ataxiaTemp.lastAssess`
  (`016_Targeting_Functions`, switchTarget), so a finisher that reads `lastAssess` alone can fire on the old target's
  number. `rw2h.healthKnown` and `magi.offense.targetHPKnown` check the name and the age; since 2026-12-18 (issue #179)
  the Infernal damage kill does too, as BISECT does, and so do the Depthswalker's MUTILATE and CULL (depthswalker/015,
  `targetHealth`); the Magi's `getTargetHP` fallback is deleted. No finisher reads the bare `php` or `targetHealth`. A new one calls `ataxia_targetHealthRead()` (class_things/008): the health, or nil and the reason.
  A heal of his that we see (sip, potash, VIGOUR, vitality) goes through `ataxia_targetHealthRaised(who, pct)` (ataxia/016): it raises HIS reading and leaves its time.
  A WRITER stamps the name and the time too: the hyena's trigger (703) wrote a bare number until then.

### Parity with a reference port inherits the reference's bugs (2026-12-08, v4.7.644 boon bands)

- **Incident.** The boon bands (014) matched the debate's Python reference on all 5,442 replayed screens, and a review
  still found two real faults that the Python had too: a bad verdict on band 1 gave no -1 (Obligate Carnivore's +1 won),
  and an AOE or empty category stayed in the inner points. A third (a weakness counted as a benefit) touched no screen.
  The trial's "one wade, one arm" also broke on orders of events that no single test walked (a reimport at the first
  screen, then a new run number).
- **Rule.** Parity proves the port, not the rule. Beside a parity fixture, test each rule of the spec in words on the
  real code path (the real scorer on a real boon text), and for state that must outlive a restart, walk each order of
  start, reload, resume and number change through the real 002/004/007 (`test_combo_progress.lua`, "one arm").

### The CI runner image can lose an apt package overnight (2026-12-10, v4.7.652)

The Build & Validate run of v4.7.652 failed in "Install Lua 5.1" with `E: Unable to locate package lua5.1`. Our code was not the cause: the runner image moved from version 20261129 to 20261207 (`ubuntu-26.04`), and its `apt-get update` fetched only the Microsoft package list. The run one hour before, on the older image, was green.
- **Install through `.github/scripts/install-lua51.sh`.** It tries apt, and if apt has no `lua5.1` it builds Lua 5.1.5 from lua.org, checked against its SHA-256. Both workflows (`build.yml`, `dmap.yml`) call it.
- **Read the runner image first** when an install step fails: `gh run view <id> --log | grep -m3 "Image: \|Version: "` for the red run and the last green run.

### `x and s:match(...)` keeps only the first capture (2026-12-11, v4.7.656)

`local dtype, pct = type(text) == "string" and text:match("All (%a+) damage you deal is reduced by (%d+)%%")`
gave `pct = nil` on every line: an expression with `and` or `or` is cut to ONE value, so the second capture of
the match is lost. The panel's damage-cut line then failed with "arithmetic on a nil value" (caught by its test
before the release). Rule: guard first, then match on its own line: `if type(text) == "string" then a, b =
text:match(...) end`. The same holds for `pcall(f)` and any call with more than one return value behind `and`/`or`.

### A missed boon screen turned the sweep's end into a basher stop (2026-12-14, v4.7.665)

The game changed "flickers of power that may aide you" to "...may aid you"; trigger 004 matched the old word as a
plain phrase and read no screen from then on. The explorer then reached the end of its sweep unpaused, and its
`_exploreStop` raised "basher disabled" in the tower: "Bashing finished", and the armour pried out three paragons.
- **A state the game ends (the ripple) is a pause, not a stop.** A stop in the tower fires every "basher disabled"
  listener (armour, curing, parry, swarm). Only the user, death, leaving the tower or a reload stop the explorer.
- **A listener of "basher disabled" holds inside the tower** (`ataxiaBasher.inMnemosyne`) and acts on "mnemosyne left".
- **When a trigger's whole job has gone quiet, count its records.** The wade journal had 0 `offer` rows against 2
  claims that day (101 against 107 the day before): that count found the changed word before any code was read.

### A clear of the free queue deleted the step after a kill (2026-12-14, v4.7.666)

- **A clear of the free queue deletes a waiting step: watch the game's queue lines, not only a timer (v4.7.666, 2026-12-14).**
  The gold trigger's `queue addclear free` took the sweep's step that waited for balance after a kill, and only the
  5 s move timeout noticed (211 of about 411 post-kill steps). `Added LVMOVE` without `Running queued ... LVMOVE`
  is a step that never ran, so a new step is no double step; but it goes back to the TICK, never straight out: a
  direct re-send skipped every hold, the lava gate, the pauses and the swarm (Gemini review of b9116afe). A
  non-attack line is `queue add` on its own queue, never `addclear free`, and bounded: the queue holds ten. Tests: `src_new/tests/test_explorer_downtime_2026_12_14.lua`.

### A small change on a proven path beats a rewrite of a survival path (2026-12-14, the lava crossing)

- **A small change on a proven path beats a rewrite of a survival path (2026-12-14).** The maintainer had to walk the
  sweep through a lava room by hand (`kb/raw/live/explorer_lava_manual_2026-12-14.txt`). What was missing was ONE
  decision: when to step in. The first answer rewrote the way OUT of lava (a watch, re-sends, a rotation of doors, new
  stop conditions) three times on the branch `lava-pass`; three Gemini reviews each found about six HIGH faults, new
  ones each time: standing in lava with nothing sent after a failed panic, the watch racing Roll Hide and Seclusion,
  a rotation into known lava, a last stand with no shield, the step watch walking back in, stale exits. The PM
  session abandoned it. What shipped adds the decision (`M._lavaCrossTick`, a gate before the step) and hands the
  onward door to the exit that already worked, through the plan it already read (`ataxiaTemp.mnemLavaPlan`).
  **Before you change how we leave a room that kills us, ask whether the fault is in the leaving or in the choice to
  enter.** A second review round that finds as many HIGH faults as the first says the design is wrong, not the
  details. The same day proved it once more: a "stay in lava while a health budget holds" was added to `M.onLava`
  itself (commit `4f795175`), the review found five HIGH faults in it (health read before the tick's vitals, no re-send
  after a refused exit, a recheck that cancelled a panic tumble, `M.roomLava()` true with no exit queued), and it was
  removed before release; `M.onLava` is main's, byte for byte (`07-explorer.md`, "DEFERRED: the lava budget").
  **A flag that other code reads as "X owns the move" (`M.roomLava()`) must stay true to that when you add a state
  where X sends nothing.** Tests: `src_new/tests/test_lava_crossing_2026_12_14.lua`.

### An open and close at each tick can stand still for seconds, and a quiet test does not show it (2026-12-15, the wade record)

- **Incident.** The fight log opened, wrote and closed its file every 2 s. A test of 4,000 writes said "4 ms at worst, so the file is not the cause". The same
  test minutes later, with other work on the machine, had one write of 8.8 s. Side by side for 20 s on each of two disks: open and close 136 of 67,145 writes over 10 ms,
  4 over 100 ms, the worst 4.7 s; a file that stays open, with a flush, 6 over 10 ms and the worst 0.081 s. The middle is the same for both.
- **Rule.** A file that the fight writes to stays open, and each tick ends in `flush()`. Measure the tail and not the middle, put both ways in ONE run, and do it while the machine works.
  Still open: the decision log (`034`) and the wade log (`020`) open and close at each write, in a folder that OneDrive copies.
- **Test.** `src_new/tests/test_wade_record.lua`, "writes at the tick and not on each line" (no `io.open` at a tick).

### A filter for private words starts from what may stay (2026-12-15, the wade record)

- **Incident.** The first filter listed the shapes of talk. A review found ten that it let through: a channel line with no quote, a voice with a comma, a masked speaker with an article,
  a wrapped line, a coloured link, a line closed as a prompt, `stand;tell ...`, `queue add free tell ...`, the game's own repeat of that command, our lag row. Two more came from our logs:
  `gawain meet me ...` (CONFIG NAMETELLS, a tell with no verb) and the list that TELLS prints.
- **Rule.** For words that may not be kept, list what MAY stay (eight fixed sentences with a quote), drop the rest, and count it. Hold a row in memory until the event that can name it has come.
  A second review found what the first rule had missed: a LIST has no shape at all (TELLS, MSG READ, news), so there the command that asks for it shuts the file, and the first prompt after it is no end:
  in a fight a blow and its prompt come before the answer. And the same words sat in a second store: the evidence of the proof collector.
  Compare letters only, so that a wrap or a colour does not matter. Then look for every second place that repeats the text: an answer of the game, a derived row, a log of another system.
- **Test.** `src_new/tests/test_wade_record.lua`, "no word that anybody says": fifteen shapes, each in ten orders, one forbidden word.

### The first thing after a command is not its answer (2026-12-15, the lag meter)

- **Incident.** `getNetworkLatency()` read 1.869 s on an idle client: it times a write against the next data of any kind. The obvious repair, the first line after our send, is wrong in the
  other direction: in our fight logs 6,400 of 17,003 came within 20 ms, less than the trip. The proof collector made the same mistake the same day: it took the lines after a raw `overhand` as
  its answer, and the game had only put the command in a queue.
- **Rule.** Time and prove a command by the line that names it. No such line: say so, and measure nothing. "... was added to your balance queue." means that it did not run; the run line is its start.
- **Test.** `test_wade_record.lua`, "the line that answers the command is timed"; `tools/test_live_proof.py`, "a send that the game put in a queue did not run".

### A state that one event puts back needs the same on every path of that event (2026-12-14, curing after a tower death)

- **A restore that hangs on one game line is missing on every other way to the same event.** Curing comes back on a normal rebirth (trigger 319,
  three lines). The tower's rebirth prints "You have 1 life remaining." and none of them, so a pause from before the death stayed, and the afflictions
  killed us 44 s later with no denizen near (2026-12-10 17:36:56). **Rule:** for each state that an event resets (a pause, a hold, a queue, a
  belief), list every line and every code path by which that event comes, and put the reset where they all meet (here `ataxiaBasher_onDeath`, above
  its early return for a basher that is off). The undo asks whose state it is: our own `curing off` at 0 health is ours to take back, a pause
  that the player typed after the rebirth is not. Tests: `src_new/tests/test_after_death_2026_12_14.lua`.

### What our install sends is not what the player has (2026-12-15, the clot line)

- **A setting of the game is read from the game, never from our own installer.** Install sends `curing clotat 30`, so three places took 30 for the
  number of every player. The maintainer's is 100. The explorer waited for a clot that nobody makes (107 waits, 544 s, in the two sessions of one day),
  and the end of one corruption wrote 30 over his setting for good. The right row was in two captures of ours (`kb/raw/live/`) for two months, and the
  sip line, four rows above it, was already read that way. **Rule:** a number that the player can change has one reader of the game's own line
  (`ataxia_curingStatusRow`, `basher/018`) and a safe start value; what we change for a while is put back to what stood before, not to a
  default. That number goes to disk before ours goes out: two reviews of the first fix found four ways to lose it (a restart, a reload, two in a
  row before the answer, a number typed meanwhile). When you fix one such row, read the rest of the block: which other rows does our code assume? Tests:
  `src_new/tests/test_hidden_health_2026_12_04.lua`, "the clot line".
- **State that must agree with the game over a link: write the game, not the cases.** Each reading of this code found new sequences that lost the number (four, then five). A model of
  the game with delays, drops, restarts and a fixed seed found the rest in minutes, also one that nobody read: after a package reload a timer of the OLD script sends, the
  NEW script's handler did not know that send as ours, and our 9999 became "the player's number". So a mark that an event handler reads belongs on `ataxiaTemp`,
  not in a file local. And judge hard: the model found the last fault only when "it was never known" had to be true (`src_new/tests/test_clot_line_game.lua`).
- **An "else" that names the smallest case hides the case you do not know.** Any crit word that we did not know was 2x, so the 128x tier was too,
  and the boon that gives it read as a loss. Count what you do not know as unknown (`R.critTier`, `mnemosyne/020`).

### A queued move is a decision of the past (2026-12-15, the stale panic tumble)

- **What waits in the game's queue runs on the reason of the moment it was sent.** A tumble queued at 72% ran 1.5 s later at 95%, three times in one
  ripple, and two of them were deaths: the move took 6.2 s of balance for a heal that we already had. The leg tumble of 2026-12-07 and 2026-12-10 was the same fault
  with another reason. **Rule:** a queued move whose reason can end before it runs has a check on every prompt until it runs, a way to take it
  back (`clearqueue <queue>`, never `cq all` over another owner's entry), an undo of EVERY state that its sender set, and an answer for the race
  where the game was first. Tests: `src_new/tests/test_panic_take_back_2026_12_15.lua`.
- **A strict proof can be false for a whole room.** `S._roomListProven` compares two stamps and needs the List after the Room.Info. In this recording the
  List came first, so it said "not proven" for 18 s. It is right for a rule that SILENCES an alarm when it fails open; a rule that needs it to act
  never acts. Look in a recording for the order before you build on it. **It was the rule for the whole tower (2026-12-21):** on a move the List
  comes 2-3 ms BEFORE the Room.Info in 822 of 823 room changes (OURS), so the stamp named the room we left and the count rule rarely ran.
  The Room.Info now claims it (`update_stuff/003` `ataxia_roomListClaim`); a test of the stamp drives the game's order of events
  (`src_new/tests/test_faster_sweep_2026_12_21.lua`), not a stamp written by hand.

### A denizen gives what an effect of the ripple gives, and its worst blow may not say "you" (2026-12-15, the denizen database)

- **What happened.** The first count said that a flame-scarred imp gives depression, retribution and shadowmadness in one blow of four. The maintainer: "You need to also account for the
  wade ongoing effects because they denizens may just be afflicting us due to those". It was Meldscorned: its own line stood in the block 257 of 257 times.
- And `denizen_deaths.py` asked for "you" or "your" in an attack line. A lesser water elemental "... sending a wave of freezing spray in all directions." has neither, so the blow that kills
  was missing from the record of the denizen, with no word about it.
- **Rule.** Before you credit an effect to the one who stands there, ask what else was on, and look for that thing's own line in the same block. Keep the raw observation with its context
  and judge it later; a filter at the reading cannot be undone. Count the damage that found no owner, and read the lines that stand before it.
- The outside review then found a third one: the log of a second death in a ripple also holds the first, and 18 of our 45 logs do: fights were counted twice, and each number looked better supported than it
  was. `denizen_deaths.py` had the cut and its comment; the new reader of the same files did not take it over. Read the old reader of a file before you write a second one.
- **Gate:** `tools/test_mob_db.py`, classes Affs, Owner and Death.

### A cure has a price, and the server pays it without asking (2026-12-15, Tenderised Flesh, three deaths in ripple 52)

- **SSC cures by priority, never by price.** Under a permanent tenderskin every salve cost 5.6% of our health, and SSC put out
  burning (under 1% a tick, every 10 s) after each tempest of flame: 14 salves in three deaths, and the first death was our
  own salve ("You have slain yourself."). **Rule:** when an affix or a boon gives a cure a cost, the curing rule compares
  that cost with what the affliction costs uncured, measured on the game's own lines, and parks the affliction until it
  pays (`mnemosyne/024_Tender_Salve`, `.claude/projects/curing/README.md`, "Burning under a permanent tenderskin"). SSC answers in
  0.1 s, so a rule that reacts to the hit is late: park BEFORE the hit. Tests: `src_new/tests/test_tender_salve_2026_12_15.lua`.
- **The bash guard dropped the only write that could help.** `ataxia_sendCuringPriority` drops stored writes on the bash set,
  and the tower holds that set for the whole wade, so no tower rule could ever change a priority. A guard that blocks a
  whole class of writes needs a door for the case it did not foresee, with its own restore value (`ataxia_bashSetSwap`).
- **A death line we did not know was no death.** "You have slain yourself." matched neither death trigger (407, mnemosyne/007),
  so nothing recorded the death, the explorer went on, and trigger 401 ("You have slain (\w+).") called "Slain yourself"
  to the party. When a new way to die appears, grep every trigger whose pattern starts like its line
  (`git grep -n "You have slain" -- src_new/triggers`). Tests: `src_new/tests/test_self_slain_2026_12_15.lua`.

### The defence list can hold two states that exclude each other (2026-12-15, Songstep)

- **The last one that LANDED is the state.** Under blackout GMCP added `hawkstep` and never removed `harrying`; the list held
  both dances for 55 minutes, the gate read `harrying` as up, and no dance was sent from ripple 15 to 25. **Rule:** for
  exclusive states (dances, stances, forms), keep the last one that landed (its Add or its fire line), not "is it in the
  list" (basher/002 `ataxiaBasher_bardDanceNow`). Test: `src_new/tests/test_bard_songstep_2026_12_15.lua`.
- **A raw command off balance is queued by the GAME, and the next round wipes it.** "dance harrying was added to your
  balance queue." then "[System]: All queued commands cleared.": 41 of 139 dances. A balance action sent raw in a round
  needs the rounds held until its line (basher/001 `ataxiaBasher_bardDanceWaiting`), the "`queue addclearfull` decides
  between a HOLD and a REPLAY" rule.
- **A name match on the first word fails on a short first word.** "the Imp Lord", "Dr. Kortoxian": the boss match took the
  first word and needed 4 letters, so neither was ever the boss (Wavedance, Death Stare, the legend deck). Take the first
  word of 4 letters or more (`ataxiaBasher_targetIsBoss`); grep every copy (`git grep -n 'match("\[%a\]+")'`).
- **Measure whether a projection predicts before it decides.** The first cut projected our health from the mob database at
  each room's entry and from heals over 10 s: 42 to 88 switches in the replay. `tools/songstep_report.py --projection` showed the
  database's entry projections of 4%/s and more were followed by a median dip of 0.7%/s, never 3%/s: heals met each room.
- **A reaction is not enough where a burst outruns it.** Below ripple 25 Hawkstep answers a fall of our health; at ripples
  25-28 the worst 2 s took 49-57% of our maximum health and no projection saw one coming, so there the safe state is held
  by rule (the ripple-25 floor, basher/002), and its cost is named (about 355 s a wade, the reviewer's estimate).

### An action the opponent loses costs him all it carries (2026-12-16, the rebounding razes)

**Incident.** The analysis of the Apostate death against Arcturus (Runewarden, dual cutting;
`<profile>/fightlogs/2026-12-16_085948_Arcturus.log`, not filed in git) said each raze of our rebounding cost him "a blade instead of a
venom". The maintainer corrected it: a raze costs him the whole blade, its damage, its venom and its limb hit. Counted
from the same log, his 22 razes were about 11,000 health (median blade 510, 151 hits), 22 venoms and up to 174% limb
damage that he never dealt. The analysis had all of those numbers and wrote the cost on one axis only, the axis it was
studying (the venom lock).

**Rule.** Count an action on every axis it carries: health damage, afflictions, limb damage, balance or equilibrium
time and stripped defences. Price a defence that forces a strip, an affliction that stops an attack (paralysis, prone,
broken arms) and an escape by everything the lost action would have done, measured from the log. A cost sentence with
no number is a hypothesis: compute it, or write "not measured". The opponent model (`tools/opponent_model.py`, from
2026-12-16) prints this as a table, "denied by our defences".

### One cure line, one cure charge (2026-12-16, V3 review)

**Incident.** A review read herbs/005 (branches V3 over the magnesium eat) and herbs/015 (erases slickness on a
magnesium eat) as two charges of one eat: one eat curing two afflictions. 015 was an AND trigger (`isMultiline: 'yes'`,
eat plus a quicksilver apply), so it did not fire on the eat alone; it was redundant with 005 and 013 and was deleted.
The eat proof of anorexia also sat in only some eat triggers until it got one path (`targetAteProofV3`, 008).
**Rule.** A target cure line has one trigger that charges it (a V3 cure call or an erase that is not the line's own
proof); a second handler only proves or times. Before you add a trigger on an eat, smoke or apply line, run the gate.
**Gate.** `tools/check_cure_lines.py` (CI `cure-lines`); an intended pair goes into its `ALLOW` with the reason.

### Absence is not a cure: a blocked hit is its own state (2026-12-18, the Serpent waste counter)

**Incident.** A review of the Serpent's adaptive class venom (ov-serpent, 2026-12-17) found that a venom that a shield or
rebounding stopped counted as "cured": the count read only whether the affliction was on the target at the next round, and a
blocked DSTAB never put it there. Three rounds into his shield and the class venom went behind the kelp pieces for nothing.
The census (`tools/blocked_hits_census.py`) found the same shape elsewhere: the group lock engine rested a piece after four
sends into a shield ("no line showed it land"); the DWC rebound undo (double_slash/007) used `erAff`, which raised a CURE event
for an attack that never landed and erased an affliction that he already had (a rebound one line later wiped a landed one);
the opponent model counted the rebound line's `rebounding` and the beam line's `shield` as afflictions he holds.
**Rule.** A landing, a block and a cure are three facts, each from its own game line. An affliction that is absent after our
send is "none" (we do not know), never "cured", unless a landing line came first: ask `ataxia_landed(who, aff, sentAt)`
(`ataxia/017`). A block line stamps with `ataxia_attackBlocked` and takes back the give of the hit line just before it; it
never calls `erAff` (that is a cure). A parry, a dodge or a reflection of an ally's attack prints the same words as ours:
only the line right after OUR hit line counts (the next-line link). Before a new counter of landings, wastes or stalls, read
the V3 README, "A blocked attack".
**The first build got "the next line" wrong (tier 1 review, `docs/reviews/rca-blocked-hits-2026-12-17.md`).** The link
watched the line after the line the give RAN on. A multiline trigger gives on its outcome line, so its link watched the
next attack's line; and a miss, the shield beam and a ward REPLACE the next attack's line, so blade 2's miss took back blade
1's landing. Every test had given on the hit line itself, in a round of one attack. **Rule.** A mechanism keyed to "the next
line" is tested with a give from a multiline trigger and with a round of two attacks; a line that replaces an attack line
(`inplace`) stamps and takes nothing back; a multiline trigger that gives calls `ataxia_outcomeLine` (the gate checks it).
The re-review found two more of the same kind: the line key read `getLineNumber()`, the CURSOR, which 11 triggers move
up a line before they give (key on `getLastLineNumber("main")`), and two multiline triggers whose last pattern IS the
hit line had been switched to no link. A mock that ignores `moveCursor`, and a harness that runs a body without its
real patterns, hid both: a test of a line-keyed mechanism runs the real body under a cursor that moves.
The third review found the next one: `getLastLineNumber("main")` grows during the pass with each "\n" we echo (a lock
echo between two gives split one line into two). The key is now a count of GAME lines that the first trigger of the
package advances; the harness echoes move the line number and the triggers run in `_groups.yaml` order (007 before 274).
**Rule.** Key "one game line" on a count of game lines, never on a window position that our own output can move.
**Gate.** `tools/blocked_hits_census.py --check` (CI `blocked-hits`): every block line that names us has a stamping trigger,
each row's kb/raw source holds its line, and every counter of a landing, a charge, a cure, a waste, a stall or a refusal has
a verdict.

### A curing set carries its own defence list (2026-12-16, the infernal set on a Bard)

**Incident.** The PM typed `curingset switch infernal` as a Bard. SSC keeps a defence list in each curingset, and that set
still held an Infernal list: groundwatch, selfishness, conjure, lipread, weaving and scales were sent at every prompt ("I cannot
fathom the meaning of ..."). The same fault was fixed for our own switchers in v4.7.520 (a Blademaster, `normal` with a Serpent
list); a switch by hand, or by a path that skips the re-apply, still brought it back.
**Rule.** A switch brings back whatever the set was last told. Do not guard each switcher: act on the game's own line (trigger 815)
for any switch that our code did not mark (`ataxia_expectSwitch`), and on the symptom (trigger 816, 3 unknown-defence lines in 2 s).
A new `curingset switch` send marks itself or ends in the re-apply.
**Gate.** `test_defence_list_switch_2026_12_16.lua` counts the send sites and their marks (8 marked, the install's return named).

### A finisher behind a lock gate never fires if the model's lock never holds (2026-12-16, the Magi forks)

**Incident.** Phase 1 of the adaptive Magi offense (`tools/sim/magi/`): five fork pickers waited for slickness (or the
whole focus lock) before their finisher (destroy, glaciate, the torso). Against the simulator's server-side curing a
cure lands 0.10 s after its affliction when the balance is free (`kb/sim/rules.json` ssc.delay.gain, a lag measured on
SERPENT logs), so the lock lasted about one stun and every gated fork ran the same damage cycle to the same 65 s. Phase 1
then wrote "no lock holds against SSC" as a finding; a blind challenge found it wrong for the Magi drill, where one bonk
in three kept FOCUS away for 6.5 s (phase 1b, `.claude/classes/magi.md` "The locks of the drill"). A second fault in the same run: the
adaptive picker cast the class-cure blocker (dehydrate for weariness, mudslide for prone) every round it was missing; SSC
took it off at once, and the picker lost against all seven classes with such a blocker (0-12%).

**Rule.** Before ranking finishers, trace one fight and check that the gate state is ever true at a round's start; a
fork that never reaches its own finisher is a copy of its fallback. A state the opponent cures in a tenth of a second
is not a gate: race it, or cast it where it costs a balance he needs (a cast at most every few seconds, and only when
the lock around it is up). And a model lag measured on one class is not a finding about another: name its source.

### A per-fight stamp that reset() keeps blocks the next fight (2026-12-16, the Magi destroy probe)

**Incident.** The adaptive Magi offense stamps its DESTROY probe (once in 6 s) and its convergence tries on
`magi.offense.state`. `magi.offense.reset()`, which a new target runs, did not clear them. The simulator, which restarts its
clock each fight, ran the shipped code (`tools/sim/magi` fork `now-adaptive`) and found every probe of the later fights
held back: 3 of 2,272 kills by destroy against 1,932 for the prototype with the same seeds. Live the stamp would only
expire, so no test of one fight saw it.

**Rule.** A stamp that a pick reads per target or per fight goes into `reset()` the day it is added. Run the shipped picker
in the simulator next to its prototype and diff the traces seed by seed (`magi_sim.py --forks` with both rows): the first
round that differs names the fault. Test: `test_magi_adaptive_2026_12_16.lua`, "a new target (reset) starts clean".
### A queue line sent before a clearing round is wiped by it (2026-12-17, the Apostate's Baalzadeen)

`apostate.dispatch` sent `queue prepend free summon baalzadeen` and, a moment later in the same press, the round as
`queue addclearfull freestand ...`. ADDCLEARFULL clears every queue, so the summon it had just prepended was gone, while the dispatcher's flag said it was
summoned. (Against Arcturus our Baalzadeen was gone for 108 s, the fight's analysis of 2026-12-16; whether this wipe caused it
is not shown.) Put a rider INTO the round (one alias through `ataxia_roundDeliver`), never as its own queue line before it.
Test: `src_new/tests/test_apostate_phase2_2026_12_17.lua`, "the Baalzadeen summon rides inside the round".

### A flag read under another name than its writers is always false (2026-12-17, the Apostate's daegger)

`apostate.needEliminate`, the venom gap and the opener read `apostate.state.daeggerhere`; triggers `apostate/009`, 010, 011, 016
and 020 write the GLOBAL `daeggerhere`, and nothing wrote the state field outside the tests (whose fixtures set it by hand). So
ELIMINATE and the puncture could never fire live, and every prone round summoned a daegger. Before reading a flag, grep its
WRITERS (`git grep -n "name ="`) and read the one they write; a test runs the real trigger body that writes it
(`src_new/tests/test_apostate_phase2_2026_12_17.lua`, "trigger 016's real body sets the flag that ELIMINATE reads").

### A blocker tested by its curse word is never held (2026-12-17, the Shaman's finish)

`getLockingAffliction()` returns the CURSE WORD we send (`plague`, `stupid`, `reckless`, `paralyse`) and
`getLockingAffliction("name")` the AFFLICTION (`voyria`, `stupidity`, ...); its no-database branch returned `paralyse` for
both until v4.7.747 (now `paralysis` for `"name"`). Shaman `computeStrategy` tested `hasAff(<the word>)`, which is never true for those four, so against a voyria class
or any unknown target a truelock never reached the finish (the solo simulator: 0 kills; `tools/sim/shaman`, fork
`fixclass`). Test a target's state with the affliction, send the word: `shamanOffense.classBlocker()` returns both, and
the engine (`G.BLOCKERS`) already drops the `paralyse` name. Test: `src_new/tests/test_shaman_wave_b2.lua`, "the class
blocker by its affliction".

### A bound on a wait must not be renewed by the retry that it bounds (2026-12-18, the Apostate's finish)

Three bounds never bit. TRAMPLE and VIVISECT stamped the time of EACH run, so a held key renewed the stamp and the 1 s wait for an
answer never ended: no miss was ever counted. The summon was a flag that only two game lines cleared, so one silent summon latched
it for the session. DEMON STRIP had no counter, and no trigger read its success line, so it went without end. For every "sent, waiting"
state ask: who ends it when the game says NOTHING, and does a second send move the clock? (The re-review the same day found the
first strip counter renewing its own wait: 121 strips in 30 s, MODEL. Test each bound with a held key, 0.25 s a press.) Keep the first time that has no answer
(`F.at = F.at or now()`), give a flag a time instead of true, and count only what ran and was neither blocked nor aimed at a target
who left. Tests: `src_new/tests/test_apostate_finish_2026_12_18.lua`, "a held key does not renew the wait" and the summon and strip cases.

### A simulated policy is not what shipped until the shipped code is simulated too (2026-12-17, the Bard's zz)

The Bard's phase 2 (v4.7.716) was written up as "the decision model (built in phase 2)", and its simulated policy
(`bard_sim.py` fork `adaptive`) killed 50-96% (MODEL). What shipped kept the old `dispatchOne` chain, which fires Sunset
whenever the head and an arm are prepped. A port of the shipped chain (fork `zz716`) killed 0-16% in the same model; the
gap was the Sunset's slot, not the dance or the leg preps (wave B1's ablation, `.claude/classes/bard.md`, "Kill routes
(all)"). When a simulator backs a build, port the code as built into the simulator as its own fork, and compare that,
not the policy you meant to build. The follow-up closed most of the gap one flag at a time (`zz_b2`: 36-95%, the step table in
bard.md): measure each step alone and taken out of the final, because two steps can each look small and matter together.

### A text rule that finds no affliction word is not a record that gives none (2026-12-17, the Blademaster's strikes)

The weapon-venom gap page (`kb/classes/venom-gaps.md`, from the threat matrix's text rule) listed asthma, anorexia and
slickness as Blademaster gaps for a thrown venom to fill. They are not: STRIKE THROAT, STOMACH and UNDERARM give them, and
our own strike triggers (`striking/003`-`005`) record them. The records say it in other words ("unable to breathe",
"unwilling to eat", "profuse degree of perspiration"), so the rule found NONE. The engine's class table said the same for
the same class (CLASS_GIVES: "paralysis" only), and the group simulator modelled every Blademaster ally as a damage seat.
Before a generated "gap" or "gives nothing" drives a build, read the class's records and its triggers for that affliction;
a give the rule misses goes into the generator with its quote (`tools/kb_venom_gaps.py` RECORD_GIVES, checked by `--check`).

### The room of a death can be the rebirth's room (2026-12-17, deaths of 2026-12-15 ripple 52)

- **A room's text can belong to the room before (2026-12-22).** Two steps in one packet (a hit and run's in, hit, out): GMCP is already at the second room
  when the first room's lines print. The ground runes of the swarm room were noted for the room next door; 24 of 817 rune rows in four wades stood under another title. A trigger that stores
  something of a room compares the title line above with `gmcp.Room.Info.name` first (`basher/002`, `ataxiaBasher_groundRunesSeen`).
- **GMCP comes before the text, also at a death.** At 11:56:25.825 the rebirth's `Room.Info` (67405, the ripple's start) came, then the
  last `Health lost:` line, then "You have slain yourself." at .826 (`src_new/tests/replay/scenarios/2026-12-15_115625.lua`). So
  `mnemosyne/023` remembered the START room as the room of the death, and the last hit was filed under it too. **Rule:** a record
  keyed to "the room where we died" reads the rooms of the hits BEFORE the death (`ataxiaTemp.attackHits`) and drops the rebirth's room
  once the rebirth is seen (023 `ataxia_deathRooms`, part 1). Test: `test_after_death_2026_12_14.lua`, "the live order of 11:56:25".
- **A look driven by vitals needs a pause and a second caller (v4.7.796).** The vitals of a packet come before its text: a sip of the
  server raised our mana before "You take a drink" took the balance down, and a look at that instant would send a second sip. And a quiet
  room sends no vitals at all: up to 11 s passed after "You may drink another health or mana elixir." (OURS). **Rule:** look 0.05 s after
  the event, and also at the game's line that makes the action possible (`mnemosyne/030` `M._waitSipSoon`, called by `balances/003`).
- **A replay whose anchor passes can still leave the live path seconds later.** The replay of 11:58:59 passed its anchor and then
  fought our own falcon and bear as company (no `ownDenizens` in the scenario), so the recovery never ended and the property under test
  failed for another reason than the death. Dump the replay's rows (`H.dump`) up to the moment under test and compare them with the
  death file before reading a property's result (`src_new/tests/replay/README.md`, "Our own creatures").

### Our clock decides what we send, never how a game line is read (2026-12-21, two saves taken for deaths)

- **A computed cooldown is a belief.** `S.deathHold` waited for the Righteous Fire line only when our hour said "ready". On 2026-12-19 the hour was
  wrong twice, so two saves were handled as deaths and the basher went off among the denizens. **Rule:** the line is held and judged whatever our clock says; the
  clock only chooses which proof is asked for (inside the hour: the game's line; outside: alive in the same room). `mnemosyne/009`, `h.needLine`.
- **A jump in health can be the game lying to us.** Recklessness shows 100%, and its own message came 3 ms AFTER the vitals. **Rule:** a reading that
  would start something waits 0.5 s and asks `ataxia_healthHidden()` again. "Alive" is no proof of a save either: a rebirth is alive too.
- **A lost move has a line that says why.** Hamstrung, 52 backflips were refused by a line no trigger read, and the watch sent the same verb again. **Rule:**
  read the reply to a lost move before you change a re-send, and change the cause (`mnemosyne/160`, `S._hamstrung`), not the verb in turn.
- **"It was started" is not "it works from there" (2026-12-21, review of v4.7.801).** The restart after a tower death called `M.exploreOn()`, and its test counted the calls. From the rebirth's room the real sweep had no step: the way down was walked, so it said ON, "grid swept", and stood. Two live logs showed it. **Rule:** a feature that ends in starting another system is tested with the REAL system, from the place and state it starts in, and the test reads what that system did. A setting that becomes the default is reviewed as a new release: its live checks were never done while it was off. `docs/reviews/rca-after-death-sweep-2026-12-21.md`.
- **Taking a timer down takes down what its end would have done.** The reader of that line called `M._disarmMove()`; the timer was the only way out of
  "pulling" and "reenter", so a refused jump stopped the sweep for good. The tests stubbed `_disarmMove`. **Rule:** who disarms a move also ends the
  state that waits for it (`S._moveCannotGo`), and the test runs the real 008 and looks again seconds later (`test_refused_jump_tactic_2026_12_21.lua`).
  Three more such waits were found by the next review, so one rule now asks what still carries the move (`S._endUncarried`); a new carrier goes there.

### A class moved to alias rounds must survive the slowed pick (2026-12-17, waves B2 and B3)
Every class put on `ROUND_DEFAULT_ALIAS` (ataxia/003) broke the slowed-round pick in a new way: under retardation a round sends
ONE command, the first that `ROUND_SLOW_SKIP` does not skip, and a preparation went instead of the attack (B2 Runewarden:
`battlefury`/`sizeup`; B3 Monk: `unwield all`, a slowed Tekura round never attacked; Dragon: `dragoncurse` first). Rule: run
EVERY round builder of the class through `roundSlowPick` in a test and assert the command sent is the attack (the class wave
brief, rule 2). Also: our own `queue addclear[full]` makes the game print "All queued commands cleared." about 60 ms later, so a
"cleared" handler must ignore our own clear (`ataxia_ownClearRecent`, ataxia/003): B3 Psion lost every group charge to it.

### A simulator that keeps one Lua state across fights must reset every per-fight state the code adds (2026-12-17, the Tekura build)

`tools/sim/tekura` loads the real `tekura/002` once and runs 100 fights in it. The new code kept two beliefs per target in
`tekura6.state` (`standSeen`, the stand we saw; `standWatch`): the harness reset the old fields but not these, so each
fight began with the last fight's stand. The route estimate then thought both routes too slow and the new code scored a
14% mean, against 49% once `SIM.start` cleared them. A table that changes by tens of points after a code change that
should move it by a few is the sign. When a change adds state to a picker that a simulator reuses, clear it in the harness
in the same change, and check one fight alone (`--trace --seed N`) against the same seed inside the table.
The same build found a second false result in its own logic: a stall detector that measures "no progress since the best
estimate" banned the route that had just come within one backbreaker, because the estimate rose when he stood; a rise is
a new attempt and must reset the baseline (`tekura6.pickRoute`).

### A function read as a value is always true (2026-12-17, the Antoninus spar)

`ataxia_curingSyncIdle` (`ataxia/010`) asked `if ataxiaDanger and ataxiaDanger.groupFight then`, and `groupFight` is a
FUNCTION (`misc_scripts/036`). From v4.7.713 the check said "a group fight" every time: no automatic curing sync and no
nightly refresh ran (live 2026-12-17: 9 sets pending, `SYNC WAIT -- 9 curing set(s)`). Its test set `ataxiaDanger = nil`,
so it never met the real shape. Call a predicate (`groupFight()`), and give a test the real module's shape, not nil.

### A stored fact about another player ages (2026-12-17, the Antoninus spar)

The NDB held Antoninus as a Runewarden from November; that night he was a Dragon. The target change switched to
`knights`; his HONOURS then wrote Dragon into the NDB, and nothing told the curing set. A class (any fact a player can
change) is stamped when seen (`classAt`, `classHow`), is a guess after a day, and every source goes through one writer
that also tells its readers (`classDetect.observeClass`; `.claude/projects/curing/README.md`, "A stored class ages").
Its review found the next trap: rank sources by grain as well as by kind and age. HONOURS and the API say "Monk", a staff
line says "Shikudo": a coarser source never replaces a finer one (`classDetect.SPEC_PARENT`). And a fix that turns on a
sender that never ran live (the curing sync) owes its guard every path that records a fight, not only the named states.

### A second slot picked from the first slot's list repeats its herb (2026-12-17, the lost kalmia + xentio rounds)

Every two-affliction round picked its second piece with the first piece's own order minus the first piece (`pickVenom(v1)`,
`selectSecondaryCurse(c1)`). That list is mostly ONE herb (xentio, kalmia, vernalius are all kelp), so the round sent asthma
beside clumsiness and one kelp eat chose which stayed: "50/50 to move onto the next logic" (the maintainer). The fix is a
rule every second slot asks (`ataxia_pairPick`, `affliction_tracking_core/007`; `kb/mechanics/foundations.md`, "Pair across
herbs"), and `tools/check_herb_pairs.py` for the pairs written as literals. **Fix every consumer**: the Serpent had four
second slots (`pickVenom`, `pickVenomRelapse`, the engine slot, the old group chain) and the Apostate three; the other classes
are a census row each (closed 2026-12-18: `kb/mechanics/foundations.md`, "The census of the other classes"). And simulate the rule before shipping it: "always another herb" looked like the maintainer's
words and lost half the kills against a victim who eats kelp first (MODEL). A pair rule is about the SET the target ends up
holding: a check that tests only the second slot lets the same pair through the other way round (`kalmia xentio`; the
review of 2026-12-17). And a rule that sounds strict can cost kills on one cure order only: run every order the simulator
has, and take a reading that loses to the maintainer with the numbers, not silently.

### A defence that gives way to paralysis never runs against a class that paralyses every hit (2026-12-17, the Veera spars)

`Algedonic.AntiPsion` put asthma first under a rising unweaving spirit only `and not a.paralysis`. Veera (Psion) gave
paralysis with nearly every weave, so we were paralysed 59% of the fight; the rule almost never ran, the asthma stood 34 s,
the spirit rose 4.0 s a level and FLURRY killed (`kb/combat/fights/2026-12-17_leviticus_serpent-vs-psion-veera_three-losses.md`).
Before a rule yields to paralysis, ask how often this opponent keeps paralysis on us: a yield is right when paralysis is the
bigger threat and comes now and then, wrong when it is the opponent's tempo. The same review found the other half: a kill
that is "not a route" for OUR offense (no certain kill) can still be the route that kills US.

### `type(t) == "table" and t[key]` is `false` when there is no table (2026-12-18, the leave advisor)

The first `ataxiaFightState.cfg` read a saved switch as `local v = type(t) == "table" and t[key]` and returned `v` when it was a
boolean. With no table at all, which is every save from before the release, `v` is `false`, so each default `true` came back as
"off" and the advisor was silent in the first replay of four fights that we lost, with no error. **Rule:** a reader of an optional saved switch tests the
table and the type of the value in one condition (`if type(t) == "table" and type(t[key]) == "boolean" then return t[key] end`),
and its test starts from settings without the table. A replay that says nothing is a finding about the reader first.
Test: `src_new/tests/test_fight_state.lua`, "a save from before this version".

### A hold that reads the start of a line holds nothing (2026-12-18, the leave key)

The first hold of `pvpleave` dropped a line that STARTED with a clear. Real rounds start with `wield`, send their parts as `queue add free
...`, or carry `;queue addclear` in the middle, so in 10 classes the attack left or the clear deleted our move, while a typed direction, a
DIAGNOSE and the automatic cures, which do start with a clear, were swallowed. Its test used two made-up lines. **Rule:** a filter on the send
wrapper judges each piece of a line and says what it does with an unknown one; its test presses every class and key with the real dispatcher
(`src_new/tests/test_press_echo_gate.lua`, "while `pvpleave` waits"); and the offence is stopped where the key enters, so that it keeps no record of
a round that never went. An automatic mover asks `ataxia_leaving()` first.

### Two processes that append to one file lose lines on Windows; a parallel CI test logs one file for each step (2026-12-18, `ci_local.py --jobs`)

The overlap test of `tools/test_ci_local.py` first had every fake step append its start and end to ONE log: with two steps at the
same time the "a end" row was missing. Give each process its own file. The same run showed that no CI step writes a file of the tree
(a before/after walk of every file's size and time, run alone, 115 steps), so `ci_steps.json` has no `alone` row; a step that
starts to write one must get `"alone": true` and a `why`. Some tests also fail when the temp folder is inside the repository
(wades-test, wade-raw-test, claim-test): never point TEMP into the tree to watch a step.

### UNWIELD needs no arm, WIELD needs both: a pair of commands where only the first can land (2026-12-21, v4.7.787)

The engage step sent `unwield left;unwield right;wield left longsword;wield right shield` with both arms broken. The first two landed, the others were
refused, and the game then refused 105 BISECTs in seven minutes. **Rule:** before a chain that first takes something away and then puts it
back, ask the condition of the SECOND half (`changeHands`, `genrunning/003`), and give the refusal that follows a handler (trigger 829).

### A count that we only take down ends at zero for good (2026-12-21, the legend deck)

A draw took a charge off our saved count, a refusal zeroed it, and only LDECK LIST put a charge back, which nobody sent. The cards were full in the game
and at 0 with us, so the layer drew nothing and gave no reason (v4.7.789). **Rule:** a saved count of something that comes back by itself needs a
source that raises it, asked by our code, and its age. The same release found the twin of "fix at one site": the LAST use of a card has another line than
the uses before it ("has been expended" for "may be used N more times"), and only the first confirmed the draw. When a line carries a number, ask what
the game prints at zero. Tests: `src_new/tests/test_mnem_ldeck.lua`, "LDECK LIST asked by us" and "the draw of the last charge is an answer".

### A replay at each prompt pays twice when the first one already ran (2026-12-21, the card draw)

"Replay until the line comes" was built for a queue that another round wipes. The draw's answer takes 0.01 to 0.46 s (OURS), the prompts come faster, and
the second send ran 0.15 s after the first: two charges of Xylthus for one bind (v4.7.789). **Rule:** a replay of something that costs a charge first waits
for its answer (`sentAt`, 1 s), and the round holds meanwhile, or the attack's `addclearfull` deletes it. The same review found two hidden askers at one
line (ELIXSUM and LDECK LIST): a reader that hides rows and answers a pager asks whether another one is open.

### The target's health is that of the denizen the game NAMES, not of `target` (2026-12-21, v4.7.794)

`gmcp.IRE.Target.Info` keeps the dead denizen's row for about 0.15 s after a kill, while `target` is already the next one: 42 rounds of one wade read it, and 24 of them were a DEVOUR or a BISECT at
full-health denizens (OURS, the count of a reviewer). `010_Prompt_Running` had asked the id since long; ten other readers had not. **Rule:** read the target's health only
through `ataxiaBasher_infoHp()` (basher/001): it compares the id and gives nil for "-1". A test that builds Info without an id cannot see this fault.

### A round rebuilt at each recovery re-sends what the game just refused (2026-12-21, v4.7.793)

With both arms broken the basher sent `open pack;put gold in pack;close pack;claw` at every recovery: 4 refusals a round, 236 in 2.2 hours (up to 5.9 a
second). **Rule:** a refusal line the game gave is a state (`ataxiaTemp.armsRefusedAt`); every command of a round that needs what it named waits for it, not
only the attack, and the retry is spaced (`ataxiaBasher_armsThrottle`). Keep the refusal alive by trying at the spacing: RESTORE reads it. The same log
showed a quiet that waits for a fight in a room where no denizen can be (`027`), and a fact the game printed on the line before (`[Curing]: VAULT 370833`) that
we asked the player to type (trigger 831): grep the line before a message of "unknown".

### A one-shot event handler at file scope multiplies, then is gone (2026-12-21, the logout save)

`registerAnonymousEventHandler(event, "name", true)` is not found again by its name: Mudlet wraps a one-shot in a new closure (5.1.2, `Other.lua`). So each reimport
added one, the first logout saved 6 times (2.2 s, OURS), all of them removed themselves, and the second logout of that Mudlet session saved nothing. **Rule:** a handler
that a script registers when it loads is given by NAME with no third argument; a one-shot belongs inside a function that waits for one event, with its id kept.
Test such a thing with Mudlet's own rules (`src_new/tests/mudlet_events.lua`): the mock keeps every handler and knows no one-shot, so it showed nothing.

### A hold that waits for what it holds back (2026-12-23, v4.7.844, the recovery's DIAGNOSE)

`ataxiaTemp.swarmHold` has two meanings: "a chain is queued, do not wipe it" and "we recover, do not attack". The recovery set it on every
tick and waited for a DIAGNOSE; the DIAGNOSE asked the queue rule, which read the flag in its first meaning and refused. Mostly only the
60 s cap ended it (8 of 12 waits of 17 s or more in five days of decision logs), each with a correct-looking row ("hold ... but a pull chain is queued").
**Rule:** when A waits for B, read each gate of B and ask if A itself sets it. **Find it in the logs:** full health, balance and
equilibrium up, no denizen, and the same `hold` row more than twice.

### A command that does nothing can hold a place (2026-12-21, v4.7.800, the idle commands)

`g body;g gold;stand;` in front of each round was refused about three times a round, so it looked free to drop. It also took the ONE queued place of a raw `;` chain: without it
the typed shield (`ts`) became the queued command, and the next attack press would have cleared it; the Depthswalker's wield would have waited while his reap went raw. **Rule:**
before you take a useless command out of a chain, ask what its POSITION does, and send each caller's round with the empty prefix (33 calls in 21 scripts, and two keys). The same
change had a parry written as `" ;parry "`, which was harmless only while something stood before it.
It also changed the DELIVERY: a round of one command goes raw, not as `lvfree`, and the Monk's `expect` read every raw line as "no run line will name it" and
charged each key press (found by the review). Grep the readers of `lastDelivered` too.

### A fault filter that names the start of a line lets the noise through too (2026-12-21, v4.7.800)

The press-echo gate let every "group holds" line through, because some are faults. So "group holds: balance 0", printed 80 times in one minute (OURS, the decision log of
2026-12-21), passed it. **Rule:** an exclusion in a gate names the whole text of the fault, never the prefix that the faults share with the ordinary answer.

### Two kinds of key in one table: never sort them with a plain `<` (2026-12-21, v4.7.803, room keys after dementia)

The ripple map keys a room by the game's number, and under dementia by a string, `"dr:x,y"`. A dementia that ends inside a ripple leaves both on
one map. The patrol sorted them together, Lua raised "attempt to compare string with number", and the tick died before it set the next one: the
hunt stood until the next ripple. The document said that "the whole sweep treats the key as opaque"; one sort and one `<` did not. A simulator
found it, no live log shows it.

**The rule:** a key that can have two types is compared only by a function that knows both (`roomKeyLess`, 008). When you add a second kind of key,
grep each `table.sort`, `<`, `tonumber` and `%d` that touches the table, and test with a map that holds both kinds.

### Run every body once: the errors that no test and no player reports (2026-12-22, v4.7.805)

A Lua error in an alias or a trigger is one line in a window that nobody reads in a fight, and the rest of the body is skipped. 192 bodies of v4.7.804
gave one: a name that nothing makes (`monk.shikudo`), a table that an earlier list fills (`ataxiaTemp.enemies` before ENEMIES), a denizen as target
(`target` is a number, so `target:title()` throws), a name the database does not hold, a capture that the pattern does not have (`matches[2]` nil).
Our tests did not see them, because each test makes what its file needs.

**The rule:** ask of each name in a body who makes it, and whether that ran in this session, for this class and with a denizen as target. State that a body
reads gets its shape at load. **And a default that you switch on needs what the old default never made:** `use.parry = true` at `atinstall` threw in each PvP
round, because only a login makes `ataxia.parrying` (found by the review, before the release).
**One shared state hides them.** The first form of the gate ran all bodies in one Lua state and said OK: an earlier body had made the table that a later
one needs (F12 before F11). A review ran them in reverse and found 30 more. So the gate now also starts each body from the login, gives it real vitals
and the handlers of the script headers, runs the prompt triggers, and names each body that it cannot run. **A gate that is green on its first day owes a
proof that it can be red: ask what its world has that a player's does not, and what it skips without a word.**
**Gate:** `tools/check_bodies.py` (CI steps `bodies`, `bodies-test`); `--all` before a release that touches many triggers. Real lines in real order:
`tools/replay_fights.py`; with `--against <tree of the last release>` it lists each command that the two versions send differently in our own fights.

### What Mudlet hands a trigger's body (2026-12-22, v4.7.805; `TTrigger.cpp` of 4.19.1; read again in 5.1.2, the same three rules)

- **An AND trigger (isMultiline) has no `matches`.** Mudlet fills `multimatches[pattern][capture]` only. Five bodies read `matches` there and did nothing: a warning before a
  jack-in-the-box, the Bard's broken arm of a front jab. Gate: `tools/check_bodies.py` fails on such a body.
- **A fire length on a trigger without children runs the body itself again** on each following line that does not match, with an empty `matches`. `002_Embedded` had 999:
  the line after the embed took the name of the Magi away. Set 0, unless the body is made for it (`008_Delete_Smileys` deletes 18 lines).
- **An ordinary trigger runs once for a line**, with the captures of the first pattern that matches. Two patterns on one line do not run it twice (an older comment said so).

A tool that plays Mudlet must have the same three rules, or it proves the wrong thing: both of ours filled `matches` until a review read the source.

### An import is a second load in a session that lives (2026-12-22, v4.7.807)

The maintainer imports each release into a running Mudlet: every script runs again over live tables. Three faults come from that, and no test had it.

- **An option that a command writes into its script's own `config` table is gone**, at the next import and at the next start. 23 options did this, some with
  "not saved" in a comment and none with a word to the player. A new option of that kind gets a row in `PATHS` of `misc_scripts/057_Kept_Settings.lua`
  and `ataxia_keepSetting(path)` in its command. Keep only what differs from the default: a saved copy of a default freezes it for that player.
- **A handler given as a closure is added again.** Mudlet finds a handler again only by its name. Register it by name, or keep the id on `ataxiaTemp` and kill it first.
- **What a session changed is not a default.** `sysInstallPackage` comes for every package: read defaults only right after our own scripts ran.

**Gate:** `tools/check_import.py` (CI steps `import`, `import-test`).

### A command that answers and does nothing (2026-12-22, v4.7.806)

An audit of every setup, config, basher and tower command asked three questions: what does it say, what does it store, and who reads that. About 40 of them failed. No test could see it, because the
tests asked whether the value was stored. The five shapes:

- **A writer without a reader.** `cbkey`, `aria bash`, `aconfig relay` and eight weapon slots stored a value that nothing read. Before you add a setting, grep for its reader; when you delete a reader, delete the command, the
  default, the help line and the panel row too.
- **Two halves of one switch.** The parry needed `settings.use.parry` and `slc.autoParry`; each command wrote one half and each sender asked for the other. Write ONE function that answers "is it on?", and let every sender and every panel call it.
- **A value that comes back.** A plain global is gone at the next start (`relay`); a "migration" without a mark puts the old value back at each look (`recoverat 75`); `x = x or default` and `AntiSylvan` overrule a stored `false`.
  A choice of the player is stored as `false`, never as `nil`, when `nil` means "the default".
- **A number that is not one.** `tonumber("40%")` is `nil`, and `nil` was the default 25. Parse, check the range, refuse, and only then store and say "set to".
- **`X and false or Y` is always Y, and `not X == Y` compares a boolean with Y.** Gate: `tools/check_orphans.py`, check 3.

A test of a command types it with its real alias and then asks the READER, not the stored value.

### One typed command runs every alias that matches (2026-12-22, v4.7.800 and v4.7.805)

Mudlet does not stop at the first alias. `tpr` emptied the party's target list and also switched the automatic parry off, because `^t?p(...|r)$` reads
it as "parry right". A Runewarden's `qll` was sent, and then an alias of another class wiped it with `queue addclear`. Neither gave an error.

**The rule:** a new alias must not match a command that another one takes. Make one pattern leave it (`(?!tpr$)`), or let each act for its own class.
**Gate:** `tools/check_alias_clash.py` (CI steps `alias-clash`, `alias-clash-test`); a reviewed pair is a row of `ALLOWED` with its reason.

### A comment that says "this also covers X" is not the caller that does it (2026-12-21, v4.7.803, the swarm's steps under dementia)

Two comments in the ripple map said that the dead reckoning counts "the swarm's tumbles and pulls". The function counts a step only when a flag was
set, and only the sweep's move set it. So under dementia each pull landed with the map still on the old room, the move watch called it lost and
sent it again, and we walked on. The tests ran the sweep's step only.

**The rule:** when a comment names who is covered, grep for each of them at the call site. When a token must be set before an event is believed, list
every sender of that event and test one of each kind.

### A word list in a pattern drops the row it does not know, without a word (2026-12-22, v4.7.813, the Lupus attacks after a restart)

The BOONS row trigger matched `common|uncommon|rare|epic|legendary|mythical`. The game wrote "divine" for a shrine's boons, so three rows matched nothing, no flag was set
and no error came: a whole part of the offence was off for the rest of the wade. The list also ended at a page break that nobody turned.

**The rule:** match the SHAPE of a row (name, number, word) and decide on the word in code, where an unknown word can be seen. When a list is read to restore state, ask: does it have a second page?

### GMCP vitals come only with other output: a wait must ask (2026-12-22, v4.7.813)

A wait that looked "at each vitals event" stood 11 s in an empty room, because an empty room sends none. Our stored health and mana were old, not low.

**The rule:** a wait for a value names who sends the value, and what happens when nobody does. Stamp the time of the last one and ask (`ql`, free) when it is old.

### A check that needs a fact must run when the fact arrives (2026-12-22, v4.7.823, the server's sip line at 30%)

A warning for a low `curing siphealth` ran at the wade's start and at the basher's start. In a new session the line is not known there; the game showed it 39 s later and nobody looked. Three wades and
six deaths ran with the server's sip off above 30% health.

**The rule:** put the check into the reader of the fact, beside the start of the situation. A test starts with nothing known, as a login does. A setting on the SERVER outlives a restart, an import and a
new wade: compare it with ours each time the game shows it, and when the right value is known and the send costs nothing, send it instead of a warning.

### What destroys and then rebuilds saves the parts first (2026-12-22, v4.7.827, the trait reset)

READ GRIMOIRE clears nine trait slots, and the first cut kept the list for the refill in a Lua closure: a lost link, a closed Mudlet or a
class change in the middle would have left nine empty slots, and the next reading of the list would have overwritten the only record of them.

**The rule:** write what the rebuild needs to the disk BEFORE the destroying command, and clear it only when the game shows that the rebuild
is whole. Keep one record for each thing that can be half built at the same time (here: each class; the first fix had one for all, and a second
class overwrote it). Then ask for each step: what if this is the last one that runs? A text that names a command is a claim: its test types
exactly that command. (`docs/reviews/rca-trait-reset-refill-2026-12-22.md`.)

### A helper that costs balance is judged by the damage of the room (2026-12-23, v4.7.830, two deaths to giant honey bees)

Uruz, dagaz, a falcon recall and a long swing were each right in a normal room, and each had been tested alone. In a room that took 18% of our health
a second they came one after the other, and in the last 15 s of each death we swung once or twice.

**The rule:** anything that takes balance or equilibrium in a fight and is not an attack or a way out asks `ataxiaBasher_roomRatePct()` first: does it give
back more than the seconds cost? A comment that says "free" needs a measurement: `falcon recall` was called free in three files and takes 2.97 s.
(`docs/reviews/rca-bee-deaths-2026-12-23.md`.)

### A rule made from one death is a hypothesis: measure it when the records exist (2026-12-23, v4.7.833, "the swarm follows every retreat")

One death in which a swarm followed each step gave a rule: after one follow, no way out for 45 s. It stood for 460 versions and was right about that death. 915 exits in our raw records say that the next exit is
followed in 18%, and 3 of 6 deaths in the hard rooms were under that rule or its twin ("we already left one room"), a 4th under Prey.

**The rule:** a guard that forbids a way out names its evidence and its number. When the records can answer, count what happened with and without it, with a control group (what the next seconds cost when we stayed), and
test the theory that you like before you build it: two of mine fell in the same hour. **And what the guard also held back comes free when you lift it:** the same latch had kept the panic tumble out of a two-room loop and off the door to the rest of the swarm. List each reader of a latch, and what each protects, before you lift it. (`docs/reviews/rca-deaths-below-50-2026-12-23.md`.)

### Two computers write one synced folder: the older program wins by the clock (2026-12-24, v4.7.845, the wade analysis)

The Mudlet profile lies in OneDrive. The desktop's scheduled task ran tools from before v4.7.809 (two days old, 35 releases) and wrote `insights.json` each morning over the laptop's newer one. Nothing failed: the file was
valid, only the fields that newer scores read were missing, and each score that lacks its number falls back without a word. It looked like a weak boon score, not like a lost file.

**The rule:** a file that more than one computer or version writes names the VERSION that made it, and a writer that finds a newer one leaves it alone. A guard in the new version cannot stop an old one, so
the first release that adds the guard also writes under a new name. A scheduled program brings itself up to date, or it is a second, older author.

### A test that sets the state by hand can pass while no real path ever sets it (2026-12-23, v4.7.833)

Two fixes of the deadly-room rule passed their tests and were open in the game: the tests wrote `S._fled` and `mnemWalkedOut` themselves, and the panic tumble never sets the first, a walk without Roll Hide
never the second. The re-check found it by going in through `S.onVitals`. **For a guard that reads a record, let the test make the record the way the game does (the retreat, the landing, the next prompt), and check that every
path that needs the guard also writes the record.** The same release: **a pause, a shield or a retreat is worth what it stops. Ask what the other side does meanwhile:** a boss alone follows, heals and hits through the shield.

### `send(x, nil)` is an error in Mudlet, and a mock that is kinder than the game hides it (2026-12-24, v4.7.846)

`ataxia_sendTattoo(cmd, echo)` ended with `send(left, echo)`. A caller that gave no `echo` passed a nil that is THERE, and Mudlet refuses it: "bad argument #2 type (showOnScreen as boolean is optional, got nil!)".
For 73 versions each tattoo that we touched ourselves died there, with the rest of its handler: no tree in a blackout, none against a phial lock, no shield at a Kill Alarm. The tests passed, because our `send` took anything.
The error stood three times in our own decision logs, and nobody read them for errors.

**The rule:** a wrapper around a Mudlet function hands an optional argument on only when it is there (`if echo == nil then send(x) else send(x, echo) end`, or `...`). The mock refuses what Mudlet refuses (`src_new/tests/mock_mudlet.lua`);
when the game's client answers with an error, teach the mock that error first. And a review of our logs starts with the rows `# lua error`.

### A new way out must be asked by every door that starts an escape, and each `cq all` can delete it (2026-12-24, v4.7.846)

The ride home was put first in `S.onVitals`. The basher's danger level and the tick reach the tumble by another door (`S.panicFirst`, `S._maybePanic`), so in a probe at 20% health the tumble went and the ride stayed unused; and four
places that clear the queue could delete a ride that waited in it. **The rule:** for a new escape, list the callers of the old one and every `cq all` that can run while the new one is queued. (`docs/reviews/rca-wade-846-2026-12-24.md`.)

### A name in capitals under `ataxia` is ours: the save must not win (2026-12-24, v4.7.847)

`ataxia` is saved with every table on it, also the ones that are code (`M.BOON_SEED`, `M.BOON_WEIGHTS`, `S.HIT_RUN_WAIT_MAX`: 126 names), and the merge at login put the saved copy over the new one. A profile that got a release before
its login went back to the old texts, weights and seconds, and saved them again. The tests saw nothing: they load a script and never a settings file. The first fix protected three tables one by one and named the others as "still exposed".

**The rule:** `oursStays` (001) keeps what the code has under a name in capitals. Give a constant of ours such a name and a player's setting never one. **And when a fix is a list of names, look for the rule behind the list.**

### A shared clock can hide what else it held (2026-12-24, v4.7.847)

The 2 s emergency clock also started after a refusal. Giving that stamp back was right, but the stamp had two silent uses: it made the tick heal in a quiet funnel room (`cooling`), and it kept rows from being written on every prompt. Before you
remove a stamp, grep each reader of it and ask what it does when the stamp is absent. The same holds for an ownership flag: "clear it at the landing" was the obvious fix and sent us out of a quiet room, because the flag also silenced
alarms that were still about the room we had left. Build the obvious fix as a break-back too: it showed the fault in one run.

### A refusal has more than one asker (2026-12-24, v4.7.847)

`Too much fury in a day is unhealthy!` came 11 times in 8 minutes. The round's keeper had a 30 s hold, but the descent check (`M._furyCheck`, mnemosyne/008) sent the same `fury on` with no hold at all. When the game refuses a command, grep
every sender of that command and let all of them read ONE hold function.

### A factor that is right for the group is wrong for a member that does not follow it (2026-12-24, v4.7.847)

The gaps of every denizen were scaled by the beat of all of them (3.0 s at ripple 5, 2.0 s at 30), but 20 kinds attack every 2.0 s or faster at both. Duke Semiro, measured at 2.03 s, stood in the table as 1.4 s. Before a group factor is applied, look for
members whose own numbers do not move with it; take the median of each kind first and look for two peaks. When a corrected number gets smaller for something that killed us, look in that death's own log and at each line that was
fitted to the old numbers: the 15% of `S._roomDeadly` would have let go of the very room that killed us at ripple 32 (it is 14.5% now).

### A boon text captured live is only as new as its date (2026-12-24, v4.7.847)

Spirit Rend was captured on 2026-09-02 and its cooldown was halved on 2026-09-18 (Changes 427): the code kept 60 s for three months. Bodybuilder's 3 health a kill stood in the code four months after it became 2. A later offer screen corrects
only the library, never a constant (`SPIRIT_REND_CD`, `C.BODYBUILDER`). Write the date of the text beside such a constant, and grep the constants when a news line names the boon.

### A folder that two computers sync has one reader function (2026-12-24, v4.7.847)

Two computers that write one file leave `<name>-<computer>.log` beside it, and every `glob` over the folder reads it as a second session: 6,076 decision rows of wade 216 were counted twice, and a count of stays was wrong the day before.
Seven sites each had their own glob. Take the list from `decision_import.logs_in` (decision logs) or `wade_raw.every_record` (raw records). Gate: `tools/test_decision_import.py`, `test_every_reader_takes_its_list_from_the_helper`.

### A row moved in docs/live-checks.md makes the class dossiers stale (2026-12-24)

`kb/classes/dossiers.json` cites rows of docs/live-checks.md by line number, so closing, adding or moving a row there (or a changed line count in `.claude/classes`) fails the CI steps `kb-dossiers` and `kb-dossiers-test`. Run
`tools/kb_dossiers.py` after the last such edit and commit its two files with it.

### A kept command text skips every gate of the rotation that built it (2026-12-24, v4.7.847)

The hit and run's way in replayed the last cycle's hit, so REAP, battlerage and FRENZY went out again on their cooldowns although every stamp was right: 84 of 483 entries carried an ability that the game refused, and 36 of the 38 with FRENZY did no
damage at all. When a text is replayed, ask its cooldowns and its rage again at the replay (`ataxiaBasher_refreshHit`). When a stamp looks wrong, first ask who built the round. The same shape in gowade: a blind "try the other form" must
stop once the game has named the form that it wants. Two more of the same text, found by its review: a choice by the target's health (DEVOUR at 15%) is stale in it too, and an ability whose fire line we do not read needs its stamp from the
replay itself, set when the hit is seen to run, not at the send (a lost entry goes again).

### A test that hands back a cleaned value needs its callers to take it (2026-12-24, v4.7.847)

`talkOf` answers with two values: "this is talk", and for a row that repeats our own command the row without the words. The new reader for gowade kept only the first, so "Added tell X ... to your eqbal queue" went into its record whole, under a note
that said "no chat". When you wrap a function that returns more than one value, pass each one on, and test the wrapper with the rows that need the second.

### "It decides on the first prompt" is a claim about the client: measure it, and ask at the round itself (2026-12-24, v4.7.848)

A decision that must come before the first attack was put into the handler of our vitals, because one reader found vitals before the attack in all but 8 of 2,139 arrivals. The decision logs said otherwise: of 72 rooms that the
count rule took, it decided first in 46 only. The tests passed, because they called the handler themselves; a replay of a real death, whose first prompt had no vitals before it, showed the plain attack going out. What must be true when a round is
built is asked where the round is built (`attackRound`), and the earlier handler is only the faster of two askers.

### A rule that prefers one way out must not take another away: compare old and new over all states (2026-12-24, v4.7.848)

A rule for a boss alone with us said "Roll Hide does not help here", and every reader of the boon believed it. In five states the tumble had been the only way out, and nothing was sent at 29% health. Each fix of a found state left another one open, until the rule chose
only the verb (step or tumble) and the boon stayed held for every other question. The tests had passed: they held the states that the author had thought of. `tools/escape_matrix.py` asks the version on main and this tree in 21,504 states and fails when a way out is lost. And the FIRST decision is not the test of a way out: that rule passed all 21,504 states and still left us beside a boss who came along, because five other rules (a pause, "the room we fled", "left alive", the
explorer's own bookkeeping, who asks first) were made for a tumble that nobody follows. So the tool also plays 640 sequences with a clock. Run it for each change in the escapes (`docs/reviews/rca-lone-boss-848-2026-12-24.md`).

### A spent budget needs a fallback that we can live through (2026-12-24, v4.7.849)

Three hit-and-run cycles without progress latched "fight that room in place" for the rest of the ripple. The budget was made against endless trips, and its fallback was the very thing that the trips were there to avoid: one round of that room was 65% of our health, and 8 ways in were 8 panics and a death. The counter had also been wrong
three times (it compared the target with the one of the room before; a target that was gone was no progress; a cycle that went in with no hit counted). When you write a limit, ask what happens after it in the state that it was made for, and give the latch a way back: here a flight from that room (`S._noteEscape`). `S._budgetSpent` asks whether we can stand in there at all. Its own first cut had the same fault once more: after the fourth budget it fell back to "in place". Read each branch of a new limit to its end.

### A death at 87% health is a rule of the game, not damage (2026-12-24, v4.7.849)

Two deaths at 88% and 84% health looked like one enormous blow, and every escape of ours reads health, so none of them could act. The killing line has a wording of its own ("... and you are wiped from Creation"), the same enemy's other 227 blows took 2,400, and our mana was under half: a denizen can copy a player's instant kill
(here the Priest's ABSOLVE). When a death comes from high health: (1) compare the last line with that denizen's other lines; (2) list every vital and affliction at the kill and at each blow that did not kill; (3) search `kb/raw/abadmin/` for the player ability with that condition; (4) give the condition its own guard, because no health line covers it.
What fed it was our own curing: the server's CLOT and FOCUS spend mana down to 45%, and a boon made each FOCUS cost 10%. A setting that is right for one enemy (45%) is the kill condition of another.
**A floor for a resource binds everybody who spends it.** The first cut held the server's curing at 56% mana, and a Monk's TRANSMUTE (down to 30%), a stormhammer (1,200) and a kept hit with an old `transmute 3480` still took it, in a second review. The wait for mana stood in one of three gates that lead back in: a recovery that ended on health alone landed beside him.
List the spenders (the server, our attacks for each class, what a kept command holds) and the gates (the way back in, the end of a recovery, a class's own kite, the next room) before you call such a rule done.

### A refusal needs an answer to "and then?" (2026-12-24, v4.7.854)

"He follows every retreat, so we fight here" was right, and it was the end of the thought: against a boss who outlasts us, fighting here is the death. Three rules each said a true "no" (a retreat does not shake him, this room is indoors, one drag forbids flying), and together they left nothing, with an open sky one step away.
When a rule closes a way out, name what is left in the state that it was made for, and look for it one room further than the place we stand in. The first cut of the answer was wrong in the same way: it asked for a boss ALONE with us, and in the second death a bear stood beside him. Play each death again, not only the one that gave the idea.

### Our own clear deletes what waits for balance: put it in the entry that follows (2026-12-24, v4.7.854)

`land` was sent, and the escape's `cq all` right behind it deleted it, because after a FLY the landing waits 2 s for the balance. 20 leaps were then refused in the air. Nothing failed loudly: the refusal had a line, and no trigger read it. A command that a later one needs belongs in the SAME queue entry in front of it (`stand/land/leap se`), not in a send of its own before a clear;
and a refusal that repeats 20 times is a line without a handler.

### A kept round needs a blow in it: ask what the round is for, not only whether each piece is still valid (2026-12-24, v4.7.859)

The hit and run sends the round of its pull again on each way in. Four releases taught it to leave out single pieces that belong to another moment: a battlerage on its cooldown, a breath that is spent, mana that is gone, a killing blow. A
Depthswalker's cash-in round passed all of them, because `chrono deteriorate <id>` looks like an attack, and it went in 12 times with nothing to cash in and no blow. A Psion's WEAVE SECONDSKIN and a Bard's dance passed them too, and the
Monk's form had an exception of its own. The question that covers all: is there still a blow at a denizen in this round? When you keep a command for later, write down what it is FOR, and test that.
**The first cut of that answer was wrong the other way, and the review found it:** "the text names no target, so it is no blow" also threw out a Magi's `elemental surge` and an Alchemist's `educe salt`, which hit everybody in the room, and
an int Monk's `kai choke`. So the answer is a list of what is KNOWN to hurt nobody (`ataxiaBasher_noBlow`, basher/001), and an unknown round stays a hit. Its tests had typed the rounds by hand; the test that counts takes ten rounds from the
real builders. A rule that judges the output of 25 builders is tested on what the builders make.
The same check found a second one of the kind "a line that fits is not a line that is ours": the landing line of the cash-in was the atrophy of our gear, seen while the class was played. Look for the line on ANOTHER class before you bind it
to an ability (`docs/reviews/rca-ready-depthswalker-2026-12-24.md`).

### A filter behind a shortest-path search throws the target away: give the search the filter (2026-12-24, v4.7.860)

The sweep asked the map for the shortest way to each room with new ground, and refused a way that led through a room that had panicked us twice. So the ground beyond it counted as out of reach. When nothing else was left, the second pass walked
through that very room, and the line said that no other room was free, although a longer way round it was open. `MAP.path` had taken a `blocked` test all the time (v4.7.605). A test on the one answer that a search gives says only that THIS answer is bad.
When a rule says "not through X", hand it to the search. The patrol had the same fault. No test had found it, because no map in the tests had a ring: draw the case with two ways.
**And a search with a new filter finds NEW ways: ask what is wrong with those.** The first cut found a way round over a door that the sweep had already given up on (`explore.failed`: a wall, the ice). The old search had never come to that door, so nothing told
it that the door does not work, and the sweep walked against it without end (39 steps in the review's probe). The marks of every refusal go into the filter, and the last search stays exactly the old one (`docs/reviews/rca-walked-door-2026-12-24.md`).

### A test world must start where the real one starts (2026-12-24, v4.7.860)

The look into the lava named each lava room by its cell on the map. All its tests passed, for their ripple began in a room of the grid. A real ripple begins in the holding room above it, which has only a way down, so the map counts its cells from the
room that we stand in, and each step gave the same room another name. Nothing that was kept by that name was found again: the line of one walk came at every step (live 2026-12-23), and with two lava rooms the sweep would have walked between them without
end. Two rules: a name that outlives a step is a number or a door, never a coordinate; and a test world copies the first room of the real one, not only its middle.

### "Walked" means "cleared" only until we die (2026-12-24, v4.7.860)

"A backtrack is over a known edge and needs no look" was right for 500 versions, because the sweep leaves only rooms that it has cleared. A death breaks that: we left enemies alive, they move, and on 2026-12-23 three of them stood behind the one door that we
had walked before; 18 s later we were dead again. The rule that asks for a deadly room had shipped the same day, and it asked only at new doors. For each flag that stands for a fact about the world (walked, cleared, safe, known), name the event that ends the fact, and let that event end the flag.

### Who takes the prompt takes its duties: list what the ordinary path asked, and answer each (2026-12-24, v4.7.860)

While the Magi kite runs, `S.onVitals` returns after `K.step`, the danger level answers `attack` and `ataxia_escapeOwnsEq` answers "nobody". That was right for the moves, and it silently switched off everything else that those three guarded: the
panic floor, the lone boss, the riders that wait for an escape, the hold on a lock cure, the pull's note. Each came back as its own fault, months apart, and a comment ("it never runs while dying fast") hid the worst. When a module says "I own
this now", write down every question that the path behind it would have asked, and give each an answer in the module: asked here too, or not needed because. The same for a RESET that it calls: what did that throw away that somebody still believes?
(`docs/reviews/rca-ready-magi-2026-12-24.md`)

### A merge without a conflict is not a merge without a fault: ask what each side's new record means for the other (2026-12-25, v4.7.861)

One branch opened doors that an older rule kept shut; main had meanwhile put the fact "some of them stayed behind that door" into a second record that only its own module read. Git joined the two without a word, and at a third of our health the
way out led from two denizens into five. A rule that LIFTS a refusal lifts everything that the refusal hid. List what it hid, and grep every record of the same fact (here `mnemLeftRooms`, `mnemWalkedOut`, `magiKiteRests`). A review of the
branch does not count for the merged state: compare the merged state with the last release over generated states. (`docs/reviews/rca-deaths-below-50-2026-12-23.md`, last part)

### A new value in a scale is a refusal where others compare with one number (2026-12-25, v4.7.860)

A rank 2 between "good door" and "no door" made ESCAPE refuse, because its caller asked `rank == 1`. Before you add a value to a scale, grep every comparison with it. A chooser and the caller that may refuse its choice ask ONE shared function,
or the choice is made and nothing goes out. (`docs/reviews/rca-ready-magi-2026-12-24.md`, last part)

### An answer of the game that we read can come in pages (2026-12-25, v4.7.861)

`CONFIG PAGELENGTH` is the player's own. A reader that ends at the first strange row ends at "[Type MORE", and between two pages the game prints a prompt and whatever happens in the fight. Any reader of a list needs both, and a test with a page
length of 10 (`ataxia_readPages` in misc_scripts/038, or `readLine` in ataxia/002).
