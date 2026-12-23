--- test_blocked_hits_2026_12_18.lua -- a blocked attack is neither landed nor cured (ataxia/017 ataxia_attackBlocked).
--
-- The maintainer, 2026-12-17: "That needs a whole system fix to not count shield or rebounding or barrier hits or
-- reflections or parried." Each line goes through the REAL folder state (trigger_lib isLive), the REAL pattern and the
-- REAL body of the triggers, against the REAL tracker (007, 008), the REAL API (017), the REAL group lock engine (012)
-- and the REAL opponent model (014), with their REAL event handlers. The game lines are captured ones:
--   swing + rebound   kb/raw/logs/ours/2026-10-27_135412_Tabethys.log:503, :505
--   shield beam       kb/raw/logs/ours/2026-10-27_135412_Tabethys.log:8544
--   reflection        kb/raw/logs/ours/2026-10-27_112717_Tabethys.log:5718
--   parry             kb/raw/logs/ours/2026-11-02_122916_Antoninus.log:1378
--   DSTAB prick       kb/raw/logs/ours/2026-11-07_164635_Saibel.log:442 (the name changed to the target of the case)
--   missed prick      kb/raw/logs/ours/2026-11-11_101431_Mizik.log:1319
-- The curse ward line is 402's own pattern: no capture yet (docs/live-checks.md, row 562).
-- Mudlet runs a temporary line trigger after the package's triggers of the same line; `game` runs it both ways where
-- the order could matter. Every global is restored at the end.

local mock = require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

