--[[mudlet
type: script
name: Fight State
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
    DEFEND OR LEAVE (docs/plans/pvp-disengage.md, steps 2 and 4).

    The maintainer, 2026-12-17: "My biggest weakness in achaea pvp is not knowing when to be defense and even more when
    to leave the room or fly or run multiple rooms to catch a break and recoup because I was losing the fight."

    This module READS, SHOWS and RECORDS. The player leaves with his own key: `pvpleave` (055_Leave.lua). One thing
    follows from a LEAVE by itself: the curing door puts paralysis before our own asthma or slickness order
    (ataxia_leaveParalysisFirst, algedonic_defense_1.0/001), because paralysis stops every way out.

    THE RULE, "one step before": a kill alarm fires when the kill is ready, and then we can mostly not move any more.
    So each signal below says how many steps his kill still needs: 0 = now, 1 = one step.
      his > 1                          CALM (nothing is said)
      a leave pays                     LEAVE
      else                             DEFEND (he comes after us on foot and we have no way up)
    After a leave: RECOVER, until our health was at F.READY_HP with no lock piece on us for F.READY_HOLD s and nobody hit us
    in that time, then one READY line.
    An affliction that we accept (justice, a filler stack) is no signal: only a step of a kill is. Our own kill is no state:
    "he is locked" stands at the end of a line, and it changes nothing (why PRESS went: the plan, "What the second review changed").

    RARE AND CLEAR. One line for each change of the state, and inside DEFEND or LEAVE when his kill goes from one step to
    ready or the danger changes its kind, at most one in F.SAY_GAP s. LEAVE only: a red box and one sound. Inside F.BOX_GAP s of
    the last box a LEAVE is a quiet line, but when his kill goes from one step to ready inside it (once in F.BOX_GAP s, or for a kind of
    danger that the last F.BOX_GAP s did not show). A worse state shows at once.
    A better one waits until DEFEND or LEAVE stood F.MIN_HOLD s and the signal was gone for F.CLEAR s; then one grey EASED
    line, with no advice to attack.

    HIDDEN HEALTH. Recklessness shows full health, blackout shows none: then the last state stands, and 0 is no death. We
    are dead at the game's death line (trigger 407).

    PvP ONLY: a player hit us in the last F.WINDOW s, the basher is off, and we are not in the tower. A room in which nobody
    has hit us and none of those who did is seen never raises the state.
    Doc: .claude/projects/defense/README.md, "Defend or leave". Tests: src_new/tests/test_fight_state.lua,
    tools/test_fight_state_replay.py (our filed fights through this file).
]]--

ataxiaFightState = ataxiaFightState or {}
local F = ataxiaFightState

F.WINDOW = 10        -- s: a player's hit on us this recent = a fight (ASSUMED)
F.GROUP_WINDOW = 6   -- s: as ataxiaDanger.GROUP_WINDOW
F.MIN_HOLD = 6       -- s: DEFEND and LEAVE stand at least this long (ASSUMED)
F.CLEAR = 4          -- s: ... and the signal must be gone this long (ASSUMED)
F.LIMB_FRESH = 12    -- s: as FRESH of defence/001: an older limb hit = nobody works on our limbs now
F.BOX_FRESH = 8      -- s: the longest pause between two boxes of one kill alarm (001 and 003 of algedonic)
F.HP_SPAN = 8        -- s of health that the loss rate reads
F.SETTLE = 0.5       -- s in which one moment still comes in: the players of a new room, the afflictions of one blow (ASSUMED)
F.BOX_GAP = 10       -- s between two boxes with their sound (ASSUMED)
F.SAY_GAP = 5        -- s between two lines inside one DEFEND or LEAVE (ASSUMED)
F.READY_HP = 80      -- percent: the end of RECOVER (ASSUMED)
F.READY_HOLD = 8     -- s: ... and it held this long, with no hit of a player (ASSUMED)
F.HP_LOW = 50        -- percent: the warning line of ataxiaDanger
F.HP_FALL = 75       -- percent: under it a fast fall counts
F.HP_GROUP = 75      -- percent, with two or more on us
F.HP_RATE = 4        -- percent a second: less is what our sips give back (ASSUMED; OURS 2026-12-16, 47% at 3% a second was "Healthy" 2 s later)
F.HP_BLOW = 15       -- percent of max health lost inside F.BLOW_SPAN s: one heavy blow (the maintainer's 15; OURS 2026-12-18, 65 filed logs,
                     -- 10 deaths: it and 10 or 20 add no box at HP_BLOW_AT 50 or less; at 55 a box at 308.0 s of 2026-12-16 comes, in the window that test_fight_state_replay keeps empty)
F.HP_BLOW_AT = 50    -- percent: a heavy blow counts when it leaves us at or under this (OURS: 65 would add a box in a won and an unfinished fight)
F.BLOW_SPAN = 3      -- s: the window of that blow, from the highest reading to a later lower one, so a heal or a sip after it hides nothing
F.TTD = 6            -- s to our death at the loss rate (ASSUMED: one leave with a balance to wait for)
F.MANA_NEAR = 60     -- percent: ABSOLVE and CATHARSIS kill under 50 (records 1039 and 226)

