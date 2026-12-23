---
topic: achaea-lore-index
confidence: mixed (tagged per claim: HELP, WEB, WIKI, EVENT POST)
sources:
  - 'HELP 1.26 "Intro to Lore", 16 "History", 16.3 "The History of the Seleucarian Empire", 16.7 "The Year 200 Celebrations", 16.8 "The Coming of the Morning Star", 16.9 "The First Guildmasters"'
  - 'HELP 11.8.x (the departed gods): 11.8.1, 11.8.5, 11.8.18, 11.8.26'
  - kb/raw/lore/web/history_mythos.txt
  - kb/raw/lore/web/history_mortal-races.txt
  - kb/raw/lore/web/history_black-wave.txt
  - kb/raw/lore/web/history_fall-of-seleucar.txt
  - kb/raw/lore/web/history_wars-of-succession.txt
  - kb/raw/lore/wiki/Seleucarian_Empire.wiki
  - kb/lore/dating-points.tsv
last_verified: 2026-12-15
---

# Achaea lore: what to know first

Why this exists (the maintainer, 2026-12-15): "learn the history of achaea so you understand the background and lore". Lore
does not change a mechanic. It explains names (denizens, gods, boons, cities), who is the enemy and why. Read this page, then the
page of the subject. Nothing here is a game mechanic unless it says CONFIRMED elsewhere in `kb/`.

**Tags.** HELP = the game's own help text, captured live 2026-12-15; cited by scroll number and title (each scroll is a file in `kb/raw/help/`, index `kb/help/INDEX.md`). WEB = the pages of achaea.com
(`kb/raw/lore/web/`). WIKI = wiki.achaea.com raw wikitext (`kb/raw/lore/wiki/`; undated, can lag the game). EVENT POST = a post of the
public Events board (`kb/raw/lore/events/`). **Every account is told by someone**: HELP 1.26 says to ask who recorded an event and
what they believed. The Mythos is told by a historian who writes "without any trace of heresy" (WEB mythos); the Worldreaver Saga is a
set of in-character letters; Events posts are anonymous in-character narration. The Mhaldor pages are partisan for Evil.

## What to know first (one page)

1. **Two creations.** Ayar made Creation (planes, Elder Gods, the Aldar) and a twin realm of pure Chaos. He split himself into Ayar and
   Proteus; after the Chaos Wars they rejoined as **Sarapis, the Logos** (WEB mythos), who **departed Creation in 613 AF** (HELP 11.8.26).
   Maya, the Great Mother, had held "the mantle of Supreme Creator of Achaea" since 395 AF (HELP 11.8.18).
