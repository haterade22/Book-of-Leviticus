# Armour and paragon management: the reference that was in CLAUDE.md

> Moved verbatim from `CLAUDE.md` on 2026-11-13 (`docs/adrs/002-knowledge-delivery-tiers.md`). Until then every session loaded this text. It is not yet reconciled with the other documents of this subject: where they disagree, check the code or the game source, then correct the wrong one.

### Armour & Paragon Management (`ataxia.armour`)
Configurable profile system for armour paragon slots, traits, and morphing. Auto-swaps on basher enable/disable.

**Key Files:**
| File | Purpose |
|------|---------|
| `src_new/scripts/.../gear_system/002_Armour_Paragons.lua` | Main system (`ataxia.armour` namespace) |
| `src_new/aliases/.../gear_system/002_Armour_Paragons.lua` | `armour` alias dispatcher |
| `src_new/triggers/.../gear_system/001_Paragon_Inventory.lua` | Auto-detect paragons from `ii paragon` |
| `src_new/triggers/.../gear_system/002_Armour_Probe.lua` | Embrasure lines of `probe armour` (incl. `N: Empty.`) -> `onProbeLine` |
| `src_new/triggers/.../gear_system/003_Armour_Probe_Header.lua` | `This armour has N embrasures.` -> `onProbeHeader` (opens the snapshot, v4.7.323) |

**Profile Structure:**
```lua
ataxia.armour.config.profiles["bash"] = {
  slots = {"icosagon", "serendipitous", "crucious"},  -- TYPE names (v4.7.323); ids still accepted
  traits = {"quick-witted", "fully fit", "marksman", ...},
  armourType = nil,  -- nil/string/"auto"
}
```

