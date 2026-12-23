--[[mudlet
type: script
name: Leave
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    THE LEAVE KEY: `pvpleave` (docs/plans/pvp-disengage.md, step 3). Nothing here runs without the player's key.
    (`leave` itself is a verb of the game: LEAVE MNEMOSYNE, LEAVE BED, LEAVE WILDERNESS; kb/raw/help.)

    One press sends the best move that is possible now, in this order:
      wings      SAY DUANATHAR(AN), outdoors. OURS (kb/mechanics/wings-escape.md): no balance, 0.12 to 0.14 s, and it
                 works while we are paralysed. Stunned, it waits for the end of the stun.
      fly        a ring of flying, outdoors, not under water, not up already, and only when nobody on us has an ability
                 that brings a flyer down (ataxiaFightState.CLASS, grounds).
      evade      Serpent, EVADE <dir>: "at once losing anyone who may be following you" (record 1211).
      walk
      tumble     on two bad legs, prone on a bad leg, through a wall, or after the room held us. 3.95 to 4.58 s from start
                 to out (OURS, UNCHECKED). Bard and Jester: SOMERSAULT, a faster tumble (records 3152, 687). Their text
                 says that it goes when webbed or paralysed and the record's fields say No, so we wait like for every move.
    The way: the one typed, else the way we came, else the first exit in the order of DIRS. An exit that refused us in
    this room rests for L.DIR_REST s; a wall stops a walk and no tumble (kb/mechanics/walls-and-jumps.md).

    ONE QUEUE ENTRY. `stand` and the move go into the alias `lvmove`, then `queue addclearfull free lvmove` (a `;` chain
    would queue `stand` only: .claude/AGENTS.md, "chain is NOT one queue entry"). Wings and a slowed move go past the
    queue, so `clearqueue all` takes the waiting round out before them.

    PARALYSED, WEBBED, OFF BALANCE: the press is not lost. A `free` queue entry is taken and runs at the cure: OURS, `E`
    0.24 s and `S` 1.38 s after the press, 0.01 and 0.00 s after the cure (2026-11-08_150356_Proficy.log and
    2026-11-11_102901_Ysindrolir.log; UNCHECKED). An order that fails or is stopped takes its entry out of the queue.

    THE HOLD. While the order waits, L.filter (called by the send wrapper, misc_scripts/031) judges each PIECE of each line:
    see "The hold of the dispatcher" below. The attack keys build no round at all (ataxia/003, ataxia_pvpPress). It ends
    when the room changes or we fly, when the game refuses the last way out, with `pvpleave stop`, or L.MAX s after the
    last press.
]]--

ataxiaLeave = ataxiaLeave or {}
local L = ataxiaLeave

-- s: the longest common balance (5.00 BASE, kb/classes/abilities.json) and the slowest tumble (4.58 OURS, UNCHECKED).
L.MAX = 10
L.WINGS_WAIT = 1.5  -- s: the wings answer in 0.14 s (OURS); later than this the room did not let us go
L.IDLE_WAIT = 1     -- s able to move, the order not begun: it is lost, send it again
L.SLOW_MARGIN = 0.5 -- s: the same when slowed, on top of the gap in which a new command cancels the waiting one (003)
L.DIR_REST = 15     -- s an exit that refused us is not offered
L.TRIES = 3         -- moves for one press
L.CALL_GAP = 10     -- s between two party lines
L.SAY_GAP = 5       -- s between two lines about held attacks

local LINE = "queue addclearfull free lvmove"
local DIRS = { "n", "e", "s", "w", "ne", "se", "sw", "nw", "up", "down", "u", "d", "out", "in" }
local LONG = { north = "n", east = "e", south = "s", west = "w", northeast = "ne", southeast = "se", southwest = "sw",
  northwest = "nw", up = "u", down = "d" }