-- The limbs a class's kill needs: { limb, break level }. From kb/classes/kill-limbs.json (an unstated level = 2).
-- needs: the limbs only open the kill (its condition in .claude/classes): "lock" = a lock must close after them, "more" =
-- something that we do not read (tendons, skull fractures). Such limbs one hit from a break are two steps away, not one.
-- when: what the kill's record asks of us besides the limbs (kb/raw/abadmin: pulp 2103, assault 2102, impale 2085,
-- backbreaker 868, dispatch 2513, skullbash 2126, calcify 2543, scythe 941). Until it holds, broken limbs are one step.
F.KILLS = {
  ["Runewarden/DWB"] = {
    { kill = "ASSAULT torso", when = { "prone" }, limbs = { { "right leg", 2 }, { "left leg", 2 }, { "torso", 2 } } },
    { kill = "PULP", when = { "prone" }, limbs = { { "right leg", 2 }, { "left leg", 3 }, { "head", 3 } } },
  },
  ["Runewarden/DWC"] = {
    { kill = "Head route", limbs = { { "head", 2 } }, needs = "lock" },
  },
  ["Runewarden/2H"] = {
    { kill = "IMPALE", when = { "prone" }, limbs = { { "any leg", 2 } } },
    { kill = "OVERWHELM", limbs = { { "head", 2 } }, needs = "more" },
  },
  ["Runewarden/SnB"] = {
    { kill = "IMPALE", when = { "prone" }, limbs = { { "any leg", 2 } } },
  },
  ["Infernal/DWC"] = {
    { kill = "VIVISECT", limbs = { { "left arm", 1 }, { "right arm", 1 }, { "left leg", 1 }, { "right leg", 1 } } },
  },
  ["Infernal/2H"] = {
    { kill = "DISEMBOWEL", limbs = { { "torso", 2 } }, needs = "more" },
  },
  ["Infernal/DWB"] = {
    { kill = "PULP", when = { "prone" }, limbs = { { "head", 3 } } },
  },
  ["Paladin/DWB"] = {
    { kill = "PULP", when = { "prone" }, limbs = { { "head", 3 } } },
  },
  ["Unnamable/DWB"] = {
    { kill = "PULP", when = { "prone" }, limbs = { { "head", 3 } } },
  },
  ["Monk/Tekura"] = {
    { kill = "BACKBREAKER", when = { "prone" }, limbs = { { "left arm", 2 }, { "right arm", 2 }, { "torso", 2 }, { "left leg", 2 }, { "right leg", 2 } } },
    { kill = "BACKBREAKER", when = { "prone" }, limbs = { { "head", 2 }, { "torso", 2 }, { "left leg", 2 }, { "right leg", 2 } } },
    { kill = "MIND SCYTHE", when = { "two mentals" }, limbs = { { "head", 3 } } },
  },
  ["Monk/Shikudo"] = {
    { kill = "DISPATCH", when = { "prone", "crushedthroat" }, limbs = { { "head", 1 } } },
    { kill = "MIND SCYTHE", when = { "two mentals" }, limbs = { { "head", 3 } } },
  },
  ["Sentinel"] = {
    { kill = "SKULLBASH", when = { "prone" }, limbs = { { "any leg", 2 }, { "head", 2 } } },
  },
  ["Druid"] = {
    { kill = "EMBRACE", limbs = { { "left arm", 2 }, { "right arm", 2 }, { "left leg", 2 }, { "right leg", 2 } } },
  },
  ["Earthlord"] = {
    { kill = "Calcify head", when = { "calcifiedskull" }, limbs = { { "head", 3 } } },
  },
  ["Bard"] = {
    { kill = "RECITE SLITH", limbs = { { "head", 1 }, { "left arm", 1 } }, needs = "lock" },
  },
  ["Apostate"] = {
    { kill = "VIVISECT", limbs = { { "right leg", 1 }, { "left arm", 1 }, { "right arm", 1 }, { "left leg", 1 } } },
  },
}

-- What a class does about our leaving. From kb/classes/pursuit.json, which has the reason and the source of each row.
-- foot: is a leave on foot worth it against one of them: "pays", "followed" (he comes after us at once) or "strike" (a knight's
-- ENGAGE: one free strike, and only when he engaged us). early: pays only before the lock closes. grounds: what brings a
-- flyer down or keeps him from taking off. groundsIf: the same under a condition that we cannot read.
F.CLASS = {
  Airlord = { foot = "pays", grade = "ASSUMED", grounds = {} },
  Alchemist = { foot = "pays", grade = "OURS", grounds = { "EDUCE LEAD" } },
  Apostate = { foot = "pays", grade = "ASSUMED", grounds = {} },
  Bard = { foot = "pays", grade = "ASSUMED", grounds = {} },
  Blademaster = { foot = "followed", grade = "ANOTHER PLAYER", grounds = {} },
  Depthswalker = { foot = "pays", grade = "ASSUMED", grounds = {} },
  Dragon = { foot = "pays", grade = "ASSUMED", grounds = { "BECALM" } },
  Druid = { foot = "followed", grade = "BASE", grounds = {}, groundsIf = { "TRUMPET, as an elephant" } },
  Earthlord = { foot = "pays", grade = "ASSUMED", grounds = {} },
  Firelord = { foot = "pays", grade = "ASSUMED", grounds = {} },
  Infernal = { foot = "strike", grade = "OURS", grounds = {} },
  Jester = { foot = "pays", grade = "ASSUMED", grounds = { "BUTTERFLY BOMB" } },
  Magi = { foot = "pays", grade = "ASSUMED", grounds = { "GEYSER" } },
  Monk = { foot = "followed", grade = "BASE", grounds = {} },
  Occultist = { foot = "pays", grade = "ASSUMED", grounds = {} },
  Paladin = { foot = "strike", grade = "ASSUMED", grounds = {} },
  Pariah = { foot = "pays", grade = "MAINTAINER", grounds = { "SWARM ECLIPSE" } },
  Priest = { foot = "pays", grade = "ASSUMED", grounds = {} },
  Psion = { foot = "followed", grade = "OURS", grounds = { "WEAVE LAUNCH" } },
  Runewarden = { foot = "strike", grade = "OURS", grounds = {} },
  Sentinel = { foot = "followed", grade = "OURS", grounds = {}, groundsIf = { "TRUMPET, as an elephant" } },
  Serpent = { foot = "pays", grade = "ASSUMED", early = true, grounds = {} },
  Shaman = { foot = "pays", grade = "ANOTHER PLAYER", grounds = {} },
  Sylvan = { foot = "pays", grade = "ANOTHER PLAYER", grounds = { "GEYSER" } },
  Unnamable = { foot = "strike", grade = "ASSUMED", grounds = { "FLAIL TENTACLES" } },
  Waterlord = { foot = "pays", grade = "ASSUMED", grounds = {} },
}

