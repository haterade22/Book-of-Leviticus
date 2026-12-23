-- Pariah group contract. Break-back notes name the regression each case prevents.
-- The sr tests load the real alias, including its route and refusal messages.
local before = {}
for k, v in pairs(_G) do before[k] = v end
local tableContains = table.contains
local fileOk, fileErr = pcall(function()
local LEVI = "src_new/scripts/levi_ataxia/levi/"
local GROUP = LEVI .. "levi_scripts/pariah/002_Pariah_Group.lua"
local LOGIC = LEVI .. "levi_scripts/pariah/001_Pariah_Logic.lua"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local classOf = "monk"
local ALIAS = "src_new/aliases/levi_ataxia/for_levi/levi_062424/154_Group_(All_Classes).lua"
local function read(path)
  local f = assert(io.open(path, "r"), path)
  local source = f:read("*a")
  f:close()
  return source
end
local function sr()
  local source = assert(read(ALIAS):match("%]%]%-%-\r?\n(.*)$"), "missing Mudlet header")
  assert(loadstring(source, "=" .. ALIAS))()
end
local sent, echoed, affs, calls, frame, skips, holds
local armsOut = false
local function reset()
  sent, echoed, affs, calls, skips, holds = {}, {}, {}, {}, {}, {}
  frame = {}
  target = "Bob"
  gmcp = { Char = { Status = { class = "Pariah" }, Vitals = { bal = "1", eq = "1" } } }
  ataxia = { settings = { separator = ";" }, playersHere = { "Bob", "Ada" }, afflictions = {}, vitals = {} }
  ataxiaTemp, tAffs = {}, {}
  pariah = nil
  tdeliverance, reboundHold, ataxia_proneShieldHolding, ataxia_proneShieldHeldSay = nil, nil, nil, nil
  ataxia_pvpPress, ataxia_pvpEnd, ataxia_pvpRoute, ataxia_pvpRefuse = nil, nil, nil, nil
  armsOut = false
  send = function(s) sent[#sent + 1] = s end
  leviEcho = function(_, s) echoed[#echoed + 1] = s end
  ataxiaEcho = function(s) echoed[#echoed + 1] = s end
  haveAffV3 = function(a) return affs[a] == true end
  ataxia_selfArmsOut = function() return armsOut end
  combatQueue = function() calls[#calls + 1] = "combatQueue"; return "" end
  table.contains = function(t, value)
    for _, v in ipairs(t) do if v == value then return true end end
    return false
  end
  ataxiaWhy = {
    on = function() return true end, live = function() return true end, open = function() end,
    state = function() return { stack = { "pvp" }, frames = { pvp = frame } } end,
    pick = function(name, fmt, ...) frame.pick, frame.pickWhy = name, string.format(fmt, ...) end,
    skip = function(name, fmt, ...) skips[name] = string.format(fmt, ...) end,
    hold = function(fmt, ...) holds[#holds + 1] = string.format(fmt, ...) end,
  }
  dofile(LEVI .. "ataxia/017_Affliction_Management.lua")
  dofile(LEVI .. "ataxia/ataxia/001_Miscellaneous_Aff_Tracking_Methods.lua")
  dofile(LEVI .. "ataxia/ataxia/007_Pariah_things.lua")
  dofile(LOGIC)
  dofile(GROUP)
  classOf = "monk"
  ataxiaNDB_getClass = function() return classOf end
  -- can(x)/003 ACTIVE_CURE_BLOCKERS, the rows these cases use.
  ataxia_activeCureBlockers = function()
    return { Monk = { "weariness" }, Depthswalker = { "recklessness" }, Magi = { "haemophilia" }, Jester = { "paralysis" } }
  end
  applyAffV3 = function(a) affs[a] = true end
  isTargeted = function(name) return name == target end
  affTimers = {}
  tempTimer, killTimer = function() return 1 end, function() end
  pariah.state.bladePrepared = true
end
-- A trigger's body, run on a game line, as Mudlet runs it.
local function fire(rel, m, text)
  local src = read(TRIG .. rel)
  matches, line = m, text
  assert(loadstring((src:gsub("^%-%-%[%[mudlet.-%]%]%-%-", ""))))()
end
local LOCKED = { "asthma", "slickness", "anorexia", "impatience", "paralysis" }
local function aff(...) for _, a in ipairs({...}) do affs[a] = true end end
local function ready() aff("pyramides", "flushings", "rebbies") end
local function run() pariah_groupDispatch() end
local function last() return sent[#sent] end
local Q1, QN = "queue addclearfull free ", "queue add free "

describe("pariah group: rungs (phase 3: the truelock first)", function()
  -- Break-back: shield handling must beat every lock and kill branch and needs no epitaph.
  it("shield wins over a ready virulence pair when the blade is prepared", function()
    reset(); ready(); aff("shield")
    run()
    expect(last()).toBe(QN .. "trace fissure Bob")
    expect(frame.pick).toBe("fissure")
    expect(#sent).toBe(3)
  end)
  -- Break-back: a stale bladePrepared=false (a reload resets it while the knife
  -- can hold blood) must not gate the shield rung: trace, and let the game's
  -- refusal (trigger 767) let blood. Gating on the flag looped on crux let.
  it("shield with bladePrepared false still traces fissure, and never stamps the flag", function()
    reset(); ready(); aff("shield"); pariah.state.bladePrepared = false
    combatQueue = function() return "parry head;" end
    run()
    expect(sent[1]).toBe("parry head")
    expect(last()).toBe(QN .. "trace fissure Bob")
    expect(frame.pick).toBe("fissure")
    for _, x in ipairs(sent) do expect(x:find("crux let", 1, true)).toBeNil() end
    expect(pariah.state.bladePrepared).toBeFalse()
  end)
  -- A pair for a missing lock piece: VIRULENCE alone, with no exposure (it rides none: classleads 456's text).
  it("pyramides + rebbies with no slickness: virulence alone", function()
    reset(); ready()
    run()
    expect(last()).toBe(Q1 .. "virulence Bob")
    expect(#sent).toBe(1)
    expect(frame.pick).toBe("virulence")
  end)
  it("virulence on its delay: the trace the lock lacks, no virulence", function()
    reset(); ready(); pariah.state.virulenceTimer = 99
    run()
    expect(last()).toBe(QN .. "trace jackal Bob")
    expect(frame.pick).toBe("lock")
    for _, x in ipairs(sent) do expect(x:find("virulence", 1, true)).toBeNil() end
  end)
  -- The lock's traces in order: JACKAL (asthma), the class blocker (Monk: weariness, NEST), SKEIN, SERPENT.
  it("traces the missing lock pieces in order, the class blocker second", function()
    reset(); run(); expect(last()).toBe(QN .. "trace jackal Bob")
    reset(); aff("asthma"); run(); expect(last()).toBe(QN .. "trace nest Bob")
    reset(); aff("asthma", "weariness"); run(); expect(last()).toBe(QN .. "trace skein Bob")
    reset(); aff("asthma", "weariness", "sandfever"); run(); expect(last()).toBe(QN .. "trace serpent Bob")
  end)
  it("on an exposure, stings toward the missing VIRULENCE pair before the trace", function()
    reset(); local S = pariah.session(); S.exposed, S.exposedAt = true, getEpoch()
    run()
    expect(sent[#sent - 1]).toBe(QN .. "swarm sting pyramides Bob")
    expect(last()).toBe(QN .. "trace jackal Bob")
  end)
  -- Groupmates' hits reach V3 through the party calls (426_Party_Afflictions.lua) and the third-person lines.
  it("reads a groupmate's asthma from a party call, and traces the next piece", function()
    reset()
    -- 017 registers its "tar afflicted" handler by name ("tarGained"), which mock_mudlet cannot call: not under test.
    raiseEvent, checkTargetLocks = function() end, function() end
    fire("426_Party_Afflictions.lua", { 'x', "Ada", "Bob", "asthma" }, '(Party): Ada says, "Bob hit with asthma."')
    expect(affs.asthma).toBeTrue()
    run()
    expect(last()).toBe(QN .. "trace nest Bob")
  end)
  -- Break-back (2026-12-17): with the blocker left out of pariah.groupLock, a Monk with the five pieces and no
  -- weariness counted as locked and got the finisher.
  it("the class blocker is part of the lock: a Monk without weariness gets NEST, not the finisher", function()
    reset(); aff(unpack(LOCKED)); run()
    expect(frame.pick).toBe("lock")
    expect(last()).toBe(QN .. "trace nest Bob")
    reset(); aff(unpack(LOCKED)); aff("weariness"); run()
    expect(frame.pick).toBe("finish")
  end)
  -- Break-back (2026-12-17): with the latency rung moved below the lock pieces this traced jackal.
  it("LATENCY ready: the voyria finisher before the lock's next piece", function()
    reset(); aff("pyramides", "flushings", "mycalium")
    local S = pariah.session()
    S.burrowed, S.last, S.lastAt, S.links = true, "bear", getEpoch() - 1, 3
    run()
    expect(frame.pick).toBe("latency")
    expect(sent[#sent - 1]).toBe(QN .. "swarm latency pyramides")
    expect(last()).toBe(QN .. "trace scorpion Bob")
  end)
  it("voyria up: ACCELERATE, and the lock's trace", function()
    reset(); aff("voyria"); run()
    expect(frame.pick).toBe("accelerate")
    expect(sent[#sent - 1]).toBe(QN .. "blood accelerate Bob")
    expect(last()).toBe(QN .. "trace jackal Bob")
  end)
  it("SCOURGE's four conditions: SCOURGE", function()
    reset(); aff("scytherus", "haemophilia", "pyramides"); tAffs.bleed = 210; run()
    expect(frame.pick).toBe("scourge")
    expect(last()).toBe(QN .. "swarm scourge pyramides Bob")
  end)
  -- Break-back (2026-12-17): without the canGive test a Depthswalker with every piece we can give traced on.
  it("the lock lacks only a blocker we cannot give (Depthswalker recklessness): damage, WRACK", function()
    reset(); classOf = "depthswalker"; aff(unpack(LOCKED)); run()
    expect(frame.pick).toBe("wrack")
    expect(last()).toBe(QN .. "blood wrack Bob")
    expect(frame.pickWhy:find("recklessness", 1, true) ~= nil).toBeTrue()
  end)
  -- The review of phase 3 (2026-12-17), MEDIUM 2: AB 2872 needs an epitaph of four for SCORPION. Break-back
  -- (2026-12-17): with the old `S.last == "scorpion" and ... or "scorpion"` this traced scorpion on a dead chain.
  it("LATENCY running on a dead chain: SERPENT, never a first-link SCORPION", function()
    reset(); local S = pariah.session(); S.latencyUntil = getEpoch() + 10
    run()
    expect(frame.pick).toBe("latency")
    expect(last()).toBe(QN .. "trace serpent Bob")
  end)
  -- The review of phase 3, LOW 4. Break-back (2026-12-17): without the de-duplication in pariah.groupLock a Jester's
  -- missing list held paralysis twice.
  it("a blocker that is also a lock piece (Jester: paralysis) is missing once, second", function()
    reset(); classOf = "jester"; aff("asthma")
    local _, missing = pariah.groupLock()
    local n = 0
    for _, a in ipairs(missing) do if a == "paralysis" then n = n + 1 end end
    expect(n).toBe(1)
    expect(missing[1]).toBe("paralysis")
  end)
  -- The maintainer's rule of 2026-12-17 ("Yes for all classes"): a piece fixed by an earlier rule may move when the
  -- model is confident. Break-back (2026-12-18): without the sort in pariah.groupLock the fixed order (asthma first,
  -- then the blocker) stayed and the round traced JACKAL.
  it("a confident learned order moves the lock pieces: the one he cures LAST first, and the row says so", function()
    reset()
    local _, fixed = pariah.groupLock()
    expect(table.concat(fixed, ",")).toBe("asthma,weariness,slickness,anorexia,impatience,paralysis")
    ataxiaTemp.opponentOrder = { Bob = { asthma = 2, anorexia = 5, slickness = 10, weariness = 20, impatience = 30,
                                         paralysis = 40 } }
    local _, moved = pariah.groupLock()
    expect(table.concat(moved, ",")).toBe("paralysis,impatience,weariness,slickness,anorexia,asthma")
    run()
    expect(frame.pick).toBe("lock")
    expect(frame.pickWhy:find("pieces by his learned order", 1, true) ~= nil).toBeTrue()
    expect(last()).toBe(QN .. "trace serpent Bob")
  end)
  it("with no learned order (the model not confident) the fixed order stands", function()
    reset()
    run()
    expect(frame.pickWhy:find("pieces by his", 1, true) == nil).toBeTrue()
    expect(last()).toBe(QN .. "trace jackal Bob")
  end)
  -- The review of phase 3, MEDIUM 1: `finish` sends the solo ladder's moment, so the solo bookkeeping must follow it.
  -- Break-back (2026-12-17): without pariah.afterSend in pariah_groupDispatch, two presses sent two ENSORCELLs and four
  -- presses four ETERNITYs.
  it("finish: one crux ensorcell over two sr presses", function()
    reset(); aff(unpack(LOCKED)); aff("weariness"); pariah.state.bladePrepared = false
    run(); run()
    local n = 0
    for _, x in ipairs(sent) do if x:find("crux ensorcell", 1, true) then n = n + 1 end end
    expect(n).toBe(1)
  end)
  it("finish: the ETERNITY cap (2 sends a room in 60 s) holds in sr", function()
    reset(); aff(unpack(LOCKED)); aff("weariness")
    gmcp.Room = { Info = { num = 100 } }
    local clock = 5000
    getEpoch = function() return clock end
    local n = 0
    for _, step in ipairs({ 0, 5, 16, 27 }) do
      clock = 5000 + step
      sent = {}; run()
      for _, x in ipairs(sent) do if x:find("accursed eternity", 1, true) then n = n + 1 end end
    end
    expect(n).toBe(2)
  end)
  -- Break-back: both broken arms must not cause knife commands or arm attacks.
  it("both arms out: only ready virulence, with no wield entries", function()
    reset(); ready(); armsOut = true; run()
    expect(#sent).toBe(1)
    expect(sent[1]).toBe(Q1 .. "virulence Bob")
  end)
end)

describe("pariah group: holds and guard order", function()
  local cases = {
    { "class", function() gmcp.Char.Status.class = "Magi" end, "not Pariah" },
    { "missing GMCP", function() gmcp = nil end, "not Pariah" },
    { "target", function() target = "" end, "no target" },
    { "nil target", function() target = nil end, "no target" },
    { "aeon", function() ataxia.afflictions.aeon = true end, "aeon" },
    { "balance", function() gmcp.Char.Vitals.bal = "0" end, "balance" },
    { "equilibrium", function() gmcp.Char.Vitals.eq = "0" end, "equilibrium" },
    { "absent", function() ataxia.playersHere = { "Ada" } end, "not in ataxia.playersHere" },
    { "rebound", function() reboundHold = { gate = function(cb)
        expect(cb).toBe(pariah_groupDispatch); return true end } end, "rebound hold" },
    { "prone shield", function() ataxia_proneShieldHolding = function() return true end end, "prone-shield hold" },
  }
  for _, row in ipairs(cases) do
    -- Break-back for EACH guard: a held key must not reach combatQueue or overwrite a safe queue.
    it("guard " .. row[1] .. " holds before combatQueue with a reason", function()
      reset(); row[2](); run()
      expect(#sent).toBe(0); expect(#calls).toBe(0); expect(#holds).toBe(1)
      expect(holds[1]:find(row[3], 1, true) ~= nil).toBeTrue()
      local quiet = row[1] == "balance" or row[1] == "equilibrium" or row[1] == "rebound"
      expect(#echoed > 0).toBe(not quiet)
    end)
  end
  -- Break-back: repeated recovery/rebound presses must log without main-window spam.
  it("balance, equilibrium and rebound holds stay quiet with the recorder on or off", function()
    local setups = {
      function() gmcp.Char.Vitals.bal = "0" end,
      function() gmcp.Char.Vitals.eq = "0" end,
      function() reboundHold = { gate = function() return true end } end,
    }
    for _, setup in ipairs(setups) do
      reset(); setup(); run(); run()
      expect(#holds).toBe(2); expect(#echoed).toBe(0)
      ataxiaWhy = nil; run(); run()
      expect(#echoed).toBe(0); expect(#sent).toBe(0); expect(#calls).toBe(0)
    end
  end)
  -- Break-back: later guards must never hide the first cause or run side effects early.
  it("ordered guards report the earliest failing guard", function()
    for i = 1, #cases do
      reset()
      -- Missing GMCP prevents mutating later GMCP cases; test the normal ordered ladder.
      if i ~= 2 and i ~= 4 then
        for j = i, #cases do if j ~= 2 and j ~= 4 then cases[j][2]() end end
        run()
        expect(holds[1]:find(cases[i][3], 1, true) ~= nil).toBeTrue()
      end
    end
  end)
  local late = {
    { "Deliverance", function() combatQueue = function() tdeliverance = true; return "stand;" end end, "Deliverance" },
    { "target change", function() combatQueue = function() target = "Ada"; return "stand;" end end, "target changed" },
    { "paralysis", function() ataxia.afflictions.paralysis = true end, "paralysed" },
    { "arms and shield", function() armsOut = true; ready(); aff("shield") end, "shield breaker needs an arm" },
    { "arms and few plagues", function() armsOut = true end, "both arms" },
    { "arms and timer", function() armsOut = true; ready(); pariah.state.virulenceTimer = 99 end, "both arms" },
  }
  for _, row in ipairs(late) do
    -- Break-back: only Deliverance and target changes discard the defensive prefix.
    it(row[1] .. " holds after combatQueue with a reason", function()
      reset()
      combatQueue = function() return "parry head;" end
      local discard = row[1] == "Deliverance" or row[1] == "target change"
      ataxiaWhy.hold = function(_, reason)
        expect(#sent).toBe(discard and 0 or 1)
        if not discard then expect(sent[1]).toBe("parry head") end
        holds[#holds + 1] = reason
      end
      row[2](); run()
      expect(#sent).toBe(discard and 0 or 1); expect(#holds).toBe(1)
      if not discard then expect(sent[1]).toBe("parry head") end
      expect(holds[1]:find(row[3], 1, true) ~= nil).toBeTrue()
      expect(#echoed > 0).toBeTrue()
    end)
  end
  -- Break-back: every helper guard must preserve pre; canVirulence needs checkAffList.
  local missing = { "state", "canVirulence", "session", "haveAff", "checkAffList" }
  for _, name in ipairs(missing) do
    it("missing " .. name .. " sends the prefix before holding", function()
      reset(); ataxia.settings.separator = "::"
      combatQueue = function() return "parry head::" end
      if name == "haveAff" or name == "checkAffList" then _G[name] = nil else pariah[name] = nil end
      ataxiaWhy.hold = function(_, reason)
        expect(#sent).toBe(1); expect(sent[1]).toBe("parry head")
        holds[#holds + 1] = reason
      end
      run()
      expect(#sent).toBe(1)
      expect(holds[1]:find("not loaded", 1, true) ~= nil).toBeTrue()
      expect(#echoed > 0).toBeTrue()
    end)
  end
end)

describe("pariah group: queue and decision log", function()
  -- Break-back: Mudlet separators cannot split a queued attack into immediate commands.
  it("one free queue, separate sends, combatQueue prefix outside it", function()
    reset()
    combatQueue = function() return "g body;g gold;stand;" end
    run()
    expect(sent[1]).toBe("g body;g gold;stand")
    expect(sent[2]).toBe(Q1 .. "wield left knife")
    expect(sent[3]).toBe(QN .. "unwield right")
    for i = 2, #sent do
      expect(sent[i]:find(";", 1, true)).toBeNil()
      expect(sent[i]:find("::", 1, true)).toBeNil()
      expect(sent[i]:sub(1, i == 2 and #Q1 or #QN)).toBe(i == 2 and Q1 or QN)
    end
    expect(#sent).toBe(4)
  end)
  -- Break-back: a custom separator must not leak onto the end of the raw prefix.
  it("strips the configured separator from the combatQueue prefix", function()
    reset(); ataxia.settings.separator = "::"
    combatQueue = function() return "stand::" end
    run(); expect(sent[1]).toBe("stand")
  end)
  -- Break-back: command submission cannot pretend that a game action landed.
  it("sends do not stamp plagues, blade state, timers or saved session state", function()
    reset(); ready(); pariah.state.bladePrepared = false; local saved = ataxia
    run(); run()
    expect(pariah.state.virulenceTimer).toBeNil()
    expect(pariah.state.bladePrepared).toBeFalse()
    expect(next(tAffs)).toBeNil()
    -- The keys a send may add: the echo-on-change memory (ataxia_echoOnChange, v4.7.702), display state only, and the
    -- solo round's session table, created clean (only the game's lines stamp it).
    for k in pairs(ataxiaTemp) do expect(k == "echoSeen" or k == "pariah").toBeTrue() end
    local S = ataxiaTemp.pariah
    if S then expect(S.links).toBe(0); expect(S.exposed).toBeFalse(); expect(S.burrowed).toBeFalse() end
    expect(ataxia).toBe(saved); expect(ataxia.pariahGroup).toBeNil()
  end)
  -- Break-back: combatQueue's pick must not hide the selected group rung.
  it("every rung logs a reason and retains combatQueue's choice as TAKEN", function()
    local setups = {
      { "fissure", function() aff("shield") end }, { "virulence", function() ready() end },
      { "lock", function() end }, { "accelerate", function() aff("voyria") end },
    }
    for _, row in ipairs(setups) do
      reset(); row[2]()
      combatQueue = function() ataxiaWhy.pick("parry", "left leg"); return "" end
      run()
      expect(frame.pick).toBe(row[1])
      expect(frame.pickWhy:find("sends", 1, true) ~= nil).toBeTrue()
      expect(skips.parry:find("TAKEN", 1, true) ~= nil).toBeTrue()
    end
  end)
  -- Break-back: enabling the recorder must never change commands.
  it("recorder off and non-pvp frames leave the same round", function()
    reset(); run(); local expected = table.concat(sent, "|")
    sent = {}; ataxiaWhy = nil; run()
    expect(table.concat(sent, "|")).toBe(expected)
    sent = {}; ataxiaWhy = { live = function() return true end,
      state = function() return { stack = { "bash" } } end }; run()
    expect(table.concat(sent, "|")).toBe(expected)
  end)
  -- Break-back: reloads must preserve the live solo state and outstanding cooldown.
  it("loading group does not reset the solo state", function()
    reset(); pariah.state.virulenceTimer = 99
    local state = pariah.state
    dofile(GROUP)
    expect(pariah.state).toBe(state); expect(pariah.state.virulenceTimer).toBe(99)
  end)
  -- Break-back: a live confirmation, not a keypress, owns the existing cooldown.
  it("the real virulence trigger starts the delay that the group round obeys", function()
    reset(); ready(); run()
    expect(pariah.state.virulenceTimer).toBeNil()
    local delay, callback
    tempTimer = function(seconds, code) delay, callback = seconds, code; return 99 end
    killTimer = function() end
    selectString, fg, deselect, resetFormat = function() end, function() end, function() end, function() end
    line = "You send an arcane pulse into Bob, seeking to make the latent become rampant."
    dofile("src_new/triggers/levi_ataxia/for_levi/leviticus/plague_swarm_related/009_Virulence_Used.lua")
    expect(delay).toBe(10) -- existing trigger 009:46, not a new game timing claim
    sent = {}; run(); expect(last()).toBe(QN .. "trace jackal Bob")
    assert(loadstring(callback))()
    sent = {}; run(); expect(last()).toBe(Q1 .. "virulence Bob")
  end)
  -- Break-back: missing helpers must produce a hold, not an indexing error.
  it("unloaded Pariah helpers hold with a reason", function()
    reset(); pariah.state = nil; run()
    expect(#sent).toBe(0)
    expect(holds[1]:find("not loaded", 1, true) ~= nil).toBeTrue()
  end)
end)

describe("pariah group: real sr integration", function()
  -- Break-back: this branch must route only Pariah and expose its route to the decision log.
  it("real alias routes Pariah and leaves an unsupported class alone", function()
    reset()
    local route, detail
    ataxia_pvpRoute = function(name, why) route, detail = name, why end
    sr(); expect(route).toBe("pariah_groupDispatch"); expect(#sent > 0).toBeTrue()
    expect(detail).toBe("truelock first, then voyria, then damage")
    gmcp.Char.Status.class, sent, route = "Unknown", {}, nil
    sr(); expect(#sent).toBe(0); expect(route).toBeNil()
  end)
  -- Break-back: an unloaded script cannot silently swallow sr.
  it("real alias says when the group script is absent", function()
    reset(); pariah_groupDispatch = nil
    local reason
    ataxia_pvpRefuse = function(text) reason = text end
    sr()
    expect(#sent).toBe(0)
    expect(reason).toBe("sr: the Pariah group script (pariah/002) is not loaded")
    expect(echoed[1]).toBe(reason .. ".")
  end)
end)
describe("pariah group: dossier", function()
  -- Break-back: do not send readers to install an existing alias or deny captured hits.
  it("documents the installed alias and captured Fissure and Sting lines", function()
    local section = assert(read(".claude/classes/pariah.md"):match("## Group round %(`sr`%)%s*(.*)"))
    for _, stale in ipairs({ "PARTIAL", "not installed", "NOT RUN", "handoff", "proposed alias", "alias was not edited", "no matching combat execution lines" }) do
      expect(section:find(stale, 1, true)).toBeNil()
    end
    expect(section:find("2026-11-01_claes_runewarden-vs-pariah_loss_WKuEakBZ.txt:1116", 1, true) ~= nil).toBeTrue()
    expect(section:find("2026-11-01_claes_runewarden-vs-pariah_loss_4c_SeyaA.txt:120", 1, true) ~= nil).toBeTrue()
  end)
end)
end)

-- Restore every replaced or added global, including nil originals and table.contains.
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.contains = tableContains
if not fileOk then error("test_pariah_group.lua stopped early: " .. tostring(fileErr)) end
