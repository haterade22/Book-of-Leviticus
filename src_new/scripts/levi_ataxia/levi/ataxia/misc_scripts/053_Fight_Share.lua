--[[mudlet
type: script
name: Fight Share
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- FIGHT SHARE -- at the end of a recorded PvP fight: [Keep] [Delete] [Share] (the maintainer, 2026-12-17).
-- Docs: .claude/projects/fight-log/README.md. The recorder is misc_scripts/026_Fight_Log.lua; it calls
-- ataxiaFightShare.offer when a fight log is saved, and `fightlog token|shared|prompt|last` come here.
--
--   Keep     appends the note row "# kept <time>" to the log, which stays in <profile>/fightlogs
--            (tools/fightlog_import.py files every log in that folder, kept or not).
--   Delete   removes that log. The first click asks; a second click within CONFIRM s does it. Only a file
--            whose name has the shape of a fight log and whose first row is the fight header: never a
--            wade record (those are in another folder, with another header).
--   Share    uploads a CLEANED copy to ada-young.com (adayoung/ada-pastebin): ONLY the rows of kind "|" and "P"
--            (the game's own lines and prompts), with their times. No ">" commands, no +tar/-tar beliefs, no
--            LEVI echoes, no notes, no header. THE FIGHT RECORDER KEEPS CHAT ROWS, but marks each row that is a piece of a
--            gmcp Comm.Channel.Text message with a `C <channel>` row before it (026, F.chatMatch / F.onChat; no words in the
--            mark), and S.clean drops every marked row. The words of a message are matched in memory only. Second layer, which
--            FAILS CLOSED, for a row the mark missed: a channel line "(Party): ", any line with a quote, a tell, a say, the
--            words of a quote that goes on over the next lines, the wrapped speaker before it, the game's echo of our own
--            commands ([System] queue lines, [Curing] lines, our sends) are dropped. An emote with no quote and no verb of
--            speech that is not channel text stays: a room action that everybody present saw. Non-ASCII bytes
--            become "?". The answer's URL is printed as a link and appended to <profile>/fightlogs/shared.jsonl.
--
-- DISCORD (2026-12-18): after a successful Share the link is posted to a Discord webhook, in the maintainer's own thread: see the section
-- "The Discord step" below and .claude/projects/fight-log/README.md. Opt-in (a stored webhook); the webhook URL is a secret like the token.
--
-- AN ANSWER IS FILED UNDER ITS OWN JOB. Each upload has the URL create?j=<time>x<n> (the server's create route reads no query) and Mudlet gives
-- the URL back in the answer, so a late answer, after any time, goes to the log that it answers and never to another.
--
-- NOTHING UPLOADS WITHOUT THE CLICK. `fightlog prompt off` removes the end-of-fight line (`fightlog last` shows it again).
-- THE TOKEN IS A SECRET. `fightlog token <value>` writes it to fightshare.token in the folder of the wade record
-- (%LOCALAPPDATA%/LEVI/wades-raw/<profile>: NOT the profile folder, which can sync to OneDrive): a file of its own, not
-- the saved `ataxia` table, never echoed, never in a log, never in git. Every line that this script prints goes
-- through scrub(), which replaces the token if it is in the text. Where the token goes: the Authorization header of
-- the one request, and nowhere else.
--
-- The API (adayoung/ada-pastebin src/api.rs, read 2026-12-17): POST /pastebin/api/v1/create with the header
-- `Authorization: Bearer <token>` and a JSON body {content, title (<=50), tags (space separated), format};
-- 201 {success, paste_id, url}. 50 pastes a day for each user (429, until UTC midnight), 2 uploads at once
-- (503, Retry-After 5), about 2 MiB compressed. DELETE /pastebin/api/v1/<paste_id> with the same header.
-- Mudlet answers with sysPostHttpDone(url, body) / sysPostHttpError(err, url), and the same for Delete.
--
-- Files: shared.jsonl is append-only, one JSON object a line ("op":"add" with the paste, "op":"del" with its
-- paste_id), so a crash cannot cut the list. A line that does not parse is skipped and counted.

ataxiaFightShare = ataxiaFightShare or {}
local S = ataxiaFightShare

S.BASE = "https://ada-young.com/pastebin/api/v1/"
S.CREATE_URL = S.BASE .. "create"
S.ABOUT_URL = S.BASE .. "about"
S.CONFIRM = 10                  -- seconds in which the second click of Delete counts
S.WAIT = 60                     -- seconds with no answer to an upload or a delete
S.MAX_BODY = 16 * 1024 * 1024   -- bytes of cleaned text; the server's limit is about 2 MiB compressed
S.TITLE_MAX, S.TAG_MAX, S.TAGS_MAX = 50, 15, 15
S.QUOTE_MAX = 60                -- rows a quote may go on before it closes (a wrapped long quote); the fight end bounds it too
S.COMMA_MAX = 6                 -- rows after a line that ended in a comma, or until a prompt
S.LIST_MAX = 30                 -- rows of `fightlog shared`

-- Session state: on ataxiaTemp, never saved.
local function state()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.fightShare = ataxiaTemp.fightShare or { del = {} }
  return ataxiaTemp.fightShare
end

-- Saved, and not secret: `prompt`.
local function cfg()
  ataxia = ataxia or {}
  ataxia.settings = ataxia.settings or {}
  ataxia.settings.fightlog = ataxia.settings.fightlog or {}
  return ataxia.settings.fightlog
end

local function dir() return ataxiaFight and ataxiaFight.dir() or (getMudletHomeDir() .. "/fightlogs") end
-- The token lives where the wade record lives (ataxiaFight.wade.dir(): %LOCALAPPDATA%/LEVI/wades-raw/<profile>), NOT in the
-- profile folder, which can be in OneDrive and would sync it. The old place is S.oldTokenPath().
-- nil when there is no such folder (no LOCALAPPDATA: Linux, macOS), or when it is under the profile: the token is then not stored.
function S.tokenPath()
  local d = ataxiaFight and ataxiaFight.wade and ataxiaFight.wade.dir and ataxiaFight.wade.dir()
  if type(d) ~= "string" or d == "" then return nil end
  local home = tostring(getMudletHomeDir()):gsub("\\", "/"):gsub("/+$", "")
  local dd = d:gsub("\\", "/")
  if dd:lower() == home:lower() or dd:lower():sub(1, #home + 1) == home:lower() .. "/" then return nil end
  return d .. "/fightshare.token"
end
function S.oldTokenPath() return getMudletHomeDir() .. "/fightshare.token" end

-- lfs.mkdir makes ONE level and fails when the parent is missing: so from the top down (a fresh install has no LEVI folder yet).
local function makeDir(d)
  if not (lfs and lfs.mkdir) then return end
  local at = 1
  while true do
    local cut = d:find("[/\\]", at)
    if not cut then break end
    if cut > 1 then pcall(lfs.mkdir, d:sub(1, cut - 1)) end
    at = cut + 1
  end
  pcall(lfs.mkdir, d)
end
function S.indexPath() return dir() .. "/shared.jsonl" end

-- ---------------------------------------------------------------------------
-- The token, and every line that leaves this script
-- ---------------------------------------------------------------------------
-- ONE MIGRATION: a token file from the first version (profile folder) is moved to the new place, and the old file deleted.
-- It is only deleted after the copy reads back the same. Without the new place the old file stays and is used.
function S.migrate()
  local old, new = S.oldTokenPath(), S.tokenPath()
  if not new or old == new then return end
  local f = io.open(old, "rb")
  if not f then return end
  local t = f:read("*a")
  f:close()
  if not t or t:gsub("%s", "") == "" then os.remove(old) return end
  local g = io.open(new, "rb")
  if g then g:close(); os.remove(old) return end   -- the new one wins; never leave a copy in the synced folder
  makeDir(new:match("^(.*)[/\\][^/\\]+$") or "")
  local w = io.open(new, "wb")
  local ok = w and w:write(t)
  if w then w:close() end
  local back = ok and io.open(new, "rb")
  local same = back and back:read("*a") == t
  if back then back:close() end
  if same then os.remove(old) end
end

local function readToken()
  S.migrate()
  local path = S.tokenPath()
  local f = path and io.open(path, "rb")
  if not f then return nil end
  local t = f:read("*a")
  f:close()
  t = (t or ""):gsub("%s", "")
  return t ~= "" and t or nil
end

-- The Discord webhook (its own file beside the token: fightshare.webhook) and the thread id (fightshare.thread). The functions
-- are defined in the Discord section below; readSecrets() asks them, so a leak check and the scrub cover BOTH secrets.
local function secretPath(name)
  local p = S.tokenPath()
  if not p then return nil end
  return (p:gsub("[^/\\]+$", name))
end
function S.webhookPath() return secretPath("fightshare.webhook") end
function S.threadPath() return secretPath("fightshare.thread") end

local function readFile(path)
  local f = path and io.open(path, "rb")
  if not f then return nil end
  local t = f:read("*a")
  f:close()
  t = (t or ""):gsub("%s", "")
  return t ~= "" and t or nil
end

-- The secrets that must never leave in any text: the ada-young token, the webhook's token, and (scrub only) the whole webhook URL.
-- tokensOnly (S.leaks): the token strings alone. The URL's own words ("https://discord...") are in any log that names a Discord link,
-- and a 12-letter piece of them would refuse that log for nothing.
local function secretList(tokensOnly)
  local list = {}
  local tok = readToken()
  if tok and #tok >= 8 then list[#list + 1] = tok end
  local w = readFile(S.webhookPath())
  if w then
    if not tokensOnly then list[#list + 1] = w end
    local t = w:match("/api/webhooks/%d+/([%w_%-]+)")
    if t and #t >= 8 then list[#list + 1] = t end
  end
  return list
end

-- Does the text hold a token, or 12 or more letters of it in a row, in any case? A body that does is not uploaded.
function S.leaks(text)
  local low = tostring(text):lower()
  for _, tok in ipairs(secretList(true)) do
    local t = tok:lower()
    if #t <= 12 then
      if low:find(t, 1, true) then return true end
    else
      for i = 1, #t - 11 do
        if low:find(t:sub(i, i + 11), 1, true) then return true end
      end
    end
  end
  return false
end

local function scrub(text)
  text = tostring(text)
  for _, tok in ipairs(secretList()) do
    local out, pos = {}, 1
    local low, lt = text:lower(), tok:lower()
    while true do
      local a, b = low:find(lt, pos, true)
      if not a then break end
      out[#out + 1] = text:sub(pos, a - 1) .. "***"
      pos = b + 1
    end
    out[#out + 1] = text:sub(pos)
    text = table.concat(out)
  end
  -- whatever the stored secret is: the token part of any webhook URL (Mudlet's error and done events carry the URL)
  text = text:gsub("(/webhooks/%d+/)[%w_%-]+", "%1***")
  return text
end

local function say(text)
  text = scrub(text)
  if leviEcho then leviEcho("fight", text)
  elseif ataxiaEcho then ataxiaEcho(text) end
end

local function link(text, code, tip)
  if cechoLink then cechoLink("<cyan>[" .. text .. "]<reset>", code, tip or text, true) end
end

local function nowEpoch() return getEpoch() end
local function stamp(t) return os.date("%Y-%m-%d %H:%M:%S", math.floor(t)) end

-- ---------------------------------------------------------------------------
-- A small JSON codec (what the index and the server's answer need; no dependency on yajl)
-- ---------------------------------------------------------------------------
local ESC = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
local function encStr(v)
  local s = tostring(v):gsub('[%c"\\\128-\255]', function(c)
    if ESC[c] then return ESC[c] end
    if c:byte() >= 128 then return "?" end
    return string.format("\\u%04x", c:byte())
  end)
  return '"' .. s .. '"'
end

function S.enc(v)
  local t = type(v)
  if t == "string" then return encStr(v) end
  if t == "number" or t == "boolean" then return tostring(v) end
  if t ~= "table" then return "null" end
  local out = {}
  if #v > 0 then
    for i = 1, #v do out[i] = S.enc(v[i]) end
    return "[" .. table.concat(out, ",") .. "]"
  end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = tostring(k) end
  table.sort(keys)
  for _, k in ipairs(keys) do out[#out + 1] = encStr(k) .. ":" .. S.enc(v[k]) end
  return "{" .. table.concat(out, ",") .. "}"
end

local UNESC = { n = "\n", t = "\t", r = "\r", b = "\b", f = "\f", ["/"] = "/", ["\\"] = "\\", ['"'] = '"' }
function S.dec(s)
  local i = 1
  local val
  local function ws() i = s:find("%S", i) or (#s + 1) end
  local function str()
    local out = {}
    i = i + 1
    while true do
      local c = s:sub(i, i)
      if c == "" then error("unterminated string") end
      if c == '"' then i = i + 1; return table.concat(out) end
      if c == "\\" then
        local e = s:sub(i + 1, i + 1)
        if e == "u" then
          local h = s:match("^%x%x%x%x", i + 2) or error("bad escape")
          local n = tonumber(h, 16)
          out[#out + 1] = n < 128 and string.char(n) or "?"
          i = i + 6
        elseif UNESC[e] then out[#out + 1] = UNESC[e]; i = i + 2
        else error("bad escape") end
      else out[#out + 1] = c; i = i + 1 end
    end
  end
  val = function()
    ws()
    local c = s:sub(i, i)
    if c == "{" then
      i = i + 1
      local t = {}
      ws()
      if s:sub(i, i) == "}" then i = i + 1; return t end
      while true do
        ws()
        if s:sub(i, i) ~= '"' then error("key expected") end
        local k = str()
        ws()
        if s:sub(i, i) ~= ":" then error("':' expected") end
        i = i + 1
        t[k] = val()
        ws()
        local d = s:sub(i, i)
        i = i + 1
        if d == "}" then return t elseif d ~= "," then error("',' expected") end
      end
    elseif c == "[" then
      i = i + 1
      local t = {}
      ws()
      if s:sub(i, i) == "]" then i = i + 1; return t end
      while true do
        t[#t + 1] = val()
        ws()
        local d = s:sub(i, i)
        i = i + 1
        if d == "]" then return t elseif d ~= "," then error("',' expected") end
      end
    elseif c == '"' then return str() end
    for word, v in pairs({ ["true"] = true, ["false"] = false }) do
      if s:sub(i, i + #word - 1) == word then i = i + #word; return v end
    end
    if s:sub(i, i + 3) == "null" then i = i + 4; return nil end
    local num = s:match("^%-?%d+%.?%d*[eE]?[%+%-]?%d*", i)
    if not num then error("unexpected character at " .. i) end
    i = i + #num
    return tonumber(num) or error("bad number")
  end
  local v = val()
  ws()
  if i <= #s then error("extra text at " .. i) end
  return v
end

-- ---------------------------------------------------------------------------
-- Reading a fight log: its facts, and the cleaned rows
-- ---------------------------------------------------------------------------
local NAME_PAT = "^%d%d%d%d%-%d%d%-%d%d_%d+_[%w_%-]+%.log$"
local ROW = "^(%d%d:%d%d:%d%d%.%d%d%d) (%S+) ?(.*)$"

local function alnum(s, max)
  s = tostring(s or ""):gsub("%W", "")
  return s:sub(1, max or 15)
end

-- ---------------------------------------------------------------------------
-- Taking chat and our own commands out (FAIL CLOSED)
-- ---------------------------------------------------------------------------
local TALK_WORDS = { say = true, says = true, tell = true, tells = true, shout = true, shouts = true, yell = true, yells = true,
  whisper = true, whispers = true, exclaim = true, exclaims = true, ask = true, asks = true, sing = true, sings = true,
  mutter = true, mutters = true, scream = true, screams = true, reply = true, replies = true, emote = true,
  utter = true, utters = true, murmur = true, murmurs = true, bellow = true, bellows = true, hiss = true, hisses = true, rasp = true, rasps = true }
local function quoteCount(t) local _, n = t:gsub('["]', "") return n end
local function speech(t)
  if t:find("^%([^)]*%)") then return true end                                  -- "(Party): ...", "(City): ..." and any (Name) opening
  -- any quote: ASCII double, a backtick, curly double and single, full-width double and single
  if t:find("[\"`]") or t:find("\226\128[\152\153\156\157]") or t:find("\239\188[\130\135]") then return true end
  for w in t:lower():gmatch("%a+") do if TALK_WORDS[w] then return true end end   -- a tell, a say, a shout, "tells you,"
  return false
end
-- The game's echo of what WE sent: queue lines of the system, the curing lines, or a row that holds one of our commands whole.
-- ONE RULE FOR EACH FAMILY of the game's answers to OUR OWN configuration (the maintainer's plan: which curingset against which class, which
-- defence is dropped when, what he queued, whom he targets). S.OURS holds the patterns, each family with its name; S.family(t) says which one
-- a row is of. Found in the 26 logs of kb/raw/logs/ours (the lines and their counts: .claude/projects/fight-log/README.md).
S.OURS = {
  { "queue", { "^%[System%]: .-[Qq]ueue", "^%[System%]: Running", "^%[System%]: Added ", "^%[System%]: Inserted", "^%[System%]: .-ommand", " was added to your .- queue%.$", " was removed from your .- queue%.$", "^Your .- queue is ", "^You have no .- queue",
      "^Queued ", "^Inserted " } },
  { "curing", { "^%[Curing%]", "^You have set the '[^']*' %a+ to the %-?%d+ priority%.$", "^You may not set a priority", "^All your %a+ priorities",
      "^Now prioritising the ", "^You will now ", "^You will attempt to ", "curing threshold set to", "^Curing %a+%.$", "^Curing aids:",
      "^You are no longer parrying", "^You will no longer " } },
  { "target", { "^Your target is now: ", " is already an enemy%.$", " is now one of your enem", " is not currently an ally%.$",
      " is already one of your allies", " is now one of your allies", "^You declare that ", "^You have reached your maximum of %d+ allies/enemies",
      "^You have the following enemies:", "^You have the following allies:", "^You have currently used %d+ enem", "^Enemies of the ", "^Allies of the ",
      " is no longer one of your enem", " is no longer one of your allies" } },
}
-- A first word and colon that is the game's own system line: "Balance used: 2.3s." Any other `Name: words` row is dropped (talk with
-- no quote and no gmcp, a custom emote, a message of another player).
S.COLON_OK = { ["Balance used"] = true, ["Equilibrium used"] = true, ["Health lost"] = true, ["Mana lost"] = true, ["Syntax"] = true,
  ["Primary"] = true, ["Conditionals"] = true, ["A trigger"] = true, ["A result"] = true, ["A bonus conditional"] = true, ["A bonus result"] = true }

-- A row that opens with a bracket tag, "[Levi]", "[SYSTEM]", "[Name]: words": dropped in any case, except the game's own, reviewed in the 26 logs of
-- kb/raw/logs/ours (the only rows that open with "[" there: [System] and [Curing] (ours, dropped above), [Rage] (the game's), the two MORE lines).
S.TAG_OK = { "^%[Rage%]: ", "^%[Type MORE if you wish to ", "^%[File continued via MORE" }

-- ANSI/ESC codes and the blanks in front are not part of the text that the rules read.
function S.norm(t)
  t = tostring(t):gsub("\27%[[%d;:?<=>]*[ -/]*[@-~]", ""):gsub("\27%][^\7\27]*[\7]", ""):gsub("\27%][^\7\27]*\27\\", ""):gsub("\27.", "")
  return (t:gsub("^[%s\194\160]+", ""))
end

function S.family(t)
  for _, fam in ipairs(S.OURS) do
    for _, p in ipairs(fam[2]) do if t:find(p) then return fam[1] end end
  end
  if t:find("^%[") then
    for _, p in ipairs(S.TAG_OK) do if t:find(p) then return nil end end
    return "tag"
  end
  -- "Name: words" with a capital, a lower case letter, a digit or a dot in the name; "Slot 4:" and the system heads are the game's
  local head = t:match("^([%w][%w' %-%.]-): ")
  if head and #head <= 30 and not S.COLON_OK[head] and not head:find("^Slot %d+$") then return "colon" end
  return nil
end

-- Our command as a whole row, or inside a row at word bounds ("st akri" is not in "against akri").
local function holdsWhole(l, c)
  local from = 1
  while true do
    local a, b = l:find(c, from, true)
    if not a then return false end
    local before, after = l:sub(a - 1, a - 1), l:sub(b + 1, b + 1)
    if not before:find("%w") and not after:find("%w") then return true end
    from = a + 1
  end
end

local function echoOfUs(t, sentLow, kind)
  if kind == "P" then return false end                    -- a prompt is the game's status line: "H: 100, M: 200" is no `Name: words`
  if S.family(t) then return true end
  local l = t:lower()
  for _, c in ipairs(sentLow) do if holdsWhole(l, c) then return true end end
  return false
end

-- rows: { {time, kind, text}... } in order; sent: the texts of our `>` rows. Returns the kept rows as text lines and the count dropped.
function S.clean(rows, sent)
  local sentLow = {}
  for _, c in ipairs(sent or {}) do
    c = tostring(c):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if #c >= 6 and c:find(" ", 1, true) then sentLow[#sentLow + 1] = c end
  end
  local out, drop, open = {}, 0, nil
  local function put(r) out[#out + 1] = r end
  for _, r0 in ipairs(rows) do
    local r = { time = r0.time, kind = r0.kind, text = S.norm(r0.text), chat = r0.chat }
    local t = r.text
    local bad = false
    if r.kind == "P" and open and not open.quote then open = nil end    -- a prompt ends the words after a comma
    if open and r.kind == "|" then
      -- the words that go on: a quote is open until a row with an odd number of quotes closes it (S.QUOTE_MAX rows at most, a prompt
      -- between the pieces does not close it); a line that ended in a comma has its words on the next rows, to a prompt (S.COMMA_MAX)
      bad = true
      if open.quote then
        open = (quoteCount(t) % 2 == 0 and open.n > 1) and { quote = true, n = open.n - 1 } or nil
      else
        open = open.n > 1 and { n = open.n - 1 } or nil
      end
    elseif r.chat or speech(t) then                          -- the recorder marked it (gmcp Comm.Channel.Text), or the words say so
      bad = true
      open = (quoteCount(t) % 2 == 1) and { quote = true, n = S.QUOTE_MAX } or (t:find(",%s*$") and { n = S.COMMA_MAX } or nil)
      local last = out[#out]                                 -- the speaker alone on the row before: the wrap came before the quote
      if last and last.kind == "|" and not last.text:find("[%.!%?:]%s*$") then out[#out] = nil; drop = drop + 1 end
    elseif echoOfUs(t, sentLow, r.kind) then
      bad = true
    end
    if bad then drop = drop + 1 else put(r) end
  end
  local lines = {}
  for i, r in ipairs(out) do lines[i] = r.time .. " " .. r.kind .. " " .. r.text end
  return lines, drop
end

-- Facts and cleaned rows of the file in <dir>/<name>. nil, reason when it is not a fight log of ours.
function S.read(name)
  if type(name) ~= "string" or not name:find(NAME_PAT) then return nil, "not the name of a fight log" end
  local path = dir() .. "/" .. name
  local f = io.open(path, "rb")
  if not f then return nil, "the file is gone: " .. name end
  local m = { name = name, path = path, rows = {}, result = "?", ourclass = "?", oppclass = "?", opp = "?", ourname = "?" }
  local first = true
  local raw, sent, chat = {}, {}, false
  for line in f:lines() do
    line = line:gsub("\r$", "")
    if first then
      first = false
      if not line:find("# LEVI fight log", 1, true) then f:close(); return nil, "the first row is not a fight header" end
      m.date = line:match("started (%d%d%d%d%-%d%d%-%d%d)")
      m.opp = line:match("| opponent (%S+)") or "?"
      m.ourclass = line:match("| our class (.-) |") or "?"
    else
      local time, kind, text = line:match(ROW)
      if kind == "C" then
        chat = true                                  -- the recorder: the next game row is a piece of a channel message (gmcp)
      elseif kind == "|" or kind == "P" then
        raw[#raw + 1] = { time = time, kind = kind, text = text, chat = chat }
        chat = false
      elseif kind == ">" then
        sent[#sent + 1] = text
      elseif line:find("^# result ") then
        m.result = line:match("^# result (%S+)") or "?"
        m.ourname = line:match("| name (%S+)") or "?"
        m.oppclass = line:match("| oppclass (.-)%s*$") or "?"
      elseif line:find("^# kept ") then
        m.kept = true
      end
    end
  end
  f:close()
  if first then return nil, "the file is empty" end
  m.rows, m.dropped = S.clean(raw, sent)
  m.date = m.date or name:match("^(%d%d%d%d%-%d%d%-%d%d)")
  return m
end

local function clean(v) v = alnum(v, 15); return v ~= "" and v or "?" end

function S.title(m)
  local t = string.format("%s (%s) %s vs %s (%s)", alnum(m.ourname, 20) ~= "" and alnum(m.ourname, 20) or "?",
    clean(m.ourclass), m.result == "W" and "W" or (m.result == "L" and "L" or "?"), alnum(m.opp, 20) ~= "" and alnum(m.opp, 20) or "?",
    clean(m.oppclass))
  return t:sub(1, S.TITLE_MAX)
end

function S.tags(m)
  local out, seen = {}, {}
  for _, c in ipairs({ m.ourclass, m.oppclass }) do
    local t = alnum(c, S.TAG_MAX):lower()
    if t ~= "" and not seen[t] and #out < S.TAGS_MAX then seen[t] = true; out[#out + 1] = t end
  end
  return table.concat(out, " ")
end

function S.body(m)
  return S.enc({ content = table.concat(m.rows, "\n") .. "\n", title = S.title(m), tags = S.tags(m), format = "log" })
end

-- ---------------------------------------------------------------------------
-- The index of shared pastes
-- ---------------------------------------------------------------------------
local function indexAppend(rec)
  local f = io.open(S.indexPath(), "ab")
  if not f then return false end
  local ok = f:write(S.enc(rec) .. "\n")
  f:close()
  return ok and true or false
end

-- Live entries (oldest first) and the count of lines that did not parse.
function S.index()
  local f = io.open(S.indexPath(), "rb")
  if not f then return {}, 0 end
  local list, bad = {}, 0
  for line in f:lines() do
    line = line:gsub("\r$", "")
    if line ~= "" then
      local ok, d = pcall(S.dec, line)
      if ok and type(d) == "table" and d.op == "add" and d.paste_id then list[#list + 1] = d
      elseif ok and type(d) == "table" and d.op == "del" then
        for i = #list, 1, -1 do
          if list[i].paste_id == d.paste_id then table.remove(list, i) end
        end
      elseif ok and type(d) == "table" and (d.op == "posting" or d.op == "post" or d.op == "postfail") then
        -- the Discord post of a paste: "posting" is written BEFORE the request (a reload or a timeout leaves it: unconfirmed),
        -- "post" when Discord took it, "postfail" when Discord refused it (nothing was posted)
        for i = #list, 1, -1 do
          if list[i].paste_id == d.paste_id then
            if d.op == "posting" then list[i].pending = d.at or "?"
            elseif d.op == "post" then list[i].posted, list[i].pending = d.at or "?", nil
            else list[i].pending = nil end
            break
          end
        end
      else bad = bad + 1 end
    end
  end
  f:close()
  return list, bad
end

local function sharedFile(name)
  for _, e in ipairs((S.index())) do
    if e.file == name then return e end
  end
end

-- ---------------------------------------------------------------------------
-- Errors: one line with the reason, from the text that Mudlet gives
-- ---------------------------------------------------------------------------
-- Qt puts the URL into the text ("Error transferring <url> - server replied: <words>"), and our URL has a clock number: "j=1797429401x1"
-- read as 429 and 401. So the URL is cut out first. Qt's text for a 401 has no number: "Host requires authentication" (both seen with
-- tools/fight_share_e2e.py --qt, 2026-12-18).
function S.reason(err)
  local raw = tostring(err or ""):gsub("https?://%S+", "<url>")
  local e = raw:lower()
  if e:find("429", 1, true) or e:find("too many requests", 1, true) then
    return "REFUSED -- the limit of 50 pastes a day is used up; it resets at midnight UTC"
  elseif e:find("503", 1, true) or e:find("service unavailable", 1, true) then
    return "WAIT -- the server takes two uploads at once; try again in 5 s"
  elseif e:find("401", 1, true) or e:find("403", 1, true) or e:find("unauthorized", 1, true) or e:find("forbidden", 1, true)
    or e:find("authentication", 1, true) or e:find("access denied", 1, true) then
    return "REFUSED -- the server did not take the token; get a new one (fightlog token) and set it again"
  elseif e:find("413", 1, true) or e:find("too large", 1, true) or e:find("payload", 1, true) then
    return "REFUSED -- the log is too large for the server (about 2 MiB compressed)"
  elseif e:find("400", 1, true) or e:find("422", 1, true) or e:find("bad request", 1, true) then
    return "REFUSED -- the server did not accept the paste (bad request)"
  elseif e:find("timed out", 1, true) or e:find("timeout", 1, true) then
    return "FAILED -- no answer in time"
  elseif e:find("connection closed", 1, true) or e:find("remote host closed", 1, true) then
    return "FAILED -- the connection closed before the answer; the paste may exist: look on ada-young.com before you share it again"
  elseif e:find("host", 1, true) or e:find("resolve", 1, true) or e:find("connect", 1, true) or e:find("network", 1, true) then
    return "FAILED -- cannot reach ada-young.com (" .. raw:sub(1, 60) .. ")"
  elseif e:find("404", 1, true) or e:find("not found", 1, true) then
    return "NOT FOUND -- the server has no such paste"
  end
  return "FAILED -- " .. (raw ~= "" and raw:sub(1, 100) or "no reason given")
end

local function fail(text)
  local head, rest = text:match("^(.-) %-%- (.*)$")
  if head then say("<indian_red>" .. head .. "<reset> -- " .. rest) else say("<indian_red>FAILED<reset> -- " .. text) end
end

local function safeUrl(u)
  u = tostring(u or "")
  if u:sub(1, 1) == "/" then u = "https://ada-young.com" .. u end
  if u:find("^https://[%w%.%-]+/[%w%./%-_~%%]*$") then return u end
end

local function showUrl(url, id)
  if not cecho then return end
  cecho("\n  ")
  if cechoLink then
    cechoLink("<cyan>" .. url .. "<reset>", string.format("openUrl(%q)", url), "open in the browser", true)
    if id then
      cecho("  ")
      link("delete", string.format("ataxiaFightShare.click('unshare', %q)", id), "delete this paste on ada-young.com")
    end
  else
    cecho(url)
  end
end

-- ---------------------------------------------------------------------------
-- The three choices
-- ---------------------------------------------------------------------------
-- The log's own line end: the recorder writes "\r\n" on Windows.
local EOL = package.config:sub(1, 1) == "\\" and "\r\n" or "\n"

function S.keep(name)
  local m, why = S.read(name)
  if not m then return say("<indian_red>FAILED<reset> -- " .. why) end
  if not m.kept then
    local f = io.open(m.path, "ab")
    local ok = f and f:write("# kept " .. stamp(nowEpoch()) .. EOL)
    if f then f:close() end
    if not ok then return say("<indian_red>FAILED<reset> -- cannot write " .. m.path) end
  end
  say("<green>KEPT<reset> -- " .. name .. " stays in " .. dir())
end

-- The file of a recording is still being written: look BEFORE reading it.
local function recording(name)
  local rec = ataxiaTemp and ataxiaTemp.fightlog
  if rec and rec.name == name then
    say("<indian_red>REFUSED<reset> -- that fight is still being recorded")
    return true
  end
end

local function delName(name)
  if recording(name) then return end
  local m, why = S.read(name)
  if not m then return say("<indian_red>REFUSED<reset> -- " .. why) end
  local st = state()
  local t = nowEpoch()
  if not (st.del[name] and t - st.del[name] <= S.CONFIRM) then
    st.del[name] = t
    say("<goldenrod>WAIT<reset> -- delete " .. name .. "? Click again within " .. S.CONFIRM .. " s: ")
    link("Delete", string.format("ataxiaFightShare.click('delete', %q)", name), "delete the file, for good")
    return
  end
  st.del[name] = nil
  local ok = os.remove(m.path)
  if ok then say("<green>DELETED<reset> -- " .. name)
  else say("<indian_red>FAILED<reset> -- cannot delete " .. m.path) end
end

local function headers()
  local tok = readToken()
  if not tok then return nil end
  return { ["Authorization"] = "Bearer " .. tok, ["Content-Type"] = "application/json" }
end

local function needToken()
  say("<indian_red>MISSING<reset> -- Share needs your ada-young token. Log in with Discord at:")
  if cecho then
    cecho("\n  ")
    if cechoLink then cechoLink("<cyan>" .. S.ABOUT_URL .. "<reset>", string.format("openUrl(%q)", S.ABOUT_URL), "open in the browser", true) end
  end
  say("copy the token it shows, then type: <cyan>fightlog token paste<reset>")
end

-- The result of pcall(postHTTP, ...): ok, or false and why. postHTTP can also fail WITHOUT raising: it returns nil and a message
-- (or false) when it did not send; no message and no value is Mudlet's plain success.
local function sent(ok, r1, r2)
  if not ok then return false, r1 end
  if r1 == false or (r1 == nil and r2 ~= nil) then return false, r2 or "postHTTP refused the request" end
  return true
end

-- The timer belongs to ONE job: an old timer must not end a newer one.
local function watch(kind, job)
  if not tempTimer then return end
  local st = state()
  tempTimer(S.WAIT, function()
    if st[kind] ~= job then return end
    st[kind] = nil
    if kind == "inflight" then job.late = true end          -- stays in st.jobs: an answer of its own URL is still filed under it
    fail("FAILED -- no answer in " .. S.WAIT .. " s; the server may still have taken it (look at fightlog shared later)")
  end)
end

function S.share(name)
  local st = state()
  if recording(name) then return end
  local m, why = S.read(name)
  if not m then return say("<indian_red>REFUSED<reset> -- " .. why) end
  local old = sharedFile(name)
  if old then
    say("<goldenrod>HAVE<reset> -- already shared on " .. tostring(old.shared):sub(1, 10) .. ":")
    return showUrl(old.url, old.paste_id)
  end
  st.jobs = st.jobs or {}
  for _, j in pairs(st.jobs) do
    if j.name == name then return say("<goldenrod>WAIT<reset> -- that log was sent and has not been answered yet; its answer is still filed when it comes") end
  end
  if st.inflight then return say("<goldenrod>WAIT<reset> -- an upload is still running") end
  local h = headers()
  if not h then return needToken() end
  if #m.rows == 0 then return say("<indian_red>REFUSED<reset> -- no game lines in that log") end
  local body = S.body(m)
  if S.leaks(body) then return fail("REFUSED -- the token is in the text of that log; it is not uploaded") end
  if #body > S.MAX_BODY then return fail("REFUSED -- the log is too large (" .. math.floor(#body / 1048576) .. " MiB) to upload") end
  if not postHTTP then return fail("FAILED -- this Mudlet has no postHTTP") end
  -- A nonce in the URL: the answer carries the URL it answers (Mudlet gives it back), so it is filed under ITS job, however late. The server's
  -- create route reads no query (adayoung/ada-pastebin src/main.rs: .route("/pastebin/api/v1/create", ...); api.rs `create` has no Query).
  st.n = (st.n or 0) + 1
  local job = { name = name, meta = m, title = S.title(m), tags = S.tags(m), url = S.CREATE_URL .. "?j=" .. math.floor(nowEpoch()) .. "x" .. st.n }
  st.jobs[job.url] = job
  st.inflight = job
  watch("inflight", job)
  say("<white>SHARE<reset> -- sending " .. #m.rows .. " game lines of " .. name .. " (" .. (m.dropped or 0) .. " rows of chat and commands left out) ...")
  local ok, err = sent(pcall(postHTTP, body, job.url, h))
  if not ok then
    st.inflight, st.jobs[job.url] = nil, nil
    fail("FAILED -- nothing was sent: " .. tostring(err))
  end
end

function S.unshare(id)
  local st = state()
  if type(id) ~= "string" or not id:find("^[%w_%-]+$") then return fail("REFUSED -- not a paste id") end
  if st.deleting then return say("<goldenrod>WAIT<reset> -- a delete is still running") end
  local h = headers()
  if not h then return needToken() end
  if not deleteHTTP then return fail("FAILED -- this Mudlet has no deleteHTTP; delete the paste on ada-young.com") end
  local url = S.BASE .. id
  local job = { id = id, url = url }
  st.deleting = job
  watch("deleting", job)
  local ok, err = pcall(deleteHTTP, url, h)
  if not ok then
    st.deleting = nil
    fail("FAILED -- " .. tostring(err))
  end
end

-- ---------------------------------------------------------------------------
-- The answers
-- ---------------------------------------------------------------------------
function S.onPostDone(_, url, body)
  local st = state()
  local job = st.jobs and st.jobs[url]
  if not job then return end                                -- another request, or a URL that no job of ours sent
  st.jobs[url] = nil
  if st.inflight == job then st.inflight = nil end
  local ok, d = pcall(S.dec, tostring(body or ""))
  local u = ok and type(d) == "table" and d.success ~= false and safeUrl(d.url)
  if not u then
    return fail("FAILED -- the server's answer has no usable URL: " .. tostring(body or ""):sub(1, 80):gsub("[%c<]", " "))
  end
  local id = tostring(d.paste_id or ""):match("^[%w_%-]+$") or u:match("([%w_%-]+)/?$")
  local m = job.meta
  local rec = { op = "add", shared = stamp(nowEpoch()), date = m.date, opponent = m.opp, ourclass = m.ourclass, oppclass = m.oppclass,
    result = m.result, file = job.name, title = job.title, tags = job.tags, url = u, paste_id = id,
    ourname = alnum(m.ourname, 20) }
  local saved = indexAppend(rec)
  say("<green>SHARED<reset> -- " .. job.title)
  showUrl(u, id)
  if not saved then fail("FAILED -- the paste exists, but " .. S.indexPath() .. " could not be written; keep this link") end
  if saved and S.discordAuto then S.discordAuto(id) end     -- the Discord step: only when a webhook is stored; never raises
end

function S.onPostError(_, err, url)
  local st = state()
  local job = st.jobs and st.jobs[url]
  if not job then return end
  st.jobs[url] = nil
  if st.inflight == job then st.inflight = nil end
  fail(S.reason(err))
end

local function deleted(id, how)
  indexAppend({ op = "del", paste_id = id, at = stamp(nowEpoch()) })
  say("<green>DELETED<reset> -- paste " .. id .. how)
end

function S.onDeleteDone(_, url)
  local st = state()
  local job = st.deleting
  if not job or url ~= job.url then return end
  st.deleting = nil
  deleted(job.id, " is gone from ada-young.com")
end

function S.onDeleteError(_, err, url)
  local st = state()
  local job = st.deleting
  if not job or url ~= job.url then return end
  st.deleting = nil
  local why = S.reason(err)
  if why:find("^NOT FOUND") then return deleted(job.id, " was already gone on the server") end
  fail(why)
end

-- ---------------------------------------------------------------------------
-- The Discord step (the maintainer, 2026-12-18): after a Share, the link goes to his thread of a Discord channel
-- ---------------------------------------------------------------------------
-- POST https://discord.com/api/v10/webhooks/<id>/<token>?thread_id=<thread>&wait=true, JSON {"content": "...", "allowed_mentions": {"parse": []}},
-- always on discord.com whatever host was pasted. 200 with the message (wait=true; a real answer is JSON with a numeric string `id`),
-- 429 with retry_after, an archived thread opens again on a post (Discord's execute-webhook docs; UNVERIFIED live: docs/live-checks.md 680-683).
-- What Mudlet passes on an error: SETTLED by Mudlet 5.1.2's source, read by the reviewer on 2026-12-18 (not run live): sysPostHttpError gets
-- (event, err, url, response) with response a TABLE { headers, cookies }, so retry_after comes from the header `retry-after` (retryAfter below).
-- Mudlet's own debug console with its Network category on prints the full POST URL, token included: this script cannot prevent that. What leaves: ONE line, `<our name> (<class>) <W|L|-> vs <opponent> (<class>): <paste url>`,
-- built from the metadata of S.title. No chat, no settings, no log text.
-- THE WEBHOOK URL IS A SECRET, like the token: `fightshare.webhook` beside `fightshare.token` (the plain URL, one line, no thread_id), the
-- thread id in `fightshare.thread` (digits). Never typed as an argument (the command line can be recorded), never echoed: scrub() masks it,
-- and the job keeps only the webhook's public id (never the token) in session state. Mudlet's sysPostHttpDone/Error carry the URL.
-- OPT-IN: nothing is posted until a webhook is stored. NEVER TWICE: the index gets {"op":"posting"} BEFORE the request, {"op":"post"} on
-- the answer, {"op":"postfail"} when Discord refused. A paste with "posting" and no answer (timeout, reload) is UNCONFIRMED: it may be in
-- the thread, so [post again] asks first.
S.DISCORD_HOSTS = { ["discord.com"] = true, ["discordapp.com"] = true, ["ptb.discord.com"] = true, ["canary.discord.com"] = true,
  ["ptb.discordapp.com"] = true, ["canary.discordapp.com"] = true }
S.ID_MIN, S.ID_MAX = 17, 20          -- digits of a Discord id
S.RETRY_MAX = 30                     -- seconds of retry_after that we wait for the one retry
S.RETRY_DEFAULT = 5                  -- when the 429 gives no retry_after (header or body; see retryAfter)
S.POST_WAIT = 60                     -- seconds with no answer from Discord

local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function digitsMsg(what, n) return "the " .. what .. " has " .. n .. " digits, a real one has " .. S.ID_MIN .. " to " .. S.ID_MAX end
-- A thread id: 17 to 20 digits. nil, why.
function S.checkThreadId(v)
  v = tostring(v or "")
  if not v:find("^%d+$") then return nil, "the thread id is not a number" end
  if #v < S.ID_MIN or #v > S.ID_MAX then return nil, digitsMsg("thread id", #v) end
  return v
end

-- The scheme and host of a pasted link: returns rest-of-link after the host, or nil, why. NEVER echoes any part of the pasted text (a mangled paste can be the token).
local function splitLink(text)
  if text:find("%s") then return nil, "the text has spaces or line breaks inside; copy the link alone" end
  local scheme, rest = text:match("^(%a[%w+.%-]*)://(.*)$")
  if not scheme then return nil, "that is not a link (it must start with https://)" end
  if scheme:lower() ~= "https" then return nil, "the link is not https; Discord links are https only" end
  local host, path = rest:match("^([^/?#]*)(.*)$")
  host = host:lower()
  if host:find("@", 1, true) then return nil, "the host part has a name and @ in front; copy the link as Discord shows it" end
  if host:find(":", 1, true) then return nil, "the host has a port; Discord links have none" end
  if not S.DISCORD_HOSTS[host] then
    return nil, "the host is not discord.com, discordapp.com, ptb.discord.com or canary.discord.com"
  end
  return path, host
end

-- A webhook URL. Returns { host, id, token, thread, threadErr } or nil, why. The text of the URL is never part of a reason.
function S.parseWebhook(text)
  text = trim(text)
  if text == "" then return nil, "the clipboard is empty" end
  local path, host = splitLink(text)
  if not path then return nil, host end
  if path:find("#", 1, true) then return nil, "the link has a # part; copy the webhook URL as Discord shows it" end
  local p, q = path:match("^([^?]*)%??(.*)$")
  if p:find("^/channels/") then
    return nil, "that is a channel or thread link, not a webhook URL; for the thread use: fightlog discord thread paste"
  end
  if not p:find("^/api/webhooks/") then
    return nil, "the path must be /api/webhooks/<id>/<token> (Discord: channel settings, Integrations, Webhooks, Copy Webhook URL)"
  end
  local id, tok, extra = p:match("^/api/webhooks/([^/]*)/?([^/]*)(.*)$")
  if not id:find("^%d+$") then return nil, "the webhook id is not a number" end
  if #id < S.ID_MIN or #id > S.ID_MAX then return nil, digitsMsg("webhook id", #id) end
  if tok == "" then return nil, "the token part after the webhook id is missing" end
  if extra ~= "" then return nil, "there is extra text after the webhook token" end
  if not tok:find("^[%w_%-]+$") then return nil, "the webhook token has a character that is not a letter, digit, - or _" end
  if #tok < 20 or #tok > 120 then return nil, "the webhook token has " .. #tok .. " characters, a real one has 60 to 70" end
  local out = { host = host, id = id, token = tok }
  for pair in q:gmatch("[^&]+") do
    local k, v = pair:match("^([^=]*)=?(.*)$")
    if k == "thread_id" then
      local t, why = S.checkThreadId(v)
      if t then out.thread = t else out.threadErr = why end
    elseif k ~= "wait" then
      return nil, "the link has a query that is not thread_id; only thread_id is read (copy the webhook URL as Discord shows it)"
    end
  end
  return out
end

-- The thread: a link https://discord.com/channels/<server>/<thread>[/<message>] or a bare id. Returns the thread id, or nil, why.
function S.parseThread(text)
  text = trim(text)
  if text == "" then return nil, "the clipboard is empty" end
  if text:find("^%d+$") then return S.checkThreadId(text) end
  if text:find("/api/webhooks/", 1, true) then
    return nil, "that is a webhook URL (a secret), not a thread link; the thread link looks like https://discord.com/channels/<server>/<thread>"
  end
  local path, host = splitLink(text)
  if not path then return nil, host end
  path = path:gsub("[?#].*$", "")
  local a, b, c, extra = path:match("^/channels/([^/]*)/?([^/]*)/?([^/]*)(.*)$")
  if not a then return nil, "the path must be /channels/<server>/<thread> (Discord: right-click the thread, Copy Link)" end
  if a == "@me" then return nil, "that is a link into direct messages, not into a thread of a server" end
  if not a:find("^%d+$") or #a < S.ID_MIN or #a > S.ID_MAX then
    return nil, a:find("^%d+$") and digitsMsg("server id", #a) or "the server id is not a number"
  end
  if b == "" then return nil, "the link has no thread id after the server id (it points at a whole server)" end
  local t, why = S.checkThreadId(b)
  if not t then return nil, why end
  if c ~= "" then
    if not c:find("^%d+$") or #c < S.ID_MIN or #c > S.ID_MAX then
      return nil, c:find("^%d+$") and digitsMsg("message id", #c) or "the message id is not a number"
    end
  end
  if extra ~= "" then return nil, "there is extra text after the message id" end
  return t
end

local function writeSecret(path, value)
  makeDir(path:match("^(.*)[/\\][^/\\]+$") or "")
  local f = io.open(path, "wb")
  if not f or not f:write(value) then
    if f then f:close() end
    return false
  end
  f:close()
  return readFile(path) == value
end

-- The stored webhook: { host, id, token } or nil, "missing" | why it is invalid. A thread_id in the file is read as a fallback.
function S.readWebhook()
  local t = readFile(S.webhookPath())
  if not t then return nil, "missing" end
  local w, why = S.parseWebhook(t)
  if not w then return nil, "invalid: " .. why end
  return w
end
function S.readThread()
  local t = readFile(S.threadPath())
  if t and S.checkThreadId(t) then return t end
  local w = S.readWebhook()
  return w and w.thread or nil
end
local function discordOn() return cfg().discord ~= false end

local function clipboard()
  if not getClipboardText then return nil, "this Mudlet has no getClipboardText" end
  local ok, clip = pcall(getClipboardText)
  if not ok then return nil, "cannot read the clipboard" end
  return trim(clip)
end

local function threadHelp()
  say("copy the link of YOUR thread in Discord (right-click the thread, Copy Link), then type: <cyan>fightlog discord thread paste<reset>")
end

function S.discordStatus()
  local w, why = S.readWebhook()
  local wtxt = w and "<green>SET<reset>" or (why == "missing" and "<indian_red>MISSING<reset> (fightlog discord paste)"
    or "<indian_red>INVALID<reset> (" .. tostring(why):sub(1, 90) .. ")")
  say("Discord: webhook " .. wtxt .. " | thread " .. (S.readThread() and "<green>SET<reset>" or "<indian_red>MISSING<reset> (fightlog discord thread paste)")
    .. " | posting " .. (discordOn() and "<green>ON<reset>" or "<grey>OFF<reset> (fightlog discord on)"))
end

function S.discordPaste()
  if not S.webhookPath() then
    return say("<indian_red>REFUSED<reset> -- no folder outside the profile for the webhook (LOCALAPPDATA is not set): the profile folder can sync to the cloud, so it is not stored")
  end
  local clip, err = clipboard()
  if not clip then return say("<indian_red>FAILED<reset> -- " .. err .. "; the webhook URL is never typed as a command") end
  local w, why = S.parseWebhook(clip)
  if not w then return say("<indian_red>REFUSED<reset> -- " .. why .. ". Nothing is stored.") end
  if not writeSecret(S.webhookPath(), "https://" .. w.host .. "/api/webhooks/" .. w.id .. "/" .. w.token) then
    return say("<indian_red>FAILED<reset> -- cannot write " .. S.webhookPath())
  end
  say("<green>SET<reset> -- the webhook is stored in " .. S.webhookPath() .. " (never shown, never in git, not in the profile folder)")
  if w.thread then
    if writeSecret(S.threadPath(), w.thread) then say("<green>SET<reset> -- the thread id of that link is stored too")
    else say("<indian_red>FAILED<reset> -- cannot write " .. S.threadPath()) end
  elseif w.threadErr then
    say("<indian_red>REFUSED<reset> -- " .. w.threadErr .. ". The webhook part is stored; the thread is not.")
  end
  if not S.readThread() then threadHelp() end
end

function S.discordThreadPaste()
  if not S.threadPath() then
    return say("<indian_red>REFUSED<reset> -- no folder outside the profile (LOCALAPPDATA is not set); the thread is not stored")
  end
  local clip, err = clipboard()
  if not clip then return say("<indian_red>FAILED<reset> -- " .. err) end
  local t, why = S.parseThread(clip)
  if not t then return say("<indian_red>REFUSED<reset> -- " .. why .. ". Nothing is stored.") end
  if not writeSecret(S.threadPath(), t) then return say("<indian_red>FAILED<reset> -- cannot write " .. S.threadPath()) end
  say("<green>SET<reset> -- the thread is stored. Fight logs you share are now posted in it (fightlog shared: [post] for one you shared before).")
end

function S.discordCommand(rest)
  local sub, arg = trim(rest):match("^(%S*)%s*(.-)$")
  if sub == "" or sub == "status" then return S.discordStatus() end
  if sub == "paste" and arg == "" then return S.discordPaste() end
  if sub == "thread" and arg == "paste" then return S.discordThreadPaste() end
  if sub == "thread" and arg == "" then
    return say("Discord thread: " .. (S.readThread() and "<green>SET<reset>" or "<indian_red>MISSING<reset>") .. " (replace: fightlog discord thread paste)")
  end
  if (sub == "on" or sub == "off") and arg == "" then
    cfg().discord = (sub == "on")
    return say("Discord posting: " .. (sub == "on" and "<green>ON<reset>" or "<grey>OFF<reset>"))
  end
  if sub == "clear" and arg == "" then
    for _, p in ipairs({ S.webhookPath() or "", S.threadPath() or "" }) do if p ~= "" then os.remove(p) end end
    return say("<grey>NONE<reset> -- the webhook and the thread are removed; nothing is posted to Discord")
  end
  -- Anything else: a URL typed here would be in the command history. Refuse, and never echo what was typed.
  if sub == "thread" or sub == "paste" or sub:find("://", 1, true) or arg ~= "" then
    return say("<indian_red>REFUSED<reset> -- do not type a webhook URL or a thread link as a command: the command line can be recorded. "
      .. "Copy it, then type <cyan>fightlog discord paste<reset> (webhook) or <cyan>fightlog discord thread paste<reset> (thread).")
  end
  say("Usage: fightlog discord [status | paste | thread paste | on | off | clear]")
end

-- The line that is posted: S.title's facts, with "-" for an unknown result, and the paste's link.
function S.postLine(e)
  local name = alnum(e.ourname, 20)
  if name == "" then name = alnum(tostring(e.title or ""):match("^(%S+) %("), 20) end
  if name == "" then name = "?" end
  local res = e.result == "W" and "W" or (e.result == "L" and "L" or "-")
  local opp = alnum(e.opponent, 20)
  return string.format("%s (%s) %s vs %s (%s): %s", name, clean(e.ourclass), res, opp ~= "" and opp or "?", clean(e.oppclass), tostring(e.url))
end

-- The body: content and allowed_mentions with an EMPTY parse list (so no @ in a name can ping anybody).
function S.discordBody(content)
  return '{"allowed_mentions":{"parse":[]},"content":' .. encStr(content) .. "}"
end

-- Why Discord refused, from the text that Mudlet gives. URLs are cut out FIRST: a token can hold "404". Never prints the raw text.
-- Returns the reason and CERTAIN: true only when the post cannot have arrived (400, 401, 403, 404, 429, host not found, connection
-- refused, an SSL/TLS handshake that failed). Every other text (5xx, connection closed, operation canceled, a timeout, an unknown text) is
-- ambiguous: the request may have been taken, so the paste stays UNCONFIRMED ("MAY have arrived"; [post again] asks first).
function S.discordReason(err)
  local e = (" " .. tostring(err or ""):gsub("https?://%S+", " <url> "):lower() .. " ")
  local function has(...) for _, w in ipairs({ ... }) do if e:find(w, 1, true) then return true end end end
  local MAY = "; the post MAY have arrived: look in the thread before you click [post again]"
  if e:find("host%s+%S+%s+not found") or has("connection refused", "handshake") then
    return "FAILED -- cannot reach Discord; nothing was posted; click [post] to try again", true
  elseif has("429", "too many requests", "rate limit") then
    return "WAIT -- Discord is rate limiting this webhook (429)", true
  elseif has("401", "unauthorized", "requires authentication") then
    return "REFUSED -- Discord does not accept the webhook token (401); copy the webhook URL again: fightlog discord paste", true
  elseif has("403", "forbidden") then
    return "REFUSED -- Discord forbids this webhook (403): it may lack access to that thread, or the thread is locked; check the thread and fightlog discord paste", true
  elseif has("404", "not found", "unknown webhook") then
    return "NOT FOUND -- the webhook was deleted, or the thread is wrong (404); copy the webhook URL again (fightlog discord paste) and the thread link (fightlog discord thread paste)", true
  elseif has("400", "bad request") then
    return "REFUSED -- Discord did not accept the message (400): the thread id may not belong to this webhook's channel (fightlog discord thread paste)", true
  elseif e:find("[^%d]5%d%d[^%d]") or has("bad gateway", "service unavailable", "internal server error", "gateway timeout") then
    return "FAILED -- Discord had an error on its side (5xx)" .. MAY, false
  elseif has("timed out", "timeout") then
    return "FAILED -- no answer from Discord in time" .. MAY, false
  end
  local txt = scrub(e:gsub("^%s+", ""):gsub("%s+$", "")):sub(1, 80)
  return "FAILED -- " .. (txt ~= "" and txt or "no reason given") .. MAY, false
end

local function dstate()
  local st = state()
  st.djobs = st.djobs or {}
  return st
end

-- The URL of one send: built from the files each time (the token is in no job). nil when the webhook or the thread changed or went.
-- The stored and pasted form may stay as the player gave it; the URL that goes out does not.
local function hookUrl(job)
  local w, t = S.readWebhook(), S.readThread()
  if not w or not t or w.id ~= job.hookId or (job.thread and t ~= job.thread) then return nil end
  -- ALWAYS discord.com/api/v10, whatever host was pasted (an old host can redirect, and a redirect of a POST is not followed the same way)
  return string.format("https://discord.com/api/v10/webhooks/%s/%s?thread_id=%s&wait=true&j=%s", w.id, w.token, t, job.j)
end

local function entryById(id)
  for _, e in ipairs((S.index())) do if e.paste_id == id then return e end end
end

-- One send of a job. Returns true when the request left.
local function sendDiscord(job)
  local st = dstate()
  st.n = (st.n or 0) + 1
  if job.j then st.djobs[job.j] = nil end
  job.j = math.floor(nowEpoch()) .. "x" .. st.n
  local url = hookUrl(job)
  if not url then return false, "the webhook or the thread changed or was removed" end
  st.djobs[job.j] = job
  st.dinflight = job
  job.gen = (job.gen or 0) + 1
  local gen = job.gen
  if tempTimer then
    tempTimer(S.POST_WAIT, function()
      if job.gen ~= gen or st.dinflight ~= job then return end
      st.dinflight = nil
      job.late = true                                       -- stays in st.djobs: its own answer is still filed
      S.unconfirmed(job, "FAILED -- no answer from Discord in " .. S.POST_WAIT .. " s; the post MAY have arrived: look in the thread before you click [post again]")
    end)
  end
  local ok, err = sent(pcall(postHTTP, S.discordBody(job.content), url, { ["Content-Type"] = "application/json" }))
  if not ok then
    st.djobs[job.j], st.dinflight = nil, nil
    return false, "nothing was sent (" .. scrub(tostring(err)) .. ")"
  end
  return true
end

local function postLinks(e, force)
  link(force and "post again" or "post", string.format("ataxiaFightShare.click('%s', %q)", force and "postforce" or "post", e.paste_id),
    "post the link in your Discord thread")
end

-- A post that may have arrived: the paste stays "posting" (UNCONFIRMED); the line says so and offers [post again], which asks first.
function S.unconfirmed(job, text)
  fail(text)
  local e = entryById(job.paste_id)
  if e then postLinks(e, true) end
end

-- Another job of this paste that has no answer yet: a late answer of an old job must not clear the mark of the one that is out.
local function otherOpen(st, job)
  for _, j in pairs(st.djobs) do
    if j ~= job and j.paste_id == job.paste_id then return true end
  end
  return false
end

-- This send certainly posted nothing. The paste is free to post again ("postfail") only when no OTHER send of it may have arrived: an
-- earlier one that was never confirmed (job.unsure, set when the player clicked [post again]) or one that is still out. Else the paste
-- stays UNCONFIRMED and the line offers [post again].
local function notPosted(job, text)
  if job.unsure then
    text = text:gsub("; nothing was posted", ""):gsub("; click %[post%] %a[%a ]*$", "")
    return S.unconfirmed(job, text .. "; an EARLIER post of this link may have arrived: look in the thread before you click [post again]")
  end
  if not otherOpen(dstate(), job) then
    indexAppend({ op = "postfail", paste_id = job.paste_id, at = stamp(nowEpoch()) })
  end
  fail(text)
end

-- Post the link of one paste. force: the paste is UNCONFIRMED (a post that was sent and never answered) and the player says post anyway.
function S.postPaste(id, force, auto)
  local st = dstate()
  if type(id) ~= "string" or not id:find("^[%w_%-]+$") then return fail("REFUSED -- not a paste id") end
  local e = entryById(id)
  if not e then return fail("REFUSED -- no such paste in the list (fightlog shared)") end
  if e.posted then return say("<goldenrod>HAVE<reset> -- already posted in Discord on " .. tostring(e.posted):sub(1, 10)) end
  for _, j in pairs(st.djobs) do
    -- A job that is late (our own timeout) stops no click: [post] then warns below, [post again] posts. The old job stays filed, so its
    -- late answer still counts and posts nothing.
    if j.paste_id == id and not j.late then return say("<goldenrod>WAIT<reset> -- that link was sent to Discord and has not been answered yet; its answer is still filed when it comes") end
  end
  local w, why = S.readWebhook()
  if not w then
    if why == "missing" then return say("<indian_red>MISSING<reset> -- no Discord webhook is stored: copy its URL in Discord, then type: <cyan>fightlog discord paste<reset>") end
    return say("<indian_red>REFUSED<reset> -- the stored webhook is " .. tostring(why):sub(1, 100) .. "; copy it again: fightlog discord paste")
  end
  if not discordOn() then return say("<grey>NONE<reset> -- Discord posting is off; type: fightlog discord on") end
  if not S.readThread() then
    say("<indian_red>NOT POSTED<reset> -- no thread is set, and the link is not posted loose in the channel.")
    return threadHelp()
  end
  if e.pending and not force then
    say("<goldenrod>WAIT<reset> -- a post of this paste was sent at " .. tostring(e.pending):sub(1, 19) .. " and never answered; it may already be in the thread. Look there; if it is not: ")
    return postLinks(e, true)
  end
  if st.dinflight then return say("<goldenrod>WAIT<reset> -- a post to Discord is still running; click [post] again when it is done") end
  if not postHTTP then return fail("FAILED -- this Mudlet has no postHTTP") end
  local job = { paste_id = id, hookId = w.id, thread = S.readThread(), content = S.postLine(e), title = e.title or id,
    unsure = e.pending ~= nil }
  -- Written BEFORE the request: a reload, a crash or a timeout then leaves the paste UNCONFIRMED, never "free to post".
  if not indexAppend({ op = "posting", paste_id = id, at = stamp(nowEpoch()) }) then
    return fail("FAILED -- cannot write " .. S.indexPath() .. ", so a second post could not be stopped; not posted")
  end
  local ok, why2 = sendDiscord(job)
  if not ok then return notPosted(job, "FAILED -- not posted: " .. tostring(why2)) end
  say("<white>DISCORD<reset> -- posting the link of " .. job.title .. " in your thread ...")
end

-- Called after a successful Share. Silent when no webhook is stored (opt-in); never raises.
function S.discordAuto(id)
  local ok, err = pcall(function()
    local t = readFile(S.webhookPath())
    if not t then return end                                 -- no webhook stored: Discord is not used
    S.postPaste(id, false, true)
  end)
  if not ok then say("<indian_red>FAILED<reset> -- Discord step: " .. tostring(err)) end
end

local function findJob(url)
  local st = dstate()
  local j = tostring(url or ""):match("[?&]j=(%d+x%d+)")
  local job = j and st.djobs[j]
  if not job then return nil end
  if not tostring(url):find("/webhooks/" .. job.hookId .. "/", 1, true) then return nil end   -- not our URL
  return job, j, st
end

function S.onDiscordDone(_, url, body)
  local job, j, st = findJob(url)
  if not job then return end                                 -- another request, or a URL that no job of ours sent
  st.djobs[j] = nil
  if st.dinflight == job then st.dinflight = nil end
  local ok, d = pcall(S.dec, tostring(body or ""))
  local msg = ok and type(d) == "table" and type(d.id) == "string" and d.id:match("^%d+$") or nil
  if not msg then
    -- wait=true: a real answer is JSON with the id of the message. A captive portal's page, a 204 or an empty body is not proof.
    return S.unconfirmed(job, "FAILED -- Discord's answer has no message id (not the answer of Discord, or no body); the post MAY have arrived: look in the thread before you click [post again]")
  end
  indexAppend({ op = "post", paste_id = job.paste_id, at = stamp(nowEpoch()), msg = msg })
  say("<green>POSTED<reset> -- " .. job.title .. " is in your Discord thread" .. (job.late and " (the answer came late)" or ""))
end

-- retry_after, in seconds, from what Mudlet gives with an error. Mudlet 5.1.2 (source read by the reviewer, 2026-12-18) passes
-- (event, err, url, response) with response a TABLE { headers = {...}, cookies = ... } and no body; the development branch passes the body
-- as a string one place later. So: the header retry-after (any letter case) first, then retry_after of a body string in either place.
-- nil when none is there or none is a number.
local function retryAfter(resp, body)
  if type(resp) == "table" and type(resp.headers) == "table" then
    for k, v in pairs(resp.headers) do
      if tostring(k):lower() == "retry-after" and tonumber(v) and tonumber(v) >= 0 then return tonumber(v) end
    end
  end
  for _, b in ipairs({ resp or false, body }) do
    if type(b) == "string" then
      local ok, d = pcall(S.dec, b)
      if ok and type(d) == "table" and tonumber(d.retry_after) and tonumber(d.retry_after) >= 0 then return tonumber(d.retry_after) end
    end
  end
end

function S.onDiscordError(_, err, url, resp, body)
  local job, j, st = findJob(url)
  if not job then return end
  st.djobs[j] = nil
  if st.dinflight == job then st.dinflight = nil end
  local why, certain = S.discordReason(err)
  if why:find("^WAIT") and not job.retried and not job.late then
    -- ONE retry, only on 429, after retry_after, bounded
    local ra = retryAfter(resp, body) or S.RETRY_DEFAULT
    if ra <= S.RETRY_MAX then
      job.retried = true
      st.dinflight = job
      job.gen = (job.gen or 0) + 1                           -- the watchdog of the first send must not free the slot during the wait
      say("<goldenrod>WAIT<reset> -- Discord asks to wait " .. math.ceil(ra) .. " s; one more try then")
      local function again()
        local function stop(text)
          if st.dinflight == job then st.dinflight = nil end
          notPosted(job, "FAILED -- not posted: " .. text)
        end
        if not discordOn() then return stop("Discord posting was turned off during the wait (fightlog discord on)") end
        if not entryById(job.paste_id) then return stop("the paste was deleted during the wait") end
        local ok, why2 = sendDiscord(job)
        if not ok then stop(tostring(why2)) end
      end
      if tempTimer then tempTimer(math.max(ra, 0) + 0.5, again) else again() end
      return
    end
    why = "WAIT -- Discord asks to wait " .. math.ceil(ra) .. " s (more than " .. S.RETRY_MAX .. "); click [post] later"
  end
  if not certain then
    return S.unconfirmed(job, why)                           -- stays "posting": UNCONFIRMED
  end
  notPosted(job, why .. (job.retried and " (the one retry was also refused)" or ""))
end

-- ---------------------------------------------------------------------------
-- The line at the end of a fight, the clicks, the commands
-- ---------------------------------------------------------------------------
function S.click(action, arg)
  local ok, err = pcall(function()
    if action == "keep" then return S.keep(arg)
    elseif action == "delete" then return delName(arg)
    elseif action == "share" then return S.share(arg)
    elseif action == "unshare" then return S.unshare(arg)
    elseif action == "post" then return S.postPaste(arg, false)
    elseif action == "postforce" then return S.postPaste(arg, true)
    end
  end)
  if not ok then fail("FAILED -- " .. tostring(err)) end
end

function S.showOffer(name, opp, result, rows)
  say("<white>FIGHT LOG<reset> -- " .. tostring(opp) .. " " .. tostring(result) .. ", " .. tostring(rows) .. " rows: ")
  link("Keep", string.format("ataxiaFightShare.click('keep', %q)", name), "keep the log in " .. dir())
  cecho(" ")
  link("Delete", string.format("ataxiaFightShare.click('delete', %q)", name), "delete this log (asks again)")
  cecho(" ")
  link("Share", string.format("ataxiaFightShare.click('share', %q)", name), "upload the game lines only, to ada-young.com")
end

-- Called by ataxiaFight.stop for a fight log that was saved. Never raises.
function S.offer(s, reason)
  local ok, err = pcall(function()
    if cfg().prompt == false then return end
    local why = tostring(reason)
    if why:find("^disconnected") or why:find("^Mudlet closed") then return end
    state().lastName = s.name
    S.showOffer(s.name, s.opp, s.result or "?", s.rows)
  end)
  if not ok and ataxiaEcho then pcall(ataxiaEcho, "<red>Fight log<reset> offer failed: " .. tostring(err)) end
end

function S.last()
  local n = state().lastName
  if not n then
    local l = ataxiaTemp and ataxiaTemp.fightlogLast
    n = l and l:match("([^/\\]+)$")
  end
  if not n then return say("<grey>NONE<reset> -- no fight was saved in this session") end
  local m, why = S.read(n)
  if not m then return say("<indian_red>FAILED<reset> -- " .. why) end
  S.showOffer(n, m.opp, m.result, #m.rows)
end

function S.setToken(value)
  value = (value or ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("^[Bb]earer%s+", "")
  if value == "clear" then
    if S.tokenPath() then os.remove(S.tokenPath()) end
    os.remove(S.oldTokenPath())
    return say("<grey>NONE<reset> -- the token is removed")
  end
  if value == "paste" then
    if not getClipboardText then return say("<indian_red>FAILED<reset> -- this Mudlet has no getClipboardText; type: fightlog token [token]") end
    local ok, clip = pcall(getClipboardText)
    value = ok and tostring(clip or ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("^[Bb]earer%s+", "") or ""
    if value == "" then return say("<indian_red>REFUSED<reset> -- the clipboard is empty: copy the token first") end
  end
  if value == "" then
    if readToken() then return say("<green>SET<reset> -- a token is stored (it is never shown). Replace: fightlog token paste; remove: fightlog token clear") end
    return needToken()
  end
  if #value < 8 or #value > 512 or not value:find("^[%w%-%._~%+/=]+$") then
    return say("<indian_red>REFUSED<reset> -- that is not a token (letters, digits and - . _ ~ + / = only, 8 to 512 characters)")
  end
  if not S.tokenPath() then
    return say("<indian_red>REFUSED<reset> -- no folder outside the profile for the token (LOCALAPPDATA is not set): the profile folder can sync to the cloud, so it is not stored")
  end
  makeDir(S.tokenPath():match("^(.*)[/\\][^/\\]+$") or "")
  local f = io.open(S.tokenPath(), "wb")
  if not f or not f:write(value) then
    if f then f:close() end
    return say("<indian_red>FAILED<reset> -- cannot write " .. S.tokenPath())
  end
  f:close()
  os.remove(S.oldTokenPath() ~= S.tokenPath() and S.oldTokenPath() or "")
  say("<green>SET<reset> -- the token is stored in " .. S.tokenPath() .. " (never shown, never in git, not in the profile folder)")
end

function S.shared()
  local list, bad = S.index()
  if #list == 0 then
    say("<grey>NONE<reset> -- nothing shared yet" .. (bad > 0 and (" (" .. bad .. " lines of the list did not parse)") or ""))
    return
  end
  say("<white>SHARED<reset> -- " .. #list .. " paste" .. (#list == 1 and "" or "s") .. ", newest first" .. (bad > 0 and (" (" .. bad .. " bad lines skipped)") or ""))
  local shown = 0
  for i = #list, 1, -1 do
    local e = list[i]
    shown = shown + 1
    if shown > S.LIST_MAX then
      if cecho then cecho("\n  <grey>... " .. (#list - S.LIST_MAX) .. " older in " .. S.indexPath() .. "<reset>") end
      break
    end
    local u = safeUrl(e.url)
    if cecho and u then
      cecho(string.format("\n  <grey>%s<reset> <white>%s<reset> vs %s (%s)  ", tostring(e.date or "?"), tostring(e.result or "?"),
        alnum(e.opponent, 20), alnum(e.oppclass, 15)))
      showUrl(u, tostring(e.paste_id):match("^[%w_%-]+$"))
      if e.posted then cecho("  <grey>posted<reset>")
      elseif S.readWebhook() and e.paste_id and tostring(e.paste_id):find("^[%w_%-]+$") then
        cecho("  ")
        if e.pending then cecho("<goldenrod>unconfirmed<reset> ") end
        postLinks(e, false)                                  -- the first click says when it was sent; only ITS [post again] posts
      end
    end
  end
end

-- `fightlog <word> <rest>` for the words of this script. Returns true when it took the word.
function S.command(w1, rest)
  if w1 == "token" then S.setToken(rest) return true end
  if w1 == "shared" then S.shared() return true end
  if w1 == "discord" then S.discordCommand(rest) return true end
  if w1 == "last" then S.last() return true end
  if w1 == "prompt" and (rest == "on" or rest == "off") then
    cfg().prompt = (rest == "on")
    say("fight log prompt: " .. (rest == "on" and "<green>ON<reset>" or "<grey>OFF<reset>"))
    return true
  end
  return false
end

function S.status()
  local list = S.index()
  say("fight share: token " .. (readToken() and "<green>SET<reset>" or "<indian_red>MISSING<reset> (fightlog token)")
    .. " | prompt " .. (cfg().prompt == false and "<grey>OFF<reset>" or "<green>ON<reset>") .. " | shared " .. #list
    .. " (fightlog shared)")
  local w = S.readWebhook()
  say("  Discord: webhook " .. (w and "<green>SET<reset>" or "<grey>not set<reset>") .. (w and (" | thread " .. (S.readThread() and "<green>SET<reset>" or "<indian_red>MISSING<reset>")
    .. " | posting " .. (discordOn() and "<green>ON<reset>" or "<grey>OFF<reset>")) or "") .. " (fightlog discord)")
end

-- Handlers live for the session; a reload kills the old ones first (ids on ataxiaTemp, never saved).
ataxiaTemp = ataxiaTemp or {}
if ataxiaTemp.fightShareHandlers and killAnonymousEventHandler then
  for _, id in ipairs(ataxiaTemp.fightShareHandlers) do pcall(killAnonymousEventHandler, id) end
end
ataxiaTemp.fightShareHandlers = {}
if registerAnonymousEventHandler then
  local h = ataxiaTemp.fightShareHandlers
  local function on(event, fn)
    h[#h + 1] = registerAnonymousEventHandler(event, function(...)
      local ok, err = pcall(fn, ...)
      if not ok then pcall(say, "<indian_red>FAILED<reset> -- fight share: " .. tostring(err)) end
    end)
  end
  on("sysPostHttpDone", function(...) S.onPostDone(...) end)
  on("sysPostHttpError", function(...) S.onPostError(...) end)
  on("sysPostHttpDone", function(...) S.onDiscordDone(...) end)
  on("sysPostHttpError", function(...) S.onDiscordError(...) end)
  on("sysDeleteHttpDone", function(...) S.onDeleteDone(...) end)
  on("sysDeleteHttpError", function(...) S.onDeleteError(...) end)
end
