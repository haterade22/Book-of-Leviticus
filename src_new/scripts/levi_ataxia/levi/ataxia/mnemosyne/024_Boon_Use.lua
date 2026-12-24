--[[mudlet
type: script
name: Boon Use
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
    ============================================================================
    THE AUTOMATIC USE OF A BOON: one registry, and the truth about the rest
    ============================================================================
    The maintainer, 2026-12-15: "I want all boons that we know about to be incorporated into our system to be used
    automatically when they should be used. For example here Robust Restoration isn't set up." The advisor recommended it
    (score 40) and no code ever sent RESTORE for it.

    TWO PARTS.
    1. U.RULES: boon -> when -> command -> guard -> confirmation, for a boon whose effect needs a command of its own at a
       moment that no class round owns. A boon that changes a class's attack stays in that class's round (basher/002) and its
       flag in 004 M.BOON_FLAGS; this is not a second home for those.
    2. U.CENSUS (GENERATED from .claude/projects/mnemosyne/boon-use.json by tools/boon_use.py): what each known boon needs and
       whether we do it. The boon screen says it on one line, and a boon that we cannot use wins no points for it (014).

    Everything is a global of its own, not a field of ataxia.mnemosyne: that table is saved with the settings and merged back
    over the code at login (001). Session state: ataxiaTemp.boonUse.
    ============================================================================
]]--

ataxiaBoonUse = ataxiaBoonUse or {}
local U = ataxiaBoonUse

local function M() return ataxia and ataxia.mnemosyne end
local function S() return M() and M().swarm end
local function now() return (getEpoch and getEpoch()) or os.time() end

local RESEND = 2      -- s: no second send before GMCP can show the first one's equilibrium (as BOIL_RESEND, basher/001)
local COST_LINE = 0.5 -- s: the cost line comes with the action's own lines, right behind its run line
local VERDICT = 0.5   -- s after the run line: is our equilibrium spent (it landed) or still up (refused)? The action's own prompt
                      -- comes with its lines; the fight's round holds this long (U.answerOpen), so no attack of ours spends it first
local LAPSE = 3       -- s after a send with no run line: something cleared the queue
local ROUND_HOLD = 5  -- s a round replays the command with no run line before it gives up
local BACKOFF = 20    -- s of rest after ROUND_HOLD, or after LAPSES lapses in a row
local LAPSES = 3
local REFUSALS = 2    -- refusals in a row: the game does not take it now, so none until the next ripple
local ROUND_GAP = 6   -- s from one landed use to the next in a fight, so that our attacks run in between
local STEP_MOST = 2   -- uses for each clear of a room before the walk goes on
local STEP_WAIT = 6   -- s that the walk waits for one use

-- The map's ripple first: `run.ripple` comes from the tracker's answer, and with reporting off it can stay 0 (004 M.tantrumArm).
local function ripple()
  local m = M()
  return (m and m.map and tonumber(m.map._ripple)) or (m and m.run and tonumber(m.run.ripple)) or 0
end

local function state(name)
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.boonUse = ataxiaTemp.boonUse or {}
  local all = ataxiaTemp.boonUse
  all[name] = all[name] or { refused = 0, lapsed = 0, landed = 0 }
  return all[name]
end

-- Is what the rule spends down (its equilibrium, or its balance: rule.uses)?
local function spent(rule)
  local gv = gmcp and gmcp.Char and gmcp.Char.Vitals
  return type(gv) == "table" and tostring(gv[rule.uses or "eq"]) ~= "1"
end

local function decide(rule, action, why)
  if ataxia_decision then ataxia_decision("boon use", action, rule.boon .. ": " .. tostring(why)) end
end

-- A reason that stands for many ticks is one row: digits masked, once until another reason comes.
local function sayOnce(rule, why)
  local st = state(rule.boon)
  local key = tostring(why):gsub("%d+", "#")
  local site = key:match("^no %S+ (.-): ") or ""
  st.said = type(st.said) == "table" and st.said or {}
  if st.said[site] == key then return end
  st.said[site] = key
  decide(rule, "hold", why)
end

-- ---------------------------------------------------------------------------------------------------
-- ROBUST RESTORATION
-- ---------------------------------------------------------------------------------------------------
-- "Your survival restoration ability restores 15% of your health and cures you of a random affliction." RESTORE: 100 mana (more
-- with broken limbs), 3.00 s of equilibrium BASE, not entangled, not paralysed, no arms or legs needed, non-aggressive
-- (kb/raw/abadmin/survival_restoration_1401.txt). OURS is base x ataxia_eqFactor, 2.55 s with the diadem (calculated).
--
-- WHERE IT PAYS (kb/mechanics/mnemosyne-boons.md, "Robust Restoration: when RESTORE pays"). In a WAIT our equilibrium idles, so it is
-- free: the recovery, the funnel, a last stand behind our shield, a clear room. 386 recoveries in our recorded wades, and 143 of them were
-- healed and waited for an affliction. In a FIGHT it costs an attack in every class (an equilibrium action and a balance attack
-- cost the sum of their times, kb/mechanics/balance-and-queueing.md), and the enemy lives that much longer. So there it must heal more
-- than the room takes from us in that time, and only when health nears the line at which we leave.
local NO_CURE_REST = 20     -- s: the last use took nothing off us, so the afflictions alone are no reason for another
local WAIT_GAP = 10         -- s from one landed use to the next in a wait: the equilibrium stays up most of a recovery (tier 1 review)
local WAIT_AFF_AGE = 6      -- s of a recovery after which ONE affliction left is enough
local STEP_AT = 75          -- %: a clear room before the sweep's step (as magiHotSpringsAt)
local CLEAR_AT = 60         -- %: a clear room with the explorer off: the equilibrium holds the player's own step
local FIGHT_OVER = 20       -- points above the escape line where a fight may use it
local FIGHT_OVER_AFFS = 35  -- the same, with two or more afflictions that a random cure takes
local FIGHT_CAP = 70        -- %: the fight's line at most (35 + 35); with Echo of Nemuritoaure (55) it would be 90 (tier 1 review)
local FIGHT_MARGIN = 1.25   -- the heal must be this many times the damage of its own seconds
local LAST_TARGET = 15      -- %: the one denizen here is nearly dead, so the attack ends the damage sooner

local LIMBS = { "brokenleftarm", "brokenrightarm", "brokenleftleg", "brokenrightleg" }

-- What RESTORE can take off us: afflictions that a random cure takes, and one more for the broken limbs (it heals them all).
local function loads()
  local n = ataxia_randomCurableCount and tonumber((ataxia_randomCurableCount())) or 0
  local affs = (ataxia and ataxia.afflictions) or {}
  for _, k in ipairs(LIMBS) do
    if affs[k] then return n + 1 end
  end
  return n
end

local function healPct(rule)
  local rec = M() and M().boonInfo and M().boonInfo(rule.boon)
  local text = type(rec) == "table" and type(rec.description) == "string" and rec.description or ""
  return tonumber(text:match("(%d+)%% of your")) or rule.heal
end

local function cost(rule)
  return (ataxia_eqSeconds and tonumber((ataxia_eqSeconds(rule.eq)))) or rule.eq
end

local function restoreDue(rule, kind)
  local hp = ataxiaBasher_safeHpp and tonumber((ataxiaBasher_safeHpp("health"))) or 0
  if hp <= 0 then return false, "our health is not known" end
  local heal, n = healPct(rule), loads()
  local hidden = ataxia_healthHidden and ataxia_healthHidden()
  if hidden then
    if kind == "round" or kind == "clear" then return false, "our health is hidden (" .. tostring(hidden) .. ")" end
    local last = tonumber(bashStats and bashStats.lastDamageAt) or -1e9
    if now() - last <= 30 then return true, "our health is hidden, and we fought in the last 30 s" end
    return false, "our health is hidden, and no hit came in the last 30 s"
  end
  local head = "health " .. hp .. "%, " .. n .. " to cure"
  local st = state(rule.boon)
  if n > 0 and st.loadsAt and st.landedAt and n >= st.loadsAt and now() - st.landedAt < NO_CURE_REST then
    n, head = 0, head .. " (the last one took none)"
  end
  if kind == "wait" then
    if hp <= 100 - heal then return true, head .. ": nothing of the " .. heal .. "% is lost" end
    if n >= 2 then return true, head end
    local since = S() and S().state == "recovering" and tonumber(S().recoverStarted)
    if n == 1 and since and now() - since >= WAIT_AFF_AGE then return true, head .. ", and the recovery waits for it" end
    return false, head .. ": not worth it"
  elseif kind == "step" then
    if hp <= STEP_AT then return true, head .. ": at or under " .. STEP_AT .. "% before the next room" end
    if n >= 2 then return true, head .. " before the next room" end
    return false, head .. ": fit for the next room"
  elseif kind == "clear" then
    if hp <= CLEAR_AT then return true, head .. ": at or under " .. CLEAR_AT .. "% in a clear room" end
    return false, head .. ": above " .. CLEAR_AT .. "%, and the step is yours"
  end
  -- A fight.
  local line = S() and S().escapeLine and tonumber((S().escapeLine())) or 35
  local at = math.min(line + (n >= 2 and FIGHT_OVER_AFFS or FIGHT_OVER), FIGHT_CAP)
  if hp > at then return false, head .. ": above " .. at .. "% the attack is worth more" end
  local max = tonumber(ataxia and ataxia.vitals and ataxia.vitals.maxhp) or 0
  if max <= 0 then return false, "our maximum health is not known" end
  local rate = ataxiaBasher_incomingRate and tonumber((ataxiaBasher_incomingRate())) or 0
  local secs = cost(rule)
  local gain, loss = max * heal / 100, rate * secs
  if gain <= loss * FIGHT_MARGIN then
    return false, string.format("%s: the room takes %d in its %.1f s and it heals %d: attack or leave", head, loss, secs, gain)
  end
  local left = ataxiaBasher_infoHp and ataxiaBasher_infoHp() -- basher/001: never the health of the denizen that just died
  local here = M() and M()._denizenCount and tonumber((M()._denizenCount())) or 0
  if here <= 1 and left and left > 0 and left <= LAST_TARGET then
    return false, head .. ": the last denizen is at " .. left .. "%, the attack ends it"
  end
  return true, string.format("%s: it heals %d, the room takes %d in its %.1f s", head, gain, loss, secs)
end

-- ---------------------------------------------------------------------------------------------------
-- MIND PALACE (stage 2, 2026-12-15)
-- ---------------------------------------------------------------------------------------------------
-- "While protected by a curseward, you are immune to mental afflictions." CURSEWARD: 4.50 s of equilibrium and 250 mana BASE, not entangled,
-- not paralysed, non-aggressive (kb/raw/abadmin/survival_curseward_1405.txt). Raised where our equilibrium idles, never in a fight (4.5 s of
-- it there would hold an attack or an escape). While it is up the boon works and the screen says nothing. What takes the curseward down
-- in the tower is not known (live check 204).
local function cursewardDue(rule, kind)
  if ataxia and ataxia.defences and ataxia.defences.curseward then return false, "the curseward is up", true end
  if kind == "round" then return false, "not in a fight: 4.5 s of equilibrium", true end
  return true, "the curseward is down: up, it makes us immune to mental afflictions"
