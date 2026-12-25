---
topic: balance-and-queueing
confidence: CONFIRMED (HELP 4.6 / 4.6.1)
sources:
  - kb/raw/help/4.6_equilibrium-and-balance.txt
  - kb/raw/help/4.6.1_queueing.txt
  - kb/raw/live/mnemosyne-tumble-back-in_2026-11-09.txt
last_verified: 2026-12-01
---

# Balance, equilibrium and the server queue

## Balance and equilibrium (HELP 4.6)

- **Balance** is physical: after a swing, punch or kick you must recover it before the next.
- **Equilibrium** is mental: after a spell or mental ability you must recover it.
- **Usually you need both.** "In most cases, not having balance prevents you from using an
  ability that requires equilibrium, and vice versa. There are many exceptions." So an
  equilibrium "rider" beside a balance attack is NOT free in either order: the second command waits
  for the first one's cost ("An equilibrium rider is not free", below).
- Recovery is generally **2-5 seconds**, varying by ability, race and artefacts.
- Other balances exist: per limb, sipping, salves, voice.
- Equilibrium can be lost for longer than it should be. **CONCENTRATE** regains it (see the
  confused + disrupted fix, `curing/004`).

## Our speed factors (2026-11-13, v4.7.494)

A player reported that our docs and code did not count the artefacts we own. **Every AB or wiki cost
is a BASE cost.** What we spend is that base times the factors below. Every other page links here
instead of repeating them. A timing on any page names its source: BASE (AB or wiki), ANOTHER PLAYER
(name the logger; their artefacts are not known), or OURS (our logs).

| Factor | Size | Whose | Source | Confidence |
|---|---|---|---|---|
| Aldar Diadem (385702, `faster_eq` level 2) | x0.85 on every equilibrium cost, in every form | ours, worn at all times (the user, 2026-11-13) | `docs/artefacts-reference.md`:106; our readings below | CONFIRMED |
| Circlet of the Wise (`faster_eq` level 1) | x0.93 | not ours | `docs/artefacts-reference.md`:105 | WIKI |
| Shikudo Rain form | about x0.85 more (x0.72 in all, with the Diadem) | ours | our readings below | CONFIRMED (the ratio) |
| Nimble (trait) | balance; size not known | ours (`kb/combat/shikudo.md`:740) | no balance reading shows it yet: our combos print "Balance used: 2.1s" x115 and "1.9s" x13, as other monks' do | OPEN |
| quick-witted (trait) | equilibrium; size not known | **not ours**: `trait select quick-witted` was refused, "You have no free trait slots" (`kb/raw/logs/ours/2026-11-07_164635_Saibel.log`:10, refused at :19) | `ataxia_eqFactor` names it but does not count it | OPEN |

**Another player's floor (since 2026-11-24).** Each race now has one artefact power at level 1 for free. A Grook has at least `faster_eq` level 1 (x0.93) with no artefacts; honourable duels have none. The race table: [`changes/2026-11-24_racial-artefact-bonuses.md`](../changes/2026-11-24_racial-artefact-bonuses.md).

**Our equilibrium readings** (ours unless named):

| Ability | Base | Ours, not Rain | Ours, Rain | Source |
|---|---|---|---|---|
| Shield tattoo | 4.00 (Claes, no diadem, 23 readings) | 3.40 | 2.89 | `clocks.md`:281 (2.89 x2, 3.40 x1) |
| MIND IMPATIENCE | 1.50 (wiki) | 1.27 | 1.07 | the game's "Equilibrium used:" lines in `kb/raw/logs/ours/` (2026-11-02 and 11-03 Monk logs): 1.07s x46, 1.27s x11 |
| MIND CRUSH | 3.40 (wiki) | 2.89 (predicted) | 2.45 | `balance-and-queueing.md`, the `srd` rows below |
| IMPULSE (Serpent) | 1.70 (AB) | 1.44 (13) | -- | `clocks.md`:292 |
| DIAGNOSE | 1.00 (AB 1380) | 0.85 | -- | `kb/raw/live/mnemosyne-tumble-loop_2026-11-09.txt`:13-16 |
| KAI CHOKE | 4.00 (AB 896) | -- | 2.60 (x4) | `kb/raw/logs/ours/2026-11-03_081532_Tabethys.log`; fits neither 3.40 nor 2.89: OPEN |
| CAST REFLECTION (Magi) | 3.00 (ABADMIN 703) | 2.34 (x1) | -- | `kb/raw/live/reflection_attack_2026-11-28.txt`; one reading, x0.78, below the Diadem's 2.55: OPEN |
| CAST STORMHAMMER (Magi) | 6.00 (ABADMIN 741) | 4.69 (x0.78) | -- | `kb/raw/live/stormhammer_cleave_2026-11-28.txt` ("Equilibrium used: 4.69s"); one reading |
| ELEMENTAL SURGE (Magi ashbeast) | 3.60 (ABADMIN 2058) | 2.81 (x0.78, 874 readings) | -- | `kb/raw/live/ashbeast_summon_2026-12-03.txt`, the live buffer of 2026-12-03 |
| TOUCH MINDSEYE (any class) | 3.00 (ABADMIN 1477) | 2.34 (x0.78, Magi) | -- | `kb/raw/live/blind_empty_room_surge_2026-12-03.txt` |
| ACTIVATE BLOODSHIELD (Blood Maiden cloak, any class) | not filed; derived 0.92 (x0.85) or 1.00 (x0.78) | 0.78 (x1, Magi); 0.71 (x13, Runewarden, 0.68 to 0.71) | -- | `kb/raw/live/bloodshield_eq_2026-12-01.txt`, `kb/raw/live/2026-12-22_bloodshield_reusable.txt`; [../defences/README.md](../defences/README.md), "Bloodshield" |
| CAST FREEZE AT <target> (Magi) | 2.20 (ABADMIN 710 "Cooldown"; its "Extra info" line says 3.00 targeted) | -- | -- | ANOTHER PLAYER (Tabethys, artefacts unknown): her prompt shows 1.71 s after all 11 of her targeted freezes, and 1.87 / 1.79 / 1.95 after her 2.40 / 2.30 / 2.50 spells, one factor (0.778) for all four only if freeze is 2.20 (`kb/raw/logs/2026-12-16_tabethys_magi-vs-magi_win_Xd6XzKWI.txt`:5559-5562). CORROBORATED (record line + log) |
| VIBE DESTABILISE <vibe> <target> <aff> (Magi OVERLOAD) | not recorded: the greater of the vibration's and the overload's own (ABADMIN 3289); derived 2.50 | -- | -- | ANOTHER PLAYER (Tabethys): 1.95 s after each of her 6 overloads, the same as her 2.50 s erodes (same log, 453-455, 994-996). SINGLE |
| STAFF CAST HORRIPILATION (Magi) | not recorded (ABADMIN 732 lists 4.00 for the staff entry; unclear that it is the STAFFCAST) | 1.56 | -- | `kb/raw/live/cleave_hit_2026-11-28.txt` ("Equilibrium used: 1.56s"); one reading |

Mystor's client shows the same 0.85 / 0.72 ratios (`kb/combat/shikudo.md`, "Measured by his client"),
but the cause for him is not known: he is quick-witted (`.claude/classes/monk.md`:1517-1519), and he may
also wear a diadem. Do not read another player's figure as ours.

**Code:** `ataxia_eqFactor(form)` and `ataxia_eqSeconds(base, form)` in
`src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/033_Artefacts.lua` give the factor and a reason
line, from the player's OWN artefact list (`ARTEFACT POWER LIST OWNED`, read by triggers 802/803 and
saved; the first login with nothing saved asks for it once), never from a fixed list: the package goes
to other players. Never scanned, the item catalog (`catalog scan`) stands in. `ataxia_artefact(power)`,
`ataxia_artefactLevel(power)` and `ataxia_artefactSize(power, field, default)` answer for the other
powers (`A.EFFECTS` in the same file names the source of each size). `aconfig artefact` lists what we
own and what each one changes; `aconfig artefact <power> off|on [level]|auto` overrides one, and
`aconfig artefact scan` reads the list again. Server-queued rounds (`free`, `eq`) already wait for the
real equilibrium, so no queue timing needs the factor; a comment or a timer that sizes a wait does.

## The server queue (HELP 4.6.1)

**Automatic queueing** (`CONFIG USEQUEUEING ON|OFF`): a command tried off balance/eq is queued
and runs on recovery. `CONFIG SHOWQUEUEALERTS ON|OFF` toggles the queue messages.