-- The boxes of the kill alarms (Algedonic.killBox keys) that are a step of a kill. The others ask for a shield or silence.
F.BOXES = {
  catastrophe = 0, ["incinerate now"] = 0, dispatch = 0, ["pulp now"] = 0, calcify3 = 0, wrench = 0, pariahvoyria = 0,
  phlegmatic = 1, aurify = 1, psionFlurry = 1, extinction = 1, incinerate = 1, ["pulp ready"] = 1, ["pulp near"] = 1,
  calcify2 = 1, backbreaker = 1, behead = 1, beheadnow = 0,
}
F.BOX_TEXT = {
  catastrophe = "CATASTROPHE", ["incinerate now"] = "INCINERATE", incinerate = "INCINERATE", dispatch = "DISPATCH",
  ["pulp now"] = "PULP", ["pulp ready"] = "PULP", ["pulp near"] = "PULP", calcify3 = "CALCIFY", calcify2 = "CALCIFY",
  wrench = "WRENCH", pariahvoyria = "VOYRIA", phlegmatic = "INUNDATE", aurify = "AURIFY", psionFlurry = "FLURRY",
  extinction = "EXTINCTION", backbreaker = "BACKBREAKER", behead = "BEHEAD", beheadnow = "BEHEAD",
}
-- A kill that a step out of the room ends for certain (BEHEAD, record 1472: "If your opponent is still in the room"): then a
-- leave pays against every class, also from a lock, and it goes before every other signal (F.his). It has no row in F.BOX_NEEDS:
-- to stand up does not stop the sword. The box `beheadnear` (a raiser who did not hit us) is in none of these tables: no signal.
F.BOX_LEAVE = { behead = true, beheadnow = true }
-- A box stands F.BOX_FRESH s, but not after what it warns of was cured: { affliction = the fewest stacks }.
F.BOX_NEEDS = {
  dispatch = { prone = 1, crushedthroat = 1 }, ["pulp now"] = { prone = 1 }, ["pulp ready"] = { skullfractures = 5 },
  ["pulp near"] = { skullfractures = 4 }, calcify3 = { calcifiedskull = 1 }, calcify2 = { calcifiedskull = 1 },
  wrench = { impaled = 1 }, pariahvoyria = { voyria = 1 }, phlegmatic = { temperedphlegmatic = 6 }, aurify = { temperedsanguine = 5 },
  psionFlurry = { asthma = 1, unweavingspirit = 2 }, extinction = { horror = 3 }, backbreaker = { prone = 1 },
}
local RANK = { CALM = 0, RECOVER = 0, DEFEND = 1, LEAVE = 2 }
local LOCK = { "asthma", "slickness", "anorexia", "impatience" }
local OUR_PIECES = { "asthma", "slickness", "bloodfire", "anorexia", "impatience", "sandfever" }
local MENTALS = { "stupidity", "impatience", "dizziness", "epilepsy", "confusion" } -- record 941

local function now() return getEpoch() end

-- Session state, never under the saved `ataxia`. Full shape at each read: a prompt reads it right after a reload.
local function st()
  ataxiaTemp = ataxiaTemp or {}
  local s = ataxiaTemp.fightState
  if type(s) ~= "table" then
    s = {}
    ataxiaTemp.fightState = s
  end
  s.state = s.state or "CALM"
  s.since = s.since or 0
  s.hp = s.hp or {}
  s.who = s.who or {} -- those who hit us in this fight
  return s
end

-- The switches: ataxia.settings.fightAdvice, saved. A key that a save does not have reads its default here.
local DEFAULT = { on = true, sound = true, call = false }
F.DEFAULT = DEFAULT
function F.cfg(key)
  local t = ataxia and ataxia.settings and ataxia.settings.fightAdvice
  -- No table at all (every save from before this version) is not "switched off": only a stored true or false answers.
  if type(t) == "table" and type(t[key]) == "boolean" then return t[key] end
  return DEFAULT[key]
end

function F.set(key, on)
  if DEFAULT[key] == nil then return false, "no such switch" end
  ataxia.settings = ataxia.settings or {}
  if type(ataxia.settings.fightAdvice) ~= "table" then ataxia.settings.fightAdvice = {} end
  ataxia.settings.fightAdvice[key] = on and true or false
  if ataxia_saveSettings then ataxia_saveSettings(false) end
  return true
end

local function affs() return (ataxia and ataxia.afflictions) or {} end
local function up(v) return v ~= nil and v ~= false and v ~= 0 end
local function title(n) return n:sub(1, 1):upper() .. n:sub(2) end

-- Our health in percent, or nil and why when the game hides it: blackout sends 0 or nothing, recklessness full health
-- (basher/018, ataxia_healthHidden). Less the debt of numbness (basher/016), as ataxiaBasher_safeHpp reads it.
local function health()
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals
  local hp, max = tonumber(v and v.hp), tonumber(v and v.maxhp)
  if up(affs().blackout) or not hp or hp <= 0 or not max or max <= 0 then return nil, "no reading" end
  local hidden = ataxia_healthHidden and ataxia_healthHidden()
  if hidden then return nil, hidden end
  if ataxia_numbDebt then hp = math.max(1, hp - (ataxia_numbDebt() or 0)) end
  return hp / max * 100
end
F.health = health

