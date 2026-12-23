# Shaman

## Metadata
- **Type**: Base Class
- **Combat Style**: Affliction
- **Difficulty**: Hard
- **Lock Affliction**: Paralysis (already in lock - no special blocker needed)

## Skills
```
Vodun: Voodoo doll manipulation for afflictions
Curses: Direct curse afflictions and debuffs
Spiritlore: Spirit binding and shamanic powers
```

## Kill Routes

### Primary Kill: Truelock (lock / group / bleed modes)
```yaml
type: affliction
summary: Stack afflictions via curse/swiftcurse/jinx faster than target can cure, then finish

prerequisites:
  - Doll is fashioned automatically on the first non-group attack, and again until FASHION ran ("fashion doll of <target>", 028 buildAttack; `ataxiaRoundMark`, v4.7.810)
    — no separate BIND step; it takes eq, offense starts next press.

steps:
  1: "Doll auto-fashions (fashion doll of <target>)"
  2: "Stack truelock affs: asthma + anorexia + slickness + impatience + paralysis (TRUELOCK_AFFS, 028:171)"
  3: "computeStrategy → 'classlock' if class lock aff missing, else 'finish' (028:220-272)"
  4: "Finish: party callout 'pt TRUELOCK on <t> -- EXECUTE', then jinx sleep sleep (if prone/canJinx)"
  5: "  or 'curse <target> plague invoke soulscourge' (marak) / 'curse <target> plague' (028:680-694)"

required_afflictions:
  - asthma: "blocks smoking"
  - anorexia: "blocks eating"
  - slickness: "blocks applying"
  - paralysis: "blocks tree"
  - impatience: "blocks focus"

notes: "Shaman doesn't need extra lock aff - paralysis in lock is sufficient (paralysis is base lock)"
```

### Alternative Kill: Tzantza (tzantza mode, `shtz`)
```yaml
type: affliction
summary: Stack mental afflictions, then execute with the tzantza curse

steps:
  1: "tzantza_build: swiftcurse/jinx/curse mental affs until getTzantzaAffs() >= 6 (028:264-271)"
  2: "tzantza_execute: 'jinx amnesia tzantza <target>' (canJinx)"
  3: "  or 'swiftcurse <target> tzantza' (charge>1)"
  4: "  or 'curse <target> tzantza invoke soulscourge vodun bind' (marak) (028:942-955)"
```

### Alternative Kill: Bleed / Damage (bleed & damage modes)
```yaml
type: affliction+damage
summary: Haemophilia-first pressure with passive bleed (teraile) and aggressive bloodlet

steps:
  1: "bleed mode: haemophilia-first lock, teraile bleeds on each curse, bloodlet fires aggressively (028:842-904)"
  2: "damage mode: haemophilia → bloodlet → coagulation(bleed>=200)→slickness → pressure curse + soulscourge (028:909-937)"
```

## Kill routes (all) (wave B2, 2026-12-17)

R7 of `docs/plans/all-classes-adaptive.md`: every route that ends in a certain kill. The solo simulator
(`tools/sim/shaman/`, below) runs the REAL `028` for each mode. The status names what is built.

