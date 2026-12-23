--- test_sceptre_gems.lua -- `levi sceptre`: the gems go into the Sceptre of Environments (v4.7.593)
--
-- User (2026-12-03): "That is a lot of gems to put in one by one, I would like to automate this".
-- The list, the insert line and the 249 gems are OURS: kb/raw/live/sceptre_gems_2026-12-03.txt. The rules are
-- kb/raw/help/19.25.6_environment-sceptre.txt: powers at 1, 3 and 6 gems, and an insert is irreversible.
-- The answer to SCEPTRE UNATTUNE is not captured: the game below MODELS it two ways (the gem keeps its number,
-- or a new gem comes) and one refusal.

local mock = require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local INFO, INSERTED = TRIG .. "808_Sceptre_Info.lua", TRIG .. "809_Sceptre_Gem_Inserted.lua"
local ALIAS = "src_new/aliases/levi_ataxia/for_levi/levi_062424/205_Sceptre_Gems.lua"

local ok, err = pcall(function()

local TL = dofile("src_new/tests/trigger_lib.lua")
local PATS = { [INFO] = TL.patterns(INFO), [INSERTED] = TL.patterns(INSERTED) }

-- The evidence file: the SCEPTRE INFO rows and the gems.
local LIST, GEMS, INSERT_LINE = {}, {}, nil
for l in io.lines("kb/raw/live/sceptre_gems_2026-12-03.txt") do
  l = l:gsub("\r$", "")
  local id, name = l:match("^(%d+)  (a scintillating gem .+)$")
  if id then GEMS[#GEMS + 1] = { id = id, name = name }
  elseif l:find("^You insert ") then INSERT_LINE = l
  elseif l:find("^Environment  ") or (#LIST > 0 and #GEMS == 0 and l ~= "" and not l:find("^%-%-%- ")) then
    LIST[#LIST + 1] = l
  end
end

local sent, pending, out, links, timers, handler, held, sceptre, game

-- One game line through the real triggers.
local function gameLine(l)
  for _, file in ipairs({ INFO, INSERTED }) do
    local m = TL.captures(PATS[file], l)
    if m then line, matches = l, m; dofile(file) end
  end
end

local function world()
  mock.reset()
  sent, pending, out, links, timers = {}, {}, {}, {}, {}
  held, sceptre = {}, {}
  for i, g in ipairs(GEMS) do held[i] = { id = g.id, name = g.name } end
  game = { list = LIST, unattune = "same", answer = true }
  ataxia = { vitals = { hpp = 100 }, denizensHere = {}, mnemosyne = { explore = { on = false } } }
  ataxiaBasher = { enabled = false }
  ataxiaTemp, ataxiaSceptre = {}, nil
  gmcp = { Char = { Items = {} } }
  ataxiaEcho = function(s) out[#out + 1] = s .. "\n" end
  cecho = function(s) out[#out + 1] = s end
  cechoLink = function(s, code) out[#out + 1] = s; links[#links + 1] = { text = s, code = code } end
  send = function(s) sent[#sent + 1] = s; pending[#pending + 1] = s end
  sendGMCP = function(s) pending[#pending + 1] = "gmcp " .. s end
  tempTimer = function(t, f) timers[#timers + 1] = { t = t, f = f } return #timers end
  killTimer = function(id) if timers[id] then timers[id].dead = true end end
  tempRegexTrigger = function(p) game.more = p return 99 end
  killTrigger = function(id) if id == 99 then game.more = nil end end
  registerAnonymousEventHandler = function(_, f) handler = f return 1 end
  dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/046_Sceptre_Gems.lua")
end

local function find(id)
  for i, g in ipairs(held) do if g.id == id then return i, g end end
end

-- The game: answers everything that was sent, until nothing more comes.
local function play(max)
  local n = 0
  while #pending > 0 and n < (max or 10000) do
    n = n + 1
    local c = table.remove(pending, 1)
    if c == "sceptre info" then
      for _, l in ipairs(game.list) do gameLine(l) end
    elseif c == "gmcp Char.Items.Inv" then
      local items = { { id = "1", name = "a gem of cloaking" }, { id = "2", name = "a Gem of Rapid Transmutation" },
        { id = "3", name = "a sceptre of environments" } }
      for _, g in ipairs(held) do items[#items + 1] = { id = g.id, name = g.name } end
      gmcp.Char.Items.List = { location = "inv", items = items }
      handler()
    elseif game.onSend and game.onSend(c) then
      -- handled by the test's own game
    elseif game.answer then
      local id, env = c:match("^queue add free sceptre insert (%d+) ?(.*)$")
      local i, g = find(id)
      if g then
        table.remove(held, i)
        local e = g.name:match(" of the (.+)$") or env
        e = e:lower()
        sceptre[e] = (sceptre[e] or 0) + 1
        gameLine((INSERT_LINE:gsub("a scintillating gem of the River", g.name)))
      end
      id = c:match("^queue add free sceptre unattune (%d+)$")
      i, g = find(id)
      if g and game.unattune == "same" then g.name = "a scintillating gem"
      elseif g and game.unattune == "new" then
        table.remove(held, i)
        held[#held + 1] = { id = tostring(900000 + #held), name = "a scintillating gem" }
      end
    end
  end
  return n
end

-- Fire the timers that still live (an UNATTUNE looks at the inventory after a while).
local function fire(t)
  local all = timers
  for i = 1, #all do
    if all[i].t == t and not all[i].dead then all[i].dead = true; all[i].f() end
  end
end
local function playOn()
  for _ = 1, 400 do
    play()
    if not ataxiaTemp.sceptreJob then return end
    local live
    for _, x in ipairs(timers) do if x.t == 2 and not x.dead then live = true end end
    if not live then return end
    fire(2)
  end
end

local function alias(verb) matches = { "", verb or "" }; dofile(ALIAS) end
local function screen() return table.concat(out) end
local function said(s) return screen():find(s, 1, true) ~= nil end
local function count(part)
  local n = 0
  for _, s in ipairs(sent) do if s:find(part, 1, true) then n = n + 1 end end
  return n
end

describe("sceptre: the evidence file", function()
  it("has 37 environments and 249 gems", function()
    expect(#LIST).toBe(40)  -- the heading, two rows of dashes, 37 environments
    expect(#GEMS).toBe(249)
  end)
  it("the insert line of the longest environment still matches its first row", function()
    local long = INSERT_LINE:gsub("River", "Constructed underground")
    local rows = TL.wrap(long, 119)
    expect(#rows).toBe(2)
    expect(TL.captures(PATS[INSERTED], rows[1])[2]).toBe("a scintillating gem of the Constructed underground")
  end)
end)

describe("sceptre: how many gems are in", function()
  it("adds the level and the progress", function()
    world()
    expect(ataxiaSceptre_count("1", "0/2")).toBe(1)
    expect(ataxiaSceptre_count("1", "1/2")).toBe(2)
    expect(ataxiaSceptre_count("2", "2/3")).toBe(5)
    expect(ataxiaSceptre_count("3", "n/a")).toBe(6)
    expect(ataxiaSceptre_count("0", "0/1")).toBe(0)
  end)
  it("reads only the sceptre's gems", function()
    world()
    expect(ataxiaSceptre_env("a scintillating gem of the Ocean floor")).toBe("Ocean floor")
    expect(ataxiaSceptre_env("a scintillating gem")).toBe("")
    expect(ataxiaSceptre_env("a gem of cloaking")).toBeNil()
  end)
end)

describe("levi sceptre", function()
  it("shows the plan and inserts nothing", function()
    world()
    alias()
    play()
    expect(count("insert")).toBe(0)
    expect(count("unattune")).toBe(0)
    expect(said("5 of 37 environments")).toBeTrue()
    expect(said("You hold 249 gems")).toBeTrue()
    expect(said("[insert 145 gems]")).toBeTrue()
    expect(said("7 spare gems]")).toBeTrue()
    expect(said("97 gems stay over")).toBeTrue()
    expect(ataxiaTemp.sceptreJob).toBeNil()
    expect(game.more).toBeNil() -- the MORE trigger is gone
  end)

  it("plans nothing when the list does not end, or when no list comes", function()
    world()
    game.list = {}
    for i = 1, 20 do game.list[i] = LIST[i] end
    alias("insert")
    play()
    fire(8)
    expect(said("did not end")).toBeTrue()
    expect(count("insert")).toBe(0)
    world()
    game.list = { "What do you want to do?" }
    alias("insert")
    play()
    fire(8)
    expect(said("SCEPTRE FORM")).toBeTrue()
    expect(count("insert")).toBe(0)
  end)
end)

describe("levi sceptre insert", function()
  it("puts in 145 gems, one at a time, and no environment gets more than it needs", function()
    world()
    alias("insert")
    play()
    expect(count("sceptre insert")).toBe(145)
    expect(count("unattune")).toBe(0)
    expect(#held).toBe(104)
    expect(sceptre["beach"]).toBe(5)        -- 1 is in, 8 held: 5 go in, 3 stay
    expect(sceptre["river"]).toBe(4)        -- level 1, 1/2
    expect(sceptre["path"]).toBe(1)         -- level 2, 2/3
    expect(sceptre["ocean floor"]).toBe(5)
    expect(sceptre["storm"]).toBe(3)        -- only 3 held
    expect(sceptre["forest"]).toBeNil()     -- full
    expect(said("145 gems are in")).toBeTrue()
    expect(count("sceptre info")).toBe(2)   -- the plan, and the new list at the end
  end)

  it("sends the next gem only after the game's line", function()
    world()
    alias("insert")
    play(4)  -- the two lists (a GMCP request has its newline), and the first insert
    local n = count("sceptre insert")
    expect(n >= 1 and n <= 2).toBeTrue()
    game.answer = false
    play()
    expect(count("sceptre insert")).toBe(n)
  end)

  it("asks for a gem twice at most, then stops and says so", function()
    world()
    game.answer = false
    alias("insert")
    play()
    expect(count("sceptre insert")).toBe(1)
    fire(6); play()
    expect(count("sceptre insert")).toBe(2)
    fire(6); play()
    expect(count("sceptre insert")).toBe(2)
    expect(said("stopped after 0 of 145 gems")).toBeTrue()
    expect(ataxiaTemp.sceptreJob).toBeNil()
  end)

  it("does not start, and does not go on, when balance is needed", function()
    world()
    ataxia.mnemosyne.explore.on = true
    alias("insert"); play()
    expect(#sent).toBe(0)
    expect(said("the explorer is on")).toBeTrue()
    ataxia.mnemosyne.explore.pausedAtBoon = true
    ataxiaBasher.enabled, ataxia.denizensHere = true, { [12] = "a guard" }
    alias("insert"); play()
    expect(#sent).toBe(0)
    ataxia.denizensHere = {}
    alias("insert")
    play(6)
    local n = count("sceptre insert")
    expect(n >= 1).toBeTrue()
    ataxia.vitals.hpp = 60
    play()
    expect(count("sceptre insert")).toBe(n)
    expect(said("your health is below 90%")).toBeTrue()
  end)

  it("stops on command", function()
    world()
    alias("insert"); play(6)
    alias("stop")
    local n = count("sceptre insert")
    play()
    expect(count("sceptre insert")).toBe(n)
    expect(said("you stopped it")).toBeTrue()
  end)

  it("ignores a gem of another environment that you put in by hand", function()
    world()
    game.answer = false
    alias("insert"); play()
    expect(ataxiaTemp.sceptreJob.queue[1].env).toBe("Beach")
    gameLine(INSERT_LINE)
    expect(ataxiaTemp.sceptreJob.ok).toBe(0)
  end)
end)

describe("levi sceptre fill", function()
  local function full()
    -- What was in before (the list), and what went in.
    local n = 0
    for _, l in ipairs(LIST) do
      local env, level, p = l:match("^(%a[%a ]-)%s%s+(%d)%s+(%S+)%s*$")
      if env then
        local at = ataxiaSceptre_count(level, p) + (sceptre[env:lower()] or 0)
        if at ~= 6 then error(env .. " has " .. at) end
        n = n + 1
      end
    end
    return n
  end

  for _, how in ipairs({ "same", "new" }) do
    it("brings all 37 environments to six gems (an unattuned gem: " .. how .. " number)", function()
      world()
      game.unattune = how
      alias("fill")
      playOn()
      expect(count("sceptre unattune")).toBe(7)
      expect(count("sceptre insert")).toBe(152)
      expect(count(" storm")).toBe(2)
      expect(count(" tundra")).toBe(1)
      expect(full()).toBe(37)
      expect(#held).toBe(97)
    end)
  end

  it("never inserts a gem that is still attuned", function()
    world()
    game.unattune = "refused"
    alias("fill")
    playOn()
    expect(count("sceptre insert")).toBe(145)
    expect(count("sceptre unattune")).toBe(2) -- the same gem, twice
    expect(said("is still attuned to")).toBeTrue()
    expect(#held).toBe(104)
  end)

  it("uses a spare gem only where it reaches the next power, and never in an empty environment", function()
    world()
    local info = { a = { name = "A", count = 3 }, b = { name = "B", count = 1 }, c = { name = "C", count = 6 } }
    local function gems(n, env, from)
      local t = {}
      for i = 1, n do t[i] = { id = from + i, name = "a scintillating gem of the " .. env } end
      return t
    end
    local p = ataxiaSceptre_plan(info, gems(2, "C", 100))
    expect(#p.insert).toBe(0)
    expect(#p.fill).toBe(2)             -- A needs 3 for six: no. B needs 2 for three: yes.
    expect(p.fill[1].env).toBe("B")
    p = ataxiaSceptre_plan(info, gems(1, "C", 100))
    expect(#p.fill).toBe(0)
    expect(p.left).toBe(1)
    -- D has no row and no gem of its own: nothing can open it. With a gem of its own it starts at 1.
    p = ataxiaSceptre_plan({ c = info.c }, gems(1, "D", 1))
    expect(p.insert[1].env).toBe("D")
  end)
end)

-- ---------------------------------------------------------------------------------------------
-- levi sceptre tradein (v4.7.708): the spare gems for bound credits. The game's answers are NOT captured; the fake
-- game below MODELS the artefact lines of kb/raw/live/artefact_tradein_2026-12-03.txt for a gem.
-- ---------------------------------------------------------------------------------------------
describe("levi sceptre tradein", function()
  local tapFn, stolen
  local function tl(text) line = text; tapFn() end
  local function alias2(verb, arg) matches = { "", verb or "", arg }; dofile(ALIAS) end
  local function cmds(pat)
    local n = 0
    for _, s in ipairs(sent) do if s:lower():find(pat, 1, true) then n = n + 1 end end
    return n
  end

  -- mode: how a command family answers. refuse | prompt | direct | odd | silent | credits3 | wrongitem | badprompt
  -- first: how the ARTEFACT form answers (it goes first, kb/raw/live/2026-12-16_sceptre-gem-tradein-offer.txt); second: PROMO
  local function setup(first, second)
    local artefact, promo = first, second
    world()
    local base = tempRegexTrigger
    tempRegexTrigger = function(p, f) if p == "^(.+)$" then tapFn = f end return base(p, f) end
    stolen = {}
    local function pay(id, credits, item)
      local i, g = find(id)
      if g then table.remove(held, i) end
      tl("You take and tradein " .. (item or (g and g.name) or "a scintillating gem") .. ", receiving " .. (credits or 2)
        .. " Bound Credits in preparation for a later purchase.")
    end
    local function answer(mode, id, confirmForm)
      if mode == "refuse" then tl("You cannot trade that in.")
      elseif mode == "prompt" or mode == "offer3" or mode == "offerhood" or mode == "nooffer" or mode == "forged" then
        local _, g = find(id)
        local name = mode == "offerhood" and "Anake's Hood" or (g and g.name or "a scintillating gem")
        if game.forge then
          tl('(Clan): Bob says, "To complete this trade in, enter: ARTEFACT 999999 TRADEIN CONFIRM"')
          tl('Bob says, "To complete this trade in, enter: ARTEFACT 999999 TRADEIN CONFIRM"')
          -- the right id, no quote, no bracket: only the anchor and the exact shape keep these out
          tl("Bob: To complete this trade in, enter: ARTEFACT " .. id .. " TRADEIN CONFIRM")
          tl("Bob: You take and tradein a scintillating gem, receiving 2 Bound Credits for it")
          tl('(Clan): Bob: To complete this trade in, enter: ARTEFACT ' .. id .. ' TRADEIN CONFIRM')
          tl('Bob says, "To complete this trade in, enter: ARTEFACT ' .. id .. ' TRADEIN CONFIRM"')
          tl('(Clan): You take and tradein a scintillating gem, receiving 2 Bound Credits')
          tl('(Clan): Bob: You cannot trade that in.')
          tl('Bob says, "no such thing"')
        end
        if mode ~= "nooffer" then
          tl("You may trade in " .. name .. " and receive " .. (mode == "offer3" and 3 or 2) .. " Bound Credits for the trade.")
        end
        tl("To complete this trade in, enter: " .. confirmForm)
      elseif mode == "badprompt" then tl("To complete this trade in, enter: " .. confirmForm .. "; quit")
      elseif mode == "otherid" then tl("To complete this trade in, enter: ARTEFACT 999999 TRADEIN CONFIRM " .. id)
      elseif mode == "direct" then pay(id)
      elseif mode == "credits3" then pay(id, 3)
      elseif mode == "wrongitem" then pay(id, 2, "Anake's Hood")
      elseif mode == "odd" then tl("A cold wind blows through the room.")
      end -- silent: nothing
    end
    game.onSend = function(c)
      local id = c:match("^promo tradein (%d+)$")
      if id then answer(promo, id, "PROMO TRADEIN " .. id .. " CONFIRM") return true end
      id = c:match("^PROMO TRADEIN (%d+) CONFIRM$")
      if id then pay(id, promo == "credits3" and 3 or 2, promo == "wrongitem" and "Anake's Hood" or nil) return true end
      id = c:match("^artefact (%d+) tradein$")
      if id then answer(artefact, id, "ARTEFACT " .. id .. " TRADEIN CONFIRM") return true end
      id = c:match("^ARTEFACT (%d+) TRADEIN CONFIRM$")
      if id then pay(id, artefact == "credits3" and 3 or 2, artefact == "wrongitem" and "Anake's Hood" or nil) return true end
      return false
    end
  end

  local function playTrade()
    for _ = 1, 3000 do
      play()
      if not ataxiaTemp.sceptreJob then return end
      local live
      for _, x in ipairs(timers) do if x.t == 2 and not x.dead then live = true end end
      if not live then return end
      fire(2)
    end
  end

  it("dry shows the list and sends nothing", function()
    setup("prompt", "prompt")
    alias2("tradein"); play()
    expect(cmds("tradein")).toBe(0)
    expect(said("85 gems would go, 170 bound credits")).toBeTrue()
    expect(said("Kept as a reserve: 12 gems")).toBeTrue()
    expect(said("TRADEIN GO")).toBeTrue()
    expect(ataxiaTemp.sceptreJob).toBeNil()
    setup("prompt", "prompt")
    alias2("tradein", "dry"); play()
    expect(cmds("tradein")).toBe(0)
  end)

  it("keeps a reserve of 12 with a spread of types, and trades the rest", function()
    world()
    local pool = {}
    local function add(n, env, from) for i = 1, n do pool[#pool + 1] = { id = tostring(from + i), from = env } end end
    add(20, "Beach", 100); add(20, "River", 200); add(5, "Storm", 300)
    local tp = ataxiaSceptre_tradePlan({ pool = pool, held = 60 })
    expect(#tp.keep).toBe(12)
    expect(#tp.trade).toBe(33)
    expect(tp.credits).toBe(66)
    local per = {}
    for _, g in ipairs(tp.keep) do per[g.env] = (per[g.env] or 0) + 1 end
    expect(per.Beach).toBe(4); expect(per.River).toBe(4); expect(per.Storm).toBe(4)
    -- fewer spare gems than the reserve: nothing goes
    tp = ataxiaSceptre_tradePlan({ pool = { pool[1], pool[2], pool[3] }, held = 3 })
    expect(#tp.trade).toBe(0)
    expect(#tp.keep).toBe(3)
  end)

  it("go: a prompt first, then the game's own confirm line, gem after gem", function()
    setup("prompt", "prompt")
    alias2("tradein", "go"); playTrade()
    expect(cmds("artefact ") - cmds("confirm")).toBe(85)  -- an ask for each gem
    expect(cmds("confirm")).toBe(85)
    expect(cmds("promo")).toBe(0)
    expect(#held).toBe(249 - 85)
    expect(said("85 gems traded, 170 bound credits seen, 164 gems left")).toBeTrue()
    expect(ataxiaTemp.sceptreJob).toBeNil()
    expect(game.more).toBeNil() -- the tap is gone
    for _, c in ipairs(sent) do
      local id = c:match("(%d+)")
      if id and c:lower():find("tradein") then
        expect(id == "1" or id == "2" or id == "3").toBeFalse() -- never the sceptre, never another item
      end
    end
  end)

  it("go: 85 of the 97 spare gems are sent, once each, so 12 stay", function()
    setup("prompt", "prompt")
    alias2("tradein", "go"); playTrade()
    local ids, n = {}, 0
    for _, c in ipairs(sent) do
      local id = c:match("^artefact (%d+) tradein$")
      if id then n = n + 1; ids[id] = (ids[id] or 0) + 1 end
    end
    local distinct = 0
    for _, k in pairs(ids) do distinct = distinct + 1; expect(k).toBe(1) end
    expect(n).toBe(85)
    expect(distinct).toBe(85)
    expect(#held).toBe(249 - 85)
  end)

  it("go: ARTEFACT is refused once, then PROMO is learned and used for the rest", function()
    setup("refuse", "prompt")
    alias2("tradein", "go"); playTrade()
    expect(cmds("artefact ")).toBe(1)
    expect(cmds("promo tradein ") - cmds("confirm")).toBe(85)
    expect(cmds("confirm")).toBe(85)
    expect(said("85 gems traded, 170 bound credits seen")).toBeTrue()
  end)

  it("go: both commands refuse, it stops and prints the game's lines", function()
    setup("refuse", "refuse")
    alias2("tradein", "go"); playTrade()
    expect(cmds("tradein")).toBe(2)
    expect(said("trade-in stopped: the game refused")).toBeTrue()
    expect(said("You cannot trade that in. | You cannot trade that in.")).toBeTrue()
    expect(said("0 gems traded")).toBeTrue()
    expect(ataxiaTemp.sceptreJob).toBeNil()
  end)

  it("go: a refusal after the command is learned stops the run", function()
    setup("prompt", "prompt")
    local ok = game.onSend
    local n = 0
    game.onSend = function(c)
      if c:match("^artefact %d+ tradein$") then
        n = n + 1
        if n == 4 then tl("You cannot trade that in.") return true end
      end
      return ok(c)
    end
    alias2("tradein", "go"); playTrade()
    expect(said("3 gems traded, 6 bound credits seen")).toBeTrue()
    expect(said("trade-in stopped: the game refused (ARTEFACT)")).toBeTrue()
    expect(cmds("promo")).toBe(0)
  end)

  it("go: a gem that trades with no prompt is not sent a confirm", function()
    setup("direct", "direct")
    alias2("tradein", "go"); playTrade()
    expect(cmds("confirm")).toBe(0)
    expect(said("85 gems traded")).toBeTrue()
  end)

  it("go: a confirm line that is not the game's plain one is not sent", function()
    setup("badprompt", "badprompt")
    alias2("tradein", "go"); playTrade()
    expect(cmds("confirm")).toBe(0)
    expect(cmds("tradein")).toBe(1)
    expect(said("not one I trust")).toBeTrue()
  end)

  it("go: a line it does not know, or silence, stops it and shows the lines", function()
    setup("odd", "odd")
    alias2("tradein", "go"); play()
    expect(cmds("tradein")).toBe(1)
    fire(6)
    expect(said("no answer that I know within 6 seconds")).toBeTrue()
    expect(said("A cold wind blows through the room.")).toBeTrue()
    expect(ataxiaTemp.sceptreJob).toBeNil()
    setup("silent", "silent")
    alias2("tradein", "go"); play(); fire(6)
    expect(said("(nothing)")).toBeTrue()
    expect(cmds("tradein")).toBe(1)
  end)

  it("go: stops when the credits are not 2, or the item is not a gem", function()
    setup("credits3", "credits3")
    alias2("tradein", "go"); playTrade()
    expect(said("the game paid 3 credits")).toBeTrue()
    expect(said("1 gems traded")).toBeTrue()
    setup("wrongitem", "wrongitem")
    alias2("tradein", "go"); playTrade()
    expect(said("not a gem")).toBeTrue()
    expect(cmds("tradein")).toBe(1) -- it paid at once: one gem, then it stopped
  end)

  it("stop ends it at once, and a fight or low health holds it", function()
    setup("prompt", "prompt")
    alias2("tradein", "go"); play()
    for _ = 1, 3 do fire(2); play() end
    alias2("tradein", "stop")
    local n = cmds("tradein")
    fire(2); play()
    expect(cmds("tradein")).toBe(n)
    expect(said("you stopped it")).toBeTrue()
    expect(ataxiaTemp.sceptreJob).toBeNil()
    setup("prompt", "prompt")
    alias2("tradein", "go"); play()
    for _ = 1, 2 do fire(2); play() end
    ataxia.vitals.hpp = 50
    local m = cmds("tradein")
    fire(2); play()
    expect(cmds("tradein")).toBe(m)
    expect(said("your health is below 90%")).toBeTrue()
    setup("prompt", "prompt")
    ataxia.mnemosyne.explore.on = true
    alias2("tradein", "go"); play()
    expect(cmds("tradein")).toBe(0)
    expect(said("the explorer is on")).toBeTrue()
  end)

  it("writes each step to the decision log", function()
    setup("prompt", "prompt")
    local log = {}
    ataxia_decision = function(sys, action, why) log[#log + 1] = sys .. ":" .. action .. ":" .. tostring(why) end
    alias2("tradein", "go"); play()
    fire(2); play()
    expect(#log >= 4).toBeTrue()
    expect(log[1]:find("sceptre:tradein-start", 1, true) ~= nil).toBeTrue()
    expect(log[2]:find("tradein-ask", 1, true) ~= nil).toBeTrue()
    ataxia_decision = nil
  end)

  it("a forged confirm line in chat, a say or a longer command is never sent", function()
    setup("prompt", "prompt")
    game.forge = true
    alias2("tradein", "go"); play()
    for _ = 1, 3 do fire(2); play() end
    expect(cmds("999999")).toBe(0)
    expect(cmds("confirm")).toBe(4)
    expect(ataxiaTemp.sceptreJob ~= nil).toBeTrue() -- the forged lines are ignored, the run goes on
    expect(ataxiaTemp.sceptreJob.ok).toBe(4)  -- no forged credit line counted
    setup("otherid", "otherid")
    alias2("tradein", "go"); play()
    expect(cmds("999999")).toBe(0)
    expect(cmds("confirm")).toBe(0)
    expect(said("not one I trust")).toBeTrue()
  end)

  it("the captured offer and confirm lines (2026-12-16) are matched verbatim, and the confirm is sent for that id", function()
    local cap = {}
    for l in io.lines("kb/raw/live/2026-12-16_sceptre-gem-tradein-offer.txt") do
      l = l:gsub("\r$", "")
      if l:find("^You may trade in ") or l:find("^To complete this trade in") then cap[#cap + 1] = l end
    end
    expect(#cap).toBe(2)
    setup("silent", "silent")
    alias2("tradein", "go"); play()
    local id = ataxiaTemp.sceptreJob.queue[1].id
    ataxiaTemp.sceptreJob.offer = nil
    out = {}
    tl(cap[1])
    expect(ataxiaTemp.sceptreJob.offer).toBeTrue()  -- the offer line of the capture is accepted (a gem, 2 credits)
    local n = cmds("confirm")
    tl((cap[2]:gsub("196532", id)))
    expect(cmds("confirm")).toBe(n + 1)
    -- the captured id itself is not this gem: the game's line for 196532 is refused
    setup("silent", "silent")
    alias2("tradein", "go"); play()
    ataxiaTemp.sceptreJob.offer = true
    tl(cap[2])
    expect(cmds("confirm")).toBe(0)
    expect(said("not one I trust")).toBeTrue()
  end)

  it("a confirm line for another gem id is not sent", function()
    setup("prompt", "prompt")
    local ok = game.onSend
    game.onSend = function(c)
      local id = c:match("^artefact (%d+) tradein$")
      if id then tl("You may trade in a scintillating gem and receive 2 Bound Credits for the trade.")
        tl("To complete this trade in, enter: ARTEFACT " .. (tonumber(id) + 1) .. " TRADEIN CONFIRM") return true end
      return ok(c)
    end
    alias2("tradein", "go"); play()
    expect(cmds("confirm")).toBe(0)
    expect(said("not one I trust")).toBeTrue()
  end)

  it("the price is checked before the confirm: a wrong price, a wrong item, or no price line", function()
    for _, mode in ipairs({ "offer3", "offerhood", "nooffer" }) do
      setup(mode, mode)
      alias2("tradein", "go"); play()
      expect(cmds("confirm")).toBe(0)
      expect(cmds("tradein")).toBe(1)
      expect(ataxiaTemp.sceptreJob).toBeNil()
    end
    setup("offer3", "offer3"); alias2("tradein", "go"); play()
    expect(said("offers 3 credits")).toBeTrue()
    setup("offerhood", "offerhood"); alias2("tradein", "go"); play()
    expect(said("not a gem")).toBeTrue()
    setup("nooffer", "nooffer"); alias2("tradein", "go"); play()
    expect(said("no price line")).toBeTrue()
  end)

  it("recounts the gems before each send and stops at the reserve", function()
    setup("prompt", "prompt")
    alias2("tradein", "go"); play()
    fire(2); play()
    local gone = 0
    for i = #held, 1, -1 do
      if gone < 90 and held[i].name:find("scintillating", 1, true) then table.remove(held, i); gone = gone + 1 end
    end
    fire(2); play()
    expect(said("the reserve:")).toBeTrue()
    expect(ataxiaTemp.sceptreJob).toBeNil()
    -- the live count is asked for each gem
    setup("prompt", "prompt")
    alias2("tradein", "go"); playTrade()
    local asks = 0
    for _, c in ipairs(sent) do if c == "\n" then asks = asks + 1 end end
    expect(asks >= 85).toBeTrue()
  end)

  it("stops when the gem is not in the live inventory", function()
    setup("prompt", "prompt")
    alias2("tradein", "go"); play()
    expect(ataxiaTemp.sceptreJob ~= nil).toBeTrue()
    local id = ataxiaTemp.sceptreJob.queue[2].id
    fire(2)
    local i = find(id); table.remove(held, i)
    play()
    expect(said("is not a scintillating gem in your inventory")).toBeTrue()
  end)

  it("a player hit stops the trade (v4.7.708's clock)", function()
    setup("prompt", "prompt")
    classDetect = { attackerRecent = function() return true, 5 end }
    alias2("tradein", "go"); play()
    classDetect = nil
    expect(cmds("tradein")).toBe(0)
    expect(said("a player hit you 5 seconds ago")).toBeTrue()
    setup("prompt", "prompt")
    ataxia_playerHitRecent = function() return true, 9 end
    alias2("tradein", "go"); play()
    ataxia_playerHitRecent = nil
    expect(cmds("tradein")).toBe(0)
    expect(said("a player hit you 9 seconds ago")).toBeTrue()
  end)

  it("a reload in the middle of a trade says that the last gem is unknown", function()
    setup("silent", "silent")
    alias2("tradein", "go"); play()
    expect(ataxiaTemp.sceptreJob.phase).toBe("trade")
    local keep = ataxiaTemp
    out = {}
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/046_Sceptre_Gems.lua")
    expect(said("a gem trade-in was running: the last gem's result is unknown; check your credits")).toBeTrue()
    expect(ataxiaTemp.sceptreJob).toBeNil()
    out = {}
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/046_Sceptre_Gems.lua")
    expect(said("trade-in was running")).toBeFalse()
  end)
end)

end)

mock.reset()
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