2. **Humans are children of Chaos.** An "Unnamable Horror" from outside violated the Aldar Maya; her twins were the first humans, and
   the "spark of Chaos" in them is said to give creativity and drive. (WEB mythos; in-character, the historian's view)
3. **The great war.** Three Elder Gods (Lorielan, Khalas, Agatheis) rebelled with demons (Pazuzu), crystal beings, elementals, undead
   and the traitor Aldar Han-Silnar; the War of Humanity at Nishnatoba was won only when Han-Tolneth arrived on dragons. Lorielan was
   banished to the Crystal plane and rules it as the Jade Empress. (WEB mythos)
4. **Order of ages, in brief.** Mythos (Gods, Aldar) -> the first humans and the cities Ashtan and Shallam -> the **Seleucarian
   Empire** (Nicator, the White Wave, the Black Wave of the Tsol'teth) -> the Wars of Succession -> the **Fall of Seleucar = year 0 AF**
   (the Sapient League storms the city on the 21st of Ero, HELP 16.7; the monsters of the Black Wave then break out of the Vashnar
   Mountains and the continent is split, WEB fall-of-seleucar) -> the modern cities and the Gods' Orders. (WEB mortal-races; HELP 16.3; WIKI Seleucarian_Empire, Tsol_teth; only the AF part is dated)
5. **AF means "After the Fall"** (of the Seleucarian Empire). HELP 1.26: "AF: After the Fall, the dating system used for Achaean
   history"; HELP 14.12 says "the Year 1000 following the Empire's Fall". The page "The Fall of Seleucar" dates a witness
   statement "the Twenty-Third Year After the Fall of the Seleucarian Empire" (WEB fall-of-seleucar). Events before
   it are "BF" (WIKI Infernals_Guild: "c. 400 BF"). The Worldreaver Saga letters are dated 608 and 609 AF
   (`kb/raw/lore/web/history_the-worldreaver-saga.txt`).
6. **It is 1021 AF** (posts of 2026-12-11 and 2026-12-14 say "in the year 1021 AF"). Year 1000 began on 2026-03-16 by the formula below
   (HELP 1.26, "During the celebrations of Year 1000, hundreds of memories were revealed").
7. **Mhaldor and Sartan** are the home of this player: `mhaldor-and-legates.md`. Sartan is Shaitan and Apollyon fused (HELP 11.7.14).
8. **The Mnemosyne** (the wade) is the river through the ruins of Seleucar; Lorielan made its depths hold memories: `mnemosyne-and-foes.md`.
9. **The Gods** are in `gods.md`: 17 Pantheon gods plus Tlalaiad (HELP 11.7), and 30 departed. Most of the dead fell to Bal'met in
   610-613 AF (HELP 11.8.x). Artemis and Lupus died in 844 AF (HELP 11.8.30, 11.8.31).
10. **Where to read more in the game** (HELP 1.26): `HELP HISTORY`, `HELP MYTHOS`, `HELP SELEUCAR`, `HELP MODERNHISTORY`, `HELP LIBRARIES`,
    `READNEWS EVENTS <n>`, `SEARCHNEWS`, `MEMORY REMINISCE`, `MEMORY LIST` (at the Crown of Uphimmin).

## Dating: the AF calendar and a proven year conversion

**Calendar (CONFIRMED by the dated posts).** 12 months of 25 days, 300 days a year; the month order that the posts fit is Sarapin,
Daedalan, Aeguary, Miraman, Scarlatan, Ero, Valnuary, Lupar, Phaestian, Chronos, Glacian, Mayan. One game day is 3606.9 real seconds
(about one real hour), so **one AF year is 12.52 real days**.

**Formula.** `AF year = 1000 + (t - 2026-03-16 04:28 UTC) / 12.52 days` (the month and day follow from the fraction). Derived by least
squares from 54 posts of 2026-10-19 to 2026-12-14 (`dating-points.tsv`, group A: each post carries its real time and an in-game date
"Penned ... on the Nth of <month>, in the year <Y> AF"). **Check:** the fit leaves rms 0.34 game days, worst 1.08 game days (about
one real hour). Run `python -B tools/kb_lore_dating.py --check` (CI step `lore-dating`); `--year N` and `--when YYYY-MM-DD` convert.
Year starts from the formula: 1000 AF on 2026-03-16, 1021 AF on 2026-12-04, **1022 AF on 2026-12-16 17:06 UTC**.

**Backward extrapolation (not part of the fit).** Five Events posts of 2002-2005 carry `date_ingame` (301 AF to 396 AF). The
formula puts them within -15.5 to -2.2 real days of their real dates, so the rate held for 24 real years (700 AF years) to within
a post's delay. A year before 2002 is not checked. Real years: 301 AF = March 2002, 396 AF = July 2005, 610 AF (Bal'met) = Nov 2012
(Events 395 on 2012-11-08, 418 on 2012-12-19).

**Not proven:** the AF year of the game's opening in 1997 (the formula gives about year 170; no post says it).

## Timeline

Years are AF unless marked. "Ev." = Events board post id. A year with only a source from the WIKI can lag the game.

| Year | Event | Source |
|---|---|---|
| (before time) | Ayar creates the Elder Gods and the Aldar; Proteus splits from Ayar | WEB mythos |
| (age of legends) | Maya, the Unnamable Horror, the human twins Callisto and Sinope; the Offspring; Ceylon | WEB mythos, WEB mortal-races |
| (age of legends) | The War of Humanity at Nishnatoba; the Tribunal; the Chaos Wars; Sarapis; the Garden of the Gods is built; the Celani | WEB mythos |
| (age of legends) | Glanos and Sahart found Ashtan and Shallam, who fight for about a millennium in three cycles | WEB mortal-races |
| (before 0) | Nicator founds the Seleucarian Empire; the White Wave; the Black Wave of the Tsol'teth; Wars of Succession (about 400 BF) | WIKI Seleucarian_Empire, Tsol_teth, Infernals_Guild |
| (BF, no year given) | Nicator dies; 12 years later the Black Wave of the Tsol'teth strikes from the Underrealm under Emperor Piraeus and is turned back; four centuries on the Wars of Succession (Catarin deSangre against Castomira Brangwin; about 400 BF per the WIKI) | WEB black-wave, wars-of-succession (foreword: "four hundred years after the founding"); WIKI Infernals_Guild |
| 0 | The Fall of the Seleucarian Empire: the Sapient League storms Seleucar on the 21st of Ero after about 800 years of empire; the Man in Grey; the Black Wave's monsters come out of the mountains, the continents split, the Dark Age follows | HELP 16.7; WEB fall-of-seleucar |
| about 200 | The Church (founded by Imithia, with the Priests and the Paladins) is at its height; it is now defunct | HELP 16.4 |
| 208 | The Coming of the Morning Star: the star Ethian and the pit Abbadon destroy each other; Aurora and Apollyon are born | HELP 16.8 |
| 217-219 | First Shrine War: Ashtan against the Church | WIKI Shrine_Wars |
| 224, 230 | Sartan proclaims the Deathknights; the Infernals guild is formally founded in Ashtan | WIKI Infernals_Guild |
| 261 | Pentharian ascends (mortal Maran La'Saen) | HELP 11.5; WIKI god_Pentharian |
| about 290-300 | Second Shrine War: the Sartai against the Divine Alliance | WIKI Shrine_Wars |
| 300 | The Infernals declare war on Ashtan; Ashtan razes the Iron Citadel | WIKI Infernals_Guild |
| 301 | The Maldaathi guild is founded with Kaelin as first guildmaster (HELP 16.9). Sartan is freed; Baelgrim Fortress; Mhaldor founded by the knight Kaelin; Sartan first patron (the Infernals page says "two years later", i.e. 302: UNRESOLVED) | WIKI Mhaldor, Infernals_Guild; Ev. 57, 60 (301 AF) |
| about 326 | Sartan binds the child-God Pandemonium beneath Mhaldor: the War of the Divine Child | WIKI Sartan |
| 339 | Mhaldorian ritualists summon a Leviathan; its corpse becomes the bridge over the Gruu'n Chasm | WIKI Leviathan |
| 379 | The Vertani arrive through a portal; the Vertani War | WIKI Vertani |
| 380 | The birth of Keresis (Ev. 142) | EVENT POST |
| 395 | Sarapis merges Makali and Maya into Maya, the Great Mother, and gives her the mantle of Supreme Creator | HELP 11.8.18 |
| 396 | Sartan is split into Shaitan and Apollyon, with Keresis (Ev. 172, 2005) | WIKI Sartan; EVENT POST |
| 433 | The Mhaldorian Cathedral ("Black Basilica") is built | WIKI Mhaldor |
| 594 | Keresis becomes the patron of Mhaldor | WIKI Mhaldor |
| 610-613 | The Saga of the Worldreaver: the ormyrr and Dala'myrr summon Bal'met (610); Daedalus, Matsuhama, Miramar, Hermes and Kastalia die (610); Selene, Pentharian die; Apollyon is slain by Pentharian and Shaitan becomes Sartan again; Maya raises the demigods (611); Shallam is ravaged (612); Aeon sends Aurora forward to slay Bal'met; Sarapis departs (613). Mhaldor helped the ormyrr | HELP 11.8.x, 16.12; WEB saga; WIKI Sartan, Mhaldor; Ev. 395, 402, 418 |
| 668 | The Maldaathi Knights end; the House of the Dread Legates is founded | WIKI Infernals_Guild, Dread_Legates (no HELP scroll gives the year) |
| 715 | Thoth is slain by Prince Slith | HELP 11.8.29 (the year: WIKI god_Thoth) |
| 728 | Tlalaiad is born of the Tsol'teth | HELP 11.7.20 |
| 844 | Lupus and Artemis die in a duel | HELP 11.8.30, 11.8.31 |
| 1000 | Year 1000: memories revealed across Achaea; Lorielan makes the Mnemosyne hold memory | HELP 1.26, 14.12, 16.3 |
| 1021 | Now (posts of 2026-12-11 and later) | EVENT POST (news posts, `dating-points.tsv`) |

## Gaps (stated openly)

- Read in full: HELP 11 (all), 16.4 to 16.9, the six HELP texts named in the page sources, and the Worldreaver Saga only in part. The
  three web history parts (black-wave, wars-of-succession, fall-of-seleucar) are filed but only read in part (headings, the
  siege and the aftermath chapters of the Fall, the end of the Black Wave); the Wars of Succession were read only to the foreword.
- Not in any of the 1,294 HELP scrolls: Osterrych, Nemuritoaure, the Pentad (see `mnemosyne-and-foes.md`).
- The wiki has no Timeline page; the table is assembled, not copied. Wiki dates can lag the game (its Tyranni list ends at 983 AF).
- The Mythos gives no years; "ages", "hundreds of years" and "seven years" only. No source states the year of the Black Wave
  or of the founding of Seleucar in BF terms; the Empire lasted "nigh on 800 years" (HELP 16.7).
