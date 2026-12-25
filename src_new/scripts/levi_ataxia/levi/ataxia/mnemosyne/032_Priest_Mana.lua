--[[mudlet
type: script
name: Priest Mana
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
    THE CORRUPTED PRIEST KILLS AT ONCE WHILE OUR MANA IS UNDER HALF (v4.7.849).

    OURS, 2026-12-24, ripple 60 (Heretical): we died at 87% and at 84% health, 5.5 minutes apart: "A terrible flash and an instant of soul searing
    agony herald the prayer's end. ... you are wiped from Creation." Mana at the two blows: 44% and 48%. Of the 227 strikes of his that we lived
    through none came with mana under 51.7%. It is the Priest class's ABSOLVE (kb/classes/priest.md). No amount of health helps, so no
    rule that reads health could see it. kb/mechanics/mnemosyne-affixes.md, "Heretical", has the evidence.

    WHAT TOOK THE MANA: the server's own curing. It spends mana on CLOT and FOCUS down to its line, 45% by default; from ripple 45 CLOT took 79% and FOCUS
    14% of all the mana we lost (OURS, six records of 2026-12-21 to -24). The boon Savant makes each FOCUS cost 10% of the maximum, and his blows give
    stupidity: in both deaths a FOCUS took us under half.

    WHAT THIS FILE DOES, while a priest can come (his affix is on, or he is here):
      1. `curing manathreshold <floor>` (HELP CURING): the server spends no mana under the floor. KILL + one FOCUS + SPARE: 56%, 65% with Savant.
      2. Mana is sipped before health while it is low (Algedonic.sipMana, the one door for that order).
      3. The waits before a fight (the way back in, the hit and run, the next room) want BAR % mana, with a bound.
      4. With mana near KILL and him here our "life" is what is left above KILL (basher/016 ataxia_manaIsLife), so the escapes act; S._lethalHit says
         why; and the way out is a step, not the 4 s tumble without Acrobat (S._shedCmd).
    What a player gets back afterwards is his own line: `levi setup sipping manathreshold <n>`, else what he typed or CURING STATUS showed, else 45.

    OPEN (docs/live-checks.md, row 914): what the game answers to the command, and whether a shield stops that blow.
    Session state: ataxiaTemp.mnemPriest. Saved: ataxia.priestFloor and ataxia.priestOwed (`order` below).
]]--

ataxia.mnemosyne = ataxia.mnemosyne or {}
local M = ataxia.mnemosyne
M.priest = M.priest or {}
local P = M.priest

local KILL = 50              -- % of maximum mana: under it his next blow kills
local NORMAL = 45            -- the game's own line in every CURING STATUS of ours
local FOCUS, SAVANT = 2, 11  -- % of maximum mana for one FOCUS; with Savant (OURS: 166 and about 1,688 of 15,212)
local SPARE = 4
local BAR = 60               -- % of mana before we go where he can be
local FIRST_ON, FIRST_OFF = 60, 66 -- mana first under / health first again over. ON is BAR: a wait for mana that health sips ahead of never ends
local HEALTH_ON, HEALTH_OFF = 50, 40 -- health this low goes first, unless his blow already kills
local PER_POINT = 10         -- one point of mana above KILL = ten points of "life"
local STALL, LONGEST = 8, 30 -- s: a wait whose mana does not rise lets go; and the longest one
local RISE, NO_RISE = 2, 12  -- mana that made no step up of RISE points in NO_RISE s (two sips of a mana elixir) cannot be healed now
local ROW_GAP = 10           -- s after our order in which a row of CURING STATUS can be older than it, and in which the answer to our ask comes
local HIDE_KEEP = 10         -- s that the last mana we saw stands for one that recklessness or a blackout hides
local NAMES = { "corrupted priest" }
local AFFIXES = { "Heretical", "Iconoclast", "Iconoclastic" }

local function now() return (getEpoch and getEpoch()) or os.time() end
local function inTower() return ataxiaBasher ~= nil and ataxiaBasher.inMnemosyne == true end
local function rippleNo() return (M.run and tonumber(M.run.ripple)) or 0 end
local function mem()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.mnemPriest = ataxiaTemp.mnemPriest or {}
  return ataxiaTemp.mnemPriest
end