-- Who hit us in the last `window` s, and when the last hit was. ataxiaDanger leaves an ally out; a spar with an ally is
-- still a fight, so our own target counts by his class line too (classDetect).
function F.attackers(window)
  local t, names, last, over, roomAt = now(), {}, nil, st().over or 0, st().roomAt or 0
  local function take(name, at)
    if type(at) ~= "number" or at <= over then return end -- over: our death ended that fight
    if not last or at > last then last = at end
    -- A hit of the last room puts nobody in this one: class detect keeps it while we are engaged.
    if at > roomAt and t - at <= (window or F.WINDOW) then names[name:lower()] = true end
  end
  local d = ataxiaTemp and ataxiaTemp.danger
  for name, at in pairs(d and d.hits or {}) do take(name, at) end
  local cd = classDetect and classDetect.state
  if type(target) == "string" then
    local h = cd and cd.hits and cd.hits[target:lower()]
    if h then take(target, h.at) end
  end
  local list = {}
  for n in pairs(names) do list[#list + 1] = title(n) end
  table.sort(list)
  return list, last
end

-- Does `name` fight us: he hit us (now or before in this fight) or he is our target? nil = nobody is known to fight us.
function F.fightsUs(name)
  local n, list = name:lower(), F.attackers()
  if st().who[n] or (type(target) == "string" and target:lower() == n) then return true end
  for _, a in ipairs(list) do if a:lower() == n then return true end end
  if not list[1] then return nil end
  return false
end

-- "X begins to bear down on you" (trigger 659): X fights us, also when he never hit us.
function F.onBehead(name)
  local s = st()
  s.who[name:lower()], s.lastHit = true, now()
end

-- Is one of them with us: somebody hit us in this room, or stands here after a hit of his? Returns yes and his name.
function F.present()
  local list = F.attackers()
  if list[1] then return true, list[1] end
  local who, roomAt = st().who, st().roomAt
  if roomAt and now() - roomAt < F.SETTLE then return false end
  for _, p in pairs(ataxia and type(ataxia.playersHere) == "table" and ataxia.playersHere or {}) do
    if type(p) == "string" and who[p:lower()] then return true, p end
  end
  return false
end

-- Why the advisor has nothing to say, or nil.
function F.gate()
  if not F.cfg("on") then return "off" end
  if ataxiaBasher and (ataxiaBasher.enabled or ataxiaBasher.inMnemosyne) then return "hunting" end
  local list, last = F.attackers()
  local s = st()
  for _, n in ipairs(list) do s.who[n:lower()] = true end
  -- A room change empties both hit lists: the fight goes on for F.WINDOW s after the last hit.
  if last and (not s.lastHit or last > s.lastHit) then s.lastHit = last end
  if #list == 0 and not (s.lastHit and now() - s.lastHit <= F.WINDOW) then return "no player attacks us" end
  return nil
end

-- JUSTICE (trigger 821): our own attack came back to us. The maintainer accepts it: "Its the risk we accept" (2026-12-17). So it
-- is no signal and no send, only a number: one decision row for each, and the reason of a health signal names its share.
F.JUSTICE_GAP = 0.5 -- s: the "Health lost" row of that blow comes right after its line (ASSUMED)
function F.onJustice() st().justiceAt = now() end

-- The prompt (trigger 318) closes the block: the damage row comes between the justice row and the prompt (ANOTHER PLAYER, all the
-- filed logs), and 4 of those rows had no damage row at all (2026-12-17_tabethys_magi-vs-priest_loss_pG3d-L8a.txt:900).
function F.onPrompt()
  local s = ataxiaTemp and ataxiaTemp.fightState
  if type(s) == "table" then s.justiceAt = nil end
end

-- Percent of max health that justice took from us inside F.HP_SPAN s.
function F.justiceShare()
  local max = tonumber(gmcp and gmcp.Char and gmcp.Char.Vitals and gmcp.Char.Vitals.maxhp)
  local sum, t = 0, now()
  for _, b in ipairs(st().justice or {}) do if t - b[1] <= F.HP_SPAN then sum = sum + b[2] end end
  return max and max > 0 and sum / max * 100 or 0
end

local function justiceHit(s, amount)
  local n, t = tonumber(amount) or 0, now()
  s.justice = s.justice or {}
  s.justice[#s.justice + 1] = { t, n }
  while t - s.justice[1][1] > F.HP_SPAN do table.remove(s.justice, 1) end
  s.justiceN, s.justiceSum = (s.justiceN or 0) + 1, (s.justiceSum or 0) + n
  if ataxia_decision then
    pcall(ataxia_decision, "fightstate", "JUSTICE", "our own attack came back for " .. n .. "; this fight " .. s.justiceN
      .. " hits, " .. s.justiceSum .. " health")
  end
end

-- "Health lost: N" (trigger 351): he still hits us, by a line that names nobody. Only under a danger that stands.
function F.onHurt(amount)
  local s = st()
  local own = s.justiceAt and now() - s.justiceAt <= F.JUSTICE_GAP
  s.justiceAt = nil
  if own then return justiceHit(s, amount) end -- our own blow is no hit of his
  if (s.state == "DEFEND" or s.state == "LEAVE") and s.lastHit and now() - s.lastHit <= F.WINDOW then s.lastHit = now() end
end

-- The game's death line (trigger 407): that fight is over, with its hits and its alarms.
function F.onDeath()
  local s = st()
  s.state, s.since, s.downAt, s.steps, s.lastHit = "CALM", now(), nil, nil, nil
  s.over, s.hp, s.who, s.faults = now(), {}, {}, 0
  s.boxAt, s.earlyAt, s.seen = nil, nil, {} -- the next fight has its own boxes
  s.justice, s.justiceN, s.justiceSum, s.justiceAt = nil, nil, nil, nil
  if serpent and serpent.evade then serpent.evade.engaged = {} end -- no one has us engaged after our death
  if Algedonic and Algedonic.beheadEnd then Algedonic.beheadEnd() end
  if ataxiaLeave and ataxiaLeave.finish then ataxiaLeave.finish("we died", "stopped") end
end

-- The class row key of the one we face: "Infernal/DWC" when the spec is known, else "Infernal".
function F.facing()
  local cls = ataxia_facingClass and ataxia_facingClass() or nil
  if type(cls) ~= "string" or cls == "" then return nil, nil end
  if cls == "Shikudo" then return "Monk", "Monk/Shikudo" end
  if cls == "Tekura" or cls == "Monk" then return "Monk", "Monk/Tekura" end
  if cls:find("Dragon") then return "Dragon", "Dragon" end
  local spec = classDetect and classDetect.state and classDetect.state.attackerSpec
  return cls, spec and F.KILLS[cls .. "/" .. spec] and (cls .. "/" .. spec) or cls
end

-- ----------------------------------------------------------------------------------------------------------------
-- HIS STEPS. Each signal returns { steps, what, why, fix } or nil. steps: 0 = his kill is ready, 1 = one step.
-- ----------------------------------------------------------------------------------------------------------------

-- Hits until this limb is at the level that the kill needs; 0 = it is.
local function limbHits(limb, level)
  local a, key = affs(), limb:gsub(" ", "")
  local mangled = up(a["mangled" .. key]) or (limb == "torso" and up(a.serioustrauma))
  local damaged = up(a["damaged" .. key]) or (limb == "torso" and up(a.mildtrauma))
  if mangled then return 0 end
  if damaged and level <= 2 then return 0 end
  if level == 1 and (up(a["broken" .. key]) or up(a["crippled" .. key])) then return 0 end
  if not (ataxia_selfHitsToBreak and selfLimbDamage) then return 99 end
  local hits = math.max(1, ataxia_selfHitsToBreak(limb))
  if level == 3 and not damaged then
    local d = selfLimbDamage[limb]
    local last = d and d.lastHit or 0
    hits = hits + math.ceil(100 / (last > 0 and last or 12.5))
  end
  return hits
end

-- One route: the hits that its limbs still need, and the limbs that are not done (the worst first).
function F.route(route)
  local sum, open = 0, {}
  for _, l in ipairs(route.limbs) do
    local limb, hits = l[1], nil
    if limb == "any leg" then
      local left, right = limbHits("left leg", l[2]), limbHits("right leg", l[2])
      limb, hits = left <= right and "left leg" or "right leg", math.min(left, right)
    else
      hits = limbHits(limb, l[2])
    end
    if hits > 0 then
      sum = sum + hits
      open[#open + 1] = { limb = limb, hits = hits }
    end
  end
  table.sort(open, function(x, y) return x.hits < y.hits end)
  return sum, open
end

-- The first condition of the record that does not hold yet, or nil.
local function unmet(route)
  local a = affs()
  for _, c in ipairs(route.when or {}) do
    if c == "two mentals" then
      local n = 0
      for _, m in ipairs(MENTALS) do if up(a[m]) then n = n + 1 end end
      if n < 2 then return c end
    elseif not up(a[c]) then
      return c
    end
  end
  return nil
end
local CONDITION = { prone = "us prone", crushedthroat = "a crushed throat", calcifiedskull = "CALCIFY", ["two mentals"] = "two mentals" }

-- ONE STEP BEFORE the limb kill: every limb of the route is broken or one hit from it, but one, and that one needs two
-- hits at most. A route of one limb: that limb is one hit from its break.
function F.limbSignal()
  local _, key = F.facing()
  local routes = key and F.KILLS[key]
  if not routes then return nil end
  local best
  for _, r in ipairs(routes) do
    local sum, open = F.route(r)
    local fresh = selfLimbDamage and selfLimbDamage.lasthitAt and now() - selfLimbDamage.lasthitAt <= F.LIMB_FRESH
    local steps
    if r.needs then
      if #open == 0 and r.needs ~= "lock" then steps = 1 end -- a lock route is F.lockSignal's: the same lock, with our class cure read
    elseif #open == 0 then
      steps = unmet(r) and 1 or 0
    elseif fresh and sum <= #open + (#r.limbs > 1 and 1 or 0) then
      steps = 1
    end
    if steps and (not best or steps < best.steps) then
      best = { steps = steps, sig = "limb", what = r.kill,
        why = #open == 0 and ("every limb of his kill is broken" .. (steps == 1 and not r.needs and ", he needs "
          .. CONDITION[unmet(r)] or "")) or (open[1].limb .. " is " .. open[1].hits .. " hit"
          .. (open[1].hits == 1 and "" or "s") .. " from a break, " .. #open .. " of " .. #r.limbs .. " limbs left"),
        fix = #open == 0 and "cure the limbs, shield" or ("parry the " .. open[1].limb .. ", restoration now") }
    end
  end
  return best
end

-- THE LOCK: our own class cure cannot break it, and we are softlocked or worse (ataxia_lockStage), or one step before that:
-- two of the three pieces with impatience, or an Alchemist with phlegmatic at 5 (his INUNDATE gives the last two pieces,
-- the alarm box comes at 6). With the cure ready the prompt heartbeat breaks the lock by itself (can(x)/003).
function F.lockSignal()
  if not (ataxia_lockStage and ataxia_canActive) then return nil end
  local a, stage = affs(), ataxia_lockStage()
  local near = stage == 1 and (up(a.impatience) or up(a.sandfever))
  local temper = F.facing() == "Alchemist" and (tonumber(a.temperedphlegmatic) or 0) >= 5
  if (stage < 2 and not near and not temper) or ataxia_canActive() then return nil end
  local by = ataxia_activeCureBlocker and ataxia_activeCureBlocker()
  local why = by and ("our class cure is shut by " .. by) or ataxiaTemp.activeCureUsed and "our class cure is on its cooldown"
    or "our class cure cannot break it"
  return { steps = stage >= 4 and 0 or 1, sig = "lock",
    what = stage >= 4 and "TRUELOCKED" or stage >= 2 and "LOCKED" or near and "NEAR THE LOCK" or "INUNDATE",
    why = why, fix = by and ("cure " .. by) or "tree, focus, eat" }
end

-- THE KILL ALARMS: a box that says a kill is ready or near (algedonic 001 and 003), for as long as it can come again.
local function standing(key)
  for aff, n in pairs(F.BOX_NEEDS[key] or {}) do
    local v = affs()[aff]
    if not up(v) or (tonumber(v) or 1) < n then return false end
  end
  return true
end
-- Is box `a` before box `b`: a kill that only the room ends, then the nearer one, then the name.
local function boxFirst(a, b)
  local la, lb = F.BOX_LEAVE[a] or false, F.BOX_LEAVE[b] or false
  if la ~= lb then return la end
  if F.BOXES[a] ~= F.BOXES[b] then return F.BOXES[a] < F.BOXES[b] end
  return a < b
end
function F.boxSignal()
  local best
  for key, at in pairs(ataxiaTemp and ataxiaTemp.killBoxes or {}) do
    local steps = F.BOXES[key]
    if steps and type(at) == "number" and at > (st().over or 0) and now() - at <= F.BOX_FRESH and standing(key)
        and (not best or boxFirst(key, best.key)) then
      best = { steps = steps, sig = "alarm", key = key, what = F.BOX_TEXT[key] or key:upper(), why = "the kill alarm",
        fix = "do what the alarm box says" }
    end
  end
  return best
end

-- THE PSION'S FLURRY: the spirit rises by itself, 4.0 s a level (OURS), and under asthma nothing takes it down; FLURRY took
-- 5688 to 5968 health at level 4 (OURS, the three Veera fights). The alarm comes at 3, so one step before is 2.
function F.spiritSignal()
  local a = affs()
  local n = tonumber(a.unweavingspirit) or 0
  if n < 2 or not up(a.asthma) then return nil end
  return { steps = 1, sig = "spirit", what = "FLURRY", why = "unweaving spirit " .. n .. " and asthma", fix = "cure asthma, shield" }
end

-- THE MANA KILLS: ABSOLVE (Priest) and CATHARSIS (Apostate), under half our mana.
function F.manaSignal()
  if not (Algedonic and Algedonic.vitalPct and Algedonic.classHere) then return nil end
  local mana = Algedonic.vitalPct("mp", "maxmp")
  if not mana or mana > F.MANA_NEAR or not health() then return nil end -- what hides our health hides our mana
  local kill = Algedonic.classHere("Priest") and "ABSOLVE" or Algedonic.classHere("Apostate") and "CATHARSIS"
  if not kill then return nil end
  return { steps = mana < 50 and 0 or 1, sig = "mana", what = kill, why = "mana " .. math.floor(mana) .. "%, it kills under 50%",
    fix = "sip mana" }
end

-- The Air Lord's pressure: from 3 on each step also stops our walk (the plan, section 3).
function F.pressureSignal()
  local n = tonumber(affs().pressure) or 0
  if n < 3 then return nil end
  return { steps = n >= 6 and 0 or 1, sig = "pressure", what = "PRESSURE " .. n, why = "it kills at 6 and stops a walk",
    fix = "cure the pressure" }
end

-- OUR HEALTH: half or less and falling, a quarter or less in any case, a fall that ends in F.TTD s, or one heavy blow (F.HP_BLOW
-- inside F.BLOW_SPAN s, ending at F.HP_BLOW_AT or less). Once the state is
-- up, half or less keeps it up: health that stands still at 10% is not over (the second Veera fight, 4.4 s before the end).
-- A quarter or less is 0 steps: one more blow.
local function noteHealth()
  local s, hp, t = st(), health(), now()
  if not hp then
    s.hp = {} -- hidden: the next reading is no fall and no gain
    return
  end
  s.hp[#s.hp + 1] = { t, hp }
  while s.hp[1] and t - s.hp[1][1] > F.HP_SPAN do table.remove(s.hp, 1) end
end

-- Percent a second that we lose over the span (0 when we gain).
function F.lossRate()
  local list = st().hp
  local a, b = list[1], list[#list]
  if not a or b[1] - a[1] < 1.5 then return 0 end
  return math.max(0, (a[2] - b[2]) / (b[1] - a[1]))
end

-- The biggest fall inside the last F.BLOW_SPAN s, in percent of max health: the highest reading to a LATER lower one (a drawdown),
-- so a heal or a sip after the blow does not hide it, and a gain before it is no fall. 0 when the health is hidden.
function F.blowDrop()
  local t, peak, worst = now(), 0, 0
  for _, r in ipairs(st().hp) do
    if t - r[1] <= F.BLOW_SPAN then
      peak = math.max(peak, r[2])
      worst = math.max(worst, peak - r[2])
    end
  end
  return worst
end

function F.healthSignal()
  local hp = health()
  if not hp then return nil end
  local rate = F.lossRate()
  local falls = rate >= F.HP_RATE
  local blow = F.blowDrop()
  local heavy = blow >= F.HP_BLOW and hp <= F.HP_BLOW_AT
  local group = hp <= F.HP_GROUP and #F.attackers(F.GROUP_WINDOW) >= 2
  if not (group or hp <= F.HP_LOW / 2 or (hp <= F.HP_LOW and (falls or RANK[st().state] >= RANK.DEFEND))
      or (hp <= F.HP_FALL and falls and hp / rate <= F.TTD) or heavy) then return nil end
  local own = F.justiceShare()
  return { steps = hp <= F.HP_LOW / 2 and 0 or 1, sig = "health", what = "HEALTH " .. math.floor(hp) .. "%",
    why = (group and "a group is on us" or falls and string.format("we lose %.0f%% a second", rate)
      or heavy and string.format("a blow of %.0f%%", blow) or "one more blow")
      .. (own >= 5 and string.format(", %.0f%% by justice", own) or ""), fix = "shield, sip" }
end

F.SIGNALS = { "boxSignal", "lockSignal", "limbSignal", "spiritSignal", "manaSignal", "pressureSignal", "healthSignal" }
function F.his()
  local best
  for _, name in ipairs(F.SIGNALS) do
    local r = F[name]()
    if r and F.BOX_LEAVE[r.key or ""] then return r.steps, r end -- only the room ends it, however near another kill is
    if r and (not best or r.steps < best.steps) then best = r end
  end
  return best and best.steps or 9, best
end

-- ----------------------------------------------------------------------------------------------------------------
-- THE STATE
-- ----------------------------------------------------------------------------------------------------------------

-- Is a leave worth it now? Returns yes, the move (ataxiaLeave.best) and why not, or what it costs.
function F.leavePays()
  local move, no
  if ataxiaLeave and ataxiaLeave.best then move, no = ataxiaLeave.best() end
  move = move or { kind = "none", text = "NO WAY OUT (" .. tostring(no or "055_Leave is not loaded"):upper() .. ")" }
  if #F.attackers(F.GROUP_WINDOW) >= 2 then return true, move end
  local cls = F.facing()
  local row = cls and F.CLASS[cls]
  if not row or ((move.kind == "wings" or move.kind == "fly") and not move.wait) then return true, move end
  if row.foot == "strike" then return true, move, "a free strike if you walk" end
  if row.foot == "pays" and not (row.early and ataxia_lockStage and ataxia_lockStage() >= 2) then return true, move end
  return false, move, cls .. " comes after us on foot"
end

-- What the state is now, without the hold: the state, the signal, the move, the reason for DEFEND or the cost of the leave.
function F.read()
  local his, sig = F.his()
  if his > 1 then return "CALM" end
  local pays, move, note = F.leavePays()
  if F.BOX_LEAVE[sig.key or ""] then pays = true end
  return pays and "LEAVE" or "DEFEND", sig, move, note
end

local function record(state, why, move)
  if not ataxia_decision then return end
  local skip = {}
  for _, o in ipairs(move and move.skipped or {}) do skip[#skip + 1] = { o.kind, o.blocked or o.wait or "?" } end
  pcall(ataxia_decision, "fightstate", state, why, { skip = skip })
end

local function say(text) if leviEcho then leviEcho("def", text) end end

-- Our side, one fact at the end of a line: our one attacker is our target, and every lock piece on him is certain.
local function heIsLocked()
  local list = F.attackers()
  if #list ~= 1 or type(target) ~= "string" or list[1]:lower() ~= target:lower() or not isAffCertainV3 then return "" end
  for _, aff in ipairs(LOCK) do if not isAffCertainV3(aff) then return "" end end
  return ", he is locked"
end

-- The one line of a change, or of a danger that got worse or changed its kind.
local function show(state, sig, move, note)
  local s, t = st(), now()
  if state == "CALM" then
    say("<grey>EASED -- his kill is no longer one step away.")
    return record("EASED", "his kill is no longer one step away")
  end
  local what, ours = sig.what .. ", " .. sig.why, heIsLocked()
  if state == "LEAVE" then
    local how = move.text
    local cost = note and (move.kind == "walk" or move.kind == "evade") and " (" .. note:upper() .. ")" or ""
    local gap = s.boxAt and t - s.boxAt or F.BOX_GAP
    -- The early "ready" box (a kill from one step to ready inside the gap): once in F.BOX_GAP s, or for a danger that the last
    -- F.BOX_GAP s did not show (kind and name both new). Two dangers that take turns would else box every few seconds.
    s.seen = s.seen or {}
    local old = (s.seen[sig.sig] and t - s.seen[sig.sig] < F.BOX_GAP) or (s.seen[sig.what] and t - s.seen[sig.what] < F.BOX_GAP)
    local early = sig.steps == 0 and s.steps == 1 and gap >= F.SETTLE and (not old or not s.earlyAt or t - s.earlyAt >= F.BOX_GAP)
    if gap >= F.BOX_GAP or early then
      if gap < F.BOX_GAP then s.earlyAt = t end
      s.boxAt = t
      if ataxia_boxEcho then ataxia_boxEcho("LEAVE: " .. how .. " - " .. sig.what .. cost, "white:red") end
      if F.cfg("sound") and ataxia_alarmSound then pcall(ataxia_alarmSound, "LowHealth") end -- misc_scripts/010
    else
      say("<indian_red>LEAVE<NavajoWhite> -- <white>" .. how .. "<NavajoWhite> - " .. sig.what .. cost .. ours .. ".")
    end
    record(state, what .. "; the move: " .. how .. cost:lower() .. ours, move)
  else
    say("<goldenrod>DEFEND<NavajoWhite> -- " .. what .. ": <white>" .. sig.fix .. "<NavajoWhite> (" .. note .. ")" .. ours .. ".")
    record(state, what .. "; " .. note .. ours, move)
  end
  s.steps, s.sig, s.what, s.saidAt = sig.steps, sig.sig, sig.what, t
  s.seen = s.seen or {}
  s.seen[sig.sig], s.seen[sig.what] = t, t
end

-- Whole again: health at F.READY_HP, no lock piece on us, no kill of his near.
function F.ready()
  local hp = health()
  if not hp or hp < F.READY_HP then return false end
  for _, a in ipairs(OUR_PIECES) do if up(affs()[a]) then return false end end
  return F.his() > 1
end

-- We left the room or the ground (ataxiaLeave.finish, or a room change under DEFEND or LEAVE).
function F.onLeft()
  local s, t = st(), now()
  if s.state == "RECOVER" or F.gate() == "off" or F.gate() == "hunting" then return false end
  if not s.lastHit or t - s.lastHit > 2 * F.WINDOW then return false end
  s.since, s.roomAt, s.downAt, s.arrived = t, t, nil, nil
  if F.ready() then
    s.state = "CALM"
    return false
  end
  s.state = "RECOVER"
  say("<sky_blue>RECOVER<NavajoWhite> -- stay out until <white>" .. F.READY_HP .. "%<NavajoWhite> health and no lock piece on us.")
  record("RECOVER", "we are out")
  return true
end

-- RECOVER, without a danger: the end of it, and the one word that he came after us. s.since: when we were last not whole.
local function recover(s, t)
  local here, who = F.present()
  if here and not s.arrived then
    s.arrived = true
    say("<indian_red>FOLLOWED<NavajoWhite> -- <white>" .. title(who) .. "<NavajoWhite> is here.")
    record("FOLLOWED", title(who) .. " is here")
  end
  if not F.ready() then
    s.since = t
    return s.state, false
  end
  -- He is with us: "ready" would call us to nothing new, and his hits would keep RECOVER up for the whole fight.
  if not here and t - math.max(s.since, s.lastHit or 0) < F.READY_HOLD then return s.state, false end
  s.state, s.since = "CALM", t
  if here then return s.state, true end
  say("<sky_blue>READY<NavajoWhite> -- " .. math.floor(health()) .. "% health, no lock piece on us.")
  record("READY", "whole again")
  return s.state, true
end

-- Every vitals packet, every affliction of ours gained or cured, every limb hit. Returns the state and whether it changed.
function F.check()
  local s, t = st(), now()
  local off = F.gate()
  if off and not (s.state == "RECOVER" and off == "no player attacks us") then
    -- The fight is over, or it never was one: no line.
    if s.state ~= "CALM" or s.downAt then s.state, s.since, s.downAt = "CALM", t, nil end
    if off ~= "off" then
      s.hp, s.who, s.faults = {}, {}, 0
      s.justice, s.justiceN, s.justiceSum = nil, nil, nil
    end
    return s.state, false, off
  end
  noteHealth()
  local here = F.present()
  local state, sig, move, note = F.read()
  if s.state == "RECOVER" and (RANK[state] < RANK.DEFEND or not here) then return recover(s, t) end
  if state == s.state then
    s.downAt = nil
    if here and RANK[state] > 0 then
      -- FLURRY by the spirit and by the alarm box is one danger, so the kind and its name must both change.
      local ready, other = sig.steps == 0 and s.steps == 1, sig.sig ~= s.sig and sig.what ~= s.what
      if (ready and state == "LEAVE") or ((ready or other) and t - s.saidAt >= F.SAY_GAP) then
        show(state, sig, move, note)
        return state, true
      end
    end
    return state, false
  end
  if RANK[state] > RANK[s.state] then
    if not here then return s.state, false, "nobody is on us here" end
  else
    if RANK[s.state] >= RANK.DEFEND and not health() then return s.state, false, "our health is hidden" end
    s.downAt = s.downAt or t
    if t - s.since < F.MIN_HOLD or t - s.downAt < F.CLEAR then return s.state, false, "held" end
  end
  s.state, s.since, s.downAt, s.steps = state, t, nil, nil
  if state == "LEAVE" and ataxia_leaveParalysisFirst then pcall(ataxia_leaveParalysisFirst) end
  show(state, sig, move, note)
  return state, true
end

-- What can bring a flyer down under a condition that we cannot read (a Sentinel or Druid as an elephant).
function F.flyRisk()
  local row = F.CLASS[F.facing() or ""]
  return row and row.groundsIf and ("  risk: " .. table.concat(row.groundsIf, ", ")) or ""
end

-- `pvpleave status`
function F.status()
  local s = st()
  local off = F.gate()
  local T = ataxiagui and ataxiagui.style
  local function word(v) return T and T.bool and T.bool(v) or (v and "ON" or "OFF") end
  leviEcho("def", "STATUS -- " .. (off and s.state == "CALM" and ("no advice: " .. off) or s.state))
  local noFile = F.cfg("sound") and ataxia_alarmFile and not ataxia_alarmFile("LowHealth") -- LEVI ships none (misc_scripts/010)
  cecho("\n  <grey>advice " .. word(F.cfg("on")) .. "  <grey>sound " .. word(F.cfg("sound")) .. (noFile and " <grey>(no file)" or "")
    .. "  <grey>party call " .. word(F.cfg("call")))
  if noFile then cecho("\n  <grey>for a sound, put your own file Alerts/LowHealth.mp3 into the profile's folder") end
  local _, sig = F.his()
  if sig then cecho("\n  <grey>his kill  <white>" .. sig.what .. " <grey>(" .. sig.why .. ")") end
  for _, o in ipairs(ataxiaLeave and ataxiaLeave.options and ataxiaLeave.options() or {}) do
    cecho("\n  <grey>" .. o.kind .. string.rep(" ", math.max(1, 10 - #o.kind)) .. "<white>" .. o.text .. "<grey>"
      .. (o.blocked and ("  no: " .. o.blocked) or o.kind == "fly" and F.flyRisk() or ""))
  end
end

-- A fault in the advice must not reach the prompt: it is said once. After five of them the advice stops, says so and shows
-- no state; the end of the fight starts it again.
local function check()
  local s = st()
  if (s.faults or 0) >= 5 then
    local ok, off = pcall(F.gate)
    if ok and off then s.faults = 0 end
    return
  end
  local ok, err = pcall(F.check)
  if ok then return end
  s.faults = (s.faults or 0) + 1
  if s.faults == 1 then say("<indian_red>FAILED<NavajoWhite> -- fight state: " .. tostring(err)) end
  if s.faults == 5 then
    s.state, s.since, s.downAt = "CALM", now(), nil
    say("<indian_red>STOPPED<NavajoWhite> -- no advice for the rest of this fight.")
  end
end

-- Does LEAVE stand? ataxiaDanger asks before its own box: one danger, one box. It can come first (at the hit, before the
-- vitals), so the advice is brought up to date here.
function F.leaving()
  check()
  return F.cfg("on") and st().state == "LEAVE"
end

F.handlers = F.handlers or {}
local function on(event, fn)
  if F.handlers[event] then pcall(killAnonymousEventHandler, F.handlers[event]) end
  F.handlers[event] = registerAnonymousEventHandler(event, fn)
end
on("gmcp.Char.Vitals", check)
on("aff cured", check)
on("self limb damaged", check)
on("aff gained", check)
on("gmcp.Room.Info", function()
  local s, i = st(), gmcp and gmcp.Room and gmcp.Room.Info
  if not i or i.num == nil then return end
  -- In the air the number can stay the same and the name says "Flying above ...": another place for us.
  local r = tostring(i.num) .. (type(i.name) == "string" and i.name:find("^Flying above") and " up" or "")
  if s.room == r then return end
  -- Another number is another room, and that ends a behead; a flight above this one is not shown to end it (record 1472).
  if s.room and s.room:gsub(" up$", "") ~= tostring(i.num) and Algedonic and Algedonic.beheadEnd then Algedonic.beheadEnd() end
  local left = s.room ~= nil and s.room ~= r .. " up" and RANK[s.state] >= RANK.DEFEND -- to land is not to leave
  s.room, s.roomAt = r, now()
  if left then pcall(F.onLeft) end
end)
on("gmcp.Room.RemovePlayer", function()
  local who = gmcp and gmcp.Room and gmcp.Room.RemovePlayer
  if type(who) == "string" and Algedonic and Algedonic.beheadEnd then Algedonic.beheadEnd(who) end
end)
