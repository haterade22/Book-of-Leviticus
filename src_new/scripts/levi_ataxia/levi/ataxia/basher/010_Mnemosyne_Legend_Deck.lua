--[[mudlet
type: script
name: Mnemosyne Legend Deck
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

-------------------------------------------------------------------------------
--                  MNEMOSYNE LEGEND DECK AUTO-DRAW (v4.7.165)               --
--                                                                           --
--  Condition-driven card layer for the basher, gated to Mnemosyne. The      --
--  pre-existing ldeck automation was MOB-NAME driven (`ataxiaBasher.        --
--  ldeckRules` in genrunning/002 -- "3 mhun knights in the room -> maran")  --
--  which cannot work in the tower: the denizen roster is different every    --
--  ripple. This layer keys off STATE instead (hp, denizen count, bindings,  --
--  battlerage), so it works on any mob the tower throws at us.              --
--                                                                           --
--  The rules (user-specified):                                              --
--    Maran     -- hp <= 20%   (5000hp barrier on the room, 60s)             --
--    Seasone   -- hp <= 35%   (FOR ELIXIR: +10% health elixir, 5 min)       --
--    Morimbuul -- while bound (shrug off denizen ropes/bindings, 5 min)     --
--    Matic     -- 3+ denizens (next attack is a guaranteed high-end crit)   --
--    Covenant  -- when we can AFFORD the battlerage that cashes in the      --
--                 RECKLESSNESS it plants (Blademaster Headstrike / Magi     --
--                 Firefall, 25 rage)                                        --
--    Xylthus   -- same, for the STUN it plants (Runewarden Etch, 25 rage)   --
--                                                                           --
--  ECONOMY. These cards hold 2-3 charges and regenerate ONE PER HOUR, so    --
--  the charge count is the real limiter and every gate here is deliberately --
--  conservative: at most ONE card per round, a per-card minimum interval,   --
--  a hard `ldm.hasCharges` check, and skips when the effect is already up   --
--  (the denizen already carries the affliction, we are already barriered).  --
--                                                                           --
--  IN-FLIGHT REPLAY. The basher rebuilds its command every prompt with      --
--  `queue addclearfull`, which WIPES the queued line -- so stamping the     --
--  interval at build time would drop the draw from the very next rebuild,   --
--  before it ever executed (the v4.7.129 phantom-cooldown bug). The pick is --
--  therefore held PENDING and replayed verbatim until `ldm.onDraw` confirms --
--  it landed (or the ~4s window lapses).                                    --
--                                                                           --
--  Pure decision logic lives in `ataxiaBasher_mnemLdeckPick` (unit-tested   --
--  in tests/test_mnem_ldeck.lua); the glue that stamps and formats is       --
--  `ataxiaBasher_mnemLdeck`.                                                --
-------------------------------------------------------------------------------

ataxiaBasher = ataxiaBasher or {}
ataxiaTemp = ataxiaTemp or {}

-- User-tunable thresholds (persist with ataxiaBasher; `mnem cards ...`).
ataxiaBasher.mnemLdeck = ataxiaBasher.mnemLdeck or {}
do
  local c = ataxiaBasher.mnemLdeck
  if c.enabled == nil then c.enabled = true end
  c.maranAt   = tonumber(c.maranAt)   or 20  -- hp% for the barrier
  c.seasoneAt = tonumber(c.seasoneAt) or 35  -- hp% for the elixir boost
  c.maticAt   = tonumber(c.maticAt)   or 3   -- denizens for the guaranteed crit
  -- Mob-hp floor for the OFFENSIVE cards (Matic/Covenant/Xylthus): below this the
  -- mob dies before the card pays for itself. Defensive draws are never gated on it.
  c.conserveAt = tonumber(c.conserveAt) or 25
  -- OUT OF THE TOWER (2026-12-07, the card census, kb/items/cards.json): the same rows of this layer, outside
  -- Mnemosyne, card by card. All OFF at install (other players install the package): `bash cards <card> on`.
  if type(c.outside) ~= "table" then c.outside = {} end
  -- ICOSSE in the tower (2026-12-07): a reflection when a big blow comes and no bloodshield is ready. Its switch and
  -- the default: ataxiaBasher_icosseOn below.
end

-- The cards this layer may draw outside the tower, and only these (Maran and Morimbuul have their own
-- paths there: basher/001's emergency Maran, trigger 350's Morimbuul).
local OUTSIDE_CARDS = { Matic = "matic", Seasone = "seasone", Xylthus = "xylthus", Covenant = "covenant" }
function ataxiaBasher_mnemLdeckOutside(key)
  local word = OUTSIDE_CARDS[key]
  if not word then return false end
  local c = ataxiaBasher.mnemLdeck
  local o = c and type(c.outside) == "table" and c.outside or {}
  return o[word] == true
end

-- Bindings Morimbuul shrugs off. The user's rule named WEBBED; the card covers
-- "denizen ropes or bindings" generally and every one of these stops the basher
-- dead (they are all in the attack gate), so the whole family is in by default.
-- Narrow it by editing this table if a charge ever feels wasted.
ataxiaBasher.mnemLdeckBindings = ataxiaBasher.mnemLdeckBindings or {
  "webbed", "entangled", "transfixation", "constricted", "snared", "roped",
}

local function now()
  return getEpoch and getEpoch() or 0
end

-- Which battlerage attack cashes in a card-planted affliction, what it costs, and
-- whether it is off cooldown RIGHT NOW. Only classes whose rotation actually READS
-- the affliction are listed -- drawing Covenant as, say, Psion would plant
-- recklessness nothing can spend.
--   recklessness -> Blademaster Headstrike (001:776) / Magi Firefall (001:913)
--   stun         -> Runewarden Etch (002 RW_BR, needsAff {aeon, stun})
-- `ready` matters as much as the rage: a charge spent on an affliction we cannot
-- cash for another 20s is a charge thrown away, and these regenerate hourly.
local CARD_EXPLOIT = {
  Blademaster = { recklessness = { rage = 25, ready = function()
    return now() >= (ataxiaTemp.bmHeadstrikeReadyAt or 0)
  end } },
  Magi = { recklessness = { rage = 25, ready = function()
    return now() >= (ataxiaTemp.magiFirefallReadyAt or 0)
  end } },
  Runewarden = { stun = { rage = 25, ready = function()
    local at = (ataxiaTemp.rwBrAt or {}).etch
    return (not at) or (now() - at) >= 23 -- Etch cooldown (AB)
  end } },
}

-- key      = ldm.deck key (proper case -- charges live under it)
-- cmd      = draw command; "<t>" is substituted with the numeric denizen id
-- gap      = minimum seconds between draws of this card (>= the effect duration,
--            so a redraw only ever RENEWS something that has lapsed)
-- perRoom  = additionally at most once per room
local MNEM_CARDS = {
  { key = "Morimbuul", cmd = "ldeck draw morimbuul",          gap = 300 },
  { key = "Maran",     cmd = "ldeck draw maran",              gap = 65  },
  -- NOTE on the Seasone command shape: the variant is a BARE argument. The card's own
  -- help text reads "DRAW FOR ELIXIR or FOR POISON", which reads like syntax but is not --
  -- "ldeck draw seasone for elixir" is rejected with "You must draw that card for either
  -- ELIXIR or POISON." (live 2026-07-31). ldm.draw appends arguments bare for the same reason.
  { key = "Seasone",   cmd = "ldeck draw seasone elixir",     gap = 300 },
  -- Icosse (2026-12-07, the card census): a reflection eats one denizen attack. Only in the tower, only while
  -- ataxiaBasher_icosseOn, when ataxiaBasher_bloodshieldWanted (basher/001) names a big blow and no
  -- bloodshield is ready to block it.
  { key = "Icosse",    cmd = "ldeck draw icosse",             gap = 60  },
  { key = "Matic",     cmd = "ldeck draw matic",              gap = 45, perRoom = true },
  -- `stampAff` records the affliction ON CONFIRMATION (see the confirm handler).
  -- Covenant has none: it lands charm OR recklessness 50/50 and BOTH game lines are
  -- already captured in BR_AFFS, so the real trigger records the truth. Xylthus's
  -- bind line is not captured yet, hence the stamp. Live capture wanted.
  { key = "Covenant",  cmd = "ldeck draw covenant <t>",       gap = 45, aff = "recklessness" },
  { key = "Xylthus",   cmd = "ldeck draw xylthus <t>",        gap = 45, aff = "stun", stampAff = "stun" },
}

local PENDING_WINDOW = 4 -- seconds a queued-but-unconfirmed draw is replayed
-- ONE DRAW, THEN ITS ANSWER (v4.7.789, the review). The replay went at each prompt: four sends in 0.41 s, and a second Xylthus ran 0.15 s
-- after the first, two charges for one bind (OURS, 2026-12-21 11:48:38 and 11:47:51). The answers came 0.01 to 0.46 s after the send.
local DRAW_ANSWER = 1 -- seconds: no round goes behind a draw that was sent, for this long or until its answer

local function charges(key)
  -- 0 when the deck module isn't loaded: unknown charges must never authorise a draw.
  return ldm and ldm.getCharges and ldm.getCharges(key) or 0
end

-- WE ASK THE GAME FOR THE COUNTS (v4.7.789; the user, 2026-12-21: "Ensure that we are using our legend deck cards on cooldown and
-- when we need them."). A draw takes a charge off our count, the count is saved, and only LDECK LIST puts one back. Nobody sent it, so
-- a card that we once spent stood at 0 for good while the game had it full: our code drew no card in the record (from 09:46) before the player's
-- own LDECK LIST at 11:47:49 (OURS; kb/raw/live/2026-12-21_splendour-cards-mantle.txt). LDECK LIST costs no balance and no equilibrium.
-- Asked at the first round and at each ripple in the tower: when no list came this session, or when the last one is LDECK_FRESH s old
-- and a card of ours is not full (a charge comes back each hour). LDECK_ASKS with no answer: no more asks this session.
local LDECK_FRESH, LDECK_RETRY, LDECK_ASKS = 600, 60, 3
local LDECK_LATER, LDECK_LATER_MAX = 3, 5 -- seconds, tries: our ask waits while another hidden answer comes in
local TOWER_DECK = { "Maran", "Seasone", "Morimbuul", "Icosse", "Matic", "Covenant", "Xylthus" }
if ataxiaTemp.ldeckRetry then pcall(killTimer, ataxiaTemp.ldeckRetry); ataxiaTemp.ldeckRetry = nil end -- a reload
function ataxiaBasher_ldeckAsk(tries)
  local cfg = ataxiaBasher.mnemLdeck or {}
  if not cfg.enabled or not ataxiaBasher.inMnemosyne or not (ldm and ldm.deck and ldm.state) then return false end
  local affs = (ataxia and ataxia.afflictions) or {}
  if affs.aeon or affs.retardation then return false end -- each command counts then: a cure goes first
  local t, last = now(), tonumber(ataxiaTemp.ldeckListAt)
  if t - (tonumber(ataxiaTemp.ldeckAskAt) or -math.huge) < LDECK_RETRY then return false end
  if (tonumber(ataxiaTemp.ldeckAsks) or 0) >= LDECK_ASKS then return false end
  if last then
    if t - last < LDECK_FRESH then return false end
    local function low(key)
      local d = ldm.deck[key]
      return d ~= nil and (tonumber(d.charges) or 0) < (tonumber(d.max_charges) or 0)
    end
    local any = low("Boulder") or low("Alcibiades") -- the jokers of basher/019
    for _, key in ipairs(TOWER_DECK) do any = any or low(key) end
    if not any then return false end
  end
  -- ELIXSUM's rows are awaited (mnemosyne/029 at the same ripple line, or `levi supplies`): two hidden lists with a pager each would mix.
  if ataxiaTemp.cureAsk or ataxiaTemp.supplies then
    tries = tonumber(tries) or 0
    if tempTimer and not ataxiaTemp.ldeckRetry and tries < LDECK_LATER_MAX then
      ataxiaTemp.ldeckRetry = tempTimer(LDECK_LATER, function()
        ataxiaTemp.ldeckRetry = nil
        ataxiaBasher_ldeckAsk(tries + 1)
      end)
    end
    return false
  end
  ataxiaTemp.ldeckAskAt, ataxiaTemp.ldeckAsks = t, (tonumber(ataxiaTemp.ldeckAsks) or 0) + 1
  -- legend_deck/003: the answer to THIS send is hidden, and one line says what came back. An LDECK LIST that the player types
  -- ends the hiding (the input hook there; `asking` tells our send from theirs).
  ldm.state.quietAt, ldm.state.asking = t, true
  send("ldeck list", false)
  ldm.state.asking = nil
  return true
end

-- The list came (legend_deck/003 ldm.deckStop). `quiet`: our own ask.
function ataxiaBasher_ldeckListed(quiet)
  ataxiaTemp.ldeckListAt, ataxiaTemp.ldeckAsks = now(), nil
  if not quiet or not ataxiaBasher_dsAlert then return end
  local out = {}
  for _, key in ipairs(TOWER_DECK) do
    local d = ldm.deck[key]
    if d and (ataxiaTemp.ldeckListed or {})[key] then out[#out + 1] = key .. " " .. tostring(d.charges) .. "/" .. tostring(d.max_charges) end
  end
  if #out > 0 then ataxiaBasher_dsAlert("legend deck: " .. table.concat(out, ", "), "NavajoWhite") end
end

-- MATIC BEFORE THE DOOR (v4.7.789; the user, 2026-12-21, who drew it by hand next door: "I just used matic to clear a room faster with
-- 4 denizens"). The draw costs balance (1.2 s twice and 2.5 s once, OURS that day), and in the room we pay it under their attacks. The
-- defence `maticlegend` waits 60 s for our next attack (9 s later there: one CLAW, 56,706 damage, dead). So when the explorer's glance
-- says that a crowd stands behind the door, the card goes first. `n`: the glance's count (mnemosyne/008 M.denizensAhead).
-- True while the step waits for the card, DOOR_CARD_WAIT s at most: with no answer the step goes, and the card keeps its 45 s.
-- Only a Matic that LDECK LIST showed this session: ldm.initDeck seeds a card that the player does not own at its max.
local DOOR_CARD_WAIT = 3
function ataxiaBasher_ldeckBeforeDoor(n)
  local cfg = ataxiaBasher.mnemLdeck or {}
  if not cfg.enabled or not ataxiaBasher.inMnemosyne then return false end
  if ataxia.defences and ataxia.defences.maticlegend then return false end
  local t, p = now(), ataxiaTemp.mnemLdeckPending
  if p and t - (tonumber(p.at) or 0) >= PENDING_WINDOW then -- no round ran to end it (an empty room): it must not stop this card
    ataxiaBasher_mnemLdeckLapse(p.key)
    p = nil
  end
  if p then return p.door == true and t - (tonumber(p.at) or 0) < DOOR_CARD_WAIT end
  if (tonumber(n) or 0) < (tonumber(cfg.maticAt) or 3) or charges("Matic") <= 0 then return false end
  if not (ataxiaTemp.ldeckListed and ataxiaTemp.ldeckListed.Matic) then return false end
  if t - (tonumber((ataxiaTemp.mnemLdeckAt or {}).Matic) or -math.huge) < 45 then return false end
  -- `sent`: the round's replay (4 s) and the confirmation read the record as one that went out.
  ataxiaTemp.mnemLdeckPending = { key = "Matic", cmd = "ldeck draw matic", at = t, sent = true, sentAt = t, freeSent = true, door = true }
  if ataxiaBasher_dsAlert then ataxiaBasher_dsAlert("ldeck draw Matic: " .. n .. " denizens behind the door", "gold") end
  send("queue add freestand ldeck draw matic")
  return true
end

-- ICOSSE's switch: `bash cards icosse on|off`. Never set: on for the maintainer (the ask of 2026-12-21, above), off for everybody else.
function ataxiaBasher_icosseOn()
  local on = ataxiaBasher.mnemLdeck and ataxiaBasher.mnemLdeck.icosse
  if on == nil then return ataxia_isMaintainer ~= nil and ataxia_isMaintainer() == true end
  return on == true
end

local function hpp()
  -- The health the safeties read: the estimate while recklessness hides it (basher/018, 2026-12-04).
  -- "blows": the cards give health or stop blows, so mana near half by a corrupted priest's affix draws none (basher/016, v4.7.849).
  local v = (ataxiaBasher_safeHpp and ataxiaBasher_safeHpp("blows")) or (ataxia and ataxia.vitals and tonumber(ataxia.vitals.hpp)) or 0
  -- 0 is the blackout/unknown reading the rest of the basher also distrusts.
  if v <= 0 then return nil end
  return v
end

local function className()
  local st = gmcp and gmcp.Char and gmcp.Char.Status
  local c = st and st.class
  if type(c) ~= "string" or c == "" then return nil end
  if c.title then c = c:title() else c = c:gsub("^%l", string.upper) end
  return (c:gsub(" Lady", ""):gsub(" Lord", ""))
end

local function denizenCount()
  if not ataxiaBasher.inMnemosyne then
    -- Outside the tower a room holds denizens that are no fight (a shopkeeper): count the ones on the
    -- area's target list, as the bloodshield does (basher/001).
    local list = ataxiaBasher.targetList and ataxiaBasher_areaKey and ataxiaBasher.targetList[ataxiaBasher_areaKey()]
    if not list then return 0 end
    local names = {}
    for k, v in pairs(list) do
      local nm = type(k) == "number" and v or k
      if type(nm) == "string" and nm ~= "keyword" then names[nm:lower()] = true end
    end
    local n = 0
    for _, name in pairs((ataxia and ataxia.denizensHere) or {}) do
      if type(name) == "string" and names[name:lower()] then n = n + 1 end
    end
    return n
  end
  local M = ataxia and ataxia.mnemosyne
  return (M and M._denizenCount and M._denizenCount()) or 0
end

local function isBound()
  local a = (ataxia and ataxia.afflictions) or {}
  for _, aff in ipairs(ataxiaBasher.mnemLdeckBindings or {}) do
    if a[aff] then return true end
  end
  return false
end

-- Xylthus explicitly does not work on bosses (HELP LEGENDDECK), so never spend a
-- charge on one. The Objective line names the boss ("defeat Seasone the
-- Industrious"); the mob's short description is worded differently, so match on
-- the boss's first word of 4 letters or more ("the Imp Lord" -> lord; basher/001 ataxiaBasher_targetIsBoss).
local function targetIsBoss()
  if not ataxiaBasher.inMnemosyne then
    -- Outside the tower: the boss list of the basher (ataxiaBasher.bloodMaidenBosses).
    local b = ataxiaBasher.bloodMaidenBosses
    return type(secondTarget) == "string" and b ~= nil and b[secondTarget] == true
  end
  local M = ataxia and ataxia.mnemosyne
  local boss = M and M.run and M.run.boss
  if type(boss) ~= "string" or boss == "" then return false end
  local nm = secondTarget
  if type(nm) ~= "string" or nm == "" then return false end
  local first
  for w in boss:lower():gmatch("%a+") do
    if #w >= 4 then first = w; break end
  end
  if not first then return false end
  return nm:lower():find(first, 1, true) ~= nil
end

-- Is the current target too nearly dead to be worth a card? The battlerage
-- rotations already refuse to spend rage on a mob about to die
-- (`ataxiaBasher.rageConserveThreshold`, five near-identical sites incl.
-- 001:1030 and 002:1477); the same logic applies far MORE strongly here, because
-- rage refills in seconds and these charges refill once an HOUR. A guaranteed
-- crit (Matic) on a mob at 5% is the purest waste in the whole layer.
--
-- The GMCP read is fully guarded: unlike the rotation call sites, this function
-- runs under pcall in assembleAttack (001:621), so an unguarded index on a
-- not-yet-delivered Target.Info would be swallowed and would silently disable the
-- ENTIRE card layer with no error surfaced.
local function targetNearlyDead()
  local floor = tonumber(ataxiaBasher.mnemLdeck and ataxiaBasher.mnemLdeck.conserveAt)
  if not floor or floor <= 0 then return false end
  local mobhp = ataxiaBasher_infoHp and ataxiaBasher_infoHp() -- basher/001: never the health of the denizen that just died
  if not mobhp or mobhp <= 0 then return false end -- no reading = never block
  return mobhp <= floor
end

-- Pure-ish decision: the ONE card to draw right now, or nil. `stamps` is the
-- per-card last-draw epoch table (injectable for tests).
-- `only` (a set of card keys, or nil): no other card may go now (basher/001, the death room's hold).
function ataxiaBasher_mnemLdeckPick(t, stamps, only)
  local cfg = ataxiaBasher.mnemLdeck or {}
  if not cfg.enabled then return nil end
  local inside = ataxiaBasher.inMnemosyne and true or false
  -- Outside the tower only the cards switched on for it (ataxiaBasher_mnemLdeckOutside); none at install.
  if not inside and not (ataxiaBasher_mnemLdeckOutside("Matic") or ataxiaBasher_mnemLdeckOutside("Seasone")
    or ataxiaBasher_mnemLdeckOutside("Xylthus") or ataxiaBasher_mnemLdeckOutside("Covenant")) then
    return nil
  end
  t = t or now()
  stamps = stamps or ataxiaTemp.mnemLdeckAt or {}

  local hp = hpp()
  local bound = isBound()
  local mobs = denizenCount()
  local class = className()
  local exploit = class and CARD_EXPLOIT[class] or nil
  local rage = (ataxia and ataxia.vitals and tonumber(ataxia.vitals.rage)) or 0
  local room = (gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num) or "unknown"

  for _, card in ipairs(MNEM_CARDS) do
    local want = false

    if only and not only[card.key] then
      want = false
    elseif not inside and not ataxiaBasher_mnemLdeckOutside(card.key) then
      want = false
    elseif card.key == "Icosse" then
      -- Tower only (OUTSIDE_CARDS has no Icosse). The big blow and the shield are basher/001's own answers.
      if ataxiaBasher_icosseOn() and not mnemBravado then
        local big = ataxiaBasher_bloodshieldWanted and ataxiaBasher_bloodshieldWanted() or nil
        -- One that is up blocks that blow. One that is only READY does not count (v4.7.815): when it may go, its own round went before
        -- this pick, so "ready" here means held back (the gap between two raises, an escape).
        local up = ataxiaBasher_bloodshieldIsUp and ataxiaBasher_bloodshieldIsUp() or false
        want = big ~= nil and not up
      end
    elseif card.key == "Morimbuul" then
      want = bound
    elseif card.key == "Maran" then
      -- BRAVADO ("unable to benefit from ... prismatic barriers", v4.7.206) makes Maran's
      -- 5000hp barrier do nothing. These charges regenerate ONE PER HOUR, so this is the
      -- single most wasteful draw the layer could make under that affix.
      -- The Reckless Rage boon names prismatic barriers too (v4.7.635, basher/001 ataxiaBasher_recklessRage).
      local reckless = ataxiaBasher_recklessRage and ataxiaBasher_recklessRage()
      want = not mnemBravado and not reckless and hp ~= nil and hp <= (tonumber(cfg.maranAt) or 20)
    elseif card.key == "Seasone" then
      -- `aconfig seasone` (configs/011) is the player's switch for this draw. It was stored and
      -- never read until 2026-12-07; nil (never set) counts as on, the install default.
      want = ataxiaBasher.seasone ~= false and hp ~= nil and hp <= (tonumber(cfg.seasoneAt) or 35)
    elseif card.key == "Matic" then
      want = mobs >= (tonumber(cfg.maticAt) or 3) and not targetNearlyDead()
        and not (ataxia.defences and ataxia.defences.maticlegend) -- drawn already and not used yet
    elseif card.aff then
      -- "Enough battlerage to do a battlerage attack that benefits from this."
      -- Also needs a live denizen target, and is pointless if the mob already
      -- carries the affliction (or, for Xylthus, cannot be bound at all).
      local ex = exploit and exploit[card.aff]
      want = ex ~= nil
        and type(target) == "number"
        and ataxiaBasher_rageAfford ~= nil
        and ataxiaBasher_rageAfford(rage, ex.rage)
        and (not ex.ready or ex.ready() == true)
        and not targetNearlyDead()
        and not (ataxiaBasher_dsHasAff and ataxiaBasher_dsHasAff(target, card.aff))
      if want and card.key == "Xylthus" and targetIsBoss() then want = false end
    end

    if want and charges(card.key) > 0 then
      local last = tonumber(stamps[card.key]) or -math.huge
      local ready = (t - last) >= card.gap
      if ready and card.perRoom then
        ready = (ataxiaTemp.mnemLdeckRoom or {})[card.key] ~= room
      end
      if ready then
        return card.key, (card.cmd:gsub("<t>", tostring(target))), card
      end
    elseif want and inside and ataxiaBasher_towerJoker then
      -- The row wants Matic or Icosse and the card is at 0: its joker refills it in this round (basher/019,
      -- the maintainer 2026-12-07: "Turn the jokers on in the tower too"). The joker keeps the row's gap on its
      -- own stamp, so a joker draw is not repeated inside it. Outside the tower the clear-room rule does this.
      local jk, jcmd = ataxiaBasher_towerJoker(card.key)
      if jk and (t - (tonumber(stamps[jk]) or -math.huge)) >= card.gap then
        return jk, jcmd, { key = jk, cmd = jcmd, refills = card.key }
      end
    end
  end

  return nil
end

-- Why the round waits for a draw that went out, or nil (basher/001 asks it below every rescue, and holds). An empty string from the card layer
-- would not do: the attack that follows it goes out with `queue addclearfull`, which deletes the queued draw. Not for a target that is gone (the
-- draw is dropped), and not for a pull's hit, whose step out rides that round. Side-effect free; the clock ends it.
function ataxiaBasher_mnemLdeckAwait()
  local p = ataxiaTemp and ataxiaTemp.mnemLdeckPending
  local age = p and tonumber(p.sentAt) and now() - p.sentAt
  if not age or age < 0 or age >= DRAW_ANSWER then return nil end
  if p.targeted and target ~= p.target then return nil end
  local S = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
  if S and S.pullHitPending and S.pullHitPending() then return nil end
  return string.format("the draw of %s was sent %.1f s ago: its answer comes first", p.key, age)
end

-- Basher glue: returns "" or "<draw command><sep>" to ride the assembled round.
-- Holds the pick PENDING so the 0.3s addclearfull rebuild loop replays the same
-- draw instead of stamping it away unsent (see the header).
function ataxiaBasher_mnemLdeck(sp, only)
  sp = sp or (ataxia and ataxia.settings and ataxia.settings.separator) or ";"
  ataxiaTemp.mnemLdeckAt = ataxiaTemp.mnemLdeckAt or {}
  ataxiaTemp.mnemLdeckRoom = ataxiaTemp.mnemLdeckRoom or {}

  local t = now()
  if ataxiaTemp.ldeckListAt == nil then ataxiaBasher_ldeckAsk() end -- no list this session: our counts are the last save's
  local p = ataxiaTemp.mnemLdeckPending
  if p and only and not only[p.key] then
    -- A card picked before the hold (review 2026-12-14). It stays pending while no rescue is wanted, and a draw that never
    -- went out does not age in the hold: it goes after it. A rescue sets it aside; only a draw that was SENT keeps its
    -- interval (it may have landed), else the 300 s of a Seasone that never went out would stop the next one.
    if not ataxiaBasher_mnemLdeckPick(t, nil, only) then
      if not p.sent and t - (p.at or 0) < PENDING_WINDOW then p.at = t end
      return ""
    end
    if p.sent then
      ataxiaBasher_mnemLdeckLapse(p.key)
    else
      ataxiaTemp.mnemLdeckPending = nil
      ataxiaTemp.mnemLdeckRoom[p.key] = nil -- the once-a-room mark of a draw that did not happen
    end
    p = nil
  end
  if p then
    -- A TARGETED card's replay is only valid for the denizen it was drawn at. Covenant and
    -- Xylthus bake the numeric id into `cmd` via the <t> substitution, and the replay below
    -- resends that string verbatim for up to PENDING_WINDOW seconds -- so a kill inside the
    -- window (the basher retargets immediately) had us drawing an hourly-regenerating card
    -- at a denizen that is no longer there. Drop the pick instead: `Lapse` also holds the
    -- card's interval, which is right, because we genuinely do not know whether the first
    -- send landed.
    --
    -- Keyed on `targeted`, NOT on `target`. Every pending record carries `target` -- the
    -- untargeted cards need it too, because that is who `Confirm` attributes stampAff to --
    -- so testing it here would also drop Maran/Seasone/Morimbuul/Matic on a retarget, and
    -- those commands contain no id to have gone stale. `targeted` is set from the card
    -- TEMPLATE actually containing <t>, which is exactly the condition that makes the
    -- cached string wrong.
    if p.targeted and target ~= p.target then
      ataxiaBasher_mnemLdeckLapse(p.key)
      p = nil
    elseif (t - (p.at or 0)) < PENDING_WINDOW then return p.cmd .. sp end
  end
  if p then
    -- Window lapsed with NO confirmation. Hold the interval so a silently-eaten
    -- draw can't loop forever -- but this is emphatically NOT a confirmation, so
    -- it must not stamp the affliction. Calling Confirm here (v4.7.166) re-opened
    -- the exact phantom-stun hole that release was meant to close.
    ataxiaBasher_mnemLdeckLapse(p.key)
  end

  local key, cmd, card = ataxiaBasher_mnemLdeckPick(t, nil, only)
  if not key then return "" end

  ataxiaTemp.mnemLdeckPending = {
    key = key, cmd = cmd, at = t,
    stampAff = card and card.stampAff,
    refills = card and card.refills, -- a tower joker: the card it refills (basher/019)
    target = (type(target) == "number") and target or nil,
    -- Did the card TEMPLATE bake the denizen id into the command? Only then does a
    -- retarget invalidate the cached replay string (see the guard at the top).
    targeted = (card and card.cmd and card.cmd:find("<t>", 1, true)) ~= nil,
  }
  if card and card.perRoom then
    local room = (gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num) or "unknown"
    ataxiaTemp.mnemLdeckRoom[key] = room
  end

  if ataxiaBasher_dsAlert then
    ataxiaBasher_dsAlert("ldeck draw " .. key .. " (" .. charges(key) .. " charge(s) left)", "gold")
  end
  return cmd .. sp
end

-- The bare draw command for a round the ATTACK GATE blocked (webbed, entangled,
-- aeon...). Nothing else goes out on such a round, so the caller sends this on
-- the free queue -- but it must go exactly ONCE per pick: the basher re-enters
-- every 0.3s and `queue add free` ACCUMULATES (unlike addclearfull, which
-- replaces), so an unguarded resend would stack a dozen draws and empty the
-- card in seconds. Returns nil after the first call for a given pick.
function ataxiaBasher_mnemLdeckFree()
  local p = ataxiaTemp.mnemLdeckPending
  if not p or p.freeSent then return nil end
  p.freeSent = true
  p.sent, p.sentAt = true, now()
  return p.cmd
end

-- The pick WENT OUT (basher/001 calls this when the card's rider round was sent; the free queue above marks
-- itself). A tower joker's lapse means "no answer" only after a send: while the rider gate is shut the draw
-- waits unsent, and that wait must not stop the joker for the session (second review of 2026-12-07).
function ataxiaBasher_mnemLdeckSent()
  local p = ataxiaTemp and ataxiaTemp.mnemLdeckPending
  if p then p.sent, p.sentAt = true, now() end
end

-- CONFIRMATION. Fed by both draw-success lines: `ldm.onDraw` (legenddeck_cards/006, "You
-- draw forth a card depicting X from your deck, ...") and the generic charge line ("A card
-- depicting X may be used N more times..."), because the wording is not uniform across cards.
-- The area card rules (genrunning/002 ataxiaBasher_preCombatCardPick) read the stamp too. Stamps the interval
-- from the moment the draw LANDED and releases the pending replay. Safe to call for
-- cards this layer never asked for -- a HAND-drawn card should hold it off too.
--
-- This is also where a card's affliction is recorded on the denizen: **card ->
-- CONFIRMED -> battlerage**. Stamping it at build time (the first cut of v4.7.165)
-- was a lie whenever the draw failed, and it did fail -- a stale `ldm` charge count
-- sent a Xylthus the game rejected ("currently lacks the power to invoke its stored
-- potential") while Etch spent 25 rage on the phantom stun in the very same queued
-- line. Recording it here means the exploiting battlerage fires on the FOLLOWING
-- round, against a denizen that really carries the affliction.
function ataxiaBasher_mnemLdeckConfirm(key)
  if type(key) ~= "string" then return end
  ataxiaTemp.mnemLdeckAt = ataxiaTemp.mnemLdeckAt or {}
  local p = ataxiaTemp.mnemLdeckPending
  if p and p.key == key then
    if p.stampAff and p.target and ataxiaBasher_dsSetAff then
      ataxiaBasher_dsSetAff(p.target, p.stampAff)
    end
    ataxiaTemp.mnemLdeckPending = nil
    if p.refills and ataxiaBasher_towerJokerDone then pcall(ataxiaBasher_towerJokerDone, key, p.refills, "answered") end
  end
  ataxiaTemp.mnemLdeckAt[key] = now()
  -- A Maran barrier stands, whoever drew it (this layer, the area card rules, a hand draw): the
  -- emergency Maran (basher/001) waits its 65 s from here. One fact, stamped in this one place
  -- (review of 2026-12-07, R6: the area Maran left ataxiaTemp.maranAt unset).
  if key == "Maran" then ataxiaTemp.maranAt = now() end
end

-- LAPSE. The pending replay window ran out and no confirmation line ever arrived --
-- the draw may or may not have happened, so the ONLY safe reading is "we do not know".
-- Hold the card's interval (a silently-eaten draw must not re-fire every round) and
-- release the replay, but stamp NOTHING on the denizen: an unacknowledged draw is
-- exactly the phantom whose affliction cost Etch 25 rage in the first place.
function ataxiaBasher_mnemLdeckLapse(key)
  if type(key) ~= "string" then return end
  ataxiaTemp.mnemLdeckAt = ataxiaTemp.mnemLdeckAt or {}
  local p = ataxiaTemp.mnemLdeckPending
  if p and p.key == key then
    ataxiaTemp.mnemLdeckPending = nil
    if p.refills then
      -- A tower joker that never went out (the rider gate stayed shut): drop it, stamp nothing, so the next
      -- round can pick it again. Only a SENT draw with no answer stops the joker.
      if not p.sent then return end
      if ataxiaBasher_towerJokerDone then pcall(ataxiaBasher_towerJokerDone, key, p.refills, "lapsed") end
    end
  end
  ataxiaTemp.mnemLdeckAt[key] = now()
end

-- REJECTION. "A card depicting X ... currently lacks the power to invoke its stored
-- potential." -- the game's own ground truth about charges, and the ONLY reliable
-- one: `ldm.initDeck` seeds every unseen card at its MAX, so a deck that has never
-- been LDECK LISTed claims full charges for everything and this layer will happily
-- draw into a wall (live 2026-07-30). Zero the count so the charge gate holds, drop
-- the pending replay so it isn't re-sent, and never stamp an affliction: nothing
-- landed.
function ataxiaBasher_mnemLdeckRejected(key)
  if type(key) ~= "string" then return end
  -- The refusal's time, for the tries of basher/019 (a joker, Telar): a refusal, not an answer.
  ataxiaTemp.cardRejectedAt = ataxiaTemp.cardRejectedAt or {}
  ataxiaTemp.cardRejectedAt[key] = now()
  if ldm and ldm.deck and ldm.deck[key] then
    ldm.deck[key].charges = 0
    if ldm.save then pcall(ldm.save) end
  end
  local p = ataxiaTemp.mnemLdeckPending
  if p and p.key == key then
    ataxiaTemp.mnemLdeckPending = nil
    if p.refills and ataxiaBasher_towerJokerDone then pcall(ataxiaBasher_towerJokerDone, key, p.refills, "rejected") end
  end
  ataxiaTemp.mnemLdeckAt = ataxiaTemp.mnemLdeckAt or {}
  ataxiaTemp.mnemLdeckAt[key] = now()
  if ataxiaBasher_dsAlert then
    ataxiaBasher_dsAlert(key .. " has no charges -- held until the deck recharges", "indian_red")
  end
end

-- Ripple / run boundaries: forget the per-room and in-flight state so a new
-- ripple starts clean. Intervals are deliberately NOT cleared -- the charges are
-- global and regenerate hourly, not per ripple.
function ataxiaBasher_mnemLdeckReset()
  ataxiaTemp.mnemLdeckPending = nil
  ataxiaTemp.mnemLdeckRoom = {}
end

-- `mnem cards` status block.
function ataxiaBasher_mnemLdeckStatus()
  local cfg = ataxiaBasher.mnemLdeck or {}
  local out = function(s) if cecho then cecho("\n" .. s) else print(s) end end
  out("<a_darkcyan>Mnemosyne legend deck: "
    .. (cfg.enabled and "<green>ON" or "<indian_red>OFF")
    .. "<reset>  (maran <cyan>" .. tostring(cfg.maranAt) .. "%<reset>, seasone <cyan>"
    .. tostring(cfg.seasoneAt) .. "%<reset>, matic <cyan>" .. tostring(cfg.maticAt) .. "<reset> denizens)")
  local class = className()
  local ex = class and CARD_EXPLOIT[class]
  for _, card in ipairs(MNEM_CARDS) do
    local note = ""
    if card.aff then
      note = ex and ex[card.aff]
        and (" -- " .. card.aff .. ", " .. ex[card.aff].rage .. " rage"
             .. ((not ex[card.aff].ready or ex[card.aff].ready()) and "" or " <grey>(payoff on cooldown)<reset>"))
        or (" -- <grey>no " .. card.aff .. " payoff as " .. tostring(class) .. "<reset>")
    end
    if card.key == "Seasone" and ataxiaBasher.seasone == false then
      note = " -- <grey>off (aconfig seasone)<reset>"
    end
    if card.key == "Icosse" and not ataxiaBasher_icosseOn() then
      note = " -- <grey>OFF (bash cards icosse on)<reset>"
    end
    if ataxiaBasher_mnemLdeckOutside(card.key) then
      note = note .. " <grey>(also outside the tower)<reset>"
    end
    out("  <white>" .. card.key .. "<reset>: <cyan>" .. charges(card.key)
      .. "<reset> charge(s), every " .. card.gap .. "s" .. note)
  end
end
