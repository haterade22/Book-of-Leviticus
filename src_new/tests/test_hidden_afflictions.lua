--- test_hidden_afflictions.lua -- the hidden count (`ataxia.afflictions.unknown`), 2026-12-16
--
-- The Bard wade of 2026-12-16: the prompt showed 24 `?` while the game's DIAGNOSE at 16:46:35 named 4 hidden
-- afflictions (disloyalty, selarnia, voyria, weariness). The count went up at each hidden venom line (004
-- confirmedUnknownAff) and nothing lowered it, though the game sends a gmcp Char.Afflictions.Remove when server-
-- side curing cures a hidden affliction (798 removes of names never added, 6 raw wade records, OURS). The fixes:
--   1. 022 ataxia_hiddenRemoved, from 004 lostAff: a Remove of a name we did not hold and did not predict lowers it.
--   2. 022 ataxia_diagnoseAnswer, from trigger unknown_checks/007: the answer's text sets it to what the game named
--      that we do not hold.
--   3. 005: the prompt shows `N?` in OPEN gold, not N marks.
--   4. mnemosyne/009 S._askHidden: when the count is the only hold of a swarm decision, one checked DIAGNOSE.
-- REAL code: ataxia/004, 005, 022, trigger unknown_checks/007, basher/001, mnemosyne/009. One shared Lua state:
-- every global is put back at the end.

local mock = require("mock_mudlet")

local G0 = {}
for k, v in pairs(_G) do G0[k] = v end
local savedContains = table.contains
local function restore()
  for k in pairs(_G) do if G0[k] == nil then _G[k] = nil end end
  for k, v in pairs(G0) do if rawget(_G, k) ~= v then _G[k] = v end end
  table.contains = savedContains
end

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/unknown_checks/007_Diagnose_Answer.lua"

-- The DIAGNOSE answer of 2026-12-16 16:46:35, verbatim (2026-12-16_160930_Bard.log, rows 95339-95347).
local ANSWER = {
  "You are:",
  "blind.",
  "wearied in body.",
  "losing the bond with the animal spirits.",
  "inspires disloyalty in those nearby.",
  "suffering from voyria.",
  "deaf.",
  "weakened by the residual power of the Eye of Proteus (6).",
  "Equilibrium used: 0.89s.",
}

