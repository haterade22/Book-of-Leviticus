--[[mudlet
type: script
name: Talismans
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

-- TALISMAN TRACKER: `levi talismans`. What is missing for each talisman that is not complete.
--
-- The maintainer (2026-12-14): "implement a system that tells me what talisman pieces I am missing from completing
-- the whole talisman", and "capture and record what talisman I want to complete so it can track what is important
-- to me". The rules and the raw game text: kb/items/talismans.md. The design: .claude/projects/talismans/README.md.
--
-- It only ASKS the game: TALISMAN LIST, TALISMAN PIECES (it follows MORE), and TALISMAN INFO <keyword> for each
-- talisman that is not complete (the answer is fixed, so it is cached). It never sends COMBINE, SPLIT, TRADE,
-- COMPLETE or a buy: the commands are listed for the player to type.
--
-- Saved (on `ataxia`, data only): ataxia.talismans = { info = { [keyword] = {name, set, at, pieces = {{key, level, count,
-- name}}} }, wanted = { [keyword] = {name, added, noted} }, done = { [keyword] = epoch } }.
-- Session (ataxiaTemp): talisJob, the one query in flight with its temp trigger and timers; talisSeen, the last LIST.

ataxiaTemp = ataxiaTemp or {}
ataxiaTalis = ataxiaTalis or {}
local P = ataxiaTalis

local IDLE = 3     -- seconds without a line: the answer has ended (or never came)
local HARD = 40    -- seconds for one query, however many lines come
local SAFE_HP = 90

local function say(s)
  if leviEcho then leviEcho("talis", s) elseif ataxiaEcho then ataxiaEcho("[talis] " .. s) else cecho("\n[talis] " .. s) end
end
local function row_(s) cecho("\n" .. s) end
local function key(s) return (tostring(s or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")) end
local function now() return getEpoch and getEpoch() or os.time() end

-- The saved table, read each time: a load of the settings replaces `ataxia`.
local function D()
  ataxia = ataxia or {}
  local d = ataxia.talismans
  if type(d) ~= "table" then d = {}; ataxia.talismans = d end
  d.info, d.wanted = d.info or {}, d.wanted or {}
  d.seen = nil   -- what LIST showed last is session state (ataxiaTemp), never saved
  return d
end

-- What the last LIST showed: { [keyword] = {name, complete, owned} }. For `want`; lost with the session.
local function seenList()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.talisSeen = ataxiaTemp.talisSeen or {}
  return ataxiaTemp.talisSeen
end

local function save() if ataxia_saveSettings then pcall(ataxia_saveSettings) end end

-- ---------------------------------------------------------------------------------------------
-- The parsers (pure: a line in, the state out)
-- ---------------------------------------------------------------------------------------------

-- TALISMAN PIECES: "B 3   a Black Dragon's claw   1     Dragon     blackdragonclaw". The group header
-- ("      blackdragonpieces") and the table head say nothing we need.
function P.pieceRow(l)
  local n, name, level, set, kw = l:match("^%a?%s+(%d+)%s+(.-)%s+(%d+)%s+(%S+)%s+([%w']+)%s*$")
  if not n then return nil end
  return { key = kw, level = tonumber(level), count = tonumber(n), name = name, set = set }
end

-- TALISMAN LIST rows are fixed width: a name column of 46, then the second column, then the keyword. A talisman:
-- "a crumpled map     falleneld khalas". A set: "Dragon   6/6   dragon". An incomplete talisman:
-- "a jar of withered brains   1/4   brainjar". A line of any other shape (a say, a room line) is no row.
function P.listRow(table_, l)
  if #l < 48 or l:sub(46, 46) ~= " " then return nil end
  local name = (l:sub(1, 46):gsub("%s+$", ""))
  local rest = l:sub(47)
  if name == "" then return nil end
  if table_ == "set" then
    local set, kw = rest:match("^(%S+)%s+([%w']+)%s*$")
    if set then return { name = name, set = set, key = kw } end
  else
    local a, b, kw = rest:match("^(%d+)/(%d+)%s+([%w']+)%s*$")
    if a then return { name = name, have = tonumber(a), total = tonumber(b), key = kw } end
  end
end

-- One line of a query's answer. q.kind is "list", "pieces" or "info". Returns true when the line is part of the
-- answer (a head, a rule, a row, an INFO field), false for any other line of the game.
function P.parse(q, l)
  if q.kind == "pieces" then
    -- One head for each listing, also over several pages: a second one is a second listing (the player typed it), and only the last one counts.
    if l:find("^Num%s+Name%s+Level") then q.header, q.held, q.rows = true, {}, 0; return true end
    if l:find("^%-%-%-%-") then return q.header == true end
    if l:find("^%s+[%w']+pieces%s*$") then return q.header == true end
    local r = q.header and P.pieceRow(l)
    if r then
      q.held[r.key] = q.held[r.key] or {}
      q.held[r.key][r.level] = (q.held[r.key][r.level] or 0) + r.count
      q.rows = q.rows + 1
      return true
    end
    return false
  elseif q.kind == "list" then
    local head = l:match("^Name%s+(%a+)%s+Keyword")
    if head then
      head = head:lower()
      q.table = head == "set" and "set" or head == "status" and "sets" or head == "pieces" and "incomplete" or nil
      q.rule = false
      return q.table ~= nil
    end
    if not q.table then return false end
    if l:find("^%-%-%-%-") then
      if q.rule then
        if q.table == "incomplete" then q.sawIncomplete = true end
        if q.table == "sets" then q.sawSets = true end
        q.table = nil
      end
      q.rule = true
      return true
    end
    if not q.rule then return false end
    if q.table == "set" then
      local r = P.listRow("set", l)
      if r then q.complete[r.key] = r.name; return true end
    else
      local r = P.listRow("count", l)
      if r and q.table == "sets" then
        q.sets[#q.sets + 1] = { name = r.name, have = r.have, total = r.total, key = r.key }
        return true
      elseif r then
        q.incomplete[r.key] = { name = r.name, have = r.have, total = r.total }
        return true
      end
    end
    return false
  elseif q.kind == "info" then
    local v = l:match("^Name:%s*(.+)$")
    if v then
      if q.set then q.done = true else q.name = v end -- after our own "Set:" it is the answer to another question: ours has ended
      return true
    end
    -- The answer starts with its name. Mudlet also shows the line that ended the last answer to the trigger of this query.
    if not q.name then return false end
    v = l:match("^Keyword:%s*(%S+)")
    if v then
      if key(v) ~= key(q.kw) then q.name = nil end -- a late answer, or one that the player asked for: not ours, ours may still come
      return true
    end
    if l:find("^Pieces:") then q.inPieces = true; return true end
    local n, name, kw, lv = l:match("^%((%d+)%)%s+(.-)%s+%(([^%s%)]+)%),%s*level%s+(%d+)%s*$")
    if n and q.inPieces then
      q.pieces[#q.pieces + 1] = { key = kw, level = tonumber(lv), count = tonumber(n), name = name }
      return true
    end
    v = l:match("^Set:%s*(.+)$")
    if v then q.set = v; return true end
    v = l:match("^Can be completed at:%s*(.+)$")
    if v then q.at = v; return true end
    if l:find("^Description:") then q.done = true; return true end
  end
  return false
end

-- ---------------------------------------------------------------------------------------------
-- The maths: one requirement against the pieces we hold
-- ---------------------------------------------------------------------------------------------

-- The pieces of each lower level that `k` pieces of level `L` need: create[l] = what must still be made at level l.
-- create[1] > 0 is the number of level-1 pieces that we lack.
local function chain(held, L, k)
  local create = { [L] = k }
  for l = L - 1, 1, -1 do
    local needAt = create[l + 1] * 2
    create[l] = needAt - math.min(held[l] or 0, needAt)
  end
  return create
end

local function combineSteps(create, L)
  local steps = {}
  for l = 1, L - 1 do
    if create[l + 1] > 0 then steps[#steps + 1] = { level = l, times = create[l + 1], verb = "COMBINE" } end
  end
  return steps
end

-- held: { [level] = count } of one piece keyword. Needs `n` pieces of level `L`.
-- HAVE; COMBINE (steps from the lowest level up: { {level =, times =, verb =} }); SPLIT (pieces of a higher level
-- split down, any count, then what is still short is combined); MISSING (short1 = level-1 pieces we lack, in all).
-- COMBINE comes first when it can do it all: it uses the lower pieces and keeps the higher ones.
function P.plan(held, L, n)
  held = held or {}
  local have = held[L] or 0
  if have >= n then return { status = "have" } end
  local need = n - have
  local create = chain(held, L, need)
  if create[1] == 0 then return { status = "combine", steps = combineSteps(create, L) } end
  local levels = {}
  for m, c in pairs(held) do if m > L and c > 0 then levels[#levels + 1] = m end end
  table.sort(levels)
  if #levels == 0 then return { status = "missing", short1 = create[1] } end

  -- One piece of level m gives `t` pieces of level L: split it, then split the halves that are needed.
  local splits = {}
  local function produce(m, t)
    if m == L then return end
    splits[m] = (splits[m] or 0) + 1
    local a = math.min(t, 2 ^ (m - 1 - L))
    produce(m - 1, a)
    if t - a > 0 then produce(m - 1, t - a) end
  end
  local remaining = need
  for _, m in ipairs(levels) do
    for _ = 1, held[m] do
      if remaining <= 0 then break end
      local t = math.min(remaining, 2 ^ (m - L))
      produce(m, t)
      remaining = remaining - t
    end
  end
  local rest = remaining > 0 and chain(held, L, remaining) or nil
  if rest and rest[1] > 0 then return { status = "missing", short1 = rest[1], higher = levels[1] } end
  local steps = {}
  for m = levels[#levels], L + 1, -1 do
    if splits[m] then steps[#steps + 1] = { level = m, times = splits[m], verb = "SPLIT" } end
  end
  if rest then for _, s in ipairs(combineSteps(rest, L)) do steps[#steps + 1] = s end end
  return { status = "split", steps = steps, from = levels[1] }
end

-- info: the cached INFO of one talisman. held: { [keyword] = { [level] = count } }.
function P.analyse(info, held)
  local a = { rows = {}, have = 0, combine = 0, split = 0, missing = 0, short1 = 0, total = #info.pieces }
  for _, r in ipairs(info.pieces) do
    local p = P.plan(held[r.key], r.level, r.count)
    p.key, p.level, p.count, p.name = r.key, r.level, r.count, r.name
    a.rows[#a.rows + 1] = p
    if p.status == "missing" then
      a.missing, a.short1 = a.missing + 1, a.short1 + p.short1
    else
      a[p.status] = a[p.status] + 1
    end
  end
  a.state = a.missing > 0 and "partial" or a.combine > 0 and "combine" or a.split > 0 and "split" or "ready"
  return a
end

-- Fewest missing pieces first, then the fewest level-1 pieces, then the name.
function P.order(list)
  table.sort(list, function(x, y)
    if x.a.missing ~= y.a.missing then return x.a.missing < y.a.missing end
    if x.a.short1 ~= y.a.short1 then return x.a.short1 < y.a.short1 end
    return key(x.name) < key(y.name)
  end)
end

-- ---------------------------------------------------------------------------------------------
-- The query engine: one at a time, one temp trigger, a timeout for each
-- ---------------------------------------------------------------------------------------------

local function job() return ataxiaTemp.talisJob end

local function killQuery(j)
  if j.trigger then pcall(killTrigger, j.trigger); j.trigger = nil end
  if j.idle then pcall(killTimer, j.idle); j.idle = nil end
  if j.hard then pcall(killTimer, j.hard); j.hard = nil end
end

local function drop(j)
  killQuery(j)
  if ataxiaTemp.talisJob == j then ataxiaTemp.talisJob = nil end
end

-- Why we must not send now, or nil.
local function danger()
  local ex = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.explore
  if ex and ex.on and not ex.pausedAtBoon then return "the explorer is on" end
  if ataxiaBasher and ataxiaBasher.enabled and ataxia and type(ataxia.denizensHere) == "table"
    and next(ataxia.denizensHere) then
    return "the basher is on and a denizen is here"
  end
  if ataxiaTemp and ataxiaTemp.fightlog then return "a fight is being recorded (fightlog)" end
  local hp = tonumber(ataxia and ataxia.vitals and ataxia.vitals.hpp)
  if hp and hp < SAFE_HP then return "your health is below " .. SAFE_HP .. "%" end
end

local next_

local function fail(j, why)
  drop(j)
  say("<indian_red>FAILED<reset> " .. why .. " Your talismans are as they were. Try `levi talismans` again.")
end

-- Every send of this tracker goes through here, so a fight that starts in the middle stops it.
local function sendChecked(j, cmd)
  local why = danger()
  if why then
    drop(j)
    say("<goldenrod>HOLD<reset> Stopped before " .. cmd:upper() .. ", because " .. why .. ". Nothing more is sent; try again when it is quiet.")
    return false
  end
  send(cmd, false)
  return true
end

-- An error inside a trigger or a timer reaches nobody: say it.
local function guarded(fn, ...)
  local ok, e = pcall(fn, ...)
  if ok then return end
  local j = job()
  if j then return fail(j, "A line of the game broke the reader (" .. tostring(e) .. ").") end
  say("<indian_red>FAILED<reset> The report broke (" .. tostring(e) .. ").")
end

local function endQuery(j, byIdle)
  local q = j.cur
  killQuery(j)
  j.cur = nil
  if q.kind == "list" then
    -- The pager prints no footer after the last page: the list has ended when its last table is closed (or, with
    -- no incomplete talisman, its sets table), and no MORE is waiting.
    if byIdle and not (q.sawIncomplete or (q.sawSets and not q.more) or q.ended) then
      return fail(j, "TALISMAN LIST did not end.")
    end
    j.list = q
  elseif q.kind == "pieces" then
    if q.lines == 0 and byIdle then return fail(j, "TALISMAN PIECES gave no answer.") end
    q.partial = byIdle and q.more and not q.ended
    j.pieces = q
  else
    -- "Set:" comes after the pieces in all 36 captured answers. Some have no "Description:" line behind it (aeyr, thoth): silence ends those.
    if q.set and #q.pieces > 0 then
      D().info[key(q.kw)] = { name = q.name, set = q.set, at = q.at, pieces = q.pieces, when = now() }
    else
      j.silent = j.silent or {}
      j.silent[#j.silent + 1] = key(q.kw)
    end
  end
  next_(j)
end

local function arm(j, q, seconds)
  if j.idle then pcall(killTimer, j.idle) end
  j.idle = tempTimer(seconds, function()
    j.idle = nil
    if job() == j and j.cur == q then guarded(endQuery, j, true) end
  end)
end

-- A line of the game, while a query is in flight (the temp trigger calls this). Only the lines of the answer count:
-- a say or a room line neither ends the query nor moves its timer.
function P.feed(l)
  local j = job()
  if not j or not j.cur then return end
  local q = j.cur
  l = tostring(l or ""):gsub("\r$", "")
  if l:find("^%[Type MORE if you wish") then
    q.more = true
    arm(j, q, IDLE)
    sendChecked(j, "MORE")
    return
  end
  -- The end line of a pager. One that comes before any line of this answer is the last answer's: ignore it.
  if q.lines > 0 and l:find('^An unseen presence whispers in your ear, "There is no more, friend%."') then
    q.ended = true
    return endQuery(j)
  end
  if P.parse(q, l) then
    q.more = false
    if q.kind == "info" and not q.name then -- the answer to another question: ours has not begun
      q.lines = 0
      return arm(j, q, IDLE * 2)
    end
    q.lines = q.lines + 1
    arm(j, q, IDLE)
    if q.kind == "info" and q.done then return endQuery(j) end
    if q.kind == "list" and q.sawIncomplete then return endQuery(j) end
  end
end

local function newQuery(kind, cmd, kw)
  return { kind = kind, cmd = cmd, kw = kw, lines = 0, rows = 0, held = {}, complete = {}, incomplete = {}, sets = {},
    pieces = {}, table = nil }
end

next_ = function(j)
  if job() ~= j then return end
  local q = table.remove(j.queue, 1)
  if not q then
    drop(j)
    return j.done(j)
  end
  j.cur = q
  -- The trigger sees each line of the game while one query runs; P.feed ignores what is not part of the answer.
  j.trigger = tempRegexTrigger("^", function() guarded(P.feed, line) end)
  arm(j, q, IDLE * 2)
  j.hard = tempTimer(HARD, function()
    j.hard = nil
    if job() == j and j.cur == q then fail(j, "The game took more than " .. HARD .. " seconds to answer " .. q.cmd:upper() .. ".") end
  end)
  sendChecked(j, q.cmd)
end

-- Starts a job: queue of queries, done(j) when all have ended. Nothing starts in danger or twice. Returns true if started.
local function start(queue, done)
  local j = job()
  if j then say("<goldenrod>WAIT<reset> I wait for the game's answer to " .. (j.cur and j.cur.cmd:upper() or "the last query") .. ".") return false end
  local why = danger()
  if why then say("Not now, because " .. why .. ". I send nothing while you fight; try again when it is quiet.") return false end
  j = { queue = queue, done = done }
  ataxiaTemp.talisJob = j
  next_(j)
  return true
end

-- ---------------------------------------------------------------------------------------------
-- The report
-- ---------------------------------------------------------------------------------------------

local function plural(n, one, many) return n .. " " .. (n == 1 and one or many) end

local function stepText(r)
  local out = {}
  for _, s in ipairs(r.steps or {}) do
    out[#out + 1] = { cmd = "TALISMAN " .. (s.verb or "COMBINE") .. " " .. r.key .. " " .. s.level, times = s.times }
  end
  return out
end

-- The text of one requirement row, as a list of coloured lines.
function P.rowLines(r)
  local out = {}
  local what = r.key .. " L" .. r.level .. (r.count > 1 and (" x" .. r.count) or "")
  if r.status == "have" then
    out[1] = "<green>HAVE<reset>    " .. what
  elseif r.status == "combine" or r.status == "split" then
    out[1] = "<goldenrod>" .. (r.status == "combine" and "COMBINE" or "SPLIT") .. "<reset> " .. what
    for _, s in ipairs(stepText(r)) do
      out[#out + 1] = "  <cyan>" .. s.cmd .. "<reset>" .. (s.times > 1 and (" <white>x" .. s.times .. "<reset>") or "")
    end
  else
    out[1] = "<indian_red>MISSING<reset> " .. what .. ": <white>" .. plural(r.short1, "level-1 piece", "level-1 pieces")
      .. "<reset> more"
    if r.higher then
      out[#out + 1] = "  <grey>you hold a level " .. r.higher .. " piece: TALISMAN SPLIT brings it down<reset>"
    end
  end
  return out
end

local function setOf(snap, info)
  local s = key(info and info.set)
  if s == "" then return nil end
  for _, st in ipairs(snap.sets or {}) do
    local n, k = key(st.name), key(st.key)
    if n == s or k == s or n:sub(1, #s) == s or s:sub(1, #n) == n then return st end
  end
end

local function showBlock(e, full)
  local a = e.a
  local own = e.owned and " <grey>(owned: pieces for another)<reset>" or ""
  local tag = a.state == "ready" and "<green>READY<reset> " or a.state == "combine" and "<goldenrod>COMBINE<reset> "
    or a.state == "split" and "<goldenrod>SPLIT<reset> " or ""
  row_(string.format("<white>%s<reset> <grey>(%s)<reset> %s<grey>%d of %d pieces<reset>%s", e.name, e.key, tag,
    a.have + a.combine + a.split, a.total, own))
  for _, r in ipairs(a.rows) do
    if full or r.status ~= "have" then
      for _, t in ipairs(P.rowLines(r)) do row_("    " .. t) end
    end
  end
end

-- snap = { list =, pieces =, notes = }; arg = "", "wanted", a keyword, or a set.
function P.build(snap)
  local d = D()
  local list, held = snap.list, snap.pieces.held
  local entries, byKey = {}, {}
  local function add(kw, name)
    if byKey[kw] then return end
    local info = d.info[kw]
    if not info then
      snap.noInfo = snap.noInfo or {}
      snap.noInfo[#snap.noInfo + 1] = kw
      return
    end
    local e = { key = kw, name = info.name or name or kw, info = info, owned = list.complete[kw] ~= nil, a = P.analyse(info, held), wanted = d.wanted[kw] ~= nil }
    byKey[kw] = e
    entries[#entries + 1] = e
  end
  for kw, r in pairs(list.incomplete) do add(kw, r.name) end
  for kw in pairs(d.wanted) do if not list.complete[kw] and not list.incomplete[kw] then add(kw) end end
  return entries, byKey
end

-- What to tell once about a wanted talisman. Returns lines, and changes the saved list.
function P.notify(snap, byKey)
  local d, out = D(), {}
  local kws = {}
  for kw in pairs(d.wanted) do kws[#kws + 1] = kw end
  table.sort(kws)
  for _, kw in ipairs(kws) do
    local w = d.wanted[kw]
    if snap.list.complete[kw] and not snap.list.incomplete[kw] then
      out[#out + 1] = "wanted: " .. (w.name or kw) .. " is complete. It is off your list."
      d.wanted[kw] = nil
      d.done = d.done or {}
      d.done[kw] = now()
    else
      local e = byKey[kw]
      local st = e and e.a.state
      if (st == "ready" or st == "combine" or st == "split") and w.noted ~= st then
        out[#out + 1] = "wanted: " .. e.name .. " can be " .. (st == "ready" and "completed now (TALISMAN COMPLETE " .. kw .. ")"
          or ("made by " .. (st == "combine" and "combining" or "splitting") .. " now (`levi talismans " .. kw .. "` has the commands)"))
      end
      w.noted = st
    end
  end
  return out
end

function P.report(snap, arg)
  local d = D()
  arg = key(arg)
  -- The seen list, for `want` (session only).
  local seen = {}
  ataxiaTemp.talisSeen = seen
  -- A talisman in both tables is one we own and hold pieces toward again: it is not complete for our purpose.
  for kw, n in pairs(snap.list.complete) do seen[kw] = { name = n, complete = not snap.list.incomplete[kw] } end
  for kw, r in pairs(snap.list.incomplete) do seen[kw] = { name = r.name, owned = snap.list.complete[kw] ~= nil } end
  local entries, byKey = P.build(snap)
  local notes = P.notify(snap, byKey)
  save()

  local ready, combine, split, one = 0, 0, 0, 0
  for _, e in ipairs(entries) do
    if e.a.state == "ready" then ready = ready + 1 elseif e.a.state == "combine" then combine = combine + 1
    elseif e.a.state == "split" then split = split + 1
    elseif e.a.missing == 1 then one = one + 1 end
  end
  local filter, wantedOnly
  if arg == "wanted" then wantedOnly = true
  elseif arg ~= "" then
    if byKey[arg] then filter = { kw = arg }
    else
      local isSet
      for _, st in ipairs(snap.list.sets) do if key(st.name) == arg or key(st.key) == arg then isSet = st end end
      if isSet then filter = { set = isSet }
      elseif seen[arg] and seen[arg].complete then
        say("<green>DONE<reset> " .. seen[arg].name .. " is complete.")
        for _, n in ipairs(notes) do say(n) end
        return
      else
        say("No talisman or set called `" .. arg .. "`. `levi talismans` shows them all.")
        for _, n in ipairs(notes) do say(n) end
        return
      end
    end
  end

  say(string.format("TALISMANS -- %d incomplete: %d ready, %d by combining, %s%d one piece away",
    #entries, ready, combine, split > 0 and (split .. " by splitting, ") or "", one))
  if snap.pieces.partial then row_("<goldenrod>WAIT<reset> <grey>TALISMAN PIECES ended without its last line; the list may be short.<reset>") end
  for _, n in ipairs(notes) do say(n) end

  local wanted = {}
  for _, e in ipairs(entries) do if e.wanted then wanted[#wanted + 1] = e end end
  P.order(wanted)
  local function wantedBlock()
    row_("<grey>WANTED<reset>")
    if #wanted == 0 then
      row_("  <grey>none. `levi talismans want <keyword>` adds one.<reset>")
    end
    for _, e in ipairs(wanted) do showBlock(e, true) end
  end

  if filter and filter.kw then
    showBlock(byKey[filter.kw], true)
    local info = byKey[filter.kw].info
    if info.at then row_("    <grey>Can be completed at: " .. info.at .. "<reset>") end
  elseif wantedOnly then
    wantedBlock()
  else
    -- A set filter shows that set only, wanted talismans of it included and every row in full.
    if not (filter and filter.set) then wantedBlock() end
    local sets, order = {}, {}
    for _, e in ipairs(entries) do
      if filter and filter.set or not e.wanted then
        local st = setOf(snap.list, e.info)
        local sname = st and st.name or (e.info.set or "other")
        if not filter or not filter.set or key(filter.set.name) == key(sname) then
          if not sets[sname] then sets[sname] = { st = st, list = {} }; order[#order + 1] = sname end
          table.insert(sets[sname].list, e)
        end
      end
    end
    table.sort(order, function(x, y) return key(x) < key(y) end)
    for _, sname in ipairs(order) do
      local s = sets[sname]
      row_("<grey>SET " .. sname .. (s.st and (" " .. s.st.have .. "/" .. s.st.total) or "") .. "<reset>")
      P.order(s.list)
      for _, e in ipairs(s.list) do showBlock(e, filter ~= nil) end
    end
    if #order == 0 and not filter then row_("<grey>No other incomplete talisman.<reset>") end
  end
  if snap.noInfo then
    table.sort(snap.noInfo)
    row_("<goldenrod>WAIT<reset> <grey>no TALISMAN INFO for: " .. table.concat(snap.noInfo, ", ") .. "<reset>")
  end
  -- A `refresh` that got no answer for these: their rows above come from the saved one.
  local old = {}
  for _, kw in ipairs(snap.silent or {}) do if byKey[kw] then old[#old + 1] = kw end end
  if #old > 0 then row_("<goldenrod>WAIT<reset> <grey>no new TALISMAN INFO for: " .. table.concat(old, ", ") .. "; you see the saved one.<reset>") end
  row_("<grey>Commands are listed only. Type them yourself; this never combines, splits, trades or completes.<reset>")
end

-- ---------------------------------------------------------------------------------------------
-- Commands
-- ---------------------------------------------------------------------------------------------

-- The queries that a report needs: LIST and PIECES, then INFO for each incomplete talisman we do not know (`all`: for each one; an answer then
-- replaces the saved one, and what gets no answer keeps it).
local function afterBasics(j, all)
  local d = D()
  local need, seen = {}, {}
  local function ask(kw)
    if not seen[kw] and (all or not d.info[kw]) then seen[kw] = true; need[#need + 1] = kw end
  end
  local kws = {}
  for kw in pairs(j.list.incomplete) do kws[#kws + 1] = kw end
  for kw in pairs(d.wanted) do
    if not j.list.incomplete[kw] and not j.list.complete[kw] then kws[#kws + 1] = kw end
  end
  table.sort(kws)
  for _, kw in ipairs(kws) do ask(kw) end
  for _, kw in ipairs(need) do j.queue[#j.queue + 1] = newQuery("info", "talisman info " .. kw, kw) end
end

local function runReport(arg, refresh)
  local queue = { newQuery("list", "talisman list"), newQuery("pieces", "talisman pieces") }
  local expanded
  local function finish(j)
    if not expanded then
      expanded = true
      -- LIST and PIECES have answered: ask INFO for what we do not know, then report.
      if not (j.list and j.pieces) then return fail(j, "The game's lists did not come.") end
      j.queue = {}
      afterBasics(j, refresh)
      if #j.queue > 0 then
        ataxiaTemp.talisJob = j
        return next_(j)
      end
    end
    P.report({ list = j.list, pieces = j.pieces, silent = j.silent }, arg)
  end
  start(queue, finish)
end

local function wantNow(kw, name)
  local d = D()
  d.wanted[kw] = { name = name, added = now() }
  save()
  say("<green>SET<reset> wanted: " .. name .. " (" .. kw .. "). `levi talismans wanted` shows where it stands.")
end

local function want(arg)
  local kw = key(arg)
  if kw == "" then return say("`levi talismans want <keyword>`: the keyword is in TALISMAN LIST, e.g. blackdragon.") end
  if not kw:match("^[%w']+$") then
    return say("<indian_red>REFUSED<reset> A keyword is letters and digits only (e.g. blackdragon); `" .. kw .. "` is sent to nobody.")
  end
  local d = D()
  if d.wanted[kw] then return say("<grey>" .. (d.wanted[kw].name or kw) .. " is on your list already.<reset>") end
  local seen = seenList()[kw]
  if seen and seen.complete then return say("<green>DONE<reset> " .. seen.name .. " is complete already.") end
  if d.info[kw] then return wantNow(kw, d.info[kw].name) end
  if seen then return wantNow(kw, seen.name) end
  -- Not known yet: the game answers TALISMAN INFO for a real talisman only.
  start({ newQuery("info", "talisman info " .. kw, kw) }, function(j)
    local info = D().info[kw]
    if info then
      wantNow(kw, info.name)
    else say("<indian_red>REFUSED<reset> The game gave no TALISMAN INFO for `" .. kw .. "`. The keywords are in `talisman list`.") end
  end)
end

local function unwant(arg)
  local kw = key(arg)
  local d = D()
  if kw == "" then return say("`levi talismans unwant <keyword>`.") end
  if not d.wanted[kw] then return say("<grey>" .. kw .. " is not on your wanted list.<reset>") end
  local name = d.wanted[kw].name or kw
  d.wanted[kw] = nil
  save()
  say("<green>DONE<reset> " .. name .. " is off your wanted list.")
end

-- `levi talismans [<set>|<talisman>|wanted|refresh|want <keyword>|unwant <keyword>]`
function ataxiaTalis_command(arg)
  arg = tostring(arg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local verb, rest = arg:match("^(%S+)%s*(.*)$")
  verb = key(verb)
  if verb == "want" then return want(rest) end
  if verb == "unwant" then return unwant(rest) end
  if verb == "refresh" then return runReport("", true) end
  return runReport(arg)
end

-- A stocking award line ("You have been awarded with the parchment for a crumpled map talisman piece!", trigger 807):
-- one short echo when the talisman is on the wanted list. The line has no level.
function ataxiaTalis_award(part, talisman)
  local function bare(s) return (key(s):gsub("^an? ", ""):gsub("^the ", "")) end
  local want_ = bare(talisman)
  for kw, w in pairs(D().wanted) do
    if bare(w.name) == want_ then
      say("wanted: " .. w.name .. " -- got " .. tostring(part))
      return kw
    end
  end
end

-- Reload-safe: no query of the old code goes on.
if ataxiaTemp.talisJob then drop(ataxiaTemp.talisJob) end