-- Our mana in percent as the game shows it, or nil: a blackout and recklessness (told, or only predicted: basher/018) hide it. The payload first:
-- ataxia.vitals can be one prompt old.
local function seen()
  local a, v, g = ataxia.afflictions, ataxia.vitals, gmcp and gmcp.Char and gmcp.Char.Vitals
  if type(a) == "table" and (a.recklessness or a.blackout) or ataxia_healthHidden and ataxia_healthHidden() then return nil end
  local mp, max = tonumber(g and g.mp) or tonumber(v and v.mp), tonumber(g and g.maxmp) or tonumber(v and v.maxmp)
  if not mp or not max or max <= 0 then return nil end
  local hp = tonumber(g and g.hp) or tonumber(v and v.hp)
  if mp <= 0 and (not hp or hp <= 0) then return nil end
  return math.max(0, math.min(100, mp * 100 / max))
end
-- The mana that the rules read: hidden, it is the last one seen for HIDE_KEEP s. Without it an affliction opened the door that the wait held shut, and
-- took the reason to leave him away at 47% mana (the second review of v4.7.849). Longer than that (Bravado) nothing here can judge.
function P.mana()
  local mp, T = seen(), mem()
  if mp then return mp end
  local age = T.lastAt and now() - T.lastAt
  return age and age >= 0 and age <= HIDE_KEEP and T.last or nil
end

-- Our real health in percent. A blackout shows 0: not known, and then it is no reason of its own.
local function health(kind)
  local hp = tonumber(ataxiaBasher_safeHpp and ataxiaBasher_safeHpp(kind or "health")) or tonumber(ataxia.vitals and ataxia.vitals.hpp) or 100
  return hp > 0 and hp or 100
end

function P.isHim(name)
  if type(name) ~= "string" then return false end
  local low = name:lower()
  for _, n in ipairs(NAMES) do if low:find(n, 1, true) then return true end end
  return false
end

function P.here()
  if not inTower() then return false end
  for _, name in pairs((ataxia and ataxia.denizensHere) or {}) do
    if P.isHim(name) and not (ataxiaBasher_isOwnDenizen and ataxiaBasher_isOwnDenizen(name)) then return true end
  end
  local at = tonumber(mem().bornAt) -- his line comes before the room's list: his first blow comes within 0.3 s
  return at ~= nil and now() - at >= 0 and now() - at < 1 and mem().bornRoom == (M.map and M.map.current)
end

-- Can he come in this ripple? His affix is on, or we saw him in it. nil: not known (after a restart, or before the first WADE STATUS of a ripple).
function P.may()
  -- A guessed leave (three SURVEYs with no answer, basher/001) is no proof: the line and the order of the sips stay, as the potash line does.
  if not inTower() and not (ataxiaTemp and ataxiaTemp.mnemLeaveGuess) then return false, "not in the tower" end
  if P.here() then mem().ripple = rippleNo() end
  for _, a in ipairs(AFFIXES) do
    if M.runHasAffix and M.runHasAffix(a) then return true, a end
  end
  if mem().ripple == rippleNo() and rippleNo() > 0 then return true, "a corrupted priest came in this ripple" end
  if next((ataxiaTemp and ataxiaTemp.mnemAffixes) or {}) == nil then return nil, "this ripple's affixes are not known yet" end
  return false, "no affix that calls priests"
end

local function savant()
  local held = M._heldBoons and M._heldBoons()
  return type(held) == "table" and held["Savant"] and true or false
end
function P.floor() return KILL + (savant() and SAVANT or FOCUS) + SPARE end

-- The player's own line of the game's curing: his word to LEVI, else what he typed or CURING STATUS showed (settings.sipping.manaSeen), else the game's.
local function sipSet()
  local set = ataxia.settings
  if type(set) ~= "table" then return nil end
  if type(set.sipping) ~= "table" then set.sipping = {} end
  return set.sipping
end
function P.known()
  local sip = ataxia.settings and ataxia.settings.sipping
  return tonumber(sip and type(sip.chosen) == "table" and sip.chosen.manathreshold) or tonumber(sip and sip.manaSeen)
end
function P.normal() return P.known() or NORMAL end

-- WHAT THE GAME HOLDS: its own row outranks our note (AGENTS.md, "The game line is the authority"). Two saved notes, on the disk BEFORE the order goes out,
-- because a crash of the client would leave the raised line in the game with nobody who knows it:
--   ataxia.priestFloor  the line that stands in the game while ours is raised (nil: not raised);
--   ataxia.priestOwed   the raised line whose order back no row of the game has confirmed. Without it a 56 or 65 in the game is the player's own.
local function save() if ataxia_saveSettings then pcall(ataxia_saveSettings, false, { keepNdb = true }) end end
local function ours(n) return n == KILL + FOCUS + SPARE or n == KILL + SAVANT + SPARE end -- the lines that P.floor can give
local function order(line, raised, was, atLogin)
  ataxia.priestFloor, ataxia.priestOwed = raised and line or nil, not raised and was or nil
  mem().sentAt = now()
  if not atLogin then save() end
  ataxiaTemp.statusSendingOurs = true -- basher/018 reads each command that goes out: this one is not the player's
  pcall(send, "curing manathreshold " .. line, false)
  ataxiaTemp.statusSendingOurs = nil
