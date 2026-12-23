--- dragon.lua -- a SOLO Dragon attacker for the whole-fight engine (tools/sim/fight.lua): one policy per fork.
-- Pure Lua 5.1: no Mudlet calls, no files. tools/sim/dragon/dragon_sim.py loads it after the engine files and the REAL
-- route module (src_new/.../dragon/001_Dragon_Kill_Routes.lua, dragonRoutes), and wires it with S.wire(attackers, routes).
--
-- ONE ROUND a balance (REND, opts.rend s, BASE): the rend's venom lands at once ("give <aff>": the victims raise no shield
-- or rebounding), and the delayed DRAGONCURSE lands opts.curseDelay s later (record 1573) when no curse awaits its
-- strike. The curse may go every round (another player's Dragon did: kb/raw/logs/ours/2026-10-27_135412_Tabethys.log);
-- opts.curseEvery > 0 is a sensitivity (the period the record calls "periodically" is not known: live check 431).
-- The breathgust (prone) changes no affliction here and is left out.
--
-- THE FORKS
--   rag   the choice of the old `rag` alias (rageblade/001 rageprios, 002 ragedragon), as it shipped (deleted 2026-12-18): ragevenom[1] and
--         dragoncurse[1]. The shipped `rag` has NO finisher; this fork devours on a truelock too, so the comparison is
--         of the choice alone.
--   zz    dragonRoutes.round with the room read as indoors: the lock and its devour only.
--   kf    THE BUILD: dragonRoutes.round with the real room (outdoors: the darkshade lead when it is closer, darkshade in
--         an empty venom slot).
-- THE KILLS: the truelock (the five pieces and the class blocker, dragonRoutes.level) held opts.devourAfter s, or
-- darkshade held opts.darkshadeKill s while opts.outdoors.

local S = {}
local A, R

function S.wire(attackers, routes)
  A, R = attackers, routes
  return S
end

local FORKS = { rag = true, zz = true, kf = true }
S.FORKS = FORKS
-- getLockingAffliction("name") of the victims (scripts/_groups.yaml, "Offensive Things").
S.BLOCKER = { monk = "weariness", runewarden = "weariness", sentinel = "weariness", alchemist = "stupidity",
  depthswalker = "recklessness", priest = "voyria" }

local function has(s, a) return s.affs[a] and true or false end

-- rageblade/001 rageprios, as it shipped (deleted 2026-12-18): the first of each list.
local function ragPick(s)
  local v
  if not has(s, "paralysis") then v = v or "curare" end
  if not has(s, "slickness") and has(s, "asthma") then v = v or "gecko" end
  if not has(s, "asthma") then v = v or "kalmia" end
  if not has(s, "anorexia") and has(s, "impatience") and has(s, "slickness") then v = v or "slike" end
  if not has(s, "stupidity") and has(s, "impatience") then v = v or "aconite" end
  if has(s, "paralysis") and has(s, "asthma") and has(s, "slickness") and has(s, "impatience") and has(s, "anorexia") then
    v = v or "voyria"
  end
  local c
  if not has(s, "paralysis") and v ~= "curare" then c = c or "paralysis" end
  if not has(s, "impatience") then c = c or "impatience" end
  if not has(s, "asthma") and v ~= "kalmia" then c = c or "asthma" end
  if not has(s, "weariness") then c = c or "weariness" end
  if not has(s, "stupidity") and v ~= "aconite" then c = c or "stupidity" end
  if not has(s, "recklessness") then c = c or "recklessness" end
  -- ragevenom[1] is nil when every list is empty: the shipped code then concatenates nil and stops. Curare here.
  local VA = { curare = "paralysis", gecko = "slickness", kalmia = "asthma", slike = "anorexia", aconite = "stupidity",
    voyria = "voyria" }
  return VA[v or "curare"], c
end

local function board(s, att, t, opts, outdoors)
  local held = {}
  for a in pairs(s.affs) do held[a] = true end
  return { held = held, blocker = opts.blocker, curseReady = att.curseDue == nil and t >= att.curseNext,
           outdoors = outdoors, darkFor = att.darkAt and (t - att.darkAt) or nil }
end

local function advance(att, s, t, opts)
  if has(s, "darkshade") then
    att.darkAt = att.darkAt or att.lastActAt or t
    if opts.outdoors and t >= att.darkAt + opts.darkshadeKill and not att.deadAt then
      att.deadAt, att.killBy = att.darkAt + opts.darkshadeKill, "darkshade"
      return
    end
  else
    att.darkAt = nil
  end
  local view = { held = {}, blocker = opts.blocker }
  for a in pairs(s.affs) do view.held[a] = true end
  if R.level(view) == "truelock" then
    att.lockAt = att.lockAt or att.lastActAt or t
    att.firstLock = att.firstLock or att.lockAt
    if t >= att.lockAt + opts.devourAfter and not att.deadAt then
      att.deadAt, att.killBy = att.lockAt + opts.devourAfter, "devour"
    end
  else
    att.lockAt = nil
  end
end

local function nextBoard(att, t, opts)
  local best = math.huge
  if opts.outdoors and att.darkAt then best = math.min(best, att.darkAt + opts.darkshadeKill) end
  if att.lockAt then best = math.min(best, att.lockAt + opts.devourAfter) end
  if att.curseDue then best = math.min(best, att.curseDue.at) end
  if best <= t then return math.huge end
  return best
end

--- The script for fight.lua. opts: blocker, outdoors, darkshadeKill, devourAfter, rend (s), curseDelay (s),
--- curseEvery (s, 0 = each round), horizon.
function S.script(fork, opts)
  if not FORKS[fork] then error("dragon.lua: no fork '" .. tostring(fork) .. "'") end
  local function policy(s, t, model, env, st)
    local att = s.attacker
    if not att then
      att = { bal = t, curseNext = -math.huge, counts = {}, log = {}, routes = {} }
      s.attacker = att
    end
    advance(att, s, t, opts)
    if att.deadAt then return nil end
    if t >= (opts.horizon or math.huge) then return nil end
    local text
    if att.curseDue and t >= att.curseDue.at then
      -- The curse strikes now (a give: no balance).
      text = "give " .. att.curseDue.aff
      att.curseDue = nil
      local act = assert(A.parse(text, model))
      if #att.log < 400 then att.log[#att.log + 1] = string.format("%6.2f %-9s %s", t, "curse", text) end
      return act
    end
    if t < att.bal and opts.curseFree and not att.curseDue and t >= att.curseNext then
      -- SENSITIVITY (opts.curseFree): the curse is a free action on its own clock, between rends (no log shows it).
      local r = R.round(board(s, att, t, opts, fork == "kf" and opts.outdoors or false))
      if r.curseAff then
        att.curseDue = { aff = r.curseAff, at = t + opts.curseDelay }
        att.curseNext = t + (opts.curseEvery or 0)
        if #att.log < 400 then att.log[#att.log + 1] = string.format("%6.2f %-9s curse %s (free)", t, "lock", r.curseAff) end
      end
    end
    if t < att.bal then
      local nxt = math.min(att.bal, nextBoard(att, t, opts))
      if opts.curseFree and not att.curseDue and att.curseNext > t then nxt = math.min(nxt, att.curseNext) end
      return { kind = "wait", seconds = math.max(A.MIN_WAIT, nxt - t), text = "wait" }
    end
    local venomAff, curseAff, main, route
    if fork == "rag" then
      local view = board(s, att, t, opts, false)
      venomAff, curseAff = ragPick(s)
      if not view.curseReady then curseAff = nil end
      main = (R.level({ held = view.held, blocker = opts.blocker }) == "truelock") and "devour" or "rend"
      route = "lock"
    else
      local r = R.round(board(s, att, t, opts, fork == "kf" and opts.outdoors or false))
      venomAff, curseAff, main, route = r.venomAff, r.curseAff, r.main, r.route
    end
    att.routes[route] = (att.routes[route] or 0) + 1
    if curseAff then
      att.curseDue = { aff = curseAff, at = t + opts.curseDelay }
      att.curseNext = t + (opts.curseEvery or 0)
    end
    att.counts[main] = (att.counts[main] or 0) + 1
    att.bal = t + opts.rend
    att.lastActAt = t
    local act
    if main == "devour" or not venomAff then
      -- A devour gives nothing: the board's clock (dragon.lua advance) kills when the truelock held long enough.
      text = "devour"
      act = { kind = "wait", seconds = math.max(A.MIN_WAIT, math.min(att.bal, nextBoard(att, t, opts)) - t), text = "wait" }
    else
      -- A give returns after env.gaps.give (dragon_sim.py: a short gap), and the policy then waits to its own clock.
      text = "give " .. venomAff
      local why
      act, why = A.parse(text, model)
      if not act then error("dragon.lua: " .. tostring(why)) end
    end
    if #att.log < 400 then
      att.log[#att.log + 1] = string.format("%6.2f %-9s %-6s venom %-12s curse %s", t, route, main,
        tostring(main == "rend" and venomAff or "-"), tostring(curseAff or "-"))
    end
    return act
  end
  return { policy = policy }
end

return S