local ok, err = pcall(function()
  local clock = 80000
  getEpoch = function() return clock end
  ataxiaEcho = function() end
  table.contains = function(t, v)
    if type(t) ~= "table" then return false end
    for _, x in pairs(t) do if x == v then return true end end
    return false
  end
  Algedonic = { ApplySwaps = function() end, RestoreSwaps = function() end, Prioritize = function() end,
    Stack_My_Affs = function() end, Count_My_Affs = function() return 0 end, AffCount = 0 }
  ataxia_lockBreak = function() end
  ataxia_boxEcho = function() end
  zgui = nil
  ataxia = { settings = { separator = ";" }, afflictions = {}, defences = {},
    vitals = { hp = 5000, maxhp = 5000, mp = 4000, maxmp = 4000, hpp = 100, bleed = 0, bal = true, eq = true } }
  ataxiaBasher = { enabled = false }
  ataxiaTemp = {}
  gmcp = { Char = { Afflictions = { Add = { name = "" }, Remove = { "" }, List = {} } } }
  local rows = {}
  ataxia_decision = function(sys, action, why) rows[#rows + 1] = sys .. " " .. action .. ": " .. tostring(why) end
  local function lastRow(needle)
    for i = #rows, 1, -1 do if rows[i]:find(needle, 1, true) then return rows[i] end end
    return nil
  end

  -- Line triggers: the real trigger re-arms one line at a time (022 ataxia_diagnoseLine).
  local armed
  tempLineTrigger = function(_, _, fn) armed = fn; return 1 end
  local promptNow = false
  isPrompt = function() return promptNow end

  mock.reset()
  for _, f in ipairs({ SCR .. "004_Aff_gains_losses.lua", SCR .. "022_Hidden_Afflictions.lua" }) do
    local okF, errF = pcall(dofile, f)
    if not okF then error("Failed to load " .. f .. ": " .. tostring(errF), 0) end
  end

  local function remove(name)
    gmcp.Char.Afflictions.Remove = { name }
    lostAff()
  end
  -- The game's lines through the REAL trigger: its pattern is checked, its body is run on "You are:".
  local function answer(lines)
    for _, l in ipairs(lines) do
      line = l
      if l == "You are:" then
        dofile(TRIG)
      elseif armed then
        local fn = armed
        armed = nil
        fn()
      end
    end
  end

  describe("022: the game's DIAGNOSE texts are what kb/afflictions/afflictions.json gives", function()
    it("each text maps to the record's key (or its alias_of), in file order, and nothing else is in the table", function()
      local fh = assert(io.open("kb/afflictions/afflictions.json", "r"))
      local want, order, key, rec = {}, {}, nil, {}
      local function flush()
        if key and rec.diagnose then
          local d = rec.diagnose:gsub("^%s+", ""):gsub("%s+$", ""):lower()
          if d ~= "" and d ~= "none" then
            local tgt = rec.alias_of or key
            if not want[d] then want[d] = {}; order[#order + 1] = d end
            local dup = false
            for _, n in ipairs(want[d]) do if n == tgt then dup = true end end
            if not dup then want[d][#want[d] + 1] = tgt end
          end
        end
      end
      for l in fh:lines() do
        local k = l:match('^ "([^"]+)": {')
        if k then flush(); key, rec = k, {} end
        local f, v = l:match('^  "([%w_]+)": "(.*)",?$')
        if f == "diagnose" or f == "alias_of" then
          expect(v:find("\\", 1, true)).toBeNil() -- an escaped character would need a real JSON reader here
          rec[f] = v
        end
      end
      flush()
      fh:close()
      expect(#order > 190).toBeTrue()
      local have = ataxia_diagnoseTexts()
      local n = 0
      for _ in pairs(have) do n = n + 1 end
      expect(n).toBe(#order)
      for _, d in ipairs(order) do
        local h = have[d]
        local names = type(h) == "table" and h or { h }
        expect(table.concat(names, ",")).toBe(table.concat(want[d], ","))
      end
    end)

    -- 2026-12-21_094634_Runewarden.log, rows 74566, 82069 and 91536 (OURS): the game's other word for prone.
    it("a prone that we missed is no clean answer: `sprawled on the ground.` too", function()
      ataxia.afflictions = {}
      local n, hidden = ataxia_diagnoseAnswer({ "sprawled on the ground." })
      expect(n).toBe(1); expect(hidden[1]).toBe("prone")
      ataxia.afflictions = { prone = true }
      expect((ataxia_diagnoseAnswer({ "sprawled on the ground." }))).toBe(0)
      ataxia.afflictions = {}
      expect((ataxia_diagnoseAnswer({ "bleeding for 10 health.", "weakened by the residual power of the Eye of Proteus (6)." }))).toBe(0)
    end)
  end)

  describe("1. a gmcp Remove of a hidden affliction lowers the count (004 lostAff -> 022)", function()
    it("selarnia removed, never held (the 16:16:23 case): 3 -> 2; the last one -> nil", function()
      ataxia.afflictions = { unknown = 3 }
      remove("selarnia")
      expect(ataxia.afflictions.unknown).toBe(2)
      ataxia.afflictions.unknown = 1
      remove("weariness")
      expect(ataxia.afflictions.unknown).toBeNil()
    end)

    it("floor 0: a Remove with no count leaves no count", function()
      ataxia.afflictions = {}
      remove("voyria")
      expect(ataxia.afflictions.unknown).toBeNil()
    end)

    it("a Remove of an affliction we held lowers nothing", function()
      ataxia.afflictions = { unknown = 3, asthma = true }
      remove("asthma")
      expect(ataxia.afflictions.asthma).toBeNil()
      expect(ataxia.afflictions.unknown).toBe(3)
    end)

    it("blindness, deafness, insomnia and a stack level lower nothing", function()
      ataxia.afflictions = { unknown = 3 }
      remove("blindness"); remove("deafness"); remove("insomnia"); remove("burning (1)")
      expect(ataxia.afflictions.unknown).toBe(3)
    end)

    it("our own `curing predict recklessness` (sent through the real send event) excuses its Remove, once", function()
      ataxia.afflictions = { unknown = 3 }
      raiseEvent("sysDataSendRequest", "curing predict recklessness")
      remove("recklessness")
      expect(ataxia.afflictions.unknown).toBe(3)
      remove("recklessness") -- a second Remove is no longer ours
      expect(ataxia.afflictions.unknown).toBe(2)
    end)

    it("a prediction older than ataxia_PREDICT_MAX s excuses nothing", function()
      ataxia.afflictions = { unknown = 2 }
      ataxia_hiddenSent("curing predict clumsiness")
      clock = clock + ataxia_PREDICT_MAX + 1
      remove("clumsiness")
      expect(ataxia.afflictions.unknown).toBe(1)
    end)
  end)

  -- Review 2026-12-16, MEDIUM 1: the hobble and coward lines take one off and predict it; the predict excused its
  -- Remove for 30 s only, so a cure 40 s later took a second one off while a real hidden affliction remained.
  local HOBBLE = "src_new/triggers/levi_ataxia/for_levi/leviticus/unknown_checks/001_Hobbling.lua"
  local COWARD = "src_new/triggers/levi_ataxia/for_levi/leviticus/unknown_checks/003_Disloyalty.lua"
  describe("1b. a name its own line took off the count is not taken off again by its Remove", function()
    it("hobble (the real trigger): 3 -> 2 and a predict; a second hobble line: still 2; its Remove 40 s later: still 2", function()
      ataxia.afflictions = { unknown = 3 }
      ataxiaTemp = {}
      mock.sent_commands = {}
      line = "You slowly hobble north."
      dofile(HOBBLE)
      expect(ataxia.afflictions.unknown).toBe(2)
      expect(mock.sent_commands[1]).toBe("curing predict brokenleftleg")
      dofile(HOBBLE)
      expect(ataxia.afflictions.unknown).toBe(2)
      clock = clock + 40
      remove("brokenleftleg")
      expect(ataxia.afflictions.unknown).toBe(2)
      remove("weariness") -- another hidden one cured: that one lowers it
      expect(ataxia.afflictions.unknown).toBe(1)
    end)

    it("coward (the real trigger), then an answer that names disloyalty after the predict lapsed: counted, and its Remove lowers it once", function()
      ataxia.afflictions = { unknown = 2 }
      ataxiaTemp = {}
      dofile(COWARD)
      expect(ataxia.afflictions.unknown).toBe(1)
      clock = clock + 40
      answer({ "You are:", "inspires disloyalty in those nearby.", "Equilibrium used: 0.85s." })
      expect(ataxia.afflictions.unknown).toBe(1)
      remove("disloyalty")
      expect(ataxia.afflictions.unknown).toBeNil()
    end)

    it("an answer that names a predicted affliction excuses its Remove past ataxia_PREDICT_MAX", function()
      ataxia.afflictions = { unknown = 4 }
      ataxiaTemp = {}
      ataxia_hiddenSent("curing predict weariness")
      answer({ "You are:", "wearied in body.", "suffering from voyria.", "Equilibrium used: 0.85s." })
      expect(ataxia.afflictions.unknown).toBe(1)
      clock = clock + 40
      remove("weariness")
      expect(ataxia.afflictions.unknown).toBe(1)
    end)
  end)

  describe("2. the DIAGNOSE answer sets the count to what the game named and we do not hold", function()
    it("24 counted, the real answer of 16:46:35, nothing held: 4 (weariness, selarnia, disloyalty, voyria)", function()
      ataxia.afflictions = { unknown = 24 }
      ataxiaTemp = {}
      rows = {}
      answer(ANSWER)
      expect(ataxia.afflictions.unknown).toBe(4)
      expect(ataxiaTemp.diagAnswerLines).toBeNil()
      expect(lastRow("diagnose answer: the game named 4 afflictions, 4 not in our table") ~= nil).toBeTrue()
      expect(lastRow("hidden count 24 -> 4") ~= nil).toBeTrue()
    end)

    it("the full gmcp list came first (gmcp precedes text): every name is held, the count is gone", function()
      ataxia.afflictions = { unknown = 24 }
      gmcp.Char.Afflictions.List = { { name = "weariness" }, { name = "selarnia" }, { name = "disloyalty" },
        { name = "voyria" }, { name = "blindness" }, { name = "deafness" } }
      afflictionList()
      ataxia.afflictions.unknown = 24 -- a count the list did not see (it resets it too)
      answer(ANSWER)
      expect(ataxia.afflictions.unknown).toBeNil()
    end)

    it("the Removes of the names only the text gave then lower it to nil", function()
      ataxia.afflictions = { unknown = 9 }
      ataxiaTemp = {}
      answer(ANSWER)
      for _, n in ipairs({ "weariness", "selarnia", "disloyalty", "voyria" }) do remove(n) end
      expect(ataxia.afflictions.unknown).toBeNil()
    end)

    it("a predicted name in the answer is not hidden", function()
      ataxia.afflictions = { unknown = 5 }
      ataxiaTemp = {}
      ataxia_hiddenSent("curing predict weariness")
      answer(ANSWER)
      expect(ataxia.afflictions.unknown).toBe(3)
    end)

    it("an answer that ends at the prompt (no `Equilibrium used`) still sets it", function()
      ataxia.afflictions = { unknown = 7 }
      ataxiaTemp = {}
      answer({ "You are:", "suffering from voyria." })
      expect(ataxia.afflictions.unknown).toBe(7) -- not yet: the answer is open
      promptNow = true
      answer({ "H:5000 M:4000 ex-" })
      promptNow = false
      expect(ataxia.afflictions.unknown).toBe(1)
    end)

    it("an answer with nothing hidden: 0, and the basher's wait ends", function()
      ataxia.afflictions = { unknown = 6 }
      ataxiaTemp = { diagWaitUntil = clock + 3, diagQueue = "free" }
      local ended = false
      local realAnswered = ataxiaBasher_diagnoseAnswered
      ataxiaBasher_diagnoseAnswered = function() ended = true end
      answer({ "You are:", "blind.", "deaf.", "Equilibrium used: 0.85s." })
      ataxiaBasher_diagnoseAnswered = realAnswered
      expect(ataxia.afflictions.unknown).toBeNil()
      expect(ended).toBeTrue()
    end)

    it("a text with a number in it (\"suffering from 2 cracked ribs.\") is matched by its template", function()
      ataxia.afflictions = { unknown = 5 }
      ataxiaTemp = {}
      answer({ "You are:", "suffering from 2 cracked ribs.", "Equilibrium used: 0.85s." })
      expect(ataxia.afflictions.unknown).toBe(1)
      expect(lastRow("(crackedribs)") ~= nil).toBeTrue()
      ataxia.afflictions = { unknown = 5, crackedribs = 2 }
      answer({ "You are:", "suffering from 2 cracked ribs.", "Equilibrium used: 0.85s." })
      expect(ataxia.afflictions.unknown).toBeNil()
    end)

    it("the trigger's pattern is the exact line `You are:` (type 3)", function()
      local fh = assert(io.open(TRIG, "r"))
      local src = fh:read("*a")
      fh:close()
      expect(src:find("- pattern: 'You are:'\n  type: 3\n", 1, true) ~= nil).toBeTrue()
    end)
  end)

  describe("3. the prompt shows the count as N? in OPEN gold", function()
    it("24 hidden: `<gold>24?`, the `?` after the value, not 24 marks", function()
      affs_to_colour = {}
      populate_aff_colours = function() affs_to_colour = {} end
      ataxia_promptLocks = function() return "" end
      getDamnationPromptWarning = nil
      dofile(SCR .. "005_Prompt_Affs.lua")
      ataxia.afflictions = { unknown = 24 }
      local s = ataxia_promptAffs()
      expect(s:find("<gold>24?", 1, true) ~= nil).toBeTrue()
      expect(s:find("??", 1, true)).toBeNil()
      ataxia.afflictions = {}
      expect(ataxia_promptAffs()).toBe("")
    end)
  end)

  -- ─── 4. the swarm's holds ────────────────────────────────────────────────────────
  local sent = {}
  send = function(c) sent[#sent + 1] = tostring(c) end
  tempTimer = function() return 1 end
  killTimer = function() end
  local cfg = { swarm = { enabled = true, threshold = 3, returnAt = 85, recoverAt = 95 } }
  ataxia.mnemosyne = {
    map = { current = 200, rooms = {} }, run = { ripple = 1 },
    _cfg = function() return cfg end,
    _scheduleTick = function() end,
    _exploreEcho = function() end, echo = function() end,
    roomLava = function() return false end,
  }
  ataxiaBasher = { enabled = true, inMnemosyne = true }
  for _, f in ipairs({ SCR .. "basher/001_Bashing_Functions.lua", SCR .. "mnemosyne/009_Swarm_Tactics.lua" }) do
    local okF, errF = pcall(dofile, f)
    if not okF then error("Failed to load " .. f .. ": " .. tostring(errF), 0) end
  end
  local S = ataxia.mnemosyne.swarm
  local function fresh(affs, hp)
    clock = clock + 1000
    sent, rows = {}, {}
    ataxia.afflictions = affs
    ataxia.vitals = { hpp = hp or 90, hp = 4500, maxhp = 5000, mp = 4000, maxmp = 4000, bleed = 0, bal = true, eq = true }
    ataxiaTemp = {}
    S._diagAt = nil
    ataxiaBasher.inMnemosyne = true
    ataxia_escapeOwnsEq = function() return false end
  end
  local function diags()
    local n = 0
    for _, c in ipairs(sent) do if c == "diagnose" then n = n + 1 end end
    return n
  end

  describe("4. the hidden count alone holds a swarm decision: one checked DIAGNOSE", function()
    it("going back in at 90% with only unknown(3): refused now, one DIAGNOSE with its row; the answer lets us in", function()
      fresh({ unknown = 3 })
      expect(S._mayReturn()).toBeFalse()
      expect(diags()).toBe(1)
      expect(lastRow("diagnose sent diagnose: only 3 hidden afflictions hold going back in or moving on: the answer decides it") ~= nil).toBeTrue()
      answer({ "You are:", "blind.", "Equilibrium used: 0.85s." })
      expect(S._mayReturn()).toBeTrue()
      expect(ataxiaTemp.swarmHiddenDiagAt).toBe(clock) -- session state, not the saved swarm table
      expect(rawget(S, "_hiddenDiagAt")).toBeNil()
    end)

    it("played by hand (no explorer, the basher off or outside the tower): no DIAGNOSE, and why", function()
      fresh({ unknown = 3 })
      ataxiaBasher.inMnemosyne = false
      expect(S._mayReturn()).toBeFalse()
      local okA, why = S._askHidden("going back in", 85)
      expect(okA).toBeFalse()
      expect(why).toBe("played by hand: neither the explorer nor the basher runs in the tower")
      expect(diags()).toBe(0)
    end)

    it("one per 10 s: refusals 4 and 6 s later send nothing and say why once", function()
      fresh({ unknown = 3 })
      S._mayReturn()
      clock = clock + 4
      S._mayReturn()
      clock = clock + 2
      S._mayReturn()
      expect(diags()).toBe(1)
      local n = 0
      for _, r in ipairs(rows) do if r:find("a DIAGNOSE went out", 1, true) then n = n + 1 end end
      expect(n).toBe(1)
      expect(lastRow("a DIAGNOSE went out 4.0 s ago (one per 10 s)") ~= nil).toBeTrue()
      clock = clock + 5
      S._mayReturn()
      expect(diags()).toBe(2)
    end)

    it("a real affliction holds too, or our health is under the bar: no DIAGNOSE (the answer cannot change it)", function()
      fresh({ unknown = 3, asthma = true })
      S._mayReturn()
      fresh({ unknown = 3 }, 60)
      S._mayReturn()
      expect(diags()).toBe(0)
    end)

    it("no balance, no equilibrium, paralysed, an escape that owns the queue: held, each with its reason", function()
      fresh({ unknown = 2 }); ataxia.vitals.bal = false; S._mayReturn()
      expect(lastRow("but no balance (DIAGNOSE needs it)") ~= nil).toBeTrue()
      fresh({ unknown = 2 }); ataxia.vitals.eq = false; S._mayReturn()
      expect(lastRow("but no equilibrium (DIAGNOSE needs it)") ~= nil).toBeTrue()
      fresh({ unknown = 2, paralysis = true }); S._mayReturn()
      expect(diags()).toBe(0) -- paralysis is a real affliction: it holds by itself
      fresh({ unknown = 2 })
      ataxia_escapeOwnsEq = function() return true, "a leap waits", "leap" end
      S._mayReturn()
      expect(diags()).toBe(0)
      expect(lastRow("but the escape owns the equilibrium: a leap waits") ~= nil).toBeTrue()
    end)

    it("the U-turn rule: fit is the same answer, and a DIAGNOSE goes when only the hidden count refuses", function()
      fresh({ unknown = 2 })
      expect(S._fitOrAsk("a retreat back into the room we fled")).toBeFalse()
      expect(diags()).toBe(1)
      fresh({})
      expect(S._fitOrAsk("a retreat back into the room we fled")).toBeTrue()
      expect(diags()).toBe(0)
    end)

    it("the recovery watch: hidden only, the checked ask instead of the plain one (no send without balance)", function()
      fresh({ unknown = 4 }, 96)
      S.recoverStarted, S._rp, S.recoverTarget = clock, nil, 95
      ataxia.vitals.bal = false
      S._recoverWatch(cfg.swarm)
      expect(diags()).toBe(0)
      expect(lastRow("only 4 hidden afflictions hold the end of the recovery, but no balance") ~= nil).toBeTrue()
      ataxia.vitals.bal = true
      clock = clock + 2
      S._recoverWatch(cfg.swarm)
      expect(diags()).toBe(1)
      S.recoverStarted, S._rp, S.recoverTarget = nil, nil, nil
    end)

    -- 2026-12-23 17:13:35 and 17:17:08: 100% health, and the recovery's own hold kept its DIAGNOSE back for 36 and 53 s.
    local function recovering(set)
      fresh({ unknown = 6 }, 100)
      S.state, S.recoverGround, S.recoverStarted, S._rp, S.recoverTarget = "recovering", true, clock, nil, 95
      S.flying, S.flightConfirmed, S._moveWatch = nil, nil, nil
      ataxiaTemp.swarmHold = true
      if set then set() end
      S._recoverWatch(cfg.swarm)
      local n = diags()
      S.state, S.recoverGround, S.recoverStarted, S._rp, S.recoverTarget = "idle", nil, nil, nil, nil
      S.flying, S.flightConfirmed, S._moveWatch = nil, nil, nil
      return n
    end

    it("the recovery's own hold on attacks does not hold its DIAGNOSE", function()
      expect(recovering()).toBe(1)
      expect(lastRow("diagnose sent diagnose: only 6 hidden afflictions hold the end of the recovery: the answer decides it") ~= nil).toBeTrue()
      expect(recovering(function() S.recoverGround, S.flying, S.flightConfirmed = nil, true, true end)).toBe(1) -- a hover that is up
      local real = S._gmcpFlying
      S._gmcpFlying = function() return true end -- up by GMCP alone, with no flight line
      local n = recovering(function() S.recoverGround, S.flying = nil, true end)
      S._gmcpFlying = real
      expect(n).toBe(1)
    end)

    it("a real chain, a move of ours in the queue, a fly not up yet, a queued shield: still held", function()
      expect(recovering(function() S.state = "pulling" end)).toBe(0)
      expect(lastRow("but a pull chain is queued") ~= nil).toBeTrue()
      expect(recovering(function() S._moveWatch = { dir = "s", room = 200 } end)).toBe(0)
      expect(lastRow("but a pull chain is queued") ~= nil).toBeTrue()
      expect(recovering(function() S.recoverGround, S.flying = nil, true end)).toBe(0)
      expect(lastRow("but a pull chain is queued") ~= nil).toBeTrue()
      expect(recovering(function() ataxiaTemp.shieldQueuedAt = clock end)).toBe(0)
      expect(lastRow("but a shield is queued") ~= nil).toBeTrue()
      expect(recovering(function() ataxiaTemp.phialHold = true end)).toBe(0)
      expect(lastRow("but the phial tree and shield are queued") ~= nil).toBeTrue()
    end)
  end)
end)

restore()
if not ok then error(err, 0) end
