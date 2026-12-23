# The fight log and its Keep / Delete / Share line

Two scripts, both in `src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/`:

| Script | What it is |
|---|---|
| `026_Fight_Log.lua` | The recorder (`ataxiaFight`): one file per PvP fight in `<profile>/fightlogs/`, and the wade record. Its header comment holds the row kinds and the start and stop rules. |
| `053_Fight_Share.lua` | The end-of-fight choices (`ataxiaFightShare`), the upload, the token and the list of shared pastes (the maintainer, 2026-12-17). |
| `src_new/tests/test_fight_share.lua` | Its tests. postHTTP and deleteHTTP are mocks; the API is never called. |
| `tools/fight_share_e2e.py` | The whole way with an INVENTED fight (the maintainer, 2026-12-18: "task the discord log generation system with fake data to ensure it works"): the real scripts over real HTTP to stand-ins of ada-young and Discord on this machine. 10 scenarios; `--qt` runs them over Qt's network code, `--show DIR` writes what a reader sees. A CI step |

## What the player sees

When a fight log is saved (not after a disconnect or a closed Mudlet), one line:
`(LEVI): [fight] FIGHT LOG -- Agathon W, 412 rows: [Keep] [Delete] [Share]`.

| Choice | Effect |
|---|---|
| Keep | Appends `# kept <time>` to the log. The file stays in `<profile>/fightlogs`. `tools/fightlog_import.py` files every log of that folder, kept or not: Keep is the mark, not a filter. |
| Delete | First click asks (`WAIT -- delete <file>? Click again within 10 s`); a second click within 10 s removes that one file. Refused for a name that is not a fight log, a file whose first row is not the fight header (a wade record never is), and the fight that is recording. |
| Share | Uploads a cleaned copy to ada-young.com and prints the returned URL as a link with a `[delete]` link. Nothing is sent without the click. |