**Auto-swap:** `armour auto on` + `armour bash <profile>` + `armour pvp <profile>` — hooks into `"basher enabled"` / `"basher disabled"` events.
**Inside the tower the bash armour is held through a basher stop (v4.7.665, 2026-12-14).** `ataxia.armour.onBasherDisabled` does not swap while `ataxiaBasher.inMnemosyne` is true; it sets `ataxiaTemp.armourHeldInTower` and says so once, and `ataxia.armour.onMnemosyneLeft` (event `"mnemosyne left"`) makes the deferred swap to the pvp profile if the basher is still off. **The pvp swap waits, it is not dropped:** while another swap runs (Borrowed Power's run-end swap comes in the same tick as "mnemosyne left") or while we are dead (a last-life death raises "mnemosyne left" at health 0; whether a pry works while dead is not known), `ataxia.armour.pvpDue` keeps it due (`ataxiaTemp.armourPvpDue`) and tries again on each `gmcp.Char.Vitals`, for at most 600 s; a basher on again, a return to the tower, any other swap (by hand or the basher's), `armour auto off` or a missing pvp profile cancels it (the config is read again on each try), and a swap already going to pvp makes it done. Each wait and end is echoed. **Handler ids live on `ataxiaTemp.armourEventHandlers`** (v4.7.665): on the saved `ataxia.armour.state` the login load merged the last session's ids over this session's, a reload then killed stale numbers and kept its own handlers alive (the incident's double "Basher disabled" line); the saved `state.eventHandlers` is dropped at registration and after "ataxia system loaded". The same rule as the bash curing set (`ataxia/008_Bash_Curing_Profile.lua`). Live on v4.7.663 the explorer's stop in a ripple raised "basher disabled" and the swap pried out all three paragons mid-wade (`kb/raw/live/explorer_stop_armour_swap_2026-12-14.txt`).
**Traits in a swap (v4.7.827):** when every major slot is filled, or a reset is not filled again yet, the swap sends no `trait select` (`traitPlans.owns`, `misc_scripts/060`; the plans own the traits: `docs/plans/trait-plans.md`). Else as before: after the game answers `You have no free trait slots.` (trigger 812 -> `ataxia_traitNoSlots`, misc_scripts/031) the swap sends no `trait select` for 15 minutes and says why; the `traits` alias clears that at once. A time bound, because a TRAIT RESET or a level with a new slot has no captured line to hook. One pvp swap had sent 8 selects and got 8 refusals.

**The trait lists that come with the package are Leviticus's (2026-12-24).** Another player's swap leaves them out (`ataxia.armour.authorTraits`): `trait select ... confirm`
fills a free slot for good. A list that the player sets with `armour set <profile> traits ...` is marked `traitsSet` and goes out, equal to ours or not.

**Morph:** Sends `MORPHARMOUR armour INTO <type>`. Tracks cooldown (10min). `armourType = "auto"` resolves via `gmcp.Char.Status.class` → `classArmourType` lookup. Auto-detects current armour type from class on init if unknown.

**Paragons are NAME-addressable -- but only by a ONE-WORD name (game change 2026-08-03, v4.7.205; the limit found live in v4.7.326).** `INSERT CRUCIOUS INTO FULLPLATE` works without knowing the ID ("a crucious paragon"), but `insert icosagon` / `insert metalliferous` are refused -- "That is not a valid paragon." -- for "an auspicious icosagon paragon" / "a resonate metalliferous paragon". So the SWAP resolves a type word to an id before inserting (below); a profile still NAMES types. It works without knowing the ID, so a profile slot may hold either a registered id (`paragon514466`) or a bare type keyword (`crucious`). `ataxia.armour.paragonName` resolves in that order -- registered id (proven to exist on this character) -> known type keyword -> raw string -- and `isBorrowedRedundant` inherits it, so name-slotted profiles behave exactly like id-slotted ones. **`armour scan` is now a convenience, not a prerequisite:** Borrowed Power used to be entirely inert on a character that had never scanned, because it could not name a replacement paragon; it now falls back to the type keyword. Not explored: the announcement's example targets the armour ITEM (`INTO FULLPLATE`) with no embrasure number, while the package still sends `insert <ref> into armour embrasure <n>` -- proven to work, and the announcement concerns the identifier rather than the target syntax.

**Paragon Lookup:** `PARAGON_TYPES` table maps 24 paragon type keywords to clean display names with effects. `registerParagon()` resolves raw game names (e.g., "an aeneaous paragon") to display names (e.g., "aeneaous (absorption)"). Stale names re-resolved on load.

**THE SWAP ASKS BEFORE IT ACTS (v4.7.323, user-directed).** Every `armour <profile>` sends `ii paragon` + `probe armour` (`ataxia.armour.refresh`), and plans from the answers with the pure `ataxia.armour.planSwap(slots, cur, known, inventory, capacity)`. The probe is a SNAPSHOT: the header opens it, embrasure lines fill it, it commits `PROBE_SETTLE` later, so an unlisted or `N: Empty.` embrasure reads EMPTY -- and only probes the module sent are read (`state.probing`), so probing another armour cannot corrupt the worn one's state. Plan rules: a slot already holding the right TYPE (`paragonKey`) is kept; a want we cannot supply (not in the inventory, not released by another embrasure this swap -- resolved to a fixed point) is reported `NEED` and its embrasure is NOT TOUCHED, never emptied; a profile is a list of TYPES, but **the insert names an ID** -- the one `ii paragon` showed for the paragon of that type we hold (v4.7.326: v4.7.323 sent the type word, and `insert icosagon` / `insert metalliferous` were refused, "That is not a valid paragon.", with both in the inventory -- the type word is the item's keyword only for one-word names like "a crucious paragon"; the pry had gone out, so embrasures were left EMPTY); with no inventory answer, the profile's own id, else `idForType`, else the bare word; all pries before all inserts (the old loop interleaved them, so a paragon could not move between embrasures); slots past the armour's capacity are skipped. `planReport` prints one line per embrasure, and `verifySwap` probes again `VERIFY_DELAY` (1.5s) later -- pry/insert answer instantly (v4.7.211 log) -- and reports `Verified` or the embrasure that did not take. **An unanswered refresh means NO swap (v4.7.326 review):** no pries, no inserts, traits only, and an echo -- a swap planned from an old picture pries blind, and a pry whose insert is refused is how v4.7.323 emptied embrasures (this replaced v4.7.323's "plan from the earlier picture" rule). `idForType(k, busy)` passes over ids still in an embrasure the swap KEEPS and picks the lowest by NUMBER. `armour probe [profile]` is the dry run; `armour scan` uses the same refresh, so it registers paragons IN the armour, which `ii paragon` never lists. Probed paragons keep the game's effect text (`config.paragonEffects`). Tests load the real script (`test_armour_swap_diff.lua`); the old test copied the planning logic, and a copy cannot catch a regression.

**Persistence:** Self-contained `table.save/load` to `getMudletHomeDir()/armourconfig` with `_ataxia_backup` fallback.

**Commands:** `armour`, `armour <name>`, `armour add/remove/set/show/auto/bash/pvp/morph/scan/probe/paragons/types/forgeweaver/help`

## Forgeweaver: full plate before the descent (2026-12-19)

The maintainer, 2026-12-19: "When we pick forgeweaver, we need to identify what we are wearing, put in the correct paragon to
switch armour to fullplate and do it before we go D into the wade. We can only go it after they say GO as that is when the boon
takes effect." Lines: `kb/raw/live/2026-12-19_forgeweaver_morph_fullplate.txt`. Code: `gear_system/002_Armour_Paragons.lua`,
section FORGEWEAVER; hooks in `mnemosyne/004_Parsers.lua` (`onBoonClaimConfirmed`, `onGo`, `onRunStart`, `onRunEnd`) and
`mnemosyne/008_Explorer.lua` (`M._engageHold`, the tick). Test: `src_new/tests/test_forgeweaver_plate_2026_12_19.lua`.

1. The game CONFIRMS a claim of Forgeweaver that went through our alias (it has a name): `ataxiaTemp.forgeweaverPlate = { due = true }`
   (session state, never saved; once for each run; dropped at a new run, the run's end and "mnemosyne left"). A claim with no
   queued name (not through our alias) starts nothing: the confirmation line names no boon. `armour morph fullplate` by hand.
2. At `GO!` the change starts. Each step waits for the game's answer; each wait times out after 15 s and releases with a reason:
   `ii armour` (only the rows between "You are wearing:" and "N items were shown." are read; the id's letters are the type; full
   plate already: record it, done) -> `ii paragon` + `probe armour` -> a morphing paragon (tetrahedral, octahedral, deltahedral, or
   "morphing" in the probe's effect text) is in an embrasure: go on; else in the inventory: INSERT it into a free embrasure, or
   `pry armour embrasure N` first when all are full -> probe again -> `remove armour`, `morpharmour armour into fullplate`,
   `wear armour` (`ataxia.armour.morphSend`, the one sender of every morph) -> done ONLY on "You are now wearing a shimmering suit
   of full plate armour." ("Drawing upon the power of the paragon..." comes first, with the suit not worn yet):
   `currentArmourType = "fullplate"`, `lastMorphTime` set. A change that fails after the morph was sent sends `wear armour`.
   Before any pry: a morph on cooldown, or a paragon swap running, releases the change with the reason (no next GO! comes
   before the ripple is cleared). An `ii` block with no armour row (another `ii`, such as the wade stones' `ii stone`) is
   not read as ours.
3. The explorer is held from the claim until the change ends (`ataxia.armour.forgeweaverHold`, asked first by `M._engageHold`, so
   the tick takes no step and the brazier pull waits); the hold lets go by itself after 60 s.
4. Settings: `armour forgeweaver on|off` (`config.forgeweaver`, default on); `armour forgeweaver pry <n|type>` (`config.forgeweaverPry`;
   default embrasure 2: the maintainer pried embrasure 2 by hand on 2026-12-19; a type word pries the embrasure that holds it, and
   nothing is pried when none does).
5. UNVERIFIED (live check): whether PRY, INSERT and MORPHARMOUR need balance or equilibrium; the game's refusal line for a morph on
   cooldown (a refused morph ends by the 15 s timeout). The bash and pvp profile swaps (`onBasherDisabled` and the others) are
   unchanged: they put their own paragons back later.
6. Back to the class armour on leaving the tower (the maintainer, 2026-12-19: "Yes."): when our change completed, or full plate was
   found after the claim, `ataxiaTemp.forgeweaverBack` is set and `ataxia.armour.onMnemosyneLeft` calls `forgeweaverBack()`: ONE
   `morpharmour armour into <class type>` (`getArmourTypeForClass`). No morph when the armour is no longer full plate, when the
   class armour is full plate, or back inside the tower. The pvp swap that a leave runs goes FIRST; a swap that morphed has
   stamped its armour, and one that could not (cooldown) leaves the morph to us. With the basher
   still on at the leave, both come at "basher disabled" right after it (`basherWentOff`, v4.7.817). A guessed leave ("no SURVEY reply") keeps the
   plate and the flag. On cooldown: one retry after `morphCooldownRemaining() + 1` s; dead or a swap running: one retry after
   60 s; `onRunStart` (a new wade) cancels it, and a new retry kills the old timer.
