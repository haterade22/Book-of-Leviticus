-- The Sword and Shield Runewarden's group round (`sr`, v4.7.688): levi_scripts/dwc_runie/007 (the path) and 008 (the decision). It runs the real round, the real
-- rw_2h helpers, the real alias files and the real triggers. Offline checks of commands: not proof of game mechanics.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local oldContains = table.contains
local ok, err = pcall(function()
  local ROOT = "src_new/scripts/levi_ataxia/levi/"
  local ALIASES = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"
  local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
  local TL = dofile("src_new/tests/trigger_lib.lua")
  local sent, holds, picks, skips, echoes, affs, frame, now

  local function reset()
    sent, holds, picks, skips, echoes, affs, frame, now = {}, {}, {}, {}, {}, {}, {}, 1000
    getEpoch = function() return now end
    target, tdeliverance, engaged, falconattack, partyrelay, tAffs, lb = "Bob", nil, true, true, false, {}, {}
    ataxia = { settings = { separator = ";", weapons = {}, use = {} }, playersHere = { "Bob", "Ada" }, afflictions = {},
      vitals = { knight = "Sword and Shield", class = 0, hpp = 90 } }
    ataxiaTemp = { rwsnb = { untargeted = "Bob" } }
    gmcp = { Char = { Status = { class = "Runewarden" }, Vitals = { bal = "1", eq = "1" } } }
    envenomList, envenomListTwo = { "old" }, { "old" }
    affConfigV3 = { enabled = true }
    haveAffV3 = function(a) return affs[a] == true end
    haveAff = haveAffV3
    tarAffed = function(a) affs[a] = true end
    erAff = function(a) affs[a] = nil end
    isTargeted = function(w) return w == target end
    ataxia_partyCallAllowed = function() return true end
    send = function(s) sent[#sent + 1] = s end
    ataxiaEcho = function(s) echoes[#echoes + 1] = s end
    leviEcho = function(_, s) echoes[#echoes + 1] = s end
    moveCursor, moveCursorEnd, getLineNumber = function() end, function() end, function() return 5 end
    combatQueue = function() return "" end
    reboundHold, ataxia_proneShieldHolding, ataxia_proneShieldHeldSay = nil, nil, nil
    ataxiaWhy = {
      on = function() return true end, live = function() return true end, open = function() end,
      state = function() return { stack = { "pvp" }, frames = { pvp = frame } } end,
      hold = function(fmt, ...) holds[#holds + 1] = string.format(fmt, ...) end,
      skip = function(n, fmt, ...) skips[#skips + 1] = n .. ": " .. string.format(fmt, ...) end,
      pick = function(n, fmt, ...) frame.pick, frame.pickWhy = n, string.format(fmt, ...); picks[#picks + 1] = n .. ": " .. frame.pickWhy end,
    }
    table.contains = function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
    rw2h, rwsnb = nil, nil
    dofile(ROOT .. "ataxia/misc_scripts/022_User_Config.lua")
    dofile(ROOT .. "ataxia/class_things/008_Bisect_Threshold.lua")
    dofile(ROOT .. "levi_scripts/rw_2h/001_RW_2H_Logic.lua")
    dofile(ROOT .. "levi_scripts/dwc/003_Runewarden_Group_Lock.lua")
    dofile(ROOT .. "levi_scripts/dwc_runie/007_Runewarden_Dual_Cutting_Group.lua")
    dofile(ROOT .. "levi_scripts/dwc_runie/008_Runewarden_SnB_Decision.lua")
    dofile(ROOT .. "levi_scripts/dwc_runie/009_Runewarden_Group_Lock.lua")
  end
  local function contains(s, part) if not tostring(s):find(part, 1, true) then error("'" .. tostring(s) .. "' has no '" .. part .. "'", 2) end end
  local function have(...) for _, a in ipairs({ ... }) do affs[a] = true end end
  local function full() ataxia.vitals.class = 4 end
  local function health(p, age, who)
    ataxiaTemp.lastAssess, ataxiaTemp.lastAssessAt, ataxiaTemp.lastAssessWho = p, now - (age or 1), who or "Bob"
  end
  local function is(expected)
    expect(table.concat(sent, " | ")).toBe(table.concat(expected, " | "))
  end
  local function attack() -- the last queue entry
    for i = #sent, 1, -1 do local c = sent[i]:match("^queue add %S+ (.+)$"); if c then return c end end
  end
  local function listed(part) return table.concat(sent, " | "):find(part, 1, true) ~= nil end
  local function raiseTargetChanged() -- the handler that 007 registered last
    local hs = require("mock_mudlet").named_handlers["changed target"]; hs[#hs]("changed target")
  end
  local function press() sent = {}; frame.pick, frame.pickWhy = nil, nil; return rwsnbGroup_dispatch() end
  local function body(path)
    local f = assert(io.open(path, "r")); local s = f:read("*a"); f:close()
    return assert(s:match("%]%]%-%-\r?\n(.*)$"), "no header in " .. path)
  end
  local function line_(path, text) -- the real pattern on a game line, then the real body
    line = text
    matches = assert(TL.captures(TL.patterns(TRIG .. path), text), "no pattern of " .. path .. " takes: " .. text)
    assert(loadstring(body(TRIG .. path), "=" .. path))()
  end

  describe("rwsnb: the combination", function()
    it("sends one queue entry per command, in order", function()
      reset(); combatQueue = function() return "stand;g gold;" end; press()
      is({ "stand;g gold", "queue addclearfull free wield left longsword", "queue add free wield right shield", "queue add free wipe longsword",
        "queue add free combination Bob slice kalmia smash mid", "assess Bob" })
      expect(envenomList[1]).toBe("kalmia"); expect(#envenomList).toBe(1); expect(#envenomListTwo).toBe(0)
    end)
    it("shield attack and venom for each state of the target", function()
      for _, c in ipairs({
        { {}, "slice kalmia smash mid" },
        { { "asthma" }, "slice gecko smash mid" },
        { { "asthma", "slickness" }, "slice slike smash mid" },
        { { "asthma", "slickness", "anorexia" }, "slice prefarar smash mid" },
        { { "paralysis" }, "slice gecko drive" },
        { { "paralysis", "asthma" }, "slice gecko trip" },
        { { "paralysis", "asthma", "prone" }, "slice gecko smash low" },
        { { "paralysis", "asthma", "prone", "clumsiness" }, "slice gecko smash high" },
        { { "paralysis", "asthma", "prone", "slickness", "anorexia", "sensitivity" }, "slice vernalius smash low" },
        { { "paralysis", "asthma", "prone", "slickness", "anorexia", "sensitivity", "clumsiness", "weariness", "nausea" }, "slice curare smash high" },
      }) do
        reset(); have(unpack(c[1])); press(); expect(attack()).toBe("combination Bob " .. c[2])
      end
    end)
    it("ENGAGE: the game's answer counts for the target we hold only, and one trigger reads it", function()
      reset(); engaged = false
      line_("137_ENGAGED.lua", "You move in to engage Ada."); expect(engaged).toBeFalse()
      line_("137_ENGAGED.lua", "You move in to engage Bob."); expect(engaged).toBeTrue()
      local f = io.open(TRIG .. "runie_dom/003_ENGAGED.lua"); if f then f:close() end
      expect(f).toBeNil()
    end)
    it("the falcon: a new target gets its own at once, and config.falcon = false keeps it home", function()
      reset(); falconattack = false; press(); expect(listed("falcon slay Bob")).toBeTrue()
      rwGroupLock.ran("FALCON SLAY BOB"); now = now + 1; press(); expect(listed("falcon")).toBeFalse()
      contains(table.concat(skips, "|"), "falcon slay: ours ran 1.0 s ago")
      target = "Ada"; press(); expect(listed("falcon slay Ada")).toBeTrue()
      reset(); falconattack = false; rwsnb.config.falcon = false; press(); expect(listed("falcon")).toBeFalse()
    end)
    it("the falcon's answer counts for the target we hold, not a late one about the last", function()
      reset(); falconattack = false
      line_("301_Hyena_Attack_Variable.lua", "Through the bond with your falcon, you ask it to attack Ada."); expect(falconattack).toBeFalse()
      line_("301_Hyena_Attack_Variable.lua", "Through the bond with your falcon, you ask it to attack Bob."); expect(falconattack).toBeTrue()
    end)
    it("TARGET NOTHING once for each target: no limb of an older fight", function()
      reset(); target = "Ada"; press(); expect(sent[3]).toBe("queue add free target nothing"); press(); expect(listed("target nothing")).toBeFalse()
      target = "Bob"; press(); expect(listed("target nothing")).toBeTrue()
    end)
    it("no clumsiness on a class that is immune to it", function()
      reset(); ataxia_wantClumsiness = function() return false end
      have("paralysis", "asthma", "prone", "slickness", "anorexia", "sensitivity"); press()
      expect(attack()).toBe("combination Bob slice vernalius smash high"); ataxia_wantClumsiness = nil
    end)
    it("two presses 0.13 s apart send one round and one ENGAGE (ours, 2026-12-21_135420_Titonus.log 14:00:31.338 and .468)", function()
      reset(); engaged = false; press(); expect(listed("engage Bob")).toBeTrue()
      now = now + 0.13; press(); is({}); contains(holds[#holds], "on its way"); expect(#echoes).toBe(1)
      now = now + 0.37; press(); contains(attack(), "combination Bob"); expect(listed("engage")).toBeFalse()
    end)
    it("no answer to ENGAGE in 2 s: it goes again", function()
      reset(); engaged = false; press(); now = now + 1.9; press(); expect(listed("engage")).toBeFalse()
      now = now + 0.6; press(); expect(listed("engage Bob")).toBeTrue()
    end)
    it("the round in flight holds the same target only, and a change of target ends it", function()
      reset(); engaged = false; press(); target = "Ada"; now = now + 0.1; press(); contains(attack(), "combination Ada"); expect(listed("engage Ada")).toBeTrue()
      target = "Bob"; now = now + 0.1; press(); contains(attack(), "combination Bob")
      now = now + 0.1; raiseTargetChanged(); press(); contains(attack(), "combination Bob"); expect(listed("engage Bob")).toBeTrue()
    end)
    it("a round that never left holds nothing", function()
      reset(); ataxia_sendWrapped = true; ataxiaTemp.sendSerial = 5; press(); contains(holds[1], "did not leave")
      ataxia_sendWrapped = nil; now = now + 0.1; press(); contains(attack(), "combination Bob")
    end)
    it("the slay is a queue entry right before the attack; it goes again until the game answers it", function()
      reset(); engaged, falconattack = false, false; press()
      is({ "queue addclearfull free wield left longsword", "queue add free wield right shield", "queue add free wipe longsword",
        "queue add free falcon slay Bob", "queue add free combination Bob slice kalmia smash mid", "engage Bob", "assess Bob" })
      now = now + 0.6; press(); expect(listed("queue add free falcon slay Bob")).toBeTrue() -- the round before never ran
      rwGroupLock.ran("FALCON SLAY BOB")
      line_("301_Hyena_Attack_Variable.lua", "Through the bond with your falcon, you ask it to attack Bob.")
      line_("137_ENGAGED.lua", "You move in to engage Bob."); now = now + 2; press()
      expect(listed("engage")).toBeFalse(); expect(listed("falcon")).toBeFalse()
      now = now + 20; press(); expect(listed("falcon")).toBeFalse()
    end)
    it("no answer to a slay that ran: again after 2 s", function()
      reset(); falconattack = false; press(); rwGroupLock.ran("FALCON SLAY BOB")
      now = now + 1.9; press(); expect(listed("falcon")).toBeFalse()
      now = now + 0.6; press(); expect(listed("falcon slay Bob")).toBeTrue()
    end)
    it("before IMPALE too, never in front of BISECT or DISEMBOWEL, and the charge still names the attack", function()
      reset(); falconattack = false; have("prone", "damagedrightleg"); press()
      expect(sent[3]).toBe("queue add free falcon slay Bob"); expect(sent[4]).toBe("queue add free impale Bob")
      reset(); falconattack = false; health(10); press(); expect(attack()).toBe("bisect Bob curare"); expect(listed("falcon")).toBeFalse()
      reset(); falconattack = false; have("impaled"); press(); expect(listed("falcon")).toBeFalse()
      reset(); falconattack = false; local main; rwGroupLock.expect = function(m) main = m end; press()
      expect(main).toBe("combination Bob slice kalmia smash mid")
    end)
  end)

  describe("rwsnb: ferocity", function()
    it("sensitivity first, BEFORE the combination, and the venom gives something else", function()
      reset(); full(); have("asthma", "slickness", "anorexia"); press()
      expect(sent[4]).toBe("queue add free shieldstrike Bob mid")
      expect(sent[5]).toBe("queue add free combination Bob slice xentio smash mid")
    end)
    it("LOW goes raw and AFTER the combination (2022: it costs balance before an attack)", function()
      reset(); full(); have("sensitivity"); press()
      expect(sent[4]).toBe("queue add free combination Bob slice kalmia smash mid"); expect(sent[5]).toBe("shieldstrike Bob low")
    end)
    it("a broken leg takes LOW before sensitivity; already down takes HIGH", function()
      reset(); full(); have("damagedleftleg"); press(); expect(sent[5]).toBe("shieldstrike Bob low")
      reset(); full(); have("sensitivity", "prone"); press(); expect(sent[4]).toBe("queue add free shieldstrike Bob high")
    end)
    it("not below full", function()
      reset(); ataxia.vitals.class = 3; press(); expect(table.concat(sent, "|"):find("shieldstrike", 1, true)).toBeNil()
      contains(table.concat(skips, "|"), "shieldstrike: ferocity 3 of 4")
    end)
  end)

  describe("rwsnb: shield and rebounding", function()
    it("raze carries the shield attack, no venom", function()
      for _, a in ipairs({ "shield", "rebounding" }) do
        reset(); have(a); press(); expect(attack()).toBe("combination Bob raze smash mid"); expect(#envenomList).toBe(0)
        reset(); tAffs[a] = true; press(); expect(attack()).toBe("combination Bob raze smash mid")
      end
    end)
    it("both up at full ferocity: both go in one round", function()
      reset(); full(); have("shield", "rebounding"); press()
      expect(sent[4]).toBe("queue add free shieldstrike Bob defences"); expect(attack()).toBe("combination Bob raze smash mid")
      reset(); have("shield", "rebounding"); press(); expect(listed("shieldstrike")).toBeFalse()
    end)
    it("a strike that left the defence up: the raze next, not the strike again", function()
      reset(); full(); have("shield"); press(); expect(listed("defences")).toBeTrue()
      now = now + 2; press(); expect(listed("defences")).toBeFalse(); expect(attack()).toBe("combination Bob raze smash mid")
      target = "Ada"; press(); expect(listed("shieldstrike Ada defences")).toBeTrue()
      target = "Bob"; now = now + 11; press(); expect(listed("shieldstrike Bob defences")).toBeTrue()
    end)
    it("one up at full ferocity: the strike takes it, and the slice lands with its venom", function()
      reset(); full(); have("shield"); press()
      expect(sent[4]).toBe("queue add free shieldstrike Bob defences"); expect(attack()).toBe("combination Bob slice kalmia smash mid")
      expect(envenomList[1]).toBe("kalmia"); expect(frame.pick).toBe("defences")
    end)
  end)

  describe("a dead target", function()
    local SAVED = { "shikudo", "cecho", "apostate", "expandAlias", "ataxia_paused", "ataxia_isClass", "ataxia_resetTargetBals", "twohanded_resetFractures", "resetStatesV3",
      "tekura6", "pariah", "ataxiaGroupLock", "alchemistGroup", "magi", "blademaster", "dragonOffense", "Algedonic", "ataxiaOpponent", "ataxia_bisectSlain", "ataxia_bardFinaleClear" }
    local function case(fn)
      local g = {}
      for _, k in ipairs(SAVED) do g[k] = _G[k]; _G[k] = nil end
      cecho, expandAlias, ataxia_resetTargetBals, twohanded_resetFractures = function() end, function() end, function() end, function() end
      ataxia_paused, ataxia_isClass = function() return false end, function() return false end
      reset(); ataxiaTemp.class = "Runewarden"
      dofile(ROOT .. "levi_scripts/shikudo/006_CC_Shikudo_Dispatch.lua")
      local okc, e = pcall(fn)
      for _, k in ipairs(SAVED) do _G[k] = g[k] end
      if not okc then error(e, 0) end
    end
    local function dies(who) line_("401_Target_Has_Died.lua", "You have slain " .. who .. ".") end
    it("a press within 6 s sends nothing and says why, once; then rounds go again", function()
      case(function()
        dies("Bob"); echoes = {}; press(); is({}); contains(holds[1], "Bob is dead"); expect(#echoes).toBe(1)
        now = now + 1; press(); is({}); expect(#holds).toBe(2); expect(#echoes).toBe(1)
        target = "Ada"; press(); contains(attack(), "combination Ada")
        target = "Bob"; now = now + 5; press(); contains(attack(), "combination Bob")
      end)
    end)
    it("back in the room (GMCP AddPlayer): a round goes at once", function()
      case(function()
        dies("Bob"); gmcp.Room = { AddPlayer = { name = "Bob" } }; shikudo.playerAdded(); press(); contains(attack(), "combination Bob")
      end)
    end)
    it("a starburst brings him back at once, another person's does not (OURS, 2026-12-21_135420_Titonus.log 14:00:47.407, .408)", function()
      case(function()
        dies("Bob"); line_("405_Starburst!.lua", "A starburst tattoo flares and bathes Ada in red light."); press(); is({})
        line_("405_Starburst!.lua", "A starburst tattoo flares and bathes Bob in red light."); press(); contains(attack(), "combination Bob")
      end)
    end)
  end)

  -- The real 016 defines shared names: put them back.
  describe("a false death line (an illusion): the player targets him again", function()
    local function case(fn)
      local g = {}
      for k, v in pairs(_G) do g[k] = v end
      local handlers = {}
      shikudo, cecho, ataxia_isClass = nil, function() end, function() return false end
      reset()
      ataxiaTemp.class = "Runewarden"
      registerAnonymousEventHandler = function(ev, f) handlers[#handlers + 1] = { ev, f }; return #handlers end
      dofile(ROOT .. "levi_scripts/shikudo/006_CC_Shikudo_Dispatch.lua")
      dofile(ROOT .. "ataxia/016_Targeting_Functions.lua")
      raiseEvent = function(ev) for _, h in ipairs(handlers) do if h[1] == ev then h[2](ev) end end end
      local okc, e = pcall(fn)
      for k in pairs(_G) do if g[k] == nil then _G[k] = nil end end
      for k, v in pairs(g) do _G[k] = v end
      if not okc then error(e, 0) end
    end
    -- Break-back: drop the "changed target" handler of shikudo/006.
    it("to Ada and back to Bob: the round goes; a switch to Ada alone keeps Bob's mark", function()
      case(function()
        shikudo.markDead("Bob"); press(); is({}); contains(holds[1], "Bob is dead")
        target = "Ada"; raiseEvent("changed target"); expect(shikudo.targetUsable("Bob", true)).toBeFalse()
        target = "Bob"; raiseEvent("changed target"); press(); contains(attack(), "combination Bob")
      end)
    end)
    -- Break-back: drop the markAlive call of updateTarget (ataxia/016).
    it("`t bo` after the death line, and a line of his completes the name: the round goes", function()
      case(function()
        shikudo.markDead("Bob"); press(); is({})
        target = "Bo"; raiseEvent("changed target")
        ataxia.playersHere = {}
        local starts = string.starts -- Mudlet's own
        string.starts = function(s, p) return s:sub(1, #p) == p end
        local okT, mine = pcall(isTargeted, "Bob")
        string.starts = starts
        expect(okT and mine).toBeTrue()
        ataxia.playersHere = { "Bob" }
        expect(target).toBe("Bob")
        press(); contains(attack(), "combination Bob")
      end)
    end)
    -- Break-back: drop the markAlive call of switchTarget (ataxia/016).
    it("`t bob` on the target we hold (the tracker keeps what it has): the round goes", function()
      case(function()
        shikudo.markDead("Bob"); press(); is({})
        matches = { "t bob", "bob" }; switchTarget("Bob", true); press(); contains(attack(), "combination Bob")
      end)
    end)
  end)

  describe("a new target on the group key (OURS, 2026-12-21_135420_Titonus.log: 3 of 4 opening rounds razed nothing)", function()
    -- The real reset and the real tracker (ataxia/016, 017): the assumption is theirs.
    local function it(name, fn) -- 016 and 017 define shared names: each case puts them back
      _G.it(name, function()
        local g = {}
        for k, v in pairs(_G) do g[k] = v end
        local okc, e = pcall(fn)
        for k in pairs(_G) do if g[k] == nil then _G[k] = nil end end
        for k, v in pairs(g) do _G[k] = v end
        if not okc then error(e, 0) end
      end)
    end
    local function newTarget(knight)
      reset(); dofile(ROOT .. "ataxia/016_Targeting_Functions.lua"); dofile(ROOT .. "ataxia/017_Affliction_Management.lua")
      ataxia_partyCallAllowed, checkTargetLocks = function() return true end, function() end
      affConfigV3, affTimers = { enabled = false }, {}; ataxia.vitals.knight = knight or "Sword and Shield"
      ataxiaTemp.rwsnb.untargeted = "Ada"; target = "Ada"
      targetresetafflictionslevi(); raiseTargetChanged()
      expect(tAffs.rebounding).toBeTrue()
      local handler -- 007's: 017 registered its own by name after it
      for _, h in ipairs(require("mock_mudlet").named_handlers["tar afflicted"]) do if type(h) == "function" then handler = h end end
      raiseEvent = function(ev, added) if ev == "tar afflicted" then handler(ev, added) end end
      selectString, setBold, fg, resetFormat = function() end, function() end, function() end, function() end
      isTargeted = function(w) return w == target end
    end
    it("the first group round slices, for both specs of this file", function()
      newTarget(); press(); contains(attack(), "combination Ada slice"); contains(table.concat(skips, "|"), "only assumed")
      newTarget("Dual Cutting"); sent = {}; rwdwcGroup_dispatch(); contains(attack(), "dsl Ada")
    end)
    it("a line that showed his aura or his shield after the targeting: the raze", function()
      newTarget(); line_("430_Gained_Rebounding.lua", "You suddenly perceive the vague outline of an aura of rebounding around Ada.")
      press(); contains(attack(), "combination Ada raze")
      newTarget(); tarAffed("shield"); press(); contains(attack(), "combination Ada raze")
    end)
    it("after the first round every line counts again, and the first rebound teaches it", function()
      newTarget(); press(); now = now + 2
      line_("274_Reb_Up.lua", "The attack rebounds back onto you!"); press(); contains(attack(), "combination Ada raze")
      newTarget(); press(); now = now + 2; tAffs.shield = true; press(); contains(attack(), "combination Ada raze") -- no event: still read
    end)
    it("a held press changes nothing: the solo key still finds the assumption", function()
      newTarget(); gmcp.Char.Vitals.bal = "0"; press(); expect(tAffs.rebounding).toBeTrue()
      expect(rw2h.decide().reason:find("^raze") ~= nil).toBeTrue()
    end)
  end)

  describe("rwsnb: bisect", function()
    it("at 20% on a fresh reading of this target, with the longsword in hand", function()
      reset(); health(20); press()
      is({ "queue addclearfull free wield left longsword", "queue add free wield right shield", "queue add free bisect Bob curare", "assess Bob" })
    end)
    it("goes through rebounding, not through a shield", function()
      reset(); health(15); have("rebounding"); press(); expect(attack()).toBe("bisect Bob curare")
      reset(); health(15); have("shield"); press(); expect(attack()).toBe("combination Bob raze smash mid")
    end)
    it("the line is 20 + the lightning share: 34 with no sensitivity, 37.5 with it (class_things/008)", function()
      reset(); health(30); press(); expect(attack()).toBe("bisect Bob curare")
      contains(frame.pickWhy, "20 slay + 14% lightning")
      reset(); health(36); press(); expect(attack()).toBe("combination Bob slice kalmia smash mid")
      contains(table.concat(skips, "|"), "is over 34")
      reset(); health(36); have("sensitivity"); press(); expect(attack()).toBe("bisect Bob curare")
      contains(frame.pickWhy, "x 1.25 sensitivity")
      reset(); health(38); have("sensitivity"); press(); expect(attack()).toBe("combination Bob slice kalmia smash mid")
    end)
    it("not at 35% (the line is 34 with no sensitivity), not on an old reading, not on another person's", function()
      for _, c in ipairs({ { 35 }, { 10, 9 }, { 10, 1, "Ada" } }) do
        reset(); health(unpack(c)); press(); expect(attack()).toBe("combination Bob slice kalmia smash mid")
        contains(table.concat(skips, "|"), "bisect: ")
      end
    end)
    it("the game's refusal ends it at once, and the finished sketch brings it back", function()
      reset(); health(10)
      ataxiaBasher = {}; ataxiaBasher_classRiderHeld = nil
      dofile(ROOT .. "ataxia/basher/002_Class_Bashing.lua")
      press(); expect(attack()).toBe("bisect Bob curare")
      line_("381_No_Hugalaz_Rune.lua", "Valafar, a crimson-tinged hellforged longsword does not have the hugalaz rune sketched upon it.")
      contains(echoes[#echoes], "by hand")
      now = now + 1; health(10); press(); expect(attack()).toBe("combination Bob slice kalmia smash mid")
      contains(echoes[#echoes], "BISECT held at 10%"); contains(echoes[#echoes], "hugalaz")
      now = now + 60; health(10)
      line_("382_Hugalaz_Sketched.lua", "With a flourish, you finish sketching a hugalaz rune."); press(); expect(attack()).toBe("bisect Bob curare")
      -- No sketch seen: after 60 s one bisect asks the game, and its refusal holds it again (v4.7.808; until then: the rest of the session).
      line_("381_No_Hugalaz_Rune.lua", "Valafar, a crimson-tinged hellforged longsword does not have the hugalaz rune sketched upon it.")
      now = now + 60; health(10); press(); expect(attack()).toBe("bisect Bob curare")
      line_("381_No_Hugalaz_Rune.lua", "Valafar, a crimson-tinged hellforged longsword does not have the hugalaz rune sketched upon it.")
      now = now + 1; health(10); press(); expect(attack()).toBe("combination Bob slice kalmia smash mid")
    end)
    it("an unknown refusal: two tries, then 10 s of normal rounds; a new target is free", function()
      reset()
      local function at(dt) now = now + dt; health(10); press(); return attack() end
      expect(at(0)).toBe("bisect Bob curare"); expect(at(0.1)).toBeNil() -- a double press: the first round is on its way
      expect(at(1)).toBe("bisect Bob curare"); expect(at(1)).toBe("combination Bob slice kalmia smash mid")
      target = "Ada"; health(10, 1, "Ada"); press(); expect(attack()).toBe("bisect Ada curare")
      target = "Bob"; expect(at(10)).toBe("bisect Bob curare")
    end)
    it("not again on the reading from before it", function()
      reset(); health(10); press(); expect(attack()).toBe("bisect Bob curare")
      now = now + 4; press(); contains(attack(), "combination"); contains(table.concat(skips, "|"), "since our last bisect")
      now = now + 0.5; health(10, 0); press(); expect(attack()).toBe("bisect Bob curare")
    end)
    it("an unknown refusal with slow presses: no balance row, so they did not run", function()
      reset(); ataxiaTemp.recovery = { bal = now - 1 }
      local function at(dt) now = now + dt; health(10, 0); press(); return attack() end
      expect(at(0)).toBe("bisect Bob curare"); expect(at(4)).toBe("bisect Bob curare")
      contains(at(0.6), "combination"); contains(at(4), "combination"); expect(at(7)).toBe("bisect Bob curare")
      ataxiaTemp.recovery.bal = now + 4; expect(at(4)).toBe("bisect Bob curare"); ataxiaTemp.recovery.bal = now + 4
      expect(at(4)).toBe("bisect Bob curare") -- both took balance: the target was healed in between
      expect(at(4)).toBe("bisect Bob curare"); contains(at(4), "combination") -- and the count began again with the last that ran
    end)
    it("a bisect that ran (4 s of balance) is no refusal", function()
      reset()
      for _ = 1, 4 do
        health(10); press(); expect(attack()).toBe("bisect Bob curare"); ataxiaTemp.recovery = { bal = now + 3.5 }; now = now + 3.6
      end
    end)
    it("a refused bisect is judged before the balance row of the combination after it", function()
      reset(); ataxiaTemp.recovery = { bal = now - 1 }
      local function at(dt)
        now = now + dt; health(10, 0); press()
        if not attack():find("^bisect") then ataxiaTemp.recovery.bal = now + 2 end -- only the combination runs
        return attack()
      end
      expect(at(0)).toBe("bisect Bob curare"); expect(at(1)).toBe("bisect Bob curare")
      for _ = 1, 4 do contains(at(2), "combination") end -- 10 s since the last try are not over
      expect(at(2)).toBe("bisect Bob curare")
    end)
    it("one refused, one combination, one refused: still two", function()
      reset(); ataxiaTemp.recovery = { bal = now - 1 }; health(10, 0); press(); expect(attack()).toBe("bisect Bob curare")
      now = now + 3; health(50, 0); press(); contains(attack(), "combination"); ataxiaTemp.recovery.bal = now + 2
      now = now + 2.1; health(10, 0); press(); expect(attack()).toBe("bisect Bob curare")
      now = now + 1; health(10, 0); press(); contains(attack(), "combination")
    end)
    it("no ENGAGE beside a bisect", function()
      reset(); engaged = false; health(10); press(); expect(attack()).toBe("bisect Bob curare"); expect(listed("engage")).toBeFalse()
    end)
    it("a client that shows no balance row: two, then the normal round, also with slow presses", function()
      reset(); health(10, 0); press(); now = now + 4; health(10, 0); press(); expect(attack()).toBe("bisect Bob curare")
      now = now + 4; health(10, 0); press(); contains(attack(), "combination")
    end)
  end)

  describe("rwsnb: impale", function()
    it("prone on a broken leg: IMPALE, then CLUB raw; then DISEMBOWEL", function()
      reset(); have("prone", "damagedrightleg"); press()
      is({ "queue addclearfull free wield left longsword", "queue add free wield right shield", "queue add free impale Bob", "club Bob", "assess Bob" })
      expect(#envenomList).toBe(0)
      now = now + 2; have("impaled"); health(10); press(); is({ "queue addclearfull free disembowel Bob", "assess Bob" })
    end)
    it("prone with whole legs, or a broken leg on their feet: the combination", function()
      reset(); have("prone"); press(); contains(attack(), "combination Bob slice")
      reset(); have("damagedrightleg"); press(); expect(attack()).toBe("combination Bob slice kalmia trip")
      reset(); full(); have("damagedrightleg"); press(); expect(attack()).toBe("combination Bob slice kalmia smash mid")
      reset(); have("prone", "damagedrightleg", "shield"); press(); contains(attack(), "combination Bob raze")
    end)
  end)

  describe("rwsnb: holds", function()
    for _, c in ipairs({
      { "class", function() gmcp.Char.Status.class = "Infernal" end }, { "spec", function() ataxia.vitals.knight = "Two Handed" end },
      { "no target", function() target = "" end }, { "aeon", function() ataxia.afflictions.aeon = true end },
      { "balance 0", function() gmcp.Char.Vitals.bal = "0" end, true }, { "equilibrium 0", function() gmcp.Char.Vitals.eq = "0" end, true },
      { "playersHere", function() ataxia.playersHere = { "Ada" } end }, { "helper", function() rwsnb = nil end },
      { "rebound hold", function() reboundHold = { gate = function() return true end } end },
      { "prone-shield", function() ataxia_proneShieldHolding = function() return true end end },
      { "Deliverance", function() combatQueue = function() tdeliverance = true; return "stand;" end end },
      { "target change", function() combatQueue = function() target = "Ada"; return "stand;" end end },
      { "separator", function() ataxia.settings.weapons.longsword = "longsword;quit" end },
    }) do
      it(c[1] .. ": nothing is sent, and the log and the echo say why", function()
        reset(); c[2](); press()
        expect(#sent).toBe(0); expect(#holds).toBe(1); contains(holds[1], c[1])
        if c[3] then expect(#echoes).toBe(0) else contains(echoes[#echoes], c[1]) end
        expect(envenomList[1]).toBe("old")
      end)
    end
    it("five presses off balance print nothing and leave five hold rows, for both specs", function()
      for _, spec in ipairs({ "Sword and Shield", "Dual Cutting" }) do
        reset(); ataxia.vitals.knight = spec; gmcp.Char.Vitals.bal = "0"
        for i = 1, 5 do
          now, gmcp.Char.Vitals.eq = now + 0.2, i % 2 == 0 and "0" or "1"
          if spec == "Dual Cutting" then rwdwcGroup_dispatch() else rwsnbGroup_dispatch() end
        end
        is({}); expect(#echoes).toBe(0); expect(#holds).toBe(5); contains(holds[5], "balance 0")
      end
    end)
    it("a separator in a name: the raw commands are checked too", function()
      reset(); target = "Bob;quit"; ataxia.playersHere = { target }; have("impaled"); press(); expect(#sent).toBe(0); contains(holds[1], "separator")
      reset(); rwsnb.decide = function() return { parts = { "x" }, raw = { "a;b" }, first = {}, second = {}, rung = "r", reason = "r" } end
      press(); expect(#sent).toBe(0); contains(holds[1], "separator")
    end)
    it("paralysed: combatQueue's commands go and the round holds", function()
      reset(); ataxia.afflictions.paralysis = true; combatQueue = function() return "stand;" end; press()
      is({ "stand" }); contains(holds[1], "paralysed")
      reset(); ataxia.afflictions.paralysis = true; full(); ataxia.vitals.hpp = 49; press(); is({})
    end)
    it("paralysed at full ferocity: DEDICATION, a queue that does not wait for the paralysis, no SHIELDSTRIKE", function()
      reset(); ataxia.afflictions.paralysis = true; full(); press()
      is({ "queue addclearfull eb!w!t dedication", "queue add eb!w!t wield left longsword", "queue add eb!w!t wield right shield", "queue add eb!w!t wipe longsword",
        "queue add eb!w!t combination Bob slice kalmia smash mid", "assess Bob" })
    end)
  end)

  describe("rwsnb: the decision log", function()
    it("one pick with the commands; combatQueue's parry is a TAKEN note", function()
      reset(); combatQueue = function() ataxiaWhy.pick("parry", "parry head"); return "parry head;" end; press()
      expect(frame.pick).toBe("combination"); contains(frame.pickWhy, "sends wield left longsword / wield right shield")
      contains(table.concat(skips, "|"), "parry: TAKEN: parry head"); contains(table.concat(skips, "|"), "impale: needs")
    end)
    it("the round does not need the log", function()
      reset(); ataxiaWhy = nil; press(); expect(attack()).toBe("combination Bob slice kalmia smash mid")
    end)
  end)

  describe("sr, zz, xx, vv, cc: no silent press", function()
    local function key(name)
      local files = { sr = "154_Group_", zz = "152_First_Attack_", xx = "155_Second_Attack_", vv = "153_Fourth_Attack_", cc = "156_Third_Attack_" }
      dofile(ROOT .. "ataxia/ataxia/003_Queueing_Related.lua")
      combatQueue = function() return "" end
      ataxia_proneShieldHolding = nil
      assert(loadstring(body(ALIASES .. files[name] .. "(All_Classes).lua"), "=" .. name))()
    end
    it("sr runs this round", function()
      reset(); key("sr"); expect(attack()).toBe("combination Bob slice kalmia smash mid")
    end)
    it("sr says when the script is missing", function()
      reset(); rwsnbGroup_dispatch = nil; key("sr"); expect(#sent).toBe(0); contains(echoes[1], "dwc_runie/007"); expect(#echoes).toBe(1)
    end)
    it("a class or a spec without a round says so in one line, with the log on and off", function()
      for _, log in ipairs({ true, false }) do
        for _, c in ipairs({ { "sr", "Paladin", "Sword and Shield" }, { "zz", "Runewarden", "Sword and Shield" },
          { "xx", "Runewarden", "Two Handed" }, { "vv", "Infernal", "Dual Cutting" }, { "cc", "Jester" }, { "zz", "Jester" } }) do
          reset(); gmcp.Char.Status.class, ataxia.vitals.knight = c[2], c[3]
          if not log then ataxiaWhy = nil end
          key(c[1]); expect(#sent).toBe(0); expect(#echoes).toBe(1)
          contains(echoes[1], c[1] .. ": no round for " .. c[2] .. (c[3] and ", " .. c[3] or ""))
        end
      end
    end)
  end)

  describe("a target change while the round waits in the queue (the real queue recorder, ataxia/003)", function()
    for _, spec in ipairs({ "Sword and Shield", "Dual Cutting" }) do
      it(spec .. ": nothing of it is left for the old target", function()
        reset(); dofile(ROOT .. "ataxia/ataxia/003_Queueing_Related.lua"); combatQueue = function() return "" end
        ataxia.vitals.knight, engaged, ataxiaTemp.rwsnb = spec, false, nil
        if spec == "Dual Cutting" then rwdwcGroup_dispatch() else rwsnbGroup_dispatch() end
        local waiting = 0
        for _, c in ipairs(sent) do
          local q, cmd = c:match("^queue add%a* (%S+) (.+)$")
          if q then ataxia_roundHeld(cmd, q); waiting = waiting + 1 end
        end
        expect(waiting >= 4).toBeTrue()
        sent = {}; ataxia_roundTargetChanged("Bob", "Ada"); is({ "clearqueue all" })
      end)
    end
  end)

  describe("the triggers of this round", function()
    it("no trigger reads our DEDICATION line as a slice", function()
      local f = io.open(TRIG .. "snb/017_Gritting.lua"); if f then f:close() end
      expect(f).toBeNil()
    end)
    local SLICE = "snb/001_SnB_slice_no_limb.lua"
    local function slice(nextRow)
      multimatches = { { "You slice into Bob with Valafar, a crimson-tinged hellforged longsword.", "Bob", "Valafar, a crimson-tinged hellforged longsword" },
        { "" }, { nextRow or "As the blade strikes Bob, he gasps." } }
      assert(loadstring(body(TRIG .. SLICE), "=" .. SLICE))()
    end
    it("a slice records the AFFLICTION of its venom and calls that, so the next press goes on", function()
      reset(); dofile(ROOT .. "ataxia/ataxia/001_Miscellaneous_Aff_Tracking_Methods.lua"); partyrelay = true
      press(); sent = {}; slice()
      expect(affs.asthma).toBeTrue(); expect(affs.kalmia).toBeNil(); is({ "pt Bob: asthma" }); expect(#envenomList).toBe(0)
      now = now + 2; press(); expect(attack()).toBe("combination Bob slice gecko smash mid")
    end)
    local RUB = "You rub some kalmia on Valafar, a crimson-tinged hellforged longsword."
    it("the venom is the one the game rubs in, not the last list we sent (ours, 2026-12-21_135420_Titonus.log 14:00:37.006)", function()
      reset(); dofile(ROOT .. "ataxia/ataxia/001_Miscellaneous_Aff_Tracking_Methods.lua"); partyrelay = true
      envenomList = { "gecko" }; line_("633_Weapon_Envenomed.lua", RUB); now = now + 0.001
      slice("You duck low and smash your shield into the knees of Bob, causing them to buckle underneath him.")
      expect(affs.asthma).toBeTrue(); expect(affs.slickness).toBeNil(); is({ "pt Bob: asthma" })
      expect(envenomList[1]).toBe("gecko") -- the round that waits still has its own venom
      slice(); expect(affs.slickness).toBeTrue() -- one rub, one slice
    end)
    it("the rub counts with an empty list, and an old rub does not count", function()
      reset(); dofile(ROOT .. "ataxia/ataxia/001_Miscellaneous_Aff_Tracking_Methods.lua")
      envenomList = {}; line_("633_Weapon_Envenomed.lua", RUB); slice(); expect(affs.asthma).toBeTrue()
      affs = {}; envenomList = { "gecko" }; line_("633_Weapon_Envenomed.lua", RUB); now = now + 0.2; slice()
      expect(affs.asthma).toBeNil(); expect(affs.slickness).toBeTrue()
    end)
    it("each of the five slice triggers reads it", function()
      for _, f in ipairs({ "001_SnB_slice_no_limb", "006_SnB_slice_limb", "011_SnB_slice_limb4", "012_SnB_slice_limb3", "013_SnB_slice_limb2" }) do
        reset(); dofile(ROOT .. "ataxia/ataxia/001_Miscellaneous_Aff_Tracking_Methods.lua")
        envenomList = { "gecko" }; line_("633_Weapon_Envenomed.lua", RUB)
        local limb = f ~= "001_SnB_slice_no_limb"
        multimatches = { limb and { "", "left arm", "Bob", "Valafar" } or { "", "Bob", "Valafar" }, { "" }, { "Bob gasps.", "Bob" } }
        assert(loadstring(body(TRIG .. "snb/" .. f .. ".lua"), "=" .. f))()
        if not affs.asthma then error(f .. " did not read the rub line", 0) end
      end
    end)
    it("a slice that lands proves that no shield and no rebounding is up; one that rebounds proves nothing", function()
      reset(); dofile(ROOT .. "ataxia/ataxia/001_Miscellaneous_Aff_Tracking_Methods.lua")
      envenomList = { "gecko" }; have("shield", "rebounding", "weariness"); slice()
      expect(affs.shield).toBeNil(); expect(affs.rebounding).toBeNil(); expect(affs.weariness).toBeTrue(); expect(affs.slickness).toBeTrue()
      envenomList = { "gecko" }; have("rebounding"); affs.slickness = nil; slice("The attack rebounds back onto you!")
      expect(affs.rebounding).toBeTrue(); expect(affs.slickness).toBeNil(); expect(#envenomList).toBe(1)
    end)
    it("the five slice triggers ask for the affliction once: a second ask of epseth names the other leg", function()
      for _, f in ipairs({ "001_SnB_slice_no_limb", "006_SnB_slice_limb", "011_SnB_slice_limb4", "012_SnB_slice_limb3", "013_SnB_slice_limb2" }) do
        local src, n = body(TRIG .. "snb/" .. f .. ".lua"), 0
        for _ in src:gmatch("venom_to_aff%(") do n = n + 1 end
        expect(n).toBe(2) -- the Runewarden branch and the Infernal one
      end
    end)
    it("one trigger reads the torment lines, not two", function()
      local f = io.open(TRIG .. "snb_attack_report/001_Torment_SnB.lua"); if f then f:close() end
      expect(f).toBeNil()
      expect(body(TRIG .. "snb/014_Torment.lua"):find("healthleech", 1, true) ~= nil).toBeTrue()
    end)
    it("SHIELDSTRIKE LOW: 429 marks prone, and the party hears it once", function()
      local function low(who, aeon, relay)
        reset(); partyrelay = relay ~= false; ataxia.afflictions.aeon = aeon
        selectString, setBold, fg, resetFormat, confirmAffV2 = function() end, function() end, function() end, function() end, function() end
        line_("429_Proned.lua", "You lunge downward, slamming the edge of a driftwood shield into the shins of " .. who .. ".")
      end
      low("Bob"); expect(affs.prone).toBeTrue(); is({ "pt Bob: prone" })
      low("Ada"); expect(affs.prone).toBeNil(); is({})
      low("Bob", true); expect(affs.prone).toBeTrue(); is({})
      low("Bob", nil, false); expect(affs.prone).toBeTrue(); is({})
    end)
    it("a raze of the rebounding leaves the shield (ours/2026-10-27_135412_Tabethys.log:8537-8544)", function()
      local function strip(text)
        reset(); have("shield", "rebounding")
        selectString, setBold, fg, resetFormat = function() end, function() end, function() end, function() end
        line_("400_Rebounding_Strip.lua", text)
      end
      strip("You raze Bob's aura of rebounding with Severance, a vorpal sanguine scimitar.")
      expect(affs.rebounding).toBeNil(); expect(affs.shield).toBeTrue()
      strip("You flay away Bob's aura of rebounding defence."); expect(affs.shield).toBeTrue()   -- ours/2026-12-18_135613_Armali.log:1702, 1765
      strip("You whip Severance through the air in front of Bob, to no effect."); expect(affs.shield).toBeNil()
    end)
    it("a shield that a SHIELDSTRIKE shatters is read (ours/2026-11-11_102108_Mizik.log:7777)", function()
      local F = "other_things_fading/010_Shield_Broken_By_Another.lua"
      local function shatters(who)
        reset(); have("shield"); cecho = function() end
        line = "The magical shield surrounding " .. who .. " shatters as Crixos drives the edge of his shield straight through it."
        local hit = false
        for _, p in ipairs(TL.patterns(TRIG .. F)) do -- the group, one branch at a time: trigger_lib does not read (?:a|b)
          local head, list = p.pat:match("^(.-)%(%?:(.-)%)$")
          for branch in (list or ""):gmatch("[^|]+") do if TL.captures({ { pat = head .. branch, type = p.type } }, line) then hit = true end end
        end
        expect(hit).toBeTrue()
        assert(loadstring(body(TRIG .. F), "=" .. F))()
      end
      shatters("Bob"); expect(affs.shield).toBeNil()
      shatters("Ada"); expect(affs.shield).toBeTrue()
    end)
    it("SMASH HIGH calls the affliction that it gave, not those that the target had", function()
      reset(); partyrelay = true; have("dizziness")
      line_("snb/004_Smash_High.lua", "You swing your shield around, smashing the temple of Bob with a backhanded blow.")
      expect(affs.recklessness).toBeTrue(); is({ "pt Bob: recklessness" })
    end)
  end)
end)
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.contains = oldContains
if not ok then error("test_rwsnb_group.lua stopped early: " .. tostring(err)) end
