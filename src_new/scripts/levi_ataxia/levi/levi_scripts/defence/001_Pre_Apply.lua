--[[mudlet
type: script
name: Pre Apply
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Leviticus
- Defence
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

function getdirectionn()
random_direction = nil
if not gmcp.Room or not gmcp.Room.Info or not gmcp.Room.Info.exits then return end
for k, v in pairs(gmcp.Room.Info.exits) do
  random_direction = k
  break
end
end

-- RESTORATION TO THE LEGS BEFORE THEY BREAK (v4.7.562).
--
-- A restoration chooses its limb when it RESOLVES, 4.0 s after it was applied, not when it is applied:
-- kb/raw/logs/2026-11-01_unknown_earthlord-vs-blademaster_loss_OwkA-G99.txt, rows 470 to 573: applied for the right leg,
-- the left leg broke 3.5 s later, and 0.5 s after that the LEFT leg healed. So a salve that goes on before a double
-- break heals a leg less than 4 s after the break. Players do it ("pre-restoring", classlead #69), and the developer
-- leaves it in the game.
--
-- What it costs: no limb to heal when it resolves = "dissolves into your skin with no effect", and the salve balance is
-- gone for the 4 s all the same (6 of 6 in our logs). It does not take partial damage off a limb. So it is for one
-- moment only: both legs one hit from a break, none broken, and nothing else needs a salve. From that moment to the
-- break the eight cases in our logs took 1.4, 2.4, 2.9, 3.6, 10.9, 13.4, 18.4 and 18.9 s. One salve in 8 s covers seven
-- of them, and the leg then heals 1.7 s after its break on average, not 4. One in 4 s would cover the eighth and leave no
-- salve for anything else.
--
-- The version until v4.7.560 read the counter of another package (`slc.percentages`), which is nil here, so it never ran.
-- It also tumbled; a tumble is a decision about the fight, so it is not here.
local CURE = "restoration to legs"

-- THE ARMS BEFORE A TEKURA'S UPPER BREAK (2026-12-17, the class build of the Monk). A Tekura on the six-limb route breaks
-- both arms and the torso in one combo, then WRENCH TORSO prones us ONLY while both arms are broken and gives bruised ribs:
-- three backbreakers kill then, four without them (records 861, 868). A restoration on the arms just before his upper
-- break heals one arm about 1 s after it (the same clock as the legs above), so his wrench throws us without ribs, or not
-- at all. The simulator (tools/sim/tekura, MODEL, UNCHECKED: `--victim legs+prearms`) has his six-limb route kill 0 to 5%
-- of fights against it, against 55 to 65% without. The kill limbs: kb/classes/kill-limbs.json, Monk/Tekura (steps 1).
-- Only against a Monk that is not Shikudo (classDetect), with both arms one hit from a break, and only while he works on
-- our arms now: the opponent model's limbPace (ataxia/014) for either arm.
--
-- ONE LEG (2026-12-19, the death to Mizik). One damaged leg keeps us down: "Both of your legs must be free and unhindered
-- to do that." on every stand until it heals (OURS, kb/raw/logs/ours/2026-12-18_135613_Armali.log, rows 2830-3001: a
-- Tekura jumpkick slammed us prone and broke the right leg at 13:57:45.9, the salve went on at 46.9 when the stun ended,
-- and we died at 49.7, before its 4 s were up; the left leg was at 47.9%, so the plan for both legs never could start).
-- So the legs plan also starts when ONE leg is one attack from its break and that leg is worked now: its own last hit
-- is under FRESH old. Why this is safe: it spends no more than the plan for both legs (the same EVERY / EVERY_SCALDED
-- clock in ataxiaTemp.preRestore, which both share, so at most one salve in 8 s), the same HOLD list (nothing else needs
-- the salve, and a leg already broken or damaged gets its cure from the curing system, not from here), only against a
-- player, never while bashing. The cost is the one above: a salve that resolves with no break is lost for 4 s.
-- "One attack" is the BURST of hits on the limb (self_limb_tracking/002, ataxia_selfNextHit), not one hit: that combo
-- put 14.8% + 14.8% on the leg 1 ms apart, so at 77.5% one hit (92.3%) said "holds" while one attack (107.1%) breaks it.
local PLANS = {
  { name = "legs", cure = CURE, where = "legs", limbs = { "left leg", "right leg" },
    box = "BOTH LEGS ONE HIT FROM A BREAK: RESTORATION GOES ON NOW" },
  { name = "leg", cure = CURE, where = "legs", limbs = { "left leg", "right leg" }, one = true,
    box = "A LEG ONE ATTACK FROM A BREAK, AND HE WORKS IT: RESTORATION GOES ON NOW" },
  { name = "arms", cure = "restoration to arms", where = "arms", limbs = { "left arm", "right arm" },
    box = "TEKURA: BOTH ARMS ONE HIT FROM HIS BREAK: RESTORATION TO THE ARMS NOW", tekura = true },
}
local EVERY, EVERY_SCALDED = 8, 12 -- scalded: a restoration took 6 s (our logs of 2026-12-02)
local FRESH = 12                   -- a limb hit older than this: nobody works on our limbs now
local STALE = 2                    -- an entry that the server did not use by now goes out of its queue
local SALVE_MAX = 8                -- "You may apply another salve" is lost in a blackout: no salve takes longer than this

-- Each of these needs the salve now, stops it, or makes a closed salve dangerous.
local HOLD = { "slickness", "bloodfire", "anorexia", "heartseed", "hypothermia", "frozen", "calcifiedskull",
  "calcifiedtorso", "mildtrauma", "serioustrauma", "internalbleeding", "crushedthroat", "damagedhead", "mangledhead",
  "aeon", "retardation", "blackout", "stun", "sleeping" }
for _, limb in ipairs({ "leftleg", "rightleg", "leftarm", "rightarm" }) do
  for _, level in ipairs({ "broken", "damaged", "mangled" }) do HOLD[#HOLD + 1] = level .. limb end
end

-- Is the salve balance used? The flag is the two rows of the game (curing_bals/005 and 010). It is saved with the settings,
-- the time is not: a used salve from an old session does not count.
function ataxia_salveUsed()
  if not (ataxia.bals and ataxia.bals.used and ataxia.bals.used.salve == false) then return false end
  local at = ataxiaTemp and ataxiaTemp.salveOnAt
  return (at and getEpoch() - at < SALVE_MAX) and true or false
end

-- Is the one we fight a Tekura (a Monk that no staff line made Shikudo)? Nothing writes "Tekura" (ataxia/007).
-- `shikudostance` is OUR form (the stance triggers, never cleared): it says nothing about him (review HIGH, 2026-12-17).
local function facingTekura()
  local cd = classDetect and classDetect.state
  if cd and cd.attackerClass == "Shikudo" then return false end
  local c = ataxia_facingClass()
  return c == "Monk" or c == "Tekura"
end

-- Does he work on these limbs now? The opponent model's pace (two hits on the limb in its last 30 s, ataxia/014
-- limbPace) on either. Without the model or his name nothing says no: the other gates decide. The model records limb
-- hits only for our TARGET (O.onLimbHit): a Tekura who is not our target has no pace, which is unknown and not "no"
-- (review MEDIUM, 2026-12-17). The reason goes to the decision log.
local function worksOn(limbs)
  local cd = classDetect and classDetect.state
  local who = cd and cd.attackerName
  if not (ataxiaOpponent and ataxiaOpponent.limbPace and who) then return true end
  if type(target) ~= "string" or target:lower() ~= tostring(who):lower() then
    if ataxia_decision then
      pcall(ataxia_decision, "preRestore", "pick", "arms: " .. tostring(who) .. " is not our target, his pace is not measured: allowed")
    end
    return true
  end
  for _, limb in ipairs(limbs) do
    local ok, pace = pcall(ataxiaOpponent.limbPace, who, limb)
    if ok and pace then return true end
  end
  return false
end

-- What his next attack on the limb does (self_limb_tracking/002). Without that helper: the last hit, as before.
local function nextHitOf(limb)
  if ataxia_selfNextHit then return ataxia_selfNextHit(limb) end
  local d = selfLimbDamage[limb]
  return d and tonumber(d.lastHit) or 0
end

-- Why no salve goes on now, or nil: then it must. `plan` (PLANS) nil = the legs, as before.
function ataxia_preRestoreHeld(plan)
  plan = plan or PLANS[1]
  local sl, a = selfLimbDamage, ataxia and ataxia.afflictions
  if not (sl and sl.config and sl.config.enabled and sl.config.preRestore) or not a then return "off" end
  if ataxiaBasher and ataxiaBasher.enabled then return "bashing" end
  local now = getEpoch()
  if not sl.lasthitAt or now - sl.lasthitAt > FRESH then return "no limb hit" end
  if plan.one then
    local worked
    for _, limb in ipairs(plan.limbs) do
      local d = sl[limb]
      local nextHit = nextHitOf(limb)
      if nextHit > 0 and d.damage < 100 and d.damage + nextHit >= 100 and d.burstAt and now - d.burstAt <= FRESH then
        worked = limb
        break
      end
    end
    if not worked then return "no leg one attack from a break and worked now" end
  else
    for _, limb in ipairs(plan.limbs) do
      local d = sl[limb]
      local nextHit = nextHitOf(limb) -- 0 = no hit measured: we do not know what the next one does
      if nextHit <= 0 or d.damage + nextHit < 100 then return limb .. " holds" end
    end
  end
  if not ataxia_facingClass() then return "no player" end
  if plan.tekura then
    if not facingTekura() then return "not a Tekura" end
    if not worksOn(plan.limbs) then return "he does not work on the " .. plan.where .. " now" end
  end
  for _, aff in ipairs(HOLD) do
    if a[aff] then return aff end
  end
  if (tonumber(a.burning) or 0) >= 4 then return "burning" end
  if Algedonic and Algedonic.fireClose and Algedonic.fireClose() then return "burning" end -- INCINERATE is near
  -- Anorexia is what comes next, and its cure is a salve.
  if a.asthma and a.impatience then return "a lock grows" end
  if ataxia_salveUsed() then return "salve balance" end
  local st = ataxiaTemp and ataxiaTemp.preRestore
  if st and now - st.at < (a.scalded and EVERY_SCALDED or EVERY) then return "done" end
end

-- Every prompt (trigger 318). The legs first (both, then one worked leg); the arms only against a Tekura.
function ataxia_preRestore()
  ataxiaTemp = ataxiaTemp or {}
  local st = ataxiaTemp.preRestore
  if st and st.waiting and getEpoch() - st.at > STALE then
    st.waiting = nil
    local cure = st.cure or CURE
    -- Two other rules put the same cure in the queue (ataxia/004: a Druid's vines, internal bleeding). Theirs stays.
    local a = ataxia.afflictions
    local theirs = cure == CURE and (a.internalbleeding or (a.entangled and ataxia_facingClass() == "Druid"))
    if not theirs then send("curing queue remove " .. cure, false) end
    if not st.answered and not ataxiaTemp.preRestoreSilent then
      ataxiaTemp.preRestoreSilent = true
      ataxiaEcho("The game did not answer <cyan>curing queue insert 1 " .. cure .. "<reset>, and no salve went on.")
    end
  end
  for _, plan in ipairs(PLANS) do
    if not ataxia_preRestoreHeld(plan) then
      ataxiaTemp.preRestore = { at = getEpoch(), waiting = true, cure = plan.cure, where = plan.where }
      send("curing queue insert 1 " .. plan.cure, false)
      ataxia_boxEcho(plan.box, "black:yellow")
      return true
    end
  end
  return false
end

-- A salve went on (trigger curing_bals/010): "legs" is ours, "skin" or "body" is another one and ours still waits.
function ataxia_salveWentOn(where)
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.salveOnAt = getEpoch()
  local st = ataxiaTemp.preRestore
  if st and st.waiting and where == (st.where or "legs") then st.waiting = nil end
  if Algedonic and Algedonic.earthSalve then Algedonic.earthSalve(where) end
end

-- The answer of the game (trigger pre_apply/001).
function ataxia_preRestoreQueued()
  local st = ataxiaTemp and ataxiaTemp.preRestore
  if st then st.answered = true end
end
