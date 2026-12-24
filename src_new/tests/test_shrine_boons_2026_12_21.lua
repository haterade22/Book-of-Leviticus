-- test_shrine_boons_2026_12_21.lua -- the boons of a shrine go to the run tracker with `shrine_boon` and `shrine_for`.
-- REAL code: mnemosyne/001, 002, 004, 007 and trigger mnemosyne/155. REAL text: the two raw files below. Globals put back at the end.
local mock = require("mock_mudlet")

local function lines(path)
  local f = assert(io.open(path, "rb")); local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
  local out = {}
  for l in s:gmatch("([^\n]*)\n") do if l:sub(1, 3) ~= "-- " then out[#out + 1] = l end end
  return out
end
local LUPUS = lines("kb/raw/live/2026-12-19_lupus_shrine_lycanthropy.txt")
local REBUKE = lines("kb/raw/live/2026-12-21_shrine_rebuke_balmet.txt")
local function slice(t, a, b) local o = {}; for i = a, b do o[#o + 1] = t[i] end; return o end
local LUPUS_PREVIEW = {}
for i = 3, #LUPUS do
  if LUPUS[i]:find("^Clasping") then break end
  LUPUS_PREVIEW[#LUPUS_PREVIEW + 1] = LUPUS[i]
end
local MIRAMAR_REBUKED, BALMET, OPTIONS, APOLLYON = REBUKE[1], REBUKE[2], REBUKE[3], REBUKE[4]
local WOUNDING = slice(REBUKE, 5, #REBUKE)

local before = {} -- a sanctify arms boon flags (v4.7.819): every global goes back at the end
for k, v in pairs(_G) do before[k] = v end
local saved = {}
for _, k in ipairs({ "ataxia", "ataxiaBasher", "ataxiaTemp", "yajl", "postHTTP", "getHTTP", "send", "tempTimer", "killTimer",
  "tempRegexTrigger", "killTrigger", "line", "gmcp", "ataxiaWades", "isPrompt" }) do saved[k] = _G[k] end

resetBashingStats = nil -- another file's: a new climb calls it, and this file loads no basher
local cmds, trigs, timers, nextId = {}, {}, {}, 0
local function id() nextId = nextId + 1; return nextId end
ataxia = { settings = {} }
ataxiaBasher, ataxiaTemp, ataxiaWades = {}, {}, nil
isPrompt = function() return line == "4200h, 3900m, ex-" end
gmcp = { Char = { Status = { class = "Bard", race = "Human" } } }
yajl = { to_string = function() return "JSON" end, to_value = function() return nil end }
postHTTP, getHTTP = function() end, function() end
send = function(c) cmds[#cmds + 1] = c end
tempRegexTrigger = function(_, f) local i = id(); trigs[i] = f; return i end
killTrigger = function(i) trigs[i] = nil end
tempTimer = function(s, f) local i = id(); timers[i] = { s = s, f = f }; return i end
killTimer = function(i) timers[i] = nil end

local DIR = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/"
for _, f in ipairs({ "001_HTTP_Client", "002_Reporter_API", "004_Parsers", "007_History" }) do dofile(DIR .. f .. ".lua") end
local M = ataxia.mnemosyne
M._historySave = function() end
local echoes, advised = {}, 0
M.echo = function(m) echoes[#echoes + 1] = m end
M._offerAdvice = function() advised = advised + 1 end
local posts = {}
M._enqueue = function(ep, p) posts[#posts + 1] = { ep = ep, p = p } end

local function reset()
  ataxia.settings = { reporting = { enabled = true, token = "T", url = M.DEFAULT_URL } }
  ataxiaTemp, ataxiaBasher = {}, { inMnemosyne = true }
  cmds, trigs, timers, posts, echoes, advised = {}, {}, {}, {}, {}, 0
  M._capturing, M._captureForceFinish, M._pendingOffer, M._pendingRerolls, M._offerTimer = false, nil, nil, nil, nil
  M.run = { active = true, ripple = 5, pendingMonsters = {}, lastOffered = {} }
  M.history.boonLibrary, M.history.offers = {}, {}
end

-- The trigger's own patterns decide whether its body runs, as in Mudlet (type 0: a plain phrase).
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/155_Shrine.lua"
local PATTERNS = {}
do
  local f = assert(io.open(TRIG, "rb")); local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
  for p in s:gmatch("%- pattern: ([^\n]+)\n  type: 0") do PATTERNS[#PATTERNS + 1] = p:match("^'(.*)'$") or p end
end
local function game(ls)
  for _, l in ipairs(type(ls) == "table" and ls or { ls }) do
    line = l
    local now = {}
    for i, f in pairs(trigs) do now[i] = f end
    for i, f in pairs(now) do if trigs[i] then f() end end
    for _, p in ipairs(PATTERNS) do if l:find(p, 1, true) then dofile(TRIG); break end end
  end
end
local function count(c) local n = 0; for _, x in ipairs(cmds) do if x == c then n = n + 1 end end; return n end
local function runTimer(s) for i, t in pairs(timers) do if t.s == s then timers[i] = nil; t.f(); return true end end end
-- The prompt ends a preview.
local function quiet() game("4200h, 3900m, ex-"); expect(M._capturing).toBe(false) end
local function offers() local o = {}; for _, x in ipairs(posts) do if x.ep == "/boons_offered" then o[#o + 1] = x.p end end; return o end

describe("The boons of a shrine", function()
  -- Changes 469 (2026-12-23): WADE STILL works at any shrine offering, so a stilled climb can open on a shrine and not on a boon screen.
  it("a shrine's offer is a way in: a stilled climb goes on, gowade ends (curing on), the food alarm shows; its arrival line alone is not", function()
    local inside, entered, food = 0, 0, 0
    local keep = { M._insideSeen, ataxiaGoWade_onEntered, M.foodBanner }
    M._insideSeen, ataxiaGoWade_onEntered, M.foodBanner = function() inside = inside + 1 end, function() entered = entered + 1 end,
      function() food = food + 1 end
    reset(); game(BALMET); expect(inside + entered + food).toBe(0)
    game(OPTIONS); expect(inside .. entered .. food).toBe("111")
    M._insideSeen, ataxiaGoWade_onEntered, M.foodBanner = keep[1], keep[2], keep[3]
  end)

  it("Apollyon: the post is the one the tracker's author asked for", function()
    reset()
    game(APOLLYON); expect(count("shrine preview")).toBe(0)
    game(OPTIONS); expect(count("shrine preview")).toBe(1)
    game(WOUNDING); quiet()
    expect(#offers()).toBe(0)                -- the ripple is asked for first
    expect(count("wade status")).toBe(1)
    M._flushPendingOffer("ripple")
    local p = offers()[1]
    expect(#p.offered).toBe(1)
    local b = p.offered[1]
    expect(b.name).toBe("Ultimate Wounding")
    expect(b.description).toBe("When you would take damage, you will instead receive a grievous wound. Your constitution is reduced by 5.")
    expect(b.quote).toBe("Yes! Yes! Again! These wounds shall be proud trophies as we bask in your blood.")
    expect(b.rarity).toBe("legendary")
    expect(b.category).toBe("Defence")
    expect(b.num_echoes_possible).toBe(0)
    expect(b.shrine_boon).toBe(true)
    expect(b.shrine_for).toBe("Apollyon")
    expect(p.reroll_count).toBe(0)
    expect(p.class).toBe("Bard")
    local known = { name = 1, description = 1, quote = 1, rarity = 1, category = 1, unlocked_by = 1, conflicts_with = 1,
      num_echoes_possible = 1, combo_boon = 1, shrine_boon = 1, shrine_for = 1 }
    for k in pairs(b) do expect(known[k]).toBe(1) end
    expect(advised).toBe(0)
  end)

  it("Lupus: all three boons in one post, ended by the silence", function()
    reset()
    game({ LUPUS[1], LUPUS[2] }); game(LUPUS_PREVIEW)
    expect(M._capturing).toBe(true)
    expect(runTimer(2)).toBe(true)
    M._flushPendingOffer("ripple")
    local o = offers()[1].offered
    expect(#o).toBe(3)
    expect(o[1].name).toBe("Claws of Lycanthropy"); expect(o[3].name).toBe("Fangs of Lycanthropy")
    expect(o[3].quote).toBe("The White Wolf.")
    for _, b in ipairs(o) do expect(b.shrine_for).toBe("Lupus"); expect(b.shrine_boon).toBe(true) end
  end)

  it("a rebuke brings another shrine: it is previewed and posted too", function()
    reset()
    game({ APOLLYON, OPTIONS }); game(WOUNDING); quiet()
    game({ MIRAMAR_REBUKED, BALMET, OPTIONS })
    expect(count("shrine preview")).toBe(2)
    game(WOUNDING); quiet()           -- the first post is flushed, not lost
    M._flushPendingOffer("ripple")
    expect(#offers()).toBe(2)
    expect(offers()[1].offered[1].shrine_for).toBe("Apollyon")
    expect(offers()[2].offered[1].shrine_for).toBe("Bal'met")
  end)

  it("the same shrine is previewed once; after GO! the options are a new shrine's", function()
    reset()
    game({ BALMET, OPTIONS }); game(WOUNDING); quiet()
    expect(M._capturing).toBe(false)
    game(OPTIONS)                            -- the capture slot is free: only `asked` stops a second one
    expect(count("shrine preview")).toBe(1)
    M.onGo(); game(OPTIONS)                  -- the next ripple's shrine, with an arrival we could not read
    expect(count("shrine preview")).toBe(2)
    expect(ataxiaTemp.mnemShrine.god).toBeNil()
  end)

  it("an arrival we cannot read: posted with no shrine_for", function()
    reset()
    game(OPTIONS); game(WOUNDING); quiet(); M._flushPendingOffer("ripple")
    expect(offers()[1].offered[1].shrine_boon).toBe(true)
    expect(offers()[1].offered[1].shrine_for).toBeNil()
  end)

  it("a cut block is not posted, and we say so", function()
    reset()
    game({ BALMET, OPTIONS }); game(slice(WOUNDING, 1, 7)); runTimer(2)
    expect(#echoes).toBe(0); expect(runTimer(2)).toBe(true)   -- the one second try
    expect(count("shrine preview")).toBe(2)
    game(slice(WOUNDING, 1, 7)); runTimer(2)
    expect(runTimer(2)).toBeNil()
    M._flushPendingOffer("ripple")
    expect(#offers()).toBe(0)
    expect(#echoes).toBe(1)
  end)

  it("a reroll before the shrine is not counted on it", function()
    reset()
    ataxiaTemp.mnemRerolls = 2
    expect(M._rerollCount()).toBe(2)
    game({ BALMET, OPTIONS }); game(WOUNDING); quiet(); M._flushPendingOffer("ripple")
    expect(offers()[1].reroll_count).toBe(0)
  end)

  it("waits for another capture, and does not cut it", function()
    reset()
    local cut = false
    M._captureLines({ timeout = 9, onDone = function() cut = true end })
    game({ BALMET, OPTIONS })
    expect(cut).toBe(false); expect(count("shrine preview")).toBe(0)
    M._captureForceFinish()
    expect(runTimer(1)).toBe(true)
    expect(count("shrine preview")).toBe(1)
  end)

  it("a capture that starts during the preview cuts it: we ask once more, and post", function()
    reset()
    game({ BALMET, OPTIONS })
    M.onEffectsHeader()                      -- the answer to an earlier WADE STATUS
    if M._captureForceFinish then M._captureForceFinish() end
    expect(runTimer(2)).toBe(true); expect(count("shrine preview")).toBe(2)
    game(WOUNDING); quiet(); M._flushPendingOffer("ripple")
    local o = offers(); expect(o[#o].offered[1].shrine_for).toBe("Bal'met")
    for _, e in ipairs(echoes) do expect(e:find("were not read", 1, true)).toBeNil() end
  end)

  it("a chat line that quotes the options sends nothing", function()
    reset()
    game('(City): Someone says, "' .. OPTIONS .. '"')
    expect(#cmds).toBe(0)
  end)

  it("GO!, a pause and a run's end cancel a preview that waits", function()
    for _, stop in ipairs({ "onGo", "onRunPause", "_resetRun" }) do
      reset()
      M._captureLines({ timeout = 9, onDone = function() end })
      game({ BALMET, OPTIONS })
      M[stop]()
      M._captureForceFinish()
      expect(runTimer(1)).toBe(true)
      expect(count("shrine preview")).toBe(0)
    end
  end)

  it("a slot that never frees: we give up after 5 waits and say so", function()
    reset()
    M._captureLines({ timeout = 9, onDone = function() end })
    game({ BALMET, OPTIONS })
    for _ = 1, 5 do expect(runTimer(1)).toBe(true) end
    expect(runTimer(1)).toBeNil(); expect(#echoes).toBe(1); expect(count("shrine preview")).toBe(0)
  end)

  it("rows that never stop: the time limit ends the capture", function()
    reset()
    game({ BALMET, OPTIONS }); game({ "someone talks", "and talks" })
    expect(M._capturing).toBe(true); expect(runTimer(8)).toBe(true); expect(M._capturing).toBe(false)
  end)

  it("a rebuke, then an arrival we cannot read: previewed, with no god", function()
    reset()
    game({ APOLLYON, OPTIONS }); game(WOUNDING); quiet()
    game({ MIRAMAR_REBUKED, OPTIONS }); expect(count("shrine preview")).toBe(2)
    game(WOUNDING); quiet(); M._flushPendingOffer("ripple")
    expect(offers()[2].offered[1].shrine_for).toBeNil()
  end)

  it("a block with no rarity and no echo row is no boon", function()
    reset()
    game({ BALMET, OPTIONS }); game({ "Ongoing thing:", "-----", "Some text.", "-----" }); game(WOUNDING); quiet()
    M._flushPendingOffer("ripple")
    expect(#offers()[1].offered).toBe(1); expect(offers()[1].offered[1].name).toBe("Ultimate Wounding")
  end)

  it("reporting off: nothing is posted, the catalogue learns the boon", function()
    reset()
    ataxia.settings.reporting.enabled = false
    game({ BALMET, OPTIONS }); game(WOUNDING); quiet()
    expect(#offers()).toBe(0); expect(count("wade status")).toBe(0)
    expect(M.history.boonLibrary["Ultimate Wounding"].category).toBe("Defence")
    expect(M.history.boonLibrary["Ultimate Wounding"].contemplatedAt ~= nil).toBe(true)
    expect(#M.history.offers).toBe(1); expect(M.history.offers[1].shrine).toBe("Bal'met")
  end)

  it("outside the tower with reporting off: no command", function()
    reset()
    ataxia.settings.reporting.enabled = false; ataxiaBasher.inMnemosyne = false
    game({ BALMET, OPTIONS })
    expect(#cmds).toBe(0)
  end)

  local SANCTIFY
  for _, l in ipairs(LUPUS) do if l:find("^Clasping") then SANCTIFY = l end end
  local function order()
    local o = {}
    for _, x in ipairs(posts) do if x.ep:find("^/boons_") then o[#o + 1] = x.ep end end
    return table.concat(o, " ")
  end
  local function selected() for _, x in ipairs(posts) do if x.ep == "/boons_selected" then return x.p.selected end end end

  it("SANCTIFY after the offer posted: all three boons are selected, once", function()
    reset()
    game({ LUPUS[1], LUPUS[2] }); game(LUPUS_PREVIEW); runTimer(2); M._flushPendingOffer("ripple")
    expect(order()).toBe("/boons_offered")
    game({ SANCTIFY, SANCTIFY })
    expect(order()).toBe("/boons_offered /boons_selected")
    expect(table.concat(selected(), "|")).toBe("Claws of Lycanthropy|Fury of Lycanthropy|Fangs of Lycanthropy")
  end)

  it("SANCTIFY while the offer waits for the ripple: the offer still goes first", function()
    reset()
    game({ LUPUS[1], LUPUS[2] }); game(LUPUS_PREVIEW); runTimer(2)
    game(SANCTIFY); expect(order()).toBe("")
    M._flushPendingOffer("ripple")
    expect(order()).toBe("/boons_offered /boons_selected")
  end)

  it("SANCTIFY before the preview is read: reported behind the offer", function()
    reset()
    game({ LUPUS[1], LUPUS[2], SANCTIFY }); expect(order()).toBe("")
    game(LUPUS_PREVIEW); runTimer(2); M._flushPendingOffer("ripple")
    expect(order()).toBe("/boons_offered /boons_selected"); expect(#selected()).toBe(3)
  end)

  it("a rebuked shrine is not selected", function()
    reset()
    game({ APOLLYON, OPTIONS }); game(WOUNDING); quiet(); game(MIRAMAR_REBUKED)
    M._flushPendingOffer("ripple")
    expect(order()).toBe("/boons_offered")
  end)

  it("SANCTIFY with reporting off posts nothing", function()
    reset()
    ataxia.settings.reporting.enabled = false
    game({ LUPUS[1], LUPUS[2] }); game(LUPUS_PREVIEW); runTimer(2); game(SANCTIFY)
    expect(order()).toBe("")
  end)

  local function lupusPosted()
    reset()
    game({ LUPUS[1], LUPUS[2] }); game(LUPUS_PREVIEW); runTimer(2); M._flushPendingOffer("ripple")
  end

  it("another person's text is not our sanctify and not our rebuke", function()
    lupusPosted()
    local shrine = ataxiaTemp.mnemShrine
    game({ '(Party): Ann says, "' .. SANCTIFY .. '"', '(Party): Ann says, "' .. MIRAMAR_REBUKED .. '"',
      (SANCTIFY:gsub("^Clasping your", "Clasping their")) })
    expect(order()).toBe("/boons_offered"); expect(ataxiaTemp.mnemShrine == shrine).toBe(true)
  end)

  it("SANCTIFY after GO! is still reported", function()
    lupusPosted()
    M.onGo(); game(SANCTIFY)
    expect(order()).toBe("/boons_offered /boons_selected")
  end)

  it("SANCTIFY of another god's shrine does not select the boons we read", function()
    reset()
    game({ BALMET, OPTIONS }); game(WOUNDING); quiet(); M._flushPendingOffer("ripple")
    game(SANCTIFY)
    expect(order()).toBe("/boons_offered")
  end)

  it("no run at the preview, a run at the SANCTIFY: the offer goes first", function()
    reset()
    M.run.active = false
    game({ LUPUS[1], LUPUS[2] }); game(LUPUS_PREVIEW); runTimer(2)
    expect(order()).toBe("")
    M.run.active = true
    game(SANCTIFY); M._flushPendingOffer("ripple")
    expect(order()).toBe("/boons_offered /boons_selected")
  end)

  it("a chat row between two blocks costs no boon", function()
    reset()
    game({ LUPUS[1], LUPUS[2] })
    local closed = 0
    for _, l in ipairs(LUPUS_PREVIEW) do
      game(l)
      if l:find("^%-%-%-") then closed = closed + 1; if closed == 2 then game('(Party): Ann says, "Hello."') end end
    end
    runTimer(2); M._flushPendingOffer("ripple")
    expect(#offers()[1].offered).toBe(3)
  end)

  it("the preview typed by hand too, or a contemplate next: no boon twice, no strange boon", function()
    reset()
    game({ LUPUS[1], LUPUS[2] }); game(LUPUS_PREVIEW); game(LUPUS_PREVIEW); runTimer(2)
    M._flushPendingOffer("ripple"); expect(#offers()[1].offered).toBe(3)
    reset()
    game({ BALMET, OPTIONS }); game(WOUNDING); quiet()
    game({ "Legacy:", "-----", "Rarity:             rare", "", "Text.", "-----" }); M._flushPendingOffer("ripple")
    expect(#offers()[1].offered).toBe(1)
  end)

  it("GO! while the preview is read: the SANCTIFY still counts", function()
    reset()
    game({ LUPUS[1], LUPUS[2] }); game(LUPUS_PREVIEW)
    M.onGo(); runTimer(2); M._flushPendingOffer("ripple"); game(SANCTIFY)
    expect(order()).toBe("/boons_offered /boons_selected")
  end)

  it("the options of the same shrine printed again after GO!: no second offer, and it can be sanctified", function()
    lupusPosted()
    M.onGo(); game(LUPUS[2]); game(LUPUS_PREVIEW); quiet(); M._flushPendingOffer("ripple")
    expect(order()).toBe("/boons_offered")
    game(SANCTIFY); expect(order()).toBe("/boons_offered /boons_selected")
  end)

  it("a preview with no run, reported at the SANCTIFY: one history row for each boon", function()
    reset()
    local held = M._heldRunOn
    M._heldRunOn = function() return true end
    M.run.active = false
    game({ LUPUS[1], LUPUS[2] }); game(LUPUS_PREVIEW); quiet()
    M.run.active = true
    game(SANCTIFY); M._flushPendingOffer("ripple")
    M._heldRunOn = held
    expect(#M.history.offers).toBe(3)
  end)

  it("a boon screen: shrine_boon is false, and an (ECHO) row gets the boon's own fields but not its text", function()
    reset()
    M.history.boonLibrary = { ["Legacy"] = { description = "base text", rarity = "rare", category = "Offence", quote = "Q", maxEchoes = 3 },
      ["(ECHO) Legacy"] = { rarity = "epic" } }
    M.reportBoonsOffered({ { name = "(ECHO) Legacy" } }, 0)
    local b = offers()[1].offered[1]
    expect(b.shrine_boon).toBe(false); expect(b.shrine_for).toBeNil()
    expect(b.name).toBe("(ECHO) Legacy"); expect(b.rarity).toBe("epic"); expect(b.category).toBe("Offence")
    expect(b.quote).toBe("Q"); expect(b.num_echoes_possible).toBe(3); expect(b.description).toBeNil()
  end)

  -- The maintainer, 2026-12-23: "the first shrine needs to be always taken because we dont get offered another one until 50 - 51".
  local function atShrine(o)
    o = o or {}
    reset()
    M.run.ripple = 26
    M.history.run, M.history.claims, M.history.avatar = 300, o.claims or {}, o.avatar
    M.history.climb, M.history.closedRun = o.climb, nil
    ataxia.settings.mnemAutoPick = o.on ~= false or nil
    ataxiaTemp.autoPick, bashStats = nil, { lastIncomingAt = o.hit and os.time() or nil }
    if o.fresh ~= true then M.onRipple(o.ripple or 26) end -- the game's ripple line in this visit
    cmds = {}
    M.run.ripple = o.old or o.ripple or 26
    M.scoreBoon = o.score or function() return o.danger and { blocked = "no more walking", noMove = true } or {} end
    M._heldRunOn = function() return true end
    local block = o.block or LUPUS_PREVIEW
    game(o.arrive or LUPUS[1]); game(OPTIONS)
    runTimer(1)
    if o.unread then runTimer(8); runTimer(2); runTimer(8)
    elseif o.cut then
      for _ = 1, o.cut do -- each look: the first boon, then another capture takes the slot
        local closed = 0
        for _, l in ipairs(block) do game(l); if l:find("^%-%-%-") then closed = closed + 1 end; if closed == 2 then break end end
        M._captureForceFinish(); runTimer(2)
      end
      if o.cut == 1 then game(block); quiet() end
    else game(block); quiet() end
    while runTimer(0) do end
  end
  local function said(w) for _, e in ipairs(echoes) do if e:find(w, 1, true) then return true end end return false end
  it("the first shrine is sanctified by autopick; a second one, a dangerous one, an unread one and a fight wait", function()
    local keep = { ataxiaAutoPick, bashStats, M.scoreBoon, M._heldRunOn, getEpoch, M.history.run, M.history.avatar }
    getEpoch = nil
    dofile(DIR .. "027_Auto_Pick.lua")
    atShrine(); expect(count("shrine sanctify")).toBe(1); expect(said("TAKE THIS SHRINE")).toBeTrue()
    ataxiaAutoPick.command("on"); expect(count("shrine sanctify")).toBe(1)          -- once
    for _, l in ipairs(LUPUS) do if l:find("^Clasping") then game(l) end end
    expect(M._avatar()).toBe("Lupus")
    local ours = M.history.avatar
    atShrine({ avatar = ours }); expect(count("shrine sanctify")).toBe(0); expect(said("you are the avatar of Lupus")).toBeTrue()
    atShrine({ avatar = { run = 299, god = "Lupus" } }); expect(count("shrine sanctify")).toBe(1) -- of another climb
    atShrine({ danger = true }); expect(count("shrine sanctify")).toBe(0); expect(said("DO NOT SANCTIFY")).toBeTrue(); expect(said("TAKE THIS SHRINE")).toBeFalse()
    atShrine({ unread = true }); expect(count("shrine sanctify")).toBe(0); expect(said("its boons were not all read")).toBeTrue()
    atShrine({ hit = true }); expect(count("shrine sanctify")).toBe(0)
    bashStats.lastIncomingAt = nil; runTimer(ataxiaAutoPick.RECHECK); expect(count("shrine sanctify")).toBe(1)
    atShrine({ on = false }); expect(count("shrine sanctify")).toBe(0); expect(said("TAKE THIS SHRINE")).toBeTrue()
    ataxiaAutoPick.command("on"); expect(count("shrine sanctify")).toBe(1)
    atShrine({ on = false }); game(MIRAMAR_REBUKED); ataxiaAutoPick.command("on"); expect(count("shrine sanctify")).toBe(0)
    ataxiaAutoPick, bashStats, M.scoreBoon, M._heldRunOn, getEpoch, M.history.run, M.history.avatar = unpack(keep, 1, 7)
  end)

  -- The review of 4.7.834: a sanctify replaces the avatar that we are, so each doubt leaves the choice to the player, with its reason.
  it("autopick sanctifies only a shrine that is proved to be the first, read whole and judged", function()
    local keep = { ataxiaAutoPick, bashStats, M.scoreBoon, M._heldRunOn, getEpoch, M.history.run, M.history.avatar, M.harmOf, matches, M._historySave, M.history.claims, M._historySaveSoon }
    getEpoch = nil
    dofile(DIR .. "027_Auto_Pick.lua")
    local function held(why)
      if count("shrine sanctify") ~= 0 then error("sanctified, and not held for: " .. why, 2) end
      if not said(why) then error("no reason said: " .. why .. " in " .. table.concat(echoes, " | "), 2) end
    end
    -- The BOONS list says "divine", through the real trigger; the catalogue keeps "legendary".
    atShrine({ on = false })
    M._historySaveSoon = function() end
    M.history.boonLibrary = { ["Fury of Lycanthropy"] = { rarity = "legendary", description = "x" } }
    matches = { "", "Fury of Lycanthropy", "1", "divine" }
    dofile("src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/013_Boons_List_Row.lua")
    expect(M.history.boonLibrary["Fury of Lycanthropy"].rarity).toBe("legendary")
    expect(M._avatar()).toBe("a god")
    atShrine({ claims = M.history.claims }); held("you are the avatar of a god")
    -- ...and a claim row that kept another word, by the catalogue's own mark.
    atShrine({ on = false, claims = { { run = 300, name = "Claws of Lycanthropy", rarity = "legendary" } } })
    expect(M._avatar()).toBe("a god") -- its preview marked it
    M.history.claims[1].run = 299; expect(M._avatar()).toBeNil()
    -- The depth is the proof: the second shrine, and a climb that opens on a shrine.
    atShrine({ ripple = 40 }); expect(count("shrine sanctify")).toBe(1)
    atShrine({ ripple = 41 }); held("past the first shrine"); expect(said("unless you are the avatar")).toBeTrue()
    atShrine({ fresh = true }); held("no ripple line came yet")          -- run.ripple says 26: of another visit
    atShrine({ ripple = 50, old = 30 }); held("past the first shrine")   -- the tracker's answer is late
    atShrine({ ripple = 25, old = 0 }); expect(count("shrine sanctify")).toBe(1) -- no tracker at all
    -- Each way out forgets the depth.
    atShrine({ on = false }); M.onRunPause(); expect(ataxiaTemp.mnemVisitRipple).toBeNil()
    atShrine({ on = false }); M._resetRun(); expect(ataxiaTemp.mnemVisitRipple).toBeNil()
    -- The line that shows a new climb behind a stilled one is that climb's depth.
    atShrine({ ripple = 3, climb = { run = 300, ripple = 26, paused = true, resumed = true } }); expect(ataxiaTemp.mnemVisitRipple).toBe(3); expect(M.history.run > 300).toBeTrue()
    -- A ripple line, or the list of boons, that comes after the preview counts.
    atShrine({ fresh = true }); ataxiaTemp.mnemVisitRipple = 25; ataxiaAutoPick.command("on"); expect(count("shrine sanctify")).toBe(1)
    atShrine({ on = false }); M.history.claims = { { run = 300, name = "X", rarity = "divine" } }; ataxiaAutoPick.command("on"); held("you are the avatar of a god")
    -- The second look found another capture open: what the first one read still counts.
    atShrine({ on = false })
    local s2 = { god = "Lupus", retried = true, part = { { name = "Font", description = "d", rarity = "legendary" } } }
    ataxiaTemp.mnemShrine, M._capturing = s2, true
    M.scoreBoon = function() return { blocked = "b", noMove = true } end
    echoes = {}; M._shrinePreview(s2, 99); M._capturing = false; expect(said("DO NOT SANCTIFY")).toBeTrue(); expect(#s2.list).toBe(1)
    -- A preview that another capture cut: asked again; cut twice, nothing goes out.
    atShrine({ cut = 2 }); held("its boons were not all read"); expect(said("TAKE THIS SHRINE")).toBeFalse()
    atShrine({ cut = 2, danger = true }); held("DO NOT SANCTIFY") -- the part that was read speaks against it
    atShrine({ cut = 1 }); expect(count("shrine sanctify")).toBe(1); expect(count("shrine preview")).toBe(2)
    -- The advisor fails, or finds a permanent harm.
    atShrine({ score = function() error("x") end }); held("could not judge")
    M.harmOf = function() return "it costs stupidity and you are not immune" end
    atShrine(); held("costs stupidity"); expect(said("DO NOT SANCTIFY")).toBeTrue()
    M.harmOf = function() error("x") end
    atShrine(); held("could not judge")
    M.harmOf = keep[8]
    -- After GO!, outside the tower, sanctified by hand, another shrine, switched off while the timer ran.
    atShrine({ on = false }); M.onGo(); ataxiaAutoPick.command("on"); held("the next ripple has begun")
    atShrine({ on = false }); ataxiaBasher.inMnemosyne, M.run.active = nil, false; ataxia.settings.mnemAutoPick = true
    ataxiaAutoPick.decideShrine(ataxiaTemp.mnemShrine); held("does not know that you are in the tower")
    atShrine({ on = false }); ataxiaTemp.mnemShrine.sanctified = true; ataxiaAutoPick.command("on"); expect(count("shrine sanctify")).toBe(0)
    atShrine({ on = false }); local gone = ataxiaTemp.mnemShrine; ataxiaTemp.mnemShrine = { god = "Miramar", advice = {} }
    ataxia.settings.mnemAutoPick = true; ataxiaAutoPick.decideShrine(gone); expect(count("shrine sanctify")).toBe(0)
    atShrine({ hit = true }); bashStats.lastIncomingAt = nil; ataxia.settings.mnemAutoPick = false
    runTimer(ataxiaAutoPick.RECHECK); expect(count("shrine sanctify")).toBe(0)
    -- No answer is said; an answer is not, and the avatar is saved with it.
    atShrine(); runTimer(ataxiaAutoPick.REROLL_WAIT); expect(said("did not answer SHRINE SANCTIFY")).toBeTrue()
    local saves = 0
    atShrine(); M._historySave = function() saves = saves + 1 end
    for _, l in ipairs(LUPUS) do if l:find("^Clasping") then game(l) end end
    expect(saves).toBe(1)
    runTimer(ataxiaAutoPick.REROLL_WAIT); expect(said("did not answer SHRINE SANCTIFY")).toBeFalse()
    ataxiaAutoPick, bashStats, M.scoreBoon, M._heldRunOn, getEpoch, M.history.run, M.history.avatar, M.harmOf, matches, M._historySave, M.history.claims, M._historySaveSoon = unpack(keep, 1, 12)
  end)

  -- v4.7.847. Ultimate Wounding turns every hit into a wound: our health then shows no danger, and nothing of ours counts the wounds. It is not
  -- proved bad (no red line), but no automatic choice may take it. The real advisor (014) judges, and the real autopick (027) decides.
  -- The paste says "reduced by 5" and "legendary"; our wade record of 2026-12-23 17:06:01 says 7 and divine: this is that text.
  it("Ultimate Wounding: autopick leaves the shrine to the player with a plain line, not the red one; a danger beside it comes first", function()
    local keep = {}
    for k, v in pairs(M) do keep[k] = v end
    local g = { ataxiaAutoPick, bashStats, getEpoch }
    getEpoch = nil
    for _, f in ipairs({ "010_Boon_Seed", "011_Bonuses", "014_Boon_Advisor" }) do dofile(DIR .. f .. ".lua") end
    dofile(DIR .. "027_Auto_Pick.lua")
    M._offerAdvice, M._historySave, M._historySaveSoon = keep._offerAdvice, function() end, function() end
    local real = M.scoreBoon
    local now = {}
    for i, l in ipairs(WOUNDING) do now[i] = l:gsub("reduced by 5", "reduced by 7"):gsub("legendary", "divine") end
    expect(table.concat(now, " "):find("reduced by 7", 1, true) ~= nil).toBeTrue()
    expect(M.BOON_SEED["Ultimate Wounding"].rarity).toBe("divine")
    expect(M.BOON_SEED["Ultimate Wounding"].description).toBe("When you would take damage, you will instead receive a grievous wound. Your constitution is reduced by 7.")

    atShrine({ arrive = APOLLYON, block = now, score = real })
    expect(count("shrine sanctify")).toBe(0)
    expect(said("your health will not show the danger; wounds are cured by health applied to the torso")).toBeTrue()
    expect(said("DO NOT SANCTIFY")).toBeFalse(); expect(said("TAKE THIS SHRINE")).toBeFalse()
    expect(count("shrine rebuke")).toBe(0)
    -- The same shrine with autopick off: the same line.
    atShrine({ arrive = APOLLYON, block = now, score = real, on = false })
    expect(said("your health will not show the danger")).toBeTrue(); expect(said("TAKE THIS SHRINE")).toBeFalse()
    -- Another boon of the shrine is a danger: that one is said, whichever comes first.
    local font = { "Font of Creation:", "-----", "Rarity:             divine", "Category:           Defence", "Can echo:           No", "",
      M.BOON_SEED["Font of Creation"].description, "", "-----" }
    for _, order in ipairs({ { font, now }, { now, font } }) do
      local both = {}
      for _, part in ipairs(order) do for _, l in ipairs(part) do both[#both + 1] = l end end
      atShrine({ arrive = APOLLYON, block = both, score = real })
      expect(count("shrine sanctify")).toBe(0); expect(said("DO NOT SANCTIFY")).toBeTrue(); expect(said("Font of Creation")).toBeTrue()
      expect(said("your health will not show the danger")).toBeFalse()
    end
    -- The same real advisor takes the shrine of Lupus: the line above is not a stop for every shrine.
    atShrine({ score = real }); expect(count("shrine sanctify")).toBe(1)

    for k in pairs(M) do if keep[k] == nil then M[k] = nil end end
    for k, v in pairs(keep) do M[k] = v end
    ataxiaAutoPick, bashStats, getEpoch = g[1], g[2], g[3]
  end)

  it("the sanctify line of a shrine we never saw starts nothing", function()
    reset()
    for _, l in ipairs(LUPUS) do if l:find("^Clasping") then game(l) end end
    expect(#cmds).toBe(0); expect(ataxiaTemp.mnemShrine).toBeNil()
  end)
end)

for _, k in ipairs({ "ataxia", "ataxiaBasher", "ataxiaTemp", "yajl", "postHTTP", "getHTTP", "send", "tempTimer", "killTimer",
  "tempRegexTrigger", "killTrigger", "line", "gmcp", "ataxiaWades", "isPrompt" }) do _G[k] = saved[k] end
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