end

-- ---------------------------------------------------------------------------------------------------
-- BROKEN LIMBS THAT NO SALVE MENDS (2026-12-21, OURS: the wade of that day, ripple 52)
-- ---------------------------------------------------------------------------------------------------
-- RESTORE needs no boon to mend: "Energy wreathes itself about your body to heal your limbs.", all four broken limbs at once for 7.14 s of
-- equilibrium, one for 2.14 s (OURS, 11:54:22, 11:56:54, 11:57:06). Our last mending ran out at 11:51:18 under Ricketts (each attack of ours
-- breaks a limb). With both arms broken the game refuses every attack (204 refusals) and SSC eats no mineral (RIFTEAT needs an arm), so
-- the afflictions piled up: 90 s at 11:51, 26 s and 27,000 health at 11:56, until the maintainer typed RESTORE.
-- So: both arms out, or down on a broken leg, for LIMB_BLOCKED s (SSC mends one each second when it can) goes in a fight too; any broken limb
-- in a quiet moment after LIMB_ANY s. With no mending left (029 ataxiaCureWatch.out) both go after LIMB_OUT s.
-- A damaged or mangled limb is not healed by it (kb/afflictions/locks.md, "Salvelock"), so a bad leg of that kind keeps us down: no use.
local LIMB_BLOCKED, LIMB_ANY, LIMB_OUT = 4, 8, 0.5
local function limbState(startOnly)
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.limbAt = ataxiaTemp.limbAt or {}
  local a, at, t = (ataxia and ataxia.afflictions) or {}, ataxiaTemp.limbAt, now()
  local n, oldest = 0, nil
  for _, k in ipairs(LIMBS) do
    if a[k] then
      at[k] = at[k] or t
      n = n + 1
      if not oldest or at[k] < oldest then oldest = at[k] end
    elseif not startOnly then
      at[k] = nil
    end
  end
  if n == 0 then return 0 end
  local function worse(side, part) return a["damaged" .. side .. part] or a["mangled" .. side .. part] end
  local function outAt(part) -- since when BOTH limbs of a pair are out: the later one's time
    local since = 0
    for _, side in ipairs({ "left", "right" }) do
      local k = "broken" .. side .. part
      if a[k] then since = math.max(since, at[k]) elseif not worse(side, part) then return nil end
    end
    return since
  end
  local blocked, since, part
  if (a.brokenleftarm or a.brokenrightarm) and outAt("arm") then
    blocked, since, part = "both arms are out: no attack and no mineral", outAt("arm"), "arms"
  elseif a.prone and (a.brokenleftleg or a.brokenrightleg) and not worse("left", "leg") and not worse("right", "leg") then
    blocked, since = "down on a broken leg: no stand", math.min(at.brokenleftleg or t, at.brokenrightleg or t)
    part = "leg"
  end
  return n, t - oldest, blocked, since and t - since or nil, part
end
U.limbState = limbState -- tests, and 029
-- "aff gained" only STARTS a clock: a DIAGNOSE empties our table and fills it again, one event for each affliction (review of v4.7.787).
function U.limbClock() return limbState(true) end

local function mendingOut() return ataxiaCureWatch ~= nil and ataxiaCureWatch.out ~= nil and ataxiaCureWatch.out("mending") == true end

-- WHAT IT COSTS US (review of v4.7.787, HIGH): RESTORE holds the equilibrium, and with it every way out, for these seconds by the number of
-- broken limbs. OURS, 2026-12-21: 2.14 s for one, 4.28 s for two (twice), 7.14 s for four (three times); three is between them (ESTIMATE). While the room takes more than
-- brings us to the escape line in that time, we leave instead. With no way out it goes at any health: with no arm we neither hit nor heal, so
-- waiting costs the same health and gives nothing (second review: a stamp of the danger level answered this question too late, and we died).
local RESTORE_SECS = { 2.14, 4.28, 5.71, 7.14 }
local function noWayOut() -- the question of basher/001 lastStandRetreatOpen, asked of the swarm itself
  local sw = S()
  if not (sw and sw._enabled and sw._enabled()) then return true end -- nothing of ours moves us; the player's own ESCAPE holds us (U.ready)
  if sw.state == "recovering" or (sw.moveLocked and sw.moveLocked()) or (sw._retreatInFlight and sw._retreatInFlight()) then return false end
  if not sw._escapeRouteReady then return true end
  local ok, ready = pcall(sw._escapeRouteReady)
  return ok and ready ~= true
