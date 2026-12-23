--[[mudlet
type: script
name: Own Attack Result
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Misc. Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- WHAT OUR OWN ATTACK DID (v4.7.826). The maintainer, 2026-12-22, after a group fight of 16 people: "it is very difficult to
-- see my attacks during group fights, fix with highlights and echos". Triggers highlighting/086 to 089 colour the game's lines
-- and hand them to ownAttack.line; one echo a round says the result: what HIT, what was EVADED, what stopped it.
-- Switch: `levi attackmark off` (ataxia/016) silences the echo as well as the ">>" mark.
-- Evidence: OURS, fightlogs/2026-12-22_175548_Minkai.log (17:55:48 to 17:57:52).
ownAttack = ownAttack or {}

ownAttack.FLUSH = 0.06          -- s: both halves of a round arrive in one packet
ownAttack.RUN_AGE = 0.6         -- s: a refusal line answers our round only this soon after the game ran it
ownAttack.GONE_HOLD = 1.5       -- s: no new round at a name the game could not see
ownAttack.EVADES, ownAttack.EVADE_SPAN, ownAttack.HINT_GAP = 6, 20, 300

local function st()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.ownAttack = ataxiaTemp.ownAttack or { evades = {} }
  return ataxiaTemp.ownAttack
end
local function now() return getEpoch() end
local function isTarget(who)
  return type(who) == "string" and type(target) == "string" and who:lower() == target:lower()
end
local function silent() return ataxia and ataxia.settings and ataxia.settings.attackmark == false end
local function say(text)
  if silent() then return false, "our attack marker is off (levi attackmark on)" end
  if leviEcho then leviEcho("fight", text) elseif ataxiaEcho then ataxiaEcho(text) end
  return true, "said"
end

-- The slice's venom: the game's rub line (trigger 633) came 1 ms before the hit line. Read only: snb/001 takes it.
local function rubbed()
  local rub = ataxiaTemp and ataxiaTemp.rubbedVenom
  local age = rub and now() - rub.at
  if not (age and age >= 0 and age < 0.1) then return nil end
  local aff = venom_to_aff and venom_to_aff(rub.venom)
  return type(aff) == "string" and aff or rub.venom
end

-- Lua patterns on the whole line. who = the capture that is the name.
local HITS = {
  { "^You slice into the [%a ]+ of (%a+) with .+%.$", "slice", venom = true },
  { "^You slice into (%a+) with .+%.$", "slice", venom = true },
  { "^You raze (%a+)'s aura of rebounding with .+%.$", "razed the rebounding" },
  { "^You raze (%a+)'s magical shield with .+%.$", "razed the shield" },
  { "^You quickly lunge to the side, bringing your shield around to smash into the spine of (%a+)%.$", "smash mid", "paralysis" },
  { "^Planting your feet, you drive the edge of your shield with vicious precision into the throat of (%a+)%.$", "drive", "asthma" },
  { "^You duck low and smash your shield into the knees of (%a+), causing them to buckle underneath %a+%.$", "trip", "prone" },
  { "^You smash the edge of .+ into the kneecaps of (%a+), causing %a+ to stumble%.$", "smash low", "clumsiness" },
  { "^You swing your shield around, smashing the temple of (%a+) with a backhanded blow%.$", "smash high" },
  { "^You pivot rapidly and bring your shield around to batter the head of (%a+)%.$", "club" },
  { "^You draw .+ back, then lunge forward with a savage strike to the ribs of (%a+)%.$", "shieldstrike mid", "sensitivity" },
  { "^You lunge downward, slamming the edge of .+ into the shins of (%a+)%.$", "shieldstrike low", "prone" },
  { "^You lash out at (%a+) as %a+ turns to flee%.$", "engage strike" },
  { "^As (%a+) turns away from you, you draw upon the power of isaz and deliver a vicious blow with your runeblade", "isaz strike" },
}

local function round(who)
  local s = st()
  local r = s.round
  if r and (r.who ~= who or now() - r.at > 1) then ownAttack.flush(); r = nil end
  if not r then
    r = { who = who, at = now(), hits = {}, evaded = 0, notes = {} }
    s.round = r
    if tempTimer then tempTimer(ownAttack.FLUSH, function() if st().round == r then ownAttack.flush() end end) end
  end
  return r
end

-- The one echo of the round. Section 5 of the style guide: HIT green, EVADED goldenrod, a stop word indian_red.
function ownAttack.flush()
  local s = st()
  local r = s.round
  s.round = nil
  if not r then return false, "no round is open" end
  local parts = {}
  if #r.hits > 0 then parts[#parts + 1] = "<green>HIT<white> " .. table.concat(r.hits, ", ") end
  if r.evaded > 0 then
    parts[#parts + 1] = "<goldenrod>EVADED<white>" .. (r.evaded > 1 and " x" .. r.evaded or "")
      .. (#r.hits == 0 and "<grey> -- nothing landed" or "")
  end
  for _, n in ipairs(r.notes) do parts[#parts + 1] = n end
  if #parts == 0 then return false, "nothing to say" end
  return say("<white>" .. r.who .. "<grey>: " .. table.concat(parts, "<grey> | "))
end

-- "Many people on one target are much less effective than single combat" (HELP 10.8.3, the beacon condition Errikale's Cunning):
-- 150 such lines in the two minutes of that fight, on both sides. That the beacon is what makes them is INFERRED, so no advice
-- comes with it (kb/mechanics/group-evade.md). Said once in
-- HINT_GAP s, after EVADES of them on two or more people in EVADE_SPAN s.
local function noteEvade(who)
  local s, t = st(), now()
  local list, seen, people = {}, {}, 0
  for _, e in ipairs(s.evades) do if t - e.at <= ownAttack.EVADE_SPAN then list[#list + 1] = e end end
  list[#list + 1] = { who = who, at = t }
  s.evades = list
  for _, e in ipairs(list) do if not seen[e.who] then seen[e.who] = true; people = people + 1 end end
  if #list < ownAttack.EVADES or people < 2 then return false, "too few" end
  if s.hintAt and t - s.hintAt < ownAttack.HINT_GAP then return false, "said already" end
  s.hintAt = t
  return say("<goldenrod>ATTACKS ARE EVADED HERE<grey> -- on both sides. Perhaps a beacon (Errikale's Cunning: many attackers on one person miss).")
end

--- One game line of ours, from triggers 086 (hit), 087 (evade) and 088 (stopped). Returns true when it was one.
function ownAttack.line(text)
  if type(text) ~= "string" then return false, "no line" end
  if ataxiaBasher and ataxiaBasher.enabled then return false, "hunting" end
  local s = st()
  for _, h in ipairs(HITS) do
    local who = text:match(h[1])
    if who then
      local gives = h.venom and rubbed() or h[3]
      local r = round(who)
      r.hits[#r.hits + 1] = h[2] .. (gives and " <green>" .. gives .. "<white>" or "")
      if h.venom then s.sliceAt = now() end
      s.gone, s.ran = nil, nil
      return true, h[2]
    end
  end
  local who = text:match("^(%a+) slips into the darkness, evading your attack%.$")
  if who then
    round(who).evaded = round(who).evaded + 1
    s.gone, s.ran = nil, nil
    noteEvade(who)
    return true, "evaded"
  end
  who = text:match("^(%a+) slips into the darkness, evading the attack of %a+%.$")
  if who then noteEvade(who); return true, "an ally's attack was evaded" end
  who = text:match("^(%a+) is already sprawled upon the ground%.$")
  if who then
    local n = round(who).notes
    n[#n + 1] = "<goldenrod>ALREADY PRONE<grey> (no trip)"
    s.ran = nil
    return true, "already prone"
  end
  who = text:match("^(%a+) walks in Divine Grace%. You may not harm %a+%.$")
  if who then
    local n = round(who).notes
    n[#n + 1] = "<indian_red>DIVINE GRACE<grey> -- cannot be harmed yet: another target"
    s.ran = nil
    return true, "divine grace"
  end
  who = text:match("^(%a+) raises an olive branch into the air, a bubble of uttermost serenity surrounding %a+%.$")
  if who then
    if isTarget(who) then say("<white>" .. who .. "<grey>: <indian_red>OLIVE BRANCH<grey> -- our damage does nothing for a while; afflictions still land.") end
    return true, "olive branch"
  end
  return false, "not a line of our attack"
end

--- Did a slice of ours land in this packet? Then an evade right after it is the shield half's (trigger 087).
function ownAttack.sliceLanded()
  local at = st().sliceAt
  return at ~= nil and now() - at < 0.05
end

-- THE TARGET IS NOT HERE. "You cannot see that being here." names nobody and answers many commands, so it counts only right after
-- the game RAN our round (ownAttack.ran, from dwc_runie/009) and before a line that answers it. The room list of GMCP still held a man whose corpse was carried off
-- (17:56:50.446: three rounds at him in 1.3 s, each refused). A hidden player gives the same line: the hold is short.
function ownAttack.ran(who)
  st().ran = { who = who, at = now() }
end
function ownAttack.notSeen()
  local s = st()
  local r = s.ran
  local age = r and now() - r.at
  if not (age and age >= 0 and age < ownAttack.RUN_AGE and isTarget(r.who)) then return false, "not the answer to our round" end
  local again = s.gone and s.gone.who == r.who and now() - s.gone.at < 10
  s.gone = { who = r.who, at = now() }
  s.ran = nil
  if not again then say("<white>" .. r.who .. "<grey>: <indian_red>NOT HERE<grey> (or hidden) -- the round was refused: another target.") end
  return true, "not here"
end
--- Seconds that the group round still waits because the game could not see the target; nil = go.
function ownAttack.goneHolds()
  local g = st().gone
  local age = g and isTarget(g.who) and now() - g.at
  return age and age >= 0 and age < ownAttack.GONE_HOLD and ownAttack.GONE_HOLD - age or nil
end

-- THE CHATTER OF A TARGET SWITCH. UNALLY, ENEMY, ST and SETTARGET answer with up to five lines in the middle of the fight. The
-- answers that change nothing go; "Your target is now" stays once. Only in the second after our own switch (ataxia/016).
ownAttack.SWITCH_AGE = 1
function ownAttack.switched(who) st().switch = { who = tostring(who), at = now(), said = 0 } end
--- True when this line is an answer that says nothing new.
function ownAttack.chatter(text)
  if ataxiaBasher and ataxiaBasher.enabled then return false, "hunting" end
  local w = st().switch
  local age = w and now() - w.at
  if type(text) ~= "string" or not (age and age >= 0 and age <= ownAttack.SWITCH_AGE) then return false, "no switch of ours" end
  local who = text:match("^(%a+) is not currently an ally%.$") or text:match("^(%a+) is already an enemy%.$")
  if who then return who:lower() == w.who:lower(), "ally or enemy answer" end
  who = text:match("^Your target is now: (%a+) %(an adventurer%)$")
  if who and who:lower() == w.who:lower() then
    w.said = w.said + 1
    return w.said > 1, "target line " .. w.said
  end
  return false, "not a switch answer"
end
