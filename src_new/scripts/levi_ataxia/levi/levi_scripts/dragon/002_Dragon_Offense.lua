--[[mudlet
type: script
name: Dragon Offense
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Leviticus
- DRAGON
- Dragon Offense
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    DRAGON PvP ROUND (wave B3, 2026-12-17). `zz` = dragonOffense.dispatch("solo"), `sr` = dragonOffense.dispatch("group").
    The limb keys `orl oll ora ola oah oat` = dragonOffense.dispatch("solo", "<limb>"): the solo round with the rend on that
    limb, and never a devour (2026-12-18; before, each was its own copy that answered a shield with TAILSMASH alone).
    The choice is dragon/001 (dragonRoutes, pure, simulated by tools/sim/dragon/); this file reads the board, builds the
    round, sends it as ONE queue entry and keeps the state that the game's lines move. .claude/classes/dragon.md,
    "Kill routes (all)" and "The PvP round".

    THE ROUND, in this order: [stand when we are prone] [DRAGONCURSE <target> <aff> 1 when it is ready and the round is
    no devour] [summon <breath> when it is down, then BLAST <target> when the target is shielded (record 1544 strips
    shield and lyre)] REND <target> <venom> or DEVOUR <target> (on a truelock) [BREATHGUST <target>: no blast this round,
    the target is up]. The curse goes first, as another player's Dragon sent it (kb/raw/logs/2026-11-03_shikudo-group-
    alias-2.txt:240-241: the curse line, then the rend line); a slowed round skips it (ataxia/003 ROUND_SLOW_SKIP).
    Sent as `queue addclear free a;b;c`; the send wrapper makes it one server alias (ataxia/003, the Dragon classes in
    ROUND_DEFAULT_ALIAS). Raw delivery (`aconfig rounds raw`, or the basher on): each part is its own queue entry.

    GROUP (`sr`): the engine (ataxia/012) picks the truelock pieces the target lacks with dragonRoutes.groupSpec; the
    two slots take its picks (dragonRoutes.slots); a truelock devours; with no pick the solo round decides.

    WHAT MOVES ON THE GAME'S LINES, never on the key press (the class-wave build rule 1):
      the round RAN       `[System]: Running queued ...` (clean-up/001 -> dragonOffense.ran): the venom and the curse in
                          the TEXT THAT RAN (the alias body, or the raw command) are charged (the engine's, in a group),
                          and the curse's run count rises. Never the press: a round rebuilt by a later press keeps the
                          same `queue addclear free lvfree` line, which the repeat rule (ataxia/003) does not send again;
      the rend HIT        "You rip into <t> with your massive, deadly claws." (trigger 817), the untargeted line of 554,
                          or the limb line (556) -> dragonOffense.rendHit: the venom of the round that ran lands;
      the curse SET       trigger 555 -> dragonOffense.curseSet: the curse awaits its strike; its run count is 0 again;
      the curse STRUCK    trigger 438 -> dragonOffense.curseStruck: the target may take a new curse; run count 0;
      the devour          triggers dragon/009 (start) and dragon/010 (stop) -> devourStart, devourStop; the target's
                          death (401) and a target change end the hold; at its time limit curing goes back on.
    BOUNDS: a curse that ran CURSE_REST_AFTER times with no set line rests CURSE_REST s (said); a devour holds the round
    at most DEVOUR_HOLD s (said once); every refusal says why.
]]--

dragonOffense = dragonOffense or {}
local D = dragonOffense

