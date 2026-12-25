---
topic: afflictions-and-cures
status: core
confidence: mixed (tagged per claim)
sources:
  - kb/raw/help/13.7.2_afflictions-and-what-cures-them.txt
  - kb/raw/help/13.7.1_curatives-and-what-they-cure.txt
  - kb/raw/help/conditional-afflictions-for-the-achaean-forms.txt
  - kb/raw/guides/lock-types.txt
  - kb/raw/guides/active-and-passive-cures-with-fire-lines.txt
last_verified: 2026-10-10
---

# Afflictions and cures: the core model

Achaean combat comes down to one loop. **Someone gives an affliction. The person who has it
tries to cure it. Each side reacts to what the other just did.** Everything else (locks, limb
breaks, kill conditions) is built on this loop.

This page explains the loop. The details are in:

| Page | Answers |
|---|---|
| [database.md](database.md) | **The game's own record** of every affliction: cures, duration, the line you see when it hits and when it is cured, flags (generated from `AFFLICTION SHOW`) |
| [catalog.md](catalog.md) | Every affliction: how it is cured, and what our code does with it (generated) |
| [cure-channels.md](cure-channels.md) | The cure balances, and which afflictions block which channel |
| [class-cures.md](class-cures.md) | Each class's own cures (active and passive), what stops them, and the lines that show them |
| [locks.md](locks.md) | Lock definitions, and how each one is escaped |
| [../curing/curatives.md](../curing/curatives.md) | Every herb, mineral, elixir and salve |
| [../curing/server-side-curing.md](../curing/server-side-curing.md) | The game's own curing system (SSC) and how we drive it |

---

## 1. The loop from both sides

```
          WE GIVE                                   WE GET
  attack/venom lands on target              GMCP Char.Afflictions.Add
            |                                          |
  tarAffed() -> V3 tracker                  ataxia.afflictions[aff] = true
  (we GUESS the target's affs:              (we KNOW our affs -- the server
   illusions, misses, shrugs)                tells us, except hidden ones)
            |                                          |
  TARGET RESPONDS                           WE RESPOND
  - eats/applies/smokes a cure              - SSC picks the HERB by priority
    -> herb cure line -> V3 removes           (which of its group: RANDOM; curingsets)
       one of that herb's affs              - our code overrides: prioaff,
  - class cure (fitness, shrugging...)        swaps, lock-breakers, tree,
    -> passive_active triggers               focus, PvE bash curing profile
  - passive heal (~10s, voyria first)
            |                                          |
  we pick the next affliction:              the attacker picks the next
  what will STICK, given what blocks        affliction based on what we
  their cures                               cannot cure
```

**The asymmetry matters more than anything else on this page.** Our own afflictions are known:
GMCP reports them (`004_Aff_gains_losses.lua` `gotAff`). The only exceptions are hidden
afflictions (`?` in the prompt), and the Truthseeker boon removes even those. The target's
afflictions are only ever guessed. A target eating ginseng tells us they cured *one* of
ginseng's afflictions, never which one. That is why target tracking is a branching probability
engine (V3, `memory/affliction-tracking.md`) and not a set of flags.

## 2. Afflictions are cured through channels

Each cure uses a **balance**, and an affliction can **block a channel**. That is the whole idea
of locking: give the afflictions that block the channels which cure the others. The table below
is CONFIRMED from HELP 13.7.2 and the lock guide; details are in [cure-channels.md](cure-channels.md).

| Channel | Command | Balance | Blocked by |
|---|---|---|---|
| Herb / mineral | EAT | herb (eating) | **anorexia** |
| Salve | APPLY | salve | **slickness** |
| Pipe | SMOKE | smoke | **asthma** |
| Elixir | SIP | sip | (none listed) |
| Focus | FOCUS | focus | **impatience** |
| Tree tattoo | TOUCH TREE | tree | **paralysis** |
| Writhe | WRITHE | (takes time) | (none listed) |
| Class cure | varies | balance / eq | class-specific, see [class-cures.md](class-cures.md) |
| Passive heal | (automatic, ~10s) | none | cures **voyria** before anything else |

The blockers cure each other in a cycle, which is why softlock is just these three:

- **asthma** is cured by EATING kelp/aurum, so anorexia protects it.
- **anorexia** is cured by APPLYING epidermal (or FOCUS), so slickness protects it.
- **slickness** is cured by EATING bloodroot/magnesium or SMOKING valerian/realgar, so anorexia
  and asthma protect it.