end

-- `curing manathreshold N` went out and nobody of ours sent it (basher/018 ataxia_hiddenHpSent; ataxiaTemp.statusSendingOurs marks order() here,
-- setNormalSip and `levi setup sipping`): the player's word. On the disk at once: a crash of the client would give him an older number back.
-- `seq` (P.statusRow: `asked`): basher/018's count of what was sent. A block that was asked for before his word shows an older line.
function P.typed(n, seq)
  local sip = sipSet()
  if not sip or not n or n > 100 then return false end
  mem().typedSeq = seq
  local raised, known = ataxia.priestFloor ~= nil, P.known()
  if raised then ataxia.priestFloor = n end -- it stands in the game now, and P.sync puts ours over it
  sip.manaSeen, ataxia.priestOwed = n, nil
  if type(sip.chosen) == "table" and sip.chosen.manathreshold ~= n then sip.chosen.manathreshold = nil end -- his newer word
  if known ~= n then save() end
  if raised and (P.line()) ~= n and M.echo then
    M.echo("Your mana line " .. n .. "% is kept for later: while corrupted priests can come the curing holds " .. (P.line()) .. "%.")
  end
  return true
end

-- basher/018 (CURING STATUS): "Will use mana above:       45% mana".
function P.statusRow(pct, asked)
  pct = tonumber(pct)
  local sip, T = sipSet(), mem()
  if not pct or not sip then return false end
  if asked and T.typedSeq and T.typedSeq > asked then return false end -- he typed a number after that ask
  -- The answer to P.sync's own ask: the line that stood there before ours, also when it is 56 as well. Only that answer: after a lost link the next one shows
  -- ours. And not a 56 or 65 while our order back was still owed: that is an old one of ours. Nor one that comes later than ROW_GAP after the ask: the answer may
  -- be lost, and then this is the next block, which shows ours (v4.7.853).
  local first = T.before
  if first and asked == first.seq then
    T.before = nil
    local late = now() - (first.at or 0) > ROW_GAP
    if not ((first.owed or late) and ours(pct)) then sip.manaSeen = pct; save() end
    -- The wade ended before the answer, and the game's own number went back: now his is known.
    if not ataxia.priestFloor and P.normal() ~= NORMAL then order(P.normal(), false, ataxia.priestOwed) end
    return false
  end
  local since = T.sentAt and now() - T.sentAt
  local fresh = since and since >= 0 and since < ROW_GAP -- the block can be older than our order
  local floor, owed = ataxia.priestFloor, ataxia.priestOwed
  if floor then
    if pct == floor then return false end
    if fresh then return false end
    ataxia.priestFloor = pct -- ours is not in the game (lost, or changed elsewhere): P.sync sends it again
    if ataxia_decision then ataxia_decision("curing", "mana line lost", "the game holds " .. pct .. "%, not our " .. floor .. "%: it goes again") end
    if not P.known() and not ours(pct) then sip.manaSeen = pct end
    return false
  end
  if owed and (pct == owed or ours(pct)) and pct ~= P.normal() then -- `ours`: with two orders lost the older one stands
    if fresh then return false end
    order(P.normal(), false, owed)
    if M.echo then M.echo("The curing still had our raised mana line (" .. pct .. "%): back to " .. P.normal() .. "%.") end
    return false
  end
  ataxia.priestOwed = nil -- the order back arrived
  sip.manaSeen = pct
  return true
end
-- What the game should hold now (misc_scripts/004 ataxia_sipLine).
-- A corrupted priest can come, or the affixes are not known yet and our line is up (a restart in the middle of a ripple, the moment after GO!): as it is.
-- For everybody who spends mana (basher/002 ataxia_manaKeep, 024), so that the server's line and ours never differ.
function P.holds()
  local may = P.may()
  if may == nil then may = ataxia.priestFloor ~= nil end
  return may
end
function P.line()
  local may = P.holds()
  return may and math.max(P.floor(), P.normal()) or P.normal(), may
end

