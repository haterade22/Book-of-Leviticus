-- replay_known_open: the replay properties that FAIL on this branch because the death they come from is not fixed yet.
-- Each entry is [death id] = { [property name] = "a phrase of the failure" }. The test (test_death_replays.lua) reports
-- such a property as "OPEN (reproduces the death)" and counts it as a pass ONLY when it still fails AND its failure
-- names the phrase in its REASON (never its context): that is the proof that the harness reproduces the live bad decision, and not some other failure.
--
-- When a fix lands, its property passes, and the test fails with "now passes: delete it from known_open.lua". Delete
-- the entry in the same commit as the fix (src_new/tests/replay/README.md, "When the fix lands"). An entry that names
-- a property its scenario does not have fails too, so the list cannot go stale.
return {
}