| Route | Kill condition | Pieces and who gives them | Counters | Source | Status |
|---|---|---|---|---|---|
| truelock, then the finish (`shlock`, `shbleed`) | asthma, anorexia, slickness, impatience and paralysis held, and the target's class blocker; then `jinx sleep sleep` or `curse <t> plague` (`028` FINISH) | curses: impatience, paralyse, asthma, anorexia (gated on asthma + slickness + impatience), the blocker by its curse word; **slickness ONLY by COAGULATION** (Aspar, on a bleeding target: bloodlet first); relapse returns paralysis | tree (relapse waits while it is up), curseward (breach first), focus, FITNESS and the class cures, clumsiness (curses miss: classlead #403, #460) | `kb/raw/abadmin/curses_*`, `spiritlore_aspar_1934.txt`; the seal: another Shaman in `kb/combat/fights/2026-10-11_mystor_shikudo-vs-shaman_loss_t54WWU6b.md:128` | **built**; wave B2 fixed the blocker and added the seal and slickness first (below): 0% to 12% (MODEL) |
| tzantza (`shtz`) | six tzantza afflictions held, then TZANTZA ("At six afflictions, death is instantaneous") | curses of the tzantza list (`getTzantzaAffs`) | each of the six cured | `kb/raw/abadmin/curses_tzantza_1375.txt` | **built**; the solo weave makes it kill: 0% to 46% (MODEL), the best solo route in the model |
| voyria (universal; also the plague finisher) | voyria held with the sip blocked | `curse <t> plague` (the class blocker of Apostate, Bard, Pariah, Priest) | SIP IMMUNITY; a passive class cure | `kb/afflictions/locks.md`, "Universal kill routes" | **built** as the finisher; as a route the engine offers it and never picks it (no sip blocker known) |
| darkshade (universal) | darkshade held about 60 s outdoors by day, 22 s with a lightwall (ANOTHER PLAYER, `kb/afflictions/locks.md`) | the key: **no Shaman ability gives darkshade** (`kb/classes/venom-gaps.md`); the ginseng buffer we curse: addiction, nausea (vomiting), haemophilia | ginseng or ferrum, indoors, night (live check 296) | `kb/afflictions/locks.md` | **not built**: no key; a handaxe (R4) is live check 297 |
| group truelock (`sr`) | the truelock, in a group | the engine's piece table `shamanOffense.groupSpec()`; slickness by COAGULATION when the target bleeds | as above, and the allies' tracking | `.claude/projects/group-lock/README.md` | **built**; wave B2 added slickness (below) |
| bleed / damage (`shdmg`) | the target's health to 0 by bleeding | haemophilia, bloodlet, teraile's bleed, soulscourge | clotting, haemophilia cured | no record or log of ours gives bleeding's damage | **not a route**: the kill is not measurable (the simulator does not count it) |
| soulrend fashions, then a doll kill | - | fashions by soulrend (manaleech strongest) | - | `spiritlore_maligus_1932.txt` | **not a route**: no vodun kill is built; fashions only feed the burst |
| hypersomnia sleep lock | sleep held with insomnia stripped | COAGULATE gives hypersomnia (classlead #414, coming) | insomnia, ash/stannum | `kb/raw/classleads/reports/414.txt` | **planned**: on #414's live day (below) |

**What the simulator says (MODEL, every number UNCHECKED).** `C:/Python314/python.exe -B tools/sim/shaman/shaman_sim.py --seeds 100 --sets 3`
(the default forks; 10 victims; the victim is the Apostate simulator's, reused unchanged; perfect tracking; a fight ends
at 120 s). **Only `SWIFTCURSE <target> <curse>` spends a swiftcurse charge and goes fast** (`swift_all_curses` 0, ANOTHER
PLAYER: Zax's log, `kb/CONFLICTS.md` Resolved, 2026-12-17); a plain CURSE is 2.20 s with or without a charge. Mean kill share:

| Mode | v4.7.724 (`--src` the old file) | this wave | per victim (this wave) |
|---|---|---|---|
| `lock`, `bleed` | 0% | **12%** (the seal) | Depthswalker 47, Alchemist 20, Apostate 18, Serpent 17, Monk 13, Psion 4; Runewarden, Blademaster, Magi, Jester 0 |
| `tzantza` (`shtz`) | 0% | **46%** (the weave) | Serpent 99, Depthswalker 99, Monk 95, Psion 88, Alchemist 77; Runewarden, Blademaster, Magi, Apostate, Jester 0 |
| `damage` | 0% | 0% | bleeding's damage is not modelled |
| `adaptive` (harness: each round the mode whose kill is closer) | - | 50% (not built) | Serpent 97, Depthswalker 97, Monk 90, Alchemist 90, Psion 86, Magi 26, Jester 11, Blademaster 6, Apostate 3, Runewarden 0 |

**What a solo Shaman can kill, in this model:** with `shtz`, about half of these victims (the curers of the mental
afflictions it stacks: Serpent, Depthswalker, Monk, Psion, Alchemist); nothing against Runewarden, Blademaster, Magi,
Apostate or Jester. The lock (`shlock`, `shbleed`) kills about one fight in eight, and only through the seal. Against
Runewarden nothing works: its offense keeps us paralysed (a curse is "Useable paralysed: No"). The model says the
route to build next is the **adaptive pick between the seal lock and tzantza** (50%, against tzantza's 46%: it gains
Magi, Jester and Blademaster); it is not built because it swings with its distance weights (live check 361 asks the
real speed of a swiftcursed curse first: at `--set bal_swift=0.8` every number rises).

**Before the review's re-run** (the record read alone: a plain CURSE with a charge left is fast) the same forks gave
`lock` 48%, `bleed` 42%, `tzantza` 46%, adaptive 52%: those lock figures are void.

## Wave B2 (2026-12-17): what changed and why

Each change was simulated first (the forks of `tools/sim/shaman/harness.lua`, PATCH) and is tested with its break-back
(`src_new/tests/test_shaman_wave_b2.lua`, 36 tests; each fix broken back: the wave's own, then ten more in its review). Each was re-decided at
`swift_all_curses` 0 (the review): kept only where it still helps.
- **The class blocker by its affliction** (fork `fixclass`; kept: a defect, independent of the model). `computeStrategy`
  asked `hasAff(getLockingAffliction())`, the curse WORD: `plague` (voyria), `stupid`, `reckless` and `paralyse` are never
  held, so against Apostate, Bard, Pariah, Priest, Alchemist, Depthswalker, Jester, Occultist and every target missing
  from the player database, a truelock never reached the finish. `shamanOffense.classBlocker()` returns the word (sent)
  and the affliction (tested); the no-database answer is paralysis (the function's own since v4.7.747). The GROUP_PRIORITY blocker entry too.
- **The seal** (the review's re-run, `shamanOffense.SEAL`, fork `noseal` takes it out). Another Shaman's seal in
  Mystor's loss (`kb/combat/fights/2026-10-11_mystor_shikudo-vs-shaman_loss_t54WWU6b.md:128`): with asthma and impatience
  up and coagulation ready, `curse <t> anorexia invoke coagulation slickness` gives both pieces the anorexia gate waits
  for. Without it the lock and bleed modes killed 0% at `swift_all_curses` 0; with it 12%.
- **Slickness first in the invoke slot** (fork `slick`, `shamanOffense.SLICK_FIRST`; kept: with the seal it gives 12%
  against 9% without, fork `lock+noslick`). Slickness comes only from COAGULATION, which needs the bleed bloodlet starts;
  once manaleech or confusion was up, soulrend (and the breach burst) took every invoke. While slickness is missing AND
  this round's coagulation would name slickness (asthma up in solo: `shamanOffense.slickPath`, the review's F9): coagulation
  (ready), then bloodlet, then soulrend; the burst waits.
- **The solo weave** (fork `weave`; kept: it is what makes `shtz` kill, 0% to 46%, because tzantza's build swiftcurses
  while charges last). No solo branch ever sent a bare `SWIFTCURSE`. Every solo strategy that builds now weaves at a
  charge of 1 or less with no jinx charged; never before a kill step: the finish, the class blocker (classlock) and the
  tzantza execute go first (the review's F2). The classlock jinx is `jinx <blocker> plague <t>`; for a voyria class (blocker word `plague`: Apostate, Pariah, Bard, Priest) the second slot is the first GROUP_PRIORITY affliction the target lacks, never `plague plague` (2026-12-18). Bounded on the game's line: the first weave that left starts an attempt
  (`ataxiaTemp.shamanWeaveAt`, with its target; a held key's re-sends do not move it); the weave or count line (the count
  above 1) ends it; with no such line `WEAVE_LAPSE` (8 s, MODEL) after the first send the round curses without it, said
  once; a new target ends the attempt, and `WEAVE_RETRY` (30 s, MODEL) later one new attempt may start. The group
  recharge has the same bound.
- **The swiftcurse count is the game's.** Only `SWIFTCURSE <target> <curse>` spends a charge and trigger 012 reads what is
  left after each one; the count-down this wave first put in shaman/001 is gone (the review's F3).
- **The coagulation refusal has ONE handler** (the review's F5): trigger `403_Failsafe_Haemophilia`. A refusal at a
  believed bleed of 140 or more erases the haemophilia we believed (no bleed builds without it) and sets the bleed to 0;
  under that the bleed belief falls to 99, under the gate. Either way the next round does not send the coagulation
  again. The empty `shaman/013` with the same pattern, which ran first and kept 403's erase from ever firing, is deleted.
  The line was never captured: live check 362.
- **Group slickness by COAGULATION** (the reviewer's finding). The engine's Shaman row lacked slickness, so a Shaman with
  only a Psion or Monk beside it read "unreachable: slickness" even with aspar bound and a bleeding target.
  `shamanOffense.groupSpec()` adds slickness as an invoke piece when aspar is bound and the target bleeds (its `needs` is
  `coagulationReady`); it rides on the round's curse (`curse <t> <x> invoke coagulation slickness`, PRIORITY 1), and the
  round's run line charges it (since 2026-12-17 the engine's charge waits for the game's "Running queued ..." line:
  `.claude/projects/group-lock/README.md`, the Shaman paragraph). With no aspar, or no bleeding, `spec.cannot` says why, so the engine's row (which now lists
  slickness for an ALLY Shaman) does not count it as ours. The group round still never bloodlets (the maintainer's rule
  of 2026-11-29). The group simulator's Shaman seat has no bleeding, so it carries the same `cannot`: every Shaman cell
  of the group simulation is unchanged, and so is every cell with a Shaman ally (Magi, Bard, Apostate, Serpent, Pariah
  with `aff2` and `aff3`).

Live checks: `docs/live-checks.md` rows 360-369. The simulator is in CI (`tools/test_shaman_sim.py`, row `shamansim-test`)
and its parameters are registered and stamped in `tools/sim/sources.json` (`shaman_sim.*`).

## Coming classleads (wave B2 plans, 2026-12-17)

The verdicts and their go-live tracking: `kb/classleads/round-2026-12.md`, `go-live.md`. Nothing here is built before its
live day, except the pattern of #451 (it would break that day).
- **#414 (COAGULATE gives hypersomnia, coming).** On the live day: capture `AB ASPAR` and the coagulation line naming
  hypersomnia (live check 367). Then add hypersomnia to `COAGULATION_PRIORITY` (`028`, SECTION 6) for the sleep route only,
  and let the finish's `jinx sleep sleep` wait for it when insomnia is stripped. The trigger `423_Hypersomnia` already
  confirms it (confirmAffV2). Slickness stays the group coagulation's piece. (The plan text in the go-live tracker cites
  old line numbers of `028`: `coagulationReady` and `coagWhy` moved in wave B2; the tracker is generated from
  `findings.json`.)
- **#451 (VODUN STATUS shows the bleed, coming, form tbd).** DONE ahead of the day: the pattern of `ataxia/008` ends after
  the mana (no full stop, no `$`), so the longer line still matches (test: four forms). On the live day: capture the line
  (live check 363) and feed its bleed to `tAffs.bleed`. Until then the text after the mana is shown after our readout
  (`deleteLine` takes the whole line; the review's F6).
- **#481 (Teraile: two lines, coming).** On the live day: capture both (live check 368); a unique "bleed raised" line can
  replace the +40 guess of shaman/001, a unique "haemophilia given" line can confirm haemophilia.
- **#479 (Aelkesh projection line, coming)** and **#493 (fashioning wields the doll, coming)**: no code (the verdicts'
  greps). **#447 (Kosuira attune: immune to frozen ground, coming)**: no code reads frozen ground.
- **#403 (an affliction that stops clumsy misses, approved in principle)** and **#460 (Vodun Intuition, waiting)**: watch;
  if finalised, a clumsiness branch in the rotation (the clanmate's row 3 above).
- **#439 (Soulrend), #441 (fashion), #449 (Truefashion): waiting**; **#210, #440, #448, #450: rejected**. Nothing to build.

## Offensive Abilities
```yaml
# Vodun
fashion:
  skill: Vodun
  balance: eq
  effect: "Create a vodun doll for target (auto on first non-group attack, no separate BIND step)"
  syntax: "fashion doll of <target>"
  notes: "Fires automatically once per new target; takes eq, offense begins next press (028:663-666)"

# Curses — three delivery methods with distinct speeds and gating
curse:
  skill: Curses
  balance: eq (~2.2s)
  effect: "Apply one curse + optional invoke bonus action; charges jinx for next balance"
  syntax: "curse <target> <curse> [invoke <ability>]"
  notes: "PRIMARY delivery. Only a regular curse charges jinx (swiftcurse does not). In group mode it goes first only with a priority invoke (see Group strategy order)"

swiftcurse:
  skill: Curses
  balance: "a swiftcursed curse ~0.8s (channel unconfirmed); the bare SWIFTCURSE charge is 2.50s of EQUILIBRIUM (wiki; ours x0.85 with the Aldar Diadem)"
  effect: "Fast single curse — filler between cooldowns. Charges: ten (wiki) + 2/4/6 from a skull pendant (swiftcurse artefact; ours sapphire, +6 = 16). Trigger 012's line gives the game's count; 011 and genrunning/004 fall back to 10 + the pendant (v4.7.494). Only `SWIFTCURSE <target> <curse>` spends a charge, and 012 reads the game's count after each one (Zax's log mtfwoA4F:188-308; a plain curse leaves it)"
  syntax: "swiftcurse <target> <curse>  (bare 'swiftcurse' recharges)"
  notes: "Gated by curseCharge > 1; does NOT charge jinx (028:740-755) -- except under the Mnemosyne boon Thrice Cursed (v4.7.386)"

jinx:
  skill: Curses
  balance: "BALANCE, 2.30s (wiki: '2.30 seconds of balance'; the Aldar Diadem does not change it)"
  effect: "Deliver TWO curses in one balance (on different cure paths)"
  syntax: "jinx <curse1> <curse2> <target>"
  notes: "Gated by ataxiaTemp.canJinx (set by trigger jinx/001_Can_Jinx, cleared on the cast line by jinx/002_Can't_Jinx), charged only by a prior regular curse"

# Curseward counter
breach:
  skill: Curses
  balance: eq
  effect: "Strip target's curseward — always top priority when present"
  syntax: "curse <target> breach"
  notes: "Fires before any other strategy when target has curseward (028:672-675). Also the fast carrier for soulrend: see Fashion burst"
```
BASE 1.00 s (kb/classes/shaman.md); ours is BASE x ataxia_eqFactor (about 0.85 s, kb/mechanics/balance-and-queueing.md "Our speed factors"); Zax printed Bal Spent 0.9 s (ANOTHER PLAYER).

## Fashion burst (breach + soulrend)
`curse <t> breach invoke soulrend` (maligus bound). Breach is the fast curse (1.00 s BASE, about 0.85 s ours), charges jinx, and the rend adds doll fashions. Sources, all ANOTHER PLAYER and unconfirmed by our logs: the tip `kb/raw/players/shaman-breach-soulrend-2026-11-14.txt` and Zax's log `kb/combat/fights/2026-11-14_zax_shaman-vs-nikolais_breach-soulrend_mtfwoA4F.md`.
- **Window:** target has manaleech + asthma (asthma stops smoking, so manaleech stays). Paralysis is a bonus (blocks tree), not required: it was not up at any of Zax's five rends. The tip says two rends fit between their eats, about 10 fashions each (the maintainer: manaleech gives 10, two between eats = 20).
- **Fashions per rend** in the log: 13 at target mana 60-61% and 59%, 10 at 73-75%. Lower target mana gives more.
- **Manual tactic (not coded):** watch their mana near 86% (about 1% above their mana-sip threshold) and slam breach soulrends. The target's mana comes only from VODUN STATUS.
- **Code:** `shamanOffense.canBreachRend()` (028:857) gates it: maligus bound, a doll on this target (`holdsDollOfTarget`, 028:853: never in group mode), manaleech + asthma. Called at the group strategy's step 1 when the priority invoke is soulrend (028:1068; reached only when the mode is not group), and before the normal curse + invoke at the lock slot (028:1185) and the bleed slot (028:1266). Curseward (plain `curse <t> breach`) and a charged jinx still come first. Test: `src_new/tests/test_shaman_breach_rend.lua`.
- **Not confirmed live:** the server accepting it for us, our balance, our fashion counts. Record them from the 007_Soulrend echo.

## Modes
Offense is mode-driven; `setMode` selects, `computeStrategy` derives the strategy each balance (028:1118-1128, 220-272).

| Mode | Alias | Purpose |
|------|-------|---------|
| group | `shgroup` | Reactive gap-filling for group truelock (swiftcurse-first, except a ready priority invoke: see Group strategy order) |
| lock | `shlock` | Solo lock progression with invoke support (curse→jinx→swift cycle) |
| bleed | `shbleed` | Haemophilia-first lock, teraile passive bleed + aggressive bloodlet |
| damage | `shdmg` | Pure haemophilia/bleed damage pressure |
| tzantza | `shtz` | Mental-aff stack → tzantza execute |

Utility aliases: `shstatus` (status), `shreset` (reset to group), `shspirits` (spirit-binding guide) (028:1211-1268).

### Group strategy order (the maintainer's rule, 2026-11-29)
`buildAttack`, `strategy == "group"` (028:1048). Before this, swiftcurse (charge > 1) and the bare recharge (charge <= 1) took every round with a numeric `curseCharge`, so group mode sent no invoke and never charged jinx.
1. **Regular curse + priority invoke** (028:1063) when `selectPriorityInvoke` (028:942) returns one: soulrend only with a doll of this target (`holdsDollOfTarget`; never in group mode, which fashions no doll), else coagulation when `coagulationReady` (028:870). In group mode its affliction is slickness while slickness is missing (wave B2, `selectCoagulationAff`): the engine counts it as our slickness piece. Bloodlet never counts. A ready coagulation is not hidden by a doll-less soulrend (`selectInvoke` still puts soulrend first for the other strategies). The curse charges jinx.
2. **Jinx** when charged and a partner curse exists (028:1078). Above swiftcurse, so the charge step 1 built is spent at once; a charge left over from lock mode is also spent first now (before, swiftcurse went first).
3. **Swiftcurse** while `curseCharge > 1` (028:1086).
4. **Bare swiftcurse** recharge at `curseCharge <= 1` (028:1094), bounded since wave B2 (`weaveAllowed`: two weaves sent with no charge line stop it). In the basher (basher/002) the recharge goes again until our equilibrium falls (`pieceDue`, v4.7.809); before, the next round deleted it.
5. **Regular curse + `selectInvoke`** only when `curseCharge` is nil (028:1101), as before.

No repeat: the jinx's cast line clears its charge, and step 1 returns only when coagulation's cooldown flag (`ataxiaTemp.coagulate`, triggers shaman/006 and 007) clears. Tests: `src_new/tests/test_shaman_group_invoke.lua`; records in `src_new/tests/test_decision_log_stage4b_apo_sham_dw.lua`. Not seen live.

## Invoke Abilities (bonus action on a curse)
Selected by `selectInvoke` priority (028:883); the group strategy uses `selectPriorityInvoke` (028:942) instead (see Group strategy order). Each requires a bound combat spirit.
```yaml
bloodlet:    { spirit: teraile, effect: "haemophilia + start bleeding",  syntax: "invoke bloodlet <target>" }
coagulation: { spirit: aspar,   effect: "convert bleed into an affliction (the game accepted it at bleed 120, Mystor's log 2026-10-11; our offense gates on 200)", syntax: "invoke coagulation <aff>" }
relapse:     { spirit: syvis,   effect: "force aff to relapse after cure (paralysis is #1 target; skipped vs tree)", syntax: "invoke relapse <aff>" }
soulscourge: { spirit: marak,   effect: "mana damage", syntax: "invoke soulscourge" }
soulrend:    { spirit: maligus, effect: "adds doll FASHIONS (not mana damage; ABADMIN #1932, kb/raw/abadmin/spiritlore_maligus_1932.txt; our trigger 007_Soulrend counts them). Modifiers manaleech > confusion > shyness > paranoia > dementia; a masked modifier is 33% weaker except manaleech; the rend happens before the curse aff lands. Gated here on manaleech/confusion/shyness/paranoia/dementia. NO cooldown flag: the ABADMIN 'Cooldown: 2.00 seconds of balance' is its balance cost, so canSoulrend is true every round its gate is met. Works through the doll link (our 007_Soulrend line: 'Focusing upon the link between your doll and ...'). UNCONFIRMED: whether the game accepts a curse + soulrend when we hold no doll of the target (group mode fashions none)", syntax: "invoke soulrend" }
```

## Spiritlore — Required Combat Spirit Profile
```yaml
# Spirits are NOT commanded to attack; they enable the invoke bonus actions above.
# Managed via 'sp create combat binds ...' / 'sp combat'; queried with shaman.spiritisbound().
# On startup the offense warns if any required binding is missing (028:1076-1091).
required_bindings: [marak, teraile, aspar, syvis, maligus]
create: "sp create combat binds marak teraile aspar syvis maligus attunes marak teraile maligus tether anthius"
load:   "sp combat"
guide:  "shspirits"   # prints the profile + current bound/missing state (028:1240-1268)
```

### The stored second set: SLACKEN and ENKINDLE (record 3281, classlead #134, live)
Source: `kb/raw/abadmin/spiritlore_enkindle_3281.txt`. For a Shaman who hunts and is attacked.
- **Store:** `SPIRIT SLACKEN <spirit>` in communion makes a bond dormant; it keeps its attunement. Five slackened bonds fit beside five active ones, never of the same spirit.
- **Swap:** `SPIRIT ENKINDLE` (BASE 3.60 s of equilibrium, 500 mana, 200 willpower; needs balance, equilibrium and standing) cuts all active bonds and makes the slackened ones active.
- **The two limits:** after **five minutes ALL bonds break**, and there is **no communion for five more minutes**. Win or leave inside the five minutes: an attacker who lives longer meets a Shaman without spirits.
- **Ours (`shaman_system/003`), only when typed:** load the combat set (`sp combat`: bound and attuned), then `sp slacken combat <hunting profile>` (a profile name can hold `_`): one communion that slackens the combat set and binds the hunting set. The two profiles must share no spirit. `sp enkindle` swaps, and reads `spirit bindings` 8 s later. When a player attacks us and a set is stored, one box names `sp enkindle`.
- **Held:** `sp enkindle` without a set stored this session, and a second one: both would only cut the active bonds. `spirit enkindle` itself always goes out.
- **Open (nobody in our logs used it):** the rows of SLACKEN and ENKINDLE, what SLACKEN costs, and how SPIRIT BINDINGS lists a slackened bond. If it lists one like an active bond, our tables count it as bound.

## Passive Cures
```yaml
# Shaman has no notable passive cures
# They rely on standard curing
```

## Limb Strategy
```yaml
enabled: false
notes: "Shaman offense is pure affliction/lock/bleed — no limb-damage logic exists in the code (028)."
```

## Bashing (PvE)
```yaml
# ataxiaBasher_shamanBashing (002_Class_Bashing.lua:4193-4258)
bash_type: swiftcurse   # default; set via `sp bash <jinx|swiftcurse|arius>` (shaman.spiritlore.bashType)
curse_used: bleed
rotation:
  - "hp < 60%: 'stand;wield shield;invoke regeneration' (self-heal)"
  - "swiftcurse + Thrice Cursed boon (v4.7.386) with a jinx charge banked: 'stand;wield shield;jinx bleed bleed <target>'"
  - "swiftcurse (charge>1): 'swiftcurse <target> bleed'; else recharge with bare 'swiftcurse'"
  - "arius bashType (arius bound): 'invoke roar <target>'"
  - "else canJinx: 'jinx bleed bleed <target>'; else 'curse <target> bleed'"
thrice_cursed: |
  Mnemosyne boon (mnemThriceCursed, v4.7.386): "Your swiftcurses now build jinx charges, and your jinxes
  deal one extra bleed curse when used." User: "swiftcurse target, get jinx charge, then jinx target to
  use jinx charge and then swiftcurse". ataxiaBasher_shamanThriceJinx spends the charge jinx/001 latches
  (canJinx) on the next round; jinx/002 spends it. A charge still unspent THRICE_JINX_STALE (6s) after the
  FIRST send is dropped, so a jinx refused with an uncaptured line cannot stop the swiftcurse rotation.
  v4.7.387: jinx/001 is start-of-line (the live line may have no full stop), and in the tower, as a
  Shaman on the swiftcurse bashtype, the charge line itself re-latches mnemThriceCursed -- only the
  boon lets a swiftcurse build a charge.
highlight: |
  v4.7.388: highlighting/071 paints our swiftcurse ("You point an imperious finger at ...") and jinx
  ("Summoning your malign power, you direct a twin assault of the curses ...") bold chartreuse. A
  wrapped first row (no closing full stop) paints the next row too, via tempLineTrigger -- the jinx
  ends with the denizen's name, so its tail has nothing fixed to anchor a pattern on.
battlerage:
  - "invoke korkma <3rd target>: crowd-control on 3+ mobs (001_Bashing_Functions.lua:2079-2081)"
```

## Fighting Against This Class
```yaml
priority_cures:
  - asthma: "Restore smoking ability"
  - slickness: "Restore salve application"
  - anorexia: "Restore eating ability"
  - paralysis: "Restore tree usage"
  - impatience: "Restore focus ability"

dangerous_abilities:
  - vodun_doll: "Remote affliction application"
  - swiftcurse: "Fast 0.8s curse stacking (gated by curse charges)"
  - jinx: "Two afflictions in one balance"
  - relapse: "Forces a cured aff (usually paralysis) to return"
  - bloodlet_bleed: "Haemophilia + accumulating bleed (teraile), coagulated into affs"

avoid:
  - "Letting them get your hair/blood for doll"
  - "Letting curse stacks accumulate"
  - "Ignoring spirits"

recommended_strategy: |
  Destroy or steal their vodun doll if possible.
  Don't give them hair/blood for binding.
  Prioritize curing lock afflictions.
  Track their curse applications.
  Kill bound spirits if they're doing significant damage.
  Keep rebounding up to slow curse application.
```

**The tree against a Shaman (2026-12-17).** A logged death (`kb/combat/fights/2026-12-17_sprucebruce_vs-shaman-amranu.md`): the tree
went on a relapse-armed weariness, and the lock formed inside its 14 s. A top player's advice (hold the tree for the four lock pieces) was
modelled and not adopted: the victim dies more with the hold, because paralysis shuts a held tree (that page, section 5;
`.claude/projects/curing/README.md`, "The tree tattoo: when we touch it"). The RELAPSE line and its return line: that page, section 3;
the decision log records both since 2026-12-18 (triggers 822 and 823), and no cure changes.

## Implementation Notes
```
Triggers to watch for:
- "fashions a small doll" - they created a doll (auto-fashioned; no separate bind step)
- Curse / swiftcurse / jinx affliction messages
- Bleed accumulation (haemophilia + teraile passive bleed)

GMCP considerations:
- Track gmcp.Char.Afflictions for current affs
- No direct GMCP for doll status
- Track curse applications via messages

Edge cases:
- Doll must be fashioned and bound to work
- Hair/blood can be obtained various ways
- Some curses have cooldowns
- Spirits have limited duration
- Doll can be destroyed or stolen
- Binding persists until doll destroyed
```

## A clanmate's view: momentum vs slowfashion (2026-12-16)

Source: a clanmate's advice in the clan channel, pasted by the maintainer 2026-12-16 (private chat, kept in `.chat/`, not in git). Every row is a PLAYER claim until its grade says SOURCE. Grades follow `kb/README.md` rule 2. SINGLE means UNVERIFIED; nothing here is a fact until an original is found. Looked in: `kb/raw/abadmin` (curses_*, spiritlore_*, vodun_*), `kb/raw/help` (8.1.19, 9.10, 9.41, 9.42, 9.53), `kb/classes/shaman.md`, `kb/afflictions/`, `kb/mechanics/`, `tools/kb_classleads.py find|show|sql`. Classlead database: newest capture 2026-12-02, so a lead filed after that is not seen.

| # | Claim (paraphrased, PLAYER) | Grade | Evidence | What it means for our code |
|---|---|---|---|---|
| 1 | Paralysis at average affliction speed makes the Shaman's rate collapse; a swiftcurse falls to about 1.5 s for one affliction | SINGLE for the 1.5 s and the rate. SOURCE for one part: curse, swiftcurse, coagulation and fashion are all "Useable paralysed: No" | `kb/raw/abadmin/curses_swiftcurse_1364.txt` (2.50 s EQUILIBRIUM, 300 mana, not usable paralysed), `curses_clumsy_1343.txt` (2.20 s balance), `spiritlore_aspar_1934.txt`. "Affliction speed" and the 1.5 s: none found in `kb/mechanics/`, `kb/raw/abadmin/curses_*`. Our own figure is "~0.8 s, channel unconfirmed" (this file, swiftcurse) | A paralysed Shaman cannot curse at all (the ABADMIN line). `028_Shaman_Offense.lua` guards only aeon (1490), balance (1494), locked (1396); no guard of our own paralysis seen (UNVERIFIED, see finding below) |
| 2 | Tracking our balance, their balance, their eat and their tree helps a Shaman more than other classes | SINGLE (opinion) | none found in `kb/mechanics/`, `kb/classleads/` | We already read the target's tree balance (`028:374`, `1121`, `1138`); eat tracking not checked |
| 3 | Clumsiness blows a Shaman out (curses miss) | SINGLE for Shaman. Related, MEASURED on Apostates: a clumsy DEADEYES loses the first curse, 25 of 25 | `kb/mechanics/foundations.md:210`; the game record of clumsiness says only "hard to physically hit" (`kb/afflictions/database.md`). `curses_clumsy_1343.txt` has no miss text. No Shaman miss measured in `kb/combat/fights/` (scope: grep "clums") | Our lock lists put clumsiness at 138/159 and treat it as a kelp stack piece; nothing in 028 reads our own clumsiness. We do not know our miss rate |
| 4 | Slowfashion and momentum curses need different spirits; one cannot hold both | CORROBORATED for the split (classlead #113, a player: curses are "fast and momentum heavy", vodun "slow and methodical"; independence from the clanmate not known). SOURCE for the limit: five bound, two attuned (three at mastery) | `kb/raw/abadmin/spiritlore_commune_1921.txt` ("bind up to five spirits at once", "attune ... two", "three" at mastery); `kb/raw/abadmin/vodun_slow_1724.txt` (Fashions: required 20, used 10; 4.00 s balance); which spirits slowfashion needs: none found in `vodun_*` (only `vodun_leech`, `vodun_travel` name spirits) | Our required set is five (marak teraile aspar syvis maligus), the whole cap (this file, Required Combat Spirit Profile; 028:324, 873). So no free bond for a vodun set; the clanmate's point holds by count |
| 5 | With Enkindle, slowfashion first and curses as finisher; burst curses if the target is off guard | SINGLE on the order. SOURCE on Enkindle itself | `kb/raw/abadmin/spiritlore_enkindle_3281.txt`: swap of slackened and active bonds; all bonds break after five minutes, no communion for five more (section above in this file) | `shaman_system/003` handles the swap only when typed; nothing builds a slowfashion-then-curse plan. 028 fashions a doll only on the first attack (`028:960-967`) |
| 6 | The new sleep lock may need hypersomnia from coagulation, without slickness from coagulation | SINGLE (a future change). Today: SOURCE that coagulation lists impatience, paralysis, asthma, slickness, anorexia, weariness, lethargy, clumsiness, and no hypersomnia | `kb/raw/abadmin/spiritlore_aspar_1934.txt`; "coagulate" and "hypersomnia" in `kb/raw/announcements/`, `tools/kb_classleads.py find` (hypersomnia, coagulate, enkindle, slowfashion): no Shaman lead. Hypersomnia is `curses_sleep_1369` (a sleep curse), not a curse list item | Coagulation is chosen for slickness (`028:44`, `1304-1313`, gate `coagulationReady` `870-875`). If hypersomnia comes, that table needs a new row; not now |
| 7 | A target may cure haemophilia at 80 bleeding | SINGLE | none found in `kb/mechanics/`, `kb/curing/`, `kb/afflictions/`. The game accepted coagulation at 120 bleeding (`kb/CONFLICTS.md` row of 2026-10-11) | Our gate is 200 (`028:874`), above 80, so it would not fire earlier at an 80 line either way. Unmeasured: how often the target cures first |
| 8 | Hypersomnia is useful only against a Shaman or a Psion | SINGLE (opinion) | Hypersomnia is an ash/stannum cure (`kb/afflictions/database.md:115`, `catalog.md:47`). No Shaman-only note found | none; we do not give hypersomnia |
| 9 | Selarnia only through imbibe; confusion only through vodun as a solo affliction | CORROBORATED (by absence) and SOURCE for the imbibe and confusion rows | `vodun_imbibe_1731.txt` (any venom, 10 fashions required, 1 used), `venom_selarnia_1304.txt` (selarnia is a Venom skill bite), `vodun_confusion_1707.txt` (VODUN CONFUSION, 5 fashions required). No `curses_selarnia*` or `curses_confusion*` in `kb/raw/abadmin` (scope: file names of the 42 `curses_*` records). Confusion also appears as a Soulrend modifier (`spiritlore_maligus_1932.txt`), not as a curse | Our curse tables hold no selarnia curse. They held a confusion curse row until 2026-12-18 (`curse <t> confusion` went out once every piece above it was held, and against a Psion as its class blocker): removed. Confusion in our code is now only a belief: a Soulrend modifier and a tzantza affliction |
| 10 | Read the classleads, see which classes change least, before committing | SINGLE (advice). Counts are SOURCE | `tools/kb_classleads.py sql` (2026-12-16, database built 2026-12-15, newest capture 2026-12-02). Shaman: 4 reports (#113, #134, #210, #312), 0 approved, 0 submitted; #134 finalised (Enkindle, built), #210 rejected, #113 and #312 archived. The "two leads" the clanmate wrote are not in the database | none; the per-class counts age in a day and are not kept here |
| 11 | Without help against clumsiness, slowfashion is the best Shaman choice | SINGLE (a conclusion from rows 3 and 4) | none found; rests on unproven row 3 | Not actionable: our rate of clumsy misses is unmeasured. Measure it before changing a mode |

Finding for code (not changed): no row here contradicts the offense as a SOURCE. One gap: "Useable paralysed: No" for curse and swiftcurse (row 1) is a SOURCE, and `028` has no visible guard on our own paralysis before it sends a curse (PLAUSIBLE; check whether the lock check at `028:1396` already covers paralysis).

## One queue entry per round (2026-12-17)

Every Shaman round goes through the round alias since the group lock engine's review (`ataxia/003_Queueing_Related.lua`,
`ROUND_DEFAULT_ALIAS` and `ROUND_CLASSES` hold `shaman`). Before, a jinx round was `queue addclear free stand;<prefix>jinx a b
<target>`: Mudlet splits on `;`, so only the stand was queued and the jinx went raw (`.claude/AGENTS.md`, "chain is NOT one
queue entry"). The alias was chosen over one queue entry per command because it keeps the round atomic (a new press
replaces the whole round) and Bard, Magi and Monk already use it. `aconfig rounds raw` keeps the old line. The group round
(`sr`) picks its curses with the group lock engine: `.claude/projects/group-lock/README.md`. Test:
`src_new/tests/test_group_lock_engine.lua`, "a jinx round is ONE queue entry". When the engine says "damage" (its
UNREACHABLE_DAMAGE, 2026-12-17: allies known and nobody gives slickness), `GROUP_PRIORITY` decides the curses; a
slickness giver (a Serpent's class, slickness seen landing, or since wave B2 our own COAGULATION with aspar bound on a
bleeding target: "Kill routes (all)" above) brings the engine back. Test: the same file, "a Blademaster ally only", and
`src_new/tests/test_shaman_wave_b2.lua`.

## Pair across herbs (2026-12-18)

The rule and the census: `kb/mechanics/foundations.md`, "Pair across herbs". The jinx partner used to be chosen on the SAME cure
path on purpose (asthma + clumsy, impatience + stupid). `shamanOffense.pairPartner` (`028`) now asks `ataxia_pairRound` after
each of the three selectors (lock, bleed, `GROUP_PRIORITY`): the old partner stays while the rule allows it, else another
missing entry of the same list, past the same gates (anorexia, manaleech, the pending relapse, the resting pieces). Paralysis is
offered while `ataxia_pairOpts` says it is not held (V3 under 0.70): the rule refuses the same-herb partner below that bar, and
`hasAff`'s 0.30 had read paralysis at 0.5 as held and never offered it (the review of 2026-12-18). A pending relapse of it (since v4.7.810 one that
the game confirmed: `relapseComing`) is the
lock and bleed selectors' own gate; `pairPartner` does not read `state.relapseTarget`, which outlives those modes. The
decision log names the change. `shamanOffense.PAIR_HERBS = false` gives the old partner. The group engine's own jinx pairs (`sr`)
had no refused pair on any board.

**Where the rule is NOT asked.** `selectGroupCurses(true)` skips it, with no row in the log: the damage round (`shdamage`) uses only
the PRIMARY curse (`028`, strategy `damage`), and the tzantza build (`028`, `tzantza_build`) counts six afflictions of its own list
(`getTzantzaAffs`, `ataxia/001`): the rule's partner (`paralyse` for stupid) serves neither. The tzantza build sends `jinx impatience
stupid`, as before. The group fallback (`sr` when the engine says "damage") does ask it.

**No curse of confusion (2026-12-18).** `curses_*` in `kb/raw/abadmin` hold 42 records and none is confusion: it is VODUN CONFUSION
(`vodun_confusion_1707.txt`: no target, 5 fashions, a solo affliction). The three priority tables once held a `confusion` curse row, and
`GROUP_SPEC.pieces` one: once every piece above it was held the selectors sent `curse <t> confusion`, and the pair rule could send
`jinx asthma confusion`. A Psion target's class blocker is confusion too (`getLockingAffliction`, `_groups.yaml`), so the classlock
strategy sent `curse`, `swiftcurse` and `jinx confusion plague` against a Psion. All gone: no row, no piece, and
`shamanOffense.classBlocker()` answers nil for confusion (the round finishes with its jinx sleep or plague instead). Confusion stays
only as a belief: the soulrend gate (`SOULREND_GATE_AFFS`) and the tzantza count. The simulator's Psion victim lost 23% of its kills
to this (lock, goldenseal first), kills that came from an action the game does not have.

| Board | Old jinx | Now |
|---|---|---|
| nothing held, paralysis on its way back by RELAPSE (`shlock`, `shbleed`) | `impatience stupid` | `impatience asthma` |
| the same with impatience held | `asthma clumsy` | `asthma stupid` |
| nothing held, paralysis in doubt (V3 0.30 to 0.70), `shlock` `shbleed` | `impatience stupid` | `impatience paralyse` |
| nothing held, the group fallback (`GROUP_PRIORITY`) | `impatience stupid` | `impatience paralyse` (`impatience asthma` while the engine rests paralysis) |
| paralysis held (0.70 or more), impatience missing | `impatience stupid` | the same: the stack around the lock piece |
| paralysis and impatience held | `asthma clumsy` | the same: the stack around asthma |
| `shdamage`, the tzantza build | the primary only; `impatience stupid` | not asked: unchanged |

**The simulation** (MODEL, UNCHECKED; `tools/sim/shaman/shaman_sim.py --fork lock --fork bleed --fork group --phi-uniform --order
<order> --pair 0|1`, 100 seeds x 3 sets, ten victims), mean kill share in 120 s, before the branch -> the branch's first
commit -> after the review of 2026-12-18. Every column has the Psion fix (`classBlocker`) so the three are alike; one decimal from a copy of
the script's own loop (the script prints a whole number):

| His cure order | lock | bleed | group, alone |
|---|---|---|---|
| ours; ginseng first | 15.5 -> 19.6 -> 19.5 | 15.5 -> 19.5 -> 19.4 | 1.8 -> 2.5 -> 2.4 |
| goldenseal first | 13.8 -> 15.6 -> 15.6 | 13.2 -> 14.5 -> 14.5 | 4.5 -> 6.0 -> 6.1 |
| kelp first | 38.5 -> 39.7 -> 39.4 | 38.2 -> 39.1 -> 38.8 | 3.2 -> 3.9 -> 3.9 |
| bloodroot last | 12.2 -> 12.6 -> 12.6 | 11.3 -> 11.7 -> 11.7 | 5.7 -> 6.2 -> 6.2 |

The offer of paralysis below 0.70 changes NO cell: the same four orders with it removed give the same numbers to the decimal, because
the simulator tracks perfectly (a probability is 0 or 1) and never meets paralysis at 0.5; board tests carry it. The 0.1 to 0.3 the
second step loses against the first commit in two orders is the removed `confusion` rows (the first commit's file with only those rows
removed loses the same 0.1 to 0.2). Without the Psion fix the first commit reads 19.8, 17.1, 41.7 and 13.4 (lock, the four orders) and
the Psion victim 23% -> 8% (goldenseal first): kills by a curse that does not exist.

Not every victim gains: against a kelp-first eater the worst single victim lost 5 points (lock) and 6 (bleed). A curse of
paralysis with COAGULATION's slickness (both bloodroot) is NOT under the rule: it gained nothing, and the group round's Magi kill
fell from 18% to 0%. Tests: `src_new/tests/test_pair_herbs_classes.lua`. Live check 655.

## Dossier

The index `kb/classes/dossiers.json` reads this section (`tools/kb_dossiers.py`). Each bullet: text, then its source (Known/Believed/Unknown add `conf:` and, for Believed/Unknown, `ask:`). Written 2026-12-17 from one ANOTHER PLAYER log, seen from a Serpent's seat: Sohl, whom the maintainer labelled an Occultist but whose lines are a Shaman's (CONFLICT, see the fight page).

### Strengths
- Curses and jinxes (83 and 60 rows) put paralysis on a Serpent 106 times, bleeding 116 times, with impatience, stupidity and addiction behind it (source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-shaman_win_9e-EGgiY.md)
- Six exits (a drum-and-nimbus line four times, a walk, the wings) cleared the board: 4 to 12 afflictions up each time, 32 to 137 rows away (source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-shaman_win_9e-EGgiY.md)
- He touched the tree at nearly every availability: 23 touches against 20 'can now use tree' rows (source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-shaman_win_9e-EGgiY.md)

### Weaknesses
- No finish in about 9,000 rows: no tzantza, no jinx sleep, no plague; the logger's health stayed at or above 88 percent (source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-shaman_win_9e-EGgiY.md; .claude/classes/shaman.md:73)
- After the lock (8826) he made no cure, exit or tree touch in 182 rows and died to voyria; the class has no passive cure (source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-shaman_win_9e-EGgiY.md; .claude/classes/shaman.md:278)
- He stayed in the room at the fourth lock piece (8804 to 8820) although the same exits were open (source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-shaman_win_9e-EGgiY.md)

### Delays it
- Bloodroot (90 eats), aurum (55), a pipe (42), ginseng (28) and a quicksilver droplet (25) kept a Serpent's DSTAB pieces cycling for about 9,000 rows (source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-shaman_win_9e-EGgiY.md)

### Known

### Believed
- Sohl's class is Shaman, not the Occultist the maintainer labelled (conf: SINGLE | ask: log:a WHO or a second Sohl log | source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-shaman_win_9e-EGgiY.md; kb/combat/fights/2026-10-11_mystor_shikudo-vs-shaman_loss_t54WWU6b.md)
- The 'Rhythmic drumming ... ethereal nimbus ... glances to the <direction> and vanishes' exit is available to a Shaman (conf: ANOTHER PLAYER | ask: game:AB SPIRITLORE | source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-shaman_win_9e-EGgiY.md)

### Unknown
- Whether the drum-and-nimbus exit is a Shaman ability, an artefact or another class's skill (conf: NONE | ask: game:HELP and a Mhaldor clan member | source: kb/combat/fights/2026-12-17_unnamed_serpent-vs-shaman_win_9e-EGgiY.md; kb/raw/logs/ours/2026-11-11_101431_Mizik.log)
