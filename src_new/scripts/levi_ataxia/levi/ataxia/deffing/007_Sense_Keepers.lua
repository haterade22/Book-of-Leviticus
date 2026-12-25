--[[mudlet
type: script
name: Sense Keepers (Monk/Blademaster)
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- System-related
- Deffing
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    ============================================================================
    MONK / BLADEMASTER SELF-SENSE KEEPERS -- DEAF and BLIND
    ============================================================================

    AB Deaf (Kaido 875): `DEAF`, works on SELF -- "This simply allows you to enter
    a short TRANCE and deafen yourself." A trance RESOLVES OVER TIME. The command
    costs no balance or equilibrium that we track, so nothing about the act of
    sending it makes the next send wait.

    WHY THIS EXISTS (v4.7.315, live log 12:58:32):

      You stare straight ahead and concentrate on a distant focal point.   x6
      The world about you falls silent as the deafness trance sinks upon you.

    SIX attempts inside 0.15s for one trance. The keeper lived in the prompt
    trigger and its only guard was `incomingdeafness`, a flag set by the trigger
    that matches the game's ATTEMPT ECHO -- so the guard could not close until our
    command had reached the server and its echo had come back. Every prompt inside
    that round trip re-sent. **A guard fed by the game's reply cannot hold off the
    sends that happen before the reply arrives**: the hold has to be stamped at
    SEND time, which is the only moment we know something is in flight. This is the
    `shin augment` lesson (v4.7.270, refused five times in 0.45s) in a second
    place, and the general rule is one this package keeps relearning -- a command
    that does not wait on a balance we track will re-fire on every rebuild unless
    something client-side holds it.

    STAMPED IN BOTH PLACES, DELIBERATELY. `ataxia_senseKeepTick` stamps when WE
    send, which closes the round-trip window. Triggers 762/763 stamp again when the
    attempt echo arrives, which covers a DEAF or BLIND the user typed themselves --
    the game's echo proves an attempt is in flight no matter who started it, and
    without that a manual cast would be answered by a duplicate from the keeper.

    GMCP OWNS WHETHER THE DEFENCE IS UP; WE ONLY OWN WHETHER ONE IS IN FLIGHT.
    `ataxia.defences` is fed by Char.Defences Add/Remove/List (deffing/001), and
    the live log proves both edges for deafness: "Your hearing is suddenly
    restored." cleared it, which is why the keeper fired at all. The previous code
    also wrote `ataxia.defences.deafness = true` from the ATTEMPT line -- optimism
    the v4.7.280 rule forbids, because an INTERRUPTED trance would leave us
    believing in a defence GMCP never confirmed and will therefore never Remove:
    a keeper that can never fire again. The attempt line now stamps the hold and
    nothing else, so a lost trance costs one hold period, never the defence.

    THE HOLD CANNOT LIVELOCK. It is a timestamp compared against a window, not a
    flag waiting on a confirmation (v4.7.167), and a MISSING stamp reads READY
    (the v4.7.192 rule) -- so the failure direction is one early re-send rather
    than a keeper that is silently off forever. That also fixes a real
    latent bug in the old code: `incomingdeafness` was never initialised, and
    `nil == false` is FALSE in Lua, so on a fresh session the deaf keeper did
    nothing at all until the first manual DEAF happened to set the flag.
]]--

ataxia = ataxia or {}
ataxiaTemp = ataxiaTemp or {}