-- Sends the line when it differs from what the game holds. True when it sent.
function P.sync()
  local line, raised = P.line()
  local was, known = ataxia.priestFloor, P.known()
  if ataxia.retardation or not raised and was == nil or raised and was == line then return false end
  -- His own line is not known: ask first. The game answers in order, so the row is the one from before our order.
  if raised and was == nil and not known and ataxia_askCuringStatus and ataxia_askCuringStatus() then
    mem().before = { seq = ataxiaTemp.statusSeq, owed = ataxia.priestOwed ~= nil, at = now() }
  end
  order(line, raised, was)
  if ataxia_decision then
    ataxia_decision("curing", "mana line " .. line .. "%", raised and "a corrupted priest kills at once under half mana: CLOT and FOCUS stop there"
      or "no corrupted priest can come: your own line again")
  end
  if raised and not was and M.echo and not (M._quiet and M._quiet()) then
    M.echo("<red>Corrupted priests<reset>: under half mana his blow kills at once. The curing spends no mana under " .. line .. "%"
      .. (savant() and " (Savant: each FOCUS costs 10%)" or "") .. ", and we leave him near half."
      .. (ataxiaBasher_bravado and ataxiaBasher_bravado() and " <red>Bravado hides our mana: here LEVI cannot see when it is low.<reset>" or ""))
  elseif not raised and not known and M.echo then
    M.echo("The curing spends mana down to " .. line .. "% again, the game's own number: yours was not known. Another: <yellow>levi setup sipping manathreshold <n><reset>.")
  end
  return true
end

-- levilogin (misc_scripts/004): whether the last order arrived is not known, so the line of now goes once more.
function P.atLogin()
  local was = ataxia.priestFloor
  if not was then
    if not ataxia.priestOwed then return false end
    order(P.normal(), false, ataxia.priestOwed, true)
    return true
  end
  local line, raised = P.line()
  order(line, raised, was, true)
  return true
end

-- MANA FIRST at the elixirs, while it is low and he can come. Under KILL it goes before any health: his next blow kills at full health too.
function P.sipFirst()
  if not (Algedonic and Algedonic.sipMana and Algedonic.sipWanted) or ataxia.retardation then return false end -- a slow owns the curing
  local T, may, mp = mem(), P.may(), P.mana()
  local was, want = T.first == true, false
  if may and mp then
    local hp = health()
    want = mp <= KILL + (was and 5 or 2) or mp < (was and FIRST_OFF or FIRST_ON) and hp >= (was and HEALTH_OFF or HEALTH_ON)
  elseif may and not mp then
    want = was
  end
  if Algedonic.sipWanted(want, was) then
    local sent, first = Algedonic.sipMana("corrupted priest", want)
    if sent and ataxia_decision then
      ataxia_decision("curing", first .. " first", first == "mana" and string.format("mana %d%%: under half a corrupted priest's blow kills", mp or 0)
        or "mana is far enough over half again")
    end
  end
  T.first = want
  return want
end

-- OUR LIFE WHILE HE IS HERE (basher/016): the points of mana above KILL, ten for one, or nil when mana does not decide. 60% mana or more: 100.
-- Without him, but with his affix on and denizens to kill: a kill calls him in about half of the cases and he strikes within 0.3 s, so at half mana
-- we leave them alone too (30 at 50% mana).
function P.life()
  if not inTower() then return nil end
  local here = P.here()
  local zero = KILL
  if not here then
    if P.may() ~= true or not (M._roomHasDenizens and M._roomHasDenizens()) or P.stuck() then return nil end
    zero = KILL - 3
  end
  local mp = P.mana()
  if not mp then return nil end
  return math.max(1, math.min(100, math.floor((mp - zero) * PER_POINT)))
end

-- MANA THAT DOES NOT RISE IS NO REASON TO KEEP AWAY FROM A ROOM WITHOUT HIM (v4.7.849). No mana elixir, or manaleech: the wait let go, we went back in at the
-- same 50%, and the first prompt sent us out again, for ever; and with no way out the last stand held our attacks 30 s of every 30.5 at full health
-- (simulated, the third review). So then only he himself is a reason to leave. P.tick keeps the clock: an elixir or a potash that works moves it on.
function P.stuck()
  local r = mem().rise
  return r ~= nil and now() - r.at >= NO_RISE
end
local function noteRise(mp)
  local T = mem()
  if mp >= BAR then T.rise = nil return end
  local r = T.rise
  if not r or r.ripple ~= rippleNo() or r.at > now() then T.rise = { at = now(), last = mp, ripple = rippleNo() } return end
  if mp - r.last >= RISE then r.at = now() end
  r.last = mp
end

-- Is our mana the reason to leave him, and not our health? Then a step out and no tumble of 4 s (009 S._priestStepFirst).
function P.near()
  if not P.here() then return false end
  local life = P.life()
  return life ~= nil and life < 60 and life <= health()