Add **paralysis** (blocks the tree) for a venomlock and **impatience** (blocks focus) for a
truelock. The class-specific afflictions in [class-cures.md](class-cures.md) shut the last doors.

## 3. Herb groups: one eat, several possible cures

Each herb cures one affliction from a fixed group. **Which one is RANDOM among the group's afflictions that are on
the eater** (SOURCE, OURS, measured 2026-12-16 by `tools/cure_random_measure.py` on our own GMCP rows in the raw wade
records): the same held set gives different cures. Ferrum with lethargy+nausea cured nausea 17 and lethargy 14 (n=31);
with flushings+lethargy+nausea lethargy 7, nausea 5, flushings 4 (n=16); plumbum with depression+shadowmadness
shadowmadness 4, depression 3 (n=7). (A re-run of the same tool on the same 5 records and our 26 fight logs, 2026-12-16,
did NOT reproduce the aurum rows first written here, weariness 10 / asthma 5 and clumsiness 8 / asthma 4: it finds
aurum rows of n=3 and n=4 only. They are left out until a source is found.) Our own curing priority did not decide it. What priority decides is WHICH herb is eaten (magnesium for
paralysis before aurum, for example). The maintainer, the same day: "curing is RNG when you have more than one
affliction in that same category ... we need to account for that always, and also the other considerations like, did
he smoke? Then he definitely cured asthma." Evidence after an eat settles it: a smoke means asthma is gone (asthma
blocks smoking), FITNESS cures asthma, a cure line can name the affliction, and a re-landed curse shows what was there.
Earlier text here said "in the server's order", and the Apostate vs Arcturus analysis (2026-12-16) read a kelp order
from 3 eats: both were wrong. **A salve looks not random** (OURS, the same tool and records): every application over
two afflictions of one salve took the same one: mending to legs with both broken, the left 76 of 76; to arms, the left 50
of 50; epidermal to head over blindness, deafness and slashedthroat, slashedthroat 22 of 22. That is UNVERIFIED for V3's salve draws: the rows are limb mending (V3's limb list is empty; the limb triggers own it) and epidermal to the head beside blindness and deafness (left out of V3's head list), so no V3 multi-candidate salve draw was measured. A smoke is not measured: we
never held two of one pipe's afflictions at a smoke. The mineral in the
same row is an exact substitute that uses the same balance. The groups are in
[catalog.md](catalog.md), and our code holds them in `curingTable`
(`curing/002_Wide_Groups.lua`). That table was reconciled against live `WHATCURES` output in
v4.7.371-372.

Why this matters:
- **Stacking.** Give several afflictions from ONE herb group and every eat cures only one of
  them (the "kelp stack"). This keeps asthma stuck for an aeonlock.
- **Tracking.** When the target eats goldenseal, V3 branches over which goldenseal affliction
  went, EVENLY (`affliction_tracking_core/007_Branching_State_Tracker.lua`, `evenWeightsV3`; a smoke the same), and the
  evidence after the eat collapses the branches (`kb/afflictions/cure-channels.md`, "How the target tracker reads a cure
  line"). Until 2026-12-16 it weighted them 4/2/1 by list position ("SSC cures in strict priority order",
  `kb/CONFLICTS.md` #107). A salve keeps the order weights, as measured above.
- **Stacking, read again.** A kelp stack does not hide asthma behind clumsiness or weariness; each aurum eat takes one
  of them at random. Its value is that each eat has only a 1-in-n chance of taking asthma, and weariness also blocks FITNESS.

## 4. How the TARGET responds (what our offense must anticipate)

1. **Curatives.** Herb, salve, smoke and sip lines are tracked by the V3 cure handlers.
2. **Class active cures** use balance or equilibrium and are stopped by one affliction each
   (for example fitness by weariness, shrugging by weariness, bloodboil by haemophilia). Our
   triggers live in `src_new/triggers/.../passive_active/`. **Seeing the cure line also proves
   the blocking affliction was absent**, so the trigger removes it from V3 as well. Every row
   is in [class-cures.md](class-cures.md).
3. **Passive heals** cure one affliction about every 10 seconds, and **voyria first**. Voyria
   therefore buys a window to stack another affliction before reapplying it. The triggers
   model this as "voyria if tracked, else one random".
4. **Tree and focus** are random or mental cures, blocked by paralysis and impatience.

This is why each class has a "lock affliction" (`.claude/classes/lock_types.md`): the one
that shuts *their* extra cure.

## 5. How WE respond (what our curing must get right)

- **SSC does the curing.** We set its priorities. `ataxia_defaultCuringPrios()` is the PvP
  table, and `ataxia_bashCuringPrios()` is a PvE delta held in a separate `bash` curingset.
  Lower numbers are cured first. 26 means never cure (blindness, deafness and insomnia are
  kept as defences). Both values are shown per affliction in [catalog.md](catalog.md).
- **Every priority write goes through `ataxia_sendCuringPriority()`.** It throttles writes and
  protects the bash set (CLAUDE.md, "Server-Side Curing").
- **Temporary overrides** use `CURING PRIOAFF`, which writes nothing permanent. Examples: the
  confused + disrupted fix (`curing/004`) and the anti-class swaps
  (`algedonic_defense_1.0/001_Anti_Priorities.lua`).
- **Recklessness hides our health (OURS, one log, CONFIRMED).** While we are reckless, the prompt AND
  GMCP `Char.Vitals` read full health and mana, and the game prints no `Health lost:` line for a
  hit. In the manifested nightmare death a cold radiance hit at 13:08:43:223 has no such line, the
  prompt read 15696 HP, and real health was about 2743 (17%). FITNESS cured it ("Prudence rules your
  psyche once again.", 13:08:43:721) and the next prompt read 2743 HP (17%). After the cure every hit has a `Health lost:` line (`kb/raw/logs/2026-11-20_mnemosyne-nightmare-death.txt`). Before this log the only source
  was the wiki's "think he or she is always on full health" (`kb/classes/jester.md`, WIKI). So an
  HP-gated safety (last stand, escape, flee) is blind until it is cured. SSC had recklessness
  predicted ("You have already predicted that you have that affliction.") but cured pacifism (bash
  set priority 3) before it (priority 6); v4.7.506 raises it with `curing prioaff recklessness`
  (`ataxia_prioRecklessness`, `004_Aff_gains_losses.lua`:72). What our code does about it:
  `.claude/projects/mnemosyne/07-explorer.md`, "One retreat, then we fight".
  **Exactly the maximum (OURS, 12 raw records of 2026-12-21 to 24):** a false reading is exactly the maximum, also when our real health stands above it
  (2026-12-22 09:59:59.972: 47,543 of 28,170 read 28,170, and 44,684 when it ended 0.16 s later). No reading above the maximum came while we were reckless, so such a reading is real.
  **The second log (OURS, 2026-12-04, CONFIRMED):** the Mnemosyne affix Bravado ("You are
  perpetually reckless ...") kept the prompt at `[15159] [100]` for 307 s. No `Health lost:` line
  printed in that time, and we died three times
  (`kb/raw/logs/2026-12-04_bravado-blazing-deaths.txt`; `kb/mechanics/mnemosyne-affixes.md`,
  "Bravado and Blazing"). While our health is hidden, the safeties read an estimate:
  `.claude/projects/basher/05-safety-systems.md`, "Hidden health". A PREDICTED recklessness (the
  nightmare case above: no flag, only "already predicted") counts as hidden health too while the
  reading is full; the same section has the rule and its 10 s bound. Under Bravado,
  `ataxia_prioRecklessness` sends nothing, because the affliction cannot be cured.
  **Told or not told: the server's curing knows only what the game told (OURS, nine wades 2026-12-21 to 24, 179 stretches of hidden health).** With a
  recklessness that came in GMCP, and under Bravado, it sips at every sip balance, also at a true 100%. One that is only predicted, or that nobody
  named, hides our health from the server too: 72 idle sip balances, 0 sips. The death of 2026-12-24 14:58:43 had an idle sip for its last 2.3 s. Of 144
  predictions 95 were right. **A jump of health or mana by 20 points or more to exactly full, with no sip or potash between, is a recklessness that nobody
  named:** 44 jumps, 36 of them recklessness, 8 a death or a revival.
- **Burning on us costs little when it is not cured (OURS, CONFIRMED).** It ticks "Flames lick around you - you are on
  fire!" every 10 s and the next row is "Health lost: N (fire).": 28 to 80 at one to four stacks in the two raw wade
  records of 2026-12-15 (11 ticks with a row, 3 without), 83 to 133 in the fire elemental fight of 2026-12-03
  (`kb/raw/live/2026-12-15_tenderised_flesh_salve_death.txt`, last section; `kb/raw/live/firestorm_elemental_deaths_2026-12-03.txt`).
  That is under 1% of our maximum health a tick. How the tick grows above four stacks is not measured (live check 212).
  So a salve that costs more than that (a permanent tenderskin: 5.6% of maximum health a salve,
  `kb/mechanics/mnemosyne-affixes.md`, "Tenderised Flesh: every salve hurts") is a bad trade for burning.
- **Lock-breaking** uses class cures and the tree when SSC would wait. See the lessons in
  CLAUDE.md ("Silent gates": fitness is blocked by weariness, and a component that defers to
  it must check it can actually run).

## Disloyalty and our creatures

Disloyalty "makes creatures loyal to you consider you a beastly enemy" (`afflictions.json`). **CONFIRMED, OURS** (a Runewarden in the tower,
2026-12-15, our wade record): at 11:15:18.458 `+aff disloyalty`; the queued `ORDER FALCON PASSIVE` ran and the game answered
"You stand in such dishonour that not even your loyal friends will help you."; 0.6 s later "A razor-beaked falcon rips out a chunk of your
flesh with its beak." (21 damage). Our curing smoked it off at 11:15:19.168. The mount that we had vaulted onto 4 ms before the affliction
(a phantom ankheg) did nothing: no evidence that disloyalty touches a mount.

So an immunity to disloyalty is worth something only to a class that fights with a loyal creature. The classes, and the source of each:
`014_Boon_Advisor.lua` `AFF_ONLY_FOR` (the maintainer, 2026-12-15: "only a handful of classes that need this because they have ents").

## 6. Known gaps and open questions

These are tracked in [../CONFLICTS.md](../CONFLICTS.md). In short:
- HELP 13.7.2 is **stale or short in places**. Until the capture of 2026-12-15 it said hypochondria is cured by kelp (live
  `WHATCURES` of 2026-10-10 said lobelia/argentum, as our code did); the new text agrees with `WHATCURES`. It lists
  "Disfigurement", the old name of `disloyalty` (the game still accepts it). It omits about 50 afflictions our priority table handles. **Live
  `WHATCURES <aff>` output beats any HELP file.**
- Druid/Sylvan **Grove Cure** has no trigger (its line is uncaptured) and no blocker.
- **Five names are not game afflictions.** `bleeding`, `drowning`, `nocaloric`, `stinky` and
  `temperedhumours` get "There is no such affliction." from AFFLICTION SHOW and "That is not a
  known affliction." from WHATCURES (captures of 2026-10-11 and 2026-10-23). The game handles them
  as other states, so the live record cannot answer for them. Their cures, from HELP 13.7.2 and
  the user (`kb/raw/players/cures-user-2026-10-23.txt`):
  - `bleeding`: CLOT, which takes an amount (`CLOT <amount>`, user). It is a vital (gmcp
    charstats "Bleed: N"), not an affliction; SSC clots it by `curing clotat`.
  - `drowning`: eat pear (calcite), which gives underwater breathing. Pear cannot be eaten in advance (HELP 13.7.1).
  - `nocaloric`: apply caloric. It means the caloric DEFENCE is down (user); HELP 13.7.2 has no
    row for it. Our code uses it the same way, as a target state (`mage/004_Magi_Offense.lua`:332).
  - `stinky`: scrub (HELP 13.7.2 only).
  - `temperedhumours`: HELP's group name. The game's own afflictions are the four humours
    (`temperedcholeric`, `-melancholic`, `-phlegmatic`, `-sanguine`), each cured by eating ginger
    or antimony (live, and the user agrees).
  The capture asks about all five on every run (`ataxiaKB.EXTRA_AFFS`, `misc_scripts/025_KB_Capture.lua`:57),
  so their refusals are expected, not new gaps.

**Best next pastes:** `WHATCURES <aff>` and `AFFLICTION SHOW <aff>` for every affliction in
the "not in HELP 13.7.2" table of [catalog.md](catalog.md), then `HELP CURES` and `HELP HEAL`.
