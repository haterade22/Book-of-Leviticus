-- The states of tools/escape_matrix.py. Not a test file by itself: the tool puts the world of
-- src_new/tests/test_first_swing_2026_12_24.lua before it and defines OUTFILE.
-- A boss (alone, or with one more denizen) stands in our room, Roll Hide is held, we are hurt. For every state one row:
--   state names|health[d]|the last move sent[+shield]|danger level|error
-- Then the sequences (below), whose rows begin with "~".
local out = io.open(OUTFILE, "w")
local W = "Chief Inspector Wavel El-Mellon Cloussoi the Third"
local names = { "followed", "breaks", "noback", "walked", "cool", "xoff", "noesc", "outdoors", "acrobat", "company", "legs", "spent" }
local hps = { 2000, 3300, 3800, 5000 }
local okA, errA = pcall(function()
describe("matrix", function() it("runs", function()
  local n = 0
  for bits = 0, 2 ^ #names - 1 do
    local o, b = {}, bits
    for _, k in ipairs(names) do o[k] = b % 2 == 1; b = math.floor(b / 2) end
    if not (o.walked and o.spent) then
    for _, hp in ipairs(hps) do for _, dying in ipairs({ false, true }) do
      if dying or hp <= 3800 then
      arrive(o.company and { W, "a barrow bat" } or { W }, 25, { hp = hp }); mnemRollHide = true
      M._heldBoons = function() return o.acrobat and { Acrobat = true } or {} end
      M.run.boss = W
      ataxiaBasher.shieldBreakers = o.breaks and { [W] = 1, [W:lower()] = 1, [ataxiaBasher_mobKey(W)] = 1 } or nil
      S.grounded, S.flying, S.flightConfirmed, S._flyNotTook, S._escaping, S.recoverGround = nil, nil, nil, nil, nil, nil
      S.escapeOff(); ataxiaTemp.swarmHold = nil
      if o.noback then M.explore.fromRoom, M.explore.fromDir, MAP.rooms[100].exits = nil, nil, {} end
      if o.followed then ataxiaTemp.mnemBossFollows = { ripple = 25, id = "477001" } end
      if o.walked then S.retreatSpentAt = clock - 5; ataxiaTemp.mnemWalkedOut = { room = 200, from = 100, left = {}, ripple = 25 } end
      if o.spent then S.retreatSpentAt = clock - 5 end
      if o.cool then ataxiaTemp.lastStandCoolUntil = clock + 8 end
      if o.xoff then M.explore.on = false end
      if o.noesc then cfg.swarm.escape = false end
      if o.outdoors then gmcp.Room.Info.details = {} end
      if o.legs then ataxia.afflictions = { brokenleftleg = true, brokenrightleg = true } end
      if dying then S._dyingFastAt = clock - 0.2; ataxiaTemp.mnemRoomHits = { { t = clock - 1, amount = 7000, room = 200, who = "x" } } end
      sent = {}
      local okD, lvl = pcall(ataxiaBasher_dangerLevel)
      local okV, errV = pcall(S.onVitals)
      local mv, sh = "-", ""
      for _, c in ipairs(sent) do
        local m = c:match("setalias lvmove (.+)$"); if m then mv = m end
        if c:find("fly", 1, true) then mv = "fly" end
        if c:find("shield", 1, true) then sh = "+shield" end
      end
      local key = {}
      for _, k in ipairs(names) do if o[k] then key[#key + 1] = k end end
      out:write(table.concat(key, ","), "|", hp, dying and "d" or "", "|", mv, sh, "|", tostring(okD and lvl), "|",
        okV and okD and "" or (tostring(not okV and errV or lvl):gsub("[|\r\n]", " ")), "\n")
      n = n + 1
      timers = {}
      end
    end end end
  end
  expect(n > 1000).toBeTrue()
end) end)

-- THE NEXT DECISIONS: the same boss with a clock, a queue, a balance and an explorer's tick, for LEN seconds. He comes along `lag` s after a
-- step (nil: never) and after a tumble only with `tumblefollow`; `summons`: he does not come, he calls us back into his room 2 s after a step. A
-- tumble without Acrobat stays 4 s. One row for every state:
--   ~state names|29|moves|seconds beside him with no shield that holds him|error
describe("sequences", function() it("runs", function()
  local LEN, STEP = 20, 0.1
  local flags = { "twodoors", "xoff", "noesc", "nopanic", "breaks", "tickfirst", "tumblefollow", "ladder" }
  for _, follow in ipairs({ "never", "soon", "late", "summons" }) do
  for bits = 0, 2 ^ #flags - 1 do
    local o, b, key = {}, bits, { follow }
    for _, k in ipairs(flags) do o[k] = b % 2 == 1; b = math.floor(b / 2); if o[k] then key[#key + 1] = k end end
    if not (follow == "never" and o.tumblefollow) then
    local lag = follow == "soon" and 0.3 or follow ~= "never" and 2 or nil
    arrive({ W }, 25, { hp = 3300 }); mnemRollHide = true
    M._heldBoons = function() return {} end
    M.run.boss = W
    ataxiaBasher.shieldBreakers = o.breaks and { [W] = 1, [W:lower()] = 1, [ataxiaBasher_mobKey(W)] = 1 } or nil
    ataxiaBasher.chaseRecord = nil
    S.grounded, S.flying, S.flightConfirmed, S._flyNotTook, S._escaping, S.recoverGround, S._chasePend = nil, nil, nil, nil, nil, nil, nil
    S.escapeOff(); ataxiaTemp.swarmHold = nil
    ataxia.defences = ataxia.defences or {}
    ataxia.defences.shield = nil
    if o.xoff then M.explore.on = false end
    if o.noesc then cfg.swarm.escape = false end
    if o.nopanic then cfg.swarm.panic = false end
    MAP.rooms = { [100] = { visited = true, exits = { west = 200 } }, [200] = { visited = true, exits = { east = 100 } } }
    if o.twodoors then MAP.rooms[100].exits.south = 400; MAP.rooms[400] = { visited = true, exits = { north = 100 } } end
    local oldTimer, oldKill, oldTick = tempTimer, killTimer, M._scheduleTick
    local start, pend, alias, queued, tumbling, bossAt, beside, moves, fault, tick = clock, {}, nil, nil, nil, 200, 0, {}, nil, nil
    local traced = TRACE == table.concat(key, ",")
    local function say(text) if traced then out:write(string.format("# %5.1f room %s  %s\n", clock - start, tostring(MAP.current), (text:gsub("|", "/")))) end end
    local rowsSeen = #rows
    local function try(f, ...) local ok, e = pcall(f, ...); if not ok and not fault then fault = tostring(e) end end
    tempTimer = function(sec, fn) pend[#pend + 1] = { at = clock + (tonumber(sec) or 0), fn = type(fn) == "function" and fn or function() end }; return #pend end
    killTimer = function(id) if pend[id] then pend[id].fn = nil end end
    M._scheduleTick = function(sec) if tick then killTimer(tick) end; tick = tempTimer(sec or 0.45, function() tick = nil; if M.explore.on then try(S.onTick) end end) end
    local function list()
      ataxia.denizensHere = bossAt == MAP.current and { [477001] = W } or {}
      ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = MAP.current, clock
    end
    local function go(dir, how)
      local from, to = MAP.current, MAP.rooms[MAP.current].exits[LONG[dir]]
      moves[#moves + 1] = how .. " " .. dir
      say("== " .. how .. " " .. dir)
      if not to then return end
      ataxia.defences.shield = nil
      M.explore.fromRoom, M.explore.fromDir = from, dir
      MAP.current, gmcp.Room.Info.num = to, to
      list(); try(S.onRoomInfo)
      if S.escapeCheckRoom then try(S.escapeCheckRoom) end
      if how == "tumble" then try(S.onTumbleDone) end
      if lag and (how ~= "tumble" or o.tumblefollow) and bossAt == from then
        tempTimer(lag, function()
          if MAP.current ~= to then return end
          if follow ~= "summons" then bossAt = to; list(); say("the boss comes along"); return end
          say("the boss summons us back")
          try(S.onSummoned, W)
          MAP.current, gmcp.Room.Info.num = from, from
          list(); try(S.onRoomInfo)
          if S.escapeCheckRoom then try(S.escapeCheckRoom) end
          M._scheduleTick(0.45)
        end)
      end
      M._scheduleTick(0.45)
    end
    local seen, nextPrompt = 0, clock + (o.tickfirst and 0.6 or 0.4)
    sent = {}
    M._scheduleTick(0.5)
    for _ = 1, LEN / STEP do
      clock = clock + STEP
      if bossAt == MAP.current and (o.breaks or not ataxia.defences.shield) then beside = beside + STEP end
      if queued and not tumbling then
        local dir = queued:match("tumble (%a+)")
        if dir then
          tumbling = dir; try(S.onTumbleStart, dir)
          tempTimer(4, function() tumbling = nil; go(dir, "tumble") end)
        else
          go(queued:match("(%a+)$"), queued:find("leap", 1, true) and "leap" or "walk")
        end
        queued = nil
      end
      for id = 1, #pend do local p = pend[id]; if p.fn and p.at <= clock then local f = p.fn; p.fn = nil; f() end end
      if clock >= nextPrompt then
        nextPrompt = nextPrompt + 0.5
        if not o.ladder then -- the basher's handler comes first in the game; `ladder`: it does not ask
          local ok, level = pcall(ataxiaBasher_dangerLevel)
          if not ok then fault = fault or tostring(level) end
          if level == "shield" and not tumbling then -- a last stand: up half a second later, until we leave
            local room = MAP.current
            tempTimer(0.5, function() if MAP.current == room and not tumbling then ataxia.defences.shield = true; say("the shield is up") end end)
          end
        end
        try(S.onVitals)
      end
      while seen < #sent do
        seen = seen + 1
        local c = sent[seen]
        local m = c:match("setalias lvmove (.+)$")
        if m then alias = m
        elseif c:find("lvmove", 1, true) and c:find("queue add", 1, true) then queued = alias
        elseif c:find("^cq all") or c:find("clearqueue", 1, true) then queued = nil end
        say("send " .. c)
      end
      while traced and rowsSeen < #rows do rowsSeen = rowsSeen + 1; say("[" .. tostring(rows[rowsSeen].act) .. "] " .. rows[rowsSeen].why) end
    end
    tempTimer, killTimer, M._scheduleTick = oldTimer, oldKill, oldTick
    out:write("~", table.concat(key, ","), "|29|", #moves == 0 and "-" or table.concat(moves, " "), "|", string.format("%.1f", beside), "|",
      fault and (fault:gsub("[|\r\n]", " ")) or "", "\n")
    end
  end end
  expect(true).toBeTrue()
end) end)
end)
if not okA then out:write("BROKEN||||" .. tostring(errA):gsub("[|\r\n]", " ") .. "\n") end
out:close()
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
