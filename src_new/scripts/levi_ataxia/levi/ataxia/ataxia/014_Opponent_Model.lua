--[[mudlet
type: script
name: Opponent Model
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Combat
- Offensive Things
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- THE LIVE OPPONENT MODEL (ataxiaOpponent). The maintainer, 2026-12-17: "a fully adaptive system that continuously
-- autonomously learns what the opponent is doing and changes to still accomplish our objective which is to kill him".
-- This is the shared layer: it LEARNS, per opponent name, and never sends anything. The class offenses read it.
-- System doc: .claude/projects/opponent-model/README.md, "The live layer" (the API contract is there).
--
-- What it learns from: ONLY game lines and the tracker's landing event, never a key press.
--   * a landing: the tracker's "tar afflicted" event (ataxia/017 tarAffed and its siblings, raised on the game's hit
--     line) for our target. The fight log writes the same event as its `+tar` rows, so a filed log replays exactly.
--   * a cure: his third-person line (eat, smoke, apply, sip, focus, tree, and the class cures of class-cures.md),
--     read by one catch-all line trigger that returns at once on a line without his name.
--   * habits: his shield line, his parry line, his attack lines (to give our own limb hits, "self limb damaged" of the
--     self limb counter, to him), the class detector ("attacker class detected") and the player database for his class.
--
-- The cure-order rule is a PORT of the offline learner (tools/opponent_model.py, class Learner, learned_order); the
-- data is ataxiaOpponentData (013, generated from the same kb tables by tools/opponent_live_data.py). The replay
-- tool tools/opponent_live.py runs this file over the filed logs and checks that both cast the same votes.
--
-- The contract (names kept for the class offenses):
--   ataxiaOpponent.cureOrder(name)        -> list (soonest cured first), confidence 0..1, "MODEL"|"DEFAULT"
--   ataxiaOpponent.rank(name, aff)        -> position in that list (1 = cured first; HIGHER = CURED LATER), conf, source
--   ataxiaOpponent.clock(name, channel)   -> seconds (his median gap on that channel) or nil
--   ataxiaOpponent.habit(name, habit)     -> number or nil
--   ataxiaOpponent.limbPace(name, limb)   -> his hits on our limb per 10 s, or nil
--   ataxiaOpponent.summary(name)          -> one line of text, for the decision log
-- It WRITES ataxiaTemp.opponentOrder[target] = { aff = rank } (higher = cured later: pariah/001 pariah.cureOrder reads
-- that sense) only while the model is confident; otherwise it removes it, and the reader falls back to the package's
-- priorities. A class must never act on noise.

ataxiaTemp = ataxiaTemp or {}
ataxiaOpponent = ataxiaOpponent or {}
local O = ataxiaOpponent

O.REACT_MARGIN = 0.3   -- s an affliction must have been on before a cure may vote over it (the learner's react_margin)
O.SMOKE_WATCH = 3.0    -- s with no smoke after a smoke-cured landing: the smoke blocker was still on (WEAK)
O.FIGHT_GAP = 120      -- s with nothing from him: a new fight (his old afflictions are gone)
O.MIN_VOTES = 6        -- decisive votes (strong 1, weak 0.5) before the learned order is used
O.CONF_K = 6           -- confidence = votes / (votes + CONF_K)
O.MIN_SCORED = 5       -- scored predictions before "the model predicts worse than the default" can veto it
O.MAX_LIST = 40        -- samples kept per clock or habit list in the saved file
O.HIT_LINK = 1.0       -- s from his attack line to our limb hit, to give the hit to him
O.LIMB_WINDOW = 30     -- s of limb hits that limbPace reads
O.MIN_OBSERVED = 30    -- s of fight before a per-minute habit is given
O.SAVE_FILE = "levi_opponents.lua"
O.SAVE_DELAY = 20      -- s after a change before the file is written
O.LEAVE_WINDOW = 7 * 86400  -- s a leave counts as a runner habit (O.leaves)
O.LEAVE_FIGHT = 60      -- s since a hit or a line of his, either way, for a leave to count: we were fighting him
O.MAX_NAMES = 300      -- names kept in the file (the oldest go first)
O.MAX_FAULTS = 5
O.MIN_PAIR_NET = 2     -- net votes a pair needs before it moves away from the default order (one vote is noise)

local ORDER = { eat = true, smoke = true, apply = true, focus = true }     -- his priority picks the cure
local RANDOM_WITHIN = { eat = true, smoke = true }                         -- one herb or pipe takes one of its own at random
local BUSY = { eat = true, smoke = true }

local function now() return (getEpoch and getEpoch()) or os.time() end
local function say(text)
  if leviEcho then leviEcho("opp", text) elseif ataxiaEcho then ataxiaEcho(text) elseif echo then echo("\n" .. text) end
end

-- ---------------------------------------------------------------------------------------------------------------
-- The data (013), indexed once
-- ---------------------------------------------------------------------------------------------------------------
local function set(list)
  local s = {}
  for _, a in ipairs(list or {}) do s[a] = true end
  return s
end

local function union(...)
  local s = {}
  for _, t in ipairs({ ... }) do for a in pairs(t or {}) do s[a] = true end end
  return s
end

-- A Monk's two specs: the class detector names them (class_detect/001 curingsetMap "Shikudo"), class-cures.md files the
-- class cures under Monk (Fitness). Without this a Shikudo's FITNESS was never his (review of ov-int, MEDIUM).
local CLASS_ALIAS = { shikudo = "monk", tekura = "monk" }

local function normClass(c)
  if type(c) ~= "string" then return nil end
  local n = c:lower():gsub("[^%a]", "")
  return CLASS_ALIAS[n] or n
end

local IX
local function ix()
  local D = ataxiaOpponentData
  local P = ataxia_defaultCuringPrios
  if IX and IX.src == D and IX.srcPrios == P then return IX end
  IX = { src = D, srcPrios = P, eat = {}, eatAll = {}, smoke = {}, focus = {}, apply = {}, applyAll = {}, sip = {}, pool = {},
    pipes = {}, prio = {}, blockers = {}, known = {}, rows = {}, priorList = {} }
  if type(D) ~= "table" then return IX end
  for herb, list in pairs(D.eat or {}) do
    IX.eat[herb] = set(list)
    for _, a in ipairs(list) do IX.eatAll[a] = true end
  end
  for pipe, list in pairs(D.pipes or {}) do IX.pipes[pipe] = set(list) end
  IX.smoke, IX.focus, IX.pool = set(D.smoke), set(D.focus), set(D.randomPool)
  for spot, list in pairs(D.apply or {}) do IX.apply[spot] = set(list) end
  for _, s in pairs(IX.apply) do for a in pairs(s) do IX.applyAll[a] = true end end
  for item, list in pairs(D.sip or {}) do IX.sip[item] = set(list) end
  IX.blockers, IX.known = D.blockers or {}, D.known or {}
  -- The prior is the package's own table (ataxia/001 ataxia_defaultCuringPrios), the order pariah.cureOrder falls back
  -- to; catalog.md's copy (D.prio) fills in only when that function is not there (catalog.md lacks some of its rows,
  -- e.g. sandfever 4 and rebbies 7).
  IX.prio = {}
  for a, n in pairs(D.prio or {}) do IX.prio[a] = n end
  local okP, live = pcall(function() return type(P) == "function" and P() or nil end)
  if okP and type(live) == "table" then
    for a, n in pairs(live) do if type(n) == "number" then IX.prio[a] = n end end
  end
  for i, r in ipairs(D.classCures or {}) do
    IX.rows[i] = { name = r.name, kind = r.kind, classes = {}, patterns = r.patterns or {}, prefix = r.prefix,
      specific = r.specific or {}, first = r.first or {}, random = r.random or 0, pool = r.pool and set(r.pool) or nil,
      all = r.all, blockers = r.blockers or {}, blockMode = r.blockMode or "any", blockGroups = r.blockGroups or {} }
    for _, c in ipairs(r.classes or {}) do IX.rows[i].classes[normClass(c)] = true end
  end
  -- The prior order of every affliction the game knows (a missing one 26, as the offline learner has it).
  local all = {}
  for _, a in ipairs(IX.known) do all[#all + 1] = a end
  table.sort(all, function(a, b)
    local pa, pb = IX.prio[a] or 26, IX.prio[b] or 26
    if pa ~= pb then return pa < pb end
    return a < b
  end)
  IX.priorList = all
  return IX
end

function O.curable(ch, item)
  local X = ix()
  if ch == "eat" then return X.eat[item] or {} end
  if ch == "smoke" then return X.smoke end
  if ch == "apply" then
    -- "torso" is its own spot (APPLY HEALTH TO TORSO: crackedribs, grievouswounds; afflictions.json), not body.
    local loc = ({ skin = "any" })[item] or item
    return union(X.apply[loc], X.apply.any)
  end
  if ch == "focus" then return X.focus end
  if ch == "sip" then
    if type(item) ~= "string" then return {} end
    local s = {}
    for k, v in pairs(X.sip) do if item:find(k, 1, true) then for a in pairs(v) do s[a] = true end end end
    return s
  end
  if ch == "tree" then return X.pool end
  return {}
end

--- The herb or mineral named in the text of an eat line (opponent_model.CureMap.eat_item), or nil.
function O.eatItem(text)
  local X = ix()
  local words, has = {}, {}
  for w in tostring(text or ""):lower():gmatch("%a+") do words[#words + 1] = w; has[w] = true end
  if has.prickly or has.ash then return X.eat.ash and "ash" or nil end
  for _, w in ipairs(words) do if X.eat[w] then return w end end
  return nil
end

-- ---------------------------------------------------------------------------------------------------------------
-- State: one record per name on ataxiaTemp (session); the saved summary in its own file
-- ---------------------------------------------------------------------------------------------------------------
local function key(name) return type(name) == "string" and name:lower() or nil end
local function display(name) return name:sub(1, 1):upper() .. name:sub(2):lower() end

-- A target we learn about: one word of letters (a player's name). A number is a denizen.
local function isName(name) return type(name) == "string" and name:match("^%a+$") ~= nil and #name >= 3 end

local function fresh(name)
  return { name = display(name), class = nil, classHow = nil,
    -- the fight (reset by newFight)
    held = {}, seq = 0, groups = {}, nextGid = 1, watches = {}, pendingBusy = {}, lastUse = {}, useLast = {},
    tLast = nil, lastAt = nil, lastAttackAt = nil, lastGiveAt = nil, limbHits = {}, leaveTimes = {},
    -- what is learned (summed over fights; saved)
    votes = { strong = {}, weak = {} }, draws = {}, lived = {}, gaps = {}, busy = { eat = {}, smoke = {} },
    react = { eat = {}, smoke = {} }, counts = {}, opportunity = {}, shieldHp = {}, shieldAfter = {},
    score = { n = 0, model = 0, default = 0 }, observed = 0, fights = 0, gives = 0, redundant = 0, ambiguous = 0,
    violations = 0, unexplained = 0, cures = 0, ver = 0 }
end

function O.state(name, create)
  local k = key(name)
  if not k then return nil end
  ataxiaTemp.opponent = ataxiaTemp.opponent or {}
  local st = ataxiaTemp.opponent[k]
  if not st and create then
    st = fresh(name)
    ataxiaTemp.opponent[k] = st
    local cls = ataxiaNDB_getClass and ataxiaNDB_Exists and ataxiaNDB_Exists(name) and ataxiaNDB_getClass(name)
    if type(cls) == "string" and cls ~= "Unknown" and cls ~= "" then O.setClass(name, cls, "player database") end
  end
  return st
end

local function push(list, x, max)
  list[#list + 1] = x
  if max and #list > max then table.remove(list, 1) end
end

local function median(list)
  if type(list) ~= "table" or #list == 0 then return nil end
  local s = {}
  for i, v in ipairs(list) do s[i] = v end
  table.sort(s)
  local n = #s
  if n % 2 == 1 then return s[(n + 1) / 2] end
  return (s[n / 2] + s[n / 2 + 1]) / 2
end

-- The saved record of this name, when it fits this fight (no class, or the same class: a class belongs to a fight,
-- README "A class belongs to one log, not a name").
-- The file keys a record by name AND class ("saibel|monk", "saibel|?" while his class is unknown): a class switch
-- starts its own record and never overwrites the old class's. A record of an older file (key = the bare name) is read
-- while its class fits, and replaced by the keyed one at the next save.
local function storeKey(st) return key(st.name) .. "|" .. (normClass(st.class) or "?") end

local function legacyFits(st, c)
  return type(c) == "table" and not (c.class and st.class and normClass(c.class) ~= normClass(st.class))
end

-- What was learned while his class was not known ("saibel|?") fits any class: it is read until a record of his class
-- exists, and the next save merges it into that record (O.save drops the "?" one). Before, it was lost the moment his
-- class was known (review of ov-int, MEDIUM).
local function unknownKey(st) return key(st.name) .. "|?" end

function O.carry(st)
  local store = O.store()
  local c = store[storeKey(st)]
  if type(c) == "table" then return c end
  c = store[unknownKey(st)]
  if type(c) == "table" then return c end
  c = store[key(st.name)]
  if legacyFits(st, c) then return c end
  return nil
end

-- ---------------------------------------------------------------------------------------------------------------
-- The learner (a port of tools/opponent_model.py, class Learner; each method keeps its name)
-- ---------------------------------------------------------------------------------------------------------------
local function heldList(st)
  local out = {}
  for a, h in pairs(st.held) do out[#out + 1] = a end
  table.sort(out, function(a, b) return st.held[a].seq < st.held[b].seq end)
  return out
end

local function vote(st, kind, ch, a, b)
  local d = st.votes[kind][ch] or {}
  st.votes[kind][ch] = d
  local k = a .. ">" .. b
  d[k] = (d[k] or 0) + 1
  st.ver = st.ver + 1
end

local function remove(st, aff, t, ch, how)
  local h = st.held[aff]
  if not h then return end
  st.held[aff] = nil
  if h.status ~= "tainted" and (how == "certain" or how == "resolved" or how == "weak") then st.lived[aff] = true end
end

local function closeAmbiguous(st, gid)
  local g = st.groups[gid]
  if not g then return end
  st.groups[gid] = nil
  st.ambiguous = st.ambiguous + 1
  for a in pairs(g.members) do
    local h = st.held[a]
    if h and h.gid == gid then h.status, h.gid = "tainted", nil end
  end
end

local function sameItem(ch, a, b)
  if ch == "smoke" then
    for _, p in pairs(ix().pipes) do if p[a] and p[b] then return true end end
    return false
  end
  return true
end

local function resolve(st, gid, removed, kind)
  local g = st.groups[gid]
  if not g then return end
  st.groups[gid] = nil
  for a in pairs(g.members) do
    local h = st.held[a]
    if h and h.gid == gid then
      h.gid = nil
      if h.status == "maybe" then h.status = "on" end
    end
  end
  if st.held[removed] then remove(st, removed, g.t, g.channel, kind == "strong" and "resolved" or "weak") end
  local ch = g.channel
  local function votesOver()
    for _, b in ipairs(g.cleanOthers[removed] or {}) do vote(st, kind, ch, removed, b) end
    for _, b in ipairs(g.beaten) do vote(st, kind, ch, removed, b) end
  end
  if RANDOM_WITHIN[ch] then
    local same = 0
    for m in pairs(g.cands) do if sameItem(ch, m, removed) then same = same + 1 end end
    if same >= 2 then
      -- A draw inside one herb or pipe, not a vote (kb/CONFLICTS.md #107).
      st.draws[ch] = st.draws[ch] or {}
      st.draws[ch][removed] = (st.draws[ch][removed] or 0) + 1
    else
      votesOver()
    end
  elseif ORDER[ch] then
    votesOver()
  end
end

local function absence(st, aff, ch)
  local h = st.held[aff]
  if not h then return end
  if h.status == "on" then
    st.violations = st.violations + 1
    remove(st, aff, 0, ch, "disproved")
  elseif h.status == "maybe" and st.groups[h.gid] then
    resolve(st, h.gid, aff, "strong")
  else
    remove(st, aff, 0, ch, "tainted-cleared")
  end
end

local function beaten(st, ch, S, t)
  if ch ~= "eat" then return {} end
  local out, eatAll = {}, ix().eatAll
  for _, b in ipairs(heldList(st)) do
    local h = st.held[b]
    if h.status == "on" and eatAll[b] and not S[b] and t - h.t >= O.REACT_MARGIN then out[#out + 1] = b end
  end
  return out
end

local function expireWatches(st, at)
  local keep = {}
  for _, w in ipairs(st.watches) do
    if at - w.t <= O.SMOKE_WATCH then
      keep[#keep + 1] = w
    else
      local g, h = st.groups[w.gid], st.held[w.aff]
      if g and h and h.gid == w.gid then
        local others = {}
        for a in pairs(g.members) do
          if a ~= w.aff and st.held[a] and st.held[a].gid == w.gid then others[#others + 1] = a end
        end
        h.status, h.gid = "on", nil
        g.members[w.aff] = nil
        if #others == 1 then resolve(st, w.gid, others[1], "weak") end
      end
    end
  end
  st.watches = keep
end

-- The class cures that apply to him: his class's rows; with no class, every row (a line can only match its own).
local function rows(st)
  local X, c = ix(), normClass(st.class)
  if st.rowsFor == c and st.rowsList and st.rowsSrc == X then return st.rowsList end
  local out = {}
  for _, r in ipairs(X.rows) do if not c or r.classes[c] then out[#out + 1] = r end end
  st.rowsFor, st.rowsList, st.rowsSrc, st.lineCache = c, out, X, nil
  return out
end

--- Is this class cure blocked while `held` is on? Any blocker ("any"), all of them ("all": Dragonheal's weariness AND
--- recklessness), or all of one group (Bloodboil: both arms broken). opponent_model.row_blocked.
function O.rowBlocked(r, held)
  local bl = r.blockers or {}
  if #bl > 0 then
    local any, all = false, true
    for _, b in ipairs(bl) do if held[b] then any = true else all = false end end
    if (r.blockMode == "all" and all) or (r.blockMode ~= "all" and any) then return true end
  end
  for _, g in ipairs(r.blockGroups or {}) do
    local all = #g > 0
    for _, b in ipairs(g) do if not held[b] then all = false end end
    if all then return true end
  end
  return false
end

local function accrue(st, t)
  if not st.tLast then st.tLast = t return end
  local dt = t - st.tLast
  st.tLast = t
  if dt <= 0 or dt > 30 then return end
  st.observed = st.observed + dt
  local held = {}
  for a, h in pairs(st.held) do if h.status ~= "tainted" then held[a] = true end end
  for _, r in ipairs(rows(st)) do
    local blocked = r.kind == "active" and O.rowBlocked(r, held)
    if not blocked and (not st.class and not (st.seenRows or {})[r.name]) then blocked = true end
    if not blocked then
      local target
      if #r.specific > 0 and r.random == 0 then target = set(r.specific) else target = r.pool or ix().pool end
      for a in pairs(held) do
        if target[a] then st.opportunity[r.name] = (st.opportunity[r.name] or 0) + dt break end
      end
    end
  end
end

-- His defences reach "tar afflicted" too (rebounding from the rebound line, 274; shield from 275; curseward, 402): they are
-- no affliction he cures (2026-12-18, the blocked-hit census).
local DEFENCES = { curseward = true, rebounding = true, shield = true }
local function give(st, aff, t)
  if type(aff) ~= "string" or aff == "" or DEFENCES[aff] then return end
  st.gives = st.gives + 1
  st.lastGiveAt = t
  local h = st.held[aff]
  if h then
    if h.status == "on" then st.redundant = st.redundant + 1 return end
    if st.groups[h.gid] then closeAmbiguous(st, h.gid) end
  end
  local seq = h and h.seq
  if not seq then st.seq = st.seq + 1; seq = st.seq end
  st.held[aff] = { t = t, status = "on", gid = nil, seq = seq }
  local sbk = ix().blockers.smoke
  local sb = sbk and st.held[sbk]
  if ix().smoke[aff] and sb and sb.status == "maybe" then
    local g = st.groups[sb.gid]
    if g and g.clean then st.watches[#st.watches + 1] = { gid = sb.gid, t = t, aff = sbk } end
  end
end

-- Top-1 prediction, scored before the cure is charged: of the afflictions he held that this kind of cure could take
-- (eat: any herb; apply: any spot), which would he cure? Scored only when the held ones span more than the item he
-- used, so the answer is a real choice. MODEL = the learned order now; DEFAULT = the prior.
local function predict(st, ch, item, t)
  if ch ~= "eat" and ch ~= "apply" then return end
  local X = ix()
  local S = O.curable(ch, item)
  local pool = ch == "eat" and X.eatAll or X.applyAll
  local cands, inS, outS = {}, false, false
  for a, h in pairs(st.held) do
    if h.status ~= "tainted" and pool[a] and t - h.t >= O.REACT_MARGIN then
      cands[a] = true
      if S[a] then inS = true else outS = true end
    end
  end
  if not (inS and outS) then return end
  local function top(list) for _, a in ipairs(list) do if cands[a] then return a end end end
  local m, d = top(O.learnedList(st)), top(X.priorList)
  local sc = st.score
  sc.n = sc.n + 1
  if m and S[m] then sc.model = sc.model + 1 end
  if d and S[d] then sc.default = sc.default + 1 end
  sc[ch] = sc[ch] or { n = 0, model = 0, default = 0 }
  sc[ch].n = sc[ch].n + 1
  if m and S[m] then sc[ch].model = sc[ch].model + 1 end
  if d and S[d] then sc[ch].default = sc[ch].default + 1 end
end

local function cure(st, ch, item, t, spec)
  st.cures = st.cures + 1
  if st.useLast[ch] and t - st.useLast[ch] <= 60 then
    st.gaps[ch] = st.gaps[ch] or {}
    push(st.gaps[ch], math.floor((t - st.useLast[ch]) * 1000 + 0.5) / 1000)
  end
  st.useLast[ch] = t
  st.counts[ch] = (st.counts[ch] or 0) + 1
  if ch == "eat-other" then return end
  predict(st, ch, item, t)
  local S, n
  if spec then
    if spec.blockMode == "any" then for _, b in ipairs(spec.blockers) do absence(st, b, ch) end end
    if spec.all then
      for _, a in ipairs(heldList(st)) do
        remove(st, a, t, ch, st.held[a].status == "on" and "certain" or "tainted")
      end
      return
    end
    S = set(spec.specific)
    for _, a in ipairs(spec.first) do if st.held[a] then S[a] = true break end end
    if next(S) == nil then S = spec.pool or ix().pool end
    n = (#spec.specific == 0) and math.max(1, spec.random) or 1
  else
    local blocker = ix().blockers[ch]
    if blocker then absence(st, blocker, ch) end
    S = O.curable(ch, item)
    n = 1
  end
  local cands = {}
  for _, a in ipairs(heldList(st)) do if S[a] then cands[#cands + 1] = a end end
  if BUSY[ch] then
    local prev = st.pendingBusy[ch]
    if prev then push(st.busy[ch], math.floor((t - prev) * 1000 + 0.5) / 1000) end
    st.pendingBusy[ch] = nil
  end
  if #cands == 0 then
    st.unexplained = st.unexplained + 1
  elseif #cands <= n then
    for _, a in ipairs(cands) do
      local h = st.held[a]
      if h then
        if h.status == "maybe" and st.groups[h.gid] then
          local gid = h.gid
          local g = st.groups[gid]
          local others = {}
          for b in pairs(g.members) do
            if b ~= a and st.held[b] and st.held[b].gid == gid then others[#others + 1] = b end
          end
          h.status, h.gid = "on", nil
          g.members[a] = nil
          if #others == 1 and g.clean then
            resolve(st, gid, others[1], "strong")       -- presence: `a` was still on
          elseif #others == 0 then
            closeAmbiguous(st, gid)
          end
        end
        if st.react[ch] and h.status == "on" then
          local idle = st.lastUse[ch]
          if idle == nil or h.t - idle > 2.5 then push(st.react[ch], math.floor((t - h.t) * 1000 + 0.5) / 1000) end
        end
        if ORDER[ch] and h.status == "on" then
          for _, b in ipairs(beaten(st, ch, S, t)) do vote(st, "strong", ch, a, b) end
        end
        remove(st, a, t, ch, h.status == "on" and "certain" or "tainted")
      end
    end
  elseif n > 1 then
    for _, a in ipairs(cands) do
      if st.groups[st.held[a].gid] then closeAmbiguous(st, st.held[a].gid) end
      st.held[a].status = "tainted"
    end
    st.ambiguous = st.ambiguous + 1
  else
    for _, a in ipairs(cands) do
      local h = st.held[a]
      if h and st.groups[h.gid] then closeAmbiguous(st, h.gid) end
    end
    local gid = st.nextGid
    st.nextGid = gid + 1
    local clean = true
    for _, a in ipairs(cands) do if st.held[a].status ~= "on" then clean = false end end
    local cleanOthers = {}
    for _, a in ipairs(cands) do
      local list = {}
      for _, b in ipairs(cands) do
        if b ~= a and st.held[b].status == "on" and t - st.held[b].t >= O.REACT_MARGIN then list[#list + 1] = b end
      end
      cleanOthers[a] = list
    end
    st.groups[gid] = { channel = ch, item = item, t = t, members = set(cands), cands = set(cands), clean = clean,
      cleanOthers = cleanOthers, beaten = ORDER[ch] and beaten(st, ch, S, t) or {} }
    for _, a in ipairs(cands) do
      if st.held[a].status == "on" then st.held[a].status = "maybe" end
      st.held[a].gid = gid
    end
  end
  if BUSY[ch] then
    local left = ch == "eat" and ix().eatAll or ix().smoke
    for a, h in pairs(st.held) do
      if left[a] and h.t < t then st.pendingBusy[ch] = t break end
    end
  end
  st.lastUse[ch] = t
end

-- One event of the stream, in the order the learner takes it.
local function feed(st, t, fn, ...)
  if st.lastAt and t - st.lastAt > O.FIGHT_GAP then O.endFight(st.name) end
  st.lastAt = t
  st.inFight = true
  accrue(st, t)
  expireWatches(st, t)
  fn(st, ...)
end

--- The end of a fight: open groups close unresolved (the learner's "log ended"), his afflictions are forgotten.
function O.endFight(name)
  local st = O.state(name)
  if not st then return end
  expireWatches(st, math.huge)
  local gids = {}
  for gid in pairs(st.groups) do gids[#gids + 1] = gid end
  table.sort(gids)
  for _, gid in ipairs(gids) do closeAmbiguous(st, gid) end
  -- A fight is counted once, when something of his was seen since the last end (st.cures and st.gives are session
  -- totals: an end with nothing new between, e.g. a target change and then his death, is no second fight).
  local was = st.inFight
  if was then st.fights = st.fights + 1 end
  st.inFight = nil
  st.held, st.groups, st.watches, st.pendingBusy, st.lastUse, st.useLast = {}, {}, {}, {}, {}, {}
  st.tLast, st.lastAt, st.lastAttackAt, st.limbHits = nil, nil, nil, {}
  if was then O.dirty(true) end                -- the fight is over: write now
end

--- What we see of him ends: his afflictions, open groups and clocks are forgotten (the replay cuts at the same place).
--- Called for the name we targeted before a target change (we no longer read his cure lines, so what we believe he holds
--- goes stale: a cure we do not see would be charged to the wrong affliction when we come back), and at a death.
--- name nil = OUR death: every opponent of this session. Guarded: a fault here never stops the trigger that calls it.
--- For the death triggers (leviticus/401_Target_Has_Died: his; 407_Player_Slain: ours); both call it (since 2026-12-17).
function O.onDeath(name)
  return O.guard("death", function()
    if type(name) == "string" then
      if O.state(name) then O.endFight(name) end
      return
    end
    for _, st in pairs(ataxiaTemp.opponent or {}) do O.endFight(st.name) end
  end)
end

function O.onTargetChange()
  local prev = ataxiaTemp.opponentLastTarget
  if isName(prev) and key(prev) ~= key(target) and O.state(prev) then O.endFight(prev) end
  ataxiaTemp.opponentLastTarget = isName(target) and target or nil
  O.writeOrder()
end

-- ---------------------------------------------------------------------------------------------------------------
-- The order: the prior, moved by the votes (Copeland on pairs won; opponent_model.learned_order)
-- ---------------------------------------------------------------------------------------------------------------
local function voteSets(st)
  local out = { st.votes }
  local c = O.carry(st)
  if c and type(c.votes) == "table" then out[2] = c.votes end
  return out
end

local function netOf(st, chOnly)
  local net = {}
  for _, V in ipairs(voteSets(st)) do
    for kind, w in pairs({ strong = 1.0, weak = 0.5 }) do
      for ch, d in pairs(V[kind] or {}) do
        if not chOnly or ch == chOnly then
          for k, n in pairs(d) do
            local a, b = k:match("^(.-)>(.+)$")
            if a and a ~= b then
              local lo, hi, sign = a, b, 1
              if b < a then lo, hi, sign = b, a, -1 end
              local p = lo .. ">" .. hi
              net[p] = (net[p] or 0) + sign * w * n
            end
          end
        end
      end
    end
  end
  return net
end

local function ordered(affs, net)
  local X = ix()
  local score, inList = {}, {}
  for _, a in ipairs(affs) do score[a], inList[a] = 0, true end
  for p, n in pairs(net) do
    local a, b = p:match("^(.-)>(.+)$")
    if inList[a] and inList[b] and math.abs(n) >= O.MIN_PAIR_NET then
      if n > 0 then score[a], score[b] = score[a] + 1, score[b] - 1
      else score[b], score[a] = score[b] + 1, score[a] - 1 end
    end
  end
  local out = {}
  for i, a in ipairs(affs) do out[i] = a end
  table.sort(out, function(a, b)
    if score[a] ~= score[b] then return score[a] > score[b] end
    local pa, pb = X.prio[a] or 26, X.prio[b] or 26
    if pa ~= pb then return pa < pb end
    return a < b
  end)
  return out
end

--- The learned order of every known affliction, all channels pooled (his server-side priority is one list).
function O.learnedList(st)
  local c = O.carry(st)
  local tag = tostring(st.ver) .. ":" .. tostring(c and c.updated or 0) .. ":" .. tostring(normClass(st.class))
  if st.orderCache and st.orderCache.tag == tag and st.orderCache.src == ix() then return st.orderCache.list end
  local list = ordered(ix().priorList, netOf(st))
  st.orderCache = { tag = tag, list = list, src = ix() }
  return list
end

--- The learner's per-channel order over the afflictions seen (opponent_model.learn_opponent `orders`): for the replay check.
function O.channelOrder(name, ch)
  local st = O.state(name)
  if not st then return {} end
  local X = ix()
  local pools = { eat = X.eatAll, smoke = X.smoke, focus = X.focus, apply = O.curable("apply", "body") }
  local seen = {}
  for a in pairs(st.lived) do seen[a] = true end
  for _, d in pairs(st.votes.strong) do
    for k in pairs(d) do
      local a, b = k:match("^(.-)>(.+)$")
      if a then seen[a], seen[b] = true, true end
    end
  end
  local affs = {}
  for a in pairs(seen) do if pools[ch] and pools[ch][a] then affs[#affs + 1] = a end end
  table.sort(affs)
  return ordered(affs, netOf(st, ch))
end

--- Decisive votes (strong 1, weak 0.5), this fight's and the saved ones that fit.
function O.votes(name)
  local st = type(name) == "table" and name or O.state(name)
  if not st then return 0 end
  local n = 0
  for _, V in ipairs(voteSets(st)) do
    for kind, w in pairs({ strong = 1.0, weak = 0.5 }) do
      for _, d in pairs(V[kind] or {}) do for _, c in pairs(d) do n = n + w * c end end
    end
  end
  return n
end

local function scoreOf(st)
  local s = { n = st.score.n, model = st.score.model, default = st.score.default }
  local c = O.carry(st)
  if c and type(c.score) == "table" then
    s.n, s.model, s.default = s.n + (c.score.n or 0), s.model + (c.score.model or 0), s.default + (c.score.default or 0)
  end
  return s
end

--- Is the learned order fit to act on? -> bool, confidence, reason
function O.confident(name)
  if ataxiaTemp.opponentOff then return false, 0, "switched off after faults" end
  local st = type(name) == "table" and name or O.state(name)
  if not st then return false, 0, "nothing learned" end
  local v = O.votes(st)
  local conf = v / (v + O.CONF_K)
  if v < O.MIN_VOTES then return false, conf, string.format("%.1f votes, %d needed", v, O.MIN_VOTES) end
  local s = scoreOf(st)
  if s.n >= O.MIN_SCORED and s.model < s.default then
    return false, conf, string.format("predicts worse than the default (%d against %d of %d)", s.model, s.default, s.n)
  end
  return true, conf, string.format("%.1f votes", v)
end

--- cureOrder(name) -> list (soonest cured first), confidence 0..1, "MODEL" or "DEFAULT". Never nil.
function O.cureOrder(name)
  local X = ix()
  local st = O.state(name)
  if not st then return X.priorList, 0, "DEFAULT" end
  local ok, conf = O.confident(st)
  if not ok then return X.priorList, conf, "DEFAULT" end
  return O.learnedList(st), conf, "MODEL"
end

--- rank(name, aff) -> position in cureOrder (1 = cured first, HIGHER = CURED LATER), confidence, source; nil if unknown.
function O.rank(name, aff)
  local list, conf, src = O.cureOrder(name)
  for i, a in ipairs(list) do if a == aff then return i, conf, src end end
  return nil, conf, src
end

--- Write ataxiaTemp.opponentOrder[target] (aff -> rank, higher = cured later) while confident; remove it otherwise.
function O.writeOrder()
  if not isName(target) then return end
  local st = O.state(target)
  local ok = st and O.confident(st)           -- false when the model is switched off
  if not ok then
    if ataxiaTemp.opponentOrder then ataxiaTemp.opponentOrder[target] = nil end
    return
  end
  local map = {}
  for i, a in ipairs(O.learnedList(st)) do map[a] = i end
  ataxiaTemp.opponentOrder = ataxiaTemp.opponentOrder or {}
  ataxiaTemp.opponentOrder[target] = map
end

-- ---------------------------------------------------------------------------------------------------------------
-- Clocks, habits, limbs, summary
-- ---------------------------------------------------------------------------------------------------------------
local function joined(st, field, sub)
  local out = {}
  local function add(t) for _, v in ipairs(t or {}) do out[#out + 1] = v end end
  add(sub and (st[field] or {})[sub] or st[field])
  local c = O.carry(st)
  if c then add(sub and (c[field] or {})[sub] or c[field]) end
  return out
end

--- clock(name, channel) -> his median seconds between two uses of the channel (eat and smoke: while he had something
--- of it to cure), or nil with fewer than 3 samples. channel: eat, smoke, apply, sip, focus, tree, class:<Name>.
function O.clock(name, ch)
  if ataxiaTemp.opponentOff then return nil end  -- switched off: no answer, as confident() says (review of ov-int)
  local st = O.state(name)
  if not st then return nil end
  if BUSY[ch] then
    local b = {}
    for _, v in ipairs(joined(st, "busy", ch)) do if v <= 10 then b[#b + 1] = v end end
    if #b >= 3 then return median(b) end
  end
  local g = joined(st, "gaps", ch)
  if #g >= 3 then return median(g) end
  return nil
end

local function counted(st, what)
  local n = st.counts[what] or 0
  local c = O.carry(st)
  if c and c.counts then n = n + (c.counts[what] or 0) end
  return n
end

local function observed(st)
  local c = O.carry(st)
  return st.observed + (c and c.observed or 0)
end

--- habit(name, habit) -> number or nil. Per minute of fight seen: shield, tree, focus, parry, sip, eat, smoke, apply,
--- class:<Name> (e.g. class:Fitness). shieldHp: his median health % when he shields; shieldAfterLanding: median s from
--- our last landing to his shield. unused:<Name>: 1 when the class cure had 30 s of chances and was never used, 0 when used.
function O.habit(name, what)
  if ataxiaTemp.opponentOff then return nil end  -- switched off: a class must not act on its numbers (review of ov-int)
  local st = O.state(name)
  if not st or type(what) ~= "string" then return nil end
  if what == "shieldHp" then return median(joined(st, "shieldHp")) end
  if what == "shieldAfterLanding" then return median(joined(st, "shieldAfter")) end
  local cureName = what:match("^unused:(.+)$")
  if cureName then
    local uses = counted(st, "class:" .. cureName)
    if uses > 0 then return 0 end
    local c = O.carry(st)
    local opp = (st.opportunity[cureName] or 0) + (c and c.opportunity and c.opportunity[cureName] or 0)
    return opp >= 30 and 1 or nil
  end
  local obs = observed(st)
  if obs < O.MIN_OBSERVED then return nil end
  return counted(st, what) * 60 / obs
end

--- The times he left our room while we fought him, in the last LEAVE_WINDOW s: this session and the saved record.
local function recentLeaves(list, t)
  local out = {}
  for _, x in ipairs(list or {}) do
    if type(x) == "number" and t - x <= O.LEAVE_WINDOW and x <= t + 60 then out[#out + 1] = x end
  end
  return out
end

--- leaves(name) -> how many times he left OUR room (gmcp Room.RemovePlayer for him) while we fought him, in the last 7
--- days: this session and the saved record. A count, not a rate: the opener reads it before any fight time has passed.
--- 0 for a name never seen leaving. A walk out of a room with no fight (our target, nothing hit for 60 s) is no habit.
function O.leaves(name)
  if ataxiaTemp.opponentOff then return 0 end
  -- The saved record counts before a session state exists (a new session, no line of his seen yet): make the state.
  local st = O.state(name) or (isName(name) and O.state(name, true)) or nil
  if not st then return 0 end
  local t = now()
  local c = O.carry(st)
  return #recentLeaves(st.leaveTimes, t) + #recentLeaves(c and c.leaveTimes, t)
end

--- onLeft(name): gmcp.Room.RemovePlayer named the person we target (ataxia_Players_Update). It is a leave only when we
--- were fighting him: a hit or a line of his, either way, within LEAVE_FIGHT s. The time is kept and saved.
function O.onLeft(name)
  if not isName(target) or type(name) ~= "string" or name:lower() ~= target:lower() then return end
  local st = O.state(target, true)
  local t = now()
  local last = math.max(st.lastAt or -math.huge, st.lastAttackAt or -math.huge, st.lastGiveAt or -math.huge)
  if t - last > O.LEAVE_FIGHT then return end
  st.leaveTimes[#st.leaveTimes + 1] = t
  while #st.leaveTimes > O.MAX_LIST do table.remove(st.leaveTimes, 1) end
  O.dirty()
end

--- limbPace(name, limb) -> his hits on our limb per 10 s over the last LIMB_WINDOW s (two hits at least), or nil.
function O.limbPace(name, limb)
  if ataxiaTemp.opponentOff then return nil end
  local st = O.state(name)
  if not st or type(limb) ~= "string" then return nil end
  local hits = st.limbHits[(limb:lower():gsub("[^%a]", ""))] or {}
  local t, first, n = now(), nil, 0
  for _, h in ipairs(hits) do
    if t - h <= O.LIMB_WINDOW then n = n + 1; first = first or h end
  end
  if n < 2 then return nil end
  local last = hits[#hits]
  if last - first <= 0 then return nil end
  return (n - 1) * 10 / (last - first)
end

--- summary(name) -> one line for the decision log.
function O.summary(name)
  local st = O.state(name)
  if not st then return tostring(name) .. ": nothing learned" end
  local list, conf, src = O.cureOrder(name)
  local _, _, why = O.confident(st)
  local top = {}
  for i = 1, math.min(5, #list) do top[i] = list[i] end
  local s = scoreOf(st)
  local eat = O.clock(name, "eat")
  return string.format("%s (%s): %s order %s, conf %.2f (%s); eat %s s; shield %s/min; top-1 %d/%d model, %d/%d default",
    st.name, tostring(st.class or "class ?"), src, table.concat(top, ">"), conf, why,
    eat and string.format("%.2f", eat) or "?", (function() local h = O.habit(name, "shield") return h and string.format("%.1f", h) or "?" end)(),
    s.model, s.n, s.default, s.n)
end

-- ---------------------------------------------------------------------------------------------------------------
-- The inputs
-- ---------------------------------------------------------------------------------------------------------------
--- His class for this fight. how: "class detector" (outranks), "player database", "header" (replay), "given".
function O.setClass(name, cls, how)
  if not isName(name) or type(cls) ~= "string" or cls == "" then return end
  local st = O.state(name, false) or (function()
    ataxiaTemp.opponent = ataxiaTemp.opponent or {}
    local s = fresh(name)
    ataxiaTemp.opponent[key(name)] = s
    return s
  end)()
  if st.classHow == "class detector" and how == "player database" then return end
  if normClass(st.class) ~= normClass(cls) then
    st.ver = st.ver + 1
    -- From one known class to another (a stale player database, then the class detector): what this session counted of
    -- the old class's cures (uses, chances, rows seen) is not this class's, and would be saved under the new key. The
    -- cure-order votes stay: his server-side priority list does not depend on the class we believed.
    if st.class then
      for k in pairs(st.counts) do if k:sub(1, 6) == "class:" then st.counts[k] = nil end end
      st.opportunity, st.seenRows = {}, nil
    end
  end
  st.class, st.classHow = cls, how
  rows(st)
  O.writeOrder()                               -- his class decides which saved record fits: the order may change
end

--- A landing that only a timer of ours GUESSES (hypnosis ticks, fracture relapses, nightmare) is no observation: while this
--- flag is set the model ignores the "tar afflicted" event. The sites call O.tarAffedGuess, which sets and clears it.
function O.predicting(on)
  ataxiaTemp.opponentPredicting = on and true or nil
end

function O.tarAffedGuess(aff)
  O.predicting(true)
  local ok, err = pcall(tarAffed, aff)
  O.predicting(false)                          -- cleared even when tarAffed failed
  if not ok then error(err, 0) end
end

--- The tracker's landing event ("tar afflicted"): a list of what it added to our target, or one name.
function O.onGive(affs)
  if ataxiaTemp.opponentPredicting then return end
  if not isName(target) then return end
  local list = type(affs) == "table" and affs or { affs }
  if #list == 0 then return end
  local st = O.state(target, true)
  local t = now()
  -- A new fight first (feed's own gap rule), so that the snapshot below is of THIS fight (review LOW).
  if st.lastAt and t - st.lastAt > O.FIGHT_GAP then O.endFight(st.name) end
  -- What this landing changes, so that a block line right after it can take it back (O.onBlocked). ONE snapshot per give
  -- record of 017 (ataxiaTemp.giveRec): two gives on one line (a DSTAB's two venoms) are one landing (review MEDIUM 3).
  local rec = ataxiaTemp.giveRec and ataxiaTemp.giveRec.id or nil
  local snap = st.lastGiveSnap
  if not (snap and rec and snap.rec == rec) then
    snap = { rec = rec, t = t, lastGiveAt = st.lastGiveAt, held = {}, gave = {} }
    st.lastGiveSnap = snap
    st.giveSnaps = st.giveSnaps or {}
    push(st.giveSnaps, snap, 6)                -- the last few, for a line that names ONE affliction (tookOne)
  end
  for _, a in ipairs(list) do
    if type(a) == "string" and snap.held[a] == nil then
      local h = st.held[a]
      local c = false
      if h then c = {} for k, v in pairs(h) do c[k] = v end end
      snap.held[a] = c
    end
  end
  for _, a in ipairs(list) do
    local gives, redundant = st.gives, st.redundant
    feed(st, t, give, a, t)
    if type(a) == "string" then
      local g = snap.gave[a] or { gives = 0, redundant = 0 }
      g.gives, g.redundant = g.gives + st.gives - gives, g.redundant + st.redundant - redundant
      snap.gave[a] = g
    end
  end
  O.writeOrder()
  O.dirty()
end

-- What the landing of `a` counted goes out of the totals, once.
local function uncount(st, snap, a)
  local g = snap.gave[a]
  if not g then return end
  st.gives, st.redundant = st.gives - g.gives, st.redundant - g.redundant
  snap.gave[a] = nil
end

-- METABOLISE names ONE affliction of a hit (017 ataxia_drivenOff): only its landing goes, whichever record holds it. With
-- two hits on two lines that can be the older one, and the other venom of one hit stays. No record id (the replay of a
-- fight log): the newest landing of it, as the offline learner does (tools/opponent_model.py, "!tar").
local function tookOne(st, a, recId)
  local list = st.giveSnaps or {}
  for i = #list, 1, -1 do
    local snap = list[i]
    if snap.gave[a] and (recId == nil or snap.rec == recId) then
      if now() - snap.t > (ataxia_BLOCK_LINK or 1) then return false end
      st.held[a] = snap.held[a] or nil
      uncount(st, snap, a)
      if next(snap.gave) == nil then           -- nothing of that hit landed: it is no landing time either
        if list[i + 1] then list[i + 1].lastGiveAt = snap.lastGiveAt else st.lastGiveAt = snap.lastGiveAt end
        table.remove(list, i)
        if st.lastGiveSnap == snap then st.lastGiveSnap = nil end
      end
      return true
    end
  end
  return false
end

--- "tar blocked" (ataxia/017 ataxia_attackBlocked, 2026-12-18): his shield, rebounding, a reflection, a parry, a dodge
--- or a curseward stopped our attack. A blocked attack is no landing: the landing that the hit line made just before
--- (`took`) is taken back. And it is a HABIT of his: habit(name, "blocked:<kind>") = our attacks his <kind> stopped, per
--- minute of fight. Limit: a landing that closed an ambiguous group stays closed.
function O.onBlocked(who, kind, took, recId)
  if not isName(target) or type(who) ~= "string" or who:lower() ~= target:lower() then return end
  local st = O.state(target, true)
  -- One block line is one event (017 ataxia_attackBlocked), so one habit count.
  if type(kind) == "string" then
    st.counts["blocked:" .. kind] = (st.counts["blocked:" .. kind] or 0) + 1
  end
  if kind == "metabolise" then
    local any = false
    for _, a in ipairs(type(took) == "table" and took or {}) do any = tookOne(st, a, recId) or any end
    if any then O.writeOrder() end
    O.dirty()
    return
  end
  local snap = st.lastGiveSnap
  if type(took) == "table" and #took > 0 and snap and (recId == nil or snap.rec == recId)
     and now() - snap.t <= (ataxia_BLOCK_LINK or 1) then
    for _, a in ipairs(took) do
      if snap.held[a] ~= nil then st.held[a] = snap.held[a] or nil end
    end
    local gave = {}
    for a in pairs(snap.gave) do gave[#gave + 1] = a end
    for _, a in ipairs(gave) do uncount(st, snap, a) end
    st.lastGiveAt = snap.lastGiveAt
    st.lastGiveSnap = nil
    O.writeOrder()
  end
  O.dirty()
end

local function esc(s) return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end

local function classLines(st)
  if st.lineCache and st.lineCache.name == st.name and st.lineCache.rows == st.rowsList then return st.lineCache.list end
  local list = {}
  for _, r in ipairs(rows(st)) do
    local subs = {}
    -- 013 holds each line as a Lua pattern: {T} is his name (escaped here), %a+ is his pronoun, whatever it is (the
    -- maintainer, 2026-12-17: "we should just regex them to capture it not matter the sex").
    local T = esc(st.name)
    for _, v in ipairs(r.patterns) do
      local s = v:gsub("{T}", function() return T end)
      subs[#subs + 1] = s
    end
    if #subs > 0 then list[#list + 1] = { row = r, subs = subs } end
  end
  st.lineCache = { name = st.name, rows = st.rowsList, list = list }
  return list
end

-- A game line with his name in it -> channel, item, class row (or nil).
function O.cureOf(st, text)
  for _, c in ipairs(classLines(st)) do
    for _, s in ipairs(c.subs) do
      if text:match(s) then return "class:" .. c.row.name, nil, c.row end
    end
  end
  local T = esc(st.name)
  local item = text:match("^" .. T .. " eats (.+)%.$")
  if item then
    local herb = O.eatItem(item)
    if herb then return "eat", herb end
    return "eat-other", item
  end
  -- Any pipe: "his pipe", "faes pipe", "an enamel bubble pipe", "a stitched corpse-head pipe" (kb/raw/logs; v4.7.415).
  if text:match("^" .. T .. " takes a long drag off .+ pipe%.$") then return "smoke" end
  local gurgle = "A great gurgling sound is heard as " .. st.name .. " takes a long drag"
  if text:sub(1, #gurgle) == gurgle then return "smoke" end
  if text == st.name .. " touches a tree of life tattoo." then return "tree" end
  if text == "A look of extreme focus crosses the face of " .. st.name .. "." then return "focus" end
  local spot = text:match("^" .. T .. " takes some salve from a vial and rubs it on %w+ (%w+)%.$")
  if spot then return "apply", spot end
  local drink = text:match("^" .. T .. " takes a drink from (.+)%.$")
  if drink then return "sip", (drink:gsub("^an? ", "", 1)) end
  return nil
end

local function hpOf(name)
  local ti = gmcp and gmcp.IRE and gmcp.IRE.Target and gmcp.IRE.Target.Info
  if type(ti) ~= "table" then return nil end
  -- "-1" (no reading) must not read as 1 %: the sign is kept, and a value outside 0..100 is no reading.
  local hp = tonumber(tostring(ti.hpperc or ""):match("^%s*(%-?%d+)"))
  if not hp or hp < 0 or hp > 100 then return nil end
  return hp
end

--- One game line (the catch-all trigger). Returns the channel of a cure it charged, or nil.
function O.onLine(text)
  if type(text) ~= "string" or not isName(target) then return nil end
  local Name = display(target)
  if not text:find(Name, 1, true) then return nil end
  local st = O.state(target, true)
  local t = now()
  local ch, item, row = O.cureOf(st, text)
  if ch then
    if row then
      st.seenRows = st.seenRows or {}
      st.seenRows[row.name] = true
    end
    feed(st, t, cure, ch, item, t, row)
    O.writeOrder()
    O.dirty()
    return ch
  end
  if text == "A nearly invisible magical shield forms around " .. Name .. "." then
    st.counts.shield = (st.counts.shield or 0) + 1
    local hp = hpOf(Name)
    if hp then push(st.shieldHp, hp, O.MAX_LIST) end
    if st.lastGiveAt and t - st.lastGiveAt <= 30 then push(st.shieldAfter, t - st.lastGiveAt, O.MAX_LIST) end
    O.dirty()
    return nil
  end
  if text == Name .. " parries the attack with a deft manoeuvre." then
    st.counts.parry = (st.counts.parry or 0) + 1
    O.dirty()                                    -- a count the file keeps: it must reach the save
    return nil
  end
  -- His attack on us (opponent_model.account_actions attack_re): it gives the next limb hit to him.
  if text:sub(1, #Name + 1) == Name .. " " and (text:find("%f[%a]you%f[%A]") or text:find("%f[%a]your%f[%A]")) then
    st.lastAttackAt = t
  end
  return nil
end

--- "self limb damaged" (self limb counter, self_limb_tracking/002): a hit on our limb, his when his attack line came
--- within HIT_LINK s before it.
function O.onLimbHit(limb)
  if not isName(target) or type(limb) ~= "string" then return end
  local st = O.state(target)
  if not st or not st.lastAttackAt or now() - st.lastAttackAt > O.HIT_LINK then return end
  local k = limb:lower():gsub("[^%a]", "")
  st.limbHits[k] = st.limbHits[k] or {}
  push(st.limbHits[k], now(), 20)
end

-- ---------------------------------------------------------------------------------------------------------------
-- The saved file: a small summary per name, never under the saved `ataxia` table
-- ---------------------------------------------------------------------------------------------------------------
local function path() return (getMudletHomeDir and getMudletHomeDir() or ".") .. "/" .. O.SAVE_FILE end

local function exists(p)
  if io and io.exists then return io.exists(p) and true or false end
  if io and io.open then
    local f = io.open(p, "r")
    if f then f:close() end
    return f ~= nil
  end
  return false
end

--- Load a file of ours -> true, players | false, reason. A file that does not load, or has no players table, is damaged.
local function loadFile(p)
  if not table.load then return false, "no table.load" end
  local t = {}
  local ok, err = pcall(table.load, p, t)
  if not ok then return false, tostring(err) end
  if t.version ~= 1 or type(t.players) ~= "table" then return false, "not a version 1 file of players" end
  return true, t.players
end

--- The saved store. A file that exists but does not load is moved to `.bad` (once, said once) and the store is marked
--- unreadable: nothing is saved over it this session, so one damaged file never wipes the history.
function O.store()
  if type(ataxiaTemp.opponentStore) == "table" then return ataxiaTemp.opponentStore end
  local p = path()
  local players = {}
  local there = exists(p)
  local src = p
  if not there and exists(p .. ".tmp") then there, src = true, p .. ".tmp" end   -- a save stopped between its two renames
  if there and table.load then
    local ok, res = loadFile(src)
    if ok then
      players = res
    else
      ataxiaTemp.opponentUnreadable = true
      local moved = false
      if os and os.rename then
        if os.remove then pcall(os.remove, p .. ".bad") end
        moved = select(1, pcall(os.rename, src, p .. ".bad")) and not exists(src)
      end
      say("FILE DAMAGED -- " .. O.SAVE_FILE .. " does not load (" .. tostring(res) .. "). "
        .. (moved and "Kept as " .. O.SAVE_FILE .. ".bad. " or "It could not be moved aside. ")
        .. "Nothing is saved this session; what is learned now is lost at exit.")
    end
  end
  ataxiaTemp.opponentStore = players
  return players
end

local function addLists(a, b, max)
  local out = {}
  for _, v in ipairs(b or {}) do out[#out + 1] = v end
  for _, v in ipairs(a or {}) do out[#out + 1] = v end
  while #out > max do table.remove(out, 1) end
  return out
end

local function addVotes(a, b)
  local out = { strong = {}, weak = {} }
  for _, V in ipairs({ a or {}, b or {} }) do
    for kind in pairs(out) do
      for ch, d in pairs(V[kind] or {}) do
        out[kind][ch] = out[kind][ch] or {}
        for k, n in pairs(d) do out[kind][ch][k] = (out[kind][ch][k] or 0) + n end
      end
    end
  end
  return out
end

local function addCounts(a, b)
  local out = {}
  for _, t in ipairs({ a or {}, b or {} }) do for k, v in pairs(t) do if type(v) == "number" then out[k] = (out[k] or 0) + v end end end
  return out
end

--- The record this session would save for a name: its own learning plus the saved one that fits.
function O.record(st)
  local c = O.carry(st) or {}
  local lived = {}
  for _, a in ipairs(c.lived or {}) do lived[a] = true end
  for a in pairs(st.lived) do lived[a] = true end
  local livedList = {}
  for a in pairs(lived) do livedList[#livedList + 1] = a end
  table.sort(livedList)
  local gaps, busy, react = {}, {}, {}
  for ch, l in pairs(st.gaps) do gaps[ch] = addLists(l, (c.gaps or {})[ch], O.MAX_LIST) end
  for ch, l in pairs(c.gaps or {}) do gaps[ch] = gaps[ch] or addLists({}, l, O.MAX_LIST) end
  for _, ch in ipairs({ "eat", "smoke" }) do
    busy[ch] = addLists(st.busy[ch], (c.busy or {})[ch], O.MAX_LIST)
    react[ch] = addLists(st.react[ch], (c.react or {})[ch], O.MAX_LIST)
  end
  local sc = scoreOf(st)
  return { name = st.name, class = st.class or c.class, fights = (c.fights or 0) + st.fights,
    observed = observed(st), votes = addVotes(st.votes, c.votes), lived = livedList, gaps = gaps, busy = busy, react = react,
    leaveTimes = (function()
      local out, t = recentLeaves(c.leaveTimes, now()), now()
      for _, x in ipairs(recentLeaves(st.leaveTimes, t)) do out[#out + 1] = x end
      while #out > O.MAX_LIST do table.remove(out, 1) end
      return out
    end)(),
    counts = addCounts(st.counts, c.counts), opportunity = addCounts(st.opportunity, c.opportunity),
    shieldHp = addLists(st.shieldHp, c.shieldHp, O.MAX_LIST), shieldAfter = addLists(st.shieldAfter, c.shieldAfter, O.MAX_LIST),
    score = { n = sc.n, model = sc.model, default = sc.default },
    updated = os.time() }
end

--- Write every name this session learned something about (a cure line seen) into the file.
function O.save()
  ataxiaTemp.opponentSaveTimer, ataxiaTemp.opponentSaveNow = nil, nil
  if not ataxiaTemp.opponentDirty then return false end
  local old = O.store()
  if ataxiaTemp.opponentUnreadable then return false end      -- the file on disk was damaged: never write over it
  -- The new store is built in a COPY and becomes the carry only after the file is renamed into place. Before, the
  -- records went into the live store first: a failed write left them there while the session kept its counts, so the
  -- next record added the session again (review of ov-int, MEDIUM).
  local store = {}
  for k, r in pairs(old) do store[k] = r end
  for _, st in pairs(ataxiaTemp.opponent or {}) do
    if st.cures > 0 or #(st.leaveTimes or {}) > 0 then
      local sk = storeKey(st)
      local carried = O.carry(st)                  -- read from the old store
      store[sk] = O.record(st)
      -- The old bare-name record, or the record of the time his class was not known, moved into the keyed one.
      for _, k in ipairs({ key(st.name), unknownKey(st) }) do
        if k ~= sk and carried and carried == old[k] then store[k] = nil end
      end
    end
  end
  local names = {}
  for k, r in pairs(store) do names[#names + 1] = { k = k, u = tonumber(r.updated) or 0 } end
  if #names > O.MAX_NAMES then
    table.sort(names, function(a, b) return a.u < b.u end)
    for i = 1, #names - O.MAX_NAMES do store[names[i].k] = nil end
  end
  if not table.save then return false end
  -- Write beside the file, check what was written, then rename over it: a failed or cut-off write never touches the file.
  local p = path()
  local tmp = p .. ".tmp"
  local ok, res, why = pcall(table.save, tmp, { version = 1, players = store })
  if ok and (res == false or (res == nil and why ~= nil)) then ok, res = false, why or "table.save answered false" end
  if not ok then say("SAVE FAILED -- " .. tostring(res)) return false end
  local good, back = loadFile(tmp)
  if not good then say("SAVE FAILED -- what was written does not read back (" .. tostring(back) .. ")") return false end
  if not (os and os.rename) then say("SAVE FAILED -- no os.rename") return false end
  local moved, rerr = os.rename(tmp, p)
  if not moved and os.remove then          -- Windows does not rename over an existing file
    os.remove(p)
    moved, rerr = os.rename(tmp, p)
  end
  if not moved then say("SAVE FAILED -- " .. tostring(rerr)) return false end
  -- What is saved is now the carry: this session's counts start again from zero over it.
  ataxiaTemp.opponentStore = store
  for _, st in pairs(ataxiaTemp.opponent or {}) do
    if store[storeKey(st)] and (st.cures > 0 or #(st.leaveTimes or {}) > 0) then
      st.leaveTimes = {}
      st.votes, st.lived, st.gaps = { strong = {}, weak = {} }, {}, {}
      st.busy, st.react = { eat = {}, smoke = {} }, { eat = {}, smoke = {} }
      st.counts, st.opportunity, st.shieldHp, st.shieldAfter = {}, {}, {}, {}
      st.score, st.observed, st.fights, st.ver = { n = 0, model = 0, default = 0 }, 0, 0, st.ver + 1
    end
  end
  ataxiaTemp.opponentDirty = false
  return true
end

--- Something learned: the file is written SAVE_DELAY s after the LAST change (every line of a fight restarts the wait, so
--- it is written when the fight is over or he is out of sight), and at once at the end of a fight (endFight).
function O.dirty(now_)
  if ataxiaTemp.opponentOff then return end
  ataxiaTemp.opponentDirty = true
  if ataxiaTemp.opponentUnreadable or not tempTimer then return end
  -- A write at once (the end of a fight) is not put off by the next change: feed() ends a fight and the same line then
  -- marks a change, which killed the 0 s timer and set a 20 s one (review of ov-int, LOW).
  if ataxiaTemp.opponentSaveTimer and ataxiaTemp.opponentSaveNow and not now_ then return end
  if ataxiaTemp.opponentSaveTimer and killTimer then pcall(killTimer, ataxiaTemp.opponentSaveTimer) end
  ataxiaTemp.opponentSaveNow = now_ and true or nil
  ataxiaTemp.opponentSaveTimer = tempTimer(now_ and 0 or O.SAVE_DELAY, function() O.guard("save", O.save) end)
end

-- ---------------------------------------------------------------------------------------------------------------
-- `levi opponent [name|list]`
-- ---------------------------------------------------------------------------------------------------------------
local function fmt(v, f) return v and string.format(f or "%.2f", v) or "?" end

--- Is there a saved record of this name (any class)?
function O.stored(name)
  local k = key(name)
  for sk in pairs(O.store()) do
    if sk == k or sk:sub(1, #k + 1) == k .. "|" then return true end
  end
  return false
end

function O.command(arg)
  arg = type(arg) == "string" and arg:match("^%s*(.-)%s*$") or ""
  if arg == "list" then
    local names = {}
    for k in pairs(O.store()) do names[(k:gsub("|", " "))] = true end
    for k in pairs(ataxiaTemp.opponent or {}) do names[k] = true end
    local out = {}
    for k in pairs(names) do out[#out + 1] = k end
    table.sort(out)
    say("KNOWN -- " .. (#out > 0 and table.concat(out, ", ") or "nobody yet"))
    return out
  end
  local name = arg ~= "" and arg or target
  if not isName(name) then say("NO TARGET -- levi opponent <name>, or target a player first") return nil end
  local st = O.state(name) or (O.stored(name) and O.state(name, true))
  if not st then say("NOTHING LEARNED -- " .. display(name) .. ": no cure line of his seen yet") return nil end
  local list, conf, src = O.cureOrder(name)
  local _, _, why = O.confident(st)
  local s = scoreOf(st)
  local lines = {
    string.format("OPPONENT -- %s, %s (%s), %d fights saved, %.0f s seen", st.name, tostring(st.class or "class ?"),
      tostring(st.classHow or "-"), (O.carry(st) or {}).fights or 0, observed(st)),
    string.format("order    %s, confidence %.2f (%s)", src, conf, why),
  }
  local top = {}
  for i = 1, math.min(12, #list) do top[i] = list[i] end
  lines[#lines + 1] = "         " .. table.concat(top, " > ")
  lines[#lines + 1] = string.format("predict  top-1 eat/apply: model %d of %d, default %d of %d", s.model, s.n, s.default, s.n)
  local clocks = {}
  for _, ch in ipairs({ "eat", "smoke", "apply", "focus", "tree", "sip" }) do
    clocks[#clocks + 1] = ch .. " " .. fmt(O.clock(name, ch))
  end
  lines[#lines + 1] = "clocks   " .. table.concat(clocks, ", ") .. " (s, median)"
  local habits = {}
  for _, h in ipairs({ "shield", "tree", "focus", "parry" }) do habits[#habits + 1] = h .. " " .. fmt(O.habit(name, h), "%.1f") end
  lines[#lines + 1] = "habits   " .. table.concat(habits, ", ") .. " per min; shield at " .. fmt(O.habit(name, "shieldHp"), "%.0f")
    .. "% hp, " .. fmt(O.habit(name, "shieldAfterLanding"), "%.1f") .. " s after our landing"
  local classUse = {}
  for _, r in ipairs(rows(st)) do
    if r.kind == "active" then
      local u = O.habit(name, "unused:" .. r.name)
      classUse[#classUse + 1] = r.name .. " " .. (u == 0 and "USED" or u == 1 and "UNUSED" or "?")
    end
  end
  if #classUse > 0 and st.class then lines[#lines + 1] = "class    " .. table.concat(classUse, ", ") end
  for _, l in ipairs(lines) do say(l) end
  return lines
end

-- ---------------------------------------------------------------------------------------------------------------
-- Wiring: every entry runs in pcall; MAX_FAULTS faults switch the model off for the session, said once
-- ---------------------------------------------------------------------------------------------------------------
function O.guard(part, fn, ...)
  if ataxiaTemp.opponentOff then return nil end
  local ok, res = pcall(fn, ...)
  if ok then return res end
  ataxiaTemp.opponentFaults = (ataxiaTemp.opponentFaults or 0) + 1
  if ataxiaTemp.opponentFaults >= O.MAX_FAULTS then
    ataxiaTemp.opponentOff = true
    if ataxiaTemp.opponentSaveTimer and killTimer then pcall(killTimer, ataxiaTemp.opponentSaveTimer) end
    ataxiaTemp.opponentSaveTimer, ataxiaTemp.opponentSaveNow = nil, nil
    ataxiaTemp.opponentOrder = nil               -- Pariah reads this: with the model off it must fall back to the package
    say("OFF -- " .. O.MAX_FAULTS .. " faults this session; the last, in " .. part .. ": " .. tostring(res)
      .. ". The classes use the package's priorities. A reload starts it again.")
  end
  return nil
end

ataxiaTemp.opponentOff, ataxiaTemp.opponentFaults, ataxiaTemp.opponentPredicting = nil, nil, nil
if ataxiaTemp.opponentHandlers and killAnonymousEventHandler then
  for _, id in ipairs(ataxiaTemp.opponentHandlers) do pcall(killAnonymousEventHandler, id) end
end
ataxiaTemp.opponentHandlers = {}
if registerAnonymousEventHandler then
  local h = ataxiaTemp.opponentHandlers
  local function on(event, fn) h[#h + 1] = registerAnonymousEventHandler(event, fn) end
  on("tar afflicted", function(_, affs) O.guard("landing", O.onGive, affs) end)
  on("tar blocked", function(_, who, kind, took, recId) O.guard("blocked", O.onBlocked, who, kind, took, recId) end)
  on("attacker class detected", function(_, who, cls) O.guard("class", O.setClass, who, cls, "class detector") end)
  -- A class seen for someone we already learn about (class_detect/001 observeClass): HONOURS or his own class line is
  -- the class detector's rank; the web API stays the player database's. The 2026-12-17 spar: the NDB said Runewarden,
  -- so his keening matched no class cure of his.
  on("player class observed", function(_, who, cls, how)
    if O.state(who, false) then
      O.guard("class", O.setClass, who, cls, how == "api" and "player database" or "class detector")
    end
  end)
  on("self limb damaged", function(_, limb) O.guard("limb", O.onLimbHit, limb) end)
  -- A new target ends what we see of the old one (O.onTargetChange), then rewrites opponentOrder for the new one.
  on("changed target", function() O.guard("target", O.onTargetChange) end)
  on("sysDisconnectionEvent", function() O.guard("save", O.save) end)
  on("sysExitEvent", function() O.guard("save", O.save) end)
end
if ataxiaTemp.opponentTrig and killTrigger then killTrigger(ataxiaTemp.opponentTrig) end
ataxiaTemp.opponentTrig = nil
if tempRegexTrigger then
  ataxiaTemp.opponentTrig = tempRegexTrigger("^", function() O.guard("line", O.onLine, line) end)
end