**Cleaned** = the rows of kind `|` (game line) and `P` (prompt), each with its time. No header, no `>` commands, no
`+tar`/`-tar` beliefs, no `+aff`/`+def`, no `L`/`S`/`R` rows, no `#` notes. **The fight recorder keeps chat rows in the log on the player's disk** (party, tells, city, says), unlike the wade record; the copy filed in
`kb/raw/logs/ours` has none (`tools/fightlog_import.py` runs `tools/chat_filter.py`, the Python port of these rules, and writes `# chat rows removed: N`;
gate `tools/check_chat_in_raw.py`; `docs/adrs/003-chat-out-of-raw-logs.md`). Two layers take it out of the upload. **First, the mark:** the
recorder listens to GMCP `Comm.Channel.Text` and writes a `C <channel>` row (no words) before each game row that is a piece of the message,
by the wade record's own test (`belongs`: the row's letters are inside the message's; a short last piece after a marked row too; a prompt only
when it is 12 letters or more); a message that arrives after its first rows marks the rows still in memory (3 s). The words are kept in
memory for 5 s and never written to a mark. `S.clean` drops every row after a `C`. **Second, the heuristic, which FAILS CLOSED:** a row that opens with `(`, holds a
quote, or has a word of speech (say, tell, shout, whisper, ask, ...) goes; so do the words of a quote that goes on (until a row closes it, at most `S.QUOTE_MAX` = 60 rows, a prompt between
the pieces does not close it) or that follow a line ending in a comma (`S.COMMA_MAX` = 6 rows, ended by a prompt), and the speaker alone on the row before.
**The game's answers to OUR OWN configuration go, one rule for each family** (`S.OURS`, found by running the filter over all 26 logs of
`kb/raw/logs/ours`: the plan the maintainer plays is not published): the *queue* (`[System]` queue and command rows, `X was added to your <q> queue.`),
*curing and parry* (`You will now cure using the <set> set.`, `You have set the '<x>' defence|affliction to the N priority.`, `You may not set a
priority`, `All your <x> priorities have been reset`, `Now prioritising the <x> affliction.`, the `curing threshold set to`, `Curing disabled.|activated.`,
`You will now attempt to parry`, `[Curing]` rows) and the *target and allies* (`Your target is now: <X>`, `X is already an enemy.`, `X is now one
of your enemies.`, `X is not currently an ally.`, `You declare that ...`, the enemy lists and the allies/enemies limit). **Any other row of the form
`Name: words`** (a capitalised word or words, a colon) is dropped, outside the system rows of `S.COLON_OK` (`Balance used`, `Equilibrium used`,
`Health lost`, `Mana lost`, `Syntax`, the ability-list heads). A row that holds a command of ours with arguments goes when it holds it whole or at word
bounds (`st akri` is not in `against akri`). A prompt row is never touched by these rules.
**Hardening (the independent check of 32b7df10e):** before every rule a row is read without its ANSI/ESC codes and the blanks in front (`S.norm`; the copy
carries the cleaned text). A row that opens with `[` is dropped in any case (`[Levi]`, `[SYSTEM]`, `[Name]: words`), except the game's own reviewed in the
26 logs (`S.TAG_OK`: `[Rage]:`, the two MORE lines). Curly single quotes and full-width quotes are quotes; `utters`, `murmurs`, `bellows`, `hisses`,
`rasps` are verbs of speech; a `Name: words` name may hold digits, lower case and dots (`Slot 4:` stays). A body that holds the token in any case, or 12 or more
letters of it in a row, is not uploaded (`S.leaks`); the echo hides it in any case. The echo says how many rows
went (`N rows of chat and commands left out`). **An emote with no quote and no word of speech that is not channel
text stays** ("Mara grins."): it is a room action that everybody present saw. A channel row whose gmcp message came more than 3 s late, or a
row of a log written before this mark existed, has only the second layer. The local file keeps everything. Every byte
above 127 becomes `?`. Title `<ourname> (<class>) <W|L|?> vs <opponent> (<class>)`, where our name is the character's: GMCP `Char.Name.name`, else `Char.Status.name`, written into the log's `# result` row by the recorder (never the OS user, a profile name or a path), at most 50 characters. Tags: the two
classes in lower case, alphanumeric, at most 15 characters each; format `log`. The result is W or L only when the stop was a
kill, a death or an arena verdict (`F.resultOf`); an idle stop or a stop by hand says `?`. The opponent's class is the one the
class detector named (`attacked by <class>`), else `ataxiaNDB_getClass`, else `?`.

## Commands

| Command | What it does |
|---|---|
| `fightlog token paste` | Takes the token from the clipboard (`getClipboardText`), so it is never typed or in the command history. |
| `fightlog token <value>` | Stores the token in `fightshare.token` of the wade-record folder. Never echoed. `fightlog token` shows only SET or MISSING; `fightlog token clear` removes it |
| `fightlog shared` | The pastes shared so far (newest first, 30 shown), each a link and `[delete]`, which calls the API |
| `fightlog discord` | The Discord step: status (webhook set or not, thread set or not, posting on or off), never the URL |
| `fightlog discord paste` | The webhook URL from the clipboard (discord.com, discordapp.com, ptb./canary.; https; `/api/webhooks/<id>/<token>`). A `?thread_id=` in it is stored as the thread (17 to 20 digits, else refused with the count, the webhook part stays) |
| `fightlog discord thread paste` | The thread's link (`https://discord.com/channels/<server>/<thread>[/<message>]`) or a bare id, from the clipboard |
| `fightlog discord on\|off\|clear` | Posting on or off (saved `ataxia.settings.fightlog.discord`, default on); clear removes webhook and thread |
| `fightlog last` | Shows the end-of-fight line of the newest saved log again |
| `fightlog prompt on\|off` | The end-of-fight line (saved setting `ataxia.settings.fightlog.prompt`; default on) |
| `fightlog` | The status, with token SET or MISSING and the count shared |

## The API (adayoung/ada-pastebin `src/api.rs`, `main.rs`, read by the PM 2026-12-17; NOT called live by any test)

