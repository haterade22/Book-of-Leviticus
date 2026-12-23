# RCA: Font of Creation, what the review of v4.7.819 found (2026-12-22)

Found before release by the independent review (Opus, high) of commit `c250b63d2`. Nothing of it reached a player. All three findings apply only while the boon Font of Creation is held.

| # | Severity | Fault | Why our own check missed it | Fix |
|---|---|---|---|---|
| 1 | HIGH | The swarm's escape ladder did not read mana: `hppFresh` (`mnemosyne/009`) computes the share from GMCP and never asks `ataxia_effHpp`. At full health and 13% mana nothing was sent | The test read `ataxia_effHpp` itself, and no consumer of it. The changelog claimed "escapes" from that | `hppFresh` takes the lower of health and `ataxia_manaIsLife()`, which reads the GMCP mana first. Test: through `S.panicFirst` |
| 2 | HIGH | Low mana made the rules that heal HEALTH fire: the Monk transmuted mana into health that was full, and the Shaman stopped attacking to regenerate | One reading served two questions: "how near is death" and "how much health is missing". The writer looked only at the first kind of reader | `ataxiaBasher_safeHp("health")` and `ataxiaBasher_safeHpp("health")` for a rule that heals. The test counts these call sites per file |
| 3 | HIGH | `ataxia_fontLines` sent `curing priority mana` with a bare `send`, so trigger 720 saved it as the player's own choice | The rule is written in `.claude/projects/curing/README.md` ("A SIP ORDER FOR ONE FIGHT"), and it was not read before the change | The order goes through `Algedonic.sipMana`. The test runs the real trigger 720 |

**Lesson.** Before one shared reading gets a new meaning, list its readers (`git grep`) and sort them by the question that each one asks. Then test one reader of each kind, not the reading.

**Also found in this release:** a test file that sanctifies a shrine left boon flags on for the files after it, and six tests failed only in the whole suite. `test_shrine_boons_2026_12_21.lua` now puts every global back.
