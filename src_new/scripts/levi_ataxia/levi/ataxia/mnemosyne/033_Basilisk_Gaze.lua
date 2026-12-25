--[[mudlet
type: script
name: Basilisk Gaze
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
    THE SHADOWY BASILISK TURNS US TO STONE AT ANY HEALTH (v4.7.853).

    OURS, 2026-12-09 13:56:37, ripple 31: "you've been turned to stone" and slain in the same millisecond, at 87% health or more, 12.6 s after he came. The same
    line about other players stands in our records four times. The rule behind it is NOT KNOWN. It is not the Sentinel's PETRIFY (kb/classes/sentinel.md): that one
    kills nobody by itself, and the afflictions at our death do not fit it. What fits our one case best is the number of MIND afflictions that stood together, of
    any source: FIVE at the kill, and at most three at the 32 other attacks of his that two death texts show line by line. The evidence, the candidates that are
    refuted and the ones that are left: kb/mechanics/denizen-instant-kills.md.

    So this is a PRECAUTION: with him here and LINE of them on us we leave as before a lock (009 S._leaveStage, S._maybeLockRetreat: at any health, a step and not a
    tumble, twice for each room, counted apart from the locks). It also fires in a fight that we win: four stood between his attacks at five moments of the first fight
    of that text. The fourth, fifth and sixth came together 2.13 s before the kill, one beat of his, so the step must go at once: FITNESS (2.8 s of balance, which
    held it then) waits (G.holds), but not when two pieces of a lock stand, nor when the retreat was refused in this room in the last HOLD_NO s.
    THE WAY BACK waits for the mind (G.waits): the hunting profile parks those afflictions, so "cured" did not count them, and the first cut went back in to him
    after 3 s with the same four on us. BACK or more of them hold every way back in: by the door, and the landing of a hover over his room. His room is noted at every
    way out of 009 (G.mark), so it does not matter which rule took us out. The Magi kite (018) has its own ways out and is not covered. Such an affliction stands 0.2 s (median; 90% are gone after 1.6 s, OURS, 851 cures in 12 raw
    records of 2026-12-21 to 24), so the wait is short; the stall release of 009 bounds it.
    Where the retreat cannot go, everything is as it was before this file: the hit and run steps out.
]]--

ataxia.mnemosyne = ataxia.mnemosyne or {}
local M = ataxia.mnemosyne
M.gaze = M.gaze or {}
local G = M.gaze

local KIND = "shadowy basilisk"
local LINE = 4
local HOLD_NO = 3 -- s: the refusal is said again on each prompt, so an older one is over
local BACK, BACK_MAX = 2, 120 -- so many on us, and we do not go back in to him; s: how long the note of his room stands (as S.LOCK_RETURN_MAX)
-- What FOCUS cures (ataxia/013), and the four of the mind that it does not. Impatience is what his gaze gives each time.
local MIND = { "agoraphobia", "claustrophobia", "confusion", "dementia", "depression", "dizziness", "epilepsy", "hallucinations", "hypochondria", "impatience",
  "loneliness", "lovers", "masochism", "pacified", "paranoia", "peace", "recklessness", "shadowmadness", "shyness", "stupidity", "stuttering", "vertigo" }
local IS_MIND = {}
for _, aff in ipairs(MIND) do IS_MIND[aff] = true end
function G.isMind(aff) return IS_MIND[aff] == true end

local function now() return (getEpoch and getEpoch()) or os.time() end
local function rippleNo() return (M.run and tonumber(M.run.ripple)) or 0 end

-- The ids of those of his kind who stand here: a table, empty with none.
local function hisIds()
  local own, ids = ataxiaBasher_isOwnDenizen, {}
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return ids end
  for id, name in pairs((ataxia and ataxia.denizensHere) or {}) do
    if type(name) == "string" and name:lower():find(KIND, 1, true) and not (own and own(name)) then ids[tostring(id)] = true end
  end
  return ids
end
function G.here() return next(hisIds()) ~= nil end

-- The mind afflictions on us now: how many, and which. `curable`: without a boon's permanent ones.
function G.count(curable)
  local a, on = (ataxia and ataxia.afflictions) or {}, {}
  for _, aff in ipairs(MIND) do
    if a[aff] and a[aff] ~= 0 and not (curable and ataxia_permanentAff and ataxia_permanentAff(aff) ~= nil) then on[#on + 1] = aff end
  end
  return #on, on
end

-- True and the words for it when he is here and LINE of them stand. Side-effect-free.
function G.risk()
  if not G.here() then return false end
  local n, on = G.count()
  if n < LINE then return false end
  return true, "THE BASILISK'S GAZE (" .. n .. " afflictions of the mind: " .. table.concat(on, " ") .. ")"
end

-- Does FITNESS wait for the step out? Only while that step can go: our tactics run, no piece of a lock stands with a second one, and the retreat was not refused here
-- a moment ago (009 S._maybeLockRetreat stamps ataxiaTemp.mnemGazeNo).
function G.holds()
  if not G.risk() then return false end
  local S, no = M.swarm, ataxiaTemp and ataxiaTemp.mnemGazeNo
  if not (S and S._enabled and S._enabled()) or (S._lockStage and (S._lockStage()) >= 1) then return false end
  return not (type(no) == "table" and no.room == (M.map and M.map.current) and now() - (tonumber(no.at) or 0) <= HOLD_NO)
end

-- HIS ROOM, noted as we leave it by any rule of 009 (009 S._noteRetreat, and the hover, which never leaves the room's number). Left without him: an older note of it goes.
-- His death takes his id off it (009 S._leftSlain).
function G.mark(room)
  if room == nil then return end
  ataxiaTemp = ataxiaTemp or {}
  local ids, n = hisIds(), ataxiaTemp.mnemGazeRoom
  if next(ids) ~= nil then
    ataxiaTemp.mnemGazeRoom = { room = room, at = now(), ripple = rippleNo(), ids = ids }
  elseif type(n) == "table" and n.room == room then
    ataxiaTemp.mnemGazeRoom = nil
  end
end

-- Is he in the room that we came out of, and not with us? In that room itself only from the air: the sky keeps the room's number, with an empty list.
function G.behind()
  local n, cur, S = ataxiaTemp and ataxiaTemp.mnemGazeRoom, M.map and M.map.current, M.swarm
  if type(n) ~= "table" or cur == nil or n.ripple ~= rippleNo() or now() - (tonumber(n.at) or 0) > BACK_MAX then return false end
  local up = S ~= nil and S.state == "recovering" and not S.recoverGround
  if (n.room == cur) ~= up then return false end -- a hover over another room lands there, not beside him
  local here = hisIds()
  for id in pairs(n.ids) do if not here[id] then return true end end
  return false
end

-- Do our afflictions of the mind hold the way back in to him? How many, or nil. With one alone we go: he gives two with a gaze, and LINE is four.
function G.waits()
  if not G.behind() then return nil end
  local n = G.count(true)
  return n >= BACK and n or nil
end