`POST https://ada-young.com/pastebin/api/v1/create`, `Authorization: Bearer <token>`, JSON `{content, title, tags, format}`;
201 `{success, paste_id, url}`. 50 pastes a day for each user (429 until UTC midnight), 2 uploads at once (503, Retry-After 5),
about 2 MiB compressed. `DELETE https://ada-young.com/pastebin/api/v1/<paste_id>` with the same header. Mudlet's events:
`sysPostHttpDone(url, body)`, `sysPostHttpError(err, url)`, and the same for `sysDeleteHttp*`. Mudlet gives the error as text,
without the response headers, so each error is told by its words (`S.reason`: 429, 503, 401/403, 413, 400, timeout, host).

## The token is a secret

With no such folder (no `LOCALAPPDATA`) the token is refused, with the reason, and never stored in the profile folder. It lives in `fightshare.token` in the folder of the wade record (`ataxiaFight.wade.dir()`: `%LOCALAPPDATA%/LEVI/wades-raw/<profile>`, the
place that is not in OneDrive; 026, "Where") and nowhere else: not in the profile folder, not in the saved `ataxia` table, not in a fight log, not in the
index, not in git. It goes into the Authorization header of one request. Every line this script prints passes through
`scrub()`, which replaces the token by `***`. The test `the token is in no echo, no fight log, no index ...` pins it. A token file that the first
version wrote into the profile folder is moved once (copied, read back, then the old file deleted: `S.migrate`).
Typing `fightlog token <value>` shows the typed line in the command history of Mudlet; the script does not send it to the
game, so no `>` row records it.

## The Discord step (the maintainer, 2026-12-18; 053 "The Discord step")

After a successful Share, the link goes to the maintainer's own thread of a Discord channel through a webhook: `POST https://discord.com/api/v10/webhooks/<id>/<token>?thread_id=<thread>&wait=true&j=<nonce>` (always on discord.com, whatever host was pasted; the stored form stays as the player gave it), JSON `{"allowed_mentions":{"parse":[]},"content":"<name> (<class>) <W|L|-> vs <opponent> (<class>): <paste url>"}` (the facts of `S.title`; nothing else leaves: no chat, no settings, no log text). 200 with the message (`wait=true`: a real answer is JSON with a numeric string `id`; a body without one, a 204 or a captive portal page is UNCONFIRMED, not posted), 429 with `retry_after`; an archived thread opens again on a post (Discord's execute-webhook documentation; UNVERIFIED live: `docs/live-checks.md` 680-683).
- **Opt-in.** Nothing is posted until a webhook is stored. With a webhook and no thread nothing is posted (no loose post in the channel); the echo says `fightlog discord thread paste`. `fightlog shared` shows `[post]` beside a paste that was never posted and `posted` beside one that was.
- **Secret.** `fightshare.webhook` (the plain URL, one line, no thread_id) and `fightshare.thread` (digits) sit beside `fightshare.token` (same folder, same handling: `S.webhookPath`, `S.threadPath`). `scrub()` masks the token, the webhook's token and any `/webhooks/<id>/<token>` in every echo; `S.leaks` covers both secrets; a job keeps only the webhook's public id, never the token (the URL is built from the files at each send). A URL typed as an argument is refused and never echoed.
- **Never twice.** The index gets `{"op":"posting"}` BEFORE the request, `{"op":"post"}` on Discord's answer, `{"op":"postfail"}` only when the refusal is CERTAIN (400, 401, 403, 404, 429, host not found, connection refused, a failed SSL/TLS handshake, or nothing sent). Every other failure (5xx, connection closed, operation canceled, a timeout, an unknown text, an answer with no message id) stays UNCONFIRMED: "MAY have arrived" and `[post again]`. A paste with `posting` and no answer (timeout, reload) is UNCONFIRMED: `[post]` says it may already be in the thread, and `[post again]` posts anyway; `fightlog shared` offers `[post]` for it, and only the `[post again]` in that click's message posts (it says when the post was sent). `[post again]` also works after our own 60 s timeout (the late job stays filed: its late answer is still filed and posts nothing more). One post at a time (`st.dinflight`); a late answer is filed under its own job (`j=<time>x<n>`; the id of the webhook in the URL must match too).
- **Failures** (`S.discordReason`, URLs cut out before the words are read: a token can hold "404"): 400 thread id not of this channel; 401 token; 403 forbidden; 404 webhook deleted or thread wrong; 429 one retry after `retry_after` (at most `S.RETRY_MAX` 30 s, 5 s when none is given). Mudlet 5.1.2 passes `sysPostHttpError(event, err, url, response)` with `response` a TABLE `{headers, cookies}` and no body, so `retry-after` is read from `response.headers` (any letter case, seconds); the development branch passes a body string one place later, and `retry_after` is read from a body string in either place (source of Mudlet 5.1.2 read by the reviewer, 2026-12-18; not yet seen live: `docs/live-checks.md` 682). The retry checks, when it runs, that posting is still on, the paste still exists, and the webhook and the thread are the ones of the first send. 5xx; timeout (the post may have arrived). A refusal of a pasted text never echoes any part of it. The ada-young link stays shared in each case.
- **What our code cannot prevent.** Mudlet's own debug console with its Network category on prints the full POST URL, token included. Keep that category off when you share a screen or a log.
- **Setup for a player:** `fightlog token paste` (ada-young), then in Discord: channel settings, Integrations, Webhooks, Copy Webhook URL; `fightlog discord paste`; right-click your thread, Copy Link; `fightlog discord thread paste`. Check: `fightlog discord`.

