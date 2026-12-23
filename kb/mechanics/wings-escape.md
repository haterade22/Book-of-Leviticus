---
topic: mechanics
confidence: CONFIRMED for the three uses below (OURS); one reading for "while paralysed"
sources:
  - kb/raw/logs/ours/2026-12-02_104923_Harkon.log
last_verified: 2026-12-02
---

# The wings as an escape (SAY DUANATHARAN)

`say *mhaldorian Duanatharan.` (our alias `sd`) lifts us out of the room to "high above the clouds". The row: "You quickly utter
"Duanatharan" and your wings flare with power before swiftly carrying you up to high above the clouds."

- **It is instant.** Three uses on 2026-12-02 (10:49:58.05, 10:50:37.95, 10:51:24.30): the row came 0.12 to 0.14 s after the send, which is
  one trip to the server. No "Balance used" or "Equilibrium used" row followed.
- **It works while we are paralysed.** We got paralysis at 10:50:36.17 and lost it at 10:50:40.93, and the wings carried us at 10:50:38.09. So a
  paralysis that stops the shield, the tree, EPITOMISE and every walk does not stop this.
- **Not tested: while impaled.** In the death of the second fight that day nobody sent it.
- **Indoors they do not lift us.** "The wings flare with power and shoot you quickly towards the ceiling, stopping just short of
  impact, and gently lower you back to the ground." (OURS, twice: `kb/raw/logs/ours/2026-11-11_102108_Mizik.log`:3256, "Inside
  the World Tree. (indoors)", and :3498).
- The other word, DUANATHAR, goes to "On the clouds": [mnemosyne-entry.md](mnemosyne-entry.md).

**Use.** The warning of `ataxiaDanger` (two attackers, 50% health) names it: `.claude/projects/defense/README.md`, "Group danger".
In the second fight that warning would have come 0.65 s before the death (11:04:33.303, the first "Maimed" prompt; corrected
2026-12-18, this page said 14 s: that prompt said "Wounded", over 50%), and the paralysis 1.5 s before the impale. The LEAVE box
(`ataxiaFightState`, two on us at 75%) comes 7.3 s before it (OURS through the replay's model, UNCHECKED). The key `pvpleave` sends the
wings first.
