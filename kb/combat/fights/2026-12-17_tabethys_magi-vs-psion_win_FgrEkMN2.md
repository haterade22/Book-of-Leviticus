# Tabethys (Magi) vs Ulvin (Psion), arena free-for-all: a fire/water loop, then Freeze, Freeze, Glaciate kills from about 60% (SINGLE)

> Source: `kb/raw/logs/2026-12-17_tabethys_magi-vs-psion_win_FgrEkMN2.txt` (Tabethys's own Mudlet log, 36,171 lines; filed 2026-12-17). Line numbers are lines of that file. Every figure is ANOTHER PLAYER's (Tabethys; her artefacts are not known), SINGLE (one log) and UNCHECKED (counted by me). **No clock in the file.** Her client rows (`You: Magma -> Ulvin`, `Earth: ...`, `(||||---) 5893 85%`, bracket rows, the emoji tags, `[Curing]:`, `Preparation: Paralysis -> You`) are her loggers' output, not game text.

## 0. What the file holds

Lines 1-33950 are NOT this fight: Tabethys plays an **Apostate** there ("You are a full member in the Apostate class", 3543, 25135, 31242, 31691, 31854; Kalys is named 1,818 times). Those segments belong to the Apostate-vs-Kalys job: pointer only. She switches to Magi at 33951 ("You are a full member in the Magi class."; again 34083, 34238). The only Magi fight is Ulvin (34641-36170); it is also the only "You have slain" row of the file (36170).

## 1. Who, what, how long, result

- **Logger and winner: Tabethys, a Magi** (WHO row 34404: "Tyndran Tabethys Aristata ... 6 On Magi"; max health 6,280).
- **Ulvin: Psion** (Grook, 34421). Class from his abilities: `Ulvin: Sever` (34651), `Overhand` (35712), `Unweave (mind/body)` (34693, 35662, 35978), `Lightbind` (34628, 35541) and `Radiate` (35042), translucent weapons "coalesces in Ulvin's hands" (34692, 34869, 34995). Each is a Psion ability in `kb/classes/psion.md` (Weaving 22, 28, 30; Psionics 82; Emulation 148). No WHO class row for him in this file. CORROBORATED by the ability lines, not a WHO row.
- **Setting:** the arena event "Current event: Free-For-All" (34410), started by "the free-for-all combat shall commence immediately" (34621). Ulvin attacks her first (34628, 34651); she names him "Ulvin is now one of your enemies" (34641). He "leaves to the ether" after death (36171).
- **Result:** win, "You have slain Ulvin." (36170). 1,530 lines from the enemy line to the kill, UNCHECKED, no clock.

## 2. Kill route (hers, in order)

| Line | Cast | What her echo and the game show | His row (UNCHECKED) |
|---|---|---|---|
| 34710 | Magma | `Earth: Paralysis`, `Fire: Scalded > Burning`; "temperance elixir ... burns away" (an earlier Magma at 34676-34678 has no echo row: left leg cracked) | 6887, 100% |
| 34740 | Dehydrate | `Fire: Blistered`, `Water: Frostbite` | 5999, 87% |
| 34793 | Dehydrate | "rip the heat", `Water: Stuttering` | 5108, 74% |
| 34850 | Fulminate | `Air: Asthma` | 4876, 70% |
| 35517 | Magma | `Earth: Brokenrightleg` | 5893, 85% |
| 35567, 35597 | Dehydrate x2 | `Blistered`, `Frostbite`, then `Stuttering` | 5910 (85%), 5035 (73%) |
| 35651 | Fulminate | `Air: Asthma` | 6065, 88% |
| 35690 | Bombard | `Air: Sensitivity`, `Earth: Paralysis` | 5216, 75% |
| 35751 | Fulminate | `Air: Healthleech` | 4853, 70% |
| 35807 | Emanation Air | no afflictions shown | none |
| 35878 | Dehydrate | `Water: Stuttering` | 6629, 96% (he had healed) |
| 35953 | Fulminate | `Air: Asthma` | 5883, 85% |
| 36004 | Mudslide | `Earth: Paralysis`, `Water: Anorexia` | 4796, 69% |
| 36064 | Emanation Water | "Ulvin's eyes lose their focus suddenly" (36075) | 4128, 60% (last reading) |
| 36104 | Freeze | "blast him with cold" (36104); `Air: Sensitivity`, `Water: Frostbite` | none |
| 36131 | Freeze | `Air: Healthleech`, `Water: Stuttering` | none |
| 36146-36169 | **Glaciate** | "ice racing over him ... an entombing block ... command that it should shatter" (36167-36169) | slain 36170 |

- **The kill is Freeze, Freeze, GLACIATE (F2 of `.claude/classes/magi.md`, "Kill routes")**: after two Freezes the target is frozen, and Glaciate kills him in one cast from a last reading of 4,128 (60%, 36065), 105 lines earlier; no row is shown after it. It is the frozen chain, not the fire chain. The fire chain (Burning, Blistered) ran 34710-35597 and never reached a conflagration: no Conflagrate, no Destroy text (search scope: 34641-36170, "command that he burn", "bar of bright"). His fire cure is the salve: "Ulvin takes some salve ... rubs it on his body" (34722, 34758) and an efreeti burning him again (34726).
- **Datum against `kb/CONFLICTS.md` #27/#31:** the kb says Glaciate is "damage, not an execute" (no figure; Tabethys herself says "glaciate-kills-them-in-one range"). This log is one instance of a kill from a last reading of 60% with two freeze echoes after it. SINGLE; the unmeasured part is his health at the cast. UNVERIFIED as an execute threshold.
- **Other afflictions on him by the end** (her echoes): asthma, paralysis, sensitivity, healthleech, stuttering, frostbite, anorexia, brokenrightleg, left leg crack (34677).

## 3. Forks vs other 2026-12-17 Magi pages

- Belaziel (`2026-12-17_tabethys_magi-vs-dragon_win_u7UW34N2.md`): fire loop to a conflagration, DESTROY at a low reading. Here: the same loop, but the conflagration never came (his salve and the efreeti), so she changed to the water route (Mudslide 36004, Emanation Water 36064, Freeze x2, Glaciate). A route change after a long fire loop that fails.
- Naytorlin page: a Glaciate that failed ("cannot take hold", Naytorlin 845) because the freeze was cured; here Freeze was cast twice in a row (36104, 36131) and the kill followed at once.

## 4. What he did to her, and her defence

- **His package:** Sever (limb, 28.1% damage lines, 34652, 34873, 34999), Unweave (-717 at 34693; "weave of your physical form unravelling" -602, -852, 34924, 35033), Lightbind ("chains of light" that stop her walking, 34913-34975, dissipate 35149), Overhand (35712), Radiate (35042, which threw her off the jaguar: "Ulvin's attack rebounds off your magical shield"). Paralysis arrives with almost every hit (16 `Preparation: Paralysis` rows in the range, UNCHECKED).
- **Her health:** low 4,041 (34696, after Unweave -717); 4,539 (35995) and 4,539 (36023) in the Mudslide round; 5,749 at the kill (36082-36166).
- **Cure order and habits:** magnesium for paralysis again and again (34669, 34698, 34783, 34898, 34950, 35058), aurum for clumsiness and asthma (34646, 35030, both texts shown), plumbum for the mind (34734, 34992), potash "health and mana replenished" (34704, 35004), malachite smoke between casts, tree tattoo (34902), "ELEMENTAL BULWARK ME" plus TOUCH SHIELD (35471) which shows "A hulking stoneback ... magical shield" (35474), a rebounding aura re-raised each time it falls (34837, 35080, 35426, 35592, 35831, 36124), and a queued STAND ... VAULT onto the phantom jaguar after each Radiate or Unweave (34845, 35068).
- **Mounted-escape attempt that failed:** `STAND|NW|STAND|W|STAND|N` three times (34911, 34969) was stopped by Lightbind ("The chains of light that bind you sharply constrict, halting your progress", 34913, 34954, 34971). She stayed and fought instead.

## 5. Lessons

1. COPY (SINGLE): when the conflagration will not stay on a salving target, stop the fire loop after a few rounds, strip the water side (Mudslide, Emanation Water) and finish with Freeze, Freeze, Glaciate: the kill landed with her health in the 5,000s. Our `vv` water route matches this order (`.claude/classes/magi.md`, "Alternative Kill: Water/Glaciate").
2. BEAT: she cast Fulminate for asthma three times (34850, 35651, 35953) and aurum, a cure of asthma (`kb/afflictions/catalog.md:20`), follows the first (34863); a fourth Fulminate (35751) gave healthleech only. A routine that switches to the freeze chain after the first cured asthma would reach Glaciate sooner. UNVERIFIED: how many rounds she gained.
3. AVOID: queued walk lines (`STAND|NW|STAND|W|STAND|N`) while Lightbound: three attempts were stopped by the chains (34911-34975). UNVERIFIED what they cost.

Open: Ulvin's maximum health and the exact health at the Glaciate (no row); the Apostate segments of this file (Kalys) are another job's.