## The index

`<profile>/fightlogs/shared.jsonl`, append-only, one JSON object a line: `{"op":"add", shared, date, opponent, ourclass,
oppclass, result, file, title, tags, url, paste_id}` and `{"op":"del", paste_id, at}`. A line that does not parse is skipped
and counted. A fight is shared once: a second Share prints the old link. Each upload has its own URL, `.../create?j=<time>x<n>` (the server's `create` route reads no query: `adayoung/ada-pastebin` `src/main.rs` and `src/api.rs`, read 2026-12-17), and the answer is filed only under the job of the URL that it carries: a late answer, after any time, goes to ITS log; a second answer of one URL is ignored; the same log is not sent again while its first upload has no answer. A body that holds the token is not uploaded.

## Acceptance: the rows that survive (OURS, all 26 `kb/raw/logs/ours` logs, no marks, the real `S.read`)

| Class of row | Before (007a5f03f) | Now |
|---|---|---|
| queue echo (`... was added to your ... queue.`) | 162 | 0 |
| curing, defence and parry settings | 4,747 (+8 parry) | 0 |
| target and ally echoes | 1,709 | 0 |
| `Name: words` outside `S.COLON_OK` | (not counted) | 0 |
| row that opens with `[` (outside `S.TAG_OK`), or with blanks or ESC codes | (not counted) | 0 |
| game rows kept of 101,138 | 85,837 | 79,019 (87 fewer than after 32b7df10e) |

## Not seen live

The upload, the delete and the three clicks have run only under the mock client. The live check goes to the PM session
(the row for `docs/live-checks.md` is in the report of the session that built it).

## Proven and not proven (2026-12-18)

- **Proven here, with invented data** (`tools/fight_share_e2e.py`, 10 of 10, over plain HTTP and over Qt 6.12.1; Mudlet 5.1.2 has Qt 6 too): the
  cleaned log arrives whole and in order, 11 planted private rows do not, one message with no pings, one upload and one post for a double
  click, each refusal says its reason, no second post after a lost answer, a late answer or a reload.
- **Qt's texts** (seen, not from the docs): a refusal is `Error transferring <url> - server replied: <reason words>`, with no number; a 401 is
  `Host requires authentication`; a lost connection is `Connection closed`. The test found two faults in our reading of them: a 401 of Discord was
  shown as "MAY have arrived", and a number inside our own URL could be read as 429 or 401. Fixed in v4.7.751.
- **Proven live** (2026-12-18, from a script, not from Mudlet): the stored webhook answers a read with 200 (nothing was posted), and ada-young took an
  invented paste (201), and deleted it (200, then 404).
- **Not proven until the maintainer's first click:** Mudlet's own `postHTTP`, and the message in the real thread (`docs/live-checks.md`, rows 680-683).