-- Matches the 6s the old `tempTimer(6, ...)` intended. It only ever needs to outlast
-- one round trip plus the trance; it is not a duration for the defence itself.
-- MEASURED, not inherited (v4.7.317). A live BLIND capture 2026-09-17 brackets the trance:
--
--   You close your eyes for a moment.                                      13:59:29.740 prompt
--   ... GO!, wade status ...                                               13:59:32.925 prompt
--   You open your eyes once more, and the world about you is darkness.     13:59:35.679 prompt
--
-- The landed line falls BETWEEN the 32.925 and 35.679 prompts, so attempt -> landing is
-- **3.2s at minimum and 5.9s at most** -- one sample, and one that spans a GO! into a ripple,
-- so treat the top of that range as soft. Either way the old 6 was inherited from
-- `tempTimer(6, ...)` and sat right on the boundary: a trance at the slow end would have drawn a
-- duplicate at almost exactly the moment it landed. 10 clears the whole observed range.
--
-- Raising it costs nothing now, because the LANDED line releases the hold (see
-- ataxia_senseLanded). Before that existed, a long hold was a straight trade against masking an
-- opponent's strip; now the hold only has to cover the in-flight window and the game tells us
-- when that ends -- the v4.7.271 rule, stop predicting and listen.
ataxia_SENSE_HOLD = math.max(1, tonumber(ataxia_SENSE_HOLD) or 10)

-- After the trance lands, GMCP still has to report the defence. Collapse the hold to this
-- instead of clearing it outright: clearing would let the very next prompt re-send if the
-- Char.Defences Add has not arrived yet.
ataxia_SENSE_LANDED_GRACE = 1.5

