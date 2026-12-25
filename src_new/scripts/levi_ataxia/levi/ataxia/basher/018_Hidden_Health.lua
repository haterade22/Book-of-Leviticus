--[[mudlet
type: script
name: Hidden Health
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

-- HIDDEN HEALTH (2026-12-04, the maintainer after two deaths in ripple 45: "We are dying here because
-- the wade ongoing effect gives reckless and we need to be more conservative because we cannot see
-- our health.")
--
-- THE FACT (kb/afflictions/README.md, "Recklessness hides our health", OURS, CONFIRMED): while we
-- are reckless the prompt AND GMCP Char.Vitals read full health and mana, and the game prints no
-- "Health lost:" line. The Mnemosyne affix Bravado makes it last the whole ripple: "You are
-- perpetually reckless and unable to benefit from shields, prismatic barriers, or blood barriers."
-- (kb/raw/live/2026-11-23_mnemosyne-affix-library.txt:10). In ripple 45 of 2026-12-04 every decision
-- row read hp=100 for 307 s, the Hot Springs heal waited for "100% is above 75%", and we died twice
-- (kb/raw/logs/2026-12-04_bravado-blazing-deaths.txt).
--
-- So while health is hidden the safeties read an ESTIMATE, kept here:
--   start  the last trusted reading when it is at most TRUST_AGE s old; else, under Bravado, our
--          maximum (the brief of 2026-12-04: "the max at the ripple start"; a rebirth in the tower is
--          also a start); else the last trusted reading of any age, or UNKNOWN_PCT of the maximum.
--   minus  a "Health lost: N" line (the game's number, exact);
--          an inferno tick (mnemosyne/049, "The roaring inferno engulfs you ..."): the largest inferno
--          hit we measured this session, else INFERNO_PCT of the maximum (OURS);
--          every second of combat (we dealt damage in the last COMBAT_GAP s): the denizen damage per
--          combat second we measured while our health was visible, else DEN_RATE_PCT (OURS). The
--          game prints nothing for a denizen's hit while we are reckless, so this is the only way
--          the estimate can fall in a fight. About half of it
--          comes back by itself (regeneration, life steal, boons), and that is left out on purpose: with
--          30% off, the estimate crossed 50% only 2.1 s before death 2 of 2026-12-04, not 4.1 s (a replay
--          without the sips, which the log does not show).
--   plus   only a heal the game states or our logs measured, never more:
--          a health sip ("The elixir heals and soothes you."): SIP_PCT (OURS, the low end);
--          potash ("You feel your health and mana replenished."): POTASH_PCT (OURS);
--          both x FAMINE_HEAL while the Famine affix holds in the tower;
--          the Hot Springs heal ("Warmth floods your veins ..."): 25% (BASE, the boon's text).
--   floor  sip balance up SIP_IDLE s and no sip: the server saw health at or above its sip line
--          (sipFloor below, INFERRED), so the estimate is at least that line. The line is the game's
--          (CURING STATUS, or the last `curing siphealth N` sent); none known, no floor. Never while the
--          game did not TELL us of the recklessness: then the server reads the false full health too.
-- Hidden means: Bravado; or recklessness, confirmed or PREDICTED (gotUnknownAff, 004), at a full reading.
-- Never above the maximum, never below 1 (0 keeps its meaning, "unknown", for every reader).
--
-- One reader for the safeties: ataxia_effHp / ataxia_effHpp (basher/016) start from the estimate
-- while health is hidden, so the basher (ataxiaBasher_safeHp/safeHpp) and the swarm (its hpp())
-- read it with no change of their own. State is on ataxiaTemp: a session belief, never saved.

local INFERNO_PCT = 6.5   -- OURS: 1351 and 1360 at about 21,000 max (2026-12-03); 987 at 15,159 (the
                          -- maintainer's paste of 2026-12-04); ripple 44 of 2026-12-04 averaged 1004 at
                          -- 15,195 (72 hits, wade log). The largest seen is 1426 (9.4%): a measured
                          -- reading replaces this default.
local POTASH_PCT = 7.9    -- OURS: 997 at 12,561 max and 1212/1213 at 15,159 (prompt differences with no
                          -- other line between, 2026-12-03 death logs). The smallest ratio.
local SIP_PCT = 12        -- OURS, low on purpose: 662 sips in 12 raw records of 2026-12-21 to 24 healed 19.9% in the median, but 11 to 13% with a lacerated throat,
                          -- and in a burst under Bravado each point too many hides the danger (.claude/projects/basher/05-safety-systems.md).
local HOTSPRINGS_PCT = 25 -- BASE: "Casting bloodboil heals you for 25% of your maximum health"
local DEN_RATE_PCT = 4.5  -- OURS, per combat second: ripple 44 of 2026-12-04, (169,944 in - 72,305
                          -- inferno) / 142.03 s of combat = 687/s at 15,195 max (wade log, "rip" row).
local UNKNOWN_PCT = 50    -- no reading at all, not Bravado: the worst reasonable start
local TRUST_AGE = 60      -- s a trusted reading stays a start
local COMBAT_GAP = 10     -- s: bashStats' own gap that ends a fight (basher/003)
local STEP_MAX = 5        -- s of combat one step may add (a missed prompt must not jump the estimate)
local RATE_MIN_SEC = 20   -- s of measured combat before the measured rate replaces the default
local RATE_KEEP = 180     -- s of combat the measured rate remembers
local INFERNO_LINK = 0.5  -- s between the inferno line and its "Health lost: N (fire)." line
local INFERNO_KEEP = 5    -- measured inferno hits kept; the largest is used
local SIP_IDLE = 3        -- s our sip balance has been up with no sip: the server saw health at or
                          -- above its CURING SIPHEALTH (see sipFloor)
local PREDICT_KEEP = 10   -- s a PREDICTED recklessness (gotUnknownAff, 004) hides health at a full reading.
                          -- SSC cures it at its next herb or focus balance, and ataxia_prioRecklessness puts
                          -- it first: our herb balance came back about every 2 s in the nightmare death
                          -- (kb/raw/logs/2026-11-20_mnemosyne-nightmare-death.txt: "You may eat another plant
                          -- or mineral." at 13:08:41.856 and 13:08:43.900; FITNESS cured it at 13:08:43.721).
                          -- Full 10 s later, the prediction was wrong (we are at full health) or the cure is
                          -- blocked; each new hidden affliction at full vitals stamps it again.
local HEAL_BAR_PROOF_MIN = 80 -- a sip line under this is too low to go back in on (ataxia_hiddenHealBar)
local FAMINE_HEAL = 0.8   -- BASE: Famine, "your healing received from elixirs, moss, and potash is reduced
                          -- by 20%" (kb/raw/live/2026-11-23_mnemosyne-affix-library.txt:20)
local ASK_GAG = 10        -- s after an ask in which its answer can still come (a slow link: 3 s each way and more)
local ASK_KEEP = 60        -- s that an ask with no answer keeps its place in the order of the answers
local ASK_AGAIN = 60       -- s before an ask with no answer goes out again
local ASK_MAX = 2          -- asks with no answer in a session, for all callers together
local ASK_QUIET = 3        -- s with no damage either way before we ask
local CLOT_CHECK = 10      -- s between two asks that confirm a number that went back
local CLOT_WAIT = 3        -- s that corruption waits for the player's clot number
local GAG_LINES = 40      -- the block is 32 rows after its title (kb/raw/live/2026-12-04_curing-status.txt)

local function now() return (getEpoch and getEpoch()) or os.time() end

local function temp()
  ataxiaTemp = ataxiaTemp or {}
  return ataxiaTemp
end

local function gv()
  return (gmcp and gmcp.Char and gmcp.Char.Vitals) or {}
end

local function maxHp()
  local m = tonumber(gv().maxhp) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.maxhp)
  if m and m > 0 then return m end
  return nil
end

local function rawHp()
  local h = tonumber(gv().hp)
  if h == nil then h = tonumber(ataxia and ataxia.vitals and ataxia.vitals.hp) end
  return h
end

local function inCombat(t)
  local last = tonumber(bashStats and bashStats.lastDamageAt)
  return last ~= nil and (t - last) >= 0 and (t - last) <= COMBAT_GAP
end

-- A PREDICTED RECKLESSNESS IS HIDDEN HEALTH TOO (2026-12-04 review). A hidden affliction at full
-- vitals makes gotUnknownAff (004) send `curing predict recklessness`, and SSC then knows it, but no
-- flag arrives: in the nightmare death the bracket showed no `rec` while the prompt read 15696/100
-- and real health was about 2743 (kb/raw/logs/2026-11-20_mnemosyne-nightmare-death.txt, rows 6 and 21;
-- row 65 is the cure, row 69 the real 2743). So gotUnknownAff stamps ataxiaTemp.recklessPredictedAt, and the stamp counts as
-- recklessness while the reading is full. It ends at the first reading below the maximum (the real
-- vitals are back), at a death (ataxia_hiddenHpReset) and PREDICT_KEEP s after the last stamp.
local function predictLive(T, t)
  local at = tonumber(T.recklessPredictedAt)
  if not at then return false end
  if (t - at) < 0 or (t - at) > PREDICT_KEEP then
    T.recklessPredictedAt = nil
    return false
  end
  return true
end

-- Why our health is hidden now, or nil. Bravado: the whole ripple (the affix flag, mnemosyne/004,
-- cleared at the ripple's end). Recklessness, confirmed or predicted: only while the reading is at the
-- maximum, because a reckless prompt reads full; a reading below the maximum is real, and the
-- affliction flag is stale. Both kinds say "recklessness", so an episode that a prediction started
-- goes on when the flag arrives.
-- EXACTLY the maximum (v4.7.854). Our health can stand above it, and such a reading is real: at 2026-12-22 09:59:59.972 (OURS) 47,543 of 28,170 read
-- 28,170 while we were reckless and 44,684 after it, and in 12 raw records no reading above the maximum came with recklessness on us. Taken for hidden,
-- 56,779 of 33,448 was an estimate of 3245 (9%) at 2026-12-22 16:20:56.159, and LEVI left the room in a panic.
function ataxia_healthHidden()
  if ataxiaBasher_bravado and ataxiaBasher_bravado() then return "Bravado" end
  local a = ataxia and ataxia.afflictions
  local T = temp()
  local predicted = predictLive(T, now())
  if (a and a.recklessness) or predicted then
    local hp, max = rawHp(), maxHp()
    if hp and max and hp > 0 then
      if hp == max then return "recklessness" end
      T.recklessPredictedAt = nil -- any other reading is real: the prediction is over
    end
  end
  return nil
end

-- TOLD OR NOT (v4.7.853). OURS, nine wades 2026-12-21 to 24, 179 stretches of hidden health: with a recklessness that the game told (GMCP), and under
-- Bravado, the server's curing sips at every balance, even at a true 100%. One that is only predicted, or that nobody named, it cannot see: it reads the
-- false full health and sipped 0 times on 72 idle balances. The death of 2026-12-24 14:58:43 had an idle sip for its last 2.3 s. So then we sip
-- (mnemosyne/030 M._hiddenSip), and an idle balance proves nothing (floorLine).
function ataxia_recklessTold()
  if ataxiaBasher_bravado and ataxiaBasher_bravado() then return true end
  local a = ataxia and ataxia.afflictions
  return a ~= nil and a.recklessness ~= nil and a.recklessness ~= false and a.recklessness ~= 0
end

-- A JUMP TO EXACTLY FULL HEALTH AND MANA IS A RECKLESSNESS THAT NOBODY NAMED (v4.7.853). OURS, the same nine wades: one of the two rose by 20 points or
-- more from one reading to the next, both full, with no sip and no potash between: 44 times, 36 of them recklessness, and the other 8 at a death or a
-- revival, where ataxia_hiddenHpReset takes the old reading away (a held save too: 009 S.deathHold, S.onRighteousFire). Three of the 36 had no prediction, one for 9.3 s in a fight. The text of the
-- packet comes after its vitals, so we look again JUMP_LOOK s later. Only in the tower.
local JUMP, JUMP_AGE, JUMP_LOOK = 20, 5, 0.05
-- A full heal of the class goes out with this round (Blademaster SHIN PHOENIX): no jump counts for FULL_HEAL s. Not while the shin is still there (80, what a
-- phoenix needs and spends): then the game refused it, and full health is no heal of ours (v4.7.855: it is tried again each 0.5 s, and each try stamps).
local FULL_HEAL = 5
function ataxia_fullHealSent() temp().fullHealAt = now() end
local function jumped(T, t, hp, max)
  local v, prev, mprev = gv(), T.hpTrusted, T.mpTrusted
  local mp, mmax = tonumber(v.mp), tonumber(v.maxmp)
  if not (prev and mprev and max and mp and mmax) or hp < max or mp < mmax or mmax <= 0 or T.jumpT then return end
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) or t - mprev.at > JUMP_AGE then return end -- never newer than the health
  local from = math.min(prev.hp * 100 / (prev.max or max), mprev.mp * 100 / mprev.max)
  if from > 100 - JUMP then return end
  T.jumpT = tempTimer(JUMP_LOOK, function()
    T.jumpT = nil
    local healed = math.max(tonumber(T.sipUsedAt) or 0, tonumber(T.potashUsedAt) or 0)
    local refused = ataxiaBasher_shinNow and ataxiaBasher_shinNow() >= 80
    if not refused and now() - (tonumber(T.fullHealAt) or -math.huge) < FULL_HEAL then return end
    if healed >= prev.at or rawHp() ~= maxHp() or ataxia_healthHidden() or ataxia_recklessTold() then return end
    if ataxia_predictReckless then ataxia_predictReckless(string.format("health and mana jumped from %d%% to full with no heal", from)) end
  end)
end

-- The denizen damage per combat second, and its source.
function ataxia_hiddenHpRate(max)
  local r = temp().hiddenRate
  if r and (tonumber(r.sec) or 0) >= RATE_MIN_SEC and (tonumber(r.dmg) or 0) > 0 then
    return r.dmg / r.sec, "measured"
  end
  return (max or 0) * DEN_RATE_PCT / 100, "default " .. DEN_RATE_PCT .. "%/s"
end

-- The size of one inferno tick.
function ataxia_hiddenInfernoHit(max)
  local list = temp().infernoHits
  local best
  if type(list) == "table" then
    for _, v in ipairs(list) do if not best or v > best then best = v end end
  end
  if best then return best end
  return (max or 0) * INFERNO_PCT / 100
end

local function band(pct) return math.floor((pct - 1) / 25) end -- 100..76 -> 3, 75..51 -> 2, ...

local function say(msg)
  if ataxiaEcho then ataxiaEcho(msg) end
end

local function pctOf(st)
  if not st.max or st.max <= 0 then return nil end
  local p = math.floor(st.hp / st.max * 100)
  if p < 1 then p = 1 end
  if p > 100 then p = 100 end
  return p
end

local function clamp(st)
  if st.hp > st.max then st.hp = st.max end
  if st.hp < 1 then st.hp = 1 end
end

-- At most one echo per change: the start, each crossing of a 25% band, the end.
local function sayBand(st)
  local p = pctOf(st)
  if not p then return end
  local b = band(p)
  if st.band == nil then st.band = b; return end
  if b == st.band then return end
  local down = b < st.band
  st.band = b
  say("<orange_red>HEALTH HIDDEN<NavajoWhite> (" .. st.why .. "): estimate " .. (down and "down" or "up")
    .. " to " .. math.floor(st.hp) .. "/" .. math.floor(st.max) .. " (" .. p .. "%).")
end

local function sipLineText(T)
  local s = T.sipLine
  if s then return "sip line " .. tostring(s.pct) .. "% (" .. tostring(s.src) .. ")" end
  return "sip line unknown"
end

local function startEpisode(why, t, max)
  local T = temp()
  local tr = T.hpTrusted
  -- A full reading just before a recklessness episode is the reckless prompt itself: the vitals
  -- handler stored it before the flag or the prediction came (the nightmare death: 15696 read, about
  -- 2743 real). The last reading that was not exactly full is then the start, when it is recent enough.
  if why == "recklessness" and tr and tonumber(tr.hp) and tonumber(tr.max) and tr.hp >= tr.max then
    local b = T.hpNotFull
    if b and tonumber(b.hp) and (t - b.at) <= TRUST_AGE then tr = b end
  end
  local hp, src
  if tr and (t - tr.at) <= TRUST_AGE and tonumber(tr.hp) then
    hp, src = tr.hp, string.format("the last reading, %.0f s old", t - tr.at)
  elseif why == "Bravado" then
    hp, src = max, "Bravado: the maximum at its start"
  elseif tr and tonumber(tr.hp) then
    hp, src = tr.hp, string.format("the last reading, %.0f s old", t - tr.at)
  else
    hp, src = max * UNKNOWN_PCT / 100, "no reading: " .. UNKNOWN_PCT .. "% assumed"
  end
  local st = { why = why, since = t, at = t, hp = hp, max = max, src = src, room = nil }
  clamp(st)
  T.hiddenHp = st
  st.band = band(pctOf(st) or 100)
  -- The sip floor needs the sip line, and no value we assume is the player's (see floorLine). Not
  -- known this session: ask the game ONCE, here, and gag its answer (ataxia_curingStatusRow).
  local ask = ""
  if not T.sipLine and ataxia_askCuringStatus() then ask = ", asking CURING STATUS once" end
  say("<orange_red>HEALTH HIDDEN<NavajoWhite> (" .. why .. "): the prompt and GMCP read full. Using an estimate: "
    .. math.floor(st.hp) .. "/" .. math.floor(max) .. " (" .. (pctOf(st) or "?") .. "%; " .. src .. "; "
    .. sipLineText(T) .. ask .. ").")
  return st
end

local function endEpisode(T, reading, max)
  local st = T.hiddenHp
  T.hiddenHp = nil
  if not st then return end
  local seen = reading and max and (" " .. math.floor(reading) .. "/" .. math.floor(max)) or ""
  say("<green>HEALTH VISIBLE<NavajoWhite> again:" .. seen .. " (the estimate was " .. math.floor(st.hp) .. ").")
end

-- Bring the estimate to now: combat seconds since the last step. nil when health is not hidden.
local function step(st, t)
  local dt = t - (st.at or t)
  st.at = t
  if dt <= 0 then return end
  if dt > STEP_MAX then dt = STEP_MAX end
  if inCombat(t) then
    local rate = ataxia_hiddenHpRate(st.max)
    st.hp = st.hp - rate * dt
    st.combat = (st.combat or 0) + dt
    clamp(st)
    sayBand(st)
  end
end

-- THE SIP FLOOR. The estimate only falls in a fight, and only the heals we see raise it, so with
-- real health high (SSC does not sip) it would sink to 1 and stay there: the replay of ripple 45
-- (test_hidden_health_2026_12_04.lua) crossed 50% 17 s after GO in a fight we lived through for five
-- minutes. But the server still sees our real health: server-side curing sips health the moment we
-- have sip balance and health is below CURING SIPHEALTH. So sip balance up for SIP_IDLE s with no
-- sip at all (a health or a mana sip both end it, balances/002) means real health was at or above
-- that line (INFERRED from how SSC works, not a measured heal). Anorexia stops every sip, so it
-- proves nothing then.
--
-- THE LINE IS THE GAME'S, NOT OURS (2026-12-04 review). Until then this read 80, or 45 while retarded,
-- but the `rage` alias sends `curing siphealth 30` (outside the tower), install sends 80, the retardation code 45 and 80,
-- and a player can type any value. Two sources now, the newer wins (both on ataxiaTemp, this session):
--   * the game's CURING STATUS rows "Sip health at: 80%" and "Sipping: Yes" (trigger curing/003,
--     ataxia_curingStatusRow; kb/raw/live/2026-12-04_curing-status.txt);
--   * every `curing siphealth N` and `curing sipping on|off` sent, by any sender or typed
--     (sysDataSendRequest, ataxia_hiddenHpSent).
-- No line known: no floor. An episode's start asks CURING STATUS once per session (startEpisode).
-- Returns the line, or nil and why not.
local function floorLine(t)
  local T = temp()
  if not T.sipLine then
    return nil, "the sip line is not known this session"
      .. (T.curingStatusAskedAt and " (CURING STATUS asked, no answer read)" or "")
  end
  if T.sipping and T.sipping.on == false then
    return nil, "sipping is off (" .. tostring(T.sipping.src) .. ")"
  end
  local v = ataxia and ataxia.vitals
  if not ataxia_recklessTold() then return nil, "the game did not tell of the recklessness: the server reads full health too, and sips nothing" end
  if not (v and v.sipbal == true) then return nil, "sip balance is not up" end
  local at = tonumber(T.sipBalAt)
  if not at or (t - at) < SIP_IDLE then return nil, "sip balance up less than " .. SIP_IDLE .. " s" end
  for _, k in ipairs({ "anorexia", "stun", "stunned", "aeon", "retardation", "sleeping", "unconsciousness" }) do
    local a = ataxia.afflictions and ataxia.afflictions[k]
    if a and a ~= 0 then return nil, k .. " stops every sip" end
  end
  -- Curing off ("Curing disabled.", trigger 317): the server sips nothing, so an idle balance proves nothing.
  if ataxia.settings and ataxia.settings.paused then return nil, "curing is paused" end
  return tonumber(T.sipLine.pct)
end

local function sipFloor(st, t)
  local line = floorLine(t)
  if not line then return end
  local p = pctOf(st)
  if p and p < line then
    st.hp = st.max * line / 100
    st.last = "sip floor"
    clamp(st)
    sayBand(st)
  end
end

-- The heartbeat: the vitals handler (update_stuff/004) calls it on every Char.Vitals, and every
-- reader calls it first. Keeps the trusted reading, opens and closes an episode, and adds the
-- measured combat seconds while health is visible.
function ataxia_hiddenHpTick()
  local T = temp()
  local t = now()
  local max = maxHp()
  local why = ataxia_healthHidden()
  -- The sip line is still not known (the episode began in a fight): ask in its first quiet moment.
  if why and T.hiddenHp and not T.sipLine then ataxia_askCuringStatus(ASK_AGAIN) end
  if not why then
    local hp = rawHp()
    if T.hiddenHp then endEpisode(T, hp, max) end
    -- A full reading while a predicted recklessness stands is never stored: ataxia_healthHidden says
    -- "recklessness" for it, so this branch does not run then.
    if hp and hp > 0 then
      jumped(T, t, hp, max)
      T.hpTrusted = { at = t, hp = hp, max = max }
      if max and hp ~= max then T.hpNotFull = T.hpTrusted end -- the start after a jump to full (startEpisode)
      local mp, mmax = tonumber(gv().mp), tonumber(gv().maxmp)
      if mp and mmax and mmax > 0 then
        T.mpTrusted = { at = t, mp = mp, max = mmax }
        if mp < mmax then T.mpBelowMax = T.mpTrusted end
      end
    end
    -- The measured denizen rate: combat seconds while our health is visible.
    local last = T.hiddenRateAt
    T.hiddenRateAt = t
    if last and inCombat(t) then
      local dt = t - last
      if dt > 0 then
        if dt > STEP_MAX then dt = STEP_MAX end
        local r = T.hiddenRate or { dmg = 0, sec = 0 }
        r.sec = r.sec + dt
        if r.sec > RATE_KEEP then
          r.dmg = r.dmg * RATE_KEEP / r.sec
          r.sec = RATE_KEEP
        end
        T.hiddenRate = r
      end
    end
    return nil
  end
  T.hiddenRateAt = nil
  if not max then return nil end
  local st = T.hiddenHp
  if not st then
    st = startEpisode(why, t, max)
  elseif st.why ~= why then
    -- THE REASON CHANGED, THE BLINDNESS DID NOT (2026-12-04 review). At each Bravado ripple start the
    -- reason goes from recklessness to Bravado. Ending and starting again echoed a false "HEALTH VISIBLE
    -- again" and threw the estimate away; with no trusted reading (a reconnect) the new start was the
    -- maximum, a heal no line had shown. The estimate stays; only the reason changes.
    local was = st.why
    st.why = why
    say("<orange_red>HEALTH HIDDEN<NavajoWhite> (" .. why .. ", was " .. tostring(was) .. "): the estimate stays at "
      .. math.floor(st.hp) .. "/" .. math.floor(st.max) .. " (" .. (pctOf(st) or "?") .. "%).")
  end
  st.max = max
  step(st, t)
  sipFloor(st, t)
  return st
end

-- The share of our health that the sip floor proves NOW (the game's sip line, floorLine), or nil and
-- why not: health not hidden, or the floor does not hold.
function ataxia_hiddenHpProvenPct()
  if not ataxia_healthHidden() then return nil, "health is not hidden" end
  return floorLine(now())
end

-- A HEAL BAR THAT HIDDEN HEALTH CANNOT PROVE (2026-12-04). Every wait for health while it is hidden
-- reads its bar through here: the swarm's return and recovery bars (mnemosyne/009 healBar) and the
-- sweep's 90% holds (mnemosyne/008 M._hpHoldWaits, mnemosyne/017 M._spawnHold). With no heal line the
-- estimate rests at the sip floor, so a bar above the floor's line could never be met: the swarm's
-- recovery waited out its 60 s cap, and the sweep's holds waited without end. While the floor holds, a
-- bar above its line is that line. A line under HEAL_BAR_PROOF_MIN (45 while retarded, 30 under rage) is
-- too low to go back in on: the bar stays, and the caller bounds its own wait.
-- In: a bar in %. Out: the bar to use, and why.
function ataxia_hiddenHealBar(bar)
  bar = tonumber(bar)
  if not bar then return bar, "no bar" end
  local line, why = ataxia_hiddenHpProvenPct()
  if not line then return bar, why end
  if line < HEAL_BAR_PROOF_MIN then
    return bar, "the sip line " .. line .. "% is under " .. HEAL_BAR_PROOF_MIN .. "%, too low to go back in on"
  end
  if line >= bar then return bar, "the sip line " .. line .. "% is at or above the bar" end
  return line, "the sip floor proves " .. line .. "%"
end

-- The estimate (health, percent), or nil when our health is not hidden.
function ataxia_hiddenHp()
  local st = ataxia_hiddenHpTick()
  if not st then return nil end
  return math.floor(st.hp), pctOf(st)
end

function ataxia_hiddenHpp()
  local _, p = ataxia_hiddenHp()
  return p
end

-- { hidden = "Bravado", hpEst = 41 } for the decision rows (misc_scripts/034), or nil.
function ataxia_hiddenHpFacts()
  local st = temp().hiddenHp
  if not st then return nil end
  return { hidden = st.why, hpEst = pctOf(st) }
end

local function lower(amount, what)
  local st = ataxia_hiddenHpTick()
  if not st then return nil end
  st.hp = st.hp - amount
  st.last = what
  clamp(st)
  sayBand(st)
  return st
end

local function raise(pct, what)
  local st = ataxia_hiddenHpTick()
  if not st then return nil end
  st.hp = st.hp + st.max * pct / 100
  st.last = what
  clamp(st)
  sayBand(st)
  return st
end

-- The inferno line (mnemosyne/049). Hidden: lower by one tick, and remember it, so that a
-- "Health lost: N (fire)." line right after it replaces the guess instead of adding to it.
function ataxia_hiddenHpInferno()
  local T = temp()
  local t = now()
  T.infernoLineAt = t -- the room-rate code (basher/001) reads this one; it stays as it is
  -- Only the FIRST fire row after this line is the inferno's number (ataxia_hiddenHpTyped): a fire
  -- denizen's hit in the same half second is not, and set the inferno's size until 2026-12-04.
  T.infernoLinkAt = t
  local st = ataxia_hiddenHpTick()
  if not st then T.infernoGuess = nil; return end
  local hit = ataxia_hiddenInfernoHit(st.max)
  T.infernoGuess = { at = t, amount = hit }
  lower(hit, "inferno")
  -- The rate watchdog sees the tick too: the game prints no number for it now (basher/001).
  if ataxiaBasher_recordIncoming then ataxiaBasher_recordIncoming(hit) end
end

-- "Health lost: N (type)." (trigger 351). Visible: a reading for the inferno size or for the
-- denizen rate. Hidden: the game's number, taken off the estimate.
function ataxia_hiddenHpTyped(amount, dtype)
  amount = tonumber(amount) or 0
  if amount <= 0 then return end
  -- FAMINE: damage makes us hungrier; ask with STAT (it shows the hunger row) now and then
  -- (misc_scripts/022). This runs once per "Health lost" line, visible health or hidden. With
  -- hornAuto off the check is refused: say so once per ripple, not on each line.
  if ataxia_famineHungerCheck then
    local okC, sent, why = pcall(ataxia_famineHungerCheck, "damage taken")
    if okC and sent == false and why == "hornAuto is off" then
      ataxiaTemp = ataxiaTemp or {}
      local M = ataxia and ataxia.mnemosyne
      local rip = tostring(M and M.run and M.run.ripple or 0)
      if ataxiaTemp.famineOffEchoRipple ~= rip then
        ataxiaTemp.famineOffEchoRipple = rip
        ataxiaEcho("Famine: hunger checks are off (hornAuto off)")
      end
    end
  end
  local T = temp()
  local t = now()
  local link = tonumber(T.infernoLinkAt)
  local isInferno = dtype == "fire" and link ~= nil and (t - link) >= 0 and (t - link) <= INFERNO_LINK
  if isInferno then T.infernoLinkAt = nil end -- one inferno line, one number
  local st = ataxia_hiddenHpTick()
  if st then
    local g = T.infernoGuess
    if isInferno and g and (t - g.at) <= INFERNO_LINK then
      T.infernoGuess = nil
      st.hp = st.hp + g.amount -- the guess goes back; the game's number replaces it
    end
    lower(amount, dtype)
  end
  if isInferno then
    T.infernoHits = T.infernoHits or {}
    table.insert(T.infernoHits, amount)
    while #T.infernoHits > INFERNO_KEEP do table.remove(T.infernoHits, 1) end
    return
  end
  -- The rate is damage per COMBAT second, and the tick adds seconds only in combat: a hit out of
  -- combat (a trap, a fall, a hit before our first blow) must not count against no seconds.
  if not st and dtype ~= "raw" and inCombat(t) then
    local r = T.hiddenRate or { dmg = 0, sec = 0 }
    r.dmg = r.dmg + amount
    T.hiddenRate = r
  end
end

-- FAMINE (mnemosyne/004 onFamineSeen, the flag mnemFamine): "your healing received from elixirs,
-- moss, and potash is reduced by 20%". The sip and the potash/moss line (balances/004 counts the
-- shared "replenished" line) heal FAMINE_HEAL of their measure while it holds IN the tower (an affix
-- flag outlives a pause, basher/001 affixInTower). The Hot Springs heal is a boon, not one of the three.
local function famine()
  return mnemFamine == true and ataxiaBasher ~= nil and ataxiaBasher.inMnemosyne == true
end

-- The heals (triggers balances/002, balances/004, magi_offense_tracking/033).
function ataxia_hiddenHpSip()
  if famine() then return raise(SIP_PCT * FAMINE_HEAL, "sip (Famine)") end
  return raise(SIP_PCT, "sip")
end
function ataxia_hiddenHpPotash()
  if famine() then return raise(POTASH_PCT * FAMINE_HEAL, "potash (Famine)") end
  return raise(POTASH_PCT, "potash")
end
function ataxia_hiddenHpHotSprings() return raise(HOTSPRINGS_PCT, "hot springs") end

-- A death ends the episode: a rebirth in the tower starts a new one (genrunning/001 onDeath).
-- The sip line and the one CURING STATUS ask of the session stay: a death changes neither.
function ataxia_hiddenHpReset(why)
  local T = temp()
  T.hiddenHp, T.infernoGuess = nil, nil
  T.hpTrusted, T.hpNotFull, T.mpTrusted, T.mpBelowMax = nil, nil, nil, nil -- the reading before the death is not our health after it
  T.recklessPredictedAt = nil         -- nor is a prediction made before it
  if T.jumpT then pcall(killTimer, T.jumpT); T.jumpT = nil end
end

-- ---------------------------------------------------------------------------------------------
-- THE SIP LINE AND THE CLOT LINE: the game's CURING STATUS, and every `curing siphealth` / `curing clotat` sent
-- (the sip line: see floorLine).
-- ---------------------------------------------------------------------------------------------

-- WHEN WE MAY ASK (review 2026-12-15): never while a tumble is in flight, and never in a fight, unless corruption needs the
-- number now (`urgent`). A fight: a denizen is here, or damage went either way in the last ASK_QUIET s. Returns the reason, or nil.
local TUMBLE = "a tumble is in flight"
local function askBusy(t, urgent)
  local M = ataxia and ataxia.mnemosyne
  local S = M and M.swarm
  if S and S.moveLocked and S.moveLocked() then return TUMBLE end
  if urgent then return nil end
  if M and M._roomHasDenizens and M._roomHasDenizens() then return "a denizen is here" end
  local b = bashStats or {}
  for _, at in ipairs({ tonumber(b.lastDamageAt) or -1, tonumber(b.lastIncomingAt) or -1 }) do
    if at >= 0 and t - at >= 0 and t - at < ASK_QUIET then return "a fight" end
  end
end

-- The asks under way, oldest first: { at, ours, seq }. The game answers in order, so the title of a block takes the first one, and
-- only the answer to an ask of OURS is gagged: a CURING STATUS that the player typed is theirs to read. One older than
-- ASK_GAG s is not waited for any more and its answer is not hidden, but it keeps its place for ASK_KEEP s: were it dropped, its late
-- answer would pass for the answer to the next ask, and an old number for a proof. A lost link drops them all (ataxia_clotLinkDown).
-- Our own send raises sysDataSendRequest too. The mark is on ataxiaTemp: after a package reload a timer of the OLD script still sends, and
-- the handler of the new one must know that send as ours (found by test_clot_line_game.lua: our 9999 was taken for the player's).
local function sendOurs(cmd)
  local T = temp()
  T.statusSendingOurs = true
  pcall(send, cmd, false)
  T.statusSendingOurs = nil
end
local function openAsks(T, t) -- the ones that we still wait for
  local kept, open = {}, {}
  for _, a in ipairs(T.statusAsks or {}) do
    if t - a.at >= 0 and t - a.at <= ASK_KEEP then kept[#kept + 1] = a end
    if t - a.at >= 0 and t - a.at <= ASK_GAG then open[#open + 1] = a end
  end
  T.statusAsks = kept
  return open
end

-- Ask the game for CURING STATUS and gag the answer. True when a command went out, else false and why. Once a session; `again`
-- (seconds) asks once more when the last ask is at least that old. At most ASK_MAX asks in a session with no answer, for all
-- callers together. `urgent`: corruption needs the number, also in a fight.
-- seq: a counter of what we and the player sent, so that a row of the block is known to be older than a number sent after its ask.
local function nextSeq()
  local T = temp()
  T.statusSeq = (T.statusSeq or 0) + 1
  return T.statusSeq
end
function ataxia_askCuringStatus(again, urgent)
  local T, t = temp(), now()
  if not send then return false, "no send" end
  for _, a in ipairs(openAsks(T, t)) do if a.ours then return false, "an ask is under way" end end
  if (T.statusUnanswered or 0) >= ASK_MAX then return false, ASK_MAX .. " asks had no answer" end
  local at = tonumber(T.curingStatusAskedAt)
  if at and not urgent and not (again and t - at >= again) then return false, "asked already" end
  local busy = askBusy(t, urgent)
  if busy then return false, busy end
  T.curingStatusAskedAt, T.statusUnanswered = t, (T.statusUnanswered or 0) + 1
  T.statusAsks[#T.statusAsks + 1] = { at = t, ours = true, seq = nextSeq() }
  sendOurs("curing status")
  return true
end

-- A quiet moment (a boon is claimed, mnemosyne/004): read what we do not know yet, so that no fight has to.
function ataxia_curingStatusWanted()
  local T = temp()
  local held = T.clotHeld
  local P = ataxia.mnemosyne and ataxia.mnemosyne.priest
  if T.sipLine and (T.clotLine or held) and not (held and held.done) and not (P and P.known and not P.known()) then return false, "the lines are known" end
  return ataxia_askCuringStatus(ASK_AGAIN)
end

-- THE CLOT LINE: the bleeding from which server-side curing clots, read as the sip line is read (2026-12-15).
-- The game's row is "Clot at:                   100 bleeding" (kb/raw/live/2026-12-04_curing-status.txt). Our code
-- took 30, what install sends, for the player's number: the explorer waited for a clot that SSC never makes
-- (mnemosyne/008 M._bleedHold), and the end of one corruption wrote 30 over the player's 100 for good.
-- Session truth on ataxiaTemp: clotLine = { n, src, typed, seq }; the newer of the game's row and a `curing clotat N` sent wins.
local CLOT_OFF = 9999  -- what corruption sends (clotting costs health then). EXACTLY this one is ours: another high number is the player's
local CLOT_GAME = 100  -- the number in each CURING STATUS that we hold (2026-10-10, 12-04, 12-15): only for a 9999 that nobody owns

local function clotSend(n, src)
  sendOurs("curing clotat " .. n)
  temp().clotLine = { n = n, src = src, seq = nextSeq() }
end
local function clotSay(text) if ataxiaEcho then ataxiaEcho(text) end end
local function clotTimer(key, sec, fn) -- one timer for each key; no fn: only stop it
  local T = temp()
  if T[key] and killTimer then pcall(killTimer, T[key]) end
  T[key] = nil
  if fn and tempTimer then T[key] = tempTimer(sec, function() temp()[key] = nil; fn() end) end
end

-- THE NUMBER THAT STOOD BEFORE CORRUPTION MUST SURVIVE (reviews of 2026-12-15): the client can restart or the link can drop
-- while the game holds our 9999, and then nobody else knows it. T.clotHeld = { before, done }:
--   before  the player's number, or false when it is not known;
--   done    the number went back, but the game has not confirmed it: a send on a dead link is lost (the review's N1).
-- A copy is in a small file of the profile (as ataxia_curingset_swaps.lua, ataxia/002): written BEFORE the 9999 goes out, deleted
-- only when a later "Clot at" row shows the number. A package reload keeps ataxiaTemp; a new Lua state reads the file once.
-- T.clotLast: the player's number as we last knew it, for the case that nothing better is there (clotBack); in the file too, as `last`.
local CLOT_FILE = "/ataxia_clot_before.lua"
local function clotFileThere()
  local ok, there = pcall(function() return io.exists(getMudletHomeDir() .. CLOT_FILE) end)
  return ok and there
end
local function clotFileWrite(held)
  pcall(function()
    local path = getMudletHomeDir() .. CLOT_FILE
    if held then
      table.save(path, { before = tostring(held.before or "unknown"), done = held.done and "yes" or "no",
                         last = tostring(held.before or temp().clotLast or "unknown") })
    elseif io.exists(path) then os.remove(path) end
  end)
end
local function clotHeld()
  local T = temp()
  if not T.clotHeld and not T.clotFileRead then
    T.clotFileRead = true
    pcall(function()
      local path, data = getMudletHomeDir() .. CLOT_FILE, {}
      if not io.exists(path) then return end
      table.load(path, data)
      T.clotHeld = { before = tonumber(data.before) or false, done = data.done == "yes" }
      T.clotLast = T.clotLast or tonumber(data.last)
    end)
  end
  return T.clotHeld
end
local function clotHeldSet(held)
  local T = temp()
  T.clotHeld, T.clotFileRead, T.clotOwed = held, true, nil
  clotTimer("clotOwedTimer")
  clotFileWrite(held)
end
local function clotWant(on)
  clotTimer("clotWantTimer")
  temp().clotWant = on or nil
end

-- The PLAYER's line, or nil and why not. While our 9999 stands it is the number from before.
function ataxia_clotLine()
  local held = clotHeld()
  if held and not held.done then
    if held.before then return held.before, "before the corruption" end
    return nil, "our corruption rule holds the clot line, and the number before it is not known"
  end
  local c = temp().clotLine
  local n = tonumber(c and c.n)
  if not n then return nil, "the clot line is not known this session" end
  return n, c.src
end

-- A number went back: ask for CURING STATUS in a quiet moment until a row confirms it (clotRow). It stops after
-- ASK_MAX asks without the row; a lost or new link, or a row that the player asks for, lets us ask again. The number is back by then.
local function clotCheck()
  clotTimer("clotCheckTimer", CLOT_CHECK, function()
    local held = clotHeld()
    if not (held and held.done) or (temp().statusUnanswered or 0) >= ASK_MAX then return end
    ataxia_askCuringStatus(0)
    clotCheck()
  end)
end

local function clotOff(before)
  clotHeldSet({ before = before or false })
  clotSend(CLOT_OFF, "sent: corruption is on us")
end

-- The player's number goes back. Not known (nil): the last one that we knew, else the game's own number, said aloud.
local function clotBack(n)
  local T = temp()
  n = n or T.clotLast
  clotSend(n or CLOT_GAME, n and "sent: the corruption is gone" or "sent: our 9999 stood with no number before it")
  if n then T.clotLast = n end
  clotHeldSet({ before = n or false, done = true })
  clotCheck()
  if n then return true, n end
  clotSay("The clot line stood at " .. CLOT_OFF .. " from a corruption, and the number before it is not known: CURING CLOTAT "
    .. CLOT_GAME .. ". Set your own with CURING CLOTAT <n>.")
  return true, CLOT_GAME
end

-- Wait CLOT_WAIT s for the answer; a tumble in flight holds the ask back, so it is tried again (a tumble takes 4 s).
local function clotWantAsk(try)
  local T = temp()
  local _, why = ataxia_askCuringStatus(0, true)
  local waits = #openAsks(T, now()) > 0
  if not tempTimer or not (waits or (why == TUMBLE and try < 4)) then clotWant(false); return clotOff(nil) end
  clotTimer("clotWantTimer", CLOT_WAIT, function()
    if not temp().clotWant then return end
    if waits then clotWant(false); clotOff(nil) else clotWantAsk(try + 1) end
  end)
end

-- CORRUPTION ON US (ataxia/004): no clot by SSC. The player's number comes first: not known, we ask for it, and the 9999 goes out
-- when the answer is there. No answer in CLOT_WAIT s: it goes out with the number marked as not known; an answer to that ask can
-- still name it later (clotRow).
function ataxia_clotHold()
  local T, held = temp(), clotHeld()
  if held and not held.done then -- ours already: the number is kept
    T.clotOwed = nil
    return clotSend(CLOT_OFF, "sent: corruption is on us")
  end
  if T.clotWant then return end
  if held and held.before and not T.clotLast then T.clotLast = held.before end
  local n = ataxia_clotLine()
  if n then return clotOff(n) end
  clotWant(true)
  clotWantAsk(1)
end

-- CORRUPTION IS GONE: the number that stood before it goes back. Nothing held: nothing is written. The number not known: we look at
-- the game's first (clotRow), never write a guess over it.
function ataxia_clotRestore()
  clotWant(false) -- it ended before the answer: no 9999 went out
  local T, held = temp(), clotHeld()
  if not held then return false, "no corruption of ours moved the clot line" end
  if held.done then clotCheck(); return false, "the number went back already: the game is asked" end
  if held.before then return clotBack(held.before) end
  T.clotOwed = true
  local _, why = ataxia_askCuringStatus(0, true)
  if (why ~= TUMBLE and #openAsks(T, now()) == 0) or not tempTimer then return clotBack(nil) end -- our 9999 must not stay
  clotTimer("clotOwedTimer", ASK_GAG + 1, function()
    if temp().clotOwed and temp().clotHeld then ataxia_clotRestore() end
  end)
  return false, "the number is not known: the game is asked"
end

-- A whole affliction list (login, a DIAGNOSE, a death; ataxia/004 afflictionList) without corruption ends ours, also one that began
-- in a client that is gone.
function ataxia_clotListed(corrupted)
  if corrupted then return false, "corruption is on us" end
  if clotHeld() or temp().clotWant then return ataxia_clotRestore() end
  return false, "nothing held"
end

-- THE LINK IS DOWN, or up again (sysDisconnectionEvent, sysConnectionEvent: also a number typed with no link is no truth): what we sent last may be lost and no answer comes, so nothing that we believe of the game
-- stands. The held number stays, in memory and on disk; the list of the next login goes on from it.
function ataxia_clotLinkDown()
  local T = temp()
  clotWant(false)
  clotTimer("clotOwedTimer"); clotTimer("clotCheckTimer")
  T.clotLine, T.clotOwed, T.statusAsks, T.statusBlock = nil, nil, nil, nil
  T.curingStatusAskedAt, T.statusUnanswered = nil, nil
  T.sipLine, T.sipManaLine, T.sipRepairAt = nil, nil, nil
end

-- The game's row. `block`: { seq, open } of the CURING STATUS that it stands in. seq: when its ask went out, in our count of sends;
-- what the player typed after that is newer than the row, and what WE sent after it has not been seen by the row. open = false: the
-- block answers no ask that we know (it came too late), so it proves nothing about what we sent (the review's N2).
local function clotRow(n, block)
  local T = temp()
  T.statusUnanswered = 0 -- this row is the answer: a block without it counts as none, or we would ask without end
  local c, held = T.clotLine, clotHeld()
  local asked = block and block.seq
  if block and not block.open then
    if c or held or T.clotWant or n == CLOT_OFF then return clotCheck() end
    T.clotLine, T.clotLast = { n = n, src = "CURING STATUS" }, n
    return
  end
  if asked and T.clotTypedSeq and T.clotTypedSeq > asked then return end -- the player's word is newer
  local newer = asked ~= nil and c ~= nil and c.seq ~= nil and c.seq > asked -- ours went out after the ask
  local corrupted = ataxia.afflictions and ataxia.afflictions.corruption

  if n ~= CLOT_OFF then -- a number of the player's
    if T.clotWant then clotWant(false); T.clotLast = n; return clotOff(n) end
    if not newer then
      T.clotLast = n
      if held and not held.done and not T.clotOwed then -- our 9999 did not reach the game, and corruption is still on
        held.before = n
        return clotFileWrite(held)
      end
      T.clotLine = { n = n, src = "CURING STATUS" }
      if held then clotHeldSet(nil) end -- confirmed
      return
    end
    -- The ask went out before our 9999, so this is the number that stood before it (the review's N3).
    if held and not held.before then
      held.before, T.clotLast = n, n
      clotFileWrite(held)
      if held.done or T.clotOwed then return clotBack(n) end
    end
    return
  end

  if newer then return end
  if T.clotWant or corrupted then -- a 9999 from before this corruption: its end gives the number back
    clotWant(false)
    if not held or held.done then clotHeldSet({ before = (held and held.before) or T.clotLast or false }) end
    return
  end
  if held and not held.done and not T.clotOwed then return end -- its end has not been told to us yet (a list, or the cure)
  if (held and held.before or (c and c.typed and c.n)) == CLOT_OFF then -- the player's own word
    T.clotLine = { n = n, src = "CURING STATUS", typed = true }
    if held then clotHeldSet(nil) end
    return
  end
  clotBack(held and held.before or nil)
end

-- Every command sent to the game (sysDataSendRequest: send(), an alias, the player's own typing).
function ataxia_hiddenHpSent(cmd)
  if type(cmd) ~= "string" or temp().statusSendingOurs then return end
  local c = cmd:lower()
  if c:match("^%s*curing%s+status%s*$") then
    openAsks(temp(), now())
    table.insert(temp().statusAsks, { at = now(), ours = false, seq = nextSeq() })
    return
  end
  local clot = tonumber(c:match("^%s*curing%s+clotat%s+(%d+)%s*$"))
  if clot then
    -- THE PLAYER'S WORD WINS, also under corruption: nothing of ours is owed any more. Where we held a number, or its file could not be
    -- deleted, his takes its place until the game confirms it: his send can be lost on a dead link too.
    local T = temp()
    clotWant(false)
    T.clotLine = { n = clot, src = "sent: curing clotat " .. clot, typed = true, seq = nextSeq() }
    T.clotTypedSeq, T.clotLast = T.clotLine.seq, clot
    if clotHeld() or clotFileThere() then clotHeldSet({ before = clot, done = true }); clotCheck() end
    return
  end
  local n = tonumber(c:match("^%s*curing%s+siphealth%s+(%d+)%s*$"))
  if n then
    if n <= 100 then temp().sipLine = { pct = n, src = "sent: curing siphealth " .. n, at = now() } end
    return
  end
  local mana = tonumber(c:match("^%s*curing%s+sipmana%s+(%d+)%s*$"))
  if mana then
    if mana <= 100 then temp().sipManaLine = { pct = mana, src = "sent: curing sipmana " .. mana, at = now() } end
    return
  end
  local spend = tonumber(c:match("^%s*curing%s+manathreshold%s+(%d+)%s*$"))
  if spend then
    local P = ataxia.mnemosyne and ataxia.mnemosyne.priest
    if P and P.typed then P.typed(spend, nextSeq()) end
    return
  end
  local onoff = c:match("^%s*curing%s+sipping%s+(%a+)%s*$")
  if onoff == "on" or onoff == "off" then
    temp().sipping = { on = onoff == "on", src = "sent: curing sipping " .. onoff, at = now() }
  end
end

local function gagEnd(T)
  T.curingStatusGag = nil
  if T.curingStatusGagId and killTrigger then pcall(killTrigger, T.curingStatusGagId) end
  T.curingStatusGagId = nil
end

-- The rows of the game's CURING STATUS (trigger curing/003): "Curing Status:", "Sipping: Yes|No",
-- "Sip health at: N%" and "Clot at: N bleeding". The block's title opens the gag when the block answers our own ask.
function ataxia_curingStatusRow(text)
  text = tostring(text or "")
  local T = temp()
  local t = now()
  local pct = tonumber(text:match("^Sip health at:%s+(%d+)%%"))
  if pct then
    T.sipLine = { pct = pct, src = "CURING STATUS", at = t }
    ataxia_sipLineRepair()
    return
  end
  local mana = tonumber(text:match("^Sip mana at:%s+(%d+)%%"))
  if mana then
    T.sipManaLine = { pct = mana, src = "CURING STATUS", at = t } -- read by the sip in the wait (mnemosyne/030)
    return
  end
  local spend = tonumber(text:match("^Will use mana above:%s+(%d+)%%")) -- the line under which it spends no mana (mnemosyne/032)
  if spend then
    local P = ataxia.mnemosyne and ataxia.mnemosyne.priest
    if P and P.statusRow then P.statusRow(spend, T.statusBlock and T.statusBlock.seq) end
    return
  end
  local clot = text:match("^Clot at:%s+([%d,]+) bleeding")
  clot = clot and tonumber((clot:gsub(",", "")))
  if clot then return clotRow(clot, T.statusBlock) end
  local yn = text:match("^Sipping:%s+(%a+)")
  if yn then
    T.sipping = { on = yn:lower() == "yes", src = "CURING STATUS: Sipping " .. yn, at = t }
    return
  end
  if text:match("^Curing Status:") then
    openAsks(T, t)
    local ask = table.remove(T.statusAsks, 1)
    T.statusBlock = { seq = ask and ask.seq, open = ask ~= nil }
    gagEnd(T) -- a gag that is still open belongs to a block that is over
    if not (ask and ask.ours) then return end
    if t - ask.at > ASK_GAG then return end
    T.curingStatusGag = { dashes = 0, n = 0 }
    if deleteLine then deleteLine() end
    if tempLineTrigger then
      T.curingStatusGagId = tempLineTrigger(1, GAG_LINES, [[ataxia_curingStatusGagLine()]])
    end
  end
end

-- A row with the shape of the block: empty, a rule of dashes, or "<Name>:" with its value in column 28.
local function statusShape(text)
  if text:match("^%s*$") or text:match("^%-%-%-%-%-[%-]*%s*$") then return true end
  local key, gap = text:match("^(%u[%a/ ]-:)(%s+)%S")
  return key ~= nil and #key + #gap == 27
end

-- Each row after the title, while the gag is open: delete it when it has the shape of the block (a line of a fight stays), and
-- end at the block's closing rule (its second row of dashes), at a prompt, or after GAG_LINES rows.
function ataxia_curingStatusGagLine()
  local T = temp()
  local g = T.curingStatusGag
  if not g then return end
  if isPrompt and isPrompt() then return gagEnd(T) end
  local text = tostring(line or "")
  g.n = g.n + 1
  if statusShape(text) then
    -- The rows that matter are read here too: the gag does not depend on which trigger fires first.
    ataxia_curingStatusRow(text)
    if deleteLine then deleteLine() end
    if text:match("^%-%-%-%-%-") then g.dashes = g.dashes + 1 end
  end
  if g.dashes >= 2 or g.n >= GAG_LINES then gagEnd(T) end
end

-- A SIP LINE LEFT LOW IS REPAIRED IN THE TOWER (v4.7.823). The `rage` alias's 30 stood from 2026-12-21 11:53 through three wades: the server
-- sipped 14 times in 88 minutes (113 in 73 minutes at 80%), and the last wade ended in a death with the sip free for 4.5 s under 80%
-- (docs/reviews/rca-sip-line-30-2026-12-22.md). Until then we only warned, at the wade's start, and there the line is not known yet: the first
-- CURING STATUS came 39 s later. So a line that we do NOT KNOW is sent too (it costs nothing and needs no answer), at each line that proves the
-- tower, and a CURING STATUS that shows a low one repairs it. The player's own line is `levi setup sipping siphealth N`, which wins here; a
-- line sent by hand holds outside the tower only. A line that we know is raised, never lowered; one that we do not know becomes our setting.
local REPAIR_GAP = 10 -- s: a send that got lost goes again at the next CURING STATUS
function ataxia_sipLineRepair()
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return false, "not in the tower" end
  if ataxia.retardation or (ataxia.afflictions and ataxia.afflictions.retardation) then
    return false, "retarded: the low line is on purpose"
  end
  if ataxia.afflictions and ataxia.afflictions.aeon then return false, "aeon: a command would cancel the cure under way" end
  local T = temp()
  local want, pct = ataxia_sipLine("siphealth"), tonumber(T.sipLine and T.sipLine.pct)
  if pct and pct >= want then return false, "the sip line is not under our setting" end
  if T.sipRepairAt and now() >= T.sipRepairAt and now() - T.sipRepairAt < REPAIR_GAP then
    -- One row of our own ask is read twice (the trigger and the gag), and a block can be older than our send: what we sent is the truth.
    -- A low line that came from a COMMAND is newer than our send: it stays, and the next event after the gap repairs it.
    if T.sipLine and T.sipLine.src == "CURING STATUS" then
      T.sipLine = { pct = want, src = "sent: curing siphealth " .. want, at = now() }
    end
    return false, "sent already"
  end
  T.sipRepairAt = now()
  if not pct then
    if ataxia_decision then ataxia_decision("curing", "sip line sent", "we did not know the game's; ours is " .. want .. "%") end
    send("curing siphealth " .. want, false)
    return true
  end
  leviEcho("cure", "SIP LINE " .. pct .. "% -> " .. want .. "%: the game sips health only under it. Your own line: <cyan>levi setup sipping siphealth <n><reset>")
  if ataxia_decision then ataxia_decision("curing", "sip line repaired", "the game's was " .. pct .. "%, ours is " .. want .. "%") end
  send("curing siphealth " .. want, false)
  return true
end

-- The handler id lives on ataxiaTemp, never in a saved table; a reload replaces the old handler.
ataxiaTemp = ataxiaTemp or {}
if ataxiaTemp.sipWarnHandler and killAnonymousEventHandler then
  pcall(killAnonymousEventHandler, ataxiaTemp.sipWarnHandler)
end
ataxiaTemp.sipWarnHandler = registerAnonymousEventHandler
  and registerAnonymousEventHandler("basher enabled", function() ataxia_sipLineRepair() end) or nil
-- Each line that proves the tower ("confirmed" comes before the flag is up when it was down, and "entered" follows: misc_scripts/004).
for _, id in ipairs(ataxiaTemp.sipLineHandlers or {}) do pcall(killAnonymousEventHandler, id) end
ataxiaTemp.sipLineHandlers = {}
for _, event in ipairs({ "mnemosyne entered", "mnemosyne confirmed" }) do
  if registerAnonymousEventHandler then
    table.insert(ataxiaTemp.sipLineHandlers, registerAnonymousEventHandler(event, function() ataxia_sipLineRepair() end))
  end
end
if ataxiaTemp.sipLineSendHandler and killAnonymousEventHandler then
  pcall(killAnonymousEventHandler, ataxiaTemp.sipLineSendHandler)
end
ataxiaTemp.sipLineSendHandler = nil
if registerAnonymousEventHandler then
  ataxiaTemp.sipLineSendHandler = registerAnonymousEventHandler("sysDataSendRequest",
    function(_, cmd) ataxia_hiddenHpSent(cmd) end)
end
ataxiaTemp.clotLinkHandlers = ataxiaTemp.clotLinkHandlers or {}
for _, event in ipairs({ "sysDisconnectionEvent", "sysConnectionEvent" }) do
  local old = ataxiaTemp.clotLinkHandlers[event]
  if old and killAnonymousEventHandler then pcall(killAnonymousEventHandler, old) end
  ataxiaTemp.clotLinkHandlers[event] = registerAnonymousEventHandler
    and registerAnonymousEventHandler(event, function() ataxia_clotLinkDown() end) or nil
end

-- The one retreat exemption that hidden health gives (mnemosyne/009 S._spentExemption): once in an
-- episode, at critical estimated health. Spent by ataxia_hiddenHpSpendExemption.
function ataxia_hiddenHpExemptionReady()
  local st = ataxia_hiddenHpTick()
  if not st then return false, "health is not hidden" end
  if st.exemptUsed then return false, "the hidden-health retreat was already used in this episode" end
  return true, pctOf(st)
end

function ataxia_hiddenHpSpendExemption()
  local st = temp().hiddenHp
  if st then st.exemptUsed = true end
end
