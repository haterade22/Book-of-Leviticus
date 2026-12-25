--[[mudlet
type: script
name: Sky Rest
hierarchy:
- Levi_Ataxia
- Ataxia
- Mnemosyne
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    A BOSS WHO FOLLOWS US EVERYWHERE DOES NOT FOLLOW US INTO THE AIR (v4.7.854).

    OURS, 2026-12-23, ripple 25, dead at 14:12:02 and 14:14:28: Chief Inspector Wavel stood beside us 0.40 to 1.04 s after each of three ways out. He
    needs about 41 s to die at the 1,357 damage a second we dealt him, and we lived 28 and 21 s. The rule of v4.7.833 is right that a step on foot is
    lost there; it left us no rest at all. The room with the open sky (the hover's room) was two steps and one step away, and nothing looked for it.
    A boss whose CONSIDER says "It will track foes who flee." came along at 9 of 10 of our ways out; one without the line at 0 of 78
    (kb/mechanics/denizen-chase.md, "The bosses: the line decides").

    WHAT THE AIR IS WORTH, OURS, 12 raw records of 2026-12-21 to -24: 37 flights, nobody of 26 kinds below reached us in 29 of them; 7 were
    dragged down within 1.3 s (6 over an elite Quisalis assassin, 1 over a constable and a detective), and what can fly came up in 3. In 16 hovers of 2.7 to 22.6 s no
    target had more health after it than before, so each rest keeps what we have dealt (kb/mechanics/flight-in-the-tower.md).

    WHAT THIS FILE DOES
      1. It keeps the rooms of this ripple in which we saw no "indoors" (S._noteSky).
      2. With the ripple's boss here, and he follows, an escape goes to such a room when it is at most SKY_STEPS known steps away: a WALK, which costs no
         balance, so that the FLY has it (S._skyDoor, S._beginSky). From there the hover of 009 takes over (S._skyArrived).
      3. Against him the rest starts at SKY_LINE % of our health, not at the escape line (S._skyLine): the way there takes a second or two.
      4. One drag no longer grounds the whole ripple when who stood below is known and is not here (S._dragClear).
    Every other escape is as it was: no boss who follows, no such room, no flight of ours, or the step failed here a moment ago (SKY_RETRY s).

    OPEN (docs/live-checks.md): whether Wavel drags a flyer down. If he does, it is learned once, for his kind (S._blameDrag), and the ladder is as before.
    Session state on ataxiaTemp: mnemSky, mnemSkyStep, mnemSkyWay, mnemSkyFailed, mnemDragBlame, mnemFlew. Saved: ataxiaBasher.dragKinds.
]]--

ataxia.mnemosyne = ataxia.mnemosyne or {}
local M = ataxia.mnemosyne
M.swarm = M.swarm or {}
local S = M.swarm

S.SKY_LINE = 55      -- % of our health at which the rest in the air starts against a boss who follows
S.SKY_STEPS = 2      -- known steps to the open sky, at most: both deaths had it within two
S.SKY_RETRY = 10     -- s: a way to the sky that did not take us out of this room is not tried again for so long
S.SKY_STEP_MAX = 8   -- s: a step that has not left the room by then has failed (the watch says so sooner)
S.SKY_WAY = 6        -- s: on the way he is a step behind us, and it is still his fight
S.SKY_LIST = 1.5     -- s: after a drag, the wait for the list of the room where we want to fly
local DRAGS = { ["elite quisalis assassin"] = true } -- OURS: 6 of the 7 drags

local function now() return (getEpoch and getEpoch()) or os.time() end
local function rippleNo() return (M.run and tonumber(M.run.ripple)) or 0 end
local function here() return M.map and M.map.current end
local function demented() return M.map ~= nil and M.map.drActive ~= nil and M.map.drActive() and true or false end
local function temp() ataxiaTemp = ataxiaTemp or {} return ataxiaTemp end
local function class() local st = gmcp and gmcp.Char and gmcp.Char.Status return (st and st.class) or "?" end
local function keyOf(name) return (ataxiaBasher_mobKey and ataxiaBasher_mobKey(name)) or tostring(name):lower() end

-- 1. THE ROOMS WITH AN OPEN SKY. The game marks a room "indoors" in Room.Info's details; no mark, and FLY goes. "Nothing" is the tower's own hall. Not from
-- the air (the name says "Flying above"), and not under dementia, where the room is an invention.
function S._noteSky()
  if S._gmcpFlying() then
    if S.flying then temp().mnemFlew = class() end -- we took off by ourselves: this class has a flight, whatever the artefact list says (a fly that never took ends it, 009)
    return false
  end
  local info = gmcp and gmcp.Room and gmcp.Room.Info
  local num = info and tonumber(info.num)
  if not (num and ataxiaBasher and ataxiaBasher.inMnemosyne) or type(info.details) ~= "table" then return false end
  if S._indoors() or info.environment == "Nothing" or demented() then return false end
  for _, d in pairs(info.details) do if d == "underwater" then return false end end
  local T = temp()
  if type(T.mnemSky) ~= "table" or T.mnemSky.ripple ~= rippleNo() then T.mnemSky = { ripple = rippleNo(), rooms = {} } end
  T.mnemSky.rooms[num] = true
  return true
end

function S._flightKnown()
  if ataxia_artefact and ataxia_artefact("flying") then return true end
  return ataxiaTemp ~= nil and ataxiaTemp.mnemFlew == class()
end

-- 2. WHOM WE FLY FROM. The ripple's boss, here, who came along once this ripple or whose kind follows (S.chases, CONSIDER). Others may stand with him: in the
-- second death it was a phantom grizzly bear. Nil and why; the third value says that who stands here would reach us in the air.
function S._skyBoss()
  if S._noteBoss then S._noteBoss(S._retreat) end -- the basher can ask before this prompt's S._checkPursuit, as in S._loneFollower
  local f = ataxiaTemp and ataxiaTemp.mnemBossFollows
  local boss
  for id, name in pairs(S._namesHere()) do
    local key = keyOf(name)
    local row = ataxiaBasher and type(ataxiaBasher.denizenResist) == "table" and ataxiaBasher.denizenResist[key]
    if type(row) == "table" and row.flyer then return nil, name .. " can fly", true end
    if S._drags(key) then return nil, name .. " drags us out of the air", true end
    if S._isBoss(name) and ((type(f) == "table" and f.ripple == rippleNo() and f.id == tostring(id)) or S.chases(name) == true) then boss = name end
  end
  if boss then return boss end
  return nil, "no boss here who follows us"
end

-- A step may go through this door: no lava, no icewall of ours on either side, nobody left alive behind it.
local function shut(num, long)
  local MAP = M.map
  local dest = MAP.rooms[num].edges[long]
  if M.edgeIsLava and M.edgeIsLava(num, MAP.shortDir(long)) then return true end
  local near, far = S._wallStands(num), S._wallStands(dest) -- a wall pull that still waits is no wall: our way takes the queue, and its order with it (S._forgetUnraised)
  if near == true or (near and MAP.normDir(near) == long) then return true end
  if far == true or (far and MAP.normDir(far) == (MAP.OPPOSITE and MAP.OPPOSITE[long])) then return true end
  return S._leftAlive(dest)
end

-- Did a way to the sky fail in this room a moment ago? The move watch gave it up, or we still stand here SKY_STEP_MAX s later. Kept here, for S.reset takes the watch down.
function S._skyFailed(cur)
  local T, t = temp(), now()
  local st = T.mnemSkyStep
  if type(st) == "table" and st.from == cur then
    local w = S._moveWatch
    if (w and w.room == cur and w.lost) or t - st.at > S.SKY_STEP_MAX then
      T.mnemSkyStep, T.mnemSkyFailed = nil, { room = cur, at = t }
    end
  end
  local f = T.mnemSkyFailed
  return type(f) == "table" and f.room == cur and t >= f.at and t - f.at < S.SKY_RETRY
end

-- What closes this way out, indoors and outdoors alike, or nil. The panic tumble and the hit and run stand back for it (S._skyLine), so it never says "open" where S._beginEscape says no.
local function closed()
  local s = S._cfg()
  if not S._enabled() then return "swarm tactics do not run" end
  if s.escape == false or s.sky == false then return "switched off" end
  if S._otherWayOut() then return "another way out has its own door" end
  if S.moveLocked() then return "a tumble is in flight" end
  return S._standOwnsMove() or S._escapeBoundWhy()
end

-- 3. THE WAY THERE: the first step, the room behind it and how many steps; or nil and why not. Nothing is sent or spent. `free`: as if nothing bound us (a held escape
-- says what it does once we are free). Outdoors the hover goes from where we stand, so this has no answer.
function S._skyDoor(free)
  local MAP, cur, why = M.map, here(), closed()
  if why then return nil, why end
  if not S._indoors() then return nil, "we stand outdoors" end
  if cur == nil or not (MAP and MAP.rooms and MAP.rooms[cur]) or demented() then return nil, "the map does not know the way" end
  local sky = ataxiaTemp and ataxiaTemp.mnemSky
  if type(sky) ~= "table" or sky.ripple ~= rippleNo() then return nil, "no room with an open sky seen this ripple" end
  if not S._flightKnown() then return nil, "no flight of ours is known" end
  local boss, bossWhy, reached = S._skyBoss()
  if not boss then
    local way = ataxiaTemp.mnemSkyWay
    if reached or type(way) ~= "table" or way.ripple ~= rippleNo() or now() - way.at > S.SKY_WAY then return nil, bossWhy end
  end
  local can, no = S._canFly(true)
  if not can and not (free and tostring(no):find("^bound")) then return nil, no end -- it asks for the web last: any other reason stands when we are free too
  if M.roomLava and M.roomLava() then return nil, "we stand in lava" end
  if S._legsOut() then return nil, "both legs are out: no walk" end -- one leg: "You slowly hobble", 1 s; the tumble is 4 s
  if S._icyHere(cur) then return nil, "a walk slips on this ice" end
  if S._skyFailed(cur) then return nil, "the way to the sky did not go a moment ago" end
  local ring, seen = { { num = cur } }, { [cur] = true } -- room by room outwards, SKY_STEPS deep: a prompt can ask
  for steps = 1, S.SKY_STEPS do
    local wider, best, to = {}, nil, nil
    for _, r in ipairs(ring) do
      for long, dest in pairs(MAP.rooms[r.num].edges) do
        if not seen[dest] and MAP.rooms[dest] and not shut(r.num, long) then
          seen[dest] = true
          local first = r.first or MAP.shortDir(long)
          wider[#wider + 1] = { num = dest, first = first }
          if sky.rooms[dest] and (not to or dest < to) then best, to = first, dest end
        end
      end
    end
    if best then
      local listed, noDoor = S._doorListed(best)
      if not listed then return nil, noDoor end
      return best, S._exitDest(best), steps
    end
    ring = wider
  end
  return nil, "no open sky within " .. S.SKY_STEPS .. " steps"
end

-- Against him the rest starts here: his name, or nil. Indoors with a way to the sky, outdoors where the hover goes. `hp` 0 asks only whether that rest can start now: the
-- panic tumble and the hit and run's alarm leave it the moment.
function S._skyLine(hp)
  if (hp > S.SKY_LINE and not S._panicHpHit(hp)) or closed() then return nil end
  local boss = S._skyBoss()
  if not boss then return nil end
  if S._indoors() then return S._skyDoor() and boss or nil end
  return S._flightKnown() and S._canHover(true) and boss or nil
end

function S._skyWhyNot()
  local goes, why
  if S._indoors() then goes, why = S._skyDoor() else goes, why = S._canHover(true) end
  return "no rest in the air from here: " .. tostring(not goes and why or "the step did not go")
end

-- 4. THE STEP. An escape like the others (S._beginEscape), so the hold, the watch and the escape's own clock are theirs; only the door and the verb are ours, and the one
-- retreat is not spent: it is no second room to fight in. True when it went out.
function S._beginSky(why)
  local dir, dest, steps = S._skyDoor()
  if not dir then return false end
  local T, cur, t = temp(), here(), now()
  local way = type(T.mnemSkyWay) == "table" and T.mnemSkyWay or {}
  T.mnemSkyWay = { boss = S._skyBoss() or way.boss, at = t, ripple = rippleNo() }
  T.mnemSkyStep = { from = cur, to = dest, dir = dir, at = t, ripple = rippleNo(), spent = S.retreatSpentAt }
  S._escapeNo = nil
  S._fled = { room = cur, num = S._roomNum(), at = t }
  S._noteEscape(cur)
  S._escaping = true
  S.escapeOn(why or "low HP")
  S._escapeStartedAt = t
  S.state, S.mode = "pulling", "escape"
  S.swarmRoom, S.funnelRoom = cur, nil
  S.backShort, S.backLong, S.fwdShort = dir, nil, nil
  S.peakFollowers, S.announcedFollow = 0, false
  S._armRecoverHold()
  S._tacticalGo(dir, (why or "<indian_red>LOW HP<reset>") .. " -- <cyan>" .. tostring(T.mnemSkyWay.boss) .. " follows on foot: to the open sky, "
    .. steps .. (steps == 1 and " step" or " steps") .. "<reset>")
  if S.state == "pulling" then return true end
  T.mnemSkyStep, T.mnemSkyFailed = nil, { room = cur, at = t } -- refused at the last moment (S._tacticalGo)
  return false
end

-- The tactic is over (S.reset): the step is nobody's, and a later way out must not take it for its own. One that had failed by then keeps its pause.
function S._skyEnd()
  local T = ataxiaTemp
  if not T then return end
  if T.mnemSkyT then pcall(killTimer, T.mnemSkyT); T.mnemSkyT = nil end
  if T.mnemSkyStep then S._skyFailed(here()); T.mnemSkyStep = nil end
end

-- The watch gave the step up. At 36 to 55% health nobody else wants to leave, and we stood here with our attack held until the explorer's timer ended it (4 to 5.5 s): so the
-- tactic ends here, and we fight on or the ladder acts, on this same prompt.
function S._skyLost()
  local w = S._moveWatch
  if S.state ~= "pulling" or not (w and w.lost) or S.moveLocked() then return false end -- a tumble that began after all runs on
  local st, f = temp().mnemSkyStep, temp().mnemSkyFailed
  local from = type(st) == "table" and st.from
  -- Whoever asked for the way first (the basher's alarm, a slow climb) has already turned the step into the mark of a failure: one of this escape counts too.
  if not from and type(f) == "table" and f.at > (tonumber(S._escapeStartedAt) or math.huge) then from = f.room end
  if w.room ~= from then return false end
  if M._disarmMove then M._disarmMove() end
  S.reset("the way to the sky was lost")
  return true
end

-- The verb of that step: a WALK. A jump takes 1.0 s of balance and a tumble about 4 s (OURS), and the FLY needs the balance. A step that was blocked or lost
-- goes again as the jump; S.moveVerb's tumble only where our legs refuse the jump (Roll Hide's tumble lost no boss: he was beside us 0.06 s after one),
-- and on ice, where a walk slips too (129 of 176, OURS; 51 of 51 tumbles landed).
function S._skyVerb(dir, verb)
  local st = ataxiaTemp and ataxiaTemp.mnemSkyStep
  if type(st) ~= "table" or st.from ~= here() or st.dir ~= dir or S.state ~= "pulling" then return verb end
  if S._icyHere(st.from) then return verb end
  -- No walk into our own wall: it can rise after all, in the packet of our order (S.onIcewall). The jump crosses it, and with a hurt leg the tumble.
  local hurt = S._oneLegOut() or S._hamstrung()
  if S._wallOnDoor(dir) then
    if hurt then return "tumble" end
  elseif (tonumber(S._moveResendCarry) or 0) < 1 then
    return "walk"
  end
  if verb == "tumble" and not hurt and S._cfg().leap ~= false then
    return ataxiaBasher_isMounted and ataxiaBasher_isMounted() and "mountjump" or "leap"
  end
  return verb
end

-- 5. THE LANDING, on the room's own message and again at the head of S.onVitals: whichever handler comes first. Outdoors we fly, indoors the next step goes. When neither
-- goes, it is an escape that landed, and 009 has its rules for that. `late`: asked again by our own timer.
local KEEP = { "state", "mode", "_escaping", "retreatSpentAt", "_escapeStartedAt", "_lastEmergencyAt", "swarmRoom", "backShort" }
local function again(sec)
  local T = temp()
  if T.mnemSkyT then pcall(killTimer, T.mnemSkyT) end
  T.mnemSkyT = tempTimer(sec, function() T.mnemSkyT = nil; pcall(S._skyArrived, true) end)
  return false
end
function S._skyArrived(late)
  local T = ataxiaTemp
  local st = T and T.mnemSkyStep
  if type(st) ~= "table" then return false end
  local cur, info = here(), gmcp and gmcp.Room and gmcp.Room.Info
  local num = info and tonumber(info.num)
  if cur == nil or num == st.from then return false end
  -- The map, or the explorer's own look at the arrival (it takes its armed move down), has not had its turn on this message.
  local X = M.explore
  if not late and (cur ~= num or (X and X.moving and X.fromRoom == st.from)) then return again(0) end
  if cur == st.from then return false end
  if S.state ~= "pulling" or not S._escaping or st.ripple ~= rippleNo() then T.mnemSkyStep = nil return false end
  S._noteLanding()
  if cur ~= st.to then -- thrown or led elsewhere
    T.mnemSkyStep, T.mnemSkyFailed = nil, { room = cur, at = now() }
    return false
  end
  st.landedAt = st.landedAt or now()
  local keep = {}
  for _, k in ipairs(KEEP) do keep[k] = S[k] end
  S.state, S.mode, S._escaping, S.retreatSpentAt = "idle", nil, nil, st.spent
  S._escapeStartedAt, S._lastEmergencyAt, S.swarmRoom, S.backShort = nil, nil, nil, nil
  T.mnemSkyStep = nil -- S._beginSky writes the next one
  if S._beginEscape("<cyan>on the way to the open sky<reset>", true) then
    S._lastEmergencyAt = now()
    if S.state == "recovering" then S._stopMoveWatch("arrived") end
    return true
  end
  for _, k in ipairs(KEEP) do S[k] = keep[k] end
  -- After a drag the hover asks who stands below, and this room's list can come after the room (88 of 7,208 arrivals, OURS).
  if S.grounded and not S._roomListProven() and now() - st.landedAt < S.SKY_LIST then
    T.mnemSkyStep = st
    return again(0.1)
  end
  S._why("hold", S._escapeNo or S._skyWhyNot(), "sky")
  return false
end

-- 6. WHO DRAGGED US DOWN. One drag grounded us for the whole ripple (v4.7.180). OURS: he does it within 1.3 s of the take-off or not at all, 7 of 37 flights, and in the
-- ripple of the two deaths it had been a constable and a detective, both dead three and a half minutes before Wavel killed us. So the drag is laid on who stood in
-- the room when we sent the FLY (S._noteRoomIds keeps their kinds) and on who stands there when we are down: a boss comes 0.4 to 1.0 s behind us, after the FLY, and the game
-- sends no list with a drag; our `ql` has it 0.14 s later (S._blameList). Where none of them stands we may fly again. A second drag, a flyer or a knock-down (S._skyUnsafe): never again this ripple.
function S._drags(key)
  return DRAGS[key] == true or (ataxiaBasher ~= nil and type(ataxiaBasher.dragKinds) == "table" and ataxiaBasher.dragKinds[key] == true)
end
function S._blameDrag()
  local T, cur = temp(), here()
  local rec, kinds = T.mnemRoomIds, {}
  if type(rec) == "table" and rec.room == cur and not rec.empty and type(rec.names) == "table" then
    for id, key in pairs(rec.names) do
      if not (rec.slain and rec.slain[id]) then kinds[key] = true end
    end
  end
  T.mnemDragBlame = { ripple = rippleNo(), room = cur, at = now(), kinds = kinds, open = true, last = S.grounded and true or nil }
  return not S.grounded
end
-- The list in hand at a drag is the sky's, and empty: only one that came after it is the ground's.
local function listSince(d) return S._roomListProven() and (tonumber(ataxiaTemp.denizensRoomAt) or 0) > (tonumber(d.at) or 0) end
-- The list that answers our `ql`: whoever stands there now is under the same suspicion. One kind in all, and it is his nature. Out of the room before the list came, or
-- nobody known: what we have stands, and nothing is learned.
function S._blameList()
  local d = ataxiaTemp and ataxiaTemp.mnemDragBlame
  if type(d) ~= "table" or not d.open then return false end
  local seen = d.room == here() and d.ripple == rippleNo()
  if seen and not listSince(d) then return false end
  d.open = nil
  if seen then for _, key in ipairs(S._kindsHere()) do d.kinds[key] = true end end
  local only = next(d.kinds)
  if only == nil then d.last = true return false end
  if seen and next(d.kinds, only) == nil and ataxiaBasher and not S._drags(only) then
    ataxiaBasher.dragKinds = type(ataxiaBasher.dragKinds) == "table" and ataxiaBasher.dragKinds or {}
    ataxiaBasher.dragKinds[only] = true
    S._why("note", only .. " drags a flyer down: learned", "fly")
  end
  return true
end
function S._dragClear()
  if S._cfg().sky == false then return false end -- `mnem swarm sky off`: one drag grounds the ripple, as before
  S._blameList()
  local d = ataxiaTemp and ataxiaTemp.mnemDragBlame
  if type(d) ~= "table" or d.last or d.ripple ~= rippleNo() or S._gmcpFlying() or not listSince(d) then return false end
  for _, key in ipairs(S._kindsHere()) do
    if d.kinds[key] or S._drags(key) then return false end
  end
  return true
end

-- The exact event: on its prefix gmcp.Room the map still names the room we left.
temp()
if ataxiaTemp.mnemSkyRoomH then pcall(killAnonymousEventHandler, ataxiaTemp.mnemSkyRoomH) end
ataxiaTemp.mnemSkyRoomH = registerAnonymousEventHandler("gmcp.Room.Info", function()
  pcall(S._noteSky)
  pcall(S._blameList)
  pcall(S._skyArrived)
end)