-- def   = the key in `ataxia.defences` (GMCP's own name, lowercased)
-- cmd   = what we send to raise it
-- stamp = where the in-flight hold lives on ataxiaTemp
--
-- MINDSEYE (v4.7.378, user: "touch mindseye, thralls tend to strip defences"). Blind, the room
-- hides its occupants ("A mysterious entity abides") and the explorer's look-ahead sees nothing --
-- a death log walked into a monstrosity of flesh that way. The mindseye tattoo lets us perceive
-- while blind, but it only stays up if the defence profile keeps it, and the Necromantic thralls
-- strip defences. So: any class, whenever we are BLIND and mindseye is down, touch it -- except
-- under Rimewrought, where tattoos do nothing. A short hold: the touch is not a trance, and GMCP's
-- Char.Defences Add is the confirmation.
ataxia_SENSE_KEEPERS = {
  { def = "deafness",  cmd = "deaf",  stamp = "deafAttemptAt" },
  { def = "blindness", cmd = "blind", stamp = "blindAttemptAt" },
  { def = "mindseye",  cmd = "touch mindseye", stamp = "mindseyeAttemptAt", anyClass = true, hold = 4,
    when = function()
      return ataxia.defences and ataxia.defences.blindness and not (ataxiaBasher_tattoosDead and ataxiaBasher_tattoosDead())
    end },
}

local function senseNow()
  return (getEpoch and getEpoch()) or os.time()
end

-- Only these two classes self-apply these senses as defences.
function ataxia_senseKeepClass()
  local c = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
  return c == "Monk" or c == "Blademaster"
end

-- Pure decision, so the suite can see it: should `k` be (re)sent right now?
-- A guard inside a trigger is a guard the test suite cannot see (v4.7.260).
-- PER-SENSE OPT-OUT (v4.7.316). Defaults ON for both, so this changes nothing by itself --
-- it exists because BLIND had never executed in the history of this package before v4.7.315
-- and is now enforced on every Monk/Blademaster prompt, in PvP, open-world bashing and the
-- Mnemosyne tower alike. `ataxia.denizensHere` is fed from GMCP `Char.Items` for the ROOM,
-- i.e. from what the character PERCEIVES, and there is a direct precedent for that going
-- empty when perception changes: v4.7.125, "airborne gmcp Char.Items reflects the SKY so
-- denizensHere is empty". If blindness does the same on the ground then `_roomHasDenizens`
-- reads clear, the explorer walks out of occupied rooms and target selection finds nothing --
-- silently. UNVERIFIED either way; this is the switch to reach for if the basher goes blind
-- in the other sense. Config lives on `ataxia` (persisted) because it IS config; the in-flight
-- stamps stay on `ataxiaTemp` (v4.7.192).
function ataxia_senseKeepEnabled(def)
  local s = ataxia.settings and ataxia.settings.senseKeep
  if not s then return true end
  return s[def] ~= false
end

-- A CHARACTER WITHOUT THE SKILL (2026-12-24). DEAF needs 2,499 skillpoints of Kaido and BLIND 9,999 (kb/raw/abadmin/kaido_deaf_875.txt,
-- kaido_blind_880.txt), so a young Monk had a refused DEAF and a refused BLIND every 10 s without an end. The game answers a try that it
-- accepts (triggers 762, 763, 772 to 775) and lists the defence; after SENSE_TRIES of ours with neither, ever, in this class and
-- session, the next try waits SENSE_UNLEARNED s. One answer ends this, so a keeper that works is never slowed down. A try while we are
-- held does not count: the game refuses both to an entangled or paralysed player who has learned them (the same records).
local SENSE_TRIES, SENSE_UNLEARNED = 3, 600
local SENSE_HELD = { "paralysis", "entangled", "webbed", "transfixation", "impaled", "daeggerimpale", "bound", "constricted", "snared",
  "sleeping", "asleep", "deepsleep", "unconsciousness", "stun", "aeon" }

-- { [def] = tries } of the class that we are: another class has other skills.
local function senseTries()
  ataxiaTemp = ataxiaTemp or {}
  local class = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class or ""
  local t = ataxiaTemp.senseTries
  if type(t) ~= "table" or t.class ~= class then t = { class = class, said = {} }; ataxiaTemp.senseTries = t end
  return t
end

local function senseHeld()
  for _, a in ipairs(SENSE_HELD) do
    local v = ataxia.afflictions and ataxia.afflictions[a]
    if v and v ~= 0 then return true end
  end
  return false
end

function ataxia_senseUnlearned(k, since)
  local t = senseTries()
  if k.def == "mindseye" or (tonumber(t[k.def]) or 0) < SENSE_TRIES or since < 0 or since >= SENSE_UNLEARNED then return false end
  -- Said when the last try has had its time to be answered, once.
  if since >= (tonumber(k.hold) or ataxia_SENSE_HOLD) and not t.said[k.def] then
    t.said[k.def] = true
    if ataxiaEcho then
      ataxiaEcho("The game does not answer " .. k.cmd:upper() .. ". You may not have learned it: I try again every "
        .. math.floor(SENSE_UNLEARNED / 60) .. " minutes.")
    end
  end
  return true
end

-- The game answered: the count stays below the limit from here on.
local function senseAnswered(def)
  senseTries()[def] = -math.huge
end

function ataxia_senseKeepNeeded(k)
  if not k or not k.def then return false end
  if not ataxia_senseKeepEnabled(k.def) then return false end
  if ataxia.defences and ataxia.defences[k.def] then senseAnswered(k.def) return false end -- already up, per GMCP
  -- The PvE keep-list (deffing/008): DEAF and BLIND stay down only while the bash set is in force (ataxia_pveListOn).
  if ataxia_pveSkipsDefence then
    local skip, why = ataxia_pveSkipsDefence(k.def)
    if skip then
      if ataxia_pveNote then ataxia_pveNote(k.def, "PvE keep-list (aconfig pvedefs): " .. tostring(why)) end
      return false
    end
  end
  local at = tonumber(ataxiaTemp and ataxiaTemp[k.stamp])
  if not at then return true end -- missing stamp reads READY
  if ataxia_senseUnlearned(k, senseNow() - at) then return false end
  local since = senseNow() - at
  -- `since >= 0` guards a future-dated stamp (the v4.7.245 tumble-settle rule): a stamp
  -- ahead of the clock must not disable the keeper permanently.
  if since >= 0 and since < (tonumber(k.hold) or ataxia_SENSE_HOLD) then return false end
  return true
end

-- The game's attempt echo (triggers 762/763), or our own send below. Either proves
-- an attempt is in flight; neither proves it landed.
function ataxia_senseAttemptSeen(def)
  ataxiaTemp = ataxiaTemp or {}
  senseAnswered(def)
  for _, k in ipairs(ataxia_SENSE_KEEPERS) do
    if k.def == def then ataxiaTemp[k.stamp] = senseNow() return end
  end
end

-- The trance RESOLVED (triggers 772/773). This is the game's own word that the in-flight window
-- is over, so the long hold above no longer has to be served out: an opponent stripping the
-- defence a second later is answered immediately rather than up to `ataxia_SENSE_HOLD` later.
--
-- It collapses the hold to a short grace rather than clearing it, because GMCP's Char.Defences
-- Add may not have arrived yet and a cleared stamp would let the next prompt re-send into a
-- defence that is already up. It never writes `ataxia.defences` -- the landing is the game's
-- word that the ACTION finished, GMCP remains the only authority on the STATE (v4.7.280).
function ataxia_senseLanded(def)
  ataxiaTemp = ataxiaTemp or {}
  senseAnswered(def)
  for _, k in ipairs(ataxia_SENSE_KEEPERS) do
    if k.def == def then
      local back = ataxia_SENSE_HOLD - ataxia_SENSE_LANDED_GRACE
      if back < 0 then back = 0 end
      ataxiaTemp[k.stamp] = senseNow() - back
      return
    end
  end
end

-- REFUSED: "You are already deaf." (triggers 774/775). A refusal is a FREE STATE PROBE -- the
-- reasoning that got the Fury refusal ("You're already raged with fury!") and the shin-augment
-- already-channelling line wired. It tells us two things: no trance started, and the defence IS up.
--
-- It takes the FULL hold, not the landed line's grace. The landing collapses the hold because we
-- want a strip answered fast and GMCP is about to confirm; a refusal means our picture is already
-- wrong somewhere, and backing off properly is the right response to that.
--
-- IT STILL DOES NOT WRITE `ataxia.defences`, even though the game just stated the state -- and this
-- is the one place that rule is genuinely tempting. If GMCP disagrees with the game here, then GMCP
-- is not tracking this defence; and if it is not tracking it, it will never Remove it either. So a
-- write would be a belief nothing can ever clear -- the exact v4.7.280 livelock, arrived at from
-- the opposite direction. Instead we WARN, once, and let the hold re-probe every
-- `ataxia_SENSE_HOLD`: noisy at worst, never permanently wrong.
function ataxia_senseRefused(def)
  ataxiaTemp = ataxiaTemp or {}
  senseAnswered(def)
  for _, k in ipairs(ataxia_SENSE_KEEPERS) do
    if k.def == def then
      ataxiaTemp[k.stamp] = senseNow()
      -- The game says the defence is up and GMCP does not. Say so once -- a warning after every
      -- refusal is one the user learns to ignore (the boon-claim rule, v4.7.278).
      if not (ataxia.defences and ataxia.defences[def]) then
        local seen = "senseDisagree_" .. def
        if not ataxiaTemp[seen] then
          ataxiaTemp[seen] = true
          if ataxiaEcho then
            ataxiaEcho("<indian_red>" .. def .. "<reset>: the game says we already have it but GMCP does not list it -- "
              .. "the keeper will re-probe every " .. ataxia_SENSE_HOLD .. "s. Not correcting the state from a refusal.")
          end
        end
      end
      return
    end
  end
end

-- THE MINDSEYE ROUND (user, 2026-12-03: "just touch mindseye so we can see!"). TOUCH MINDSEYE costs
-- equilibrium (BASE 3.00 s, 2.34 s OURS), so the keeper's plain send waits in the game's queue, and the next
-- attack round (`queue addclearfull`) deletes it: 40 s blind in a fight
-- (kb/raw/live/blind_empty_room_surge_2026-12-03.txt). So the basher asks here before each round:
--   "send"  the touch IS the round (then a QL, because the room list we hold was made while blind)
--   "hold"  it waits for equilibrium: no attack, for ROUND_HOLD s at most
--   nil     no need, or the last try did not work: attack, and try again ROUND_RETRY s after that try
local ROUND_HOLD, ROUND_RETRY = 5, 15
function ataxia_mindseyeRound()
  ataxiaTemp = ataxiaTemp or {}
  local k
  for _, e in ipairs(ataxia_SENSE_KEEPERS) do if e.def == "mindseye" then k = e end end
  if not k or not ataxia_senseKeepEnabled("mindseye") or not k.when()
     or ataxia.defences.mindseye or (ataxia.afflictions and ataxia.afflictions.trueblind) then
    ataxiaTemp.mindseyeRoundAt = nil
    return nil
  end
  local at = tonumber(ataxiaTemp.mindseyeRoundAt)
  local age = at and (senseNow() - at)
  if age and age >= 0 and age < ROUND_HOLD then return "hold" end
  if age and age >= 0 and age < ROUND_RETRY then return nil end
  ataxiaTemp.mindseyeRoundAt = senseNow()
  ataxiaTemp[k.stamp] = senseNow() -- the keeper's own send stays quiet
  return "send"
end

-- Called once per prompt. Sends at most one command per sense per hold window.
function ataxia_senseKeepTick()
  local classOk = ataxia_senseKeepClass()
  ataxiaTemp = ataxiaTemp or {}
  for _, k in ipairs(ataxia_SENSE_KEEPERS) do
    -- deaf/blind are Monk/BM self-senses; mindseye is a tattoo anyone can touch (v4.7.378)
    if (classOk or k.anyClass) and (not k.when or k.when()) and ataxia_senseKeepNeeded(k) then
      ataxiaTemp[k.stamp] = senseNow() -- stamp BEFORE the send; see the header
      send(k.cmd, false) -- quiet: a keeper firing every few seconds should not echo (CLAUDE.md)
      if not senseHeld() then local t = senseTries(); t[k.def] = (tonumber(t[k.def]) or 0) + 1 end
    end
  end
  ataxia_blindCureTick()
  ataxia_tattooKeepupTick()
end

-- BLIND WITH NO TATTOOS (the maintainer, 2026-12-19, a death while icefisted: "When we are icefisted we cannot use tattoos,
-- so we have to cure blindness to see!"). Mindseye is how we see while blind; while no tattoo works
-- (ataxiaBasher_tattoosDead: icefisted, or Rimewrought in the tower) it cannot come up, so we cure the blindness itself:
-- APPLY EPIDERMAL TO HEAD (the live WHATCURES, kb/afflictions/catalog.md, Blindness). SSC does not cure it
-- (ataxia/001: "Ignored by SSC"). At most one apply each BLIND_CURE_GAP s; true blindness (trueblind) has no such cure.
ataxia_BLIND_CURE_GAP = 2
function ataxia_blindCureTick()
  ataxiaTemp = ataxiaTemp or {}
  local d = ataxia.defences or {}
  if not d.blindness or d.mindseye then return false, "not blind, or mindseye is up" end
  if ataxia.afflictions and ataxia.afflictions.trueblind then return false, "true blindness" end
  if not (ataxiaBasher_tattoosDead and ataxiaBasher_tattoosDead()) then return false, "mindseye can still be touched" end
  local at = tonumber(ataxiaTemp.blindCureAt)
  local age = at and (senseNow() - at)
  if age and age >= 0 and age < ataxia_BLIND_CURE_GAP then return false, "an apply is in flight" end
  ataxiaTemp.blindCureAt = senseNow()
  send("apply epidermal to head", false)
  return true
end

-- THE SERVER'S TATTOO KEEPUPS WAIT TOO (the maintainer, 2026-12-19: "So our curing priority and defence keepups and defups
-- need to be dynamic"). While no tattoo works, the server's keepup of a tattoo defence only repeats the refusal (the paste:
-- the refusal line every 0.1 to 0.4 s, kb/raw/live/2026-12-19_icefisted_tattoo_refusal.txt). So each kept tattoo defence of
-- the current profile is taken off the server's list (`curing priority defence <def> reset`) when the tattoos die and put
-- back (`... 25`, the keepup's own priority, deffing/001 addToKeepup) when they work again. The list of what was paused is
-- session state (ataxiaTemp); a reload in the middle leaves those keepups off until the next defup.
-- The names are those of deffing/004 (six: the boar, megalith, moon and moss too since v4.7.804), as mnemosyne/004 reads them.
function ataxia_tattooDefenceNames()
  if not (ataxiaTables and ataxiaTables.classDefences and ataxiaTables.classDefences.tattoos) and sortedDefenceShow then pcall(sortedDefenceShow) end
  local t = ataxiaTables and ataxiaTables.classDefences and ataxiaTables.classDefences.tattoos or { mindseye = "mindseye", cloak = "cloak" }
  local out = {}
  for def in pairs(t) do out[#out + 1] = def end
  table.sort(out)
  return out
end

-- A LIST WRITTEN WHILE NO TATTOO WORKS leaves them out too (v4.7.804): a defup or a set switch under the ice put both back at 25, and the
-- tick, already "paused", did not take them off again. Each name left out joins the paused list, so the tick puts it back. A defup resets
-- nothing, so what an earlier write left on the server's list is taken off here.
function ataxia_dropTattooDefences(names)
  if not (ataxiaBasher_tattoosDead and ataxiaBasher_tattoosDead()) then return names end
  ataxiaTemp = ataxiaTemp or {}
  if not ataxiaTemp.tattooKeepupPaused then ataxia_tattooKeepupTick() end -- the keepup ones, when the tick has not seen the ice yet
  local paused = ataxiaTemp.tattooKeepupPaused or {}
  local out, have, tattoos = {}, {}, ataxia_tattooDefenceNames()
  for _, d in ipairs(paused) do have[d] = true end
  for _, n in ipairs(names) do
    if table.contains(tattoos, n) then
      if not have[n] then
        have[n] = true
        paused[#paused + 1] = n
        if ataxia_sendCuringPriority then ataxia_sendCuringPriority("curing priority defence " .. n .. " reset", true) end
      end
    else
      out[#out + 1] = n
    end
  end
  ataxiaTemp.tattooKeepupPaused = paused
  return out
end

function ataxia_tattooKeepupTick()
  ataxiaTemp = ataxiaTemp or {}
  if not ataxia_sendCuringPriority then return false, "no priority writer" end
  local dead = ataxiaBasher_tattoosDead and ataxiaBasher_tattoosDead()
  local paused = ataxiaTemp.tattooKeepupPaused
  if dead and not paused then
    local s = ataxia.settings and ataxia.settings.defences
    local kept = s and s.current and s.keepup and s.keepup[s.current]
    local list = {}
    if type(kept) == "table" then
      for _, d in ipairs(ataxia_tattooDefenceNames()) do if kept[d] then list[#list + 1] = d end end
    end
    ataxiaTemp.tattooKeepupPaused = list
    for _, d in ipairs(list) do ataxia_sendCuringPriority("curing priority defence " .. d .. " reset", true) end
    return #list > 0
  elseif not dead and paused then
    ataxiaTemp.tattooKeepupPaused = nil
    -- One on the PvE keep-list stays down, as in M.restoreTattooKeepup (mnemosyne/004).
    if ataxia_pveFilterDefences then paused = ataxia_pveFilterDefences(paused) end
    for _, d in ipairs(paused) do ataxia_sendCuringPriority("curing priority defence " .. d .. " 25", true) end
    return #paused > 0
  end
  return false
end
