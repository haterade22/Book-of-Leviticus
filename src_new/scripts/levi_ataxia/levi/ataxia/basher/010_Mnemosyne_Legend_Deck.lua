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
--    Seasone   -- hp <= 35%   (FOR ELIXIR: +10% health elixir, 5 min);      --
--                 and next door to a crowd, before we step in (v4.7.856)    --
--    Morimbuul -- while bound (shrug off denizen ropes/bindings, 5 min)     --
--    (Maran and Morimbuul also while no round goes: ..mnemLdeckRescue)      --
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
-- Not TRANSFIXATION (2026-12-24, OURS: transfixed 0.24 s after a draw); an old save loses it once (ataxia/002).
ataxiaBasher.mnemLdeckBindings = ataxiaBasher.mnemLdeckBindings or {
  "webbed", "entangled", "constricted", "snared", "roped",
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
-- again    = a second draw while the card works costs no charge (OURS: Maran 2026-12-23 12:45:28.262, Morimbuul 14:26:08.559). So a draw with no
--            answer (a `cq all` took it, a second web refused it) shuts this card for RESCUE_REST s and not for its gap
-- The first row that is due goes: Maran before Morimbuul, for it stops the blows of now.
local MNEM_CARDS = {
  { key = "Maran",     cmd = "ldeck draw maran",              gap = 65,  again = true },
  { key = "Morimbuul", cmd = "ldeck draw morimbuul",          gap = 300, again = true },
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
local RESCUE_MEMORY = 10 -- seconds after a web or rope ended in which Morimbuul is still wanted (the round, and ataxiaBasher_mnemLdeckRescue)
local RESCUE_TRIES, RESCUE_REST = 3, 10 -- direct draws with no answer in a row, and the seconds of rest after them

-- The unanswered draws of this card in a row, 0 after the rest.
local function rescueTries(key, t)
  local r = (ataxiaTemp.rescueTries or {})[key]
  return r and t - r.at < RESCUE_REST and r.n or 0
end

-- In a blackout no answer can be seen: one try.
local function resting(key, t)
  return rescueTries(key, t) >= ((ataxia.afflictions or {}).blackout and 1 or RESCUE_TRIES)
end

-- After a list: only a card that it showed. ldm.initDeck seeds a card that the player does not own at its max.
local function inDeck(key)
  local listed = ataxiaTemp.ldeckListAt and ataxiaTemp.ldeckListed
  return not listed or listed[key] == true
end


-- The draw under way, or nil. A rescue draw (`direct`) with no answer after DRAW_ANSWER s is over: refused, or eaten. It holds nothing up then, and
-- the card keeps no interval for it (review, 2026-12-24: one refused draw shut Morimbuul for 300 s).
local function pendingDraw(t)
  local p = ataxiaTemp.mnemLdeckPending
  if p and p.direct and t - p.sentAt >= DRAW_ANSWER then p, ataxiaTemp.mnemLdeckPending = nil, nil end
  return p
end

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

-- Does our deck hold Maran, for the emergency barrier outside the tower (basher/001)? Leviticus: yes, as before. Another player's round
-- below 25% health wiped the queue, drew a card that they may never have owned and gave the attack up, every 65 s (2026-12-24). Now only a
-- Maran that LDECK LIST or a line of her own showed this session; before a list the round goes on and the game is asked, hidden: LDECK_ASKS
-- times at most, LDECK_RETRY s apart (a stun can swallow one), then one line says that nothing is known.
function ataxiaBasher_holdsMaran()
  if ataxia_isMaintainer == nil or ataxia_isMaintainer() or ataxiaTemp.maranSeen then return true end
  local listed = ataxiaTemp.ldeckListed
  if type(listed) == "table" or ataxiaTemp.ldeckListAt then return type(listed) == "table" and listed.Maran == true end
  local affs = (ataxia and ataxia.afflictions) or {}
  if affs.aeon or affs.retardation or affs.stun or not (ldm and ldm.state) then return false end
  if ataxiaTemp.cureAsk or ataxiaTemp.supplies then return false end -- another hidden answer comes in (ataxiaBasher_ldeckAsk)
  local ask = ataxiaTemp.maranAsk or { n = 0, at = -math.huge }
  if now() - ask.at < LDECK_RETRY then return false end
  if ask.n >= LDECK_ASKS then
    if not ask.said and ataxiaEcho then
      ataxiaEcho("LDECK LIST gave no answer, so I do not know whether your legend deck holds Maran, and I do not draw her below "
        .. tostring(ataxia.maranThreshold) .. "% health. Type <green>ldeck list<NavajoWhite> once.")
    end
    ask.said = true
    return false
  end
  ask.n, ask.at = ask.n + 1, now()
  ataxiaTemp.maranAsk = ask
  ldm.state.quietAt, ldm.state.asking = now(), true
  send("ldeck list", false)
  ldm.state.asking = nil
  return false
end

-- Another character of the same Mudlet profile has another deck (login/001).
function ataxiaBasher_deckForget()
  for _, k in ipairs({ "ldeckListed", "ldeckListAt", "ldeckAskAt", "ldeckAsks", "maranSeen", "maranAsk", "maranAt" }) do ataxiaTemp[k] = nil end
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

-- A CARD BEFORE THE DOOR: MATIC (v4.7.789; the user, 2026-12-21, who drew it by hand next door: "I just used matic to clear a room faster with
-- 4 denizens"). The draw costs balance (1.2 s twice and 2.5 s once, OURS that day), and in the room we pay it under their attacks. The
-- defence `maticlegend` waits 60 s for our next attack (9 s later there: one CLAW, 56,706 damage, dead). So when the explorer's glance
-- says that a crowd stands behind the door, the card goes first. `n`: the glance's count (mnemosyne/008 M.denizensAhead).
-- True while the step waits for the card, DOOR_CARD_WAIT s at most: with no answer the step goes, and the card keeps its interval.
-- Only a card that LDECK LIST showed this session: ldm.initDeck seeds a card that the player does not own at its max.
-- SEASONE GOES FIRST (2026-12-24). Its elixir gives 10% more for 5 minutes, and until now it was drawn only at 35% health, in the fight:
-- 5 draws took 1.4 to 2.4 s of balance each, 2 of them in the last seconds of a death, while its charges lay full all wade (OURS, the raw
-- records of 2026-12-21 to -24). The same records replayed with a draw here: 34 draws, 311 of 1,150 health sips under it, and it was up
-- already at 4 of the 10 orders of those emergencies. The rule at 35% (the maintainer's own) stays behind it, while a charge is left.
-- THE BLOODSHIELD GOES BEFORE THE CARD (the review, 2026-12-24). The draw takes our balance, and the shield before a new door (mnemosyne/008)
-- needs it: at 14:49:32 a Matic went, the step left 0.3 s later without the shield, and the first blows in there hit us (OURS). The draw waits
-- in the freestand queue for the shield's equilibrium.
-- A DOOR'S DRAW WITHOUT AN ANSWER stops the door rule only (ataxiaTemp.ldeckDoorLapse): not the draw at 35%, and no round repeats it.
local DOOR_CARD_WAIT = 3
local DOOR_CARDS = {
  { key = "Seasone", cmd = "ldeck draw seasone elixir", gap = 300, def = "seasonelegend" },
  { key = "Matic", cmd = "ldeck draw matic", gap = 45, def = "maticlegend" },
}
function ataxiaBasher_ldeckBeforeDoor(n)
  local cfg = ataxiaBasher.mnemLdeck or {}
  if not cfg.enabled or not ataxiaBasher.inMnemosyne then return false end
  local t = now()
  local p = pendingDraw(t)
  if p and t - (tonumber(p.at) or 0) >= PENDING_WINDOW then -- no round ran to end it (an empty room): it must not stop this card
    ataxiaBasher_mnemLdeckLapse(p.key)
    p = nil
  end
  if p then return p.door == true and t - (tonumber(p.at) or 0) < DOOR_CARD_WAIT end
  if (tonumber(n) or 0) < (tonumber(cfg.maticAt) or 3) then return false end
  if ataxiaBasher_riderGate and not ataxiaBasher_riderGate() then return false end -- prone, bound, a flee: the freestand queue would not run it
  local lapsed = ataxiaTemp.ldeckDoorLapse or {}
  for _, c in ipairs(DOOR_CARDS) do
    local last = math.max(tonumber((ataxiaTemp.mnemLdeckAt or {})[c.key]) or -math.huge, tonumber(lapsed[c.key]) or -math.huge)
    if charges(c.key) > 0 and ataxiaTemp.ldeckListed and ataxiaTemp.ldeckListed[c.key]
      and not (ataxia.defences and ataxia.defences[c.def]) -- up already (Matic's waits for our next attack)
      and not (c.key == "Seasone" and ataxiaBasher.seasone == false) -- `aconfig seasone`
      and t - last >= c.gap then
      if ataxiaBasher_bloodshieldQuiet then pcall(ataxiaBasher_bloodshieldQuiet, "before a card at the door", "explore") end
      -- `sent`: the round's replay (4 s) and the confirmation read the record as one that went out.
      ataxiaTemp.mnemLdeckPending = { key = c.key, cmd = c.cmd, at = t, sent = true, sentAt = t, freeSent = true, door = true }
      if ataxiaBasher_dsAlert then ataxiaBasher_dsAlert("ldeck draw " .. c.key .. ": " .. n .. " denizens behind the door", "gold") end
      send("queue add freestand " .. c.cmd)
      return true
    end
  end
  return false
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

-- MARAN: our health is at its line, and a prismatic barrier works for us.
-- BRAVADO ("unable to benefit from ... prismatic barriers", v4.7.206) makes Maran's
-- 5000hp barrier do nothing. These charges regenerate ONE PER HOUR, so this is the
-- single most wasteful draw the layer could make under that affix.
-- The Reckless Rage boon names prismatic barriers too (v4.7.635, basher/001 ataxiaBasher_recklessRage).
local function maranWanted(cfg, hp)
  local reckless = ataxiaBasher_recklessRage and ataxiaBasher_recklessRage()
  return not mnemBravado and not reckless and hp ~= nil and hp <= (tonumber(cfg.maranAt) or 20)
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
      want = bound or t - (tonumber(ataxiaTemp.mnemBoundAt) or -math.huge) <= RESCUE_MEMORY
    elseif card.key == "Maran" then
      want = maranWanted(cfg, hp)
    elseif card.key == "Seasone" then
      -- `aconfig seasone` (configs/011) is the player's switch for this draw. It was stored and
      -- never read until 2026-12-07; nil (never set) counts as on, the install default.
      want = ataxiaBasher.seasone ~= false and hp ~= nil and hp <= (tonumber(cfg.seasoneAt) or 35)
        and not (ataxia.defences and ataxia.defences.seasonelegend) -- up already: a draw would cost the balance for nothing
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

    if want and (resting(card.key, t) or not inDeck(card.key)) then want = false end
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
  if p.direct then return nil end -- a rescue card costs no balance and went beside the queue: the round need not wait
  if p.targeted and target ~= p.target then return nil end
  local S = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
  if S and S.pullHitPending and S.pullHitPending() then return nil end
  return string.format("the draw of %s was sent %.1f s ago: its answer comes first", p.key, age)
end

-- MORIMBUUL AND MARAN WHILE NO ROUND GOES (2026-12-24, board q31; asked by basher/024 on each vitals reading and prompt). OURS, 12 raw records of
-- 2026-12-21 to -24, one reader, UNCHECKED: 101 webs and ropes took 1,585% of our health while they held us, and the card was drawn 3 times. The round's
-- own order waits in the free queue, and each move of the swarm begins with `cq all`; under a hold nothing asked at all. Replayed with a draw after the
-- first web: 14 draws, and 68 of the 101 (1,001% of our health) fall under a card. That is what they cost, not what we save: the blows go on without a web.
-- A DRAW NEEDS BALANCE, EQUILIBRIUM AND FREE ARMS AND TAKES NONE (Morimbuul 11:42:19, Maran 12:45:28; "You must regain equilibrium first"). BROKEN arms do
-- not hold it here: Xylthus went with one broken (2026-12-23 11:45:35.040) and Alcibiades with both (12-21 11:54:44.467), only Icosse was refused with both
-- (12-22 09:07:06.814), and such a refusal costs nothing and is not queued. So Morimbuul goes when the binding has ENDED, in the next RESCUE_MEMORY s, against the next ones;
-- also from the room that we stepped out to, for it lasts 5 minutes. Maran stands in the room, so only with a denizen here and no way out under way,
-- and not in the second after a heal of ours went out (basher/024), which can lift our health over its line. Maran first: it stops the blows of now.
-- Not behind our shield: nothing hits us there, and whether a draw leaves the shield up is not measured.
-- WHILE ROUNDS GO, THE ROUND CARRIES THE CARD. It waits in the game's queue and runs in the moment our balance is back; a draw of ours in that moment is
-- refused, or is a second one. So this one goes only when the queue has rested (ataxiaBasher_queueRested): then nothing waits there.
-- NO ANSWER (refused, or eaten by stupidity): RESCUE_TRIES, DRAW_ANSWER s apart, then RESCUE_REST s of rest.
local function rescueCard(key, t)
  if resting(key, t) or not inDeck(key) then return nil end
  for _, card in ipairs(MNEM_CARDS) do
    if card.key == key then
      return charges(key) > 0 and t - (tonumber((ataxiaTemp.mnemLdeckAt or {})[key]) or -math.huge) >= card.gap and card or nil
    end
  end
end

-- We are on our way out of this room, or not in the fight: "stand" and "dying" are the answers of a body that stays.
local function leaving()
  if ataxiaTemp.bashFlee or ataxiaTemp.fleeReturning then return true end
  local ok, owns, _, kind = pcall(ataxia_escapeOwnsEq or function() end)
  return ok and owns and kind ~= "stand" and kind ~= "dying" or false
end

function ataxiaBasher_mnemLdeckRescue()
  local cfg, T, t = ataxiaBasher.mnemLdeck or {}, ataxiaTemp, now()
  if not cfg.enabled or not ataxiaBasher.inMnemosyne then return false, "the card layer is off here" end
  if isBound() then T.mnemBoundAt = t end
  local card = maranWanted(cfg, hpp()) and denizenCount() > 0 and t - (tonumber(T.rescueHealAt) or -math.huge) >= DRAW_ANSWER and not leaving()
      and rescueCard("Maran", t)
    or t - (tonumber(T.mnemBoundAt) or -math.huge) <= RESCUE_MEMORY and rescueCard("Morimbuul", t) or nil
  if not card then return false, "no rescue card is due" end

  local a = ataxia.afflictions or {}
  local rested, held = ataxiaBasher_queueRested()
  if rested then held = a.aeon and "aeon" or a.retardation and "retardation" end
  if held then return false, held end
  if ataxia.defences and ataxia.defences.shield then return false, "our shield is up" end

  local p = pendingDraw(t)
  -- Any card's draw: its answer comes within DRAW_ANSWER s. Later nothing waits for it in the queue any more: a `cq all` took it.
  if p and p.sentAt and t - p.sentAt < DRAW_ANSWER then return false, "the answer to " .. p.key .. " comes first" end
  if p and p.key ~= "Maran" and p.key ~= "Morimbuul" then ataxiaBasher_mnemLdeckLapse(p.key) end -- those two may be drawn again: no rest for the other one
  local tries = rescueTries(card.key, t)
  T.rescueTries = T.rescueTries or {}
  T.rescueTries[card.key] = { n = tries + 1, at = t }
  T.mnemLdeckPending = { key = card.key, cmd = card.cmd, at = t, sent = true, sentAt = t, freeSent = true, direct = true }
  if tries == 0 then
    local why = card.key == "Maran" and "our health is at its line" or "a web or rope has just held us"
    if ataxiaBasher_dsAlert then ataxiaBasher_dsAlert("ldeck draw " .. card.key .. ": " .. why .. " (" .. charges(card.key) .. " charge(s) left)", "gold") end
    if ataxia_decision then ataxia_decision("basher", card.cmd, why .. ", beside the queue") end
  end
  send(card.cmd, false)
  return true
end

-- The card's work is over ("The effects of the legend of Morimbuul fade away.", trigger 366): the next web may draw it again.
function ataxiaBasher_mnemLdeckFaded(key)
  if ataxiaTemp.mnemLdeckAt then ataxiaTemp.mnemLdeckAt[key] = nil end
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
  local p = pendingDraw(t)
  if p and p.direct then return "" end -- a rescue card went beside the queue a moment ago: its answer comes first
  if p and only and not only[p.key] then
    -- A card picked before the hold (review 2026-12-14). It stays pending while no rescue is wanted, and a draw that never
    -- went out does not age in the hold: it goes after it. A rescue sets it aside; only a draw that was SENT keeps its
    -- interval (it may have landed), else the 300 s of a Seasone that never went out would stop the next one.
    if not ataxiaBasher_mnemLdeckPick(t, nil, only) then
      if not p.sent and t - (p.at or 0) < PENDING_WINDOW then p.at = t end
      return ""
    end
    ataxiaBasher_mnemLdeckLapse(p.key)
    p = nil
  end
  if p and p.door and t - (tonumber(p.sentAt) or 0) >= DRAW_ANSWER then
    -- Drawn next door with no answer, and now we fight: the round's `queue addclearfull` deletes it. The room's own rules pick (Maran at 15%).
    ataxiaBasher_mnemLdeckLapse(p.key)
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

  return cmd .. sp
end

-- The pick goes out: the player is told once, now, and not at the pick, which can wait behind a shut rider gate and be made again each 4 s.
local function markSent(p)
  if not p.sent and ataxiaBasher_dsAlert then
    ataxiaBasher_dsAlert("ldeck draw " .. p.key .. " (" .. charges(p.key) .. " charge(s) left)", "gold")
  end
  p.sent, p.sentAt = true, now()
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
  markSent(p)
  return p.cmd
end

-- The pick WENT OUT (basher/001 calls this when the card's rider round was sent; the free queue above marks
-- itself). A tower joker's lapse means "no answer" only after a send: while the rider gate is shut the draw
-- waits unsent, and that wait must not stop the joker for the session (second review of 2026-12-07).
function ataxiaBasher_mnemLdeckSent()
  local p = ataxiaTemp and ataxiaTemp.mnemLdeckPending
  if p then markSent(p) end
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
  if key == "Maran" then ataxiaTemp.maranAt, ataxiaTemp.maranSeen = now(), true end -- maranSeen: ataxiaBasher_holdsMaran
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
    -- A pick that never went out (the rider gate stayed shut, or a rescue card took its place): nothing can have landed, so nothing is kept, not even
    -- the once-a-room mark, and the next round can pick it again. Until 2026-12-24 only a tower joker was let go: a Seasone was shut for 300 s.
    if not p.sent then
      if ataxiaTemp.mnemLdeckRoom then ataxiaTemp.mnemLdeckRoom[key] = nil end
      return
    end
    if p.refills and ataxiaBasher_towerJokerDone then pcall(ataxiaBasher_towerJokerDone, key, p.refills, "lapsed") end
    if p.door then -- the door rule alone waits out the interval: the draw at 35% health must not wait 300 s for it
      ataxiaTemp.ldeckDoorLapse = ataxiaTemp.ldeckDoorLapse or {}
      ataxiaTemp.ldeckDoorLapse[key] = now()
      return
    end
  end
  for _, card in ipairs(MNEM_CARDS) do
    if card.key == key and card.again then
      ataxiaTemp.rescueTries = ataxiaTemp.rescueTries or {}
      ataxiaTemp.rescueTries[key] = { n = RESCUE_TRIES, at = now() }
      return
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
  if key == "Maran" then ataxiaTemp.maranSeen = true end -- an empty card is a card that we hold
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
