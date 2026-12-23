--- test_serpent_auto_evade.lua -- the Serpent evades when 2 players hit us within 3 s (2026-11-11)
--
-- The user's rules: 2 attackers within 3 seconds; out the way we came, else a random exit; only with
-- balance and not paralysed, webbed or entangled. Loads the REAL serpent/003 and feeds it through
-- the REAL classDetect.noteHit path (class_detect/001), as the class-grab triggers do.
-- One shared Lua state: every global is restored at the end.

local before = {}
for k, v in pairs(_G) do before[k] = v end

local mock = require("mock_mudlet")

local clock, sent = 1000, {}
getEpoch = function() return clock end
send = function(s) sent[#sent + 1] = s end
cecho = function() end

serpent = nil
ataxia = { afflictions = {}, settings = {} }
ataxiaTemp = {}
ataxiaBasher = { enabled = false }

local function room(num, exits)
  gmcp.Room = { Info = { num = num, exits = exits } }
  raiseEvent("gmcp.Room.Info")
end

local function reset()
  gmcp = { Char = { Status = { class = "Serpent" }, Vitals = { bal = "1" } } }
  ataxia.afflictions = {}
  ataxiaBasher.enabled = false
  sent = {}
  clock = clock + 100
  if serpent and serpent.evade then
    local E = serpent.evade
    E.hits, E.sentAt, E.cameFrom, E.arrivedByEvade, E.roomNum, E.partyNoted = {}, nil, nil, false, nil, nil
    serpent.config.autoEvade = true
  end
end

local loadErr
reset()
local okLoad, e1 = pcall(dofile, "src_new/scripts/levi_ataxia/levi/levi_scripts/serpent/003_Auto_Evade.lua")
if not okLoad then loadErr = tostring(e1) end

local function hit(name) line = "A blow from " .. name .. " strikes you."; serpent.evadeOnHit(name) end

local okRun, err = pcall(function()
  describe("serpent auto-evade", function()
    it("loads", function() if loadErr then error(loadErr) end end)

    it("one attacker: no evade", function()
      reset(); room(1, { n = 2, s = 3 }); hit("Akri"); hit("Akri")
      expect(#sent).toBe(0)
    end)

    it("two attackers within 3 s: evade out the way we came", function()
      reset(); room(3, { n = 1 }); room(1, { n = 2, s = 3, e = 4 })
      hit("Akri"); clock = clock + 2; hit("Mizik")
      expect(sent[1]).toBe("evade s")
      expect(#sent).toBe(1)
    end)

    it("two attackers while our EXECUTE runs: the evade goes, the hold ends, and the line says so", function()
      reset(); room(3, { n = 1 }); room(1, { n = 2, s = 3 })
      local said, realC, realE, realS = "", cecho, serpent.executing, serpent.state
      cecho = function(t) said = said .. t end
      serpent.state = { executing = { who = "Claes", at = clock, purge = true } }
      serpent.executing = function() return serpent.state.executing end
      hit("Akri"); hit("Mizik")
      local left = serpent.state.executing
      cecho, serpent.executing, serpent.state = realC, realE, realS
      expect(sent[1]).toBe("purge")                          -- it had waited for the channel
      expect(sent[2]).toBe("evade s")                        -- last: slowed, only the last command happens
      expect(left).toBeNil()
      expect(said:find("The EXECUTE of Claes is given up", 1, true) ~= nil).toBeTrue()
    end)

    it("two hits more than 3 s apart: no evade", function()
      reset(); room(1, { n = 2 }); hit("Akri"); clock = clock + 4; hit("Mizik")
      expect(#sent).toBe(0)
    end)

    it("no way back: a random exit", function()
      reset(); room(1, { n = 2, e = 4 })
      hit("Akri"); hit("Mizik")
      expect(sent[1] == "evade n" or sent[1] == "evade e").toBe(true)
    end)

    -- The pick is random, and one random run can pass by luck: on Windows the first math.random(n)
    -- after a seed is always 1, so this passed locally and failed on CI (Linux). math.random is
    -- replaced here so that every index is tried in turn.
    it("arrived by an auto-evade: not back into the fight, for any random pick", function()
      local realRandom = math.random
      local okPicks, errPicks = pcall(function()
        for pick = 1, 3 do
          math.random = function(n) return math.min(pick, n) end
          reset(); room(3, { n = 1 }); room(1, { n = 2, s = 3 })
          hit("Akri"); hit("Mizik")
          expect(sent[1]).toBe("evade s")
          clock = clock + 1; room(3, { n = 1, w = 5, e = 6 })
          sent = {}
          hit("Akri"); hit("Mizik")
          expect(sent[1] == "evade w" or sent[1] == "evade e").toBe(true)
        end
      end)
      math.random = realRandom
      if not okPicks then error(errPicks, 0) end
    end)

    it("arrived by an auto-evade, and the way back is the only exit: take it", function()
      reset(); room(3, { n = 1 }); room(1, { s = 3 })
      hit("Akri"); hit("Mizik")
      expect(sent[1]).toBe("evade s")
      clock = clock + 1; room(3, { n = 1 })
      sent = {}
      hit("Akri"); hit("Mizik")
      expect(sent[1]).toBe("evade n")
    end)

    it("hits from the room we left do not count", function()
      reset(); room(1, { n = 2 }); hit("Akri")
      room(2, { s = 1 }); hit("Mizik")
      expect(#sent).toBe(0)
    end)

    it("no balance, paralysis, webbed, entangled, basher on, off, another class: no evade", function()
      local cases = {
        function() gmcp.Char.Vitals.bal = "0" end,
        function() ataxia.afflictions.paralysis = true end,
        function() ataxia.afflictions.webbed = true end,
        function() ataxia.afflictions.entangled = true end,
        function() ataxiaBasher.enabled = true end,
        function() serpent.config.autoEvade = false end,
        function() gmcp.Char.Status.class = "Magi" end,
      }
      for _, set in ipairs(cases) do
        reset(); room(1, { n = 2 }); set(); hit("Akri"); hit("Mizik")
        expect(#sent).toBe(0)
      end
    end)

    it("balance back after two hits: the evade goes then", function()
      reset(); room(1, { n = 2 }); gmcp.Char.Vitals.bal = "0"
      hit("Akri"); hit("Mizik")
      expect(#sent).toBe(0)
      gmcp.Char.Vitals.bal = "1"; raiseEvent("gmcp.Char.Vitals")
      expect(sent[1]).toBe("evade n")
    end)

    it("prone: stand first", function()
      reset(); room(1, { n = 2 }); ataxia.afflictions.prone = true
      hit("Akri"); hit("Mizik")
      expect(sent[1]).toBe("stand")
      expect(sent[2]).toBe("evade n")
    end)

    it("one evade, not one per hit", function()
      reset(); room(1, { n = 2 }); hit("Akri"); hit("Mizik"); hit("Vrox")
      expect(#sent).toBe(1)
    end)

    it("classDetect.noteHit feeds it", function()
      reset(); room(1, { n = 2 })
      classDetect = { state = { hits = {} } }
      dofile("src_new/scripts/levi_ataxia/levi/levi_scripts/class_detect/001_Class_Detect_Engine.lua")
      classDetect.state.hits = {}
      line = "Akri stabs you."; classDetect.noteHit("Akri", "serpent")
      line = "Mizik stabs you."; classDetect.noteHit("Mizik", "serpent")
      expect(sent[#sent]).toBe("evade n")
    end)

    -- 2026-12-18 (survival-first debate v3, "Related fixes"): in a party the group fights on, and an ally's blow is no attacker.
    describe("in a party, and an ally's hit", function()
      local said, realEcho, realParty, realFriend, realName
      local function begin(party)
        said = {}
        -- the real classDetect, loaded by the test above, registered handlers by NAME; the mock's raiseEvent calls only functions
        for _, list in pairs(mock.named_handlers) do
          for k, h in pairs(list) do if type(h) == "string" then list[k] = nil end end
        end
        classDetect = classDetect or {}
        realEcho, realParty, realFriend, realName = leviEcho, classDetect.inParty, ataxia_isFriend, gmcp.Char.Name
        leviEcho = function(tag, text) said[#said + 1] = tag .. "|" .. text end
        classDetect.inParty = function() return party end
      end
      local function finish()
        leviEcho, ataxia_isFriend, classDetect.inParty, gmcp.Char.Name = realEcho, realFriend, realParty, realName
      end
      local function run(f, party)
        reset(); begin(party)
        local ok, e = pcall(f)
        finish()
        if not ok then error(e, 0) end
      end

      it("in a party: no evade, ONE line with the reason for the room", function()
        run(function()
          room(1, { n = 2 }); hit("Akri"); hit("Mizik"); hit("Vrox"); gmcp.Char.Vitals.bal = "1"; raiseEvent("gmcp.Char.Vitals")
          expect(#sent).toBe(0)
          expect(#said).toBe(1)
          expect(said[1]:find("in a party", 1, true) ~= nil).toBeTrue()
          expect(said[1]:find("^serpent|") ~= nil).toBeTrue()
          expect(said[1]:match("^[\1-\127]*$") ~= nil).toBeTrue()
          -- another room: the line comes once more
          clock = clock + 1; room(2, { s = 1, n = 5 }); hit("Akri"); hit("Mizik")
          expect(#said).toBe(2)
          expect(#sent).toBe(0)
        end, true)
      end)

      it("a party that the channel list still names, but only our attackers are here: the evade goes", function()
        local here = ataxia.playersHere
        run(function()
          ataxia.playersHere = { "Ann", "Bob" }
          expect(classDetect.groupHere({ "ann", "bob" })).toBeFalse()
          ataxia.playersHere = { "Ann", "Bob", "Cid" }
          expect(classDetect.groupHere({ "ann", "bob" })).toBeTrue()
          ataxia.playersHere = nil
          expect(classDetect.groupHere({ "ann", "bob" })).toBeTrue()
        end, true)
        ataxia.playersHere = here
      end)

      it("not in a party: the evade goes and nothing is said about a party", function()
        run(function()
          room(1, { n = 2 }); hit("Akri"); hit("Mizik")
          expect(sent[1]).toBe("evade n")
          expect(#said).toBe(0)
        end, false)
      end)

      it("in a party but with no balance: no line (the guard did not stop an evade that would have gone)", function()
        run(function()
          gmcp.Char.Vitals.bal = "0"; room(1, { n = 2 }); hit("Akri"); hit("Mizik")
          expect(#said).toBe(0)
        end, true)
      end)

      it("an ally's hit is no attacker: Akri and an ally do not make two", function()
        run(function()
          ataxia_isFriend = function(n) return n == "Ally" end
          room(1, { n = 2 }); hit("Akri"); hit("Ally")
          expect(#sent).toBe(0)
          hit("Mizik")
          expect(sent[1]).toBe("evade n")
        end, false)
      end)

      it("our own name is no attacker either", function()
        run(function()
          gmcp.Char.Name = { name = "Leviticus" }
          room(1, { n = 2 }); hit("Akri"); hit("leviticus")
          expect(#sent).toBe(0)
        end, false)
      end)
    end)
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
mock.named_handlers["gmcp.Room.Info"] = nil
mock.named_handlers["gmcp.Char.Vitals"] = nil
if not okRun then error(err) end
