# Basher / Autobashing System

## Overview

Automated PvE hunting system for Achaea. Handles target selection, auto-learning of area denizens (with own-denizen exclusion for pets/allies), attack dispatch, pathfinding, danger detection, flee-heal-return loops (with no-flee areas that shield instead), and 22+ class-specific attack implementations.

## Key Files

| File | Purpose |
|------|---------|
| `basher/001_Bashing_Functions.lua` | Attack dispatch, danger levels, flee/recovery, battlerage, emergencies |
| `basher/002_Class_Bashing.lua` | 22+ class-specific attack commands |
| `basher/003_Bash_Stats_Functions.lua` | Session kill/XP statistics |
| `basher/005_Falcon_Cooldowns.lua` | Knight pet cooldowns: Infernal hyena maul + Runewarden falcon rake (~30s each) |
| `basher/006_Pariah_Cooldown.lua` | Pariah swarm devour cooldown |
| `basher/007_Mob_Damage_DB.lua` | SQLite per-mob damage tracking |
| `basher/008_Denizen_State.lua` | Per-denizen combat state (`ataxiaTemp.denizenState[id]`) + `ataxiaBasher_BR_AFFS` battlerage-affliction model; PvP-inert. Fed by `denizen_attacks_misc_lines/011-020` (charm/recklessness/aeon/weakness/stun applied+ended), the `010` HP feed / `003` sync. Drives the `ataxiaBasher_blademasterBattlerage` rotation (in `001`). Stages 1-2 of the [basher overhaul](denizen-lines-catalog.md) |
| `basher/013_Mounts.lua` | Our mounts: learned by ID from the mounts listing and skipped as targets (never by name -- "a massive dire wolf" is also a real denizen); VAULT makes that mount active; the MOUNTED belief (`ataxiaTemp.mounted`) and the jump verb (`mountjump` vs `leap`), with both refusal recoveries (v4.7.335-351); the jump over a wall on our own walk, for trigger `766_Wall` (v4.7.558) |
| `basher/014_Dead_Breath.lua` | The necromancy boon riders: BELCH (Dead Breath) and SOULSTORM (Deathtempest), each its own round on any class (v4.7.336-343; rounds since v4.7.553) |
| `basher/019_Card_Talisman_Rules.lua` | The card and talisman rules of the census (2026-12-07, `bash cards`): the clear-room tries (black diamond, jokers, Telar, Death's Call), the horn's rider, `lvmap` and its lock echo. Section "Card and talisman rules" below |
| `basher/020_Denizen_Blows_Data.lua` | GENERATED (`tools/mob_db.py export`): each measured denizen of the tower, and what the ongoing effects add |
| `basher/021_Denizen_Blows.lua` | `ataxiaMobs.expect(name)`, the DANGER line on entering a room, `mnem mob`. Section "What a denizen does to us" below |
| `genrunning/001_Bashing_API.lua` | Path generation, death/PvP handlers, events; `onDeath` also forgets the mount belief (v4.7.351) |
| `genrunning/002_search_targets.lua` | Target selection, stormhammer, legend deck |
| `genrunning/003_Engaged_Disengage.lua` | Enable/disable handlers, auto-rotation |
| `genrunning/004_Autobashing_Functions.lua` | Attack gates, throttle, patterns loop, manual/areabash toggle; `ataxiaBasher_requeueNow` re-queues the round when the state it was built from changes (v4.7.352) |
| `010_Prompt_Running.lua` | Prompt dispatch (calls basher functions) |
| `update_stuff/002_ataxia_Room_Update.lua` | Room change handler, flee return detection, Mnemosyne no-flee flag clear |
| `update_stuff/003_ataxia_RoomContents_Update.lua` | Denizen list population, auto-learn (skips own denizens) |

All paths relative to `src_new/scripts/levi_ataxia/levi/ataxia/`.

**Decision log (v4.7.535).** `ataxiaBasher_attack` (`001:262`) opens a `basher` frame and records its holds; the Magi ladder (`002:2666`) and the reflection stand (`017:87`) record picks and skips. `why` / the "Why" tab: `.claude/projects/decision-log/README.md`.

## Rider rounds (v4.7.553)

**A rider is not free.** A balance swing needs equilibrium up and an equilibrium action needs balance
up, so a rider in front of the swing (or after it) costs its own time before the next swing
(`kb/mechanics/balance-and-queueing.md`, "An equilibrium rider is not free"). The basher's own riders
are therefore the round, ALONE: `queue addclearfull freestand <rider>` (one command, no `;`, so the
server holds it until balance and equilibrium are back). `ataxiaBasher_riderRound` (basher/001) sends
it; `ataxiaBasher_riderGate` refuses it while a flee runs, the attack gate is shut, we are prone (a
freestand entry would wait and nothing stands us) or an escape owns the equilibrium
(`ataxia_escapeOwnsEq`, v4.7.543: a pull's step out rides the next swing). Each rider replays its round
on every 0.3 s rebuild until its own line lands or its bound passes; then the swing round goes. The tower's card waits 1 s for its answer first (`ataxiaBasher_mnemLdeckAwait`, v4.7.789).

| Order | Rider | Cost | Why it is worth the swing it delays | Replay until | Bound |
|---|---|---|---|---|---|
| 1 | Legend deck card (basher/010) | BALANCE, by card and class, OURS: Maran, Xylthus, Morimbuul none; Matic 1.1 to 1.8 s, Seasone 1.4 to 2.4 s, Icosse 1.4 to 2.8 s (`kb/mechanics/balance-and-queueing.md`, "What a card draw costs us") | every pick is a user rule (Maran 20%, Seasone 35% unless `aconfig seasone` is off, Morimbuul bound, Matic crowd, Covenant/Xylthus); since v4.7.858 Morimbuul and Maran also go beside the queue, before the holds (`ataxiaBasher_mnemLdeckRescue`) | the draw line (`legenddeck_cards/006`, `ldm.onDraw`), the charge line (`/001`) or the line of the last charge (`/002`) | `PENDING_WINDOW` |
| 2 | Nicator card (`nicator` toggle) | BALANCE, as above | the user's toggle | the `nicatorlegend` defence | 4 s, then 30 s rest |
| 2a | Horn of the Hunt (basher/019; ON for the maintainer only) | not captured | a boss or a mob of the danger list while we lead a group: +5% group damage to its type, once an hour | none: sent ONCE as a direct `send` with balance and equilibrium up, the hour stamped at the send; the swing goes on in the same round | no replay (a queued entry would be wiped by the round's `addclearfull`) |
| -- | Class cure (3 afflictions; with Splendour held 1, at 60% health or less, `kb/afflictions/class-cures.md`) | the cure's | unchanged; the card no longer rides it | its use line | -- |
| 2b | Area card (`ataxiaBasher.ldeckRules`, genrunning/002, since 2026-12-07) | BALANCE, as above | the area rule's card for this room (Maran, Matic among mhun keepers), one at a time; a default of every install, so after the class cure, never at 0 charges, given up for the session after one silent hold (`docs/legend-deck.md`) | the card's draw line, charge line or refusal (`ataxiaTemp.mnemLdeckAt`), or our balance falls after the draw | 4 s; a silent hold ends the room's list; a new room drops it |
| 3 | Death Stare (`consider <t>`) | 3.00 s eq BASE, 2.55 s OURS | one non-boss denizen dies outright, once per ripple | the kill line (mnemosyne/086) | 4 s on that target |
| 4 | Belch (Dead Breath) | 4.00 s eq BASE, 3.40 s OURS | a room hit at 2+ denizens (the user's log: three dead in one belch) | the belch or foul line | 4 s, same room, crowd and mana still there |
| 5 | Soulstorm (Deathtempest) | eq "greatly reduced" against a denizen; size not captured | the user asked for it, once per soul: +10% damage on that soul | the profane line | 4 s on that target, rest to 6 s |
| 6 | Deepfreeze (Winter's Heart), Infernal only (2026-12-01) | 4.00 s eq BASE, 3.40 s OURS | a cold hit on every denizen at 2+ (`deepfreezeAt`) | our equilibrium falls after the send (no first-person line is captured) | 4 s, then a 6 s gap so the swing has the next recovery |

Gold handling still rides the swing round (its cost is not captured).

**Deepfreeze, the landing (2026-12-01).** `ataxiaBasher_deepfreezeRider` (basher/002) starts a cast only
with our equilibrium up (`gmcp.Char.Vitals.eq`, which `update_stuff/004` copies to `ataxia.vitals.eq`;
the dispatch rebuilds on every vitals change, `genrunning/004`), and the round is the cast alone, so the
first fall of the equilibrium after the send is the cast. A false landing (another action took the
equilibrium) costs one deepfreeze. A crowd under the line, a denizen shield or a move ends the replay.
Magi keeps deepfreeze as its own round pick (`ataxiaBasher_winterDeepfreeze`); the rider refuses Magi.

**The class riders** (inside basher/002) still go in front of, or behind, their class's swing, and each
comment names the wait it costs. **While an escape owns the equilibrium they stand down** (2026-12-01):
each asks `ataxiaBasher_classRiderHeld` (basher/001: the reason from `ataxia_escapeOwnsEq(true)`, or nil)
through the local `riderHeld` before its helper is called (helpers stamp their holds when they pick),
records a skip for each rider, and the swing goes alone with the pull's step out that rides it
(`swarm.decorate`). With no escape the rounds are unchanged. The gated sites (basher/002):

| Class | Rider(s) | Cost (source) |
|---|---|---|
| Alchemist | wrack behind the educe | 2.00 s balance (AB) |
| Apostate | deathaura | 3.50 s eq (AB) |
| Blademaster | shin augment; shin storm | 4 s to activate (user); 4.00 s eq (AB) |
| Depthswalker | chrono blur; a PLAIN distortion (`dwDistortBoost` off) | eq (AB); eq (AB) |
| Infernal | deathaura and fury; quash (shielded rounds) | 3.50 s eq; 2.00 s eq (WIKI); 4.00 s eq (AB) |
| Jester | badjoke on an unshielded round | 3.00 s eq (AB) |
| Monk (Tekura, Shikudo) | Spirit Rend, Kai Choke, NUMB | 3.00 / 4.00 / 3.00 s eq (AB) |
| Priest | angel power behind the smite | 2.75 s eq (WIKI) |
| Psion | enact wrath, psi transcend, the emulation keepers, upheaval | 1.30 / 3.00 / eq / 2.30 s eq (AB) |
| Runewarden | uruz, dagaz, fury, sowulu | 5.00 s balance, 5.00 s balance, 2.00 s eq, 2.00 s balance (BASE); OURS uruz 1.5 s, sowulu 0.6 s (`kb/mechanics/ground-runes.md`) |
| Serpent | the Searing Light lightwall, against two denizens or more (the backstab round and the garrote round) | 4.00 s eq (AB) |

Not gated: pet orders (hyena maul, falcon rake), battlerage, the Two Handed SPEED (since 2026-12-07 the
last word of SLAUGHTER / CARVE / SPLINTER, `slaughter <t> speed`, no separate `battlefury focus`: these have no
limb word, like the game's example; it costs battlefury balance only), a BOOSTED distortion (no eq), the Psion's foresight and free shatter (no eq spent), the monk's
transmute (requires balance, does not spend it), the Pariah's swarm devour (its own 40 s cooldown), and
abilities that ARE the round (Tyranny, arc, bisect, the int monk's round, the Magi casts, the shield
breakers that replace the swing). Not gated because the cost is not recorded: Shin Phoenix (and it is
the full heal; since v4.7.855 it also goes outside the round, at once), the Jester's slippery, the monk's DRS. The infusion needs no balance (v4.7.857,
`.claude/classes/blademaster.md`, "The charge of the blade").
Tests: `src_new/tests/test_class_riders_2026_12_01.lua`.

## Which denizen next (basher/023, v4.7.763)

The maintainer, 2026-12-19: "who to target as a priority, either highest threat to us (afflictions, damages, etc) or easiest to kill". `search_targets` (genrunning/002)
gathers every listed denizen in the room in list order and asks `ataxiaTargetPrio.pick`. The score is threat per kill: `ataxiaMobs.expect` blow over its beat, times
1 + 0.25 per own affliction (the 0.25 is ASSUMED), over the damage one of that name took us to kill (learned this session: our hits on the target, trigger 350, closed
by its slain line, trigger 340, when the corpse has the target's id; median of the last 5, per name and ripple). Killing in that order takes the least damage over the room. Missing values take the room's
middle; with no data at all the list's order stays. Rules that stay above it: the spawn first (which asks it for the best of several spawns) and the diamond's elemental; a target of the player
or of a leader's call is never dropped.
**Wounds (v4.7.816, the maintainer 2026-12-22: "our targeting list which is static. Can we make it dyanmic?").** The kill damage counts by the health that is left (`P.left`: GMCP `IRE.Target.Info`, kept by id for
60 s; OURS, the wade records of December: 0 of 137 denizens healed 10 points within 60 s, 6 of 11 within 3 minutes, then most are full). **In a fight** `P.better` changes a target that WE chose when another is
at least 2 times as good (a chaser counts double against one that stays), with one look a second and 3 s between two changes; never when the one in hand is at 25% or less, a pull's hit waits, a pull, an escape or a flee runs (`swarmHold`, `escapeMode`, `bashFlee`), or the shield swap runs. Whose target it is: `P.ours` (ours is a NUMBER that `P.chosen` noted; a typed or called one is a STRING, also for the same denizen). The swap
itself (`ataxiaBasher_shieldedTarget`) takes `P.pick`'s best. Measured before it was built (two wades, 3,731 s with a target): another one 1.5 times as good stood there for 76 s, nearly always a wounded one;
at 20 of 68 picks beside a wounded one we began one at least 20 points healthier. So a list of dangerous names would gain little: the measured threats lie close together. **In the tower the kinds that follow us out go first** (v4.7.794, the maintainer, 2026-12-21): while a denizen here is known to chase
(`S.chases`, mnemosyne/009) and another is not, only the chasers compete, by the same score. A kind that stays can be left behind while we heal. A pick that differs from the list's first echoes `TARGET <name> (#id): ...`; each pick is a `target` row of the decision log. `ataxiaBasher.targetPrio = false`
(saved) turns it off; no alias yet. Live check owed: the first wade room with two scored denizens. Tests: `src_new/tests/test_target_priority_2026_12_19.lua`.

## What a denizen does to us (basher/020 and 021, 2026-12-15)

The maintainer: "create a database of each mob and what they afflict and typical damage they inflict (type)". The database and its rules:
`.claude/projects/mnemosyne/10-wade-log.md`, "What each denizen does to us". The package carries a small part of it.

**The one function to ask** is `ataxiaMobs.expect(name [, ripple])`. It gives nil for a denizen that we have not measured, else:

| Field | Meaning |
|---|---|
| `blow`, `big`, `bigKind` | the typical and the biggest damage of ONE attack, all its types together, at this ripple; the main type of the biggest |
| `types` | `{ ["cold"] = { blow, big, share } }`, the names as the game prints them |
| `every`, `everyKnown` | seconds between two attacks of one of them; the beat of all denizens at that speed and false when its own is not measured (2.0 s, and 1.5 s from ripple 50; it was 40 before Season 3) |
| `room` | the typical damage of its blow for the whole room, or nil |
| `affs` | the afflictions that are its OWN: no ongoing effect of the ripple explains them |
| `effects` | what the ongoing effects that are on NOW add beside it: `{ name, affs, rate, blow, kind, every }`. An effect that changes a denizen's own blow (`f` in 020) is already in `types`, `blow` and `big` |
| `x`, `n`, `rough` | the blow against a usual one; blows measured; true when only the totals of ripples are known |
| `sure` | true when the numbers are scaled to THIS player |

- **Whose numbers.** The table is damage to the maintainer's characters. `ataxiaMobs.onHit` (trigger 351) compares each hit whose line names the denizen with it; the middle of
  the last 40 is this player's factor, one for cutting and blunt, one for the rest. Before 12 hits `sure` is false, and the line gives the type and `x`, no number.
- **An affix that makes blows harder (T109, 2026-12-24).** `f` in `ataxiaMobs.effects` is a factor by damage type. Our wades prove it (10 ripples of 3 wades: Deluge), or it is the
  game's own number until they do (`STATED` in `tools/mob_db.py`, marked in the page): Feeble Spirit x1.4 on cutting and blunt, Prey on the Weak x1.25 on all but unblockable, its critical
  hits not included. The same factors are taken OUT of a blow that we measured under them, so 15 blows fell (agitated jaguar 2,938 to 2,382). Replayed over the raw records of 2026-12-21 to
  2026-12-24 (OURS, 4,732 visits to a room with denizens), `S._knownRate` is over its line in 85 visits; with the table before it was 95: 1 visit more, 11 fewer. So the room warning did not
  become more frequent; it is now right for an affix that is on, and no longer too high for a denizen that we had met mostly under Feeble Spirit.
- **The DANGER line** is ONE line for a room (`B.room`, `B.danger`): it comes when one blow of a denizen there is 30% of our maximum health, or when everybody in the room
  and the ticks of the active effects (counted once) take 100% of it in 10 s (`B.ONE`, `B.TEN`). It names the one with the biggest blow, or the one that does the most, and `(+n)` for the
  others. It comes again in the ripple only for a room that is not a part of one already said. Until 2026-12-15 it added up each name alone, and 18 of 30 recorded rooms that took all our
  health in 10 s got no line, among them a greater and a lesser water elemental at ripple 36, where we died twice.
- The real script, run over the two raw wades of 2026-12-15 (ripples 28 to 50, 1,665 room lists), said 25 lines; three were the lesser water elementals of ripple 36 ("up to 4,510 cold",
  the biggest wave was 4,606). Against 924 hits its typical blow was 8% off at the median, 27 to 35% at the worst tenth (the table was made from these wades too, so a new wade can be worse).
- **The table changes at an export, and these limits read it:** the DANGER line (`B.ONE`, `B.TEN`), `biteRate` 10 (the Serpent's short swing) and `bisectOutRate` 6.5 (`basher/002`), the Bard's
  `expectedRate` and `floorBlow` 30, and the two that were counted again: `KNOWN_SHARE` 15/13 (`mnemosyne/009`: a room is known to hurt) and `MODEL_SHARE` 0.54 (`basher/002`: Uruz's sketch).
  Checked again with the table of 2026-12-24 (309 denizens, it was 290; OURS, one derivation, UNCHECKED), the real 021 over 4,594 room visits: a room of 15% of our live maximum
  health a second or more: 69 visits before, 55 now, and of those the worst 4 s really took 13% a second in 12 before, 17 now; 3 or more denizens: taken over known 0.90 before, 0.85 now
  (13/15 is 0.87). Uruz with 3 or more denizens (65 sketches): 0.54 stops 13 before, 15 now. So both limits stay, and a new table moves these two little because `ataxiaMobs.onHit` learns the player's own factor.
- **The two whole-sum limits moved more** (OURS, one derivation, UNCHECKED, the raw records of 2026-12-21 to 23): over the 10% line of the bite 34 of 996 Serpent room states before,
  60 now; over the 6.5% line of BISECT 212 of 2,279 Runewarden room states before, 305 now. Both go the careful way (the shorter swing, no BISECT with a step out waiting). Live check 891.
- The beat of all denizens is measured at speeds +1 to +14 (ripples 5 to 74): 3.0 s at +1, 2.5 s at +2 to +4, then as above. A Serpent's own lone denizens gave less below ripple 20 (2.1 to 2.5 s, OURS, UNCHECKED), so a price takes 2 s at most (`S.roundSec`, `mnemosyne/009`). `mnem mob off` stops it (`ataxiaBasher.mobWarn`, saved).
- **A fast kind (`q=true` in its row, v4.7.847)** attacks every 2.0 s also below ripple 25 (the royal guard of Zanzibaar 1.5, the piranha 1.0): most ripple bosses and some strong kinds, 20 of them. Until
  then its gaps there were scaled as if it slowed down (Duke Semiro: 1.4 s in the table, 2.03 s in 35 of our gaps), so from ripple 25 the table said 19 to 30% too much damage a second for most of them. Who is marked:
  `tools/mob_db.py` `fast` (8 lone gaps or more, their middle at 2.25 s or under, two fast gaps for each ordinary one). The numbers did get SMALLER for a kind that killed us: the Unsidhe wretch
  (ripple 32, 2026-12-14; 1.6 to 2.0 s). Its own death log shows 2.0 s for one wretch until a second came in. With two of them the known-blow part of `S._roomDeadly` now says about 14.6%
  of 13,277 health a second and not 18%, so it no longer calls that room deadly before the first blows (the line is 15%); the part that counts the damage taken (13%) held there about 2 s after the second one came.
- It sends nothing. Who reads it: `S._roomDeadly` (`mnemosyne/009`), `ataxiaBasher_roomRatePct` (Uruz, Dagaz, BISECT, the Serpent's short swing) and the Bard's dance (`basher/002`), the target
  priority (`basher/023`). NOT `S._roomRound`, `S._standsIn`, `S._hitRunWhy` or `S._tumbleInWhy`: they price the blows that we took in this ripple (`K.knownBlow`); only the seconds of a round (`S.roundSec`) are the table's, and for the ripple's boss `S._standsIn` prices one round with his `big` (2026-12-24).
- Tests: `src_new/tests/test_denizen_blows.lua`, `tools/test_mob_db.py`.

## Card and talisman rules (basher/019, 2026-12-07)

The facts of each item, and which rule uses it, are in `kb/items/cards.json`; this is how the code runs them.
`bash cards` (aliases `configs/040`) lists the rules; `ataxiaBasher.cardRules` holds the switches (nil = default: jokers ON;
diamond, horn and map echo ON only for the maintainer's character, `ataxia_isMaintainer`; the rest OFF), `ataxiaBasher.cardRuleAt` the saved stamps (horn, bugle, map, cracks used).

- **A try has no line to wait for.** No use line of the diamond, horn, bugle or map is captured. A try ends on its answer
  (a card's draw, charge or refusal line via basher/010 Confirm/Rejected, which stamps `ataxiaTemp.cardRejectedAt`; a new
  denizen whose name holds "elemental" for the diamond), on our balance or equilibrium falling after we saw it up, or on its bound (4 s; diamond 10 s).
  At the bound with our balance up nothing ran: that rule stops for the session, said once.
- **The clear room** (`ataxiaBasher_clearRoomHold`, called by `genrunning/004` tryAttack where no target is left, before
  `nextRoom`): one try at a time on `ataxiaTemp.cardIdle`, sent ONCE as `queue add freestand <cmd>` (it deletes nothing in
  the queue; nothing is attacked here, so no `addclearfull` follows), and the walk waits. Order: joker, Telar, diamond; the rider gate is asked only when one of them wants to go. A joker
  goes only after LDECK LIST showed it this session (`ataxiaTemp.ldeckListed`, set by `ldm.deckLine`); a joker draw with
  no answer line stops it for the session. In
  manual mode a try is sent but nothing waits (there is no walk). The diamond's elemental is `ataxiaTemp.diamondPrey` (never while another player is in the room);
  `search_targets` (genrunning/002) takes it before the target list.
- **The spawn first (v4.7.662, 2026-12-11; five affixes since v4.7.846).** Under a spawn-on-kill affix whose spawn has a room name (`spawnName` in
  `mnemosyne/017` `M.AFFIX_REGISTRY`: Dreambound and Dreamcursed `manifested nightmare`, Deathmarked and Deathbound `elite quisalis
  assassin`, Heretical `corrupted priest`, Thunderous `armoured stormshaper`), `search_targets` attacks the spawn (`M.spawnHere()`) before any
  normal denizen, even while the old normal target lives, explorer on or off. It leaves a shield swap (`ataxiaTemp.retarget`) alone. Each switch is a
  `target` decision row and one `SPAWN FIRST -- ...` echo. Target order only: no killing blow is held. Why: about 4 normal
  kills in 10 call another one ([kb](../../../kb/mechanics/mnemosyne-affixes.md), "A kill can call a spawn").
  **Since v4.7.846:** any other target at 25% health or less, a boss too (his death ends the ripple and the spawn goes with it), is finished first (`ataxiaTargetPrio.nearlyDead`; not with `targetPrio` off); of several spawns `ataxiaTargetPrio.pick`
  takes the best (the most wounded, as they are of one name); a spawn that we fight stays the target unless `P.better` finds another spawn 2 times as good. Until then
  the oldest one was held (OURS, raw record 2026-12-22, 16:42:17: two Stormshapers at 64% and 28%, and we died). The gain is not measured yet.
  Tests: `src_new/tests/test_affix_spawns_2026_12_24.lua`.
- **The Death's Call** is asked at the end of the path (`ataxiaBasher_nextRoom`, path empty): "hold" while its try runs,
  then "rerun" (`ataxiaBasher_generatePath` and on), else the hunt ends as before. `ataxiaBasher_areaoff` clears the
  rerun and any clear-room try.
- **The horn** (table above, row 2a). "We lead" = the 811 line ("You are leading a group consisting of: ...") seen in
  the last 30 min (`ataxiaTemp.leadingAt`; the player types GROUP) AND a player from 810/811 in our room; a follower
  alone is not leading. Besides the round's rider gate, the horn asks the full `ataxia_escapeOwnsEq()` (dying fast, the
  player's escape waiting). The type is `cardRules.hornTypes[<name lower>]`.
- **The map** is never sent by a rule. `ataxia_mapEscapeEcho` rides `ataxia_lockBreakHeartbeat` (can(x)/003).
- **The tower layer outside the tower** (`basher/010`): `mnemLdeck.outside.<card>` switches Matic, Seasone, Xylthus and
  Covenant on outside Mnemosyne, in the same pick; outside, Matic counts only denizens of the area's target list and
  Xylthus's boss check reads `ataxiaBasher.bloodMaidenBosses`. Icosse is a tower row behind `mnemLdeck.icosse`.
- **The jokers in the tower** (the maintainer, 2026-12-07: "Turn the jokers on in the tower too"): when a tower row wants
  Matic or Icosse and that card is at 0, the pick asks `ataxiaBasher_towerJoker` (basher/019) and draws the joker in the
  same round (the row's pending replay; the joker keeps the row's gap on its own stamp). A joker draw counts as sent only
  when its rider round or free-queue send went (`ataxiaBasher_mnemLdeckSent`); a lapse before that drops it unstamped, so
  a shut rider gate does not stop the joker. Confirm, Lapse and Rejected of
  basher/010 report the end to `ataxiaBasher_towerJokerDone`. The clear-room joker rule stays out of the tower: manual
  mode ignores its hold.
- Test: `src_new/tests/test_card_talisman_rules_2026_12_07.lua`. Live checks: `docs/live-checks.md` rows 18-26.

## Documentation

| Doc | Contents |
|-----|----------|
| [01-architecture.md](01-architecture.md) | State machine, dispatch chain, gate sequence |
| [02-configuration.md](02-configuration.md) | All settings, thresholds, safe rooms, target lists |
| [03-flee-heal-return.md](03-flee-heal-return.md) | Flee-heal-return loop, state vars, edge cases |
| [04-pathfinding.md](04-pathfinding.md) | Area bash, path generation, stuck detection |
| [05-safety-systems.md](05-safety-systems.md) | Danger levels, PvP detection, death handling, circuit breakers, the numbness debt, hidden health (the estimate while recklessness hides our health) |
| [00-reference-from-claude-md.md](00-reference-from-claude-md.md) | The basher, `bashStats` and mob damage sections of `CLAUDE.md` until 2026-11-13, moved verbatim (44 KB). Not yet reconciled with the files here: where they disagree, check the code |
| [battlerage-pve.md](battlerage-pve.md) | **Battlerage for PvE** — rage mechanics + global cooldown, all 10 denizen afflictions (what each does + tactical value, mitigation-first), how the rotation uses them, Blademaster's kit |
| [denizen-lines-catalog.md](denizen-lines-catalog.md) | Better-Blademaster-basher overhaul: our-attack / battlerage / denizen-affliction line catalog + BR spec; per-denizen state model; staged rollout |

## The "Denizen Attacks / Misc Lines" folder is gated (v4.7.425)

`triggers/.../denizen_attacks_misc_lines/` (001-026) ships with its folder **OFF**. `basher_engaged`
("basher enabled") turns it on and `basher_disengaged` turns it off. Because `ataxiaBasher.enabled`
is saved, a reload or reimport used to bring the basher back ON with the folder still OFF and no
event, so every line in it (denizen state 011-021, inhibit 023-024, thrall disruption 025, the
cleave splash 026, the clean-up gags) was dead while bashing. `ataxiaBasher_syncLineTriggers`
(`genrunning/003`) now runs from `ataxiaBasher_gmcpDispatch` on every vitals update while the
basher is on: it asks Mudlet `isActive(...)` (never a cached flag, which survives the reimport) at
most once per 2 s and re-enables the folder and "Gold Dropped". A new trigger added to this folder
fires only while the basher is on.

## The bashing DIAGNOSE (2026-12-04)

Two senders ask DIAGNOSE while bashing, at two or more hidden afflictions (`ataxia.afflictions.unknown`, raised
by trigger 715 "You are confused as to the effects of the venom." through `confirmedUnknownAff`): the round
(`attackRound`, `basher/001`) and `confirmedUnknownAff` itself (`004_Aff_gains_losses`). Both ask one rule,
`ataxiaBasher_diagnoseAsk` (`basher/001`), in this order:

1. The queue rule `ataxiaBasher_queueOwnedWhy`: the escape owns the equilibrium, a stand or a shield is queued.
2. One DIAGNOSE per `ataxiaBasher_DIAG_GAP` (8 s), stamped on `ataxiaTemp.diagAskedAt` by either sender.
3. `ataxiaBasher_diagnoseWorth`: the answer can change a decision. Either the class cure (can(x)/003
   `ataxia_loadCureCommand`: it can be used now, fewer than `ataxia_loadCureMin()` (3) known afflictions a
   random cure can take, and known + hidden reach 3), or the lock (one or two of asthma, slickness and
   anorexia known: a hidden venom can raise `ataxia_lockStage`, which starts the lock retreat at PRE-LOCK and
   the lock break at soft lock).
4. The round only: not prone. Its `freestand` entry waits while we are down, and the round that stands us
   would be held behind it. 004's `free` entry does not wait for standing.

After either sends (`ataxiaBasher_diagnoseSent`, `basher/001`:1395, which stores the queue: `freestand` for the
round, `free` for 004), an ORDINARY round HOLDS until the answer, until a send deletes the DIAGNOSE, or until
`ataxiaBasher_DIAG_WAIT_MAX` (4 s). The answer is the game's full `Char.Afflictions.List`: `afflictionList`
rebuilds our afflictions (the hidden count goes) and calls `ataxiaBasher_diagnoseAnswered`. Every hold is a
`skip diagnose` (round) or `diagnose hold` (004) row with its reason; 004's sends are recorded too.

**What the wait holds (the review of 2026-12-04).** The hold is `ataxiaBasher_diagnoseRoundHold` (001:1465),
asked by `ataxiaBasher_assembleAttack` (001:2972) BELOW its rescues. Until then `attackRound` asked it first,
so a 4 s wait held the wand of reflection, the Maran barrier and the Magi reflection stand, and every pull:
the pull's arm gives up after 2.5 s (`PULL_ARM_TIMEOUT`, `mnemosyne/009`) and steps out with no hit. Now:

- The wand, Maran and the reflection stand go whatever the wait says.
- A round that carries a pull's hit (`S.pullHitPending`) is never held.
- The escapes are not rounds: the swarm sends them, and the wait never holds them.

**A send that deletes the DIAGNOSE ends the wait.** A deleted DIAGNOSE never answers, and the rounds waited
the whole 4 s for nothing. `ataxiaBasher_diagnoseLineDeletes` (001:1413) says whether a line deletes it:
`cq all`, `clearqueue all`, `queue addclearfull`, or `queue addclear <q>` / `clearqueue <q>` of the DIAGNOSE's own queue (ADDCLEAR
empties only its own queue: `queue addclear eq ...` leaves it). Each sender in `basher/001` and `mnemosyne/009`
calls `ataxiaBasher_diagnoseNoteSent(line, who)` (001:1436) after its send, and the wait ends with the record
"the DIAGNOSE wait ends: <who> deleted the queued DIAGNOSE (<line>)". At death `ataxiaBasher_onDeath`
(`genrunning/001`) ends it too.

- In 001: the shield (flush and send), `ataxiaBasher_cqDiagnose`, trigger 348's `cq all`, the flee, the
  player flee, the wand, Maran, the Magi reflection cast, the bloodshield and rider rounds, the mindseye
  round, the class cure round and the class round.
- In 009 (through the file's `sendNoted`): the hit and run's way in, the tactical move, `S._queueMove`
  (its raw path, and its `ataxia_queueChain` path), the pull with no swing, the panic tumble, the Seclusion
  fling, the escape's hover, the compromised hover, the icewall melt and `S.reset`.

**Senders that do not note it.** A grep of `src_new/scripts` (2026-12-04) for `send(` lines with `cq all`,
`addclearfull`, `addclear freestand` or `clearqueue all` found 48. The 11 in 001 are noted. The other 37
are not: `ataxia/003` (6), `mnemosyne/018` (5), blademaster/005, bard/001 and algedonic/001 (3 each),
rw_2h, pariah, dwc, dwb_runie and `genrunning/001` (2 each), and one each in `mnemosyne/004`,
misc_scripts/020, mage/005, apostate/015, algedonic/003, `basher/013` and 010_Prompt_Running. Also not noted:
`ataxia_queueChain` (`ataxia/003`, `queue addclear free ...`), called from `mnemosyne/008` and 013, and
about 108 sending lines in 97 trigger, alias and key files. For these the 4 s bound ends the wait.
The one place that would cover them all is the send wrapper (misc_scripts/031).

**Why.** The Magi's decision logs of 2026-12-03 had 294 round DIAGNOSE picks, a median 3.46 s apart, and only
17 (6%) were followed by a class cure within 6 s. 190 came with equilibrium down, and 284 had a round with
`queue addclearfull` within 3 s (median 0.54 s), which deleted the queued DIAGNOSE before it could run. So
no answer came, the hidden count was never reset, and the round asked again 3 s later: of 205 picks within
15 s of the one before, the count rose in 110, stayed in 76 and fell in 19. In that day's death records, 22
of 37 picks had no `You are:` answer within 3.5 s. When one did run, the prompt's `??` went at the answer
(`wades/deaths/2026-12-03_194152.txt`, 19:40:37.254). Server-side curing cures a hidden affliction BY NAME: the
game sends gmcp `Char.Afflictions.Remove` for it, with no Add before it (798 such removes in 6 raw wade records,
2026-12-16, OURS). Until 2026-12-16 nothing read that Remove, so the count only went up until an answer came
(24 shown against 4 real in the Bard wade of 2026-12-16). Since then such a Remove lowers it, and the DIAGNOSE
answer's text sets it (`ataxia/022_Hidden_Afflictions.lua`, "The hidden count" below).

**Not in the rule, and why.** The recovery's wait (`mnemosyne/009` `S._blockingAffs` reads the hidden count)
runs only while the swarm recovers, and `S._diagnose` asks for itself then (every `S.RECOVER_DIAG` s); when the
hidden count is its only hold, `S._askHidden` asks instead ("The hidden count" below). The
escapes (`S._legsOut`, `S._bound`, `S._armsOut`) read limb breaks, webs and binds, which come with their own
lines, or the game's refusal line. Trigger 348 (`ataxiaBasher_onConcentrateLine`), `ataxiaBasher_cqDiagnose`
(the fire elemental triggers) and `S._diagnose` keep their own rules. No class offense reads the round's
DIAGNOSE or its stamp (grep of `src_new/` for `sent_diagnose`, now gone, and `diagAskedAt`).

Tests: `src_new/tests/test_basher_diagnose_gate.lua` (with "the wait ends when a send deletes its
DIAGNOSE"); the shield and escape order in `src_new/tests/test_basher_diagnose_shield.lua`. The wand and
Maran through the real `ataxiaBasher_assembleAttack`, and the pull's hit, in
`src_new/tests/test_wade_map_escape_2026_12_04.lua` ("items 7, 8 and C").

### Why a FITNESS class still asks (2026-12-21, do not propose this again)

FITNESS cures only asthma, so a proposal of 2026-12-21 (OFF-2 and DEF-5 of the wade review) was to drop the
class-cure reason for a FITNESS class while no asthma is known. **Decided: it stays.** Measured in one wade of a
Runewarden (7,934 s; OURS, UNCHECKED): the question costs about 9 to 20 s of an hour, and 11 of the 78 asks with the
class cure as the reason found an asthma that we did not know (FITNESS went out within 4 s after 6 of them). A hidden
asthma also stops our smoking and is a piece of the lock. A gate "only while asthma may be hidden" would have skipped
none of the asks: in none was asthma known already, and our code cannot rule it out of the hidden ones.

### The hidden count (2026-12-16)

`ataxia.afflictions.unknown` counts the hidden venoms ("You are confused as to the effects of the venom.",
`ataxia/004` `confirmedUnknownAff`). It is an upper bound: a venom of an affliction we already hold prints the
same line. What lowers it, all in `ataxia/022_Hidden_Afflictions.lua` (the analysis:
`E:/TAOM-handover/sessions/achaea-hidden-affs-2026-12-16.md`, outside git; numbers OURS, UNCHECKED):

- **A cure.** A gmcp `Char.Afflictions.Remove` of a name we did not hold and did not predict lowers it by one,
  floor 0 (`ataxia_hiddenRemoved`, called by `lostAff`). Our own `curing predict X` also gets no Add but a
  Remove, so each predict is noted from `sysDataSendRequest` (`ataxia_hiddenSent`) for `ataxia_PREDICT_MAX` s.
- **The DIAGNOSE answer.** Trigger `unknown_checks/007` (`You are:`) collects the rows up to `Equilibrium used`
  or the prompt; `ataxia_diagnoseAnswer` maps them through the game's DIAGNOSE texts (generated from
  `kb/afflictions/afflictions.json`; the 12 texts with a number or name in them, such as "suffering from 2 cracked
  ribs.", by a pattern) and sets the count to the named afflictions we neither hold nor
  predicted: 0 when the full gmcp list came first. A full `Char.Afflictions.List` still resets it (`afflictionList`).
  An answer that finds nothing is the one line `You are in perfect health.` (280 of 1,307 answers, OURS): trigger `unknown_checks/008`, since 2026-12-24.
- The hobble and disloyal-coward lines (`unknown_checks/001`, `003`, through `ataxia_hiddenShown`): one off, once
  while it lasts. The name is then EXCUSED (`ataxiaTemp.hiddenExcused`) until its own Remove or the next answer,
  so that Remove does not lower the count again (a predict excuses only `ataxia_PREDICT_MAX` s). An answer excuses
  the names it gives that we only predicted. Truthseeker and login, as before.

The prompt shows it as `N?` in OPEN `gold`, the `?` after the value (`ataxia/005`). The swarm's holds (going back in, moving on from a
quiet room, the end of a recovery, the U-turn escapes) send one DIAGNOSE when the count is their only hold
(`mnemosyne/009` `S._askHidden`: only while the explorer's swarm or the basher runs in the tower
(`S._hiddenOwner`; played by hand it never sends), balance, equilibrium, not paralysed, `ataxiaBasher_queueOwnedWhy`, one per
`S.HIDDEN_DIAG_GAP` = 10 s, a decision row per send and per new hold; its stamps on `ataxiaTemp`). The recovery's own attack hold
(`S._armRecoverHold` keeps `swarmHold` up on every tick) does not count as a queued pull chain there (`S._recoverHoldOnly`, v4.7.844):
the recovery waited for a DIAGNOSE that its own hold kept back, 36 and 53 s at 100% health (OURS, 2026-12-23). Tests:
`src_new/tests/test_hidden_afflictions.lua`.

## Battlerage: the game's own charge, indifference, and the cooldown timers (2026-12-21)

- **`freerage`.** The GMCP defence `freerage` is added and removed with a free battlerage charge (OURS, our wade of
  2026-12-21). `ataxiaBasher_brFree` (`basher/001`) reads it too, once our last spend is over 2 s old, so a charge
  that a stun, a missing target or a cooldown refusal lost at the send is used again. The rotations of
  `ataxiaBasher_assembleBattlerage` hold a free pick (`ataxiaBasher_brFreeHeld`, `ataxiaTemp.brFreePick`): the same
  command in every rebuild for up to 3 s, until a fire line, the end of the defence, a refusal (triggers 329, 344,
  345), indifference or a new target. It also ends when our class changes, when the second denizen it names (charm, dragonfear,
  korkma) is gone, and, for a Bard's `play` command, when the doubled back bonus is on (CHARM and TRILL would move us). A second
  Rage-Fuelled line during the hold is the same charge, not a second one. Without it the next rebuild took the free cast out of the queue, and the Magi and the
  Blademaster counted one more cooldown as used every 2 s. A pick we pay for is not held there.
- **Indifference.** While `ataxia.afflictions.indifference` is set, no battlerage is sent (`ataxiaBasher_brBlocked`):
  `rageAfford`, `cullAfford`, the battlerage raze of a shield, and the four rotations that hold a pick
  (`ataxiaBasher_brHold`, which also gives back the cooldown stamp of a pick that had not fired: BULWARK counted a
  refused cast as used). The stamp comes back only for the abilities whose fire line we read (all four of the
  Runewarden, `curse`, `deaden`, `psidaze`, `overwhelm`); any other pick may have fired unseen. Never a guess from a ripple's name. **When the game hides it (v4.7.847):** OURS, 2026-12-21 and 22, 25 refusals in 8 episodes with no indifference in GMCP, the longest 12 in 12.8 s. The refusal "You feel so indifferent to
  the rages of battle that you cannot use that ability." (trigger 841, `ataxiaBasher_brIndifferent`) stamps `ataxiaTemp.brIndiffAt`: `brBlocked` holds for 5 s, each
  refusal renews it, the GMCP removal ends it (`lostAff`), and the refused pick's cooldown stamp and free charge come back at the line: here for every ability,
  because the game itself says that it did not run. The Magi, the Blademaster and the Bard hold no pick, so there the newest stamp under 3 s old is taken back (`BR_STAMPS`, `brUnstampNewest`). It is short because it
  holds BULWARK too. It saves commands, not damage: the game refuses while the affliction stands. No `curing predict indifference` is sent: whether the server knows that word is not checked. No REAP replay was built.
- **Cooldown timers.** A timer of an earlier cast that is left running ends the newer cooldown. The Culling blade did
  that (the ready line cleared only the handle), and the four slot triggers 330-333 overwrote a live handle. All arm
  sites now kill the old timer (`ataxiaBasher_brArm`, trigger 342, `basher/011`).

## Alias round (stage A, flag off by default)

The plan, its consumer table and the game lines still owed: `docs/plans/alias-bash-round.md`. Stage A is built
and OFF: `ataxia.settings.bashDelivery[<class>]` is nil (raw) until `aconfig bashround alias` (alias
`configs/039_Bash_Round.lua`). With the flag nil or `raw`, every send is byte-identical to before
(`src_new/tests/test_bash_alias_round.lua`, "flag_off_byte_identical"). No fight has run it.

On the alias path the attack round (`ataxiaBasher_assembleAttack`, `basher/001`) goes through
`ataxiaBasher_bashRound` (`ataxia/003`, the last section): `setalias lvbash stand/<round>` only when the text
changed, and `queue add free lvbash` only when no entry of ours waits (`ataxiaTemp.bashSend.queued`). It is
queued again after the run line (trigger `clean-up/001` -> `ataxiaBasher_bashRan`, never inside the trigger),
after a line that empties the free queue (the send wrapper `misc_scripts/031` -> `ataxiaBasher_bashSendSeen`:
`cq`/`clearqueue`/`queue clear` all|free, any `queue addclearfull`, `queue addclear free <not lvbash>`), after
`[System]: Your queue is full.` (trigger `general/003`), and once per 1.5 s by the watchdog when balance and
equilibrium are up and no run line came. A hold writes the no-op body once and queues nothing
(`ataxiaBasher_bashIdle`): every hold return of `tryAttack`, and at its 0.3 s cooldown gate a hold already set, a cycle of `ataxiaBasher_attack`
that sent no attack round, and the shield (`ataxiaBasher_queueShield`). Not while a pull's hit waits: that round
armed the swarm hold and escape mode itself (`mnemosyne/009` `S._onPullSent`), and its step out goes after it as
`queue add free lvmove` (`S.decorate`). A round with `/ % {`, a move, a clearing queue line or over 138
characters goes raw for that round. The basher off and `aconfig bashround raw` write the no-op body, send
`clearqueue free` when our entry waits (a re-enable would queue a second one), and drop the state; `raw` on a class
that was on alias writes the no-op body with no state too (after a restart). A login drops the state (`login/001`).
`bound` and `daeggerimpale` stop a `free` entry, so the watchdog does not count that wait. Everything else that sends `addclearfull` or `cq all` (the class cure, riders, the bloodshield, the
reflection cast, the flee, the swarm, PvP) stays raw and is read by the wrapper. Records: the decision log,
system `bashround`.

Review fixes (`docs/reviews/rca-alias-bash-round-2026-12-07.md`):
- **A target change clears nothing** (`ataxiaBasher_bashTargetChanged`): riders in the body are held nearly every swing,
  so a `clearqueue all` there deleted a queued shield, prone stand, a pull's `lvmove`, a phial or a DIAGNOSE. The next
  rebuild rewrites the body. A piece the game refused and HELD still runs at the next recovery, at the old target
  (owed game line 9 of the plan). No requeue is called (it dispatched a swing from inside `search_targets` during a
  speedwalk tick, `genrunning/002:159-162`).
- **The run line says LVBASH**, so `ataxiaBasher_bashRan` reads the body that ran: `cast flood` or a body ending in
  `cast gust` calls `ataxiaBasher_onFloodCast` / `_onGustCast`, the same functions the Magi triggers
  (`magi_offense_tracking` 030, 036) call for a raw run line (cast clocks, the kite's one-AoE call).
- **The queued flag also drops** on the game's `Queued free commands cleared.` / `All queued commands cleared.`
  (trigger `clean-up/016` -> `ataxiaBasher_bashQueueCleared`: a `cq all` typed by hand bypasses the wrapper), and the
  watchdog runs from a 1.5 s `tempTimer` armed when `lvbash` is queued (`ataxiaTemp.bashSend.timer`; killed by the run
  line and each reset; when it fires and the entry is lost it calls `ataxiaBasher_requeueNow`). The game's reply to
  a clear of OURS must not reset a re-queued entry: the wrapper adds one to `bashSend.clearsOwed` for each clear the
  game answers, and that many `cleared` lines pass, however late (why-row "reply to our own clear, already re-queued");
  the next resets. Until the second review batch a 2 s window decided it.
- **Mode is per class, `bashSend` is global:** `bashOff`, `bashSendSeen` and the clear handler drop a leftover state
  when `ataxiaBasher_bashMode()` is not alias, and write the no-op body if the game's body is an attack. `aconfig
  bashround raw` on a class that was on alias passes `leaving = true` to `bashOff`. `aconfig bashround alias|raw`
  refuses before GMCP names the class.
- **The wade log** (`mnemosyne/020`) maps our alias on the send side too (`setalias lv<x> <body>` is its body), so an
  alias round gets its pick on the LVBASH run line. The second batch, with the limits that stay: the plan, "Review
  fixes, second batch" and "Known limits of stage A".

## Both arms out: one attack each 2 s (basher/001, v4.7.793)

OURS, the log of 2026-12-21: 236 refusals "both of your arms must be whole and unbound" in 43 episodes (up to 5.9 a second). A round
sent `get gold;open pack;put gold in pack;close pack;<swing>` and each of the four needs the arms. While trigger 344's stamp
`ataxiaTemp.armsRefusedAt` is under 3 s old and `ataxia_selfArmsOut()` holds (`ataxiaBasher_armsRefusing`), the gold stays in the hand and
`ataxiaBasher_armsThrottle` lets the swing go once each 2 s (the refusal counts as the last send); between, the round is the free orders
only (`ataxiaBasher_armsFreeRound`: the class's battlerage and the pet order, no fury, no runes) and nothing goes when there is none (the
decision log says why). Each send renews the refusal line, so RESTORE (mnemosyne/024, `ataxiaBasher_weaponRefused`, 10 s) still sees it.
The throttle sits in `assembleAttack`, below the escapes and the last stand: it holds no round of the danger ladder.
Two exceptions: a refusal within 0.5 s of a round that carried the gold (`ataxiaTemp.armsGoldAt`) is the gold's and holds nothing (Psion and
Pariah attack without arms), and the round of a pull's hit is never held, because its step out rides it.

## The owl (basher/013, trigger 831, v4.7.793)

`[Curing]: VAULT 370833` stands right before "You easily vault onto the back of ..." in the log (OURS: 169 vaults, 164 echoes "no id is known").
Trigger 831 stamps the id (`ataxiaBasher_vaultIdSeen`); `ataxiaBasher_vaultedOnto` takes it for the mount the vault line names within 3 s,
learns it into `ataxiaBasher.mountIds` (a mount is no target) and says so once. The game's id wins over one learned earlier for that name. `ataxiaBasher_mountedSet` echoes the flip only the first
time in the tower (491 echoes in 2.2 hours); outside it speaks as before.
With no id and no curing line (a vault by hand before any listing), "no id is known" is said once a session for each mount name (`ataxiaTemp.vaultNoIdSaid`, session only; 132 echoes in 1.2 h before). `bash mounts` only reports and clears nothing; a listing read or a curing VAULT line makes the echo moot because the id is then known.

**A mount that was left behind (v4.7.820).** `ataxiaBasher_mountItems` reads the room's GMCP items by id and keeps `ataxiaTemp.mountSeen`; `ataxiaBasher_mountGone()` = seconds since a mount
of ours was last here (nil: it is here, or nothing was read yet). `ataxiaBasher_mountCall()` = the command that brings it: `rub urn` when we own the urn (`ataxia.settings.user.urn`, noted by trigger 737),
else `whistle mount <id>`. The one user is the Cavalry rule (`mnemosyne/024` `U.RULES`): gone 30 s, nobody here, 60% health or more, on the ground, in a recovery, before a step of the sweep, or in a clear room with the explorer off; not in a pull or a funnel.
After the call the walk waits up to 4 s for the server's VAULT, because on foot the mount does not follow. Two calls that do not put us in the saddle (`ataxiaTemp.mountCallOpen` still set after 5 s) stop it until we ride again.
A loss is stamped only for a mount that we saw, or when the game said that we are on foot: an unknown mount under us is no loss.
The registry got three fields for it: `uses` ("bal": the cost line and the check read balance), `queue` (which queue), `settle` (what the walk still waits for). Facts: `kb/mechanics/mnemosyne-boons.md`, "Cavalry".

## A kept round is asked again before it is sent (`ataxiaBasher_refreshHit`, basher/001, v4.7.847)

A round that is sent as a kept TEXT skips every gate of the rotation that built it. `ataxiaBasher_refreshHit(hit, sentAt)` returns the text without the pieces that
are on their cooldown or that our rage does not pay for, and what it left out; or nil and why, when no attack is left. It changes no state. It reads the same
stamps as the rotations (its third value: the stamps to set for the abilities whose fire line we do not read; `ataxiaBasher_hitRan` sets them when the hit is seen
inside, not at the send, because a lost entry goes again): `ataxiaTemp.bladeCooldown`, the pets' ready flags, `ataxiaBasher_brRows` (the owned rows of Runewarden, Psion, Depthswalker and Golden
Dragon, basher/002) and the shared slots' timers. A stamp of an ability whose fire line we read (`BR_FIRE_READ`), made by a send whose line never came, is no cooldown.
**Mana and breath are asked again too (v4.7.849)** while a corrupted priest can come: `noManaFor`, and for a Dragon `ataxiaBasher_dragonKept` (basher/002), which makes the blast again with the summons that it needs now, else GUT. A TRANSMUTE of an older moment never goes.
**The Avatar's piece is chosen again** (`lycPiece`, the order of `ataxiaBasher_lycanRound`): DEVOUR at `LYC_SLAY` % or less, else a ready FRENZY, else CLAW; under Haemophiliac a CLAW
never becomes FRENZY, because the count of the room next door is not that room's. **A Shikudo Monk's combo is built again** for the form and the kata of now (`ataxiaBasher_monkKept`,
basher/002, 2026-12-24): a combo of another form is refused; a round that only takes a form or a stance is never kept (`ataxiaBasher_monkNoHit`). **A new owned battlerage row goes into `ataxiaBasher_brRows` too.** **A knight's room attacks are priced again** (`ataxiaBasher_areaKept`, v4.7.860): TYRANNY and an Apostate's hands stand once in a room, so the spec's swing goes
in their place (an Apostate's `deadeyes`); ARC goes only when three are still in there and their blows leave us above the escape line for its 4.4 s, a denizen with no
record priced as the usual one of the ripple (`M._roomSum`), and not when the trips began for one big blow or for the measured rate of that room. Its one user is the hit-and-run entry
([mnemosyne/07](../mnemosyne/07-explorer.md), "The hit goes in without what is on its cooldown"). Tests: `src_new/tests/test_hit_and_run_2026_12_01.lua`.

## The Hunter's Avatar round (basher/001, v4.7.786)

`ataxiaBasher_lycanRound` while the Lupus avatar is on, for every class. The order is the maintainer's (2026-12-21): free attacks
(battlerage, FALCON RAKE, HYENA MAUL) > DEVOUR at a target of 15 % or less (`LYC_SLAY`; v4.7.794 had 10 %, by a count that read the health after the bite: as sure as BISECT, 1.8 s against 2.4 s, and it heals us) > the killing BISECT (16 % to 20 % with Stormcleaver, to 20 % without the Fangs; confirmed by the maintainer, 2026-12-21: "Bisect at 11 to 20 percent if we cannot devour, we want to kill them") > the Avatar > the class. In detail: DEVOUR only to finish (target
at 15 % or less: it heals us only when it slays, so it is no heal at another health; v4.7.789); FRENZY whenever it is off its 30 s (not under
Haemophiliac with two or more denizens here, `ataxiaBasher_areaHeld`); else CLAW, which speeds up all three (the maintainer, 2026-12-21). A denizen's
shield and, before FRENZY, the Runewarden's Stormcleaver execute (target at 16 % to 20 %) go to the class round. In front of each goes the class's own
battlerage with the Culling Blade, the Runewarden's or Infernal's free pet order when it is ready, the Runewarden's ground runes (uruz, dagaz with three afflictions, and sowulu with Hammer and Nail: its nails fire for CLAW and FRENZY too), and for the four knights the FURY keeper. A ground rune counts for the room when the game says that the sketch began (trigger mnemosyne/157), not when the round is built. The numbers:
`kb/mechanics/mnemosyne-boons.md`, "The Hunter's Avatar". Without the CLAW boon it returns nil and the class round runs. From v4.7.774 to
v4.7.780 the measured DPS of the last 20 uses chose between claw, devour and the class; it dropped CLAW on a small sample. Tests:
`src_new/tests/test_lupus_avatar_2026_12_19.lua`.

**The riders in front of the Avatar's attack, class by class (T16, 2026-12-21; the maintainer: "we should still be using everything in our kit to help us").** `lycRiders` sends what the class round sends in front of its swing, if it costs no balance and no equilibrium. Test: the ABADMIN record in `kb/raw/abadmin/` (SOURCE) where there is one, else the wiki table in `kb/classes/<class>.md` (WIKI). What takes balance or equilibrium would delay the Avatar's attack and stays out (the class round pays for it only because its own swing waits for it: "An equilibrium rider is not free").

| Class | Sent | Left out, and why |
|---|---|---|
| Runewarden | own battlerage with the Culling Blade, FURY, uruz, dagaz and sowulu (not under `noArms`, not while an escape holds), FALCON RAKE (v4.7.786) | hugalaz, bisect, slaughter: balance (the class round keeps them) |
| Infernal | battlerage, FURY, HYENA MAUL | deathaura (3.50 s eq, AB), quash (eq), gravehands/tyranny and arc (balance, they REPLACE the swing) |
| Paladin, Unnamable (knights) | battlerage, FURY | arc (balance); FURY itself is 2.00 s eq (WIKI), kept by the maintainer's order |
| Blademaster | battlerage, **SHIN PHOENIX** at 10 % health or less (25 % in the tower) with 80 shin (`shindo_phoenix_321`: no cost line is recorded, so free is UNVERIFIED; arms 0; one gate with the class round, `ataxiaBasher_bmPhoenixDue`) | shin augment (4 s to activate), divine thunder storm (4.00 s eq), infuse (woven into the slash) |
| Psion | own battlerage, **PSI FORESIGHT** with Prophet of Creation (new; `psionics_foresight_2726`: no cost line, "Pre checks: equilibrium", arms 0; its cooldown is the game's line) | enact wrath, psi transcend, emulation keepers, upheaval (eq). DOUBTFUL, left out: the free shatter or radiate at 100 transcendence (it "requires eq and balance", the user; whether it takes balance is not recorded) |
| Depthswalker | own battlerage, the **Terminus keepers** trusad, tsuura, mainaas when GMCP shows the defence down (new; `terminus_trusad_2431`, `_mainaas_2447`: word balance only, arms 0; the battlerage is told that the word balance is spent). `intone thi`, the full heal, goes from the dispatchers (`ataxiaBasher_dwThiNow`, v4.7.858) | chrono blur (eq). DOUBTFUL, left out: the boosted chrono distortion (no eq cost, but whether it needs eq up is not captured), aeonic cash-in (replaces the swing) |
| Golden Dragon | its **own** aeon/amnesia control battlerage (new: it got the shared assembler, which has none of it) | the other dragons: battlerage only; `summon <breath>` is off equilibrium but serves the BLAST, which the Avatar never sends |
| Jester | battlerage | badjoke (eq), priestess card (balance); DOUBTFUL, left out: SLIPPERY (a defence raise, cost in no kb page), `wield blackjack;wield shield` (hands) |
| Alchemist | battlerage | wrack (2.00 s balance), `wield shield` (hands) |
| Apostate | battlerage | deathaura (eq), gravehands (balance) |
| Bard | `wield right rapier;wield left shield` (2026-12-24: a song leaves the lyre in the hand of the shield; not under `noArms`), battlerage; Songstep's Hawkstep in the attack's place (one balance, then 25% less damage) | flourish, Harrying and Wavedance: balance, and what they do for a CLAW is not known |
| Magi | battlerage | every cast (eq); `elemental call` (no eq, WIKI) only serves the surge, which the Avatar never sends |
| Monk | battlerage; `transmute` goes from the dispatchers (`ataxiaBasher_monkTransmuteNow`, v4.7.858) | kai choke, enfeeble, numb (eq) |
| Priest | battlerage | angel power (2.75 s eq, WIKI) |
| Serpent | battlerage | lightwall (4.00 s eq), wield, purge and secrete (hands, venom) |
| Shaman | battlerage | the curses and jinxes (balance), `stand;wield shield` |
| Pariah | battlerage | `wield shield` (hands) |
| Sentinel, Occultist, Sylvan, the four elementals | battlerage | no other rider in their class round (WARP, rivestrike, thrust, the manifests are the attack) |

The three new riders take no arm and no `classRiderHeld` (no equilibrium goes), so `ataxiaBasher_armsFreeRound` sends them too. Tests: `src_new/tests/test_lupus_avatar_2026_12_19.lua` (Blademaster, Psion, Depthswalker, Golden Dragon).

FRENZY's 30 s start at its own line (trigger 824, `ataxiaBasher_frenzyUsed`) and end at "Your lycanthropic fury builds once more" (trigger
mnemosyne/156, `ataxiaBasher_frenzyReady`). Building the round stamps nothing, since the next prompt can replace it. After 6 s of building
with no line the game is refusing it (Mudlet restarted in its 30 s): the 30 s count from there and CLAW goes on. The game's refusal line
("You cannot summon your lycanthropic fury again so soon.", trigger mnemosyne/166, `ataxiaBasher_frenzyRefused`, v4.7.823) starts them at once: blackout
hides FRENZY's own line, and a refused FRENZY is not queued, so no attack ran when the balance came back.
