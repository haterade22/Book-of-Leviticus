-- test_party_one_line.lua -- one party line for one hit (the maintainer, 2026-12-21: "So we hit with Asthma/Paralysis so it should be
-- Titonus: paralysis and asthma"). The real files: ataxia/016 (the call), ataxia/017 (the DSL relay), mage/004, the triggers of the
-- slice (156), the spine smash (231), the rune lines (194, 233, 012), the reader of a groupmate's call (426).

require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local A = "src_new/scripts/levi_ataxia/levi/ataxia/"
local T = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
dofile(A .. "016_Targeting_Functions.lua")

local function body(path)
  local fh = assert(io.open(path, "r"))
  local src = fh:read("*a"); fh:close()
  return assert((loadstring or load)(src:match("%]%]%-%-\r?\n(.*)$")))
end
-- Fire a trigger file on a line: a pattern must match it, and its captures are what the body reads.
local function fire(path, text)
  assert(TL.isLive(T .. path), "the trigger is off: " .. path)
  local m = TL.captures(TL.patterns(T .. path), text)
  if not m then return false end
  line, matches = text, m
  body(T .. path)()
  return true
end

local sent, timers, given, now, said
send = function(s) sent[#sent + 1] = s end
tempTimer = function(s, f) timers[#timers + 1] = { s = s, f = f }; return #timers end
killTimer = function() return true end
getEpoch = function() return now end
tarAffed = function(...) for _, a in ipairs({ ... }) do given[#given + 1] = a; tAffs[a] = true end end
haveAff = function(a) return tAffs[a] == true end
isTargeted = function(n) return type(n) == "string" and n:lower() == tostring(target):lower() end
ataxiaEcho = function(s) said[#said + 1] = s end
moveCursor, moveCursorEnd, getLineNumber = function() end, function() end, function() return 1 end

local function reset(tgt)
  sent, timers, given, said, now = {}, {}, {}, {}, 100
  target, partyrelay, tAffs = tgt or "Titonus", true, {}
  ataxia = { settings = {}, afflictions = {}, vitals = {} }
  ataxiaTemp = {}
  ataxiaBasher = { enabled = false }
  ataxiaGroupLock = nil
  ataxia_venomToAff = function(w) return ({ kalmia = "asthma", curare = "paralysis" })[w] or w end
  venom_to_aff = function() error("venom_to_aff turns asthma back into kalmia: not for a call") end
  gmcp = { Char = { Status = { class = "Infernal" } } }
end
local function flush()
  local list = timers; timers = {}
  for _, t in ipairs(list) do t.f() end
end
local function all() return table.concat(sent, "|") end

local ok, err = pcall(function()
  describe("one party line for one hit", function()
    it("the slice and the spine smash of one combination: Titonus: paralysis and asthma", function()
      reset()
      saffliction = "asthma"
      body(T .. "156_SnB_slice_no_limb_-_Levi.lua")()
      body(T .. "231_Smash_Mid.lua")()
      expect(#sent).toBe(0)
      expect(#timers).toBe(1)
      expect(timers[1].s <= 0.2).toBeTrue()
      flush()
      expect(all()).toBe("pt Titonus: paralysis and asthma")
    end)

    it("one affliction is one word; the next hit is its own line", function()
      reset()
      ataxia_partyAffs("Titonus", "paralysis"); flush()
      ataxia_partyAffs("Titonus", "paralysis"); flush()
      expect(all()).toBe("pt Titonus: paralysis|pt Titonus: paralysis")
    end)

    it("three: spaces and one 'and', the order of the hit with paralysis first, a word said once", function()
      reset()
      ataxia_partyAffs("Titonus", "Weariness Asthma")
      ataxia_partyAffs("titonus", "asthma curare")
      flush()
      expect(all()).toBe("pt Titonus: paralysis weariness and asthma")
    end)

    it("a venom is said as its affliction; 'unknown' and nothing are not said", function()
      reset()
      ataxia_partyAffs("Titonus", "kalmia depression")
      ataxia_partyAffs("Titonus", "unknown"); ataxia_partyAffs("Titonus", nil); ataxia_partyAffs(nil, "asthma")
      flush()
      expect(all()).toBe("pt Titonus: asthma and depression")
      sent = {}
      expect(ataxia_partyAffs("Titonus", "unknown")).toBeFalse()
      expect(#timers).toBe(0)
    end)

    it("a count stays with its fracture, and 'stripped' with its defence", function()
      reset()
      ataxia_partyAffs("Titonus", "paralysis 3 wristfractures"); ataxia_partyAffs("Titonus", "deafness stripped")
      flush()
      expect(all()).toBe("pt Titonus: paralysis 3 wristfractures and deafness stripped")
    end)

    it("two people are two lines", function()
      reset()
      ataxia_partyAffs("Titonus", "asthma"); ataxia_partyAffs("Layta", "prone")
      flush()
      expect(all()).toBe("pt Titonus: asthma|pt Layta: prone")
    end)

    it("a target we killed with that hit gets no call, and aeon none", function()
      reset()
      ataxia_partyAffs("Khalayx", "sensitivity dizziness"); ataxia_partyAffsForget("Khalayx"); flush()
      expect(#sent).toBe(0)
      ataxia_partyAffs("Titonus", "asthma"); ataxia.afflictions.aeon = true; flush()
      expect(#sent).toBe(0)
    end)

    it("a lost timer does not hold the calls for ever", function()
      reset()
      ataxia_partyAffs("Titonus", "asthma"); timers = {}
      now = now + 5
      ataxia_partyAffs("Titonus", "prone"); flush()
      expect(all()).toBe("pt Titonus: prone")
    end)

    it("the DSL relay: both hits in one line, and a first hit alone is called too", function()
      reset()
      local src = io.open(A .. "017_Affliction_Management.lua", "r"):read("*a")
      local fn = src:match("(function dslPartyRelay%(affStr%).-\nend)")
      assert((loadstring or load)(fn))()
      ataxiaTemp.hitCount = 1; dslPartyRelay("asthma")
      ataxiaTemp.hitCount = 2; dslPartyRelay("paralysis")
      flush()
      expect(all()).toBe("pt Titonus: paralysis and asthma")
      sent = {}
      ataxiaTemp.hitCount = 1; dslPartyRelay("asthma"); flush()
      expect(all()).toBe("pt Titonus: asthma")
    end)

    it("no trigger sends an affliction call of its own", function()
      -- An event with other words (PARRYING, Flying!, SHIELD DOWN ...) keeps its own line; these are the affliction words.
      local words = { "paralysis", "asthma", "weariness", "clumsiness", "prone", "impatience", "slickness", "anorexia", "stupidity",
        "nausea", "haemophilia", "epilepsy", "dizziness", "sensitivity", "healthleech", "affstruck", "saffliction" }
      local bad, seen, files = {}, 0, 0
      local h = assert(io.popen('find ' .. T .. ' -name "*.lua" 2>/dev/null || dir /b /s src_new\\triggers\\*.lua 2>nul'))
      local list = h:read("*a"); h:close()
      for f in list:gmatch("[^\r\n]+") do
        local fh = io.open(f, "r") -- nil: a file name the shell prints in another code page
        local s = fh and fh:read("*a") or ""
        if fh then fh:close(); files = files + 1 end
        for l in s:gmatch("[^\n]+") do
          if not l:match("^%s*%-%-") and l:find('send("pt', 1, true) then
            seen = seen + 1
            local call = l:sub(l:find('send("pt', 1, true), -1):lower()
            if not call:find("(stunned)", 1, true) and not call:find("(prone)", 1, true) and not call:find("faded", 1, true) then
              for _, w in ipairs(words) do
                if call:find("%.%. ?\": ?" .. w) or call:find("%.%. ?\": ?\" ?%.%. ?" .. w) then bad[#bad + 1] = f .. ": " .. w end
              end
            end
          end
        end
      end
      expect(table.concat(bad, "\n")).toBe("")
      expect(seen > 20 and files > 1000).toBeTrue()
    end)
  end)

  describe("a groupmate's one line is read (trigger 426)", function()
    local got
    local function read(text)
      got = {}
      paAff = function(w) got[#got + 1] = w end
      local known = {}
      for w in ("paralysis asthma weariness prone nausea stupidity"):gmatch("%S+") do known[w] = true end
      ataxia_isCalledAff = function(w) return known[w:lower()] == true end
      return fire("426_Party_Afflictions.lua", text)
    end
    it("X and Y", function()
      reset()
      expect(read('(Party): Layta says, "Titonus: paralysis and asthma."')).toBeTrue()
      expect(table.concat(got, ",")).toBe("paralysis,asthma")
      expect(#said).toBe(0)
    end)
    it("five words and more", function()
      reset()
      expect(read('(Party): Layta says, "Titonus: paralysis asthma weariness nausea and prone."')).toBeTrue()
      expect(table.concat(got, ",")).toBe("paralysis,asthma,weariness,nausea,prone")
    end)
    it("a sentence of the same shape gives nothing", function()
      reset()
      expect(read('(Party): Layta says, "Titonus: wait for the paralysis then go in."')).toBeTrue()
      expect(#got).toBe(0)
      expect(#said).toBe(0)
      expect(read('(Party): Layta says, "Titonus: go in now and kill prone."')).toBeTrue()
      expect(#got).toBe(0)
    end)
    it("our shape with one word the reader does not know: that word is left out, the rest counts", function()
      reset()
      expect(read('(Party): Layta says, "Titonus: paralysis asthma clumsy weariness and nausea."')).toBeTrue()
      expect(table.concat(got, ",")).toBe("paralysis,asthma,weariness,nausea")
      expect(#said).toBe(1)
    end)
  end)

  describe("a venom is called by the name the readers know", function()
    it("delphinium stays delphinium (426 does not read 'sleep'); kalmia is asthma", function()
      reset()
      local keep = ataxia_isCalledAff
      ataxia_venomToAff = function(w) return ({ kalmia = "asthma", delphinium = "sleep" })[w] or w end
      ataxia_isCalledAff = function(w) return w ~= "sleep" end
      ataxia_partyAffs("Titonus", "delphinium kalmia")
      flush()
      ataxia_isCalledAff = keep
      expect(all()).toBe("pt Titonus: delphinium and asthma")
    end)
  end)

  describe("our runes: the attune, the hit (AB RUNELORE, 2026-12-21; our fight log of 2026-12-22)", function()
    local SWORD = "Valafar, a crimson-tinged hellforged longsword"
    -- OURS, fightlogs/2026-12-22_175548_Minkai.log 17:56:00.072 to 17:56:02.182: the attune, the empower, the hit.
    local HIT = "The sleizak rune upon " .. SWORD .. " flashes as you strike Titonus."
    it("the attune and the empower lines give and call nothing", function()
      reset()
      for _, l in ipairs({ SWORD .. " grows warm in your hand as you feel yourself become attuned to the sleizak rune sketched upon it.",
        "The sleizak rune flashes upon " .. SWORD .. " as you channel energy into it.", "The empowerment of the sleizak rune fades." }) do
        for _, f in ipairs({ "194_Sleizak.lua", "double_slash/012_SLEIZAK_RELEASE.lua", "runie_dom/015_TERT_CHARGE.lua" }) do fire(f, l) end
      end
      flush()
      expect(#given).toBe(0)
      expect(#sent).toBe(0)
    end)
    it("the strike line is the HIT: nausea, called once, and no weariness", function()
      reset()
      expect(fire("194_Sleizak.lua", HIT)).toBeTrue()
      fire("runie_dom/015_TERT_CHARGE.lua", HIT)
      flush()
      expect(table.concat(given, ",")).toBe("nausea")
      expect(all()).toBe("pt Titonus: nausea")
    end)
    it("with nausea there it is voyria; on somebody else it is nothing", function()
      reset(); tAffs.nausea = true
      fire("194_Sleizak.lua", HIT); flush()
      expect(table.concat(given, ",")).toBe("voyria")
      expect(all()).toBe("pt Titonus: voyria")
      reset()
      fire("194_Sleizak.lua", (HIT:gsub("Titonus", "Layta"))); flush()
      expect(#given).toBe(0)
      expect(#sent).toBe(0)
    end)
    it("no guess from the inguz line: its effect has a line of its own (233)", function()
      reset()
      fire("194_Sleizak.lua", "The inguz rune upon " .. SWORD .. " flashes as you strike Titonus.")
      expect(#given).toBe(0)
    end)
    it("both sleizak lines within 0.5 s are one hit; the next hit is voyria", function()
      reset()
      local BRIGHT = "The sleizak rune glitters bright upon " .. SWORD .. "."
      fire("194_Sleizak.lua", HIT)
      now = now + 0.4
      expect(fire("double_slash/012_SLEIZAK_RELEASE.lua", BRIGHT)).toBeTrue()
      expect(table.concat(given, ",")).toBe("nausea")
      now = now + 3
      fire("double_slash/012_SLEIZAK_RELEASE.lua", BRIGHT)
      now = now + 0.1
      fire("194_Sleizak.lua", HIT)
      expect(table.concat(given, ",")).toBe("nausea,voyria")
    end)
    it("inguz gives a cracked rib, for any sword", function()
      for _, w in ipairs({ SWORD, "a polished copper sword with an emerald hilt" }) do
        reset()
        expect(fire("233_Cracked_Ribs.lua", "Bones are broken by the might of inguz as " .. w .. " cleaves the flesh of Titonus.")).toBeTrue()
        flush()
        expect(table.concat(given, ",")).toBe("crackedribs")
        expect(all()).toBe("pt Titonus: crackedribs")
      end
    end)
  end)

  describe("the hands and the traits (v@VER@)", function()
    it("the disarm repair names the hands: the runeblade works in the LEFT hand only", function()
      reset()
      ataxia.getWeapon = function() return "longsword441711" end
      ataxia.settings.separator = ";"
      body(T .. "377_Sword_And_Shield_Lost.lua")()
      expect(all()).toBe("wield left longsword441711;wield right shield;grip")
    end)
    it("login reads the traits again even when a list is saved: a trait given up must not keep ASSESS free", function()
      reset()
      local src = io.open(A .. "misc_scripts/031_Traits.lua", "r"):read("*a")
      local fn = src:match("(function ataxia_traitLogin%(%).-\nend)")
      assert((loadstring or load)(fn))()
      ataxia_traitsKnown = function() return true end
      ataxia_traitLogin(); flush()
      expect(all()).toBe("trait list known")
    end)
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