local ok, err = pcall(function()

for _, k in ipairs({ "afflictionStatesV3", "affConfigV3", "simpleAffsV3", "affCacheV3", "targetBurningLevelV3",
  "affLastConfirmedV3", "targetDefensesV3", "cureBalancesV3", "cureBalanceTimerIDsV3", "passiveCooldownsV3",
  "negativeConfirmTimersV3", "ataxiaGroupLock", "ataxiaOpponent" }) do _G[k] = nil end
ataxiaTemp, tAffs, affTimers = {}, {}, {}
table.contains = table.contains or function(t, v)
  for _, x in pairs(t) do if x == v then return true end end
  return false
end

-- The event bus: the real handlers of 012 and 014 register on it at load.
local handlers, cured = {}, {}
local blockedEvents = 0
local nextId = 0
registerAnonymousEventHandler = function(ev, fn)
  if type(fn) ~= "function" then return 0 end
  nextId = nextId + 1
  handlers[nextId] = { ev = ev, fn = fn }
  return nextId
end
killAnonymousEventHandler = function(id) handlers[id] = nil end
raiseEvent = function(ev, ...)
  if ev == "target cured aff" then cured[#cured + 1] = (...) end
  if ev == "tar blocked" then blockedEvents = blockedEvents + 1 end
  for i = 1, nextId do
    local h = handlers[i]
    if h and h.ev == ev then h.fn(ev, ...) end
  end
end
-- tempLineTrigger(1, 1, fn): fn runs on the next line (game, below).
local links = {}
tempLineTrigger = function(from, n, fn) links[#links + 1] = fn; return #links end
tempRegexTrigger = function() return 77 end
killTrigger = function() end
local now = 1000
getEpoch = function() return now end
local timers = {}
tempTimer = function(d, f) timers[#timers + 1] = { at = now + d, f = f }; return #timers end
killTimer = function() return true end
ataxia = { afflictions = {}, settings = { separator = ";" }, playersHere = {} }

local LEVI = "src_new/scripts/levi_ataxia/levi/ataxia/"
for _, f in ipairs({ "016_Targeting_Functions", "017_Affliction_Management", "curing/002_Wide_Groups",
  "affliction_tracking_core/007_Branching_State_Tracker", "affliction_tracking_core/008_V3_Integration",
  "ataxia/001_Miscellaneous_Aff_Tracking_Methods", "ataxia/001_Default_Curing_Prios", "ataxia/013_Opponent_Data",
  "ataxia/012_Group_Lock_Engine", "ataxia/014_Opponent_Model" }) do
  local okf, e = pcall(dofile, LEVI .. f .. ".lua")
  assert(okf, f .. ": " .. tostring(e))
end
local G, O = ataxiaGroupLock, ataxiaOpponent

local TL = dofile("src_new/tests/trigger_lib.lua")
local TRG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local function body(file)
  local fh = assert(io.open(TRG .. file)); local s = fh:read("*a"); fh:close()
  return assert((loadstring or load)(s:match("%]%]%-%-\r?\n(.*)$")))
end
-- One game line: the links armed on the line before fire on it (first or last), and each named trigger, if it is on
-- and its real pattern matches, runs its real body.
-- Mudlet's line numbers: getLastLineNumber("main") is the newest line (the one being processed); getLineNumber() is the
-- user cursor, which moveCursor moves (503, 517-525 and 550 move it up a line before they give).
local lineNo, cursor = 0, 0
getLastLineNumber = function() return lineNo end
getLineNumber = function() return cursor end
moveCursor = function(_, y) cursor = tonumber(y) or cursor; return true end
moveCursorEnd = function() cursor = lineNo; return true end
local function nextLine(text)
  lineNo = lineNo + 1
  cursor = lineNo
  line = text
end
-- Mudlet runs a line's package triggers in tree order: a folder's child folders first (in _groups.yaml order), then
-- its own items (in file order; tools/convert_to_muddler.py _group_to_json). So an item's place is the post-order index
-- of its folder, then its path. 007_Hit_Dodged (folder Ataxia) runs before 274_Reb_Up (folder LeviAtax), and the game
-- line counter (the first folder) before everything (the third review).
local DISSOLVED = { ["For Levi"] = true, LEVI = true, Levitax = true, Levi_062424 = true, ["Levi Ataxia"] = true,
  leviticus = true }
local postOrder
local function treeOrder()
  if postOrder then return postOrder end
  postOrder = {}
  local fh = assert(io.open("src_new/triggers/_groups.yaml")); local src = fh:read("*a"); fh:close()
  local stack, nodes = {}, {}
  for raw in (src .. "\n"):gmatch("([^\n]*)\n") do
    local ind, name = raw:match("^(%s*)%- name: (.-)%s*$")
    if name then
      name = name:gsub("^['\"]", ""):gsub("['\"]$", "")
      while #stack > 0 and stack[#stack].ind >= #ind do table.remove(stack) end
      local up = stack[#stack]
      local node = { ind = #ind, path = (up and up.path .. "/" or "") .. name, kids = {} }
      if up then up.kids[#up.kids + 1] = node else nodes[#nodes + 1] = node end
      stack[#stack + 1] = node
    end
  end
  local n = 0
  local function visit(node)
    for _, k in ipairs(node.kids) do visit(k) end
    n = n + 1
    postOrder[node.path] = n
  end
  for _, r in ipairs(nodes) do visit(r) end
  return postOrder
end
local function placeOf(file)
  local fh = assert(io.open(TRG .. file)); local s = fh:read("*a"); fh:close()
  local h = s:match("hierarchy:\r?\n(.-)\r?\n[%a]")
  local parts = {}
  for name in (h or ""):gmatch("%- ([^\r\n]+)") do
    if not DISSOLVED[name] then parts[#parts + 1] = name end
  end
  return treeOrder()[table.concat(parts, "/")] or math.huge
end
local function inTreeOrder(files)
  local out = {}
  for _, f in ipairs(files) do out[#out + 1] = { f = f, k = placeOf(f) } end
  table.sort(out, function(a, b) if a.k ~= b.k then return a.k < b.k end return a.f < b.f end)
  local r = {}
  for _, x in ipairs(out) do r[#r + 1] = x.f end
  return r
end
local COUNTER = "game_line_counter/001_Game_Line_Counter.lua"

-- One game line: every named trigger (and the game line counter), if it is on and its real pattern matches, runs its
-- real body in Mudlet's tree order; then the temporary line triggers armed on the line before (Mudlet runs temporary
-- triggers after the package's; `linkFirst` tries the other order). `multi` = { file, multimatches }: a multiline
-- trigger completing on this line, in its tree place.
local function game(files, text, linkFirst, multi)
  local due = links
  links = {}
  nextLine(text)
  local all = {}
  for _, f in ipairs(files) do all[#all + 1] = f end
  if multi then all[#all + 1] = multi[1] end
  all = inTreeOrder(all)
  table.insert(all, 1, COUNTER)                -- the first folder: before any other trigger, and before `linkFirst`
  for i, file in ipairs(all) do
    if i == 2 and linkFirst then for _, fn in ipairs(due) do fn() end end
    local live, folder = TL.isLive(TRG .. file)
    if not live then error(file .. " is off in folder " .. tostring(folder)) end
    if multi and file == multi[1] then
      line, multimatches = text, multi[2]
    else
      local m = TL.captures(TL.patterns(TRG .. file), text)
      if not m then error(file .. " does not match: " .. text) end
      line, matches = text, m
    end
    body(file)()
  end
  if linkFirst and #all == 1 then for _, fn in ipairs(due) do fn() end end
  if not linkFirst then for _, fn in ipairs(due) do fn() end end
end
-- A MULTILINE trigger over two game lines (its hit line, then the line its last pattern reads): the trigger's REAL
-- patterns build `multimatches` as Mudlet does (one entry per pattern, an empty one for the line spacer). It runs on the
-- second line. `files` run on each line too.
local function gameMulti(file, lines, files)
  local pats = TL.patterns(TRG .. file)
  local mm, li = {}, 0
  for _, p in ipairs(pats) do
    if p.type == 5 then
      mm[#mm + 1] = {}
    else
      li = li + 1
      local m = TL.captures({ p }, lines[li])
      if not m then error(file .. " does not match line " .. li .. ": " .. tostring(lines[li])) end
      mm[#mm + 1] = m
    end
  end
  if li ~= #lines then error(file .. ": " .. li .. " patterns read, " .. #lines .. " lines given") end
  game(files or {}, lines[1])
  game(files or {}, lines[2], false, { file, mm })
end

local SWING = "You swing Malice, a vicious multi-tonal scimitar at Ada with all your might."
local WEAVE = "With a lightning-fast jab of your blade you puncture the cluster of nerves just below the left shoulder of Ada."
local REBOUND = "The attack rebounds back onto you!"
local SWING_FILES = { "double_slash/009_Swing_nolimb.lua" }
local REBOUND_FILES = { "274_Reb_Up.lua", "double_slash/007_Hit_Dodged.lua" }   -- game() runs them in tree order

local function world(who)
  mock.reset()
  now, cured, links, timers, blockedEvents = 1000, {}, {}, {}, 0
  target = who or "Ada"
  isTargeted = function(n) return type(n) == "string" and n:lower() == target:lower() end
  -- Our own output grows the main window during the pass (Mudlet TBuffer::append in trigger mode; the third review):
  -- each "\n" we echo and each echoed send is a new last line. The line key must not move with it.
  local function bump(t) if type(t) == "string" and t:find("\n") then lineNo = lineNo + 1 end end
  cecho, decho, echo = bump, bump, bump
  ataxiaEcho = function(t) bump("\n" .. tostring(t)) end
  leviEcho = function(_, t) bump("\n" .. tostring(t)) end
  send = function(_, show) if show ~= false then lineNo = lineNo + 1 end end
  checkTargetLocks, cinsertText, predictBal = function() end, function() end, function() end
  local noop = function() end
  selectCurrentLine, selectString, fg, bg, resetFormat, deselect, setBold = noop, noop, noop, noop, noop, noop, noop
  zgui, partyrelay, affs_to_colour = nil, false, {}
  ataxia.afflictions = {}
  ataxiaTemp = { hitCount = 0, class = "Infernal", sendSerial = 0 }
  tAffs, affTimers, tBals = {}, {}, { timers = {} }
  envenomList, envenomListTwo = { "curare" }, { "kalmia" }
  affConfigV3.enabled, affConfigV3.debugEcho = true, false
  resetStatesV3()
end
local P = function(a) return getAffProbabilityV3(a) end
local MISS = "You lash out at Ada with Malice, a vicious multi-tonal scimitar, but miss."
-- The cure events of `aff` (the swing line itself erases "shield": that one is the swing's, not the block's).
local function curesOf(aff)
  local n = 0
  for _, a in ipairs(cured) do if a == aff then n = n + 1 end end
  return n
end
local function gl() return ataxiaTemp.groupLock end
local function opp() return O.state(target, true) end

describe("a blocked attack: the hit line's give is taken back, and it is no cure", function()
  for _, linkFirst in ipairs({ false, true }) do
    it("rebound right after the swing (link " .. (linkFirst and "first" or "last") .. "): paralysis was never there", function()
      world()
      local t0 = now
      game(SWING_FILES, SWING)
      expect(P("paralysis")).toBe(1)
      game(REBOUND_FILES, REBOUND, linkFirst)
      expect(P("paralysis")).toBe(0)
      expect(tAffs.paralysis and true or false).toBeFalse()
      expect(curesOf("paralysis")).toBe(0)                 -- no "target cured aff": a block is not a cure
      expect(ataxia_attackOutcome(target, "paralysis", t0)).toBe("blocked")
      expect(ataxia_landed(target, "paralysis", t0)).toBeFalse()
      expect((ataxia_blockedSince(target, t0))).toBe("rebounding")
      expect(tAffs.rebounding).toBeTrue()                  -- his rebounding is still read from the line
      expect(#ataxiaTemp.blocks.ada).toBe(1)               -- 274, 007 and the link: one line, one stamp
    end)
  end

  it("control: the same swing with no block line after it landed, and counts", function()
    world()
    local t0 = now
    game(SWING_FILES, SWING)
    game({}, "Balance used: 1.8s.")
    expect(P("paralysis")).toBe(1)
    expect(ataxia_attackOutcome(target, "paralysis", t0)).toBe("landed")
    expect(ataxia_blockedSince(target, t0)).toBeNil()
    game(REBOUND_FILES, REBOUND)                         -- a rebound one line later is another attack's
    expect(P("paralysis")).toBe(1)
  end)

  it("a parry right after our give takes it back (the link); kind parry", function()
    world("Titonus")
    local t0 = now
    game(SWING_FILES, "You swing Malice, a vicious multi-tonal scimitar at Titonus with all your might.")
    game({}, "Titonus parries the attack with a deft manoeuvre.")
    expect(P("paralysis")).toBe(0)
    expect((ataxia_blockedSince(target, t0))).toBe("parry")
    expect(curesOf("paralysis")).toBe(0)
  end)

  it("an ally's parry with no give of ours before it stamps nothing", function()
    world("Titonus")
    tarAffed("asthma")
    game({}, "Balance used: 1.8s.")                      -- the link of that give is spent on this line
    local t0 = now
    game({}, "Titonus parries the attack with a deft manoeuvre.")
    expect(ataxia_blockedSince(target, t0)).toBeNil()
    expect(P("asthma")).toBe(1)
  end)

  it("a reflection right after our give takes it back; kind reflection", function()
    world("Akri")
    local t0 = now
    game(SWING_FILES, "You swing Malice, a vicious multi-tonal scimitar at Akri with all your might.")
    game({ "798_Reflection_Blinks_Out.lua" }, "A reflection of Akri blinks out of existence.")
    expect(P("paralysis")).toBe(0)
    expect((ataxia_blockedSince(target, t0))).toBe("reflection")
  end)

  it("a party call is never taken back by the line after it", function()
    world("Titonus")
    paAff("curare")
    game({}, "Titonus parries the attack with a deft manoeuvre.")
    expect(P("paralysis")).toBe(1)
  end)

  it("a belief held in part before the give is restored to that part", function()
    world()
    afflictionStatesV3 = { { affs = { paralysis = true }, prob = 0.5 }, { affs = {}, prob = 0.5 } }
    rebuildCacheV3(); syncToOldSystemV3()
    game(SWING_FILES, SWING)
    expect(P("paralysis")).toBe(1)
    game(REBOUND_FILES, REBOUND)
    expect(P("paralysis")).toBe(0.5)
    expect(#afflictionStatesV3).toBe(2)
  end)

  it("HIGH 1 (b): a two-blade round, blade 1 lands and blade 2 misses: blade 1 stays", function()
    world()
    local t0 = now
    game(SWING_FILES, SWING)
    game({ "double_slash/007_Hit_Dodged.lua" }, MISS)
    expect(P("paralysis")).toBe(1)
    expect(ataxia_attackOutcome(target, "paralysis", t0)).toBe("landed")
    expect((ataxia_blockedSince(target, t0))).toBe("miss")
  end)

  it("HIGH 1 (a): a multiline trigger's give on its outcome line stays when line 3 is the next attack's parry", function()
    world()
    gameMulti("double_slash/001_Swing.lua", { "You swing Malice at Ada's torso with all your might.",
      "As you carve into Ada, you perceive that you have dealt 10% damage to her torso." })
    expect(P("paralysis")).toBe(1)
    game({}, "Ada parries the attack with a deft manoeuvre.")
    expect(P("paralysis")).toBe(1)
  end)

  it("MEDIUM 5: a Psion weave whose outcome line is a reflection gives nothing, and the block is stamped", function()
    world()
    lb = { Ada = { hits = { head = 0 } } }
    send, psion_bleedAdd = function() end, function() end
    local t0 = now
    gameMulti("519_Weariness_2.lua", { WEAVE, "A reflection of Ada blinks out of existence." })
    expect(P("weariness")).toBe(0)
    expect((ataxia_blockedSince(target, t0))).toBe("reflection")
  end)

  it("re-review N3: a weave that moves the cursor before it gives (519) keeps its landing when line 3 is a parry", function()
    world()
    lb = { Ada = { hits = { head = 0 } } }
    send, psion_bleedAdd = function() end, function() end
    gameMulti("519_Weariness_2.lua", { WEAVE, "Balance used: 2.1s." })
    expect(P("weariness")).toBe(1)
    game({}, "Ada parries the attack with a deft manoeuvre.")
    expect(P("weariness")).toBe(1)
  end)

  it("re-review N5: a weave whose outcome line is the NEXT attack's miss line still lands", function()
    world()
    lb = { Ada = { hits = { head = 0 } } }
    send, psion_bleedAdd = function() end, function() end
    gameMulti("519_Weariness_2.lua", { WEAVE, MISS })
    expect(P("weariness")).toBe(1)
  end)

  it("re-review N1: a multiline trigger whose last pattern is the hit line (composition/009): a rebound after it takes the venom back", function()
    world()
    gameMulti("composition/009_Dstab_Venom_-_Jab.lua", { "You rub some curare on a dirk.", "You viciously jab a dirk into Ada." })
    expect(P("paralysis")).toBe(1)
    game(REBOUND_FILES, REBOUND)
    expect(P("paralysis")).toBe(0)
  end)

  it("re-review N2: a parry that cures nothing (443 erases a nausea he does not have) restores a belief held in part", function()
    world()
    afflictionStatesV3 = { { affs = { paralysis = true }, prob = 0.5 }, { affs = {}, prob = 0.5 } }
    rebuildCacheV3(); syncToOldSystemV3()
    game(SWING_FILES, SWING)
    expect(P("paralysis")).toBe(1)
    game({ "443_Nausea_Lost_-_Parry.lua" }, "Ada parries the attack with a deft manoeuvre.")
    expect(P("paralysis")).toBe(0.5)
  end)

  for _, linkFirst in ipairs({ false, true }) do
    it("re-review N4: one rebound line is one block event (274 and the link, link " .. (linkFirst and "first" or "last") .. ")", function()
      world()
      game(SWING_FILES, SWING)
      game(REBOUND_FILES, REBOUND, linkFirst)
      expect(blockedEvents).toBe(1)
      expect(P("paralysis")).toBe(0)
    end)
  end

  it("a defence given on the block line before any stamp (a trigger that does not stamp) is given again after the restore", function()
    world()
    afflictionStatesV3 = { { affs = { paralysis = true }, prob = 0.5 }, { affs = {}, prob = 0.5 } }
    rebuildCacheV3(); syncToOldSystemV3()
    game(SWING_FILES, SWING)
    local due = links
    links = {}
    nextLine(REBOUND)
    tarAffed("rebounding")                                -- before the link, and no stamp
    for _, fn in ipairs(due) do fn() end
    expect(P("paralysis")).toBe(0.5)
    expect(P("rebounding")).toBe(1)
  end)

  it("re-review N7: a give with no link carries no earlier record's id", function()
    world()
    game(SWING_FILES, SWING)
    expect(ataxiaTemp.giveRec ~= nil).toBeTrue()
    paAff("kalmia")
    expect(ataxiaTemp.giveRec).toBeNil()
  end)

  -- The third review's cases (docs/reviews/rca-blocked-hits-2026-12-17.md, "Third review").
  -- R3: Mudlet appends a trigger's "\n" echo to the buffer during the pass (TBuffer::append in trigger mode), so
  -- getLastLineNumber("main") grows by one; checkTargetLocks (curing/003:62) prints "\n[LOCKS]" at most every 15 s.
  local function lockEcho()
    local echoed = false
    cecho = function(s) if type(s) == "string" and s:find("\n") then lineNo = lineNo + 1 end end
    checkTargetLocks = function() if not echoed then echoed = true; cecho("\n<purple>   [LOCKS]:  soft.") end end
  end

  it("R3-A: an outcome trigger that gives twice keeps both when a lock echo prints between them (line 3 = next attack's parry)", function()
    world()
    envenomList = { "exploit" }
    lockEcho()
    gameMulti("double_slash/001_Swing.lua", { "You swing Malice at Ada's torso with all your might.",
      "As you carve into Ada, you perceive that you have dealt 10% damage to her torso." })
    expect(P("weariness")).toBe(1)
    expect(P("paranoia")).toBe(1)
    game({}, "Ada parries the attack with a deft manoeuvre.")
    expect(P("weariness")).toBe(1)
    expect(P("paranoia")).toBe(1)
  end)

  it("R3-B: two gives on one hit line with a lock echo between: one rebound is one event", function()
    world()
    ataxiaTemp.opponent = nil
    envenomList = { "exploit" }
    lockEcho()
    game(SWING_FILES, SWING)
    game(REBOUND_FILES, REBOUND)
    expect(P("weariness")).toBe(0)
    expect(P("paranoia")).toBe(0)
    expect(blockedEvents).toBe(1)
    expect(opp().counts["blocked:rebounding"]).toBe(1)
  end)

  it("R3-C: a lock echo inside 274's give, then 007 stamps the same rebound line: one stamp, one event", function()
    world()
    game(SWING_FILES, SWING)
    lockEcho()
    game(REBOUND_FILES, REBOUND)
    expect(P("paralysis")).toBe(0)
    expect(#ataxiaTemp.blocks.ada).toBe(1)
    expect(blockedEvents).toBe(1)
  end)

  for _, venoms in ipairs({ { "curare" }, { "exploit" } }) do
    it("R3-E (Codex): the REAL order 007 then 274, 007 echoes its [REBOUND] line: one rebound is one event (" .. venoms[1] .. ")", function()
      world()
      ataxiaTemp.opponent = nil
      envenomList = venoms
      cecho = function(s) if type(s) == "string" and s:find("\n") then lineNo = lineNo + 1 end end
      ataxiaEcho = function(t) cecho("\n[LEVI] " .. tostring(t)) end
      game(SWING_FILES, SWING)
      game({ "double_slash/007_Hit_Dodged.lua", "274_Reb_Up.lua" }, REBOUND)   -- tree order: 007 first
      expect(#ataxiaTemp.blocks.ada).toBe(1)
      expect(blockedEvents).toBe(1)
      expect(opp().counts["blocked:rebounding"]).toBe(1)
    end)
  end

  it("R3-D control: no block line, a lock echo between two gives: both stay, no event", function()
    world()
    envenomList = { "exploit" }
    lockEcho()
    game(SWING_FILES, SWING)
    game({}, "Balance used: 1.8s.")
    expect(P("weariness")).toBe(1)
    expect(P("paranoia")).toBe(1)
    expect(blockedEvents).toBe(0)
  end)

  it("MEDIUM 2: a cure on the block line itself (443 erases nausea on the parry) is not undone by the take-back", function()
    world()
    tarAffed("nausea")
    game({}, "Balance used: 1.8s.")
    game(SWING_FILES, SWING)
    game({ "443_Nausea_Lost_-_Parry.lua" }, "Ada parries the attack with a deft manoeuvre.")
    expect(P("paralysis")).toBe(0)
    expect(P("nausea")).toBe(0)
  end)

  it("MEDIUM 6: a clock running before the give gets its remainder back, not a fresh one", function()
    world()
    tarAffed("hamstring")
    local due = ataxiaTemp.tarAffDeadline.hamstring
    game({}, "Balance used: 1.8s.")
    now = now + 4
    nextLine("You duck low, your blade slicing into the left leg of Ada.")
    tarAffed("hamstring")                                 -- a hit line gives it again: a fresh 10 s
    expect(ataxiaTemp.tarAffDeadline.hamstring).toBe(now + 10)
    game({}, "Ada parries the attack with a deft manoeuvre.")
    expect(ataxiaTemp.tarAffDeadline.hamstring).toBe(due)
    expect(P("hamstring")).toBe(1)
  end)

  it("the age limit: a block line more than a second after the give takes nothing back", function()
    world()
    game(SWING_FILES, SWING)
    now = now + 1.5
    game({}, "Ada parries the attack with a deft manoeuvre.")
    expect(P("paralysis")).toBe(1)
  end)

  it("two gives on one line are one give: a rebound takes both back (exploit: weariness and paranoia)", function()
    world()
    envenomList = { "exploit" }
    game(SWING_FILES, SWING)
    expect(P("weariness")).toBe(1)
    expect(P("paranoia")).toBe(1)
    game(REBOUND_FILES, REBOUND)
    expect(P("weariness")).toBe(0)
    expect(P("paranoia")).toBe(0)
  end)

  it("his defences from a block line arm no link: a parry after the rebound line keeps his rebounding", function()
    world()
    game(REBOUND_FILES, REBOUND)
    expect(P("rebounding")).toBe(1)
    game({}, "Ada parries the attack with a deft manoeuvre.")
    expect(P("rebounding")).toBe(1)
  end)

  it("a target change between the give and the block leaves the new target's tracker alone", function()
    world()
    game(SWING_FILES, SWING)
    target = "Bob"
    resetStatesV3()
    ataxiaTemp.giveNoLink = true
    tarAffed("paralysis")                                 -- Bob's own paralysis (a call), on the parry line's eve
    ataxiaTemp.giveNoLink = nil
    game({}, "Ada parries the attack with a deft manoeuvre.")
    expect(P("paralysis")).toBe(1)
  end)

  it("an in-place line that only the link reads (no trigger of its own) takes nothing back", function()
    world()
    game(SWING_FILES, SWING)
    game({}, MISS)
    expect(P("paralysis")).toBe(1)
    expect(blockedEvents).toBe(1)
  end)

  it("a stamp never takes back a give made on its own line (only the give of the line before)", function()
    world()
    nextLine("Ada parries the attack with a deft manoeuvre.")
    tarAffed("asthma")                                   -- some trigger of this same line gives
    ataxia_attackBlocked("Ada", "parry", "line")
    expect(P("asthma")).toBe(1)
  end)

  it("a rebound with no give before it is still stamped (274's own line)", function()
    world()
    local t0 = now
    game(REBOUND_FILES, REBOUND)
    expect((ataxia_blockedSince(target, t0))).toBe("rebounding")
  end)

  it("a shield beam: no give, one stamp for 275 and 167 on the one line", function()
    world("Belaziel")
    local t0 = now
    game({ "275_Shield_1.lua", "167_Shield.lua" }, "A dizzying beam of energy strikes you as your attack rebounds off of Belaziel's shield.")
    expect((ataxia_blockedSince(target, t0))).toBe("shield")
    expect(#ataxiaTemp.blocks.belaziel).toBe(1)
    expect(ataxia_attackOutcome(target, "paralysis", t0)).toBe("blocked")
  end)

  it("a warded curse (402's pattern, live check 562) is a block, never a landing", function()
    world()
    local t0 = now
    game({ "402_Cursewarded.lua" }, "You try to curse Ada, but she is warded.")
    expect((ataxia_blockedSince(target, t0))).toBe("curseward")
  end)

  it("Serpent DSTAB that rebounds (serpent/001): no venom given, the block stamped", function()
    world("Saibel")
    local t0 = now
    multimatches = { { "You quickly prick Saibel with your dirk.", "Saibel" }, {}, { REBOUND } }
    line = REBOUND
    body("serpent/001_Doublestab.lua")()
    expect(P("paralysis")).toBe(0)
    expect(P("asthma")).toBe(0)
    expect((ataxia_blockedSince(target, t0))).toBe("rebounding")
    expect(ataxia_attackOutcome(target, "paralysis", t0)).toBe("blocked")
  end)

  it("Serpent prick 1 missed (serpent/011): prick 1 blocked, prick 2's venom landed", function()
    world("Mizik")
    local t0 = now
    multimatches = { { "You stab your dirk quickly at Mizik but miss by a hair.", "Mizik" }, {},
      { "Striking like a snake, you prick Mizik a second time with your dirk." } }
    line = multimatches[3][1]
    body("serpent/011_Doublestab_(first_hit_missed).lua")()
    expect(P("asthma")).toBe(1)
    expect(ataxia_attackOutcome(target, "asthma", t0)).toBe("landed")
    expect(ataxia_attackOutcome(target, "paralysis", t0)).toBe("blocked")
  end)
end)

describe("the group lock engine: a blocked piece is neither landed nor refused", function()
  it("four sends each stopped by the shield do not rest the piece", function()
    world("Belaziel")
    for _ = 1, G.REPEAT_LIMIT do
      now = now + 1
      G.charge("paralysis")
      game({ "275_Shield_1.lua" }, "A dizzying beam of energy strikes you as your attack rebounds off of Belaziel's shield.")
    end
    expect(gl().resting.paralysis).toBeNil()
  end)

  it("the fourth send blocked: the rest it started is lifted, said once", function()
    world("Belaziel")
    local said = {}
    ataxiaEcho = function(s) said[#said + 1] = s end
    for _ = 1, G.REPEAT_LIMIT do now = now + 1; G.charge("paralysis") end
    expect(gl().resting.paralysis ~= nil).toBeTrue()
    game({ "275_Shield_1.lua" }, "A dizzying beam of energy strikes you as your attack rebounds off of Belaziel's shield.")
    expect(gl().resting.paralysis).toBeNil()
    expect(gl().streaks.paralysis.n).toBe(G.REPEAT_LIMIT - 1)
    expect(said[#said]:find("does not rest", 1, true) ~= nil).toBeTrue()
  end)

  it("MEDIUM 4: a parry of blade 2 uncounts only blade 2's piece of the round, not blade 1's", function()
    world()
    now = now + 1
    G.charge("paralysis")
    G.charge("asthma")
    G.charge("paralysis")   -- a second round: n = 2 for both
    G.charge("asthma")
    game(SWING_FILES, SWING)                                       -- blade 1: paralysis lands
    game(SWING_FILES, SWING)                                       -- blade 2: asthma
    game({}, "Ada parries the attack with a deft manoeuvre.")      -- blade 2 parried
    expect(P("asthma")).toBe(0)
    expect(gl().streaks.asthma.n).toBe(1)
    expect(gl().streaks.paralysis.n).toBe(2)
  end)

  it("control: four sends with no line at all rest it", function()
    world("Belaziel")
    for _ = 1, G.REPEAT_LIMIT do now = now + 1; G.charge("paralysis") end
    expect(gl().resting.paralysis ~= nil).toBeTrue()
  end)

  it("a landing that a rebound took back is no landing: the next send continues the streak", function()
    world()
    now = now + 1
    G.charge("paralysis")
    now = now + 0.5
    game(SWING_FILES, SWING)
    expect(gl().landedAt.paralysis).toBe(now)
    game(REBOUND_FILES, REBOUND)
    expect(gl().landedAt.paralysis).toBeNil()
  end)

  it("held key: presses with no send charge nothing, and a block line then changes no streak", function()
    world()
    local serial = G.serial()
    for _ = 1, 10 do now = now + 0.43; G.chargeIfSent(serial, "paralysis") end
    expect(gl()).toBeNil()                               -- nothing charged: the engine's state was never made
    game(REBOUND_FILES, REBOUND)
    expect(gl().streaks.paralysis).toBeNil()
    expect(gl().resting.paralysis).toBeNil()
  end)
end)

-- The rows of 2026-12-21_135420_Titonus.log 14:00:34.731, 38.829 and 40.907 (ours).
describe("EPITOMISE avoided our attack", function()
  local EPI = "833_Epitomise_Avoided_Our_Attack.lua"
  local AVOIDED = "Even as you begin your attack Grounde is in motion, confounding your attempt with preternatural grace."
  it("a charged round that it avoided does not count toward the rest; the same rounds with no line do", function()
    world("Grounde")
    for i = 1, 4 do ataxiaTemp.sendSerial = i; now = now + 2; G.charge("slickness"); game({ EPI }, AVOIDED) end
    expect(gl().resting.slickness).toBeNil(); expect(gl().streaks.slickness).toBeNil()
    expect((ataxia_blockedSince("Grounde", now))).toBe("epitomise")
    world("Grounde")
    for i = 1, 4 do ataxiaTemp.sendSerial = i; now = now + 2; G.charge("slickness") end
    expect(gl().resting.slickness ~= nil).toBeTrue()
  end)
  it("it replaces the attack line: the hit before it stays given (the slice landed, the smash was avoided)", function()
    world("Grounde")
    game(SWING_FILES, "You swing Malice, a vicious multi-tonal scimitar at Grounde with all your might.")
    expect(P("paralysis")).toBe(1); game({ EPI }, AVOIDED); expect(P("paralysis")).toBe(1)
  end)
end)

-- METABOLISE (kb/defences/metabolise.md): the drive-off line names no attacker. The rows are ours; each case names its log.
describe("a venom that METABOLISE drove off", function()
  local DROVE, DSTAB = "832_Drives_Off_An_Affliction.lua", "serpent/001_Doublestab.lua"
  local function drove(who, aff) return "Gritting his teeth, " .. who .. " drives off the attempt to afflict him with " .. (aff or "paralysis") .. "." end
  local said
  local function calls(who, class)
    world(who); said, partyrelay = {}, true
    ataxiaTemp.class, gmcp = class, { Char = { Status = { class = class } } }
    ataxia_partyCallAllowed = function() return true end
    send = function(s) said[#said + 1] = s end
  end
  local function gathered() -- the 0.1 s of the party call pass
    now = now + 0.2
    for _, x in ipairs(timers) do if x.f and x.at <= now then local f = x.f; x.f = nil; f() end end
    return table.concat(said, " | ")
  end
  local function dstab()
    gameMulti(DSTAB, { "You quickly prick Mizik with your dirk.", "Striking like a snake, you prick Mizik a second time with your dirk." })
  end

  it("two venoms, the FIRST driven off: asthma stays, paralysis goes, the call says asthma only (2026-11-19_131350_Pharaus.log 13:14:07.739)", function()
    calls("Mizik", "Serpent"); dstab()
    expect(P("paralysis")).toBe(1); expect(P("asthma")).toBe(1)
    game({ DROVE }, drove("Mizik"))
    expect(P("paralysis")).toBe(0); expect(tAffs.paralysis and true or false).toBeFalse(); expect(P("asthma")).toBe(1)
    expect(ataxia_attackOutcome("Mizik", "paralysis", 999)).toBe("none"); expect(ataxia_landed("Mizik", "asthma", 999)).toBeTrue()
    expect(curesOf("paralysis")).toBe(0)
    expect(gathered()).toBe("pt Mizik: asthma")
  end)
  it("no drive-off line: both stay and both are called", function()
    calls("Mizik", "Serpent"); dstab(); game({}, "Balance used: 1.8s.")
    expect(P("paralysis")).toBe(1); expect(gathered()).toBe("pt Mizik: paralysis and asthma")
  end)
  it("the only venom driven off: no call at all", function()
    calls("Mizik", "Serpent"); envenomListTwo = {}; dstab(); game({ DROVE }, drove("Mizik"))
    expect(P("paralysis")).toBe(0); expect(gathered()).toBe("")
  end)
  -- The Sword and Shield triggers sit in "Affs Post Queue - Gated", which the queue's run line switches on.
  local function gated(...)
    local real = TL.isLive
    TL.isLive = function() return true end
    local okg, e = pcall(game, ...)
    TL.isLive = real
    if not okg then error(e, 0) end
  end
  local SMASH = "You quickly lunge to the side, bringing your shield around to smash into the spine of Grounde."
  it("an ally's attempt driven off 52 ms after our smash: our paralysis stays (2026-12-21_135420_Titonus.log 14:00:43.297, .349)", function()
    for _, gap in ipairs({ 0.052, 0.01 }) do -- also when the ally is quicker: the line before is his
      calls("Grounde", "Runewarden")
      gated({ "snb/002_Smash_Mid.lua" }, SMASH)
      expect(P("paralysis")).toBe(1)
      now = now + gap
      game({}, "Sprucebruce stares at Grounde, giving him the evil eye."); game({}, "Sprucebruce stares at Grounde, giving him the evil eye.")
      game({ DROVE }, drove("Grounde"))
      expect(P("paralysis")).toBe(1); expect(ataxia_landed("Grounde", "paralysis", 999)).toBeTrue()
    end
  end)
  it("our own smash driven off on the next line: gone", function()
    calls("Grounde", "Runewarden"); gated({ "snb/002_Smash_Mid.lua" }, SMASH); game({ DROVE }, drove("Grounde"))
    expect(P("paralysis")).toBe(0)
  end)
  it("an ally's earlier paralysis that is still held stays (2026-10-27_135412_Tabethys.log 13:55:55.644, .894, .897)", function()
    calls("Jakiro", "Infernal")
    game({ "420_Paralysis.lua" }, "Horror overcomes Jakiro's face as his body stiffens into paralysis.")
    now = now + 0.25; envenomList = { "curare" }
    game({ "double_slash/009_Swing_nolimb.lua" }, "You swing Severance, a vorpal sanguine scimitar at Jakiro with all your might.")
    game({ DROVE }, drove("Jakiro"))
    expect(P("paralysis")).toBe(1); expect(tAffs.paralysis).toBeTrue()
    expect(ataxiaTemp.gaveAt.jakiro.paralysis).toBe(1000) -- the ally's time, not ours
  end)
  it("a give of ours that is 0.2 s old is not the one he drove off", function()
    calls("Grounde", "Runewarden"); gated({ "snb/002_Smash_Mid.lua" }, SMASH); now = now + 0.2
    game({}, "You are already wielding that."); game({ DROVE }, drove("Grounde")); expect(P("paralysis")).toBe(1)
  end)
  it("the horror line is no hit of ours", function()
    calls("Jakiro", "Infernal"); game({}, "You swing Severance, a vorpal sanguine scimitar at Khalayx with all your might.")
    game({ "420_Paralysis.lua" }, "Horror overcomes Jakiro's face as his body stiffens into paralysis.")
    game({}, "You are already wielding that."); game({ DROVE }, drove("Jakiro")); expect(P("paralysis")).toBe(1)
  end)
  it("a slice whose give comes on the drive-off line itself (snb/001 reads the line after the slice)", function()
    calls("Grounde", "Runewarden"); envenomList = { "curare" }
    game({}, "You slice into Grounde with Valafar, a crimson-tinged hellforged longsword.")
    gated({ DROVE }, drove("Grounde"), false, { "snb/001_SnB_slice_no_limb.lua",
      { { "", "Grounde", "Valafar, a crimson-tinged hellforged longsword" }, {}, { drove("Grounde") } } })
    expect(P("paralysis")).toBe(0); expect(gathered()).toBe("")
  end)
  it("another player's drive-off, and one with no give of ours, change nothing", function()
    calls("Grounde", "Runewarden"); gated({ "snb/002_Smash_Mid.lua" }, SMASH); game({ DROVE }, drove("Khalayx")); expect(P("paralysis")).toBe(1)
    game({ DROVE }, drove("Grounde", "asthma")); expect(P("paralysis")).toBe(1)
  end)
end)

describe("the opponent model: a blocked landing is no landing, and his block is a habit", function()
  it("rebound after the swing: no give learned, blocked:rebounding counted", function()
    world()
    ataxiaTemp.opponent = nil
    game(SWING_FILES, SWING)
    expect(opp().gives).toBe(1)
    game(REBOUND_FILES, REBOUND)
    expect(opp().gives).toBe(0)
    expect(opp().held.paralysis).toBeNil()
    expect(opp().counts["blocked:rebounding"]).toBe(1)
  end)

  it("MEDIUM 3: two venoms on one line are one landing: a rebound takes both back", function()
    world()
    ataxiaTemp.opponent = nil
    envenomList = { "exploit" }
    game(SWING_FILES, SWING)
    expect(opp().gives).toBe(2)
    game(REBOUND_FILES, REBOUND)
    expect(opp().gives).toBe(0)
    expect(opp().held.weariness).toBeNil()
    expect(opp().held.paranoia).toBeNil()
    expect(opp().counts["blocked:rebounding"]).toBe(1)   -- one block line, one habit count
  end)

  -- METABOLISE names ONE affliction (017 ataxia_drivenOff, trigger 832). Break-back: drop the `metabolise` branch of
  -- O.onBlocked: two hits keep the paralysis he drove off, and one hit loses its asthma's give.
  local DROVE = { "832_Drives_Off_An_Affliction.lua" }
  local function drove(aff) return "Gritting his teeth, Mizik drives off the attempt to afflict him with " .. aff .. "." end
  local PRICK1 = "You quickly prick Mizik with your dirk."
  local PRICK2 = "Striking like a snake, you prick Mizik a second time with your dirk."
  local function hit(text, ...) game({}, text); for _, a in ipairs({ ... }) do tarAffed(a) end end
  local function fresh()
    world("Mizik")
    ataxiaTemp.opponent = nil
  end
  local function model() return ataxiaTemp.opponent.mizik end
  it("two hits on two lines, the FIRST venom driven off: the model forgets that one only", function()
    fresh(); hit(PRICK1, "paralysis"); hit(PRICK2, "asthma")
    expect(model().gives).toBe(2)
    local at = model().lastGiveAt
    game(DROVE, drove("paralysis"))
    expect(P("paralysis")).toBe(0)
    expect(model().held.paralysis).toBeNil(); expect(model().held.asthma ~= nil).toBeTrue()
    expect(model().gives).toBe(1); expect(model().lastGiveAt).toBe(at)
    expect(model().counts["blocked:metabolise"]).toBe(1)
  end)
  it("two venoms of one hit, one driven off: the other is still a give; both driven off: none, and no landing time", function()
    fresh(); hit(PRICK2, "paralysis", "asthma")
    expect(model().gives).toBe(2)
    game(DROVE, drove("paralysis"))
    expect(model().held.paralysis).toBeNil(); expect(model().held.asthma ~= nil).toBeTrue()
    expect(model().gives).toBe(1); expect(model().lastGiveAt).toBe(now)
    O.onBlocked("Mizik", "metabolise", { "asthma" }, ataxiaTemp.giveRec.id)
    expect(model().held.asthma).toBeNil(); expect(model().gives).toBe(0); expect(model().lastGiveAt).toBeNil()
  end)
  it("a venom the model already held: his drive-off gives the older landing back, and the redundant count", function()
    fresh(); hit(PRICK1, "paralysis"); local first = model().held.paralysis.t
    now = now + 5; hit(PRICK2, "paralysis"); expect(model().redundant).toBe(1)
    O.onBlocked("Mizik", "metabolise", { "paralysis" }, ataxiaTemp.giveRec.id)
    expect(model().held.paralysis.t).toBe(first); expect(model().gives).toBe(1); expect(model().redundant).toBe(0)
  end)
  it("a rebound right after a drive-off takes back only its own hit's counts", function()
    fresh(); hit(PRICK1, "paralysis"); hit(PRICK2, "asthma"); game(DROVE, drove("paralysis"))
    O.onBlocked("Mizik", "rebounding", { "asthma" }, ataxiaTemp.giveRec.id)
    expect(model().gives).toBe(0); expect(model().held.asthma).toBeNil()
  end)
  it("the replay of a fight log has no record id: the newest landing of that affliction goes", function()
    fresh(); hit(PRICK1, "paralysis"); hit(PRICK2, "asthma")
    O.onBlocked("Mizik", "metabolise", { "paralysis" })
    expect(model().held.paralysis).toBeNil(); expect(model().held.asthma ~= nil).toBeTrue(); expect(model().gives).toBe(1)
  end)

  it("control: a landed swing is learned", function()
    world()
    ataxiaTemp.opponent = nil
    game(SWING_FILES, SWING)
    game({}, "Balance used: 1.8s.")
    expect(opp().gives).toBe(1)
    expect(opp().held.paralysis ~= nil).toBeTrue()
  end)

  it("his rebounding and shield reach the tracker but are no affliction he cures", function()
    world()
    ataxiaTemp.opponent = nil
    tarAffed("rebounding")
    tarAffed("shield")
    expect(opp().gives).toBe(0)
    expect(opp().held.rebounding).toBeNil()
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.contains = savedContains
if not ok then error(err, 0) end