| Command | Effect |
|---|---|
| `QUEUE ADD <q> <cmd>` | Append to that queue |
| `QUEUE ADDCLEAR <q> <cmd>` | Clear **that** queue, then add |
| `QUEUE ADDCLEARFULL <q> <cmd>` | Clear **every** queue, then add at the front |
| `QUEUE INSERT <q> <i> <cmd>` / `PREPEND` / `REPLACE` / `REMOVE <i>` | Positional edits |
| `QUEUE LIST`, `CLEARQUEUE <q>`, `CLEARQUEUE ALL` (= `QUEUE CLEAR`) | Inspect and clear |

**Limits that matter to our code:**
- **At most 10 queued commands across ALL queues together**, not 10 per queue. INSERT or
  PREPEND past the limit **drops the last queued command, from any queue**. ADDCLEAR **fails**
  if clearing its own queue still leaves no room.
- **ADDCLEARFULL wipes everything**, every queue type included. That is why the basher's
  `queue addclearfull` round deletes anything else we queued, and why balanceless commands
  (lily drops, corpse eats, CONSIDER, the LAND after a launch into the sky) are sent directly
  instead (see CLAUDE.md and [launched-into-sky.md](launched-into-sky.md)).

**Queue types:**

| Type | Waits for |
|---|---|
| `eq`, `bal`, `eqbal` | equilibrium / balance / both |
| `class` | any class balance |
| `ship` | ship command balance |
| `para` / `unbound` / `stun` | not paralysed / not bound / not stunned |
| `free` | eqbal, unbound, not paralysed, not stunned |
| `freestand` | free, plus standing |
| `full` | freestand, plus class balance |

**Custom types** combine flags, with `!` to negate: `e` eq, `b` balance, `c` class balance,
`s` ship balance, `p` paralysis, `w` bound, `u` upright, `t` stunned. HELP's own examples:
`QUEUE ADD c!p!tu <cmd>` (class balance, not paralysed, not stunned, standing) and
`QUEUE ADD eb!w!p!t <cmd>` (the same as `free`).

**`freestand` needs you STANDING. CONFIRMED live (OURS, 2026-11-24, `raw/live/shield-touch-prone_2026-11-24.txt`):**
sitting, `queue addclear freestand touch shield` was added and held for 9.5 s; a `free` entry of the same
command ran at once and was refused "You must be standing first."; after `stand` ("You stand up.") the held
`freestand` entry ran on the same tick ("[System]: Running queued freestand command: TOUCH SHIELD"). So a
`freestand` entry waits while you are down, until you stand or the next `addclear` of that type replaces it,
and nothing stands you for it: a `stand` must be queued or sent too. TOUCH SHIELD itself needs you standing
([../afflictions/limb-damage.md](../afflictions/limb-damage.md), "Moving on bad legs"). **`queue clear` is
not valid syntax:** it prints "Unknown queue specified." and clears nothing (same file); use `cq all` or
`clearqueue <type>`.

## Taking from the horn needs balance (2026-12-11, OURS)

**PLAUSIBLE (OURS, the live scrollback of 2026-12-11, not filed in `raw/`):** a `get <id> from horn`
sent on a kill (off balance) did not take the item at once. The same "potpie516292" was listed again
at the next three probes (14:34:57, 14:36:33, 14:38:17), the EAT sent with the GET printed "What do
you want to eat?", and when "You take a turkey potpie from a horn of plenty." came, it came right
after balance returned (13:57:47, 13:59:07): the automatic queueing above ran it. The refusal or the
queue message itself is not seen: `006_GAG` hides "You must regain balance first." and the
`[System]` lines. "What do you want to eat?" is the game's answer to EAT of an item we do not hold
(`raw/logs/ours/2026-12-02_104923_Harkon.log:2252-2255`: a garbled OUTR POTASH, then EAT POTASH).
Since v4.7.661 the horn feed sends the EAT on the take line (`misc_scripts/022`, `hornTakeThenEat`).
A corpse EAT needs no balance: it went down right after a kill's "Balance used: 1.9s." (same
scrollback, 14:38:17).

## A `;` chain is not one queue entry (2026-11-01, CONFLICTS #53)

**Older docs said `queue addclear free a;b;c` stores one entry that runs back to back. The logs say otherwise.** Mudlet's
own command separator is `;`, so the client splits the line before it sends it. Only `queue addclear free a` reaches
the queue. `b` and `c` go out as plain commands, and the game's auto-queue (`config usequeueing yes`) catches them if
they are refused. CONFIRMED (live): 615 `Added` and 650 `Running queued` rows hold no `;`. Sample: `G BODY` is added,
and then four refusals (`ours/2026-10-27_112717_Tabethys.log`:109-123).

