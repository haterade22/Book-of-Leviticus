--[[mudlet
type: script
name: Target Priority
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Basher
- Bashing
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- WHICH DENIZEN NEXT (v4.7.763; the maintainer 2026-12-19: "We need to ensure our system accounts for who to target as a
-- priority, either highest threat to us (afflictions, damages, etc) or easiest to kill and get rid of.").
--
-- Both at once: the next target is the denizen with the most THREAT PER SECOND OF KILLING. Threat is the damage it does
-- to us per second (ataxiaMobs.expect, basher/021: its typical blow over its beat), raised for each affliction of its
-- own; the kill time is the damage it took us to kill one of that name (learned this session from our own hits and the
-- "You have slain" line). Killing in that order takes the least damage over the whole room: a weak but deadly denizen
-- goes first, a tank that hits softly goes last (the rule of ordering jobs by weight over length). Our own DPS is the
-- same for every candidate, so it drops out of the ratio.
--
-- THE ONES THAT CHASE GO FIRST in the tower (v4.7.794; the maintainer, 2026-12-21: "this should become the new priority targets to kill right,
-- if they chase and block us from being able to run and heal up?"). A kind that follows us out (mnemosyne/009 S.chases) takes the step out away
-- from us; a kind that stays can be left behind while we heal. So while a chaser is here, only the chasers compete, by the same score.
--
-- Where data is missing: a denizen with no measured threat gets the middle of the measured ones in the room, one never
-- killed gets the middle of the known kill damages (or counts as 1 when none is known). When no candidate has a measured
-- threat or kill damage, nil comes back and search_targets keeps the target list's order, as before. The spawn-first
-- rule (genrunning/002) stays above this, and asks it which of several spawns (v4.7.846). `ataxiaBasher.targetPrio = false` (saved) turns it off.
--
-- HOW WOUNDED EACH ONE IS COUNTS (v4.7.816; the maintainer, 2026-12-22: "ensure you re prioritize our targeting list which is static. Can we
-- make it dyanmic?"). The kill damage is what is LEFT of it: the game tells the health of the target in hand (GMCP IRE.Target.Info), and we
-- keep it by id for WOUND_KEEP s. OURS (all wade records of December 2026): none of 137 denizens healed 10 points or more within 60 s, 6 of 11
-- did within 3 minutes. In two wades a wounded one stood beside us at 68 picks, and at 20 we began one at least 20 points healthier.
-- A NEARLY DEAD ONE (FINISH) competes with the chasers: one hit more and its blows end.
-- THE TARGET IN HAND CAN CHANGE IN A FIGHT (P.better): only one that WE picked, never a target of the player or of a leader's call; only
-- when the other is SWITCH times as good (the damage already done counts for the one in hand), at most once each SWITCH_GAP s, and not
-- while a pull's hit waits or the shield swap runs. Measured: it is rare (76 of 3731 s), nearly always for a wounded one.
ataxiaTargetPrio = ataxiaTargetPrio or {}
local P = ataxiaTargetPrio
P.AFF_WEIGHT = 0.25   -- ASSUMED: each own affliction of a denizen counts as a quarter of its damage more
P.KEEP = 5            -- kills of a name kept for its kill damage
local WOUND_KEEP = 60  -- s a remembered health counts
local FINISH = 0.25    -- of its health left: nearly dead
local SWITCH, SWITCH_GAP, LOOK_GAP = 2, 3, 1 -- times as good; s between two switches; s between two looks

local function st()
  ataxiaTemp = ataxiaTemp or {}
  local s = ataxiaTemp.targetPrio or { hit = {}, ehp = {} }
  ataxiaTemp.targetPrio = s
  s.hp = s.hp or {}
  return s
end

local function now() return (getEpoch and getEpoch()) or os.time() end

function P.reset() if ataxiaTemp then ataxiaTemp.targetPrio = nil end end

local function key(name)
  if type(name) ~= "string" then return nil end
  if ataxiaMobs and ataxiaMobs.key then return ataxiaMobs.key(name) end
  return name:lower()
end

local function rippleOf()
  local run = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.run
  return tonumber(type(run) == "table" and run.ripple or nil) or 0
end

-- Kill damage grows with the ripple, so a sample is kept per name AND ripple; another ripple's is used when this one
-- has none.
local function ehpKey(name) return tostring(key(name)) .. "@" .. tostring(rippleOf()) end

local function median(t)
  if #t == 0 then return nil end
  local c = {}
  for i, v in ipairs(t) do c[i] = v end
  table.sort(c)
  local m = math.floor((#c + 1) / 2)
  if #c % 2 == 0 then return (c[m] + c[m + 1]) / 2 end
  return c[m]
end

-- trigger 350: each of our hits counts for the target in hand.
function P.onDealt(amount)
  local id = tonumber(target)
  if not id then return end
  local s = st()
  local h = s.hit[id] or { dmg = 0 }
  h.dmg = h.dmg + (tonumber(amount) or 0)
  s.hit[id] = h
end

-- trigger 340: the target in hand is slain; what we put into it is a sample of its name's kill damage. `dead` = the id of the corpse, when the
-- game named it: another one than the target (a splash, our damage over time) is no sample, and what we put into the target stays its own.
function P.onSlain(name, dead)
  local id = tonumber(target)
  local s = st()
  dead = tonumber(dead)
  if dead and dead ~= id then s.hit[dead] = nil; return end
  local h = id and s.hit[id]
  if id then s.hit[id] = nil end -- its health row stays: with no id from the game, the dead one may be another
  if not (h and h.dmg > 0 and key(name)) then return end
  local k = ehpKey(name)
  local list = s.ehp[k] or {}
  list[#list + 1] = h.dmg
  while #list > P.KEEP do table.remove(list, 1) end
  s.ehp[k] = list
end

-- GMCP IRE.Target.Info: the health of the server's target, kept by its id.
function P.onInfo()
  local info = gmcp and gmcp.IRE and gmcp.IRE.Target and gmcp.IRE.Target.Info
  if type(info) ~= "table" then return end
  local id = tonumber(info.id)
  local pct = tonumber((tostring(info.hpperc or ""):gsub("%%", "")))
  if not (id and pct and pct >= 0) then return end -- "-1": no data (as in 009 S._noteTargetInfo)
  local s, t = st(), now()
  s.hp[id] = { pct = pct, at = t }
  if t - (s.hpSweptAt or 0) > WOUND_KEEP or t < (s.hpSweptAt or 0) then
    s.hpSweptAt = t
    for k, h in pairs(s.hp) do if t - h.at > WOUND_KEEP then s.hp[k] = nil end end
  end
end

-- The share of its health that this one has left (0.02 to 1), as far as we saw it.
function P.left(id)
  local h = st().hp[tonumber(id) or -1]
  if not h or now() - h.at > WOUND_KEEP or now() < h.at then return 1 end
  return math.min(1, math.max(h.pct / 100, 0.02))
end

-- One hit more and its blows end: such a target is finished (P.better, and the spawn rule of genrunning/002).
function P.nearlyDead(id) return P.left(id) <= FINISH end

function P.ehp(name)
  local s, k = st(), key(name)
  if not k then return nil end
  local m = median(s.ehp[ehpKey(name)] or {})
  if m then return m end
  local pre, all = k .. "@", {}
  for kk, list in pairs(s.ehp) do
    if kk:sub(1, #pre) == pre then for _, v in ipairs(list) do all[#all + 1] = v end end
  end
  return median(all)
end

-- Damage to us per second, with its afflictions; nil when not measured.
function P.threat(name)
  local e = ataxiaMobs and ataxiaMobs.expect and ataxiaMobs.expect(name)
  if not (e and tonumber(e.blow) and tonumber(e.every) and e.every > 0) then return nil end
  return e.blow / e.every * (1 + P.AFF_WEIGHT * #(e.affs or {}))
end

-- True when this kind is known to follow us out of a room (nil and false: mixed, unknown, or it stays), and the count.
local function chaser(name)
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return false end
  local SW = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
  if not (SW and SW.chases) then return false end
  local ok, c, count = pcall(SW.chases, name)
  return ok and c == true, count
end

-- cands: { { id = 123, name = "a rat", rank = 1 }, ... } in list order. Returns the chosen cand and the why, or nil.
function P.pick(cands)
  if ataxiaBasher and ataxiaBasher.targetPrio == false then return nil end
  if type(cands) ~= "table" or #cands < 2 then return nil end
  local th, eh, known = {}, {}, 0
  for i, c in ipairs(cands) do
    c.threat, c.ehp, c.left = P.threat(c.name), P.ehp(c.name), P.left(c.id)
    if c.left < 1 then known = known + 1 end
    if c.threat then th[#th + 1] = c.threat; known = known + 1 end
    if c.ehp then eh[#eh + 1] = c.ehp; known = known + 1 end
  end
  local chasing, count = 0, nil
  for _, c in ipairs(cands) do
    c.chases, count = chaser(c.name)
    c.chaseWhy = count
    if c.chases then chasing = chasing + 1 end
  end
  local only = chasing > 0 and chasing < #cands -- all of them or none: the score alone decides
  if known == 0 and not only then return nil end
  local midT, midE = median(th) or 1, median(eh) or 1
  local best
  for i, c in ipairs(cands) do
    c.score = (c.threat or midT) / math.max((c.ehp or midE) * c.left, 0.01)
    if (c.chases or not only or c.left <= FINISH) and (not best or c.score > best.score) then best = c end   -- a tie keeps the list's order
  end
  local function num(n) return n and tostring(math.floor(n + 0.5)) or "?" end
  local function health(c) return c.left < 1 and string.format(", %d%% health left", math.floor(c.left * 100 + 0.5)) or "" end
  local why = string.format("most threat per kill: %s/s against us, %s damage to kill%s", num(best.threat), num(best.ehp), health(best))
  if only and not best.chases then why = "nearly dead, so before those that follow us out; " .. why
  elseif only then why = "it follows us out of the room (" .. tostring(best.chaseWhy) .. "), so it dies first; " .. why end
  if best ~= cands[1] then
    why = why .. string.format(" (list first %s: %s/s, %s)", tostring(cands[1].name), num(cands[1].threat), num(cands[1].ehp))
  end
  return best, why
end

-- A MUCH BETTER TARGET THAN THE ONE IN HAND? `list` is a function that gives the candidates (as for P.pick): built only when a look is due.
-- Returns the candidate and why, or nil.
function P.better(list)
  if ataxiaBasher and ataxiaBasher.targetPrio == false then return nil end
  if not P.ours() then return nil end -- the player's own target, or a leader's
  local id, s, t = target, st(), now()
  if ataxiaBasher.paused or ataxiaTemp.bashFlee or ataxiaTemp.fleeReturning then return nil end -- a flee is under way
  if s.lookAt and t >= s.lookAt and t - s.lookAt < LOOK_GAP then return nil end
  s.lookAt = t
  if s.switchAt and t >= s.switchAt and t - s.switchAt < SWITCH_GAP then return nil end
  if ataxiaTemp.retarget ~= nil then return nil end -- the shield swap brings the old one back by itself
  -- A pull, a hit and run or an escape: its hit may be queued at this one (S.decorate), and no other attack goes out.
  if ataxiaTemp.swarmHold or ataxiaTemp.escapeMode then return nil end
  local SW = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
  if SW and SW.pullHitPending then
    local ok, pull = pcall(SW.pullHitPending)
    if ok and pull then return nil end
  end
  if P.nearlyDead(id) then return nil end
  local cands = list()
  local best, why = P.pick(cands)
  if not best or tonumber(best.id) == id then return nil end
  local cur
  for _, c in ipairs(cands) do if tonumber(c.id) == id then cur = c end end
  if not cur then return nil end
  -- One that follows us out counts double against one that stays.
  local times = best.score / cur.score * ((best.chases and not cur.chases) and 2 or 1)
  if times < SWITCH then return nil end
  s.switchAt = t
  return best, string.format("%.1f times as good as %s (%d%% health left): %s", times, tostring(cur.name),
    math.floor(cur.left * 100 + 0.5), tostring(why))
end

-- search_targets chose this one: only such a target may be changed in a fight.
function P.chosen(id) st().auto = tonumber(id) end

-- Did we choose the target in hand? Our picks are numbers; a typed or called one is a string (switchTarget, 016), also when it is the same denizen.
function P.ours() return type(target) == "number" and st().auto == target end

ataxiaTemp = ataxiaTemp or {}
if ataxiaTemp.targetPrioH then pcall(killAnonymousEventHandler, ataxiaTemp.targetPrioH) end
ataxiaTemp.targetPrioH = registerAnonymousEventHandler("gmcp.IRE.Target.Info", function() pcall(P.onInfo) end)