local IS_DIR = {}
for _, d in ipairs(DIRS) do IS_DIR[d] = true end
for d in pairs(LONG) do IS_DIR[d] = true end
-- What stops every move until it ends (a `free` entry waits for it). The swarm's list is S._bound.
local STUNNED = { "stun", "stunned", "sleeping", "sleep", "unconsciousness", "constricted", "snared" }

local function now() return getEpoch() end
local function affs() return (ataxia and ataxia.afflictions) or {} end
local function up(v) return v ~= nil and v ~= false and v ~= 0 end
local function swarm() return ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm or nil end
local function stunned()
  for _, aff in ipairs(STUNNED) do if up(affs()[aff]) then return aff end end
  return nil
end
-- Aeon, or the retardation of the room (ataxia/003): only the last command happens, and late.
local function slowed()
  return up(affs().aeon) or up(affs().retardation) or (ataxia_roundSlow ~= nil and ataxia_roundSlow() == true)
end

-- Session state: never under the saved `ataxia`. Full shape at each read.
local function st()
  ataxiaTemp = ataxiaTemp or {}
  local s = ataxiaTemp.leave
  if type(s) ~= "table" then
    s = {}
    ataxiaTemp.leave = s
  end
  s.no = s.no or {}
  return s
end

local function info() return gmcp and gmcp.Room and gmcp.Room.Info or nil end
local function room() local i = info(); return i and i.num ~= nil and tostring(i.num) or nil end
local function hunting() return ataxiaBasher and (ataxiaBasher.enabled or ataxiaBasher.inMnemosyne) end
local function airborne()
  local i = info()
  return i and type(i.name) == "string" and i.name:find("^Flying above") ~= nil or false
end
local function roomIs(what)
  local d = info() and info().details
  for _, x in pairs(type(d) == "table" and d or {}) do if x == what then return true end end
  return false
end

-- A refusal in this room: `what` is "wings", "fly", "evade w", "exit w" (no such way), "foot w" or "tumble w" (a wall);
-- "hinder" = the room held us.
local function refusedHere(what)
  local s, r = st(), room()
  local n = s.no[what]
  return n and n.room == r and now() < n.untilAt and n.why or nil
end
local function refuse(what, why, secs)
  st().no[what] = { room = room(), untilAt = now() + (secs or L.DIR_REST), why = why }
end

-- What we must wait for, or nil: the swarm's own list (it reads afflictions only, so it works outside the tower).
function L.bound()
  local S = swarm()
  if S and S._bound then
    local yes, by = S._bound()
    if yes then return by end
  else
    for _, aff in ipairs(ataxiaDanger and ataxiaDanger.BLOCKERS or {}) do if up(affs()[aff]) then return aff end end
  end
  return stunned()
end

-- Nil when a flight is possible, else why not. Facts of this room and of those on us only: the tower's S._canFly also reads
-- its own switch, its ripple and its affixes, which say nothing in a duel.
local function noFly()
  if not (ataxia_artefact and ataxia_artefact("flying")) then return "no ring of flying known (aconfig artefact scan)" end
  if airborne() then return "we are in the air" end
  if roomIs("indoors") then return "indoors" end
  if roomIs("underwater") then return "under water" end
  local classes, F = {}, ataxiaFightState
  for _, h in pairs(classDetect and classDetect.state and classDetect.state.hits or {}) do classes[h.class or "?"] = true end
  local facing = F and F.facing and F.facing()
  if facing then classes[facing] = true end
  for cls in pairs(classes) do
    local row = F and F.CLASS and F.CLASS[cls:find("Dragon") and "Dragon" or cls]
    if row and row.grounds[1] then return row.grounds[1] .. " (" .. cls .. ") brings us down" end
  end
  return refusedHere("fly")
end