end
-- Does his next blow kill? True and why (009 S._lethalHit).
-- `margin`: points over KILL, else 3 (what one blow or one FOCUS can take before it).
function P.kills(margin)
  if not P.here() then return false end
  local mp = P.mana()
  if not mp or mp > KILL + (margin or 3) then return false end
  return true, string.format("a corrupted priest is here and our mana is %d%%: under half his blow kills at any health", math.floor(mp))
end
function P.words()
  local life = P.life()
  if not life or life >= 100 or life >= health("blows") then return "" end -- the number beside the words is our real health
  return string.format(" (that is our MANA, %d%%: under half a corrupted priest kills at any health)", math.floor(P.mana() or 0))
end

-- A WAIT FOR MANA before we go where he can be: true, our mana and the bar. Bounded: STALL s without a rise, or LONGEST s, and it lets go for that room
-- (no elixir, manaleech); each new arrival in it is a new wait, because a hit and run heals in the same room every cycle. Its own clock: 008
-- M._manaHoldWaits is Haemophiliac's. `peek`: no clock moves.
function P.waits(peek)
  local may = P.may()
  local T = mem()
  local mp = may and (P.mana() or T.wait and not T.wait.free and T.wait.best) or nil -- hidden for long: a wait that runs goes on to its bound
  if not mp or mp >= BAR then
    if not peek then T.wait = nil end
    return false
  end
  local t, room, w = now(), M.map and M.map.current, T.wait
  if not w or w.room ~= room or w.ripple ~= rippleNo() or (tonumber(ataxiaTemp.mnemRoomEnteredAt) or 0) > w.since then
    if peek then return true, math.floor(mp), BAR end
    w = { room = room, ripple = rippleNo(), since = t, at = t, best = mp }
    T.wait = w
  end
  if w.free then return false end
  if mp > w.best then w.best, w.at = mp, t end
  if t - w.at < STALL and t - w.since < LONGEST then return true, math.floor(mp), BAR end
  w.free = true
  if t - w.at >= STALL and T.rise then T.rise.at = t - NO_RISE end -- the same verdict for P.life: else the first prompt in there sends us out again
  if ataxia_decision then
    ataxia_decision("swarm", "no longer wait for mana", string.format("%d%% of %d%% after %.0f s: it does not rise", math.floor(mp), BAR, t - w.since))
  end
  return false
end

-- THE MANA THAT A MONK'S TRANSMUTE LEAVES WHERE NO DENIZEN IS (basher/002 ataxiaBasher_monkTransmute, v4.7.859), in percent, and the health under which that
-- does not hold: one down to P.floor made the wait above begin. One FOCUS more than BAR, for the server spends between our looks. nil: no priest can come, or
-- a denizen is here: in a fight P.floor alone counts.
function P.restKeep()
  if not P.holds() or M._roomHasDenizens and M._roomHasDenizens() then return nil end
  return BAR + FOCUS, HEALTH_ON
end

-- His own line ("Blinding light flashes across your vision ..."): trigger mnemosyne/176.
function P.onBorn()
  local T = mem()
  T.bornAt, T.bornRoom, T.ripple = now(), M.map and M.map.current, rippleNo()
  P.tick()
end

-- The killing blow ("... and you are wiped from Creation."): trigger mnemosyne/177. What to say.
function P.onAbsolved()
  local mp = tonumber(mem().last)
  mp = mp and math.floor(mp)
  if ataxia_decision then
    ataxia_decision("swarm", "killed by the corrupted priest's prayer", mp and string.format("our mana was %d%%", mp) or "our mana was not known")
  end
  return "<red>The corrupted priest's prayer kills at once while mana is under half<reset>" .. (mp and string.format(" (ours was %d%%).", mp) or ".")
end

function P.tick()
  if not (ataxia and ataxia.settings) then return end
  if not inTower() then
    if ataxia.priestFloor or mem().first then P.sync(); P.sipFirst() end
    return
  end
  local mp, T = seen(), mem()
  if mp then T.last, T.lastAt = mp, now(); noteRise(mp) end
  P.sync()
  P.sipFirst()
end

ataxiaTemp = ataxiaTemp or {}
if ataxiaTemp.mnemPriestHandler then pcall(killAnonymousEventHandler, ataxiaTemp.mnemPriestHandler) end
if registerAnonymousEventHandler then
  ataxiaTemp.mnemPriestHandler = registerAnonymousEventHandler("gmcp.Char.Vitals", function() M.priest.tick() end)
end
