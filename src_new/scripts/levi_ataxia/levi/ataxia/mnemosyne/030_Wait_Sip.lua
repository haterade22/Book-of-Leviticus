--[[mudlet
type: script
name: Wait Sip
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
    THE SIP IN THE WAIT (v4.7.796; the maintainer, 2026-12-21: "I think the system waits for X but doesnt check for X that often ... it
    should just do the math").

    Between two rooms we wait for 90% health, and under Haemophiliac for 95% mana. The server sips health only under its own line (80%)
    and mana under 75%, so between the line and the bar nobody sipped: 42 health waits of the wade 2026-12-21_094634 took 212 s with 2 sips
    in them, 17 mana waits 274 s (OURS). One sip heals about 19% (median of 125, OURS). The bars stay; the wait is shorter.

    M._waitSip() looks at which wait is on and sends ONE `sip health` (health under the bar) or `sip mana`. A sip takes no balance and no
    equilibrium and waits in no queue, so it deletes nothing. It is called when a wait starts or looks again, and on each vitals event.
    THE WAITS (waitNow): the holds before the sweep's step (008 M._holdWait: haemo, lastword, spawn, lava), the recovery on the ground
    (009), the hit and run's "one heal" next door and the wait behind our wall when only health is missing (009 S._sipWait).
    NEVER: with a denizen here, a move, a tumble, a pull, an escape or a stand under way or queued (refusal), or under the server's line:
    there it sips itself, and two sips at once are one wasted. `curing siphealth` / `sipmana` are never sent (basher/018 reads them).
    Session state: ataxiaTemp.mnemWaitSip = { at, lost }, .mnemWaitSipSaid.
]]--

ataxia.mnemosyne = ataxia.mnemosyne or {}
local M = ataxia.mnemosyne

local HP_BAR, MP_BAR = 90, 95 -- 008 HAEMO_MOVE_HP, HAEMO_MOVE_MANA (the maintainer's bars)
local SERVER_LINE = 80        -- the health line: what install sends (003_Install_System), until the game or a command named the line
local SERVER_MANA_LINE = 75   -- the game's own mana line: "Sip mana at: 75%" (kb/raw/live/2026-12-04_curing-status.txt:19; v4.7.797, was 80)
-- Without a word of the game: the line that LEVI set (`levi setup sipping`, or 90% mana with Font of Creation), else the install's.
local function lineOf(known, key, default)
  return tonumber(known and known.pct) or (ataxia_sipLine and tonumber(ataxia_sipLine(key))) or default
end
local GAP = 1.5               -- s between two sends
local BAL_MAX = 7             -- s: no sip balance lasts longer (4.4 s; 5.9 s with skull fractures, kb/mechanics/clocks.md)
local LOST_MAX, LOST_REST = 2, 30 -- after two sends that no sip answered: no more for this many s

local function now() return (getEpoch and getEpoch()) or os.time() end

local function share(what)
  local g = gmcp and gmcp.Char and gmcp.Char.Vitals
  local v = ataxia.vitals or {}
  local n, max = tonumber(g and g[what]) or tonumber(v[what]), tonumber(g and g["max" .. what]) or tonumber(v["max" .. what])
  if not (n and max and max > 0) then return nil end
  return n * 100 / max
end

-- The wait that is on: its name, the decision log's system, the health bar, the mana bar. nil: none.
local function waitNow(t)
  local S, T = M.swarm, ataxiaTemp
  local cur = M.map and M.map.current
  local state = S and S.state or "idle"
  if state ~= "idle" and not (S._enabled and S._enabled()) then return nil end -- a state left behind by an explorer that is off
  if state == "recovering" then
    if not S.recoverGround then return nil end -- the hover: its list shows the sky, and its fly may still be queued
    local bar = tonumber(S.recoverTarget) or tonumber(S._cfg().recoverAt) or 95
    return "the recovery on the ground", "swarm", S._healBar and S._healBar(bar) or bar
  end
  local w = T.mnemSipWait
  if state == "funnel" then
    if type(w) == "table" and w.room == cur and t - w.at >= 0 and t - w.at <= 1 then return w.site, "swarm", w.bar end
    return nil
  end
  if state ~= "idle" or not (M.explore and M.explore.on) then return nil end
  local hold = T.mnemHoldOn
  if hold == "haemo" then return "the Haemophiliac wait", "explore", HP_BAR, MP_BAR end
  if hold == "lastword" then return "the Last Word wait", "explore", HP_BAR end
  if hold == "spawn" then return "the wait after a kill that can spawn", "explore", HP_BAR end
  if hold == "lava" and M._lavaCrossNeed then return "the wait at the lava's door", "explore", math.min(M._lavaCrossNeed(), 100) end
  return nil
end

-- Why no sip may go now, or nil. The second value: true when it is no news (a clock that runs). `fight`: denizens may be here.
-- `hidden`: our estimate in %, for the sip that the server cannot know of (M._hiddenSip): it goes in every state, also in a tumble or an escape, as
-- the server's own does; and a fracture takes the balance only while the estimate is half our health or more.
local whyNot -- the part that is about drinking
local function refusal(t, fight, hidden)
  local S, T = M.swarm, ataxiaTemp
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return "not in the tower" end
  if hidden then return whyNot(t, hidden) end
  if not fight and M._roomHasDenizens and M._roomHasDenizens() then return "a denizen is here" end
  if M.roomLava and M.roomLava() then return "the lava burns us" end
  if M.explore and M.explore.moving then return "a move is on its way" end
  if S then
    if S._pendingFree then return "an escape is parked until we can move" end
    local K = M.magiKite
    if K and K.active and K.active() then return "the Magi kite runs" end
    local formed = S._spawnHoldsReentry and S._spawnHoldsReentry()
    if formed then return formed end
  end
  if ataxia_escapeOwnsEq then
    local owns, why = ataxia_escapeOwnsEq(true) -- escape mode here, a pull, a tumble, a queued retreat, a last stand
    if owns then return tostring(why) end
  end
  local out = ataxia_playerOutWaits and ataxia_playerOutWaits()
  if out then return "the player's ESCAPE waits: " .. tostring(out) end
  return whyNot(t)
end
function whyNot(t, hidden)
  local T, a = ataxiaTemp, ataxia.afflictions or {}
  if ataxia.settings and ataxia.settings.paused then return "curing is paused" end
  if T.sipping and T.sipping.on == false then return "sipping is off (" .. tostring(T.sipping.src) .. ")" end
  for _, k in ipairs({ "anorexia", "aeon", "retardation", "stun", "stunned", "sleeping", "unconsciousness" }) do
    if a[k] and a[k] ~= 0 then return k end
  end
  if ataxia.retardation and retardDropDetectionTimer ~= nil then return "retardation" end -- as 003_Queueing_Related reads it
  -- 003_Sip_Gained sends its own `sip health` the moment the balance is back under these two.
  for _, k in ipairs({ "kkractlebrand", "latched" }) do
    if a[k] and a[k] ~= 0 then return k .. ": the sip trigger owns the balance" end
  end
  local n, list = 0, nil
  if M._fractureStacks then n, list = M._fractureStacks() end
  if n > 0 and not (hidden and hidden < 50) then return "the fractures need the elixir balance (" .. tostring(list) .. ")" end
  local why = not hidden and ataxia_healthHidden and ataxia_healthHidden()
  if why then return "our health is hidden (" .. tostring(why) .. ")" end
  local v = ataxia.vitals or {}
  if v.sipbal == false then
    -- "You take a drink" of an immunity elixir takes the flag down too, and no balance line follows it (balances/002).
    -- nil is not false: after a login the flag is unset until the first sip; the game refuses a sip with no balance, and the
    -- LOST_MAX rest below bounds a send that nothing answers (v4.7.797).
    local used = tonumber(T.sipUsedAt)
    if not used or t - used < BAL_MAX then return "sip balance is not up", true end
  end
  -- Stone Stomach (tower boon): "you can no longer drink health or mana" (010_Boon_Seed). The reason goes out once (the key).
  local held = M._heldBoons and M._heldBoons()
  if type(held) == "table" and held["Stone Stomach"] then return "the boon Stone Stomach: no health or mana drinks" end
  local last = T.mnemWaitSip
  if last and t - last.at < GAP and t >= last.at then return "a sip went out a moment ago", true end
  if last and last.lost >= LOST_MAX and t - last.at < LOST_REST and t >= last.at then
    return LOST_MAX .. " sips had no answer from the game"
  end
  return nil
end

-- `sip <what>` goes out. A send that no balance line answered is counted (LOST_MAX above).
local function drink(what, t)
  local T, lost = ataxiaTemp, 0
  local last = T.mnemWaitSip
  if last and not ((tonumber(T.sipUsedAt) or -math.huge) >= last.at) then lost = last.lost >= LOST_MAX and 1 or last.lost + 1 end
  T.mnemWaitSip = { at = t, lost = lost }
  send("sip " .. what, false)
end

-- One sip toward the bar of the wait that is on. True when it went, else false and why.
function M._waitSip()
  ataxiaTemp = ataxiaTemp or {}
  local T, t = ataxiaTemp, now()
  local site, sys, hpBar, mpBar = waitNow(t)
  if not site then T.mnemWaitSipSaid = nil; return false, "no wait is on" end
  local hp, mp = share("hp"), share("mp")
  if not hp then return false, "our health is not known" end
  local what, have, bar = nil, nil, nil
  if hpBar and hp < hpBar then what, have, bar = "health", hp, hpBar
  elseif mpBar and mp and mp < mpBar then what, have, bar = "mana", mp, mpBar end
  if not what then return false, "the bar is met" end
  local why, quiet = refusal(t)
  if not why then
    local W = ataxiaCureWatch
    local out = function(f) return W and W.out and W.out(f) == true end
    local hpLine = lineOf(T.sipLine, "siphealth", SERVER_LINE)
    local mpLine = lineOf(T.sipManaLine, "sipmana", SERVER_MANA_LINE)
    if out(what) then why = "no " .. what .. " elixir is left"
    elseif hp < hpLine and not out("health") then why, quiet = "under its line the server sips health itself", true
    elseif mp and mp < mpLine and not out("mana") then why, quiet = "under its line the server sips mana itself", true end
  end
  if why then
    local key = site .. what .. why:gsub("%d", "")
    if not quiet and T.mnemWaitSipSaid ~= key then
      T.mnemWaitSipSaid = key
      if ataxia_decision then
        ataxia_decision(sys, "hold", "no sip in " .. site .. ": " .. why, { skip = { { "sip " .. what, why } } })
      end
    end
    return false, why
  end
  T.mnemWaitSipSaid = nil
  if ataxia_decision then
    ataxia_decision(sys, "sip " .. what, string.format("%s: %s %d%%, the bar is %d%%", site, what, math.floor(have), bar))
  end
  drink(what, t)
  return true
end

-- HEALTH THAT THE SERVER CANNOT SEE (v4.7.853; the evidence: basher/018 ataxia_recklessTold). While a recklessness that the game did not tell shows us at
-- full, the server sips nothing. So we do, by our estimate (018) under the server's own line. Mana once a stretch, by its last real reading: first while a
-- corrupted priest can come and it is under his bar, unless our health is under half (032). A wrong prediction costs one sip balance (4.4 s): before 47
-- of the 49 wrong ones our health had been 84% or more, so nothing goes (OURS).
local PRIEST_BAR, HALF = 60, 50
function M._hiddenSip()
  ataxiaTemp = ataxiaTemp or {}
  local T, t = ataxiaTemp, now()
  if not (ataxia_healthHidden and ataxia_healthHidden() == "recklessness") then return false, "our health is not hidden" end
  if ataxia_recklessTold and ataxia_recklessTold() then return false, "the server knows of it and sips at each balance" end
  local est = ataxia_hiddenHpp and tonumber((ataxia_hiddenHpp()))
  if not est then return false, "no estimate" end
  local r, st, P = T.mpBelowMax, T.hiddenHp or {}, M.priest
  local mana = r and T.hiddenManaSip ~= st.since and t - r.at <= 60 and r.mp * 100 / r.max or nil
  local priest = P and P.holds and P.holds()
  local W = ataxiaCureWatch
  local function out(f) return W and W.out and W.out(f) == true end
  local manaLow = mana and mana < math.max(lineOf(T.sipManaLine, "sipmana", SERVER_MANA_LINE), priest and PRIEST_BAR or 0) and not out("mana")
  local what
  if manaLow and priest and mana < PRIEST_BAR and est >= HALF then what = "mana"
  elseif est < lineOf(T.sipLine, "siphealth", SERVER_LINE) and not out("health") then what = "health"
  elseif manaLow then what = "mana" end
  if not what then return false, "nothing to sip for" end
  local why, quiet = refusal(t, true, est)
  if why then
    if not quiet and st.sipSaid ~= why then
      st.sipSaid = why
      if ataxia_decision then ataxia_decision("curing", "hold", "no sip for our hidden health: " .. why, { skip = { { "sip " .. what, why } } }) end
    end
    return false, why
  end
  if what == "mana" then T.hiddenManaSip = st.since end
  if ataxia_decision then
    ataxia_decision("curing", "sip " .. what, string.format("a recklessness that the server does not know hides our health: the estimate is %d%%%s", est,
      mana and string.format(", mana was %d%%", math.floor(mana)) or ""))
  end
  drink(what, t)
  return true
end

-- PHYSICAL STIMULANT (v4.7.822): "When sipping health, you will cure yourself of a random affliction. This effect can only occur once every 10
-- seconds." CAPTURED (OURS, 2026-12-22, ripples 65 to 72): "The health elixir drives afflictions from your body." comes right after "You take a drink
-- from a stone vial.", then the cure's own line when it cured something: 9 of 55 times. Never under 9.4 s after the last one. The server sips health
-- only under its own line, so above it nobody asks for the cure. A sip takes no balance and no equilibrium. In a fight two afflictions that a random cure takes (the sip balance is gone for 4.4 s then), with nobody here one.
-- Trigger mnemosyne/165 stamps ataxiaTemp.mnemStimAt at the line. Mental Stimulant ("sipping mana") has no line that we know: not used yet.
local STIM, STIM_EVERY, STIM_FIGHT = "Physical Stimulant", 10, 2
function M._stimSip()
  ataxiaTemp = ataxiaTemp or {}
  local T, t = ataxiaTemp, now()
  local n = ataxia_randomCurableCount and tonumber((ataxia_randomCurableCount())) or 0
  if n < 1 then return false, "no affliction that a random cure takes" end
  local at = tonumber(T.mnemStimAt)
  if at and t >= at and t - at < STIM_EVERY then return false, "it cured less than 10 s ago" end
  local try = tonumber(T.mnemStimTry) -- a sip that brought no line: not at each sip balance, or a burst finds none
  if try and t >= try and t - try < STIM_EVERY then return false, "tried less than 10 s ago" end
  local held = M._heldBoons and M._heldBoons()
  if not (type(held) == "table" and held[STIM]) then return false, "no Physical Stimulant" end
  if ataxiaBoonUse and ataxiaBoonUse.on and not ataxiaBoonUse.on() then return false, "the automatic use of boons is off (mnem use on)" end
  local fight = M._roomHasDenizens and M._roomHasDenizens() and true or false
  if fight and n < STIM_FIGHT then return false, "one affliction in a fight: the sip stays for our health" end
  local hp, mp = share("hp"), share("mp")
  if not hp then return false, "our health is not known" end
  local W = ataxiaCureWatch
  if W and W.out and W.out("health") == true then return false, "no health elixir is left" end
  if hp < lineOf(T.sipLine, "siphealth", SERVER_LINE) then return false, "under its line the server sips health itself" end
  if mp and mp < lineOf(T.sipManaLine, "sipmana", SERVER_MANA_LINE) then return false, "under its line the server sips mana itself" end
  local why = refusal(t, true)
  if why then return false, why end
  T.mnemStimTry = t
  if ataxia_decision then
    ataxia_decision("curing", "sip health", string.format("%s: it cures one of our %d affliction(s) (health %d%%)", STIM, n, math.floor(hp)))
  end
  drink("health", t)
  return true
end
function M.onStimCure() ataxiaTemp = ataxiaTemp or {}; ataxiaTemp.mnemStimAt = now() end

-- THE WAIT ASKS FOR FRESH VITALS (v4.7.813; the maintainer, 2026-12-22: "it didnt QL to update its stats ... so we sat there for a long
-- time"). The game sends Char.Vitals only together with other output, and a quiet room has none: in the wait for 95% mana nothing came for 11 s
-- (09:10:14 to 09:10:25 of that wade, OURS), while our mana was long there. So a wait whose last vitals are older than VITALS_QUIET s
-- sends one `ql`: no balance, no queue. Its Room.Info also brings the explorer's tick, 0.15 s later (v4.7.831; 0.5 s before). The three places that look again call it
-- (008 M._holdWait: haemo, bleed, lastword, spawn, lava; 009 S._armRecoverHold, S._sipWait). Not the hover, and not the fracture hold: it
-- waits for a cure, and a cure brings its own output.
-- UNDER DEMENTIA the room of a look is an invented one: the area test of update_stuff/002 can answer it with a SURVEY, so the gap is longer
-- (DR_GAP), and for LOOK_WAY s after the ql no vitals start a step (M._lookOnItsWay, 008 M._holdOnVitals).
-- Session state: ataxiaTemp.mnemVitalsAt (the last vitals), .mnemVitalsAsk (the last ql).
local VITALS_QUIET, VITALS_GAP = 1.4, 1.6 -- s; the hold looks again each 1.5 s, and 0.15 s after the ql's answer: about 1.75 s after the ql
local DR_GAP, LOOK_WAY = 5, 0.6
local function reckoned() return (M.map and M.map.drActive and M.map.drActive()) and true or false end
function M._lookOnItsWay()
  local asked = tonumber(ataxiaTemp and ataxiaTemp.mnemVitalsAsk)
  local age = asked and now() - asked
  return age ~= nil and age >= 0 and age < LOOK_WAY and reckoned()
end
function M._askVitals()
  ataxiaTemp = ataxiaTemp or {}
  local T, S, a, t = ataxiaTemp, M.swarm, ataxia.afflictions or {}, now()
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return false, "not in the tower" end
  local hold = (not S or (S.state or "idle") == "idle") and M.explore and M.explore.on and T.mnemHoldOn
  if not (hold or waitNow(t)) then return false, "no wait is on" end
  if M.explore and M.explore.moving then return false, "a move is on its way" end
  if S and S.moveLocked and S.moveLocked() then return false, "a tumble: anything sent stops it" end
  if M.map and M.map.lookWouldStep and M.map.lookWouldStep() then return false, "a look would count as our step" end
  if M.roomLava and M.roomLava() then return false, "the lava burns us" end
  for _, k in ipairs({ "aeon", "retardation" }) do -- one command at a time: it belongs to the cure
    if a[k] and a[k] ~= 0 then return false, k end
  end
  if ataxia.retardation and retardDropDetectionTimer ~= nil then return false, "retardation" end
  local seen, asked = tonumber(T.mnemVitalsAt), tonumber(T.mnemVitalsAsk)
  if not seen or seen > t then T.mnemVitalsAt = t; return false, "the clock starts now" end
  if t - seen < VITALS_QUIET then return false, "our vitals are fresh" end
  if asked and asked <= t and t - asked < (reckoned() and DR_GAP or VITALS_GAP) then return false, "asked a moment ago" end
  T.mnemVitalsAsk = t
  if ataxia_decision then
    ataxia_decision(hold and "explore" or "swarm", "ql", string.format("no health and mana from the game for %.1f s in a wait", t - seen))
  end
  send("ql", false)
  return true
end

ataxiaTemp = ataxiaTemp or {}
if ataxiaTemp.mnemWaitSipH then pcall(killAnonymousEventHandler, ataxiaTemp.mnemWaitSipH) end
-- 0.05 s after the event: the vitals come before the text of the same packet, so a sip of the server shows its mana first and "You take a
-- drink" (balances/002, sip balance down) after it. Asked at once, we sent a second one. One timer for all events.
-- Trigger balances/003 calls it at the balance line too: a quiet room sent no vitals for up to 11 s after it (OURS, the same wade).
if ataxiaTemp.mnemWaitSipT then pcall(killTimer, ataxiaTemp.mnemWaitSipT); ataxiaTemp.mnemWaitSipT = nil end
function M._waitSipSoon()
  local at = tonumber(ataxiaTemp.mnemStimAt) -- the boon is held and its 10 s are over, or no wait is on: nothing to ask
  local stim = ataxiaBasher and ataxiaBasher.inMnemosyne and (not at or now() - at >= STIM_EVERY)
  local hidden = ataxia_healthHidden and ataxia_healthHidden() == "recklessness"
  if ataxiaTemp.mnemWaitSipT or not (stim or hidden or waitNow(now())) then return end
  ataxiaTemp.mnemWaitSipT = tempTimer(0.05, function()
    ataxiaTemp.mnemWaitSipT = nil
    if not (M._hiddenSip() or M._waitSip()) then M._stimSip() end
  end)
end
ataxiaTemp.mnemWaitSipH = registerAnonymousEventHandler("gmcp.Char.Vitals", function()
  ataxiaTemp.mnemVitalsAt = now()
  M._waitSipSoon()
end)