-- The way for `how` ("foot" or "tumble"): the one asked for, else back, else the first exit that did not refuse us.
-- Returns it, or nil and why.
function L.way(dir, how)
  local exits = info() and info().exits
  if type(exits) ~= "table" or next(exits) == nil then return nil, "no exit" end
  local last, why = st().from, "no exit"
  local function free(d)
    if exits[d] == nil then return false end
    local no = refusedHere("exit " .. d) or refusedHere((how or "foot") .. " " .. d)
    if no then why = no end
    return not no
  end
  if dir then
    dir = LONG[dir] or dir
    if exits[dir] == nil then dir = dir == "u" and "up" or dir == "d" and "down" or dir end
    if exits[dir] == nil then return nil, "no exit " .. dir end
    if free(dir) then return dir end
    return nil, why .. " " .. dir
  end
  for _, d in ipairs(DIRS) do
    if last and tostring(exits[d]) == last and free(d) then return d end
  end
  for _, d in ipairs(DIRS) do if free(d) then return d end end
  return nil, why
end

-- Every move, the best first. blocked = it cannot go; wait = it goes when that ends.
function L.options(dir)
  local out, a, S = {}, affs(), swarm()
  local waits = L.bound()
  local class = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class

  if not dir then
    local word = ataxia_wings and ataxia_wings()
    out[#out + 1] = { kind = "wings", text = "WINGS", cmds = { word or "" }, wait = stunned(),
      blocked = not word and "no wings known" or roomIs("indoors") and "indoors" or refusedHere("wings") }
    local oneLeg = S and S._oneLegOut and S._oneLegOut()
    out[#out + 1] = { kind = "fly", text = "FLY", cmds = oneLeg and { "fly" } or { "stand", "fly" }, wait = waits, blocked = noFly() }
  end

  local foot, why = L.way(dir, "foot")
  local roll, rollWhy = L.way(dir, "tumble")
  local w, r = foot or "?", roll or "?"
  local both = S and S._legsOut and S._legsOut() or false
  local one = both or (S and S._oneLegOut and S._oneLegOut()) or false
  local legs = both and "both legs are out" or (one and up(a.prone)) and "prone on a bad leg" or nil
  local feet = {}
  if class == "Serpent" then
    feet[#feet + 1] = { kind = "evade", way = foot, text = "EVADE " .. w:upper(), cmds = { "stand", "evade " .. w }, wait = waits,
      blocked = not foot and why or legs or refusedHere("evade " .. w) }
  end
  feet[#feet + 1] = { kind = "walk", way = foot, text = "WALK " .. w:upper(), cmds = { "stand", w }, wait = waits,
    blocked = not foot and why or legs }
  local verb = (class == "Bard" or class == "Jester") and "somersault" or "tumble"
  local tumble = { kind = "tumble", way = roll, text = verb:upper() .. " " .. r:upper(), cmds = { verb .. " " .. r }, wait = waits,
    blocked = not roll and rollWhy or nil }
  if refusedHere("hinder") then table.insert(feet, 1, tumble) else feet[#feet + 1] = tumble end
  for _, o in ipairs(feet) do out[#out + 1] = o end
  return out
end

-- The move that `pvpleave` sends now, or nil and why there is none. A move that can go at once beats one that waits.
function L.best(dir)
  local skipped, waiting, why = {}, nil, nil
  for _, o in ipairs(L.options(dir)) do
    if o.blocked then
      skipped[#skipped + 1] = o
      why = o.blocked
    elseif o.wait then
      waiting = waiting or o
    else
      o.skipped = skipped
      return o
    end
  end
  if waiting then
    waiting.skipped = skipped
    waiting.text = waiting.text .. " AFTER " .. (waiting.wait == "impaled" and "WRITHE (IMPALED)" or waiting.wait:upper())
    return waiting
  end
  return nil, why or "no exit"
end

local function say(text) if leviEcho then leviEcho("def", text) end end
local function record(action, why)
  if ataxia_decision then pcall(ataxia_decision, "leave", action, why) end
end

-- ----------------------------------------------------------------------------------------------------------------
-- The order
-- ----------------------------------------------------------------------------------------------------------------

-- A line of our own: the hold lets it through.
local own
local function out(cmd)
  own = cmd
  send(cmd, false)
  own = nil
end

-- The end of the order. ended: nil = we are out, "failed", "stopped". A move that waits in the queue does not outlive it.
function L.finish(why, ended)
  local s = st()
  local o = s.order
  if not o then return false end
  s.order = nil
  if s.timer then pcall(killTimer, s.timer); s.timer = nil end
  if ended and o.queued and not o.started then send("clearqueue free", false) end
  record("end", why)
  if ended == "failed" then say("<indian_red>NOT OUT<NavajoWhite> -- " .. why .. ".") end
  if not ended and ataxiaFightState and ataxiaFightState.onLeft then pcall(ataxiaFightState.onLeft) end
  return true
end

-- The order that waits, or nil. Every end that can be read here is read here, so a lost timer cannot keep the hold.
function L.order()
  local o = ataxiaTemp and ataxiaTemp.leave and ataxiaTemp.leave.order
  if not o then return nil end
  if hunting() then -- the basher and the tower have their own hold
    L.finish("hunting", "stopped")
    return nil
  end
  if room() ~= o.room or (airborne() and not o.up) then
    L.finish("out")
    return nil
  end
  if now() - o.at >= L.MAX then
    L.finish(L.MAX .. " s and still here", "failed")
    return nil
  end
  return o
end

local function transmit(o, move)
  o.move, o.kind, o.way, o.text = move, move.kind, move.way, move.text
  o.sentAt, o.ableAt, o.started, o.waits, o.queued = now(), nil, nil, nil, nil
  -- The line is the same for every move, so the repeat rule (ataxia/003) would drop a changed one.
  if ataxiaTemp.roundRepeat then ataxiaTemp.roundRepeat.armed = false end
  local cmd, slow = move.cmds[#move.cmds], slowed()
  local sep = ataxia.settings and ataxia.settings.separator
  if move.kind ~= "wings" and not slow and type(sep) == "string" and sep:find("/", 1, true) then
    -- The game cuts the body of an alias at "/", and so does a client with that separator: one entry for each command.
    o.queued = true
    for i, c in ipairs(move.cmds) do out((i == 1 and "queue addclearfull free " or "queue add free ") .. c) end
  elseif move.kind ~= "wings" and not slow and ataxia_setChainAlias and ataxia_setChainAlias("lvmove", move.cmds) then
    o.queued = true
    out(LINE)
  else
    out("clearqueue all")
    if move.kind == "wings" and stunned() then
      o.waits = "stun" -- a word said under a stun is refused: L.tick sends it at the end of the stun
    elseif slow and up(affs().prone) and move.cmds[1] == "stand" then
      o.waits = "stand" -- one command at a time: the move goes when we are up
      out("stand")
    else
      out(cmd)
    end
  end
  record(move.kind, move.text .. (move.wait and "" or ": now"))
end

-- One party line, only for a key press, only in a group, only with the switch on (`pvpleave call on`, OFF by default).
local function call(text)
  local F, s = ataxiaFightState, st()
  if not (F and F.cfg and F.cfg("call")) or partyrelay == false or slowed() then return false end
  if #F.attackers(F.GROUP_WINDOW) < 2 and not (classDetect and classDetect.inParty and classDetect.inParty()) then return false end
  if ataxia_partyCallAllowed and not ataxia_partyCallAllowed(nil) then return false end
  if s.callAt and now() - s.callAt < L.CALL_GAP then return false end
  s.callAt = now()
  send("pt " .. text, false)
  return true
end

local function reason()
  local _, sig = (ataxiaFightState and ataxiaFightState.his or function() end)()
  return sig and sig.what or "my call"
end

-- One line in L.SAY_GAP s for things that a held key repeats.
local function sayOnce(key, text)
  local s = st()
  if s.saidAt and s.saidKey == key and now() - s.saidAt < L.SAY_GAP then return end
  s.saidAt, s.saidKey = now(), key
  say(text)
end
function L.sayHeld()
  sayOnce("held", "<goldenrod>HELD<NavajoWhite> -- attacks wait until you are out (<cyan>pvpleave stop<NavajoWhite>).")
end

-- We must leave, so paralysis goes before an older asthma or slickness order of ours, at once: the heartbeat speaks only while
-- two lock pieces are up (algedonic_defense_1.0/001; the advice does the same at its LEAVE, 054).
local function paralysisFirst()
  if ataxia_leaveParalysisFirst then pcall(ataxia_leaveParalysisFirst) end
end

local function start(move, asked)
  local s = st()
  if s.timer then pcall(killTimer, s.timer); s.timer = nil end
  local o = { at = now(), room = room(), up = airborne(), asked = asked or false, tries = 1 }
  s.order = o
  transmit(o, move)
  paralysisFirst()
  say("<indian_red>LEAVING<NavajoWhite> -- <white>" .. move.text .. "<NavajoWhite>. Attacks wait (<cyan>pvpleave stop<NavajoWhite>).")
  call(move.wait and ("PEEL ME: " .. move.wait .. ".") or ("LEAVING " .. (move.kind == "wings" and "BY AIR" or move.text) .. ": " .. reason() .. "."))
  if tempTimer then
    s.timer = tempTimer(L.WINGS_WAIT + 0.1, function() st().timer = nil; L.tick() end)
  end
  return true
end

-- A tumble that has begun: another move would break it off or run in the next room.
local function underWay(o)
  if not (o and o.started) then return false end
  sayOnce("moving", "<goldenrod>MOVING<NavajoWhite> -- <white>" .. o.text .. "<NavajoWhite> has begun: a press changes nothing.")
  return true
end

-- THE KEY. Returns true when an order runs after the press.
function L.press(dir)
  if hunting() then
    say("<goldenrod>NOT SENT<NavajoWhite> -- hunting and the tower have their own way out (the ESCAPE button).")
    return false
  end
  dir = dir and (LONG[dir] or dir) or nil
  local o = L.order()
  if underWay(o) then return true end
  if o and (dir or false) == o.asked then
    o.at = now() -- a key that is held down is one wish: the order stays, its time starts again
    L.tick()
    local waits = L.order() ~= nil
    if waits then paralysisFirst() end
    return waits
  end
  local move, why = L.best(dir)
  if not move then
    say("<indian_red>NO WAY OUT<NavajoWhite> -- " .. why .. "." .. (o and (" <white>" .. o.text .. "<NavajoWhite> still waits.") or ""))
    record("hold", "no way out: " .. why)
    if not o then call("PEEL ME: no way out (" .. why .. ").") end
    return o ~= nil
  end
  return start(move, dir)
end

function L.stop()
  if L.finish("stopped by the player", "stopped") then
    say("<grey>STOPPED<NavajoWhite> -- attacks go again.")
    return true
  end
  say("<grey>NONE<NavajoWhite> -- no leave waits.")
  return false
end

-- The move did not go: the next one, for the same press.
local function nextMove(o, why)
  if o.tries >= L.TRIES then return L.finish(why, "failed") end
  local move = L.best(o.asked or nil)
  if not move then return L.finish(why, "failed") end
  o.tries = o.tries + 1
  transmit(o, move)
  say("<goldenrod>REFUSED<NavajoWhite> -- " .. why .. ": <white>" .. move.text .. "<NavajoWhite>.")
end

-- Every vitals packet: the ends, wings that gave no answer, an order that got lost.
function L.tick()
  local o = L.order()
  if not o or o.started then return end
  local t = now()
  if o.kind == "wings" then
    if stunned() then
      o.waits = "stun"
    elseif o.waits then
      transmit(o, o.move)
    elseif t - o.sentAt >= L.WINGS_WAIT then
      refuse("wings", "the wings did not lift us", 60)
      nextMove(o, "the wings did not lift us")
    end
    return
  end
  if o.waits == "stand" and not up(affs().prone) then return transmit(o, o.move) end
  local v = ataxia and ataxia.vitals or {}
  if L.bound() or v.bal == false or v.eq == false then
    o.ableAt = nil
    return
  end
  o.ableAt = o.ableAt or t
  local _, gap = (ataxia_roundSlow or function() end)()
  if t - o.ableAt >= (slowed() and (gap or 1.2) + L.SLOW_MARGIN or L.IDLE_WAIT) then nextMove(o, "the move did not start") end
end

-- The lines of the game about a move (trigger 819). Read only while an order waits. "Both of your legs must be free and
-- unhindered to do that." is not here: it answers the STAND of the alias, and the walk behind it still goes or says why not.
L.LINES = {
  { "^You begin to tumble", "start" },
  { "^You begin somersaulting towards", "start" },
  { "^You cease your tumbling%.", "lost", "the tumble was broken off" },
  { "^There is no exit in that direction", "exit", "no exit there" },
  { "^You can't evade in that direction", "evade", "no evade that way" },
  { "^A wall blocks your way", "wall", "a wall" },
  { "^A wall bars your path", "wall", "a wall" },
  { "^%a+ stops you from moving that way", "wall", "the exit is blocked" },
  { "^You must be standing first%.", "hinder", "we could not stand up", true }, -- true: only when the move could run
  { "^The hands of the grave grasp at your ankles", "hinder", "the hands of the grave" },
  { "^You cannot move as both your legs are crippled", "hinder", "both legs are out" },
  { "^A rite of piety prevents you from leaving", "hinder", "a rite of piety" },
  { "^You struggle to move, the very air rebelling", "hinder", "the air holds us" },
  { "^You slip and fall on the ice as you try to leave", "hinder", "ice" },
  { "^As you turn away from %a+, %a+ delivers a vicious blow to your back", "hinder", "a blow at our back" },
  { "^You are gripped with fear %- you cannot leave the ground", "air", "fear" },
  { "^You cannot fly", "air", "no flight here" },
  { "^As you attempt to take to the air", "air", "a swarm in the sky" },
  { "^The wings flare with power and shoot you quickly towards the ceiling", "air", "a ceiling" },
}
function L.onLine(text)
  local o = L.order()
  if not o or type(text) ~= "string" then return false end
  for _, r in ipairs(L.LINES) do
    if text:find(r[1]) then
      if r[4] and not ataxia_leaving(true) then return false end -- the answer to another command, a typed shield in a web
      local what, why = r[2], r[3]
      if what == "start" then
        o.started = true
        o.at = now() -- it takes up to 4.58 s from here (OURS, UNCHECKED)
        return what
      end
      if what == "air" then
        refuse("wings", why)
        refuse("fly", why)
      elseif what == "hinder" then
        refuse("hinder", why)
      elseif what ~= "lost" then
        if not o.way then return false end -- our move has no exit: the line is about something else
        if what == "wall" then what = o.kind == "tumble" and "tumble" or "foot" end
        refuse(what .. " " .. o.way, why)
      end
      nextMove(o, why)
      return r[2]
    end
  end
  return false
end

-- ----------------------------------------------------------------------------------------------------------------
-- The hold of the dispatcher
--
-- Every line of ours passes L.filter (the send wrapper, misc_scripts/031) while the order waits. It is cut into its
-- pieces (Mudlet's `;` and the player's own separator), each with its queue prefix:
--   a clear                  (`cq`, `clearqueue`, the CLEAR of `queue addclear X cmd`) never goes: it would delete our move.
--                            PREPEND and INSERT become ADD, so that nothing runs in front of the move.
--   a movement of the player (a line with a move and no attack) replaces the order. The automatic movers (a chase, a wall
--                            jump, the auto-evade) ask ataxia_leaving() and stay quiet.
--   CURE                     goes, also out of a line whose other pieces wait.
--   FREE                     goes when nothing else in its line waits: the parry of a round waits with the round.
--   a shield                 goes when the player typed it (L.mine, the alias `ts`); an automatic one waits: 3.4 s of
--                            equilibrium would hold us here.
--   anything else            waits. An unknown command can spend balance or equilibrium, and a command lost for a few
--                            seconds costs less than the move.
-- What the player types with no alias never comes here: Mudlet sends it past this wrapper.
-- ----------------------------------------------------------------------------------------------------------------
local function set(text)
  local t = {}
  for w in text:gmatch("%S+") do t[w] = true end
  return t
end
local CURE = set("diagnose writhe concentrate focus fitness shrugging dragonheal dragonflex restore sip eat apply smoke outr "
  .. "outrift endure clot epitomise metabolise reject lose")
local CURE_TEXT = { "touch tree", "psi manipulate touch tree", "psi expunge", "recite haidar", "chrono accelerate",
  "cast bloodboil", "fling fool at me", "educe salt", "invoke purification", "terran eruption", "accursed reconstitute" }
local FREE = set("parry g get put wear remove curing curingset setalias config pt party say tell reply ct gt clan ql l look ii "
  .. "info stat score def who survey glance allies enemies ally unally enemy unenemy settarget st fury ab help trait show "
  .. "gear artefact probe more assess contemplate echo")
local SHIELD = { ["touch shield"] = true, shield = true, curseward = true, ["angel aura"] = true, ["cast reflection at me"] = true }
local MOVERS = set("tumble somersault evade leap mountjump gallop glide jump climb swim")

local function kindOf(text)
  local low = text:lower()
  local word, last = low:match("^(%S+)"), low:match("(%S+)$")
  if IS_DIR[low] or (MOVERS[word] and IS_DIR[last]) then return "move", LONG[last] or last end
  if low == "fly" or low:find("^spur %S+ skyward$") or low:find("^say%s.*duanathar") then return "move" end
  if SHIELD[low] then return "shield" end
  if low == "stand" then return up(affs().prone) and "free" or "nothing" end
  if CURE[word] then return "cure" end
  for _, c in ipairs(CURE_TEXT) do if low:sub(1, #c) == c then return "cure" end end
  if FREE[word] or word:find("^clt%d") or low == "shin meditate" then return "free" end
  return "waits"
end

-- One piece: its text, its queue type, and whether it holds a clear.
local function parse(piece)
  local low = piece:lower()
  if low:find("^cq%f[%A]") or low:find("^clearqueue") or low:find("^queue%s+clear") then return nil, nil, true end
  local verb, qtype, text = piece:match("^[Qq][Uu][Ee][Uu][Ee]%s+(%a+)%s+(%S+)%s+(.+)$")
  if not verb then return piece end
  verb = verb:lower()
  if verb == "insert" then
    local two, rest = text:match("^(%S+)%s+(.+)$")
    if rest and (qtype:find("^%d+$") or two:find("^%d+$")) then
      qtype, text = qtype:find("^%d+$") and two or qtype, rest
    end
  elseif verb ~= "add" and verb ~= "addclear" and verb ~= "addclearfull" and verb ~= "prepend" then
    return piece
  end
  return text, qtype, verb ~= "add"
end

-- The player's own movement: the order is that move now.
local function typedMove(text, dir)
  local o, low = L.order(), text:lower()
  if underWay(o) then return end
  local kind = low:find("duanathar", 1, true) and "wings" or dir == nil and "fly" or low:find("^tumble") and "tumble"
    or low:find("^somersault") and "tumble" or low:find("^evade") and "evade" or "walk"
  if dir and o.way == dir and (kind == o.kind or (LONG[low] or low) == dir) then -- that way already
    o.at = now()
    return L.tick()
  end
  local wait = kind == "wings" and stunned() or kind ~= "wings" and L.bound() or nil
  start({ kind = kind, way = dir, text = text:upper(), wait = wait, cmds = kind == "walk" and { "stand", text } or { text } }, dir)
end

-- The send wrapper's question (misc_scripts/031): the line to send, or "" for one of which nothing may go.
function L.filter(cmd)
  local mine = L.mine
  L.mine = nil
  if type(cmd) ~= "string" or cmd == own or not (ataxiaTemp and ataxiaTemp.leave and ataxiaTemp.leave.order) then return cmd end
  if not L.order() then return cmd end
  local sep = ataxia and ataxia.settings and ataxia.settings.separator
  if type(sep) ~= "string" or sep == "" then sep = ";" end
  local text = cmd:gsub("^(%s*[Cc][Qq]%s+%a+)|", "%1;") -- the alias `cab` sends `cq all|chrono accelerate boost`
  if sep ~= ";" then text = text:gsub((sep:gsub("%p", "%%%0")), ";") end
  local list, changed, waits, move, dir = {}, false, false, nil, nil
  for piece in text:gmatch("[^;]+") do
    piece = piece:match("^%s*(.-)%s*$")
    local body, qtype, clears = parse(piece)
    if clears then changed = true end
    if body and body ~= "" then
      local kind, d = kindOf(body)
      if kind == "shield" then kind = mine and "cure" or "waits" end -- typed: also beside a chase that waits
      if kind == "move" then move, dir = body, d end
      if kind == "waits" then waits = true end
      list[#list + 1] = { kind = kind, text = qtype and ("queue add " .. qtype .. " " .. body) or body }
    end
  end
  if move and not waits and not mine then
    typedMove(move, dir)
    return ""
  end
  local go = {}
  for _, p in ipairs(list) do
    if p.kind == "cure" or (p.kind == "free" and not waits) then go[#go + 1] = p.text else changed = true end
  end
  if waits then L.sayHeld() end
  if not changed then return cmd end
  return table.concat(go, sep)
end

-- Does an order wait to leave? The equilibrium spenders and the automatic movers ask it. ready: only when the move can run
-- now (a class cure may go while we are held: the maintainer's ruling, can(x)/003).
function ataxia_leaving(ready)
  local o = L.order()
  if not o then return false end
  if not ready then return true end
  local v = ataxia and ataxia.vitals or {}
  return not L.bound() and v.bal ~= false and v.eq ~= false
end

-- Another room: the order is done, and the room we left is the way back.
function L.onRoom()
  local s, r = st(), room()
  if not r then return end
  L.order()
  if s.here ~= r then s.from, s.here = s.here, r end
end

function L.command(arg)
  arg = (arg or ""):lower():match("^%s*(.-)%s*$")
  local key, value = arg:match("^(%a+)%s+(%a+)$")
  local F = ataxiaFightState
  if key == "advice" then key = "on" end
  if arg == "stop" then return L.stop() end
  if arg == "" then return L.press() end
  if IS_DIR[arg] then return L.press(arg) end
  if arg == "status" or (F and key and F.DEFAULT[key] ~= nil and (value == "on" or value == "off")) then
    if not F then return say("<goldenrod>NOT LOADED<NavajoWhite> -- misc_scripts/054_Fight_State.") end
    if arg ~= "status" then F.set(key, value == "on") end
    return F.status()
  end
  say("Use <cyan>pvpleave [direction]<NavajoWhite>, <cyan>pvpleave stop<NavajoWhite>, <cyan>pvpleave status<NavajoWhite>, "
    .. "or <cyan>pvpleave advice|sound|call on|off<NavajoWhite>.")
end

L.handlers = L.handlers or {}
local function on(event, fn)
  if L.handlers[event] then pcall(killAnonymousEventHandler, L.handlers[event]) end
  L.handlers[event] = registerAnonymousEventHandler(event, function() pcall(fn) end)
end
on("gmcp.Room.Info", L.onRoom)
on("gmcp.Char.Vitals", L.tick)
on("aff cured", L.tick)