**What this costs.** MEASURED, in logs up to v4.7.450:
- Setup ran before the attack in only 8 of 71 flushes. ([scoreboard.md](scoreboard.md) counts 8 of 68 on the same two logs: a
  flush there ends at a prompt, and KAI CHOKE counts as an attack. The study's grouping is not recorded.)
- The auto-queue stops accepting at about 5 held, so the FIRST press after a flush wins. The attack that fired had been
  added a median 2.19 s earlier (Monk) and 1.52 s earlier (Infernal).
- A superseded attack fired in 15% (Monk) and 33% (Infernal) of queue-run attacks.

**Decisions that read state in a chain are still stale,** so "one resource spender per round" remains a good rule.

**The lead fix: one alias, rewritten until it fires.** Eight logs from one player's system use it:
`setalias pk stand/wield staff/combo T ...`, then `queue addclearfull eb!p!w!t pk` (`2N1HTSWZ` rows 87, 152-154). The
queue stores the NAME, and the game reads the alias body when the entry fires, so a rewrite can change the round after
it is queued. **CONFIRMED live on our seat:** queued while the alias said "one", rewritten to "two" 6 ms later, and "Two."
fired when equilibrium returned (`raw/live/probes_2026-11-01.txt`). With three commands in one alias, the first ran first,
and all three replies came before one prompt. The second and third gave the same say-like refusal, so their order cannot be
seen. The first alias fights answered what an off-balance spender inside an alias does: the game holds it (below).
The logs add two more strict cases, and one rewrite
that lost a race (`3ys7NuHA` rows 2666, 2677). 309 rewrites drew 0 complaints, at up to 9 per second. HELP ALIASES: `/`
separates commands, names are up to 12 characters, and it states no limit on count or length. The game echoes
each rewrite (`Alias "x" will now execute: ...`), so a live use needs a gag; `006_GAG` and `011_GAG2` already gag such
lines for other names. Not proven yet: the method at our higher send rate. Step 3 of the plan tests it behind a flag.

## What one press costs in queue lines (2026-12-16, OURS)

Source: `<profile>/fightlogs/2026-12-16_085948_Arcturus.log`, not filed in git: a fight log can hold other players' chat (Apostate, 532 s, zz / xx / sr held down), counted with `grep -c`.
- **Each clearing command gives one clear line.** 1,202 `queue addclearfull` and 12 `cq` sends, 3 `queue addclear` sends;
  1,216 "[System]: All queued commands cleared." and 3 "[System]: Queued free commands cleared." lines. Whether an EMPTY
  queue also answers is not separated in this log. CONFIRMED (count).
- **Each raw piece sent off balance costs two lines**: "You must regain balance first." and "<cmd> was added to your balance
  queue." (4,870 and 4,698 here). The game ran 924 queued commands ("Running queued ..."; 783 from the balance queue).
- **A press that repeats a queued round changes nothing in the game**: it clears the queue and adds the same pieces back.
  Our system skips it since v4.7.700: `.claude/projects/ataxia-core/README.md`, "A press that repeats the queued round".

## Our Apostate's clocks (2026-12-16, OURS)

Same log as above, counted line by line (the Apostate fork study, 2026-12-16); each number is a count of the game's own lines.
- **DEADEYES costs 2.0 s of balance for us**: "Balance used: 2.0s." after the second stare line, 159 of 159 rounds; each stare line of
  the pair prints "Balance used: 1.7s." (318 of 318). BASE 2.30 and 1.90 (`kb/raw/abadmin/evileye_deadeyes_95.txt`:17,
  `evileye_asthma_94.txt`:16): our factor is 0.87 on DEADEYES and 0.89 on one STARE; its cause (evileye skill, "faster the greater your
  skill", record 95) is not separated. CONFIRMED (count).
- **DEADEYES waits for equilibrium**: after each of 20 equilibrium spends the next stare came after "You have recovered equilibrium."
  (20 of 20; four of them within 0.1 s of the recovery). So an equilibrium rider longer than the 2.0 s of balance delays the next
  round: DISFIGURE 2.55, the shield tattoo or a SUMMON 3.40 ("Equilibrium used:" 2.55 x3, 3.40 x11, 0.85 x2, 1.70 x2, 2.12 x2: BASE x0.85).
  CONFIRMED (count).

## A spell that waits in the queue loses no time (2026-12-02, OURS)

Source: `kb/raw/logs/ours/2026-12-02_105932_Aegoth.log`, 11:01 to 11:04, Magi, `queue addclearfull freestand staffcast horripilation at Boulden` as ONE command.

| | Recovery row to the next cast |
|---|---|
| The spell was in the `freestand` queue before the recovery (11:01:28.02, 11:01:31.27, 11:04:00.78, 11:04:02.36, 11:04:07.80) | 0 to 2 ms: "You have recovered equilibrium." and "Running queued freestand command" come together |
| We pressed after the recovery (11:04:04.06, 05.75, 09.37, 11.48, 13.61) | 0.13 to 0.28 s: the time to the press, and one trip to the server |

- **The cost row is a clock.** "Equilibrium used: 1.56s." came 1.50 to 1.58 s before the recovery row.
  `ataxia_recoveryLeft()` (`ataxia/014_Balance_Timers.lua`) reads it: seconds until both are back.
- **`freestand` also waits for paralysis, stun, bonds and prone** (HELP 4.6.1). A bare `cast` does not: "You are paralysed and
  cannot do that." 22 times in that day's two logs.
- **The Magi's PvP round uses both since v4.7.559:** `.claude/classes/magi.md`, "sendAttack() Flow". The other classes
  use the alias below; the Serpent (`serpent/002`) still queues the first command of its chain only, on purpose: its round holds
  raw pieces back by its own rules.

## Our shim: `aconfig rounds` (2026-11-01)

**Shipped in v4.7.470: off by default and Monk only. Its first fight with people attacking us was on 2026-11-03.** Since
then it also serves Bard (on by default, 2026-12-16), Magi (on by default, v4.7.718) and Shaman (on by default, 2026-12-17:
its jinx rounds queued only their `stand`) and Runewarden (on by default, wave B2 2026-12-17: every solo round of every spec queued only its first command; `.claude/classes/runewarden.md`, "Group truelock on the engine"), Blademaster (on by default, wave B2) and Monk (on by default since wave B3 2026-12-17: every Shikudo and Tekura round and the `bb` alias queued only its first command; `.claude/classes/monk.md`, "Group truelock on the engine (`sr`)"), Alchemist and Dragon (wave B3), and Infernal, Paladin and Unnamable (on by default, 2026-12-18: `.claude/classes/infernal.md`, "Round delivery"; `ROUND_CLASSES` and `ROUND_DEFAULT_ALIAS` in
`src_new/scripts/levi_ataxia/levi/ataxia/ataxia/003_Queueing_Related.lua`). `aconfig rounds alias` turns it on for
the class, and the setting is saved per class. With the flag off, every send is byte-identical to before. It never applies while the basher
is on. Bashing is a later step.

`ataxia_roundDeliver` (`ataxia/ataxia/003_Queueing_Related.lua`) sits in the send wrapper (`misc_scripts/031`), after the
trait filter, so ASSESS never reaches an alias without its trait:

    send("queue addclear free g body;stand;combo T a b c")
      -> setalias lvfree stand/g body/combo T a b c      (only if the text changed)
      -> queue addclear free lvfree

| Rule | Why |
|---|---|
| `stand` goes first and once; nothing else moves | A `free` entry has no upright condition, so it can fire while prone. The offence still owns the spender's place |
| `queue addclear freestand stand;x;y` becomes `queue addclear free lvfree` | A `freestand` entry cannot fire while prone, so that chain would wait for ever |
| `full` with a `stand` stays raw | `free` would lose the class balance condition |
| Passes through unchanged (but for the filler of a raw round, "The idle commands" below): `/`, `%`, `{`; a command ending in a direction (`stand;n`, `stand;tumble sw`); a queue line that names our chain alias (`lvmove`); `queue add`, `insert`, `prepend`; a custom type such as `eb!p!w!t`; one command; text that is still over 138 characters after the shortening in the next row | Movement was left out of the shim by scope (v4.7.470): no log gave a game reason. Since v4.7.515 the movers send their own alias, `lvmove` ([below](#movement-is-one-queue-entry-lvmove-v47515)). 138 is a cautious cap. The longest alias text in our logs is 142 (`2026-10-11_shikudo-vs-runewarden-snb_attacker.txt` rows 1319, 1364, 1400). The 250-character probe is still open |
| A round over 138 characters is made shorter first (2026-12-18, `roundFit`): the wields at its head go if GMCP shows every one of those items in hand; then an item in a `wield` or `wipe` is named by its number alone; then ASSESS and CONTEMPLATE go, said once a session | An Infernal round is up to 188 characters, so most of its rounds would have gone raw. The attack, its venoms and the ENGAGE are never cut |
| A chain with `touch shield`, `curseward` or `reject <name>` stays raw | The next attack press rewrites the alias, and the game reads it when it fires, so a defensive key in that slot would run only if recovery came before that press. Raw, it goes at once or the auto-queue holds it. So `ts` and `cwd` send what they send with the flag off |
| A chain with `mind blackout` stays raw | It must run before the combo it hides, and that combo goes by `queue add`, raw. In an alias, the two would wait in different queues |
| `touch tentacle` ends the round; the next press sends the attack | It spends equilibrium, so the game holds each later command in the alias, past `queue addclear`. The chase lasts about 2.3 s (trigger 640) |
| A new target clears the queue: `clearqueue <type>`, or `clearqueue all` if a held command named the target in the last 6 s | The alias keeps the old name until the next press, and only ALL reaches a held command. A held `touch shield` names no target, so it does not cost a full clear. A repeat of the same name clears nothing |
| In retardation (v4.7.474): one command per round, and a press inside 1.2 s sends nothing | See [Retardation](#retardation-only-the-last-command-happens) |
| A line that replaces the round clears an alias waiting in ANOTHER queue (`clearqueue <type>`) | ADDCLEAR clears only its own queue, so that alias would still fire. A run line does not mark the queue empty, because it cannot say which press it answers: a newer round may wait there. The cost is one extra `clearqueue` when the queue type changes |

**Names:** `lv<type>` for `eq`, `bal`, `eqbal`, `class`, `free`, `freestand`, `full`. The longest, `lvfreestand`, is 11 of the
game's 12 characters. The movement alias is `lvmove` (v4.7.515). Trigger 800 gags exactly these, so a test alias such as `lvprobe` still shows.

**The gag is `deleteLine()`, not `deleteFull()`.** All 371 echoes of `pk` in our logs have a prompt right after them, but that
prompt can close other output too: `Your lungs have recovered enough...`, then the echo, then one prompt
(`3ys7NuHA` rows 1975-1977). `deleteFull` would eat it. The cost is one more prompt on screen per rewrite, and those logs
draw 12.5 prompts per rewrite anyway (4,643 prompts, 371 echoes).

**A hazard to watch in the first alias fight.** A flush has one prompt: three commands in one alias drew one
(`raw/live/probes_2026-11-01.txt`, part 3). `006_GAG` and `011_GAG2` use `deleteFull`, so if the LAST reply of a flush is one of
their refusals (`You must regain balance first.`), that round's prompt goes too. `001_QUEUE_COLOR_BALANCE` and
`007_QUEQUE_COLOR_EQUILIBRIUM` also use `deleteFull`, on `was added to your ... queue`, so an auto-queued rider would eat the
prompt in the same way. A round that ends with its spender does not do this. A round with a rider after the spender (`013` in
Rain) can.

**Readers.** We expect the run line to name the alias, until the first alias fight confirms it. `ataxia_roundRan` gives
`queue_Scan`, `shikudoLock.onQueueRan` and `shikudo.onTeleQueueRan` the chain the offence built. `aconfig rounds alias` clears
007's and 011's `runLine`, so they count a round at the press until a run line matches on this path. If the wording differs,
the MIND cap and the prelude count still move. `ataxia_roundSentText` gives the fight log and monk/004's send watcher
the alias text. The fight log header ends with `rounds raw|alias`, and a `# alias lvfree holds: ...` row gives the text at the start.

**Reload and login.** The text lives on `ataxiaTemp`, so a restart sets the alias again. So does a login: `levilogin()` clears
`ataxiaTemp.roundSend`, because a press during a dropped link records text the server never got. `misc_scripts/031` now
installs a new wrapper on a reload, around Mudlet's own `send`. The old guard kept the old wrapper until a restart.

**Answered by the first alias fight (2026-11-02, `fightlogs/2026-11-02_122916_Antoninus.log`, rows 1830-3016, v4.7.470).** The
target, Titonus, did not fight back: 0 afflictions gained and full health throughout. It tested delivery, not pressure.
- **The run line:** `[System]: Added LVFREE to your free queue.`, then `[System]: Running queued free command: LVFREE`. CONFIRMED
  live, 25 flushes. A new press first prints `[System]: Queued free commands cleared.`
- **`setalias` was never refused:** 22 sent, 22 echoed, 0 complaints. The rate was low, about 1 every 4 s.
- **`clearqueue free` with nothing queued** prints `[System]: Queued free commands cleared.` (row 3148).
- **`queue addclearfull` is answered with `[System]: All queued commands cleared.`**, then its `Added ... to your <type> queue.`
  line, about 60 ms after the send. CONFIRMED (OURS): `ours/2026-10-27_135412_Tabethys.log` rows 7109-7113 and 7436-7440; all 8
  such sends in that log are answered within three rows. So every clear the bash alias counts (`ataxia/003` `bashClears`) draws one line of trigger `clean-up/016`.
- **A manual `touch tree`** prints `You touch the tree of life tattoo.` with no `[Curing]` row. Ready 14.07 s later.
- **An off-balance spender inside an alias is refused and then HELD** (row 2685). A combo spends balance, so the `srd` rider `mind
  crush` drew `You must regain balance first.` and `mind crush Titonus was added to your balance queue.` It ran 2.06 s later, at the
  next recovery (row 2715), and spent 2.45 s of equilibrium (ours in Rain: the wiki's 3.40 x0.72, the Aldar Diadem and Rain, "Our
  speed factors" above). `free` needs equilibrium, so the next combo waited: 4.46 s from combo
  to combo, against about 2.1 s. The balance queue is not cleared by `queue addclear free`, so a held rider can fire after a
  target switch.
- **The other order fails too (live test, 2026-11-02).** With both up, `mind crush <t>;combo <t> ...` spent equilibrium, and the combo
  ran only when equilibrium returned, 2.43 s later. **A Shikudo combo needs equilibrium up, and MIND CRUSH needs balance up**, so a
  balance attack and an equilibrium attack cannot share a flush in either order. A pair takes about 4.5 s (2.1 + 2.45, ours in Rain).
  Evidence: one sample in each order. `vv` already sends mind attacks as separate rounds. The user says KAI CHOKE behaves the same way
  (`raw/players/kai-choke-2026-11-02.txt`); 2 logged rows show it held for equilibrium. So `srd` no longer chains them.

**Answered by the group fight (2026-11-03, `ours/2026-11-03_081009_Froedine.log`, v4.7.471).** People attacked us, and the screen log has 22 `has been slain` rows. All three recordings
are on [scoreboard.md](scoreboard.md). Together: refusals 7 of 76 recoveries (0.09, against 0.77 on the raw path), `was added` 7, setup first 99 of 102, superseded 1 of 110,
no complaint. `setalias` was refused 0 of 98. The 24 s recording reaches only 2 fired rewrites and the 271 s only 3, under that bar's 5; together they make 16.
- **The game holds a command that is off balance inside an alias.** `touch tentacle` spent equilibrium, so `wield` and `combo` drew `You must regain equilibrium first.` and
  `... was added to your equilibrium queue.` (rows 406-411). The tentacle costs equilibrium even at a target that is gone: `Nothing can be seen here by that name.`,
  `Equilibrium used: 1.53s.` (rows 3104-3109).
- **`queue addclear` does not remove a held command.** Six presses cleared the free queue after that hold, and the held commands still ran (rows 412-523).
- **One list, in the order of addition (OURS, counted 2026-12-22 over 70 fight logs and 2 raw wade records).** The game runs what it holds and what is
  queued as ONE list, in the order in which they came. Of the pairs that ran within 0.04 s, the entry was added first and ran first 3,128 times, the
  held command was added first and ran first 618 times; 2 pairs went the other way, none the reverse. A held command runs first only when (a) a later
  `queue addclear` took the entry out and added it again behind it, which is each new press of a held key, or (b) the entry could not run at that
  recovery (prone, paralysed, stunned, the other balance down). On ONE press the entry in front runs first: `STAND` before the combination
  (`2026-12-21` Runewarden log, rows 3003-3022). Until 2026-12-22 this page said "held commands run BEFORE the alias" for every case.
- **In the six presses above the held commands ran before the alias (case a), and their run line says `free`** although the game added them to the equilibrium queue: `Running queued free command: WIELD
  STAFF489282`, `...: COMBO FROEDINE ...`, `...: LVFREE` (rows 521-525). A balance hold does the same (rows 3009, 3053).
- **`CLEARQUEUE ALL` removes a held command.** The reply is `[System]: All queued commands cleared.` In `ours/`, 82 held commands came before one such row, and 0 ran after it
  unless sent again: 28 never ran, 54 were sent again.
- **An alias keeps its target until the next press.** It fired at the old target 52 ms after a switch (row 525) and 1.35 s after one (row 3683). All 4 wrong-target rows failed
  only because that person had left the room.

**A held `endure` pair costs nothing, and we left it alone (2026-11-03).** `+aff paralysis` sends `endure` and `-aff paralysis` sends `endure stop` (`ataxia/004`). Off balance, the game holds
both and runs them first at the next recovery, in the same millisecond, and the round still fires (`102138_Tabethys` rows 8838-8841). 9 of 19 cycles ended like that, and endure stayed
up for 1.08 to 2.58 s in 5 (all in `ours/2026-10-27_112717_Tabethys.log`). `You drive out the invasive attempt to afflict you with paralysis.` does not prove what endure does: 4 of its 6 rows came with
endure down. So no log shows that endure helps, or that the pair hurts. The pairs make up all 10 `was added` rows of `102138_Tabethys` on [scoreboard.md](scoreboard.md), so read that bar with this in mind.

## An equilibrium rider is not free (2026-12-01, v4.7.553)

**Rule: an equilibrium action and a balance attack sent together cost the sum of their times, in
either order.** The code had called equilibrium "idle" while a balance swing spends balance, and
put equilibrium "riders" in front of the swing as if they cost nothing. Our logs show both orders
held (CONFIRMED, OURS, one sample each way; the rows are above):

| Order | What the game did | Source |
|---|---|---|
| Equilibrium first | `touch tentacle` ("Equilibrium used: 2.14s."), then `wield` and the balance `combo` drew "You must regain equilibrium first." and "... was added to your equilibrium queue."; they ran at "You have recovered equilibrium.", 2.04 s later | `raw/logs/ours/2026-11-03_081009_Froedine.log`:406-411, 520-523 |
| Equilibrium first (live test) | `mind crush <t>;combo <t> ...`: the combo ran when equilibrium came back, 2.43 s later | "Answered by the first alias fight" above |
| Balance first | after a combo, `mind crush Titonus` drew "You must regain balance first." and "... was added to your balance queue."; it ran 2.06 s later, at the balance recovery, and spent 2.45 s of equilibrium | `raw/logs/ours/2026-11-02_122916_Antoninus.log`:2531-2532, 2561-2562 |
| A move after equilibrium | "You are recovering equilibrium and cannot move yet." | `raw/live/mnemosyne-frost-elemental-laststand_2026-11-11.txt`:125 |

So no order makes a rider free: it always costs its equilibrium time before the next swing. Two
facts make it worse in the basher. Our `;` separator is split by Mudlet, so the rider and the swing
go out as raw commands (section "A `;` chain is not one queue entry"), and a rider picked off balance
is refused, held, and then wiped by the next 0.3 s rebuild's `queue addclearfull`. And a held queue
runs in the order its commands were added, so a rider with no cooldown of its own that is in every
rebuild runs first at each recovery and the swing behind it is refused again (PLAUSIBLE, from the
order seen at Froedine rows 520-523; no basher log shows it).

**What a card draw costs us (OURS, 12 raw records of 2026-12-21 to 24; the "Balance used" line at the draw).** It depends on the card, and on the class that draws it.

| Card | Runewarden | Serpent |
|---|---|---|
| Maran, Xylthus, Morimbuul, Boulder, Alcibiades | nothing (Maran 1 draw, Xylthus 18, Boulder 1, Alcibiades 1) | nothing (Maran 1, Morimbuul 2, Boulder 1) |
| Matic | 1.1 to 1.5 s of balance (8 draws) | 1.8 s (2 draws) |
| Icosse | 1.4 to 1.8 s (10) | 2.8 s (8) |
| Seasone | 1.4 to 1.9 s (4) | 2.4 s (1) |

**What a draw needs (OURS, the raw records of 2026-12-21 to 12-24).** Balance and equilibrium, also for a card that costs nothing. Off equilibrium the game refuses it and keeps it:
"You must regain equilibrium first." and "ldeck draw matic was added to your equilibrium queue." (2026-12-21 11:42:13.628). **Broken arms** (three cases):
Xylthus was drawn with the right arm broken (2026-12-23 11:45:35.040) and Alcibiades with both broken (2026-12-21 11:54:44.467); Icosse was refused with both broken, "You cannot do that because both of your arms must be whole and
unbound." (2026-12-22 09:07:06.814), and nothing was kept. So it depends on the card; Maran, Morimbuul, Seasone and Matic are not seen. A second Morimbuul while the first works: "You are already under the effects of the legend of Morimbuul.", and no charge is gone
(2026-12-23 14:26:08.559). A second Maran: "This location is already protected by the power of such a legend.", and no charge is gone either (2026-12-23 12:45:28.262). Not known: whether a draw leaves our shield up.

**The queue runs before GMCP tells us that it did (OURS).** `bal=1` comes some ms before the queued command that takes the balance again: 2026-12-22 16:42:45.467 `bal=1`, .470 the queue runs, .566 `eq=0`; the same on
2026-12-21 10:45:00.804 and 2026-12-23 12:45:28.174. So a direct command of ours at the first `bal=1` is refused, or goes a second time. `ataxiaBasher_queueRested` (basher/024) waits 0.5 s.

**The fall of the equilibrium comes in GMCP BEFORE the line of the command that took it (OURS, the 13 raw records of 2026-12-21 to 12-24; 1,329 answers to DIAGNOSE, 49 SATIATIONs).** In 1,255 of the 1,378 the
row `eq=0` stands before the line, a median 2 ms and in 95% at most 7 ms (the longest 103 ms); in 1 it came after it. In the other 122 GMCP never said that the equilibrium was up: it came back and the queue spent it in
the same moment. So whoever reads "the equilibrium fell" does not know yet by what, and "GMCP did not show it up" does not mean that it did not come back (`basher/002` `ataxiaBasher_eqTaken`).

Counted: draws whose card line and cost line stand within 0.06 s of the command; a draw of the last charge prints another line and is mostly left out. `ldeck draw blackboar` cost ANOTHER PLAYER 2.6 s
(an unnamed Earthlord, artefacts unknown: `raw/logs/2026-11-01_unknown_earthlord-vs-blademaster_loss_OwkA-G99.txt`:16-21). LEVI gives each card a round of its own, also the free ones.

**What the code does since v4.7.553.** The basher's own riders (the legend deck card, the Nicator
card, Death Stare, the belch, the soulstorm) are each the whole round, alone, as one queued command,
replayed until their line: `.claude/projects/basher/README.md`, "Rider rounds". The Infernal's Winter's
Heart deepfreeze joined them on 2026-12-01 (its landing is our equilibrium falling: no first-person line
is captured). The riders inside a class's round (Kai Choke, Searing Light, the Psion keepers and others)
still go in front of the swing, and their comments say what they cost; since 2026-12-01 they stand down
while an escape owns the equilibrium, so a pull's step out does not wait for them. The list is in the
same section. The Depthswalker's Timequake distortion is cast BOOSTED since 2026-12-01: the AB says boost
"removes the eq cost" (`raw/abadmin/aeonics_distortion_2426.txt`).

**Exceptions.** HELP 4.6 says "There are many exceptions". An ABADMIN record with no `Pre checks`
value shows the default flags, so the record does not tell which abilities are exceptions
(`classes/abadmin-vs-wiki.md`). Count an ability as needing both until a log shows otherwise.

**A Serpent's attack waits for equilibrium (CONFIRMED, OURS).** A DSTAB spends balance only, but it needs both. With a
SHRUG's equilibrium still down, our DSTAB drew "You must regain equilibrium first." and "dstab Mizik vardrax euphorbia was added to
your equilibrium queue.", and ran at the recovery (`raw/logs/ours/2026-11-11_102108_Mizik.log`:7000-7004, 7048-7051; also
:7224-7225 and `2026-11-12_133225_Aegoth.log`:243-244). So a hypnosis step that costs equilibrium goes AFTER the attack: there
it runs while the balance comes back. In front, a SEAL adds its 2.00 s to the round. Our offense does this since v4.7.563
(`withStep`, `serpent/002_Serpent_Offense.lua`).

**A round that goes out with equilibrium down can lose its attack (CONFIRMED, OURS).** Each raw piece is refused, the game holds
about five of them, and the rest go without a "was added" row. In the same log, at 10:26:28.953, three commands were held already, "g body" and "g gold"
took the last two places, and "stand", "wield shield dirk" and the DSTAB drew only "You must regain equilibrium first.". That happens after
each SEAL too: its 2.00 s end 0.2 to 0.3 s after a DSTAB's balance. So since v4.7.563 a Serpent round with equilibrium down leaves out "g body", "g gold",
the adder order and a "stand" that is not needed (`buildRound`); the next round has them.

- **Serpent, HYPNOTISE in front of DSTAB or FLAY: no wait (CONFIRMED, ANOTHER PLAYER, Gavai, 3 of 3).** "Gavai is attempting to
  hypnotise X!" and the attack have the same millisecond, in that order, and the next attack came 1.63 and 1.76 s later
  (`raw/logs/ours/2026-11-03_080944_Lauryyn.log`:1507-1509, `2026-11-03_081009_Froedine.log`:1325-1329, 4396-4399). The SNAP goes
  the other way: attack first, then SNAP, also in one millisecond (19 of 19).
- **SEAL needs equilibrium only** (record 3252: "Pre checks: equilibrium and prone"), so it can go off balance, at its full 2.00 s.
  The developers: "serpent can do all its hypno stuff off bal" (classlead #4).

## Movement is one queue entry: `lvmove` (v4.7.515)

**Every move our code sends is one free-queue entry by server alias.** `ataxia_queueChain("free", "lvmove", { "stand", "leap ne" })`
(`ataxia/003_Queueing_Related.lua`) sends `setalias lvmove stand/leap ne`, then `queue addclear free lvmove`. Callers: the
swarm's escapes (`S._queueMove`, `mnemosyne/009`), the explorer's steps, chase, lava escape and wall leap (`M._queueMove`,
`mnemosyne/008`), and the refused-jump re-sends (`basher/013`). The pull's wall and leap ride the attack: `S.decorate` sets the
alias and appends one raw `queue addclear free lvmove` to the attack chain, which Mudlet sends after the attack's own
`queue addclearfull`.

**Why.** The old `queue addclear free stand;leap ne` queued only `stand`; the leap went out raw. MEASURED in one capture: a raw
sweep step drew "You are recovering equilibrium and cannot move yet." (`raw/live/mnemosyne-frost-elemental-laststand_2026-11-11.txt`
rows 124-125), and the room changed 0.35 s later, at the equilibrium's return (the auto-queue's `[System]` line is gagged, so
which queue held it does not show). The malagma death of 2026-11-24 (no capture filed in `kb/raw`; the maintainer's analysis
quotes the screen lines): three `stand;leap ne` sends in 8.7 s with no game line on screen, stuns in between, and a cleared
queue (`cq all`) before each re-send. The auto-queue holds a refused raw command on the balance or equilibrium queue, which does
not wait for a stun. `free` waits for balance, equilibrium, unbound, not paralysed and not stunned.

**A held move piece runs into a stun or a web and is lost (OURS, 2026-12-23, the Serpent wade of 54 ripples, 11 times).** The entry LVMOVE left the free queue, the game held its
refused `stand` and direction on the BALANCE queue, that queue ran the direction, and the next line was "You are too stunned to be able to do anything." (10) or "Your legs are tangled in a
mass of rope and you cannot move." (1). Nothing goes again by itself. LEVI sends it again on "You are no longer stunned." or "You have writhed free of your ..." (v4.7.846).
**Stupidity eats a step in the same way** (OURS, 2026-12-21 to 24, about 30 times in 14 h): the act ("You drop to one knee.") stands where the step should be, and nothing is queued any more. What it costs:
[denizen-behaviours.md](denizen-behaviours.md), "A denizen that holds us in the room".
**A transfixion eats it too** (OURS, 2026-12-24 15:09:37.885): "You are transfixed and cannot do that. You must writhe to escape." LEVI does not count that line yet (ledger T114).

**Two refusals of a step (OURS, the same wade).** "Now now, don't be so hasty!": the step RAN and was refused, each time the 4th step within 0.86 to 0.98 s (10 of 10; about 77 other runs of 4
steps in a second went through, so the limit is near there). "[System]: Your queue is full.": the entry was never added (5 times).

**What the screen hides.** `006_GAG` and `clean-up/002` delete "You must regain balance first." and "You must regain equilibrium
first."; `006_GAG` deletes every line that contains `[System]` (so `Added ... to your ... queue` and `Running queued ...` never
show); `001` and `007` delete "... was added to your balance/equilibrium queue." While a swarm move is watched, trigger
`mnemosyne/114` says these in the swarm's words and re-sends a lost move ([07-explorer.md](../../.claude/projects/mnemosyne/07-explorer.md),
"A lost escape move is found in a second").

**A refused piece of the alias is HELD (OURS, 2026-12-22 16:42:10.619 to 11.862, the raw record of wade 213).** `Running queued free command:
LVMOVE`, "You must regain balance first.", `stand was added to your balance queue.`, `tumble n was added to your balance queue.`, and 1.2 s later
`Running queued balance command: TUMBLE N`. So a refused move goes again by itself, but from the balance or equilibrium queue, which does not wait
for a stun: a ride home held that way ran into one at 16:42:36.955 and was lost (the row is cut in the record, so INFERRED). A new `free` entry is safer.
**Not seen yet (UNVERIFIED):** that the move costs the same inside the alias. `free` waits for balance too, so a leap
that needs only equilibrium now also waits for balance. LEAP itself costs 1.0 s of balance (OURS, "What a move costs" below);
whether it is refused off balance is not captured.

## Retardation: only the last command happens

MEASURED, 8 runs, 24.2 s, an inference from rows, and no HELP file states it (`ours/2026-11-03_081009_Froedine.log`).

**The cause is a vibration in the room.** `As the retardation vibration embeds itself, time itself appears to slow.` starts it, and `Tabethys claps her hands and the retardation
vibration is dampened.` ends it. In `081009_Froedine`, the sluggish rows stop before each clap (rows 2180, 2870) and start again after the embed (row 2567, then row 2614). In
`102828_Harkon`, the embed at row 6316 comes just before the first sluggish row, 6324. An earlier version of this page pointed at Kaden's deepfreeze: that was a guess, and these rows replace it.
- `You move sluggishly into action.` prints once per command, when the run fires.
- **Only the last command of the last run happens,** about 1.05 s later (1.02 to 1.09): 7 of 8 runs.
- **A new run replaces the waiting one and starts the delay again.** Runs at rows 1953, 1981 and 1993 gave one combo at row 2007, 1.03 s after the last. Balance and equilibrium
  are still up while a command waits, so each press fires at once. A held key could keep an attack from ever happening.
- **`transition to oak form` was lost,** so the Oak combo behind it was refused from the old form, 3 of 3 (runs at rows 2045, 2614, 2643). Outside retardation, the
  transition worked each time a reply showed.
- `setalias` and `queue addclear` print no sluggish line.
- A second sample, `102828_Harkon` row 6550: a run of 5 commands, and no attack followed in 1.7 s. The fight had other interrupts at that moment, so this does not settle anything.

**Our rule (v4.7.474, alias path only).** The shim sends ONE command: `stand` if prone, the staff if GMCP says it is not in hand (with no item id or no GMCP list, it assumes
the staff is in hand), the transition, and then the attack. `g body`, `g gold`, `parry` and `assess` do not take the slot. Since 2026-12-18 two preparations go before the attack, each
once in 6 s: `dismount` when we are known to be mounted (`ataxiaTemp.mounted`), and `wield daegger shield` when the GMCP list of wielded items has no daegger. A press inside 1.2 s (1.05 s plus a send's 0.13 s) sends nothing. A target switch
lifts the gap, and shield keys and movement never wait. `ataxia.retardation` is saved, so the shim also asks for the 5 s timer of `retardationOn`: a restart cannot leave the
rounds slowed. The first slowed run of each spell still goes out whole, because the flag rises on its sluggish lines. The raw path has no such rule. **None of this has run in a fight yet.**

**Not known yet:**
- Whether a rewrite beats recovery reliably. **Group fight: 16 fired the new text, 1 the old, and 12 did not show (2026-11-03).** The first strict case on our seat (`fightlogs/2026-11-02_131934_Titonus.log`, rows 209-224):
  `sr;zz` while balance was down queued `mind impatience`, the rewrite arrived 91 ms before recovery, and `zz`'s combo fired. A press
  with balance UP fires at once, so `sr;zz` then runs `sr` now and `zz` at the next recovery (rows 88-161). That is correct, and the
  scoreboard counts it as superseded (row 95), as it does a recording's first round (row 8). The bar of 5 needs presses with balance down.
- A refused `setalias`: we would record text the server never took, and only a login or a changed round would set it again. None in 120 sends so far.
- Whether the v4.7.474 fixes hold the pass bars in a fight. `python tools/fightlog_import.py --score` prints the bars beside the
  numbers, and [scoreboard.md](scoreboard.md) holds every log. It splits a log at its first `setalias lv...` row or queue line naming a round alias, so one recording scores as a raw part and an alias part.

**Still raw on purpose:** `queue add free <chain>`, and MIND BLACKOUT's whole press with the combo it hides (`011`, off by
default). The plan's shim covers ADDCLEAR only.

**A raw-path fault, pinned and not fixed.** The raw run line shows only the chain's first command (`G BODY`), so `011` sees no
`combo` in it, and a combo that ran does not end vv's burst. Once a run line has matched, `comboQueued` does not end it either,
so at the cap (4) Rain's burst stays over. The alias path reads the whole chain and does not have this fault
(`test_shikudo_telepathy.lua`).

## An impale's writhe waits for our balance, a web's does not (2026-12-24, OURS)

All raw wade records from 2026-12-21 to 12-24 (Runewarden and Serpent; from the `+aff` row to the server's `[Curing]: WRITHE`; one reader, UNCHECKED):

| What holds us | Cases | The writhe starts, balance up | The writhe starts, balance down | Held for (median, longest) |
|---|---|---|---|---|
| impaled | 28 | 0.10 s | 0.61 s, at most 2.01 s: 16 of 17 came right after "You have recovered balance" | 2.86 s, 4.6 s |
| webbed | 37 | 0.14 s | 0.11 s | 2.16 s, 3.1 s |
| entangled | 60 | 0.12 s | 0.10 s | 2.14 s, 3.2 s |
| transfixation | 49 | 0.19 s | 0.15 s | 4.25 s, 6.9 s |

So a swing that is under way when the impale comes makes it longer by the rest of its balance: 2.6 s with the balance up, up to 4.6 s behind the Serpent's bite of
2.8 s (2026-12-24 14:58:36, the death at ripple 55). A price for that in the hit and run does not pay (T104, `deadly-rooms.md`).

## Moves that fail without leaving the room

Some lines say a move failed although the exit is real. Code that moves us must re-send the move
on these lines, and must not treat the exit as a wall.

| Line | Cause | Balance | Source |
|---|---|---|---|
| `The ground seems to tilt and you fall with a thump.` | dizziness (we fall prone) | the fall TAKES balance; how long is not measured | CONFIRMED (user, 2026-10-15, `kb/raw/players/dizziness-fall-2026-10-15.txt`) |
| `The world spins dizzyingly around you and you sway upon <mount>, before tumbling in a sprawl from your mount's back.` | dizziness, mounted: a queued MOUNTJUMP ran and failed; then `You lose purchase on <mount>.`, prone, on foot | `Balance used: 2.1s.` (one sample, OURS) | CONFIRMED OURS (`kb/raw/live/fire_elementals_kite_death_2026-12-04.txt`, 13:14:57.67). Two other mountjumps of the same dizzy minute went through: the throw is a chance, its rate is not measured |
| `You slip and fall on the ice as you try to leave.` | an icy room | moving needs balance. The slip of a WALK does not take it (the next try is about 0.14 s later); the slip of a LEAP does: `Balance used: 0.8s.` or 0.9s, 51 of 51. Rates by move: `mnemosyne-affixes.md`, Tundral | CONFIRMED (user, 2026-09-30, for the walk; OURS, four death texts, 2026-12-07 and 2026-12-14) |

Dizziness can be uncurable (the Mnemosyne boon Poindexter gives "permanent dizziness"), so the fall
can happen on any step of a run. The explorer handles it in `M.onDizzyFall()`
(`src_new/scripts/.../mnemosyne/008_Explorer.lua`, trigger `mnemosyne/109`, v4.7.426): it re-sends
the move and never condemns the exit. Since v4.7.515 the re-send is the one entry `lvmove` = `stand/<dir>`, so the
step waits for the balance. Before, it was `stand;<dir>`: only the stand was queued, and the step went out raw at once.
Since 2026-12-04 trigger 109 also reads the mounted throw, and a WATCHED swarm or kite move takes both lines first
(`S.onDizzyFall` -> `S.onMoveTripped`, `mnemosyne/009`, the same path as gravehands): the same move again into the free
queue, not the tumble that a lost move gets (`.claude/projects/mnemosyne/08-magi-kite.md`, "One cast per visit").

**Has a queued step gone? (OURS, 12 raw records of 2026-12-21 to 24, every step sent as `lvmove` that ran and was not put back into a queue).** GMCP comes before the text of the same
packet, so at the line "[System]: Running queued free command: LVMOVE" the new room is mostly known already. 0.3 s after that line we were still in the old room:

| Step | Dead: it never took us out | Still good, only slow |
|---|---|---|
| leap, mountjump, backflip | 46 | 0 |
| tumble (gone = "You begin to tumble") | 26 | 2 (0.33 s, and one whose arrival 6.2 s later was another move's) |
| walk | 79 | 31 |

- **A slow walk says so:** "You slowly hobble <dir>." (a broken leg, 0.9 to 1.4 s), "You limp slowly <dir>, your blistered skin weeping fluid." (1.4 to 1.6 s), "You begin moving your frozen body slowly <dir>."
  (0.9 to 1.1 s), "You struggle to move, the very air rebelling against your passage." (0.9 s). In 5 of the 31 a rune was drawn first, on purpose; one had answered "There is no exit in that direction.".
- **So a broken leg does not stop a walk**, also where the stand in front of it was refused ("Both of your legs must be free and unhindered to do that."). A leap needs both legs, a tumble takes about 4 s.
- **Why steps die:** mostly stupidity, which puts one of its acts in place of the command; the act is not always the first answer, because `stand` answers first.

## What a move costs: walk, leap, mountjump, tumble (OURS)

| Move | Its line | Balance | Source |
|---|---|---|---|
| WALK (`<dir>`) | the new room only | no `Balance used:` line; the explorer walked again 0.67 s after a walk | OURS, `kb/raw/logs/2026-12-04_bravado-blazing-deaths.txt`:367-394 (the explorer's walks); no walk in that log shows the line. OURS, the raw wade record of 2026-12-21 (outside git): 1,039 walks from our queue, and no `Balance used:` line of the walk itself |
| LEAP (`leap <dir>`) | `You bunch your powerful muscles and launch yourself in a majestic leap ...` | `Balance used: 1.0s.` | OURS, the same log :2189 (one sample) |
| MOUNTJUMP (`mountjump <dir>`) | `You pull back the reins on your mount and jump off to the <dir>.` | `Balance used: 1.0s.` | OURS, five samples: `raw/live/fire_elementals_kite_death_2026-12-04.txt` (two), `raw/live/dyissan_swarm_death_2026-11-30.txt`, `raw/live/vampire_death_2026-12-03.txt`, `raw/live/wall_mountjump_2026-12-02.txt`; and 105 of 105 in the raw wade record of 2026-12-21 (outside git) |
| TUMBLE (`tumble <dir>`) | `You begin to tumble agilely to the <dir>.` ... `You tumble out of the room.` about 4 s later | 5.0 s, 6.3 s, 9.0 s (three samples) | OURS: the tumble section below; `raw/live/fire_elementals_kite_death_2026-12-04.txt`; `raw/logs/2026-12-04_bravado-blazing-deaths.txt`:503 |
| TUMBLE as a Serpent with Acrobat (the boon: out at once) | the two lines about 0.1 s apart | 8.3 s (81 of 82), 9.0 s (1) | OURS, the raw wade record of 2026-12-24 (outside git) |

Every move needs equilibrium ("You are recovering equilibrium and cannot move yet.", above). A cast needs balance and
equilibrium, so a jump INTO a fight room holds the first cast for its 1.0 s, and a walk does not. The Magi kite walks back
into its fight room for that reason (2026-12-04, `.claude/projects/mnemosyne/08-magi-kite.md`), and so does every class's way back
into a swarm room (2026-12-21, `.claude/projects/mnemosyne/07-explorer.md`, "The way back in is a walk"). **Off balance a walk is refused and HELD:**
"You must regain balance first.", "ne was added to your balance queue.", and it runs with the balance (OURS, over 90 times in the raw wade records of 2026-12-21 to 23). One other form: with a hurt leg the walk began off balance ("You slowly hobble southeast.", 13:09:41 and 15:27:31 on 2026-12-23).

## A tumble's landing: the GMCP came before the text (2026-11-09)

Source for this section: `kb/raw/live/mnemosyne-tumble-back-in_2026-11-09.txt`, one log.

| Fact | Evidence | Confidence |
|---|---|---|
| A tumble starts with `You begin to tumble agilely to the <dir>.` and uses 5.0 s of balance | The game's own `Balance used: 5.0s.` follows that line (lines 2-6) | CONFIRMED (the game's line, one sample) |
| It lands about 4 s later, with `You tumble out of the room.` | Prompts at 13:21:54.034 and 13:21:58.076 (lines 7 and 53) | MEASURED (one sample) |
| OURS over many tumbles (2026-12-14): a median 4.19 s from the start to our first decision in the new room (186 Serpent tumbles; an upper bound of the landing), the BALANCE echo a median 4.55 s after the start (188), 1.22 tumbles a ripple (188 in 154 ripples; Runewarden 183 in 151), and our health fell 1.28% of its maximum a second meanwhile (drops between decisions; heals hide some) | The decision logs of 2026-12-03 to 2026-12-14 in the profile's `decisions/` (the banner of trigger `misc_alerts/004` on the start line, `facts hp= room=` of each decision, `boon screen up` a ripple); used by the advisor's Acrobat value (`.claude/projects/mnemosyne/00-reference-from-claude-md.md`, "A MEASURED SURVIVAL EFFECT") | MEASURED (OURS, our logs; not kept in `kb/raw/`) |
| The landing's GMCP reached our handlers before its text | The echoes of code run from `gmcp.Char.Vitals` (lines 41-47) print before `You tumble out of the room.` (line 48) | MEASURED (one log) |
| Roll Hide's effect prints after the room | `Your inelegant departure sends your pursuers reeling in confusion.` (line 52) | CONFIRMED (the game's line, one sample) |

The order of GMCP and text is not proven for every line. The swarm's ice code
(`009_Swarm_Tactics.lua`, `S.noteIce`) treats it as open, and that is the safe rule: code must
not depend on either order. Since v4.7.483, `S._noteLanding()` records a landing from the map
state, and every reader and writer of the retreat record calls it first.

## A `free` entry put in while paralysed runs at the cure (2026-12-18)

**OURS, two rows of our logs, UNCHECKED.** A plain command is refused
while we are paralysed and not queued; `queue add` is taken. `E` was added while paralysed and ran 0.24 s later, 0.01 s after the
cure (`raw/logs/ours/2026-11-08_150356_Proficy.log`); `S` ran 1.38 s later, 0.00 s after the cure
(`raw/logs/ours/2026-11-11_102901_Ysindrolir.log`). `freestand` entries do the same (PURGE, 0.35 s later, 0.00 s after the cure,
`raw/logs/ours/2026-11-10_112805_Mycen.log`). So a move that waits for paralysis belongs in the queue, not in a timer of ours:
the leave key `pvpleave` does that.

## One sip balance for health, mana and the applied elixir (2026-12-21, OURS)

`APPLY HEALTH TO <part>` (the fracture cure, "You take some elixir from ... and rub it into your ...") uses the sip balance too: 50 of 50
applies were followed by "You may drink another health or mana elixir.", median 4.43 s; a health sip 4.39 s (n=185), a mana sip 4.40 s
(n=187). One sip gave a median 19.4% of our maximum health (n=125) and 20.8% of our maximum mana (n=145). In all 12 raw records of 2026-12-21 to 24: 19.9% (n=662, nine of ten 16.6% or more; 10.9 to 12.8% with a lacerated throat, n=4); a potash 8.0% (n=1,437). OURS, UNCHECKED:
`2026-12-21_094634_Runewarden.log` and `_part2`, raw wade record, not in git; HELP was not asked. An immunity elixir has a clock of its
own (`clocks.md`, "Immunity sip").

## The idle commands in front of a round (v4.7.800)

`combatQueue()` (`ataxia/ataxia/003_Queueing_Related.lua`) put `g body`, `g gold` and `stand` in front of every round. In our group
fight of 2026-12-21 (OURS, `2026-12-21_135420_Titonus.log`) the game refused 20, 21 and 21 of them in 20 combinations. Now
`ataxia_idleNeeded(piece)` decides, one copy for each class:

| Command | Goes when | Not known, so it goes as before |
|---|---|---|
| `stand` | GMCP says prone (to sit is prone too), or the game said "You must be standing first." and not yet "You stand up." / "You are not fallen or kneeling." (trigger 834), or we typed KNEEL | no list of our afflictions; blackout |
| `g gold` | the room list has gold: `{"attrib":"t","icon":"coin","name":"some gold sovereigns"}` (OURS, the wade of 2026-12-21) | no room list yet (`ataxiaTemp.roomLoot` is nil) |
| `g body` | the room list has a corpse: `{"attrib":"mdt","icon":"deadbody","name":"the corpse of a pit demon"}` (OURS, the same wade); a player's corpse is UNCAPTURED (live check 651) | the same |

- **An empty prefix moves the queue slot, so a raw round gets a filler.** In a raw `;` chain only the FIRST command is queued; off balance the game
  holds the others, and the next press adds the entry again BEHIND them ("One list, in the order of addition", above). The prefix used to take that
  place. Without it the round's own first command runs last under a held key: the infuse after its slash, the walk after MIND PARALYSE, the blackout after the combo it hides. So
  `ataxia_roundDeliver`, which knows how a round goes out, puts ONE `stand` in front (`rawFilled`) when a round built on `combatQueue()` goes raw and
  has two or more commands, or is one command that must stay out of the queue (`touch shield`, `curseward`, `angel aura`, `mind blackout`). A pickup
  that leads the round does the same work. A `stand` that we NEED does not: in the `freestand` queue it would wait for ever, so it goes raw behind the
  filler. No filler: a round that goes by alias, one other command alone, a chain that is not built on `combatQueue()`, the Serpent
  (`combatQueue(true)`: its own order). The filler belongs to ONE press: a round that is held or dropped takes it along, so the next line of another
  system (the basher's prone `touch shield`) goes out as it was built. The run order is the KB's rule in a model of the queue, not a live run (live check 812).
- **What a press sends** (all scripts loaded, standing, nothing on the floor; commands of the round in v4.7.799, then now; OURS, counted offline):

  | Class (key) | By alias, the default | Raw (`aconfig rounds raw`, or the basher on) |
  |---|---|---|
  | Blademaster `zz` | 5, 2 | 5, 3 (one filler) |
  | Blademaster `sr` (a pommelstrike) | 4, 1 | 4, 1 |
  | Shikudo `zz` / Tekura `zz` | 5, 2 / 7, 4 | 5, 3 / 7, 5 (one filler) |
  | Bard `zz` | 4, 3 | 4, 4 (one filler) |
  | Shaman `zz` (a bare swiftcurse) | 4, 1 | 4, 1 |
  | `ts`, each class | 4, 2 (one filler) | 4, 2 (one filler) |

- **A round of ONE command goes raw and waits in the queue under its own text.** A target switch clears it as it clears an alias round
  (`roundSend.single`), and so does a round of ours that goes to another queue. An attack that you typed for the target goes at a target switch only.
- **KNEEL is not captured** (searched: `kb/raw`, `src_new` and the fight logs of our profile): not its line, and not what GMCP says. "You drop to one knee." is no
  kneeling: it is an emote of stupidity, and "You are not fallen or kneeling." came right after it, twice, in the same prompt (ANOTHER PLAYER,
  `raw/logs/2026-12-17_tabethys_magi-vs-priest_loss_pG3d-L8a.txt`:3293-3294, `raw/logs/2026-12-17_tabethys_magi-vs-magi_win_M4bvn9rZ.txt`:6546-6547). So
  no trigger reads it. A KNEEL that we typed asks for a `stand` in the next round (`ataxia_sitSent`, `ataxia/004`): a wrong guess costs one refused
  `stand`, whose line ends the mark; without it a `freestand` round could wait until the player stands. Live check 812 has the question.
- **The cost:** a knockdown between the press and the run finds no `stand` in the waiting round. The next press puts it in.
- **The Serpent** also leaves out what nobody can judge, and each pickup while equilibrium is down.
- The decision log has the row `idle` with what was left out.

## Two entries that wait run at once, and the second is refused (2026-12-17, OURS)

When balance or equilibrium comes back, the game runs EVERY entry that waits in that queue in the same tick. If the first one spends the equilibrium, the second one is refused
(`You must regain equilibrium first.`) and is then held in the equilibrium queue. Source: `kb/raw/logs/ours/2026-12-17_195720_Veera.log`:6733-6738 (TOUCH SHIELD, then ENDURE refused 1 ms later); all 10
such cases in `kb/raw`. A command that is queued while the equilibrium is ALREADY down does wait for it.

So a spender and a step do not go into the free queue together: send the spender when the equilibrium is up, then queue the step (`mnemosyne/008` `M._shieldDefers`, v4.7.831).

## What DIAGNOSE answers (2026-12-24, OURS)

**CONFIRMED in 12 raw wade records of 2026-12-21 to -24 (1,307 answers, counted twice, the second time blind [checked: r-20261224170109-ba7afe10]):** `You are:` with one row for each
affliction (1,027), or, with none, the one line `You are in perfect health.` (280); then "Equilibrium used: 0.85s." (0.68 to 0.85 s OURS).
**PLAUSIBLE: a full GMCP `Char.Afflictions.List` comes with it.** Of 19 such clean answers with a hidden count on our side before them and no new venom after them,
none left the count standing, though no trigger of ours read that line until this day. The raw record cannot show the list itself: its `=aff` rows are
our own table at a snapshot (`misc_scripts/026`), and it writes only Add and Remove. One of 689 answers named three afflictions that our table
did not hold, so there the list had not come first.

**Prone has two wordings (OURS, the same 12 records, counted twice):** `seated on the ground.` (AFFLICTION SHOW) and `sprawled on the ground.` (3 of 2,541 answer rows). Of the
rows that are in no AFFLICTION SHOW record, the others are `Bleeding for N health.` (382) and `Weakened by the residual power of the Eye of Proteus (N).` (114). Code: `ataxia/022`
`DIAG_ALSO`.

**A DIAGNOSE sent off balance or equilibrium is queued by the game and answered later.** 702 of our DIAGNOSEs went out like that (631 off balance, 71 off
equilibrium): the game said "diagnose was added to your ... queue" for 690, and the answers that came within 10 s took a median 4.2 s off balance and
0.5 s off equilibrium. A second DIAGNOSE meanwhile only costs its 0.85 s again (OURS, the same 12 records, UNCHECKED).

**The game's own balance queue drops `infuse<element>` out of a Blademaster's attack (CONFIRMED, OURS 2026-12-24).** We sent `drawslash 281396 infuselightning
sternum` off balance; the game answered `drawslash 281396 sternum was added to your balance queue.` and ran `DRAWSLASH 281396 STERNUM`. That
wade has 1,940 such answers, none with the infusion; 203 of its 930 swings were infused, those that ran at once. Not known: whether an explicit `queue add` keeps the word. The
way round it: `infuse <element>` alone needs no balance and stays in the blade until the next draw (`.claude/classes/blademaster.md`, "The charge of the
blade"). In general: read the `was added to your balance queue` line; it is the command that will run, not the one that we sent.

## Two weapons of one word, and what an ARC costs (2026-12-24, OURS)

**WIELD takes the word for a weapon that is in a hand already (OURS, 2026-10-27 and 2026-11-06).** With one scimitar in the left hand, `wield right scimitar`
was `You are already wielding that.` each time, and nine DSL in a row were refused: `You must be wielding two scimitars or battleaxes to use this ability.`
`wield scimitar` with no hand took the free one once (`2026-11-06_120238_Aegoth.log`, 12:04:16) and once it did not (`2026-10-27_135412_Tabethys.log`, 13:54:25).
Two weapons of one word need their IDs: `ataxia.getWeapon` (misc_scripts/022) takes them from the saved slots, the GMCP inventory or the last scan.

**ARC in the tower (OURS, 2026-12-22 and 23, 29 uses): 4.40 s, and 3.50 s with a boon for speed** (BASE 4.75): 2.2 of our ordinary swings.