end
local function limbsAfford(n)
  local secs = RESTORE_SECS[math.min(n, #RESTORE_SECS)]
  local v = (ataxia and ataxia.vitals) or {}
  local hp, max = tonumber(ataxiaBasher_safeHp and ataxiaBasher_safeHp() or v.hp) or 0, tonumber(v.maxhp) or 0
  if hp <= 0 or max <= 0 then return true, string.format("%.1f s", secs) end -- unknown: nothing to weigh, and no arm does nothing
  local rate = ataxiaBasher_incomingRate and tonumber((ataxiaBasher_incomingRate())) or 0
  if rate <= 0 then return true, string.format("%.1f s, and nothing hits us", secs) end
  local left = hp - rate * secs
  local line = max * (S() and S().escapeLine and tonumber((S().escapeLine())) or 35) / 100
  local text = string.format("%.1f s, and the room takes %d in it", secs, rate * secs)
  if left > line then return true, text end
  if noWayOut() then return true, text .. "; no way out" end
  return false, text .. string.format(": %d health is left, the escape goes first", math.max(0, left))
end

local function limbsDue(_, kind)
  local n, age, blocked, blockedFor, part = limbState()
  if n == 0 then return false, "no broken limb", true end
  local out = mendingOut()
  local tail = out and "no mending is left" or "no salve mended it"
  if blocked and blockedFor >= (out and LIMB_OUT or LIMB_BLOCKED) then
    -- A class that attacks without arms (Psion, Pariah) loses nothing yet: in a round the game's own refusal must be fresh, while a salve is left.
    if kind == "round" and part == "arms" and not out then
      local refused, why = false, "no weapon reader"
      if ataxiaBasher_weaponRefused then refused, why = ataxiaBasher_weaponRefused() end
      if not refused then return false, "both arms are out, and our attack still goes (" .. tostring(why) .. ")" end
    end
    local ok, price = limbsAfford(n)
    return ok, string.format("%s for %.1f s, and %s (%s)", blocked, blockedFor, tail, price)
  end
  if kind ~= "round" and age >= (out and LIMB_OUT or LIMB_ANY) then
    local ok, price = limbsAfford(n)
    return ok, string.format("%d broken for %.1f s, and %s (%s)", n, age, tail, price)
  end
  return false, n .. " broken, the salve comes first", true
end

-- ---------------------------------------------------------------------------------------------------
-- CAVALRY: THE MOUNT THAT WAS LEFT BEHIND (v4.7.820, OURS: the wade of 2026-12-22)
-- ---------------------------------------------------------------------------------------------------
-- "When you are mounted, you deal 10% more damage." (its echo: 20%). Where the mount is, and what brings it: basher/013. It comes back by
-- itself when we walk back into its room (within 27.6 s in all but 3 of the 1,451 absences that ended), so only a longer absence calls it. Never with a denizen here, never
-- hurt, never while a pull or a funnel waits for followers: it takes our balance for 2 s, and a tumble out needs that balance. Two calls that
-- did not put us in the saddle (no mount, or no vault: `curing usevault no`): not again until we ride.
local MOUNT_ABSENT = 30 -- s
local MOUNT_HP = 60     -- %
local MOUNT_CALLS = 2   -- calls in a row that did not put us in the saddle
local MOUNT_COMES = 5   -- s after a call: do we ride? (the urn: after 2.0 s; the whistle's time is not captured)
local MOUNT_SETTLE = 4  -- s the walk waits for the server's own VAULT (OURS: at the balance line, 2.0 s after the urn)

local function mountDue(rule, kind)
  if kind == "round" then return false, "not in a fight: it takes our balance", true end
  local gone = ataxiaBasher_mountGone and ataxiaBasher_mountGone()
  if not gone then return false, "the mount is here, or no room was read yet", true end
  if gone < MOUNT_ABSENT then return false, "it may still come back by itself", true end
  if ataxiaTemp.mountCallFails and ataxiaTemp.mountCallFails >= MOUNT_CALLS then return false, "called " .. MOUNT_CALLS .. " times, and we do not ride" end
  local at = state(rule.boon).landedAt
  if at and now() - at < MOUNT_COMES + 1 then return false, "called a moment ago", true end
  local sw = S()
  if sw and sw.flying then return false, "in the air", true end
  if sw and sw.state and sw.state ~= "idle" and sw.state ~= "recovering" then return false, "followers may come: our balance stays free", true end
  if M() and M()._denizenCount and (tonumber((M()._denizenCount())) or 0) > 0 then return false, "a denizen is here", true end
  local hp = ataxiaBasher_safeHpp and tonumber((ataxiaBasher_safeHpp())) or 0
  if hp < MOUNT_HP then return false, "health " .. hp .. "% is under " .. MOUNT_HP .. "%: our balance stays free" end
  return true, string.format("the mount was left behind %.0f s ago, and the boon works from the saddle", gone)
end

local function mountCalled(rule)
  if ataxiaBasher_mountedSet then ataxiaBasher_mountedSet(false, "the mount was called") end
  local mine = now()
  ataxiaTemp.mountCallOpen = mine -- the vault ends it (basher/013 ataxiaBasher_mountedSet)
  tempTimer(MOUNT_COMES, function()
    if ataxiaTemp.mountCallOpen ~= mine then return end
    ataxiaTemp.mountCallOpen = nil
    ataxiaTemp.mountCallFails = (ataxiaTemp.mountCallFails or 0) + 1
    decide(rule, "failed", rule.command .. " did not put us in the saddle (" .. ataxiaTemp.mountCallFails .. ")")
    if ataxiaTemp.mountCallFails == MOUNT_CALLS and leviEcho then
      leviEcho("cure", "<indian_red>" .. rule.command:upper() .. "<reset> did not put you in the saddle " .. MOUNT_CALLS .. " times (" .. rule.boon
        .. "). Not again until you ride: call and mount it yourself, or type CURING USEVAULT ON.")
    end
  end)
end

-- ---------------------------------------------------------------------------------------------------
-- THE RUNEWARDEN'S GROUND RUNES IN A WAIT (v4.7.821)
-- ---------------------------------------------------------------------------------------------------
-- User, 2026-12-22: "we should use dagaz and uruz runes for tougher situations, for example, when we have to hit or run or flee". In a wait our
-- balance idles, so a sketch there is free: the ground recovery after an escape, the room next door of a hit and run (one room, up to 20
-- visits in a ripple, OURS), the funnel before the followers come. What each rune does and its measured size: basher/002 staysHere and
-- ataxiaBasher_rwDagaz. Uruz first; dagaz first when our health needs nothing.
local RUNE_HP = 90    -- %: above it there is little to heal
local RUNE_LEFT = 5   -- %: a recovery this near its end is over before the first heal (6.0 s)
local function runeDue(rule)
  local sw = S()
  if sw and sw.flying then return false, "we are in the air", true end
  if (tonumber((M()._denizenCount and M()._denizenCount())) or 0) > 0 then return false, "a denizen is here: the round sketches it", true end
  local hp = ataxiaBasher_safeHpp and tonumber((ataxiaBasher_safeHpp("health"))) or 0
  if hp <= 0 then return false, "our health is not known" end
  local back = sw and sw.state == "funnel" and not (sw._hitRunEmptied and sw._hitRunEmptied()) -- a hit and run or a funnel: we fight here, or come back here
  if not (back or sw and sw.state == "recovering") then return false, "no wait of the swarm tactics runs", true end
  -- The bloodshield goes first: both places raise it in the same wait (S._sipWait, S._armRecoverHold), and it needs our balance up.
  if (sw._hitRun or sw.recoverGround) and ataxiaBasher_bloodshieldReady and ataxiaBasher_bloodshieldReady() then
    return false, "the bloodshield goes first"
  end
  local affs = ataxia_randomCurableCount and tonumber((ataxia_randomCurableCount())) or 0
  local to = math.min(RUNE_HP, tonumber(sw.recoverTarget) or (sw._cfg and tonumber(sw._cfg().recoverAt)) or 95)
  -- A HIT AND RUN GOES BACK AT ONCE WHEN WE ARE WELL (v4.7.829): six of seven such sketches began at 95% health or more, and four of the seven
  -- never healed anything (OURS, 2026-12-22). So the room next door gets it from RUNE_HP % down; a funnel, where we fight, at any health.
  local quick = back and type(sw._hitRun) == "table" and hp > RUNE_HP
  local heals = back and not quick or not back and hp <= to - RUNE_LEFT -- uruz pays here
  if rule.rune == "uruz" then
    if quick then return false, "health " .. hp .. "%: the hit and run goes back in at once", true end
    if back then return true, "we stay in this room or come back to it (" .. hp .. "%)" end
    if not heals then return false, "health " .. hp .. "%: the recovery ends before the first heal" end
    return true, "it heals us while we recover (" .. hp .. "% of " .. to .. "%)"
  end
  if affs < 1 then return false, "no affliction that a random cure takes" end
  if heals and ataxiaBasher_groundRuneFree("uruz") then return false, "uruz goes first", true end
  return true, affs .. " affliction(s) that it can take"
end
local function runeRule(rune, name)
  return {
    boon = name, rune = rune, command = "sketch " .. rune .. " on ground", -- no boon: its name in the texts
    held = function()
      local st = gmcp and gmcp.Char and gmcp.Char.Status
      return st ~= nil and st.class == "Runewarden" and ataxiaBasher_groundRuneFree ~= nil and (ataxiaBasher_groundRuneFree(rune))
    end,
    uses = "bal", queue = "eqbal", mana = 0, reserve = 0, waitGap = 1,
    refusedRest = 60, only = "wait", last = true, -- the round has its own sketch; a heal goes before a rune
    -- A broken limb too: "Both your arms must be free and functioning to do that.", "Both of your legs must be free and unhindered to do that."
    -- (OURS, 2026-12-22 09:27 and 09:53). Asked twice with one, the rule rested for the whole recovery.
    blocks = { "paralysis", "entangled", "webbed", "transfixation", "impaled", "constricted", "bound", "snared", "stun", "aeon",
               "unconsciousness", "deepsleep", "asleep", "sleeping", "prone",
               "brokenleftarm", "brokenrightarm", "brokenleftleg", "brokenrightleg", "damagedleftarm", "damagedrightarm", "damagedleftleg",
               "damagedrightleg", "mangledleftarm", "mangledrightarm", "mangledleftleg", "mangledrightleg" },
    due = runeDue,
  }
end

-- Do we hold what the rule needs? A boon's flag, or the rule's own question.
local function held(rule)
  if rule.held then return rule.held() == true end
  return _G[rule.flag] == true
end

U.RULES = {
  ["Uruz rune"] = runeRule("uruz", "Uruz rune"),
  ["Dagaz rune"] = runeRule("dagaz", "Dagaz rune"),
  ["Cavalry"] = {
    boon = "Cavalry", flag = "mnemCavalry", command = "rub urn",
    held = function()
      if mnemCavalry ~= true or not ataxiaBasher_mountCall then return false end
      local r = U.RULES["Cavalry"]
      local command, uses = ataxiaBasher_mountCall()
      if not command then return false end
      r.command, r.uses = command, uses
      return true
    end,
    uses = "bal", queue = "eqbal",      -- RUB URN spends balance, WHISTLE MOUNT equilibrium (basher/013 ataxiaBasher_mountCall)
    mana = 0, reserve = 0,
    refusedRest = 300,                  -- a slain mount cannot be called for a time ("how long until you can summon a new one")
    blocks = { "paralysis", "entangled", "webbed", "transfixation", "impaled", "constricted", "bound", "snared", "stun", "aeon",
               "unconsciousness", "deepsleep", "asleep", "sleeping", "prone" },
    due = mountDue,
    missing = "no mount is known: list your mounts once (MOUNTS)",
    onLanded = mountCalled,
    settle = function(st)               -- the walk waits until we are in the saddle, or the owl stays behind again
      return st.landedAt ~= nil and now() - st.landedAt < MOUNT_SETTLE and ataxiaTemp.mountCallOpen ~= nil
    end,
  },
  ["Broken limbs"] = {
    boon = "Broken limbs", command = "restore", -- no boon: its name in the texts
    held = function() return (limbState()) > 0 end,
    eq = 3.00, mana = 100, perLimb = 100,       -- BASE (ABADMIN 1401); four limbs took 266 mana at most (OURS, a FOCUS beside it)
    reserve = 5,                                -- not the 45% of the server curing: with no arm we heal and hit nothing
    roundGap = 1, waitGap = 1,                  -- the next break is a new reason; the cost itself spaces them
    dyingToo = true,                            -- DYING FAST with no way out does not hold it (limbsAfford weighs the rest)
    hold = 9, backoff = 3, refusedRest = 15,    -- off equilibrium for up to 7.14 s after the last one; never off for a whole ripple
    blocks = { "paralysis", "entangled", "webbed", "transfixation", "impaled", "constricted", "bound", "snared", "stun", "aeon",
               "unconsciousness", "deepsleep", "asleep", "sleeping" },
    due = limbsDue,
  },
  ["Mind Palace"] = {
    boon = "Mind Palace", flag = "mnemMindPalace", command = "curseward",
    eq = 4.50, mana = 250, reserve = 45, perLimb = 0, -- BASE (ABADMIN 1405); the server curing's 45% floor, as RESTORE's
    def = "curseward",                                -- up, the boon works whoever raised it (also with `mnem use off`)
    blocks = { "paralysis", "entangled", "webbed", "transfixation", "impaled", "constricted", "bound", "snared", "stun", "aeon",
               "unconsciousness", "deepsleep", "asleep", "sleeping" },
    due = cursewardDue,
  },
  ["Robust Restoration"] = {
    boon = "Robust Restoration", flag = "mnemRobustRestoration", command = "restore",
    heal = 15, eq = 3.00,                 -- BASE (ABADMIN 1401)
    mana = 100, reserve = 45,             -- the base cost, and the server curing's own floor: "Will use mana above: 45% mana"
                                          -- (kb/curing/server-side-curing.md; clot and focus stop below it)
    perLimb = 100,                        -- ASSUMED: the base cost again for each broken limb ("these increase with 1/2/3/4 limbs broken",
                                          -- ABADMIN 1401, with no size); the real cost is a live check
    blocks = { "paralysis", "entangled", "webbed", "transfixation", "impaled", "constricted", "bound", "snared", "stun", "aeon",
               "unconsciousness", "deepsleep", "asleep", "sleeping" },
    due = restoreDue,
  },
}

-- Two rules share RESTORE (the boon's and the limbs'): the one that sent it LAST, else one that we hold. A stamp older than its own replay
-- time and the lapse is no answer's owner (review of v4.7.787: a forgotten stamp took the other rule's answer).
local function stampOf(name, rule, t)
  local st = ataxiaTemp and ataxiaTemp.boonUse and ataxiaTemp.boonUse[name]
  local at = st and math.max(st.ranAt or 0, st.lastAt or 0, st.sentAt or 0) or 0
  if at <= 0 or t - at > (rule.hold or ROUND_HOLD) + LAPSE then return nil end
  return at
end
local function ownerOf(command)
  local best, bestAt, t = nil, nil, now()
  for name, rule in pairs(U.RULES) do
    local at = rule.command == command and stampOf(name, rule, t)
    if at and (not bestAt or at > bestAt) then best, bestAt = rule, at end
  end
  return best
end
local function ruleOf(command)
  command = tostring(command or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local owner = ownerOf(command)
  if owner then return owner end
  for _, rule in pairs(U.RULES) do
    if rule.command == command and held(rule) then return rule end
  end
  return nil
end

function U.on() return not (ataxia and ataxia.settings and ataxia.settings.boonUse == false) end

-- ONE GAP FOR EVERY EQUILIBRIUM SPENDER IN A WAIT (tier 1 review of v4.7.696): WAIT_GAP was kept per rule, so CURSEWARD could follow a
-- landed RESTORE on the next tick. A wait now asks every rule with an equilibrium cost: one landed less than WAIT_GAP s ago, or one whose
-- answer is not in, holds the others. Returns why, or nil. A fight's round keeps its own ROUND_GAP per rule.
function U._eqGap(name, t)
  local all = ataxiaTemp and ataxiaTemp.boonUse
  if type(all) ~= "table" then return nil end
  for other, rule in pairs(U.RULES) do
    local s2 = all[other]
    if rule.eq and type(s2) == "table" then
      local gap = U.RULES[name] and U.RULES[name].waitGap or WAIT_GAP
      if s2.landedAt and t - s2.landedAt < gap then
        return string.format("%s landed %.0f s ago: %d s between two uses of the equilibrium", other == name and "one" or other,
          t - s2.landedAt, gap)
      end
      if other ~= name and (s2.ranAt or (s2.sentAt and t - s2.sentAt < LAPSE + 2)) then
        return other .. " is sent and its answer is not in"
      end
    end
  end
  return nil
end

-- May the command of this rule go now? true and why, or false and why not. `kind`: "wait" (our equilibrium idles), "step" (a clear
-- room before the sweep's step), "clear" (a clear room, the explorer off), "round" (a fight). The third value is true when we simply do
-- not hold the boon (or are not in the tower): no row for that. Changes no state.
function U.ready(name, kind)
  local rule = U.RULES[name]
  if not rule then return false, "no rule for " .. tostring(name), true end
  if not held(rule) then return false, "the boon is not held", true end
  if rule.only and kind ~= rule.only then return false, "in a " .. rule.only .. " only", true end
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return false, "not in the tower", true end
  if not U.on() then return false, "the automatic use of boons is off (mnem use on)" end
  if ataxiaBasher.paused or (ataxia_paused and ataxia_paused()) then return false, "paused" end
  local st, t = state(name), now()
  if st.offRipple == ripple() then return false, "the game refused it " .. REFUSALS .. " times: not again this ripple" end
  if st.restUntil and t < st.restUntil then return false, string.format("no answer: again in %.0f s", st.restUntil - t) end
  -- An answer whose timer never fired (a reload in its 1.5 s) must not hold the rule for good.
  if st.ranAt and t - st.ranAt > VERDICT + 3 then st.ranAt, st.sentAt, st.lastAt, st.hpAt = nil, nil, nil, nil end
  if st.ranAt then return false, "its answer is not in yet" end
  if kind == "round" then
    if st.landedAt and t - st.landedAt < (rule.roundGap or ROUND_GAP) then return false, "used a moment ago: the attack goes first" end
  elseif U._eqGap(name, t) then
    return false, U._eqGap(name, t)
  elseif st.sentAt and t - st.sentAt < LAPSE + 2 then
    -- Not again before its lapse is judged (LAPSE s): a resend every recovery tick (2 s) would restart that clock for good (review, Kimi).
    return false, string.format("sent %.1f s ago, and its run line is not in", t - st.sentAt)
  end
  local affs = (ataxia and ataxia.afflictions) or {}
  for _, a in ipairs(rule.blocks) do
    if affs[a] then return false, a .. ": the game refuses it" end
  end
  local v = (ataxia and ataxia.vitals) or {}
  local mp, mmax = tonumber(v.mp) or 0, tonumber(v.maxmp) or 0
  local broken = 0
  for _, k in ipairs(LIMBS) do if affs[k] then broken = broken + 1 end end
  local reserve, P = rule.reserve, ataxia.mnemosyne and ataxia.mnemosyne.priest
  if P and P.holds and P.holds() then reserve = math.max(reserve, P.floor()) end -- under half mana a corrupted priest kills at once (032)
  local floor = rule.mana + (rule.perLimb or 0) * broken + math.floor(mmax * reserve / 100)
  if mp < floor then return false, "mana " .. mp .. " is under " .. floor .. " (the reserve of " .. reserve .. "%)" end
  -- Nothing spends the equilibrium while an escape, a tumble, a pull or a retreat waits (009).
  if ataxia_escapeOwnsEq then
    local ok, owns, why, which = pcall(ataxia_escapeOwnsEq)
    if not ok then return false, "the escape's question failed" end
    if owns and not (rule.dyingToo and which == "dying" and noWayOut()) then return false, "the escape owns the equilibrium: " .. tostring(why) end
  end
  return rule.due(rule, kind)
end

local function sent(rule, kind)
  local st, t = state(rule.boon), now()
  if kind == "round" then
    -- A replay of the same round keeps the first stamp; a gap starts a new run.
    if not st.sentAt or not st.lastAt or t - st.lastAt > RESEND then st.sentAt = t end
    st.lastAt = t
    return
  end
  st.sentAt, st.lastAt = t, t
  -- A LAPSE AND A RESTORE STILL QUEUED (tier 1 review). The lapse clears only our stamp. With balance and equilibrium up the eq queue runs at
  -- once, so the entry is gone; with them down it may wait, and its later run line is judged as any other (U.onRan: landed or refused).
  -- It never outlives an escape or a fight: every escape of 009 opens with `cq all` (the panic tumble, the hover, a tactical move, the
  -- hit and run's way in, the Seclusion fling), and every attack round of the basher with `queue addclearfull`. No QUEUE REMOVE: it
  -- takes an index, and we do not know ours.
  tempTimer(LAPSE, function()
    if st.sentAt ~= t or st.ranAt then return end
    st.sentAt, st.lapsed = nil, st.lapsed + 1
    decide(rule, "lapse", "sent, and it never ran (" .. st.lapsed .. ")")
    if st.lapsed >= LAPSES then st.lapsed, st.restUntil = 0, now() + BACKOFF end
  end)
end

-- A use in an idle moment: ONE entry in the `eq` queue, with balance and equilibrium up, so that it runs at once. Not `free`, where it
-- would wait behind a queued step, and no `;` chain (only its first command would be queued). `add`, not `addclear`: an entry of somebody
-- else (a CONCENTRATE, a METABOLISE) stays (review, Kimi).
local function cast(rule, site, kind)
  local ok, why, quiet = U.ready(rule.boon, kind)
  if ok then
    local gv = gmcp and gmcp.Char and gmcp.Char.Vitals
    if type(gv) ~= "table" or tostring(gv.eq) ~= "1" then ok, why = false, "off equilibrium"
    elseif tostring(gv.bal) ~= "1" then ok, why = false, "off balance" end
  end
  if not ok then
    if not quiet then sayOnce(rule, "no " .. rule.command .. " " .. site .. ": " .. tostring(why)) end
    return false, why
  end
  send("queue add " .. (rule.queue or "eq") .. " " .. rule.command)
  sent(rule, kind)
  state(rule.boon).said = nil
  decide(rule, rule.command, site .. ": " .. why)
  if leviEcho then leviEcho("cure", "<cyan>" .. rule.command:upper() .. "<reset> (" .. rule.boon .. ") " .. site .. " -- " .. why .. ".") end
  return true, why
end

-- THE WAITS (009: the recovery, the funnel, the hit and run's wait; basher/001: a last stand behind our shield). Not while something moves us.
local function waitPass(site, last)
  for _, rule in pairs(U.RULES) do
    if (rule.last or false) == last and held(rule) then
      local sw, m, hold = S(), M(), nil
      local T = ataxiaTemp or {}
      if m and m.roomLava and m.roomLava() then hold = "standing in lava: the lava escape owns the queue"
      elseif T.phialHold then hold = "the phial hold: the tree and the shield are queued"
      elseif T.dissectHold then hold = "an extispicy dissect is queued"
      elseif T.magiKiteHold then hold = "the Magi kite's step waits in the queue"
      elseif sw and sw.moveLocked and sw.moveLocked() then hold = "a tumble is landing"
      elseif sw and sw._retreatInFlight and sw._retreatInFlight() then hold = "our retreat is still queued"
      elseif sw and sw.flying and not (sw.flightConfirmed or (sw._gmcpFlying and sw._gmcpFlying())) then hold = "the fly is not up yet"
      elseif ataxiaBasher_magiBloodboilPending and ataxiaBasher_magiBloodboilPending(0) then
        hold = "a bloodboil was just sent and GMCP has not shown its equilibrium yet" -- the Hot Springs heal goes first (review, Grok)
      end
      if hold then sayOnce(rule, "no " .. rule.command .. " " .. tostring(site) .. ": " .. hold)
      elseif cast(rule, tostring(site), "wait") then return true end
    end
  end
  return false
end
function U.wait(site) return waitPass(site, false) or waitPass(site, true) end -- a heal, a cure and the mount before a rune

-- A CLEAR ROOM BEFORE THE SWEEP'S STEP (008 M._engageHold): true and why while the walk waits for it. At most STEP_MOST uses for
-- each clear of a room and STEP_WAIT s for each, so a use that does nothing never holds the sweep.
local function stepState()
  ataxiaTemp = ataxiaTemp or {}
  local room = M() and M().map and M().map.current
  local w, rip = ataxiaTemp.boonUseStep, ripple()
  if not w or w.room ~= room or w.ripple ~= rip then -- room numbers are made again in each ripple
    w = { room = room, ripple = rip, n = 0, first = now() }
    ataxiaTemp.boonUseStep = w
  end
  return w
end

function U.fightHere() if ataxiaTemp then ataxiaTemp.boonUseStep = nil end end

function U.beforeStep(site)
  for name, rule in pairs(U.RULES) do
    if held(rule) then
      local w, t, st = stepState(), now(), state(rule.boon)
      if w.at then
        -- Any rule's use in flight: one stamp holds the walk for all of them (Gemini's review: two rules, one stamp).
        local busy = spent(U.RULES[w.rule] or rule) -- the use that holds the walk, whichever rule `pairs` visits first
        for other in pairs(U.RULES) do
          local s2 = ataxiaTemp and ataxiaTemp.boonUse and ataxiaTemp.boonUse[other]
          -- A round's stamp stays when the fight ends before its run line: older than STEP_WAIT it is no use in flight (review of v4.7.787).
          if s2 and (s2.ranAt or (s2.sentAt and t - (s2.lastAt or s2.sentAt) < STEP_WAIT)) then busy = true end
          if s2 and U.RULES[other].settle and U.RULES[other].settle(s2) then busy = true end
        end
        if busy and t - w.at < STEP_WAIT then return true, "its equilibrium comes back first" end
        w.at, w.first = nil, -math.huge -- the wait of this use is over: no second wait for the equilibrium (review, Gemini)
      end
      if w.n < STEP_MOST then
        local ok, why = cast(rule, site or "in a clear room before the next step", "step")
        if ok then
          w.at, w.n, w.rule = t, w.n + 1, name
          return true, why
        end
        if (why == "off equilibrium" or why == "off balance") and t - w.first < STEP_WAIT then return true, why end
      end
    end
  end
  return false
end

-- A CLEAR ROOM, THE EXPLORER OFF (genrunning/004): the same bound, a lower line, and no hold.
function U.roomClear()
  if M() and M().explore and M().explore.on then return false end
  for _, rule in pairs(U.RULES) do
    if held(rule) then
      local w = stepState()
      if w.n < STEP_MOST and cast(rule, "in a clear room", "clear") then
        w.n = w.n + 1
        return true
      end
    end
  end
  return false
end

-- A FIGHT (basher/001 ataxiaBasher_assembleAttack): the command as a round of its own, or nil. It is sent again by each rebuild of the round until the
-- game says that it ran (the REPLAY rule, .claude/AGENTS.md), at most ROUND_HOLD s.
local function roundOf(name)
  local rule = U.RULES[name]
  if not held(rule) then return nil end
  local st, t = state(name), now()
  local hold = rule.hold or ROUND_HOLD
  if st.sentAt and not st.ranAt and st.lastAt and t - st.lastAt <= RESEND and t - st.sentAt >= hold then
    st.sentAt, st.restUntil = nil, t + (rule.backoff or BACKOFF)
    decide(rule, "lapse", "replayed for " .. hold .. " s, and it never ran")
  end
  local ok, why, quiet = U.ready(name, "round")
  if ok then return rule, string.format("%.2f s eq BASE, %.2f s OURS (calculated)", rule.eq, cost(rule)), why end
  if not quiet then sayOnce(rule, "no " .. rule.command .. " in the round: " .. tostring(why)) end
end
function U.round()
  for name in pairs(U.RULES) do
    if name ~= "Broken limbs" then -- it goes before the cards and the class cure, on its own (U.limbRound)
      local rule, what, why = roundOf(name)
      if rule then return rule, what, why end
    end
  end
end
-- The broken limbs' round (basher/001, ahead of every rider): prone it goes too, in the `eqbal` queue, which needs no stand.
function U.limbRound() return roundOf("Broken limbs") end

-- Is the answer of a use still open? The fight's round holds for it (basher/001): an attack of ours that took the equilibrium
-- in that time would read as a RESTORE that landed (review, Gemini). At most VERDICT s.
function U.answerOpen()
  local all, t = ataxiaTemp and ataxiaTemp.boonUse, now()
  for name, st in pairs(type(all) == "table" and all or {}) do
    if st.ranAt and t - st.ranAt >= 0 and t - st.ranAt <= VERDICT then return name end
  end
  return nil
end

function U.roundSent(rule)
  local first = state(rule.boon).sentAt == nil
  sent(rule, "round")
  if first then state(rule.boon).said = nil end
end

-- ---------------------------------------------------------------------------------------------------
-- THE ANSWERS
-- ---------------------------------------------------------------------------------------------------
-- It landed: the cost line, the fire line, or our equilibrium down at the verdict. The only place that says "used".
local function landed(rule, how)
  local st = state(rule.boon)
  if not (st.ranAt or st.sentAt) then return false end
  local was = st.hpAt
  st.ranAt, st.sentAt, st.lastAt, st.hpAt = nil, nil, nil, nil
  st.refused, st.lapsed, st.landed, st.landedAt = 0, 0, st.landed + 1, now()
  for name, other in pairs(U.RULES) do -- the same command of another rule: it is answered too, and its gap starts
    if other ~= rule and other.command == rule.command then
      local o = state(name)
      o.ranAt, o.sentAt, o.lastAt, o.hpAt, o.landedAt, o.loadsAt = nil, nil, nil, nil, st.landedAt, st.loadsAt
    end
  end
  decide(rule, "landed", how .. (was and (", health " .. was .. "% before it") or ""))
  if rule.onLanded then rule.onLanded(rule) end
  return true
end

-- "[System]: Running queued eq command: RESTORE" (trigger clean-up/001).
function U.onRan(command)
  local rule = ruleOf(command)
  if not rule or not held(rule) then return false end
  local st, t = state(rule.boon), now()
  st.ranAt, st.hpAt, st.loadsAt = t, ataxiaBasher_safeHpp and ataxiaBasher_safeHpp("health") or nil, loads()
  tempTimer(VERDICT, function()
    if st.ranAt ~= t then return end
    if spent(rule) then return landed(rule, "our " .. (rule.uses == "bal" and "balance" or "equilibrium") .. " is down") end
    st.ranAt, st.sentAt, st.lastAt, st.hpAt = nil, nil, nil, nil
    st.refused = st.refused + 1
    decide(rule, "refused", "it ran and took no " .. (rule.uses == "bal" and "balance" or "equilibrium") .. " (" .. st.refused .. ")")
    if st.refused >= REFUSALS and rule.refusedRest then
      st.refused, st.restUntil = 0, now() + rule.refusedRest
    elseif st.refused >= REFUSALS then
      st.refused, st.offRipple = 0, ripple()
      if leviEcho then
        leviEcho("cure", "<indian_red>" .. rule.command:upper() .. "<reset>: the game refused it " .. REFUSALS .. " times (" .. rule.boon
          .. "). Not again this ripple.")
      end
    end
  end)
  return true
end

-- "Equilibrium used: 2.55s." or "Balance used: 2.0s." (trigger curing_bals/014): the cost line right behind the run line.
function U.onUsed(which, secs)
  for name, rule in pairs(U.RULES) do
    local st = ataxiaTemp and ataxiaTemp.boonUse and ataxiaTemp.boonUse[name]
    if st and st.ranAt and now() - st.ranAt <= COST_LINE and which == (rule.uses == "bal" and "Balance" or "Equilibrium") then
      return landed(rule, which:lower() .. " used: " .. tostring(secs) .. " s")
    end
  end
  return false
end

-- The fire line of a command (trigger mnemosyne/147: "Energy wreathes itself about your body to heal your limbs.", CAPTURED): it landed, for
-- the rule that sent it or whose run line came. A RESTORE that the player typed has neither: nothing to land.
function U.onLine(command)
  local rule = ownerOf(command)
  return rule ~= nil and landed(rule, "the fire line")
end

-- ---------------------------------------------------------------------------------------------------
-- WHAT THE BOON SCREEN SAYS (014): a boon that needs use, and has no automatic use
-- ---------------------------------------------------------------------------------------------------
-- The codes of U.CENSUS: "P" works by itself, "H" our code uses it, "G" it needs use and gives nothing without it, "g" it gives a part
-- by itself and needs use for the rest, "T" its text is not known or does not say enough.

-- BEGIN GENERATED by tools/boon_use.py from .claude/projects/mnemosyne/boon-use.json: do not edit
U.CENSUS_SEASON = 2
U.CENSUS = {
  ["Aarashi Tactics"] = "G", ["Aberrant"] = "P", ["Abundance"] = "P", ["Academician"] = "P", ["Accursed Blood"] = "g", ["Acidbreath"] = "H",
  ["Acrobat"] = "H", ["Adroit"] = "P", ["Aeonic Wisdom"] = "g", ["Aftershock"] = "P", ["Alacritous"] = "P", ["Alacrity of the Genesis"] = "g",
  ["Algiz Protect"] = "H", ["Aloofness"] = "P", ["An unbreakable stone"] = "T", ["Ancient Will"] = "P", ["Ankh's Blessing"] = "P",
  ["Antidexterous"] = "P", ["Antimagic Shell"] = "P", ["Apostatic"] = "H", ["Arbiter of Justice"] = "P", ["Arcane Mastery"] = "P",
  ["Arcane Soul"] = "P", ["Arcane Will"] = "P", ["Argent Scales"] = "P", ["Army of the Dead"] = "H", ["Ascetic"] = "P", ["Ashaxei's Mirror"] = "P",
  ["Aspect of Kkractle"] = "H", ["Asphyxiation Mastery"] = "P", ["Assassin's Blade"] = "H", ["Astronomical"] = "P", ["Atheist"] = "P",
  ["Aurum Scales"] = "P", ["Azmodian Frenzy"] = "P", ["Azure Scales"] = "P", ["Baron's Bro"] = "P", ["Basilisk's Guile"] = "g",
  ["Battle Frenzy"] = "P", ["Battle-Scarred"] = "P", ["Battlemaster's Fury"] = "P", ["Beeline"] = "g", ["Bellowing Fire"] = "G",
  ["Berkana Surround"] = "H", ["Berserker's Edge"] = "H", ["Blade of Celestia"] = "P", ["Bladed Reflexes"] = "H", ["Blood Feast"] = "g",
  ["Blood Omen"] = "P", ["Blood Pact"] = "g", ["Blood Prince"] = "P", ["Bloodletter's Fury"] = "H", ["Bloodquell"] = "P", ["Bloodscent"] = "P",
  ["Bloodsworn Gods"] = "P", ["Blossom of Pain"] = "P", ["Bodybuilder"] = "P", ["Boon of the Lord Dragon"] = "G", ["Borrowed Power"] = "H",
  ["Boulder"] = "G", ["Bounty of the Sea"] = "P", ["Brawler"] = "G", ["Brute Force"] = "P", ["Candour"] = "P", ["Careless Whisperer"] = "P",
  ["Cataclysm"] = "P", ["Catastrophic Mixture"] = "G", ["Catlike Reflexes"] = "P", ["Cavalry"] = "H", ["Celestial"] = "g", ["Ceylon's Resolve"] = "P",
  ["Child of Chaos"] = "P", ["Child of the Sky"] = "P", ["Chiliad"] = "g", ["Claws of Lycanthropy"] = "H", ["Cleave"] = "P", ["Coarse Flesh"] = "P",
  ["Coda"] = "g", ["Cold Mastery"] = "P", ["Conductivity"] = "P", ["Conqueror"] = "P", ["Convocation"] = "H", ["Corrupted Blood"] = "H",
  ["Corrupted Breath"] = "H", ["Corrupted Cold"] = "H", ["Corrupted Current"] = "H", ["Corrupted Flesh"] = "H", ["Corrupted Lineage"] = "P",
  ["Corrupted Mind"] = "H", ["Corruption"] = "P", ["Crazy Horses"] = "g", ["Creville's Legacy"] = "H", ["Crimson Scales"] = "P",
  ["Crucible of Flame"] = "G", ["Cruelty"] = "H", ["Crusader"] = "g", ["Crystal Blue Protection"] = "P", ["Curse of Time"] = "G",
  ["Daemon Jaws"] = "H", ["Daemonform"] = "g", ["Dala'myrr Claws"] = "P", ["Dark Heark"] = "G", ["Darkwalker"] = "P", ["Dawnbreaker"] = "P",
  ["Dead Breath"] = "H", ["Deadly Finesse"] = "P", ["Deadly Flourish"] = "H", ["Death Stare"] = "H", ["Death's Demise"] = "H", ["Deathmage"] = "P",
  ["Deathstream"] = "G", ["Deathtempest"] = "H", ["Deerstalker"] = "P", ["Deliquesce"] = "P", ["Demagogue"] = "P", ["Desert Viper"] = "P",
  ["Desperation"] = "P", ["Diagnostician"] = "P", ["Disciple of Celestia"] = "P", ["Disembowel"] = "P", ["Divine Thunder Cataclysm"] = "H",
  ["Doom Inescapable"] = "g", ["Dose of Prefarar"] = "H", ["Dose of Slike"] = "H", ["Dose of Vernalius"] = "H", ["Dose of Voyria"] = "H",
  ["Draconic Rampage"] = "H", ["Draconic Sweep"] = "H", ["Dragonfire"] = "H", ["Dragonsoul"] = "P", ["Drunken Stamina"] = "P", ["Dulkurio-ma"] = "P",
  ["Dulled Senses"] = "P", ["Dungeoneer"] = "P", ["Earthen Will"] = "P", ["Earthquake"] = "H", ["Echo of Nemuritoaure"] = "H",
  ["Echoing Hydra"] = "g", ["Elder Wisdom"] = "P", ["Electric Mastery"] = "P", ["Elementalist"] = "P", ["Elixir Addict"] = "P",
  ["Elusive Foolery"] = "H", ["Empyrean Grace"] = "P", ["Endless Hunger"] = "P", ["Energetic"] = "P", ["Entropic Unmaking"] = "G", ["Epidemic"] = "P",
  ["Escape Artist"] = "P", ["Essence of Whiirh"] = "P", ["Eternal Fire"] = "P", ["Eternal Spark"] = "P", ["Eternity"] = "g", ["Etherwalk"] = "g",
  ["Evocation of Air"] = "H", ["Evocation of Earth"] = "H", ["Evocation of Fire"] = "H", ["Evocation of Water"] = "H", ["Excellence"] = "P",
  ["Expansive Mind"] = "P", ["Fae-Lapse"] = "P", ["Falconer's Tactics"] = "H", ["Falling Star"] = "G", ["Fangs of Lycanthropy"] = "H",
  ["Feline Grace"] = "P", ["Feral Awakening"] = "G", ["Fiendslayer"] = "P", ["Fire Mastery"] = "P", ["Fired Up"] = "H", ["Firepower"] = "G",
  ["Flame Soul"] = "P", ["Flame of Sycaerunax"] = "H", ["Flameheart"] = "P", ["Flashforward"] = "H", ["Flawless Sculpture"] = "P", ["Flayer"] = "P",
  ["Fleshy Growth"] = "g", ["Flow State"] = "g", ["Fluid Form"] = "g", ["Font of Creation"] = "H", ["Font of Life"] = "H", ["Forgeweaver"] = "H",
  ["Frost Soul"] = "P", ["Frostbite"] = "H", ["Fulcrum's Legacy"] = "P", ["Full Mettle Alchemist"] = "g", ["Furious Maul"] = "G",
  ["Furious Speed"] = "P", ["Fury of Ages"] = "H", ["Fury of Lycanthropy"] = "H", ["Garash Enchained"] = "P", ["Garash's Grief"] = "G",
  ["Gaze of the Void"] = "g", ["Giantkin"] = "P", ["Gift of the Chaos Defender"] = "P", ["Gift of the Child Sorceress"] = "H", ["Glacial Tide"] = "G",
  ["Glass Cannon"] = "H", ["Goat Legs"] = "P", ["Good Jera"] = "H", ["Grace"] = "P", ["Graveborn"] = "H", ["Gravedigger"] = "H",
  ["Great Ocean"] = "P", ["Greater Air"] = "P", ["Greater Earth"] = "P", ["Greater Fire"] = "P", ["Greater Water"] = "P", ["Grim Scholar"] = "P",
  ["Gruul's Resilience"] = "P", ["Hadal Touch"] = "P", ["Half Shell"] = "G", ["Hammer and Anvil"] = "H", ["Hammer and Nail"] = "H",
  ["Hardened"] = "P", ["Haskor's Bravado"] = "P", ["Hawk Eyes"] = "P", ["Healing Metabolism"] = "H", ["Health Reserves"] = "P",
  ["Heart of the Wild"] = "g", ["Heatshield"] = "g", ["Heavy Carapace"] = "P", ["Heelbreaker"] = "G", ["Herald of Infirmity"] = "H",
  ["Heroic Strength"] = "P", ["Hexweaver"] = "P", ["Hidden Gem"] = "P", ["Hoarder"] = "P", ["Holy Consecration"] = "G", ["Homebound"] = "H",
  ["Horror's Embrace"] = "G", ["Hot Mess"] = "H", ["Hot Springs"] = "H", ["Hydra's Fury"] = "H", ["Hyperfixate"] = "P", ["Icosse's Favour"] = "G",
  ["Immovable Mountain"] = "P", ["Impetuous"] = "P", ["Implacable"] = "P", ["Indiscriminate"] = "H", ["Indomitable"] = "P", ["Inevitable End"] = "P",
  ["Inflammable"] = "H", ["Inhibitor"] = "P", ["Iniquitous"] = "H", ["Inner Spiritfire Detonation"] = "G", ["Insect Swarm"] = "H",
  ["Iron Throat"] = "P", ["It All Ogre Now"] = "P", ["Ivory Scales"] = "P", ["Jaguar's Fury"] = "H", ["Kai Unleashed"] = "H", ["Kinslayer"] = "P",
  ["Kkractle Enchained"] = "P", ["Knight's Resolve"] = "g", ["Krenindalan Storm"] = "H", ["Lady Luck's Legacy"] = "P", ["Landslide"] = "G",
  ["Last Light"] = "G", ["Laurel and Stave"] = "g", ["Legacy"] = "P", ["Legacy of Estach"] = "P", ["Legacy of Giacinto"] = "P",
  ["Legacy of the Scrula"] = "H", ["Legacy of the Vigil"] = "G", ["Legacy of the Warrior-Poet"] = "G", ["Legend of Man and Blade"] = "g",
  ["Legion"] = "G", ["Lifebloom"] = "P", ["Lifeseeker"] = "g", ["Lighter Than Air"] = "g", ["Lightning Soul"] = "P", ["Lily Pad"] = "P",
  ["Lion's Wisdom"] = "P", ["Liquidinous"] = "P", ["Lithe"] = "P", ["Loquacious"] = "P", ["Lord of Flies"] = "G", ["Lucid Mind"] = "P",
  ["Luck of Spades"] = "P", ["Lucky Dice"] = "P", ["Lycanthan Frenzy"] = "G", ["Maklak's Promise"] = "H", ["Maliceborn"] = "P",
  ["Mana Powered"] = "P", ["Mana Reserves"] = "P", ["Master of Body"] = "P", ["Master of Four"] = "H", ["Master of Harmony"] = "P",
  ["Master of Mind"] = "P", ["Master of Soul"] = "P", ["Matter Over Mind"] = "H", ["Mayhem"] = "T", ["Meathead"] = "H", ["Mental Prowess"] = "P",
  ["Mental Stimulant"] = "g", ["Midnight Snow's Icy Heart"] = "H", ["Might of Minia"] = "P", ["Might of Sycaerunax"] = "H", ["Mind Palace"] = "H",
  ["Mindbreak"] = "P", ["Miracle"] = "P", ["Mirror Calm"] = "P", ["Model Child"] = "P", ["Molten Eruption"] = "G", ["Momentum"] = "P",
  ["Morbid Comedian"] = "T", ["Morudai"] = "g", ["Motley Bop"] = "H", ["Murderous"] = "P", ["Mutated Jaws"] = "G", ["Mutilation"] = "P",
  ["Name That Tune"] = "g", ["Necrotic Aura"] = "H", ["Negotiator"] = "P", ["Nightwalker"] = "P", ["Oakskin"] = "g", ["Obligate Carnivore"] = "H",
  ["Offspring's Error"] = "P", ["Ogre's Defence"] = "P", ["Ogre's Speed"] = "P", ["Ogre's Strike"] = "P", ["Old as Humanity"] = "g",
  ["One Step Ahead"] = "P", ["Onslaught"] = "G", ["Onyx Scales"] = "P", ["Oracle"] = "P", ["Organ Piercer"] = "H", ["Ormyrr Claws"] = "g",
  ["Outlaw"] = "P", ["Oxygenated"] = "P", ["Pacifist"] = "g", ["Paean"] = "P", ["Pain Procrastinator"] = "T", ["Panoply"] = "H",
  ["Paramount of Air"] = "g", ["Paramount of Earth"] = "P", ["Paramount of Fire"] = "P", ["Paramount of Water"] = "P", ["Passionate"] = "P",
  ["Patience of Mind"] = "g", ["Pavonian"] = "H", ["Phaestean Fortitude"] = "T", ["Phalangite"] = "P", ["Philosopher's Focus"] = "G",
  ["Physical Mastery"] = "P", ["Physical Stimulant"] = "H", ["Pinpoint"] = "P", ["Plaguewalker"] = "P", ["Plasmatic"] = "P", ["Poindexter"] = "H",
  ["Power Up"] = "P", ["Pragmatic"] = "P", ["Predator"] = "P", ["Preyseeker"] = "g", ["Primordial Will"] = "P", ["Prodigy"] = "P",
  ["Prophet of Creation"] = "H", ["Providence"] = "P", ["Psiblast"] = "H", ["Psiwave"] = "H", ["Psychic Mastery"] = "P", ["Psychic Soul"] = "P",
  ["Pure Harmony"] = "P", ["Pure Mana"] = "g", ["Purifying Salt"] = "H", ["Pustules"] = "G", ["Pyrrhic Victory"] = "g", ["Rage Within"] = "P",
  ["Rage-Fuelled"] = "H", ["Ragestrike"] = "G", ["Rat Catcher"] = "P", ["Razor Clarity"] = "H", ["Razor Leaf"] = "g", ["Reaper"] = "P",
  ["Reckless Rage"] = "H", ["Renegotiate"] = "P", ["Resilience of Lessers"] = "P", ["Resourceful"] = "H", ["Restoral"] = "P", ["Restoration"] = "P",
  ["Revel in Slaughter"] = "P", ["Righteous Brand"] = "G", ["Rivers of Blood"] = "H", ["Roaring Laughter"] = "G", ["Robust Restoration"] = "H",
  ["Rockform"] = "g", ["Roll Hide"] = "H", ["Rose of Pain"] = "H", ["Roth"] = "H", ["Ruin"] = "g", ["Rust"] = "H", ["Sapwise"] = "P",
  ["Savant"] = "H", ["Scaleflesh"] = "P", ["Scar of Creation"] = "G", ["Scout's Honour"] = "g", ["Sea and Sky"] = "P", ["Searing Light"] = "H",
  ["Seclusion"] = "H", ["Second Wind"] = "P", ["Self-Preservation"] = "P", ["Senseless Flurry"] = "H", ["Serendipity"] = "P",
  ["Serpent's Grace"] = "g", ["Serpent's Maw"] = "H", ["Serpentine"] = "P", ["Served Cold"] = "g", ["Shadow Tempo"] = "H", ["Sharp Mind"] = "H",
  ["Shattered Glass"] = "P", ["Shimite's Blessing"] = "g", ["Shin Enhanced"] = "g", ["Silvestri's Grace"] = "P", ["Sin Eater"] = "P",
  ["Singed Flesh"] = "P", ["Single Minded Focus"] = "H", ["Sinuosity"] = "g", ["Siren's Song"] = "P", ["Skullbreaker"] = "G", ["Sleuth"] = "H",
  ["Sllshya Enchained"] = "P", ["Slow And Steady"] = "P", ["Smoke On The Slaughter"] = "G", ["Snowflake"] = "H", ["Social Anxiety"] = "P",
  ["Sohtanate's Suffering"] = "P", ["Songstep"] = "H", ["Soulbleed"] = "P", ["Sow"] = "H", ["Spark Extant"] = "H", ["Spark of Kkractle"] = "P",
  ["Spirit Rend"] = "H", ["Spirit and Soul"] = "G", ["Spirit of the Forest"] = "P", ["Spiritborn"] = "P", ["Spiritguard"] = "g", ["Splendour"] = "H",
  ["Sprightly"] = "H", ["Star of Winter"] = "P", ["Starving"] = "P", ["Statuesque"] = "P", ["Steel Soul"] = "P", ["Steel Uppercut"] = "G",
  ["Stone Stomach"] = "g", ["Stoneform"] = "P", ["Storm Anvil"] = "G", ["Stormcleaver"] = "H", ["Stormkeeper"] = "P", ["Stout"] = "P",
  ["Strength of Lessers"] = "P", ["Strength of the Megalith"] = "g", ["Sun Sacrifice"] = "P", ["Sure-Footed"] = "P", ["Sword of Creation"] = "P",
  ["Symbiotic Swarm"] = "g", ["Symbol of the Moon"] = "g", ["Symbol of the Sun"] = "g", ["Tainted Grail"] = "P", ["Talons of Gold"] = "G",
  ["Talons of Steel"] = "P", ["Tantrum"] = "H", ["Temporal Anomaly"] = "P", ["Terror of the Skies"] = "H", ["The Abyssal Edge of Eternity"] = "G",
  ["The Frozen North"] = "G", ["The Human Spirit"] = "P", ["The Justice That Is"] = "G", ["Thick Skull"] = "G", ["Third Skin"] = "P",
  ["Thirst for Power"] = "P", ["Thorn of the Ithmia"] = "G", ["Thrice Cursed"] = "H", ["Thunderclap"] = "H", ["Thunderspark"] = "H",
  ["Timeless Speed"] = "P", ["Timequake"] = "H", ["Tireless"] = "P", ["Torrid Soul"] = "g", ["Tough Crowd"] = "H", ["Toxicologist"] = "H",
  ["Training Arc"] = "P", ["Trainwreck"] = "H", ["Truther"] = "P", ["Truthseeker"] = "H", ["Tsol'teth Heart"] = "P", ["Ultimate Wounding"] = "g",
  ["Unholy Despair"] = "G", ["Unhurried"] = "P", ["Vapour Soul"] = "P", ["Vengeance of Starhome"] = "G", ["Venom Mastery"] = "P",
  ["Venom Soul"] = "P", ["Verdant Scales"] = "P", ["Vigorous"] = "g", ["Vinewhip"] = "G", ["Violent Impulse"] = "P", ["Viridian Balm"] = "g",
  ["Visions of Hell"] = "G", ["Vitalising Tincture"] = "G", ["Wallop"] = "P", ["Warmarch"] = "H", ["Way of The Empty Hand"] = "P",
  ["Way of The Long Staff"] = "P", ["Western Wind"] = "P", ["Whiirh Enchained"] = "P", ["White Heaven's Shattered Star"] = "H", ["Wild Magic"] = "P",
  ["Winter Woe"] = "G", ["Winter's Heart"] = "H", ["Wisdom of Aeloratha"] = "g", ["Wisdom of the Ox"] = "g", ["Worldreaver"] = "P",
  ["Wrath and Righteousness"] = "H", ["Wyrmvenom"] = "H", ["Wyvern's Ferocity"] = "g", ["Yggdrasian Reserves"] = "P",
}
U.GAP = {
  ["Aarashi Tactics"] = "EAGLE RAKE as it comes back",
  ["Accursed Blood"] = "let us bleed above 3% (our curing clots it)",
  ["Aeonic Wisdom"] = "an age above 500 (our cap is 400)",
  ["Alacrity of the Genesis"] = "keep blur up (CHRONO BLUR)",
  ["Basilisk's Guile"] = "MORPH BASILISK",
  ["Beeline"] = "TOUCH PRISM at a denizen elsewhere",
  ["Bellowing Fire"] = "MANIFEST TORCH at low health (heals 30%)",
  ["Blood Feast"] = "keep leechlogograph up (TRACE LEECH)",
  ["Blood Pact"] = "a health floor for the dear spells",
  ["Boon of the Lord Dragon"] = "CAST FIRELASH at one denizen",
  ["Boulder"] = "TUMBLE every step: we cannot walk any more",
  ["Brawler"] = "PUNCH instead of the class attack",
  ["Catastrophic Mixture"] = "destructive serum, and a kill every 30 s",
  ["Celestial"] = "keep the hunt heresy defence up",
  ["Chiliad"] = "an age above 1000 (our cap is 400)",
  ["Coda"] = "the flourish maths still use the old tempo",
  ["Crazy Horses"] = "TRAMPLE in a crowd: it stuns us",
  ["Crucible of Flame"] = "IGNITE CRUCIBLE at 2+ denizens",
  ["Crusader"] = "keep the fervour defence up",
  ["Curse of Time"] = "CHRONO AEON at a denizen (8 s)",
  ["Daemonform"] = "keep truestare up (TRUESTARE)",
  ["Dark Heark"] = "ATTEND instead of WARP, if it hits harder",
  ["Deathstream"] = "MANIFEST LIFESTREAM at a denizen",
  ["Doom Inescapable"] = "keep tentacles up (TENTACLES)",
  ["Echoing Hydra"] = "attune to Arius in a crowd",
  ["Entropic Unmaking"] = "CLEANSEAURA at a shielded denizen",
  ["Eternity"] = "stand on conjured sand",
  ["Etherwalk"] = "ETHERWALK <dir> as the escape step when hindered or pursued",
  ["Falling Star"] = "the Saga of Ethian in an emergency",
  ["Feral Awakening"] = "MAUL in a morph",
  ["Firepower"] = "IGNITE PYROFLARE while ablaze",
  ["Fleshy Growth"] = "keep bulk up (MUTATE BULK)",
  ["Flow State"] = "keep acrobatics up (ACROBATICS ON)",
  ["Fluid Form"] = "keep cohesion up (COHESION)",
  ["Full Mettle Alchemist"] = "attune to Aspar",
  ["Furious Maul"] = "MAUL in a morph",
  ["Garash's Grief"] = "TERRAN DEMOLITION at 2+ denizens",
  ["Gaze of the Void"] = "keep eyes up (MUTATE EYES)",
  ["Glacial Tide"] = "MANIFEST SATURATION at 2+ denizens",
  ["Half Shell"] = "MORPH TURTLE while we heal",
  ["Heart of the Wild"] = "reclaim the ground of the room",
  ["Heatshield"] = "keep fireshroud up (FIRESHROUD)",
  ["Heelbreaker"] = "KICK a denizen under 10% health",
  ["Holy Consecration"] = "PERFORM HALLOWED at 2+ denizens",
  ["Horror's Embrace"] = "FLAIL the tentacles at 2+ denizens",
  ["Icosse's Favour"] = "hold the first attack for 8 blows: it costs more than it saves",
  ["Inner Spiritfire Detonation"] = "SHIN ANNIHILATION in a crowd",
  ["Knight's Resolve"] = "attune to Garon",
  ["Landslide"] = "MANIFEST AVALANCHE, if it hits harder",
  ["Last Light"] = "the recital of Light at 2+ afflictions",
  ["Laurel and Stave"] = "the recitation of Seleucar once",
  ["Legacy of the Vigil"] = "the tale of Tiamenjiara at 2+ denizens",
  ["Legacy of the Warrior-Poet"] = "HAMSTRING a denizen before we leave",
  ["Legend of Man and Blade"] = "DEMON once (the stance)",
  ["Legion"] = "INTONE TOOROS at 2+ denizens",
  ["Lifeseeker"] = "ANGEL PRESENCES at the start of a ripple",
  ["Lighter Than Air"] = "keep tempest up (TEMPEST)",
  ["Lord of Flies"] = "SWARM STING after a chain",
  ["Lycanthan Frenzy"] = "HOUND MAUL as it comes back",
  ["Mental Stimulant"] = "sip mana to cure a mental affliction",
  ["Molten Eruption"] = "TERRAN ERUPTION at 2+ denizens",
  ["Morudai"] = "intone morudai above, then go fulcrum yourself",
  ["Mutated Jaws"] = "HOUND MAUL as it comes back",
  ["Name That Tune"] = "keep tune up (BLADE TUNE)",
  ["Oakskin"] = "keep barkskin up (BARKSKIN)",
  ["Old as Humanity"] = "our age cap stays at 400",
  ["Onslaught"] = "BUSHWHACK, if it hits harder",
  ["Ormyrr Claws"] = "no FLY in the escapes and the kite",
  ["Pacifist"] = "go into a room with no battlerage: nobody starts the fight",
  ["Paramount of Air"] = "no round spent on a denizen shield",
  ["Patience of Mind"] = "sip to keep health or mana above 90%",
  ["Philosopher's Focus"] = "WRACK behind a symbology ability",
  ["Preyseeker"] = "DEMON PRESENCES at the start of a ripple",
  ["Pure Mana"] = "a mana floor for STAFFCAST (each one costs 5%)",
  ["Pustules"] = "SWARM STING at 2+ denizens",
  ["Pyrrhic Victory"] = "earlier escape lines: denizens crit us",
  ["Ragestrike"] = "RAGESTRIKE at 2+ denizens",
  ["Razor Leaf"] = "TOUCH TREE at 2+ denizens when no cure needs it",
  ["Righteous Brand"] = "PERFORM PENITENCE",
  ["Roaring Laughter"] = "BADJOKE in a crowd without Tough Crowd",
  ["Rockform"] = "keep strata up (STRATA)",
  ["Ruin"] = "CHAOSRAYS: a lucky dip, it can stun us",
  ["Scar of Creation"] = "SCREAM at a denizen",
  ["Scout's Honour"] = "HYPERSIGHT in the holding room before DOWN",
  ["Serpent's Grace"] = "keep weaving up (WEAVING)",
  ["Served Cold"] = "heal less above the escape line (more health missing, more damage)",
  ["Shimite's Blessing"] = "keep tentacles up (TENTACLES)",
  ["Shin Enhanced"] = "keep shintrance up (SHIN TRANCE)",
  ["Sinuosity"] = "keep scales up (SCALES)",
  ["Skullbreaker"] = "SKULLBASH, if it hits harder",
  ["Smoke On The Slaughter"] = "conjure ELDRITCHMISTS at 2+ denizens",
  ["Spirit and Soul"] = "KAI BURST as often as kai allows",
  ["Spiritguard"] = "keep kaitrance up (KAI TRANCE)",
  ["Steel Uppercut"] = "PUNCH instead of the class attack",
  ["Stone Stomach"] = "potash only: the sips must go off, potash up",
  ["Storm Anvil"] = "MANIFEST SKYHAMMER at 2+ denizens",
  ["Strength of the Megalith"] = "keep megalithtattoo up (TOUCH MEGALITH)",
  ["Symbiotic Swarm"] = "keep wildgrowth up (WILDGROWTH)",
  ["Symbol of the Moon"] = "keep mercury up (EDUCE MERCURY)",
  ["Symbol of the Sun"] = "keep sulphur up (EDUCE SULPHUR)",
  ["Talons of Gold"] = "EAGLE RAKE as it comes back",
  ["The Abyssal Edge of Eternity"] = "SHIN VOIDSTORM in a crowd",
  ["The Frozen North"] = "MANIFEST EFFERVESCENCE at 2+ denizens",
  ["The Justice That Is"] = "CONFRONT a denizen",
  ["Thick Skull"] = "HEADSLAM a dangerous denizen (stuns it 5 s)",
  ["Thorn of the Ithmia"] = "GROVE THORNLASH, if it hits harder",
  ["Torrid Soul"] = "stay ablaze",
  ["Ultimate Wounding"] = "count grievous wounds: our health does not show the danger",
  ["Unholy Despair"] = "DEMON APATHY",
  ["Vengeance of Starhome"] = "BREATHE FIRE, if it hits harder",
  ["Vigorous"] = "sip health at 91% instead of the usual line",
  ["Vinewhip"] = "THORNREND at 2+ denizens",
  ["Viridian Balm"] = "attune to Daina while afflicted",
  ["Visions of Hell"] = "the rite of demons at 2+ denizens",
  ["Vitalising Tincture"] = "set it: mnem use tincture imbibe nutritional",
  ["Winter Woe"] = "EVOKE SNOWSTORM at 2+ denizens",
  ["Wisdom of Aeloratha"] = "keep viridian up (VIRIDIAN)",
  ["Wisdom of the Ox"] = "wear an ox tattoo",
  ["Wyvern's Ferocity"] = "MORPH WYVERN",
}
U.DEF = {
  ["Alacrity of the Genesis"] = "blur",
  ["Blood Feast"] = "leechlogograph",
  ["Daemonform"] = "truestare",
  ["Doom Inescapable"] = "tentacles",
  ["Fleshy Growth"] = "bulk",
  ["Flow State"] = "acrobatics",
  ["Fluid Form"] = "cohesion",
  ["Gaze of the Void"] = "eyes",
  ["Heatshield"] = "fireshroud",
  ["Lighter Than Air"] = "tempest",
  ["Name That Tune"] = "tune",
  ["Oakskin"] = "barkskin",
  ["Rockform"] = "strata",
  ["Serpent's Grace"] = "weaving",
  ["Shimite's Blessing"] = "tentacles",
  ["Shin Enhanced"] = "shintrance",
  ["Sinuosity"] = "scales",
  ["Spiritguard"] = "kaitrance",
  ["Strength of the Megalith"] = "megalithtattoo",
  ["Symbiotic Swarm"] = "wildgrowth",
  ["Symbol of the Moon"] = "mercury",
  ["Symbol of the Sun"] = "sulphur",
  ["Wisdom of Aeloratha"] = "viridian",
}
-- END GENERATED

-- Did the game change what this boon DOES since the census? 007 marks a boon that a season changed (`changedSeason`) and keeps its text of
-- before (`baseDescription`). A new number alone (25% to 30%) changes no command and no rotation.
local function textChanged(rec)
  if type(rec) ~= "table" or (tonumber(rec.changedSeason) or 0) <= (U.CENSUS_SEASON or 0) then return false end
  local old, new = rec.baseDescription, rec.description
  if type(old) ~= "string" or type(new) ~= "string" then return true end
  return (old:gsub("%d+", "#")) ~= (new:gsub("%d+", "#"))
end

-- A boon whose use waits only for a setting of the player's (009 S._maybeTincture imbibes at the escape line once it is set).
-- File local: a table on M would be saved with the settings.
local SETTING = { ["Vitalising Tincture"] = "tinctureCmd" }
-- A boon whose use a switch of the player's turns on (Kimi's and Gemini's review: Homebound still said "no automatic use" when it was on).
local SWITCH = { ["Homebound"] = "homeboundReturn", ["Seclusion"] = "seclusionReturn" }
U.TINCTURE_SUGGEST = "imbibe nutritional" -- kb/classes/alchemist.md, Nutritional: IMBIBE NUTRITIONAL (WIKI)

-- The line for one offered boon, or nil, and the code. A rule of U.RULES that is switched off is no use either.
function U.say(name, rec, desc)
  if type(name) ~= "string" or name == "" then return nil end
  local code = U.CENSUS[name]
  if code == nil then return "no automatic use yet: a new boon, nobody has checked what it needs", "new" end
  if textChanged(rec) then return "no automatic use checked: the game changed its text", "changed" end
  local key, m0 = SETTING[name], M()
  if key and m0 and type(m0[key]) == "string" and m0[key] ~= "" then return nil, "H" end -- set: 009 uses it
  local sw = SWITCH[name]
  if sw then
    -- On by default (the maintainer, 2026-12-15); `off` or `sketch` leaves the return to the player. It keeps its points ("g").
    local v = ataxia and ataxia.settings and ataxia.settings[sw]
    if v == false or v == "sketch" then
      return "no automatic return: mnem use " .. (name == "Homebound" and "homebound" or "seclusion") .. " is " .. (v and "sketch" or "off"), "g"
    end
  end
  local rule0 = U.RULES[name]
  if rule0 and rule0.def and ataxia and ataxia.defences and ataxia.defences[rule0.def] then return nil, code end
  local def = U.DEF[name]
  if def and ataxia and ataxia.defences and ataxia.defences[def] then return nil, code == "G" and "H" or code end -- it is up: the boon works
  -- "While attuned to Garon": attuned, it works (review, Gemini). 004 M._attuned says true, false or nil (cannot tell).
  local m = M()
  local text = desc or (type(rec) == "table" and rec.description)
  local spirit = m and m._spiritGate and m._spiritGate(text)
  if spirit and m._attuned and m._attuned(spirit) == true then return nil, code == "G" and "H" or code end
  if code == "G" or code == "g" then return "no automatic use yet: " .. tostring(U.GAP[name] or "it needs use"), code end
  if code == "T" then return "no automatic use yet: we do not know what it needs", code end
  if U.RULES[name] and not U.on() then return "its automatic use is off (mnem use on)", "G" end
  return nil, code
end

-- The advisor's last part. The line for every boon that needs it. A boon that gives nothing without use ("G") loses each point that it
-- had, except what it earns as a part of a combo, and is Costly in the bands. A new or a changed boon keeps its points: we only say that nobody
-- has checked it.
-- Each POSITIVE part goes, except a combo's; a cost stays (review, Gemini: a boon with a cost must not tie one without). The category is taken
-- back under its own name, so the bands (014 M.bandOf, which leave the category out of the inner points) count it once. Costly only when
-- no combo is left in it: a combo's last part is worth its reward.
local function comboPart(why)
  return why:find("^combo:") or why:find("^COMPLETES the ") or why:find("^toward ") or why:find("^opens ") or why:find("^%d+/%d+ toward ")
end
function U.score(r, ctx, W, add)
  if type(r) ~= "table" then return nil end
  local line, code = U.say(r.name, r.rec, r.desc)
  r.noUse = line
  -- BERKANA SURROUND works only while the berkana rune is on us (AUDIT HEALTH 2026-12-16: gowade does not sketch it when the health regen is
  -- capped at 3). 019 notes each rune it reads or sketches. Known OFF: no points. Unknown (nothing read yet): the points stay.
  if r.name == "Berkana Surround" and ataxiaTemp and ataxiaTemp.runeOn and ataxiaTemp.runeOn.berkana == false then
    if r.score ~= 0 then add(r, -r.score, "no berkana rune on us") end
    r.lowValue = r.lowValue or "no berkana rune on us"
    r.noUse = "no berkana rune on us: the boon does nothing without it"
    return r.noUse
  end
  if code ~= "G" or r.blocked or r.redundant or r.littleUse then return line end -- littleUse: 014 took the points back already (2026-12-24)
  local cat = r.rec and r.rec.category
  local catPts, rest, keep = 0, 0, 0
  for _, p in ipairs(r.parts or {}) do
    local why = type(p.why) == "string" and p.why or ""
    if comboPart(why) then keep = keep + p.pts
    elseif p.pts > 0 and cat and why == cat then catPts = catPts + p.pts
    elseif p.pts > 0 then rest = rest + p.pts end
  end
  if catPts > 0 then add(r, -catPts, cat) end
  if rest > 0 then add(r, -rest, "no automatic use yet: no points for what it cannot give us") end
  if keep <= 0 then r.lowValue = r.lowValue or "no automatic use yet" end
  return line
end

-- `mnem use [on|off]`: what we hold, and what we do with it.
function U.command(arg)
  local m = M()
  if not (m and m.echo) then return false end
  ataxia.settings = ataxia.settings or {}
  arg = tostring(arg or "")
  local sub1, rest = arg:match("^(%S+)%s*(.-)%s*$")
  if arg == "on" or arg == "off" then
    if arg == "on" then ataxia.settings.boonUse = nil else ataxia.settings.boonUse = false end
    if ataxia_saveSettings then pcall(ataxia_saveSettings) end
  elseif (sub1 == "homebound" or sub1 == "seclusion") and (rest == "on" or rest == "sketch" or rest == "off") then
    -- The return home at the panic floor (009 S._seclusionReady), on by default (the maintainer, 2026-12-15). `sketch` lays the raido or
    -- activates the hermit on the descent (008) and leaves the return to the player; `off` does neither.
    local key = (sub1 == "homebound") and "homeboundReturn" or "seclusionReturn"
    local want = nil -- on, the default. `(rest == "off" and false) or nil` is nil too: until v4.7.806 `off` said OFF and stored on
    if rest == "sketch" then want = "sketch" elseif rest == "off" then want = false end
    ataxia.settings[key] = want
    if ataxia_saveSettings then pcall(ataxia_saveSettings) end
    local what = (sub1 == "homebound") and "Homebound's raido" or "Seclusion's hermit"
    return m.echo(what .. ": " .. (rest == "on" and "<green>laid on the descent, and the return at the panic floor"
      or rest == "sketch" and "<cyan>laid on the descent; the return is yours" or "<grey>OFF (not laid)") .. "<reset>")
  elseif sub1 == "tincture" and rest ~= "" then
    -- Vitalising Tincture's command (009 S._maybeTincture imbibes at the escape line once it is set).
    m.tinctureCmd = (rest ~= "off") and rest or nil
    if ataxia_saveSettings then pcall(ataxia_saveSettings) end
    return m.echo("Vitalising Tincture's command: " .. (m.tinctureCmd and ("<cyan>" .. m.tinctureCmd) or "<grey>none (off)") .. "<reset>")
  elseif arg ~= "" then
    return m.echo("Usage: <white>mnem use [on|off]<reset>, <white>mnem use homebound|seclusion on|sketch|off<reset>, <white>mnem use tincture <command>|off")
  end
  m.echo("Automatic use of boons: " .. (U.on() and "<green>ON" or "<grey>OFF") .. "<reset>")
  local names = {}
  for name in pairs((m._heldBoons and m._heldBoons()) or {}) do names[#names + 1] = name end
  table.sort(names)
  local none, quiet = 0, 0
  for _, name in ipairs(names) do
    local line, code = U.say(name, m.boonInfo and m.boonInfo(name))
    local rule = U.RULES[name]
    if line then
      none = none + 1
      cecho("\n  <white>" .. name .. "<reset>  <goldenrod>" .. line .. "<reset>")
    elseif rule and rule.missing and _G[rule.flag] == true and not held(rule) then
      cecho("\n  <white>" .. name .. "<reset>  <goldenrod>" .. rule.missing .. "<reset>")
    elseif rule then
      cecho("\n  <white>" .. name .. "<reset>  <grey>we send <cyan>" .. rule.command:upper() .. "<grey>, landed <white>"
        .. state(name).landed .. "<grey> times this session<reset>")
    elseif code == "H" then cecho("\n  <white>" .. name .. "<reset>  <grey>our code uses it<reset>")
    else quiet = quiet + 1 end
  end
  cecho("\n  <grey>" .. #names .. " held: " .. quiet .. " work by themselves, " .. none .. " with no automatic use.<reset>\n")
  return true
end
