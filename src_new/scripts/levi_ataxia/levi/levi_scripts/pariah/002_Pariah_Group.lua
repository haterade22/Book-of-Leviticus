--[[mudlet
type: script
name: Pariah Group
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Leviticus
- Pariah
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- The group round on the called target (phase 3, 2026-12-17): the truelock first, then the voyria finisher when
-- LATENCY is ready, then damage. Dossier: .claude/classes/pariah.md, "Group round (`sr`)". Each press is ONE moment of
-- the solo round (pariah/001): an equilibrium command that rides an exposure, then a trace, each its own queue entry;
-- VIRULENCE goes alone. It reads the solo round's session state (pariah.session, stamped by the game's lines) and
-- writes no game state: no new timers or optimistic affliction writes. After a sent `finish` moment it runs the solo
-- round's send-side bookkeeping, pariah.afterSend (pariah/001: the moment, the one ENSORCELL, the ETERNITY sand cap).

pariah = pariah or {}

local function echo(text)
  if leviEcho then leviEcho("pariah", text) elseif ataxiaEcho then ataxiaEcho(text) end
end

-- Decision logging follows the released group rounds. Preserve a prior route pick;
-- combatQueue's new pick becomes a TAKEN skip when this round takes the frame.
local wHead, wMine, wRoute, wCq
local function wTop()
  local W = ataxiaWhy
  if not (W and W.live and W.live()) then return nil end
  local ok, top = pcall(function() local s = W.state(); return s.stack[#s.stack] end)
  if ok and top == "pvp" then return W end
  return nil
end

local function wOpen()
  wHead, wMine, wRoute, wCq = "pariah_groupDispatch", nil, nil, nil
  local W = ataxiaWhy
  if not (W and W.on and W.live and W.open) then return end
  pcall(function()
    if W.on() and not W.live() then W.open("pvp", { press = "other" }) end
  end)
  if wTop() then
    pcall(function()
      local f = W.state().frames.pvp
      if f and f.pick == wHead then
        wRoute = wHead
        if f.pickWhy then wHead = wHead .. ": " .. f.pickWhy end
      end
    end)
  end
end

local function wHold(reason)
  local W = wTop()
  if W then W.hold("pariah_groupDispatch: %s", reason) end
end

local function hold(reason)
  wHold(reason)
  echo(reason)
end

local function wMark()
  local W = wTop()
  if not W then return nil end
  local ok, f = pcall(function() return W.state().frames.pvp end)
  if ok and type(f) == "table" then return { pick = f.pick, why = f.pickWhy } end
  return nil
end

local function wNoteCq(mark)
  local W = wTop()
  if not (W and mark) then return end
  pcall(function()
    local f = W.state().frames.pvp
    if f and f.pick and (f.pick ~= mark.pick or f.pickWhy ~= mark.why) then
      wCq = { name = f.pick, why = f.pickWhy }
    end
  end)
end

local function wPick(r)
  local W = wTop()
  if not W then return end
  pcall(function()
    local text = wHead .. " | " .. r.reason .. " | sends " .. table.concat(r.parts, " / ")
    local f = W.state().frames.pvp
    if wCq then
      wMine = r.rung
      W.pick(r.rung, "%s", text)
      W.skip(wCq.name, "TAKEN: %s", tostring(wCq.why))
      wCq = nil
    elseif f and f.pick and f.pick ~= wRoute and f.pick ~= wMine then
      W.skip(r.rung, "TAKEN: %s", text)
    else
      wMine = r.rung
      W.pick(r.rung, "%s", text)
    end
  end)
end

-- PHASE 3 (2026-12-17): the maintainer's standing rule A: "Every PvP offense has a SOLO mode and a GROUP mode. In a
-- group, a truelock comes first: a group can reach it almost at once. Damage is the second option." The round reads
-- what the target holds through haveAff (V3), which also holds the groupmates' hits: the third-person lines
-- (Third Person folder, for example 420_Paralysis.lua:45) and the party calls (426_Party_Afflictions.lua:86,
-- 428_Double_Party_Affs.lua:48). Rungs, first match wins (.claude/classes/pariah.md, "Group round (`sr`)"):
--   fissure    a shield: FISSURE (a sting rides an exposure)
--   scourge    SCOURGE's four conditions
--   accelerate voyria up: ACCELERATE, and the trace the lock still lacks
--   finish     the truelock stands (our label): the solo round's ladder, SCOURGE and voyria (pariah.decide)
--   latency    LATENCY is ready: the voyria finisher (LATENCY, SCORPION; SERPENT next): it kills in about 12 s and
--              needs no more lock pieces, so it is better than the next lock piece
--   virulence  a pair stands for a missing slickness (pyramides + rebbies) or anorexia (flushings + sandfever): alone
--   lock       the trace the lock lacks (JACKAL asthma, the class blocker we can trace, SKEIN impatience, SERPENT
--              paralysis); a sting toward the VIRULENCE pairs, a BURROW or a plague on an exposure
--   wrack      every piece we can give is held and the lock is still not true (the class blocker is not ours):
--              damage, WRACK (more for each plague, AB 2856) and a sting on an exposure
-- THE PIECE TABLE: what our Pariah can give toward a truelock, one row per affliction. `trace` is the logograph that
-- gives it; `virulence` the plague pair that VIRULENCE turns into it (AB 2883); `instead` an affliction that counts in
-- its place (sandfever shuts focus as impatience does, AB 2885). The rungs below read only this table and the order,
-- so the group lock engine (ataxia/ataxia/012_Group_Lock_Engine.lua, branch allclasses) can take the table as the
-- Pariah row of its per-class piece table (.claude/classes/pariah.md, "Group round (`sr`)").
pariah.GROUP_PIECES = {
  asthma      = { trace = "jackal" },
  slickness   = { virulence = { "pyramides", "rebbies" } },
  anorexia    = { virulence = { "flushings", "sandfever" } },
  impatience  = { trace = "skein", instead = "sandfever" },
  paralysis   = { trace = "serpent" },
  weariness   = { trace = "nest" },        -- a class blocker (FITNESS, Serpent)
  haemophilia = { trace = "bear" },        -- a class blocker (Magi)
}
-- Our order (the simulator's F.group): asthma, then the class blocker (inserted by pariah.groupLock), then these.
pariah.GROUP_ORDER = { "asthma", "slickness", "anorexia", "impatience", "paralysis" }

--- The class blocker of the label (can(x)/003 ACTIVE_CURE_BLOCKERS, read through ataxia_activeCureBlockers), or nil
--- with the reason: a class with no entry has no active cure to block.
function pariah.groupBlocker()
  local cls = (ataxia_targetClass and ataxia_targetClass() or ""):gsub("%s+", "")
  if cls == "" then return nil, "class not known" end
  if not ataxia_activeCureBlockers then return nil, "the blocker table (can(x)/003) is not loaded" end
  for name, list in pairs(ataxia_activeCureBlockers()) do
    if name:lower() == cls then return list[1], name end
  end
  return nil, "no class cure to block"
end

--- The target's truelock by our label (tools/sim/victim.lua V.labels): asthma, the class blocker, slickness,
--- anorexia, impatience (or sandfever), paralysis. Returns tru, the missing pieces in order, and the blocker.
function pariah.groupLock()
  local missing = {}
  for _, a in ipairs(pariah.GROUP_ORDER) do
    local row = pariah.GROUP_PIECES[a] or {}
    local held = haveAff(a) or (row.instead and haveAff(row.instead))
    if not held then missing[#missing + 1] = a end
  end
  -- The class blocker goes second, after asthma (the simulator's F.group: it guards the class cure that would undo
  -- the rest, as weariness guards FITNESS's asthma cure).
  local blocker = pariah.groupBlocker()
  if blocker and not haveAff(blocker) then
    -- A blocker that is also a lock piece (paralysis: Jester, Occultist) moves up, never twice.
    for i = #missing, 1, -1 do if missing[i] == blocker then table.remove(missing, i) end end
    table.insert(missing, (missing[1] == "asthma") and 2 or 1, blocker)
  end
  -- The maintainer's rule of 2026-12-17 ("Yes for all classes"): a piece fixed by an earlier rule may move when the
  -- opponent model is confident. With his learned order (pariah.cureOrder: only while confident), the missing pieces go
  -- the one he cures LAST first, so it stands while the next goes on; equal ranks keep the order above. Simulated
  -- (pariah_sim.py, knob reorder, fork group): no change on the modelled victims, whose orders already match ours
  -- for these pieces (.claude/classes/pariah.md, "Phase 4").
  local order, name, learned = pariah.cureOrder()
  pariah.groupOrderNote = nil
  if learned and #missing > 1 then
    local keyed = {}
    for i, a in ipairs(missing) do
      local row = pariah.GROUP_PIECES[a] or {}
      local k = tonumber(order[a]) or (row.instead and tonumber(order[row.instead])) or -1
      keyed[i] = { a = a, i = i, k = k }
    end
    table.sort(keyed, function(x, y) if x.k ~= y.k then return x.k > y.k end return x.i < y.i end)
    for i, x in ipairs(keyed) do missing[i] = x.a end
    pariah.groupOrderNote = "pieces by his " .. name
  end
  return #missing == 0, missing, blocker
end

-- The VIRULENCE pieces of the table, in our order.
local function pairPieces()
  local out = {}
  for _, a in ipairs(pariah.GROUP_ORDER) do
    local row = pariah.GROUP_PIECES[a]
    if row and row.virulence then out[#out + 1] = a end
  end
  return out
end

-- The plague that would complete a missing VIRULENCE piece's pair.
local function lockPairPlague()
  for _, a in ipairs(pairPieces()) do
    if not haveAff(a) then
      for _, p in ipairs(pariah.GROUP_PIECES[a].virulence) do
        if not haveAff(p) then return p end
      end
    end
  end
  return nil
end

-- A missing VIRULENCE piece whose pair stands, with VIRULENCE off its delay.
local function pairReady()
  if pariah.state.virulenceTimer then return false end
  for _, a in ipairs(pairPieces()) do
    local pair = pariah.GROUP_PIECES[a].virulence
    if not haveAff(a) and haveAff(pair[1]) and haveAff(pair[2]) then return a end
  end
  return false
end

-- Selection only: no game state is written here (the stamps of pariah/001 own it).
local function decide(t)
  local arms = ataxia_selfArmsOut and ataxia_selfArmsOut()
  local S = pariah.session()
  local now = getEpoch()
  local r = { parts = {} }
  local function knife(eq, trace)
    r.parts = { "wield left knife", "unwield right" }
    if eq then r.parts[#r.parts + 1] = eq end
    if trace then r.parts[#r.parts + 1] = trace end
    return r
  end
  local exposed = pariah.boardExposed(S, now)
  if haveAff("shield") then
    if arms then return nil, "both arms out: the shield breaker needs an arm" end
    -- Always trace: the game is the authority on the knife (trigger 767 lets blood after a refusal).
    r.rung, r.reason = "fissure", "target shielded: break its shield first"
    local p = exposed and pariah.pickPlague()
    return knife(p and ("swarm sting " .. p .. " " .. t) or nil, "trace fissure " .. t)
  end
  if arms then
    -- VIRULENCE requires no arm (record 2883); every other command needs one.
    if pairReady() or (pariah.canVirulence() and not pariah.state.virulenceTimer) then
      r.rung, r.reason = "virulence", "both arms out: virulence needs no arm"
      r.parts[1] = "virulence " .. t
      return r
    end
    return nil, "both arms out: virulence " .. (pariah.state.virulenceTimer and "is on its existing delay"
      or "needs a plague pair")
  end
  if pariah.scourgeReady() then
    r.rung, r.reason = "scourge", "SCOURGE's four conditions hold"
    return knife("swarm scourge pyramides " .. t, nil)
  end
  local tru, missing, blocker = pariah.groupLock()
  local function lockTrace()
    local want = {}
    for _, a in ipairs(missing) do
      local row = pariah.GROUP_PIECES[a]
      if row and row.trace then want[#want + 1] = row.trace end
    end
    if #want == 0 then want = { "bear", "jackal", "serpent" } end
    return pariah.route(S, now, want)
  end
  if haveAff("voyria") then
    r.rung, r.reason = "accelerate", "voyria is up: ACCELERATE (incurable from the second, the maintainer 2026-12-17)"
    return knife("blood accelerate " .. t, "trace " .. lockTrace() .. " " .. t)
  end
  if tru then
    local d = pariah.decide()
    if d.hold then return nil, d.hold end
    r.rung, r.reason = "finish", "the truelock stands: " .. tostring(d.rung) .. ": " .. tostring(d.reason)
    r.solo = d  -- pariah_groupDispatch runs pariah.afterSend(d) once it is sent
    return knife(d.eq, d.trace)
  end
  if pariah.boardLatencyReady(S, now) then
    r.rung, r.reason = "latency", "LATENCY is ready (burrow, " .. pariah.boardPlagues()
      .. " plagues, chain of " .. S.links .. "): the voyria finisher kills in about 12 s, before the lock's last pieces"
    return knife("swarm latency pyramides", "trace scorpion " .. t)
  end
  if now < (S.latencyUntil or -math.huge) and not haveAff("voyria") then
    -- SCORPION needs an epitaph of four (AB 2872): pariah.route gives SERPENT after it, SCORPION on a chain of 3+,
    -- and a step toward them on a dead or short chain, as the solo round and the simulator do.
    local logo = pariah.route(S, now, { "scorpion", "serpent" })
    r.rung, r.reason = "latency", "LATENCY runs: " .. logo .. " for the voyria"
    return knife(nil, "trace " .. logo .. " " .. t)
  end
  local piece = pairReady()
  if piece then
    r.rung, r.reason = "virulence", "the pair for " .. piece .. " stands: VIRULENCE alone (it rides no exposure)"
    r.parts[1] = "virulence " .. t
    return r
  end
  -- The equilibrium command rides an exposure only (a paid one would hold the trace).
  local eq
  if exposed then
    local p = lockPairPlague()
    if p then eq = "swarm sting " .. p .. " " .. t
    elseif not S.burrowed then eq = "swarm burrow pyramides " .. t
    else
      p = pariah.pickPlague()
      if p then eq = "swarm sting " .. p .. " " .. t end
    end
  end
  local canGive = false
  for _, a in ipairs(missing) do
    if a ~= blocker or pariah.GROUP_PIECES[a] then canGive = true end
  end
  if #missing > 0 and not canGive then
    r.rung, r.reason = "wrack", "the lock lacks only " .. tostring(blocker) .. ", which we cannot give: damage"
    return knife(eq, "blood wrack " .. t)
  end
  r.rung, r.reason = "lock", "truelock first: missing " .. table.concat(missing, ", ")
    .. (pariah.groupOrderNote and (" (" .. pariah.groupOrderNote .. ")") or "")
  return knife(eq, "trace " .. lockTrace() .. " " .. t)
end

function pariah_groupDispatch()
  wOpen()
  local cls = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
  if cls ~= "Pariah" then hold("class " .. tostring(cls) .. ": not Pariah") return end
  if not target or target == "" then hold("no target set") return end
  if ataxia and ataxia.afflictions and ataxia.afflictions.aeon then hold("in aeon") return end
  local v = gmcp.Char.Vitals or {}
  if v.bal ~= "1" or v.eq ~= "1" then
    wHold("balance " .. tostring(v.bal) .. ", equilibrium " .. tostring(v.eq) .. " (both must be 1)")
    return
  end
  if not (ataxia and ataxia.playersHere and table.contains(ataxia.playersHere, target)) then
    hold(tostring(target) .. " is not in ataxia.playersHere")
    return
  end
  if reboundHold and reboundHold.gate(pariah_groupDispatch) then wHold("rebound hold") return end
  if ataxia_proneShieldHolding and ataxia_proneShieldHolding() then
    if ataxia_proneShieldHeldSay then ataxia_proneShieldHeldSay("the pariah group round") end
    hold("prone-shield hold: the whole round waits")
    return
  end

  local before = target
  local mark = wMark()
  local pre = combatQueue and combatQueue() or ""
  wNoteCq(mark)
  if tdeliverance == true then hold("Deliverance on " .. tostring(before) .. ": no round this press") return end
  if target ~= before then hold("combatQueue target changed: no round this press") return end
  -- Preserve combatQueue's defensive commands even when an attack must hold.
  -- Deliverance and changed-target holds above still discard the whole prefix.
  local sep = ataxia.settings and ataxia.settings.separator or ";"
  if pre:sub(-#sep) == sep then pre = pre:sub(1, -#sep - 1) end
  if pre ~= "" then send(pre) end
  if ataxia.afflictions and ataxia.afflictions.paralysis then hold("we are paralysed: no attack") return end
  if not (pariah.state and pariah.canVirulence and haveAff and checkAffList and pariah.session and pariah.route
          and pariah.decide and pariah.boardExposed and pariah.pickPlague and pariah.scourgeReady) then
    hold("Pariah helpers (ataxia/ataxia/007, pariah/001) or affliction tracker are not loaded")
    return
  end

  local r, reason = decide(target)
  if not r then hold(reason) return end
  wPick(r)
  for i, command in ipairs(r.parts) do
    send((i == 1 and "queue addclearfull free " or "queue add free ") .. command)
  end
  if r.solo and pariah.afterSend then pariah.afterSend(r.solo) end
  -- Only a change is said (v4.7.702).
  if ataxia_echoOnChange then ataxia_echoOnChange("pariahgroup:round", r.rung .. " | " .. r.reason, function(t) echo(t) end) else echo(r.rung .. " | " .. r.reason) end
end