-- A started devour holds our round this long at most (MODEL: the devour's time is not in the record; live check 433).
D.DEVOUR_HOLD = 12
-- A curse that ran this many rounds in a row with no set line (trigger 555) rests (MODEL CHOICE; the refusal line of a
-- curse sent too soon is not captured: live check 431).
D.CURSE_REST_AFTER = 3
D.CURSE_REST = 10
-- After a set line, the curse awaits its strike this long past its delay before we may lay another (MODEL margin).
D.CURSE_MARGIN = 0.5
-- The ran record is good for this long: a rend hit line later than that is not this round's (MODEL).
D.RAN_FRESH = 4
-- The most queue entries one raw round adds (the game holds ten across every queue: HELP 4.6.1).
D.RAW_MAX = 5

local function now() return (getEpoch and getEpoch()) or os.time() end

local function st()
  ataxiaTemp = ataxiaTemp or {}
  local s = ataxiaTemp.dragonOff
  if type(s) ~= "table" then
    s = { curseRuns = 0 }
    ataxiaTemp.dragonOff = s
  end
  s.curseRuns = s.curseRuns or 0
  s.said = s.said or {}
  return s
end

local function say(text)
  if leviEcho then leviEcho("fight", text) elseif ataxiaEcho then ataxiaEcho(text) end
end

-- Said once a target for each key.
local function sayOnce(key, text)
  local s = st()
  local k = tostring(target) .. "|" .. key
  if s.said[k] then return end
  s.said[k] = true
  say(text)
end

function D.isDragon()
  local c = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
  return type(c) == "string" and c:find("Dragon", 1, true) ~= nil
end

local function targetName() return type(target) == "string" and target:lower() or "" end

--- Is the delayed curse ready? Not while one awaits its strike on this target, and not while it rests.
function D.curseReady()
  local s = st()
  local t = now()
  if s.curseRestUntil and t < s.curseRestUntil and s.curseRestTarget == targetName() then return false, "resting" end
  if s.curseUntil and t < s.curseUntil and s.curseTarget == targetName() then return false, "awaiting its strike" end
  return true
end

local function targetHas(aff)
  local G = ataxiaGroupLock
  if getAffProbabilityV3 and affConfigV3 and affConfigV3.enabled ~= false then
    local ok, p = pcall(getAffProbabilityV3, aff)
    if ok and type(p) == "number" then return p >= ((G and G.HELD) or 0.7) end
  end
  if haveAff then return haveAff(aff) and true or false end
  return (tAffs and tAffs[aff]) and true or false
end

--- The board for dragonRoutes: the engine's view (V3 at its 0.70 bar) as true or false, the blocker, the room.
function D.liveView(spec)
  local G = ataxiaGroupLock
  local v = (G and G.view) and G.view(spec or { pieces = {} }) or { held = {} }
  local held = {}
  for aff, p in pairs(v.held or {}) do
    if type(p) == "number" and p >= ((G and G.HELD) or 0.7) then held[aff] = true end
  end
  local darkFor
  if held.darkshade and type(affTimers) == "table" and tonumber(affTimers.darkshade) then
    darkFor = now() - tonumber(affTimers.darkshade)
  end
  local ready = D.curseReady()
  return { held = held, blocker = v.blocker, outdoors = v.outdoors, lightwall = v.lightwall == true, darkFor = darkFor,
           curseReady = ready }, v
end

--- The group round's slots from the engine's plan: { main, venomAff, curseAff, why } or nil (no pick: the solo round).
local function groupRound(view)
  local G = ataxiaGroupLock
  if not (G and G.pick) then return nil, "the group lock engine (ataxia/012) is not loaded" end
  local plan = G.pick(dragonRoutes.groupSpec(view.curseReady))
  if plan.level == "truelock" or dragonRoutes.level(view) == "truelock" then
    return { main = "devour", why = "group: truelock: devour", line = plan.line }
  end
  if plan.prefer == "damage" or #plan.picks == 0 then return nil, plan.preferWhy or "no pick", plan end
  local curse, venom = dragonRoutes.slots(plan.picks, view.curseReady)
  return { main = "rend", venomAff = venom, curseAff = curse, line = plan.line,
           why = "group: " .. tostring(plan.line) }, nil, plan
end

--- Build the round (pure apart from the reads): { parts = { ... }, main = "rend <t> <v>" | "devour <t>", venomAff,
--- curseAff, why } or nil and the reason. `limb` (a limb key): the rend goes to that limb and nothing is devoured.
function D.build(mode, limb)
  if type(target) ~= "string" or target == "" then return nil, "no target: set one with t <name>" end
  local view = D.liveView(mode == "group" and dragonRoutes.groupSpec(D.curseReady()) or nil)
  if view.blocker and not dragonRoutes.blockerOurs(view.blocker) then
    sayOnce("blocker:" .. view.blocker, string.format("Dragon round: %s's class blocker (%s) is not ours to give: the"
      .. " hardlock devours.", tostring(target), view.blocker))
  end
  local r = dragonRoutes.round(view)
  if mode == "group" then
    local g, why = groupRound(view)
    if g then
      r.main = g.main
      r.venomAff = g.venomAff or r.venomAff
      r.curseAff = g.curseAff or (view.curseReady and r.curseAff) or nil
      if r.curseAff == r.venomAff then r.curseAff = nil end
      r.why = g.why
    else
      r.why = "group: " .. tostring(why) .. "; the solo round: " .. tostring(r.why)
    end
  end
  if limb then
    r.main, r.why = "rend", "the " .. limb .. ", by its key; " .. tostring(r.why)
  end
  local t = target
  local parts = {}
  if ataxia and ataxia.afflictions and ataxia.afflictions.prone then parts[#parts + 1] = "stand" end
  if r.main == "devour" then r.curseAff = nil end
  if r.curseAff then parts[#parts + 1] = "dragoncurse " .. t .. " " .. r.curseAff .. " " .. dragonRoutes.CURSE_DELAY end
  local blast = targetHas("shield")
  if blast then
    -- SUMMON is off equilibrium for this player (.claude/classes/dragon.md, basher_round: the maintainer's trait).
    local breathUp = ataxia and ataxia.defences and ataxia.defences.dragonbreath
    if not breathUp and getDragonBreath then
      local b = getDragonBreath()
      if b then parts[#parts + 1] = "summon " .. b end
    end
    parts[#parts + 1] = "blast " .. t
  end
  local main
  if r.main == "devour" then
    main = "devour " .. t
  else
    r.venom = dragonRoutes.VENOM[r.venomAff] or "curare"
    main = "rend " .. t .. " " .. (limb and (limb .. " ") or "") .. r.venom
  end
  parts[#parts + 1] = main
  if not blast and r.main == "rend" and not targetHas("prone") then parts[#parts + 1] = "breathgust " .. t end
  r.parts = parts
  r.mainCmd = main
  return r
end

local function sendCounted(cmd)
  ataxiaTemp = ataxiaTemp or {}
  local before = ataxiaTemp.sendSerial or 0
  send(cmd)
  if not ataxia_sendWrapped then return true end
  return (ataxiaTemp.sendSerial or 0) ~= before
end

--- `zz` (mode "solo") and `sr` (mode "group"); a limb key gives "solo" and the limb.
function dragonOffense.dispatch(mode, limb)
  mode = (mode == "group") and "group" or "solo"
  if not D.isDragon() then
    say("Dragon round: our class is not a Dragon, so nothing is sent.")
    return false, "not a dragon"
  end
  if not dragonRoutes then
    say("Dragon round: dragon/001 (dragonRoutes) is not loaded, so nothing is sent.")
    return false, "no routes"
  end
  if type(target) ~= "string" or target == "" then
    say("Dragon round: no target, so nothing is sent. Set one with t <name>.")
    return false, "no target"
  end
  local s = st()
  if s.devourAt and s.devourTarget ~= targetName() then D.devourEnd("a new target") end
  if s.devourAt then
    local left = D.DEVOUR_HOLD - (now() - s.devourAt)
    if left > 0 then
      sayOnce("devour:" .. tostring(s.devourAt), string.format("Dragon round: devouring %s: no round for at most %.0f s"
        .. " more, so the devour is not broken.", tostring(target), left))
      return false, "devouring"
    end
    D.devourEnd("its time limit")
  end
  s.mode = mode
  local r, why = D.build(mode, limb)
  if not r then
    say("Dragon round: " .. tostring(why) .. ".")
    return false, why
  end
  local sent
  if ataxia_roundMode and ataxia_roundMode() ~= "alias" then
    -- Raw: Mudlet would split a chain and queue only its first command, so each part is its own queue entry. The game
    -- holds TEN queued commands across all queues (kb/raw/help/4.6.1_queueing.txt:58): the ADDCLEAR empties the free
    -- queue first, and the breathgust is left out, so a round holds at most D.RAW_MAX (stand, summon, blast, the attack,
    -- the curse).
    sent = false
    local n = 0
    for _, part in ipairs(r.parts) do
      if part:find("^breathgust ") then
        sayOnce("rawgust", "Dragon round: raw round delivery (aconfig rounds raw, or the basher on): no breathgust, so the"
          .. " round stays small in the game's queue. aconfig rounds alias brings it back.")
      else
        n = n + 1
        local ok = sendCounted((n == 1 and "queue addclear free " or "queue add free ") .. part)
        if part == r.mainCmd then sent = ok end
      end
    end
  else
    sent = sendCounted("queue addclear free " .. table.concat(r.parts, ";"))
  end
  local line = string.format("Dragon %s: %s", mode == "group" and "sr" or "zz", tostring(r.why))
  if ataxia_echoOnChange then ataxia_echoOnChange("dragon:round", line, function(t) say(t) end) else say(line) end
  return sent, r
end

--- The run line (clean-up/001): a command of ours ran. What it carried is read from the TEXT THAT RAN (the alias body of
--- ataxia/003, or the raw command), never from the press: a later press rewrites the alias body with the same queue
--- line, which the repeat rule (ataxia_roundRepeat) does not send again, so the press-time round can be an older one
--- (the review's H1). A REND's venom becomes its affliction, a DRAGONCURSE its affliction; the curse counts toward a rest;
--- in a group the engine's pieces are charged. Only commands that name our target count. In raw delivery each part is its
--- own entry, so the curse is charged on its own run line (M2).
local AFF_OF_VENOM = {}
for aff, v in pairs(dragonRoutes and dragonRoutes.VENOM or {}) do AFF_OF_VENOM[v] = aff end

function D.parseRan(text, tname)
  local out = {}
  for piece in tostring(text):lower():gmatch("[^/;]+") do
    piece = piece:match("^%s*(.-)%s*$")
    local who, venom = piece:match("^rend (%S+) .-(%S+)$")   -- a limb can stand between them
    if who == tname and AFF_OF_VENOM[venom] then out.venomAff, out.rend = AFF_OF_VENOM[venom], true end
    local cw, caff = piece:match("^dragoncurse (%S+) (%S+)")
    if cw == tname and dragonRoutes.CURSE[caff] then out.curseAff = caff end
    if piece:match("^devour (%S+)$") == tname then out.devour = true end
  end
  return out
end

function D.ran(cmd)
  if type(cmd) ~= "string" or not D.isDragon() then return false end
  local tname = targetName()
  if tname == "" then return false end
  local s = st()
  local low = cmd:lower():match("^%s*(.-)%s*$")
  local rs = ataxiaTemp and ataxiaTemp.roundSend
  local a = rs and rs.aliases and rs.aliases[low]
  local text = (a and type(a.text) == "string") and a.text or low
  local got = D.parseRan(text, tname)
  if not (got.venomAff or got.curseAff or got.devour) then return false end
  s.ranAt = now()
  if got.rend or got.devour then
    s.ran = { venomAff = got.venomAff, at = s.ranAt, target = tname }
  end
  if got.curseAff then
    s.curseRuns = s.curseRuns + 1
    if s.curseRuns >= D.CURSE_REST_AFTER then
      s.curseRuns = 0
      s.curseRestUntil = now() + D.CURSE_REST
      s.curseRestTarget = tname
      say(string.format("Dragon round: the curse ran %d rounds with no curse line: it rests %d s on %s.",
        D.CURSE_REST_AFTER, D.CURSE_REST, tostring(target)))
    end
  end
  if s.mode == "group" and ataxiaGroupLock and ataxiaGroupLock.charge then
    if got.venomAff then ataxiaGroupLock.charge(got.venomAff) end
    if got.curseAff then ataxiaGroupLock.charge(got.curseAff) end
  end
  return true
end

--- A rend hit on `who` (trigger 817 or 554, or 556's limb line): the venom of the round that ran lands, once.
function D.rendHit(who)
  if not (isTargeted and isTargeted(who)) then return false end
  local s = st()
  local R0 = s.ran
  if not R0 or not R0.venomAff or now() - (R0.at or 0) > D.RAN_FRESH then return false end
  local aff = R0.venomAff
  R0.venomAff = nil
  if tarAffed then tarAffed(aff) end
  return aff
end

--- The curse set line (trigger 555): `aff` awaits its strike on `who` in `secs`.
function D.curseSet(aff, who, secs)
  if not (isTargeted and isTargeted(who)) then return false end
  local s = st()
  s.curseRuns = 0
  s.curseUntil = now() + (tonumber(secs) or dragonRoutes.CURSE_DELAY) + D.CURSE_MARGIN
  s.curseTarget = type(who) == "string" and who:lower() or targetName()
  return true
end

--- The curse struck (trigger 438): the target may take a new one.
function D.curseStruck(who)
  if not (isTargeted and isTargeted(who)) then return false end
  local s = st()
  s.curseUntil = nil
  -- The strike shows the curse was laid (438's line is captured; 555's first-person line is not: the review's M4).
  s.curseRuns = 0
  return true
end

--- The devour started (dragon/009, which pauses the system and sends `curing off`). The hold belongs to this target and
--- ends at DEVOUR_HOLD s: then curing goes back on, because a devour that ends with no line of 010 (a kill whose death
--- line we miss) would leave our curing off.
function D.devourStart()
  local s = st()
  local at = now()
  s.devourAt, s.devourTarget = at, targetName()
  if s.devourTimer and killTimer then killTimer(s.devourTimer) end
  s.devourTimer = tempTimer and tempTimer(D.DEVOUR_HOLD, function()
    local s2 = st()
    if s2.devourAt == at then D.devourEnd("its time limit") end
  end) or nil
end

--- The devour stopped (dragon/010 turns curing on itself).
function D.devourStop()
  local s = st()
  s.devourAt, s.devourTarget = nil, nil
  if s.devourTimer and killTimer then killTimer(s.devourTimer) end
  s.devourTimer = nil
end

--- The hold ends without the stop line: the time limit, the target's death (401) or a target change. Curing goes back on
--- when the system is still paused by the devour (dragon/009); 317 clears the pause on the game's "Curing activated." line.
function D.devourEnd(why)
  local s = st()
  if not s.devourAt then return false end
  D.devourStop()
  if ataxia and ataxia.settings and ataxia.settings.paused then
    send("curing on")
    say("Dragon round: the devour hold ended (" .. tostring(why) .. "): curing goes back on.")
  end
  return true
end
