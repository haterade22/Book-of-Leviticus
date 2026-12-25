--[[mudlet
type: script
name: Rescues Now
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

-- THE RESCUES THAT DO NOT WAIT FOR A ROUND (2026-12-24, board q31; the first was the Blademaster's phoenix, v4.7.855).
--
-- The class round and its riders are built inside `ataxiaBasher_attack`, and that returns before it builds anything while an escape, the
-- swarm hold, a last stand, danger "wait", a flee or a pause owns the moment. Those begin when our health is low, so an order that only the
-- round sends is silent when we need it. OURS, 12 raw wade records of 2026-12-21 to 12-24: our health fell to 35% or less 59 times, and in 49
-- of them no round went out; in 12 of the 16 deaths we had 1.3 to 6.6 s between 35% and the end (one reader, UNCHECKED).
--
-- So each order here is asked on each vitals reading and each prompt (genrunning/004), before every hold, and goes out directly, beside the
-- queue: no `cq all` and no addclear, so the step out or the shield that waits there stays. The rules for a new one, from the review of the
-- phoenix (docs/reviews/rca-phoenix-behind-the-holds-2026-12-24.md):
--   1. Nothing that the game must refuse now: it puts a refused command into a queue, and ten entries fill them all. An order that needs balance or
--      equilibrium asks ataxiaBasher_queueRested.
--   2. A gap between two tries, a longer one off balance.
--   3. In aeon one command a turn, for the second replaces the first (one class has one heal here, and the cards wait).
--   4. Not while the player has paused the whole system.
-- An ability that costs balance or equilibrium does not belong here: it would take them from the way out.

ataxiaBasher = ataxiaBasher or {}
ataxiaTemp = ataxiaTemp or {}

-- What holds our body, or nil: the game refuses an ability that says "Useable entangled: No, Useable paralysed: No" (ABADMIN).
local HELD = { "webbed", "entangled", "transfixation", "impaled", "constricted", "snared", "roped", "paralysis", "sleeping", "deepsleep",
  "unconsciousness", "stun" }
function ataxiaBasher_bodyHeld()
  local a = ataxia and ataxia.afflictions or {}
  for _, k in ipairs(HELD) do if a[k] then return k end end
  return nil
end

-- True when balance and equilibrium are up and our body is free, and have been for RESTED s. The game runs what waits in its queue in the moment that
-- they are back, and GMCP says "up" before that command has taken them (OURS, 2026-12-22 16:42:45: bal=1 at .467, the queue ran at .470, eq=0 at .566).
-- So an order of ours in that moment is refused, or goes a second time. After RESTED s nothing waits there any more.
-- A TIMER ASKS AT THE END OF THE REST. In a quiet hold the game prints nothing, and the next reading is the next blow: free at 12:38:09.369 with 19% health, the
-- next line at 10.628, dead at 11.187 (OURS, 2026-12-23). A Monk's line is 70%, so there it matters most.
local RESTED = 0.5
local function restOver() -- one that rings after we were bound or off balance again finds no rest and sends nothing
  if ataxiaBasher.enabled then ataxiaBasher_rescuesNow() end
  if ataxia_satiationTick then ataxia_satiationTick() end -- misc_scripts/022, after the rescues
end
function ataxiaBasher_queueRested()
  if ataxiaBasher_eqBacks then ataxiaBasher_eqBacks() end -- basher/002 counts each time that the equilibrium comes back, and needs each reading too
  local v, T, now, busy = gmcp and gmcp.Char and gmcp.Char.Vitals or {}, ataxiaTemp, getEpoch(), ataxiaBasher_bodyHeld()
  if tostring(v.bal or "1") ~= "1" or tostring(v.eq or "1") ~= "1" then busy = busy or "off balance or equilibrium" end
  if busy then T.queueFreeAt = nil; return false, busy end
  if not T.queueFreeAt then T.queueFreeAt = now; tempTimer(RESTED + 0.05, restOver) end
  if now - T.queueFreeAt < RESTED then return false, "we have just come free: what waits in the queue goes first" end
  return true
end

local HEAL_AGAIN = 10 -- s: a heal that repeats with no answer makes Maran wait once, not each time
function ataxiaBasher_rescuesNow()
  ataxiaBasher_queueRested() -- on each reading, so its clock starts when we come free and not when our health falls
  if ataxia_paused and ataxia_paused() then return false, "the system is paused" end
  local went, now = false, getEpoch()
  local function heal(order)
    if not (order and order()) then return end
    went = true
    if now - (tonumber(ataxiaTemp.rescueHealAt) or -math.huge) >= HEAL_AGAIN then ataxiaTemp.rescueHealAt = now end -- Maran waits for what it gives (010)
  end
  heal(ataxiaBasher_bmPhoenixNow)      -- Blademaster, basher/002
  heal(ataxiaBasher_dwThiNow)          -- Depthswalker, below
  heal(ataxiaBasher_monkTransmuteNow)  -- Monk, basher/002
  if ataxiaBasher_mnemLdeckRescue and ataxiaBasher_mnemLdeckRescue() then went = true end -- the cards Morimbuul and Maran, basher/010
  return went
end

-- The class that the game names, in lower case ("" before the first status).
function ataxiaBasher_classLower()
  return tostring(gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class or ""):lower()
end

-- INTONE THI (Depthswalker, Terminus; ABADMIN 2439): "This word will fully restore your health, mana, willpower and endurance", once every 8
-- hours, for word balance only. Nothing sent it before. It is a word that must be researched: not when AB TERMINUS came and did not show it. With no
-- list at all we try. The line is the phoenix's (25% in the tower, 10% elsewhere). What the game says when the 8 hours are not over is not captured,
-- so after THI_TRIES with no answer it rests for THI_REST s. Its answer is the intoning line (trigger depthswalker/009). The time of that line is saved
-- (ataxiaBasher.dwThiSpokenAt): a restart of Mudlet does not end the 8 hours.
local THI_GAP, THI_SLOW, THI_TRIES, THI_REST, THI_AGAIN = 1, 2, 5, 600, 8 * 3600
function ataxiaBasher_dwThiNow()
  if ataxiaBasher_classLower() ~= "depthswalker" then return false, "no Depthswalker" end
  local dw, T, now = ataxiaTables and ataxiaTables.depthswalker, ataxiaTemp, getEpoch()
  local words = dw and dw.abilities
  if not dw or words and next(words) and not words.thi then return false, "AB TERMINUS did not show the word thi" end
  local hpp = ((ataxiaBasher_safeHpp and ataxiaBasher_safeHpp("health")) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.hpp)) or 0
  local line = ataxiaBasher_bmPhoenixLine and ataxiaBasher_bmPhoenixLine() or 10
  if hpp <= 0 or hpp > line then return false, "not due" end
  if now - (tonumber(ataxiaBasher.dwThiSpokenAt) or -math.huge) < THI_AGAIN then return false, "spoken less than 8 hours ago" end
  if dw.wordBal == false then return false, "the word balance is not up" end
  local held = ataxiaBasher_bodyHeld()
  if held then return false, held end
  local v = gmcp.Char.Vitals or {}
  local slow = ataxia.afflictions and ataxia.afflictions.aeon or tostring(v.bal or "1") ~= "1" or tostring(v.eq or "1") ~= "1"
  local age = now - (tonumber(T.dwThiAt) or -math.huge)
  local tries = age < THI_REST and tonumber(T.dwThiTries) or 0
  if age >= 0 and age < (slow and THI_SLOW or THI_GAP) then return false, "sent a moment ago" end
  if tries >= THI_TRIES then
    if tries == THI_TRIES and ataxiaBasher_dsAlert then ataxiaBasher_dsAlert("INTONE THI: no answer to " .. THI_TRIES .. " tries. Not again for 10 minutes.", "indian_red") end
    T.dwThiTries = THI_TRIES + 1 -- told once
    return false, "no answer"
  end
  T.dwThiAt, T.dwThiTries = now, tries + 1
  send("intone thi", false)
  if tries == 0 then
    if ataxiaBasher_dsAlert then ataxiaBasher_dsAlert("<indian_red>" .. hpp .. "% HP<reset> -- <cyan>INTONE THI<reset> (full heal, once in 8 hours).") end
    if ataxia_decision then ataxia_decision("basher", "intone thi", string.format("health %d%% is at or under the %d%% line", hpp, line)) end
  end
  return true
end

-- The word was spoken, by us or by hand (trigger depthswalker/009): not again for 8 hours, and the jump to full health is no recklessness (018).
function ataxiaBasher_dwThiSpoken()
  ataxiaTemp.dwThiTries, ataxiaBasher.dwThiSpokenAt = nil, getEpoch()
  if ataxia_fullHealSent then ataxia_fullHealSent() end
end
