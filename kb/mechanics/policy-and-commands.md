# Policy, asking commands and CONFIG, from the game's HELP

Source: the HELP scrolls captured live 2026-12-15. Each row names its scroll number `N`; the verbatim text is
`kb/raw/help/N_*.txt` (index: `kb/help/INDEX.md`). Confidence: HELP (the game's own text, 2026-12-15). Quotes are
exact; everything else is a short paraphrase. This page states what the scrolls say. It gives no verdict on how staff
apply a rule and is not legal advice. 

Code paths: `A/` = `src_new/scripts/levi_ataxia/levi/ataxia/`, `L/` = `src_new/scripts/levi_ataxia/levi/levi_scripts/`,
`AL/` = `src_new/aliases/levi_ataxia/for_levi/levi_062424/`.

## 1. Policy

### 1.1 Triggers, automation, AFK (read these first)

| Scroll | What it says |
|---|---|
| 15.8 | "Triggers and automation are allowed in most cases as long as they are not used for gaining gold or experience, or avoiding your timeout, whether you are AFK or not." |
| 15.8 | Not allowed: "Auto ratting, auto fishing, auto questing, auto prospecting, auto hunting, (and auto pretty much everything else). This is any activity: 1) that you automate via triggers, and 2) that you use to gain gold or experience. 3) actions taken on command: Examples include triggered blocking on command, using line of sight attacks, beckoning, or any other triggered response which can be ordered by someone else to force others to carry out a game action. This is considered playing for someone else and is no longer permitted." |
| 15.8 | "Basically, if you can walk away from your computer and your character will go on without you, there's a problem." |
| 15.8 | "Auto anything is a very serious violation of our rules punishable by permanent destruction or permanent shrubbing of the relevant adventurer." |
| 15.8 | Allowed: "Auto targetting (targetting off someone else's calls) is permitted." |
| 15.8 | Talking about triggers: "Keep such talk private whenever possible, rather than on public channels." (an IC-atmosphere rule) |
| 15.10 (HELP AFK) | "There is no strict rule when it comes to players being AFK." and "This does not preclude the strict rules outlined in HELP TRIGGERS." |
| 15.10 | "Should you die, get robbed, and/or lose experience due to your triggers keeping you online while AFK, you will not be compensated for these losses." |
| 19.1 (HELP TIMEOUT) | "You should not change your timeout in order to accomodate going AFK (away from keyboard). You should also not set a trigger to prevent yourself from being timed out if you are not actively playing." Also: "Autoreconnect options on your client could also cause a lot of trouble for you." Command: `CONFIG TIMEOUT <#>` (minutes). |
| 15.1 item 8 | "Triggers or any sort of automation may not be used to generate gold or experience." |
| 15.3 | Lists "AFK" and "AUTO" among "A FEW MORE THINGS NOT TO DO" ("Other very serious things"). |
| 15.15 | Two lines drawn "under any circumstances", penalised "similar to other automated activity as outlined in HELP AUTOMATION": (a) "Controlling other clients via issued commands" (auto targetting still permitted; "Automating the actions of another character is not": triggered blocking on command, line of sight attacks, beckoning); (b) "Using out of character/out of game channels to pass large amounts of relevant real time information"; also "sending so much information that you require it to be gagged by others ... falls under unacceptable levels of automated information relaying" and "Clans built for the purposes of mass information reporting are not allowed." |
| 15.7 | Spam includes item 4, SYSTEM MESSAGING: "If you are sending so much information to a clan or party that you require it to be gagged by others, to the point where anyone without your gags is getting unbearably spammed." |
| 15.17 | Penalty ladder under the heading "AFK Auto-generation" ("Being AFK while automatically generating goods, information, gold, fish, rats, herbs, etc."): 1st warning ("if obviously new", remove generated goods); 2nd 7 day shrub; 3rd 30 day shrub; 4th+ 180 day shrub to permanent. Notes: an offence within 6 months of a previous one escalates; "The warning in any penalty progression may be bypassed if a player has been previously warned about the policy on any of their other characters." |
| 15.6 / 2.12 | Reflexes: "This is always and only a client function, whatever client you may be using ... please, don't go talking about clients, and setting up triggers, and things like that in any public way in Achaea." |
| 3.6 | Custom emotes "are not to be used in combat ... Use of emotes for combat messages, or to obfuscate offensive or defensive actions is not allowed." |
| 19.3 | The scroll names Mudlet, and the player systems Legacy, Orion and WunderSys, as playable options ("a player-created GUI + full system that works with server-side curing"). |

### 1.2 Characters, multiplaying, sharing

| Scroll | Rule |
|---|---|
| 15.3.2 | "Multiplaying, which is having more than one character logged in at once, in Achaea is strictly forbidden." "The punishment ... can be quite severe, often involving permanent loss of one or more of the characters involved." |
| 15.3.1 | Alts are allowed; "no adventurer may ever help any other adventurer of yours in ANY WAY" (no item or gold transfer, "passing along" of information, voting, favouring). The one exception is credits bought with money (15.3, 19.4.1). |
| 15.3.3 | "Do not give permission to anyone else to log on to your character, ever!" "This also includes automation to allow someone else to control your character, this is another form of character sharing". Selling or transferring a character is "strictly prohibited". |
| 15.3.4 | Cross-character accountability: penalties escalate across all your characters; a "throwaway alt" can affect the main. |
| 15.17 | Multiplaying with no interaction: warning, 3 day disfavour, 3 day shrub, then 7/30/90/180/365 days. Seconds abuse: warning + deletion of shared goods, 30 day shrub, 365 day shrub, permanent. Character sharing: "Permanently shrub the character that was shared/given away." |
| 15.3.5 / 19.2 | Inactivity deletion by hours played: under 1 h 30 days, under 10 h 90, under 30 h 360, under 100 h 720; over 100 h played or any purchase of credits or lessons: never. Mail warning 7 days before. |
| 6.8.3 | "It is always forbidden to buy or sell adventurers, persons or people ... Buying or selling services is fine", but say "services, not a person" every time. |

### 1.3 Bugs, loopholes, real money

| Scroll | Rule |
|---|---|
| 19.5 "Bug Abuse" | "If you have found a way to generate huge amounts of gold or experience by entering a single command over and over ... then you have probably encountered a bug. Please err on the side of caution and report possible bugs, and refrain from exploiting the ones that have not yet been fixed. See HELP HONOUR." Report with BUG, TYPO, IDEA, HELPBUG, CLIENTBUG, DUNGEONBUG (Mnemosyne/wading), GEARBUG, QUESTBUG. |
| 15.5 | Not honourable: "taking advantage of bugs or loopholes", multiplaying, "quitting, entering the newsroom or the editor to avoid attack or theft" (QQ). Penalty ladder QQ from combat/theft (15.17): warning, 1 day tdf, 3 day tdf, 7+ day shrub. |
| 15.4.2 | Scam protection covers "100% in-game deals that we can verify. We cannot enforce agreements between players that feature OOC goods. This includes artwork and scripts." Illusions or hypnosis about credits: "will almost certainly result in permanent loss of your character". |
| none | No scroll in the capture forbids or permits selling gold, items or services for real money by name. Nearest: 15.3.3 and 6.8.3 (characters, persons), 15.4.2 (OOC goods are outside scam protection), 19.4 (credits bought with real money). UNVERIFIED beyond that: the Terms of Service (15.1.1, http://www.achaea.com/tos) were not captured. |

### 1.4 Harassment, language, illusions, griefing

| Scroll | Rule |
|---|---|
| 15.9 | "Harassment is not tolerated ... The determination of harassment is based on our judgement alone", incl. "the mention of real-world information such as name, city". Use IGNORE first, then ISSUE. Accusing someone of rape in public: "we will shrub people who do this". |
| 3.15 | IGNORE blocks says, tells, messages, emotes, clan tells, party tells, yells, shouts, mail; not city tells, house tells, news. "Attempting to continue contact with someone you have ignored puts you at risk of breaching Achaea's harassment policies." Changeable about once per Achaean day. |
| 15.17 | Harassment: an IGNORE "must be in place before a charge"; warning, 30 d, 180 d, 365 d to permanent. Language: PG13; discriminatory language 30 d, 90 d, 180 d to permanent shrub. |
| 15.11 | Obscene language only to people who want it; "do not use discriminatory language ... AT ALL". Applies to warcries, mottoes, titles. |
| 15.13 | Forbidden illusions: about immortals/staff, game-wide announcements, credit transfers, "illusions falsely portraying the actions of an unaffiliated person", "OOC system messages (like queue or curing system messages.)". "No illusion should be able to use bold white, which is colour 15". Allowed: mimic gold, tells, afflictions, defences. |
| 15.14 | Griefing is "never" permitted. Eight factors: no RP reason for attacks; not accepting a loss; not stopping "winning"; repeated attacks for one event; attacking people far below your might; kill squads; kill rooms; fishing for fights. |
| 15.6 / 15.7 | RP expected in public venues (shouts, news, city/house/order/market/party/army channels). Spam: repetition, advertising, flooding, system messaging. OOC advertising "utterly forbidden" (15.7.1). |

### 1.5 PK, marks, infamy, open PK, theft

15.4, "The Guidelines" (numbers are the scroll's):

- 1: "There must be a justifiable role-play reason for every attack and death." Org membership alone, or "my character is a psycho killer", is not one.
- 2, 3: enlisted soldiers can be attacked by a hostile raiding party in their own city (rank 3+ in pursuit of a sanction; any rank during a sanctioned raid).
- 4: conquest zones (room line "The clash and clamour of battle ring out around you.") and treacherous planes: "FREE PK ... attacked by anyone, for any reason - or no reason at all"; no spillover.
- 5, 7: Infamous status, and membership of the Quisalis, Ivory Mark or the Dauntless, is reason for those orgs and other Infamous to attack at any time. 5.20: "Infamous people are -only- open PK to members of the Mark, Dauntless, and other Infamous people."
- 6: a character marked "thief" on HONOURS is OPEN PK to everyone; the thief cannot hire a mark for it.
- 8-18: elemental factions on their plane; forest enemies (only with forest defences active); caravans; allies defending territory after one warning; defending others is cause for later retaliation; org territory defence incl. "the defendable location immediately outside a city entrance"; org theft is open PK to the org; totems and vines are not a reason; at sea anyone can be attacked, only captains can hire on captains; vines only if actively aiding a PK engagement.
- Exceptions: legion mining conflict stays in the legion system; "It is not appropriate to counter-retaliate in a circular manner."
- Retribution: "within a reasonable time frame"; the ISSUE system is "a last resort"; "one true-kill (a kill, a starburst, then a second kill to true death) is not considered egregious". Added in the capture of 2026-12-16 (`kb/raw/help/15.4_player-killing-pk-or-pvp@2026-12-16.txt`, SOURCE): "NOTE: This does not mean you, as the killer, have carte blanche to kill everyone once or break the rules once with each individual other character. Patterns of behaviour will be punished even for \"single\" kills." "one revenge kill per genuine engagement is all that is permitted" (cause counting); an engagement ends after "a non-trivial amount of time".
- Infamy 5.20: gained by offensive abilities against adventurers (once per 24 h per individual), defiling shrines, killing city guards, theft (every attempt), exterminating/vivifying; lost over time (faster online), by death to adventurers or guards. INDEMNIFY <person> (IDM) for half an Achaean day: no Infamy for them for attacking you. Not gained in arenas or xp-loss-off events. 5.20.1 has the decay.
- Theft 15.4.1: you may steal from anyone "except": under 21 unless infamous; arena; worldgame events; no forcing curatives into containers except for combat; "You may not attack or hinder a player for the purpose of theft" (no stripping defences except selfishness, no blocking or moving). Stolen goods go to Jaguar fences (15.4.4): silent auction 50 days, buyout window 25 days, thief gets a chit. Victim "can fight back".
- 15.17 PK offences: warning, 3 d tdf + xp removal, 7 d tdf + xp removal, 3 d shrub, 7+ d shrub.
- 15.4.3: denizen defenders must warn first; "Pursuit is not permitted."
- 1.6: killing young adventurers "is frowned upon".

## 2. Commands that only ask the game

"Ours" = a `send` we found by grep over `src_new` (not `src_new/tests`), 2026-12-15. Scope of the negative: `src_new/scripts`, `aliases`, `triggers`.
Not in this capture at all (0 hits): a command named COOLDOWNS and "IH DECAY". `IH` itself is 2.9 / 4.1. UNVERIFIED whether they exist; run `/ask-the-game`.

| Command | Answers | Scroll | Ours |
|---|---|---|---|
| `CURING STATUS` | state of server-side curing | 13.7.8 (help curingsystem) | `A/basher/018_Hidden_Health.lua:240` |
| `CURING PRIORITY LIST`, `CURING PRIORITY DEFENCE LIST`, `CURING PREDICTIONS`, `CURING QUEUE LIST` | affliction cure order, defence upkeep order, predicted afflictions, manual cure queue | 13.7.8 | PRIORITY LIST: `A/ataxia/002_Prio_Management.lua:581`. The others: no send found |
| `CURINGSET LIST` | the curingsets | 13.7.8 | `A/ataxia/009_Curingset_State.lua:186` |
| `WADE STATUS` | current run: affixes, wave, objective, ripple, lives, rerolls, pending tailoring, invasion | 14.12 | `A/mnemosyne/004_Parsers.lua:1163`, `:3020`; `A/mnemosyne/022_Wade_Stones.lua:456` |
| `BOON OPTIONS`, `BOON CONTEMPLATE <name or #>`, `BOON CLAIMED` | offered boons; one boon; boons held | 14.12 | CONTEMPLATE `A/mnemosyne/004_Parsers.lua:3462`; CLAIMED `A/mnemosyne/008_Explorer.lua:3912`; OPTIONS: no send found |
| `GOLDCAP` | progress toward the monthly gold throttle (5.24) | 5.24 | no send found |
| `DEF`, `DEFENCES BRIEF`, `DEFENCE LIST`, `DEFENCE SHOW <defence>` | defences on you; all defences; one defence | 4.3, 13.2 | `send("def")` at `A/mnemosyne/019_Go_Wade.lua:179`; LIST/SHOW: no send found |
| `AFFLICTION LIST`, `AFFLICTION SHOW <aff>`, `WHATCURES <aff>` | the cure tables and one affliction's record | 13.7.2 | on demand by `kbcapture afflictions`, `AL/configs/025_KB_Capture.lua:18` |
| `DIAGNOSE` / `DIAG` (bal/eq) | your afflictions | 4.1 | `A/basher/001_Bashing_Functions.lua:1724`, `:1780`; `A/mnemosyne/009_Swarm_Tactics.lua:6609`, `:6872`; `A/update_stuff/001_ataxia_Players_Update.lua:151` |
| `STAT` (or `SHOW STAT`) | hunger, rest, warcry/motto, statistics | 4.1, 2.9 | `A/misc_scripts/022_Horn_Of_Plenty.lua:454`, `:580`; `A/mnemosyne/011_Bonuses.lua:549`; `A/mnemosyne/020_Wade_Log.lua:637` |
| `SCORE [FULL / VITALS / RESOURCES / ORG / ABOUT / LICENCES / LANGUAGES / STAT]`, `QSC` | sections of SCORE (4.1.1); `CONFIG SCORESHOW` picks the default | 4.1.1 | no send found |
| `SHOW <AB, AGE, FATIGUE, GOLD, HUNGER, IH, II, LESSONS, PORTALS, RAGE, RIFT, SKILLS ...>` | one command for all of these; `SHOW RAGE` = battlerage levels, `SHOW LESSONS LEFT IN <skill>` has no other source | 4.1 | no send found |
| `INFO HERE` (`IH`), `INFO INV` (`II`) | item ids in the room, in your inventory | 2.9 | `ii corpse`, `ii stone`, `ii paragon`, `ii armour`: `A/class_things/005_Alchemist_Extispicy.lua:82`, `A/misc_scripts/022_Horn_Of_Plenty.lua:326`, `A/mnemosyne/022_Wade_Stones.lua:294`, `L/gear_system/002_Armour_Paragons.lua:465`, `L/gear_system/003_Runeblade_Empower.lua:224`; `ih`: no send found |
| `AB <skill>`, `AB <skill> <ab>`; `ABADMIN SHOW/LIST` | abilities; one ability (syntax proposals: 19.5) | 4.1, 2.9, 19.5 | `kbcapture abilities`, `AL/configs/025_KB_Capture.lua:19` |
| `ARTEFACT LIST [type]`, `ARTEFACT POWER LIST`, `ARTSEARCH <artefact>` | your artefacts; powers; the artefact helps | 19.10.1 | `L/item_catalog/003_Item_Catalog_Functions.lua:188`; `A/misc_scripts/033_Artefacts.lua:302` |
| `HONOURS <name>`, `CONSIDER <target>` | public data of a person; might and toughness | 2.9, 4.16 | `A/ataxia_ndb/006_ataxiaNDB_Success.lua:117`, `:188`; `A/basher/001_Bashing_Functions.lua:3764` |
| `WHO B`, `QW`, `WHO HERE`, `CWHO`, `PWHO`, `MARKWHO`, `SPARWHO` | who is online, by group | 2.11 | `who b`: `L/locate_relay/001_Locate_System.lua:53` |
| `QUEUE LIST` | the server-side queue (max ten entries across all queue types; types Eq, Bal, Eqbal, Class, Ship, Para, Unbound, Stun, Free, Freestand, Full, or flags e b c s p w u t with `!`) | 4.6.1 | no send found |
| `PENALTIES`, `PORTALS`, `UPCOMING`, `REMINDER LIST`, `DATE`, `TIME`, `TALISMAN LIST/PIECES/INFO/POWERS`, `FENCE STATUS BIDS` | penalties on you; newbie rescues; scheduled events; reminders; Achaean date; talisman state; fence bids | 4.2, 2.9, 18.2, 19.24, 15.4.4 | TALISMAN LIST/PIECES/INFO: `A/misc_scripts/049_Talismans.lua` (own README); the rest: no send found |

Setters our code sends (not asks): `CURING PREDICT <aff>` (13.7.8; `A/004_Aff_gains_losses.lua:131`, `:364`, `:499`), `CURINGSET SWITCH` (`A/ataxia/002_Prio_Management.lua:604`).

## 3. CONFIG options that touch a client

HELP names these (scroll): PROMPT (4.11.1), PAGELENGTH (4.11.2), TIMEOUT (19.1), MXP ON (19.20), COLOUR (1.7, 4.11), USEQUEUEING and SHOWQUEUEALERTS (4.6.1), RAGEMSG (9.61: GAIN, ABCOOLDOWNS, GLOBALCOOLDOWNS), MAPSHOW ALL/LOCAL/NONE/WILDERNESS/ON/OFF (6.35), EMOTING (3.6), SCORESHOW (4.1.1), NEWSIGNORE (4.11.3), SCREENREADER ON (1.11.1), DEPRIVATION (5.15), plus `ANSI ON|OFF` (1.7). No scroll in the capture names SCREENWIDTH, WRAPWIDTH, ADVANCEDCURING, SEEBALANCES or COMMANDSEPARATOR (grep of the capture: 0 hits; only room-description advice mentions "screenwidth (80 characters)").

| Option | HELP says | Ours |
|---|---|---|
| `CONFIG PROMPT` | STATS = HM, ALL = HMEWR, OFF, CUSTOM with `*h *m *e *w *b *c *r *d *t *T *s *x ...`; flags e/x/b/d/k/c | `config prompt all`: `A/003_Install_System.lua:17` (install only) |
| `CONFIG PAGELENGTH <n>` | lines between MORE prompts | CONFIG and a bare CONFIG PAGELENGTH print the value (4.11.2; `kb/raw/live/config_2026-11-01.txt:10`). For Leviticus only: 200 and back to 60 around `ab terminus` (`A/class_things/002_Depthswalker.lua`), 250/30 around a locate (`L/locate_relay/001_Locate_System.lua`, `002_Locate_World.lua`). For every other player no send since 2026-12-24: `ataxia_readPages` (`A/misc_scripts/038_Own_Items.lua`) answers each page with `more` |
| `CONFIG USEQUEUEING`, `SHOWQUEUEALERTS` | server queue on/off; queue messages | `A/003_Install_System.lua:23`, `:36` |
| `CONFIG RAGEMSG` | bare = all three off; GAIN, ABCOOLDOWNS, GLOBALCOOLDOWNS can be on separately | `config ragemsg off` `A/003_Install_System.lua:33` (HELP shows the bare form, not `off`; UNVERIFIED that `off` is accepted) |
| `CONFIG MAPSHOW` | what the in-game map shows | `config mapshow off` at the start of a hunt, for Leviticus only since 2026-12-24 (`A/genrunning/003_Engaged_Disengage.lua`). An older version switched it off for everybody: `CONFIG MAPSHOW ON` puts it back |
| `CONFIG MXP ON`, `CONFIG TIMEOUT`, `CONFIG COLOUR`, `ANSI` | MXP; idle disconnect; colours 1-15 | none sent by us (grep) |
| SCREENWIDTH, WRAPWIDTH, ADVANCEDCURING, SEEBALANCES, COMMANDSEPARATOR | not in HELP | `config screenwidth 0` `A/003_Install_System.lua:18` and every login `A/login/001_Login_Function.lua:318`; `wrapwidth 0` `:24`; `advancedcuring on` `:22`; `commandseparator ;` `:35`; `seebalances yes` `A/login/001_Login_Function.lua:324` |

Other facts for a client: in-game aliases separate commands with "/" and need "//" when an item shortname such as `head/<person>` is used (2.10, 2.14). `SETTARGET`/`ST` sets the game's `tar` variable (2.10). Item shortnames `corpse/<person>`, `head/<person>`, `ench/<enchant>`, `stencil/<tattoo>`, `urn/`, `snake/`, `falcon/` (2.14). `CLEARQUEUE`, `QUEUE ADD/ADDCLEAR/ADDCLEARFULL/INSERT/PREPEND/REPLACE/REMOVE` (4.6.1). Curing scenarios (13.7.8 / "help curing scenarios"): up to 20 scenarios, 5 commands joined by "/", 15 afflictions in total, 10 in one scenario; `CURING REPORTING ON` echoes start and end. Curing commands HELP lists and our install does or does not send: BATCH, CLOTAT, USECLOT, FALLBACK, FOCUS, TREE, SCENARIO, PRIOAFF, HEALTHAFFSABOVE, KAIDOTRANSMUTE, USEVAULT, MOUNT.

## 4. GMCP

HELP 19.23 is the only scroll that says GMCP: "General MUD Telnet Protocol (GMCP) is a protocol used to send data from the game server to the player client." It names no module and no field, and points to http://nexus.ironrealms.com/GMCP (read 2026-12-15; not filed). So no module "that HELP names and src_new does not read" exists. For reference, `src_new` handles `Char.Vitals`, `Char.Items.*`, `Char.Defences.*`, `Char.Afflictions.*`, `Char.Name`, `Char.Skills.*`, `Char.StatusVars`, `Room.*`, `Comm.Channel.*`, `IRE.Target.Info`, `IRE.Time.*`, `IRE.Rift.*`, `Core.Goodbye`, and sends `Core.Supports.Add` for Comm.Channel, IRE.Display, IRE.Misc, IRE.Sound, IRE.Target. MXP (19.20) is off in our setup.

## 5. Contradictions with our docs

- **7% faster_eq artefact.** HELP 19.10.2: "An Offspring Talisman: 500 Credits ... faster_eq ... about 7%". `docs/artefacts-reference.md:109`, `kb/changes/2026-11-24_racial-artefact-bonuses.md:31` and `kb/mechanics/balance-and-queueing.md:36` call it "Circlet of the Wise". The capture has no "Circlet of the Wise" (grep, 0 hits). Same scroll also lists "An Aldar talisman: 1000 Credits ... about 15%" and (19.25.1, Tears shop) "A Sidhe diadem", none in `docs/artefacts-reference.md`. The Diadem x0.85 itself matches (19.10.2: "about 15%").
- **BOON REROLL.** Captured, and used by `mnem autopick` since v4.7.832 ([mnemosyne-boons.md](mnemosyne-boons.md), "Boon rerolls"). HELP 14.12 documents `BOON REROLL` ("discard your current set of options and reveal a new set"; one reroll per five ripples, up to three banked; the count is on `WADE STATUS`).
- **Not in our docs (new facts):** GOLDCAP (5.24: throttle from 350,000 to full at 450,000 gold per Achaean month, for denizen gold drops, fishing, seamonster, deepsea diving, voyages); queue limit ten entries across all queue types (4.6.1); WADE STILL totals 48 h pause, reset at every fifth ripple, 10 minute cooldown after abandon or death, three lives, `WADE SKIP` limits (14.12; the stones work is `A/mnemosyne/022_Wade_Stones.lua`).

## 6. Not read

Read in full: 15.1-15.19 (15.11.1, 15.12.1, 15.12.2 not), 19.1-19.3, 19.5, 19.6-19.9, 19.20, 19.23, 19.24, 2.9-2.14, 3.6, 3.15, 4.1-4.3, 4.6-4.7, 4.11, 4.20, 5.20, 5.24, 6.8.3, 14.12, 18.2, 18.8, `help curingsystem`. Skimmed: 19.10.1, 19.10.2, 19.4.1. Not read: 19.4 (credits detail), 19.10.3 to 19.10.46, 19.13, 19.25.x (promotions), 17.x, 3.1-3.5, 3.7.x channels, the other sections of 6, HELP BOUNTIES, CONTRACTS, MARKS, AUTOMATION, the Terms of Service. Live game not asked.
