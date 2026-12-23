-- The trait plans (misc_scripts/060, v4.7.827) with the real list reader (031) and the real triggers 792, 793 and 812.
-- The rows are OURS: kb/raw/live/2026-12-22_traits.txt.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local ok, err = pcall(function()
  local A = "src_new/scripts/levi_ataxia/levi/ataxia/"
  local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
  local TL = dofile("src_new/tests/trigger_lib.lua")
  local now, sent, said, timers, game
  local OURS = { [20] = "Nimble", [30] = "Fully fit", [40] = "Marksman", [50] = "Lucky", [60] = "Master contemplator", [70] = "Decorated",
    [80] = "Robust", [90] = "In service", [100] = "Clean freak" }
  local LEVELS = { 20, 30, 40, 50, 60, 70, 80, 90, 100 }

  -- trigger_lib has no \s and no lazy +: each real pattern is compared with its text, and a Lua pattern of the same meaning reads the row.
  local ROWS = {
    { "792_Trait_List_Racial.lua", [[^Racial:\s+(.+?)\s*$]], "^Racial:%s+(.-)%s*$" },
    { "793_Trait_List_Level.lua", [[^Level (\d+):\s+(.+?)\s*$]], "^Level (%d+):%s+(.-)%s*$" },
    { "812_Trait_No_Free_Slots.lua", "You have no free trait slots.", "^You have no free trait slots%.$" },
  }
  local function row(text)
    for _, r in ipairs(ROWS) do
      if TL.patterns(TRIG .. r[1])[1].pat ~= r[2] then error("another pattern in " .. r[1]) end
      local a, b = text:match(r[3])
      if a then line, matches = text, { text, a, b }; dofile(TRIG .. r[1]) end
    end
  end
  -- The game: its slots, its grimoire, its answers.
  local function answer(cmd)
    if cmd == "trait list known" then
      if game.silent then return end
      row("Racial:   Child of Ceylon")
      for _, l in ipairs(LEVELS) do if game.slots[l] then row("Level " .. l .. ": " .. game.slots[l] .. "                 ") end end
    elseif cmd == "read grimoire" then
      local function clear()
        game.slots = {}
        if game.placeholder then for _, l in ipairs(LEVELS) do game.slots[l] = game.placeholder end end
      end
      if game.late then tempTimer(game.late, clear) elseif game.resets then clear() end
      if game.onReset then game.onReset() end
      if game.silentAfter then game.silent = true end
    else
      local n = cmd:match("^trait select (.+) confirm$")
      if n then
        if game.refuses == n then return end
        for _, l in ipairs(LEVELS) do if not game.slots[l] or game.slots[l] == game.placeholder then game.slots[l] = n; return end end
        row("You have no free trait slots.")
      end
    end
  end
  local function pass(seconds)
    local stop = now + seconds
    while true do
      local best
      for i, t in ipairs(timers) do if t.at <= stop and (not best or t.at < timers[best].at) then best = i end end
      if not best then break end
      local t = table.remove(timers, best)
      now = math.max(now, t.at); t.fn()
    end
    now = stop
  end
  local function load()
    traitPlans = nil
    dofile(A .. "misc_scripts/031_Traits.lua"); dofile(A .. "misc_scripts/060_Trait_Plans.lua")
  end
  local function reset(class, slots)
    now, sent, said, timers = 100000, {}, {}, {}
    game = { slots = {}, resets = true }
    for l, n in pairs(slots or OURS) do game.slots[l] = n end
    getEpoch = function() return now end
    tempTimer = function(s, fn) timers[#timers + 1] = { at = now + s, fn = fn }; return fn end
    killTimer = function(id) for i, t in ipairs(timers) do if t.fn == id then table.remove(timers, i) return true end end end
    send = function(cmd) sent[#sent + 1] = cmd; answer(cmd) end
    leviEcho = function(_, s) said[#said + 1] = (s:gsub("<[%w_]+>", "")) end
    ataxiaEcho = function(s) said[#said + 1] = (s:gsub("<[%w_]+>", "")) end
    ataxia_saveSettings = function() end
    ataxia, ataxiaTemp, ataxiaBasher, bashStats, ataxiaFight = { settings = {} }, {}, { enabled = false }, {}, nil
    gmcp = { Char = { Status = { class = class or "Runewarden" }, Vitals = { bal = "1", eq = "1", hp = "5000" } } }
    ataxia_isMaintainer = function() return game.player == nil end
    load(); send("trait list known"); pass(1); sent, said = {}, {}
  end
  local function heard(text) return table.concat(said, " | "):find(text, 1, true) ~= nil end
  local function count(cmd) local n = 0 for _, c in ipairs(sent) do if c == cmd then n = n + 1 end end return n end
  local function set(t) return t and table.concat(t, ",") end
  local T = function() return traitPlans end

  describe("what a class wants", function()
    it("the slots are read, and the Runewarden's PvP set changes one trait", function()
      reset(); expect(set(T().current())).toBe("nimble,lucky,robust")
      expect(set(T().want("Runewarden", "hunt"))).toBe("nimble,lucky,robust")
      expect(set(T().want("Runewarden", "pvp"))).toBe("nimble,health inspector,robust")
    end)
    it("the maintainer's pairs, and what is derived from one of them", function()
      reset()
      expect(set(T().want("Magi", "pvp"))).toBe("quick-witted,health inspector,brilliance")
      expect(set(T().want("Pariah", "pvp"))).toBe("nimble,health inspector,brilliance")
      expect(set(T().want("Blademaster", "pvp"))).toBe("nimble,lucky,health inspector")
      expect(set(T().want("Psion", "hunt"))).toBe("nimble,mind warden,lucky")
    end)
    it("a class with no row: what it has now, and only one trait changes", function()
      reset("Serpent"); expect(set(T().want("Serpent", "pvp"))).toBe("nimble,health inspector,robust")
      expect(set(T().want("Serpent", "hunt"))).toBe("nimble,lucky,robust")
      ataxia.settings.traits = nil; expect(T().want("Serpent", "pvp")).toBeNil()
    end)
    it("your own set wins; a set that the game does not allow is refused", function()
      reset(); T().command("set pvp quick-witted, health inspector, robust"); expect(set(T().want("Runewarden", "pvp"))).toBe("quick-witted,health inspector,robust")
      T().command("set pvp nimble, quick-witted, robust"); expect(heard("does not allow nimble and quick-witted")).toBeTrue()
      T().command("set pvp nimble, lucky, marksman"); expect(heard("'marksman' is not a major trait")).toBeTrue()
      T().command("set pvp nimble, lucky"); expect(heard("three major traits")).toBeTrue()
      expect(set(T().want("Runewarden", "pvp"))).toBe("quick-witted,health inspector,robust")
    end)
  end)

  describe("the change", function()
    it("read, reset, every slot filled again, read: DONE, and the minor traits are the same", function()
      reset(); T().command("go pvp"); pass(20)
      expect(count("read grimoire")).toBe(1); expect(heard("DONE -- traits for PvP: nimble, health inspector, robust")).toBeTrue()
      for _, l in ipairs({ 30, 40, 60, 70, 90, 100 }) do expect(game.slots[l]).toBe(OURS[l]:lower()) end
      expect(game.slots[50]).toBe("health inspector"); expect(ataxia_assessFree()).toBeTrue()
      expect(heard("UNFINISHED")).toBeFalse()
      expect(T().running()).toBeFalse(); expect(T().autoOn()).toBeTrue(); expect(T().grimoireLeft() > 7000).toBeTrue()
    end)
    it("the set is right already: no reset", function()
      reset(); T().command("go hunt"); pass(20); expect(count("read grimoire")).toBe(0); expect(heard("READY")).toBeTrue()
    end)
    it("the grimoire refuses: nothing is selected, and automatic rests", function()
      reset(); ataxia.settings.traitPlans = { proven = true }; game.resets = false; T().command("go pvp"); pass(20)
      expect(heard("NOT RESET")).toBeTrue(); expect(#sent).toBe(4); expect(T().autoOn()).toBeNil(); expect(T().grimoireLeft()).toBe(0)
    end)
    it("no list after the grimoire: the first select is the test", function()
      reset(); game.resets, game.silentAfter = false, true; T().command("go pvp"); pass(20)
      expect(heard("NOT RESET")).toBeTrue(); expect(count("trait select nimble confirm")).toBe(1); expect(count("trait select robust confirm")).toBe(0)
      reset(); game.silentAfter = true; T().command("go pvp"); pass(20)
      expect(game.slots[50]).toBe("health inspector"); expect(heard("NOT SURE")).toBeTrue(); expect(T().autoOn()).toBeNil()
    end)
    it("a trait that does not go in is tried once more, then named", function()
      reset(); game.refuses = "health inspector"; T().command("go pvp"); pass(30)
      expect(count("trait select health inspector confirm")).toBe(2); expect(heard("MISSING after the reset: health inspector")).toBeTrue()
      expect(T().autoOn()).toBeNil()
    end)
    it("no answer to the first reading: nothing is reset", function()
      reset(); game.silent = true; T().command("go pvp"); pass(20); expect(count("read grimoire")).toBe(0); expect(heard("HOLD")).toBeTrue()
    end)
    it("an empty major slot: no reset is spent", function()
      reset(nil, { [20] = "Nimble", [30] = "Marksman", [50] = "Lucky" }); T().command("go pvp"); pass(20); expect(count("read grimoire")).toBe(0)
      expect(heard("a major slot is empty")).toBeTrue()
    end)
    it("held: tower, basher, a blow, off balance, a fight, dead, Dragon, the grimoire's 2 hours", function()
      for _, f in ipairs({
        function() ataxiaBasher.inMnemosyne = true end, function() ataxiaBasher.enabled = true end,
        function() bashStats.lastIncomingAt = now - 3 end, function() bashStats.lastDamageAt = now - 3 end, function() ataxiaTemp.playerHitAt = now - 3 end,
        function() gmcp.Char.Vitals.bal = "0" end, function() gmcp.Char.Vitals.hp = "0" end,
        function() ataxiaFight = { isRecording = function() return true end } end,
        function() gmcp.Char.Status.class = "Black Dragon" end, function() ataxia.settings.traitPlans = { resetAt = now - 3600 } end,
      }) do
        reset(); f(); T().command("go pvp"); pass(20); expect(#sent).toBe(0); expect(heard("HOLD")).toBeTrue()
      end
    end)
  end)

  describe("between the reset and the last select, nothing is lost", function()
    local function whole(major)
      for _, l in ipairs(LEVELS) do if l ~= 50 and game.slots[l]:lower() ~= OURS[l]:lower() then return "level " .. l .. " is " .. game.slots[l] end end
      return game.slots[50]:lower() == major and "whole" or "level 50 is " .. game.slots[50]
    end
    it("rows for the empty slots, in the words of CLASS LIST or others", function()
      for _, word in ipairs({ "(Empty)", "None", "Not selected", "Choose one" }) do
        reset(); game.placeholder = word; T().command("go pvp"); pass(30)
        expect(heard("NOT RESET")).toBeFalse(); expect(whole("health inspector")).toBe("whole"); expect(heard("DONE")).toBeTrue()
      end
      reset(nil, { [20] = "Nimble", [30] = "(Empty)" }); expect(ataxia.settings.traits.slots[30]).toBeNil(); expect(ataxia_hasTrait("(empty)")).toBeFalse()
    end)
    it("the reset comes 3 s late: the second look finds it", function()
      reset(); game.late = 3; T().command("go pvp"); pass(30); expect(whole("health inspector")).toBe("whole"); expect(heard("DONE")).toBeTrue()
      expect(T().pending()).toBeNil()
    end)
    it("it comes after both looks: LEVI looks again by itself, and `traits go` fills with no second reset", function()
      reset(); game.late = 40; T().command("go pvp"); pass(30); expect(heard("NOT RESET")).toBeTrue(); expect(heard("as they were")).toBeFalse()
      pass(60); expect(heard("UNFINISHED")).toBeTrue(); pass(3 * 3600)
      expect(T().owns()).toBeTrue()
      T().command("go"); pass(30); expect(whole("health inspector")).toBe("whole"); expect(count("read grimoire")).toBe(1)
      expect(ataxia.settings.traitPlans.resetAt > 0).toBeTrue(); expect(T().owns()).toBeTrue(); expect(T().pending()).toBeNil()
    end)
    it("Mudlet closes after the reset: the saved traits come back after the next login", function()
      reset(); local saves = 0
      ataxia_saveSettings = function() if ataxia.settings.traitPlans and T().pending() and count("read grimoire") == 0 then saves = saves + 1 end end
      T().command("go pvp"); pass(3); expect(count("read grimoire")).toBe(1); expect(saves).toBe(1)
      timers, ataxiaTemp = {}, {}; load(); said = {}
      ataxia_traitLogin(); pass(20); expect(heard("UNFINISHED")).toBeTrue(); expect(T().command("go")).toBeTrue(); pass(30)
      expect(whole("health inspector")).toBe("whole"); expect(count("read grimoire")).toBe(1)
    end)
    it("the same for another player, whose set is derived from the saved traits, and with rows for the empty slots", function()
      for _, word in ipairs({ false, "Choose one" }) do
        reset(); game.player, game.placeholder = "another", word or nil; T().command("go pvp"); pass(3)
        timers, ataxiaTemp = {}, {}; load(); send("trait list known"); pass(1); T().command("go"); pass(30)
        expect(whole("health inspector")).toBe("whole"); expect(count("read grimoire")).toBe(1)
      end
    end)
    it("UNFINISHED is said once; the wade and the end of a fight fill the slots too", function()
      reset(); game.refuses = "marksman"; T().command("go pvp"); pass(30); game.refuses = nil; ataxia.settings.traitPlans.proven = true
      send("trait list known"); pass(1); send("trait list known"); pass(1)
      local n = 0; for _, s in ipairs(said) do if s:find("UNFINISHED", 1, true) then n = n + 1 end end; expect(n).toBe(1)
      expect(T().needs("pvp")).toBeTrue(); expect(T().onFightEnd()).toBeTrue()
      pass(120); expect(count("read grimoire")).toBe(1); expect(ataxia_hasTrait("marksman")).toBeTrue(); expect(T().needs("pvp")).toBeFalse()
    end)
    it("a late reset, then `gowade`: the empty slots are filled in the cooldown of the refusal", function()
      reset(); ataxia.settings.traitPlans = { proven = true }; game.late = 40; T().command("go pvp"); pass(100); expect(heard("NOT RESET")).toBeTrue()
      expect(T().needs("hunt")).toBeTrue(); expect(T().auto("hunt", 10)).toBeTrue(); pass(30)
      expect(whole("lucky")).toBe("whole"); expect(count("read grimoire")).toBe(1)
    end)
    it("filled by hand in the meantime: no second reset inside the 2 hours", function()
      reset(); T().command("go pvp"); pass(3); timers, ataxiaTemp = {}, {}; load(); send("trait list known"); pass(1)
      ataxia.settings.traitPlans.resetAt = now; for l, name in pairs(OURS) do game.slots[l] = name end
      T().command("go pvp"); pass(30); expect(count("read grimoire")).toBe(1); expect(heard("the grimoire is not ready yet")).toBeTrue()
    end)
    it("the saved traits do not count for another class's list", function()
      reset(); ataxia.settings.traitPlans = { pending = { Runewarden = { act = "pvp", at = now, slots = ataxia.settings.traits.slots } } }
      ataxia.settings.traits = { list = {}, slots = {}, class = "Magi", at = now }; expect(T().owns()).toBeFalse()
      ataxia.settings.traits.class = "Runewarden"; expect(T().owns()).toBeTrue()
    end)
    it("the class changes while a list comes in: a full list of the other class ends nothing", function()
      reset("Magi"); local all = {}; for l, n in pairs(OURS) do all[l] = n:lower() end
      ataxia.settings.traitPlans = { pending = { Runewarden = { act = "pvp", at = now, slots = all } } }
      send("trait list known"); gmcp.Char.Status.class = "Runewarden"; pass(1); expect(T().pending() ~= nil).toBeTrue()
    end)
    it("a record that names a trait twice: nothing to select, and it ends", function()
      reset(); game.slots[100] = nil; local all = {}; for l, n in pairs(OURS) do all[l] = n:lower() end; all[100] = "marksman"
      ataxia.settings.traitPlans = { pending = { Runewarden = { act = "hunt", at = now, slots = all } } }
      T().command("go hunt"); pass(20); expect(heard("READY")).toBeTrue(); expect(T().pending()).toBeNil(); expect(#sent).toBe(1)
    end)
    it("a full list ends the record: slots that are emptied by hand weeks later stay as the player wants", function()
      reset(); T().command("go pvp"); pass(3); timers, ataxiaTemp = {}, {}; load(); send("trait list known"); pass(1)
      expect(T().pending() ~= nil).toBeTrue()
      for l, name in pairs(OURS) do game.slots[l] = name end; send("trait list known"); pass(1); expect(T().pending()).toBeNil()
      ataxia.settings.traitPlans.proven = true; now = now + 30 * 86400; game.slots = {}; sent = {}; send("trait list known"); pass(1)
      T().auto("hunt"); pass(30); expect(count("trait select nimble confirm")).toBe(0)
    end)
    it("the reset never came: the record goes with the first full list after 10 minutes, not before", function()
      reset(); game.resets = false; T().command("go pvp"); pass(120); expect(count("trait list known")).toBe(4); expect(T().pending() ~= nil).toBeTrue()
      pass(600); send("trait list known"); pass(1); expect(T().pending()).toBeNil()
    end)
    it("filled by hand and not read yet: `traits go` reads it, forgets the record and says READY", function()
      reset(); T().command("go pvp"); pass(3); timers, ataxiaTemp = {}, {}; load(); send("trait list known"); pass(1)
      for l, name in pairs(OURS) do game.slots[l] = name end; game.slots[50] = "Health inspector"
      T().command("go pvp"); pass(2.2); expect(heard("READY")).toBeTrue(); expect(T().pending()).toBeNil()
    end)
    it("the disk refuses the record: nothing is reset, and nothing hangs", function()
      reset(); T().command("go pvp"); ataxia_saveSettings = function() if T().running() and T().pending() then error("disk") end end; pass(2.1)
      expect(count("read grimoire")).toBe(0); expect(heard("could not be saved")).toBeTrue(); expect(T().running()).toBeFalse()
    end)
    it("a change in another class in the meantime keeps the record of the first, and does not take the grimoire for ready", function()
      reset(); local magi = {}; for _, l in ipairs(LEVELS) do magi[l] = "Magi " .. l end
      magi[20], magi[50], magi[80] = "Quick-witted", "Lucky", "Brilliance"
      local runie; game.onReset = function() runie, game.slots, game.resets = game.slots, magi, false; gmcp.Char.Status.class = "Magi" end
      T().command("go pvp"); pass(10); game.onReset = nil; send("trait list known"); pass(1)
      T().command("go pvp"); pass(80); expect(count("read grimoire")).toBe(1); expect(T().grimoireLeft() > 7000).toBeTrue()
      ataxia.settings.traitPlans.resetAt = nil; T().command("go pvp"); pass(80); expect(count("read grimoire")).toBe(2); expect(T().pending() ~= nil).toBeTrue()
      gmcp.Char.Status.class, game.slots = "Runewarden", runie; send("trait list known"); pass(1); expect(heard("UNFINISHED")).toBeTrue()
      T().command("go"); pass(30); expect(whole("health inspector")).toBe("whole")
    end)
    it("the class changes in the middle: no select for the new class, and the old class is filled later", function()
      reset(); local magi = {}; for _, l in ipairs(LEVELS) do magi[l] = "Magi " .. l end
      local runie; game.onReset = function() runie, game.slots = game.slots, magi; gmcp.Char.Status.class = "Magi" end
      T().command("go pvp"); pass(30); expect(heard("STOPPED -- you are Magi now")).toBeTrue(); expect(sent[#sent]).toBe("read grimoire")
      expect(T().pending()).toBeNil(); expect(T().running()).toBeFalse()
      gmcp.Char.Status.class, game.slots, game.onReset = "Runewarden", runie, nil; send("trait list known"); pass(1); T().command("go"); pass(30)
      expect(whole("health inspector")).toBe("whole"); expect(count("read grimoire")).toBe(1)
    end)
    it("the armour swap stays out while a change runs", function()
      reset(); T().command("go pvp"); pass(4.5); expect(T().current()).toBeNil(); expect(T().owns()).toBeTrue()
      reset(nil, { [20] = "Nimble", [50] = "Lucky" }); expect(T().owns()).toBeFalse()
    end)
    it("a refusal that comes late starts no cooldown", function()
      reset(); game.resets, game.silentAfter = false, true
      local real = row; row = function(text) if text:find("no free") then tempTimer(1.8, function() real(text) end) else real(text) end end
      T().command("go pvp"); pass(6); game.silent = false; pass(30); row = real
      expect(heard("NOT RESET")).toBeTrue(); expect(T().grimoireLeft()).toBe(0)
    end)
    it("one trait stays out: `traits go` tries it again without a reset", function()
      reset(); game.refuses = "marksman"; T().command("go pvp"); pass(30); expect(heard("MISSING after the reset: marksman")).toBeTrue()
      game.refuses = nil; T().command("go"); pass(30); expect(count("read grimoire")).toBe(1); expect(heard("DONE")).toBeTrue()
      expect(ataxia_hasTrait("marksman")).toBeTrue()
    end)
    it("a grimoire of 12 hours: `traits cooldown 12`", function()
      reset(); ataxia.settings.traitPlans = { resetAt = now - 3 * 3600, refusedAt = now }; expect(T().grimoireLeft()).toBe(0)
      T().command("cooldown 12"); expect(T().grimoireLeft()).toBe(9 * 3600); expect(ataxia.settings.traitPlans.refusedAt).toBeNil()
      T().command("cooldown 0"); expect(T().grimoireLeft()).toBe(9 * 3600)
    end)
    it("another player's set comes from their own traits, not from the maintainer's", function()
      reset(nil, { [20] = "Quick-witted", [50] = "Lucky", [80] = "Agile" }); game.player = "another"
      expect(set(T().want("Runewarden", "hunt"))).toBe("quick-witted,lucky,agile"); expect(set(T().want("Runewarden", "pvp"))).toBe("quick-witted,health inspector,agile")
      expect(T().auto("hunt")).toBeFalse(); expect(#said).toBe(0)
    end)
  end)

  describe("automatic", function()
    it("not before the first change is proven: said once a session", function()
      reset(); expect(T().auto("pvp")).toBeFalse(); expect(T().auto("pvp")).toBeFalse(); expect(#sent).toBe(0); expect(#said).toBe(1)
      expect(heard("the first change is yours to start")).toBeTrue()
    end)
    it("after a fight with a player: when 60 s passed without a blow", function()
      reset(); ataxia.settings.traitPlans = { proven = true }; ataxiaTemp.playerHitAt = now
      expect(T().onFightEnd()).toBeTrue(); pass(45); expect(count("read grimoire")).toBe(0)
      pass(60); expect(count("read grimoire")).toBe(1); pass(20); expect(ataxia_assessFree()).toBeTrue()
    end)
    it("a hunt starts, or `traits auto off`: the wait ends", function()
      reset(); ataxia.settings.traitPlans = { proven = true }; ataxiaTemp.playerHitAt = now; T().onFightEnd(); ataxiaBasher.enabled = true; pass(40)
      ataxiaBasher.enabled = false; pass(300); expect(#sent).toBe(0)
      reset(); ataxia.settings.traitPlans = { proven = true }; T().command("auto off"); expect(T().onFightEnd()).toBeFalse(); pass(300); expect(#sent).toBe(0)
    end)
    it("the set is right: no words and no commands", function()
      reset(); ataxia.settings.traitPlans = { proven = true }; expect(T().auto("hunt")).toBeFalse(); expect(#said).toBe(0); expect(T().needs("hunt")).toBeFalse()
      expect(T().needs("pvp")).toBeTrue()
    end)
  end)

  describe("the list of another class", function()
    it("says nothing for this one, and is read again", function()
      reset(nil, { [20] = "Nimble", [50] = "Health inspector", [80] = "Robust" }); expect(ataxia_assessFree()).toBeTrue()
      gmcp.Char.Status.class = "Magi"; expect(ataxia_assessFree()).toBeFalse()
      T().onClass(); pass(5); expect(count("trait list known")).toBe(1); expect(ataxia_assessFree()).toBeTrue()
    end)
    it("the armour swap leaves the traits alone when the slots are full", function()
      reset(); expect(T().owns()).toBeTrue(); gmcp.Char.Status.class = "Magi"; expect(T().owns()).toBeFalse()
      reset(); ataxia.settings.traits = nil; expect(T().owns()).toBeFalse()
    end)
  end)
end)
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error("test_trait_plans_2026_12_22.lua stopped early: " .. tostring(err)) end
