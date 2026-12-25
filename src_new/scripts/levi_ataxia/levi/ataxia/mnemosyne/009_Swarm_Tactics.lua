--[[mudlet
type: script
name: Mnemosyne Swarm Tactics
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
    MNEMOSYNE SWARM TACTICS  (mnem swarm)
    ============================================================================
    Deep ripples pack 3-4+ roaming denizens per room; standing in the swarm eats
    every round. Stage 1 ships the PULL & FUNNEL loop:

      enter room, settled count >= threshold
        -> swing ONCE (aggro) and step back to the just-cleared room, as ONE
           queued line ("<attack>;<backdir>" -- atomic on balance, the same
           shape as the user's manual ragepull alias)
        -> in the funnel room: fight whatever follows (1-2 at a time)
        -> when the trickle stops, re-enter and re-assess; after MAX_PULLS the
           room is fought in place (no infinite ping-pong).

    Stage 2 adds the swarm-followed branches (outdoors fly-kite, indoors
    icewall+leap via bracers417868 / chitin greaves) -- their config keys exist
    but the branches are not wired yet.

    Division of labour: the EXPLORER (008) owns navigation and delegates each
    decidable tick here via S.onTick() (true = tick consumed). COMBAT stays the
    autobasher's; the pull rides ataxiaBasher_assembleAttack as a one-shot
    decorator (S.decorate) so battlerage/augment/culling are untouched. While a
    pull chain is queued server-side, ataxiaTemp.swarmHold gates
    ataxiaBasher_tryAttack so the next dispatch's `queue addclearfull` cannot
    wipe the chain. Tactical moves NEVER write explore.failed (they are walked
    edges -- condemning them would poison the sweep).

    SLEUTH boon recon: with mnemSleuth set, GO fires `fullsense` and the block
    is captured raw into S.recon (format learned from live logs; unparsed recon
    changes nothing). `mnem sense` re-scans on demand -- denizens ROAM, so any
    recon is a snapshot and the per-arrival assess stays authoritative.

    Loads after 004 (parsers/_captureLines) and 008 (explorer). See
    .claude/projects/mnemosyne/07-explorer.md for the full design.
    ============================================================================
]]--

ataxia.mnemosyne = ataxia.mnemosyne or {}
local M = ataxia.mnemosyne
M.swarm = M.swarm or {}
local S = M.swarm

local FOLLOW_WINDOW = 2     -- seconds to wait in the funnel room for followers. 4 -> 3 -> 2
                            -- (user, v4.7.156/157): chasers arrive QUICKLY, so a longer wait
                            -- only ever idles on mobs that were never coming. Safe because the
                            -- window is REFRESHED by combat -- anything that did follow and is
                            -- swinging keeps resetting it, so a real fight still holds us.
local WALL_WINDOW = 8       -- behind our own icewall: leakers trickle slower, wait longer
local MAX_PULLS = 3         -- pulls per room before giving up and fighting in place
local PULL_ARM_TIMEOUT = 2.5 -- armed decorator never consumed (no swing came) -> act plain
local HOLD_TIMEOUT = 8      -- swarmHold self-clears (a cq all can destroy the queued chain);
                            -- > slowest class balance so a legitimately-queued chain isn't
                            -- un-gated and wiped just before it fires
local SENSE_TIMEOUT = 2.0   -- fullsense capture: seconds of silence before flushing
S.SENSE_MAX_LINES = 120   -- fullsense capture: hard cap (a fight never goes quiet; v4.7.433)
S.SENSE_MAX_TIME = 4      -- ...and a hard time limit, in seconds
local SENSE_DELAY = 3.0     -- on GO: wait out the wade-status/look burst (their captures
                            -- would force-finish ours and recon would store the wrong block)
local PANIC_COOLDOWN = 10   -- min seconds between Roll Hide panic tumbles
-- A send that can delete a queued DIAGNOSE (`cq all`, `queue addclear free ...`) ends the basher's wait
-- for its answer (basher/001 ataxiaBasher_diagnoseNoteSent, 2026-12-04 review): the rounds held for an
-- answer that the deleted DIAGNOSE never gives, up to ataxiaBasher_DIAG_WAIT_MAX s. Every such send
-- of this file goes through here.
local function sendNoted(line, who)
  send(line)
  if ataxiaBasher_diagnoseNoteSent then pcall(ataxiaBasher_diagnoseNoteSent, line, who) end
end
local RECOVER_TICK = 2      -- while hovering to recover, re-check HP this often
local RECOVER_MAX = 60      -- hard cap on a recovery hover (then land and hand back)
-- A RECOVERY MUST NEVER SIT SILENT (v4.7.389, user: "We should never be 30 seconds and not doing
-- anything"). Live: "NOT going back in at 92% and still afflicted", then nothing for 30s until the
-- explorer's watchdog. HP was met; one affliction SSC was not curing held the gate, and the only
-- ways out were "cured" or RECOVER_MAX. Now: HP met and no affliction cleared for RECOVER_STALL
-- seconds means standing still is not curing them -- name them and go back in. A status line every
-- RECOVER_ECHO seconds says what we wait on, and a GROUND recovery quicklooks every RECOVER_QL.
S.RECOVER_STALL = 8
S.RECOVER_ECHO = 6
S.RECOVER_QL = 5
-- DIAGNOSE WHENEVER WE LEAVE (v4.7.390, user: "When we leave a room because of a swarm, etc. We can
-- always use DIAGNOSE"). DIAGNOSE costs no balance, and the server answers it with a full
-- gmcp Char.Afflictions.List, which `afflictionList()` (004) uses to REBUILD ataxia.afflictions from
-- scratch. Our tracking is least reliable just after a chaotic fight, and one phantom affliction
-- holds the whole recovery. So: diagnose on entering the funnel, on starting a recovery, every
-- RECOVER_DIAG seconds while something still holds us, and fresh before any stall release.
-- AT THE FUNNEL ONLY WHEN AN AFFLICTION IS TRACKED THERE (v4.7.846). It costs 0.85 s of equilibrium, and the way back in waits for it: 169 such
-- casts in the wade of 2026-12-23 held a move for about 45 s in all, and 1 of all 234 DIAGNOSEs named a new affliction (OURS). What it is for
-- stays: a phantom that would hold the way back in is in S._blockingAffs, the list that each gate of the way back in reads.
S.RECOVER_DIAG = 8
S.DIAG_SETTLE = 1.5 -- the List answer must have had time to arrive before we act on it
local EMERGENCY_COOLDOWN = 2 -- min seconds between vitals-driven emergency actions
local DISENGAGE_COOLDOWN = 10 -- min seconds between forced tactical disengages
-- A hover fly with no airborne evidence this long has failed. 10s, not the first cut's 4: FLY
-- needs balance, and the only timed live takeoff (2026-07-27) took 1.85s on a ~2s-balance Monk --
-- one to two balances, which is 4-9s on the slower classes (deep review, v4.7.321).
S.FLY_CONFIRM_MAX = 10
-- After a fly that never took, this room gets no other hover for so long: the way out is on foot (S._canHover).
S.FLY_RETRY_AFTER = 10
-- An escape we just started OWNS the situation for this long: onVitals and the tick's low-HP branch
-- must not tear it down and start another (deep review, v4.7.321 -- they did, and the second
-- `_beginEscape` ran from a clobbered anchor, either failing or leaping straight back in).
S.ESCAPE_OWN = 8

-- ---------------------------------------------------------------------------
-- THE SWARM THAT FOLLOWS (v4.7.370, from a death)
-- ---------------------------------------------------------------------------
-- A Runewarden died in 30 seconds on an icy ripple against pit demons, claw fiends and giant
-- centipedes. Every retreat -- three low-HP retreats and a disengage -- was followed by the whole
-- swarm within 0.3-1s, so no retreat ever reached a room to recover in; and every retreat held
-- the attacks while it tried to leave. Fifteen of those thirty seconds were spent attack-held.
-- The one stretch spent fighting (~7s) killed three of them.
--
-- So a retreat now watches what happens after it lands. If the room we landed in holds a swarm
-- again once the denizen list has settled, the retreat did not shake them: S.pursuedAt is
-- stamped, and while it is fresh no GROUND retreat or pull starts -- we fight where we stand (not in a deadly room: S._roomDeadly).
-- The sky is not a ground retreat (the hover still flies), and the Roll Hide panic tumble sheds
-- pursuers outright, so neither is touched. User: "Agreed."
S.PURSUIT_SETTLE = 1.5   -- after landing, before a swarm in the room counts as followed (followers arrive 0.65 to 0.94 s late, OURS)
S.PURSUIT_WINDOW = 4     -- a swarm in the new room within this long of landing = we were followed
S.PURSUIT_MEMORY = 45    -- how long a followed retreat means "fight here" (refreshed on re-detection)
S.FLED_MEMORY = 30       -- how long the room we fled counts as "the room we just fled"
-- The balance a tumble in takes, until the game printed it for us (S.tumbleBalance). OURS: 5.5 s without Acrobat (the median of 29 tumbles, 3.5 to 6.3 s; it was 3.5 s until v4.7.809, one reading); with it
-- 5.3 to 6.6 s on 2026-12-21 (18 tumbles) and 7.8 s on 2026-12-14 (deaths 15:38 and 15:44).
S.HIT_RUN_TUMBLE_BAL = 7.8
S.HIT_RUN_TUMBLE_BAL_PLAIN = 5.5
S.HIT_RUN_ROUND_SEC = 2     -- one round of the denizens in there, at most: S.roundSec() is the one reader
S.BOUND_PENDING = 12     -- a move refused while entangled waits this long for us to be free
S.TUMBLE_ARM = 8         -- explorer move timeout for a tumble (the tumble itself takes ~4s)
S.SAY_EVERY = 5          -- the same "not leaving because ..." line at most this often


-- Reload-safety: ataxiaTemp persists across a SYSUPDATE reload; a stranded hold or
-- armed decorator would silently gate the whole basher / decorate a random attack.
ataxiaTemp = ataxiaTemp or {}
ataxiaTemp.swarmHold = nil
ataxiaTemp.swarmPullDir = nil
S.flightUpAt, S.hoverSeenUpAt, S._escapeStartedAt = nil, nil, nil -- v4.7.321: per-hover / per-escape
-- An import in the middle of a hover (2026-12-24): the state goes idle below, and with S.flying left on nothing would land us (S.onTick's stray flight and
-- misc_scripts/032 both ask for it), and the sweep would read the sky as a cleared room.
S.flying, S.flightConfirmed = nil, nil

S.state = "idle" -- idle | pulling | funnel | reenter
S._hitRun, S._hitRunLeaving = nil, nil -- 2026-12-01: S is saved; a cycle never survives a reload
-- Is the note of a wall in `room` only our order's (S._escapeCmds writes it at the send), with no line of the game that showed the wall?
function S._wallOnlyOrdered(room)
  local o, note = S.wallOrder, room ~= nil and S.wallRaised and S.wallRaised[room]
  if type(o) ~= "table" or o.room ~= room or not note then return false end
  if (tonumber(S.wallSeenAt and S.wallSeenAt[room]) or 0) >= (tonumber(o.at) or 0) then return false end
  local norm = M.map and M.map.normDir
  return note == true or note == o.dir or (norm ~= nil and norm(note) == norm(o.dir))
end
-- The note of a wall that STANDS in `room`, or nil. For whoever asks which door is open: a way out deletes the order, and that wall never rises (2026-12-24, the
-- seventh review: at 15% health Roll Hide's tumble took an unexplored door, for the cleared one had an order on it).
function S._wallStands(room)
  if room == nil or S._wallOnlyOrdered(room) then return nil end
  return S.wallRaised and S.wallRaised[room] or nil
end
-- 2026-12-24: a load ends the tactic, so it ends the order, with the note that only the order wrote. Here and on sysLoadEvent, for the save merges back in between.
function S._endWallOrder()
  local o = S.wallOrder
  if type(o) == "table" and S._wallOnlyOrdered(o.room) then
    S.wallRaised[o.room] = nil
    if S.wallNotedAt then S.wallNotedAt[o.room] = nil end
  end
  S.wallOrder = nil
end
S._endWallOrder()
S.pulls = S.pulls or {}       -- [roomNum] = UNPRODUCTIVE pull count this ripple (progress refunds it)
S.noTactics = S.noTactics or {} -- [roomNum] = true -> fight in place (gave up)
S.entrySnap = S.entrySnap or {} -- [roomNum] = { n, id, hp } at the last pull, for the progress check
S.wallRaised = S.wallRaised or {} -- [roomNum] = true -> our icewall stands on its funnel edge
S.recon = S.recon or nil      -- { at=<epoch>, ripple=<n>, lines={...} } last fullsense
-- A save from before v4.7.433 can hold thousands of combat lines here (see S.sense): trim on load.
if S.recon and type(S.recon.lines) == "table" and #S.recon.lines > S.SENSE_MAX_LINES then
  for i = #S.recon.lines, S.SENSE_MAX_LINES + 1, -1 do S.recon.lines[i] = nil end
end

local function now()
  return (getEpoch and getEpoch()) or os.time()
end

-- ONE ROUND OF THE DENIZENS, IN SECONDS (v4.7.847). From ripple 50 they attack every 1.5 s, not every 2 (OURS, medians 1.51 s at 50 to 54, n 207, and
-- at 60 to 64, n 25), so a stay priced in rounds of 2 s was a round too cheap. Never MORE than 2 s: the table says 2.5 to 3.0 s below ripple 25, and
-- our own medians there are 2.1 to 2.5 s, so the price can only rise. 2 with no ripple or no table. Read by S._tumbleInWhy and basher/002 knownRoundPct.
function S.roundSec()
  local most = tonumber(S.HIT_RUN_ROUND_SEC) or 2
  local ripple = tonumber(M.run and M.run.ripple)
  local beat = ripple and ataxiaMobs and ataxiaMobs.beat and tonumber((ataxiaMobs.beat(ripple)))
  return beat and beat > 0 and math.min(most, beat) or most
end

function S._echo(msg)
  if M._exploreEcho then M._exploreEcho("<orange>[swarm]<reset> " .. tostring(msg))
  elseif M.echo then M.echo("[swarm] " .. tostring(msg)) end
end

-- THE DECISION LOG (misc_scripts/034, `why`; Stage 2 of docs/plans/decision-log.md). Every choice of
-- the ladder and every refusal is one `swarm` record with its reason: the text its echo prints, with
-- the colour tags removed. Frame-free (ataxia_decision): the ladder also runs inside the basher's
-- frame (the disengage asked by the danger check), and its choices are its own. `action` is the option
-- taken, or "hold" for a refusal; `refused` names the option a hold (or a choice) turned down. Built
-- only while the log is on. It changes no return value, no send and no state. Status echoes (the
-- queue reports, "healing: 62%/85%", recon) stay echoes and make no record.
function S._whyOn()
  local W = ataxiaWhy
  return (ataxia_decision and W and W.on and W.on()) and true or false
end
function S._why(action, msg, refused)
  if ataxiaWades then ataxiaWades.onTactic(action, refused, msg) end -- the wade log (020), also with `why off`
  if not S._whyOn() then return end
  local text = (tostring(msg or ""):gsub("<[%w_]+>", ""))
  ataxia_decision("swarm", action or "hold", text, refused and { skip = { { refused, "not taken" } } } or nil)
end
-- An echo that announces a choice: the same line in the main window, and its record.
function S._decide(action, msg, refused)
  S._echo(msg)
  S._why(action, msg, refused)
end

-- Config lives with the rest of the mnem settings (ataxia.settings.reporting.swarm).
function S._cfg()
  local c = (M._cfg and M._cfg()) or {}
  if type(c.swarm) ~= "table" then c.swarm = {} end
  local s = c.swarm
  if s.enabled == nil then s.enabled = true end
  s.threshold = tonumber(s.threshold) or 3
  if s.icewall == nil then s.icewall = true end -- indoors: wall the door + leap it; "maklak": only where the wall holds somebody (S._crowdWall)
  -- LEAP is Survival (18,999 lessons) or chitin greaves, FLY is wings or a ring. A player without one of them
  -- (v4.7.568): `mnem swarm leap off`, and each jump is a tumble; `mnem swarm fly off`, and no escape waits at
  -- critical health for a takeoff that the game refused.
  if s.leap == nil then s.leap = true end
  if s.fly == nil then s.fly = true end
  if s.sky == nil then s.sky = true end -- a boss who follows: rest in the air, also from a room next door (034)
  if s.kite == nil then s.kite = true end       -- outdoors swarm-followed: fly/land/hit
  if s.panic == nil then s.panic = true end     -- Roll Hide boon: tumble out at low HP
  -- 35%, not 40 (user, 2026-08-06: "we should set to do this around 35 percent health").
  s.panicAt = tonumber(s.panicAt) or 35         -- HP% that triggers the panic tumble
  -- Changing the default alone would change nothing: _cfg WRITES its defaults into the saved
  -- table, and `ataxia` is serialized wholesale, so a literal 40 is already stored. Hence the
  -- migration -- but ONE-SHOT, behind a persisted marker. `panicAt` is settable (`mnem swarm
  -- panic <n>`), and an unconditional rewrite would make 40 permanently untypeable: every
  -- _cfg() call, on every tick, would drag it back to 35 seconds after it was set.
  if not s.panicAt35 then
    s.panicAt35 = true
    if s.panicAt == 40 then s.panicAt = 35 end
  end
  -- ABSOLUTE HP floor (user, 2026-08-03: "we are entering critical health, like 3000").
  -- Percent and absolute answer different questions and BOTH matter: 40% is "this fight is
  -- going badly", 3000 is "the next hit can kill me". With a large max HP the percentage
  -- alone leaves an enormous buffer before it fires, and with a small one it fires far too
  -- early -- so whichever line is crossed FIRST wins. Set to 0 to use the percentage only.
  s.panicHp = tonumber(s.panicHp) or 3000
  s.bravadoThreshold = tonumber(s.bravadoThreshold) or 2 -- Bravado affix: hit-and-run this early
  if s.escape == nil then s.escape = true end   -- low-HP escape ladder (fly / retreat) instead of shield-in-place
  s.escapeAt = tonumber(s.escapeAt) or 35       -- HP% that triggers the escape
  s.recoverAt = tonumber(s.recoverAt) or 95     -- HP% at which a recovery hover may land (also needs aff-free)
  -- Once: the short-lived v4.7.114 default. Without the mark, `mnem swarm recoverat 75` said 75 and was 95 at the next look.
  if not s.recoverAt95 then
    s.recoverAt95 = true
    if s.recoverAt == 75 then s.recoverAt = 95 end
  end
  -- GOING BACK IN (v4.7.370, user: "if we are cured and roughly 85 percent health we should
  -- return"). The bar for re-entering a room we fled -- by the funnel's re-entry or by an escape
  -- whose only door leads back. Affliction-free as well, always.
  s.returnAt = tonumber(s.returnAt) or 85
  -- THE DYING-FAST MEMORY (2026-11-30, the Dyissan death). Seconds after the damage watchdog last
  -- said DYING FAST in which the intent to leave survives one heal: no pull hit, the escape goes
  -- first, and nothing spends the equilibrium the escape needs (S.dyingFastRecent). A new key: the
  -- `or` default is the whole migration.
  s.dyingFastMemory = tonumber(s.dyingFastMemory) or 8
  -- HIT AND RUN WHERE THE DENIZENS HIT HARD (2026-12-01, S._maybeHitRun). From wade `hitRunFrom`, in
  -- a room where one attack took `hitRunHit` health or more (user: "I mean 4K a hit here"). New keys:
  -- the `or` default is the whole migration.
  if s.hitRun == nil then s.hitRun = true end
  s.hitRunFrom = tonumber(s.hitRunFrom) or 30
  s.hitRunHit = tonumber(s.hitRunHit) or 4000
  -- THE COUNT RULE (2026-12-14, S._hitRunCountHard): from wade `hitRunCountFrom` (20), a room with
  -- `hitRunCount` (3) or more hostile denizens is fought hit and run from the first round. 0 = off.
  -- NOT written here (Gemini review, 2026-12-14): a default written into the saved settings freezes on disk,
  -- and a later default would reach new installs only. The defaults are file locals (S._hitRunCountBar,
  -- S.hitRunCountFrom); only a value the player sets (mnem swarm hitrun count) is stored.
  s.bracersId = s.bracersId or "bracers417868"  -- Bracers of Frost (ICEWALL)
  s.meltId = s.meltId or "bracers151113"        -- Bracers of Flame (melt own wall)
  return s
end

-- THE BRACERS ARE THE PLAYER'S OWN (v4.7.568). `bracersId` and `meltId` above are the maintainer's, and
-- every other player's pull sent "point bracers417868 <dir>", a refused command that took the place of the
-- wall. No bracers, or no LEAP to cross the wall with: no wall, and the plain pull.
function S._bracers(kind)
  local s = S._cfg()
  if not ataxia_bracers then return kind == "frost" and s.bracersId or s.meltId end
  return ataxia_bracers(kind, kind == "frost" and s.bracersId or s.meltId)
end

function S._icewallOn()
  local s = S._cfg()
  return s.icewall ~= false and s.leap ~= false and S._bracers("frost") ~= nil
end

-- DOES A CROWD'S STEP OUT RAISE A NEW WALL? By default yes, as the maintainer chose (2026-12-22: "We can also icewall and leap"). `mnem swarm icewall maklak`:
-- only with Maklak's Promise, or before two greater elementals. What stands against the default (OURS, the 12 raw wade records of 2026-12-21 to 12-24, two
-- counts): behind a wall just raised 23 of 57 denizens came along, after a plain step out 94 of 515, and the wall costs 3.0 s in the room (median). Whether the
-- tactic is better without it, no record can say: kb/mechanics/walls-and-jumps.md, "Does our icewall hold them?". True, or false and why.
function S._crowdWall()
  if not S._icewallOn() then return false, "the icewall is off" end
  if S._cfg().icewall ~= "maklak" or mnemMaklaksPromise == true or S._greaterCount() >= 2 then return true end
  return false, "no new wall: they walk through it without Maklak's Promise (`mnem swarm icewall on` raises it for each crowd)"
end

-- The room brief's "(indoors)" flag, via gmcp Room.Info.details.
function S._indoors()
  local det = gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.details
  if type(det) ~= "table" then return false end
  for _, d in pairs(det) do
    if d == "indoors" then return true end
  end
  return false
end

-- HEALTH MINUS THE NUMBNESS DEBT (v4.7.512). Every rung of the ladder reads these two, so the
-- swarm acts on the health we will have when numbness wears off (basher/016_Numb_Debt.lua), and
-- an echo of "LOW HP (45%)" beside a prompt at full health means exactly that. `hppRaw` is the
-- game's own number, for the one reader that must see it: the Righteous Fire detector, which
-- looks for a JUMP in health and would read a debt that expires as one.
local function hppRaw()
  return (ataxia and ataxia.vitals and tonumber(ataxia.vitals.hpp)) or 100
end

local function hpp()
  return (ataxia_effHpp and ataxia_effHpp()) or hppRaw()
end

-- Fresh HP% straight from the GMCP payload. The vitals handler below fires on the
-- same event that UPDATES ataxia.vitals -- registration order could hand hpp() the
-- PREVIOUS prompt's value, and the emergency path can't afford a stale read.
local function hppRawFresh()
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals
  local hp, max = tonumber(v and v.hp), tonumber(v and v.maxhp)
  if hp and max and max > 0 then return math.floor(hp / max * 100) end
  return hppRaw()
end

local function healthFresh()
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals
  local hp, max = tonumber(v and v.hp), tonumber(v and v.maxhp)
  if not (hp and max and max > 0) then return hpp() end
  -- HIDDEN HEALTH (2026-12-04, basher/018): a fresh reckless reading is still full and still not
  -- real; the estimate is the health this path decides on (it is no staler than the payload).
  if hp > 0 and ataxia_effHpp and ataxia_healthHidden and ataxia_healthHidden() then
    local est = ataxia_effHpp()
    if est then return est end
  end
  local pct = math.floor(hp / max * 100)
  local debt = (ataxia_numbDebt and ataxia_numbDebt()) or 0
  if debt <= 0 or hp <= 0 then return pct end
  local eff = math.floor((hp - debt) / max * 100)
  if eff < 1 then eff = 1 end -- 0 is the blackout sentinel; a debt as large as our health is 1
  return eff
end

-- FONT OF CREATION (v4.7.819, basher/016): our mana is our life, so the lower share decides. 0 still means unknown.
local function hppFresh()
  local hp = healthFresh()
  local mana = ataxia_manaIsLife and ataxia_manaIsLife()
  if mana and hp and hp > 0 then return math.min(hp, mana) end
  return hp
end

-- "Fully healed" for the recovery hover = aff-free too (user spec): broken limbs ARE
-- afflictions, so restoration cycles finish before we drop back in. Blindness/deafness/
-- curseward are deliberately KEPT as defences while bashing -- never hold the hover for
-- them (we'd float forever).
-- Afflictions that must not hold a recovery. The first four are KEPT DEFENCES or harmless
-- states -- they were never going to clear, so waiting on them just burns RECOVER_MAX.
--
-- MANALEECH joins them in v4.7.252 (user: "We do have manaleech so our mana will decrease over
-- time"), and the reason it has to be UNCONDITIONAL is worth writing down.
--
-- The PvE bash curing profile ALREADY parks manaleech at 25 (ataxia/008), so whenever that
-- profile is active `parkedAff` excuses it and this entry is redundant. But `parkedAff` returns
-- false the moment the profile is NOT active -- and the profile is opt-in, needs a server-side
-- curingset, and silently does nothing if that set was never created (see
-- ataxia/009_Curingset_State). On a character in exactly that state manaleech sits at its PvP
-- priority of 13, `S._afflicted()` is permanently TRUE while it is up, `S._reenterReady()` can
-- never pass, and every hover runs its full 60s cap. Belt as well as braces: the recovery must
-- not depend on a curing profile being installed.
--
-- CORRUPTED BREATH makes it permanent -- "Your asphyxiation resistance is increased by 66% but
-- you suffer permanent manaleech" (common; in the boon seed DB). So there is no version of
-- "wait for it to clear" that terminates, and no mana threshold that is ever reached again:
-- mana is a one-way resource for the rest of the run.
--
-- And the direction of the cost is backwards from every other affliction here: manaleech is a
-- DRAIN, so standing still does not recover from it, it pays for it. Mana is a kill condition
-- for several of our routes, so an aff that makes idling expensive is the last thing that
-- should be forcing us to idle.
--
-- Scoped to this module (the Mnemosyne swarm/recovery logic); PvP curing is untouched.
--
-- DEHYDRATED (2026-12-24): only time cures it (AFFLICTION SHOW: 45 s) and it takes some fire resistance, so the 8 s stall release always came first: 3
-- recoveries of 2026-12-22 and -23 stood at full health until then (OURS). Icefisted and indifference are not here: under their own affix 017 `wholeRipple`
-- excuses them (v4.7.798), and outside it they pass or are cured.
local AFF_IGNORE = {
  blindness = true, deafness = true, curseward = true, insomnia = true,
  manaleech = true, dehydrated = true,
}

-- The bash curing profile (ataxia/008) PARKS the junk mental spray at priority 25 so it
-- cannot outbid a potash for the eating balance. The consequence here is that those affs
-- stay up indefinitely -- so an unmodified aff-free test would never pass and every hover
-- would burn its full RECOVER_MAX cap instead of landing the moment we were healed. A
-- parked affliction is one we have DECIDED not to cure; it must not hold the hover.
-- Only while the profile is actually active, so PvP behaviour is untouched.
local function parkedAff(k)
  if not (ataxia_bashProfileActive and ataxia_bashProfileActive()) then return false end
  if not ataxia_bashCuringPrios then return false end
  local floor = (ataxiaBashProfile and ataxiaBashProfile.PARKED) or 20
  local p = ataxia_bashCuringPrios()[k]
  return type(p) == "number" and p >= floor
end

-- A boon's permanent affliction (v4.7.495, 004 `ataxia_permanentAff`) never clears, so a
-- recovery that waits for it waits out its whole RECOVER_MAX cap: Sprightly's clumsiness would
-- hold every hover. Like manaleech above, waiting buys nothing.
local function permanentAff(k)
  return ataxia_permanentAff ~= nil and ataxia_permanentAff(k) ~= nil
end

-- The afflictions that hold a recovery, sorted (v4.7.389) -- so a recovery can SAY what it is
-- waiting on, and count whether that list is shrinking. `S._afflicted()` is this list being
-- non-empty: one definition, two readers.
-- Two parked afflictions of the mind or more count while a shadowy basilisk waits in the room that we go back into (033 G.waits): his gaze counts them too.
function S._blockingAffs()
  local out = {}
  local a = ataxia and ataxia.afflictions
  if type(a) ~= "table" then return out end
  local gaze = M.gaze and M.gaze.waits and M.gaze.waits() ~= nil
  for k, v in pairs(a) do
    if not AFF_IGNORE[k] and not permanentAff(k) and (not parkedAff(k) or (gaze and M.gaze.isMind(k))) then
      if k == "unknown" then
        if type(v) == "number" and v > 0 then out[#out + 1] = "unknown(" .. v .. ")" end
      elseif v == true then
        out[#out + 1] = tostring(k)
      end
    end
  end
  table.sort(out)
  return out
end

function S._afflicted()
  return #S._blockingAffs() > 0
end

-- Current server target's id + live hp% for the hit-and-run progress check.
-- Same data chain as the bashing HUD's mob bar: denizen-state hpp (fed per prompt
-- from gmcp.IRE.Target.Info, id-guarded) with a live-GMCP fallback; negative /
-- "-1" readings mean "no data", not 0%.
function S._targetHp()
  if type(target) ~= "number" then return nil, nil end
  if ataxiaBasher_dsGet then
    local ds = ataxiaBasher_dsGet(target)
    local hp = ds and tonumber(ds.hpp)
    if hp and hp >= 0 then return target, hp end
  end
  local info = gmcp and gmcp.IRE and gmcp.IRE.Target and gmcp.IRE.Target.Info
  if info and info.hpperc and (tonumber(info.id) or target) == target then -- the row of a dead denizen is not our target's
    -- Parens truncate gsub's count return -- tonumber(str, count) reads it as a BASE
    -- and errors (the live Psion battlerage failure; same trap, latent copy).
    local hp = tonumber((tostring(info.hpperc):gsub("%%", "")))
    if hp and hp >= 0 then return target, hp end
  end
  return target, nil
end

-- Threshold, optionally depth-scaled: at/past ripple `deepAt`, use `deepThreshold`.
function S.threshold()
  local s = S._cfg()
  local ripple = (M.run and tonumber(M.run.ripple)) or 0
  local t = s.threshold
  if s.deepAt and s.deepThreshold and ripple >= tonumber(s.deepAt) then
    t = tonumber(s.deepThreshold)
  end
  -- BRAVADO (v4.7.206, user rule): "we need to hit and run at two denizens instead of 3 as it
  -- can get pretty wild". The affix strips shields, prismatic barriers and blood barriers, so
  -- the hit-and-run IS the mitigation -- there is nothing else left to absorb a bad round, and
  -- as the user put it, "we will never know our health pool". CLAMPS DOWN only: a threshold
  -- already at 2 (or a deep-ripple 2) is left alone, and a higher one is pulled in rather than
  -- overwritten, so the setting still means something the rest of the time.
  if mnemBravado then t = math.min(tonumber(t) or 3, tonumber(s.bravadoThreshold) or 2) end
  return t
end

-- ---------------------------------------------------------------------------
-- GREATER ELEMENTALS: ONE AT A TIME (v4.7.431, user: "When fighting elementals, we want to only
-- fight one greater at a time. Therefore, it is important to isolate the greaters by tumbling out,
-- icewall, leap, etc when in a wade.")
-- ---------------------------------------------------------------------------
-- The count above gives every denizen 1, so two greaters alone (or two greaters and a lesser)
-- sat below the threshold of 3 and got no tactic. A room with 2+ greaters now starts the same
-- pull / wall / tumble cycle as a swarm does. The name rule is a PATTERN ("greater fire
-- elemental", "greater earth elemental", any later type); `mnem swarm greater add <text>` adds
-- plain substrings for other mobs the user wants to meet one at a time.
--
-- "Both follow" is deliberately NOT special (user: fight both there): S._checkPursuit asks
-- S._crowded too, so two greaters that follow the pull stamp pursuedAt and we fight them.
S.GREATER_PATTERNS = { "greater %a+ elemental" }

function S._isGreater(name)
  if type(name) ~= "string" then return false end
  local s = S._cfg()
  if s.greater == false then return false end
  local low = name:lower()
  for _, p in ipairs(S.GREATER_PATTERNS) do
    if low:find(p) then return true end
  end
  if type(s.greaterExtra) == "table" then
    for _, x in ipairs(s.greaterExtra) do
      if type(x) == "string" and x ~= "" and low:find(x:lower(), 1, true) then return true end
    end
  end
  return false
end

local function ownDenizen(name)
  if not ataxiaBasher_isOwnDenizen then return false end
  local ok, r = pcall(ataxiaBasher_isOwnDenizen, name)
  return ok and r == true
end

-- Greaters in the room we stand in (gmcp Char.Items, own denizens excluded like the 008 counts). `kinds`: those of a room next door, as we last saw them.
function S._greaterCount(kinds)
  local n, dz = 0, type(kinds) == "table" and kinds or ataxia and ataxia.denizensHere
  if type(dz) ~= "table" then return 0 end
  for _, name in pairs(dz) do
    if S._isGreater(name) and not ownDenizen(name) then n = n + 1 end
  end
  return n
end

-- LAST WORD IN A CROWD (2026-12-02). A denizen that dies explodes for unblockable damage. With 2 or
-- more denizens here, the fight goes on after that damage, so both health lines keep one explosion
-- in reserve. With 1 denizen its death ends the fight, and the explorer's 90% hold covers it.
-- The size is the last one we read (trigger 118); 2050 is our one capture until then
-- (kb/raw/live/mnemosyne_last_word_explosion_2026-12-02.txt).
S.LAST_WORD_BOOM = 2050

function S.boomReserve()
  if not mnemLastWord then return 0 end
  local n, dz = 0, ataxia and ataxia.denizensHere
  if type(dz) ~= "table" then return 0 end
  for _, name in pairs(dz) do
    if not ownDenizen(name) then n = n + 1 end
  end
  if n < 2 then return 0 end
  return tonumber(ataxiaTemp and ataxiaTemp.lastWordBoom) or S.LAST_WORD_BOOM
end

local function boomPct()
  local raw = S.boomReserve()
  local v = ataxia and ataxia.vitals
  local max = tonumber(v and v.maxhp) or tonumber(gmcp and gmcp.Char and gmcp.Char.Vitals and gmcp.Char.Vitals.maxhp)
  if raw <= 0 or not max or max <= 0 then return 0 end
  return math.ceil(raw / max * 100)
end

-- THE health lines the escape decisions read: the escape line and the panic line (percent), and the
-- panic floor (raw health; 0 = off).
-- HIDDEN HEALTH (2026-12-04, the maintainer: "we need to be more conservative because we cannot see
-- our health"). While recklessness hides our health (basher/018) the decisions read an estimate, and
-- an estimate can be wrong both ways, so the escape line is at least HIDDEN_ESCAPE_AT. In ripple 45
-- the boss killed us 20 s after we engaged at an unknown health (death 2). Replayed (test_hidden_
-- health_2026_12_04.lua), the estimate crosses 50% 4.1 s before that death and 35% only 2.2 s
-- before it. Only the escape line: the panic line and the floor keep their numbers.
-- A FILE LOCAL, NOT `S.X = S.X or ...` (2026-12-04 review): `S` is saved, so the first save froze the
-- number on the profile and a later change of it in the code never reached that player. The nil
-- below drops a value an earlier save carried.
local HIDDEN_ESCAPE_AT = 50
S.HIDDEN_ESCAPE_AT = nil
-- ECHO OF NEMURITOAURE (2026-12-11). The boon: "You take 25% less physical damage, but falling below 35% health
-- causes you to become transfixed and lose the benefit for 7 seconds. This can only occur once every 7 seconds."
-- (010_Boon_Seed). At our default escape line (35) the escape and the last stand act at the very moment the boon
-- transfixes us: in ripple 48 (death record 2026-12-11_144044) it held us transfixed 21.65 s and stopped the escape
-- tumble 3 s before death 3. So while we hold it the line is at least NEMURITOAURE_ESCAPE_AT: the boon's 35% plus
-- 20 points, room for one 4.0 s tumble (kb: a tumble takes 4.0 s) at about -900 HP/s on our 18,086 maximum health
-- (20%; one nightmare and a kill's bleed ran about -450 HP/s, two nightmares and the bleed about -1,000). The 7 s
-- of transfix at -450 HP/s cost about 3,150 health (17%), which the same margin covers. A file local, not saved;
-- the saved `escapeAt` stays as it is.
--
-- A SAFE BAND BELOW THE STAND'S RELEASE (review of v4.7.662). The last stand starts at this line and lets go at
-- `ataxiaBasher.lastStandRelease` (70) with no cooldown. Under Last Word the line also carries one explosion (boomPct,
-- 16 points of 13,000 health), so 55 + 16 = 71 reached the release: the stand ended and started again on every prompt
-- (`cq all` + `touch shield` each time), and even 67 left a 3-point band that one sip crosses. So the RAISE never goes
-- above release - NEMURITOAURE_RELEASE_MARGIN (15 points: 70 - 15 = 55, the line itself at the default release; 15% is
-- 2,713 of our 18,086 health, near one elixir sip of about 3,200, so a stand that starts gets about a sip of healing
-- before it lets go). The cap only limits the raise: the line is never below what it is without the boon.
--
-- WHEN WE HOLD IT (review of v4.7.662). The flag `mnemNemuritoaure` (004 M.BOON_FLAGS): set by the verified claim, a
-- combo reward and the BOONS list in the tower (trigger 013); set to FALSE at run start and at the confirmed run end
-- (M.clearBoonFlags). Only in the tower (`ataxiaBasher.inMnemosyne`): a paused climb outside, the World Tree's last
-- stand and the Runewarden's Bulwark (basher/002) read the plain line. A flag that is NIL was never set since Mudlet
-- started (a restart in the middle of a run, before a BOONS list): then the run's claims (M._heldBoons) answer. A
-- FALSE flag is a run start or end, so an old run's claims cannot raise the line before the new run's ripple 1.
local NEMURITOAURE_ESCAPE_AT = 55
local NEMURITOAURE_RELEASE_MARGIN = 15
local NEMURITOAURE = "Echo of Nemuritoaure"
local function nemuritoaureHeld()
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return false end
  if mnemNemuritoaure ~= nil then return mnemNemuritoaure == true end
  local held = M._heldBoons and M._heldBoons()
  return type(held) == "table" and held[NEMURITOAURE] == true
end
-- The line without the boon (the saved one, raised while health is hidden, plus one Last Word explosion) and, while we
-- hold the boon and it raises the line, the raised line. Side-effect-free.
local function escapeLines()
  local at = tonumber(S._cfg().escapeAt) or 35
  if ataxia_healthHidden and ataxia_healthHidden() then
    at = math.max(at, HIDDEN_ESCAPE_AT)
  end
  local plain = at + boomPct()
  if not nemuritoaureHeld() then return plain, nil end
  local release = tonumber(ataxiaBasher and ataxiaBasher.lastStandRelease) or 70
  local raised = math.min(NEMURITOAURE_ESCAPE_AT + boomPct(), release - NEMURITOAURE_RELEASE_MARGIN)
  if raised <= plain then return plain, nil end
  return plain, raised
end
-- Why the escape line is raised above the plain one, or nil. Side-effect-free.
function S.escapeLineWhy()
  local _, raised = escapeLines()
  if not raised then return nil end
  return NEMURITOAURE .. ": below 35% it transfixes us for 7 s, so the escape and the last stand act at " .. raised .. "%"
end
-- Side-effect-free (the last stand's lastStandWanted and the kite's K.wanted read it as such).
function S.escapeLine()
  local plain, raised = escapeLines()
  return raised or plain
end
-- The boon was latched (004 M.latchBoonFlag, once a run): say the rule once and record it.
function S.onNemuritoaureHeld()
  local plain, raised = escapeLines()
  local why = S.escapeLineWhy()
  if not why then return end
  if M.echo then M.echo(why .. " (without it the line is " .. plain .. "%).") end
  if ataxia_decision then pcall(ataxia_decision, "swarm", "escape line " .. raised .. "%", why) end
end
-- DYING FAST COUNTS DOWN TO THE TRANSFIX, NOT TO 0 (2026-12-14, death 2026-12-11_143519, ripple 48). While we hold
-- the boon, 35% of our maximum is where we stop acting, and a tumble keeps us in the room for 4 s. At 14:35:06.376 we
-- had 13390 of 18320 and took about 2150 a second: 6.2 s to death, so the plain alarm (dangerTTL, 6 s) was silent,
-- but 3.2 s to 35%. It fired at 10.5, the balance let the tumble go at 12.011, and the boon transfixed us at 15.524,
-- 0.5 s before we landed. The 55% line above could not help: we were at 66% when the tumble started.
--   * The horizon is the tumble itself (S.TUMBLE_SEC). 4.0 s: OURS, 21 timed tumbles in the raw logs landed 3.91 to 4.09 s
--     after "You begin to tumble". The 6 s of dangerTTL was tried on the 43 death logs: 53 of its 144 alarms came in
--     fights where nothing followed. With 4 s, 22 of 121, and all 3 in the ripple where we held the boon were right
--     (health went on to 18%, 33% and 8%).
--   * A BURST IS NO RATE: the samples must really span ataxiaBasher_dmgMinSpan (3 s). Two blows and a bleed in 1.7 s
--     (14:35:00.5: 5348 at 77%) do not fire it; the plain alarm still judges them.
--   * THE DAMAGE GOES ON (review, 2026-12-14; ataxiaBasher_damageShape): at least two attacks more than 1 s apart, none with
--     more than TRANSFIX_ONE_HIT of the total, the last one at most TRANSFIX_QUIET s ago. One burst of 5900 and then
--     nothing fired it 3 s later at 75%. Two thirds, not 60%: in that death the kill's bleed was 66% of the window at 06.376, and
--     60% would have waited until 08.962.
--   * Only when the way out IS a 4 s tumble that can go NOW (S._tumbleOut): the Roll Hide shed with every gate of the
--     panic, or a leg out or ice with a door that no rule refuses. A leap leaves at once, and so does a tumble with
--     Acrobat. With no way out the alarm would only hold the class cure and the DIAGNOSE for an escape that never comes
--     (S._dyingFastAt, ataxia_escapeOwnsEq).
-- Read by ataxiaBasher_isDamageRateExtreme (basher/001), the one owner of the alarm. Side-effect-free. Returns true and
-- the seconds to 35%, or false and why not.
S.TUMBLE_SEC = 4
local TRANSFIX_ONE_HIT = 2 / 3
local TRANSFIX_QUIET = 1.5
-- Would an escape on this prompt be a 4 s tumble, and may it go? True, or false and why not. Asked only by the alarm
-- below, which its own readers ask in turn (S._escapeBoundWhy, S._dyingFast): the flag answers a nested question
-- with "no", so they judge by the plain rate.
local askingTumble = false
function S._tumbleOut(hpp)
  if askingTumble then return false, "asked inside its own answer" end
  askingTumble = true
  local ok, can, why = pcall(function()
    if mnemRollHide == true and not S._terrorSheds() and S._cfg().panic ~= false then
      local dir, no = S.panicTumbleReady(hpp, true)
      if dir then return true end
      return false, no
    end
    if S.moveLocked() then return false, "a tumble is in flight" end -- as S.panicTumbleReady: the escape has gone
    if not S._indoors() and S._canHover(true) then return false, "the way out is the hover" end
    local dir = S._backDir() or S._leftAliveSwapDoor() or S._panicDir()
    if not dir then return false, "no exit to go through" end
    local walk = S._walkWatch(dir) -- a walk of ours that waits at that door is no tumble either
    if S.moveVerb(dir) ~= "tumble" or S._hurtWalks(dir, walk and walk.hurtWalk) then return false, "the way out is no tumble" end -- the verb depends on the door (our wall)
    local block = S._retreatBlock(dir)
    if block then return false, block end
    return true
  end)
  askingTumble = false
  if not ok then return false, "the check failed: " .. tostring(can) end
  return can, why
end
function S.transfixAlarm(hp, rate, span)
  if not nemuritoaureHeld() then return false, "Echo of Nemuritoaure is not held" end
  hp, rate = tonumber(hp), tonumber(rate)
  local max = tonumber(ataxia and ataxia.vitals and ataxia.vitals.maxhp)
  if not (hp and rate and rate > 0 and max and max > 0) then return false, "no health or rate reading" end
  if (tonumber(span) or 0) < (tonumber(ataxiaBasher_dmgMinSpan) or 3) then return false, "a burst, not a rate yet" end
  local room = hp - max * 0.35
  if room <= 0 then return false, "already under 35%" end
  local secs = room / rate
  if secs > S.TUMBLE_SEC then return false, string.format("%.1f s to 35%%", secs) end
  if not ataxiaBasher_damageShape then return false, "no damage record loaded" end
  local n, apart, share, quiet = ataxiaBasher_damageShape()
  if not n or n < 2 or apart <= 1 then return false, "one burst, not damage that goes on" end
  if share > TRANSFIX_ONE_HIT then return false, string.format("one attack is %d%% of it", share * 100) end
  if quiet > TRANSFIX_QUIET then return false, string.format("no hit for %.1f s", quiet) end
  local held = M._heldBoons and M._heldBoons()
  if type(held) == "table" and held["Acrobat"] then return false, "Acrobat: the tumble lands at once" end
  local can, why = S._tumbleOut(math.floor(hp * 100 / max))
  if not can then return false, why end
  return true, secs
end
-- The same question on this prompt's readings, as words for the DYING FAST lines, or "".
function S._transfixWords()
  if not (ataxiaBasher_incomingRate and ataxiaBasher_safeHp) then return "" end
  local rate, span = ataxiaBasher_incomingRate()
  local on, secs = S.transfixAlarm(ataxiaBasher_safeHp(), rate, span)
  if not on then return "" end
  return string.format(", ~%.1fs to the 35%% where %s transfixes us (a tumble takes %d s)", secs, NEMURITOAURE, S.TUMBLE_SEC)
end
function S.panicLine() return (tonumber(S._cfg().panicAt) or 35) + boomPct() end
function S.panicFloor()
  local floor = tonumber(S._cfg().panicHp) or 0
  if floor <= 0 then return 0 end
  return floor + S.boomReserve()
end

-- THE one owner of "this room needs a tactic". `n` is the room's denizen count (the caller has it).
-- Returns crowded, reason, greaters.
-- `kinds`: only these of them (S._checkPursuit after a shed); nil is everybody here.
function S._crowded(n, kinds)
  n = tonumber(n) or 0
  local g = S._greaterCount(kinds)
  if g >= 2 then return true, g .. " greater elementals", g end
  if n >= S.threshold() then return true, n .. " denizens", g end
  return false, nil, g
end

function S._enabled()
  return S._cfg().enabled == true
    and M.explore ~= nil and M.explore.on == true
    and ataxiaBasher ~= nil and ataxiaBasher.enabled == true
    and ataxiaBasher.manual == true -- areabash mid-tower would nextRoom() via the mapper
end

-- Validated direction back to the just-cleared room: must exist, be PLANAR (never
-- pull "up" into the holding room -- the first grid room's entry is `down`), and be
-- adjacency-verified against the reported-exit graph (a stale fromDir after a
-- non-explorer move must not route us somewhere random). Pure; unit-tested.
-- Returns shortBack, longBack, shortForward (funnel->swarm re-entry dir), or nil.
-- ---------------------------------------------------------------------------
-- The swarm that follows, the U-turn, ice and entanglement (v4.7.370) -- see the constants above
-- ---------------------------------------------------------------------------
-- One line per reason, not one per prompt: an alarm nobody can read past is not an alarm.
function S._sayOnce(key, msg, action, refused)
  if action then S._why(action, msg, refused) end -- the decision log: every call (the echo is throttled)
  local said = S._said or {} -- one clock for each reason (v4.7.847): two reasons that took turns were echoed on every call
  S._said = said
  local age = now() - (tonumber(said[key]) or -math.huge)
  if age >= 0 and age < (tonumber(S.SAY_EVERY) or 5) then return end
  said[key] = now()
  S._echo(msg)
end
-- A refusal that starts no clock is asked again on every prompt (v4.7.847): its row is due once a second. Session state.
function S._rowDue(key)
  ataxiaTemp = ataxiaTemp or {}
  local t = ataxiaTemp.mnemRowAt or {}
  ataxiaTemp.mnemRowAt = t
  local age = now() - (tonumber(t[key]) or -math.huge)
  if age >= 0 and age < 1 then return false end
  t[key] = now()
  return true
end

-- WHO CHASES (the maintainer, 2026-12-21, from a high-level basher: "Kiting mobs that chase away from other mobs is big.
-- Learning the mobs matters"; kb/raw/live/2026-12-21_basher_advice.txt, ANOTHER PLAYER, not confirmed). Ours is measured:
-- each ground retreat records which denizens were with us (by id) and, CHASE_JUDGE_AT s after the landing, which of them
-- stand in the landing room. ataxiaBasher.chaseRecord[mobKey] = { left = n, followed = n } (saved; small counts). The seed
-- is OURS, the wade 2026-12-21_094634 (Runewarden, 1 wade): one count per kind per step out with the door open (no icewall
-- or wall of thorns in either room), left = steps out with the kind present, followed = steps out after which one of that
-- kind stood with us within 5 s. Method and table: kb/mechanics/denizen-chase.md. S.chases(name) reads seed + saved.
local CHASE_MIN = 3      -- steps out for "chases" (2 when every one of them was followed)
local CHASE_STAY_MIN = 8 -- steps out for "stays": a kind that stayed in 3 steps out may have stayed for a wall or a slain mate
local CHASE_VERSION = 1  -- the saved record is thrown away when its version is older (a change in how it is counted)
local CHASE_JUDGE_AT = 1.5 -- s after landing (S.PURSUIT_SETTLE); nightmare delays: 0.65 median, 6 of 10 at 0.76 to 0.94 s
local CHASE_WATCH = 5    -- s after landing a late arrival of a known id still corrects a "stayed" to "followed"
local CHASE_STAY_WINDOW = 1.5 -- the funnel wait when every kind here is known to stay (S._funnelWindow)
-- { steps out with the kind, steps out it followed } (open door, OURS 2026-12-21_094634); the ids are in kb/mechanics/denizen-chase.md.
-- Left out: kinds seen as 1 or 2 ids (steel malagma 2, Arcadian sentry, Tsol'dasi warrior, watch spiderling 1): one mob's habit.
local CHASE_SEED = {
  ["iron malagma"] = { 15, 0 }, ["invar malagma"] = { 9, 0 },
  ["lean dirangi"] = { 10, 0 }, ["sleek dirangi"] = { 6, 0 },
  ["arcadian archer"] = { 9, 0 }, ["accursed skeleton"] = { 5, 0 }, ["dryad handmaiden"] = { 4, 0 },
  ["undead knight"] = { 10, 1 },
  ["manifested nightmare"] = { 8, 8 }, ["dream horror"] = { 2, 2 }, ["lava wyrm"] = { 2, 2 },
}
S.CHASE_SEED = CHASE_SEED

-- WHAT THE GAME SAYS OF A KIND (2026-12-21): CONSIDER prints "It will track foes who flee." and "It will block those who attempt to
-- flee." (trigger 771 learns them on ataxiaBasher.denizenResist[mobKey].tracks / .blocks). The seed is what our logs hold: CONSIDER goes
-- out once for each name and form of its output (basher/001 CONSIDER_REV). t = tracks, b = blocks, a sentence that was
-- printed; a letter that is missing says nothing. It agrees with what we saw: kinds with the line followed 18 of 20 steps out, the kinds
-- asked without it 0 of 89 within 1.5 s (OURS, one wade; kb/mechanics/denizen-chase.md).
local CONSIDER_SEED = {
  ["ramean, the arcadian gatekeeper"] = "t", ["vampire noblewoman"] = "t", ["dream horror"] = "t", ["towering black-skinned daemon"] = "t",
  ["crimson-skinned daemon"] = "t", ["trained dwarven sentry"] = "t", ["dwarf initiate"] = "t", ["undead squire"] = "t",
  ["errant firestorm elemental"] = "t", ["unbound firestorm elemental"] = "t", ["errant frost elemental"] = "t", ["dr. kortoxian"] = "t",
  ["elite quisalis assassin"] = "t", ["tash'la interceptor"] = "t",
  ["rajamala slaver"] = "tb", ["manifested nightmare"] = "tb", ["delosian guard"] = "tb", ["ursu man"] = "b",
}
S.CONSIDER_SEED = CONSIDER_SEED

-- Does CONSIDER say that this kind (a mob key) tracks, and that it blocks? Two booleans; false is "not said", never "no".
function S._considerSays(key)
  local seed = CONSIDER_SEED[key] or ""
  local rows = ataxiaBasher and ataxiaBasher.denizenResist
  local row = type(rows) == "table" and rows[key]
  if type(row) ~= "table" then row = {} end
  return row.tracks == true or seed:find("t", 1, true) ~= nil, row.blocks == true or seed:find("b", 1, true) ~= nil
end

-- The saved record, or nil. `make`: create it. A record of an older version is thrown away (CHASE_VERSION).
function S._chaseTable(make)
  if not ataxiaBasher then return nil end
  if (tonumber(ataxiaBasher.chaseRecordV) or 0) < CHASE_VERSION then
    if type(ataxiaBasher.chaseRecord) == "table" and next(ataxiaBasher.chaseRecord) ~= nil and not make then
      return nil -- stale: unread until the next write replaces it
    end
    ataxiaBasher.chaseRecord, ataxiaBasher.chaseRecordV = nil, nil
  end
  if type(ataxiaBasher.chaseRecord) ~= "table" then
    if not make then return nil end
    ataxiaBasher.chaseRecord = {}
  end
  if make then ataxiaBasher.chaseRecordV = CHASE_VERSION end
  return ataxiaBasher.chaseRecord
end

-- `mnem swarm chases`: the record and what S.chases says of each kind. Returns lines.
function S.chaseLines()
  local keys, seen = {}, {}
  for k in pairs(CHASE_SEED) do keys[#keys + 1] = k; seen[k] = true end
  local t = S._chaseTable(false)
  local function add(k) if not seen[k] then keys[#keys + 1] = k; seen[k] = true end end
  for k in pairs(t or {}) do add(k) end
  for k in pairs(CONSIDER_SEED) do add(k) end
  for k, row in pairs((ataxiaBasher and type(ataxiaBasher.denizenResist) == "table" and ataxiaBasher.denizenResist) or {}) do
    if type(row) == "table" and (row.tracks or row.blocks) then add(k) end
  end
  table.sort(keys)
  local out = {}
  for _, k in ipairs(keys) do
    local c, why = S.chases(k)
    local _, blocks = S._considerSays(k)
    out[#out + 1] = (c == true and "chases" or c == false and "stays" or "unknown") .. "  " .. why
      .. (blocks and "; CONSIDER: it blocks who tries to flee" or "")
  end
  for k in pairs(ataxiaBasher and type(ataxiaBasher.dragKinds) == "table" and ataxiaBasher.dragKinds or {}) do
    out[#out + 1] = "drags us out of the air  " .. tostring(k) .. ": seen, no flight where one stands"
  end
  return out
end

function S.chaseReset()
  if ataxiaBasher then ataxiaBasher.chaseRecord, ataxiaBasher.chaseRecordV, ataxiaBasher.dragKinds = nil, nil, nil end -- who drags a flyer down, too (034)
  S._chasePend = nil
end

-- True (it follows a step out), false (it stays), or nil (unknown or mixed), and why.
function S.chases(name)
  local key = type(name) == "string" and ((ataxiaBasher_mobKey and ataxiaBasher_mobKey(name)) or name:lower()) or nil
  if not key then return nil, "no name" end
  local left, followed = 0, 0
  local seed = CHASE_SEED[key]
  if seed then left, followed = seed[1], seed[2] end
  local rec = ataxiaBasher and S._chaseTable(false) and ataxiaBasher.chaseRecord[key]
  if type(rec) == "table" then
    left = left + (tonumber(rec.left) or 0)
    followed = followed + (tonumber(rec.followed) or 0)
  end
  local count = key .. ": " .. followed .. " of " .. left .. " steps out followed"
  if left >= 2 and followed == left then return true, count end -- every step out, even two
  -- Our own record has no verdict yet: what the game says of the kind stands in for it. With a verdict, or CHASE_MIN steps out that
  -- are mixed, what we saw wins. No line is no answer, so this never says "stays".
  if left < CHASE_MIN and (S._considerSays(key)) then
    return true, key .. ": known to track who flees, by CONSIDER or by a flight after us (" .. followed .. " of " .. left .. " steps out followed)"
  end
  if left < CHASE_MIN then return nil, key .. ": only " .. left .. " steps out seen (under " .. CHASE_MIN .. ")" end
  if followed * 100 >= left * 70 then return true, count end
  if followed * 100 <= left * 15 then
    if left < CHASE_STAY_MIN then return nil, count .. " (stays so far; " .. CHASE_STAY_MIN .. " steps out needed)" end
    return false, count
  end
  return nil, count .. " (mixed)"
end

-- Every kind in `kinds` (mob keys) known to stay, and there is at least one. True, or false and the reason.
function S._allStay(kinds)
  if type(kinds) ~= "table" or #kinds == 0 then return false, "no kinds recorded" end
  local last
  for _, k in ipairs(kinds) do
    local c, why = S.chases(k)
    if c ~= false then return false, why end
    last = why
  end
  return true, #kinds == 1 and last or (#kinds .. " kinds, all known to stay")
end

-- At a retreat's note: the hostile denizens with us, id -> kind. Nothing when an icewall or Maklak's wall stands, Terror of the Skies sheds
-- them (both stop a follower for another reason), or the kind summoned us this ripple (its "following" is a summon). `all`: every one of them, for
-- S._followedUs, which asks who came along and not why.
local function chaseIdsHere(from, all)
  if not all and S._terrorSheds and S._terrorSheds() then return nil end -- Roll Hide sheds only a tumble: S.onShed drops the record then
  local summoner = ataxiaTemp and type(ataxiaTemp.mnemSummoner) == "table" and ataxiaTemp.mnemSummoner.key
  local own, out, any = ataxiaBasher_isOwnDenizen, {}, false
  for id, name in pairs((ataxia and ataxia.denizensHere) or {}) do
    if type(name) == "string" and not (own and own(name)) and not (ataxiaBasher_isMount and ataxiaBasher_isMount(id)) then
      local key = (ataxiaBasher_mobKey and ataxiaBasher_mobKey(name)) or name:lower()
      if all or key ~= summoner then out[tostring(id)] = key; any = true end
    end
  end
  return any and out or nil
end

-- The landing is read: judge it CHASE_JUDGE_AT s later in that room, once its denizen list is that room's.
function S._chaseArm(r)
  if not (r and r.chaseIds) then return end
  local cur = M.map and M.map.current
  -- A wall of ours on either side stopped them, not their nature. The wall is raised AFTER the retreat is noted
  -- (S._escapeCmds), so it is read here, at the landing, and again at the judging.
  local W = S.wallRaised
  if W and (W[r.from] or (cur ~= nil and W[cur])) then return end
  S._chasePend = { ids = r.chaseIds, seen = {}, landedAt = now(), room = cur, from = r.from }
end

-- A denizen of ours was slain: it cannot follow or stay. Called by S.onSlain.
function S._chaseSlain(id)
  if id == nil then return end
  local k = tostring(id)
  local r, p = S._retreat, S._chasePend
  if r and r.chaseIds then r.chaseIds[k] = nil end
  if p then
    p.ids[k] = nil
    if p.verdict and p.slain then p.slain[k] = true end
  end
end

local function chaseBump(key, followed)
  local t = S._chaseTable(true)
  if not t then return end
  local rec = t[key]
  if type(rec) ~= "table" then rec = {}; t[key] = rec end
  rec.left = (tonumber(rec.left) or 0) + (followed ~= "late" and 1 or 0)
  rec.followed = (tonumber(rec.followed) or 0) + (followed and 1 or 0)
end

-- `again`: the short second wait ends with nobody (S._noteStayed, 2026-12-24). It is counted at S.FOLLOW_AGAIN s: a wait that somebody ends is always
-- counted, and with only those the saved record would lean to "follows".
function S._chaseJudge(again)
  local p = S._chasePend
  if not p then return end
  local cur = M.map and M.map.current
  local age = now() - p.landedAt
  local W = S.wallRaised
  if cur ~= p.room or age > 20 or (W and (W[p.from] or W[p.room])) then S._chasePend = nil; return end -- moved on, or walled
  if S._roomListFresh and not S._roomListFresh() then return end
  local fresh = {}
  for id in pairs((ataxia and ataxia.denizensHere) or {}) do
    local k = tostring(id)
    if p.ids[k] and not p.seen[k] then p.seen[k] = true; fresh[#fresh + 1] = k end
  end
  if not p.verdict then
    if age < (again and S.FOLLOW_AGAIN or CHASE_JUDGE_AT) then return end
    local per = {}
    for id, key in pairs(p.ids) do
      if p.seen[id] then per[key] = true elseif per[key] == nil then per[key] = false end
    end
    for key, followed in pairs(per) do chaseBump(key, followed) end
    p.verdict, p.slain = per, {}
    return
  end
  -- Judged already: a known id that stood elsewhere when we judged and is here now was only slow (a stayer is not slain).
  for _, k in ipairs(fresh) do
    local key = p.ids[k]
    if key and p.verdict[key] == false then
      p.verdict[key] = true
      local t = S._chaseTable(true)
      local rec = t and t[key]
      if rec then rec.followed = (tonumber(rec.followed) or 0) + 1 end
    end
  end
  if age > CHASE_WATCH then S._chasePend = nil end
end

-- THE ONE RETREAT IS SPENT ON THE LANDING (v4.7.482). Not when it is sent: a refused leap or a lost
-- tumble left us where we were, and must not cost the retreat that can still save us.
--
-- WHOEVER ASKS FIRST RECORDS IT (v4.7.483, from a death: "We tumble out, successfully and then
-- tumble back IN????"). A landing's GMCP comes before its text, and gmcp.Room.Info lifts escape
-- mode, so the basher's vitals handler ran its danger check with the map already moved and our own
-- onVitals still to come. The disengage read a latch nobody had armed, then wrote its retreat over
-- the record of the one that had just landed, so the landing was never seen at all. Every reader
-- and writer of the record comes through here first, and handler order stops mattering.
function S._noteLanding()
  local r = S._retreat
  if not r or r.landedAt then return end
  -- Older than 15 s and never landed: forgotten, as S._checkPursuit does; it spends no latch (Gemini round 5).
  if (now() - (tonumber(r.at) or now())) > 15 then S._retreat = nil; return end
  local cur = M.map and M.map.current
  if not cur or cur == r.from then return end
  r.landedAt = now()
  local rolled = mnemRollHide == true and not S._terrorSheds() -- a tumble under Roll Hide sheds them, any other step does not
  local tumbled = rolled and (S.tumbleSentRecently() or S._shedLately(r.landedAt))
  if tumbled then r.chaseIds = nil end -- shed: who does not come says nothing about its kind
  r.shed = tumbled or nil -- S._checkPursuit: who is here and did not stand beside us lives here
  S._chaseArm(r)
  S.retreatSpentAt = now()
  if ataxiaTemp then
    local left = S._pullLeft(r.from)
    if r.bossStep and not left then -- an escape's step from a boss alone (S._bossStepFirst): who is left there is him, until he is seen here (S._trackLeft)
      local rec = type(ataxiaTemp.mnemLeftRooms) == "table" and ataxiaTemp.mnemLeftRooms.rooms[r.from]
      if type(rec) == "table" and type(rec.ids) == "table" then
        left = {}
        for id in pairs(rec.ids) do left[id] = true end
      end
    end
    ataxiaTemp.mnemPullIds = nil
    ataxiaTemp.mnemWalkedOut = rolled and not tumbled and (not S._escaping or r.bossStep) and { room = cur, from = r.from, at = now(), left = left, boss = r.bossStep, priest = r.priestStep, with = r.with, ripple = (M.run and tonumber(M.run.ripple)) or 0 } or nil
  end
  local tried = tonumber(ataxiaTemp and ataxiaTemp.mnemBleedTryAt)
  if tried and now() - tried <= 15 then ataxiaTemp.mnemBleedLeftAt = now() end
  if ataxiaTemp then ataxiaTemp.mnemBleedTryAt = nil end
  -- The latch's ripple (S._handLatchCheck, 2026-12-14): stamped with the latch, cleared with it.
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.mnemSpentRipple = (M.run and tonumber(M.run.ripple)) or 0
end

-- A WALK DOES NOT USE UP THE TUMBLE (v4.7.814, its review). The one retreat is for a way out that did not shake them. With Roll Hide
-- a pull walks, so that they follow: the landing spent the retreat and "the swarm follows every retreat" was said, and at 30% next
-- door the panic and the ladder both refused, with the boon in hand. So in the room where the step out of a pull or a hit and run
-- ended without a tumble, with a denizen there, one tumble is still ours. An ESCAPE's landing keeps the rule of v4.7.482 (what comes
-- there we kill), and an empty room has nobody to shed. The tumble's own landing ends it.
-- Read by S._spentExemption, S._retreatBlock and S.panicTumbleReady; S.moveVerb makes the escape a tumble. Side-effect-free.
-- `dir`, the door it would take: not back into the room we walked out of while some of them stayed there (S._doorToTheRest).
function S._tumbleUnused(dir)
  if mnemRollHide ~= true or S._terrorSheds() then return false end
  local w, cur = ataxiaTemp and ataxiaTemp.mnemWalkedOut, M.map and M.map.current
  if type(w) ~= "table" or cur == nil or w.ripple ~= ((M.run and tonumber(M.run.ripple)) or 0) then return false end
  -- SUMMONED BACK into the room we walked out of (the last look at v4.7.848): the walk did not hold, the tumble is still ours. Only at the last stand's
  -- health and where no stand holds him: his summons may beat a tumble too, and a shield is better than a second one. No record shows a boss that summons.
  local sm = ataxiaTemp.mnemSummoner
  local back = w.from == cur and type(sm) == "table" and sm.ripple == w.ripple and w.at and (tonumber(sm.at) or 0) >= w.at
    and ataxiaBasher_lastStandCannot and ataxiaBasher_lastStandCritical(hpp()) and ataxiaBasher_lastStandCannot(hpp()) ~= nil
  if w.room ~= cur and not back then return false end
  if not (M._roomHasDenizens and M._roomHasDenizens()) then return false end
  if dir then
    local rest = S._doorToTheRest(dir)
    if rest then return false, "the way out goes back to " .. rest .. " that did not follow -- fighting here" end
  end
  return true, "we walked out and they followed; a Roll Hide tumble still sheds them"
end

-- Record the room a retreat (or a pull) is leaving, so we can see afterwards whether it worked.
function S._noteRetreat(from)
  if not from then return end
  if M.gaze and M.gaze.mark then M.gaze.mark(from) end -- the shadowy basilisk's room (033): our way back in waits for the mind
  -- Who stands in the room that we leave (v4.7.833, S._stayedIn): for every retreat and pull, with or without Roll Hide.
  ataxiaTemp = ataxiaTemp or {}
  local ripple = (M.run and tonumber(M.run.ripple)) or 0
  local T = ataxiaTemp.mnemLeftRooms
  if type(T) ~= "table" or T.ripple ~= ripple then T = { ripple = ripple, rooms = {} }; ataxiaTemp.mnemLeftRooms = T end
  T.rooms[from] = { ids = chaseIdsHere(from), at = now() }
  T.seen = T.seen or {} -- the last room in which we saw each of them; nil under a list that is not this room's, or a made-up key of dementia
  local known = S._roomListProven() and not tostring(from):find("^dr:") -- the key stays made up after the cure, until the next room
  for id in pairs(T.rooms[from].ids or {}) do T.seen[id] = known and from or nil end
  S._noteLanding() -- v4.7.483: a landing nobody has read yet must not be overwritten
  -- A RETREAT THAT HAS LANDED BUT NOT BEEN JUDGED IS NOT OVERWRITTEN (v4.7.378). From a death: an
  -- escape landed among four denizens, and a pull started in that room 1.2s later -- before the
  -- 1.5s settle had let _checkPursuit judge the escape. The pull's record replaced it, the judgement
  -- never happened, and the final escape (all four followed it inside 0.35s) went unblocked.
  -- _checkPursuit clears the record within PURSUIT_WINDOW of landing either way.
  if S._retreat and S._retreat.landedAt then return end
  local priestStep = S._priestStepFirst() or nil
  S._retreat = { from = from, at = now(), chaseIds = chaseIdsHere(from), bossStep = S._bossStepFirst() or priestStep or S._gazeStepFirst() or nil, priestStep = priestStep, with = chaseIdsHere(from, true) }
  -- Its ripple too (Gemini round 3): an unlanded retreat of an earlier ripple is given back at the next one
  -- (S._handLatchCheck), not read as a landing in a later room.
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.mnemSpentRipple = (M.run and tonumber(M.run.ripple)) or 0
end

-- BOTH LEGS BROKEN. "Both of your legs must be free and unhindered to do that." refuses the STAND
-- and the LEAP. It does NOT refuse the TUMBLE (v4.7.513, user: "You can tumble with broken legs";
-- ABADMIN Tumbling #1393: "Requires legs: 0"; kb/raw/live/mnemosyne-tumble-loop_2026-11-09.txt
-- 12:52:30: `rl1 prone`, the stand refused, then "You begin to tumble agilely to the north.").
-- v4.7.378 parked every ground escape until a leg mended; the Seasone death (2026-11-23) waited
-- on that park at 23% HP and died. Any leg out now TUMBLES -- S.moveVerb via S._oneLegOut.
-- One leg: a WALK goes through, a LEAP does not (v4.7.448).
local function legOut(side)
  local a = ataxia and ataxia.afflictions
  if not a then return false end
  -- The prompt uses ll1/rl1 for BOTH crippled* and broken* (008_Affliction_Colouring).
  for _, k in ipairs({ "crippled" .. side .. "leg", "broken" .. side .. "leg", "damaged" .. side .. "leg", "mangled" .. side .. "leg" }) do
    local v = a[k]
    if v and v ~= 0 then return true end
  end
  return false
end
function S._legsOut() return legOut("left") and legOut("right") end
-- ONE LEG OUT (v4.7.448, from a death). With one broken leg and prone, the game refused BOTH the
-- stand and the leap ("Both of your legs must be free and unhindered to do that." twice), and the
-- escape was lost while the python re-webbed us. User: "tumble at that point". S.moveVerb tumbles.
local LEG_REFUSAL_MAX = 10 -- seconds; the game's refusal outranks our missing affliction key
local function legRefusalActive()
  local at = tonumber(ataxiaTemp and ataxiaTemp.swarmLegRefusedAt)
  if not at then return false, "no escape leg refusal" end
  local age = now() - at
  if age < 0 or age >= LEG_REFUSAL_MAX then
    ataxiaTemp.swarmLegRefusedAt = nil
    return false, "the escape leg refusal expired"
  end
  return true
end
function S._oneLegOut() return legRefusalActive() or legOut("left") or legOut("right") end

-- HAMSTRUNG REFUSES A JUMP, NOT A TUMBLE AND NOT A WALK (2026-12-21; two lives on 2026-12-19, Bard, ripple 5). A Delosian
-- guard's cut hamstrung us; each `backflip s` got "You can not do that with your legs in their current state." and we sent
-- the same backflip again: 52 refusals, 53 s in the first episode, 90% to 16% health, no attack in all that time.
-- WHAT IS PROVEN FOR WHICH VERB (kb/mechanics/walls-and-jumps.md, "Hamstrung"): BACKFLIP refused, 52 of 52, OURS. LEAP or
-- MOUNTJUMP refused, 2 of 2, ANOTHER PLAYER, who queued both, so not which. TUMBLE goes: 1 of 1 OURS, 1 of 1 ANOTHER PLAYER.
-- A WALK goes ("You slowly hobble east."), 3 of 3, ANOTHER PLAYER. ABADMIN's "Requires legs: 0" is contradicted.
-- So ON FOOT the affliction is enough. FROM THE SADDLE only the game's own line after a mountjump of ours is: a mountjump
-- that works takes 1.0 s, and a tumble about 4 s in the room.
-- NOT part of S._oneLegOut: the affliction alone closes no door that our own wall stands on. The LINE does (S._jumpRefused).
local HAM_REFUSAL_MAX = 10 -- seconds; the affliction's own time (kb/raw/live/affliction_show/hamstrung.txt)
local function isMounted() return (ataxiaBasher_isMounted and ataxiaBasher_isMounted()) and true or false end
-- Did the game refuse a jump of ours with that line, in the seat we are in now?
function S._jumpRefused()
  local r = ataxiaTemp and ataxiaTemp.swarmHamRefused
  if type(r) ~= "table" then return false, "no jump was refused" end
  local age = now() - (tonumber(r.at) or 0)
  if age < 0 or age >= HAM_REFUSAL_MAX then
    ataxiaTemp.swarmHamRefused = nil
    return false, "the refusal is old"
  end
  if isMounted() and not r.mounted then return false, "refused on foot, and we are mounted now" end
  return true
end
-- Does a jump of ours fail now, so that the way out is the tumble?
function S._hamstrung()
  if S._jumpRefused() then return true end
  if isMounted() then return false, "mounted: only a refused mountjump counts" end
  local v = ataxia and ataxia.afflictions and ataxia.afflictions.hamstrung
  return (v and v ~= 0) and true or false
end
-- No jump can cross our own wall now: a leg out, or hamstrung.
local function jumpFails() return S._oneLegOut() or S._hamstrung() end

-- Only a move we sent can own a leg refusal. In particular, STAND before a walk or a
-- tumble does not prove that move failed. The verb belongs to that move's watch.
local HAM_JUMP = { leap = true, backflip = true, mountjump = true }
local function legMoveVerb(cmds, direction)
  for _, cmd in ipairs(cmds) do
    local verb, dir = cmd:match("^(%a+) (%a+)$")
    if dir == direction and (HAM_JUMP[verb] or verb == "tumble") then return verb end
  end
  return nil, "no jump or tumble in this direction"
end

-- A TUMBLE WE SENT (v4.7.513). We send `stand;tumble <dir>`. On bad legs the STAND prints "Both of
-- your legs must be free and unhindered to do that." BEFORE "You begin to tumble", so trigger 345
-- cannot tell from the line alone whether the move was refused. It asks this: a tumble sent in the
-- last S.TUMBLE_ARM seconds is still on its way, and the refusal was the stand's.
function S._noteTumbleSent(cmd)
  if type(cmd) == "string" and cmd:find("tumble ", 1, true) then ataxiaTemp.swarmTumbleSentAt = now() end
end
function S.tumbleSentRecently()
  local at = tonumber(ataxiaTemp and ataxiaTemp.swarmTumbleSentAt)
  if not at then return false end
  local since = now() - at
  return since >= 0 and since < (tonumber(S.TUMBLE_ARM) or 8)
end

-- On every prompt and tick: did the retreat we made shake them?
function S._checkPursuit()
  S._trackLeft()
  S._lowLanded()
  pcall(S._chaseJudge) -- who stood with us after the last landing (the chase record); a fault never stops the pursuit check
  local r = S._retreat
  if r then S._noteLanding() end
  S._noteBoss(r)
  if not r or S._retreat ~= r then return end
  local cur = M.map and M.map.current
  if not cur or cur == r.from then
    if (now() - r.at) > 15 then S._retreat = nil end -- never left: forget it
    return
  end
  S._noteLanding()
  local since = now() - r.landedAt
  if since < (tonumber(S.PURSUIT_SETTLE) or 1.5) then return end
  local n = (M._denizenCount and M._denizenCount()) or 0
  -- AFTER A TUMBLE THAT SHED THEM, WHO LIVES HERE IS NO FOLLOWER (2026-12-24, our death of 2026-12-11 14:35:19, ripple 48): Roll Hide had shed two
  -- nightmares, three that stood in the landing room were called "the swarm followed the retreat", and no way out went for the rest of the fight.
  -- So then only those count that stood beside us in the room we left (`with`; not known: everybody, as before).
  local kinds
  if type(r.with) == "table" and (r.shed or (mnemRollHide == true and not S._terrorSheds() and S._shedLately(r.landedAt))) then
    kinds = {}
    for id, key in pairs(chaseIdsHere(cur, true) or {}) do if r.with[id] then kinds[#kinds + 1] = key end end
    n = #kinds
  end
  local crowded, why = S._crowded(n, kinds)
  if crowded then
    S._retreat = nil
    S.pursuedAt = now()
    S._decide("fight here", "<indian_red>the swarm followed the retreat<reset> (" .. why .. " here) -- another retreat "
      .. "will not shake them; <cyan>fighting here<reset>.")
  elseif since > (tonumber(S.PURSUIT_WINDOW) or 4) then
    S._retreat = nil -- it worked: we landed somewhere quiet
  end
end

-- THIS ROOM KILLS US FASTER THAN A NEW ONE WOULD (v4.7.833, the maintainer: "There is no way we should be dying below wade 50"). Two rules kept us in
-- the rooms that killed us: "the swarm follows every retreat" and "we already left one room". Of the 32 rooms whose denizens deal 150% of our health in
-- 10 s, 4 of our 6 deaths were in the 6 where a rule said no (3 by these two, 1 by Prey). Our raw records of 2026-12-21 to -23 refute the first rule: after 4 s that cost 7,000 to
-- 10,000 health, the next 4 s cost 4,233 when we stayed (n 40), 1,414 when we left (n 78), 2,237 when we left although they had followed us in the last
-- 45 s (n 20; they followed again in 20% of such exits), 4,210 when they came along this time too (n 14). At 10,000 and more: 7,601 against 1,635.
-- So in such a room neither rule refuses the retreat, the panic tumble or the big-hit hit and run. Under 7,000 the gain is small (2,156 against 2,741,
-- n 23), so there both rules stand.
-- The line: `swarm.leaveRate` % of our full health a second (13 = 7,000 in 4 s of 13,000), by the blows taken in THIS room in the last 4 s or by the known
-- blows of who stands here (ataxiaMobs.expect, every blow counted as a hit: 14.5% a second there). 0 = off. It was 15%, the 150% in 10 s of the 32 rooms, until
-- v4.7.847 gave 20 kinds their own beat: with it the two unsidhe wretches that killed us at ripple 32 (OURS, 2026-12-14, 13,277 health) say 14.6%, not 18.2%.
-- Prey, a summoner, the way back into a room we fled and the door to the rest of the swarm refuse as before (S._deadlyDoorNo).
local LEAVE_RATE, LEAVE_WINDOW, KNOWN_SHARE = 13, 4, 14.5 / 13
local function maxHealth()
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals
  return tonumber(v and v.maxhp) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.maxhp) or 0
end
-- % of our full health a second by the measured blows of `kinds` (nil: who stands here), every blow counted as a hit; 0 when none is known.
function S._knownRate(kinds)
  local known, max = 0, maxHealth()
  if max <= 0 then return 0 end
  for _, name in ipairs(kinds or S._kindsHere()) do
    local e = ataxiaMobs and ataxiaMobs.expect and ataxiaMobs.expect(name)
    if e and tonumber(e.blow) and (tonumber(e.every) or 0) > 0 then known = known + e.blow / e.every end
  end
  return known * 100 / max
end
-- The half that needs no blow yet: that rate at the line or above. True and the sentence, or false.
function S._knownDeadly(kinds)
  local line = tonumber(S._cfg().leaveRate) or LEAVE_RATE
  if line <= 0 or not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return false end
  local known = S._knownRate(kinds)
  if known < line * KNOWN_SHARE then return false end
  return true, string.format("who stands here deals about %.0f%% of our health in 10 s", known * 10)
end
function S._roomDeadly()
  local line = tonumber(S._cfg().leaveRate) or LEAVE_RATE
  if line <= 0 or not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return false end
  local max = maxHealth()
  local cur = M.map and M.map.current
  local kinds = S._kindsHere()
  if max <= 0 or cur == nil or #kinds == 0 then return false end
  local took = 0
  for _, h in ipairs((ataxiaTemp and type(ataxiaTemp.mnemRoomHits) == "table" and ataxiaTemp.mnemRoomHits) or {}) do
    local age = now() - (tonumber(h.t) or 0)
    if h.room == cur and age >= 0 and age <= LEAVE_WINDOW then took = took + (tonumber(h.amount) or 0) end
  end
  took = took / LEAVE_WINDOW * 100 / max
  if took >= line then return true, string.format("this room took %.0f%% of our health in %d s", took * LEAVE_WINDOW, LEAVE_WINDOW) end
  return S._knownDeadly(kinds)
end

-- LOW, WITH TWO OR MORE HERE: NEITHER RULE KEEPS US (2026-12-24, the maintainer: "no way we should be dying below wade 50"). The deadly room asks
-- how fast this room kills. These fights were slower, or their blows had no name, and we stood at a third of our health and stayed. OURS, the decision
-- logs of December, below ripple 50, a refusal by one of the two rules at 45% or less with two or more here: 16 fights, a death within 30 s in 10 of
-- them. At 35%: 13 and 8. At 55%: 24 and 10, so not higher. With one denizen or none: 23 and 5, so two or more (docs/reviews/rca-deaths-below-50-2026-12-23.md).
-- Prey, a summoner, a boss who follows, the door to the rest of the swarm and the way back into the room we fled refuse as before.
-- `swarm.leaveLow` is the line in % of our health, 0 = off.
local LEAVE_LOW, LOW_RIPPLE, LOW_GAP = 45, 50, 15
-- THE LIMIT, for this rule and for the lethal hit where it lifts "the swarm follows every retreat": once in LOW_GAP s, counted from the arrival
-- (S._lowLanded). In that time we fight, raise the shield or heal where we are, so the same followers cannot walk us to and fro (the review's model
-- of two rooms, 60 s: 19 ways out and a third of the attacks). After a way out by low health one lethal hit may still take us on; after that one neither.
-- The deadly room has no such pause. Not from S._noteLanding: an escape that starts before the last landing is judged keeps no record of its own
-- (S._noteRetreat; 2026-12-19 17:36:47). A move that the watch gives up on (S._lowStuck, about 3.5 s) starts the same pause in the room where we stand.
-- Nor with the ladder off (`mnem swarm escape off`): nobody would leave, and the last stand would wait for us. Nor from behind a stand's shield that is up.
local function liftHeld(kind)
  if S._cfg().escape == false then return true end
  if ataxia.defences and ataxia.defences.shield and ataxiaBasher_lastStandLive and ataxiaBasher_lastStandLive() then return true end
  local left = ataxiaTemp and ataxiaTemp.mnemLow
  if type(left) ~= "table" or (kind == "lethal" and left.by ~= "lethal") then return false end
  return (left.out or left.stuck) and now() - left.at < LOW_GAP
end
local function liftSpent(kind) ataxiaTemp.mnemLow = { room = M.map and M.map.current, at = now(), by = kind } end
-- Our way out lands (the ladder's or the panic's): the pause starts. The sweep's own step later is none. Asked on each prompt, tick and room event, before
-- anything clears S._escaping: gmcp.Room comes before gmcp.Room.Info of the same message, so at that event alone the map can still name the old room.
function S._lowLanded()
  local low, here = ataxiaTemp and ataxiaTemp.mnemLow, M.map and M.map.current
  if type(low) ~= "table" or low.out or here == nil or here == low.room then return end
  local ours = S._escaping or (tonumber(S._lastPanicAt) or -math.huge) >= low.at - 1
  if ours and now() - low.at <= LOW_GAP then low.out, low.at = true, now() else ataxiaTemp.mnemLow = nil end
end
function S._lowStuck()
  local low = ataxiaTemp and ataxiaTemp.mnemLow
  if type(low) == "table" and low.room == (M.map and M.map.current) then low.stuck, low.at = true, now() end
end
function S._lowCrowd()
  local line = tonumber(S._cfg().leaveLow) or LEAVE_LOW
  local ripple = tonumber(M.run and M.run.ripple) or 0
  if line <= 0 or not (ataxiaBasher and ataxiaBasher.inMnemosyne) or ripple < 1 or ripple >= LOW_RIPPLE then return false end
  local hp, n = hppFresh(), #S._kindsHere()
  if n < 2 or hp <= 0 or hp > line or liftHeld("low") then return false end -- 0 is the blackout: not known
  return true, hp .. "% of our health and " .. n .. " of them here"
end
-- What lifts "the swarm follows every retreat" (S._retreatBlock, S._spendExemption). The lethal hit since 2026-12-24: on 2026-12-11 09:51:16 (ripple 28,
-- three shades) one volley took 9,253 and left 5,332, it lifted "we already left one room", and this rule kept us there until we were dead 8 s later.
function S._pursuedLift()
  local yes, why = S._roomDeadly()
  if yes then return "deadly", why end
  yes, why = S._lethalHit()
  if yes and not liftHeld("lethal") then return "lethal", why end
  yes, why = S._lowCrowd()
  if yes then return "low", why end
end
-- Does one of the new rules (the low health, the lethal hit against the pursuit) let us out now? They ask more of the door than the older ones.
function S._newlyOut()
  if S._tumbleUnused() then return false end
  local lift = S._pursued() and S._pursuedLift()
  return lift == "low" or lift == "lethal" or (S._retreatSpent() and S._spentExemption() == "low") or false
end
-- THE LAST STAND'S SHIELD BEFORE SUCH A WAY OUT, or nil: where a stand can protect us now, the older rules raised it at once, and so do we; when it is down
-- (after 1.1 s in the middle of 7 of ours) we leave. OURS, December below ripple 50, two or more here at 15 to 35%: 16 stands, 10 deaths, for then we fought
-- on. A model of the game round this code, 576 fights: the leap first is worse than the older rules in 29, the shield first in none, and both save as many
-- (docs/reviews/rca-deaths-below-50-2026-12-23.md). Never before the player's own ESCAPE.
function S._shieldFirst()
  if S._spentExemption() == "player" or not ataxiaBasher_lastStandCannot or ataxiaBasher_lastStandCannot(hppFresh()) ~= nil then return nil end
  return "the last stand's shield goes first, and we leave when it is down"
end
-- THE LADDER BEFORE OUR SWING, for such a way out where no shield can protect us. The basher's round runs before S.onVitals of the same prompt and swings at
-- once with the balance up: the way out then waits behind the swing (2.5 s; 2026-12-07 16:48:53.6: our swing had the balance, dead 2.2 s later). So
-- its no-flee branch asks here first, and the SAME ladder decides; only with an alarm of the ladder and a way out that nothing refuses, so its other steps
-- keep their place behind the round. True when it ordered something: the round waits. The stamp tells: a refusal puts it back.
function S.ladderFirst()
  if ataxiaTemp.lastStandAt and ataxiaBasher_lastStandHolding then pcall(ataxiaBasher_lastStandHolding) end -- a stand whose shield fell ends here, not after our swing
  if not S._enabled() or S._escapeOwns() or not S._newlyOut() then return false end
  local dying = S.dyingFastRecent() or (ataxiaBasher_isDamageRateExtreme and ataxiaBasher_isDamageRateExtreme())
  if (hppFresh() > S.escapeLine() and not dying) or not S._escapeRouteReady() then return false end
  local was = S._lastEmergencyAt
  S.onVitals()
  return S._lastEmergencyAt ~= was or S._escapeOwns()
end

-- Do some of those that we left in this room still stand there? "3"; "those" when we do not know who was there (for FLED_MEMORY s); or nil.
-- Who stands here now came along; who was slain is off the list (S._leftSlain).
-- `flight`, the way out of a room that kills us (S._deadlyRest): who came after us to another room does not count either (T.seen, S._leftHereNow).
-- The death of 2026-12-22 09:28:18, ripple 55: at 30% health, three beside us, the tumble was refused for "1 that did not follow", an assassin
-- who had come after us and had gone again. Perhaps back in there (he was found there two minutes later), and one there is better than three
-- here. For a door of our choice he counts: a denizen goes home (2026-12-23 17:24:31, a zombie that came to 65843 and was back in 65030 when we
-- were). And all count, as before, where a nightmare formed (rec.spawned) or while a summoner is known, whom the record leaves out (chaseIdsHere).
function S._stayedIn(room, flight)
  local T = ataxiaTemp and ataxiaTemp.mnemLeftRooms
  local rec = room ~= nil and type(T) == "table" and T.ripple == ((M.run and tonumber(M.run.ripple)) or 0) and T.rooms[room]
  if not rec then return nil end
  if not rec.ids then return now() - rec.at < (tonumber(S.FLED_MEMORY) or 30) and "those" or nil end
  local here, n = {}, 0
  for id in pairs((ataxia and ataxia.denizensHere) or {}) do here[tostring(id)] = true end
  local seen = flight and not rec.spawned and type(ataxiaTemp.mnemSummoner) ~= "table" and T.seen or {}
  for id in pairs(rec.ids) do if not here[id] and (seen[id] or room) == room then n = n + 1 end end
  return n > 0 and tostring(n) or nil
end

-- WHO STANDS HERE NOW, WHENEVER WE STAND IN THAT ROOM AGAIN (v4.7.846). The record was written at a retreat and only a kill took an id off
-- it, so a denizen that walked away kept its room marked for the whole ripple. On every prompt with this room's own list in.
function S._leftHereNow()
  if M.magiKite and M.magiKite.standingHere then M.magiKite.standingHere() end
  local T, cur = ataxiaTemp and ataxiaTemp.mnemLeftRooms, M.map and M.map.current
  if type(T) ~= "table" or cur == nil or T.ripple ~= ((M.run and tonumber(M.run.ripple)) or 0) then return false end
  if not S._roomListProven() then return false end
  T.seen = T.seen or {}
  for id in pairs((ataxia and ataxia.denizensHere) or {}) do
    T.seen[tostring(id)] = not tostring(cur):find("^dr:") and cur or nil
    for room, set in pairs(T.stayed or {}) do if room ~= cur then set[tostring(id)] = nil end end -- it moves after all (S._allStayed)
  end
  if not T.rooms[cur] then return false end
  if ((M._denizenCount and tonumber(M._denizenCount())) or 0) == 0 then T.rooms[cur] = nil return true end
  local r = S._retreat -- noted, and still waiting for its balance: who walks in meanwhile stands with us too (S._followedUs)
  if r and not r.landedAt and r.from == cur then r.with = chaseIdsHere(cur, true) end
  T.rooms[cur] = { ids = chaseIdsHere(cur), at = now() } -- no ids (Terror of the Skies, a summoner): "those", as at the retreat
  return true
end
-- Did we leave some of them alive in that room less than STAYED_MEMORY s ago? For a door we choose (S._maybeHitRun, S._clearedDoor).
local STAYED_MEMORY = 120
function S._stayedLately(room)
  local T = ataxiaTemp and ataxiaTemp.mnemLeftRooms
  local rec = room ~= nil and type(T) == "table" and T.rooms and T.rooms[room]
  if not rec or now() - (tonumber(rec.at) or 0) > STAYED_MEMORY then return nil end
  return S._stayedIn(room)
end

-- A RETREAT THAT ONLY THE DEADLY ROOM ALLOWS DOES NOT GO WHERE THE OTHERS ARE (reviews of v4.7.833). Lifting the two latches also lifted what they
-- held back: the way into the rest of the swarm, and a loop between two deadly rooms (v4.7.482). The first answers for one door, the second says why.
-- `panic`: the panic tumble never asked whether they followed us, so only the low health opens a door for it that was closed before (review of 522d0b9df).
function S._deadlyRest(dir, panic)
  local by = dir and (S._retreatSpent() or S._pursued()) and S._spentExemption()
  if not by or by == "player" then return nil end
  local newly = by == "low" or (not panic and S._newlyOut())
  if by ~= "deadly" and by ~= "dragged" and not newly then return nil end -- "arms", "reckless", "lethal" stand before "low" in the list
  local kite = newly and M.magiKite and M.magiKite.restIn -- 018: the kite keeps its own note. Only for the doors that "newly" opens (review of v4.7.861)
  return S._doorToTheRest(dir) or S._stayedIn(S._exitDest(dir), true) or (kite and kite(S._exitDest(dir))) or nil
end
function S._deadlyDoorNo(dir, panic)
  local rest = S._deadlyRest(dir, panic)
  if rest then return "the way out goes back to " .. rest .. " that did not follow -- fighting here" end
  local by = dir and S._spentExemption()
  if (by ~= "deadly" and by ~= "low") or S._fitToEscape() or S._cameAlong(S._exitDest(dir)) then return nil end
  local pf, dest = ataxiaTemp and ataxiaTemp.mnemPanicFrom, S._exitDest(dir)
  local panicked = type(pf) == "table" and dest ~= nil and pf.room == dest and now() - (tonumber(pf.at) or 0) < (tonumber(S.FLED_MEMORY) or 30)
  if panicked or S._isUTurn(dir) then return "the only way out is back into the room we just fled" end
end

-- True and why, or false.
function S._pursued()
  local at = tonumber(S.pursuedAt)
  if at ~= nil and (now() - at) >= 0 and (now() - at) < (tonumber(S.PURSUIT_MEMORY) or 45) then
    return true, "the swarm follows every retreat"
  end
  return S._summonerHere()
end

-- SUMMONED BACK (2026-12-14, death 2026-12-10_133835; trigger mnemosyne/145). "You've been summoned by the power of a
-- manifested nightmare." came 0.8 s after the tumble had landed us next door (13:38:22.104), and 0.5 s after the leap of
-- 28.6: 7.4 s and 1 s of balance for nothing. The raw logs: in the two wades without Roll Hide, once a nightmare had
-- summoned us, each of the 10 later ways out ended with it beside us within a second (6 summons, 4 times it drifted
-- in; 2026-12-03_103733, 2026-12-10_133835). In the three wades with Roll Hide, 12 ways out and no summon
-- (2026-12-11, 2026-12-14). So: a kind that summoned us this ripple and stands here "follows every retreat"
-- (S._pursued: the ladder, the pull, the hit and run and the Magi kite read it), unless a boon sheds pursuers. The
-- first retreat from it is free, and the rule ends when none of that kind is here.
function S.onSummoned(name)
  if type(name) ~= "string" or not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return false end
  ataxiaTemp = ataxiaTemp or {}
  local key = (ataxiaBasher_mobKey and ataxiaBasher_mobKey(name)) or name:lower()
  local ripple = (M.run and tonumber(M.run.ripple)) or 0
  ataxiaTemp.mnemSummoner = { key = key, name = name, ripple = ripple, at = now() }
  S._decide("fight here", "<indian_red>summoned back by " .. name .. "<reset> -- leaving it does not hold"
    .. (S._shedsPursuers() and " (the boon that sheds pursuers still leaves)." or ": <cyan>fighting it here<reset>."))
  return true
end
-- `kinds`: ask about another room's denizens (the hit and run next door: hr.kinds); nil is this room.
function S._summonerHere(kinds)
  local r = ataxiaTemp and ataxiaTemp.mnemSummoner
  if type(r) ~= "table" or r.ripple ~= ((M.run and tonumber(M.run.ripple)) or 0) then return false end
  if S._shedsPursuers() then return false end
  for _, key in ipairs(type(kinds) == "table" and kinds or S._kindsHere()) do
    if key == r.key then return true, r.name .. " summons us back from every retreat" end
  end
  return false
end

-- ---------------------------------------------------------------------------
-- ONE RETREAT, THEN WE FIGHT (v4.7.482)
-- ---------------------------------------------------------------------------
-- User, from a death: "We kept tumbling here from a room with 3 denizens into a room of 1 denizen.
-- At this point. we should only tumble once. That is it. If there is a mob in that room. We have
-- to kill it."
--
-- The log has seven retreats in 35 seconds between those two rooms, sent by three paths that did
-- not know about each other: the panic tumble, the recovery re-tumble and the escape ladder (the
-- basher's disengage is the ladder too). Only the re-tumble had a budget, and a panic reset it.
-- Each hop paid both rooms' next rounds and healed nothing. So every GROUND retreat now reads one
-- latch. The rooms it refuses to leave are the ones the basher kills its way out of, at any HP.
--
-- NOT covered, because none of them is a walk into another room of the same fight: the recovery
-- hover, the Seclusion fling, the lava escape, and a retry of the tumble already under way.
--
-- It is given back when the fight it started is over and we are fit, when a recovery ends, when a
-- hit-and-run re-entry starts a new engagement, and at a ripple boundary. S.reset leaves it alone:
-- the panic and the ladder both reset on their way out.
function S._retreatSpent()
  S._noteLanding() -- v4.7.483: this reader can run before _checkPursuit does
  return S.retreatSpentAt ~= nil
end

function S._restoreRetreat()
  S.retreatSpentAt, S._retreat = nil, nil
  if ataxiaTemp then ataxiaTemp.mnemSpentRipple = nil end
end

-- RECKLESSNESS HID OUR HEALTH (2026-11-20, manifested nightmare). User: "Once we cure recklessness
-- and see our health is critical we need to leave." Reckless, the prompt and GMCP read full health,
-- so the one retreat was judged on numbers that were not real; FITNESS cured it, the first true
-- reading was 17%, and the swarm answered "we already left one room -- what is in this one we
-- kill". For RECKLESS_REVEAL_WINDOW seconds after the cure line (trigger "Recklessness Cured"
-- stamps ataxiaTemp.recklessCuredAt), at critical health by the same two lines the last stand uses
-- (ataxiaBasher_lastStandCritical: escapeAt % or panicHp), a spent retreat does not refuse ONE more
-- ground retreat. Pursued, Prey and the U-turn rule still refuse it. Spent by S._spendExemption.
S.RECKLESS_REVEAL_WINDOW = S.RECKLESS_REVEAL_WINDOW or 6
function S._recklessReveal()
  local at = tonumber(ataxiaTemp and ataxiaTemp.recklessCuredAt)
  if not at then return false, "no recklessness cure seen" end
  local since = now() - at
  if since < 0 or since >= (tonumber(S.RECKLESS_REVEAL_WINDOW) or 6) then
    return false, "the recklessness cure is " .. string.format("%.1f", since) .. "s old"
  end
  if not ataxiaBasher_lastStandCritical then return false, "no critical-health definition loaded" end
  if not ataxiaBasher_lastStandCritical(hpp()) then return false, "health is not critical" end
  return true
end

-- THE NEXT HIT KILLS US (v4.7.514, the oryx death 2026-11-24). An ochre-necked oryx's charge is
-- one attack of two `Health lost:` lines: 1020 + 2502 = 3522 at 10:09:06, and 1328 + 2879 = 4207
-- at 10:09:22, into 4207 health. Between them our health sat below one charge for most of 12 s
-- while the swarm said "NOT leaving: we already left one room -- what is in this one we kill" and
-- the danger path "the only way out is back into the room we just fled". When the biggest single
-- attack taken in THIS room within LETHAL_HIT_MEMORY is at least our health (minus the numbness
-- debt), staying is death on the next one, so the spent retreat does not refuse, and neither does
-- the U-turn rule (the room we fled is not certain death; this one is). Prey still refuses: there
-- the retreat takes the killer with us. A swarm that followed once does not (S._pursuedLift), but
-- against that rule it lifts once in 15 s (liftHeld). The record: ataxiaBasher_biggestHitHere
-- (basher/001), fed by trigger "Health Lost By Type". Returns true and the reason, or false and why not.
S.LETHAL_HIT_MEMORY = S.LETHAL_HIT_MEMORY or 30
function S._lethalHit()
  local P = M.priest -- under half mana a corrupted priest's blow kills at any health (032, v4.7.849)
  if P and P.kills then
    local kills, why = P.kills()
    if kills then return true, why end
  end
  if not ataxiaBasher_biggestHitHere then return false, "no hit record loaded" end
  local big, age = ataxiaBasher_biggestHitHere(tonumber(S.LETHAL_HIT_MEMORY) or 30)
  if not big then return false, age end
  local hp = (ataxiaBasher_safeHp and ataxiaBasher_safeHp())
    or tonumber(ataxia and ataxia.vitals and ataxia.vitals.hp)
  if not hp or hp <= 0 then return false, "health unknown" end
  if big < hp then
    return false, "the biggest hit here (" .. big .. ") is below our health (" .. hp .. ")"
  end
  return true, "one attack here took " .. big .. " (" .. string.format("%.0f", tonumber(age) or 0)
    .. "s ago) and we have " .. hp
end

-- NOTHING WE SWING LANDS (v4.7.514, the same death). Both arms broken: "Both arms broken -- weapon
-- attack refused; battlerage and pet still ride." at 10:09:11.7, and the swarm still answered
-- "what is in this one we kill". The game's refusal line, with both arms still out, is the test
-- (ataxiaBasher_weaponRefused, basher/001), so a class whose attack needs no arms is not forced
-- out. It lifts the spent retreat only: the U-turn rule still asks for 85% and cured.
function S._armsOut()
  if not ataxiaBasher_weaponRefused then return false, "no weapon-refusal reader loaded" end
  return ataxiaBasher_weaponRefused()
end

-- THE PLAYER'S ESCAPE WHILE IT STARTS (S._outLeave): the SAFE door, or { hover = true }. A FILE LOCAL
-- (2026-12-04 review): it lived on `S`, which is saved, and a call that died between its set and its
-- clear left it set -- an exemption from the one-retreat rule and a door of an old room for every later
-- escape. S._outLeave sets it, starts the escape inside one pcall, and clears it on every path.
local outLeaving = nil

-- THE SEASONE PHIAL DISENGAGE WHILE IT STARTS (2026-12-07 review, C2): S.disengagePhial sets it for the
-- length of its one S.disengage call. A file local for the same reason as `outLeaving`. Read only by the
-- escape bound (S._escapeBoundWhy): a phial lock is a truelock, and the bound must not keep us in it.
local phialLeaving = nil

-- THE BLEEDING ESCAPE WHILE IT ASKS (2026-12-21, S.onVitals). A file local for the same reason as `outLeaving`. In the death it
-- is for, the one retreat was spent before the first kill, so without this it could never leave (review of v4.7.786).
-- Once in BLEED_EXEMPT_GAP s: with a follower and no kill the bleeding falls, and a second jump buys nothing.
local BLEED_EXEMPT_GAP = 15
local bleedLeaving = nil

-- The player's ESCAPE, the phial's disengage and the lock retreat choose their own door (034 S._skyDoor asks).
function S._otherWayOut() return (outLeaving or phialLeaving or S._lockLeaving) and true or false end

-- A BOSS WHO CAME AFTER US ONCE COMES AGAIN: LEAVING HIM DOES NOT END THAT FIGHT (v4.7.833; our two deaths of 2026-12-23 14:12 and 14:14, ripple 25,
-- Chief Inspector Wavel). OURS, nine raw records of 2026-12-21 to -23, we leave with one denizen in the room and no tumble: a boss came along in 4 of 32
-- first exits, and in 11 of 11 after he had done it once (Ironbeard, the Wyrm Lord, Wavel; 0.27 to 1.04 s behind us). CORRECTED on 12 records (kb/mechanics/denizen-chase.md):
-- the line of his CONSIDER decides, "It will track foes who flee.": 9 of 10 with it, 0 of 78 without. In that death we dealt 1,357 a second in the
-- 16 s before the shields and the second leap, and 343 in the 12 s after. So the first exit is free, and after he was SEEN beside us right after
-- a landing no ground retreat goes for the rest of the ripple while he is alone with us. No record of ours shows a second exit from another kind of
-- denizen that followed, so for those the old rules stand. The lock retreat, the phial, a boon that sheds him, the hover, a way to the open sky (034) and the player's escape go.
local function bossOnly()
  if #S._kindsHere() ~= 1 or not S._bossHere() then return nil end
  local own = ataxiaBasher_isOwnDenizen
  for id, name in pairs((ataxia and ataxia.denizensHere) or {}) do
    if type(name) == "string" and not (own and own(name)) and not (ataxiaBasher_isMount and ataxiaBasher_isMount(id)) then return tostring(id), name end
  end
end
local function rippleNo() return (M.run and tonumber(M.run.ripple)) or 0 end
-- Later than this after the landing he only happens to come: Terias at 3.09 s (2026-12-22 15:51:21) did not come after our next exit.
local FOLLOW_PROOF = 1.5
-- On every prompt and tick (S._checkPursuit), `r` the retreat that landed: is the boss of the room we left here? Only on this room's own list, and
-- not with a room key of a dementia ("dr:2,1", 005): the key changes there without a move.
function S._noteBoss(r)
  if not (S._roomListFresh == nil or S._roomListFresh()) then return end
  local id = bossOnly()
  if id then ataxiaTemp.mnemBossAloneAt = now() end -- for the pause after a death (023): the list can be empty at the slain line
  local cur, T = M.map and M.map.current, ataxiaTemp and ataxiaTemp.mnemLeftRooms
  if not (r and r.landedAt and now() - r.landedAt <= FOLLOW_PROOF and cur and cur ~= r.from and type(T) == "table" and T.ripple == rippleNo()) then return end
  if tostring(cur):find("^dr:") or tostring(r.from):find("^dr:") then return end
  local ids = T.rooms[r.from] and T.rooms[r.from].ids
  for k in pairs((ataxia and ataxia.denizensHere) or {}) do
    local name = ataxia.denizensHere[k]
    if ids and ids[tostring(k)] and S._isBoss(name) then
      ataxiaTemp.mnemBossFollows = { ripple = rippleNo(), id = tostring(k) }
    end
  end
end
function S._loneFollower()
  S._noteBoss(S._retreat) -- the basher can ask before this prompt's S._checkPursuit
  local f = ataxiaTemp and ataxiaTemp.mnemBossFollows
  if type(f) ~= "table" or f.ripple ~= rippleNo() or outLeaving or phialLeaving or S._lockLeaving or S._shedsPursuers() then return nil end
  local id, name = bossOnly()
  if id ~= f.id then return nil end
  return name .. " follows us: leaving costs our attacks and not his"
end

-- Why the spent retreat does not refuse right now, or nil: "reckless", "lethal" or "arms", and a
-- reason. The one reader of the exemptions, so every escape path agrees (_spentRefuses, and through
-- it _retreatBlock, the panic tumble and the tick's ladder gate).
function S._spentExemption()
  -- THE PLAYER'S ESCAPE (2026-12-04, S.playerOut): an order, not an automatic retreat. Set only while it starts.
  if outLeaving then return "player", "the player pressed ESCAPE" end
  -- THE LOCK RETREAT (2026-12-01) carries its own exemption, and only while it asks (S._lockLeaving
  -- is set for the length of its one S.disengage call). First, so it does not use up a reckless one.
  local LL = S._lockLeaving
  if LL then return "lock", LL.why end
  if bleedLeaving and now() - (tonumber(ataxiaTemp and ataxiaTemp.mnemBleedLeftAt) or -math.huge) >= BLEED_EXEMPT_GAP then
    return "bleed", "we bleed for " .. bleedLeaving .. ", all of it every 5.5 s"
  end
  -- THE HIT AND RUN (2026-12-01, S._maybeHitRun) the same way: S._hitRunLeaving is set only while
  -- it starts one cycle, so no other path reads it.
  local HL = S._hitRunLeaving
  if HL then return "hitrun", HL.why end
  if S._recklessReveal() then return "reckless", "recklessness hid our health" end
  -- THE EXEMPTIONS THAT ARE NEVER USED UP GO BEFORE THE ONE THAT IS (2026-12-04 review). "lethal" and
  -- "arms" hold as long as their cause does; "hidden" is good ONCE per episode of hidden health and
  -- S._spendExemption spends it. Asked after them, a lethal hit or both arms out under hidden health
  -- spent the one hidden exemption on a retreat the others carried anyway, and the next retreat, with
  -- the hidden one gone, had nothing left when the lethal hit had aged out.
  local lethal, lwhy = S._lethalHit()
  if lethal then return "lethal", lwhy end
  local deadly, dwhy = S._roomDeadly() -- v4.7.833: as long as its cause holds, as the lethal hit
  if deadly then return "deadly", dwhy end
  local dragged, gwhy = S._draggedBack() -- v4.7.846: once a ripple
  if dragged then return "dragged", gwhy end
  local arms = S._armsOut()
  if arms then return "arms", "both arms out -- the weapon attack is refused" end
  local unused, uwhy = S._tumbleUnused() -- v4.7.814: ends with the tumble's landing
  if unused then return "shed", uwhy end
  local low, cwhy = S._lowCrowd() -- after those that carry the retreat without it: it has a pause
  if low then return "low", cwhy end
  -- HIDDEN HEALTH (2026-12-04, basher/018). Under Bravado no cure line ever shows our health, so the
  -- reveal above never comes. The maintainer: "we need to be more conservative because we cannot see
  -- our health". An ESTIMATE at critical health lifts the spent retreat ONCE per episode of hidden
  -- health (the v4.7.506 shape, with the estimate in place of the revealed reading). Pursued, Prey and
  -- the U-turn rule still refuse, as for the reveal.
  if ataxia_hiddenHpExemptionReady and ataxiaBasher_lastStandCritical then
    local okH, est = ataxia_hiddenHpExemptionReady()
    if okH and ataxiaBasher_lastStandCritical(hpp()) then
      return "hidden", "health is hidden; the estimate is " .. tostring(est) .. "%"
    end
  end
  return nil
end

-- Does the spent retreat refuse a ground retreat now?
function S._spentRefuses()
  return S._retreatSpent() and S._spentExemption() == nil
end

-- A ground retreat toward `dir` is starting: if it goes on an exemption, say why (and use up the
-- reckless one, which is good once). True when an exemption carried it.
-- `panic`: the panic tumble, which never asks whether they followed us. Neither does the hit and run with a boon that sheds: both spend no lift of that.
function S._spendExemption(dir, panic)
  local lift, lwhy -- before the way back into the room we fled returns: two rooms are the shortest walk to and fro
  if S._pursued() and not S._tumbleUnused() then lift, lwhy = S._pursuedLift() end
  if lift ~= "deadly" and (panic or S._hitRunLeaving) then lift = nil end
  if lift == "low" or lift == "lethal" then liftSpent(lift) end
  local uturn = dir and S._isUTurn(dir) and not S._fitOrAsk("a retreat back into the room we fled")
  if uturn then
    local lethal, why = S._lethalHit()
    if not lethal then return false end
    S._decide("retreat anyway", "<indian_red>LETHAL HIT<reset> -- " .. why .. "; going back into the room we fled.")
    return true
  end
  if not S._retreatSpent() then
    local head = { lethal = "LETHAL HIT", deadly = "DEADLY ROOM", low = "LOW" }
    if lift then S._decide("retreat anyway", "<indian_red>" .. head[lift] .. "<reset> -- " .. lwhy .. "; leaving although they followed us before.") end
    return false
  end
  -- The walk's record has landed, and they stand here: judged. Kept, it stopped the tumble's own record (S._noteRetreat), so
  -- S._retreatInFlight said no, the recovery ended on the company, and the next attack could delete the queued tumble.
  if S._retreat and S._retreat.landedAt and S._tumbleUnused() then S._retreat = nil end
  local kind, why = S._spentExemption()
  if kind == "hidden" then
    if ataxia_hiddenHpSpendExemption then ataxia_hiddenHpSpendExemption() end
    S._decide("retreat anyway", "<indian_red>HEALTH HIDDEN<reset> -- " .. tostring(why)
      .. "; leaving although we already left one room (once while our health is hidden).")
  elseif kind == "bleed" then
    ataxiaTemp.mnemBleedTryAt = now() -- the BLEED_EXEMPT_GAP starts when we land (S._noteLanding): a leap that never ran spends nothing
    S._decide("retreat anyway", "<indian_red>BLEEDING<reset> -- " .. why .. "; leaving although we already left one room.")
  elseif kind == "reckless" then
    ataxiaTemp.recklessCuredAt = nil
    S._decide("retreat anyway", "<indian_red>RECKLESSNESS hid our health<reset> -- " .. hpp()
      .. "% now; leaving although we already left one room.")
  elseif kind == "lethal" then
    S._decide("retreat anyway", "<indian_red>LETHAL HIT<reset> -- " .. why .. "; leaving although we already left one room.")
  elseif kind == "deadly" then
    S._decide("retreat anyway", "<indian_red>DEADLY ROOM<reset> -- " .. why .. "; leaving although we already left one room.")
  elseif kind == "low" then
    liftSpent("low")
    S._decide("retreat anyway", "<indian_red>LOW<reset> -- " .. why .. "; leaving although we already left one room (once in " .. LOW_GAP .. " s).")
  elseif kind == "dragged" then
    ataxiaTemp.mnemDragged.used = true
    S._decide("retreat anyway", "<indian_red>DRAGGED DOWN<reset> -- " .. why .. "; leaving although we already left one room.")
  elseif kind == "arms" then
    S._decide("retreat anyway", "<indian_red>BOTH ARMS OUT<reset> -- the weapon attack is refused, so nothing here dies; "
      .. "leaving although we already left one room.")
  elseif kind == "shed" then
    S._decide("retreat anyway", "<cyan>ROLL HIDE<reset> -- " .. tostring(why) .. "; leaving although we already left one room.")
  elseif kind == "lock" then
    S._decide("retreat anyway", "<indian_red>LOCK<reset> -- " .. tostring(why)
      .. "; leaving although we already left one room (the lock retreat, user 2026-12-01).")
  elseif kind == "hitrun" then
    S._decide("retreat anyway", "<indian_red>HIT AND RUN<reset> -- " .. tostring(why)
      .. "; stepping out although we already left one room (hit and run, user 2026-12-01).")
  elseif kind == "player" then
    S._decide("retreat anyway", "<indian_red>ESCAPE<reset> -- the player pressed ESCAPE; leaving although we already "
      .. "left one room (a press is the player's order, not an automatic retreat).")
  else
    return false
  end
  return true
end

-- ---------------------------------------------------------------------------
-- THE ESCAPE BOUND: TWO STALLED RETURNS, THEN WE FIGHT (2026-12-07)
-- ---------------------------------------------------------------------------
-- The maintainer's hard limit: "we dont want a situation where we are being so defense that we cannot
-- possibly kill the mob". In a wade the escape ladder left a room, healed, and came back while the
-- target regenerated ("tending his wounds") to full, without end: every way back in gives the one
-- retreat back (S._restoreRetreat: _lockGoBack, _hitRunGoIn, _beginReenter, _outGoBack, both ends of a
-- recovery, the cleared room, Righteous Fire), and outdoors S._retreatBlock answered nil before any
-- latch was read. The pull cycle has MAX_PULLS and the lock retreat LOCK_RETREAT_MAX; this one had none.
--
-- THE MEASURE (S._entryStall). A room an ESCAPE left (S._noteEscape: the ladder's ground escape, the
-- lock retreat and every disengage through S._beginEscape, the Roll Hide panic tumble; the hover in
-- _beginEscape; the Magi kite's step out for health, mnemosyne/018) is judged at the next entry into
-- it, whatever brought us back: the escape's return, a hover's landing, a walk of the sweep. ONE judged
-- entry per escape: the judgement disarms the room. A pull's or a hit and run's step out is NOT an
-- escape (2026-12-07 review, C4): those cycles hit on every visit, have their own bound (MAX_PULLS with
-- S._pullProgress), and a counted visit armed this bound in the 4000+-hit rooms they are built for.
-- The target's id and hp% are compared with the reading when the count last started (the SERIES
-- REFERENCE: the baseline, or the last progress). Not lower by ESCAPE_PROGRESS_MIN is a STALL (regen
-- while we were away counts); lower by that much, the target dead, or another target is progress, and
-- the count starts again from that reading. Measured against the series start, not the previous entry
-- (2026-12-07 review, S2): 80 -> 76 -> 72 is two entries of 4 points each, and a previous-entry
-- comparison called it two stalls; it is 8 points of progress. A cycle that S._pullProgress counts as
-- progress (the hit and run's own comparator) starts the count again too. The first settled reading
-- in a room is its baseline. S._entryWatch (every prompt and tick) notices the entry.
--
-- THE BOUND. At ESCAPE_STALL_MAX (2) stalled returns into one room this ripple, the next escape its
-- fight would start is refused (S._escapeBoundWhy): read by S._retreatBlock BEFORE its outdoor hover
-- answer, and by S._escapeRouteReady / S._routeWhyNot before theirs, so the hover is bounded as well;
-- the Magi kite reads it before it starts and before each step out. We fight in place, as the pull
-- bound and the lock bound do: the escape is refused with its reason, and the basher keeps the room.
-- The reason is STABLE (2026-12-07 review, C3): no live value in it, so the basher's DANGER line,
-- which prints again only when the reason changes, does not print on every round.
--
-- NOT BOUNDED (the exemptions; each is read in S._escapeBoundWhy):
--   * the player's ESCAPE (an order); the lock retreat (S._lockLeaving: it has LOCK_RETREAT_MAX); the
--     Seasone phial disengage (S.disengagePhial: a truelock that one tattoo cannot answer twice);
--   * a lethal hit here or both arms out (the same causes that lift the one-retreat latch, C1);
--   * DYING FAST: the damage watchdog or its memory (S.dyingFastRecent);
--   * NO FLOOR (2026-12-07 review, S1). The Roll Hide panic tumble and the basher's last stand are the
--     survival floor, and they are not bounded. But at or under the escape line (or the panic floor) a
--     refusal is a death when neither can act: no Roll Hide / Terror (or the panic off), and no last
--     stand (Bravado or Rimewrought, a shield breaker here, hits passed our shield here, prone on a bad
--     leg, `bash laststand off`). Then the bound stands down and the old cycle runs: a regen loop is
--     better than a death. Read from the floor's own gates (S._escapeFloorWhyNot), never from
--     ataxiaBasher_lastStandWanted, which asks S._escapeRouteReady back.
-- The returns of the exempt escapes still feed the count.
--
-- SESSION STATE ON ataxiaTemp, not on S: S is ataxia.mnemosyne.swarm, which is saved to disk (see
-- S._hitRun above), and a count of stalled returns is a belief about this ripple's rooms. It is keyed
-- by the ripple too, because the tower reuses room numbers. The limits are FILE LOCALS (2026-12-07
-- review, S6): `S.X = S.X or 2` froze the number on the profile at the first save, and the load's merge
-- puts a saved scalar over the code's, so a later change never reached that player. Nothing reads the
-- S fields any more; the nils run at script load, BEFORE the save is merged (sysLoadEvent), so a save
-- that carried the values may still hold them. They are unread, not dropped.
--
-- A FRESH READING ONLY (2026-12-07 review). Nothing says the game sends gmcp.IRE.Target.Info again when
-- we come back: the prompt then still holds the hp we LEFT the target at, lower than the last entry, and
-- that read as progress -- the bound never fired in the case it is for. So a return is judged only on a
-- Target.Info that came AFTER we arrived (S._noteTargetInfo stamps each one, S._noteRoomArrival each
-- arrival and each landing). Before it the reading is unknown: no stall, no progress, the count stays.
-- After the arrival, not after the settle: the reading the game sends on our return is the one we want,
-- and a target that is not changing sends nothing more until we hit it. The judged value is the one IN
-- that Target.Info (S3): the denizen state is copied from gmcp only on the prompt (ataxia/010_Prompt_
-- Running.lua:104), so on the vitals event it can still hold the value we left the target at.
--
-- A MARGIN (2026-12-07 review, our choice): progress is a target at least ESCAPE_PROGRESS_MIN (5) points
-- lower than the series reference. 5 points is about one of our blows, so a chip that one blow explains
-- (or that the first reading after a hit picks up) is still a stall; two such chips add up to progress.
local ESCAPE_STALL_MAX = 2
local ESCAPE_PROGRESS_MIN = 5
local ENTRY_WAIT = 10 -- seconds a return waits for a fresh reading of its target, then is not judged
S.ESCAPE_STALL_MAX, S.ESCAPE_PROGRESS_MIN, S.ENTRY_WAIT = nil, nil, nil
function S.escapeBoundLimits()
  return { stallMax = ESCAPE_STALL_MAX, progressMin = ESCAPE_PROGRESS_MIN, entryWait = ENTRY_WAIT }
end

-- Each gmcp.IRE.Target.Info the game sends (the handler at the end of this file): when, about whom, and
-- the health it says (nil when it sends none, or "-1": no data).
function S._noteTargetInfo()
  local info = gmcp and gmcp.IRE and gmcp.IRE.Target and gmcp.IRE.Target.Info
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.targetInfoAt = now()
  ataxiaTemp.targetInfoId = info and tonumber(info.id) or nil
  local hp = info and info.hpperc ~= nil and tonumber((tostring(info.hpperc):gsub("%%", ""))) or nil
  ataxiaTemp.targetInfoHp = (hp and hp >= 0) and hp or nil
end

-- Each arrival: a new room number, or the same room left or reached through the air (a hover's takeoff
-- and landing rename the room). From the gmcp.Room handler, and from S._entryWatch as a backstop. The
-- game's room number first: in the gmcp.Room handler it is already the new room, and the map (008's own
-- handler) may not have moved yet -- a late stamp would make the reading the game sent on arrival stale.
function S._noteRoomArrival()
  local num = (gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num) or (M.map and M.map.current)
  local up = S._gmcpFlying() and true or false
  ataxiaTemp = ataxiaTemp or {}
  local A = ataxiaTemp.roomArrival
  if type(A) ~= "table" or A.num ~= num or A.up ~= up then
    ataxiaTemp.roomArrival = { num = num, up = up, at = now() }
    -- A List the Room.Info claimed came with this arrival (2026-12-21, S.onRoomInfo): it is as new as the arrival.
    -- A new room number only: a landing in the same room still needs a List after it.
    if (type(A) ~= "table" or A.num ~= num) and num ~= nil and ataxiaTemp.denizensRoomClaimed == num
       and ataxiaTemp.denizensRoom == num then
      ataxiaTemp.denizensRoomAt = math.max(tonumber(ataxiaTemp.denizensRoomAt) or 0, ataxiaTemp.roomArrival.at)
    end
  end
end

-- Did the game send the target's health (`id`) since we arrived in this room? True, or false and why.
function S._readingFresh(id)
  local A = ataxiaTemp and ataxiaTemp.roomArrival
  local at = tonumber(ataxiaTemp and ataxiaTemp.targetInfoAt)
  if not (type(A) == "table" and tonumber(A.at)) then return false, "no arrival noted" end
  if not at or at < A.at then return false, "no fresh reading of the target since we came back" end
  -- The id must match (triggers review E2): a Target.Info with no id that parses is not a reading of ours.
  if ataxiaTemp.targetInfoId ~= id then
    return false, "the last Target.Info since we came back is not about our target (" .. tostring(ataxiaTemp.targetInfoId) .. ")"
  end
  return true
end

-- The state of this ripple: { ripple, rooms = { [room] = { id, hp, at, stalls, armed, away } } }.
function S._escapeBoundState()
  ataxiaTemp = ataxiaTemp or {}
  local ripple = (M.run and tonumber(M.run.ripple)) or 0
  local EB = ataxiaTemp.escapeBound
  if type(EB) ~= "table" or EB.ripple ~= ripple or type(EB.rooms) ~= "table" then
    EB = { ripple = ripple, rooms = {} }
    ataxiaTemp.escapeBound = EB
  end
  return EB
end

local function denizenName(id)
  local here = (ataxia and ataxia.denizensHere) or {}
  return tostring(here[id] or here[tostring(id)] or "the target") .. " (" .. tostring(id) .. ")"
end

local function presentHere(id)
  local here = ataxia and ataxia.denizensHere
  return id ~= nil and here ~= nil and (here[id] ~= nil or here[tostring(id)] ~= nil)
end

-- The target in THIS room and its hp%, or nil, nil and why not. A denizen we left next door, or the old
-- room's list before Char.Items settles, is no reading of this room.
function S._entryReading()
  local id, hp = S._targetHp()
  if not id then return nil, nil, "no target" end
  if not presentHere(id) then return nil, nil, "the target (" .. tostring(id) .. ") is not in this room" end
  if not hp then return nil, nil, "no hp reading for " .. denizenName(id) end
  return id, hp
end

-- An ESCAPE is leaving `room` (S._noteEscape, the hover, the Magi kite's step out for health): the next
-- time we stand in it, the entry is judged, once.
function S._expectReturn(room)
  if room == nil then return end
  local EB = S._escapeBoundState()
  local rec = EB.rooms[room] or { stalls = 0 }
  EB.rooms[room] = rec
  rec.armed = true
  -- The target's health as we leave it (S5): a return above it is "it healed while we were away".
  -- In a pcall: this runs inside every escape's start (S._noteEscape), and a fault in a reading for a
  -- message must never stop the escape.
  local okR, id, hp = pcall(S._entryReading)
  -- LEFT ALIVE WITHOUT A READING (Gemini review, 2026-12-14): an arrival burst can trip DYING FAST before
  -- the target has a health reading. GMCP still lists denizens here, so the room is left alive with a
  -- placeholder id (no slain line matches it), and an earlier real id is kept. The count of what we left
  -- (S.onSlain clears the mark only when one denizen was left).
  local many = M._roomHasDenizens and M._roomHasDenizens()
  if okR and id ~= nil then
    rec.leftId, rec.leftHp = id, hp
  elseif many then
    if rec.leftId == nil then rec.leftId, rec.leftHp = S.LEFT_UNREAD, nil end
  else
    rec.leftId, rec.leftHp = nil, nil
  end
  rec.leftCount = (rec.leftId ~= nil and M._denizenCount and tonumber(M._denizenCount())) or nil
  -- The mark counts only once we have LEFT (S._leftAliveWatch, Gemini round 2): a failed or cancelled escape
  -- never marks the room we still stand in.
  rec.leftAt, rec.leftLanded = (rec.leftId ~= nil) and now() or nil, nil
end
S.LEFT_UNREAD = "denizens, no target reading" -- the placeholder leftId (S._expectReturn)

-- An escape's retreat record: the pursuit check and the latch (S._noteRetreat), and the escape bound's
-- judged return (S._expectReturn). A pull and a hit and run's step out call S._noteRetreat alone (C4).
local gaveBack = nil -- what the escape under way took from the room's record, for S._undoPanic: { room, pulls, again }
function S._noteEscape(from)
  if not from then return end
  gaveBack = nil
  if S.noTactics[from] then -- v4.7.849: we stood there and had to flee: its cycles come back (S._budgetSpent)
    gaveBack = { room = from, pulls = S.pulls[from], again = S._spentAgain[from] }
    S.noTactics[from], S.pulls[from], S._spentAgain[from] = nil, 0, nil
    S._why("note", "room " .. tostring(from) .. ": we fought it in place and had to flee -- hit and run is allowed there again", "fight in place")
  end
  S._expectReturn(from)
  S._noteRetreat(from)
end

-- A cycle that S._pullProgress counted as progress (2026-12-07 review, S2): the escape bound's count in
-- `cur` starts again from this reading. The hit and run's comparator is its own; its progress is ours.
function S._escapeBoundProgress(cur, why)
  local EB = ataxiaTemp and ataxiaTemp.escapeBound
  local rec = cur ~= nil and type(EB) == "table" and type(EB.rooms) == "table" and EB.rooms[cur]
  if not rec then return end
  local had = rec.stalls or 0
  rec.stalls = 0
  local id, hp = S._entryReading()
  if id then rec.id, rec.hp, rec.ref, rec.at = id, hp, hp, now() end
  if had > 0 then
    S._why("note", "room " .. tostring(cur) .. ": " .. tostring(why) .. " -- the escape bound counts again from 0 (it had "
      .. had .. ")")
  end
end

-- JUDGE AN ENTRY INTO `cur`. Returns true (a stall), false (progress, another target, or the baseline),
-- or nil (no reading, or `needFresh` and the reading is not fresh: nothing stored, the count stays);
-- then the room's count; then the reason. S._entryWatch asks with `needFresh` for every return, and
-- then judges the health IN the fresh Target.Info (S3), not the prompt's copy of it.
function S._entryStall(cur, needFresh)
  if cur == nil then return nil, 0, "no room" end
  local EB = S._escapeBoundState()
  local rec = EB.rooms[cur]
  local id, hp, why = S._entryReading()
  if not id then return nil, (rec and rec.stalls) or 0, why end
  if needFresh then
    local fresh, fwhy = S._readingFresh(id)
    if not fresh then return nil, (rec and rec.stalls) or 0, fwhy end
    local sent = tonumber(ataxiaTemp.targetInfoHp)
    if sent and ataxiaTemp.targetInfoId == id then hp = sent end
  end
  local max = ESCAPE_STALL_MAX
  if not rec then rec = { stalls = 0 }; EB.rooms[cur] = rec end
  local prevId, prevHp = rec.id, tonumber(rec.hp)
  local ref = tonumber(rec.ref) or prevHp
  rec.id, rec.hp, rec.at = id, hp, now()
  if prevId == nil or prevHp == nil then
    rec.stalls, rec.ref = 0, hp
    return false, 0, "baseline"
  end
  if prevId ~= id then
    local had = rec.stalls or 0
    rec.stalls, rec.ref = 0, hp
    S._why("note", "room " .. tostring(cur) .. ": another target (" .. denizenName(id) .. ", was " .. tostring(prevId)
      .. ") -- no stall; the escape bound counts again from 0" .. (had > 0 and (" (it had " .. had .. ")") or ""))
    return false, 0, "another target"
  end
  if hp <= ref - ESCAPE_PROGRESS_MIN then
    local had = rec.stalls or 0
    rec.stalls, rec.ref = 0, hp
    S._why("note", "room " .. tostring(cur) .. ": " .. denizenName(id) .. " " .. ref .. "% -> " .. hp
      .. "% since the count started -- progress; the escape bound counts again from 0" .. (had > 0 and (" (it had " .. had .. ")") or ""))
    return false, 0, "progress"
  end
  rec.stalls = (rec.stalls or 0) + 1
  -- S5: "it healed" only when the reading rose: above the health we left it at, else the last entry.
  local left = (rec.leftId == id) and tonumber(rec.leftHp) or nil
  rec.rose = hp > (left or prevHp)
  rec.leftId, rec.leftHp = nil, nil
  local trend = rec.rose and "it healed while we were away" or "no progress since we came back"
  local line = "room " .. tostring(cur) .. ": " .. denizenName(id) .. " is at " .. hp .. "% (" .. ref
    .. "% when the count started" .. ((prevHp ~= ref) and (", " .. prevHp .. "% at the last entry") or "") .. ")"
  if rec.stalls >= max then
    S._decide("hold", "<indian_red>ESCAPE BOUND<reset> -- back in " .. line .. ", " .. rec.stalls
      .. " stalled returns this ripple (the limit is " .. max .. "): " .. trend .. ", so the next escape "
      .. "from this room fights here instead.", "escape")
  else
    S._decide("stall", "<grey>stalled return " .. rec.stalls .. "/" .. max .. "<reset> -- " .. line
      .. "; " .. trend .. ".")
  end
  return true, rec.stalls, "stall"
end

-- EVERY PROMPT AND TICK (S.onVitals, S.onTick): note where we are, mark the rooms we are away from, and
-- judge a return once we stand in the room settled and on the ground. A judged return (or one not
-- judged for ENTRY_WAIT) disarms the room: one judgement per escape (C4). In the room with nothing to
-- judge, it takes the baseline, and a different target there (the old one died, or the basher took
-- another) starts a new count.
function S._entryWatch()
  local cur = M.map and M.map.current
  if cur == nil then return end
  S._noteRoomArrival() -- the backstop: the gmcp.Room handler notes it first
  local EB = S._escapeBoundState()
  local t = now()
  local up = S._gmcpFlying() or (S.state == "recovering" and not S.recoverGround)
  if EB.curRoom ~= cur or up then EB.curRoom, EB.curSince = cur, t end
  for room, r in pairs(EB.rooms) do
    if r.armed and (room ~= cur or up) then r.away = true end
  end
  if up then return end -- in the air: the landing is the entry
  if (t - (tonumber(EB.curSince) or t)) < (tonumber(S.ARRIVE_SETTLE) or 1.5) then return end -- not settled
  local rec = EB.rooms[cur]
  if rec and rec.armed and rec.away then
    local id, _, why = S._entryReading()
    local judged
    if id then judged, _, why = S._entryStall(cur, true) end -- a fresh reading only (2026-12-07 review)
    if judged ~= nil then
      rec.away, rec.armed = false, false
    elseif not (M._roomHasDenizens and M._roomHasDenizens()) then
      rec.away, rec.armed = false, false
      local had = rec.stalls or 0
      rec.id, rec.hp, rec.ref, rec.stalls = nil, nil, nil, 0
      S._why("note", "back in room " .. tostring(cur) .. ": no denizen here -- the target is gone; the escape bound counts "
        .. "again from 0" .. (had > 0 and (" (it had " .. had .. ")") or ""))
    elseif (t - EB.curSince) > ENTRY_WAIT then
      rec.away, rec.armed = false, false
      S._why("hold", "back in room " .. tostring(cur) .. ": " .. tostring(why) .. " for " .. ENTRY_WAIT
        .. " s -- this return is not judged", "stall check")
    end
    return
  end
  local id, hp = S._entryReading()
  if not id then return end
  if not rec or rec.id == nil then
    S._entryStall(cur) -- the baseline
  elseif rec.id ~= id then
    local had = rec.stalls or 0
    rec.id, rec.hp, rec.ref, rec.at, rec.stalls = id, hp, hp, t, 0
    if had > 0 then
      S._why("note", "room " .. tostring(cur) .. ": the target is now " .. denizenName(id) .. " -- the escape bound counts "
        .. "again from 0 (it had " .. had .. ")")
    end
  end
end

-- CAN A SURVIVAL FLOOR CATCH US HERE (2026-12-07 review, S1)? Nil when one can: the Roll Hide / Terror
-- panic tumble (the panic on), or the basher's last stand. Else the reason neither can. The floor's OWN
-- gates, read directly: never ataxiaBasher_lastStandWanted, which asks S._escapeRouteReady, which asks
-- the bound (a loop). Side-effect-free, except that ataxiaBasher_shieldPassHere forgets the room of an
-- old pass when we stand elsewhere (its own rule).
function S._escapeFloorWhyNot()
  if S._cfg().panic ~= false and S._shedsPursuers() then return nil end
  if not ataxiaBasher then return "no basher loaded" end
  if ataxiaBasher.lastStand == false then return "the last stand is off (bash laststand on)" end
  if not ataxiaBasher_lastStandCritical then return "no last stand loaded" end
  if ataxiaBasher_bravado and ataxiaBasher_bravado() then return "Bravado: no shield" end
  if ataxiaBasher_tattoosDead and ataxiaBasher_tattoosDead() then return ataxiaBasher_tattoosWhy() end
  if ataxiaBasher_recklessRage and ataxiaBasher_recklessRage() then return "Reckless Rage: no shield" end
  local breaker = ataxiaBasher_shieldBreakerHere and ataxiaBasher_shieldBreakerHere()
  if breaker then return tostring(breaker) .. " breaks shields" end
  if ataxiaBasher_shieldPassHere and ataxiaBasher_shieldPassHere() then return "hits passed our shield in this room" end
  local legs = ataxiaBasher_proneNoShield and ataxiaBasher_proneNoShield()
  if legs then return legs end
  return nil
end

-- At or under the escape line, or raw health at the panic floor: the moment a floor must act. The last
-- stand's own definition when it is loaded (basher/001), so the bound stands down where a stand would start.
local function boundCritical()
  local hp = hppFresh()
  if ataxiaBasher_lastStandCritical then return ataxiaBasher_lastStandCritical(hp) end
  return hp <= S.escapeLine()
end

-- Why the fight in this room may not start another escape, or nil. Side-effect-free (S._retreatBlock's
-- rule). Nil, and so no refusal, when: fewer than ESCAPE_STALL_MAX stalled returns here this ripple; the
-- target counted is no longer our target here; or an exemption holds (the header above: the player's
-- ESCAPE, the lock retreat, the phial disengage, a lethal hit, both arms out, dying fast, no floor).
-- The text has no live value in it (C3): the same bound gives the same reason on every round.
function S._escapeBoundWhy()
  if outLeaving or phialLeaving or S._lockLeaving then return nil end
  local cur = M.map and M.map.current
  local EB = ataxiaTemp and ataxiaTemp.escapeBound
  if cur == nil or type(EB) ~= "table" or type(EB.rooms) ~= "table" then return nil end
  if EB.ripple ~= ((M.run and tonumber(M.run.ripple)) or 0) then return nil end
  local rec = EB.rooms[cur]
  local max = ESCAPE_STALL_MAX
  if not rec or (rec.stalls or 0) < max then return nil end
  if tonumber(target) ~= rec.id or not presentHere(rec.id) then return nil end
  if S._lethalHit() then return nil end -- C1: the latch's exemptions (S._spentExemption)
  if S._armsOut() then return nil end
  if (ataxiaBasher_isDamageRateExtreme and ataxiaBasher_isDamageRateExtreme()) or S.dyingFastRecent() then return nil end
  if boundCritical() and S._escapeFloorWhyNot() then return nil end -- S1: nothing would catch us
  local ref = tonumber(rec.ref) or tonumber(rec.hp)
  return rec.stalls .. " stalled returns into room " .. tostring(cur) .. " this ripple: " .. denizenName(rec.id)
    .. " was at " .. tostring(rec.hp) .. "% when we came back (" .. tostring(ref) .. "% when the count started) -- "
    .. (rec.rose and "it healed while we were away" or "no progress since we came back")
    .. ", so we fight it here (the limit is " .. max .. ")"
end

-- ---------------------------------------------------------------------------
-- THE LOCK RETREAT: LEAVE BEFORE THE LOCK CLOSES, HEAL, GO BACK IN (2026-12-01)
-- ---------------------------------------------------------------------------
-- User, 2026-12-01: "Please try and leave the room when getting close to hard lock and true lock
-- (before this). Heal up and then go back in." The log: Dyissan archers in the tower; the prompt read
-- `Locks: PRE-LOCK 2/3` (asthma, slickness) at 91% health for 1.5 s, then `Locks: soft, hard` when
-- the next volley gave anorexia, and the swarm said "cannot leave this room -- we already left one
-- room -- what is in this one we kill". Health never fell: no HP-gated path can see a lock coming.
--
-- WHEN. Our own lock stage (`ataxia_lockStage`, can(x)/003, the same tests as the prompt's `Locks:`
-- labels): 1 = two of asthma / slickness (or bloodfire) / anorexia ("PRE-LOCK 2/3"), 2 soft, 3 hard,
-- 4 true. At 1 or above, with a denizen here and the swarm idle, S.onVitals asks S._maybeLockRetreat.
--
-- HOW. Through S.disengage, the tactical "get out now" built for locks (v4.7.215): the validated back
-- route (a pull: funnel, then the re-entry gate), or else a door into a room we cleared (rank 1, never
-- unexplored, never lava). Everything the disengage refuses still refuses: bound, a queued last-stand
-- shield, followed, Prey, the U-turn, no route. Only the one-retreat latch (v4.7.482) is lifted, as an
-- exemption of the lock retreat's own (S._lockLeaving, read first by S._spentExemption).
--
-- THE WAY BACK. S._lockReturn remembers the room we left. When the recovery that follows ends at
-- returnAt (85%) and cured, or the landing room is empty and we are already fit, S._lockGoBack walks
-- back in through the door to that room (state "reenter"). A pull's own re-entry also counts.
--
-- THE BOUND (so it cannot loop): at most LOCK_RETREAT_MAX (2) landed lock retreats out of one room per
-- ripple (S._lockRetreats, cleared by S.onRipple); none out of the landing room before we have gone
-- back (that room is fought, the v4.7.482 rule); a lost move spends nothing. Each refusal says why.
S.LOCK_RETREAT_MAX = S.LOCK_RETREAT_MAX or 2
S.LOCK_RETURN_MAX = S.LOCK_RETURN_MAX or 120 -- seconds the way back is remembered
S._lockRetreats = S._lockRetreats or {}
local LOCK_STAGE_NAMES = { "PRE-LOCK 2/3", "SOFT LOCK", "HARD LOCK", "TRUE LOCK" }

-- Our lock stage (0..4) and its label, from can(x)/003. 0 when that file is not loaded.
function S._lockStage()
  local st = 0
  if type(ataxia_lockStage) == "function" then
    local ok, n = pcall(ataxia_lockStage)
    st = ok and tonumber(n) or 0
  end
  if st <= 0 then return 0 end
  local comps = (type(ataxia_lockComponents) == "function" and ataxia_lockComponents()) or {}
  return st, (LOCK_STAGE_NAMES[st] or "LOCK") .. " (" .. table.concat(comps, " ") .. ")"
end

-- What we leave for at ANY health: a lock, or else the shadowy basilisk with many afflictions of the mind on us (033), as a first stage. The third value
-- is true for him. Read by the lock retreat and by what must not hold us in there or call a way out back. NOT by the hit and run's refusal, its way back
-- in and the choice between walk and tumble (review of the first cut): where this retreat cannot go, the hit and run steps out as before.
function S._leaveStage()
  local st, label = S._lockStage()
  if st >= 1 then return st, label, false end
  local gaze, words = false, nil
  if M.gaze and M.gaze.risk then gaze, words = M.gaze.risk() end
  if gaze then return 1, words, true end
  return 0
end

-- His retreats are counted apart: two of them must not take a real lock's two.
local function retreatKey(room, gaze) return gaze and ("gaze " .. tostring(room)) or room end

-- The door of the current room that leads into `dest`, short form, or nil. Walked edges first.
function S._doorTo(dest)
  local MAP = M.map
  local cur = MAP and MAP.current
  local r = cur and MAP.rooms and MAP.rooms[cur]
  if dest == nil or not r then return nil end
  for _, field in ipairs({ "edges", "exits" }) do
    local t = r[field]
    if type(t) == "table" then
      local dirs = {}
      for d, v in pairs(t) do if v == dest then dirs[#dirs + 1] = d end end
      table.sort(dirs)
      for _, d in ipairs(dirs) do
        local long = MAP.normDir and MAP.normDir(d) or d
        if MAP.OFFSETS and MAP.OFFSETS[long] then return MAP.shortDir and MAP.shortDir(long) or d end
      end
    end
  end
  return nil
end

-- Record what the map shows about a lock retreat under way: the landing (counted once, here) and
-- the arrival back in the room we left. Called by S.onVitals, S.onTick and S._maybeLockRetreat.
function S._noteLockTrip()
  local r = S._lockReturn
  if not r then return end
  local cur = M.map and M.map.current
  if (now() - (tonumber(r.at) or 0)) > (tonumber(S.LOCK_RETURN_MAX) or 120) then
    S._lockReturn = nil
    S._why("hold", "the lock retreat's way back is " .. (tonumber(S.LOCK_RETURN_MAX) or 120)
      .. " s old: the sweep goes on from here", "go back in")
    return
  end
  if cur == nil then return end
  if cur ~= r.from and not r.landed then
    r.landed = true
    local key = retreatKey(r.from, r.gaze)
    S._lockRetreats[key] = (S._lockRetreats[key] or 0) + 1
  elseif cur == r.from and r.landed then
    S._lockReturn = nil
    S._decide("back in", "<green>back in the room we left for the lock<reset> (" .. hpp() .. "%) -- fighting on.")
  end
end

-- THE LOCK RETREAT. True when it started one. Says why it did not, once per 5 s, when we are locking
-- and a denizen is here; silent when there is no lock to leave (that is no refusal).
function S._maybeLockRetreat(hp, quiet)
  S._noteLockTrip()
  -- `quiet`: the HP ladder speaks next on this prompt, so a refusal here is recorded, not echoed.
  local say = quiet and function(_, msg, action, refused) if S._rowDue("lock") then S._why(action, msg, refused) end end or S._sayOnce
  local stage, label, gaze = S._leaveStage()
  if stage < 1 then return false end
  if not (M._roomHasDenizens and M._roomHasDenizens()) then return false end -- nothing here to leave
  local function gazeRefused() -- FITNESS waits no longer for a step that does not go (033 G.holds)
    ataxiaTemp = ataxiaTemp or {}
    ataxiaTemp.mnemGazeNo = { room = M.map and M.map.current, at = now() }
  end
  if gaze then
    local tell = say
    say = function(...) gazeRefused(); return tell(...) end
  end
  local head = "<indian_red>" .. label .. "<reset> at " .. tostring(hp or hpp()) .. "%"
  if S.state ~= "idle" then
    if S._rowDue("lock") then S._why("hold", label .. ": no lock retreat while the swarm is " .. tostring(S.state), "lock retreat") end
    -- He came along, or he stands where we heal: no step goes from here, so FITNESS does not wait for one. On a pull the step is under way: it waits.
    if gaze and (S.state == "funnel" or S.state == "recovering") then gazeRefused() end
    return false
  end
  local cur = M.map and M.map.current
  local r = S._lockReturn
  if r and r.landed and cur ~= r.from then
    say("lock-landing", head .. " -- NOT leaving: this is where the last lock retreat landed, and "
      .. "what is in this one we kill (going back in needs " .. (tonumber(S._cfg().returnAt) or 85) .. "% and cured).",
      "hold", "lock retreat")
    return false
  end
  local count = cur ~= nil and retreatKey(cur, gaze) or nil
  local done = (count ~= nil and S._lockRetreats[count]) or 0
  local max = tonumber(S.LOCK_RETREAT_MAX) or 2
  if done >= max then
    say("lock-bound", head .. " -- NOT leaving: " .. done .. " lock retreats out of this room this ripple"
      .. " (the limit is " .. max .. "): fighting here, the curing and the lock breakers own it.", "hold", "lock retreat")
    return false
  end
  local why = label .. ", lock retreat " .. (done + 1) .. " of " .. max .. " from this room"
  S._lockLeaving = { why = why }
  local okCall, ok, dwhy = pcall(S.disengage, "LOCK: " .. label)
  S._lockLeaving = nil
  if not okCall then
    say("lock-error", head .. " -- the lock retreat failed: " .. tostring(ok) .. ".", "hold", "lock retreat")
    return false
  end
  if not ok then
    say("lock-no", head .. " -- NOT leaving: " .. tostring(dwhy or "the disengage refused") .. ".",
      "hold", "lock retreat")
    return false
  end
  -- S.disengage answers true for a tumble in the air too (that tumble is ours to wait for): only a
  -- retreat that this call started is a lock retreat with a way back.
  if S.state == "idle" then return true end
  -- OUTDOORS IT HOVERS: the recovery flies up here and lands here, so there is no way back to walk.
  -- It counts at once (a hover never lands in another room), or the bound would never see it.
  if S.state == "recovering" and not S.recoverGround then
    if count ~= nil then S._lockRetreats[count] = done + 1 end
    S._decide("lock retreat", head .. " -- leaving before the lock closes (" .. why .. "): flying up to heal "
      .. "and cure, then landing here.")
    return true
  end
  S._lockReturn = { from = cur, at = now(), label = label, gaze = gaze or nil }
  S._decide("lock retreat", head .. " -- leaving before the lock closes (" .. why .. "); we heal to "
    .. (tonumber(S._cfg().returnAt) or 85) .. "% and cure, then go back in.")
  return true
end

-- Walk back into the room the lock retreat left, if we are fit and next to it. True when the move
-- went out. Every refusal drops the way back and says why: the sweep then goes on from here.
function S._lockGoBack()
  S._noteLockTrip()
  local r = S._lockReturn
  if not r then return false end
  local MAP = M.map
  local cur = MAP and MAP.current
  if cur == nil or cur == r.from then return false end
  local function drop(why)
    S._lockReturn = nil
    S._decide("hold", "<grey>not going back in after the lock retreat<reset>: " .. why .. " -- the sweep goes on.",
      "go back in")
    return false
  end
  if not S._mayReturn() then
    return drop(hpp() .. "%" .. (S._afflicted() and " and still afflicted" or "") .. S._bleedWords() .. S._manaWords()
      .. " (going back in needs " .. (tonumber(S._cfg().returnAt) or 85) .. "% and cured)")
  end
  local dir = S._doorTo(r.from)
  if not dir then return drop("no known door from here into the room we left") end
  if M.edgeIsLava and M.edgeIsLava(cur, dir) then return drop("the door back is lava") end
  if M.roomIsLava and M.roomIsLava(r.from) then return drop("the room we left is lava") end
  if S.moveLocked() then return false end -- a tumble in the air: the next tick decides
  -- A re-entry move that was lost ("re-entry move lost -- reassessing") is tried once more, no more.
  r.tries = (r.tries or 0) + 1
  if r.tries > 2 then return drop("the move back was lost twice") end
  S.swarmRoom, S.funnelRoom, S.fwdShort = r.from, cur, dir
  S.mode = nil
  S.state = "reenter"
  S._restoreRetreat() -- going back in, fit, is a new engagement with its own retreat (as _beginReenter)
  -- Refused (S._tacticalGo, the tumble's price): above our maximum the way back is dropped and the sweep goes
  -- on now (false); above our health now the recovery heals first and owns the tick (true).
  if S._tacticalGo(dir, "<green>healed after the lock retreat<reset> (" .. hpp() .. "%, cured) -- going back in") == false then
    if S.state == "recovering" then return true end
    S._lockReturn = nil
    return false
  end
  return true
end

-- ---------------------------------------------------------------------------
-- HIT AND RUN WHERE THE DENIZENS HIT HARD (2026-12-01)
-- ---------------------------------------------------------------------------
-- User, 2026-12-01: "Starting around level 30 (wades), the denizens start hitting very hard depending
-- on your boons, when we see that it is better to do hit and run tactics. Hit, run, heal quickly, go
-- back in hit, run, heal. Time for one sip and go back in." And the bar: "I mean 4K a hit here", on a
-- lesser fire elemental's flare that printed `Health lost: 2364 (fire).` and `Health lost: 2631
-- (asphyxiation).` (4995, one attack) and left us at 4263 health.
--
-- WHEN. From wade `swarm.hitRunFrom` (30), in a room where one attack in the last HIT_RUN_MEMORY
-- seconds took `swarm.hitRunHit` (4000) health or more. "Depending on your boons": the wade alone does
-- not decide, the damage we take does. One attack is the sum of its `Health lost:` lines
-- (ataxiaBasher_biggestHitHere, basher/001: lines within 0.25 s in one room are one attack), the
-- record the lethal-hit rule (v4.7.514) and the Magi stands already read. Absolute health, not a
-- percentage: the user named a number.
--
-- THE CYCLE is the swarm's own pull, with a quicker way back:
--   hit      the next attack round carries the step out (S.decorate), exactly as a pull;
--   run      into the room we came from, which the sweep cleared (rank 1: never unexplored, never
--            lava, never the room we just fled);
--   heal     in the funnel room: one health sip ("The elixir heals and soothes you.", stamped
--            ataxiaTemp.healthSipAt by balances/002), or one Hot Springs heal (hotSpringsHealAt,
--            magi_offense_tracking/033), or one sip clock (HIT_RUN_SIP_CLOCK) with neither;
--   back in  when, besides that one heal, no attack of the last HIT_RUN_MEMORY s is as big as our
--            health (one blow in there must not kill), no lock is forming, and health is above the
--            escape line and the panic floor; with two or more there, one round of all of them leaves
--            us above the escape line (2026-12-14, S._hitRunReady). Not the 85%-and-cured bar.
-- Back in, the assess starts the next cycle while the hits stay hard.
--
-- LEAVE FIRST, NO HIT, when the next blow kills (S._lethalHit) or we are dying fast and have not
-- left since (S.dyingFastRecent): the user's rule of v4.7.545, "if we are dying fast, we should leave,
-- heal up and then stormhammer once and run out of the room again".
--
-- WHAT ENDS IT: the room clear; the hits no longer hard (none that big in HIT_RUN_MEMORY s); the
-- escape line or the panic floor (the ladder, the panic and the last stand own those); a lock forming
-- (the lock retreat owns it); followers (the funnel fights them, as a pull's); MAX_PULLS cycles with
-- no progress (the pull budget: no kill, no chip on the target), then the room is fought in place;
-- no heal and safe way back within HIT_RUN_WAIT_MAX s next door (the ordinary re-entry decides).
--
-- The one-retreat latch (v4.7.482) does not refuse it: an exemption of its own kind, "hitrun", read
-- only while one cycle starts (S._hitRunLeaving), as the lock retreat's. Each cycle's re-entry gives
-- the retreat back, as every re-entry does.
S.HIT_RUN_MEMORY = S.HIT_RUN_MEMORY or 30      -- seconds an attack that big keeps the cycle going (the lethal window)
S.HIT_RUN_SIP_CLOCK = S.HIT_RUN_SIP_CLOCK or 4.4 -- one sip clock with no sip seen: ALL LOGS median (kb/mechanics/foundations.md)
S.HIT_RUN_WAIT_MAX = S.HIT_RUN_WAIT_MAX or 12   -- seconds next door for one heal and a safe way back; then the ordinary re-entry
-- BRAVADO HAS NO HIT RECORD (the death of 2026-12-04, wade 45, Celepharn). Reckless, the game prints
-- no `Health lost:` line and the prompt reads 100% (kb/afflictions/README.md), so the bar above is
-- never met, and the dying-fast and escape-line checks are blind too. Three lives were spent fighting
-- one boss in place, each dead 14-21 s after it went in. Under Bravado, BRAVADO_CLOCK seconds of
-- fighting in this room (the explorer's stamp, M.explore.fightingAt) stand for the bar. While the
-- swarm holds the room next door its tick is the swarm's and the stamp stays, so every later visit is
-- one cycle, as a hard hitter's; the cycle ends as any other (room clear, MAX_PULLS with no progress).
-- A file local, not S.BRAVADO_CLOCK: S is saved, and the first save would freeze the number on the profile (see
-- HIT_RUN_RATE_WINDOW below).
local BRAVADO_CLOCK = 10

-- Does the rule apply to this room? Side-effect-free. True, the biggest attack here, the bar and,
-- under Bravado with no hit that big, the reason; or false and why (context, not a refusal: off,
-- below the wade, nobody here, no hit that big).
function S._hitRunApplies()
  local s = S._cfg()
  if s.hitRun == false then return false, "hit and run is off (mnem swarm hitrun on)" end
  local ripple = (M.run and tonumber(M.run.ripple)) or 0
  local from = tonumber(s.hitRunFrom) or 30
  if ripple < from then return false, "wade " .. ripple .. " is below " .. from end
  if not (M._roomHasDenizens and M._roomHasDenizens()) then return false, "no denizen here" end
  local big = ataxiaBasher_biggestHitHere and tonumber((ataxiaBasher_biggestHitHere(tonumber(S.HIT_RUN_MEMORY) or 30)))
  local bar = tonumber(s.hitRunHit) or 4000
  if mnemBravado and not (big and big >= bar) then
    local E, cur = M.explore, M.map and M.map.current
    local since = E and cur ~= nil and E.fightingRoom == cur and tonumber(E.fightingAt)
    local clockS = BRAVADO_CLOCK
    if since and now() - since >= clockS then
      return true, big, bar, "Bravado: health unknown, " .. math.floor(now() - since) .. "s in the room"
    end
  end
  if not ataxiaBasher_biggestHitHere then return false, "no hit record loaded" end
  if not big then return false, "no hit taken here in " .. (tonumber(S.HIT_RUN_MEMORY) or 30) .. " s" end
  if big < bar then return false, "the biggest attack here took " .. big .. " (the bar is " .. bar .. ")" end
  return true, big, bar
end

-- The escape line or the panic floor: the ladder, the panic and the last stand own that health.
function S._hitRunLadderWhy(hp)
  hp = tonumber(hp) or hpp()
  local line = S.escapeLine()
  if hp <= line then return "health " .. hp .. "% is at the escape line " .. line .. "%: the escape ladder owns it" end
  local floor = S.panicFloor()
  local raw = (ataxia_effHp and ataxia_effHp()) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.hp)
  if floor > 0 and raw and raw > 0 and raw <= floor then
    return "health " .. raw .. " is at the panic floor " .. floor .. ": the escape ladder owns it"
  end
  return nil
end

-- ---------------------------------------------------------------------------
-- ONE ROUND OF EVERY DENIZEN, AND WHAT A NEW WALL COSTS (2026-12-14)
-- ---------------------------------------------------------------------------
-- The death of 2026-12-14 (Serpent, wade 33, <profile>/wades/deaths/2026-12-14_103943.txt; seen live
-- 2026-12-14: "There are 3 lava wyrms here. A massive centipede is coiled tightly in a corner."):
--   * THE WALL. The cycle's step out was `point <bracers> east`, then `leap e`. The point waited for the
--     hit's balance (10:39:00.523 "You raise your hands dramatically and summon an icewall to the east.",
--     "Equilibrium used: 2.37s."), and the leap waited for that equilibrium (10:39:02.977): 8.3 s among
--     four, 94% to 39%. The wyrms bit every 2.0-2.1 s (10:38:56.231, :58.257, :39:00.275, :02.351), so the
--     wall's equilibrium is one more round of every denizen before the leap. A NEW wall goes up only when
--     the rounds of those seconds (the hit's balance and the wall's equilibrium: 2.0 of them, 2.3 from ripple 25, 3.1 from 50)
--     leave us above the escape line; else the plain step through the open door, which waits for the hit's balance alone.
--   * THE WAY BACK IN. "one health sip (87%), one blow in there is not lethal: back in" at 10:39:05.876;
--     in 0.73 s five denizens took 64%. Back in needs one round of EVERY denizen of that room (S._roomRound)
--     to leave us above the escape line (S._hitRunReady).
-- Both apply to a room of two or more: with one denizen its round is one blow, and the rules of 2026-12-01
-- (one blow must not kill; Maklak's Promise walls the door at any count) stand.
-- A denizen's round is its own biggest attack this ripple (mnemosyne/018 K.knownBlow, filed by
-- S.noteRoomHit for every class); one with no record counts the room's biggest attack of the last
-- HIT_RUN_MEMORY s (ataxiaBasher_biggestHitHere, any room: next door it is the room we left).
local WALL_EQ = 2.97 -- s of equilibrium our icewall costs, OURS: 17 of 28 (all 15 of a Serpent), else 1.95 to 2.37 (kb/mechanics/walls-and-jumps.md)
local WALL_STAY = 1.7 + WALL_EQ -- with the short swing in front of it; the jump behind the wall went 2.99 s after it (median)

-- The mob keys (basher/001 ataxiaBasher_mobKey) of the hostile denizens here, sorted. Own denizens are out.
function S._kindsHere()
  local own, out = ataxiaBasher_isOwnDenizen, {}
  for id, name in pairs((ataxia and ataxia.denizensHere) or {}) do
    if type(name) == "string" and not (own and own(name)) and not (ataxiaBasher_isMount and ataxiaBasher_isMount(id)) then
      out[#out + 1] = (ataxiaBasher_mobKey and ataxiaBasher_mobKey(name)) or name:lower()
    end
  end
  table.sort(out)
  return out
end

-- The same hostile denizens: id (a number) -> name.
function S._namesHere()
  local own, out = ataxiaBasher_isOwnDenizen, {}
  for id, name in pairs((ataxia and ataxia.denizensHere) or {}) do
    if tonumber(id) and type(name) == "string" and not (own and own(name)) and not (ataxiaBasher_isMount and ataxiaBasher_isMount(id)) then out[tonumber(id)] = name end
  end
  return out
end

-- IS THE DENIZEN LIST THIS ROOM'S? (Gemini review of the count rule, 2026-12-14.) The List stamps its room
-- (update_stuff/003, ataxiaTemp.denizensRoom); without a stamp the explorer's settle window decides.
-- THE LIST COMES FIRST (2026-12-21). The 2026-12-14 comment here said Room.Info lands before the List; the wade of
-- 2026-12-21_094634 shows the opposite on a move (822 of 823 room changes, OURS): the List came 2-3 ms BEFORE the
-- Room.Info, so it stamped the room we left, and this check refused the new room's own list for LIST_WAIT s (147
-- times in that part, "no denizen list for this room"). The Room.Info now claims the List that came just before it
-- (update_stuff/003 ataxia_roomListClaim), and each reader here asks for that claim first.
-- The game's room id, not the map's key: under dementia the map keys by dead reckoning ("dr:2,1").
-- NEVER FOR LONG (Gemini review of v4.7.669): a Room.Info with no List after it (dementia invents a room id on
-- each push) would block the hit and run for the whole fight. After LIST_WAIT s in one room the list we
-- have is used, said once a room; under dementia the stamp is not read at all (the settle window decides).
local LIST_WAIT = 2
function S._roomListFresh()
  if ataxia_roomListClaim then pcall(ataxia_roomListClaim) end
  if S._skyList() then return false end
  local cur = gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num
  local stamp = ataxiaTemp and ataxiaTemp.denizensRoom
  local demented = M.map and M.map.drActive and M.map.drActive()
  if stamp == nil or cur == nil or demented or stamp == cur then
    if ataxiaTemp then ataxiaTemp.mnemListWait = nil end
    if stamp ~= nil and cur ~= nil and stamp == cur then return true end
    return not (M.explore and M.explore.settling)
  end
  local w = ataxiaTemp.mnemListWait
  if type(w) ~= "table" or w.room ~= cur then
    w = { room = cur, at = now() }
    ataxiaTemp.mnemListWait = w
  end
  if now() - w.at < LIST_WAIT then return false end
  if not w.said then
    w.said = true
    S._decide("hold", "<grey>no denizen list for this room in " .. LIST_WAIT .. " s<reset> -- using the one we have.",
      "the room's list")
  end
  return true
end

-- One round of blows from `kinds` (a list of mob keys; nil: the denizens here) and `count` (more than the
-- kinds: each extra one is a denizen we did not name). Returns the sum, the number of denizens, how many are
-- known by their own blow; or nil, the number, the known, and why not (a blow unknown and no attack recorded).
-- `anyRoom`: the room's biggest attack from any room (next door, where the room we left is another room);
-- else this room's only (Gemini review: a hit in an earlier room priced a weak room). A blow of an earlier
-- ripple does not count (Gemini review: under Bravado no line files a new one, and an old, smaller blow
-- passed for the round).
function S._roomRound(kinds, count, anyRoom)
  if type(kinds) ~= "table" then kinds = S._kindsHere() end
  local n = math.max(#kinds, tonumber(count) or 0)
  if n <= 0 then return nil, 0, 0, "no denizen" end
  local K = M.magiKite
  local big = ataxiaBasher_biggestHitHere
    and tonumber((ataxiaBasher_biggestHitHere(tonumber(S.HIT_RUN_MEMORY) or 30, anyRoom and true or false)))
  local ripple = (M.run and tonumber(M.run.ripple)) or 0
  local sum, known = 0, 0
  for i = 1, n do
    local key = kinds[i]
    local b, at
    if key and K and K.knownBlow then b, at = K.knownBlow(key) end
    b = (tonumber(at) == ripple) and tonumber(b) or nil
    if b then
      sum, known = sum + b, known + 1
    elseif big then
      sum = sum + big
    else
      return nil, n, known, "the blow of " .. tostring(key or "one of them") .. " is not known and no attack was recorded"
    end
  end
  return sum, n, known
end

-- Our health (minus the numbness debt; the estimate while it is hidden) and our maximum.
local function hpAndMax()
  local hp = (ataxiaBasher_safeHp and ataxiaBasher_safeHp()) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.hp)
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals
  local max = tonumber(v and v.maxhp) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.maxhp)
  return tonumber(hp), max
end

-- Why the step out may not raise a NEW wall here, or nil (it may). Nothing known of the blows: nil, the wall
-- as before (a price from our record was counted and does not pay: 07-explorer.md, "With no blow known"). Side-effect-free.
-- KEPT (Gemini review of v4.7.669): with Maklak's Promise under Prey or a swarm that follows, the wall is what lets
-- the step out shed them (else the cycle is refused and we tank until the escape walls anyway, at 35%); two
-- or more greater elementals are isolated behind it. There the wall goes up as before.
-- `kinds`: who is in that room, when we ask from next door (S._hitRunEntry).
function S._wallCostWhy(count, kinds)
  if S._greaterCount(kinds) >= 2 then return nil end
  if S._maklakWalls(kinds) and (S._preyTracks() or S._pursued()) then return nil end
  local round, n, known = S._roomRound(kinds, count, kinds ~= nil)
  if not round or round <= 0 or n < 2 then return nil end -- one denizen: its round is one blow (the 2026-12-01 rule)
  local hp, max = hpAndMax()
  if not (hp and max and max > 0) then return nil end
  local line = S.escapeLine()
  -- As many rounds as those seconds hold at the beat of this ripple (v4.7.848), two at least: 2.3 from ripple 25, 3.1 from 50. It was two everywhere.
  local beat = ataxiaMobs and ataxiaMobs.beat and tonumber((ataxiaMobs.beat(M.run and M.run.ripple))) or 0
  local rounds = math.max(2, beat > 0 and WALL_STAY / beat or 2)
  local after = hp - rounds * round
  if after * 100 >= line * max then return nil end
  return string.format("no new wall: it costs %.2f s of equilibrium (OURS) after the hit's balance; %.1f rounds of the %d here"
    .. " (~%d a round, %d known by their own blow) leave %d%%, under the escape line %d%% -- the plain step through the open"
    .. " door, at the hit's balance", WALL_EQ, rounds, n, round, known, math.floor(after * 100 / max), line)
end

-- THE COUNT, LIVE (Gemini review, 2026-12-14). `hr.count` was set when the cycle started and only the
-- pulling tick refreshed it, which never runs while a move is armed: a room thinned to one or two kept the
-- cycle. Every prompt in the cycle's room, with that room's list in, writes the count and the kinds; next
-- door they stay the last seen.
function S._hitRunNoteRoom()
  local hr = S._hitRun
  if not hr then return false end
  local cur = M.map and M.map.current
  if cur == nil or cur ~= hr.room or not S._roomListFresh() then return false end
  hr.count = (M._denizenCount and M._denizenCount()) or hr.count
  hr.kinds = S._kindsHere()
  hr.seen, hr.names = S._idsHere(), S._namesHere() -- whom the next way in can aim at (S._hitRunAim)
  hr.guestAt = ataxiaTemp and ataxiaTemp.giftGiver and now() or nil -- Ironbeard was here as a guest on the last prompt in this room
  -- "Cannot see him" (S.onTargetMissing) is over when a later list of this room names him: that line comes also when a refused step ran the hit next door.
  local listAt = tonumber(ataxiaTemp and ataxiaTemp.denizensRoomAt)
  for id, at in pairs(type(hr.gone) == "table" and hr.gone or {}) do
    if hr.seen[id] and listAt and listAt > (tonumber(at) or 0) then
      hr.gone[id] = nil
      if hr.slain then hr.slain[id] = nil end -- the other one of his kind died: his own death counts when it comes
    end
  end
  return true
end

-- OUR LAST HIT EMPTIED THE ROOM (v4.7.829). The step out rides the hit, so it goes also when the hit kills the last one in there. We then
-- waited next door for a heal and went back in to hit nobody: 18 of 30 ways back in the wade 2026-12-22_165823 (OURS), one of them 13.5 s
-- from the kill to the sweep's next step (17:33:34 to 17:33:47). True when the room's own fresh list showed nobody on the last prompt in there
-- (S._hitRunNoteRoom); a nightmare that forms in there counts itself in (S.onSpawnFormed).
function S._hitRunEmptied()
  local hr = S._hitRun
  return type(hr) == "table" and tonumber(hr.count) == 0 and type(hr.kinds) == "table" and #hr.kinds == 0
end

-- OUR HIT KILLED THE LAST ONE, AND THE STEP OUT STILL WAITS FOR THE HIT'S BALANCE: STAY (v4.7.846). OURS, wade 2026-12-23_142055: 26 of 160
-- tumbles left a room that was already empty, 8.3 s of balance each; in 23 of them the kill came 0.74 to 4.8 s before the tumble. So the
-- queue is cleared and the tick goes on as an idle one, here. Asked EMPTY_WAIT s after the first prompt that shows nobody: under Dreambound a
-- nightmare was added 36 ms after the slain line. Only on this room's own list (S._roomListProven); not for a wall pull, whose wall
-- we noted when we sent it. The pulling branch of S.onTick is no place for this: the explorer's tick ends before it while a move is armed.
-- The clear is `cq all`: the game holds the refused step in the BALANCE queue (kb/mechanics/balance-and-queueing.md), and with it goes the
-- gold command of the kill, which the next round sends again.
local EMPTY_WAIT, EMPTY_LATE = 0.15, 1.5
function S._emptyStayWhyNot()
  local hr, cur, w = S._hitRun, M.map and M.map.current, S._moveWatch
  if not hr or S.state ~= "pulling" or cur == nil or cur ~= hr.room or cur ~= S.swarmRoom then return "no step out waits here" end
  if ataxiaTemp.swarmPullDir ~= nil or (hr.inHit and not hr.arrivedIn) then return "the hit has not gone" end
  if S.mode == "wall" then return "a wall pull" end
  if not S._roomListProven() then return "this room's list is not in" end
  S._hitRunNoteRoom()
  if not S._hitRunEmptied() then return "a denizen is here" end
  if S.moveLocked() then return "the tumble is under way" end
  if not w or w.room ~= cur or w.lost then return "no step of ours is watched" end
  if w.ranAt and not w.held then return "the queue ran the step" end
  if M.roomLava and M.roomLava() then return "standing in lava" end
  return nil
end
function S._emptyLook()
  if not (S._hitRun and S.state == "pulling" and S._hitRunEmptied()) or ataxiaTemp.mnemEmptyT then return false end
  if S._emptyStayWhyNot() then return false end
  ataxiaTemp.mnemEmptyT = tempTimer(EMPTY_WAIT, function() ataxiaTemp.mnemEmptyT = nil; pcall(S._emptyStay) end)
  return true
end
function S._emptyStay()
  local no = S._emptyStayWhyNot()
  if no then return false, no end
  sendNoted("cq all", "the step out of a room that our hit emptied")
  S._stopMoveWatch("the room is empty")
  if M._disarmMove then M._disarmMove() end -- else explore.moving holds every tick until its timer
  S._restoreWayBack()
  S._forgetUnlandedRetreat() -- we did not leave: the one retreat stays ours (docs/reviews/rca-emptied-room-2026-12-23.md)
  if ataxiaTemp.mnemLeftRooms and ataxiaTemp.mnemLeftRooms.rooms then ataxiaTemp.mnemLeftRooms.rooms[S.swarmRoom] = nil end
  ataxiaTemp.mnemEmptyBack = { at = now(), room = S.swarmRoom }
  ataxiaTemp.swarmTumbleSentAt, ataxiaTemp.mnemOutTumbles = nil, nil
  S.state, S._escaping, S._escapeStartedAt, S._pullRetries, S._hitRun = "idle", nil, nil, nil, nil
  S._clearHold()
  S.escapeOff()
  S._decide("stay", "<green>the room is empty<reset> -- our hit killed the last one: the step out is taken back (" .. hpp() .. "%).", "step out")
  if M._scheduleTick then M._scheduleTick() end
  return true
end
-- The clear came too late: the tumble began. It lands next door and the sweep goes on from there, as before; but what we queued since would
-- run in that room when the tumble's balance is back, so it goes (S._takeBackLate has the same case for the panic).
function S._emptyBackLate()
  local t = ataxiaTemp.mnemEmptyBack
  ataxiaTemp.mnemEmptyBack = nil
  if type(t) ~= "table" or t.room ~= (M.map and M.map.current) or S.state ~= "idle" then return false end
  if ataxiaTemp.seclusionSentAt then return false end -- only the ride home waits in the queue now: it sent its own `cq all`
  if now() - t.at < 0 or now() - t.at > EMPTY_LATE then return false end
  if M._disarmMove then M._disarmMove() end
  if not (M.roomLava and M.roomLava()) then sendNoted("cq all", "what waits behind a tumble that outran its clear") end
  S._decide("go on", "<grey>the tumble began before our clear reached the game<reset> -- on with the sweep where it lands.", "stay")
  return true
end

-- EVERYONE WHO COULD FOLLOW US DIED HERE (v4.7.846). OURS, 2026-12-23 17:23: all 3 of that room followed us through the door and died; the last one
-- at 17:23:35.4, then 5.6 s of waiting for a follower, and a leap back into an empty room. Counted by the slain lines and by KIND, not by the
-- basher's target: the blade killed another spider than our target there, so that id died twice. Every kind that we left in there must have died
-- here, as often as it stood there (a nightmare or a stranger that dies here counts for nobody). A kill in another room is not counted.
function S._funnelDeath(name, away)
  local D, cur = ataxiaTemp and ataxiaTemp.mnemFunnelDead, M.map and M.map.current
  if away or type(D) ~= "table" or type(name) ~= "string" or S.state ~= "funnel" or cur == nil or cur ~= S.funnelRoom then return end
  -- One that never stood in there is here: the dead one may be it, and its kind would count for one that did not follow.
  -- No count: the wait ends by its own time (review of v4.7.846).
  local seen, here = S._hitRun and S._hitRun.seen, ataxiaTemp.mnemRoomIds
  if type(seen) == "table" and type(here) == "table" and here.room == cur and type(here.ids) == "table" then
    for id in pairs(here.ids) do if not seen[id] then return end end
  end
  local key = (ataxiaBasher_mobKey and ataxiaBasher_mobKey(name)) or name:lower()
  D[key] = (D[key] or 0) + 1
  if S._funnelAllDead(true) then S._armFunnelTimer(0.3) end -- the list may still show the last one: look again when it does not
end

-- `listed`: do not ask the room list (the slain line can come before its Remove). Only with a hit and run cycle: its count is renewed on each
-- prompt in there. The snapshot of a pull is not, so a denizen that walked in after it would be left behind as "nobody".
function S._funnelAllDead(listed)
  local D, hr = ataxiaTemp and ataxiaTemp.mnemFunnelDead, S._hitRun
  if type(D) ~= "table" or next(D) == nil or S.state ~= "funnel" or type(hr) ~= "table" then return false end
  local kinds, n = hr.kinds, tonumber(hr.count)
  if type(kinds) ~= "table" or #kinds < 1 or not n or n > #kinds then return false end
  local need = {}
  for _, k in ipairs(kinds) do
    need[k] = (need[k] or 0) + 1
    if (D[k] or 0) < need[k] then return false end
  end
  return listed or not (M._roomHasDenizens and M._roomHasDenizens()) and true or false
end

-- The cycle is over: this tick goes on as an idle one, in the room next door. Its rules decide (S.onTick, "idle: assess the room"): unfit, we
-- heal here to returnAt and cured; fit, THE RETREAT COMES BACK, which a return of `false` alone did not do (review of v4.7.829: the sweep then met
-- the next crowd with the retreat of this step still spent, and called that crowd its followers).
function S._hitRunDone(why)
  S._decide("go on", "<green>the room is empty<reset> -- " .. (why or "our last hit killed the last one in there") .. ": on with the sweep (" .. hpp() .. "%).", "back in")
  -- Nobody is left in there: no "left alive" mark may close that door for the next escape (a cleave kills others than the marked one).
  local EB, left = ataxiaTemp.escapeBound, ataxiaTemp.mnemLeftRooms
  local rec = S.swarmRoom ~= nil and type(EB) == "table" and type(EB.rooms) == "table" and EB.rooms[S.swarmRoom]
  if rec then rec.leftId, rec.leftHp, rec.leftCount, rec.leftAt, rec.leftLanded = nil, nil, nil, nil, nil end
  if S.swarmRoom ~= nil and type(left) == "table" and left.rooms then left.rooms[S.swarmRoom] = nil end
  -- Idle first, as S._leaveRoomToSweep: S.reset's `cq all` would take a shield or a cure that waits, and nothing of ours is queued.
  S.state = "idle"
  S.reset("the hit and run's room is empty")
  return S.onTick()
end

-- ---------------------------------------------------------------------------
-- A NIGHTMARE FORMS, OR WALKS IN (2026-12-14, death 15:44:18, ripple 40, Dreambound)
-- ---------------------------------------------------------------------------
-- Trigger mnemosyne/143 (two lines, verbatim from <profile>/wades/deaths/2026-12-14_154419.txt and
-- 2026-12-03_103733.txt):
--   "A twisted nightmare forms in the wake of fresh death, nebulous dreamflames giving way to a haunting melody."
--   "Pale vapour spills across the ground as a manifested nightmare drifts silently into view."
-- THE FORM LINE COMES TO THE KILLER, WHEREVER HE STANDS. In the death of 15:44 our damage over time killed the
-- razer in 70035 after the hit and run had tumbled us out to 69942 (15:44:03.494): "Damage dealt: 558
-- (psychic)." and "You have slain a muscular angelic razer." at 04.464-04.470, the form line at 04.473, with no
-- denizen in 69942 (the look at 04.074) and no nightmare blow there for 7 s. At 15:44:11.291, back in 70035:
-- "The corpse of a muscular angelic razer is crumpled on the ground here ... A manifested nightmare drifts here";
-- the look there at 15:43:59.051 had none. So the nightmare is where the dead denizen was, not where we stand.
-- WHERE IT FORMED IS WHERE THE VICTIM WAS (S._spawnPlace; Opus review of the first version, 2026-12-14). The slain
-- line comes first (04.470, then the form line at 04.473), and S.onSlain(id) stamps the id, its time and where we
-- last saw it (ataxiaTemp.mnemLastSlain). A kill less than SPAWN_VICTIM_WINDOW s before the form line places the
-- spawn: in our room when the victim was in our room's list (at the kill, or our room's ids recorded on the last
-- prompt, ataxiaTemp.mnemRoomIds); in the hit and run's room when it was among the ids we saw there (hr.seen) or
-- was the cycle's hit target; in the swarm room when it was the target there at the last pull (S.entrySnap). Only
-- with no such kill the room is guessed: a nightmare in THIS room's list = here (gmcp comes before the text); else,
-- with the hit and run waiting next door and no denizen here, its room; else a swarm room we left while this room
-- is empty; else here when we fight here. The why says which rule placed it ("victim: ...", "guess: ...").
-- The walk-in line is always here ("appeared": it may also print when one forms in our room).
-- WHAT IT CHANGES (side effects on session state only; nothing is sent, so it starts no panic or escape: the
-- ladders decide on health as always):
--   * the room the hit and run prices (hr.room): one manifested nightmare more in hr.kinds and hr.count, so the
--     way back in (S._hitRunReady, S._tumbleInWhy) prices its blow. In that room itself the live list counts it.
--   * a room an escape left alive (S._leftAlive): the kill may have cleared its mark (S.onSlain); the nightmare
--     is a live denizen there, so the mark stands again.
--   * OUR WAITING ROOM (the funnel room, the hit and run's or a pull's wait, or a recovery): the room is no
--     longer quiet. The hit and run's one-heal way back ends (S._hitRun = nil), the funnel fights it (its
--     denizen list; the basher's spawn first, mnemosyne/017 M.spawnHere), and while the list has not shown it
--     yet the way back in holds for SPAWN_LIST_WAIT s (S._spawnHoldsReentry).
-- The stamp is session state: ataxiaTemp.mnemSpawnFormed = { at, room, cur, how, why, ripple }.
local SPAWN_NAME = "a manifested nightmare"
local SPAWN_LIST_WAIT = 3 -- s the way back in waits for the room list to show a nightmare that formed here

local SPAWN_VICTIM_WINDOW = 1 -- s from the slain line to the form line that ties the spawn to the victim

-- Is the denizen list this room's? The List stamps its room (update_stuff/003, ataxiaTemp.denizensRoom); no stamp
-- (an old client state) is taken as this room's. Side-effect-free (S._roomListFresh says and stamps).
local function listIsThisRoom()
  if ataxia_roomListClaim then pcall(ataxia_roomListClaim) end
  local stamp = ataxiaTemp and ataxiaTemp.denizensRoom
  local cur = gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num
  return stamp == nil or cur == nil or stamp == cur
end

-- UP IN THE AIR (Gemini review, 2026-12-14): while we hover the list is the sky's, and the ground below us is still
-- this room (cur). So the victim rule and the guess take cur as "here" while we are up.
local function upHere()
  return (S.flying or (S._gmcpFlying and S._gmcpFlying())) and true or false
end

local function nightmareListedHere()
  if not listIsThisRoom() then return false end
  for _, name in pairs((ataxia and ataxia.denizensHere) or {}) do
    if type(name) == "string" and name:lower():find("manifested nightmare", 1, true) then return true end
  end
  return false
end
S._nightmareListedHere = nightmareListedHere

-- Our room's denizen ids, recorded on every prompt while the list is this room's (S.onVitals): the victim of a
-- kill here may leave the list (Char.Items.Remove) before its slain line.
function S._noteRoomIds()
  local cur = M.map and M.map.current
  if cur == nil or not listIsThisRoom() or upHere() then return end -- the sky's list is not this room's
  ataxiaTemp = ataxiaTemp or {}
  local ids = S._idsHere()
  local old = type(ataxiaTemp.mnemRoomIds) == "table" and ataxiaTemp.mnemRoomIds or nil
  if old and old.room ~= cur then
    ataxiaTemp.mnemPrevRoomIds = old -- the room we were in before this one (S._heldBehind)
  elseif old and next(ids) == nil then
    old.empty = true
    return -- keep the last seen of this room
  end
  local names = {} -- their kinds, for the drag that follows a take-off (034 S._blameDrag)
  for id, name in pairs(S._namesHere()) do names[id] = (ataxiaBasher_mobKey and ataxiaBasher_mobKey(name)) or name:lower() end
  ataxiaTemp.mnemRoomIds = { room = cur, ids = ids, names = names, at = now() }
end

-- DOES THAT ROOM STILL HOLD A DENIZEN WE KNOW OF? (2026-12-21) Its ids as our last prompt there saw them, minus the ones slain
-- since and the ones that stand here now (they followed). Returns one id, or nil: also when we have no record of the room.
function S._heldBehind(room)
  if room == nil or not ataxiaTemp then return nil end
  local here = listIsThisRoom() and S._idsHere() or {}
  for _, rec in ipairs({ ataxiaTemp.mnemRoomIds or false, ataxiaTemp.mnemPrevRoomIds or false }) do
    if rec and rec.room == room then
      if rec.empty then return nil end
      for id in pairs(rec.ids or {}) do
        if not here[id] and not (rec.slain and rec.slain[id]) then return id end
      end
      return nil
    end
  end
  return nil
end

-- Where the slain id was, at the kill (S.onSlain): our room, or nil. Stamps ataxiaTemp.mnemLastSlain, with the
-- victim's kind (its mob key, from the slain line's name) for the count it leaves (S.onSpawnFormed).
-- `corpse`: the id is the corpse's own, so it died here. The lists cannot say so: the Remove took it out of the live one, and a prompt between
-- that Remove and the line (most kills) took it out of the saved one while others still stand here (review of the corpse id, 2026-12-24).
function S._noteSlain(id, name, away, corpse)
  local n = tonumber(id)
  if not n then return end
  ataxiaTemp = ataxiaTemp or {}
  local cur = M.map and M.map.current
  local dz = (ataxia and ataxia.denizensHere) or {}
  local rec = ataxiaTemp.mnemRoomIds
  for _, k in ipairs({ "mnemRoomIds", "mnemPrevRoomIds" }) do
    local r = ataxiaTemp[k]
    if type(r) == "table" and type(r.ids) == "table" and r.ids[n] then
      r.slain = r.slain or {}
      r.slain[n] = true -- S._heldBehind; `ids` keeps it for the victim rule below
    end
  end
  -- A kill in another room (trigger 144) never died here: the line itself says so (Opus review of b0594b4e).
  local inHere = cur ~= nil and not away and (corpse or (listIsThisRoom() and (dz[n] ~= nil or dz[tostring(n)] ~= nil))
    or (type(rec) == "table" and rec.room == cur and type(rec.ids) == "table" and rec.ids[n]))
  local key = type(name) == "string" and ataxiaBasher_mobKey and ataxiaBasher_mobKey(name) or nil
  ataxiaTemp.mnemLastSlain = { id = n, at = now(), here = inHere and cur or nil, cur = cur, key = key,
                              away = away and true or nil } -- killed in another room (trigger 144): S._spawnPlace
end

-- The victim rule: the room, and why; or nil.
local function victimPlace(cur)
  local ls = ataxiaTemp and ataxiaTemp.mnemLastSlain
  if type(ls) ~= "table" or ls.id == nil then return nil end
  local age = now() - (tonumber(ls.at) or -math.huge)
  if age < 0 or age > SPAWN_VICTIM_WINDOW then return nil end
  if ls.here ~= nil and ls.here == cur then
    return cur, "victim: " .. ls.id .. " was in our room's list"
  end
  local hr = S._hitRun
  if hr and hr.room ~= nil and hr.room ~= cur
     and ((type(hr.seen) == "table" and hr.seen[ls.id]) or tonumber(hr.hitTarget) == ls.id) then
    return hr.room, "victim: " .. ls.id .. " was in the room the hit and run left (the line comes to the killer)"
  end
  local snap = S.swarmRoom ~= nil and S.swarmRoom ~= cur and S.entrySnap and S.entrySnap[S.swarmRoom]
  if snap and tonumber(snap.id) == ls.id then
    return S.swarmRoom, "victim: " .. ls.id .. " was the target in the swarm room we left"
  end
  -- A denizen an escape left alive (S.onSlain names the room): after a panic tumble, a recovery, an idle state or
  -- the Magi kite there is no hit and run and no swarm room, and this is the one record of where it was.
  if ls.leftRoom ~= nil and ls.leftRoom ~= cur then
    return ls.leftRoom, "victim: " .. ls.id .. " was the denizen an escape left in room " .. tostring(ls.leftRoom)
  end
  -- Not an AWAY kill (register case A-009, 2026-12-14): the line said "another room", and S.onSlain has already kept
  -- the kills of this room's own denizens out of here (the ids saved before we flew).
  if upHere() and not ls.away then
    return cur, "victim: " .. ls.id .. " was in no room we left; we hover over this room"
  end
  return nil, nil, ls.away
end

-- Where the nightmare is: the room id, or nil; and why (which rule placed it).
function S._spawnPlace(how)
  local cur = M.map and M.map.current
  if how == "appeared" then return cur, "it appeared in our room" end
  local vroom, vwhy, awayKill = victimPlace(cur)
  if vroom ~= nil then return vroom, vwhy end
  if nightmareListedHere() then return cur, "guess: our room list shows a manifested nightmare" end
  if upHere() and not awayKill then return cur, "guess: we hover over this room" end
  local here = listIsThisRoom() and M._roomHasDenizens and M._roomHasDenizens()
  local hr = S._hitRun
  if hr and hr.room ~= nil and cur ~= hr.room and not here then
    return hr.room, "guess: no denizen here, so our kill was in the room the hit and run left (the line comes to the killer)"
  end
  if S.swarmRoom ~= nil and cur ~= S.swarmRoom and S.state ~= "idle" and not here then
    return S.swarmRoom, "guess: no denizen here, so our kill was in the swarm room we left"
  end
  if here then return cur, "guess: we fight here" end
  return nil, "no victim known, no denizen here and no room we left: where it formed is not known"
end

function S.onSpawnFormed(how)
  how = (how == "appeared") and how or "formed"
  ataxiaTemp = ataxiaTemp or {}
  local cur = M.map and M.map.current
  local place, why = S._spawnPlace(how)
  ataxiaTemp.mnemSpawnFormed = { at = now(), room = place, cur = cur, how = how, why = why,
                                 ripple = (M.run and tonumber(M.run.ripple)) or 0 }
  local where = place ~= nil and ((how == "appeared" and " appeared in room " or " formed in room ") .. tostring(place)) or (" " .. how)
  local head = "a manifested nightmare" .. where .. " (" .. why .. ")"
  if place == nil then
    S._why("note", head .. " -- nothing to count", "count the nightmare")
    return false, why
  end
  local did = {}
  -- Who was left in there (S._stayedIn) all counts from now on, whoever left the room (a pull, a hit and run). The nightmare itself has no id and is not
  -- counted: a room in which nobody else was left stays an open door, for one of them there is better than a crowd here.
  local L = ataxiaTemp.mnemLeftRooms
  local left = place ~= cur and type(L) == "table" and L.ripple == ataxiaTemp.mnemSpawnFormed.ripple and L.rooms[place]
  if left then left.spawned = true end
  local ls = ataxiaTemp.mnemLastSlain
  local byVictim = tostring(why):find("^victim:") ~= nil and type(ls) == "table"
  -- A room an escape left alive: its mark stands again (S.onSlain may have just cleared it). Only a mark whose escape
  -- landed (leftLanded, as S._leftAlive reads it); an unknown count stays unknown (nil); a known one gets the
  -- nightmare back (S.onSlain took the victim off it).
  local EB = ataxiaTemp.escapeBound
  local rec = place ~= cur and type(EB) == "table" and type(EB.rooms) == "table"
    and EB.ripple == ((M.run and tonumber(M.run.ripple)) or 0) and EB.rooms[place] or nil
  if rec and rec.armed == true and rec.leftLanded == true then
    if rec.leftId == nil then rec.leftId, rec.leftCount = "spawn", 1
    elseif tonumber(rec.leftCount) then rec.leftCount = tonumber(rec.leftCount) + 1 end
    did[#did + 1] = "the room stays a room we left alive"
  end
  -- The room the hit and run prices.
  local hr = S._hitRun
  if hr and place == hr.room then
    if not (cur == hr.room and S._hitRunNoteRoom() and nightmareListedHere()) then
      -- THE KILL TOOK ONE OUT (Gemini review, 2026-12-14): with the victim known it died in that room, so the
      -- nightmare takes its place (one of its kind, else the first that is no nightmare): the count stays. With no
      -- victim known, one more (the safe direction).
      local nmKey = (ataxiaBasher_mobKey and ataxiaBasher_mobKey(SPAWN_NAME)) or "manifested nightmare"
      local kinds = {}
      for _, k in ipairs(type(hr.kinds) == "table" and hr.kinds or {}) do kinds[#kinds + 1] = k end
      local out
      local counted = byVictim and hr.slain and hr.slain[ls.id] == true -- S._hitRunSlain took the victim out already: the nightmare is one more, the room's count as before
      if byVictim and not counted then
        for i, k in ipairs(kinds) do if ls.key ~= nil and k == ls.key then out = i; break end end
        if not out then for i, k in ipairs(kinds) do if k ~= nmKey then out = i; break end end end
      end
      if out then kinds[out] = nmKey else kinds[#kinds + 1] = nmKey end
      table.sort(kinds)
      hr.kinds = kinds
      hr.count = math.max(#kinds, (tonumber(hr.count) or 0) + (out and 0 or 1))
      -- ...and the room's count at the last pull (S.entrySnap): the ordinary way back prices a tumble in from it
      -- once the hit and run has ended (S._tumbleInPrice). It keeps no kinds. The same +0 or +1.
      local snap = S.entrySnap and S.entrySnap[place]
      if type(snap) == "table" and not out and not counted then snap.n = (tonumber(snap.n) or 0) + 1 end
    end
    did[#did + 1] = "the hit and run counts " .. tostring(hr.count) .. " there, the nightmare's blow in the way back in"
    S._decide("count", head .. " -- " .. table.concat(did, "; ") .. ".", "back in")
    return true, "counted"
  end
  -- Our waiting room: no longer quiet.
  local waiting = place == cur and cur ~= nil and cur ~= S.swarmRoom
    and (S.state == "funnel" or S.state == "recovering" or S.state == "reenter")
  if waiting then
    -- RECOVERING (Gemini review, 2026-12-14): the recovery's own company check fights what its list shows
    -- ("company arrived mid-recovery"); nothing changes here, so nothing claims a fight.
    if S.state == "recovering" then
      S._why("note", head .. " -- the recovery fights it when the room list shows it (company arrived)", "fight here")
      return false, "the recovery's company check owns it"
    end
    -- REENTER: the way back in is queued. A tumble under way cannot be called back; else the queued entry runs
    -- `stand` alone (its alias, ataxia/003; no queue clear: `cq all` would take queued shields and cures, as the
    -- refusal in S._tacticalGo), the move watch and the arm are dropped, and the funnel fights it here.
    if S.state == "reenter" then
      if S.moveLocked() or not (ataxia_setChainAlias and ataxia_setChainAlias("lvmove", { "stand" })) then
        S._why("note", head .. " -- the way back in is under way; it cannot be called back", "fight here")
        return false, "the way back in is under way"
      end
      if S._stopMoveWatch then S._stopMoveWatch("a nightmare " .. how .. " here") end
      if M._disarmMove then M._disarmMove() end
      ataxiaTemp.swarmTumbleSentAt = nil -- no tumble on its way any more (no false "the tumble goes on")
      S.escapeOff()
      S.state = "funnel"
    end
    if hr then S._hitRun = nil end
    S.funnelAt = now()
    S._armFunnelTimer(FOLLOW_WINDOW)
    S._decide("fight here", "<indian_red>a nightmare " .. how .. " here<reset>: the wait next door is over; fighting it here ("
      .. why .. ").", "back in")
    return true, "fight here"
  end
  if #did > 0 then
    S._decide("count", head .. " -- " .. table.concat(did, "; ") .. ".", "the room's count")
    return true, "marked"
  end
  S._why("note", head .. " -- the basher's spawn first takes it here", "count the nightmare")
  return false, "no wait or price to change"
end

-- The way back in holds while a nightmare that formed in this room is not yet in its list (bounded by
-- SPAWN_LIST_WAIT: a guarded start, a guarded stop). Returns why, or nil.
function S._spawnHoldsReentry()
  local sf = ataxiaTemp and ataxiaTemp.mnemSpawnFormed
  local cur = M.map and M.map.current
  if type(sf) ~= "table" or cur == nil or sf.room ~= cur then return nil end
  if sf.ripple ~= ((M.run and tonumber(M.run.ripple)) or 0) then return nil end -- another ripple's stamp
  local age = now() - (tonumber(sf.at) or 0)
  if age < 0 or age >= SPAWN_LIST_WAIT then return nil end
  if M._roomHasDenizens and M._roomHasDenizens() then return nil end -- the list has it: the funnel fights it
  return string.format("a nightmare %s here %.1f s ago and the room list does not show it yet", tostring(sf.how), age)
end

-- Why no cycle may start now, or nil. The second value is true when another path says it already
-- (the ladder, the running tactic, the lock retreat, the kite, the reflection stand): recorded only.
-- `outFirst`: this cycle leaves with no hit (no new icewall then, so Maklak's Promise sheds nobody).
function S._hitRunRefusal(hp, outFirst)
  local ladder = S._hitRunLadderWhy(hp)
  if ladder then return ladder, true end
  if S.state ~= "idle" then return "the swarm is " .. tostring(S.state), true end
  if S._landHolds() then return "we are still in the air: the landing waits for its balance", true end
  if M.roomLava and M.roomLava() then return "standing in lava: the lava escape owns the move" end
  local stage, label = S._lockStage()
  if stage >= 1 then return label .. ": the lock retreat decides", true end
  local K = M.magiKite
  if K and K.active and K.active() then return "the Magi kite owns the room", true end
  if ataxiaBasher_magiReflectActive and ataxiaBasher_magiReflectActive() then
    return "the Magi reflection stand holds the room", true
  end
  local stand = S._standOwnsMove()
  if stand then return stand end
  -- Only a live stand (the same reader as S._standOwnsMove): the field outlives a death.
  local standOn
  if ataxiaBasher_lastStandLive then
    standOn = ataxiaBasher_lastStandLive()
  else
    standOn = tonumber(ataxiaTemp and ataxiaTemp.lastStandAt)
  end
  if standOn then return "a last stand holds" end
  if S.moveLocked() or S._retreatInFlight() then return "a tumble or a retreat is already on its way", true end
  if S._bound() then return "bound: a step out is refused (the next free prompt decides)" end
  -- FOLLOWERS DO NOT END IT WITH A BOON THAT SHEDS OR BLOCKS THEM (user, 2026-12-01: "Denizens can
  -- follow us out, but if we have specific boons it will work out well. Roll Hide, Maklak's Promise,
  -- etc."). Without one, a swarm that followed a retreat follows this step out too (v4.7.370).
  -- A summoner is no follower: Maklak's wall does not stop a summon (2026-12-14 review). Roll Hide and Terror do (S._summonerHere).
  local summons, swhy = S._summonerHere()
  if summons then return swhy .. " -- fighting here" end
  if S._pursued() and not S._hitRunShedBy(outFirst) and not S._roomDeadly() then return "the swarm follows every retreat -- fighting here" end
  local lone = not S._hitRunShedBy(outFirst) and S._loneFollower() -- v4.7.833
  if lone then return lone .. " -- fighting here" end
  if S._preyTracks() and not S._hitRunShedBy(outFirst) then -- Maklak's wall holds them (v4.7.581)
    return "Prey -- every denizen tracks a step out, so we fight here"
  end
  local cur = M.map and M.map.current
  if cur and S.noTactics[cur] then
    return "no tactics in this room (no valid way back, or " .. MAX_PULLS .. " cycles made no progress)", true
  end
  return nil
end

-- START ONE CYCLE, if the rule applies. True when it started (a pull whose round carries the hit, or a
-- step out with no hit). Every refusal is said once per S.SAY_EVERY and recorded (`hold`, "hit and
-- run"); the context answers of S._hitRunApplies are not refusals and say nothing.
-- opts.alarm: the damage watchdog fires now (the caller's DYING FAST): out first, no hit.
function S._maybeHitRun(hp, opts)
  opts = opts or {}
  if M.explore and M.explore.moving then return false end -- a move of the sweep is landing
  -- The denizen list is still the room we left (Gemini review, 2026-12-14): the next prompt decides.
  if not S._roomListFresh() then return false end
  -- 2026-12-14: a crowded room (the count rule) that cannot be fought hit and run says why, once a room.
  local crowd, crowdWhy, crowdN = S._hitRunCountHard()
  if crowd then S._standShadow(crowdN, "the count rule") end -- 2026-12-21: a record only
  if not S._enabled() then
    if crowd then S._countTank(crowdN, S._enabledWhyNot() or "swarm tactics are not enabled") end
    return false
  end
  local nav = M._navRefusal and M._navRefusal()
  if nav then -- the boon screen: start nothing
    if crowd then S._countTank(crowdN, nav) end
    return false
  end
  local applies, why, big, bar = S._hitRunWhy(opts.alarm) -- 2026-12-04: the big hit, the room rate, or the player's press
  if not applies then
    if big == "stands" then
      ataxiaTemp = ataxiaTemp or {}
      local key = tostring(M.map and M.map.current) .. ":" .. tostring(M.run and M.run.ripple)
      if ataxiaTemp.mnemStoodSaid ~= key then -- one echo a room and ripple; the decision log gets each
        ataxiaTemp.mnemStoodSaid = key
        S._decide("stay and fight", "<green>STAY AND FIGHT<reset> -- " .. why .. ".", "hit and run")
      else
        S._why("stay and fight", why, "hit and run")
      end
    end
    return false
  end
  hp = tonumber(hp) or hpp()
  local head = "<indian_red>HIT AND RUN<reset> -- " .. why .. ", " .. hp .. "%"
  local function no(key, why)
    if crowd then return S._countTank(crowdN, why) and false end
    if opts.alarm and not S._rowDue("hitrun") then return false end -- the alarm asks on every prompt
    S._sayOnce("hitrun-" .. key, head .. " -- NOT stepping out: " .. why .. ".", "hold", "hit and run")
    return false
  end
  local lethal, lwhy = S._lethalHit()
  local dying = opts.alarm or S.dyingFastRecent()
  local outFirst = (lethal and ("LETHAL: " .. tostring(lwhy))) or (dying and "DYING FAST") or nil
  local cur = M.map and M.map.current
  local n = (M._denizenCount and M._denizenCount()) or 0
  -- THE WALL'S COST (2026-12-14, the death at the top of "ONE ROUND OF EVERY DENIZEN"): decided before the
  -- refusal, because with no new wall Maklak's Promise sheds no follower (S._hitRunShedBy).
  local icy = S._icyHere(cur)
  local walled = cur and S.wallRaised and S.wallRaised[cur]
  local wantWall = (not outFirst) and not walled and ((S._crowded(n) and S._indoors() and S._crowdWall()
    and not S._terrorSheds() and not icy) or S._maklakWallable())
  local wallCost = wantWall and S._wallCostWhy(n) or nil
  local noNewWall = outFirst ~= nil or wallCost ~= nil
  local block, quiet = S._hitRunRefusal(hp, noNewWall)
  if block then
    -- A quiet refusal is another path's to say (the ladder, the lock retreat, the kite, our own tactic
    -- running): recorded only, also in a crowded room (Gemini review, 2026-12-14).
    if quiet then
      S._why("hold", head .. " -- not now: " .. block, "hit and run")
      return false
    end
    return no("block", block)
  end
  local shortBack, longBack, shortFwd, behind = S._backDir()
  -- NOT OUT TO ONE THAT WE LEFT ALIVE (v4.7.846). OURS, 2026-12-23 17:35:30, 44% health: the way back was the room we had tumbled out of 15 s
  -- before, an agitated jaguar stood in it, and we landed beside it with 8.3 s of balance to wait. Another cleared room lay behind the
  -- other door. With no other door we still go when we are dying fast or the next blow kills; in health we fight here.
  local stayed = shortBack and S._stayedLately(S._exitDest(shortBack))
  local doorSaid -- said when the step goes: a refusal below comes on each prompt (review of v4.7.846)
  if stayed then
    local cd, cl, cdest = S._clearedDoor()
    if cd then
      local MAP = M.map
      local f = MAP.OPPOSITE and MAP.OPPOSITE[cl]
      doorSaid = { "<grey>stepping out " .. cd .. ", not " .. shortBack .. "<reset>: we left " .. stayed .. " alive there.", "step out " .. shortBack }
      shortBack, longBack, shortFwd, behind = cd, cl, f and MAP.shortDir(f) or nil, cdest
    elseif not outFirst then
      return no("stayed", "the way out goes to a room where we left " .. stayed .. " alive, and no other cleared room is next door")
    end
  end
  if not shortBack then return no("route", "no validated way back into the room we came from (never lava)" .. S._backWhyNot()) end
  local rank = S._exitRank(shortBack)
  if rank ~= 1 then return no("rank", "the way back leads to " .. tostring(S._exitRankLabel(shortBack)) .. ", not a room we cleared") end
  if S._isUTurn(shortBack) and not S._fitOrAsk("a retreat back into the room we fled") then
    return no("uturn", "the only way back is into the room we just fled")
  end
  -- THE ONE-RETREAT LATCH (v4.7.482): its own exemption, said (S._spendExemption). Not for a room whose
  -- only reason is the count (2026-12-14): a crowd alone keeps the one-retreat rule; each cycle's re-entry
  -- gives the retreat back, so it refuses only the first cycle after another retreat.
  if S._retreatSpent() and crowd and why == crowdWhy then
    return no("spent", "we already left one room -- what is in this one we kill")
  end
  if S._retreatSpent() then
    S._hitRunLeaving = { why = why }
    local okE, carried = pcall(S._spendExemption, shortBack)
    S._hitRunLeaving = nil
    if not (okE and carried) then return no("spent", "we already left one room -- what is in this one we kill") end
  end
  -- The step: the swarm's wall-and-leap for a crowd indoors (its own rule), a leap over a wall that
  -- already stands, else the plain step (S._escapeCmds: Roll Hide, ice and bad legs tumble). Never a
  -- new wall when we leave without a hit: the `point` costs a balance in this room.
  -- MAKLAK'S PROMISE (2026-12-01) walls the door at ANY count, indoors or out: with it the wall
  -- impedes non-boss denizens, so the step out sheds the followers (S._maklakWalls).
  -- NOR WHEN THE ROUNDS OF ITS SECONDS WOULD PUT US UNDER THE ESCAPE LINE (2026-12-14, S._wallCostWhy).
  local mode = (walled or (wantWall and not wallCost)) and "wall" or "pull"
  -- countOnly: the count rule is the only reason (S._funnelWindow keeps the pull's wall window then). A crowd that is known to be deadly counts
  -- as one too (review of v4.7.848): until then it was the pull's or the count's, it walked out and waited 8 s behind our wall.
  S._hitRun = { room = cur, big = big, bar = bar, why = why, at = now(), outFirst = outFirst,
                shedBy = S._hitRunShedBy(noNewWall), count = n, kinds = S._kindsHere(), seen = S._idsHere(), names = S._namesHere(),
                guestAt = ataxiaTemp and ataxiaTemp.giftGiver and now() or nil, -- S._hitRunHit; out first there is no other prompt in here
                countOnly = ((crowd and why == crowdWhy) or (big == "known" and (crowd or S._crowded(n)))) or nil }
  if big == "known" then S._hitRun.big = nil end
  S._pullProgress(cur, n, S._greaterCount()) -- after a plain way in (S._standsIn) no S._hitRunArrived gave the budget back
  if not S._beginPull(shortBack, longBack, shortFwd, n, mode, behind) then
    S._hitRun = nil
    return false
  end
  if doorSaid then S._decide("hold", doorSaid[1], doorSaid[2]) end
  if wallCost then S._decide("no wall", "<grey>" .. wallCost .. ".<reset>", "wall the door") end
  if outFirst then S._pullNoSwing(outFirst .. " -- out first, no hit", true) end
  -- A record only, and after the step is on its way: a fault in it must not stop the way out (hence the pcall).
  if (n == 1 or n == 2) and not (crowd and why == crowdWhy) and not S.hitRunForced() then
    pcall(S._standShadow, n, big == "known" and "the known blows" or big and "the big hit" or "the room rate", true, not big)
  end
  return true
end

-- A DYING-FAST ALARM IN A HIT-AND-RUN ROOM IS THE HIT AND RUN'S (2026-12-01). One attack of 4000 and
-- more trips the damage watchdog on its own at our pool: the rate divides by at least
-- ataxiaBasher_dmgMinSpan (3 s), so 4995 reads 1665 a second, and 9,400 health (OURS, the Tsol'dasi
-- death) lasts 5.6 s at that rate, under the 6 s ataxiaBasher.dangerTTL (basher/001). Left to the
-- ladder, every hard hit is a retreat to 85% and cured: the opposite of "time for one sip". Above the
-- escape line and the panic floor, the cycle takes the alarm: a cycle stepping out keeps stepping out
-- (a hit not yet sent is dropped: out first), and an idle room starts one with no hit. Called by the
-- basher's danger level (basher/001) and by S.onVitals before the ladder. True and why when it owns
-- the alarm; false when the ladder decides as before.
-- THE WALK OUT BECOMES THE TUMBLE (v4.7.846). S._outTumbles is asked once, when the step out is queued; the alarm came 1 s later. OURS,
-- 2026-12-23 17:11:49: a walk was queued at 91%, DYING FAST at 85% while we lay prone with the equilibrium down; the garrote and the walk went
-- at 53%, all three followed within 0.35 s, and the panic tumble went at 19%. So while the step still waits in the queue, and Roll Hide with
-- Acrobat (a tumble that leaves at once; without it 4 s in this room) makes it a way out that sheds them, the queue gets the tumble with no hit in front. Once a
-- cycle; not over a wall, in lava, nor through a door to a room where some were left alive. True, or false and why not.
function S._walkToTumble()
  local hr, w, cur = S._hitRun, S._moveWatch, M.map and M.map.current
  if not hr or hr.swapped then return false, "asked before" end
  if mnemRollHide ~= true or S._terrorSheds() or not S._acrobatHeld() then return false, "no tumble that leaves at once" end
  if not w or w.room ~= cur or w.lost or S.moveLocked() then return false, "no step of ours waits" end
  if w.ranAt and not w.held then return false, "the queue ran the step" end
  if w.verb == "tumble" or HAM_JUMP[w.verb] or S.mode == "wall" or S._wallOnDoor(S.backShort) then return false, "the step is no walk" end
  if S._moveAble() then return false, "we can move: the queue runs it now" end
  if M.roomLava and M.roomLava() then return false, "standing in lava" end
  if S._stayedLately(S._exitDest(S.backShort)) then return false, "some were left alive behind that door" end
  local tumbles, why = S._outTumbles()
  if not tumbles then return false, why end
  hr.swapped = true
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.mnemOutTumbles = S.swarmRoom -- a lost one is sent again as the same step (S.moveVerb)
  if M._tacticalArm then M._tacticalArm(S.backShort, tonumber(S.TUMBLE_ARM) or 8) end
  S.escapeOn()
  sendNoted("cq all", "the walk out becomes the tumble")
  S._queueMove({ "stand", "tumble " .. S.backShort })
  S._noteTumbleSent("tumble ")
  S._watchMove(S.backShort, function() return S._tacticalGo(S.backShort) end, "tumble")
  S._decide("tumble out", "<indian_red>" .. tostring(why) .. "<reset> before the walk went -- the tumble <cyan>" .. S.backShort .. "<reset> instead, it sheds them.", "walk out")
  return true
end

-- The third value: the cycle only HOLDS the alarm, nothing was sent for it (S.onVitals then starts no cooldown).
function S.hitRunOwnsAlarm(hp)
  if not S._enabled() then return false end
  hp = tonumber(hp) or hpp()
  if S._hitRunLadderWhy(hp) then return false end
  if S._skyLine and S._skyLine(0) then return false end -- 034: he comes along, and one heal next door is a heal beside him
  local cur = M.map and M.map.current
  if S._hitRun and S.state == "pulling" and cur ~= nil and cur == S.swarmRoom then
    if ataxiaTemp.swarmPullDir then
      S._pullNoSwing("<indian_red>DYING FAST<reset> before the hit went -- out first, no hit", true)
      return true, "dying fast before the hit went: out first"
    end
    if S._walkToTumble() then return true, "the walk out is a tumble now" end
    return true, "the hit and run is already stepping out", true
  end
  if S.state ~= "idle" then return false end
  if S._maybeHitRun(hp, { alarm = true }) then return true, "dying fast in a hit-and-run room: out first, one heal, back in" end
  return false
end

-- A TUMBLE IN COSTS ITS BALANCE IN ROUNDS (2026-12-14, death 15:44). Why the way back in may not be a tumble,
-- or nil. The way in from here (S.fwdShort) is a tumble (S.moveVerb: this room icy, or both legs out); the
-- room's round (S._roomRound: the kinds and count we know, each by its own blow or the biggest recent hit)
-- times ceil(S.tumbleBalance() / S.roundSec()), NOT capped at our maximum, against our health.
-- Read by S._hitRunReady (final) and the ordinary re-entry (S._beginReenter). Side-effect-free.
--
-- WHAT THE TUMBLE COSTS US NOW (v4.7.808): the game's own "Balance used" of our tumbles (trigger 825, right after "You begin to
-- tumble"), when Acrobat was held then as it is now. Without Acrobat the last one, 5.5 s before the first. With Acrobat the price moves from tumble to
-- tumble, and one cheap reading let us into a room for less than the next one cost: the dearest of the last 3, and 7.8 s counts until there are 2. OURS, 2026-12-21 09:48:50: 7.8 s was
-- charged for a tumble of 3.5 s, so a room of 3 was refused at 26,064 health when the price was 13,032 of our 20,494.
local function acrobatHeld()
  local held = M._heldBoons and M._heldBoons()
  return type(held) == "table" and held["Acrobat"] and true or false
end

S._acrobatHeld = acrobatHeld -- S._walkToTumble, above
function S.tumbleBalance()
  local acro, r = acrobatHeld(), ataxiaTemp and ataxiaTemp.tumbleBal
  local base = acro and (tonumber(S.HIT_RUN_TUMBLE_BAL) or 7.8) or (tonumber(S.HIT_RUN_TUMBLE_BAL_PLAIN) or 5.5)
  if type(r) ~= "table" or r.acro ~= acro or not tonumber(r.sec) then return base end
  if not acro then return r.sec end
  local last = type(r.last) == "table" and r.last or { r.sec }
  local most = #last < 2 and base or 0
  for _, sec in ipairs(last) do most = math.max(most, sec) end
  return most
end

-- "Balance used: 3.5s." The first one within 0.5 s of our tumble's start line is the tumble's.
function S.onBalanceUsed(sec)
  local at = ataxiaTemp and tonumber(ataxiaTemp.tumbleBeganAt)
  if ataxiaTemp then ataxiaTemp.balanceLineSeen = true end -- the game prints it: CONFIG SEEBALANCES is on, whoever sent it
  if not at then S._againArm(sec) return end -- a hit's: may one more follow it (v4.7.849)
  ataxiaTemp.tumbleBeganAt = nil
  sec = tonumber(sec)
  if not sec or sec <= 0 or now() - at > 0.5 then return end
  local acro, r = acrobatHeld(), ataxiaTemp.tumbleBal
  local last = type(r) == "table" and r.acro == acro and type(r.last) == "table" and r.last or {}
  last[#last + 1] = sec
  if #last > 3 then table.remove(last, 1) end
  ataxiaTemp.tumbleBal = { sec = sec, acro = acro, last = last }
end

function S._tumbleInWhy(kinds, count, verb)
  local inVerb = verb or (S.fwdShort and S.moveVerb and S.moveVerb(S.fwdShort))
  if inVerb ~= "tumble" then return nil end
  local round, rn = S._roomRound(type(kinds) == "table" and kinds or {}, count, true)
  if not round or rn < 1 then return nil end
  local bal = S.tumbleBalance()
  local rounds = math.ceil(bal / S.roundSec())
  local price = round * rounds
  local hp, max = hpAndMax()
  local head = string.format("the way in is a tumble (%.1f s of balance, %d rounds with no way out): %d rounds of the %d"
    .. " in there (~%d a round for all of them) is ~%d", bal, rounds, rounds, rn, round, price)
  -- Above our MAXIMUM no heal makes the entry safe (Gemini round 3): over, final. Above our health now, but
  -- not our maximum: heal first, to the share of our maximum the price needs (the third value).
  if max and max > 0 and price > max then return head .. ", more than our maximum " .. max, true end
  if hp and price > hp then
    return head .. ", more than our " .. hp .. " health now", false, (max and max > 0) and math.ceil(price * 100 / max) or nil
  end
  return nil
end

-- The price of a tumble into the swarm room, from what we know of it: the hit and run's kinds and count, else
-- the room's count at the pull (S.entrySnap). Returns as S._tumbleInWhy, for the verb given.
function S._tumbleInPrice(verb)
  local hr = S._hitRun
  local snap = S.entrySnap and S.swarmRoom ~= nil and S.entrySnap[S.swarmRoom]
  return S._tumbleInWhy(hr and hr.kinds, (hr and hr.count) or (snap and snap.n), verb)
end

-- THE VERB THE HIT AND RUN'S WAY IN SENDS (Gemini round 2, 2026-12-14): with a recorded hit the entry
-- (S._hitRunEntry, jump false) walks in, or leaps our wall on the swarm room; on ice or with both legs out
-- it is refused, and the way back in is the plain move (S._tacticalGo, S.moveVerb). Without a hit: S.moveVerb.
function S._hitRunInVerb()
  local hr = S._hitRun
  local cur = M.map and M.map.current
  local fwd = S.fwdShort
  if not fwd then return nil end
  local icyOrLegs = S._icyHere(cur) or S._legsOut()
  if S._hitRunHit() and (tonumber(hr.inHitLost) or 0) < 2 and not icyOrLegs then
    local sr = S.swarmRoom
    if sr and S.wallRaised and S.wallRaised[sr] then return "leap" end
    return "walk"
  end
  return S.moveVerb and S.moveVerb(fwd)
end

-- NEXT DOOR: may we go back in? True and the heal we waited for; or false, why, and whether it is
-- final (the ladder's health: the ordinary re-entry decides at once). Read by S._beginReenter.
function S._hitRunReady()
  local hr = S._hitRun
  if not hr then return false, "no hit and run", true end
  local bleedHold, bleed = false, 0
  if M._bleedHold then bleedHold, bleed = M._bleedHold(S._echo) end -- next door, a quiet room: going back in
  if bleedHold then return false, "clot the bleed first (bleeding " .. bleed .. ")", true end
  if M.priest and M.priest.waits then -- v4.7.849, 032; no reason to end the cycle: the mana comes with the next sip
    local waits, mana, bar = M.priest.waits()
    if waits then return false, "mana " .. mana .. "% of " .. bar .. "%: under half a corrupted priest in there kills at once" end
  end
  local t = now()
  local landed = tonumber(hr.landedAt) or tonumber(S.funnelAt) or t
  local ladder = S._hitRunLadderWhy(hpp())
  if ladder then return false, ladder, true end
  local sip = tonumber(ataxiaTemp and ataxiaTemp.healthSipAt)
  local spring = tonumber(ataxiaTemp and ataxiaTemp.hotSpringsHealAt)
  -- Under Famine our sip heals 20% less: the sip clock used when NO sip is seen is 1.25 x as long
  -- (misc_scripts/022). A sip that was seen still counts as one heal. Only this TIME wait
  -- stretches; the health gates read real health.
  local stretch = ataxia_famineHealStretch and ataxia_famineHealStretch() or 1
  local clockSec = (tonumber(S.HIT_RUN_SIP_CLOCK) or 4.4) * stretch
  local clockUp = (t - landed) >= clockSec
  local healed = (sip and sip >= landed and "one health sip")
    or (spring and spring >= landed and "one Hot Springs heal")
    or (clockUp and ("one sip clock (" .. clockSec .. " s) with no sip"))
    or S._hitRunNeedMet(hr) -- 2026-12-21: the heal would only buy what we already have
  if not healed then return false, "waiting for one heal" end
  -- Not the damage watchdog: next door it only remembers, for its 5 s window, the hit we left
  -- (ataxiaBasher_dmgWindowSec), and the lethal test below reads that same hit for what it means.
  local stage, label = S._lockStage()
  if stage >= 1 then return false, label .. " -- curing first" end
  local minds = M.gaze and M.gaze.waits and M.gaze.waits()
  if minds then return false, minds .. " afflictions of the mind, and the basilisk is in there -- curing first" end -- bounded by HIT_RUN_WAIT_MAX, as each wait here
  if ataxiaBasher_biggestHitHere then
    local big = tonumber((ataxiaBasher_biggestHitHere(tonumber(S.HIT_RUN_MEMORY) or 30, true)))
    local hp = (ataxiaBasher_safeHp and ataxiaBasher_safeHp()) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.hp)
    if big and hp and big >= hp then
      return false, "one attack in there took " .. big .. " and we have " .. hp .. " (one blow would kill)"
    end
  end
  -- ONE ROUND OF EVERY DENIZEN IN THERE (2026-12-14, "ONE ROUND OF EVERY DENIZEN" above): the room's last
  -- seen count and kinds, each by its own known blow, must leave us above the escape line. Capped at our
  -- maximum: at full health we go in. The health is the estimate while it is hidden (ataxiaBasher_safeHp),
  -- held to the same bar. NO BLOW KNOWN (Bravado prints no `Health lost:` line; the count rule's first
  -- round): the ordinary bar, our return line and cured (S._mayReturn), and the cycle goes on.
  -- One denizen: its round is the one blow above (the user's rule of 2026-12-01, "time for one sip").
  local round, rn, known, rwhy = S._roomRound(type(hr.kinds) == "table" and hr.kinds or {}, hr.count, true)
  -- A TUMBLE IN IS SEVERAL ROUNDS (2026-12-14, death 15:44). The way in from an icy room (or on both legs
  -- out) is a tumble, and it takes the balance for S.tumbleBalance() s: no way out until it is back. So
  -- the stay is priced as that many rounds (ceil(balance / S.roundSec())), not capped at our
  -- maximum: at 100% (12,769) we tumbled in on a price of one round, the balance went for 7.8 s, and the
  -- two in there took 19,911 in 7.5 s. More than our health: we do not go back in.
  -- FINAL (Opus review): a wait next door changes nothing in the price; the cycle ends at once, and the
  -- ordinary way back prices the tumble the same (S._beginReenter).
  local tumbleWhy, overMax = S._tumbleInWhy(hr.kinds, hr.count, S._hitRunInVerb())
  if tumbleWhy then return false, tumbleWhy, overMax and true or nil end -- final only above our maximum
  if rn < 2 then
    -- nothing more to ask
  elseif not round then
    if not S._mayReturn() then
      return false, "the blows in there are not known (" .. tostring(rwhy) .. "): the ordinary bar, "
        .. (tonumber(S._cfg().returnAt) or 85) .. "% and cured"
    end
  else
    local hp, max = hpAndMax()
    if hp and max and max > 0 then
      local line = S.escapeLine()
      local need = math.min(round + math.ceil(line * max / 100), max)
      -- Kept for the room (session state): when the 12 s wait ends, the ordinary way back holds to it too.
      ataxiaTemp = ataxiaTemp or {}
      ataxiaTemp.mnemRoundNeed = { room = hr.room, pct = math.ceil(need * 100 / max), ripple = (M.run and M.run.ripple) }
      if hp < need then
        return false, string.format("one round of the %d in there (~%d, %d known by their own blow) must leave"
          .. " us above the escape line %d%%: we need %d and have %d", rn, round, known, line, need, hp)
      end
    end
  end
  return true, healed
end

-- THE NEED IS ALREADY MET (2026-12-21). The heal next door is there to buy the health for one round of all in there
-- above the escape line (the gate at the end of S._hitRunReady). When we land with that health already, the heal buys
-- nothing and the wait for it is the sip clock, 4.4 s. Before the List fix of 2026-12-21 the count rule rarely
-- ran (its room's list was refused for 2 s); with it on, every cycle of a crowd of 3 or more would wait out the clock.
-- So the heal counts as done when: two or more were in there, the round of all of them is priced (S._roomRound: each
-- by its own blow or the biggest recent hit), the way in is no tumble that costs more than our health, and our health
-- (the estimate while it is hidden) is at or above that round plus the escape line. One denizen keeps the user's rule
-- of 2026-12-01 ("time for one sip") under HEAL_FULL %: at that health the sip buys next to nothing (v4.7.814). A round we
-- cannot price keeps the heal. Every later gate of S._hitRunReady still runs. Never while we are afflicted (S._afflicted): the heal's other half is the cure, and nothing else here checks it.
-- Returns the reason (a string), or nil. Side-effect-free.
local HEAL_FULL = 95
function S._hitRunNeedMet(hr)
  if type(hr) ~= "table" then return nil end
  if S._afflicted() then return nil end -- nothing else on this path checks the cure (review M2)
  local round, rn = S._roomRound(type(hr.kinds) == "table" and hr.kinds or {}, hr.count, true)
  if not round or (tonumber(rn) or 0) < 1 then return nil end
  if S._tumbleInWhy(hr.kinds, hr.count, S._hitRunInVerb()) then return nil end
  local hp, max = hpAndMax()
  if not (hp and max and max > 0) then return nil end
  local need = math.min(round + math.ceil(S.escapeLine() * max / 100), max)
  if hp < need or (rn < 2 and hp * 100 < HEAL_FULL * max) then return nil end
  return string.format("no heal needed: %d health, one round of the %d in there (~%d) leaves us above the escape line"
    .. " (need %d)", hp, rn, round, need)
end

-- ---------------------------------------------------------------------------
-- IN, HIT, OUT: THE WAY BACK IN CARRIES THE HIT AND THE STEP OUT (2026-12-01)
-- ---------------------------------------------------------------------------
-- User, 2026-12-01: "Our hit lands first if you queue it like this, go directional;hit;go back out.
-- However we have to monitor the go back out because we might get paralysed, entangled, etc. So we
-- may have to keep trying to go out."
--
-- THE ENTRY. One free-queue entry by the chain alias (v4.7.515, ataxia_setChainAlias, ataxia/003):
--   setalias lvmove stand/<in>/<hit...>/stand/<out...>      then      queue addclear free lvmove
-- Mudlet splits `;`, so a `;` chain would queue the first command and send the rest at once: the step
-- out would go before the step in (.claude/AGENTS.md, "A `;` chain is NOT one queue entry"). The game
-- runs an alias's pieces in order when the entry fires (balance, equilibrium, not bound): the step in,
-- then the hit on arrival -- before the denizen's first blow, the user's point. The hit takes the
-- balance, so the stand and the step out behind it are refused and HELD by the game until balance
-- returns (kb/mechanics/balance-and-queueing.md, "An off-balance spender inside an alias is refused
-- and then HELD"): hit, then out.
--   <in>   the plain step (the user's "go directional"); a leap (mountjump) over our own wall.
--          A tumble (ice, both legs out) is never followed in one entry: any move after it cancels it
--          (v4.7.243), so then the old way.
--   <hit>  the class's part of the round that carried the last cycle's hit (S.decorate keeps it), without what is on its cooldown (S._hitRunHit),
--          only while its target was here when we left and is still the basher's target.
--   <out>  S._escapeCmds(): the pull's own step out (a leap over our wall, Roll Hide's tumble...).
--   `activate bloodshield` NOT in the entry: sent alone just before it when the Blood Maiden cloak is
--          full and none is up (basher/001 ataxiaBasher_bloodshieldReady); it costs equilibrium, and the entry waits
--          for that (v4.7.550, S._hitRunSendInHit). It blocks the first blow inside.
-- If <in> fails, <out> goes from HERE: so the door it names from here must lead nowhere, or to a room
-- we cleared (never lava, never unexplored); otherwise the old way.
--
-- NOTHING MAY WIPE IT (.claude/AGENTS.md, "Anything queued that is NOT an attack must hold the
-- dispatcher"): the swarm hold from the send until we land next door (S._enterFunnel clears it),
-- re-armed on arrival, and escape mode in each room. A held command survives `queue addclear`, not
-- CLEARQUEUE ALL (the same kb section).
--
-- KEEP TRYING TO GET OUT: the pull's own machinery, armed on arrival (S._hitRunArrived). The move watch
-- (S._watchMove) re-sends the step out once we can move and it has not gone (MOVE_RESENDS), and says
-- what holds it while we cannot (paralysed, entangled, stunned); the entangle refusal parks it until we
-- are free (S.onMoveRefusedBound, BOUND_PENDING s); the explorer's timeout re-sends it PULL_RETRIES times
-- (S.onMoveFailed). Each re-send is the tactical step (S._tacticalGo: `cq all`, stand, a leap; a tumble
-- on a bad leg, v4.7.513). Then "pull move lost -- reassessing", and the room decides.
--
-- THE OLD WAY (step in alone; the assess inside starts the next cycle) when: no hit was recorded (the
-- last cycle left without one), its target is gone or changed, no attack of the bar in HIT_RUN_MEMORY,
-- the step in is a tumble, the door out from here is not safe, the entry cannot be one alias, or the
-- entry was lost twice. Each says why (decision `hold`, skip "in, hit, out").

-- The denizen ids in this room, as a set.
function S._idsHere()
  local out = {}
  for id in pairs((ataxia and ataxia.denizensHere) or {}) do
    local n = tonumber(id)
    if n then out[n] = true end
  end
  return out
end

-- PROGRESS SINCE THE LAST PULL OR CYCLE (the Putoran-wildcat doctrine, 2026-07-26): fewer denizens, a
-- greater gone, or the same target chipped lower refunds the room's pull budget. True when it did.
function S._pullProgress(cur, n, g)
  local snap = cur and S.entrySnap[cur]
  if not (snap and (S.pulls[cur] or 0) > 0) then return false end
  local id, hp = S._targetHp()
  if snap.id and snap.id ~= id then -- the hit went to another than the basher's target: his health as we last saw it
    local left = ataxiaTargetPrio and ataxiaTargetPrio.left and tonumber(ataxiaTargetPrio.left(snap.id))
    if left and left < 1 then id, hp = snap.id, math.floor(left * 100 + 0.5) end
  end
  local chipped = id and hp and snap.id == id and snap.hp and hp < snap.hp
  -- A greater that died or wandered off is progress too, even if a lesser took its place.
  local fewerGreaters = snap.g and g < snap.g
  -- So is the last target that is gone while another stands in its place (v4.7.849): under Deathmarked, Dreambound and the like a kill brings a new one.
  local gone = snap.id and n > 0 and S._roomListFresh() and not S._idsHere()[tonumber(snap.id) or 0]
  if n < snap.n or chipped or fewerGreaters or gone then
    S.pulls[cur], S._spentAgain[cur] = 0, nil
    S._escapeBoundProgress(cur, "the hit and run made progress") -- 2026-12-07 review (S2): its progress is ours
    S._decide("hit-and-run continues", "progress since last pull ("
      .. (n < snap.n and (snap.n .. "->" .. n .. " denizens")
        or (fewerGreaters and (snap.g .. "->" .. g .. " greaters"))
        or chipped and ("target " .. snap.hp .. "%->" .. hp .. "%")
        or "the last target is gone")
      .. ") -- <green>hit-and-run continues<reset>.")
    return true
  end
  return false
end

-- MAX_PULLS CYCLES WITHOUT PROGRESS ARE NO REASON TO STAND WHERE WE CANNOT STAND (v4.7.849). OURS, the death of 2026-12-24 14:58:43 (ripple 55): three
-- cycles against an elite Quisalis assassin of about 131,000 health took 1%, 2% and 2% off him; "3 hit-and-run cycles made no progress -- back in to fight that
-- room in place", one round of the three there was 20,000 of our 30,765 health. The next 8 ways in were 8 panics, and the last one the death.
-- So the budget asks what S._standsIn asks: do STAND_IN rounds (one more for each further denizen, SLOW_OUT more when the way out is a slow tumble) leave us above
-- the escape line, by the blows we know of them? When they do, or a blow is not known, the room is fought in place as before. When they do not, the cycles go
-- on; after SPENT_AGAIN budgets more the sweep takes every other door first (S._leaveRoomToSweep), and the room gets new budgets when it is the last one.
-- Never "in place" there: the first version did that after the fourth budget, the same death a minute later (its review).
-- And a room that we fought in place and had to flee is no room to stand in: S._noteEscape gives it its cycles back.
local SPENT_AGAIN = 3
S._spentAgain = S._spentAgain or {} -- [room] = budgets given again this ripple; a session's
function S._budgetSpent(room, kinds, count, nextDoor)
  local n, what = math.max(#(kinds or {}), tonumber(count) or 0), nil
  local again = tonumber(S._spentAgain[room]) or 0
  if n > 0 and S._cannotStand then
    local ok, no, why = pcall(S._cannotStand, kinds or {}, n, nextDoor)
    if ok and no then what = why end
  end
  if not what then
    S.noTactics[room] = true
    return true
  end
  if again >= SPENT_AGAIN then
    if nextDoor then
      S._spentAgain[room], S.pulls[room] = nil, 0
      return true, MAX_PULLS * (SPENT_AGAIN + 1) .. " cycles made no progress, and we cannot stand in there (" .. what .. ")"
    end
    again = SPENT_AGAIN -- in the room itself: this step takes us out, and next door leaves the room to the sweep (S._spentLeave)
  end
  S._spentAgain[room], S.pulls[room] = again + 1, 1
  S._decide("hit-and-run continues", MAX_PULLS .. " cycles made no progress, but we cannot stand in there (" .. what .. ") -- <green>hit-and-run continues<reset> ("
    .. (again < SPENT_AGAIN and (again + 1) .. "/" .. SPENT_AGAIN or "out once more, then another room first") .. ").", "fight in place")
  return false
end

-- Next door, on the ORDINARY way back in (no hit and run, or one that hands over): an ordinary pull starts in the room, so it never asked S._budgetSpent
-- from here, and its budgets had no end (the second review of v4.7.849: 40 of 40 pulls went in). True when the sweep has the room now.
function S._spentLeave()
  local room = S.swarmRoom
  if not room or (tonumber(S._spentAgain[room]) or 0) <= SPENT_AGAIN or room == (M.map and M.map.current) then return false end
  S._spentAgain[room], S.pulls[room] = nil, 0
  S._leaveRoomToSweep(MAX_PULLS * (SPENT_AGAIN + 1) .. " cycles made no progress, and we cannot stand in there")
  return true
end

local function armSwarmHold()
  ataxiaTemp.swarmHold = true
  if S._holdT then pcall(killTimer, S._holdT) end
  S._holdT = tempTimer(HOLD_TIMEOUT, function()
    S._holdT = nil
    ataxiaTemp.swarmHold = nil -- self-clear: a cq all (death/attacked) can destroy the chain
  end)
end

-- The hit that goes in NOW (v4.7.847): the kept one without what is on its cooldown (basher/001 ataxiaBasher_refreshHit). hr.hit stays as it was,
-- so the blade is in it again when it is ready. The second value: what was left out, or why there is no hit.
-- WHOM IT GOES TO (v4.7.849): S._hitRunAim. The fourth value is that denizen's id, then the text before anything was left out, and when it was made.
-- IRONBEARD AS A GUEST IN THERE (2026-12-24): the next room's list takes our flag for him down, so the trip keeps when it saw him (hr.guestAt). He goes 20 s
-- after he came (OURS, both visits, 19.98 and 20.03 s). His flag here counts too: when the step in fails, the hit runs in this room.
S.GUEST_STAYS = 21 -- s
function S._hitRunHit()
  local hr = S._hitRun
  local id, text, at, swing = S._hitRunAim()
  if not id then return nil, text end
  if not ataxiaBasher_refreshHit then return text, nil, nil, id, text, at, swing end
  local guest = ataxiaTemp and ataxiaTemp.giftGiver ~= nil or tonumber(hr.guestAt) ~= nil and now() - hr.guestAt < S.GUEST_STAYS
  local hit, left, stamps = ataxiaBasher_refreshHit(text, at, id, guest)
  if hit and id ~= tonumber(hr.hitTarget) then left = "at " .. tostring((type(hr.names) == "table" and hr.names[id]) or id) .. " now" .. (left and ", " .. left or "") end
  return hit, left, stamps, id, text, at, swing
end

-- THE KEPT HIT AT ANOTHER DENIZEN (v4.7.849). The way in carried the last cycle's hit only at the last cycle's target. When that one was dead, or the basher had
-- turned to another, we went in with nothing queued and the assess in there planned the next hit. OURS, decision logs 2026-12-21 to 24: 253 of 760 ways in, 176 of
-- them for this reason. In 60 such visits we stood 5 to 6 s in the room (median) and lost 13 to 24% of our health at the lowest point, 63% at the worst; in 122
-- with the hit in the entry 1.7 s and 6 to 8%. So the hit goes to one we saw in there (hr.seen, renewed on each prompt in the room): the basher's own target;
-- else the last one; else the choice of basher/023, a spawn before the others (genrunning/002). With no hit of this cycle, the last swing of LAST_HIT s serves.
-- NOT AT ANOTHER ONE: what is for this one only. A killing blow (its health), a shield strip (its shield: hr.hitStrip, the round was built against one), a
-- text that names a third denizen (a number of a weapon or an amount is none). Then the last ordinary swing goes, and with none the way in is the old one:
-- never the battlerage or the pet order of such a round alone.
-- A ROUND WITH NO BLOW IS NO HIT (hr.hitBlank, v4.7.859; basher/001 ataxiaBasher_noBlow has the list): a Bard's dance, WEAVE SECONDSKIN, a Dragon's
-- TAILSWEEP. Kept, it went in on each of up to 12 ways and nothing hit. The last swing goes in its place; with no last
-- swing the round itself, as before.
-- THE LAST SWING (ataxiaTemp.mnemLastHit, basher/001 ataxiaBasher_swingOf): the bare swing of the last round that had one. A round of a plain fight
-- carries riders (a lightwall, a rune) whose cost would hold the hit and the step out in there. The same swing goes in when the kept hit was a strip and no
-- shield is up any more.
-- A MAGI'S ROOM CASTS ARE COUNTED AGAIN (v4.7.860, basher/002 ataxiaBasher_magiKeptCast): a stormhammer names three denizens and a surge wants two. With the
-- first of the three dead we went in with no hit, with the others dead it went at one denizen: 4.69 s (OURS) against the staffcast's 1.56 s.
local LAST_HIT = 120
local function livingThere(hr, first)
  local ids, seen, gone = {}, type(hr.seen) == "table" and hr.seen or {}, hr.gone or {}
  for id in pairs(type(hr.names) == "table" and hr.names or {}) do -- names, not seen: S._namesHere leaves our pets and mounts out, seen has them all
    if id ~= first and seen[id] and not gone[id] then ids[#ids + 1] = id end
  end
  table.sort(ids)
  table.insert(ids, 1, first)
  return ids
end
local function reaim(hit, from, to, hr)
  local sep = (ataxia.settings and ataxia.settings.separator) or ";"
  local out, hits, at, same, counted = {}, false, 1, from == to, false
  while at <= #hit do
    local a, b = hit:find(sep, at, true)
    local piece = hit:sub(at, (a or #hit + 1) - 1):match("^%s*(.-)%s*$")
    at = (b or #hit) + 1
    local cast = piece ~= "" and ataxiaBasher_magiKeptCast and ataxiaBasher_magiKeptCast(piece, livingThere(hr, to)) or nil
    if cast then
      out[#out + 1], hits, counted = cast, true, true
    elseif piece ~= "" and same then
      out[#out + 1] = piece
    elseif piece ~= "" then
      if ataxiaBasher_forOneDenizen and ataxiaBasher_forOneDenizen(piece:match("^%a+")) then return nil end
      local other = false
      piece = piece:gsub("%f[%w]%d+%f[%W]", function(d)
        local n = tonumber(d)
        if n == from then hits = true return tostring(to) end
        if (type(hr.seen) == "table" and hr.seen[n]) or (type(hr.names) == "table" and hr.names[n]) then other = true end
      end)
      if other then return nil end
      hits = hits or (ataxiaBasher_roomWide and ataxiaBasher_roomWide(piece)) or false
      out[#out + 1] = piece
    end
  end
  if same and not counted then return hit end
  return hits and table.concat(out, sep) or nil
end
local function classNow() return gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class end
local function lastSwing()
  local last = ataxiaTemp and ataxiaTemp.mnemLastHit
  if type(last) ~= "table" or not tonumber(last.target) or last.class ~= classNow() then return nil end
  return now() - (tonumber(last.at) or -math.huge) <= LAST_HIT and last or nil
end
-- Would the basher attack this one? The area's own list, as genrunning/002 listedHere; a spawn always. Without a list: yes.
local function onTheList(name)
  if M.spawnAffixOf and M.spawnAffixOf(name) then return true end
  local low = tostring(name):lower()
  for _, no in pairs(type(ataxiaBasher.mobIgnore) == "table" and ataxiaBasher.mobIgnore or {}) do
    if type(no) == "string" and no:lower() == low then return false end
  end
  local list = type(ataxiaBasher.targetList) == "table" and ataxiaBasher_areaKey and ataxiaBasher.targetList[ataxiaBasher_areaKey()]
  if type(list) ~= "table" or next(list) == nil then return true end
  for k, npc in pairs(list) do if k ~= "keyword" and type(npc) == "string" and npc:lower() == low then return true end end
  return false
end

-- The id, the hit's text, when it was made, and true when it is the last swing; or nil and why not. Side-effect-free.
function S._hitRunAim()
  local hr = S._hitRun
  if type(hr) ~= "table" then return nil, "no hit was recorded" end
  local last = lastSwing()
  local own = hr.hit ~= nil and tonumber(hr.hitTarget) ~= nil
  local kept = own and tonumber(hr.hitTarget) or not own and last and tonumber(last.target) or nil
  if not kept then return nil, "no hit was recorded (the last cycle left without one)" end
  local seen, gone, names = type(hr.seen) == "table" and hr.seen or {}, hr.gone or {}, type(hr.names) == "table" and hr.names or {}
  local mine = tonumber(target)
  local function there(id) return id and seen[id] and not gone[id] end
  local id = there(mine) and mine or there(kept) and kept or nil
  if not id then
    local all, spawns = {}, {}
    for i, name in pairs(names) do
      if there(i) and onTheList(name) then
        local c = { id = i, name = name, rank = 1 }
        all[#all + 1] = c
        if M.spawnAffixOf and M.spawnAffixOf(name) then spawns[#spawns + 1] = c end
      end
    end
    if #spawns > 0 then all = spawns end
    table.sort(all, function(a, b) return a.id < b.id end)
    local best = all[1]
    if ataxiaTargetPrio and ataxiaTargetPrio.pick then
      local ok, pick = pcall(ataxiaTargetPrio.pick, all)
      if ok and pick then best = pick end
    end
    id = best and best.id
  end
  if not id then return nil, "the last hit's target (" .. tostring(kept) .. ") was not in the room when we left, and we saw no other" end
  local strips = hr.hitStrip and not (id == kept and ataxiaBasher.shielded) -- the shield that it was for is not there
  local mine = own and not strips and reaim(hr.hit, kept, id, hr) or nil
  if mine and not hr.hitBlank then return id, mine, hr.hitAt end
  if last then
    local text = reaim(last.hit, tonumber(last.target), id, hr)
    if text then return id, text, last.at, true end
  end
  if mine then return id, mine, hr.hitAt end
  if own and id == kept then return id, hr.hit, hr.hitAt end
  return nil, "the kept hit is for " .. tostring(kept) .. " only, and the target is " .. tostring(id) .. " now"
end

-- The entry's text, or nil and why not. `jump`: a re-send, which leaps in (a jump clears any wall).
function S._hitRunEntry(jump)
  local hr = S._hitRun
  local MAP = M.map
  local cur = MAP and MAP.current
  local sr = S.swarmRoom
  local hit, hitWhy, stamps, aim, kept, keptAt, swing = S._hitRunHit()
  if not hit then return nil, hitWhy end
  hr.leftOut, hr.stamps, hr.aim = hitWhy, stamps, aim
  if swing then hr.hit, hr.hitTarget, hr.hitAt, hr.hitStrip, hr.hitBlank = kept, aim, keptAt, nil, nil end -- the last swing is this cycle's hit now
  local listed, noDoor = S._doorListed(S.fwdShort) -- 2026-12-14: never an entry through a door this room does not have
  if not listed then return nil, noDoor end
  local walledIn = (sr and S.wallRaised and S.wallRaised[sr]) or S._wallOnDoor(S.fwdShort) -- on either side of the door
  local inCmd
  if S._icyHere(cur) or S._legsOut() then
    return nil, "the way in is a tumble (ice or both legs out), and nothing may follow a tumble in one entry"
  elseif walledIn then
    inCmd = ((ataxiaBasher_mountVerb and ataxiaBasher_mountVerb("leap")) or "leap") .. " " .. S.fwdShort
  elseif jump then
    local verb = S.moveVerb(S.fwdShort)
    if verb == "tumble" then return nil, "the way in is a tumble" end
    inCmd = verb .. " " .. S.fwdShort
  else
    inCmd = S.fwdShort
  end
  -- The step out runs from HERE if the step in fails: that door must lead nowhere or somewhere safe.
  local long = MAP and MAP.normDir and MAP.normDir(S.backShort)
  local room = cur and MAP.rooms and MAP.rooms[cur]
  local dest = long and room and ((room.edges and room.edges[long]) or (room.exits and room.exits[long]))
  if dest ~= nil and dest ~= 0 and dest ~= true then
    if (M.edgeIsLava and M.edgeIsLava(cur, S.backShort)) or (M.roomIsLava and M.roomIsLava(dest)) then
      return nil, "if the step in failed, the step out (" .. S.backShort .. ") from here would go into lava"
    end
    if S._exitRank(S.backShort) ~= 1 then
      return nil, "if the step in failed, the step out (" .. S.backShort .. ") from here would go into "
        .. tostring(S._exitRankLabel(S.backShort))
    end
  end
  -- The bloodshield is NOT a piece of the entry (v4.7.550): it costs equilibrium (0.78 s OURS,
  -- kb/raw/live/bloodshield_eq_2026-12-01.txt), so in the alias it held the step in, the hit and the
  -- step out behind it, each refused and re-held. S._hitRunSendInHit sends it alone, next door, just
  -- before the entry; the `free` entry waits for the equilibrium it took.
  local shield = ataxiaBasher_bloodshieldReady and ataxiaBasher_bloodshieldReady() or false
  -- A LATER TRIP RAISES NO NEW WALL (2026-12-24, the review of T123). The cycle's first step out asked what a wall costs (S._wallCostWhy); a trip's own
  -- price (S._hitRunReady) is one round. The wall is not there any more (the room's list, S._wallNoteCheck), so the step out is plain, as is the step
  -- in, also with two greaters in there. Only with Maklak's Promise is a new wall worth its 2.97 s, for it holds the followers: priced for the denizens
  -- that we saw in there, on EACH trip. One trip that was too dear set the mode to "pull" for good, and S._hitRunGoIn still counted on the wall.
  if not walledIn then
    S.newWall = S._maklakWallable(hr.kinds or {}) and S._wallCostWhy(hr.count, hr.kinds or {}) == nil
    if S.newWall then S.mode = "wall" end
  end
  local outs = S._escapeCmds()
  -- The wall is noted on our side of the door only, and S._escapeCmds reads the note of the room in there: a plain step out would walk into it.
  if #outs == 1 and outs[1] == S.backShort and S._wallOnDoor(S.fwdShort) then
    local verb = (ataxiaBasher_mountVerb and ataxiaBasher_mountVerb("leap")) or "leap"
    if ataxiaBasher_jumpSent then ataxiaBasher_jumpSent(S.backShort, verb) end
    outs = { verb .. " " .. S.backShort }
  end
  return "stand;" .. inCmd .. ";" .. hit .. ";stand;" .. table.concat(outs, ";"), shield, inCmd, outs
end

-- Send the entry from next door. True, or false and why not (nothing sent then).
-- THE BLOODSHIELD GOES FIRST, ALONE (v4.7.550): `cq all`, the alias, `activate bloodshield`, then the
-- queue line. The shield runs at once; the `free` entry then waits the 0.71 s for the equilibrium, so the step in, the hit and
-- the step out run as one piece, with the shield already up. ONLY WITH BALANCE AND EQUILIBRIUM UP (v4.7.815): off balance the game holds
-- the shield, and at the balance it runs the shield AND the entry in one tick, so each piece of the entry was refused and held one by one
-- (OURS, twice on 2026-12-22, 09:50:37 and 10:07:39: 0.8 s lost, and the entry was no longer one piece). It survives the steps: up for 69 s through five rooms (OURS, 2026-12-22,
-- kb/raw/live/2026-12-22_bloodshield_reusable.txt).
function S._hitRunSendInHit(jump)
  if not ataxia_setChainAlias then return false, "no chain alias helper loaded (ataxia/003)" end
  local mode, order = S.mode, S.wallOrder
  local text, a, inCmd, outs = S._hitRunEntry(jump)
  if not text then return false, a end
  if not (M.roomLava and M.roomLava()) then sendNoted("cq all", "the hit and run's way in") end
  local set, why = ataxia_setChainAlias("lvmove", text)
  if not set then
    if S.wallOrder ~= order then S._unorderWall() end -- nothing was sent: this entry ordered no wall
    S.mode = mode
    return false, "the entry cannot be one alias (" .. tostring(why) .. ")"
  end
  a = a and (not M._balEqUp or M._balEqUp()) and true or false
  if a then
    send("activate bloodshield")
    if ataxiaBasher_bloodshieldSent then ataxiaBasher_bloodshieldSent() end
  end
  sendNoted("queue addclear free lvmove", "the hit and run's way in")
  local hr = S._hitRun
  hr.entry = set
  hr.outVerb = legMoveVerb(outs, S.backShort)
  S.escapeOn("hit and run: in, hit, out")
  armSwarmHold()
  if M._tacticalArm then M._tacticalArm(S.fwdShort, HOLD_TIMEOUT) end
  S._watchMove(S.fwdShort, function() return S._hitRunResend() end, legMoveVerb({ inCmd }, S.fwdShort), false)
  return true, set, a, inCmd, outs
end

-- The move watch's re-send of a lost entry: a leap in this time; failing that, the old way in.
function S._hitRunResend()
  local hr = S._hitRun
  if not (hr and hr.inHit and not hr.arrivedIn and S.state == "pulling") then return end
  S._forgetUnraised()
  local ok, why = S._hitRunSendInHit(true)
  if ok then return end
  hr.inHit = nil
  S._clearHold() -- the entry's own hold: this step carries no hit, so the round in there must go (2026-12-21 11:51:48, OURS: 58 rounds held)
  S.state = "reenter"
  return S._tacticalGo(S.fwdShort, "<grey>in, hit, out could not be re-sent<reset> (" .. tostring(why) .. ") -- going back in")
end

-- NEXT DOOR, READY: go back in with the hit and the step out queued. True when the entry went; false
-- (and why, recorded) for the old way in; false and "left" when the sweep takes another room first.
function S._hitRunGoIn()
  local hr = S._hitRun
  if not hr then return false end
  local cur = M.map and M.map.current
  local sr = S.swarmRoom
  local function old(why)
    S._why("hold", "<grey>hit and run: back in without the queued hit<reset> -- " .. why
      .. "; the assess inside decides the next cycle.", "in, hit, out")
    return false
  end
  if not (sr and S.fwdShort and S.backShort and cur ~= nil and cur == S.funnelRoom) then
    return old("no route recorded")
  end
  if (tonumber(hr.inHitLost) or 0) >= 2 then return old("the queued entry was lost twice") end
  local hit, hitWhy = S._hitRunHit() -- v4.7.849: at another one when the last target is gone or the basher's changed
  if not hit then return old(hitWhy) end
  local still, swhy = S._hitRunStill(sr) -- 2026-12-04: the press and the room rate keep it too
  if not still then return old(swhy) end
  local summons, sumWhy = S._summonerHere(hr.kinds) -- 2026-12-14: the summoner waits in the room we go into
  if summons then return old(sumWhy) end
  if S._pursued() and not S._hitRunShedBy(false, hr.kinds) then return old("the swarm follows every retreat") end
  -- The budget is the pull's: MAX_PULLS cycles with no progress (S._hitRunArrived refunds on progress).
  S.pulls[sr] = (S.pulls[sr] or 0) + 1
  local spent, leave
  if S.pulls[sr] > MAX_PULLS then spent, leave = S._budgetSpent(sr, hr.kinds, hr.count, true) end
  if leave then S._leaveRoomToSweep(leave) return false, "left" end
  if spent then
    S._hitRun = nil
    S._decide("hold", "<indian_red>" .. MAX_PULLS .. " hit-and-run cycles made no progress<reset> -- back in to fight that room in place.",
      "in, hit, out")
    return false
  end
  S._restoreRetreat() -- going back in is a new engagement with its own retreat (as _beginReenter)
  S.state = "pulling"
  S._escaping = nil
  S.peakFollowers, S.announcedFollow = 0, false -- the next landing counts its own followers (S._shedHere)
  local outFirst = hr.outFirst
  hr.inHit, hr.inHitAt, hr.arrivedIn, hr.swapped, hr.outFirst = true, now(), nil, nil, nil -- "we leave with no hit" was the last trip's
  local ok, set, shield, inCmd, outs = S._hitRunSendInHit(false)
  if not ok then
    S.pulls[sr] = S.pulls[sr] - 1
    S.state = "funnel"
    hr.inHit, hr.outFirst = nil, outFirst
    return old(set)
  end
  S._decide("in, hit, out", "<indian_red>HIT AND RUN<reset> -- in, hit, out as one queue entry: <cyan>" .. tostring(inCmd)
    .. "<reset>, the hit, then <cyan>" .. table.concat(outs or {}, ", ") .. "<reset> when balance returns"
    .. (shield and " (a bloodshield first)" or "") .. (hr.leftOut and ("; left out: " .. hr.leftOut) or "") .. " (" .. S.pulls[sr] .. "/" .. MAX_PULLS .. ").")
  return true
end

-- IN THE ROOM: the hit is going, the step out waits for balance (held by the game). Arm the pull's
-- watch and holds for the step out, count the cycle's progress. Called on the room change (the gmcp
-- handler), every prompt (S.onVitals) and every tick: whichever sees it first. True when it was ours.
function S._hitRunArrived()
  local hr = S._hitRun
  if not (hr and hr.inHit and not hr.arrivedIn and S.state == "pulling") then return false end
  local cur = M.map and M.map.current
  if cur == nil or cur ~= S.swarmRoom then return false end
  hr.arrivedIn = now()
  if hr.stamps and ataxiaBasher_hitRan then ataxiaBasher_hitRan(hr.stamps) end -- the hit runs now: its cooldowns count from here
  hr.stamps = nil
  S._noteRetreat(cur) -- the step out is this room's retreat (v4.7.370 pursuit check, v4.7.482 latch)
  local n = (M._denizenCount and M._denizenCount()) or 0
  local g = S._greaterCount()
  S._pullProgress(cur, n, g)
  do
    local id, thp = S._targetHp()
    if hr.aim and hr.aim ~= id then -- the queued hit goes to another one: his health as we last saw it (basher/023), 100% when we never did
      id, thp = hr.aim, math.floor(((ataxiaTargetPrio and ataxiaTargetPrio.left and ataxiaTargetPrio.left(hr.aim)) or 1) * 100 + 0.5)
    end
    S.entrySnap[cur] = { n = n, id = id, hp = thp, g = g }
  end
  hr.seen, hr.names = S._idsHere(), S._namesHere()
  local early = hr.usedEarly -- the hit's balance line came before the room's message
  hr.usedEarly = nil
  if type(early) == "table" and now() - early.at < 0.5 then S._againArm(early.sec, now() - early.at) end
  S.escapeOn() -- this room's escape mode: attacks held until the step out lands
  armSwarmHold()
  if M._tacticalArm then M._tacticalArm(S.backShort, HOLD_TIMEOUT) end
  S._watchMove(S.backShort, function() return S._tacticalGo(S.backShort) end, hr.outVerb)
  S._why("hit and run", "in: the queued hit, then the step out " .. tostring(S.backShort)
    .. " (held by the game until balance; watched and re-sent if it does not go)", "in, hit, out")
  S._blockedOnArrival()
  return true
end

-- THE HIT'S TARGET IS GONE (v4.7.846). It died in there while we healed next door, so the entry's hit takes no balance and the step out goes in the
-- same tick: the map never saw us in. OURS, wade 2026-12-23, 9 times: 1.1 to 1.9 s later the entry was called lost, and a leap went in to bite the
-- same missing target. The game's line (trigger denizen_attacks_misc_lines/003) ends that hit, so no re-send carries it.
function S.onTargetMissing()
  local hr, w = S._hitRun, S._moveWatch
  if type(hr) ~= "table" or S.state ~= "pulling" then return false end
  if not hr.inHit and (M.map and M.map.current) ~= S.swarmRoom then return false end -- a round that was held and ran next door
  if hr.inHit and not hr.arrivedIn and w then w.missingAt = now() end
  hr.againAt = nil -- the further swing ran, at nobody: not one that waits (S._againLate)
  local id = tonumber(hr.aim) or tonumber(hr.hitTarget)
  if not id or (hr.gone and hr.gone[id]) then return false end
  hr.gone = hr.gone or {}
  hr.gone[id] = now()
  S._why("note", "the game does not see the hit's target (" .. tostring(id) .. ") in there: no more hit goes in for it", "in, hit, out")
  return true
end

-- OUR TARGET DIED IN THERE WHILE WE WAIT NEXT DOOR (T142). Our damage over time goes on, and its kill comes to us as the short line (trigger mnemosyne/144).
-- OURS, 13 raw wade records of 2026-12-21 to -24: 31 such kills, and after 17 of them a way in went out with a blow at the dead one, 114 s in all from that order
-- to the next useful one; in 10 the others in there stood ready. So he is no aim any more, the round in there is priced without him, and a room that he leaves
-- empty is over at once (S._hitRunEmptied). Only for our target, whom we saw in there, of the line's kind; S.onSlain has turned away one who stands here. In the
-- air the line can mean one below us: nothing. The line cannot tell him from another of his kind (1 of the 31 was the other one): the count is right all the
-- same, and the next list of the room that names him makes him an aim again (S._hitRunNoteRoom). In all 31 the body lay in the room that we had just left; one of
-- his kind who died in an older room would be counted here too. And the count is that of our last look in there, as for each room that we call cleared.
-- A KILL CAN CALL A PRIEST, AN ASSASSIN OR A STORMSHAPER into that room (OURS, 2026-12-22 16:22:59.859, the priest), and no line of ours counts him in. While such
-- an affix is on, the count stays as it was (the review of T142): the dead one stands in it for the one who may have come.
function S._hitRunSlain(id, name)
  local hr, cur, n = S._hitRun, M.map and M.map.current, tonumber(id)
  local key = ataxiaBasher_mobKey and ataxiaBasher_mobKey(name)
  if type(hr) ~= "table" or not n or not key or cur == nil or hr.room == nil or cur == hr.room or upHere() then return false end
  if type(hr.names) ~= "table" or ataxiaBasher_mobKey(hr.names[n]) ~= key or (hr.slain and hr.slain[n]) then return false end
  hr.gone, hr.slain = hr.gone or {}, hr.slain or {}
  hr.gone[n], hr.slain[n] = now(), true
  local kinds, out = {}, false
  for _, k in ipairs(type(hr.kinds) == "table" and hr.kinds or {}) do
    if k == key and not out then out = true else kinds[#kinds + 1] = k end
  end
  local calls = M.killCallsUncounted and M.killCallsUncounted(name)
  if calls then
    hr.slain[n] = "counted" -- the room's record has its mark from S._leftSlain
  elseif out and tonumber(hr.count) then
    hr.kinds, hr.count = kinds, math.max(#kinds, tonumber(hr.count) - 1)
    -- The health that the larger number asked for ends with the last pair. For two and more it stays until S._hitRunReady notes the new one: the cycle can end
    -- before that (bleeding, the ladder), and the ordinary way back in would go at 85% to a pair whose round asks for more (the second review of 4.7.858).
    local rn = ataxiaTemp and ataxiaTemp.mnemRoundNeed
    if hr.count < 2 and type(rn) == "table" and rn.room == hr.room then ataxiaTemp.mnemRoundNeed = nil end
  end
  S._why("note", "our target (" .. n .. ", " .. key .. ") died next door: no hit goes in for it, " .. (calls and ("and the count stays " .. tostring(hr.count)
    .. ", for " .. calls .. " can have called another one") or (tostring(hr.count) .. " left in there")), "in, hit, out")
  if S.state == "funnel" and (S._hitRunEmptied() or S._funnelAllDead()) then S._armFunnelTimer(EMPTY_WAIT) end -- a nightmare of that kill counts itself in first (S.onSpawnFormed)
  return true
end

-- WE WENT THROUGH AND ARE NEXT DOOR AGAIN: the entry is not lost. The missing target alone does not say it: a step in that was refused (ice, a wall)
-- runs the same hit HERE and prints the same line. So the exits lines say it (trigger mnemosyne/063): one BEFORE that line, the room we went into,
-- and one after it, this room again; all within ENTRY_TEXT s of "Running queued ... LVMOVE", with balance and equilibrium up and the map still
-- here. A refused step prints no exits line before the hit. Without all of it the move watch re-sends as before. Not under dementia: the map there
-- counts steps, not rooms. The way back in keeps every gate (S._beginReenter), and it carries no hit now.
local ENTRY_TEXT = 0.3
function S.onEntryExits()
  local hr, w = S._hitRun, S._moveWatch
  if not (hr and hr.inHit and not hr.arrivedIn and S.state == "pulling" and w and w.dir == S.fwdShort) then return false end
  local since = w.ranAt and now() - w.ranAt
  if not since or since < 0 or since > ENTRY_TEXT then return false end
  if not (w.missingAt and w.missingAt >= w.ranAt) then w.exitsInAt = now(); return false end
  if not (w.exitsInAt and w.exitsInAt >= w.ranAt) then return false end
  local cur = M.map and M.map.current
  if cur == nil or cur ~= S.funnelRoom or (M.map.drActive and M.map.drActive()) or not S._moveAble() then return false end
  if M._disarmMove then M._disarmMove() end -- the explorer still waits for the step in
  return S._hitRunInLost("we went in, the hit's target was gone, and we are next door again", true)
end

-- THE ENTRY NEVER TOOK US IN (the explorer's timeout, or HOLD_TIMEOUT with no arrival seen). Next door
-- again: the funnel decides once more (the heal already counted stands). True when it was ours.
-- `through`: it did take us in and out again (S.onEntryExits), so it does not count as lost, and the funnel decides at once.
function S._hitRunInLost(why, through)
  local hr = S._hitRun
  if not (hr and hr.inHit and not hr.arrivedIn and S.state == "pulling") then return false end
  hr.inHit = nil
  if not through then hr.inHitLost = (tonumber(hr.inHitLost) or 0) + 1 end
  local sr = S.swarmRoom
  if sr and S.pulls[sr] then S.pulls[sr] = math.max(0, S.pulls[sr] - 1) end -- no cycle happened
  S._clearHold()
  S.escapeOff()
  S._forgetUnraised()
  S._stopMoveWatch(through and "in and out again" or "in, hit, out lost")
  S.state = "funnel"
  S._armFunnelTimer(through and 0 or 0.5)
  if through then
    S._decide("in and out", "<grey>" .. tostring(why) .. "<reset>: the way back decides again.", "in, hit, out")
    return true
  end
  S._decide("hold", "<indian_red>in, hit, out lost<reset> -- " .. tostring(why) .. " (" .. hr.inHitLost
    .. "/2); next door, the way back decides again.", "in, hit, out")
  return true
end

-- ---------------------------------------------------------------------------
-- THE ROOM HITS HARD ALL TOGETHER, AND THE PLAYER'S HIT AND RUN (2026-12-04)
-- ---------------------------------------------------------------------------
-- The maintainer, 2026-12-04, wading deep ripples as a Magi: "another button to put the basher in hit
-- and run tactic mode." And: "Could be automatic too, like oh wow these denizens are all hitting very
-- hard, switch to hit and run tactics for this room."
--
-- THE ROOM RATE. The big-hit rule above needs ONE attack of `hitRunHit` (4000) from wade `hitRunFrom`
-- (30). A room whose denizens each hit for 1,100-1,450 never meets it, however fast they hit: the
-- unbound firestorm elemental of ripple 17 (2026-12-03, <profile>/wades/deaths/2026-12-03_141240.txt) hit about
-- every second and killed us twice; its biggest attack in the last 120 s was 2,486. So a second rule:
-- the denizens' damage to us in THIS room over the last HIT_RUN_RATE_WINDOW (6) seconds, as a share of
-- our maximum health, at `swarm.hitRunRate` (30%) or more, at ANY wade. Once met, the room counts for
-- HIT_RUN_MEMORY (30) s from the last reading over the bar (the cycle steps out, and the 6 s next door
-- must not end it), as the big hit counts for 30 s.
--
-- THE NUMBERS (our wade-death windows, `<profile>/wades/deaths/*.txt`, 6 deaths with `Health lost:`
-- lines, 2026-12-03; OURS): 6 s, because it is the damage watchdog's horizon (basher/001 dangerTTL) and
-- two to four denizen attacks; 30%, because at 35% the second firestorm death is seen only 3.9 s before
-- it and at 30% 2 s after we walked into its room (93 s before it). At 30% the rule fires 53 s before
-- the first firestorm death (39% in 6 s at 80% health), 22 s before the dream horror's first 4000 attack
-- (2026-12-03_194152), and through the last two minutes of the manifested nightmare (2026-12-03_103733),
-- where no attack reached 4000 in the last 120 s. The table: .claude/projects/mnemosyne/07-explorer.md, "The
-- player's HIT AND RUN and the room rate".
--
-- WHOSE DAMAGE. A denizen's only: a room hazard or an affix (Blazing's "The roaring inferno engulfs
-- you", 72,305 in ripple 44) follows us next door, so stepping out does not escape it. A hit counts when
-- the line before it names a denizen of the room (ataxiaBasher_attackLineBefore, the shield-safe
-- ledger's reading), or names none while exactly one denizen is here (the firestorm elemental's "A
-- scorching wind sweeps over you" names nobody). A line seen with NO denizen in the room is a hazard
-- from then on, for the session (S._roomHitSource).
--
-- THE PLAYER'S PRESS (the HIT AND RUN button, `mnem swarm hitrun now`): this room is fought hit and run
-- whatever the big hit, the wade and the rate say (and with the automatic rules off). A second press ends
-- it; leaving the room for good (not the cycle's own step out) or a new ripple ends it. Every other
-- refusal of the cycle (the escape line, a lock forming, Prey, no way back...) still refuses and says why.
-- Session state on ataxiaTemp: mnemRoomHits, mnemEnvLines, mnemRateRooms, mnemHitRunForce.
-- File locals, not `S.X = S.X or ...` (2026-12-04 review: `S` is saved, so the first save froze them on
-- the profile); the nils drop a value an earlier save carried. Read in another file: S.hitRunRateWindow().
local HIT_RUN_RATE_WINDOW = 6
local ROOM_HITS_KEEP = 12 -- seconds of denizen hits kept (twice the window)
S.HIT_RUN_RATE_WINDOW, S.ROOM_HITS_KEEP = nil, nil
function S.hitRunRateWindow() return HIT_RUN_RATE_WINDOW end
-- THE BLAZING INFERNO'S OWN NUMBER (2026-12-04 review). "The roaring inferno engulfs you as you fight to
-- find a way out." (trigger 049; basher/018 ataxia_hiddenHpInferno stamps ataxiaTemp.infernoLineAt) is
-- followed by "Health lost: N (fire)." with nothing between them (kb/raw/live/blind_empty_room_surge_
-- 2026-12-03.txt rows 21-22; kb/raw/live/vampire_death_2026-12-03.txt rows 23 and 25, our own echo
-- between). The line before that row is the inferno's or our echo, and with one denizen here the hit was
-- laid on that denizen: an affix that follows us next door counted toward the room's hit and run. The
-- first fire row within INFERNO_LINK s of the inferno line is the inferno's (basher/018's same rule).
local INFERNO_LINK = 0.5
-- A hit this soon after a gmcp.Room.Info (our move, or a look) teaches no hazard: the room's denizens
-- are not listed yet, so "no denizen here" is not known (2026-12-04 review).
local HAZARD_SETTLE = 1

local function rippleNow() return (M.run and tonumber(M.run.ripple)) or 0 end

-- The hostile denizens here, as mob keys (basher/001 ataxiaBasher_mobKey), our own pets left out.
local function hostileKeysHere()
  local out = {}
  for _, name in pairs((ataxia and ataxia.denizensHere) or {}) do
    local own = ataxiaBasher_isOwnDenizen and ataxiaBasher_isOwnDenizen(name)
    local key = type(name) == "string" and not own
      and ((ataxiaBasher_mobKey and ataxiaBasher_mobKey(name)) or name:lower()) or nil
    if key then out[#out + 1] = key end
  end
  return out
end

-- The hazard lines learned in THIS ripple (2026-12-04 review): a line learned in one ripple was a hazard
-- for the session, so a denizen of a later ripple whose attack line matched it never counted.
local function envLines()
  ataxiaTemp = ataxiaTemp or {}
  local e = ataxiaTemp.mnemEnvLines
  local r = rippleNow()
  if type(e) ~= "table" or e.ripple ~= r or type(e.lines) ~= "table" then
    e = { ripple = r, lines = {} }
    ataxiaTemp.mnemEnvLines = e
  end
  return e.lines
end

-- Whose hit is this? "denizen" and the key (or "the only denizen"), "hazard", or nil and why not counted.
-- `text` is the attack line before the `Health lost:` line (nil when the buffer cannot be read).
function S._roomHitSource(text, nowT)
  ataxiaTemp = ataxiaTemp or {}
  local env = envLines()
  local masked = (type(text) == "string" and text:find("%S")) and text:gsub("%d+", "#"):sub(1, 60) or nil
  local here = hostileKeysHere()
  if #here == 0 then
    local seen = tonumber(ataxiaTemp.mnemRoomInfoAt)
    local since = seen and ((tonumber(nowT) or now()) - seen)
    if since and since >= 0 and since <= HAZARD_SETTLE then
      return nil, string.format("no denizen listed %.1f s after the room's gmcp.Room.Info: the list may not be in yet, so no hazard is learned", since)
    end
    if masked then env[masked] = true end
    return "hazard", "no denizen in the room"
  end
  if masked then
    local low = text:lower()
    for _, key in ipairs(here) do
      if low:find(key, 1, true) then return "denizen", key end
      local tail = key:match("(%a+)$")
      if tail and #tail >= 4 and low:find("%f[%a]" .. tail .. "%f[%A]") then return "denizen", key end
    end
    if env[masked] then return "hazard", "a line seen with no denizen in the room" end
  end
  if #here == 1 then return "denizen", here[1] end
  return nil, #here .. " denizens here and the line before the hit names none of them"
end

-- The share of our maximum health that `pct` would be bar; 0 = the rule is off.
function S._hitRunRateBar()
  local s = S._cfg()
  if s.hitRun == false then return 0 end
  return tonumber(s.hitRunRate) or 30 -- a new key: the `or` default is the whole migration
end

-- One `Health lost:` line (trigger "Health Lost By Type": the amount and the damage type). Records a
-- denizen's hit for this room and, when the room's last 6 s reach the bar, marks the room. Returns the
-- window's sum and its share, or nil and why the hit was not counted. `text` and `nowT` are for tests.
function S.noteRoomHit(amount, dtype, text, nowT)
  amount = tonumber(amount) or 0
  if amount <= 0 then return nil, "no damage" end
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return nil, "not in the tower" end
  local room = M.map and M.map.current
  if room == nil then return nil, "no room on the map" end
  ataxiaTemp = ataxiaTemp or {}
  nowT = tonumber(nowT) or now()
  local il = tonumber(ataxiaTemp.infernoLineAt)
  if il and (dtype == nil or dtype == "fire") and (nowT - il) >= 0 and (nowT - il) <= INFERNO_LINK
     and ataxiaTemp.mnemInfernoTaken ~= il then
    ataxiaTemp.mnemInfernoTaken = il -- one inferno line, one number: a second fire row is a denizen's
    local was = ataxiaTemp.mnemInfernoTick -- the tick's size, for S._fledDeadly (the largest seen this ripple)
    if type(was) ~= "table" or was.ripple ~= rippleNow() or amount > was.amount then
      ataxiaTemp.mnemInfernoTick = { ripple = rippleNow(), amount = amount }
    end
    return nil, string.format("the Blazing inferno's tick (its line %.1f s ago): an affix that follows us next door", nowT - il)
  end
  if text == nil and ataxiaBasher_attackLineBefore then text = ataxiaBasher_attackLineBefore() end
  local src, who = S._roomHitSource(text, nowT)
  if src ~= "denizen" then return nil, who end
  -- The Magi kite's record of each denizen's biggest attack (2026-12-04, mnemosyne/018 K.noteBlow): what
  -- these denizens hit for is known before the first cast in their next room.
  if M.magiKite and M.magiKite.noteBlow then pcall(M.magiKite.noteBlow, who, amount, dtype, nowT, text) end
  local list = ataxiaTemp.mnemRoomHits
  if type(list) ~= "table" then list = {}; ataxiaTemp.mnemRoomHits = list end
  local low, tail = type(text) == "string" and text:lower() or "", type(who) == "string" and who:match("(%a+)$")
  local named = tail and ((who ~= tail and low:find(who, 1, true)) or (#tail >= 4 and low:find("%f[%a]" .. tail .. "%f[%A]"))) and true or nil -- his own attack line, not a tick of an affix
  list[#list + 1] = { t = nowT, amount = amount, room = room, who = who, named = named }
  local keep = ROOM_HITS_KEEP
  while #list > 0 and (nowT - list[1].t) > keep do table.remove(list, 1) end
  local W = HIT_RUN_RATE_WINDOW
  local sum = 0
  for _, h in ipairs(list) do
    local age = nowT - h.t
    if h.room == room and age >= 0 and age < W then sum = sum + h.amount end
  end
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals
  local max = tonumber(v and v.maxhp) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.maxhp)
  if not max or max <= 0 then return sum, "maximum health unknown" end
  local pct = math.floor(sum * 100 / max)
  local bar = S._hitRunRateBar()
  if bar > 0 and pct >= bar then
    local rr = ataxiaTemp.mnemRateRooms
    if type(rr) ~= "table" then rr = {}; ataxiaTemp.mnemRateRooms = rr end
    local was = rr[room]
    local fresh = was and was.ripple == rippleNow() and (nowT - was.at) < (tonumber(S.HIT_RUN_MEMORY) or 30)
    rr[room] = { at = nowT, pct = (fresh and was.pct > pct) and was.pct or pct, ripple = rippleNow() }
    -- 2026-12-14: the kinds that did it are not summoned with the brazier for the rest of the ripple (008).
    if M._brazierHardNote then
      pcall(M._brazierHardNote, S.roomHitters(room, nowT), "a room with it took " .. pct .. "% of our health in " .. W .. " s in this ripple")
    end
  end
  return sum, pct
end

-- The kinds (mob keys) whose hits S.noteRoomHit counted in the last HIT_RUN_RATE_WINDOW s, sorted; in `room`,
-- or in any room with none given (a death: we may already stand elsewhere). Side-effect-free.
function S.roomHitters(room, nowT)
  nowT = tonumber(nowT) or now()
  local seen, out = {}, {}
  for _, h in ipairs((ataxiaTemp and type(ataxiaTemp.mnemRoomHits) == "table" and ataxiaTemp.mnemRoomHits) or {}) do
    local age = nowT - (tonumber(h.t) or 0)
    if h.who and not seen[h.who] and (room == nil or h.room == room) and age >= 0 and age < HIT_RUN_RATE_WINDOW then
      seen[h.who] = true
      out[#out + 1] = h.who
    end
  end
  table.sort(out)
  return out
end

-- Does the room rate hold for `room` (default: this room)? True and the sentence, or false and why not.
function S._roomRateHard(room)
  room = room or (M.map and M.map.current)
  local bar = S._hitRunRateBar()
  if bar <= 0 then return false, "the room-rate rule is off (mnem swarm hitrun rate <pct>)" end
  local W = HIT_RUN_RATE_WINDOW
  local rr = ataxiaTemp and ataxiaTemp.mnemRateRooms
  local e = type(rr) == "table" and room ~= nil and rr[room] or nil
  local why
  if not e then
    why = "no " .. W .. " s in this room took " .. bar .. "% of our health"
  elseif e.ripple ~= rippleNow() then
    why = "that room was in another ripple"
  else
    local age = now() - (tonumber(e.at) or 0)
    local mem = tonumber(S.HIT_RUN_MEMORY) or 30
    if age >= 0 and age < mem then
      return true, "this room took " .. tostring(e.pct) .. "% of our health in " .. W .. " s", tonumber(e.pct)
    end
    why = "the room's hard " .. W .. " s are " .. string.format("%.0f", age) .. " s old"
  end
  -- HIDDEN HEALTH SAYS SO (2026-12-04 review). Under Bravado the game prints no `Health lost:` line
  -- (kb/raw/logs/2026-12-04_bravado-blazing-deaths.txt: none in the whole log), so this rule reads
  -- nothing, and "no 6 s in this room took 30%" said the room was soft when it could not be measured.
  -- A reading taken before the health was hidden still counts (above).
  if ataxia_healthHidden then
    local okH, hidden = pcall(ataxia_healthHidden)
    if okH and hidden then return false, "health is hidden: the game prints no Health lost lines" end
  end
  return false, why
end

-- The player's press for `room` (default: this room), or nil. Side-effect-free.
function S.hitRunForced(room)
  local f = ataxiaTemp and ataxiaTemp.mnemHitRunForce
  if type(f) ~= "table" or f.ripple ~= rippleNow() then return nil end
  room = room or (M.map and M.map.current)
  if room == nil or room ~= f.room then return nil end
  return "the player pressed HIT AND RUN for this room"
end

-- Ends the press when we left its room for good or the ripple changed, and says so. Every prompt and
-- room change. The cycle's own step out is not leaving: its swarm room is still the pressed room.
function S._hitRunForceCheck()
  local f = ataxiaTemp and ataxiaTemp.mnemHitRunForce
  if type(f) ~= "table" then return end
  local why
  if f.ripple ~= rippleNow() then
    why = "a new ripple"
  else
    local cur = M.map and M.map.current
    local cycling = (S._hitRun and S._hitRun.room == f.room)
      or (S.swarmRoom == f.room and (S.state == "pulling" or S.state == "funnel" or S.state == "reenter"))
    if cur ~= nil and cur ~= f.room and not cycling then why = "we left that room" end
  end
  if not why then return end
  ataxiaTemp.mnemHitRunForce = nil
  S._decide("hold", "<grey>HIT AND RUN (the player's) ends<reset>: " .. why .. ".", "hit and run")
end

-- ---------------------------------------------------------------------------
-- THE COUNT RULE (2026-12-14)
-- ---------------------------------------------------------------------------
-- The maintainer, 2026-12-14, a Serpent in the tower: "implement a system that detects how many denizens
-- are in the room, and tries a hit and run tactic instead of tanking all 4, unless absolutely neccessary".
-- The room (seen live 2026-12-14): "There are 3 lava wyrms here. A massive centipede is coiled tightly in
-- a corner. An icewall is here, blocking passage to the east."
--
-- From wade `swarm.hitRunCountFrom` (20), a room with `swarm.hitRunCount` (3) or more hostile denizens
-- (M._denizenCount: our own and listed pets left out) is fought hit and run from the first round, with
-- no 4000 hit and no room rate needed. It takes the place of the pull there (S.onTick asks the hit and
-- run first): the same step out and funnel (behind our wall the pull's WALL_WINDOW, S._funnelWindow), but
-- one heal and back in, not 85% and cured. The one-retreat latch gives a room whose only reason is the
-- count NO exemption (S._maybeHitRun): with the retreat spent, what is in it we kill.
--
-- THE NUMBERS (OURS, every room visit in <profile>/decisions/*.log, 2026-11-29 to 2026-12-14, 7,016
-- visits with denizens in the tower, the count at the visit's start; .claude/projects/mnemosyne/
-- 07-explorer.md, "The count rule"): health below 30% or a death in the visit, wades 20-29: 1 denizen
-- 0.8%, 2 0.5%, 3 3.1%, 4 4.7%, 5+ 17.6%; wades 30+: 1.4%, 3.1%, 7.0%, 10.5%, 42.9%; wades 1-19: 0.2%
-- or less at every count. So 3, from wade 20.
-- THAT COUNT WAS `den=`, WHICH INCLUDES OUR PETS (found 2026-12-22): a Runewarden's falcon made one denizen two. Counted as this rule counts
-- (Runewarden minus one, wades 30+, 2026-11-29 to 2026-12-21): 1 denizen 1.9% (20 of 1033), 2 5.3%, 3 8.6%, 4 4 of 36, 5+ 6 of 11. Wades 20-29
-- keep the step at 3 (0.8% to 3.4%). From wade 30 two denizens are already worse than one: a question for the maintainer, no change here.
--
-- NO HIT AND RUN IN A CROWDED ROOM IS SAID ONCE A ROOM (S._countTank): every refusal of the cycle (no
-- way back that we cleared, lava, the one retreat spent, a last stand, Prey, a lock forming, the boon
-- screen, the explorer off...), echoed and recorded, so a fight with all of them is never silent.
local HIT_RUN_COUNT, HIT_RUN_COUNT_FROM = 3, 20 -- the defaults; never written to the saved settings
function S._hitRunCountBar()
  local s = S._cfg()
  if s.hitRun == false then return 0 end
  return tonumber(s.hitRunCount) or HIT_RUN_COUNT
end
-- The wade the count rule starts at: the player's, or the default.
function S.hitRunCountFrom()
  return tonumber(S._cfg().hitRunCountFrom) or HIT_RUN_COUNT_FROM
end

-- Does the count rule hold here? True, the sentence and the count; or false and why. Side-effect-free.
function S._hitRunCountHard()
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return false, "not in the tower", 0 end
  local bar = S._hitRunCountBar()
  if bar <= 0 then return false, "the count rule is off (mnem swarm hitrun count <n>)", 0 end
  local from = S.hitRunCountFrom()
  local r = rippleNow()
  if r < from then return false, "wade " .. r .. " is below " .. from .. " (the count rule)", 0 end
  local n = (M._denizenCount and M._denizenCount()) or 0
  if n < bar then return false, n .. " denizen(s) here, the count rule needs " .. bar, n end
  return true, n .. " denizens here (the count rule: " .. bar .. " or more from wade " .. from .. ")", n
end

-- THE STAND RULE, IN SHADOW (2026-12-21). A rule under study: in a room of 3 or 4 at wades 20 to 39, stand and fight
-- them all when our health covers 2.5 rounds of all of them and stays above the escape line. It changes NOTHING: where the
-- count rule or the pull takes the room, one decision-log row per visit says what the rule would have said, so the
-- logs can show whether it would have been safe before anybody builds it. The margin is
--   health - S.STAND_ROUNDS x S._roomRound (this room's blows, each by its own blow or the biggest recent hit) - the escape line
-- (the health is the estimate while it is hidden, the line in health points). "would stand" when the margin is over 0,
-- "would not stand" at 0 or under, "stand unknown" with every reason it cannot be said: a blow here is not known by its
-- own (priced by the biggest hit, or not at all), the ripple's first 3 rooms, wade 40 or more, the ripple's boss here,
-- Bravado, our health hidden, our last life or lives not known, a permanent affliction. Only while the log is on.
--
-- A ROOM OF 1 OR 2 (2026-12-21) is a second, separate record: `small` = true, from S._maybeHitRun when the room rate or the big
-- hit started the cycle. Its rows carry other action names ("small room: ..."), "1-2" in the text and the target's health, and
-- their own latch, so the count for the decision on 3 and 4 (docs/plans/wade-adaptive-waits.md) is not mixed with them.
-- In a small row the study's own limits (wade 40 or more, the first 3 rooms, the boss, our last life, a permanent affliction) are NOTES
-- ("; with ...") and hide no verdict (v4.7.847: 191 of 241 rows said "unknown", OURS, UNCHECKED; 171 of them for the wade alone or with
-- others). "Unknown" is left for what cannot be known. "the stay rule: ..." is what the live rule S._standsIn said at that moment
-- (`rateOnly`: the room rate alone started the cycle, so it could stay with the boss too).
S.STAND_ROUNDS = 2.5
function S._standShadow(n, site, small, rateOnly)
  n = tonumber(n) or 0
  if small then
    if n < 1 or n > 2 then return end
  elseif n < 3 or n > 4 then
    return
  end
  if not S._whyOn() then return end
  local r = rippleNow()
  if r < 20 then return end
  ataxiaTemp = ataxiaTemp or {}
  local cur = M.map and M.map.current
  local visit = tonumber(ataxiaTemp.mnemRoomEnteredAt) or 0
  local latch = small and "mnemStandShadowSmall" or "mnemStandShadow"
  local said = ataxiaTemp[latch]
  if type(said) == "table" and said.room == cur and said.visit == visit and said.ripple == r then return end
  ataxiaTemp[latch] = { room = cur, visit = visit, ripple = r }
  local unknown, notes = {}, {}
  local function no(why, limit) -- limit: one of the study's own, a note in a small row
    local t = (small and limit) and notes or unknown
    t[#t + 1] = why
  end
  if r >= 40 then no("wade " .. r .. " is 40 or more", true) end
  local rooms = 0
  for _, room in pairs((M.map and M.map.rooms) or {}) do
    if type(room) == "table" and room.visited then rooms = rooms + 1 end
  end
  if rooms <= 3 then no("one of the ripple's first 3 rooms", true) end
  for _, name in pairs((ataxia and ataxia.denizensHere) or {}) do
    if M._brazierIsBoss and M._brazierIsBoss(name) then no("the ripple's boss is here", true); break end
  end
  if mnemBravado == true or (ataxiaBasher_bravado and ataxiaBasher_bravado()) then no("Bravado") end
  local hidden = ataxia_healthHidden and ataxia_healthHidden()
  if hidden then no("our health is hidden") end
  local lives = tonumber(M.run and M.run.lives)
  if not lives then no("our lives are not known") elseif lives <= 1 then no("our last life", true) end
  local perm = M.runPermanentAffs and M.runPermanentAffs()
  if type(perm) == "table" and next(perm) ~= nil then no("a permanent affliction", true) end
  local round, rn, known, rwhy = S._roomRound(nil, n, false)
  if not round then no("the round is not known (" .. tostring(rwhy) .. ")")
  elseif (tonumber(known) or 0) < (tonumber(rn) or 0) then no((rn - known) .. " of the " .. rn .. " blows are not known by their own") end
  local hp, max = hpAndMax()
  if not (hp and max and max > 0) then no("our health is not known") end
  local head = (small and "SHADOW 1-2" or "SHADOW") .. ", nothing done (" .. tostring(site) .. "): " .. n .. " here at wade " .. r
  if small then
    local ti = gmcp and gmcp.IRE and gmcp.IRE.Target and gmcp.IRE.Target.Info
    local left = ti and tonumber(ti.id) == tonumber(target) and tonumber((tostring(ti.hpperc or ""):gsub("%%", ""))) or nil
    head = head .. ", the target at " .. ((left and left >= 0) and (left .. "%") or "an unknown health")
    local stays, stay = S._standsIn(nil, nil, rateOnly)
    head = head .. "; the stay rule: " .. (stays and "stay, " or "") .. tostring(stay)
    if #notes > 0 then head = head .. "; with " .. table.concat(notes, ", ") end
  end
  local lineHp = max and math.ceil(S.escapeLine() * max / 100)
  local margin = hp and lineHp and round and math.floor(hp - S.STAND_ROUNDS * round - lineHp)
  if #unknown > 0 then
    -- The sum all the same, where it can be made (v4.7.818): from wade 40 up each of the 66 rows of 2026-12-22 said "unknown" and no
    -- number, so the wades we make now could never decide the rule.
    ataxia_decision("swarm", small and "small room: unknown" or "stand unknown", head .. " -- " .. table.concat(unknown, "; ")
      .. (margin and string.format("; the sum alone: margin %d = health %d - %.1f x one round ~%d - the escape line %d",
        margin, hp, S.STAND_ROUNDS, round, lineHp) or ""))
    return
  end
  local verdict = margin > 0 and "would stand" or "would not stand"
  if small then verdict = margin > 0 and "small room: stand" or "small room: step out" end
  ataxia_decision("swarm", verdict, string.format(
    "%s -- margin %d = health %d - %.1f x one round ~%d (all %d known by their own blow) - the escape line %d%% (%d)",
    head, margin, hp, S.STAND_ROUNDS, round, rn, S.escapeLine(), lineHp))
end

-- A crowded room with no hit and run: say why once for this room (and ripple), and record it. True when said.
function S._countTank(n, why)
  ataxiaTemp = ataxiaTemp or {}
  local cur = M.map and M.map.current
  local said = ataxiaTemp.mnemCountTank
  if type(said) ~= "table" or said.room ~= cur or said.ripple ~= rippleNow() then
    said = { room = cur, ripple = rippleNow(), keys = {} }
    ataxiaTemp.mnemCountTank = said
  end
  -- ONE ECHO A ROOM AND RIPPLE (Gemini review, 2026-12-14): it was one per reason, and a room whose reason
  -- changed every prompt said it again each time. A later reason is recorded only.
  local key = (tostring(why):gsub("<[%w_]+>", ""):gsub("%d+", "#"))
  if said.keys[key] then return false end
  said.keys[key] = true
  if said.echoed then
    S._why("hold", tostring(n) .. " denizens here, no hit and run: " .. tostring(why), "hit and run")
    return false
  end
  said.echoed = true
  S._decide("hold", "<indian_red>" .. tostring(n) .. " denizens here, no hit and run<reset>: " .. tostring(why) .. ".",
    "hit and run")
  return true
end

-- ONE OR TWO HARD HITTERS THAT OUR HEALTH COVERS: STAY AND FIGHT (v4.7.842). The bar of a hard hit is 4000 health, set when we had about 12,000;
-- with 30,000 it is 13%. OURS, the Serpent wade of 2026-12-23 (54 ripples): 74 of the 83 tumbles that ended a cycle planned in the room were
-- against one or two, planned at 92% and 85% health (medians), and a Roll Hide tumble took 8.3 s of balance. So while our health is over the
-- escape line by the blows of the time we need to get out, no cycle starts; asked again at each prompt, so it starts when that ends.
--   * STAND_IN rounds for one, a round more for a second one. A round is the biggest blow of each this ripple (S._roomRound), or 2 s at the
--     rate of this room (S._roomRateHard) when that is more. OURS, in the 5 s after 74 such moments beside one: 0.87 rounds (median), 2.4 (worst
--     twentieth), 2.7 at most; 42 beside two: 0.74, 2.2 and 4.4. From the decision to the landing took 5.1 s (median), 6.7 s (worst tenth).
--   * SLOW_OUT rounds more when the way out is a tumble without Acrobat: 4 s in the room (S.TUMBLE_SEC) at a blow each 2 s.
-- NEVER: a blow not known by its own, the boss (but for the room rate, below), our last life or lives not known, Bravado or hidden health, a lock forming, dying fast, Prey.
-- Three and more keep the count rule. `kinds`, `count`: the room next door (S._hitRun); nil: this room.
-- THE RIPPLE'S BOSS, WHEN THE ROOM RATE IS THE ONLY REASON (`rateOnly`, 2026-12-24). The rate (30% in 6 s) is gross, and a boss alone reaches it in most fights:
-- OURS, December below ripple 30, 113 starts of the cycle at a boss by the rate alone; in 52 of them the plain sum, without the rare blow, says stay. So he may be stood
-- against (S._bossStands): alone, below ripple 30, our health 75% or more, a round more than for another denizen, and one of the rounds is the biggest blow on
-- record for his kind (ataxiaMobs.expect) when that is more than what he did this ripple. That last one is for the rare blow: Hildabroom's psychic one is
-- 22% beside 11% (2026-12-23 14:44). OURS, 13 raw records, one count: with no healing at all, the plain sum could end at 36%, a point over the line; the rare blow takes
-- away 110 of 605 prompts that said stay, none of them in the fights where the steps out cost most. No biggest blow on record (no row: Hycanthus; a `rough` row:
-- Beck, Quackers, Mhunna): he is not stood against. Hycanthus hit for 1,070 at most, and then for 4,356 (OURS).
local STAND_IN, SLOW_OUT = 3, 2
-- What `rounds` rounds of the `n` denizens leave of our health, in %, and one round; nil and why not when a blow or our health is not known. What the
-- room really took from us counts when it is more than the blows say.
local function roundsLeave(kinds, n, nextDoor, rounds)
  local round, rn, known = S._roomRound(kinds, n, nextDoor)
  if not round or known < rn then return nil, "a blow in there is not known" end
  local hp, max = hpAndMax()
  if not (hp and max and max > 0) then return nil, "our health is not known" end
  local hard, _, pct = S._roomRateHard(nextDoor and S.swarmRoom or (M.map and M.map.current))
  if hard and pct then round = math.max(round, math.floor(pct * max / 100 * 2 / HIT_RUN_RATE_WINDOW)) end
  return math.floor((hp - rounds * round) * 100 / max), round
end
-- The rounds we have to live through to fight `n` of them in place, the slow way out included.
local function standRounds(kinds, n, nextDoor)
  local rounds = STAND_IN + (n - 1)
  local tumbles = S._rollTumbles(kinds) or S._legsOut() or S._icyHere(nextDoor and S.swarmRoom or (M.map and M.map.current))
  return (tumbles and not acrobatHeld()) and rounds + SLOW_OUT or rounds
end
-- Do those rounds put us under the escape line? True and the sentence; false; nil when a blow or our health is not known. (S._budgetSpent)
function S._cannotStand(kinds, n, nextDoor)
  local rounds = standRounds(kinds, n, nextDoor)
  local after, round = roundsLeave(kinds, n, nextDoor, rounds)
  if not after then return nil end
  if after > S.escapeLine() then return false end
  return true, string.format("%d in there, ~%d a round: %.1f rounds leave %d%%, the escape line is %d%%", n, round, rounds, after, S.escapeLine())
end
-- May the boss be asked for at all (S._standsIn, `rateOnly`)? `n`: how many are in there. A boss beside us next door came after us: then nobody stands.
function S._bossStands(n, nextDoor)
  if n ~= 1 or rippleNow() >= 30 or (nextDoor and S._bossHere()) then return false end
  local hp, max = hpAndMax()
  return hp ~= nil and max ~= nil and max > 0 and hp * 100 >= 75 * max
end
function S._standsIn(kinds, count, rateOnly)
  local nextDoor = kinds ~= nil
  kinds = kinds or S._kindsHere()
  local n = math.max(#kinds, tonumber(count) or 0)
  if n < 1 or n > 2 then return false, n .. " in there" end
  -- Two greater elementals, a threshold or a count rule of 2: a crowd to the rules that come after this (S._crowded, S._hitRunCountHard).
  local greaters, cbar = 0, S._hitRunCountBar()
  for _, k in ipairs(kinds) do if S._isGreater(k) then greaters = greaters + 1 end end
  if greaters >= 2 or n >= S.threshold() or (cbar > 0 and n >= cbar and rippleNow() >= S.hitRunCountFrom()) then return false, "a crowd" end
  if mnemBravado == true or (ataxia_healthHidden and ataxia_healthHidden()) then return false, "our health is not known" end
  local lives = tonumber(M.run and M.run.lives)
  if not lives or lives <= 1 then return false, "our last life" end
  local boss = S._bossHere()
  for _, k in ipairs(kinds) do boss = boss or S._isBoss(k) end
  if boss and not (rateOnly and S._bossStands(n, nextDoor)) then return false, "the boss" end
  if S.dyingFastRecent() then return false, "dying fast" end
  local stage, label = S._leaveStage()
  if stage >= 1 then return false, label end
  if S._preyAffix() then return false, "Prey" end
  local rounds = standRounds(kinds, n, nextDoor)
  if boss then rounds = rounds + 1 end
  local after, round = roundsLeave(kinds, n, nextDoor, rounds)
  if not after then return false, boss and "the boss: " .. round or round end
  local rare = 0
  if boss then
    local e, _, max = ataxiaMobs and ataxiaMobs.expect and ataxiaMobs.expect(kinds[1]), hpAndMax()
    if not (e and tonumber(e.big)) or e.rough then return false, "the boss: his biggest blow is not on record" end
    rare = math.floor(e.big)
    if rare > round then after = after - math.ceil((rare - round) * 100 / max) end
  end
  local text = string.format("%s%d in there, ~%d a round%s: %.1f rounds leave %d%%, the escape line is %d%%", boss and "the boss: " or "", n, round,
    rare > round and " and one of ~" .. rare or "", rounds, after, S.escapeLine())
  return after > S.escapeLine(), text
end

-- ONE MORE SWING BEFORE THE TUMBLE OUT (v4.7.849). A hit and run gave one hit for each way in, whatever our health was. With Roll Hide and Acrobat the
-- tumble out takes 8.3 s of balance, so a garrote of 1.1 s cost 10.3 s. OURS, 224 such trips (decision logs, 2026-12-21 to 24): 146 came out with 90%
-- and more, and a trip that comes out with 70% and more is back at 100% when that balance returns: there was nothing to heal in the time.
-- And the way in has a price that one more swing has not: the opening blows. OURS, 2,676 rooms with denizens (raw records, the same days): the first half
-- second takes as much as 2.5 s of the fight after it. In 605 rooms where we stayed, 1.1 s more cost 2.3% beside one, 5.1% beside two, 8% beside three and
-- more (means), 34% at most; a whole visit of one hit costs 7 to 13%. So a second swing costs no more health than a second visit, and 9 s less.
-- HOW. The game says what the hit costs ("Balance used: 1.1s."), and holds the tumble until that balance is back. AGAIN.lead s before it (our balance is
-- back up to 0.26 s early, and a queue line takes 0.16 s, 0.34 s in the worst hundredth) we look at the health that the opening blows left, and put the
-- same entry in place of the tumble, without the step in: the hit, then the tumble. When it comes too late the tumble has begun, and S._againLate takes the
-- entry out of the queue again. Asked again after each swing, AGAIN.most more swings at the most.
-- WHEN. The step that waits is a tumble that costs more than two swings; AGAIN.hp % of health and more; and the rounds until we are out (the lead and the
-- swing, by S.roundSec) leave us above the escape line, by the biggest blow of each denizen in there. NEVER: the player's ESCAPE or another escape under
-- way, the basher off or paused, the boss, our last life, Bravado, hidden or unknown health, a blow not known, dying fast, a lock forming, Prey, a room
-- known to be deadly, a next blow that kills, the way out without a hit, or when something else than our balance holds us. A step out by foot costs no
-- balance: there the followers are the plan.
-- THE LINE IS OUR HIT'S. With CONFIG SEEBALANCES off there is no such line and no second swing (the command says so). The swing before the pull can print its
-- line after our round went out (38 of 231 such rounds, OURS): then the game says that our round waits, and the look is taken back (S.onHitWaits). On the
-- way in the line can come before the room's message (20 of 455): S._hitRunArrived starts the look then.
-- `mnem swarm hitrun again <n>`, 0 = the one hit of before.
local AGAIN = { hp = 80, lead = 0.5, min = 0.25, most = 3 }
S._againT = nil -- reload-safe
function S._hitRunAgainMax() return math.max(0, tonumber(S._cfg().hitRunAgain) or AGAIN.most) end

-- May the hit that has just cost `sec` be followed by one more? True and the sentence, or false and why not. Side-effect-free.
function S._againWhy(sec)
  local hr, w, cur = S._hitRun, S._moveWatch, M.map and M.map.current
  if not hr or S.state ~= "pulling" or cur == nil or cur ~= S.swarmRoom then return false, "no hit and run in this room" end
  if S.outActive() then return false, "the player's ESCAPE" end
  if S._escaping then return false, "an escape is under way" end
  if not (ataxiaBasher and ataxiaBasher.enabled) or ataxiaBasher.paused or (ataxia_paused and ataxia_paused()) then return false, "the basher is off or paused" end
  if hr.outFirst or hr.swapped then return false, "we leave with no hit" end
  if not hr.hit then return false, "no hit was recorded" end
  local most, had = S._hitRunAgainMax(), tonumber(hr.again) or 0
  if had >= most then return false, most == 0 and "it is off (mnem swarm hitrun again)" or (had + 1) .. " hits are enough for one way in" end
  if not w or w.room ~= cur or w.lost or w.dir ~= S.backShort or w.verb ~= "tumble" then return false, "the step out is no tumble that waits" end
  if S.tumbleBalance() < 2 * sec then return false, string.format("the tumble costs %.1f s, the hit %.1f", S.tumbleBalance(), sec) end
  local able, holds = S._moveAble()
  if S.moveLocked() or able or holds ~= "off balance" then return false, able and "the step goes now" or tostring(holds or "the step is on its way") end
  local bound, by = S._bound() -- S._moveAble names the balance first
  if bound or (ataxia.afflictions or {}).stun then return false, "held (" .. tostring(bound and by or "stunned") .. ")" end
  if M.roomLava and M.roomLava() then return false, "standing in lava" end
  if mnemBravado == true or (ataxia_healthHidden and ataxia_healthHidden()) then return false, "our health is not known" end
  local lives = tonumber(M.run and M.run.lives)
  if not lives or lives <= 1 then return false, "our last life" end
  if S._bossHere() then return false, "the boss" end
  if S.dyingFastRecent() then return false, "dying fast" end
  local stage, label = S._leaveStage()
  if stage >= 1 then return false, label end
  if S._preyAffix() then return false, "Prey" end
  local kinds = S._kindsHere()
  local n = math.max(#kinds, (M._denizenCount and tonumber(M._denizenCount())) or 0)
  if n < 1 then return false, "nobody is left in here" end
  local deadly, dwhy = S._knownDeadly(kinds)
  if deadly then return false, dwhy end
  local lethal, lwhy = S._lethalHit()
  if lethal then return false, lwhy end
  local pct = hpp()
  if pct < AGAIN.hp then return false, pct .. "%, under " .. AGAIN.hp .. "%: we leave to heal" end
  local rounds = math.ceil((AGAIN.lead + sec) / S.roundSec()) + (acrobatHeld() and 0 or SLOW_OUT)
  local after, round = roundsLeave(kinds, n, false, rounds)
  if not after then return false, round end
  local text = string.format("%d%%; %d in here, ~%d a round: %d round(s) leave %d%%, the escape line is %d%%", pct, n, round, rounds, after, S.escapeLine())
  return after > S.escapeLine(), text
end

-- The hit's price is known: look again just before the balance is back. (S.onBalanceUsed; one timer, killed with the tactic in S.reset.) `ago`: s since the line.
function S._againArm(sec, ago)
  if S._againT then pcall(killTimer, S._againT); S._againT = nil end
  local hr, wait = S._hitRun, (tonumber(sec) or 0) - (tonumber(ago) or 0) - AGAIN.lead
  if not hr or S.state ~= "pulling" then return false end
  hr.againAt = nil -- a further swing that went in has run (S._againLate)
  if (M.map and M.map.current) ~= S.swarmRoom then
    if hr.inHit and not hr.arrivedIn then hr.usedEarly = { sec = sec, at = now() } end
    return false
  end
  if hr.againStamps and ataxiaBasher_hitRan then ataxiaBasher_hitRan(hr.againStamps) end -- that swing has run: its cooldowns count from here
  hr.againStamps = nil
  if wait < AGAIN.min then return false end
  S._againT = tempTimer(wait, function()
    S._againT = nil
    if S._hitRun == hr then S._againNow(tonumber(sec)) end
  end)
  return true
end

-- "claw 9001 was added to your balance queue." (trigger 001): our round still waits, so the balance line that we counted from was the swing's before it.
function S.onHitWaits(what)
  local hr = S._hitRun
  if not (S._againT and hr and hr.hit and type(what) == "string" and what ~= "" and S.state == "pulling") then return false end
  if not hr.hit:lower():find(what:lower(), 1, true) then return false end
  pcall(killTimer, S._againT)
  S._againT = nil
  return true
end

function S._againNow(sec)
  local ok, why = S._againWhy(sec)
  local hr = S._hitRun
  local hit, hitWhy, stamps, aim
  if ok then
    hit, hitWhy, stamps, aim = S._hitRunHit()
    if not hit then ok, why = false, hitWhy end
  end
  if ok and not ataxia_setChainAlias then ok, why = false, "no chain alias helper loaded (ataxia/003)" end
  if not ok then
    if hr and S.state == "pulling" and S._hitRunAgainMax() > 0 then S._why("hold", "no second hit: " .. tostring(why), "hit again") end
    return false
  end
  local set, aliasWhy = ataxia_setChainAlias("lvmove", "stand;" .. hit .. ";stand;tumble " .. S.backShort)
  if not set then S._why("hold", "no second hit: it cannot be one alias (" .. tostring(aliasWhy) .. ")", "hit again"); return false end
  sendNoted("cq all", "one more hit before the tumble")
  sendNoted("queue addclear free lvmove", "one more hit before the tumble")
  hr.again, hr.againAt, hr.againStamps, hr.aim = (tonumber(hr.again) or 0) + 1, now(), stamps, aim
  local snap = S.entrySnap and S.entrySnap[S.swarmRoom]
  if type(snap) == "table" and aim and snap.id ~= aim then -- the progress of this trip is measured on the one that is hit
    snap.id, snap.hp = aim, math.floor(((ataxiaTargetPrio and ataxiaTargetPrio.left and ataxiaTargetPrio.left(aim)) or 1) * 100 + 0.5)
  end
  S._noteTumbleSent("tumble ")
  local r = S._retreat
  if r and not r.landedAt and r.from == S.swarmRoom then r.at = now() end -- it waits for one more swing
  armSwarmHold()
  if M._tacticalArm then M._tacticalArm(S.backShort, HOLD_TIMEOUT) end
  S._watchMove(S.backShort, function() return S._tacticalGo(S.backShort) end, "tumble")
  S._decide("hit again", "<indian_red>HIT AND RUN<reset> -- one more swing, then the tumble " .. S.backShort .. " (" .. why .. ")"
    .. (hitWhy and "; " .. tostring(hitWhy) or "") .. ".", "tumble out now")
  return true
end

-- THE TUMBLE BEGAN BEFORE OUR SECOND ENTRY RAN: that entry now waits for the tumble's balance, 8 s, and would swing at nobody and step on from next door.
-- Ran = its own balance line came (S._againArm), or the game did not see the target. Not the queue's "Running queued ... LVMOVE": the old step out has it too.
function S._againLate()
  local hr = S._hitRun
  if not (hr and hr.againAt) or now() - hr.againAt > 2 then return false end
  hr.again, hr.againAt, hr.againStamps = (tonumber(hr.again) or 1) - 1, nil, nil
  sendNoted("cq all", "the second hit came too late: the tumble had begun")
  S._why("note", "the second hit came too late: the tumble had begun", "hit again")
  return true
end

-- WHY THIS ROOM IS FOUGHT HIT AND RUN: true and the sentence (the big hit also gives its size and bar),
-- or false and the context. The press first, then the big hit (S._hitRunApplies, unchanged: the
-- basher's bloodshield reads it alone), then the room rate, a room known to be deadly, then the count rule (2026-12-14). Side-effect-free.
-- Not while we can stay (S._standsIn; at the boss only when the room rate is the one reason): false, why, and "stands". `alarm`: the damage watchdog fires now, so nobody stays.
function S._hitRunWhy(alarm)
  local here = M._roomHasDenizens and M._roomHasDenizens()
  local forced = S.hitRunForced()
  if forced then
    if not here then return false, "no denizen here" end
    return true, forced
  end
  local ok, big, bar, bwhy = S._hitRunApplies()
  -- Under Bravado with no hit that big, S._hitRunApplies gives its own reason (the 10 s clock in this room).
  local on = S._cfg().hitRun ~= false and here
  local rate, rwhy
  if on and not ok then rate, rwhy = S._roomRateHard() end
  -- KNOWN TO BE DEADLY (v4.7.848): the same room rate, by the measured blows of who stands here, before we took them, at every ripple. OURS, the
  -- decision logs of 2026-12-15 to 23, below ripple 50: 5 deaths in 26 rooms of 145% in 10 s and more, none in 61 of 100 to 145% (kb/mechanics/deadly-rooms.md). The room of
  -- 2026-12-23 13:43:23 (201%, ripple 19) was one below the count rule. Not for the boss, and not for the alarm: the ladder has that as before.
  local known, kwhy
  if on and not ok and not rate and not alarm and not S._bossHere() then known, kwhy = S._knownDeadly() end
  local crowd, cwhy
  if on then crowd, cwhy = S._hitRunCountHard() end -- 2026-12-14: the count rule
  if (ok or rate or known) and not alarm then
    local stands, swhy = S._standsIn(nil, nil, rate and not ok and not known)
    if stands then return false, swhy, "stands" end
  end
  if ok then return true, bwhy or ("one attack here took " .. tostring(big) .. " (bar " .. tostring(bar) .. ")"), big, bar end
  if rate then return true, rwhy end
  if known then return true, kwhy, "known" end
  if crowd then return true, cwhy end
  return false, big
end

-- NEXT DOOR: do the hits in `room` still call for the cycle? Read by S._hitRunGoIn.
function S._hitRunStill(room)
  if S.hitRunForced(room) then return true, "the player's hit and run" end
  local last = S._hitRun
  if last and last.room == room and type(last.kinds) == "table" and #last.kinds > 0 then
    -- v4.7.842. A plain way in is a new fight, so it asks for what each new fight asks (85% and cured; the bleeding is checked before,
    -- and S._mayReturn could send a DIAGNOSE that the way in would wait for); never into the room we left DYING FAST. The boss as in there: not when a big hit sent us out.
    local stands, why = S._standsIn(last.kinds, last.count, not last.big)
    if stands and not last.outFirst and S._fitToEscape() then return false, "we stay and fight: " .. why end
  end
  local rate, rwhy = S._roomRateHard(room)
  if rate then return true, rwhy end
  local mem = tonumber(S.HIT_RUN_MEMORY) or 30
  local bar = tonumber(S._cfg().hitRunHit) or 4000
  local big = ataxiaBasher_biggestHitHere and tonumber((ataxiaBasher_biggestHitHere(mem, true)))
  if big and big >= bar then return true, "an attack of " .. big end
  -- One of them in there has hit us that hard this ripple (v4.7.849). Our cycles take 10 s and the visits 1.7 s, and a bloodshield takes a blow whole, so 30 s
  -- without a hard hit say little: the death of 2026-12-24 went in so among three, one round of them 18,458.
  local K, own = M.magiKite, S._hitRun
  for _, k in ipairs(own and own.room == room and type(own.kinds) == "table" and own.kinds or {}) do
    local b, at = nil, nil
    if K and K.knownBlow then b, at = K.knownBlow(k) end
    if tonumber(b) and tonumber(at) == rippleNow() and b >= bar then return true, k .. " in there has hit us for " .. b end
  end
  -- Bravado hides every hit (no `Health lost:` line), so "no longer hard" cannot be read: the room that the explorer fought
  -- in stays a cycle (the death of 2026-12-04, wade 45). MAX_PULLS with no progress still ends it.
  if mnemBravado and M.explore and M.explore.fightingRoom == room then return true, "Bravado: health unknown" end
  -- 2026-12-14: the count rule, by the count in that room when we last stood in it (S.onTick's pulling tick).
  local hr = S._hitRun
  local cbar = S._hitRunCountBar()
  if hr and hr.room == room and cbar > 0 and rippleNow() >= S.hitRunCountFrom()
     and (tonumber(hr.count) or 0) >= cbar then
    return true, tostring(hr.count) .. " denizens there when we left"
  end
  if hr and hr.room == room and type(hr.kinds) == "table" and #hr.kinds > 0 then -- v4.7.848: who stood there when we left
    local boss = false -- not for the boss, as at the start (S._hitRunWhy)
    for _, k in ipairs(hr.kinds) do boss = boss or S._isBoss(k) end
    local known, kwhy
    if not boss then known, kwhy = S._knownDeadly(hr.kinds) end
    if known then return true, kwhy end
  end
  return false, "no attack of " .. bar .. " or more in " .. mem .. " s: the hits are no longer hard"
end

-- THE HIT AND RUN BUTTON (and `mnem swarm hitrun now`). True when the press is on after it.
function S.hitRunToggle()
  ataxiaTemp = ataxiaTemp or {}
  if type(ataxiaTemp.mnemHitRunForce) == "table" then
    ataxiaTemp.mnemHitRunForce = nil
    S._decide("hold", "<grey>HIT AND RUN (the player's) OFF<reset> -- the automatic rules decide from the next step.",
      "hit and run")
    return false
  end
  local function no(why)
    S._decide("hold", "<grey>HIT AND RUN not started<reset>: " .. tostring(why) .. ".", "hit and run")
    return false
  end
  if not S._enabled() then return no(S._enabledWhyNot() or "swarm tactics are not enabled") end
  local cur = M.map and M.map.current
  if cur == nil then return no("no room on the map yet") end
  if not (M._roomHasDenizens and M._roomHasDenizens()) then return no("no denizen here: nothing to hit and run") end
  ataxiaTemp.mnemHitRunForce = { room = cur, ripple = rippleNow(), at = now() }
  S._decide("hit and run", "<indian_red>HIT AND RUN<reset> -- the player pressed it: this room is fought hit and run "
    .. "(hit, step out, one heal, back in) until we leave it. Press again to end it.")
  if S.state ~= "idle" then
    S._echo("<grey>the swarm is " .. tostring(S.state) .. ": the first cycle starts when that is over.")
    return true
  end
  local hp = hpp()
  S._said = nil -- the press gets its refusal said now, not throttled behind an older line
  if S._maybeHitRun(hp) then return true end
  local block = S._hitRunRefusal(hp)
  if block then
    S._echo("<grey>HIT AND RUN waits<reset>: " .. tostring(block) .. " -- it starts when that clears, while we stay here.")
  elseif M.explore and M.explore.moving then
    S._echo("<grey>HIT AND RUN waits<reset>: a move is landing -- the next prompt decides.")
  end
  return true
end

-- A retreat that never left must not read as a landing if the sweep walks on later.
function S._forgetUnlandedRetreat()
  S._noteLanding() -- v4.7.483
  if S._retreat and not S._retreat.landedAt then S._retreat = nil end
end

-- Sent, not landed, and young enough to still be waiting on balance in the queue. A panic tumble
-- can wait out most of a 5.5s tumble balance before "You begin to tumble" arms the move lock.
function S._retreatInFlight()
  local r = S._retreat
  if not r or r.landedAt then return false end
  local cur = M.map and M.map.current
  if cur == nil or cur ~= r.from then return false end
  local since = now() - (tonumber(r.at) or 0)
  return since >= 0 and since < (tonumber(S.TUMBLE_ARM) or 8)
end

-- Where does this exit of the current room lead, if the map knows?
local function exitDest(dirShort)
  local MAP = M.map
  local cur = MAP and MAP.current
  local r = cur and MAP.rooms and MAP.rooms[cur]
  local long = dirShort and MAP.normDir and MAP.normDir(dirShort)
  if not (r and long) then return nil end
  local v = (r.edges and r.edges[long]) or (r.exits and r.exits[long])
  if v == nil or v == 0 or v == true then return nil end
  return v
end
S._exitDest = exitDest -- for S._deadlyRest, above

-- WHO STAYED WHERE THE WALK LEFT (v4.7.814). By id, not by number: a denizen that our hit killed is not left there, and a roamer that
-- stands in the next room never was. While a pull is still in its room each prompt keeps who is there (ataxiaTemp.mnemPullIds: the live
-- list, for a kill with no corpse in our hands names no id); a kill (S.onSlain) and a look at the same id where the walk ended
-- take it out. The landing's list can come some ms before its room: a change under LEFT_SETTLE s old is that, and the one before counts. Kept with the walk: S.reset clears S.peakFollowers, and
-- S.disengage resets before it asks for the door. Called on each prompt and tick (S._checkPursuit).
local LEFT_SETTLE = 0.5
function S._trackLeft()
  local T, cur = ataxiaTemp, M.map and M.map.current
  if mnemRollHide ~= true or not T or cur == nil then return end
  local w = T.mnemWalkedOut
  local here = type(w) == "table" and w.room == cur
  local pulling = S.state == "pulling" and cur == S.swarmRoom
  if not (here or pulling) or not S._roomListFresh() then return end
  if pulling and not (type(T.mnemPullIds) == "table" and T.mnemPullIds.room == cur) then T.mnemPullIds = { room = cur, ids = {} } end
  local own, ids = ataxiaBasher_isOwnDenizen, {}
  for id, name in pairs((ataxia and ataxia.denizensHere) or {}) do
    if type(name) == "string" and not (own and own(name)) and not (ataxiaBasher_isMount and ataxiaBasher_isMount(id)) then
      ids[tostring(id)] = true
    end
  end
  if here and not pulling then
    for k in pairs(ids) do if w.left then w.left[k] = nil end end
    return
  end
  local P, changed = T.mnemPullIds, false
  for k in pairs(ids) do if not P.ids[k] then changed = true end end
  for k in pairs(P.ids) do if not ids[k] then changed = true end end
  if changed then P.prev, P.ids, P.at = P.at and P.ids or nil, ids, now() end
end
-- Who was there when the step out landed: a set of ids, or nil.
function S._pullLeft(from)
  local P = ataxiaTemp and ataxiaTemp.mnemPullIds
  if type(P) ~= "table" or P.room ~= from or not P.at then return nil end
  return (P.prev and now() - P.at < LEFT_SETTLE) and P.prev or P.ids
end
-- `away`: he died in the room that we left (trigger 144), after a plain pull too. A kill that can have called a priest or an assassin into it: the called
-- one has not stayed at any step out (S._allStayed); our next look in there writes the row anew.
function S._leftSlain(id, name, away)
  local T, k = ataxiaTemp, tostring(id)
  if not T then return end
  local P = T.mnemPullIds
  if type(P) == "table" then P.ids[k] = nil; if P.prev then P.prev[k] = nil end end
  if type(T.mnemGazeRoom) == "table" then T.mnemGazeRoom.ids[k] = nil end -- 033 G.behind
  if type(T.mnemWalkedOut) == "table" and T.mnemWalkedOut.left then T.mnemWalkedOut.left[k] = nil end
  if type(T.magiKite) == "table" and T.magiKite.inThere then T.magiKite.inThere.ids[k] = nil end -- 018 K.step
  local calls = away and M.killCallsUncounted and M.killCallsUncounted(name)
  for _, L in ipairs({ T.mnemLeftRooms or false, T.magiKiteRests or false }) do -- 018 keptRests
    for _, r in pairs(type(L) == "table" and L.rooms or {}) do
      if r.ids and r.ids[k] then r.ids[k], r.called = nil, calls and true or r.called end
    end
  end
end

-- Does this door lead back into the room that our walk left, with some of them still in it? "3", or nil; who was there not known: "those".
function S._doorToTheRest(dirShort)
  local w = ataxiaTemp and ataxiaTemp.mnemWalkedOut
  if type(w) ~= "table" or w.from == nil or not (M.map and M.map.current == w.room) or exitDest(dirShort) ~= w.from then return nil end
  if type(w.left) ~= "table" then return "those" end
  local n, here = 0, S._idsListed()
  for id in pairs(w.left) do if not here[id] then n = n + 1 end end -- S._trackLeft does not run with the explorer off, nor before the basher asks
  return n > 0 and tostring(n) or nil
end
-- The ids of the denizens here as a set of texts; empty while the list is not this room's. (S._idsHere: numbers, from whatever list there is.)
function S._idsListed()
  local here = {}
  if S._roomListFresh() then for id in pairs((ataxia and ataxia.denizensHere) or {}) do here[tostring(id)] = true end end
  return here
end

-- HE CAME ALONG, SO THE ROOM BEHIND US IS EMPTY (v4.7.848). Our step out of `room`, from a boss alone (S._bossStepFirst), ended in this room, and he
-- stands here. Every rule that refuses the way back asks here first: the room we fled (S._isUTurn, S._fledDeadly, S._deadlyDoorNo) and the
-- room left alive (S._leftAlive). They were made for a tumble, after which he is still in there. In a room with one door they left us beside him.
function S._cameAlong(room)
  local w = ataxiaTemp and ataxiaTemp.mnemWalkedOut
  if room == nil or type(w) ~= "table" or not w.boss or w.from ~= room or w.ripple ~= rippleNo() then return false end
  if w.room ~= (M.map and M.map.current) or type(w.left) ~= "table" or not S._bossHere() then return false end
  local here = S._idsListed()
  if next(here) == nil then return false end
  for id in pairs(w.left) do if not here[id] then return false end end
  return true
end

-- DOES THE ROOM WE STAND IN HAVE THIS DOOR? (2026-12-14, death 2026-12-10 13:23:06.) The map had recorded our way in
-- wrong (005 MAP._captureSend, fixed in v4.7.669), so the way back was "ne" in a room whose exits were southwest, west
-- and northwest, and the low-health escape sent it seven times in 7.6 s. The exits line of the room outranks our record
-- of a walked edge. True; or false and the sentence. No claim (true) when the room's exits are not known, or were
-- listed under dementia (now, or when this room was recorded): those exits are inventions, and our own steps are the
-- witness (005).
function S._doorListed(dirShort)
  local MAP = M.map
  local cur = MAP and MAP.current
  local r = cur ~= nil and MAP.rooms and MAP.rooms[cur]
  local long = dirShort and MAP and MAP.normDir and MAP.normDir(dirShort)
  if not (r and long and type(r.exits) == "table" and next(r.exits) ~= nil) then return true end
  if r.exits[long] ~= nil or (MAP.drActive and MAP.drActive()) then return true end
  -- Recorded under dementia (a dead-reckoned room key, 005 MAP.drHereKey) and then cured: the list is still invented.
  if type(cur) == "string" and cur:find("^dr:") then return true end
  local list = {}
  for d in pairs(r.exits) do list[#list + 1] = d end
  table.sort(list)
  return false, "this room has no exit " .. long .. " (it has " .. table.concat(list, ", ") .. ")"
end

local function legEscapeWalled(dir)
  local map = M.map
  local long = map and map.normDir and map.normDir(dir) or dir
  local wall = map and S._wallStands(map.current)
  if wall == true or wall == long or wall == dir then return true, "our icewall blocks this door" end
  local dest = exitDest(dir)
  local opposite = map and map.OPPOSITE and map.OPPOSITE[long]
  local other = S._wallStands(dest)
  if other and (other == true or (opposite and (other == opposite
      or (map.normDir and map.normDir(other) == opposite)))) then
    return true, "our icewall blocks the destination's door"
  end
  return false, "no own icewall on this edge"
end
S._wallOnDoor = legEscapeWalled -- a wall of ours on this door, on either side (S.moveVerb, 018 K.backVerb)

-- The game refused our jump a moment ago (its line), and our wall stands on this door: no way through for now. Not on ice:
-- there the move is a tumble, and that crosses the wall (S._icyHere). Read by S._backDir and S._panicDir.
local WALL_SHUT = "our icewall stands on the way back, and we cannot leap it now"
local function wallShut(dirShort)
  if S._icyHere(M.map and M.map.current) or not (legRefusalActive() or S._jumpRefused()) then return false end
  return (legEscapeWalled(dirShort))
end

local function legEscapeWhyNot(w)
  if w.escape == false or S.state == "reenter" then return "the refused move is a re-entry, not an escape" end
  local cur = M.map and M.map.current
  if S.swarmRoom and cur ~= S.swarmRoom and (exitDest(w.dir) == S.swarmRoom
      or (cur == S.funnelRoom and w.dir == S.fwdShort)) then
    return "the refused move goes back toward the swarm"
  end
  return nil
end

-- GOING BACK INTO THE ROOM WE JUST FLED (v4.7.370). The death log's disengage, 0.4s after a
-- retreat landed, went straight back through the door we had come in by -- the swarm followed
-- both ways and two groups became one. The user's rule for going back: "if we are cured and
-- roughly 85 percent health we should return" -- and not otherwise.
-- A HEAL BAR THAT HIDDEN HEALTH CANNOT PROVE (2026-12-04). While recklessness hides our health
-- (basher/018), the estimate rests at the sip floor (80%) when no heal line comes: the server is not
-- sipping, so real health is at least its sip line, and no wait can prove more. A bar of 85% or 95%
-- then waited out RECOVER_MAX (60 s) and landed anyway, with no proof at all. While the floor holds,
-- a bar above its line is that line; a line too low to go back in on leaves the bar, and the old wait
-- and cap apply. One owner for that rule: ataxia_hiddenHealBar (basher/018), which 008 also reads.
local function healBar(bar)
  if not ataxia_hiddenHealBar then return bar end
  return tonumber((ataxia_hiddenHealBar(bar))) or bar
end
S._healBar = healBar -- for the tests

-- TWO GATES (review 2026-12-11). S._fitToEscape: returnAt through healBar and cured, NO bleed, no side
-- effect. It answers "may we flee this way / fight on as usual": the U-turn rule of every escape
-- (S._spendExemption, S._maybeHitRun, S._retreatBlock), the kite's mid-fight end, the basher's
-- shield-safe stand. An escape never waits on a bleed. S._mayReturn: the same AND the bleed hold
-- (008 M._bleedHold, stateful: it runs the stall watch), for a decision to GO BACK IN or MOVE ON from
-- a quiet room only (re-entry, the lock and ESCAPE returns, the empty-room and landing recoveries).
function S._fitToEscape()
  local s = S._cfg()
  return hpp() >= healBar(tonumber(s.returnAt) or 85) and not S._afflicted()
end

-- A quiet room only (above). The bleed hold is asked first, so its watch sees every such check.
function S._mayReturn()
  local bleedHold = M._bleedHold and M._bleedHold(S._echo)
  local fit = S._fitToEscape()
  if not fit and not bleedHold then S._askHidden("going back in or moving on", tonumber(S._cfg().returnAt) or 85) end
  if not fit or bleedHold then return false end
  return not S._manaWaits("the way back in") -- v4.7.849
end

-- S._fitToEscape at a U-turn refusal: the same answer, and a DIAGNOSE when the hidden count alone refuses it.
function S._fitOrAsk(decision)
  if S._fitToEscape() then return true end
  S._askHidden(decision, tonumber(S._cfg().returnAt) or 85)
  return false
end

-- THE HIDDEN COUNT ALONE HOLDS A DECISION (2026-12-16). In 88 of the 105 "healing: waiting on unknown(N)" rows of
-- our decision logs the hidden count was the only thing that held us (OURS, UNCHECKED), and the count was mostly
-- phantoms: 24 shown, 4 real (004 and 022_Hidden_Afflictions). When it is the only hold of going back in, moving on
-- from a quiet room, the end of a recovery or a U-turn escape, one DIAGNOSE asks the game instead of waiting; its
-- answer sets the count (022 ataxia_diagnoseAnswer, or the full list), and the next tick decides on it. This is the
-- basher's rule "DIAGNOSE only when the answer can change a decision" (basher/001 ataxiaBasher_diagnoseWorth) for
-- these decisions: no blanket "at 3+" (that would be about 165 a day, 74% of DIAGNOSEs finding nothing hidden, OURS).
-- The send needs balance and equilibrium and is refused while paralysed (HELP 4.1 "DIAG - bal/eq"; 287 + 40 refusals
-- after our sends, OURS), costs 0.85 s of equilibrium (OURS, kb/mechanics/balance-and-queueing.md), never goes while
-- the queue is owned (ataxiaBasher_queueOwnedWhy: an escape, a stand, a shield), and at most one per
-- S.HIDDEN_DIAG_GAP s counting every DIAGNOSE of the swarm and the basher. Each send and each new hold is a row.
S.HIDDEN_DIAG_GAP = 10

-- The hidden count when it is the only affliction that holds us and our health meets `bar` (through healBar), else nil.
function S._hiddenOnly(bar)
  local affs = S._blockingAffs()
  if #affs ~= 1 then return nil end
  local n = tonumber(tostring(affs[1]):match("^unknown%((%d+)%)$"))
  if not n or n <= 0 then return nil end
  if hpp() < healBar(tonumber(bar) or 85) then return nil end
  return n
end

local function hiddenRow(action, why)
  if ataxia_decision then ataxia_decision("diagnose", action, why) end
end

-- Does the tower's automation own the decision? The explorer's swarm (S._enabled), or the basher in the tower. Played
-- by hand, the decision is the player's, and no DIAGNOSE goes: S._handLatchCheck asks S._mayReturn on every prompt
-- with the explorer off (review 2026-12-16).
function S._hiddenOwner()
  if S._enabled() then return true end
  return ataxiaBasher ~= nil and ataxiaBasher.enabled == true and ataxiaBasher.inMnemosyne == true
end

-- THE RECOVERY'S HOLD IS NO QUEUED CHAIN (v4.7.844). S._armRecoverHold keeps ataxiaTemp.swarmHold up on every recovery tick, to
-- keep attacks off; the queue rule read that flag as "a pull chain is queued" and held the DIAGNOSE that the recovery itself
-- waited for. OURS, 2026-12-23: 17:13:35 and 17:17:08, 100% health and mana, 36 and 53 s until an import and RECOVER_MAX (60 s)
-- ended them; 12 waits of 17 s or more in the decision logs since 2026-12-19, 8 ended by the cap. True: we recover, no move of ours waits in the queue (its
-- watch), and a hover is up (its `fly` waits in the queue until then).
function S._recoverHoldOnly()
  if S.state ~= "recovering" or S._moveWatch then return false end
  return not S.flying or (S.flightConfirmed or S._gmcpFlying()) and true or false
end

-- One DIAGNOSE when the hidden count alone holds `decision` (health measured against `bar`). True when it sent;
-- else false and why not (nil when the hidden count is not the only hold). Its stamps are session state (ataxiaTemp):
-- ataxia.mnemosyne.swarm is saved. `owned`: the caller's own automation waits (the restart after a death, 023: explorer and basher are off then).
function S._askHidden(decision, bar, owned)
  if not (owned or S._hiddenOwner()) then return false, "played by hand: neither the explorer nor the basher runs in the tower" end
  local n = S._hiddenOnly(bar)
  if not n then return false, nil end
  local head = string.format("only %d hidden afflictions hold %s", n, tostring(decision))
  local why, key
  local t = now()
  ataxiaTemp = ataxiaTemp or {}
  local T = ataxiaTemp
  local last = math.max(tonumber(T.swarmHiddenDiagAt) or -math.huge, tonumber(S._diagAt) or -math.huge,
    tonumber(ataxiaTemp and ataxiaTemp.diagAskedAt) or -math.huge)
  if S.moveLocked() then why = "a tumble is in flight"
  elseif M.roomLava and M.roomLava() then why = "lava owns the queue"
  else
    why = ataxiaBasher_queueOwnedWhy and ataxiaBasher_queueOwnedWhy(S._recoverHoldOnly())
    if not why then
      local a = ataxia and ataxia.afflictions or {}
      local v = ataxia and ataxia.vitals or {}
      if a.paralysis then why = "paralysed: the game refuses DIAGNOSE"
      elseif not v.bal then why = "no balance (DIAGNOSE needs it)"
      elseif not v.eq then why = "no equilibrium (DIAGNOSE needs it)"
      elseif t - last >= 0 and t - last < S.HIDDEN_DIAG_GAP then
        why, key = string.format("a DIAGNOSE went out %.1f s ago (one per %d s)", t - last, S.HIDDEN_DIAG_GAP), "gap"
      end
    end
  end
  if why then
    -- One row per reason while it holds, not one per tick (the gap's reason names its seconds: one key for it). Each reason has its own stamp: with
    -- one for all, two reasons that take turns (balance, equilibrium) wrote a row each time.
    key = key or why
    local held = type(T.swarmHiddenHeld) == "table" and T.swarmHiddenHeld or {}
    local since = tonumber(held[key]) and t - held[key]
    if not since or since < 0 or since >= S.HIDDEN_DIAG_GAP then
      held[key], T.swarmHiddenHeld = t, held
      hiddenRow("hold", head .. ", but " .. why)
    end
    return false, why
  end
  send("diagnose")
  S._diagAt = t
  T.swarmHiddenDiagAt, T.swarmHiddenHeld = t, nil
  T.diagAskedAt = t -- the basher's gap (basher/001): one answer serves both
  hiddenRow("sent diagnose", head .. ": the answer decides it")
  return true
end

-- " and bleeding N" while the bleed hold holds (pure, 008 M._bleeding), for the "not going back in" lines.
function S._bleedWords()
  if not M._bleeding then return "" end
  local bleed, over, released = M._bleeding()
  if over and not released then return " and bleeding " .. bleed end
  return ""
end

-- Healed enough to end a recovery: its target (the return bar for a lock retreat or an ESCAPE, else
-- recoverAt), through healBar, cured by our own tracking, and the shared bleed hold released.
function S._recoverHealed()
  local s = S._cfg()
  local bleedHold = M._bleedHold and M._bleedHold(S._echo)
  if not (hpp() >= healBar(tonumber(S.recoverTarget) or tonumber(s.recoverAt) or 95) and not S._afflicted() and not bleedHold) then return false end
  -- v4.7.849: and the mana that S._mayReturn wants. A hover that began at 47% mana beside a corrupted priest landed beside him with 47% (health was full),
  -- and a way back in was dropped because that gate said no in the same tick. With the bound of 032, and RECOVER_MAX.
  if S._manaWaits("the recovery") then return false end
  return true
end
-- THE END OF A RECOVERY DOES NOT WAIT FOR ITS CLOCK (2026-12-24). The tick looks every RECOVER_TICK (2 s), and a landing took a median 3.1 s from the moment
-- at which we were fit: 593 s in 141 recoveries (OURS, 12 records of 2026-12-21 to -24). So: the first vitals that show us fit wake the tick
-- (S._recoverWake), a DIAGNOSE that was answered in this recovery is the confirmation (S._recoverConfirmed), and the answer to a new one wakes the tick too.
S.CONFIRM_FRESH = 10 -- s: an answer of this recovery that is not older confirms it
S.SKY_WAIT = 4       -- s: a landing that waits for balance or equilibrium holds the recovery (S._landWaits) or the sweep (S.onTick)

-- S._recoverHealed as a look: nothing is said and no wait starts. (The mana wait's own clock can move on, 032 P.waits.) The tick decides.
function S._recoverFit()
  local s = S._cfg()
  if hpp() < healBar(tonumber(S.recoverTarget) or tonumber(s.recoverAt) or 95) or S._afflicted() then return false end
  if M._bleeding then
    local _, over, released = M._bleeding()
    if over and not released then return false end
  end
  local P = M.priest
  return not (P and P.waits and P.waits(true))
end

-- LAND NEEDS BALANCE AND EQUILIBRIUM (review, 2026-12-24), and the confirming DIAGNOSE has just taken the equilibrium (0.85 s, OURS). The game refuses a
-- LAND before that and queues it, so an end of the hover that does not wait does its next things in the sky: the way back in sends `cq all`, which deletes the
-- queued LAND, and the sweep reads the sky as an empty room and walks on. So the hover goes on until both are back, SKY_WAIT s at the most. It costs
-- nothing: the LAND would wait for the same equilibrium. nil (no vitals yet) is no reason to wait.
function S._landWaits()
  if not S.flying then return false end
  local v, t = ataxia and ataxia.vitals or {}, now()
  local what = v.eq == false and "equilibrium" or v.bal == false and "balance" or nil
  if not what then return false end
  ataxiaTemp = ataxiaTemp or {}
  local w = ataxiaTemp.landWait
  if not w or w.of ~= S.recoverStarted or t < w.at or t - w.last > 1 then -- not looked at for 1 s: an earlier wait, which an affliction ended
    w = { of = S.recoverStarted, at = t, last = t }
    ataxiaTemp.landWait = w
    S._why("hover", "ready to land, but no " .. what .. ": the LAND waits for it")
  end
  w.last = t
  if t - w.at >= S.SKY_WAIT or t - (tonumber(S.recoverStarted) or 0) > RECOVER_MAX + S.SKY_WAIT then return false end
  S._armRecoverHold()
  if M._scheduleTick then M._scheduleTick(0.25) end
  return true
end

-- Did the game answer a DIAGNOSE in this recovery, not long ago? Its answer set the hidden count (022), so our table and the count together say what it said.
-- ONLY AN ANSWER FROM WHERE WE REST (review, 2026-12-24): a recovery starts when the tumble or the FLY goes out, and the blows of the seconds before we are
-- away can bring an affliction that our table missed. So not one from before we came into this room, from before the tumble ended, or from before we were up.
function S._recoverConfirmed()
  local T, t = ataxiaTemp or {}, now()
  local at, from = tonumber(T.diagAnswerAt), tonumber(S.recoverStarted)
  if not (at and from) or t < at or t - at > S.CONFIRM_FRESH then return false end
  if not S.recoverGround then
    local line = tonumber(S.flightUpAt)
    local up = (line and line >= from) and line or tonumber(S.hoverSeenUpAt)
    if not up then return false end
    from = math.max(from, up)
  end
  local demented = M.map and M.map.drActive and M.map.drActive() -- it invents a new room number at each look (005), so the stamp of the room says nothing
  return at >= math.max(from, not demented and tonumber(T.mnemRoomEnteredAt) or 0, tonumber(S.tumbleResolvedAt) or 0)
end

-- Bring the recovery's tick forward when we are fit. Not while the confirming DIAGNOSE is on its way: its answer calls here (`answered`), and
-- the 2 s of the tick stay as the backstop. At most twice a second.
function S._recoverWake(answered)
  if S.state ~= "recovering" or not S._enabled() or not M._scheduleTick or not S._recoverFit() then return false end
  ataxiaTemp = ataxiaTemp or {}
  local T, t = ataxiaTemp, now()
  if not answered then
    local asked = S.recoverDiagnosed and tonumber(T.recoverAskAt)
    if asked and t >= asked and t - asked < RECOVER_TICK and (tonumber(T.diagAnswerAt) or -math.huge) < asked then return false end
    if T.recoverWokeAt and t >= T.recoverWokeAt and t - T.recoverWokeAt < 0.5 then return false end
  end
  if M._lookOnItsWay and M._lookOnItsWay() then return false end -- as M._holdOnVitals (008)
  T.recoverWokeAt = t
  M._scheduleTick(0.05)
  return true
end

-- The answer to a DIAGNOSE is in, and the table with it (022 ataxia_diagnoseAnswer; also "You are in perfect health.").
function S.onDiagnoseAnswer()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.diagAnswerAt = now()
  return S._recoverWake(true)
end

-- Healed to the bar in a recovery with nobody here: the DYING FAST alarm is about the fight that we left, and no escape waits for the equilibrium.
-- It held the last DIAGNOSE of 21 of 141 recoveries for 89 s in all (OURS, the same records). An alarm that is real now is stamped again (S._noteRate).
function S._alarmOver()
  if S.state ~= "recovering" or (M._roomHasDenizens and M._roomHasDenizens()) or (M.roomLava and M.roomLava()) then return false end
  return hpp() >= healBar(tonumber(S.recoverTarget) or tonumber(S._cfg().recoverAt) or 95)
end

-- Do we wait for mana before we go where a corrupted priest can be (032 P.waits)? Says it once.
function S._manaWaits(what)
  local P = M.priest
  if not (P and P.waits) then return false end
  local waits, mana, bar = P.waits()
  if not waits then return false end
  S._sayOnce("priestmana", "<grey>not yet<reset> (" .. what .. ") -- mana " .. mana .. "%, and under half a corrupted priest kills at once: to " .. bar .. "% first.", "hold", "back in")
  return true
end
-- " and mana 54% of 60%", for a refusal that only the mana gave.
function S._manaWords()
  local P = M.priest
  if not (P and P.waits) then return "" end
  local waits, mana, bar = P.waits(true)
  return waits and " and mana " .. mana .. "% of " .. bar .. "%" or ""
end

-- The game's number of the room we stand in. The map's key is another one under dementia ("dr:2,1"), and the hit
-- record (basher/001) is keyed by this number, so S._fled keeps both (2026-12-14 review).
function S._roomNum()
  return gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num
end

function S._isUTurn(dirShort)
  local f = S._fled
  if not (f and f.room) then return false end
  if (now() - (tonumber(f.at) or 0)) >= (tonumber(S.FLED_MEMORY) or 30) then return false end
  local dest = exitDest(dirShort)
  return dest ~= nil and dest == f.room and not S._cameAlong(dest)
end

-- One fire tick of a Blazing or Volcanic ripple: the largest of this ripple (S.noteRoomHit), else 5% of our maximum; 0 without the affix.
-- Volcanic (Season 3, ripple 50+) prints Blazing's line every 5 s, about 6% of our live maximum (OURS, 72 ticks, 2 ripples, 2026-12-22).
function S._infernoTick()
  if not (M.runHasAffix and (M.runHasAffix("Blazing") or M.runHasAffix("Volcanic"))) then return 0 end
  local seen = ataxiaTemp and ataxiaTemp.mnemInfernoTick
  local max = tonumber(ataxia and ataxia.vitals and ataxia.vitals.maxhp) or 0
  return (type(seen) == "table" and seen.ripple == rippleNow() and tonumber(seen.amount)) or math.ceil(max * 0.05)
end

-- THE ROOM WE FLED KILLS US TOO (2026-12-14, death 2026-12-11_101622). A lethal hit here opens the U-turn (v4.7.514),
-- because "the room we fled is not certain death; this one is". At 10:16:18.487 that was false: 2717 health, and the
-- fled room's two elementals had hit for 2337, with a Blazing tick of 712 on the way in (19.268). Back in, they did 4058
-- of the last 6676 damage. So the fled room is deadly when its biggest attack of the last LETHAL_HIT_MEMORY seconds, plus
-- one fire tick in a Blazing ripple, is at least our health (minus the numbness debt). The tick is the largest of this
-- ripple (S.noteRoomHit), else 5% of our maximum (712 of about 15,400 in that log).
-- Read by S._backDir and S._exitRank (another door goes first) and by S._fledRefuses (no other door). True, the sentence and
-- that biggest attack, or false and why not; no record of a hit in there is "not deadly", as before. Side-effect-free.
function S._fledDeadly(room)
  local f = S._fled
  if room == nil or not f or f.room ~= room
     or (now() - (tonumber(f.at) or 0)) >= (tonumber(S.FLED_MEMORY) or 30) then
    return false, "not the room we just fled"
  end
  if S._cameAlong(room) then return false, "all whom we left in there came along" end
  if not ataxiaBasher_biggestHitIn then return false, "no hit record loaded" end
  local big, why = ataxiaBasher_biggestHitIn(f.num or room, tonumber(S.LETHAL_HIT_MEMORY) or 30)
  if not big then return false, why end
  local hp = (ataxiaBasher_safeHp and ataxiaBasher_safeHp()) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.hp)
  if not hp or hp <= 0 then return false, "health unknown" end
  local tick = S._infernoTick()
  if big + tick < hp then return false, "its biggest attack (" .. big .. ") leaves us standing" end
  return true, "one attack in there took " .. big .. (tick > 0 and (" and the fire takes " .. tick) or "")
    .. ", and we have " .. hp, big
end

-- THE FLED ROOM IS THE ONLY DOOR, AND IT KILLS US TOO: MAY WE STAY? (2026-12-14 review.) Staying is right only when a last
-- stand can really protect us here (ataxiaBasher_lastStandCannot, basher/001). With a shield breaker here, a shield-passing
-- denizen, Bravado or a stand that gave up, the refusal left "attack" and no move at 2717 health, against 9000 here and
-- 2800 there. Then both rooms are compared, and we go where the biggest attack is the smaller one (the fire of a Blazing
-- ripple burns in both). Returns the reason to stay, or nil.
function S._fledRefuses(dirShort)
  local deadly, why, there = S._fledDeadly(exitDest(dirShort))
  if not deadly then return nil end
  local cannot = not ataxiaBasher_lastStandCannot and "no last stand loaded" or nil
  if ataxiaBasher_lastStandCannot then cannot = ataxiaBasher_lastStandCannot(hppFresh()) end
  if not cannot then return why .. "; the last stand holds here" end
  local here = ataxiaBasher_biggestHitHere and ataxiaBasher_biggestHitHere(tonumber(S.LETHAL_HIT_MEMORY) or 30)
  here = tonumber(here)
  if here and there < here then return nil end
  return why .. "; no last stand (" .. cannot .. "), and this room hits no harder (" .. tostring(here or "no hit yet") .. ")"
end

-- PREY (v4.7.486). The affix: "All denizens are trackers and will chase should you flee." From a
-- death (2026-11-10): both tash'la followed our leap inside 0.6s, into a room whose blood pool
-- (Sanguine Restoration) then healed them twice. A ground retreat cost a balance and two seconds of
-- held attacks and shook no one. Roll Hide and Terror of the Skies shed pursuers, so they still go.
-- The affix name is matched whole: `M.hasAffix` matches a substring.
-- Maklak's Promise cancels it too, but only through OUR wall: S._escapeWall and S._hitRunShedBy answer
-- for one way out, and the callers ask them (v4.7.581, user: "Prey is canceled out by specific boons
-- like roll hide, maklak's promise, etc.").
function S._preyTracks()
  if S._shedsPursuers() then return false end
  return S._preyAffix()
end

-- Does this RIPPLE have the affix, whatever boons we hold? The registry (017) knows, with telemetry on or off. An
-- affix ends with its ripple (M.affixesOver, v4.7.597), so the run's history is no answer here.
function S._preyAffix()
  return M.runHasAffix ~= nil and M.runHasAffix("Prey")
end

-- MAY THIS ESCAPE PUT A MAKLAK WALL BEHIND IT (v4.7.581)? Only through the validated way back: the wall
-- goes on that door (`point <bracers> <back>`) and we leap it, as the hit and run does (S._escapeCmds).
-- A leap is refused on one broken leg, and this code takes a tumble for stopped by a wall, so a leg out means no. The log says it
-- is not stopped (S._icyHere has the proof); changed on ice only so far (kb/mechanics/walls-and-jumps.md, "Open").
-- Side-effect-free. True, or false and why not (nil when we do not hold the boon).
function S._escapeWall(dirShort)
  if mnemMaklaksPromise ~= true then return false end
  if not S._maklakWalls() then return false, "a boss walks through the wall" end
  if S._oneLegOut() then return false, "a broken leg cannot leap the wall" end
  if S._hamstrung() then return false, "hamstrung: no leap over the wall" end
  local back, long = S._backDir()
  if not back or (dirShort and dirShort ~= back) then return false, "no checked way back to wall" end
  local cur = M.map and M.map.current
  local walled = cur and S.wallRaised and S.wallRaised[cur]
  if walled then
    if walled == true or walled == long then return true end
    return false, "our wall stands on another door"
  end
  if not S._maklakWallable() then return false, "no wall here (ice, or the icewall or its bracers are off)" end
  return true
end

-- A LAST STAND'S SHIELD OWNS THE MOMENT (2026-11-30, the Dyissan death). Once the basher's last stand
-- has queued `touch shield` (basher/001 ataxiaBasher_lastStand, after `cq all`) and the shield is not
-- up yet, no move of ours may start: every one opens with `cq all` (S.reset, the panic, the hover) and
-- deletes the shield, as the panic tumble did at 10:08:28.75. The panic refuses on the same flags
-- (S.panicTumbleReady). Read from the flags only (no call into lastStandHolding: it asks
-- S._escapeRouteReady back, and it ends stands; ataxiaBasher_lastStandLive only reads the flags and
-- the clock); the basher's round ends a stand that is over. Returns the reason or nil.
function S._standOwnsMove()
  local T = ataxiaTemp
  if not (T and T.lastStandAt) then return nil end
  -- Only a live stand (basher/001 ataxiaBasher_lastStandLive, 2026-12-03): the field outlives a death
  -- and a basher switched off, and a stale one held every DIAGNOSE and blocked every retreat.
  if ataxiaBasher_lastStandLive and not ataxiaBasher_lastStandLive() then return nil end
  if ataxia and ataxia.defences and ataxia.defences.shield then return nil end
  return "a last stand's shield is queued and not up: the shield owns this moment"
end

-- Why a GROUND retreat must not start right now, or nil. Side-effect-free, so the callers ask
-- before they tear anything down (the v4.7.314 rule). The hover is not a ground retreat, but a
-- queued last-stand shield blocks it too (its `cq all` would delete the shield).
function S._retreatBlock(dirShort)
  local stand = S._standOwnsMove()
  if stand then return stand end
  -- 2026-12-07: ABOVE the hover's answer, so the bound holds outdoors too (S._escapeBoundWhy).
  local stalled = S._escapeBoundWhy()
  if stalled then return stalled end
  if not S._indoors() and S._canHover(true) then return nil end
  if not dirShort and S._skyDoor and S._skyDoor(true) then return nil end -- the way to the open sky is no ground retreat (034)
  local followed, fwhy = S._pursued()
  local unused, restWhy = S._tumbleUnused(), nil
  if unused then
    local out = dirShort or S._backDir() or S._leftAliveSwapDoor() or S._escapeLastResort()
    local open, rwhy = S._tumbleUnused(out)
    if not open and (dirShort or not S._clearedDoor(out)) then unused, restWhy = false, rwhy end -- else S._beginEscape takes the cleared door
  end
  local lone = not unused and S._loneFollower() -- v4.7.833
  if lone then return lone .. " -- fighting here" end
  -- A deadly room is left even so (v4.7.833), after a lethal hit and at low health too (S._pursuedLift); a summoner takes us back, so it still refuses.
  if followed and not unused and (S._summonerHere() or not S._pursuedLift()) then return restWhy or (fwhy .. " -- fighting here") end
  if S._preyTracks() then -- v4.7.486
    local wall, wallNo = S._escapeWall(dirShort) -- v4.7.581
    if not wall then
      return "Prey -- every denizen tracks a retreat, so we fight here"
        .. (wallNo and (" (Maklak's Promise: " .. wallNo .. ")") or "")
    end
  end
  if S._spentRefuses() then return "we already left one room -- what is in this one we kill" end -- v4.7.482
  if restWhy and S._retreatSpent() and S._spentExemption() == "shed" then return restWhy end
  local dir = dirShort or S._backDir() or S._leftAliveSwapDoor() or S._escapeLastResort()
  local rest = S._deadlyRest(dir) -- v4.7.833
  if rest and (dirShort or not S._clearedDoor(dir)) then return S._deadlyDoorNo(dir) end -- else S._beginEscape takes the cleared door
  if S._newlyOut() then
    if not dir then return "no route out" end -- said here: after it the callers reset the tactic (`cq all`), and nothing would leave
    local shield = S._shieldFirst()
    if shield then return shield end
  end
  if dir and S._isUTurn(dir) and not S._fitOrAsk("an escape back into the room we fled") then
    if not S._lethalHit() then -- v4.7.514
      return "the only way out is back into the room we just fled (going back needs "
        .. (tonumber(S._cfg().returnAt) or 85) .. "% and cured)"
    end
    local stay = S._fledRefuses(dir) -- 2026-12-14: the lethal hit does not open a room that kills us too
    if stay then return "the only way out is back into the room we just fled: " .. stay end
  end
  return nil
end

-- ICE (v4.7.370, user: "With ice, try tumbling instead"). A slip -- mounted or on foot -- proves
-- the room we are standing in is icy (the slip happens as we try to LEAVE, so MAP.current is
-- still that room; the room description is not used, because gmcp and the text can arrive in
-- either order). From then on, for this ripple, a tactical move out of it is a TUMBLE.
S.icyRooms = S.icyRooms or {}

-- IS THIS ROOM ICY? THE ONE READER (2026-12-14, the death at 10:29:18). A slip was our only evidence, so the
-- FIRST jump out of each room was always a leap, and the hit and run put Maklak's wall on the door first:
-- then every re-send was a leap over our own wall, and 15 of 15 slipped. The Tundral affix says it before the
-- first room ("All locations shall labour beneath undying frost."; WADE STATUS comes about 0.6 s before the
-- first step of each ripple): in our four death logs of Tundral ripples 207 of 207 room looks read "The
-- ground is slick with ice.", and no other ripple has one (kb/mechanics/mnemosyne-affixes.md, "Tundral").
-- Only the entry pool ("Crystalline waters") has no ice, and no tactical move starts there. With the affix
-- not known (Mudlet restarted in the ripple, before a WADE STATUS) the slip is still the evidence.
-- ICE COMES BEFORE OUR OWN WALL: A TUMBLE CROSSES AN ICEWALL (OURS, 2026-12-07_132043: 13:18:36.751 "An icewall is here,
-- blocking passage to the southwest.", 13:18:43.376 "You begin to tumble agilely to the southwest.", 43.385 "You tumble
-- out of the room.", and the room behind shows the same wall to the northeast; kb/mechanics/walls-and-jumps.md). We
-- believed it did not, so on ice S.moveVerb answered "leap" for a walled door for ever: 15 of 15 slipped. Now the first
-- slip is the last leap out of a room, wall or not: S.moveVerb, S._escapeCmds and S._beginReenter ask this first.
function S._icyHere(room)
  if room == nil then return false end
  if S.icyRooms and S.icyRooms[room] then return true end
  return M.runHasAffix ~= nil and M.runHasAffix("Tundral") == true
end

function S.noteIce(room)
  if room == nil then return end
  if not S.icyRooms[room] then
    S.icyRooms[room] = true
    S._echo("<grey>icy room -- tactical moves out of it tumble from now on.")
  end
end

-- ENTANGLED (v4.7.370, user: "retry the command when we are free"). "You are too tangled up to
-- do that." -- the tactical move we queued was refused. The old path waited out the move timeout
-- and re-sent into the same refusal, spending the retries on nothing; the death log lost a pull
-- and later an escape exactly that way. Now the refusal parks the move, and the first prompt on
-- which we are no longer bound re-sends it -- if we are still where it was meant to leave from.
function S.onMoveRefusedBound(why)
  if S._pendingFree then return end -- the rest of the same refused chain (point + leap)
  local cur = M.map and M.map.current
  local dir
  if S.state == "pulling" and cur and cur == S.swarmRoom then dir = S.backShort
  elseif S.state == "reenter" and cur and cur == S.funnelRoom then dir = S.fwdShort end
  if not dir then return end
  -- FROM THE SADDLE, BOTH LEGS OUT, OUR WALL ON THE DOOR (review 2026-12-21): S.moveVerb answers the mountjump again, and each refusal
  -- sent one more on the next prompt, without end. The line can be the STAND's, so the move goes once more; the second
  -- refusal in this room ends the tactic, and the door is shut until a leg mends (S._backDir). Else the re-send is a tumble.
  -- Only the leg line counts (trigger 345 names it): a tumble that a second web refused goes again when we are free.
  local legs, w = why == "both legs broken" and S._legsOut(), S._moveWatch
  if legs and w and w.room == cur and w.legsParked then
    ataxiaTemp.swarmLegRefusedAt = now()
    S._moveCannotGo(w, "the game refused the " .. tostring(w.verb or "move") .. " twice on two hurt legs")
    S._decide("hold", w.lost .. " -- not a third time.", "move")
    return
  end
  -- A web's refusal between two leg refusals does not start the count again (review 2026-12-21).
  legs = legs or (w and w.room == cur and w.legsParked)
  S._pendingFree = { dir = dir, room = cur, at = now(), legs = legs or nil }
  if M._disarmMove then M._disarmMove() end -- no timeout-driven re-send into the same refusal
  S._decide("resend move", "<indian_red>move refused -- " .. (why or "entangled") .. "<reset>; re-sending <cyan>" .. dir
    .. "<reset> the moment we can move.")
end

function S._resendWhenFree()
  local p = S._pendingFree
  if not p then return end
  if (now() - (tonumber(p.at) or 0)) > (tonumber(S.BOUND_PENDING) or 12) then
    S._pendingFree = nil -- S._endUncarried, next on this prompt, ends the tactic that waited for it
    return
  end
  if S._bound() then return end -- legs do not wait (v4.7.513): _tacticalGo tumbles on bad legs
  S._pendingFree = nil
  local cur = M.map and M.map.current
  if cur ~= p.room then return end -- the move happened some other way
  if S.state ~= "pulling" and S.state ~= "reenter" then return end
  S._tacticalGo(p.dir, "<green>free again<reset> -- re-sending the move")
  if p.legs and S._moveWatch then S._moveWatch.legsParked = true end
end

-- OUR OWN WAITING MOVE IS NOT THE WAY WE CAME (v4.7.594, the nascent vampires, 2026-12-03). Every move
-- of ours writes `explore.fromRoom` = the room we stand in when it is SENT (M._tacticalArm), so while a
-- pull waited for balance the way back was gone: 21 of 24 emergencies in seven sessions said "NO
-- VALIDATED ROUTE" with a pull under way, and four of them took an unexplored door. The map knows how we
-- came in (M._inbound, v4.7.262; the lava code always asked it). Not a door that our own wall closes while
-- a leg is out (no leap; the tumble is not used there yet, kb/mechanics/walls-and-jumps.md "Open"): then the last resort picks, as before.
-- AN ANCHOR THAT IS NOT NEXT DOOR (2026-12-21). A forced move (fear, a drag) arms nothing, so the sweep's anchor still names the room
-- before the last one: at 09:48 that day fear ran us 65961 -> 69193, the anchor said 65367, and the pull was refused for good in a room
-- with a door back (OURS, one case). Then the map's own record of the arrival is asked once (M._inbound), and every check below runs on it.
-- NOT INTO A ROOM THAT WE KNOW IS HELD: a sweep clears a room before it leaves; a forced move does not. The denizen we fought in 65961 was
-- still there. That refusal is for now (backLeftAliveRoom): the callers do not latch it.
-- Returns back (short), back (long), forward (short), the room behind that door.
function S._backDir()
  local MAP = M.map
  local e = M.explore
  if ataxiaTemp then
    ataxiaTemp.backLeftAliveRoom, ataxiaTemp.backNoDoor, ataxiaTemp.backHeld, ataxiaTemp.backWallShut = nil, nil, nil, nil
  end
  if not (MAP and e and e.fromRoom and e.fromDir and MAP.current) then return nil end
  local from, dir = e.fromRoom, e.fromDir
  local waiting = from == MAP.current
  if waiting then
    if M._inbound then from, dir = M._inbound() else from = nil end
    if from == nil or from == MAP.current then return nil end
  end
  local fwd = MAP.normDir and MAP.normDir(dir)
  local back = fwd and MAP.OPPOSITE and MAP.OPPOSITE[fwd]
  local room = MAP.rooms and MAP.rooms[MAP.current]
  if not (room and room.exits) then return nil end
  -- ADJACENCY IS PROVEN BY THE WALKED EDGE, NOT THE EXIT'S DESTINATION (v4.7.264).
  --
  -- The destination test alone was DEAD UNDER DEAD RECKONING, and had been since v4.7.250:
  -- `e.fromRoom` is then a synthetic string key (`"dr:2,1"`) while every exit destination is
  -- stored as the integer 0 by construction (the ids are inventions, so only the DIRECTION is
  -- kept). `0 == "dr:2,1"` is never true, so `_backDir` returned nil for the whole of a demented
  -- ripple -- silently disabling the PULL, the FUNNEL, the indoor escape and the preferred panic
  -- direction, and leaving only `_panicDir`'s fallback scan. Dementia is a common, INCURABLE
  -- boon in the tower, so this was the normal case, not an edge case.
  --
  -- `room.edges` is the fix and needs no new state: MAP.onRoom writes both halves of a traversal
  -- (`from.edges[dir] = num`, `room.edges[opposite] = from.num`) using whatever key the map is
  -- currently keyed by -- real ids or dead-reckoned cells. It is also STRONGER evidence than the
  -- destination: an edge is only written for a move we actually made, whereas a destination is
  -- gmcp's claim. It additionally rescues the honest-id case where the exit came from the prose
  -- backfill and carries destination 0.
  local function proven()
    return back ~= nil and ((room.exits[back] == from) or (room.edges and room.edges[back] == from))
  end
  local forced = false
  if not proven() and not waiting and M._inbound then
    from, dir = M._inbound()
    fwd = from ~= nil and MAP.normDir and MAP.normDir(dir) or nil
    back = fwd and MAP.OPPOSITE and MAP.OPPOSITE[fwd]
    forced = true
  end
  if not proven() then return nil end
  if not (MAP.OFFSETS and MAP.OFFSETS[back]) then return nil end
  -- ...but a walked edge can be recorded wrong: the room's own exits decide (S._doorListed).
  local listed, noDoor = S._doorListed(back)
  if not listed then
    ataxiaTemp = ataxiaTemp or {}
    ataxiaTemp.backNoDoor = noDoor -- S._leftAliveSwapDoor, S._backWhyNot
    return nil
  end
  -- NEVER RETREAT INTO LAVA (v4.7.256). The room we came from is normally the safest square on
  -- the grid -- we just cleared it -- but "we walked through it" is not the same fact as "it is
  -- survivable". A death log has the ladder retreating south into boiling lava at 65%, and then
  -- north into it again at 20%: 6,874 unblockable a tick, three times, and dead. Returning nil
  -- drops the escape to its shield-in-place fallback, which is a bad outcome and not a fatal one.
  if M.roomIsLava and M.roomIsLava(from) then return nil end
  if M.edgeIsLava and M.edgeIsLava(MAP.current, back) then return nil end
  -- The game refused our leap a moment ago (its line): no door with our wall on either side, whatever the anchor. For now only
  -- (ataxiaTemp.backWallShut): the callers do not latch it, so the pull comes back when the leap does.
  local shut = wallShut(MAP.shortDir(back))
  if not shut and (waiting or forced) and S._oneLegOut() then
    local walled = S._wallStands(MAP.current)
    shut = walled == true or walled == back
  end
  if shut then
    ataxiaTemp = ataxiaTemp or {}
    ataxiaTemp.backWallShut = true
    return nil
  end
  -- NEVER BACK INTO A ROOM WE LEFT ALIVE (2026-12-14, death 15:38). A DYING FAST tumble left 69788 with
  -- 2 inquisitors and 2 razers alive; 23 s later the hit and run's step out took the way back, a tumble
  -- into those angels, and we died there. The same mark as the exit rank (S._leftAlive): this ripple, an
  -- escape left that room with its target alive, and no return has been judged. The callers fall back to
  -- their own ways (S._leftAliveSwapDoor, the ranked scan, the last resort); ataxiaTemp.backLeftAliveRoom names it.
  -- Nor into the room we fled whose next hit kills us (2026-12-14, S._fledDeadly).
  if (S._leftAlive and S._leftAlive(from)) or S._fledDeadly(from) then
    ataxiaTemp = ataxiaTemp or {}
    ataxiaTemp.backLeftAliveRoom = from
    return nil
  end
  local held = forced and S._heldBehind(from)
  if held then
    ataxiaTemp.backLeftAliveRoom = from
    ataxiaTemp.backHeld = { here = MAP.current, room = from, id = held } -- S._backWhyNot, S._clearedDoor
    return nil
  end
  return MAP.shortDir(back), back, MAP.shortDir(fwd), from
end

-- THE WAY BACK REFUSED FOR A ROOM LEFT ALIVE GIVES WAY TO A CLEARED ROOM (Opus review, 2026-12-14). Every
-- escape route check took a cleared door (S._clearedDoor) only in place of a door already chosen; with the
-- way back refused there was none, and an escape at 30% said "no route out" with a cleared room next door.
-- Returns the cleared door (short, long, the room behind it) when S._backDir refused for the mark, or because the
-- way back is no door of this room (S._doorListed, 2026-12-14: an escape at 23% that was not dying fast said "no
-- route out" with a cleared room next door), or because our wall shuts it while the leap is refused (2026-12-21), else nil.
-- Side-effect-free (but for S._backDir's own note of the refused room).
function S._leftAliveSwapDoor()
  if S._backDir() then return nil end
  if not (ataxiaTemp and (ataxiaTemp.backLeftAliveRoom ~= nil or ataxiaTemp.backNoDoor or ataxiaTemp.backWallShut)) then return nil end
  return S._clearedDoor(nil)
end

-- The reason a refusal can add: the way back leads into a room an escape left alive, or this room has no such
-- door (S._backDir), or "".
function S._backWhyNot()
  if ataxiaTemp and ataxiaTemp.backNoDoor then return " (the recorded way back is wrong: " .. ataxiaTemp.backNoDoor .. ")" end
  if ataxiaTemp and ataxiaTemp.backWallShut then return " (" .. WALL_SHUT .. ")" end
  local r = ataxiaTemp and ataxiaTemp.backLeftAliveRoom
  if r == nil then return "" end
  local held = ataxiaTemp.backHeld
  if held then return " (the way back leads into room " .. tostring(r) .. ", and denizen " .. tostring(held.id) .. " was still in it when we were moved out)" end
  if not S._leftAlive(r) then return " (the way back leads into room " .. tostring(r) .. ", which we fled and which kills us too)" end
  return " (the way back leads into room " .. tostring(r) .. ", which an escape left with its denizens alive)"
end

-- ---------------------------------------------------------------------------
-- Pull lifecycle
-- ---------------------------------------------------------------------------

-- Issue a plain tactical move (no swing) -- the fallback when the decorator is
-- never consumed, and the re-entry step. Rides M._tacticalArm so the explorer's
-- moving guard/timeout apply WITHOUT the condemn-on-failure behavior.
-- WHICH JUMP (v4.7.217). User: "when in bard, we should BACKFLIP (direction) instead of Leap
-- as it is faster balance." Acrobatics BACKFLIP recovers quicker than the chitin-greaves LEAP,
-- and in the tower every tactical move is a retreat we are making because something is going
-- badly -- the balance we get back is the balance we spend curing.
--
-- EXCEPT over a wall. The leaps in this module are not merely movement: the whole point of
-- several of them is to clear our OWN standing icewall, and greaves-LEAP is the ability we
-- have confirmed does that (in both directions -- it is why re-entry needs no melt). Whether
-- BACKFLIP crosses an icewall is NOT confirmed, and the cost of being wrong is not a slow
-- move, it is a silent no-op in the indoor low-HP escape -- the anti-death ladder livelocking
-- at crash HP, which is the exact failure the LEAP was introduced to fix.
--
-- So: backflip when the edge we are crossing has no wall we know about, leap when it does.
-- `wallRaised[room]` already records the walled edge's LONG dir (the panic tumble reads the
-- same field to avoid tumbling into our own ice). Unresolvable wall state falls back to LEAP:
-- the conservative answer is the one that still moves us.
function S.moveVerb(dirShort)
  -- MOUNTED OUTRANKS BOTH (v4.7.345, user: "When mounted, we should use mountjump instead of
  -- LEAP"). From the saddle the game refuses the leap -- "You cannot do that while mounted." --
  -- so the wall reasoning below never gets its chance. MOUNTJUMP is the verb that does cross from
  -- the saddle: "You pull back the reins on your mount and jump off to the north.", over a wall of
  -- stone (our fight log, 2026-12-02 11:06:20).
  --
  -- The BACKFLIP is taken here too, and that is a deliberate default rather than a confirmed
  -- rule: we have never seen it refused from a mount. Mountjump works either way, while a
  -- backflip that turns out to be refused is a silent no-op in the escape -- and the user has
  -- since shown the class of guess this is (v4.7.346: TUMBLE goes through while mounted, which
  -- v4.7.345 had assumed it would not). If the backflip proves fine mounted, the Bard keeps its
  -- faster balance by moving this check below the class branch.
  local mounted = ataxiaBasher_isMounted and ataxiaBasher_isMounted()
  local MAP = M.map
  -- ICE: tumble (v4.7.370, user). Above our own wall too since 2026-12-14: the tumble crosses it and does not slip
  -- (S._icyHere has the proof), and above the mount, because it goes through from the saddle (user, v4.7.346).
  if MAP and S._icyHere(MAP.current) then return "tumble" end
  -- AN ESCAPE WITH ROLL HIDE TUMBLES (the maintainer, 2026-12-22: "if we are trying to escape then tumble or whatever we have the
  -- boon for"). The boon sheds them when we TUMBLE out. The escape ladder was allowed to leave because of the boon, and then
  -- leapt, which sheds nobody (v4.7.581 for Prey, where every denizen tracks; every escape since v4.7.814).
  -- So does the re-send of a step out that chose to tumble (S._escapeCmds).
  local rollOut = (S._escaping or (S.swarmRoom ~= nil and ataxiaTemp and ataxiaTemp.mnemOutTumbles == S.swarmRoom)) and S.state == "pulling"
     and dirShort == S.backShort and S._rollTumbles() and not S._terrorSheds()
  local walled = MAP and S._wallStands(MAP.current) -- the door was chosen by the same question (S._backDir)
  if rollOut and S._maklakWalls() and S._wallOnDoor(dirShort) then rollOut = false end -- that wall holds them: the leap is faster
  if walled then
    local ws = (type(walled) == "string" and MAP.normDir and MAP.shortDir
      and MAP.shortDir(MAP.normDir(walled))) or nil
    -- Not when we must shed them (rollOut): they walk through our wall, and a tumble crosses it (S._icyHere has the proof).
    if (ws == nil or ws == dirShort) and not rollOut then return mounted and "mountjump" or "leap" end
  end
  -- ONE LEG OUT: tumble (v4.7.448, user); a way out then asks S._hurtWalks. The leap is refused on one broken leg. Same place as the
  -- ice, for the same reasons. Both legs out tumbles too (v4.7.513): the tumble needs no legs.
  if S._oneLegOut() then return "tumble" end
  -- HAMSTRUNG: tumble (2026-12-21, S._hamstrung). Not for the way back in from the room next door: there a walk goes
  -- (S._reentryWalks), and nothing hits us while we wait. A tumble in costs its balance among the denizens.
  if S._hamstrung() and not (S.state ~= "pulling" and MAP and MAP.current ~= nil and MAP.current == S.funnelRoom
      and MAP.current ~= S.swarmRoom and dirShort == S.fwdShort) then
    return "tumble"
  end
  if rollOut then return "tumble" end
  if mounted then return "mountjump" end
  local class = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
  -- The Bard's own jump: it needs no LEAP. Not at a wall of ours on the far side of the door either (2026-12-14):
  -- whether a backflip crosses a wall is not known, and a leap does.
  if class == "Bard" and not (S._wallOnDoor and S._wallOnDoor(dirShort)) then return "backflip" end
  return S._cfg().leap == false and "tumble" or "leap"
end

-- THE WAY BACK IN IS A WALK WHERE A WALK GOES (2026-12-21). A jump takes 1.0 s of balance on arrival, among the denizens (105 of 105
-- mountjumps of that wade: "Balance used: 1.0s."), and a mountjump leaves us on foot; a walk prints no balance line and keeps the mount
-- (kb/mechanics/balance-and-queueing.md, "What a move costs"). 45 ordinary re-entries of that wade jumped (OURS).
-- ONLY THE RE-ENTRY: state "reenter", from the room next door, through the door into the swarm room. A retreat or an escape is "pulling"
-- and keeps the rule "JUMP, never walk" below: there a walk that a wall stops costs the life. Here we stand in a quiet room.
-- ONLY A JUMP IS REPLACED: the tumble (ice, a leg out) stays S.moveVerb's.
-- THE WALL: no walk when S._wallOnDoor knows one on either side of the door, nor when the map does not know that this door leads
-- into the swarm room (then the far side cannot be asked).
-- A WALK THAT FAILS: at a wall we did not know ("A wall blocks your way.", trigger 025) the explorer jumps at once (008 M.onWallBlocked);
-- any other lost walk is found by the move watch S.MOVE_LOST_AFTER s after we could move, and a re-send of a lost move
-- (S._moveResendCarry of 1 or more) is the jump. A trip (dizziness, gravehands) is no lost move: the walk again.
-- True, or false and why not.
local REENTRY_JUMP = { mountjump = true, leap = true, backflip = true }
function S._reentryWalks(dirShort, verb)
  if S.state ~= "reenter" then return false, "not a re-entry" end
  local cur = M.map and M.map.current
  if cur == nil or cur ~= S.funnelRoom or cur == S.swarmRoom or dirShort ~= S.fwdShort then return false, "not the door back in" end
  if not REENTRY_JUMP[verb] then return false, "the way in is a " .. tostring(verb) end
  -- Hamstrung the jump is refused and a walk goes, so the walk again (2026-12-21).
  if (tonumber(S._moveResendCarry) or 0) >= 1 and not S._hamstrung() then return false, "the walk did not start" end
  if S.swarmRoom == nil or exitDest(dirShort) ~= S.swarmRoom then return false, "the far side of the door is not known" end
  local walled, why = S._wallOnDoor(dirShort)
  if walled then return false, why end
  return true
end

-- ON ONE HURT LEG WE WALK OUT, WE DO NOT TUMBLE (2026-12-24, board q47). S.moveVerb answers the tumble there because the leap is refused. But the tumble
-- stays 3.9 s in the room and then takes 5.5 s of balance; "You slowly hobble <dir>." is out 0.8 to 1.4 s after its line and takes none. OURS, 13 raw
-- records of 2026-12-21 to 24: 11 of 11 hobbles on one broken or damaged leg arrived; hamstrung on two whole legs 2 of 4, the other two stopped by a
-- denizen at the door (S.onStepBlocked). December's decision logs: the ladder tumbled 17 times with a denizen here and one good leg under us, standing, with no
-- boon that sheds and no Acrobat; one was the death of 2026-12-07 16:44:29. Counts and scripts: kb/mechanics/walls-and-jumps.md, "On a hurt leg".
-- THE TUMBLE STAYS for all that a walk cannot do: both legs out, on the ground (the STAND is refused on a hurt leg: the python death, v4.7.448), ice, our wall on
-- the door, Roll Hide (it sheds them), Acrobat (it is out at once), and from the saddle (no walk of a hurt rider is on record).
-- ONE WALK FOR EACH ORDER: each re-send of it (lost, blocked, tripped) is the tumble. A pull's own step out on a hurt leg is a walk too (S._escapeCmds); an
-- escape ordered while that one waits walks. `waits`: our walk still stands in the queue, can it go? Side-effect-free. True, or false and why not.
-- S._walkWatch: the open watch of such a walk at this door (hurtWalk), or of the tumble that took its place (walkSpent). Else nil.
function S._walkWatch(dirShort)
  local w = S._moveWatch
  if type(w) ~= "table" or not (w.hurtWalk or w.walkSpent) or w.lost or w.dir ~= dirShort or w.room ~= (M.map and M.map.current) then return nil end
  if now() - (tonumber(w.sentAt) or 0) >= (tonumber(S.MOVE_WATCH_MAX) or 12) then return nil end -- also one that the saved table brought back
  return w
end
function S._hurtWalks(dirShort, waits)
  if not jumpFails() then return false, "no leg is hurt: the tumble has another reason" end
  if S._legsOut() then return false, "both legs are out: a walk is refused" end
  if legRefusalActive() and not (legOut("left") or legOut("right")) then -- one leg that we know explains the line (the STAND prints it, and the walk behind it goes)
    return false, "the game has just refused our legs: more is hurt than we know"
  end
  local prone = ataxia and ataxia.afflictions and ataxia.afflictions.prone
  if prone and prone ~= 0 then return false, "on the ground with a hurt leg: the stand is refused" end
  if isMounted() then return false, "in the saddle: no walk of a hurt rider is on record" end
  if S._acrobatHeld() then return false, "Acrobat: the tumble is out at once" end
  if S._rollTumbles() and not S._terrorSheds() then return false, "Roll Hide: the tumble sheds them" end
  local cur = M.map and M.map.current
  if S._icyHere(cur) then return false, "a walk slips on this ice" end
  local walled, wallWhy = S._wallOnDoor(dirShort)
  if walled then return false, wallWhy or "our wall is on that door" end
  if not waits and ((tonumber(S._moveResendCarry) or 0) >= 1 or S._walkWatch(dirShort)) then return false, "the walk did not go" end
  return true
end

-- A move that must not go: say why, and end the tactic that waits for it. Every state that waits for a move of
-- ours: "pulling" (else the ladder hears "the escape already under way has it" for S.ESCAPE_OWN s) and "reenter"
-- (else the tick answers "move pending" with nothing armed and no timeout: 108 s in the review's probe). Then the
-- explorer is woken: a refusal from the move watch has no tick behind it. Returns false and the reason.
local function refuseMove(key, msg, why)
  S._sayOnce(key, "<indian_red>" .. msg .. "<reset> -- " .. why .. ".", "hold", "move")
  S._stopMoveWatch("refused: " .. why)
  if M._disarmMove then M._disarmMove() end
  if S.state == "pulling" or S.state == "reenter" then
    if S.state == "pulling" then S._forgetUnlandedRetreat() end
    S.state, S._escapeStartedAt, S._pullRetries = "idle", nil, nil
    S._hitRun = nil -- its way out or its way back in is the door that does not exist
    S._clearHold()
    S.escapeOff()
  end
  if M._scheduleTick then M._scheduleTick() end
  return false, why
end

function S._tacticalGo(dirShort, why)
  if not (M._tacticalArm and dirShort) then return S.reset("no tactical mover") end
  -- A tumble is mid-flight; a jump now cancels it (v4.7.243).
  if S.moveLocked() then
    if S._whyOn() then S._why("hold", "a tumble is in flight: no new move -> " .. tostring(dirShort), "move") end
    return
  end
  -- NEVER A MOVE THROUGH A DOOR THE ROOM DOES NOT HAVE (2026-12-14, S._doorListed), whatever the map or an old
  -- record believes: nothing is sent, the watch calls the move lost at once, and the ladder takes a real door.
  local listed, noDoor = S._doorListed(dirShort)
  if not listed then return refuseMove("nodoor", "move " .. tostring(dirShort) .. " not sent", noDoor) end
  -- THE ONE CHOKE POINT FOR A TUMBLE INTO THE SWARM ROOM (Gemini round 3, 2026-12-14; death 15:44). Every way
  -- back in (the ordinary re-entry, the hit and run's fallback when its entry is refused, its resend, the
  -- lock retreat's and the ESCAPE's way back) sends its move here. A tumble into the swarm room is priced
  -- first (S._tumbleInPrice): above our maximum the room is left to the sweep; above our health now, we heal
  -- here to the price first. Either way nothing is sent.
  if S.swarmRoom ~= nil and exitDest(dirShort) == S.swarmRoom and S.moveVerb(dirShort) == "tumble" then
    local tw, overMax, pct = S._tumbleInPrice("tumble")
    if tw then
      -- A move of ours may still be armed (a resend from the move watch, Gemini round 4): drop it, so the
      -- recovery ticks (008 returns while `moving`) and nothing re-sends the tumble. NO queue clear (Gemini
      -- round 5): `cq all` takes the shields, stands and cures queued with it, and nothing tells us reliably
      -- that our own lvmove still waits (ataxiaTemp.roundSend.queued is the round's; S._pendingFree is a
      -- refused move's). The tumble itself was never sent here.
      if S._stopMoveWatch then S._stopMoveWatch("the tumble in is priced too high") end
      if M._disarmMove then M._disarmMove() end
      if overMax then return S._leaveRoomToSweep(tw) end
      S._hitRun = nil
      S._recoverHere("NOT tumbling back in: " .. tw)
      S.recoverTarget = math.max(tonumber(S.recoverTarget) or 85, pct or 0)
      return false
    end
  end
  -- Every tactical move -- escape, retry, re-entry -- is a queued line that the next attack's
  -- `queue addclearfull` would wipe (v4.7.243). This is the choke point they all pass through,
  -- so arming here covers the paths that previously armed nothing (`_beginReenter`). Re-entry
  -- is not a retreat, but holding the swing until we have actually ARRIVED is right there too,
  -- and the arrival itself clears the flag.
  S.escapeOn()
  S._forgetUnraised()
  local verb = S.moveVerb(dirShort)
  if S._reentryWalks(dirShort, verb) then verb = "walk" end -- never a retreat (2026-12-21)
  if S._skyVerb then verb = S._skyVerb(dirShort, verb) end -- the step to the open sky (034)
  -- Our walk on a hurt leg waited at this door and our wall rose there after all (S.onIcewall): the tumble crosses it (v4.7.679), the leap is refused.
  local spent = S._walkWatch(dirShort)
  if spent and HAM_JUMP[verb] and jumpFails() then verb = "tumble" end
  local hurtWalk = verb == "tumble" and S.state == "pulling" and S._hurtWalks(dirShort) or nil -- a way out only
  if hurtWalk then
    verb = "walk"
    ataxiaTemp.swarmTumbleSentAt = nil -- the landing is a walk's (S._noteLanding)
    if why then why = why .. " <cyan>[a hurt leg: the walk takes about 1 s, a tumble " .. S.TUMBLE_SEC .. " s]<reset>" end
  end
  -- The escape's own wall (v4.7.581, S._beginEscape mode "wall"): wall the door, then leap it. Once the
  -- queue has run it, S.moveVerb answers the leap over it, so a re-send is the leap alone.
  local cmds
  if S._escaping and S.state == "pulling" and S.mode == "wall" and dirShort == S.backShort
     and S.swarmRoom and M.map and M.map.current == S.swarmRoom and not (S.wallRaised and S.wallRaised[S.swarmRoom])
     and not jumpFails() then -- a leg out (v4.7.594) or hamstrung: S.moveVerb's tumble
    cmds = S._escapeCmds()
    verb = cmds[#cmds]:match("^(%S+)") or verb
    if why then why = why .. " <cyan>[Maklak's Promise: the door is walled behind us]<reset>" end
  end
  -- A tumble takes ~4s to land; the default 5s move timeout would call it lost mid-roll. The
  -- tumble's own lifecycle (misc_alerts/003-005 -> S.onTumbleStart/Done/Canceled) owns it.
  -- A walk on a hurt leg gets the 8 s of a pull: the balance is still to come, and after 5 s the tumble would take its place (S.onMoveFailed).
  M._tacticalArm(dirShort, verb == "tumble" and (tonumber(S.TUMBLE_ARM) or 8) or (hurtWalk and HOLD_TIMEOUT) or nil)
  -- JUMP, never walk (review CRITICAL; the exceptions are the way back in, S._reentryWalks, and a hurt leg, S._hurtWalks: both ask for our wall first): a tactical retreat can cross our OWN
  -- standing icewall -- the indoor low-HP escape retreats through the walled
  -- funnel edge, where a plain walk silently fails and the anti-death ladder
  -- livelocks at crash HP. A jump clears any wall (ours or an affix's) and is
  -- plain movement when there is none. Eq-gated; the tactical timeout still
  -- hands back to assess if the jump never lands. See S.moveVerb for which one.
  -- TAKE THE BALANCE WITH US (v4.7.314). The move goes on the FREE queue; an attack already
  -- committed by `queue addclearfull freestand` sits on the STANDARD queue. They coexist, and
  -- the attack takes balance FIRST -- so the escape waits a full round for balance it was never
  -- going to get. Setting a hold stops the NEXT round being queued; it cannot retract one the
  -- server already holds, and only another addclearfull or a `cq all` can. The death log has
  -- two full rounds firing after the escape began and the `-> e` landing 1.7s late with no
  -- balance behind it.
  --
  -- TWO PATHS MUST NOT GET THIS FLUSH. Standing in LAVA, the queued escape is the one command
  -- keeping us alive and flushing it is fatal (the same reasoning guards S.reset). And a PULL's
  -- escape RIDES the attack (S.decorate -> S._onPullSent), so flushing would destroy the very
  -- swing carrying the step-out -- a pull never reaches _tacticalGo, so that is satisfied by
  -- construction, but do not merge the two paths later without re-reading this.
  --
  -- ONE QUEUE ENTRY (v4.7.515). `stand;<verb> <dir>` was split by Mudlet: only `stand` was queued
  -- and the jump went out raw, into a refusal the gags deleted (the malagma death, 2026-11-24:
  -- three sends, no answer on screen, slain at 2.35 s into the tumble that finally went). Now the
  -- move is the alias `lvmove` (ataxia_queueChain, ataxia/003), and the watch below re-sends it if
  -- it has not started a second after we could move.
  if not (M.roomLava and M.roomLava()) then sendNoted("cq all", "the tactical move") end
  S._queueMove({ "stand", unpack(cmds or { verb == "walk" and dirShort or (verb .. " " .. dirShort) }) })
  S._noteTumbleSent(verb .. " " .. dirShort)
  S._watchMove(dirShort, function() return S._tacticalGo(dirShort) end, verb)
  -- A tumble queued only for a broken leg (2026-12-07) or a hamstring: the watch drops it if that ends first.
  if verb == "tumble" and jumpFails() and S._moveWatch then S._moveWatch.legTumble = true end
  if hurtWalk and S._moveWatch then S._moveWatch.hurtWalk = true end -- S._legMendCheck: a fall while it waits makes it the tumble
  if spent and verb == "tumble" and S._moveWatch then S._moveWatch.walkSpent = true end -- a trip of this tumble does not walk again
  -- Record it so "You cannot do that while mounted." can re-issue this exact move as a mountjump
  -- (basher/013). A tactical move that is silently refused is the ladder stalling at crash HP.
  -- Not a tumble: it goes through from the saddle, and it is not a jump to recover. Nor a walk.
  if verb ~= "tumble" and verb ~= "walk" and ataxiaBasher_jumpSent then ataxiaBasher_jumpSent(dirShort, verb) end
  if why then S._decide(verb, why .. " -> <cyan>" .. dirShort .. "<reset>.") end
end

-- The escape that rides the decorated attack, by mode:
--   pull:  "<backdir>"                           -- plain step out
--   wall:  "point <bracers> <LONG back>", "leap <back>" -- raise the icewall on the exit
--          we came through, then LEAP over our own wall (chitin greaves; the manual
--          ragepull alias proves leap-over-own-wall works).
-- DELIVERY (v4.7.515). These used to be appended raw, "<attack>;point ...;leap <back>", and
-- Mudlet splits `;`: the point and the leap went out at once, behind an attack that had just
-- taken the balance, into refusals the gags deleted. The malagma death shows the swing and then
-- no point line and no leap line at all. S.decorate now sets them as the alias `lvmove` (with
-- `stand` first) and appends one raw `queue addclear free lvmove` AFTER the attack: the
-- attack's `queue addclearfull` runs first and cannot wipe it, and the free entry fires at the
-- next balance and equilibrium -- swing, then wall, then leap.
-- The wall PERSISTS across cycles (user-confirmed: LEAP clears our own wall in both
-- directions, so re-entry never melts it) -- follow-up escapes skip the point and go
-- leap-only, which fires a full balance-round sooner (point waits for balance, leap
-- only for eq). If the wall broke/expired the leap-only escape degrades to a plain
-- unwalled pull -- acceptable: denizens walk through icewalls anyway without
-- Maklak's Promise. S.wallRaised[room] tracks it, optimistic at send time; cleared
-- by the end-of-room melt (onTick) and each new ripple.
-- The escape's commands, in order, with no `stand` (callers put it first). Same side effects as
-- always: the wall memory, the jump ledger, the tumble note.
function S._escapeCmds()
  local s = S._cfg()
  -- NO NEW WALL WITH A LEG OUT (v4.7.594). The wall is crossed by a leap, and the game refuses a leap on one
  -- broken leg. 2026-12-03 10:24:12.582: "Both of your legs must be free", "summon an icewall to the south",
  -- "Equilibrium used: 2.45s": our wall closed the checked door, and we took 6.5k more before we were out (that
  -- leg broke after the send, so this would not have saved us there). A walk goes through on one leg.
  -- Hamstrung the same (2026-12-21): the leap is refused, and a walk goes.
  -- And none that nobody priced (S.newWall false): the pull began behind a wall that is gone now, or this is a later trip (S._hitRunEntry).
  if S.mode == "wall" and (jumpFails() or S.newWall == false) and not (S.swarmRoom and S.wallRaised and S.wallRaised[S.swarmRoom]) then
    S.mode = "pull"
    S._decide("no wall", "<grey>" .. (not jumpFails() and "our wall is gone, and a new one costs 2.97 s in there: the plain way out."
      or (S._oneLegOut() and "a leg is out" or "hamstrung") .. ": no wall (a leap over it is refused), the plain way out."))
  end
  -- An icy swarm room: tumble the step-out (v4.7.370), also through our own wall, and raise none (2026-12-14, S._icyHere).
  if S._icyHere(S.swarmRoom) then S._noteTumbleSent("tumble "); return { "tumble " .. S.backShort } end
  -- ROLL HIDE: tumble only to get AWAY (S._outTumbles; v4.7.814 replaces the rule of v4.7.223, "always tumble"), also through a wall
  -- of ours that stands: a leap over it sheds nobody. With Maklak's Promise that wall holds them, and it is leapt. Else the pull goes as without the boon: the wall and
  -- the leap, or the plain step, and they follow into the funnel room: that is what a pull is for.
  --
  -- Safe inside the single queue entry: a balance-gated tumble in the alias is HELD by the game
  -- until balance returns rather than lost (kb/mechanics/balance-and-queueing.md, "An off-balance
  -- spender inside an alias is refused and then HELD").
  -- TERROR OF THE SKIES (v4.7.447): a plain step-out already sheds every non-boss pursuer, so it
  -- outranks the Roll Hide tumble (falls through to the plain step, or the icy tumble below).
  local stands = S.swarmRoom ~= nil and S.wallRaised ~= nil and S.wallRaised[S.swarmRoom] or nil
  if mnemRollHide and not S._terrorSheds() and not (S.mode == "wall" and (stands == true or stands == S.backLong) and stands
      and S._maklakWalls(M.map and M.map.current ~= S.swarmRoom and S._hitRun and S._hitRun.kinds or nil)) then
    local tumbles, why = S._outTumbles()
    local plain = S.mode == "wall" and "wall and leap out" or "walk out"
    S._why(tumbles and "tumble out" or plain, tostring(why), tumbles and plain or "tumble out")
    ataxiaTemp.mnemOutTumbles = tumbles and S.swarmRoom or nil -- a lost one is sent again as the same step (S.moveVerb)
    if tumbles then
      if S.mode == "wall" and not stands then S.mode = "pull" end -- no wall is raised: the way back in is a walk
      S._noteTumbleSent("tumble ")
      return { "tumble " .. S.backShort }
    end
    ataxiaTemp.swarmTumbleSentAt = nil -- this entry replaces an earlier tumble: the landing is a walk's (S._noteLanding)
  end
  if S.mode == "wall" then
    S.wallRaised = S.wallRaised or {}
    if S.swarmRoom and S.wallRaised[S.swarmRoom] then
      -- MOUNTJUMP from the saddle (v4.7.345). Deliberately NOT S.moveVerb: this branch is
      -- crossing a wall we know stands, where leap is the confirmed ability and the backflip is
      -- not -- so on foot the verb must stay exactly what it was.
      local verb = ataxiaBasher_mountVerb and ataxiaBasher_mountVerb("leap") or "leap"
      if ataxiaBasher_jumpSent then ataxiaBasher_jumpSent(S.backShort, verb) end
      return { verb .. " " .. S.backShort }
    end
    if S.swarmRoom then
      -- Remember WHICH edge is walled (the LONG back dir): the panic tumble
      -- avoids it, and the memory only wipes on a genuine ripple boundary.
      -- OPTIMISTIC: we note the wall when we send it. The game's own line (trigger 281, S.onIcewall) writes it again when it rises, and the
      -- room's item list takes back a note of a wall that never rose (S._wallNoteCheck).
      S.wallRaised[S.swarmRoom] = S.backLong
      S.wallNotedAt = S.wallNotedAt or {}
      S.wallNotedAt[S.swarmRoom] = now() -- S._wallNoteCheck: an order of this visit is not judged by the room's list
      S.wallOrder = { room = S.swarmRoom, dir = S.backLong, at = now() } -- until the game's line says that it rose (S.onIcewall), or we delete it
      S._wallsRipple = (M.run and tonumber(M.run.ripple)) or 0
    end
    local verb = ataxiaBasher_mountVerb and ataxiaBasher_mountVerb("leap") or "leap" -- v4.7.345
    if ataxiaBasher_jumpSent then ataxiaBasher_jumpSent(S.backShort, verb) end
    return { "point " .. tostring(S._bracers("frost")) .. " " .. S.backLong, verb .. " " .. S.backShort }
  end
  -- Both legs out: the plain step is refused, the tumble is not (v4.7.513).
  if S._legsOut() then S._noteTumbleSent("tumble "); return { "tumble " .. S.backShort } end
  return { S.backShort }
end

-- The old string form, ";<cmd>;<cmd>", for readers that still want it.
function S._escapeSuffix(sep)
  sep = sep or ";"
  return sep .. table.concat(S._escapeCmds(), sep)
end

-- SEND A MOVE AS ONE QUEUE ENTRY (v4.7.515): `setalias lvmove a/b`, `queue addclear free lvmove`
-- (ataxia_queueChain, ataxia/003). `cmds` is a list. Returns true when it went by alias. Without the
-- helper (a partial load) it goes out the old way, raw, and says so.
--
-- S.rideReplaced: this send also deletes the return home that still waited (S.rideWaits). So the return is over, or the balance that the new move
-- spends would keep it alive (the reviews of v4.7.808). The hold and the escape timer are the new move's own. Asked here and by the explorer's
-- M._queueMove (008), which writes the same alias. A return that the game never ran is ours again (S._rideGiveBack).
function S.rideReplaced(cmds)
  if not (ataxiaTemp and ataxiaTemp.seclusionSentAt) or cmds[2] == S.RIDE_CMD.raido or cmds[2] == S.RIDE_CMD.hermit then return end
  ataxiaTemp.seclusionSentAt = nil
  if S._seclusionT then pcall(killTimer, S._seclusionT); S._seclusionT = nil end
  local back, why = S._rideGiveBack(true)
  S._why("note", "our own move (" .. tostring(cmds[2] or cmds[1]) .. ") took the return home out of the queue: "
    .. (back and "it is ours again" or "it stays spent") .. " (" .. tostring(why) .. ")")
end

-- STILL IN THE AIR: LAND FIRST, IN THE SAME ENTRY (v4.7.854). OURS, 2026-12-23 12:40:21: a honey bee flew up to our hover; the `land` of
-- S._hoverCompromised waited for the balance of the FLY (2.0 s), and the `cq all` of the escape right behind it deleted it. 20 leaps were refused in the air ("You find no firm
-- ground from which to launch."), 66.7 s, 58,695 health. LAND needs balance and equilibrium and costs neither; the step behind it ran 0.10 to 0.37 s later. That
-- refusal is the proof where gmcp does not say it (S.onMoveLine). One place for every sender of a step.
local UP_PROOF = 5
function S._stillUp()
  if S._gmcpFlying() then return true end
  local at = tonumber(ataxiaTemp and ataxiaTemp.mnemStillUpAt)
  if not at or now() - at < 0 or now() - at > UP_PROOF then return false end
  return (tonumber(S.flightDownAt) or -math.huge) < at
end
local NO_LAND = { fly = true, land = true }

function S._queueMove(cmds)
  S._tumbleLeft = nil -- this send deletes the tumble that still waited (S._tumbleWaits)
  S.rideReplaced(cmds)
  if cmds[2] and not NO_LAND[cmds[2]] and cmds[2] ~= S.RIDE_CMD.raido and cmds[2] ~= S.RIDE_CMD.hermit and S._stillUp() then
    local up = { cmds[1], "land" }
    for i = 2, #cmds do up[i + 1] = cmds[i] end
    cmds = up
  end
  if ataxia_queueChain then
    local ok, why = ataxia_queueChain("free", "lvmove", cmds)
    if not ok and why then S._echo("<grey>move sent raw (" .. tostring(why) .. ").") end
    -- Both of its ways send `queue addclear free ...` (ataxia/003), which deletes a `free` DIAGNOSE.
    if (ok or why ~= "no commands") and ataxiaBasher_diagnoseNoteSent then
      pcall(ataxiaBasher_diagnoseNoteSent, "queue addclear free lvmove", "the swarm's move")
    end
    return ok
  end
  local sep = (ataxia.settings and ataxia.settings.separator) or ";"
  sendNoted("queue addclear free " .. table.concat(cmds, sep), "the swarm's move")
  S._echo("<grey>move sent raw (ataxia_queueChain is not loaded).")
  return false
end

-- ---------------------------------------------------------------------------
-- A LOST MOVE IS FOUND IN A SECOND, NOT FIVE (v4.7.515)
-- ---------------------------------------------------------------------------
-- The malagma death (2026-11-24): the low-HP escape sent `stand;leap ne` at 24.92; stuns came
-- and went (no longer stunned at 25.73 and 26.86), and the only thing that noticed the move had
-- not gone was the explorer's 5 s move timeout, at 29.39 ("pull move lost -- retry 1"). In the
-- meantime onVitals said "the escape already under way has it" while nothing was under way.
--
-- So every tactical move we send is WATCHED. When we have balance AND equilibrium and are not
-- stunned, asleep or bound (S._moveAble), the free-queued move fires at once; if it has not
-- started S.MOVE_LOST_AFTER seconds after we became able -- no room change, no tumble begun --
-- it is lost, and the watch re-sends it, at most S.MOVE_RESENDS times, saying why. A refusal of
-- the move that the game did not hold (S.onMoveLine) shortens the wait to S.MOVE_REFUSED_GRACE.
--
-- Started by every swarm send site (S._watchMove), stopped by arrival (S.escapeCheckRoom and the
-- look itself), a tumble starting, S.reset (death, leaving the tower, the boon screen), "basher
-- disabled", and its own S.MOVE_WATCH_MAX. Not by M._disarmMove: the panic path disarms the
-- explorer right after its tumble is sent. Session state on S: a reload starts clean.
S.MOVE_LOST_AFTER = 1.0    -- able this long and the move has not started: it is lost
S.MOVE_REFUSED_GRACE = 0.3 -- after a refusal the game did not hold, once we are able
S.MOVE_DEAD_AFTER = 0.35   -- the queue ran the step this long ago, and we stand here: something ate it
S.MOVE_SLOW = 2.5          -- a walk that said it is slow
S.MOVE_DEAD_TRIES = 3      -- so many times at once; after those the 1 s and the two re-sends of a lost move
S.MOVE_RESENDS = 2         -- re-sends per move; then the ladder may act (S._escapeMoveState)
S.MOVE_WATCH_TICK = 0.25   -- how often the watch looks
S.MOVE_WATCH_MAX = 12      -- a watch never outlives this many seconds from its last send
S.GRAVE_RESENDS = 6        -- re-sends for gravehands, beside MOVE_RESENDS (S.onGraveGrab, v4.7.593)
if S._moveWatchT then pcall(killTimer, S._moveWatchT) end
S._moveWatch, S._moveWatchT = nil, nil -- reload-safe: no watch survives a reload

-- Can a free-queued move fire now? true, or false and what holds it. The free queue waits for
-- exactly these: balance, equilibrium, not bound, not paralysed, not stunned (HELP 4.6.1).
function S._moveAble()
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals
  if type(v) ~= "table" or v.bal == nil or v.eq == nil then return false, "no balance reading" end
  if tostring(v.bal) ~= "1" then return false, "off balance" end
  if tostring(v.eq) ~= "1" then return false, "off equilibrium" end
  local a = ataxia and ataxia.afflictions or {}
  if a.stun then return false, "stunned" end
  if a.unconsciousness or a.sleeping or a.asleep then return false, "asleep" end
  local bound, by = S._bound()
  if bound then return false, "bound (" .. tostring(by) .. ")" end
  return true
end

-- What holds a watched move that the queue only waits on, not a reason to say (2026-12-01).
local MOVE_WAIT_QUIET = { ["off balance"] = true, ["off equilibrium"] = true, ["no balance reading"] = true }

local function armMoveWatchTimer()
  if S._moveWatchT then pcall(killTimer, S._moveWatchT) end
  S._moveWatchT = tempTimer(tonumber(S.MOVE_WATCH_TICK) or 0.25, function()
    S._moveWatchT = nil
    if not S._moveWatch then return end
    S._checkMoveWatch()
    S._endUncarried()
    if S._moveWatch then armMoveWatchTimer() end
  end)
end

-- Watch the move just sent from this room toward `dir`. `resend` sends it again.
-- `verb` is the command actually sent; nil means no leg-sensitive move. `escape = false`
-- identifies a return into the fight, including a Magi kite whose swarm state is idle.
function S._watchMove(dir, resend, verb, escape)
  local carry, old, cur = tonumber(S._moveResendCarry) or 0, S._moveWatch, M.map and M.map.current
  S._moveResendCarry = nil
  S._moveWatch = { dir = dir, room = cur, sentAt = now(), deadTries = old and old.room == cur and not old.lost and old.deadTries or nil,
                   resend = resend, resends = carry, verb = verb, escape = escape }
  if HAM_JUMP[verb] and ataxiaTemp then ataxiaTemp.swarmTumbleSentAt = nil end
  armMoveWatchTimer()
end

-- The guarded stop. `why` is kept in S._moveWatchEnd (the last reason a watch ended).
function S._stopMoveWatch(why)
  if S._moveWatchT then pcall(killTimer, S._moveWatchT); S._moveWatchT = nil end
  if S._moveWatch then S._moveWatchEnd = why or "stopped" end
  S._moveWatch = nil
  S._graveGrabs = nil
end

-- The pull never left the room: put the way we came back (M._tacticalArm wrote the pull itself over it).
function S._restoreWayBack()
  if M.explore and S.funnelRoom and S.fwdShort and M.map and M.map.current == S.swarmRoom then
    M.explore.fromRoom, M.explore.fromDir = S.funnelRoom, S.fwdShort
  end
end

-- A WATCHED MOVE CANNOT GO AND NOTHING REPLACES IT: it is lost, and THE TACTIC THAT WAITS FOR IT ENDS (review 2026-12-21).
-- M._disarmMove takes down the explorer's timer, the only caller of S.onMoveFailed. With `lost` alone a healthy wall pull stayed in
-- "pulling" and a re-entry in "reenter": every tick answered "move pending", and the sweep stood still for good. The escape
-- ladder is no way out of that: it runs only on low health or an alarm.
-- The watch stays, with its reason: the ladder reads it. A tumble in flight keeps its tactic and its attack hold.
-- `w` is nil when the watch has ended before the tactic did (S._endUncarried).
function S._moveCannotGo(w, why)
  why = tostring(why or "re-send refused")
  if w then w.lost = why end
  S._lowStuck()
  if M._disarmMove then M._disarmMove() end
  if S.moveLocked() then return end
  if S._hitRunInLost(why) then return end -- the hit and run's queued entry: next door decides again
  if S.state ~= "pulling" and S.state ~= "reenter" then return end
  -- A pull that stands in another room than its own has landed: the tick gives it the funnel, or ends it.
  if S.state == "reenter" or (M.map and M.map.current) == S.swarmRoom then
    if S.state == "pulling" then
      S._restoreWayBack()
      S._forgetUnlandedRetreat()
    end
    S._forgetUnraised() -- its order of a wall goes with it: the next pull would leap with nothing behind it
    S.state, S._escaping, S._escapeStartedAt, S._pullRetries, S._hitRun = "idle", nil, nil, nil, nil
    S._clearHold()
    S.escapeOff()
  end
  if M._scheduleTick then M._scheduleTick() end
end

-- THE LAST RE-SENT TUMBLE CAN STILL WAIT IN THE SERVER'S QUEUE AT THE HAND BACK (review of S._endUncarried, 2026-12-21): webbed from the second
-- cancel on, it ran at the cure, 0.7 s after. With the tactic ended it landed in "idle", no longer an escape, and the sweep
-- walked back into the swarm at 16% health. `S._tumbleLeft` = { room, at (the last moment we could not move), since }.
-- Its end takes a tumble that is still queued out of the queue: it must not run under the next tactic.
function S._tumbleWaits(cur)
  local q = S._tumbleLeft
  if not q then return false end
  if q.room ~= cur then S._tumbleLeft = nil; return false end
  local able = S._moveAble()
  if not able then q.at = now() end
  if (now() - q.since) < (tonumber(S.BOUND_PENDING) or 12) and (now() - q.at) < (tonumber(S.TUMBLE_CONFIRM) or 5) then return true end
  S._tumbleLeft = nil
  if not able then sendNoted("clearqueue free", "the tumble that never began") end
  return false
end

-- WHAT STILL CARRIES THE MOVE THAT "pulling" AND "reenter" WAIT FOR (second review 2026-12-21)? Each carrier ends by itself:
--   a tumble in flight          landed, or S._tumbleRetry's hand back
--   the explorer's move timer   the arrival, or S.onMoveFailed (re-sends, then idle)
--   a move parked while bound   sent when we are free, or dropped after S.BOUND_PENDING s (S._resendWhenFree)
--   the pull's swing            S.decorate, or S._pullNoSwing after PULL_ARM_TIMEOUT s
--   the move watch              re-sent, or lost, or expired after S.MOVE_WATCH_MAX s
--   the last re-sent tumble     it begins, or TUMBLE_CONFIRM s able to move without it, or BOUND_PENDING s (S._tumbleWaits)
-- WITH NONE LEFT NOBODY ENDS THE TACTIC: a park of more than 12 s, a tumble that failed three times and a watch that expired with the
-- timer down each left "pulling" for good. So this one rule asks, not each of those places: on every prompt (S.onVitals), on
-- the tick that would answer "move pending" (S.onTick), at each look of the watch, and at the hand back (`atOnce`).
-- A tumble that ended less than ARRIVE_SETTLE s ago may have landed, with the room's message still on its way.
-- True when it ended the tactic.
function S._endUncarried(atOnce)
  local cur = M.map and M.map.current
  local hr = S._hitRun
  local waits = cur ~= nil and ((S.state == "pulling" and (cur == S.swarmRoom
      or (cur == S.funnelRoom and hr ~= nil and hr.inHit and not hr.arrivedIn)))
    or (S.state == "reenter" and cur == S.funnelRoom))
  if not waits then return false end
  local w = S._moveWatch
  if S.moveLocked() or (M.explore and M.explore.moving) or S._pendingFree
     or (ataxiaTemp and ataxiaTemp.swarmPullDir ~= nil) or (w and not w.lost) or S._tumbleWaits(cur) then return false end
  if not atOnce and (now() - (tonumber(S.tumbleResolvedAt) or -1e9)) < (tonumber(S.ARRIVE_SETTLE) or 1.5) then return false end
  local was = S.state == "reenter" and "way back in" or "way out"
  S._moveCannotGo(w, (w and w.lost) or "nothing sends it any more")
  S._decide("hold", "<grey>the " .. was .. " never went, and nothing sends it any more<reset> -- deciding again.", "move")
  return true
end

-- THE LEG MENDED: ASK AGAIN AT ONCE (2026-12-14, death 2026-12-10_133835). The escape was queued as `tumble e` on a
-- broken leg at 13:38:20.925. The prompt of 20.951 showed the leg mended, 241 ms before the balance; the watch's tick
-- looked at 21.176, 16 ms before it, and the game ran the old tumble at 21.198: 7.4 s of balance (Acrobat) in which
-- about 16,800 damage came in. Our answer needs the way to the game (about 0.1 s), so the moment we KNOW of the mend is what counts:
-- every prompt (S.onVitals, the affliction list is read before it) and the queue's own line (S.onMoveLine).
-- Never once the game says that the queue ran the entry ("Running queued", w.ranAt; a tumble begun, S.moveLocked): a
-- leap then would cancel the tumble that has just begun. A lost tumble is the watch's.
-- "ABLE" IS NOT "RAN" (second review, 2026-12-14). A mark "we could move at the send, or on a prompt, so the queue ran it"
-- was wrong: on the prompt of the balance the basher's handler sends its swing before our escape, the swing takes the
-- balance (2.3 s), and the tumble waits behind it; the leg mended a second before the balance and no leap went. So a
-- prompt that says we can move only means "not now", and the next one asks again. The race the mark was for is covered
-- by S._unqueueMend below.
-- THE ORDER IS NOT KNOWN BEFORE THE SEND (review, 2026-12-14): GMCP comes before the text, so the mend, the balance and
-- the tumble of one packet show us `bal 0`, no leg out and no "Running queued" line yet, and our leap goes into the queue
-- behind a running tumble. There it waits for the balance and leaps us out of the room we tumbled to. So the re-send
-- leaves a mark, and the first sign of a tumble after it takes the entry back (S._unqueueMend).
-- Returns "resent" or "lost" and the reason, or nil and why nothing was done.
-- `what` names the end that asks, when it is not a leg (S._hamstringEnded).
function S._legMendCheck(what)
  local w = S._moveWatch
  if not (w and (w.legTumble or w.hurtWalk)) then return nil, "no move of ours waits on a leg" end
  if w.room ~= (M.map and M.map.current) or S.moveLocked() then return nil, "the move is under way" end
  if w.ranAt then return nil, "the queue ran the tumble" end
  if S._moveAble() then return nil, "we can move: the queue runs the tumble now, or our swing has just taken the balance" end
  local fell = w.hurtWalk
  if fell then -- the walk on a hurt leg: we fell, or the second leg broke
    local walks, no = S._hurtWalks(w.dir, true)
    if walks or not jumpFails() then return nil, "the walk still goes" end
    if type(w.resend) ~= "function" then return nil, "no sender" end
    S._decide("resend move", "<cyan>" .. tostring(no) .. "<reset> before the walk went -- <cyan>" .. tostring(w.dir) .. "<reset> again, as the tumble.", "move")
  else
    if S._oneLegOut() then return nil, "a leg is out" end
    if S.state == "pulling" and S._hamstrung() then return nil, "hamstrung" end -- at our own wall S.moveVerb answers the leap before it asks for that
    if type(w.resend) ~= "function" or S.moveVerb(w.dir) == "tumble" then return nil, "the way out is a tumble anyway" end
    w.legTumble = nil
    S._decide("resend move", "<cyan>" .. (what or "the leg mended") .. "<reset> before the tumble went -- <cyan>" .. tostring(w.dir)
      .. "<reset> again, without the 4 s tumble.", "move")
  end
  S._moveResendCarry = w.resends
  local ok, res, why = pcall(w.resend)
  S._moveResendCarry = nil
  if ok and res == false then
    S._moveCannotGo(w, why)
    return "lost", w.lost
  end
  if not ok then S._echo("<grey>re-send failed: " .. tostring(res)) end
  if S._moveWatch == w then w.sentAt = now() end -- the re-send did not start its own watch
  if fell then return "resent", "the walk cannot go any more: the tumble" end
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.mnemMendSentAt = now()
  return "resent", "the leg mended: the tumble is no longer needed"
end

-- TAKE BACK THE LEAP OF A MEND: the old tumble ran after all (S.onTumbleStart, or "Running queued ... LVMOVE" within
-- MEND_UNQUEUE s of the re-send). `clearqueue free` clears that queue only (HELP 4.6.1); it is sent after our own add, so it
-- finds it. When the line was the leap's own run, the entry has left the queue and the clear does nothing; a piece the
-- game holds is in the balance or equilibrium queue, and stays. INFERRED, not captured: a clear does not stop a running tumble
-- (AB Tumbling: an attempt to MOVE aborts it; live check 127). Returns true when it sent the clear, or false and why.
local MEND_UNQUEUE = 1.5
function S._unqueueMend(what)
  local at = tonumber(ataxiaTemp and ataxiaTemp.mnemMendSentAt)
  if not at then return false, "no leap of a mend is queued" end
  local since = now() - at
  if since < 0 or since > MEND_UNQUEUE then
    ataxiaTemp.mnemMendSentAt = nil
    return false, "the leap of the mend is old"
  end
  if M.roomLava and M.roomLava() then return false, "standing in lava: the queue is the lava escape's" end
  sendNoted("clearqueue free", "the leap of a mended leg, taken back")
  S._why("note", what .. " " .. string.format("%.2f", since) .. " s after the leg-mend re-send: the queued leap is taken back")
  return true
end

-- One look. Returns the state and its reason:
--   "moved"   the room changed or a tumble began (the watch ends)
--   "waiting" we cannot move yet (off balance, stunned, bound...): the queue holds it
--   "pending" we can move, and the move has had less than its grace to start
--   "resent"  it had not started: sent again
--   "lost"    it had not started after the last re-send
--   nil       no move is watched
function S._checkMoveWatch()
  local w = S._moveWatch
  if not w then return nil, "no move is watched" end
  local t = now()
  local cur = M.map and M.map.current
  if cur ~= w.room then S._stopMoveWatch("arrived"); return "moved", "we left the room" end
  if S.moveLocked() then S._stopMoveWatch("tumbling"); return "moved", "the tumble is under way" end
  if (t - w.sentAt) > (tonumber(S.MOVE_WATCH_MAX) or 12) then
    S._stopMoveWatch("expired")
    return nil, "no move is watched"
  end
  if w.lost then return "lost", w.lost end
  local able, why = S._moveAble()
  if not able then
    w.ableAt = nil
    -- THE LEG MENDED BEFORE THE TUMBLE WENT (the 2026-12-07 death, ripple 26). The escape was queued as
    -- `tumble nw` at 22.675 because the right leg was broken (S.moveVerb, v4.7.448). The leg was healed
    -- at 23.101, while we were still off balance; at 23.985 the balance came back and the queued tumble
    -- went out: 4.0 s in the room, 14,828 damage, out at 4,507 hp and dead on the followers' first round.
    -- While the queue still holds the move (we cannot move, so it has not fired), ask S.moveVerb again:
    -- when it no longer answers "tumble", re-send through the same sender, which replaces the queued
    -- entry with the leap or mountjump. A tumble for ice, Roll Hide or `leap = false` stays a tumble.
    -- Not a lost move: the re-send count carries over unchanged.
    -- The first reader is the prompt (S._legMendCheck, called by S.onVitals and S.onMoveLine); this is the fallback.
    local st, mwhy = S._legMendCheck()
    if st then return st, mwhy end
    -- SAY WHAT HOLDS IT (2026-12-01, user: "we might get paralysed, entangled, etc. So we may have to
    -- keep trying to go out"). Once per watch and reason; the re-send comes when we can move.
    if not MOVE_WAIT_QUIET[why] and w.saidWait ~= why then
      w.saidWait = why
      S._decide("hold", "<indian_red>move " .. tostring(w.dir) .. " held<reset> -- " .. tostring(why)
        .. "; re-sending the moment we can move.", "move")
    end
    return "waiting", why
  end
  w.ableAt = w.ableAt or t
  -- THE STEP RAN AND WE STAND HERE (v4.7.854). Stupidity eats a step without a word, and we waited 1 s for "lost". OURS, 12 raw records of 2026-12-21 to -24: 0.3 s
  -- after the queue ran it and with no change of room a leap was dead 46 times of 46, a tumble 26 of 28 (one began 0.33 s after its run), a walk 79 of 110; the other 31 walks had
  -- said that they are slow ("You slowly hobble east.": up to 2.5 s in 34 of 36). It cost nothing but its turn, so it goes again with the bound of a trip.
  if w.stepAt and t - w.stepAt >= S.MOVE_DEAD_AFTER then
    w.stepAt = nil
    local tries, grabs = tonumber(w.deadTries) or 0, S._graveGrabs
    if tries < S.MOVE_DEAD_TRIES and S.onMoveTripped("the step ran and we are still here") then
      S._graveGrabs = grabs -- the six of the hands stay theirs
      if S._moveWatch then S._moveWatch.deadTries = tries + 1 end
      if w.lost then return "lost", w.lost end
      return "resent", "the step ran and did not move us"
    end
  end
  if w.slowAt and t - w.slowAt < (w.slowFor or S.MOVE_SLOW) then return "pending", "a slow walk is under way" end
  local grace = (w.refused and not w.held) and (tonumber(S.MOVE_REFUSED_GRACE) or 0.3)
    or (tonumber(S.MOVE_LOST_AFTER) or 1.0)
  local since = t - w.ableAt
  if since < grace then return "pending", string.format("able for %.1fs", since) end
  local cause = w.refused and (w.refused:find("^a ") and (w.refused .. " ate the step") or ("refused: must regain " .. w.refused))
    or string.format("not started %.1fs after we could move", since)
  local cap = tonumber(S.MOVE_RESENDS) or 2
  if w.resends >= cap then
    w.lost = cause .. ", after " .. w.resends .. " re-sends"
    S._lowStuck()
    S._decide("hand back", "<indian_red>escape move lost<reset> -- " .. w.lost .. "; the ladder may act.")
    return "lost", w.lost
  end
  local n = w.resends + 1
  S._decide("resend move", "<indian_red>escape move lost<reset> -- " .. cause .. "; re-sending " .. n .. "/" .. cap
    .. " <cyan>" .. tostring(w.dir) .. "<reset>.")
  S._moveResendCarry = n
  local ok, res, why = pcall(w.resend)
  S._moveResendCarry = nil
  if ok and res == false then
    S._moveCannotGo(w, why)
    return "lost", w.lost
  end
  if not ok then S._echo("<grey>re-send failed: " .. tostring(res)) end
  if S._moveWatch == w then -- the re-send did not start its own watch: this one carries on
    w.resends, w.sentAt, w.ableAt, w.refused, w.held, w.ranAt = n, t, nil, nil, nil, nil
    w.stepAt, w.slowAt = nil, nil
  end
  return "resent", cause
end

-- GRAVEHANDS HELD THE WATCHED MOVE (trigger mnemosyne/125 through M.onGraveGrab, v4.7.593). The step ran
-- and failed by chance, and it took 1.0 s of balance. So the same move goes out again at once, into the
-- free queue, which waits for that balance. It is not a lost move: S.GRAVE_RESENDS bounds it, and the two
-- MOVE_RESENDS stay for a move that the game really lost. Returns true when it sent the move again. A
-- sweep step is the explorer's own (M.onGraveGrab), also when an old watch is still open.
-- DIZZINESS THREW US (2026-12-04, the fire elementals death; triggers mnemosyne/109 through M.onDizzyFall).
-- The same shape: the move ran and failed by chance ("The ground seems to tilt and you fall with a thump."
-- on foot; "The world spins dizzyingly around you and you sway upon <mount>, before tumbling in a sprawl
-- from your mount's back." mounted, "Balance used: 2.1s."), so it goes out again into the free queue,
-- which waits for that balance, with the same bound. `w.resend` gets "tripped": a sender that has a
-- cheaper answer to a lost move than to a trip (the Magi kite re-picks its verb instead of the tumble) uses it.
-- "A wall blocks your way." (008 M.onWallBlocked) for a walk out on a hurt leg: a leap is refused on that leg, so the tumble goes. A pull's own step has no mark yet.
function S.onHurtWalkWalled()
  local w = S._moveWatch
  if not w or S.state ~= "pulling" or (w.verb or "walk") ~= "walk" or not jumpFails() then return false end -- a pull's plain step names no verb
  w.hurtWalk = true
  return S.onMoveTripped("a wall stands in the door")
end
function S.onGraveGrab() return S.onMoveTripped("the hands of the grave held us") end
function S.onDizzyFall() return S.onMoveTripped("dizziness threw us") end

function S.onMoveTripped(what)
  local w = S._moveWatch
  if not w or w.lost or S.moveLocked() then return false end
  -- A watch restored from the saved swarm table has no resend function, and an old one is not this
  -- move's (review 2026-12-04): the explorer's own handler takes the fall then.
  if type(w.resend) ~= "function" then return false end
  if (now() - (tonumber(w.sentAt) or 0)) > (tonumber(S.MOVE_WATCH_MAX) or 12) then return false end
  if w.room ~= (M.map and M.map.current) then return false end
  if M.explore and M.explore.moving and not M.explore.tacticalMove then return false end
  local n = (tonumber(S._graveGrabs) or 0) + 1
  if n > (tonumber(S.GRAVE_RESENDS) or 6) then return false end
  S._graveGrabs = n
  S._decide("resend move", "<indian_red>" .. tostring(what) .. "<reset> -- <cyan>" .. tostring(w.dir)
    .. "<reset> again when the balance is back (" .. n .. ").", "move")
  S._moveResendCarry = w.resends
  local ok, res, why = pcall(w.resend, "tripped")
  S._moveResendCarry = nil
  if ok and res == false then -- refused (2026-12-14), as in S._checkMoveWatch: lost, not "sent again"
    S._moveCannotGo(w, why)
    return true
  end
  if not ok then S._echo("<grey>re-send failed: " .. tostring(res)) end
  if S._moveWatch == w then -- the re-send did not start its own watch: this one carries on
    w.sentAt, w.ableAt, w.refused, w.held, w.ranAt = now(), nil, nil, nil, nil
    w.stepAt, w.slowAt = nil, nil
  end
  return true
end

-- "[System]: Your queue is full." (trigger general/003, after its two clears): our entry was never added, or the clear took it. OURS: 16 times in 12 records, and the
-- next step ran about 5 s later. The sweep's own step is the explorer's (008, v4.7.846).
function S.onQueueCleared()
  local w = S._moveWatch
  if not w or w.ranAt then return false end
  return S.onMoveTripped("the queue was full")
end

-- Is the escape we started really under way? "moving", "waiting" or "pending" with a reason, or
-- "lost" with what is wrong. nil when no move is watched (it landed, or nothing was sent).
function S._escapeMoveState()
  if S.moveLocked() then return "moving", "the tumble is under way" end
  local st, why = S._checkMoveWatch()
  if st == "resent" then return "pending", "re-sent: " .. tostring(why) end
  return st, why
end

-- THE GAME'S ANSWERS TO A WATCHED MOVE (trigger mnemosyne/114). Every one of these lines is
-- deleted by a gag (006 and clean-up/002 the refusals, 006 every `[System]` line, 001 and 007 the
-- holds), so the swarm says them in its own words while a move is watched, and at no other time.
-- Printed on tempTimer(0): a print inside the pass of a deleted line can land on the wrong row
-- (bug pattern "deleteLine() + echo + send()", 2026-11-02).
local MOVE_REFUSALS = {
  ["You must regain balance first."] = "balance",
  ["You must regain equilibrium first."] = "equilibrium",
  ["You are recovering equilibrium and cannot move yet."] = "equilibrium",
}
local MOVE_EATEN = {
  ["You are too stunned to be able to do anything."] = "a stun",
  ["Your legs are tangled in a mass of rope and you cannot move."] = "a web",
}
local function sayLater(msg)
  if tempTimer then tempTimer(0, function() S._echo(msg) end) else S._echo(msg) end
end

-- Returns true when the line was about the watched move.
-- Replace the refused leap, without re-entering the one-retreat decision. The room never
-- changed. Each command gets its own free-queue entry, including on a lost-move retry.
local function resendLegEscape(dir)
  local w = S._moveWatch
  if not w or w.dir ~= dir or w.room ~= (M.map and M.map.current) then
    return false, "the refused escape is no longer watched in this room"
  end
  local block = legEscapeWhyNot(w)
  if block then return false, block end
  if S.moveLocked() then return false, "a tumble is already in flight" end
  local verb = S.moveVerb(dir)
  if S._oneLegOut() and verb ~= "tumble" then
    return false, "our icewall blocks the tumble and the leg cannot leap"
  end
  if S._jumpRefused() and verb ~= "tumble" then return false, "our icewall blocks the tumble and the jump is refused" end
  if verb == "tumble" and legEscapeWalled(dir) then return false, "our icewall blocks the tumble" end
  if S.state ~= "idle" or not (M.magiKite and M.magiKite.active and M.magiKite.active()) then
    S.escapeOn()
  else
    ataxiaTemp = ataxiaTemp or {}
    ataxiaTemp.magiKiteHold = now()
  end
  if M.explore and M.explore.on and M._tacticalArm then
    M._tacticalArm(dir, verb == "tumble" and (tonumber(S.TUMBLE_ARM) or 8) or nil)
  end
  sendNoted("queue addclearfull free stand", "the refused escape's replacement")
  sendNoted("queue add free " .. verb .. " " .. dir, "the refused escape's replacement")
  S._noteTumbleSent(verb .. " " .. dir)
  S._watchMove(dir, function() return resendLegEscape(dir) end, verb)
  if verb == "tumble" and jumpFails() then S._moveWatch.legTumble = true end
  return true, nil, verb
end

-- A jump out that the game refused becomes the walk (S._hurtWalks) or the tumble, once; or the move is lost, with the reason. `jump` and `head`
-- are the words for the log. Called by the two readers of a refusal line below.
local function replaceRefusedJump(w, jump, head)
  local block = legEscapeWhyNot(w)
  if block then
    S._moveCannotGo(w, block)
    S._decide("hold", block .. " -- no tumble back into the swarm.", "move")
    return true, block
  end
  if legEscapeWalled(w.dir) then
    -- Keep the panic rule: a tumble cannot cross our own wall. Leave the watch lost so
    -- the existing escape ladder can choose another door, instead of repeating the leap.
    S._moveCannotGo(w, "the game refused the " .. jump .. "; our icewall blocks the tumble")
    S._decide("hold", w.lost .. " -- no tumble into our icewall.", "move")
    return true, w.lost
  end
  if M._disarmMove then M._disarmMove() end
  S._pendingFree = nil
  -- A way out on one hurt leg walks (v4.7.860, S._hurtWalks): the leg broke, or the hamstring was cut, while the jump waited for the balance.
  S._moveResendCarry = w.resends
  local walks = S.state == "pulling" and not S.moveLocked() and S._hurtWalks(w.dir)
  local went, noWhy
  if walks then went, noWhy = S._tacticalGo(w.dir) end
  S._moveResendCarry = nil
  if walks then
    if went == false then S._moveCannotGo(w, noWhy) end
    S._decide(went ~= false and "resend move" or "hold", head .. " -- " .. (went ~= false and ("walking out " .. w.dir) or tostring(noWhy)) .. ".", "move")
    return true, noWhy or "the refused jump was replaced by a walk"
  end
  local ok, why, verb = resendLegEscape(w.dir)
  if not ok then S._moveCannotGo(w, why) end
  S._decide(ok and "resend move" or "hold", head .. " -- "
    .. (ok and ("re-sending once as " .. verb .. " " .. w.dir) or tostring(why)) .. ".", "move")
  return true, why or "the refused jump was replaced by a tumble"
end

local function onEscapeLegRefusal()
  local w = S._moveWatch
  local cur = M.map and M.map.current
  if not w or not cur or w.room ~= cur then return false, "no escape watched from this room" end
  if w.verb ~= "leap" and w.verb ~= "tumble" then return false, "the watched move is not a leap or tumble" end
  local age = now() - w.sentAt
  if age < 0 or age >= (tonumber(S.MOVE_WATCH_MAX) or 12) then return false, "the sent escape expired" end
  if w.legHandled then return true, "this refused escape was already handled" end
  if w.lost then return true, w.lost end
  w.legHandled = true -- before any send: STAND and LEAP can both print the refusal
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.swarmLegRefusedAt = now()
  if w.verb == "tumble" then
    S._decide("stand refused", "the game refused stand on a hurt leg -- the tumble goes on; no second send.", "move")
    return true, "the stand was refused; the tumble needs no legs"
  end
  return replaceRefusedJump(w, "leap", "the game refused the escape's stand/leap on a hurt leg")
end

-- "You can not do that with your legs in their current state." (trigger mnemosyne/160). Only a jump of ours that is
-- watched from this room owns the line: a kick of the player's can print it too. One refusal is answered once: the
-- replacement's own watch says "tumble", a jump that could not be replaced is `lost`, and neither is answered here again.
function S.onHamstrungRefusal()
  local w = S._moveWatch
  local cur = M.map and M.map.current
  if not w or not cur or w.room ~= cur then return false, "no move watched from this room" end
  if not HAM_JUMP[w.verb] then return false, "the watched move is no jump" end
  local age = now() - w.sentAt
  if age < 0 or age >= (tonumber(S.MOVE_WATCH_MAX) or 12) then return false, "the sent jump expired" end
  if S.moveLocked() then return false, "a tumble is in flight" end -- before the watch's next look ends it
  if w.lost then return true, w.lost end
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.swarmHamRefused = { at = now(), mounted = isMounted() and w.verb == "mountjump", verb = w.verb }
  return replaceRefusedJump(w, w.verb, "the game refused the " .. w.verb .. ": hamstrung" .. (isMounted() and ", mounted" or ""))
end
-- The hamstring ended: the GMCP removal (S.onLegAffRemoved), or its line (trigger mnemosyne/160). The fast verb is back,
-- also for a tumble that still waits in the queue; never for one that has started (S._legMendCheck).
function S._hamstringEnded()
  if ataxiaTemp then ataxiaTemp.swarmHamRefused = nil end
  return S._legMendCheck("the hamstring ended")
end

-- A LEG MENDED (2026-12-14 review): the refusal we remember for LEG_REFUSAL_MAX s is over, and the queued tumble is asked
-- again. From the mend line, and from the GMCP removal of a leg affliction (the handler at the end of this file), which
-- comes first. The other leg still answers for itself (legOut).
function S._legMendSeen()
  if ataxiaTemp then ataxiaTemp.swarmLegRefusedAt = nil end
  return S._legMendCheck()
end
function S.onLegAffRemoved(aff)
  if aff == "hamstrung" then S._hamstringEnded(); return true end
  if type(aff) ~= "string" or not aff:lower():find("leg$") then return false end
  local low = aff:lower()
  -- A leg steps down: GMCP removes `damagedrightleg` and THEN adds `brokenrightleg` (2026-11-25_094536_Ficus.log:1250). For that
  -- moment no key says the leg is out. So only the last stage is a mend; after the others the next prompt asks (S.onVitals).
  if not (low:find("^crippled") or low:find("^broken")) then return false end
  S._legMendSeen()
  return true
end

-- A DENIZEN BLOCKED THE STEP OUT: "<name> stops you from moving that way." (trigger 766; CONSIDER: "It will block those who attempt to flee.").
-- OURS, 27 refusals of 2026-12-21 to 23, each of a plain walk: the game rolls the block at each step (a Fomori 3 of 24, Duke Semiro 3 of 7), and
-- no leap, mountjump or tumble was stopped. We are nearly always off balance then (the swing took it). The watch read only the
-- "must regain balance" of our STAND, so it waited for the balance and gave the step more time: the jump went 0.7 to 2.4 s after the balance (median 1.2).
-- So the jump goes into the free queue NOW: it fires with the balance. Not the walk again: off balance the game holds it, and it can be blocked again.
-- Only a watched plain step OUT of the swarm room; on the way back in we stand next door, and the watch does it. It counts as a re-send.
-- IN, HIT, OUT IN ONE ENTRY: the line of its step out can come before the room's own message (12:28:30.718, the message 28 ms later). Then the
-- map still says next door, so the line is kept for the arrival (S._hitRunArrived), which asks here again.
-- THE TIMER: the balance is still to come, so the explorer's timer is the pull's (HOLD_TIMEOUT), not the 5 s of a move that goes at once.
-- True and the verb when it sent, else false and why not.
local BLOCK_KEPT = 0.5
function S.onStepBlocked(who)
  local w = S._moveWatch
  local cur = M.map and M.map.current
  local hr = S._hitRun
  if S.state == "pulling" and hr and hr.inHit and not hr.arrivedIn and cur ~= S.swarmRoom then
    S._blockedIn = { at = now(), who = who }
    return false, "kept for the arrival"
  end
  if not w or cur == nil or w.room ~= cur or w.lost then return false, "no move watched from this room" end
  if S.state ~= "pulling" or cur ~= S.swarmRoom then return false, "not a step out" end
  if S.moveLocked() then return false, "a tumble is in flight" end
  if HAM_JUMP[w.verb] or w.verb == "tumble" then return false, "the watched move is no walk" end
  if w.resends >= (tonumber(S.MOVE_RESENDS) or 2) then return false, "no re-send left" end
  S._moveResendCarry = w.resends + 1
  local ok, res, why = pcall(w.resend)
  S._moveResendCarry = nil
  if ok and res == false then
    S._moveCannotGo(w, why)
    return false, w.lost
  end
  local new = S._moveWatch
  if not ok or not new or new == w then
    if not ok then S._echo("<grey>re-send failed: " .. tostring(res)) end
    return false, ok and "the re-send sent nothing" or tostring(res)
  end
  if new.verb ~= "tumble" and M._tacticalArm then M._tacticalArm(new.dir, HOLD_TIMEOUT) end
  S._decide("resend move", "<indian_red>" .. tostring(who or "a denizen") .. " blocks the way out<reset> -- <cyan>" .. tostring(new.verb) .. " " .. tostring(new.dir)
    .. "<reset> goes with the next balance.", "move")
  return true, new.verb
end

-- The arrival of the in-hit-out entry: the block that its step out met a moment before the room's message.
function S._blockedOnArrival()
  local b = S._blockedIn
  S._blockedIn = nil
  if not b then return false, "no block kept" end
  if now() - b.at > BLOCK_KEPT then return false, "the kept block is old" end
  return S.onStepBlocked(b.who)
end

-- The queue ran the step itself: a look when it must have moved us (S._checkMoveWatch).
-- The run line of the step BEFORE this one can come after our send: the room's GMCP stands in front of the text, and we answer it at once. OURS: 20 of 6,508 run lines came
-- within 0.02 s of our own send, the next at more than 0.05 s, for no answer of the game is that fast.
local RUN_STALE = 0.03
local function stepRan(w)
  if now() - (tonumber(w.sentAt) or 0) < RUN_STALE then return false end
  w.stepAt = now()
  tempTimer(S.MOVE_DEAD_AFTER + 0.01, function() if S._moveWatch == w and w.stepAt then S._checkMoveWatch() end end)
  return true
end
local SLOW_WALK = { "^You slowly hobble ", "^You limp slowly ", "^You begin moving your frozen body slowly ", "^You struggle to move, the very air rebelling" }

-- The walk goes, slowly. `sec`: rubble (008 M.onClamber, trigger 104), 2.1 s on our one record (2026-12-21 13:56:31), and a second step may start the climb again.
function S.onSlowWalk(sec)
  local w = S._moveWatch
  if not w then return false end
  w.slowAt, w.slowFor, w.stepAt = now(), sec, nil
  return true
end

function S.onMoveLine(text)
  -- Trigger 345 feeds these before consulting the affliction tracker. A mend clears only
  -- our temporary refusal evidence; real afflictions still choose the next move themselves.
  if text == "Both of your legs must be free and unhindered to do that." then return onEscapeLegRefusal() end
  -- Restoration prints "Your right leg feels stronger and healthier.", mending "The bones in your right leg mend."
  -- (2026-11-25_094536_Ficus.log:1252 and :1318); GMCP removes the affliction before either line (S.onLegMend below).
  if type(text) == "string" and (text:find("^Your left leg feels stronger and healthier%.")
      or text:find("^Your right leg feels stronger and healthier%.") or text:find("^The bones in your %a+ leg mend%.")) then
    S._legMendSeen()
    return true, "a leg mend cleared the escape refusal"
  end
  if text == "There is already a wall present in that direction." then return S.onWallStands() end
  local w = S._moveWatch
  if not w or type(text) ~= "string" then return false end
  -- A STUN OR A WEB ATE THE STEP (v4.7.846). The queue ran the direction itself and the game's next line refused it: the entry is gone, and
  -- we waited 0.5 to 1.2 s after we were free before the watch called it lost (OURS, 8 times on 2026-12-23). So it goes again on the line that
  -- frees us, with the bound of a trip (S.onMoveTripped); another stun can eat that one too. The stun line comes for every command
  -- of ours, so only right after the direction's own run.
  -- NOT WHILE OUR ENTRY STANDS IN THE QUEUE (`w.waits`: the game said "Added LVMOVE", and has not run it since). A direction that runs or is eaten
  -- then is the OLD queue's, and the entry goes by itself when we are free. OURS, 2026-12-24 20:07:45: the old step out ran into a stun 0.09 s before
  -- our leap was added; the freeing line sent the leap again, both ran, and the second took us one room too far (1 of 29 eaten steps in 13 raw records).
  local ran = text:match("^%[System%]: Running queued %a+ command: (.+)$")
  if ran and ran ~= "LVMOVE" then
    local low, d = ran:lower(), tostring(w.dir or ""):lower()
    if d ~= "" and not w.waits and (low == d or low:sub(-(#d + 1)) == " " .. d) then w.pieceAt, w.eaten = now(), nil; stepRan(w) end
    return false
  end
  if text == "You find no firm ground from which to launch." then -- the jump was sent in the air (S._stillUp)
    ataxiaTemp.mnemStillUpAt = now()
    return S.onMoveTripped("we are still in the air")
  end
  if text == "You move sluggishly into action." then -- aeon, retardation: each command takes about a second, and the next one replaces it (kb/mechanics/denizen-behaviours.md)
    w.stepAt = nil
    return true
  end
  for _, p in ipairs(SLOW_WALK) do
    if text:find(p) then return S.onSlowWalk() end
  end
  if MOVE_EATEN[text] then
    if not w.pieceAt or now() - w.pieceAt > 0.1 then return false end
    w.eaten, w.pieceAt, w.held, w.ableAt, w.stepAt = MOVE_EATEN[text], nil, nil, nil, nil
    w.slowAt = nil
    return true
  end
  if w.eaten and (text == "You are no longer stunned." or text:find("^You have writhed free of your ")) then
    local what = w.eaten
    w.eaten, w.refused = nil, what
    return S.onMoveTripped(what .. " ate the step")
  end
  local kind = MOVE_REFUSALS[text]
  if kind then
    w.refused, w.held, w.ableAt, w.stepAt, w.slowAt = kind, nil, nil, nil, nil
    if w.saidRefused ~= kind then
      w.saidRefused = kind
      sayLater("<indian_red>escape move refused<reset>: must regain " .. kind
        .. " -- re-sending the moment we can move.")
    end
    return true
  end
  local q = text:match("^%[System%]: Running queued (%a+) command: LVMOVE")
  if q then
    w.waits = nil
    if stepRan(w) then w.ranAt = now() end
    S._unqueueMend("the queue ran a move") -- 2026-12-14: the old tumble, or the leap itself (then it does nothing)
    sayLater("<grey>escape move fired from the " .. q:lower() .. " queue.")
    return true
  end
  q = text:match("^%[System%]: Added LVMOVE to your (%a+) queue")
  if q then
    sayLater("<grey>escape move queued on " .. q:lower() .. " (it waits for balance, equilibrium, unbound, unstunned).")
    w.waits, w.eaten, w.pieceAt, w.stepAt = true, nil, nil, nil -- a loss after this line is the watch's (S.MOVE_LOST_AFTER)
    S._legMendCheck() -- 2026-12-14: the leg can have mended while our entry was on its way
    return true
  end
  -- The game HELD a refused piece of the alias for a recovery: it waits, it is not lost.
  local held, hq = text:match("^(.-) was added to your (.-) queue%.$")
  if held then
    local low = held:lower()
    local d = tostring(w.dir or ""):lower()
    if low == "stand" or (d ~= "" and (low == d or low:sub(-(#d + 1)) == " " .. d)) then
      w.held, w.stepAt, w.slowAt = hq, nil, nil
      sayLater("<grey>escape move held by the game for " .. hq .. " (" .. low .. ").")
      return true
    end
  end
  return false
end

-- `behind`: the room behind the door, when the caller took another door than the way we came (S._maybeHitRun).
function S._beginPull(shortBack, longBack, shortFwd, count, mode, behind)
  S._escapeStartedAt = nil -- a pull is a tactic, not an escape: onVitals may still replace it
  local MAP = M.map
  local cur = MAP and MAP.current
  if not cur then return false end
  S.pulls[cur] = (S.pulls[cur] or 0) + 1
  if S.pulls[cur] > MAX_PULLS and S._budgetSpent(cur, S._kindsHere(), count, false) then
    S._decide("hold", "<indian_red>" .. MAX_PULLS .. " pulls spent here<reset> -- fighting this room in place.", "pull")
    S.state = "idle"
    return false
  end
  -- v4.7.370: did the pull shake them? Below the refusal (v4.7.482): a pull that never starts must
  -- leave no record, or the sweep walking on later reads as this pull landing.
  S._noteRetreat(cur)
  S._escaping = nil -- an escape that healed in its funnel room left it set: this step out is a pull's (v4.7.814)
  if ataxiaTemp then ataxiaTemp.mnemOutTumbles = nil end
  -- Snapshot for the hit-and-run progress check on the NEXT assess of this room:
  -- pre-swing count + focused target hp (both improve when the cycle achieves anything).
  do
    local id, hp = S._targetHp()
    if id and not S._idsHere()[id] then id, hp = nil, nil end -- the last room's target: S.decorate names the one that the hit goes to
    S.entrySnap[cur] = { n = count, id = id, hp = hp, g = S._greaterCount(), kinds = S._kindsHere() }
  end
  S.state = "pulling"
  S.mode = mode or "pull"
  -- The caller priced a new wall when none stood. Behind a standing one nobody did: if it goes before our hit does, only Maklak's Promise is worth another
  -- (not when we leave with no hit: S._maybeHitRun).
  S.newWall = not (S.wallRaised and S.wallRaised[cur])
    or (not (S._hitRun and S._hitRun.outFirst) and S._maklakWallable() and S._wallCostWhy(count) == nil)
  S.swarmRoom, S.funnelRoom = cur, behind or select(4, S._backDir()) or M.explore.fromRoom
  S.backShort, S.backLong, S.fwdShort = shortBack, longBack, shortFwd
  S.peakFollowers, S.announcedFollow = 0, false
  -- Arm the one-shot decorator: the next assembled attack gains the escape suffix.
  ataxiaTemp.swarmPullDir = shortBack
  if S._pullFallbackT then pcall(killTimer, S._pullFallbackT) end
  S._pullFallbackT = tempTimer(PULL_ARM_TIMEOUT, function()
    S._pullFallbackT = nil
    -- No swing came (shielded branch / no target / hard aff) -- escape without the hit.
    S._pullNoSwing()
  end)
  local g = S._greaterCount()
  local hr = S._hitRun
  if hr and hr.room == cur then
    -- The hit and run (2026-12-01): the same pull, said as what it is.
    S._decide("hit and run", "<indian_red>HIT AND RUN<reset> -- " .. tostring(hr.why or ("one attack here took " .. tostring(hr.big)))
      .. " (wade " .. tostring((M.run and M.run.ripple) or "?") .. ", " .. hpp() .. "%): "
      .. (hr.outFirst and ("out first, no hit (" .. hr.outFirst .. ")")
        or (S.mode == "wall" and "hit once, wall the door and leap it" or "hit once and step out"))
      .. ", one heal next door, back in (" .. S.pulls[cur] .. "/" .. MAX_PULLS .. ")"
      .. (hr.shedBy and ("; followers: " .. (hr.shedBy == "Roll Hide" and not S._outTumbles() and "no tumble, so they can come"
        or (hr.shedBy .. " sheds them"))) or "") .. ".")
    return true
  end
  S._decide(S.mode == "wall" and "pull and wall" or "pull", (g >= 2 and ("<yellow>" .. g .. " greater elementals<reset> (one at a time) -- ISOLATING: ")
      or ("<yellow>" .. tostring(count) .. " denizens<reset> (>= " .. S.threshold() .. ") -- "))
    .. (S.mode == "wall" and "hit once, WALL the door and leap it" or "hit once and pull back")
    .. " (" .. S.pulls[cur] .. "/" .. MAX_PULLS .. ").")
  return true
end

-- THE PULL WITHOUT ITS SWING. The armed decorator was never consumed (PULL_ARM_TIMEOUT: a shielded
-- branch, no target, a hard affliction), or the hit and run leaves first (2026-12-01: the next blow
-- kills, or we are dying fast). `flush`: `cq all` first, so a round already queued on the server does
-- not take the balance the step needs (S._tacticalGo's reason; never in lava). True when it sent.
function S._pullNoSwing(why, flush)
  if S._pullFallbackT then pcall(killTimer, S._pullFallbackT); S._pullFallbackT = nil end
  if not (S.state == "pulling" and ataxiaTemp.swarmPullDir) then return false end
  ataxiaTemp.swarmPullDir = nil
  -- ORDER MATTERS (v4.7.262). The arm ran BEFORE the bail, so a tumble in flight left
  -- explore.fromRoom/fromDir describing a move that was never transmitted, and
  -- explore.moving set with a timeout armed. The tumble then landed somewhere that is NOT
  -- backShort of the swarm room, and that fabricated anchor was live from then on -- one of
  -- the ways a lava splash came to condemn an edge on the far side of the grid.
  --
  -- A bail must precede the state it would strand. This is the order S._tacticalGo already
  -- uses: lock first, arm second.
  if S.moveLocked() then return false end -- v4.7.243: never cancel a live tumble
  if M._tacticalArm then M._tacticalArm(S.backShort) end
  S.escapeOn(why and "hit and run, no hit" or "pull, no swing") -- v4.7.243: this branch armed nothing at all before
  if flush and not (M.roomLava and M.roomLava()) then sendNoted("cq all", "the pull with no swing") end
  local cmds = S._escapeCmds()
  table.insert(cmds, 1, "stand")
  S._queueMove(cmds)
  S._watchMove(S.backShort, function() return S._tacticalGo(S.backShort) end, (legMoveVerb(cmds, S.backShort)))
  S._decide("escape plain", (why or "no swing came") .. "; escaping plain -> <cyan>" .. S.backShort .. "<reset>.")
  return true
end

-- Called by S.decorate at the moment the pull chain is actually being sent.
function S._onPullSent()
  if S._pullFallbackT then pcall(killTimer, S._pullFallbackT); S._pullFallbackT = nil end
  -- ESCAPE MODE arms HERE, not in _beginPull (v4.7.243). A pull IS a retreat, but its escape
  -- rides ON the next attack -- `ataxiaTemp.swarmPullDir` decorates the assembled round into
  -- "<attack>;<backdir>" as one queued line. Arming the attack gate at _beginPull time would
  -- therefore starve the very swing carrying the step-out, and the pull would degrade to the
  -- PULL_ARM_TIMEOUT fallback every single time. Once the chain is SENT the situation inverts:
  -- another dispatch's `queue addclearfull` would wipe it, which is what this gates.
  S.escapeOn("pull")
  -- Gate further dispatches: the next `queue addclearfull` would wipe the queued chain.
  ataxiaTemp.swarmHold = true
  if S._holdT then pcall(killTimer, S._holdT) end
  S._holdT = tempTimer(HOLD_TIMEOUT, function()
    S._holdT = nil
    ataxiaTemp.swarmHold = nil -- self-clear: a cq all (death/attacked) can destroy the chain
  end)
  -- The move rides the attack chain; arm the explorer's in-flight machinery so ticks
  -- hold and a lost move times out WITHOUT condemning the walked edge. HOLD_TIMEOUT (not
  -- the default 5s): the chain fires on balance regain, and a slow round must not have
  -- the timeout clear the hold while the chain is still legitimately queued.
  if M._tacticalArm and S.backShort then M._tacticalArm(S.backShort, HOLD_TIMEOUT) end
  -- Stale-target hygiene for the room change (re-derived next prompt)...
  found_target = false
  -- ...and the shield-retarget timer must not re-settarget the old mob cross-room.
  if ataxiaTemp.mobshieldtimer then pcall(killTimer, ataxiaTemp.mobshieldtimer); ataxiaTemp.mobshieldtimer = nil end
  -- With its timer gone nothing brings the old target back, and a swap "in progress" keeps a new nightmare from going first (genrunning/002).
  ataxiaTemp.retarget, ataxiaTemp.retargetsecond = nil, nil
end

-- Attack-chain decorators, called from ataxiaBasher_assembleAttack just before its
-- send. (1) One-shot pull/wall escape: append the escape suffix and arm the hold.
-- (2) Persistent kite wrap while flying: "land;<attack>;fly" -- touch ground only
-- for the swing; if FLY turns out to need balance the trailing fly is rejected and
-- we simply fight grounded that round (degrades, never wedges).
-- IS THE NEXT ROUND A PULL'S HIT? (2026-11-30) The same test S.decorate makes before it appends the
-- step out, side-effect-free, so a class round can make that hit a SHORT one (basher/002, the Magi:
-- the staffcast at 1-2 denizens; stormhammer at 3+, user 2026-12-01). The Dyissan death: the pull's hit was `cast stormhammer`
-- (Equilibrium used: 4.69s, OURS), and the escape queued behind it waited that long at 65 -> 49%.
function S.pullHitPending()
  return (ataxiaTemp and ataxiaTemp.swarmPullDir ~= nil and S.state == "pulling"
    and M.map ~= nil and M.map.current == S.swarmRoom) and true or false
end

-- MAY THE PULL'S HIT COST `sec` SECONDS IN HERE (v4.7.848)? By the known blows of who stands here, above the escape line after them. Asked for a hit that
-- hits all of them and costs more than the swing (basher/001 ataxiaBasher_pullHitRider). Hidden or unknown health: no.
function S.hitMayCost(sec)
  local hp, max = hpAndMax()
  if (ataxia_healthHidden and ataxia_healthHidden()) or not (hp and max and max > 0) then return false end
  return hp * 100 / max - S._knownRate() * sec > S.escapeLine()
end

-- `hit` (2026-12-01): the class's own part of the round (basher/001 passes it), kept by a hit and run
-- so its next way back in can carry the same hit (S._hitRunGoIn: in, hit, out in one entry).
function S.decorate(command, sep, hit)
  local strip = ataxiaBasher and ataxiaBasher.shielded and true or nil
  if not strip and tonumber(target) and ataxiaTemp and ataxiaBasher_swingOf then -- the last swing, for a way in with no hit of its own (S._hitRunAim)
    local swing = ataxiaBasher_swingOf(hit, target)
    if swing then ataxiaTemp.mnemLastHit = { hit = swing, target = tonumber(target), at = now(), class = classNow() } end
  end
  if ataxiaTemp.swarmPullDir and S.state == "pulling"
     and M.map and M.map.current == S.swarmRoom then -- a forced move mid-arm would make the backdir bogus
    ataxiaTemp.swarmPullDir = nil
    sep = sep or ";"
    -- WHOM THIS HIT GOES TO (v4.7.848): decided on the arrival's prompt, the pull still knew the last room's target, and the way back in then saw no
    -- progress on the new one (S._pullProgress). A target that nobody has read yet stands at 100%.
    local snap = S.entrySnap and S.entrySnap[S.swarmRoom]
    if type(snap) == "table" and tonumber(target) and (snap.id ~= tonumber(target) or snap.hp == nil) then
      local _, thp = S._targetHp()
      snap.id, snap.hp = tonumber(target), thp or 100
    end
    local hr = S._hitRun
    if hr and hr.room == S.swarmRoom then
      -- A Monk's round that only takes a form or a stance is no hit: kept, it took us in and out of the room up to 11 times with no blow (the review of
      -- v4.7.856).
      hr.hit = (type(hit) == "string" and hit:match("%S") and not (ataxiaBasher_monkNoHit and ataxiaBasher_monkNoHit(hit))) and hit or nil
      hr.hitTarget, hr.hitAt, hr.aim, hr.hitStrip = tonumber(target), now(), nil, strip
      hr.hitBlank = not strip and ataxiaBasher_noBlow and ataxiaBasher_noBlow(hit) or nil
      hr.seen, hr.names = S._idsHere(), S._namesHere()
    end
    -- ONE ENTRY AFTER THE ATTACK (v4.7.515, see S._escapeCmds). The alias goes out now; the queue
    -- line rides the attack's chain as its last piece, so it is sent after the attack's own
    -- `queue addclearfull`. Without the helper, or for a chain that cannot be an alias, the old
    -- raw suffix.
    local cmds = S._escapeCmds()
    local decorated
    local aliased = ataxia_setChainAlias and ataxia_setChainAlias("lvmove", { "stand", unpack(cmds) })
    if aliased then
      -- On the bash alias (ataxia/003, stage A) the round is `lvbash` in the free queue, and an ADDCLEAR
      -- there would delete it: the step out goes in after it, by `queue add`. Raw, as before.
      local onAlias = ataxiaBasher_bashMode and ataxiaBasher_bashMode() == "alias"
      decorated = command .. sep .. (onAlias and "queue add free lvmove" or "queue addclear free lvmove")
    else
      decorated = command .. sep .. table.concat(cmds, sep)
      S._echo("<grey>pull escape sent raw (no chain alias).")
    end
    S._onPullSent()
    S._watchMove(S.backShort, function() return S._tacticalGo(S.backShort) end, (legMoveVerb(cmds, S.backShort)))
    return decorated
  end
  if S.flying and S.state == "funnel"
     and M.map and M.map.current == S.funnelRoom then -- same guard as the pull: no stale wraps after a forced move
    if not S._canFly() then
      S.flying = nil
      return "land" .. sep .. command -- a late affix list can invalidate an already-started kite
    end
    return "land" .. sep .. command .. sep .. "fly"
  end
  return command
end

function S._clearHold()
  if S._holdT then pcall(killTimer, S._holdT); S._holdT = nil end
  ataxiaTemp.swarmHold = nil
end

-- ---------------------------------------------------------------------------
-- THE FUNNEL WINDOW NEEDS ITS OWN CLOCK (v4.7.282)
-- ---------------------------------------------------------------------------
--
-- Live capture -- a 2 second window that took EIGHT:
--
--   13:12:26.370  [swarm] in the funnel room -- fighting what follows (window 2s).
--   13:12:34      [swarm] trickle over (peak followers: 0) -- leaping our wall back in -> n.
--
-- Nothing followed (peak 0), so the room was silent, and two things conspired:
--
--   1. `_enterFunnel` stamped `funnelAt` and scheduled NOTHING. Every recovery state in this
--      file self-ticks on RECOVER_TICK -- eight call sites -- because v4.7.116 learned that an
--      event-driven tick starves in a quiet room. The funnel never got the same treatment, so
--      its deadline was owned by nobody until some unrelated event produced a tick.
--   2. `M._scheduleTick` is LAST-CALL-WINS: it kills the pending timer and arms a new one. So
--      even once the funnel branch computed `remain + 0.1`, any other caller could push it out
--      -- the explorer alone re-arms at 1.5s (no-exit ql) and 3s (told-zero hold). Chained,
--      those turn a 2s window into eight.
--
-- A shared single-slot timer where every caller assumes it owns the schedule cannot hold a
-- deadline. So the funnel keeps its own, exactly as the attack hold keeps `S._holdT`: armed at
-- birth, re-armed whenever combat refreshes the window, killed on reset. `_exploreTick` still
-- re-decides everything when it fires -- this only guarantees that it FIRES.
function S._clearFunnelTimer()
  if S._funnelT then pcall(killTimer, S._funnelT); S._funnelT = nil end
end

function S._armFunnelTimer(delay)
  S._clearFunnelTimer()
  -- 0.1 of margin so `remain` is unambiguously past zero when the tick reads it, rather than
  -- landing on the boundary and rescheduling itself for another lap.
  S._funnelT = tempTimer((tonumber(delay) or FOLLOW_WINDOW) + 0.1, function()
    S._funnelT = nil
    if M._exploreTick then M._exploreTick() end
  end)
end

-- WHO STAYED AT AN EARLIER STEP OUT IS NOT WAITED FOR AGAIN (2026-12-24). The hit and run steps out of one room many times, and each time it waited
-- for the same denizens. In the decision logs of December (OURS, one reader, UNCHECKED) 214 of 226 timed followers stood with us within 0.7 s of the
-- landing. Of 819 waits after a step out of the same room that nobody followed, 783 had nobody and 36 a follower; 34 are timed: 24 came by 0.9 s,
-- 3 more by 1.5 s, 7 later. One who comes when we are on our way back in is one less in there.
-- So: when a wait of FOLLOW_AGAIN s or more ended with nobody, each id that our record last saw in there has stayed; when all who stand in there
-- have, the next wait is FOLLOW_AGAIN s. The first step out of a room keeps its window, and so does each one after which we still carry an affliction.
-- The record is the ripple's (ataxiaTemp.mnemLeftRooms.stayed[room][id]). One seen in another room is off it (S._leftHereNow); one who
-- stayed behind a wall of ours (it stood at our landing, or at the end of the wait) has shown that only behind a wall; a new id, a nightmare that
-- formed in there, or a kill in there that can have called one (S._leftSlain) gives the whole window back.
S.FOLLOW_AGAIN = 0.9 -- s
local function leftIn(room) -- the ripple's record and the room's, when we know who stands in there; or nil
  local T = ataxiaTemp and ataxiaTemp.mnemLeftRooms
  local rec = room ~= nil and type(T) == "table" and T.ripple == rippleNo() and T.rooms[room] or nil
  if not rec or rec.spawned or type(rec.ids) ~= "table" or next(rec.ids) == nil then return nil end
  return T, rec
end
function S._noteStayed()
  local T, rec = leftIn(S.swarmRoom)
  local landed = tonumber(S.funnelAt)
  if not (T and landed and now() - landed >= S.FOLLOW_AGAIN) or (S.peakFollowers or 0) > 0 then return false end
  if S._shedLately(landed) or not S._roomListProven() then return false end -- Roll Hide shed them; or we do not know who is here
  T.stayed = T.stayed or {}
  local set, walled = T.stayed[S.swarmRoom] or {}, ataxiaTemp.mnemFunnelWalled or S._wallBehindUs()
  T.stayed[S.swarmRoom] = set
  for id in pairs(rec.ids) do
    if (T.seen or {})[id] == S.swarmRoom then set[id] = (set[id] == true or not walled) and true or "wall" end
  end
  pcall(S._chaseJudge, true)
  return true
end
function S._allStayed()
  local T, rec = leftIn(S.swarmRoom)
  local set = T and T.stayed and T.stayed[S.swarmRoom]
  if not set or rec.called then return false end
  for id in pairs(rec.ids) do
    if not set[id] or (set[id] == "wall" and not S._wallBehindUs()) then return false end
  end
  return true
end

-- How long the funnel room waits for followers. Behind our own wall, WALL_WINDOW (leakers trickle
-- slower). A hit and run waits FOLLOW_WINDOW behind a wall too (2026-12-01): its wall is Maklak's
-- Promise's or a crowd's, and its way back is "time for one sip" (the sip clock, 4.4 s, is longer).
-- A WALLED FUNNEL OF THE COUNT RULE KEEPS THE PULL'S WINDOW (Gemini review, 2026-12-14). The count rule
-- took the place of the pull in crowded rooms, and its cycle had FOLLOW_WINDOW (2 s): leakers through our
-- wall (and the greater elementals the pull isolates) got no time to trickle in and be killed one by one.
-- A cycle whose only reason is the count waits WALL_WINDOW behind our wall, as the pull did; a cycle of hard
-- hits (the big hit, the room rate, the press) keeps "time for one sip".
function S._funnelWindow()
  -- THE CHASE RECORD (2026-12-21): a hit and run whose room holds only kinds that are known to STAY has nobody to wait for.
  -- Never when the swarm followed a retreat (S._pursued), and never an escape: this is the wait after a step out only.
  if S._shedHere() then return 0, "Roll Hide shed them: nobody comes" end
  if S._hitRunEmptied() then return 0, "nobody was left in there" end
  if S._funnelAllDead() then return 0, "all of them followed us and died here" end
  local hr = S._hitRun
  local long = S.mode == "wall" and (not hr or hr.countOnly) -- shortened by the early way back in only (S._funnelEarly)
  if not long and S._allStayed() and not S._afflicted() and not S._followShortWhyNot(true) then
    return S.FOLLOW_AGAIN, "healthy, and each of them in there stayed at an earlier step out"
  end
  if hr and not S._pursued() then
    local stay, why = S._allStay(hr.kinds)
    if stay then return CHASE_STAY_WINDOW, "no kind there follows (" .. why .. ")" end
  end
  if long then return WALL_WINDOW end
  if not S._followShortWhyNot() then return S.FOLLOW_SHORT, "healthy, and nobody here is waited for longer" end
  return FOLLOW_WINDOW
end

-- THE PLAIN WINDOW, SHORT WHEN WE ARE WELL (2026-12-21). In every decision log of 2026-12-01 to 21 (OURS, the profile's
-- decisions/2026-12-*.log), 301 followers were timed in a 2 s funnel window: 279 were seen by 1.2 s, 7 between 1.2 and
-- 2 s, 15 later (the window had been refreshed); the row is the tick after the follower came, so each came a little
-- sooner (and in the funnel room we are mostly well: UNCHECKED, about 92% at the landing in 2026-12-21). So FOLLOW_SHORT s when our health
-- is at the return bar or over, and the 2 s otherwise. Never behind our wall (leakers come slower), and the whole
-- 2 s whenever the wait has its own reason: the reasons of the early way back in behind a wall (S._funnelWholeWhy), except
-- its last, "the round in there is not known" (that one prices the early return's sum; it says nothing of who follows).
-- The short window is max(1.2, CHASE_JUDGE_AT) = 1.5 s: the chase record judges the landing at CHASE_JUDGE_AT and
-- S._chaseJudge drops its record once we have left the room, so a shorter window never writes "stayed" (review M1; S._noteStayed writes it for its own).
-- A fight in the room restarts the window as before. The reason (a string), or nil: the short window. Side-effect-free.
-- `again`: they all stayed at an earlier step out (S._allStayed answers for the wall), so our wall is no reason.
S.FOLLOW_SHORT = math.max(1.2, CHASE_JUDGE_AT)
function S._followShortWhyNot(again)
  if S.mode == "wall" and not again then return "behind our wall" end
  local has = M.runHasAffix or function() return false end
  if mnemHaemophiliac == true or has("Haemophiliac") then return "Haemophiliac" end
  if has("Dreambound") or has("Dreamcursed") then return "a nightmare can form and follow" end
  local lives = tonumber(M.run and M.run.lives)
  if not lives then return "our lives are not known" end
  if lives <= 1 then return "our last life" end
  if S._pursued() then return "the swarm follows every retreat" end
  local hidden = ataxia_healthHidden and ataxia_healthHidden()
  if hidden then return "our health is hidden (" .. tostring(hidden) .. ")" end
  local hr, snap = S._hitRun, S.swarmRoom ~= nil and S.entrySnap and S.entrySnap[S.swarmRoom] or nil
  local kinds = (hr and hr.kinds) or (snap and snap.kinds)
  if type(kinds) ~= "table" then return "the kinds in there are not known" end
  for _, k in ipairs(kinds) do
    local c, why = S.chases(k)
    if c == true then return why end
  end
  local bar = tonumber(S._cfg().returnAt) or 85
  if hpp() < bar then return "health " .. hpp() .. "% is under the return bar " .. bar .. "%" end
  return nil
end

-- THE EARLY WAY BACK IN BEHIND OUR WALL (v4.7.796; the maintainer, 2026-12-21: "it should just do the math"). The 8 s of
-- WALL_WINDOW were waited out in 19 of 26 walled funnels of the wade 2026-12-21_094634 with no follower at all (OURS), most
-- of them at 85% health or more. In all logs since 2026-12-03, 321 of 336 first followers came within 2 s, and behind a wall
-- 2 of 61 came after 3 s (OURS, UNCHECKED; docs/plans/wade-adaptive-waits.md). So from S.FUNNEL_EARLY_AT s on, a quiet room with
-- balance and equilibrium up, and health for one round of all in there above the escape line (at least 85%), goes back in.
-- From S.FOLLOW_AGAIN s on when they all stayed at an earlier step out (S._allStayed).
-- S._beginReenter keeps every gate of its own. The whole window stays when the sum cannot be done or the wait has its reason:
S.FUNNEL_EARLY_AT = 2
function S._funnelEarlyAt() return S._allStayed() and S.FOLLOW_AGAIN or S.FUNNEL_EARLY_AT end
-- Why this funnel keeps its whole window, whatever our health does; or nil, and one round of the room we left.
function S._funnelWholeWhy()
  if S._funnelWindow() ~= WALL_WINDOW then return "a short window already" end
  local has = M.runHasAffix or function() return false end
  if mnemHaemophiliac == true or has("Haemophiliac") then return "Haemophiliac" end
  if has("Dreambound") or has("Dreamcursed") then return "a nightmare can form and follow" end
  local lives = tonumber(M.run and M.run.lives)
  if not lives then return "our lives are not known" end
  if lives <= 1 then return "our last life" end
  if S._pursued() then return "the swarm follows every retreat" end
  local hidden = ataxia_healthHidden and ataxia_healthHidden()
  if hidden then return "our health is hidden (" .. tostring(hidden) .. ")" end
  local hr, snap = S._hitRun, S.swarmRoom ~= nil and S.entrySnap[S.swarmRoom] or nil
  local kinds = (hr and hr.kinds) or (snap and snap.kinds)
  if type(kinds) ~= "table" then return "the kinds in there are not known" end
  for _, k in ipairs(kinds) do -- a kind that is known to chase is waited for
    local c, why = S.chases(k)
    if c == true then return why end
  end
  local round, _, _, why = S._roomRound(kinds, (hr and hr.count) or (snap and snap.n), true)
  if not round then return "one round in there is not known (" .. tostring(why) .. ")" end
  return nil, round
end

-- "go" and why; "health" and the health it needs, in % (that alone is missing); or nil and why the wait goes on.
function S._funnelEarly()
  local whole, round = S._funnelWholeWhy()
  if whole then return nil, whole end
  local waited = now() - (tonumber(S.funnelAt) or now())
  if waited < S._funnelEarlyAt() then return nil, "a follower may still come" end
  if M._roomHasDenizens and M._roomHasDenizens() then return nil, "a denizen is here" end
  local formed = S._spawnHoldsReentry()
  if formed then return nil, formed end
  local up, down = true, nil
  if M._balEqUp then up, down = M._balEqUp() end
  if not up then return nil, "our " .. tostring(down) .. " is not back" end
  if S._afflicted() then return nil, "not cured" end
  if M._bleeding and select(2, M._bleeding()) then return nil, "bleeding" end
  local hp, max = hpAndMax()
  if not (hp and max and max > 0) then return nil, "our health is not known" end
  local line = S.escapeLine()
  local need = math.max(85, tonumber(S._cfg().returnAt) or 85, math.ceil(line + round * 100 / max))
  -- The need S._beginReenter will apply too (the room's round bar, the tumble's price on ice): else it sends us to recover.
  local more = S._reenterPct(false, S._leapsIn())
  if more then need = math.max(need, math.ceil(more)) end
  if hp * 100 < need * max then return "health", need end
  return "go", string.format("nobody followed in %.1f s; %d%% health, and one round in there (~%d) leaves us above the escape"
    .. " line %d%% (needed %d%%)", waited, math.floor(hp * 100 / max), round, line, need)
end

-- WHY THE WHOLE WINDOW (v4.7.846): one row for each window of WALL_WINDOW s that nothing may shorten. In the wade of 2026-12-23 four of them ran
-- to their end, 17 s at most (OURS), and no row said for which reason: the next wade shows which one costs the time.
function S._funnelSayWhole(window)
  if window ~= WALL_WINDOW then return end
  local why = S._funnelWholeWhy()
  if not why then return end
  local key = tostring(S.funnelAt) .. " " .. why
  if ataxiaTemp.mnemFunnelWhole == key then return end
  ataxiaTemp.mnemFunnelWhole = key
  S._why("hold", "the whole " .. window .. " s next door: " .. why, "back in early")
end

-- When the funnel looks again, `remain` s before its window ends: at S._funnelEarlyAt(), then each 0.4 s, else at the end.
function S._funnelLook(remain)
  if S._funnelWholeWhy() then return remain end
  return math.min(remain, math.max(S._funnelEarlyAt() - (now() - (tonumber(S.funnelAt) or now())), 0.4))
end

-- A quiet room next door where only our health keeps us out: the sip in the wait (030 M._waitSip) may heal us up to `bar` %.
-- The stamp is session state and lives 1 s: whoever waits stamps it again on each look.
function S._sipWait(site, bar)
  if not M._waitSip then return end
  ataxiaTemp.mnemSipWait = { room = M.map and M.map.current, at = now(), site = site, bar = math.min(tonumber(bar) or 90, 100) }
  M._waitSip()
  if M._askVitals then M._askVitals() end
  if ataxiaBasher_bloodshieldQuiet then pcall(ataxiaBasher_bloodshieldQuiet, site, "swarm") end -- up before we go back in
end

-- Does a wall of ours stand on the door between the swarm room and this one, as far as we know? Its note is on either side.
function S._wallBehindUs()
  local note, norm = S.swarmRoom ~= nil and S.wallRaised and S.wallRaised[S.swarmRoom], M.map and M.map.normDir
  if note and (note == true or note == S.backLong or (norm and norm(note) == norm(S.backLong or S.backShort))) then return true end
  return S.fwdShort ~= nil and S._wallOnDoor(S.fwdShort) == true
end

function S._enterFunnel()
  -- We landed, so the order of the wall is over. The game's line comes 2.2 s and more before the next room (28 of 28, OURS): no line, no wall, and no
  -- 8 s behind it (the fifth review of T123, 2026-12-24). We ask for the wall, not whether this call took the note: a step out that was sent again
  -- (S._tacticalGo) had taken it before, and the mode stayed "wall" (the sixth review; 2026-12-21, 10:44:14 to 10:44:19, OURS: `window 8s`, no wall).
  S._forgetUnraised()
  ataxiaTemp.mnemFunnelWalled = S._wallBehindUs() -- it can melt while we wait (S._noteStayed)
  if S.mode == "wall" and not ataxiaTemp.mnemFunnelWalled then S.mode = "pull" end
  S._noteLanding() -- while S._escaping still says what landed
  S._escaping = nil
  S._clearHold()
  S.state = "funnel"
  S.funnelAt = now()
  -- Belt-and-braces: followers' names are already learned from the swarm room's
  -- Items.List, but a never-Listed spawn would be invisible to search_targets --
  -- one quicklook re-Lists the room (the watchdog's own nudge, known-safe).
  send("ql")
  if #S._blockingAffs() > 0 then S._diagnose() end -- v4.7.390, v4.7.846: a phantom must not hold the way back in (S.RECOVER_DIAG's note)
  ataxiaTemp.mnemFunnelDead = {} -- who dies here from now on (S._funnelDeath)
  -- Own the deadline from birth. The `ql` above usually produces a room event and therefore a
  -- tick, but "usually" is what made this a bug: when nothing follows us there is no combat, no
  -- arrival and no target change, so an event-driven tick has nothing to fire it.
  local window = S._funnelWindow()
  S._armFunnelTimer(S._funnelLook(window))
  -- The hit and run's heal counts from here (2026-12-01): one sip or heal after we landed.
  if S._hitRun then
    S._hitRun.landedAt = S.funnelAt
    S._hitRun.inHit, S._hitRun.arrivedIn, S._hitRun.inHitLost = nil, nil, nil -- a cycle landed
    S._hitRun.again, S._hitRun.againAt, S._hitRun.againStamps, S._hitRun.usedEarly = nil, nil, nil, nil
  end
  local _, windowWhy = S._funnelWindow()
  S._funnelSayWhole(window)
  S._decide("funnel", (S._shedHere() and "next door -- Roll Hide shed them, so nobody is waited for"
      or ("in the funnel room -- fighting what follows (window " .. window .. "s" .. (windowWhy and (": " .. windowWhy) or "") .. ")"))
    .. (S._hitRunEmptied() and "; then on with the sweep" or S._hitRun and "; then one heal and back in (hit and run)" or "") .. ".")
end

-- ARE WE FIT TO GO BACK IN? (v4.7.242)
--
-- User, from a death log: "We should've never went back into that room until fully cured!"
--
--   12:50:38  in the funnel room -- fighting what follows (window 2s)
--   12:50:40  trickle over (peak followers: 0) -- re-entering -> w
--
-- Two seconds, at 28% HP, still carrying itching / crippled arm / ANO SLI AST diz and a soft
-- lock -- straight back onto the boss that had just locked us. `_beginReenter` had NO health
-- or affliction gate of any kind: it re-entered on ONE question, "did anything follow?", and
-- "nothing followed" is not the same fact as "we are ready".
--
-- Worse, nothing else caught it. The low-HP ladder runs BEFORE the funnel branch and would
-- have fired at 28% -- but `_beginEscape` needs a back-route, and we were already standing in
-- the room it would have retreated to, so it returned false and fell straight through to the
-- re-entry. The one moment the ladder could not help was the one moment we walked back in.
--
-- The gate is the SAME one the recovery hover uses -- recoverAt% AND affliction-free -- rather
-- than a second opinion invented here. And when we are not ready we do not merely wait: we
-- enter `recovering`, which already knows how to heal on the ground, confirm with DIAGNOSE,
-- fight what arrives (v4.7.482), and give up after RECOVER_MAX. Reusing it means this path
-- inherits every fix those made rather than repeating their bugs.
function S._reenterReady()
  -- returnAt, not recoverAt (v4.7.370, user: "if we are cured and roughly 85 percent health we
  -- should return"). recoverAt stays the bar for landing a HOVER and for a tumble recovery.
  return S._mayReturn()
end

-- Heal on the ground, here, to returnAt and cured (v4.7.378). The same recovery the funnel's
-- not-ready re-entry uses: attacks held while the room is quiet, company hands back to the basher,
-- and the sweep resumes only once we are fit.
-- A room whose way in costs more than our maximum (S._tumbleInWhy), or whose budgets are spent (S._budgetSpent): no way back in, the room is held for the
-- sweep like a room that panicked us twice (ataxiaTemp.mnemPanicRooms, 008 M._panicHeld: every other door
-- first), and the tactic ends. Returns false (the move was not sent).
function S._leaveRoomToSweep(why)
  local room = S.swarmRoom
  if room ~= nil then
    ataxiaTemp = ataxiaTemp or {}
    if type(ataxiaTemp.mnemPanicRooms) ~= "table" then ataxiaTemp.mnemPanicRooms = {} end
    ataxiaTemp.mnemPanicRooms[room] = math.max(tonumber(ataxiaTemp.mnemPanicRooms[room]) or 0, 2)
  end
  S._hitRun = nil
  S._lockReturn = nil -- its way back is this room (Gemini round 5): every caller is covered here
  S._decide("hold", "<indian_red>NOT going back in<reset> -- " .. tostring(why) .. "; the sweep takes another room first.", "back in")
  -- Idle FIRST: S.reset sends `cq all` for an active tactic, and that would take the queued shields and cures
  -- with it (Gemini round 5). Nothing of this tactic is queued: the tumble was never sent.
  S.state = "idle"
  S.reset("not going back in")
  -- Wake the explorer (Gemini round 5): a refusal from the move watch or a free-queue resend has no tick behind it.
  if M._scheduleTick then M._scheduleTick() end
  return false
end

function S._recoverHere(why)
  local s = S._cfg()
  S._clearFunnelTimer()
  S.state = "recovering"
  S.recoverGround = true
  S.recoverStarted = now()
  S.recoverDiagnosed = nil
  S.recoverTarget = tonumber(s.returnAt) or 85
  S._escaping, S._pullRetries = nil, nil
  S._armRecoverHold()
  S._diagnose() -- v4.7.390
  if M._scheduleTick then M._scheduleTick(RECOVER_TICK) end
  S._decide("recover here", "<indian_red>" .. (why or "escaped") .. "<reset> -- healing here to " .. S.recoverTarget
    .. "% and cured before moving on (" .. hpp() .. "% now).")
  return true
end

-- DOES THE WAY BACK IN LEAP OUR WALL? Only one that we know of (2026-12-24, the third review of T123): a cycle can be a "wall" whose order never rose or was
-- deleted with its entry, and a walk costs no balance in there where the leap costs 1.0 s. On ice the way in is a tumble (2026-12-14). A wall noted next door
-- only: S._tacticalGo leaps that one itself (S._reentryWalks).
function S._leapsIn()
  local MAP, sr = M.map, S.swarmRoom
  if S.mode ~= "wall" or S._icyHere(MAP and MAP.current) then return false end
  local note = sr ~= nil and S.wallRaised and S.wallRaised[sr]
  return note == true or (note and (note == S.backLong or (MAP and MAP.normDir and MAP.normDir(note) == S.backLong))) or false
end

-- THE HEALTH THE WAY BACK IN NEEDS BEYOND returnAt, in %, or nil. One owner for S._beginReenter and S._funnelEarly (review
-- 2026-12-21: the early go priced the room's kinds only, then _beginReenter sent us to recover at once).
-- The room's round (ataxiaTemp.mnemRoundNeed, S._hitRunReady) through the hidden-health bar; and a TUMBLE IN IS PRICED
-- BEFORE IT GOES (2026-12-14, S._tumbleInWhy): above our health now but not our maximum, the recovery heals to the price
-- first (Gemini round 3). Above our maximum the refusal is S._tacticalGo's, the one choke point of every move into the room.
function S._reenterPct(hrGo, leapIn)
  local rn = ataxiaTemp and ataxiaTemp.mnemRoundNeed
  local roundPct = (not hrGo and type(rn) == "table" and rn.room == S.swarmRoom
    and rn.ripple == (M.run and M.run.ripple) and tonumber(rn.pct)) or nil
  if roundPct and hpp() >= healBar(roundPct) then roundPct = nil end
  if not hrGo and not leapIn then
    local tw, overMax, pct = S._tumbleInPrice()
    if tw and not overMax and pct then roundPct = math.max(roundPct or 0, pct) end
  end
  return roundPct
end

function S._beginReenter()
  -- THE HIT AND RUN'S WAY BACK (2026-12-01, user: "Time for one sip and go back in"): one heal and a
  -- safe way back (S._hitRunReady), not 85% and cured. Waiting is bounded by HIT_RUN_WAIT_MAX from the
  -- landing; then, or at the ladder's health, the cycle ends and the ordinary gate below decides.
  -- A NIGHTMARE FORMED HERE (S.onSpawnFormed): until the room list shows it, no way back in (SPAWN_LIST_WAIT).
  local spawnWhy = S._spawnHoldsReentry()
  if spawnWhy then
    S._sayOnce("spawn-here", "<indian_red>NOT going back in<reset> -- " .. spawnWhy .. ": fighting it here.", "hold", "back in")
    S._armFunnelTimer(0.5)
    return true
  end
  local hr = S._hitRun
  local hrGo = false
  if S._hitRunEmptied() then return S._hitRunDone() end
  if S._funnelAllDead() then return S._hitRunDone("all of them followed us and died here") end
  S._noteStayed()
  if hr then
    hr.landedAt = hr.landedAt or S.funnelAt or now()
    local ok, why, final = S._hitRunReady()
    local waited = now() - hr.landedAt
    if ok then
      hrGo = true
      S._decide("back in", "<green>HIT AND RUN<reset> -- " .. tostring(why) .. " (" .. hpp()
        .. "%), one round of all in there leaves us above the escape line: back in to hit again.", "heal to " .. (tonumber(S._cfg().returnAt) or 85) .. "%")
    elseif not final and waited < (tonumber(S.HIT_RUN_WAIT_MAX) or 12) then
      if not S._hotSpringsWait("in the hit-and-run wait") then S._boonWait("in the hit-and-run wait") end
      S._sayOnce("hitrun-wait", "<grey>hit and run: waiting next door<reset> -- " .. tostring(why) .. " (" .. hpp() .. "%).",
        "hold", "back in")
      -- "Time for one sip": the server sips only under its line, so above it the clock ran out with no sip (v4.7.796).
      local rn = ataxiaTemp.mnemRoundNeed
      S._sipWait("the hit and run's wait next door", math.max(90, type(rn) == "table" and rn.room == hr.room
        and rn.ripple == (M.run and M.run.ripple) and tonumber(rn.pct) or 0))
      S._armFunnelTimer(0.5)
      return true
    else
      S._hitRun = nil
      S._decide("hold", "<grey>hit and run ends here<reset> -- " .. tostring(why)
        .. (final and "" or (" after " .. string.format("%.0f", waited) .. " s next door"))
        .. ": the ordinary way back (" .. (tonumber(S._cfg().returnAt) or 85) .. "% and cured) decides.", "back in")
    end
  end
  S._forgetUnraised() -- the step out is over: an order with no line raised nothing, so no leap over it on the way in
  -- IN, HIT, OUT (2026-12-01): the way back in carries the hit and the step out, one queue entry.
  if hrGo then
    local went, left = S._hitRunGoIn()
    if went or left then return true end
  end
  if S._spentLeave() then return true end
  -- THE ROOM'S ROUND HOLDS HERE TOO (Gemini review of v4.7.669): the hit and run's 12 s wait handed over to this gate
  -- (85% and cured), and that went back in at 87% into a room whose round needed 96%. The need of that room
  -- (ataxiaTemp.mnemRoundNeed, S._hitRunReady) is the recovery's target, through the hidden-health bar as
  -- every recovery's.
  local leapIn = S._leapsIn()
  local roundPct = S._reenterPct(hrGo, leapIn)
  if not hrGo and (roundPct or not S._reenterReady()) then
    S.state = "recovering"
    S.recoverGround = true
    S.recoverStarted = now()
    S.recoverDiagnosed = nil
    -- This recovery exists to get us back in, so it ends at the bar for going back in.
    S.recoverTarget = math.max(tonumber(S._cfg().returnAt) or 85, roundPct or 0)
    S._armRecoverHold()
    S._diagnose() -- v4.7.390: "still afflicted" may be a phantom; ask the game
    if M._scheduleTick then M._scheduleTick(RECOVER_TICK) end
    S._decide("recover here", "<indian_red>NOT going back in<reset> at " .. hpp() .. "%"
      .. (S._afflicted() and " and still afflicted" or "")
      .. S._bleedWords() .. " -- healing here first.", "reenter")
    return true
  end
  -- The first attack in there is blocked (v4.7.815); the move behind it waits the 0.71 s in its queue.
  if ataxiaBasher_bloodshieldQuiet then pcall(ataxiaBasher_bloodshieldQuiet, "before the way back in", "swarm") end
  S.state = "reenter"
  S._restoreRetreat() -- v4.7.482: going back in, fit, is a new engagement with its own retreat
  local followers = S.peakFollowers or 0
  if S.flying then send("land"); S.flying = nil end
  if leapIn then
    -- The icewall STAYS (user-confirmed): chitin-greaves LEAP clears our own wall
    -- in BOTH directions, so re-entry is a single eq-gated jump -- no melt, no walk.
    -- The standing wall keeps pacing the swarm (a real barrier with Maklak's
    -- Promise) and lets follow-up escapes go leap-only (see _escapeSuffix). It is
    -- melted only when the tactic is done with the room (onTick's empty-room
    -- cleanup) so normal navigation can walk the edge again. If the wall already
    -- broke, the leap still lands -- it is plain movement without an obstacle.
    if not (M._tacticalArm and S.fwdShort) then return S.reset("no tactical mover") end
    if S.moveLocked() then return true end -- v4.7.243
    local listed, noDoor = S._doorListed(S.fwdShort)
    if not listed then return refuseMove("nodoor", "way back in " .. S.fwdShort .. " not sent", noDoor) end
    S.escapeOn() -- v4.7.243: hold the swing until the leap has actually landed us back in
    M._tacticalArm(S.fwdShort)
    -- MOUNTJUMP from the saddle (v4.7.345). Deliberately NOT S.moveVerb: this jump crosses the
    -- wall we raised ourselves, where leap is the confirmed ability and the backflip is not -- so
    -- on foot the verb stays exactly what it was.
    local verb = (ataxiaBasher_mountVerb and ataxiaBasher_mountVerb("leap")) or "leap"
    S._queueMove({ "stand", verb .. " " .. S.fwdShort }) -- one entry (v4.7.515)
    local fwd = S.fwdShort
    S._watchMove(fwd, function() return S._tacticalGo(fwd) end, verb, false)
    if ataxiaBasher_jumpSent then ataxiaBasher_jumpSent(S.fwdShort, verb) end
    S._decide("reenter", "trickle over (peak followers: " .. followers .. ") -- "
      .. (verb == "mountjump" and "mountjumping" or "leaping")
      .. " our wall back in -> <cyan>" .. S.fwdShort .. "<reset>.")
    return true
  end
  if S._tacticalGo(S.fwdShort, "trickle over (peak followers: " .. followers .. ") -- re-entering") == false then
    return S.state == "recovering" -- refused: healing owns the tick, or the sweep goes on now
  end
  return true
end

-- LEAVING SHEDS THE SWARM -- two boons do it (v4.7.447).
--   Roll Hide          (any class): a TUMBLE out of a room sheds all pursuers.
--   Terror of the Skies (dragon):  "Your draconic heritage will prevent non-boss denizens from
--                                   tracking or chasing you." ANY move sheds them -- except the
--                                   boss. User: "As dragon we can leave without them tracking
--                                   which is like roll hide and maklak's promise".
-- Every "does leaving end the fight?" question asks S._shedsPursuers(); the command asks
-- S._shedCmd(dir). Terror's move is a plain step: at once, not a tumble's 4 s. Ice still tumbles
-- (v4.7.370).

-- Is the ripple's boss in this room? Only a KNOWN boss name counts (M.run.boss, from the
-- Objective line); M._isBossName treats an unknown boss as a match, which here would switch
-- Terror off for every room of a ripple whose boss we never read.
function S._isBoss(name)
  local boss = M.run and M.run.boss
  if type(boss) ~= "string" or boss == "" or type(name) ~= "string" or name == "" then return false end
  local a, b = name:lower(), boss:lower()
  return a:find(b, 1, true) ~= nil or b:find(a, 1, true) ~= nil
end
function S._bossHere()
  local dz = ataxia and ataxia.denizensHere
  if type(dz) ~= "table" then return false end
  for _, name in pairs(dz) do if S._isBoss(name) then return true end end
  return false
end

function S._terrorSheds()
  return mnemTerrorSkies == true and not S._bossHere()
end

function S._shedsPursuers()
  return mnemRollHide == true or S._terrorSheds()
end

-- A BOSS ALONE WITH US, ROLL HIDE WITHOUT ACROBAT: THE STEP GOES FIRST, THE TUMBLE AFTER HE CAME ALONG (v4.7.848). Without Acrobat the tumble stays
-- S.TUMBLE_SEC (4 s) beside him, about two of his blows; a step is out at once, and OURS a boss came along on 4 of 32 first ways out without a tumble (see
-- "A BOSS WHO CAME AFTER US ONCE" above). And changes 394 (2026-07-02) says "Boons that lose trackers and similar no longer work on bosses."; it names no
-- boon, and our records hold two tumbles away from a boss, who came along in neither: whether Roll Hide loses him is OPEN (live check 908). He came along once
-- this ripple or summoned us back, his kind is known to follow (S.chases), or Prey: the tumble, as with everybody.
-- IT CHOOSES THE VERB AND NOTHING ELSE. Whether we may leave is S._shedsPursuers, for a boss too: the first cut of this rule took the boon away there, and its
-- re-checks found five states in which 4.7.847 tumbled and nothing at all was sent (docs/reviews/rca-lone-boss-848-2026-12-24.md).
-- Where a step of ours ended he is beside us again, soon or late: the tumble. Read from the landing itself, for the basher asks before S._checkPursuit has
-- judged it, and with the explorer off nothing judges it.
-- `kinds`: another room's (S._outTumbles next door).
-- AND HE MUST HAVE COME WITH US: the record of a walk stands for the whole ripple, so an old pull into this room, minutes before, made the first way out from one
-- who was born here the 4 s tumble (the fourth review of v4.7.849). Did any of those who stood in the room that we walked out of (`w`) come along? `others`: a
-- priest does not count. Who stood there is not known: anybody here counts. The walk keeps its own list (`w.with`, v4.7.853): the note of the rooms that we
-- left is deleted once that room is cleared, which is the usual end of a pull, and it leaves out a kind that ever summoned us.
function S._followedUs(w, others)
  local ids, P, own = w.with, M.priest, ataxiaBasher_isOwnDenizen
  for id, name in pairs((ataxia and ataxia.denizensHere) or {}) do
    if (not ids or ids[tostring(id)]) and not (own and own(name)) and not (others and P and P.isHim and P.isHim(name)) then return true end
  end
  return false
end
function S._bossStepFirst(kinds)
  if mnemRollHide ~= true or S._acrobatHeld() then return false end
  if not kinds then
    S._noteLanding()
    local w = ataxiaTemp and ataxiaTemp.mnemWalkedOut
    if type(w) == "table" and w.room == (M.map and M.map.current) and w.ripple == rippleNo() and S._followedUs(w) then return false end
    kinds = S._kindsHere()
  end
  if #kinds ~= 1 or not S._isBoss(kinds[1]) or S._preyAffix() then return false end
  local f = ataxiaTemp and ataxiaTemp.mnemBossFollows
  if type(f) == "table" and f.ripple == rippleNo() then return false end
  local sm = ataxiaTemp and ataxiaTemp.mnemSummoner -- not S._summonerHere: that one says no while a boon sheds them
  if type(sm) == "table" and sm.ripple == rippleNo() and sm.key == kinds[1] then return false end
  return S.chases(kinds[1]) ~= true
end
-- A CORRUPTED PRIEST AND OUR MANA NEAR HALF (v4.7.849, 032): his next blow kills at any health, and he strikes every 1.5 s. Without Acrobat a tumble
-- stays 4 s beside him, two or three blows; a step is out at once. If he comes along, the next step is as good. Prey: the tumble, as for the boss.
-- With others here only when his next blow does kill (P.kills): at 55% mana the crowd that is killing us would follow the step, and the tumble sheds it.
-- And from 51.5 to 53% mana, where one more blow does not kill yet, ONCE: a crowd that came along after our step follows the next one too. At 33% health we
-- stepped to and fro with all of them behind us, 14 steps and dead, where the tumble shed them (simulated, the third review of v4.7.849). Once means: that
-- step was one away from HIM, at most 15 s ago, and one of the others came with it. 1.5 points: two of his blows (0.66% each at the most)
-- fall into the 4 s of a tumble; with 1 point the third met us under half (simulated, the fourth review).
function S._priestStepFirst(kinds)
  if kinds or mnemRollHide ~= true or S._acrobatHeld() or S._preyAffix() then return false end
  local P = M.priest
  if not (P and P.near and P.near() == true) then return false end
  if ((M._denizenCount and tonumber((M._denizenCount()))) or 1) <= 1 or (P.kills(1.5)) then return true end
  if not (P.kills()) then return false end
  S._noteLanding() -- as S._bossStepFirst: the landing of our last step can be unread yet
  local w = ataxiaTemp and ataxiaTemp.mnemWalkedOut
  return not (type(w) == "table" and w.priest and w.room == (M.map and M.map.current) and w.ripple == rippleNo()
    and now() - (tonumber(w.at) or 0) <= 15 and S._followedUs(w, true))
end
-- THE BASILISK'S GAZE (033): the same. He acts every 2.1 s, and the kill came at the next one: a step is out at once. When somebody came along with our
-- last step into this room, the tumble that sheds them goes, as from a boss.
function S._gazeStepFirst(kinds)
  if kinds or mnemRollHide ~= true or S._acrobatHeld() or S._preyAffix() then return false end
  if not (M.gaze and M.gaze.risk and M.gaze.risk() == true) then return false end
  S._noteLanding()
  local w = ataxiaTemp and ataxiaTemp.mnemWalkedOut
  return not (type(w) == "table" and w.room == (M.map and M.map.current) and w.ripple == rippleNo() and S._followedUs(w))
end
function S._rollTumbles(kinds)
  return mnemRollHide == true and not S._bossStepFirst(kinds) and not S._priestStepFirst(kinds) and not S._gazeStepFirst(kinds)
end

-- MAKLAK'S PROMISE (2026-12-01): "Non-boss denizens can now be impeded by icewalls." (the boon's text,
-- mnemosyne/010; latched by the generic boon flags, mnemosyne/004 M.BOON_FLAGS). It does nothing on its
-- own: it makes OUR icewall a barrier instead of a pace (07-explorer.md: without it denizens walk
-- through). So it sheds followers only when the step out walls the door: the swarm's wall mode, the
-- Bracers of Frost (`point <bracersId> <back>`, then a leap over our own wall), any class that holds
-- them. A boss is not impeded. OURS, 2026-12-23 14:02 to 14:04: four leaps over such a wall, one denizen in there each time, none came (kb/mechanics/mnemosyne-affixes.md).
-- `kinds`: who is in the room next door that we ask about; without it, who is here.
function S._maklakWalls(kinds)
  if mnemMaklaksPromise ~= true then return false end
  if type(kinds) ~= "table" then return not S._bossHere() end
  for _, k in ipairs(kinds) do if S._isBoss(k) then return false end end
  return true
end

-- May this room's step out raise (or leap) a Maklak wall? The boon, the icewall setting, and not icy
-- (the jump slips on ice, v4.7.370). Terror of the Skies sheds them without a wall. Roll Hide only with a tumble (v4.7.814).
-- `kinds`: for the swarm's room, asked from next door.
function S._maklakWallable(kinds)
  if not S._maklakWalls(kinds) or S._terrorSheds() then return false end
  if not S._icewallOn() then return false end
  return not S._icyHere(kinds and S.swarmRoom or M.map and M.map.current)
end

-- ROLL HIDE HELD: DOES THIS STEP OUT TUMBLE? (v4.7.814; the maintainer, 2026-12-22: "We dont need to funnel if we have boons that
-- prevent them from following like roll hide. We need to walk out to get them to follow"; "if we are trying to funnel, then walk
-- out, else if we are trying to escape then tumble or whatever we have the boon for".) A tumble sheds them and takes 5.5 s of balance (48 of
-- 49 tumbles of that wade, OURS): one hit in about 7 s, and next door we waited for followers that could not come. A walk takes none.
-- FUNNEL: a pull, and a hit and run for the count alone. It walks, unless one round of all in there leaves us at the escape line.
-- ESCAPE: out with no hit, dying fast, a lock forming, Prey (all of them track a walk), a swarm that followed the last way out, a
-- denizen that summons us back (none did after a tumble: S._summonerHere), or hidden health. And the hit and run for hard hits runs to HEAL: it
-- tumbles from a kind that is known to follow (S.chases), under the return line (returnAt), or when two rounds (one for the hit's balance, one next door) reach the escape line.
-- The panic, the ladder and the lock retreat do not ask here: they are escapes. True (tumble) or false (walk), and why. No side effect.
function S._outTumbles()
  local hr = S._hitRun
  local nextDoor = S.swarmRoom ~= nil and M.map ~= nil and M.map.current ~= S.swarmRoom
  local snap = S.swarmRoom ~= nil and S.entrySnap and S.entrySnap[S.swarmRoom] or nil
  local kinds = nextDoor and ((hr and hr.kinds) or (snap and snap.kinds) or {}) or S._kindsHere()
  local sm = ataxiaTemp and ataxiaTemp.mnemSummoner
  if type(sm) == "table" and sm.ripple == ((M.run and tonumber(M.run.ripple)) or 0) then
    for _, k in ipairs(kinds) do
      if k == sm.key then return true, tostring(sm.name) .. " summons us back from a walk" end
    end
  end
  -- Before every reason to get away: this tumble would stay 4 s beside him.
  if S._bossStepFirst(kinds) then return false, "the boss is alone in there: a walk is out at once, a tumble stays 4 s, and he rarely follows a first step" end
  if not nextDoor and S._priestStepFirst() then return false, "a corrupted priest is here and our mana is near half, where his blow kills: a walk is out at once, a tumble stays 4 s" end
  if not nextDoor and S._gazeStepFirst() then return false, "the basilisk's gaze, and four afflictions of the mind or more: a walk is out at once, a tumble stays 4 s" end
  if hr and hr.outFirst then return true, "we leave with no hit (" .. tostring(hr.outFirst) .. ")" end
  if S.dyingFastRecent() then return true, "dying fast" end
  local stage, label = S._lockStage()
  if stage >= 1 then return true, label end
  if S._preyAffix() then return true, "Prey: they all track a walk" end
  if S._pursued() then return true, "the swarm followed the last way out" end
  local hidden = ataxia_healthHidden and ataxia_healthHidden()
  if hidden then return true, "our health is hidden (" .. tostring(hidden) .. ")" end
  local hp, max = hpAndMax()
  if not (hp and max and max > 0) then return true, "our health is not known" end
  local pct, back = math.floor(hp * 100 / max), tonumber(S._cfg().returnAt) or 85
  -- WITHOUT ACROBAT THE TUMBLE ITSELF STAYS IN THERE (review of v4.7.848): S.TUMBLE_SEC (4 s), 58% of our health where they deal 145% in 10 s. A walk
  -- is out in 0.2 s, and who follows it hits us next door. So from a room that is known to be deadly we walk, at any health; the reasons above (no hit,
  -- dying fast, a lock, Prey, a swarm that followed, a summoner, hidden health) tumble as before.
  if not S._acrobatHeld() and S._knownDeadly(kinds) then
    return false, string.format("a tumble stays %d s in there, about %.0f%% of our health: a walk is out at once (%d%%)", S.TUMBLE_SEC, S._knownRate(kinds) * S.TUMBLE_SEC, pct)
  end
  local heals = hr ~= nil and not hr.countOnly
  if heals and pct < back then return true, "we leave to heal (" .. pct .. "%, under " .. back .. "%)" end
  if heals then -- one or two hard hitters that follow a walk are under the crowd's count: no heal next door, and no second cycle
    for _, k in ipairs(kinds) do
      local c, cwhy = S.chases(k)
      if c == true then return true, "we leave to heal, and " .. tostring(cwhy) end
    end
  end
  local round, n = S._roomRound(kinds, nextDoor and ((hr and hr.count) or (snap and snap.n)) or nil, nextDoor)
  if not round then
    if pct < back then return true, "the blows in there are not known, and we have " .. pct .. "%" end
    return false, "they follow a walk, and we fight them next door (" .. pct .. "%)"
  end
  local rounds, line = heals and 2 or 1, S.escapeLine()
  local after = math.floor((hp - rounds * round) * 100 / max)
  if after <= line then
    return true, string.format("%d round(s) of the %d in there (~%d each) leave %d%%, at the escape line %d%%", rounds, n, round, after, line)
  end
  return false, string.format("they follow a walk, and we fight them next door (%d%%, and %d%% after %d round(s))", pct, after, rounds)
end

-- THE GAME SAYS THAT THEY LOST US (trigger mnemosyne/162, "Your inelegant departure sends your pursuers reeling in confusion."; 52 of 54
-- tumbles of the wade 2026-12-22, each in the landing's packet). So nobody is waited for (S._funnelWindow), and who does not come
-- says nothing about its kind (the chase record). It can come before or after the funnel starts.
local SHED_FRESH = 3 -- s before the funnel's start that still belong to this landing
function S.onShed()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.mnemShedAt = now() -- session state
  S._chasePend = nil
  ataxiaTemp.mnemWalkedOut = nil -- it was a tumble: used
  if S._retreat then S._retreat.chaseIds = nil end
  if S.state == "funnel" then S._armFunnelTimer(0.1) end
end
function S._shedLately(landed)
  local at = tonumber(ataxiaTemp and ataxiaTemp.mnemShedAt)
  return at ~= nil and landed ~= nil and at >= landed - SHED_FRESH and at <= now()
end
function S._shedHere() return S._shedLately(tonumber(S.funnelAt)) and (S.peakFollowers or 0) == 0 end

-- AFTER A SHED WE WAIT FOR OUR OWN BALANCE, NOT FOR FOLLOWERS (v4.7.814, its review). The tumble took 5.5 s of it, so no way back in
-- goes before that. Decided at the landing, the way back in named its step out from the old health (a tumble at 72%, though we were at
-- 98% when it went), its move watch of 5 s ran out before the entry could go, and the DIAGNOSE had no time to answer.
local SHED_BAL_MAX = 8 -- s from the landing: a balance reading that never comes back does not hold us
function S._shedBalanceWait()
  if not (S._shedHere() and M._balEqUp) then return false end
  if now() - (tonumber(S.funnelAt) or 0) >= SHED_BAL_MAX then return false end
  local up, down = M._balEqUp()
  if up then return false end
  if ataxiaTemp.mnemShedBalAt ~= S.funnelAt then -- one row for each landing
    ataxiaTemp.mnemShedBalAt = S.funnelAt
    S._why("hold", "Roll Hide shed them: healing next door until our " .. tostring(down) .. " is back", "back in")
  end
  if not S._hotSpringsWait("in the wait for the tumble's balance") then S._boonWait("in the wait for the tumble's balance") end
  S._sipWait("the wait for the tumble's balance", 95)
  S._armFunnelTimer(0.2)
  return true
end

-- DO FOLLOWERS END THE HIT AND RUN? (user, 2026-12-01: "Denizens can follow us out, but if we have
-- specific boons it will work out well. Roll Hide, Maklak's Promise, etc.") The boon whose step out
-- sheds or blocks them, or nil (then a followed swarm ends it, as before). `noWall`: the step out
-- raises no new wall (out first, no hit), so Maklak counts only for a wall that already stands. `kinds`: who is in there, asked from next door.
function S._hitRunShedBy(noWall, kinds)
  if S._terrorSheds() then return "Terror of the Skies" end
  if mnemRollHide == true then return "Roll Hide" end
  if S._maklakWalls(kinds) then
    local cur = M.map and M.map.current
    local room = (S.state ~= "idle" and S.swarmRoom) or cur
    if room and S.wallRaised and S.wallRaised[room] then return "Maklak's Promise" end
    if not noWall and S._maklakWallable(kinds) then return "Maklak's Promise" end
  end
  return nil
end

-- The move that sheds them. Terror: a plain step, unless the room is icy. Roll Hide: a tumble, but the step first from a boss alone, a priest or the basilisk (S._bossStepFirst and its two brothers).
function S._shedCmd(dir)
  local cur = M.map and M.map.current
  local icy = S._icyHere(cur)
  -- Both legs out: a plain step is refused, so tumble (v4.7.513).
  if (S._terrorSheds() or ((S._bossStepFirst() or S._priestStepFirst() or S._gazeStepFirst()) and not S._wallOnDoor(dir))) and not icy and not S._legsOut() then return dir end
  return "tumble " .. dir
end

-- Roll Hide panic: at panic HP with the boon up, tumble out -- the boon sheds ALL
-- pursuers. Terror of the Skies (v4.7.447) takes the same path with a plain step.
--
-- DIRECTION: back into the room we just CLEARED, first choice (user, 2026-08-03:
-- "we should tumble out into the room we just cleared"). That room is the one place on
-- the grid we know is empty, and since Roll Hide drops every pursuer we arrive there
-- alone -- which is the whole point of tumbling rather than walking. `S._backDir()` is
-- the validated route to it (planar, adjacency-checked against the reported-exit graph,
-- never "up" into the holding room), and it is the same machinery the escape ladder's
-- indoor retreat already uses.
--
-- Only if there is no validated back-route do we fall back to the old heuristic: any
-- planar exit that is not toward the swarm room and not into our own icewall. That is
-- strictly worse -- an unexplored room can hold anything -- but it still beats dying in
-- place, which is what the fallback exists for.
-- NOT OUR OWN WALL WHILE THE GAME REFUSES THE LEAP (2026-12-21). With one exit the fallback was that door: at 14% health the ladder
-- sent "leap s" every 2 s into the refusal, and because there was "a route" the basher's last stand never raised the shield.
-- `tumbles`: the caller tumbles through the door whatever stands there (S.panicTumbleReady), so for it the door stays. A wall
-- noted only on the far side stays too: S.moveVerb answers a tumble there, not the refused leap.
function S._panicDir(tumbles)
  local MAP = M.map
  -- The back edge is very often the WALLED one -- the indoor icewall tactic raises its wall
  -- on exactly that edge and LEAPS over it, so a plain `tumble <back>` would walk into our
  -- own ice and fail, wasting the panic and its 10s cooldown at the worst possible moment.
  -- (Caught by the existing fight-in-place test, which is why it was written.) Check the
  -- wall before preferring the cleared room; if it is walled, fall through to the heuristic
  -- below, which already excludes it.
  local walledLong = MAP and S._wallStands(MAP.current)
  local walledShort = (type(walledLong) == "string" and MAP and MAP.shortDir
    and MAP.normDir and MAP.shortDir(MAP.normDir(walledLong))) or nil
  local back = S._backDir and select(1, S._backDir())
  -- FWDSHORT IS A DOOR OF THE FUNNEL ROOM (2026-12-03, from a death). A re-entry that lands goes idle
  -- without S.reset, so a hit and run's "se" outlived it; three rooms later the panic shut out "se",
  -- the cleared room behind us, and tumbled w into two more horrors. Honour it only in that room.
  -- In that room it holds in EVERY state (review, v4.7.598): a lost re-entry goes idle there with
  -- the swarm next door, and without the exclusion the swarm door (rank 2) beat an unseen one.
  local fwdShort = (MAP and MAP.current ~= nil and MAP.current == S.funnelRoom) and S.fwdShort or nil
  -- "BACK" CAN BE THE FIGHT ROOM (v4.7.444, from a death). `_backDir` reverses the LAST move. When
  -- the panic fires just after a retreat has landed, the last move WAS the retreat, so "back" is
  -- the room we fled: a 43% escape leapt north, the panic fired at 22% in the north room, and the
  -- tumble went south into the unbound fog elemental that killed us. The ranked scan below skips
  -- that door; this preference returned before it. Take "back" only when it leads to a CLEARED room
  -- (rank 1: visited, not just fled, not the swarm room) and is not the way into the swarm.
  if back and back ~= walledShort and back ~= fwdShort and S._exitRank(back) == 1 then
    return back
  end
  local room = MAP and MAP.rooms and MAP.current and MAP.rooms[MAP.current]
  if not (room and room.exits) then return nil end
  local fwd = fwdShort and MAP.normDir and MAP.normDir(fwdShort)
  -- Also avoid tumbling INTO our own standing icewall (fight-in-place panic in a
  -- walled room): wallRaised stores the walled edge's LONG dir for this room.
  local walled = S._wallStands(MAP.current)
  walled = (type(walled) == "string" and MAP.normDir and MAP.normDir(walled)) or nil
  -- Sorted for the same reason the lava exit chooser is (v4.7.254): an unordered scan means
  -- the same room can tumble a different way on different runs, which is unreadable in a log.
  local dirs = {}
  for d in pairs(room.exits) do dirs[#dirs + 1] = d end
  table.sort(dirs)

  -- THE BEST DOOR, NOT THE FIRST ONE (v4.7.378). This used to return the first acceptable exit in
  -- sorted order. From a death: two last-resort escapes both went `e`, alphabetically, into rooms
  -- we had never cleared -- the second held a monstrosity of flesh that flattened us on arrival.
  -- Now a room we have cleared beats a room we have only seen, and both beat an unexplored one
  -- (S._exitRank). Sorted order still breaks ties, so the same room still picks the same door.
  local fallback, best, bestRank
  for _, d in ipairs(dirs) do
    -- Lava is excluded OUTRIGHT, not merely deprioritised like the forward and walled edges:
    -- tumbling into 6,874 unblockable is worse than any fight we are fleeing (v4.7.256).
    if MAP.OFFSETS and MAP.OFFSETS[d] and not (M.edgeIsLava and M.edgeIsLava(MAP.current, d)) then
      if d ~= fwd and d ~= walled then
        local rank = S._exitRank(MAP.shortDir(d))
        if not best or rank < bestRank then best, bestRank = MAP.shortDir(d), rank end
      elseif tumbles or not (d == walled and wallShut(MAP.shortDir(d))) then
        fallback = MAP.shortDir(d)
      end
    end
  end
  return best or fallback
end

-- A ROOM AN ESCAPE LEFT WITH ITS TARGET ALIVE (2026-12-14, death 14:55:25, ripple 39). An escape this
-- ripple left `room` (S._expectReturn: armed, with the target it left, leftId) and we have not been back
-- to judge it (a judged return disarms it, S._entryWatch). Its denizen is still there, however long ago
-- we left: 59.6 s after a Roll Hide tumble out of 70041, the panic ranked it "cleared" (S.FLED_MEMORY had
-- passed) and tumbled back next to the elemental we had left at 46%. The mark ends with the ripple
-- (EB.ripple) and when that denizen is slain (S.onSlain). Side-effect-free: it never creates the state.
function S._leftAlive(room)
  local EB = ataxiaTemp and ataxiaTemp.escapeBound
  if room == nil or type(EB) ~= "table" or type(EB.rooms) ~= "table" then return false end
  if EB.ripple ~= ((M.run and tonumber(M.run.ripple)) or 0) then return false end
  local rec = EB.rooms[room]
  return rec ~= nil and rec.armed == true and rec.leftId ~= nil and rec.leftLanded == true and not S._cameAlong(room)
end

-- THE MARK'S OWN WATCH (Gemini round 2, 2026-12-14), on every prompt and room change, the explorer on or off
-- (S.onVitals both branches, the gmcp.Room handler):
--   * an escape that started (S._expectReturn) counts only once we stand in another room within
--     S.LEFT_LAND_WINDOW s (the move can wait for balance); one that never left drops its mark;
--   * standing in a marked room whose denizen list is PROVEN this room's (S._roomListProven) and empty
--     clears the mark: we walked back in and it is clear. With more than one left, or no target reading
--     (S.LEFT_UNREAD), this is the way the mark ends (a slain line alone cannot tell).
S.LEFT_LAND_WINDOW = 15
function S._leftAliveWatch()
  local EB = ataxiaTemp and ataxiaTemp.escapeBound
  if type(EB) ~= "table" or type(EB.rooms) ~= "table" then return end
  if EB.ripple ~= ((M.run and tonumber(M.run.ripple)) or 0) then return end
  local cur = M.map and M.map.current
  local t = now()
  -- Up in a hover we are still over this room (Gemini rounds 3 and 4): no "never left", and the sky's empty
  -- list is no reading of the room. Just landed: S.ARRIVE_SETTLE first, so S._entryStall judges the return.
  local up = S.flying or (S._gmcpFlying and S._gmcpFlying())
  local A = ataxiaTemp and ataxiaTemp.roomArrival
  local arrivedAt = type(A) == "table" and tonumber(A.at) or nil
  local settle = tonumber(S.ARRIVE_SETTLE) or 1.5
  local settling = arrivedAt and (t - arrivedAt) < settle
  -- "Never left" waits for S._entryStall's own window too (Gemini round 5): settle + ENTRY_WAIT after a landing.
  local judging = arrivedAt and (t - arrivedAt) < (settle + ENTRY_WAIT)
  for room, rec in pairs(EB.rooms) do
    if rec.leftId ~= nil and not rec.leftLanded then
      local since = t - (tonumber(rec.leftAt) or t)
      if cur ~= nil and cur ~= room and since >= 0 and since <= S.LEFT_LAND_WINDOW then
        rec.leftLanded = true
      elseif since > S.LEFT_LAND_WINDOW and not up and not judging then
        rec.leftId, rec.leftHp, rec.leftCount, rec.leftAt = nil, nil, nil, nil
        S._why("note", "room " .. tostring(room) .. ": the escape never left it -- no 'left alive' mark")
      end
    end
  end
  local rec = cur ~= nil and EB.rooms[cur]
  -- The list must be stamped after the last arrival or landing (S._noteRoomArrival restamps on a landing): the
  -- sky's empty list, read just after we land, is no reading of the room (Gemini round 5).
  local listAt = tonumber(ataxiaTemp and ataxiaTemp.denizensRoomAt)
  local fresh = listAt ~= nil and (arrivedAt == nil or listAt >= arrivedAt)
  if rec and rec.leftId ~= nil and not up and not settling and fresh and S._roomListProven()
     and not (M._roomHasDenizens and M._roomHasDenizens()) then
    rec.leftId, rec.leftHp, rec.leftCount, rec.leftAt, rec.leftLanded = nil, nil, nil, nil, nil
    S._why("note", "room " .. tostring(cur) .. ": back in, and no denizen is here -- the room ranks as cleared again")
  end
end

-- Our target died ("You have slain ...", basher trigger 340 Slain): a room an escape left it in is no
-- longer "left alive" (S._leftAlive). The id is the dead one's own (update_stuff/003 ataxia_corpseId), or the basher's `target` when the game named none.
-- Only this ripple's marks that still stand (armed), and only when ONE denizen was left there
-- (rec.leftCount, Gemini review 2026-12-14): with more, or a count not known, the others may still be
-- there and the mark stays. Returns the number of marks cleared. `corpse`: the id is the corpse's own (S._noteSlain).
function S.onSlain(id, name, away, corpse)
  if id ~= nil then pcall(S._leftSlain, id, name, away) end
  pcall(S._funnelDeath, name, away) -- v4.7.846
  pcall(S._chaseSlain, id) -- a slain denizen neither followed nor stayed (the chase record)
  -- A KILL IN ANOTHER ROOM (trigger mnemosyne/144, no corpse in our hands) names no id; ours is the basher's target.
  -- If that target stands in our room's live list, or in our room's ids saved on a prompt (S._noteRoomIds), it is one
  -- of HERE: still alive, or killed here before (the basher's `target` is not cleared after a kill; Opus review of
  -- b0594b4e: a follower killed in the waiting room, then a kill next door placed the nightmare here). It is not the
  -- one that died there: the victim is not known, nothing changes, and the guess decides.
  if away and id ~= nil then
    local n = tonumber(id)
    local dz = (ataxia and ataxia.denizensHere) or {}
    local cur = M.map and M.map.current
    local rec = ataxiaTemp and ataxiaTemp.mnemRoomIds
    local live = listIsThisRoom() and (dz[n or id] ~= nil or dz[tostring(id)] ~= nil)
    local saved = n and cur ~= nil and type(rec) == "table" and rec.room == cur and type(rec.ids) == "table" and rec.ids[n]
    if live or saved then
      if ataxiaTemp then ataxiaTemp.mnemLastSlain = nil end
      S._why("note", "a kill in another room, but our target (" .. tostring(id) .. ") is one of this room ("
        .. (live and "it stands here" or "seen here") .. "): the victim is not known")
      return 0
    end
  end
  if id ~= nil then pcall(away and S._hitRunSlain or S._hitRunDeadHere, id, name) end
  pcall(S._noteSlain, id, name, away, corpse) -- where the victim was: a nightmare that forms from this kill forms there (S._spawnPlace)
  local EB = ataxiaTemp and ataxiaTemp.escapeBound
  if id == nil or type(EB) ~= "table" or type(EB.rooms) ~= "table" then return 0 end
  if EB.ripple ~= ((M.run and tonumber(M.run.ripple)) or 0) then return 0 end
  local cleared = 0
  for room, rec in pairs(EB.rooms) do
    if rec.armed == true and rec.leftId ~= nil and tostring(rec.leftId) == tostring(id) then
      local ls = ataxiaTemp.mnemLastSlain -- the victim's room, for a nightmare that forms from this kill
      if type(ls) == "table" and ls.id == tonumber(id) then ls.leftRoom = room end
      local n = tonumber(rec.leftCount)
      if n and n <= 1 then
        rec.leftId, rec.leftHp, rec.leftCount = nil, nil, nil
        cleared = cleared + 1
        S._why("note", "room " .. tostring(room) .. ": the denizen we left there (" .. tostring(id)
          .. ") is slain -- the room ranks as cleared again")
      else
        if n then rec.leftCount = n - 1 end
        S._why("note", "room " .. tostring(room) .. ": the denizen we left there (" .. tostring(id) .. ") is slain, but "
          .. (n and (n .. " were left there") or "the count left there is not known") .. " -- it stays a room we left alive")
      end
    end
  end
  return cleared
end

-- ONE OF THE CYCLE'S ROOM FOLLOWED US AND DIED BESIDE US (the review of 4.7.858): no aim any more. The basher's `target` still names him, so the way in went out
-- with a blow at the dead one while another stood ready in there: 1 to 20 s after his death, 56 orders in 13 raw records of 2026-12-21 to -24 (OURS, sent twice
-- for some), one of them since v4.7.849. The count and the kinds stay: S._funnelAllDead counts the deaths here against them, and a death may not count twice.
function S._hitRunDeadHere(id, name)
  local hr, cur, n = S._hitRun, M.map and M.map.current, tonumber(id)
  local key = ataxiaBasher_mobKey and ataxiaBasher_mobKey(name)
  if type(hr) ~= "table" or not n or not key or cur == nil or hr.room == nil or cur == hr.room then return false end
  if type(hr.names) ~= "table" or ataxiaBasher_mobKey(hr.names[n]) ~= key then return false end
  hr.gone = hr.gone or {}
  hr.gone[n] = now()
  return true
end

-- 1 = a visited room we did not just flee (cleared: the sweep leaves a room only once it is
-- clear), 2 = a visited room we just fled or are fighting in, 3 = unexplored (anything at all),
-- 4 = a room an escape left this ripple with its denizens alive (S._leftAlive): a KNOWN live denizen is
-- worse than an unknown room (the maintainer's ruling after the 14:55 death, 2026-12-14), so it comes last.
local RANK_LABEL = { "a cleared room", "a room we just left", "unexplored", "a room we left with denizens alive" }
function S._exitRank(dirShort)
  local MAP = M.map
  local dest = exitDest(dirShort)
  local r = dest and MAP and MAP.rooms and MAP.rooms[dest]
  if not (r and r.visited) then return 3 end
  if S._leftAlive(dest) or S._fledDeadly(dest) then return 4 end -- 2026-12-14: the fled room that kills us, last too
  local f = S._fled
  local fledHere = f and f.room == dest and (now() - (tonumber(f.at) or 0)) < (tonumber(S.FLED_MEMORY) or 30)
  if fledHere or dest == S.swarmRoom then return 2 end
  return 1
end
function S._exitRankLabel(dirShort) return RANK_LABEL[S._exitRank(dirShort)] end

-- Is HP into panic territory? EITHER line triggers -- see the panicHp note in _cfg.
-- `hp` is a percentage; `ataxia.vitals.hp` is the absolute reading the floor compares.
function S._panicHpHit(hp)
  hp = tonumber(hp) or hpp()
  if hp <= S.panicLine() then return true end
  local floor = S.panicFloor()
  if floor <= 0 then return false end
  local raw = (ataxia_effHp and ataxia_effHp()) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.hp)
  -- A missing or blackout reading must never fake a panic: 0 here means "unknown", and
  -- the percentage branch above is already the general safety net.
  if not raw or raw <= 0 then return false end
  return raw <= floor
end

-- ---------------------------------------------------------------------------
-- VITALISING TINCTURE (v4.7.241)
-- ---------------------------------------------------------------------------
-- "Imbibing a nutritional formulation heals you for 33% of your maximum health. This effect
-- has a 20 second cooldown."
--
-- A THIRD of maximum health on a twenty-second cooldown is the largest single heal available
-- anywhere in this system -- roughly 6,000 at the pools these fights run at -- and the escape
-- ladder did nothing with it. Every death log in this project ends with the ladder retreating
-- correctly and losing the race anyway; this is the one lever that changes the arithmetic
-- rather than the geometry.
--
-- THE COMMAND IS NOT SHIPPED, DELIBERATELY. I do not know what actually imbibes a nutritional
-- formulation, and guessing a command is how bare `BOONS` (v4.7.203) and bare `PERFORMANCE`
-- (v4.7.209) shipped as no-ops that ate real behaviour for a release each. So
-- `ataxia.mnemosyne.tinctureCmd` defaults to nil and the whole thing stays inert until it is
-- set -- with a one-time nudge when the boon is claimed, so it cannot be silently forgotten.
S.TINCTURE_CD = 20

function S._tinctureReady()
  if not mnemVitalisingTincture then return false end
  local cmd = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.tinctureCmd
  if type(cmd) ~= "string" or cmd == "" then return false end
  local at = tonumber(ataxiaTemp and ataxiaTemp.tinctureAt) or 0
  return (now() - at) >= (tonumber(S.TINCTURE_CD) or 20)
end

-- Fire it if it is worth firing. `hp` is a percentage. Returns true when sent.
function S._maybeTincture(hp)
  if not S._tinctureReady() then return false end
  hp = ataxiaBasher_safeHpp and tonumber((ataxiaBasher_safeHpp("blows"))) or tonumber(hp) or hpp() -- it heals health: not for mana near half (v4.7.849)
  local s = S._cfg()
  -- At or below the ESCAPE threshold: the same line that says "this fight is going badly".
  -- Not the panic floor -- by then we are leaving anyway and a heal we could have had ten
  -- seconds earlier is a heal we did not get.
  if hp > S.escapeLine() then return false end
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.tinctureAt = now()
  send(ataxia.mnemosyne.tinctureCmd)
  S._decide("tincture", "<pale_green>TINCTURE<reset> (" .. hp .. "% hp) -- +33% max health.")
  return true
end

-- BACK IN THE ROOM THE LAST PANIC FLED (2026-12-17, death 2026-12-15 11:58:59, ripple 52, four robed dwarves). The panic
-- tumbled se out of 69024 at 11:58:49.687 and healed to 100% in the dead end behind it; 7.8 s later we stood in 69024 again,
-- and the panic was refused by its own 10 s cooldown ("the last panic was 7.8s ago (cooldown 10s)", again at 9.3 s). We
-- died 1.98 s after the return. The cooldown is there to stop a tumble every 10 s while we heal somewhere else; back in the
-- room that made us panic it protects nothing. So it does not hold there, when both are true:
--   * we stand in the room the last panic fled from, and have stood in another room since (ataxiaTemp.mnemPanicFrom: the
--     room, and `away`, set on arrival by S.escapeCheckRoom). A tumble still waiting in the queue is no return;
--   * the reason is of THIS visit: the panic floor, or a rate alarm with a hit taken in this room since we came back
--     (ataxiaTemp.attackHits, basher/001). A return with only the warm memory of the old visit (a hit and run, a judged
--     return) is not tumbled straight back out: the death file's named risk.
-- The one-retreat latch, the recovery, the stand, the fled-room check and the tumble in flight below still apply.
function S._backInPanicRoom(hp)
  local pf = ataxiaTemp and ataxiaTemp.mnemPanicFrom
  local cur = M.map and M.map.current
  if type(pf) ~= "table" or not pf.away or cur == nil or cur ~= pf.room then return false end
  if S._panicHpHit(hp) then return true end
  local inAt = tonumber(ataxiaTemp.mnemRoomEnteredAt)
  local num = S._roomNum()
  local list = ataxiaTemp.attackHits
  if not inAt or num == nil or type(list) ~= "table" then return false end
  for i = #list, 1, -1 do
    local h = list[i]
    if type(h) == "table" and h.room == num and (tonumber(h.last) or 0) >= inAt then return true end
  end
  return false
end

-- The last panic was a step from a boss alone, it ended here, and somebody is with us: the tumble is still ours, and the pause belongs to a tumble (v4.7.848).
function S._afterPanicStep()
  local pf = ataxiaTemp and ataxiaTemp.mnemPanicFrom
  S._noteLanding()
  return type(pf) == "table" and pf.step == true and pf.room ~= (M.map and M.map.current) and (S._tumbleUnused()) == true
end

-- IS THE SHED READY? (2026-11-30) Every gate of the panic tumble, side-effect-free, so the basher's
-- last stand and the equilibrium predicate (ataxia_escapeOwnsEq) ask the SAME question the panic
-- acts on. `dyingFast` lifts the HP line: the DYING FAST retreat sheds too (below). Returns the
-- direction, or nil, the reason, and true when the reason is worth a decision row (a refusal that
-- happens on most prompts -- no boon, health fine -- is not).
-- Can anybody send a way out of the ladder now, or is one of ours under way? The ladder waits EMERGENCY_COOLDOWN s after an alarm (it stamps the alarm and then asks here, so
-- a stamp of this moment is its own), the basher's disengage DISENGAGE_COOLDOWN s, and that one is asked only at its own line of health or on an alarm. With nobody
-- to send it, a tumble that stood back would leave nothing at all.
function S._ladderMay(hp, dyingFast)
  if S._escapeOwns() then return true end
  local e, d = tonumber(S._lastEmergencyAt), tonumber(S._lastDisengageAt)
  local age = e and now() - e or math.huge
  local asked = dyingFast or hp <= (tonumber(ataxiaBasher and ataxiaBasher.fleeThresholdPct) or 25)
  return age < 0.05 or age >= EMERGENCY_COOLDOWN or (asked and (not d or now() - d >= DISENGAGE_COOLDOWN)) or false
end

function S.panicTumbleReady(hp, dyingFast)
  hp = tonumber(hp) or hpp()
  local s = S._cfg()
  if s.panic == false then return nil, "the panic is off (mnem swarm panic)" end
  if not S._shedsPursuers() then return nil, "no Roll Hide or Terror of the Skies" end
  -- Already out and healing: a second tumble sheds nothing (Roll Hide shed them the first
  -- time) and only walks us further from the sweep. Without this the 10s cooldown was the
  -- only thing between a slow heal and a tumble every ten seconds, wandering the ripple.
  -- Not when he came along after a panic's step: then we are not out, and the tick that sees him can be 2 s away.
  if S.state == "recovering" and not S._afterPanicStep() then return nil, "already out and healing" end
  -- ONE RETREAT (v4.7.482). The death log's first second tumble was this one: 0.5s after an escape
  -- landed in an EMPTY room, and it went back into the room we had just fled.
  if S._spentRefuses() then return nil, "we already left one room" end -- 2026-11-20: unless recklessness hid our health
  local shield = S._retreatSpent() and S._spentExemption() == "low" and S._shieldFirst()
  if shield then return nil, shield end
  -- A Roll Hide tumble stays about 4 s beside them, a FLY goes at the balance. Where only "low" lifts the spent retreat, the ladder's hover keeps its turn
  -- (review of v4.7.861: under Blazing the tumble took the place of the fly).
  if S._retreatSpent() and S._spentExemption() == "low" and S._enabled() and (dyingFast or hp <= S.escapeLine()) and not S._indoors()
     and S._canHover(true) and not S._escapeBoundWhy() and S._ladderMay(hp, dyingFast) then
    return nil, "low, but the rest in the air goes first: a tumble stays 4 s beside them", true
  end
  if not dyingFast and not S._panicHpHit(hp) then return nil, "health " .. hp .. "% is above the panic floor" end
  local what = dyingFast and "dying fast" or "panic floor"
  if S._lastPanicAt and (now() - S._lastPanicAt) < PANIC_COOLDOWN and not S._backInPanicRoom(hp) and not S._afterPanicStep() then
    return nil, what .. " at " .. hp .. "%, but the last panic was "
      .. string.format("%.1f", now() - S._lastPanicAt) .. "s ago (cooldown " .. PANIC_COOLDOWN .. "s)", true
  end
  -- ONE OWNER AT THE PANIC (2026-11-30). A last stand that started (no tumble was ready then) owns
  -- the moment: the tumble's `cq all` would delete the queued shield, as it did at 10:08:28.75.
  if S._standOwnsMove() then
    return nil, what .. ", but a last stand holds: the shield owns this moment", true
  end
  if S._skyLine and S._skyLine(0) and S._ladderMay(hp, dyingFast) then return nil, what .. ", but the rest in the air goes first: a tumble stays 4 s beside this boss, and he follows", true end -- 034
  local dir = S._panicDir(true)
  if not dir then return nil, what .. ", but no exit to tumble through", true end
  if S._retreatSpent() and S._spentExemption() == "shed" then -- v4.7.814: the only door leads to the rest of them
    local unused, restWhy = S._tumbleUnused(dir)
    if not unused then return nil, what .. ", but " .. tostring(restWhy), true end
  end
  local no = S._retreatSpent() and S._deadlyDoorNo(dir, true) -- v4.7.833
  if no then return nil, what .. ", but " .. no, true end
  local stay = not S._fitToEscape() and S._fledRefuses(dir) -- 2026-12-14: the only door, and the room behind it kills us
  if stay then
    S._askHidden("a panic tumble back into the room we fled", tonumber(S._cfg().returnAt) or 85) -- 2026-12-16
    return nil, what .. ", but the only exit is back into the room we just fled: " .. stay, true
  end
  -- Already tumbling: a second tumble cancels the first (v4.7.243). The one in flight IS the
  -- panic; let it land rather than restarting the clock on it.
  if S.moveLocked() then return nil, what .. ", but a tumble is already in flight", true end
  return dir
end

-- The recovery after a panic tumble (S._maybePanic, and S.onTumbleStart when the tumble outran its take-back).
function S._beginPanicRecovery()
  S.state = "recovering"
  S.recoverGround = true
  S.recoverStarted = now()
  S.recoverDiagnosed = nil -- 2026-12-24: company ended the last one between its DIAGNOSE and its end, and this one ended with none
  S._armRecoverHold()
  -- Self-ticking, like the hover: a recovery must never wait on an outside event to notice
  -- it has healed.
  if M._scheduleTick then M._scheduleTick(RECOVER_TICK) end
  -- 2026-12-14: with the explorer off its tick does not run (008 M._exploreTick); the recovery runs
  -- its own clock, and ends by it (S._handRecoverTick).
  if not S._enabled() then
    if ataxiaTemp.handRecoverT then pcall(killTimer, ataxiaTemp.handRecoverT) end
    ataxiaTemp.handRecoverT = tempTimer(RECOVER_TICK, function() pcall(S._handRecoverTick) end)
  end
end

-- A TUMBLE THAT HEALTH NO LONGER NEEDS IS TAKEN BACK (2026-12-15, deaths 10:06:38, 10:07:59 and the fight of 10:12, ripple 36,
-- one lesser water elemental). Its wave took 3920; DYING FAST queued the Roll Hide tumble at 72%, off balance. 1.2 s later
-- a sip had us at 95%, and 0.3 s after that the balance came and the tumble ran all the same: 6.2 s without balance in the
-- next room, where a second elemental joined and two waves killed us. 70 s and 6 min later the same tumble ran at 90%
-- and 98%, each time into the room of the other elemental. The tumble is there to heal (S._maybePanic: "healing to 95%
-- before going back in"); when we are healed before it goes, it buys nothing and costs the balance.
-- NARROW, because "dying fast outlives one heal" (S.dyingFastRecent, the Dyissan death: five denizens) stays true for a
-- crowd. Every one of these must hold, on a prompt while the tumble still waits in the queue:
--   * the rate alarm queued it (not the panic floor), with the one retreat unspent (w.takeBack);
--   * exactly ONE denizen here, and we have stood here ARRIVE_SETTLE s, so the list is this room's. Not S._roomListProven:
--     in this recording the room's List came BEFORE its Room.Info, so its stamp names the old room;
--   * our real health is known (S._healthSeen) and fit to fight (S._fitToEscape: returnAt, cured), and the alarm is silent now;
--   * its biggest attack leaves us standing TWICE, with our bleeding and one fire tick on top (review 2026-12-15). The larger
--     of this room's record (30 s) and the kind's own (018 K.knownBlow). No attack on record here: the tumble stays;
--   * nobody else used the free queue since (S._freeQueueSent), and the player did not press ESCAPE (S.playerOut);
--   * no lock is forming, no lava, no Echo of Nemuritoaure (there 35% transfixes us, S.transfixAlarm).
-- `clearqueue free` takes only that queue (as S._unqueueMend); the panic's `cq all` left nothing else in it. Then the fight
-- goes on, and the next alarm may panic again at once: the panic's own clock goes back to what it was.
-- WHEN THE CLEAR COMES TOO LATE the game says that a tumble began, and S.onTumbleStart takes the recovery up again.
-- Returns true when it was taken back, else false and why not.
local TAKE_BACK_LATE = 1.5
function S._panicTakeBack()
  local w = S._moveWatch
  local p = w and w.takeBack
  if not p then return false, "no tumble of a rate alarm waits" end
  if w.room ~= (M.map and M.map.current) or S.moveLocked() or w.ranAt then return false, "the tumble is under way" end
  if S.state ~= "recovering" or not S.recoverGround then return false, "the panic's recovery is over" end
  if S._moveAble() then return false, "we can move: the queue runs it now" end
  if ((M._denizenCount and tonumber(M._denizenCount())) or 0) ~= 1 then return false, "not one denizen" end
  local inAt = tonumber(ataxiaTemp and ataxiaTemp.mnemRoomEnteredAt)
  if inAt and (now() - inAt) < (tonumber(S.ARRIVE_SETTLE) or 1.5) then return false, "the room's list is not settled" end
  if M.roomLava and M.roomLava() then return false, "standing in lava" end
  if not S._healthSeen() then return false, "our health is hidden" end
  if nemuritoaureHeld() then return false, "Echo of Nemuritoaure" end
  if S._leaveStage() > 0 then return false, "a lock is forming" end
  if S._bleedLeave() then return false, "we bleed" end -- 2026-12-21: at 90% health with 8,200 bleeding we are not healed
  if not S._fitToEscape() then return false, "not fit yet" end
  if ataxiaBasher_isDamageRateExtreme and ataxiaBasher_isDamageRateExtreme() then return false, "still dying fast" end
  local big = ataxiaBasher_biggestHitHere and tonumber((ataxiaBasher_biggestHitHere(tonumber(S.LETHAL_HIT_MEMORY) or 30)))
  local hp = ataxiaBasher_safeHp and tonumber(ataxiaBasher_safeHp())
  if not big or not hp then return false, "no attack on record" end
  local K, kind = M.magiKite, S._kindsHere()[1]
  big = math.max(big, (K and K.knownBlow and kind and tonumber((K.knownBlow(kind)))) or 0)
  local rest = (tonumber(ataxia.vitals and ataxia.vitals.bleed) or 0) + S._infernoTick()
  if big * 2 + rest >= hp then
    return false, "two of its biggest attacks (" .. big .. ") and " .. rest .. " of bleeding and fire kill us"
  end
  sendNoted("clearqueue free", "the panic tumble, taken back")
  S._stopMoveWatch("taken back")
  S._undoPanic(w.room, p.lastPanicAt, p.panicFrom)
  ataxiaTemp.mnemTakenBack = { at = now(), room = w.room }
  S._decide("take back", "<green>healed before the tumble went<reset> (" .. hpp() .. "%) -- one denizen, its biggest attack is "
    .. big .. ": the tumble <cyan>" .. tostring(w.dir) .. "<reset> is taken back, we fight on.", "panic")
  if M._scheduleTick then M._scheduleTick() end
  return true
end

-- SOMEBODY ELSE'S ENTRY IN THE FREE QUEUE (review 2026-12-15). While our tumble waits, a map click (006 MAP.walkTo), a refused jump
-- sent again (013 queueJump) or a move of the player's own aliases goes into the same queue, and our `clearqueue free` would
-- delete it. So any later command that queues on `free` ends the take-back, and the queue keeps what it holds. Read from what
-- is SENT, so every sender counts. Not our own tumble (its send comes before w.takeBack is set), and not a DIAGNOSE: the
-- clear is noted there (sendNoted). Returns true when it ended one.
function S._freeQueueSent(cmd)
  local w = S._moveWatch
  if not (w and w.takeBack) or type(cmd) ~= "string" then return false end
  local body = cmd:lower():match("^%s*queue%s+add%a*%s+free%s+(.+)$")
  if not body or body:find("^diagnose") then return false end
  w.takeBack = nil
  S._why("note", "the queued tumble stays: another command went into the free queue (" .. body .. ")")
  return true
end
if ataxiaTemp and ataxiaTemp.mnemFreeQueueHandler then pcall(killAnonymousEventHandler, ataxiaTemp.mnemFreeQueueHandler) end
if registerAnonymousEventHandler then
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.mnemFreeQueueHandler = registerAnonymousEventHandler("sysDataSendRequest", function(_, cmd) S._freeQueueSent(cmd) end)
end

-- Is the health we read our real health? Not under recklessness (the prompt reads full), not while it is hidden.
function S._healthSeen()
  local a = ataxia and ataxia.afflictions
  if type(a) == "table" and a.recklessness then return false end
  return not (ataxia_healthHidden and ataxia_healthHidden())
end

-- Every state S._maybePanic set for a tumble that never left `room`, back to before it. The escape's record goes
-- too: we did not leave a denizen alive there, and no return is to be judged (S._expectReturn).
function S._undoPanic(room, lastPanicAt, panicFrom)
  S._forgetUnlandedRetreat()
  if gaveBack and gaveBack.room == room then -- we did not flee: the room is fought in place as before (S._noteEscape)
    S.noTactics[room], S.pulls[room], S._spentAgain[room], gaveBack = true, gaveBack.pulls, gaveBack.again, nil
  end
  local rec = S._escapeBoundState().rooms[room]
  if rec then rec.armed, rec.away, rec.leftId, rec.leftHp, rec.leftCount, rec.leftAt = false, false, nil, nil, nil, nil end
  local t = ataxiaTemp.mnemPanicRooms
  if type(t) == "table" and tonumber(t[room]) then t[room] = math.max(0, t[room] - 1) end
  S._lastPanicAt = lastPanicAt
  ataxiaTemp.mnemPanicFrom = panicFrom -- the room of the panic before this one (S._backInPanicRoom)
  S._leftAt = now() -- the dying-fast memory of the hits before this moment is answered (S.dyingFastRecent)
  if ataxiaTemp.handRecoverT then pcall(killTimer, ataxiaTemp.handRecoverT); ataxiaTemp.handRecoverT = nil end
  ataxiaTemp.swarmTumbleSentAt = nil
  S.recoverGround, S.recoverStarted, S.recoverDiagnosed, S.recoverTarget, S._rp = nil, nil, nil, nil, nil
  S._clearHold()
  S.escapeOff()
  S.state = "idle"
end

-- The clear came too late: the tumble we took back began after all. We leave, so the recovery runs again.
function S._takeBackLate()
  local t = ataxiaTemp.mnemTakenBack
  ataxiaTemp.mnemTakenBack = nil
  if type(t) ~= "table" or t.room ~= (M.map and M.map.current) or S.state ~= "idle" then return false end
  if (now() - t.at) < 0 or (now() - t.at) > TAKE_BACK_LATE then return false end
  S._lastPanicAt = now()
  ataxiaTemp.mnemPanicFrom = { room = t.room, away = false, num = S._roomNum(), at = now(), -- S._backInPanicRoom
    ripple = M.run and tonumber(M.run.ripple) }
  S._noteEscape(t.room)
  if M._notePanicRoom then M._notePanicRoom(t.room) end
  S.escapeOn("panic tumble")
  S._beginPanicRecovery()
  -- The attack round we queued after the take-back would run where we land, when the tumble's balance is back (review 2026-12-15).
  -- Not when the ride home was sent meanwhile: it cleared the queue itself, and waits there.
  if not ataxiaTemp.seclusionSentAt and not (M.roomLava and M.roomLava()) then sendNoted("cq all", "the attack round behind a tumble that outran its take-back") end
  S._decide("panic", "<indian_red>the tumble began before our clear reached the game<reset> -- we heal where it lands.")
  return true
end

-- `dyingFast` (2026-11-30, the maintainer: "Roll Hide first for a dying-fast retreat"): the DYING
-- FAST retreat takes the shed, not a mountjump, whenever it is ready. The Dyissan death mountjumped at
-- 65% and all five followed within 0.5 s; Roll Hide was up and was spent only at 23%. It is the same
-- move as the panic: it spends the one retreat on its landing exactly as the mountjump would have, so
-- the later panic is no worse off than after a mountjump, and better (we land alone). The latch comes
-- back as it always does: an empty room and fit, or the recovery's end.
function S._maybePanic(hpNow, dyingFast)
  local hp = tonumber(hpNow) or hpp()
  -- THE RIDE HOME GOES BEFORE THE TUMBLE HERE TOO (review of v4.7.846). S.onVitals asks it first, but the basher's own danger level (S.panicFirst)
  -- and the tick start the tumble before S.onVitals has its turn: the state is "recovering" then, and the ride stayed unused at 20% health.
  if hp > 0 and S._enabled() and not S.moveLocked() and (S._rideNotTumble(hp) or (S.state ~= "recovering" and S._maybeSeclusion(hp))) then
    return true, "the ride home goes first"
  end
  local s = S._cfg()
  -- A stale last stand (its round never ran to end it) must not refuse the panic: ask the basher's
  -- own reader first, which ends a stand that is over.
  if ataxiaTemp and ataxiaTemp.lastStandAt and ataxiaBasher_lastStandHolding then pcall(ataxiaBasher_lastStandHolding) end
  local dir, notWhy, worth = S.panicTumbleReady(hp, dyingFast)
  if not dir then
    if worth and S._rowDue("panic") then S._why("hold", notWhy, "panic") end
    return false
  end
  local priestWords = M.priest and M.priest.words and M.priest.words() or ""
  local words = S._transfixWords() -- before the panic is stamped: the alarm asks whether a tumble may go
  -- S._panicTakeBack: only a rate alarm's tumble with the one retreat still ours can be taken back.
  local before = { lastPanicAt = S._lastPanicAt, panicFrom = ataxiaTemp.mnemPanicFrom, reckless = ataxiaTemp.recklessCuredAt,
    dragged = type(ataxiaTemp.mnemDragged) == "table" and ataxiaTemp.mnemDragged.used or nil }
  local takeBack = dyingFast and not S._panicHpHit(hp) and not S._retreatSpent() and before or nil
  -- The cooldown did not hold: we are back in the room the last panic fled (S._backInPanicRoom); said on the row.
  local backIn = S._lastPanicAt and (now() - S._lastPanicAt) < PANIC_COOLDOWN
    and string.format(S._afterPanicStep() and "; he came along after the step %.1f s ago, and the tumble is still ours"
      or "; back in the room the last panic fled, %.1f s after it: no cooldown", now() - S._lastPanicAt) or ""
  S._lastPanicAt = now()
  -- S._backInPanicRoom; and 023 (the rooms of a death): the map's key, the game's number, the ripple.
  ataxiaTemp.mnemPanicFrom = { room = M.map and M.map.current, away = false, num = S._roomNum(), at = now(),
    ripple = M.run and tonumber(M.run.ripple) }
  sendNoted("cq all", "the panic tumble")
  local cmd = S._shedCmd(dir)
  local tumbling = cmd:sub(1, 7) == "tumble "
  local bossStep = not tumbling and not S._terrorSheds() -- S._bossStepFirst; asked now: S.reset and the notes below change what it reads
  local priestStep = bossStep and S._priestStepFirst()
  local gazeStep = bossStep and not priestStep and S._gazeStepFirst()
  ataxiaTemp.mnemPanicFrom.step = bossStep or nil -- S._afterPanicStep
  -- Land for the Terror step too: the recovery that follows is a GROUND recovery (recoverGround),
  -- and reset() would not leave us airborne anyway.
  if S.flying then
    -- TUMBLE is a ground action: land FIRST or the tumble is rejected mid-kite and the
    -- panic (plus its cooldown) is wasted exactly when it matters most.
    send("land")
    S.flying = nil
  end
  -- Tear down BEFORE queueing the escape: reset() flushes the queue when a tactic was
  -- active, and that flush must never land on top of our tumble.
  S.reset("panic tumble")
  S._spendExemption(dir, true) -- 2026-11-20 / v4.7.514: a tumble on an exemption says why (reckless: used up)
  S._noteEscape(M.map and M.map.current) -- v4.7.482: its landing spends the one retreat too; 2026-12-07: a judged return
  -- 2026-12-04: count the panics out of this room; from the second, the sweep holds its door (008 M._panicHeld).
  if M._notePanicRoom then M._notePanicRoom(M.map and M.map.current) end
  -- Free-queued, not raw: at panic HP the balance is usually spent mid-round, and a raw
  -- tumble would be rejected. The free queue fires it the instant we're able -- and the
  -- hold is re-armed so the next attack dispatch's `queue addclearfull` (sub-second via
  -- gmcp vitals) cannot wipe the queued tumble while we wait. Self-clears in HOLD_TIMEOUT;
  -- a few gated swings while fleeing at panic HP is a feature, not a cost.
  ataxiaTemp.swarmHold = true
  if S._holdT then pcall(killTimer, S._holdT) end
  S._holdT = tempTimer(HOLD_TIMEOUT, function()
    S._holdT = nil
    ataxiaTemp.swarmHold = nil
  end)
  S.escapeOn("panic tumble") -- v4.7.243: stop swinging until we are out
  S._queueMove({ "stand", cmd }) -- one entry (v4.7.515)
  S._noteTumbleSent(cmd)
  S._watchMove(dir, function()
    if cmd == dir and S._wallOnDoor(dir) then -- our wall rose on that door after all (S.onIcewall): a step ends at it, a tumble crosses it
      cmd = "tumble " .. dir
      if type(ataxiaTemp.mnemPanicFrom) == "table" then ataxiaTemp.mnemPanicFrom.step = nil end
      if S._moveWatch then S._moveWatch.verb = "tumble" end
    end
    S._queueMove({ "stand", cmd })
    S._noteTumbleSent(cmd)
  end, (legMoveVerb({ cmd }, dir)))
  if S._moveWatch then S._moveWatch.takeBack, S._moveWatch.before = takeBack, before end -- die with the watch: a landing, a tumble begun, a reset
  -- HEAL WHERE WE LANDED, then go back in (user, 2026-08-06: "the denizens wont follow so we
  -- can use this to our advantage to heal up and then do hit and run tactics").
  --
  -- The tumble used to hand straight back to the explorer at `idle`, and the swarmHold
  -- self-cleared in HOLD_TIMEOUT -- so within about eight seconds we NAVIGATED BACK INTO THE
  -- ROOM WE HAD JUST FLED, still at panic HP. Roll Hide's whole value is that the room we land
  -- in is quiet; spending that on an immediate return threw the boon away.
  --
  -- So the tumble now enters the same recovery state the escape ladder uses -- navigation and
  -- attack dispatch held until recoverAt% AND affliction-free -- with recoverGround set,
  -- because unlike the hover this one is standing on the floor and is NOT untouchable.
  S._beginPanicRecovery()
  local head = (dyingFast and not S._panicHpHit(hp)) and ("DYING FAST (" .. hp .. "% hp" .. words .. ")")
    or ("PANIC (" .. hp .. "% hp" .. priestWords .. ")")
  S._decide("panic", "<indian_red>" .. head .. "<reset> -- "
    .. (tumbling and "Roll Hide tumble" or priestStep and "a corrupted priest kills at half mana: step" or gazeStep and "the basilisk's gaze: step" or bossStep and "the boss is alone with us: step"
      or "Terror of the Skies: leaving") .. " <cyan>" .. dir
    .. "<reset> " .. ((priestStep or gazeStep) and "is out at once, and a tumble stays 4 s beside him" or bossStep and "is out at once, and a boss rarely follows a first step" or "sheds all pursuers") .. "; healing to " .. s.recoverAt .. "% before going back in" .. backIn .. ".")
  return true
end

-- THE BASHER ASKS THE PANIC FIRST (2026-11-30). The basher's gmcp.Char.Vitals handler runs BEFORE
-- S.onVitals, and its round is `queue addclearfull`: with equilibrium up the cast runs at once, and
-- our panic's `cq all` a few milliseconds later cannot take it back. So the danger level
-- (ataxiaBasher_dangerLevel, no-flee branch) calls this before it attacks, disengages or starts a
-- last stand: at the panic floor, or dying fast (now or within the memory), a ready shed tumbles now
-- and the round waits. The SAME _maybePanic as the swarm's own two callers, so whoever runs first
-- acts and the others find the move in flight. Returns true when a panic tumble was started now,
-- and its reason.
-- A DAMAGE-RATE ALARM COUNTS ONLY WHERE SOMETHING CAN HIT US (death 2026-12-07_090217, ripple 40,
-- Magi). The rate and its memory (S.dyingFastRecent) are made of the hits of the room we left: a Roll
-- Hide tumble landed us alone in a dead end at 72% and rising, the memory still read DYING FAST, and
-- the second tumble went through the only door, back into the haruspexes that killed us. With no
-- denizen here the alarm alone does not move us. The health line and the panic floor are no rate
-- alarms: they still act. The empty room must be PROVEN (S._roomListProven, Gemini review 2026-12-14):
-- S._roomListFresh fails open after 2 s for the hit and run, under dementia and with no stamp, and an
-- alarm silenced on such a guess stays silent to the escape line. Unproven, the alarm counts, as before.
function S._rateAlarmHere()
  if M._roomHasDenizens and M._roomHasDenizens() then return true end
  return not S._roomListProven()
end

-- THE STRICT ANSWER: a Char.Items.List for THIS room number came after we arrived in it (update_stuff/003
-- stamps denizensRoom and denizensRoomAt; S.onRoomInfo stamps mnemRoomEnteredAt). No stamp, another room's
-- stamp, a List older than the arrival, or dementia (room ids invented): not proven. S._roomListFresh keeps
-- its fail-open for the hit and run; only a rule that would SILENCE an alarm reads this one.
function S._roomListProven()
  if ataxia_roomListClaim then pcall(ataxia_roomListClaim) end
  if S._skyList() then return false end
  local cur = gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num
  local T = ataxiaTemp or {}
  if cur == nil or T.denizensRoom == nil or T.denizensRoom ~= cur then return false end
  if M.map and M.map.drActive and M.map.drActive() then return false end
  local listAt, inAt = tonumber(T.denizensRoomAt), tonumber(T.mnemRoomEnteredAt)
  if not (listAt and inAt) then return false end
  return listAt >= inAt
end

-- WHO MAY SHED, or nil (2026-12-14, death 15:25:38, ripple 39). The panic shed needs no explorer: with
-- it off we walked by hand into 2 fire elementals, Roll Hide and Acrobat were ready with 2 exits, and
-- S._enabled ("the explorer is off") refused the shed; the last stand's shield then let the ash flare
-- through. As the Magi kite (v4.7.543, basher/001), the shed runs with swarm tactics on, the basher on
-- in manual-movement mode, and in the tower. With the explorer off its recovery ticks itself
-- (S._handRecoverTick). With the explorer on this is S._enabled, unchanged.
function S._panicGateWhyNot()
  if S._enabled() then return nil end
  if S._cfg().enabled ~= true then return "swarm tactics are off" end
  if not (ataxiaBasher ~= nil and ataxiaBasher.enabled == true) then return "the basher is off" end
  if ataxiaBasher.manual ~= true then return "the basher is not in manual-movement mode" end
  if ataxiaBasher.inMnemosyne ~= true then return "not in the tower" end
  return nil
end

-- THE RECOVERY WITH THE EXPLORER OFF (2026-12-14). A panic tumble enters the recovery state (attacks
-- held until healed), and that state is ended only by the explorer's tick (S.onTick), which does not
-- run while the explorer is off: the hold would stand until something reset it. This tick is its own
-- clock: every RECOVER_TICK s it holds the attacks, and it ENDS the recovery when we are healed
-- (S._recoverHealed), at RECOVER_MAX, when company arrives (fought here, as S.onTick does), or when
-- the gate closes. The explorer coming back on hands the recovery to its tick. No DIAGNOSE and no
-- way back in: with the explorer off the player moves. Returns true while it runs, else false and why.
-- HEALED, THE ALARM OF BEFORE IS OVER TOO (v4.7.847). The watchdog still fires in the first seconds of a hover, so its memory (S.dyingFastRecent, 8 s)
-- was younger than the escape and sent us up again at the landing: 11 new take-offs at 99 to 100% health within 1.6 s of "fully recovered", 3.7 s each
-- (OURS, decision logs 2026-12-15 to -23). In a ground recovery denizens can stand here: S._noteRate stamps again on the next prompt while the
-- window is still extreme, so an alarm that is real now is back at once.
function S._recoverEndHolds(healed)
  S._clearHold()
  if healed and not (M.roomLava and M.roomLava()) then
    S.escapeOff()
    S._dyingFastAt, ataxiaTemp.dyingFastReal = nil, nil
  end
end

-- THE ONE RETREAT COMES BACK WITH THE EXPLORER OFF (Gemini review, 2026-12-14). The latch (S.retreatSpentAt)
-- is given back by the explorer's tick (S.onTick: a clear room and fit) and at a ripple (S.onRipple, from
-- the explorer's resume). With the explorer off neither runs: after a hand recovery that met company, the
-- latch refused every later panic. Asked on every prompt with the explorer off (S.onVitals): the same rule,
-- the room clear and fit, or a new ripple. Returns true and why when it gave the retreat back, else nil and why.
function S._handLatchCheck()
  if S._enabled() then return nil, "the explorer's tick owns the latch" end
  -- A retreat that never left is forgotten after 15 s, as S._checkPursuit does (Gemini round 4).
  local r = S._retreat
  local cur = M.map and M.map.current
  if r and not r.landedAt and (cur == nil or cur == r.from) and (now() - (tonumber(r.at) or now())) > 15 then
    S._retreat = nil
  end
  if S.retreatSpentAt == nil and S._retreat == nil then return nil, "no retreat spent" end
  if S.state ~= "idle" then return nil, "a recovery or a tactic runs" end
  local rip = (M.run and tonumber(M.run.ripple)) or 0
  local spent = ataxiaTemp and ataxiaTemp.mnemSpentRipple
  if spent ~= nil and spent ~= rip then
    S._restoreRetreat()
    ataxiaTemp.mnemSpentRipple = nil
    S._why("note", "a new ripple (" .. rip .. "): the one retreat is ours again (the explorer is off)")
    return true, "a new ripple"
  end
  if M._roomHasDenizens and M._roomHasDenizens() then return nil, "denizens here: what is in this room we kill" end
  if not S._mayReturn() then return nil, "not fit yet" end
  S._restoreRetreat()
  S._why("note", "the room is clear and we are fit (" .. hpp() .. "%): the one retreat is ours again (the explorer is off)")
  return true, "the room is clear and we are fit"
end

function S._handRecoverTick()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.handRecoverT = nil
  if S.state ~= "recovering" then return false, "no recovery runs (another path ended it)" end
  if S._enabled() then
    S._why("note", "the explorer is on again: its tick runs the recovery")
    if M._scheduleTick then M._scheduleTick(RECOVER_TICK) end
    return false, "the explorer runs the recovery"
  end
  local gate = S._panicGateWhyNot()
  if gate then
    S.reset("the recovery ends: " .. gate)
    S._decide("recover end", "<grey>the recovery ends<reset>: " .. gate .. ".")
    return false, gate
  end
  local function again()
    S._armRecoverHold()
    if ataxiaTemp.handRecoverT then pcall(killTimer, ataxiaTemp.handRecoverT) end
    ataxiaTemp.handRecoverT = tempTimer(RECOVER_TICK, function() pcall(S._handRecoverTick) end)
    return true
  end
  if S.recoverGround and M._roomHasDenizens and M._roomHasDenizens() then
    -- The same three steps as S.onTick's company branch: the list lags the landing (ARRIVE_SETTLE),
    -- a retreat still leaving is no company of ours, and company is fought, never fled (v4.7.482).
    local since = S.tumbleResolvedAt and (now() - S.tumbleResolvedAt) or nil
    if since and since >= 0 and since < (tonumber(S.ARRIVE_SETTLE) or 1.5) then
      return again(), "the room's list is not settled"
    end
    if S.moveLocked() or S._retreatInFlight() then
      S._why("hold", "company here, but our retreat is still leaving: the recovery holds", "fight here")
      return again(), "the retreat is still leaving"
    end
    S._forgetUnlandedRetreat()
    S.recoverGround = nil
    S.recoverTarget = nil
    S._clearHold()
    S.escapeOff()
    S.state = "idle"
    S._decide("fight here", "<indian_red>company arrived mid-recovery<reset> (" .. hpp()
      .. "%) -- no second retreat; <cyan>killing it here<reset>.")
    return false, "company arrived: fought here"
  end
  local healed = S._recoverHealed()
  local capped = (now() - (tonumber(S.recoverStarted) or 0)) > RECOVER_MAX
  -- A tumble still leaving (Gemini review): the recovery's holds keep the queued move from the next attack.
  if (healed or capped) and (S.moveLocked() or S._retreatInFlight()) then
    return again(), "healed, but our tumble is still leaving"
  end
  if not (healed or capped) then S._boonWait("in the ground recovery") end
  if healed or capped then
    S.recoverDiagnosed = nil
    S.recoverTarget = nil
    S._restoreRetreat()
    S.recoverGround = nil
    S._recoverEndHolds(healed)
    S.state = "idle"
    S._decide(healed and "recover end" or "recover cap",
      (healed and ("<green>recovered<reset> (" .. hpp() .. "%, aff-free)") or "<grey>recover cap hit<reset>")
      .. " -- the attacks are free again; the explorer is off, so you move by hand.")
    return false, healed and "healed" or "the recovery cap"
  end
  return again(), "healing"
end

function S.panicFirst(hp)
  local off = S._panicGateWhyNot()
  if off then return false, off end
  hp = tonumber(hp) or hppFresh()
  if not hp or hp <= 0 then return false, "health unknown" end
  local floor = S._panicHpHit(hp)
  local dying = (not floor) and S._dyingFast() and true or false
  if not (floor or dying) then return false, "not at the panic floor and not dying fast" end
  if dying and not S._bleedLeave() and S.lavaStepOwns(hp) then return false, "the one tick of the lava room we cross: out by the planned door" end
  if dying and not S._dyingFastHpFloor() and not S._rateAlarmHere() then
    return false, "dying fast, but no denizen is here: the rate is from the room we left"
  end
  -- The same rule as S.onVitals: the dying-fast shed replaces no escape of ours already under way.
  if dying and S._escapeOwns() then return false, "an escape is already under way" end
  local rides, rideWhy = S.rideInFlight()
  if rides then return true, "the ride home owns the moment: " .. tostring(rideWhy) end -- a tumble's `cq all` would delete it
  local went, how = S._maybePanic(hp, dying)
  if went then return true, (dying and "dying fast" or "the panic floor") .. ": " .. (how or "the shed goes first") end
  return false, "no shed ready"
end

-- ---------------------------------------------------------------------------
-- NOTHING SPENDS THE EQUILIBRIUM WHILE AN ESCAPE WAITS (2026-11-30, the Dyissan death)
-- ---------------------------------------------------------------------------
-- 10:08:27.7: a class-cure bloodboil (the prompt heartbeat, can(x)/003 ataxia_loadCureHeartbeat:
-- "Equilibrium used: 3.12s") took the equilibrium seconds before the last stand's shield and the
-- panic tumble both needed it; both waited for it, and we died at 10:08:30.2 with it still down.
-- THE ONE PREDICATE every optional equilibrium spender asks. Returns true, the reason and a kind:
--   "escape"  escape mode is on (an escape is leaving the room)
--   "pull"    a pull's hit is the next round (the round itself is allowed: it carries the step)
--   "tumble"  a tumble is in flight (the move lock)
--   "retreat" a retreat is queued and has not landed
--   "stand"   a last-stand shield waits for the equilibrium (its own resend is allowed)
--   "player"  the player's ESCAPE waits to leave (ataxia_playerOutWaits, at most OUT_WAIT s)
--   "dying"   DYING FAST within the memory (S.dyingFastRecent), whether or not a retreat is left:
--             the last stand's shield or the next escape (a reckless reveal, a lethal hit) needs it; not once
--             a recovery is healed with nobody here (S._alarmOver)
--   "panic"   at the panic floor with the shed ready (S.panicTumbleReady)
-- `activeOnly` asks only the first five, the ones where the escape is already under way. The basher's
-- round uses that: for "dying" and "panic" the danger level ACTS (S.panicFirst, S.disengage) instead
-- of waiting, so a round is never held for an escape that never starts (Silent gates rule 3); for
-- "player" the round holds its attacks below the danger level (basher/001). The optional spenders (the
-- class cure, the Hot Springs heal, a DIAGNOSE) honour all eight: holding them costs a cure or a heal
-- for at most `dyingFastMemory` seconds, never a move.
-- Side-effect-free. Nil-safe for a caller in another file (`if ataxia_escapeOwnsEq then`).
function ataxia_escapeOwnsEq(activeOnly)
  local T = ataxiaTemp or {}
  -- A recovery hover that is UP is out of the fight (escape mode lives on to ESCAPE_MODE_MAX there,
  -- because the room number does not change): its Hot Springs heal and DIAGNOSE go on.
  if S.state == "recovering" and not S.recoverGround and S.flying and (S.flightConfirmed or S._gmcpFlying()) then
    return false
  end
  -- Escape mode in ANOTHER room than the one it was armed in has landed: the arrival tick can run
  -- before S.escapeCheckRoom lifts it (handler order), and its DIAGNOSE must not wait for nothing.
  local cur = M.map and M.map.current
  if T.escapeMode and not (T.escapeRoom ~= nil and cur ~= nil and cur ~= T.escapeRoom) then
    return true, "escape mode: an escape is leaving the room", "escape"
  end
  if S.pullHitPending() then return true, "a pull's hit is the next round, and its step out rides it", "pull" end
  if S.moveLocked() then return true, "a tumble is in flight", "tumble" end
  if S._retreatInFlight() then return true, "a retreat is queued and has not landed", "retreat" end
  if S._standOwnsMove() then
    return true, "a last-stand shield waits for the equilibrium", "stand"
  end
  if activeOnly then return false end
  -- 2026-12-14 (Gemini review): the panic shed runs with the explorer off (S._panicGateWhyNot), so the
  -- optional spenders wait for it there too.
  if S._panicGateWhyNot() then return false end
  -- THE PLAYER'S ESCAPE WAITS TO LEAVE (2026-12-04 review): the optional spenders wait with it. Not in
  -- `activeOnly`: the round asks that ABOVE the danger level's shield, and the wait must not hold the
  -- shield; the round holds its attacks for the wait itself, below it (basher/001 attackRound).
  local outWait = ataxia_playerOutWaits and ataxia_playerOutWaits()
  if outWait then return true, "the player's ESCAPE waits to leave: " .. outWait, "player" end
  -- The Magi kite owns its own moves and casts (mnemosyne/018). Dying fast at or under the escape line it leaves with no cast (mustLeave there).
  local K = M.magiKite
  if K and K.active and K.active() then return false end
  local recent, ago = S.dyingFastRecent()
  if recent and not S._alarmOver() then
    return true, string.format("DYING FAST %.1fs ago: the escape goes first", ago or 0), "dying"
  end
  local hp = hppFresh()
  if hp and hp > 0 and S._panicHpHit(hp) and S.panicTumbleReady(hp) then
    return true, "at the panic floor (" .. hp .. "%) with the shed ready", "panic"
  end
  return false
end

-- ---------------------------------------------------------------------------
-- SECLUSION (Jester boon, v4.7.385)
-- ---------------------------------------------------------------------------
-- "Returning to a hermit cures you of all afflictions and restores you to 200% of your maximum
-- health. Not effective in the same location. This effect can only occur once per ripple."
--
-- The explorer ACTIVATEs the hermit in the holding room on the descent (008, `_exploreMove`).
-- Here we cash it in: FLING HERMIT AT GROUND (AB 608, 3.00s of BALANCE) teleports us back to the
-- holding room, which is exactly the "leave AND heal" the ladder otherwise needs two steps for.
-- User: at the PANIC FLOOR only (`S._panicHpHit` -- panicAt% or the absolute panicHp), so it does
-- NOT need Roll Hide, and it outranks the tumble when both are held.
--
-- THE LANDING IS HOME, NOT THE NEXT ROOM (2026-12-24, S.onSeclusionRoom; S._homeHere has the evidence). A fling that never
-- lands (no card) times out after SECLUSION_WAIT and stays SPENT for the ripple, so the next prompt falls through to the
-- tumble or the ladder rather than re-throwing a dead card. The fling's own lines are UNCAPTURED.
-- SECLUSION_WAIT IS ONE BALANCE (tier 1 review of v4.7.696; it was 8 s). It ends a return that the game ran and that did
-- nothing (a refusal is answered at once: S.onRideLine), and while it runs the escape
-- holds the panic tumble ("a Seclusion fling is in flight"). The entry waits in the free queue for our
-- balance, and the teleport comes with the command. The fling's own cost is 3.00 s of balance BASE
-- (kb/raw/abadmin/tarot_hermit_608.txt), and in our two Runewarden wade records of 2026-12-15, 1,321 of
-- 1,503 "Balance used" readings are 3.1 s or less (the 6.2-6.3 s ones are tumbles). Longer than that,
-- the return most likely did nothing, and the tumble waits for the same balance anyway.
S.SECLUSION_WAIT = 3
-- THE RETURN WAITS FOR OUR BALANCE, AND NOTHING MAY FLUSH IT MEANWHILE (v4.7.808). OURS, 2026-12-21 11:54:52: PANIC at 28%, SAY RIDE HOME
-- queued off balance (a tumble, 5.4 s). EMERGENCY_COOLDOWN ran out at 54.209, a retreat sent `cq all` and a tumble, and the ride went 50 ms later
-- only because the balance came first: cured and at 54330 health. A tumble waits for the same balance, so holding it back costs nothing. While the
-- balance or the equilibrium is down (S.RIDE_MAX s at most) and for 1 s after it is back the return owns the moment; then the ladder goes on.
-- Counted from the LAST send (S._rideAgain): a ride sent again at 6 s waits for an equilibrium that comes at 9.
-- ONCE THE ENTRY RAN AND NO REFUSAL CAME, NOTHING WAITS (2026-12-24): stupidity can eat the words. Each new stun or paralysis kept the
-- hold up then, and the tumble went 7 s later (a replay: 9.0 s in place of 2.0).
S.RIDE_MAX = 8
local function rideSentAt()
  local t = ataxiaTemp or {}
  local at = tonumber(t.seclusionSentAt)
  return at and math.max(at, tonumber(t.rideTry and t.rideTry.sentAt) or at) or nil
end
local function rideRanUnanswered()
  local r = ataxiaTemp and ataxiaTemp.rideTry
  return type(r) == "table" and r.ran == true and now() - (tonumber(r.ranSeen) or 0) > S.RIDE_ANSWER
end
function S.rideWaits()
  local t = ataxiaTemp or {}
  local at = rideSentAt()
  if not at then return false end
  local age = now() - at
  if age < 0 or age > S.RIDE_MAX or rideRanUnanswered() then return false end
  -- All that the free queue waits for (S._moveAble), so a stun or a web counts too (2026-12-24): a tumble would wait for the same.
  local able, why = S._moveAble()
  if not able and why ~= "no balance reading" then
    t.rideDownAt = now()
    S._lastEmergencyAt = now() - EMERGENCY_COOLDOWN + 1 -- the other gates of the ladder, for the same second
    return true, "the return waits for our balance (" .. tostring(why) .. ")"
  end
  local downAt = tonumber(t.rideDownAt)
  if not downAt or downAt < at then return false end
  if (tonumber(t.rideUpAt) or 0) < downAt then -- the first look with the balance back: the second counts from here
    t.rideUpAt = now()
    S._lastEmergencyAt = now() - EMERGENCY_COOLDOWN + 1
  end
  if now() - t.rideUpAt < 1 then return true, "the balance is back: the return goes now" end
  return false
end

-- The return still owns the moment: it waits for the balance, or its last send is less than SECLUSION_WAIT s old.
-- Asked by the player's ESCAPE (S._outLeave) and by the tick (S.onTick).
function S.rideInFlight()
  local at = rideSentAt()
  if not at then return false end
  local rides, why = S.rideWaits()
  if rides then return true, why end
  if ataxiaTemp.seclusionKind == "raido" and rideRanUnanswered() then return false end -- the hermit's landing time is not known
  local since = now() - at
  if since >= 0 and since <= S.SECLUSION_WAIT then return true, "the return is on its way" end
  return false
end

-- HOMEBOUND, THE SAME RETURN (stage 2 of the boon use, 2026-12-15). "Returning to your raido cures you of all afflictions and restores you
-- to 200% of your maximum health. Not effective in the same location. This effect can only occur once per ripple." (the boon screen, OURS,
-- 2026-12-15). The explorer sketches the raido in the holding room (008); SAY RIDE HOME takes us back to it (kb/raw/abadmin/
-- runelore_raido_1150.txt: not entangled, not paralysed). The hermit's whole path is reused: the same state, holds, timeout and landing,
-- so every reader of `seclusionSentAt` (the escape's question, the player's ESCAPE) waits for this one too.
-- ON BY DEFAULT (the maintainer, 2026-12-15, and our numbers: kb/mechanics/mnemosyne-boons.md, "Homebound and Seclusion: worth and
-- cost"). 23 of the 40 ripples of ours that reached 35% health ended in a death, and a return to 200% with a full cure is the best way out
-- there; an unproven command costs at most one balance: the panic tumble follows after EMERGENCY_COOLDOWN (onVitals), and the explorer
-- and the player's ESCAPE wait SECLUSION_WAIT. SAY RIDE HOME took us home, cured, on 2026-12-21 11:54:54 (live check 203); FLING HERMIT is not seen yet (206).
-- `mnem use homebound|seclusion off` (ataxia.settings.homeboundReturn / seclusionReturn = false) or `sketch` (laid, no return of ours).
-- The hermit goes first when both are armed. What lies in the holding room: ataxiaTemp.raidoRipple / hermitRipple (008 M._exploreMove).
-- WHAT STOPS A SAY, by the names of the affliction database (kb/afflictions/afflictions.json): "speechless" ("rendered entirely unable to
-- communicate"), "laceratedthroat" and "slashedthroat" ("makes vocal work difficult"), and "petrified" ("You may no longer SAY while
-- PETRIFIED. This includes for RIDE HOME", kb/raw/announcements/old_classleads_2018.txt). The throats are UNVERIFIED as a refusal:
-- "difficult" may still pass. crushedthroat is out: its record names only pipes.
-- NOTE (re-review): nothing of ours sets `speechless` today (a grep of src_new: only this list); it counts once a tracker or GMCP names it.
local SPEECH_BLOCKS = { "speechless", "petrified", "laceratedthroat", "slashedthroat" }
S.SPEECH_BLOCKS = SPEECH_BLOCKS
local function returnOn(v) return v ~= false and v ~= "sketch" end
S.returnOn = returnOn
local function speechBlocked()
  local a = (ataxia and ataxia.afflictions) or {}
  for _, k in ipairs(SPEECH_BLOCKS) do if a[k] then return k end end
  return nil
end
local function homeReturn()
  local t = ataxiaTemp or {}
  local set = (ataxia and ataxia.settings) or {}
  if mnemSeclusion and t.hermitRipple and not t.seclusionUsed and returnOn(set.seclusionReturn) then -- a spent hermit does not hide the raido
    return "hermit"
  end
  if mnemHomebound and t.raidoRipple and not t.raidoUsed and returnOn(set.homeboundReturn) then
    return "raido"
  end
  return nil
end
S.homeReturn = homeReturn

function S._seclusionReady()
  local MAP = M.map
  local kind = homeReturn()
  if not kind then return false end -- no hermit activated (or raido sketched, and switched on) this ripple
  local t = ataxiaTemp or {}
  if t.seclusionSentAt then return false end
  if kind == "hermit" and t.seclusionUsed then return false end
  if kind == "raido" and t.raidoUsed then return false end
  if S._bound() then return false end
  if kind == "raido" and speechBlocked() then return false end
  -- "Not effective in the same location."
  local home = (kind == "hermit") and t.seclusionRoom or t.raidoRoom
  if home ~= nil and MAP and MAP.current == home
     and not (MAP.drActive and MAP.drActive()) then
    return false
  end
  return true, kind
end

-- A RETURN THAT THE GAME REFUSED GOES AGAIN, AND IS NOT SPENT (2026-12-24). OURS, 2026-12-22 16:42:35.538 (wade 213, ripple 76, the last life):
-- "[System]: Running queued free command: LVMOVE", and in the same moment "You must regain equilibrium first.": stupidity had spent the
-- equilibrium 2 ms before. The game held the words and ran them at 36.955, into a stun, and that was the end of them. A new `free` entry waits for
-- the stun too (kb/mechanics/balance-and-queueing.md) and would have run at 37.332, 0.4 s before the room changed; we died 14 s later.
-- ONLY THE ANSWER TO OUR OWN ENTRY COUNTS. `ataxiaTemp.rideTry` follows it: the alias line names the return, then Added, then Running, and a
-- refusal within RIDE_ANSWER s of that run, before any other entry runs. At most RIDE_RESENDS times, and never past RIDE_MAX s from the first send.
S.RIDE_CMD = { raido = "say ride home", hermit = "fling hermit at ground" }
S.RIDE_RESENDS = 2
S.RIDE_ANSWER = 0.25
S.RIDE_BACKS = 2 -- how often in one ripple a return that never happened is given back to us
S.RIDE_LANDED = "You hear the distant whinny of a wild horse and are carried through the ether back to your rune."
S.RIDE_REFUSALS = { ["You are too stunned to be able to do anything."] = "stunned", ["You are paralysed and unable to do that."] = "paralysed" }
for text, what in pairs(MOVE_REFUSALS) do S.RIDE_REFUSALS[text] = "must regain " .. what end

-- The return did not happen: may the next panic use it again? Yes when the game refused it, or took the entry and never ran it. `gone`: the
-- entry has left the queue for sure. Else a hermit stays spent: its landing has no known line that would tell us of a late run (the raido's has).
-- With no line of the queue (`CONFIG SHOWQUEUEALERTS OFF`) we know nothing, and it stays spent. Returns true or false, and why.
function S._rideGiveBack(gone)
  local t = ataxiaTemp or {}
  local r = t.rideTry
  t.rideTry = nil
  if not r then return false, "no record of the send" end
  local never = r.added and not r.ran and (gone or r.kind == "raido")
  if not (r.refused or never) then return false, r.ran and "the game ran it" or "the game's queue lines do not say" end
  if (tonumber(t.rideBacks) or 0) >= S.RIDE_BACKS then return false, "given back " .. S.RIDE_BACKS .. " times already" end
  t.rideBacks = (tonumber(t.rideBacks) or 0) + 1
  if r.kind == "raido" then t.raidoUsed = nil else t.seclusionUsed = nil end
  return true, r.refused and ("refused: " .. r.refused) or "it never ran"
end

-- THE END OF A RETURN THAT DID NOT LAND GIVES THE ROOM BACK (re-review of v4.7.696). Its hold (HOLD_TIMEOUT, 8 s) and escape mode (up to 12 s)
-- stop every attack round, the last stand's TOUCH SHIELD with it (basher/001), and with no tumble after (no Roll Hide, the retreat
-- spent) nothing else ends them. So both end here, unless another escape has armed its own since (a new timer id).
-- `refused`: the last re-send was refused too; it ends at once.
function S._rideOver(refused)
  if S._seclusionT then pcall(killTimer, S._seclusionT); S._seclusionT = nil end
  local t = ataxiaTemp
  if not (t and t.seclusionSentAt) then return end
  if not refused and S.rideWaits() then S._seclusionT = tempTimer(0.5, function() S._rideOver() end) return end
  t.seclusionSentAt = nil
  local own = t.seclusionOwn or {}
  if own.hold and S._holdT == own.hold then S._clearHold() end
  if own.esc and S._escapeT == own.esc then S.escapeOff() end
  local raido = t.seclusionKind == "raido"
  local back, why = S._rideGiveBack()
  S._decide("hold", "<indian_red>" .. (raido and "HOMEBOUND" or "SECLUSION") .. "<reset> -- the "
    .. (raido and "ride home" or "hermit fling") .. " never landed; "
    .. (back and ("ours again for the next panic (" .. why .. ").") or "spent for this ripple."), "seclusion")
end

function S._rideSend(kind)
  if S._seclusionT then pcall(killTimer, S._seclusionT) end
  S._seclusionT = tempTimer(S.SECLUSION_WAIT, function() S._rideOver() end)
  S._queueMove({ "stand", S.RIDE_CMD[kind] }) -- one entry (v4.7.515)
end

-- The game refused the entry that it ran. True when the return goes again, else false and why.
function S._rideAgain(what)
  local t = ataxiaTemp
  local r = t.rideTry
  r.refused = what
  local no = (r.n >= S.RIDE_RESENDS and "after " .. r.n .. " re-sends")
    or (now() - t.seclusionSentAt >= S.RIDE_MAX and S.RIDE_MAX .. " s after the first send")
    or (r.kind == "raido" and speechBlocked()) or nil
  if no then
    -- Printed after the pass: 006_GAG deletes the refusal line.
    tempTimer(0, function() if ataxiaTemp and ataxiaTemp.rideTry == r then S._rideOver(true) end end)
    return false, no
  end
  r.n, r.sentAt = r.n + 1, now()
  r.named, r.added, r.ran, r.ranAt = nil, nil, nil, nil
  S._lastEmergencyAt = now() -- the new send has the ladder's cooldown to itself, as the first had
  S._rideSend(r.kind)
  local n = r.n
  tempTimer(0, function()
    S._decide("resend move", "<gold>" .. (r.kind == "raido" and "HOMEBOUND" or "SECLUSION") .. "<reset> -- the game refused it ("
      .. what .. "): again " .. n .. "/" .. S.RIDE_RESENDS .. ", the moment we can.", "seclusion")
  end)
  return true
end

-- The game's lines about the return (trigger mnemosyne/175). Returns true when the line was used, else false and why.
function S.onRideLine(text)
  local t = ataxiaTemp
  if type(text) ~= "string" or not t then return false, "no line" end
  if text == S.RIDE_LANDED then
    t.raidoUsed = true -- the rune is gone, whoever said the words and however late
    return S.onSeclusionRoom("line"), "the raido took us home"
  end
  local r = t.seclusionSentAt and t.rideTry
  if not r then return false, "no return of ours is on its way" end
  if text:find('^Alias "lvmove" will now execute: ') then
    r.named = text:find(S.RIDE_CMD[r.kind], 1, true) ~= nil
    return r.named, "the alias names " .. (r.named and "the return" or "another move")
  end
  if text:find("^%[System%]: Added LVMOVE to your ") then
    r.added = r.named or nil
    return r.added == true, "the entry is in the queue"
  end
  local ran = text:match("^%[System%]: Running queued [%w! ]+ command: (.+)$")
  if ran then
    r.ranAt = nil -- what comes now answers this entry, not one before it
    if ran ~= "LVMOVE" or not r.added then return false, "not our entry" end
    r.ran, r.ranAt, r.ranSeen, r.refused = true, now(), now(), nil
    return true, "our entry ran"
  end
  local what = S.RIDE_REFUSALS[text]
  if not what then return false, "no answer to a return" end
  if not r.ranAt or now() - r.ranAt > S.RIDE_ANSWER then return false, "it answers another command" end
  r.ranAt = nil
  return S._rideAgain(what)
end

-- THE RIDE HOME IN PLACE OF A TUMBLE THAT ONLY WAITS (re-check of v4.7.846). A rate alarm queues the tumble above the panic floor, off balance; no
-- ride is asked there. Then the state is "recovering", health falls through the floor, and nobody asked the ride: in a replay 30%, 18%, 6%. Both
-- wait for the same balance; the ride goes at once and heals us to 200%, the tumble keeps us about 4 s more in the room. Not once the tumble
-- began, nor when the queue has run it. The panic's own marks go back, so a ride that fails leaves the tumble to the next prompt.
function S._rideNotTumble(hp)
  if S.state ~= "recovering" or not S.recoverGround or S.moveLocked() or not S._retreatInFlight() then return false, "no tumble waits" end
  local w = S._moveWatch
  -- Run a moment ago: the "You begin to tumble" line is on its way. Not a run that the game held for a recovery, nor one that a stun ate.
  if w and w.ranAt and not w.held and now() - w.ranAt < 0.5 then return false, "the queue ran it" end
  if not (hp > 0 and S._panicHpHit(hp) and S._rideWorth()) or not S._seclusionReady() then return false, "no ride for this" end
  local b = w and w.before
  if b then
    S._undoPanic(M.map and M.map.current, b.lastPanicAt, b.panicFrom)
    ataxiaTemp.recklessCuredAt = b.reckless -- the exemption that this tumble went on (S._spendExemption) was not used
    if type(ataxiaTemp.mnemDragged) == "table" then ataxiaTemp.mnemDragged.used = b.dragged end
  end
  return S._maybeSeclusion(hp)
end

-- THE RIDE HEALS HEALTH, once a ripple (v4.7.849). Our "life" can be low by our mana alone because a corrupted priest COULD come: no ride for that, we only
-- leave. With him here it stays a way out. True when health (and Font's mana) is at the panic line, or he is here.
function S._rideWorth()
  local P = M.priest
  if not (P and P.life and P.life()) or P.here() then return true end
  local blows = ataxiaBasher_safeHpp and tonumber((ataxiaBasher_safeHpp("blows")))
  if not blows or blows <= S.panicLine() then return true end
  local raw, floor = ataxia_effHp and tonumber((ataxia_effHp("blows"))), S.panicFloor()
  return floor > 0 and raw ~= nil and raw > 0 and raw <= floor
end
function S._maybeSeclusion(hpNow)
  local MAP = M.map
  local ready, kind = S._seclusionReady()
  if not ready then return false end
  local hp = tonumber(hpNow) or hpp()
  if not S._panicHpHit(hp) or not S._rideWorth() then return false end
  ataxiaTemp = ataxiaTemp or {}
  if kind == "raido" then ataxiaTemp.raidoUsed = true else ataxiaTemp.seclusionUsed = true end
  ataxiaTemp.seclusionKind = kind
  ataxiaTemp.seclusionSentAt = now()
  ataxiaTemp.seclusionFrom = MAP and MAP.current
  ataxiaTemp.rideTry = { kind = kind, n = 0, sentAt = now() } -- S.onRideLine
  S._lastEmergencyAt = now()
  sendNoted("cq all", "the Seclusion fling")
  S._forgetUnlandedRetreat() -- the way out that waited in the queue is gone with it: the landing at home is not its landing
  if S.flying then send("land"); S.flying = nil end
  S.reset("seclusion")
  if M._disarmMove then M._disarmMove() end -- a step of the sweep in flight: its timeout sent it again, over the return
  -- Hold the dispatcher (the panic tumble's reasoning): the next attack's addclearfull would
  -- otherwise wipe the queued fling while we wait for balance.
  ataxiaTemp.swarmHold = true
  if S._holdT then pcall(killTimer, S._holdT) end
  S._holdT = tempTimer(HOLD_TIMEOUT, function()
    S._holdT = nil
    ataxiaTemp.swarmHold = nil
  end)
  S.escapeOn("seclusion")
  ataxiaTemp.seclusionOwn = { hold = S._holdT, esc = S._escapeT } -- S._rideOver
  S._rideSend(kind)
  if kind == "raido" then
    S._decide("homebound", "<indian_red>PANIC (" .. hp .. "% hp)<reset> -- <gold>HOMEBOUND<reset>: riding home to the raido"
      .. " (cure all, 200% health), then straight back down.")
  else
    S._decide("seclusion", "<indian_red>PANIC (" .. hp .. "% hp)<reset> -- <gold>SECLUSION<reset>: flinging the hermit home"
      .. " (cure all, 200% health), then straight back down.")
  end
  return true
end

-- ARE WE HOME? (2026-12-24) Any new room was read as the landing. OURS, 2026-12-22 16:42:37.768 (wade 213, ripple 76): we came into the room next
-- door by no command of ours, the ride lost; we called it home, emptied the queue and went "back down" there, and were slain 14 s later. The
-- holding room is "Wading the Mnemosyne" and has one number for a whole wade, which no other room of that wade has (506 room messages, our 11
-- record files of 2026-12-21 to 23). So the name, or the number it was laid under, proves it. Under dementia the game invents both. Then the
-- prose does: the exits line that names `down` alone (005 MAP.onExitsLine: no room of the grid has it), or the raido's own line (S.onRideLine).
-- Both come after the room message, the raido's 4 to 7 ms after it (OURS, 6 rides).
S.RIDE_HOME_ROOM = "Wading the Mnemosyne"
function S._homeHere()
  local info = gmcp and gmcp.Room and gmcp.Room.Info
  if type(info) == "table" and type(info.name) == "string" and info.name:find(S.RIDE_HOME_ROOM, 1, true) == 1 then return true, "its name" end
  local MAP, t = M.map, ataxiaTemp or {}
  if not MAP or MAP.current == nil or (MAP.drActive and MAP.drActive()) then return false, "no room number to trust" end
  local home = t.raidoRoom
  if t.seclusionKind ~= "raido" then home = t.seclusionRoom end
  if home ~= nil and MAP.current == home then return true, "the room it was laid in" end
  return false, "another room"
end

-- Called from the explorer's gmcp.Room.Info handler (008) BEFORE it decides anything, and with `proof` from the lines that say we are home.
-- Returns true when this was the landing and it has been handled. Any other room is an ordinary arrival, and a return that still waits in the queue
-- lives on there: its hold and its timer run, and escape mode moves with us (S.escapeCheckRoom would end it, and a spender could take the
-- equilibrium that the return waits for).
function S.onSeclusionRoom(proof)
  local MAP = M.map
  local t = ataxiaTemp
  if not (t and t.seclusionSentAt) then return false end
  if now() - rideSentAt() > S.RIDE_MAX + 1 then t.seclusionSentAt = nil; return false end -- the timer ends it before
  local dr = MAP and MAP.drActive and MAP.drActive()
  if not proof then
    if not dr and MAP and MAP.current ~= nil and MAP.current == t.seclusionFrom then return false end
    if not S._homeHere() then
      if t.escapeMode and MAP and t.escapeRoom ~= MAP.current then
        t.escapeRoom = MAP.current
        -- The way out that our `cq all` should have deleted ran before it: we left. Without its record a ride that fails sent us back in.
        S._retreat = S._retreat or { from = t.seclusionFrom, at = now() }
        S._noteLanding()
        S._why("note", "another room, and not home: the return still waits in the queue")
      end
      return false
    end
  end
  t.seclusionSentAt, t.rideTry = nil, nil
  S._restoreRetreat() -- home and healed: a new way down has its one retreat again
  if S._seclusionT then pcall(killTimer, S._seclusionT); S._seclusionT = nil end
  -- A slain line is being judged (S.deathHold): this room can be the rebirth's, and no step may leave it before the death is judged. The
  -- fling's own hold (HOLD_TIMEOUT from the fling) ends here all the same: after a save the sweep goes down, and stood among the denizens
  -- without a round until it was over. The hold of another escape, armed since, stays.
  if t.rfDeathHold and now() - (tonumber(t.rfDeathHold.at) or 0) <= S.RF_VERIFY * 2 then
    local own = t.seclusionOwn or {}
    if S._escapeT == own.esc then S.escapeOff() end
    if S._holdT == own.hold then S._clearHold() end
    return false
  end
  -- Under dead reckoning the holding room sits on the origin cell (`down` carries no 2-D step).
  -- The descent's own exits line then replaces whatever the holding room wrote there.
  -- We STAND there too (2026-12-21): with the map still on the cell we fled, the step down was written as a door from that cell to the origin.
  -- A step that was in flight is undone, as at a death: the landing's own Room.Info was counted as that step.
  if dr and MAP.drHome then MAP.drHome() end
  S.escapeOff()
  ataxiaTemp.swarmHold = nil
  if S._holdT then pcall(killTimer, S._holdT); S._holdT = nil end
  S._decide("go back down", "<gold>" .. (t.seclusionKind == "raido" and "HOMEBOUND" or "SECLUSION") .. "<reset> -- home, healed; going back down.")
  if M.explore and M.explore.on and M._exploreMove then
    M.explore.moving = false
    sendNoted("cq all", "home: what still waited belongs to the room we left") -- 2026-12-21: a tumble west ran at full health in the first room below
    M._exploreMove("down")
  end
  return true
end

-- ---------------------------------------------------------------------------
-- A TUMBLE THAT NEVER LANDED (v4.7.233)
-- ---------------------------------------------------------------------------
-- Death log, 2026-08-07:
--
--   You begin to tumble agilely to the north.
--   ... [ shiv PAR dis ]        <- paralysed, still in the room
--   ... You have been slain by a HaHaHa lancer.
--
-- "You begin to tumble agilely to the north." is the START of a two-stage action, not its
-- completion. Something between the two halves can stop it and we simply stay put -- and NOTHING
-- checked. (Not the paralysis itself: see "WHAT DOES NOT CANCEL" below.) The panic tumble is a raw free-queued send with no
-- confirmation of any kind, so the one move the anti-death ladder depends on was the only move
-- in this module that could fail silently.
--
-- Confirmation is the ROOM CHANGING. Not a success line -- the game prints several depending
-- on how the tumble ends, and picking one to trust is how triggers ship dead here. If the room
-- number is the same `TUMBLE_CONFIRM` seconds later, the tumble did not happen: re-send it,
-- with `stand` in front (needed for a leap, harmless for a tumble) and bounded retries
-- so a genuinely stuck character cannot spin forever.
-- 5s, not 2 (v4.7.234). The user timed a REAL tumble: start 11:52:29.160, "You tumble out of
-- the room." at 11:52:33.178 -- FOUR SECONDS. The 2s window shipped in v4.7.233 would have
-- fired mid-tumble, re-sending a move that was working and landing us two rooms away or
-- burning the queue on a duplicate. A retry window shorter than the action it is guarding is
-- not a safety net, it is a second bug.
--
-- This is only the FALLBACK now: "You tumble out of the room." is the game's own completion
-- line and confirms it directly (trigger misc_alerts/005). The timer covers the case where
-- that line never arrives at all -- which is exactly the paralysis case that started this.
--
-- WHAT DOES NOT CANCEL A TUMBLE (2026-12-14, death 2026-12-11_144044; kb/afflictions/limb-damage.md). The analysis
-- said a stun cancelled that tumble and asked for a re-send as soon as the stun ends. The prompt's `stu` is STUPIDITY
-- (008_Affliction_Colouring), and in the raw logs tumbles landed on time through a stun, a knockdown, paralysis,
-- an impale, a transfixion and stupidity. So none of those states may re-send: the second tumble would cancel a
-- running one and cost its balance. Why that one tumble never landed is not known. The game's own line ("You cease your
-- tumbling.") and this timer are the only evidence of a loss. The timer stays at 5 s: a landing comes at 3.91 to
-- 4.09 s in the raw logs, and a re-send at 4.5 s would have met the transfix in the same moment (14:40:40.965).
S.TUMBLE_CONFIRM = 5          -- seconds to allow a tumble to land before re-sending
S.TUMBLE_RETRIES = 2          -- re-sends before giving up and letting the ladder decide
S.PULL_RETRIES   = 2          -- re-sends of a lost tactical retreat before handing back
S.ARRIVE_SETTLE   = 1.5       -- seconds after a tumble resolves before denizensHere is trusted
S.ESCAPE_MODE_MAX = 12        -- hard cap on escape mode, so it can never wedge the basher

-- ---------------------------------------------------------------------------
-- MOVEMENT LOCK (v4.7.243)
-- ---------------------------------------------------------------------------
-- User: "If we tumble and then leap or walk in a direction it cancels the tumble."
--
-- A tumble takes ~4 seconds between "You begin to tumble agilely to the <dir>." and "You tumble
-- out of the room.", and any other movement inside that window CANCELS it. We were doing this
-- to ourselves: a Roll Hide pull tumble leaves `S.state == "pulling"`, so `S.onVitals` stays
-- live and two seconds later fires `cq all` + `_beginEscape` -> `stand;leap <dir>`. Three other
-- paths can do the same -- the tick's low-HP escape, the tick's panic branch, and the pull
-- retry -- and the ice-slip recovery re-sends a bare walk on top.
--
-- So movement is SERIALISED: while a tumble is in flight, no code path may send another move.
-- The state already exists (`ataxiaTemp.tumbleDir`, armed by `S.onTumbleStart`, cleared by
-- `S.onTumbleDone` on the game's own completion line or the TUMBLE_CONFIRM fallback) -- this
-- only reads it, so there is no second lifecycle to keep in sync.
--
-- HEALING IS NOT MOVEMENT and is deliberately outside the lock: `_maybeTincture` must still
-- fire while we are tumbling, because that is exactly when we need it.
function S.moveLocked()
  return (ataxiaTemp and ataxiaTemp.tumbleDir ~= nil) or false
end

-- ---------------------------------------------------------------------------
-- ESCAPE MODE (v4.7.243)
-- ---------------------------------------------------------------------------
-- User: "We should've stopped attacking here and put a priority on leaving the room."
--
-- We swung Valafar at 1024 HP of an ~18,700 pool. The existing suppression is three ad-hoc
-- holds (swarmHold 8s, bardComposeHold 3s, phialHold 4s) armed inconsistently -- `_beginReenter`
-- and `_beginPull`'s fallback arm nothing at all -- and each is really "protect this one queued
-- command", not "we are leaving".
--
-- This is the single authoritative answer to "are we trying to get out?". Set on entry to every
-- escape decision, cleared when the room actually CHANGES (the only real evidence we got out),
-- on reset, or at ESCAPE_MODE_MAX so a wedged escape cannot mute the basher forever.
function S.escapeOn(why)
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.escapeMode = true
  S._leftAt = now() -- 2026-11-30: an escape that starts answers the dying-fast memory (S.dyingFastRecent)
  ataxiaTemp.escapeRoom = M.map and M.map.current
  if S._escapeT then pcall(killTimer, S._escapeT) end
  S._escapeT = tempTimer(tonumber(S.ESCAPE_MODE_MAX) or 12, function()
    S._escapeT = nil
    if ataxiaTemp and ataxiaTemp.escapeMode then
      ataxiaTemp.escapeMode = nil
      -- ONLY SAY "SWINGING" IF WE WILL (v4.7.321). The death log printed "swinging again" twice
      -- while the recovery hold was still being refreshed every tick -- we did not swing again at
      -- all. Same class as v4.7.314's banner that was never true.
      if ataxiaTemp.swarmHold or ataxiaTemp.phialHold or ataxiaTemp.bardComposeHold then
        S._echo("<grey>escape mode expired -- another hold still keeps attacks off (" .. tostring(S.state) .. ").")
      else
        S._echo("<grey>escape mode expired -- swinging again.")
      end
    end
  end)
  if why and not S._escapeAnnounced then
    S._escapeAnnounced = true
    S._decide("escape mode", "<indian_red>ESCAPE MODE<reset> -- attacks held until we are out (" .. why .. ").")
  end
end

function S.escapeOff()
  if ataxiaTemp then ataxiaTemp.escapeMode = nil; ataxiaTemp.escapeRoom = nil end
  if S._escapeT then pcall(killTimer, S._escapeT); S._escapeT = nil end
  S._escapeAnnounced = nil
end

-- Called from the arrival path: the room number changing is the only real proof we left.
function S.escapeCheckRoom()
  -- The move watch ends on arrival (v4.7.515), escape mode or not.
  local w = S._moveWatch
  S._lowLanded()
  if w and M.map and M.map.current ~= w.room then S._stopMoveWatch("arrived") end
  -- Another room than the one the last panic fled: a later stand in that room is a return (S._backInPanicRoom).
  local pf = ataxiaTemp and ataxiaTemp.mnemPanicFrom
  local here = M.map and M.map.current
  if type(pf) == "table" and here ~= nil and here ~= pf.room then pf.away = true end
  if not (ataxiaTemp and ataxiaTemp.escapeMode) then return end
  local cur = M.map and M.map.current
  if cur and ataxiaTemp.escapeRoom and cur ~= ataxiaTemp.escapeRoom then
    S.escapeOff()
  end
end

function S.onTumbleStart(dir)
  if type(dir) ~= "string" or dir == "" then return end
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return end
  local MAP = M.map
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.tumbleDir = dir
  ataxiaTemp.tumbleFrom = MAP and MAP.current
  ataxiaTemp.tumbleBeganAt = now() -- its "Balance used" is the next one (S.onBalanceUsed)
  S._againLate()
  -- The panic's tumble is sent without M._tacticalArm: count it from the game's own line (dementia, v4.7.803).
  if MAP and MAP.drArm and MAP.drActive and MAP.drActive() then MAP.drArm(dir) end
  S._tumbleLeft = nil -- it began: S.moveLocked carries the tactic from here
  if ataxiaTemp.mnemTakenBack then pcall(S._takeBackLate) end
  if ataxiaTemp.mnemEmptyBack then pcall(S._emptyBackLate) end
  S._unqueueMend("a tumble started") -- 2026-12-14: our leap must not run in the room we land in
  ataxiaTemp.mnemMendSentAt = nil
  ataxiaTemp.tumbleTries = tonumber(ataxiaTemp.tumbleTries) or 0
  -- A retreat that waited in the queue (impaled, off balance) is leaving only now: restart its
  -- "never left, forget it" clock, or a long wait loses the landing (v4.7.483).
  local r = S._retreat
  if r and not r.landedAt and r.from == (MAP and MAP.current) then r.at = now() end
  if S._tumbleT then pcall(killTimer, S._tumbleT) end
  S._tumbleT = tempTimer(S.TUMBLE_CONFIRM, function()
    S._tumbleT = nil
    S._tumbleCheck()
  end)
end

-- Shared by the CONFIRM-timer fallback and the game's own cancellation line. `why` only
-- changes the echo -- the response to "that tumble did not happen" is the same either way, but for the hand back: `silent`
-- (no line came) means that the last one can still wait in the queue. The cancel line's trigger has cleared the queue.
function S._tumbleRetry(why, silent)
  local tries = (tonumber(ataxiaTemp.tumbleTries) or 0) + 1
  if tries > S.TUMBLE_RETRIES then
    S._decide("hand back", "<indian_red>tumble failed " .. S.TUMBLE_RETRIES .. "x<reset> -- handing back to the ladder.")
    local from = ataxiaTemp.tumbleFrom
    S.onTumbleDone()
    if M._disarmReckoning then M._disarmReckoning() end -- one that still begins arms again (S.onTumbleStart)
    if silent and from ~= nil then
      S._tumbleLeft = { room = from, at = now(), since = now() }
      -- The prompts look at it. With none, this one look at its last second does.
      S._tumbleT = tempTimer((tonumber(S.BOUND_PENDING) or 12) + 0.1, function()
        S._tumbleT = nil
        S._endUncarried()
      end)
    end
    S._endUncarried(true) -- the ladder runs on low health only: a healthy pull ends here
    return
  end
  ataxiaTemp.tumbleTries = tries
  -- Free-queued and stand-first, exactly as the panic sends it. One entry (v4.7.515).
  S._queueMove({ "stand", "tumble " .. ataxiaTemp.tumbleDir })
  S._noteTumbleSent("tumble ") -- v4.7.513
  S._decide("tumble again", "<indian_red>" .. (why or "tumble did not land") .. "<reset> -- retry "
    .. tries .. "/" .. S.TUMBLE_RETRIES .. " <cyan>" .. ataxiaTemp.tumbleDir .. "<reset>.")
  if S._tumbleT then pcall(killTimer, S._tumbleT) end
  S._tumbleT = tempTimer(S.TUMBLE_CONFIRM, function()
    S._tumbleT = nil
    S._tumbleCheck()
  end)
end

function S._tumbleCheck()
  local MAP = M.map
  if not ataxiaTemp or not ataxiaTemp.tumbleDir then return end
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return S.onTumbleDone() end
  -- Moved: the tumble landed. Nothing to do.
  if not MAP or MAP.current ~= ataxiaTemp.tumbleFrom then return S.onTumbleDone() end
  S._tumbleRetry("tumble did not land (still in the same room)", true)
end

-- ---------------------------------------------------------------------------
-- THE GAME TELLS US WHEN A TUMBLE FAILS (v4.7.245)
-- ---------------------------------------------------------------------------
-- "You cease your tumbling." -- captured live 2026-08-10.
--
-- The trigger for this line has existed for a long time (misc_alerts/003) and did two
-- things: print a banner and `cq all`. It never told the swarm, so a cancelled tumble was
-- invisible to the one system that cared. The state machine then sat on `tumbleDir` until
-- the TUMBLE_CONFIRM fallback expired -- and because v4.7.243 made that state a MOVEMENT
-- LOCK, those seconds became seconds in which nothing could move at all.
--
-- The user's log measures the cost exactly: cancel at 11:40:41.115, retry at 11:40:45.938.
-- FOUR AND A HALF SECONDS standing at 14% HP in a burning room, waiting out a timer, while
-- the line that said "this failed" had already been printed and highlighted.
--
-- A fallback timer is for when the game says NOTHING. When it says something, use it.
function S.onTumbleCanceled()
  if not (ataxiaTemp and ataxiaTemp.tumbleDir) then return end
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return S.onTumbleDone() end
  if S._tumbleT then pcall(killTimer, S._tumbleT); S._tumbleT = nil end
  if M._disarmReckoning then M._disarmReckoning() end
  S._tumbleRetry("tumble CANCELLED")
end

function S.onTumbleDone()
  if S._tumbleT then pcall(killTimer, S._tumbleT); S._tumbleT = nil end
  if ataxiaTemp then
    ataxiaTemp.swarmTumbleSentAt = nil -- v4.7.513: no tumble on its way any more
    -- Stamp only when a tumble was actually being tracked, so S.reset()'s unconditional call
    -- cannot fake an arrival and open a settle window over a room we never left.
    if ataxiaTemp.tumbleDir then S.tumbleResolvedAt = now() end
    ataxiaTemp.tumbleDir, ataxiaTemp.tumbleFrom, ataxiaTemp.tumbleTries = nil, nil, nil
  end
end

-- THE HOT SPRINGS HEAL WHILE WE WAIT (2026-11-29; user: "we should be using this in all situations
-- that we can"). A recovery (hover or ground) and the funnel's empty wait hold the attack, so our
-- equilibrium idles: bloodboil takes it when ataxiaBasher_magiHotSpringsHeal (basher/001) says the heal
-- is worth a cast. ataxiaBasher_magiHotSpringsCast sends one `eq` queue entry only with balance and
-- equilibrium up (it runs at once; the recovery hold keeps every `queue addclearfull` round away
-- anyway), and never the `free` queue, so a queued `lvmove` fly or tumble is not deleted. Not while
-- anything moves us (a tumble landing, a retreat still queued, lava), and not while a hover's fly has
-- no airborne evidence: the fly waits for balance and equilibrium, and the cast would keep us on the
-- ground 3.4 s longer. Returns true when it cast. A refusal is recorded once per kind (digits masked).
function S._hotSpringsWait(site)
  if not (magiHotSprings and ataxiaBasher_magiHotSpringsCast) then return false end
  local hold
  if S.moveLocked() then hold = "a tumble is landing"
  elseif M.roomLava and M.roomLava() then hold = "standing in lava: the lava escape owns the queue"
  elseif S._retreatInFlight() then hold = "our retreat is still queued"
  elseif S.flying and not (S.flightConfirmed or S._gmcpFlying()) then hold = "the fly is not up yet" end
  local cast, why = false, hold
  if not hold then
    local okB, c, w = pcall(ataxiaBasher_magiHotSpringsCast, site)
    if okB then cast, why = c, w else why = "error: " .. tostring(c) end
  end
  if cast then
    S._hsSaid = nil
    S._echo("<cyan>bloodboil<reset> -- the Hot Springs heal " .. tostring(site) .. " (" .. tostring(why) .. ").")
    return true
  end
  local key = tostring(site) .. tostring(why):gsub("%d", "")
  if S._hsSaid ~= key then
    S._hsSaid = key
    S._why("hold", "no bloodboil " .. tostring(site) .. ": " .. tostring(why), "bloodboil")
  end
  return false
end

-- A held boon whose command heals or cures (the registry, 024 U.RULES): the same waits, after the Hot Springs heal.
function S._boonWait(site)
  if not ataxiaBoonUse then return false end
  local ok, cast = pcall(ataxiaBoonUse.wait, site)
  return ok and cast == true
end

-- Keep the attack-dispatch hold alive while we hover to recover -- refreshed every
-- recovery tick so the HOLD_TIMEOUT self-clear can't expose us mid-hover.
function S._armRecoverHold()
  ataxiaTemp.swarmHold = true
  if S._holdT then pcall(killTimer, S._holdT) end
  S._holdT = tempTimer(HOLD_TIMEOUT, function()
    S._holdT = nil
    ataxiaTemp.swarmHold = nil
  end)
  if M._waitSip then M._waitSip() end -- the ground recovery's sip (030); it looks at each vitals event too
  if M._askVitals then M._askVitals() end
  if S.recoverGround and ataxiaBasher_bloodshieldQuiet then pcall(ataxiaBasher_bloodshieldQuiet, "in the recovery", "swarm") end
end

-- Low-HP escape ladder (user-driven design after the cave-bat death: at low HP the
-- no-flee "shield in place" answer FAILS -- touch shield needs an arm, and broken arms
-- are exactly what a chip-down death looks like). Outdoors: FLY and hover untouchable
-- while curing (works with every limb broken); indoors: retreat to the previous cleared
-- room and cure while fighting the trickle. No route indoors -> the old shield behavior
-- stands. Triggers on HP alone -- the cave-bat death had only TWO mobs (below the swarm
-- threshold), so mob count must not gate this.
-- Deluge affix: every room is underwater -- FLY is impossible, so the escape ladder
-- and the fly-kite must take their GROUNDED branches instead of wedging on a
-- rejected fly (queued fly fails silently; the "recovering" state would then hover
-- on the ground, attack-gated, until the 60s cap).
-- Two things make flight unavailable in the tower:
--   * the DELUGE affix ("All rooms are underwater") -- the whole ripple;
--   * a denizen that DRAGS US BACK DOWN ("A tentacle shoots up from the ground,
--     wraps itself around you, and drags you back to earth.") -- per-ripple, because
--     the thing that yanked us lives on this ripple and will do it again.
-- Either way FLY is a trap rather than an escape, and the ladder must fall through
-- to the grounded retreat instead of wedging on a fly that never sticks.
-- BOUND MEANS GROUNDED (v4.7.321, from a death). The ladder re-entered the hover while WEBBED:
-- `fly` was refused ("Sticky strands of webbing prevent you from moving."), yet the recovery state
-- and its attack hold were armed anyway, and we sat gated on the ground until we died. Nothing that
-- binds or paralyses us lets us take off.
local FLY_BLOCKERS = { "webbed", "entangled", "transfixation", "impaled", "paralysis",
                       "bound", "daeggerimpale" } -- the last two: the writhe list (001 prios)
-- True and the affliction's name (2026-12-01: a held step out says what holds it), or false.
function S._bound()
  local a = ataxia and ataxia.afflictions
  if not a then return false end
  for _, k in ipairs(FLY_BLOCKERS) do if a[k] then return true, k end end
  return false
end
-- Queries pass true; only a caller choosing a flight announces the once-per-ripple refusal.
function S._canFly(quiet)
  if S._cfg().fly == false then return false, "swarm fly is off" end
  -- Like _preyAffix: exact current-ripple membership, never a substring or run history.
  if M.runHasAffix and M.runHasAffix("Airborne") then
    local reason = "airborne affix: every denizen flies -- no fly this ripple"
    local said = ataxiaTemp and ataxiaTemp.swarmAirborneSaid
    local ripple = M.run and M.run.ripple
    if not quiet and (not said or said.run ~= M.run or said.ripple ~= ripple) then
      ataxiaTemp = ataxiaTemp or {}
      ataxiaTemp.swarmAirborneSaid = { run = M.run, ripple = ripple }
      S._decide("no fly", reason, "fly")
    end
    return false, reason
  end
  if mnemDeluge then return false, "Deluge: every room is underwater" end
  -- TORRENTIAL IS UNDERWATER TOO (death 2026-12-17 09:51, ripple 46): its row says "All rooms are underwater", but only
  -- Deluge grounded us; the hover sent `fly` twice ("You cannot fly while under water.") while a tumble was open.
  if M.runHasAffix and M.runHasAffix("Torrential") then
    return false, "Torrential: every room is underwater"
  end
  if S.grounded and not (S._dragClear and S._dragClear()) then return false, "flight is unsafe on this ripple" end -- 034: who dragged us is not here

  -- Who follows and can fly comes up after us: 3 of our 3 flights over such a kind (OURS, 12 raw records: the honey bee twice, the expulsor angel).
  local up = S._allComeUp()
  if up then return false, up .. " can fly and follows: the air is no way out" end

  local bound, why = S._bound()
  if bound then return false, "bound (" .. tostring(why) .. ")" end
  return true
end

-- Do ALL who stand here follow us into the air? The name of one, or nil. Both must be known: CONSIDER says "It can fly." (basher/001, `flyer`) and the kind
-- follows (S.chases). A flyer that does not follow stays below: the Arcadian archers of 2026-12-21 (0 of 4). Under Prey they come up like everybody: 2 of 2
-- flights, 0.4 and 0.8 s after the take-off (OURS, 2026-12-07), and with every door followed too we fight here. If one of them stays, the flight still splits
-- them. Asked on the ground only: up there the list is the sky's, and who came up is judged by the hover itself.
function S._allComeUp()
  if S._gmcpFlying() then return nil end
  local rows = ataxiaBasher and ataxiaBasher.denizenResist
  local kinds = S._kindsHere()
  if type(rows) ~= "table" then return nil end
  for _, k in ipairs(kinds) do
    local row = rows[k]
    if not (type(row) == "table" and row.flyer == true and (S.chases(k) == true or S._preyAffix())) then return nil end -- Prey: all of them track us
  end
  return kinds[1]
end

-- THE GAME'S OWN WORD ON WHETHER WE ARE AIRBORNE (v4.7.321). Flying renames the gmcp room to
-- "Flying above <room>"; the prompt trigger (318) has echoed "YOU ARE FLYING" off exactly this for
-- a long time. In the death log that echo STOPPED at 12:10:35 -- the prompt knew we had hit the
-- ground -- while the swarm went on believing in the hover for another 52 seconds.
function S._gmcpFlying()
  local name = gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.name
  return type(name) == "string" and name:find("^Flying above") ~= nil
end

-- SEEN UP AT THE MOMENT IT HAPPENS (mutation review, v4.7.321). The recovery tick stamps this as
-- well, but only every RECOVER_TICK: a hover knocked down inside that first window had no "seen
-- up" at all, so the knock-down check below never armed and the hover sat, attack-gated on the
-- ground, until RECOVER_MAX -- the death again, just faster. The room rename IS the takeoff, so
-- the gmcp.Room handler notes it (registered at the bottom of this file).
function S._noteAirborne()
  if S.state == "recovering" and not S.recoverGround and not S.hoverSeenUpAt and S._gmcpFlying() then
    S.hoverSeenUpAt = now()
  end
end

-- HOVERING to heal is only a plan if the air is safer than the ground. Over ONE burning room (v4.7.167) a door is
-- better: it gets us out of the fire. UNDER THE AFFIX BLAZING IT DOES NOT (2026-12-24): every room burns, next door the
-- fire takes about 6% of our maximum each 5 s, in the air the smoke 4%. The affix prints the same burn line, so this gate
-- took the hover away for the whole ripple: 2 of 43 emergencies flew, 221 of 350 elsewhere (OURS). 2026-12-19 17:37:54
-- and 17:38:39, a Bard, hamstrung: the escape on foot never started, two lives; just before we were in the air twice,
-- 34 to 87% health in 7 s and 58 to 95% in 10 s. The counts: .claude/projects/mnemosyne/07-explorer.md, "The hover under Blazing".
-- Volcanic burns every room too, but there a fall costs health ("falling prone will deal damage to you"), and we
-- have measured neither that nor its smoke: as before.
--
-- The swarm's fly-kite does not start over any fire (S.onTick, the PM's ruling of 2026-12-14); one that flies goes on.
-- Does a retreat on foot go from here? Only S._canHover asks. The rules below ask S._canHover in their turn: a nested question hears "no hover".
local askingFoot = false
function S._footGoes()
  if askingFoot then return true end
  askingFoot = true
  local ok, goes = pcall(function()
    local dir = S._backDir() or S._leftAliveSwapDoor() or S._escapeLastResort()
    return dir ~= nil and not S._retreatBlock() -- with no door named, as S._escapeRouteReady: the ladder may take the cleared door instead
  end)
  askingFoot = false
  return not ok or goes
end

-- Does the ground under us burn? The reason, or nil. Under the affix Blazing it does, also where no burn line came for 12 s (M.roomAblaze forgets it
-- then): in the air only the smoke's line comes, so after a long hover the fly-kite could start before the next burn.
function S._overFire()
  local burns = (M.roomAblaze and M.roomAblaze()) or (M.runHasAffix and M.runHasAffix("Blazing"))
  return burns and "the room is ablaze (the air burns)" or nil
end

-- `foot`: does a way out on foot go? Nil: S._footGoes. The player's ESCAPE knows it by itself (S._outLeave).
function S._canHover(quiet, foot)
  local canFly, why = S._canFly(quiet)
  if not canFly then return false, why end
  -- NOT THE SAME FLY AGAIN (v4.7.848). OURS, 2026-12-19 16:45:36, 41% health and four denizens: 10 s without a take-off, "retreating on
  -- foot", and the ladder chose the hover again, so FLY went out for 10 s more. Where a fly did not take, the next way out is a door, if one is
  -- open to us (a retreat that is spent, or no way back: then the fly is tried again).
  local failed = S._flyNotTook
  if failed and failed.room == (M.map and M.map.current) then
    local since = now() - failed.at
    if outLeaving then foot = not outLeaving.hover end
    if foot == nil and since >= 0 and since < (tonumber(S.FLY_RETRY_AFTER) or 10) then foot = S._footGoes() end
    if since >= 0 and since < (tonumber(S.FLY_RETRY_AFTER) or 10) and foot then return false, "the last fly in this room never took" end
  end
  local fire = S._overFire()
  if fire and not (M.runHasAffix and M.runHasAffix("Blazing")) then return false, fire end
  return true
end

-- Is staying provably worse than any door? (v4.7.314)
--
-- Deliberately NOT S._panicHpHit: its percentage line is `panicAt`, which defaults to the SAME
-- 35 as `escapeAt`, so on the low-HP ladder it is true by construction and would be no gate at
-- all -- turning the last resort below into "always", which is not what was asked for. The two
-- honest crash signals are the time-to-death watchdog ("dead in under dangerTTL seconds at this
-- rate", which fires near full health against a big enough spike) and the ABSOLUTE hp floor,
-- which means the same thing at every pool size.
-- ---------------------------------------------------------------------------
-- THE DYING-FAST MEMORY (2026-11-30, the Dyissan death, kb/raw/live/dyissan_swarm_death_2026-11-30.txt)
-- ---------------------------------------------------------------------------
-- 10:08:19.8 the watchdog said "DYING FAST -- 66% and ~6.0s to live, but bound -- leaving the moment
-- we are free". 0.5 s later a potash heal read 93%, the rate no longer counted as extreme, and the
-- intent to leave was gone: the swarm started a PULL ("hit once and pull back"), whose hit was a
-- 4.69 s stormhammer, and the escape that followed waited for that equilibrium at 65 -> 49%.
-- One heal is not safety. For `dyingFastMemory` seconds (default 8) after the last DYING FAST
-- prompt, unless an escape has started since (S._leftAt, stamped by S.escapeOn): no pull starts,
-- onVitals still leaves, staying counts as provably lethal (S._dyingFast), and the optional
-- equilibrium spenders wait (ataxia_escapeOwnsEq). Stamped at the top of S.onVitals.
-- Returns true and the seconds since, or false.
function S.dyingFastRecent()
  local at = tonumber(S._dyingFastAt)
  if not at then return false end
  local since = now() - at
  local mem = tonumber(S._cfg().dyingFastMemory) or 8
  if since < 0 or since >= mem then return false end
  local left = tonumber(S._leftAt)
  if left and left >= at then return false end
  return true, since
end

function S._dyingFast()
  if ataxiaBasher_isDamageRateExtreme and ataxiaBasher_isDamageRateExtreme() then return true end
  if S.dyingFastRecent() then return true end -- 2026-11-30: one heal does not end it
  return S._dyingFastHpFloor()
end

-- The health half of S._dyingFast: the absolute `panicHp` floor. Not a rate alarm, so the no-denizen
-- gate (S._rateAlarmHere) never silences it.
function S._dyingFastHpFloor()
  local floor = tonumber(S._cfg().panicHp) or 0
  if floor <= 0 then return false end
  local raw = (ataxia_effHp and ataxia_effHp()) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.hp)
  -- A missing or blackout reading is "unknown", never "dying" -- the same rule _panicHpHit uses.
  if not raw or raw <= 0 then return false end
  return raw <= floor
end

-- THE EXCEPTION TO THE VALIDATED-ROUTE RULE (v4.7.314, user-directed).
--
-- The ladder refuses unvalidated exits by user decision, and that is right when the cost of
-- being wrong is one wasted move. It is NOT right when the cost of staying is the character.
-- BOILING LAVA already carries this exception (M.onLava takes ANY door because a tick is 35%
-- of the pool); this is the same judgement for the same reason, bounded to the moments where
-- staying is provably lethal rather than merely bad.
--
-- The death this was written for: _backDir returned nil -- it returned nil whenever
-- `explore.fromRoom == MAP.current` (until v4.7.594) or the anchor is stale, both NORMAL after a pull,
-- a tumble or a forced move -- so the ladder answered "fight in place" at ~2,000 HP/s. The room had an
-- east exit the whole time, and we eventually left through it.
--
-- S._panicDir is the scanner rather than a new one: it already prefers the validated back edge,
-- excludes known lava OUTRIGHT, avoids our own standing icewall, and walks a SORTED exit list
-- so the same room chooses the same door every time and the log stays readable.
-- THE LOW-HEALTH RETREAT GOES TO A CLEARED ROOM (2026-12-14, a death; <profile>/wades/deaths/
-- 2026-12-14_103943.txt). "LOW HP (23%) -- retreating to recover -> w." (10:39:06.695) took us into an unexplored
-- room, and all five followed. East, the room we came from and had swept, was behind our own icewall: a leap
-- crosses it. The door to a CLEARED room (rank 1: visited, not the swarm room, not just fled), never lava;
-- the way we came first, then sorted, so one room picks one door. Our own wall on it is no bar while we can
-- leap (S.moveVerb leaps a walled edge); with a leg out it is (no leap; kb/mechanics/walls-and-jumps.md, "Open").
-- Returns the short door, its long form and the room behind it, or nil.
function S._clearedDoor(prefer)
  local MAP = M.map
  local cur = MAP and MAP.current
  local room = cur ~= nil and MAP.rooms and MAP.rooms[cur]
  if not (room and room.exits and MAP.normDir and MAP.shortDir) then return nil end
  local w = S._wallStands(cur)
  local walledLong = (w == true and true) or (type(w) == "string" and MAP.normDir(w)) or nil
  -- Our wall on the door (this room's side, or the room behind's: legEscapeWalled) is crossed only by a leap or
  -- a mountjump. Not with a leg out, with LEAP off, or with Roll Hide under Prey (that escape TUMBLES
  -- to shed the trackers): then a walled door is not taken (Gemini review of v4.7.669). On ice it is taken
  -- (2026-12-14): the move is a tumble, and that crosses the wall.
  local noJump = not S._icyHere(cur) and (S._oneLegOut() or S._jumpRefused() or S._legsOut() or S._cfg().leap == false or (mnemRollHide == true and S._preyAffix()))
  local function ok(long)
    if not (MAP.OFFSETS and MAP.OFFSETS[long]) then return nil end
    local short = MAP.shortDir(long)
    if M.edgeIsLava and M.edgeIsLava(cur, short) then return nil end
    local dest = exitDest(short)
    if dest == nil or (M.roomIsLava and M.roomIsLava(dest)) then return nil end
    if S._exitRank(short) ~= 1 or S._doorToTheRest(short) or S._stayedLately(dest) or S._deadlyRest(short) then return nil end
    local held = ataxiaTemp and ataxiaTemp.backHeld
    if held and held.here == cur and held.room == dest then return nil end -- visited, and not cleared (S._backDir)
    if noJump and (walledLong == true or walledLong == long or (legEscapeWalled(short))) then return nil end
    return short, long, dest
  end
  local pl = prefer and MAP.normDir(prefer)
  if pl and room.exits[pl] ~= nil then
    local a, b, c = ok(pl)
    if a then return a, b, c end
  end
  local dirs = {}
  for d in pairs(room.exits) do dirs[#dirs + 1] = d end
  table.sort(dirs)
  for _, d in ipairs(dirs) do
    local a, b, c = ok(MAP.normDir(d) or d)
    if a then return a, b, c end
  end
  return nil
end

function S._escapeLastResort()
  if S._dyingFast() then return S._panicDir and S._panicDir() end
  -- THE LOCK RETREAT (2026-12-01) may also leave without a validated back route, but only into a
  -- room we cleared (rank 1): an unexplored room can hold the next lock. Not dying, so no gamble.
  if S._lockLeaving then
    local d = S._panicDir and S._panicDir()
    if d and S._exitRank(d) == 1 then return d end
  end
  -- THE LETHAL HIT, AND THE WAY BACK KILLS US TOO (2026-12-14, S._fledDeadly): the next blow here is death, so any other
  -- door, also when health fell with no damage-rate alarm. With no other door the U-turn rule refuses this one.
  -- Not for a way back that our wall shuts (backWallShut): the only move left is a tumble, 4 s in a room whose next blow kills,
  -- and the last stand's shield is up at once. Dying fast, the line above takes any door.
  local r = not S._backDir() and ataxiaTemp and ataxiaTemp.backLeftAliveRoom
  if r and S._fledDeadly(r) and S._lethalHit() then return S._panicDir and S._panicDir() end
  return nil
end

-- DYING FAST WHILE BOUND: NOT THE WALL FIRST (2026-12-14, death 2026-12-11_095124). A pull had queued "point <bracers> nw,
-- leap nw". At 09:51:10.264 we were paralysed and DYING FAST at 77%; the ladder said "leaving the moment we are free" and
-- left the pull in the queue. The server runs that queue on the cure itself (11.609), before our free prompt is answered:
-- the icewall went at 11.610, 2.67 s of equilibrium, and the leap waited until 14.422. 7,731 damage came in, and the
-- shades walked through the wall 0.66 s after we landed. So the move is queued again now, without the wall; the game
-- accepts a queue command while we are paralysed (2026-12-03_102442, 10:24:11.594 [PAR], "queued" at 11.676).
-- It is then an escape of ours (S._escapeStartedAt): the free prompt lets it run and does not send a second leap, which
-- could leave the next room too. Only for a wall pull that waits here:
--   * its entry has not run (no "Running queued ... LVMOVE" line on its watch): once it runs, the wall is up and the leap
--     is next;
--   * the entry does raise a wall ("point" in the alias we sent): on a later cycle the wall already stands, the entry
--     is the leap alone, and forgetting that wall could send a move that is not known to cross it (a Bard's backflip).
--     On ice there is no "point" at all: the step out is a tumble (S._escapeCmds, v4.7.679);
--   * the door exists (S._doorListed, v4.7.679), asked before this room is marked as fled;
--   * Maklak's Promise makes the wall hold followers: that wall stays.
-- The callers are in an emergency (S.onVitals, the bound branch); any other pull keeps its wall. True, or false and why.
function S._dropPullWall(head)
  local cur = M.map and M.map.current
  if not (S.state == "pulling" and S.mode == "wall" and cur ~= nil and cur == S.swarmRoom and S.backShort) then
    return false, "no wall pull waits here"
  end
  if S._maklakWalls() then return false, "Maklak's Promise: the wall holds them" end
  local w = S._moveWatch
  if not w or w.room ~= cur or w.lost then return false, "no pull of ours is in the queue" end
  if w.ranAt then return false, "the pull has run: its wall is up" end
  local a = ataxiaTemp and ataxiaTemp.chainAlias and ataxiaTemp.chainAlias.lvmove
  if not (type(a) == "table" and type(a.text) == "string" and a.text:find("point ", 1, true)) then
    return false, "the queued move raises no wall"
  end
  if S.moveLocked() then return false, "a tumble is in flight" end
  local listed, noDoor = S._doorListed(S.backShort)
  if not listed then return false, noDoor end
  if S.wallRaised then S.wallRaised[cur] = nil end -- noted when it was sent (S._escapeCmds); not raised, as far as we know
  ataxiaTemp.mnemWallDropped = { room = cur, at = now() } -- the icewall's line can still come (S.onIcewall)
  S.mode = "pull"
  S._escaping = true
  S._fled = { room = cur, num = S._roomNum(), at = now() }
  S._noteEscape(cur)
  S._escapeStartedAt = now()
  S._tacticalGo(S.backShort, head .. ", <grey>bound<reset> -- the queued pull goes out without its wall (2.5 s of equilibrium)")
  return true
end

-- OUR ICEWALL ROSE (trigger 281, "You raise your hands dramatically and summon an icewall to the south."). 2026-12-14
-- review: GMCP comes before the text, so in one packet the pull can have run its wall, held its leap on the equilibrium
-- queue, and a hit have bound us, before S._dropPullWall sees the line. It forgot a real wall, and its `cq all` deleted the held
-- leap. The line is the authority: the wall is put back, and the move we queued instead (S._tacticalGo, in the free queue,
-- waiting for that equilibrium) stays when it crosses a wall: a leap, a mountjump, and a TUMBLE (v4.7.679, the log of
-- 2026-12-07 13:18:43.376; S._icyHere has it). A queued tumble means a hurt leg or ice, where a leap is refused or slips, so it is
-- never exchanged for one here; a leg that mends does that (S._legMendCheck). Only a backflip, not known to cross a wall, is
-- sent again (S.moveVerb, now with the wall: the leap). Returns true when it set the wall, or false and why.
function S.onIcewall(dir)
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return false, "not in the tower" end
  local MAP = M.map
  local cur = MAP and MAP.current
  local long = cur ~= nil and type(dir) == "string" and MAP.normDir and MAP.normDir(dir)
  if not long then return false, "no room or no direction" end
  -- OUR ORDER'S LINE (2026-12-24, the third review of T123): the order is done, and what S._forgetUnraised deletes later is not this wall. The room is the
  -- order's: a hit and run's entry can raise it while our map still says next door (its hit found nobody, so all of it runs in one tick). Then the exits line of
  -- that room came first (S.onEntryExits). Without it the step in was refused: hit and `point` ran HERE, and the wall stands here.
  local o, w = S.wallOrder, S._moveWatch
  local ours = type(o) == "table" and MAP.normDir(o.dir) == long and (o.room == cur or (S.state == "pulling" and o.room == S.swarmRoom
    and cur == S.funnelRoom and w ~= nil and w.ranAt ~= nil and (tonumber(w.exitsInAt) or 0) >= w.ranAt))
  local room = ours and o.room or cur
  if ours then S.wallOrder = nil end
  S.wallRaised = S.wallRaised or {}
  S.wallRaised[room] = long
  S.wallNotedAt = S.wallNotedAt or {}
  S.wallNotedAt[room] = now()
  S._wallsRipple = (M.run and tonumber(M.run.ripple)) or 0
  local d = ataxiaTemp and ataxiaTemp.mnemWallDropped
  if not (type(d) == "table" and d.room == room and (now() - d.at) >= 0 and (now() - d.at) <= 3) then return true end
  ataxiaTemp.mnemWallDropped = nil
  -- The move that waits raises a wall itself: it leaps, and its `point` at a wall that stands is refused with no equilibrium lost ("There is already a wall
  -- present in that direction.", OURS, 3 times).
  if ours then return true end
  local ends = w and w.room == cur and not w.lost and w.verb ~= "leap" and w.verb ~= "mountjump" and w.verb ~= "tumble" and not S.moveLocked()
  -- The panic's step away from a boss alone, a priest or the basilisk (S._shedCmd) waits at that door. Its own re-send makes it the tumble.
  if S.state == "recovering" and ends and w.dir and MAP.normDir(w.dir) == long and type(w.resend) == "function" then
    w.resend()
    S._why("note", "the icewall rose after all: the step " .. tostring(w.dir) .. " goes again as the " .. tostring(w.verb or "walk"))
    return true
  end
  if S.state ~= "pulling" or cur ~= S.swarmRoom then return true end
  if S.backShort and MAP.normDir(S.backShort) ~= long then return true end -- the move that waits takes another door
  if S.mode ~= "escape" then S.mode = "wall" end -- a last way out, or the step to the open sky (034), never orders a second wall
  if ends then
    S._tacticalGo(S.backShort, "<cyan>the icewall rose after all<reset> -- the move that crosses it")
  else
    S._why("note", "the icewall rose after all: the queued " .. tostring(w and w.verb or "move") .. " crosses it")
  end
  return true
end

-- "There is already a wall present in that direction.": our order met a wall that stands and that we had no note of. It costs no equilibrium. That is as good
-- as the line of the raise. False with no order of ours (the line names no direction), or in a room that is not the order's: the player's own wall.
function S.onWallStands()
  local o = S.wallOrder
  if type(o) ~= "table" then return false, "no order of ours" end
  local cur, hr = M.map and M.map.current, S._hitRun
  if cur ~= o.room then
    if S.state ~= "pulling" or cur ~= S.funnelRoom then return false, "another room" end
    -- The refused `point` costs no equilibrium, so the leap behind it ran in the same tick, and the room's message stands in front of this line: we
    -- have landed, and the wall is behind us. Not so when a hit and run's entry was refused next door: its `point` ran here (S.onIcewall asks the exits).
    if not (type(hr) == "table" and hr.inHit and not hr.arrivedIn) then
      S.wallRaised, S.wallNotedAt = S.wallRaised or {}, S.wallNotedAt or {}
      S.wallRaised[o.room], S.wallNotedAt[o.room], S.wallOrder = o.dir, now(), nil
      return true
    end
  end
  return S.onIcewall(o.dir)
end

-- CAN WE ACTUALLY LEAVE RIGHT NOW? (v4.7.314) Side-effect-free, so a caller may ask before
-- spending anything. This exists because S.disengage used to call S.reset() -- which sends
-- `cq all` and tears down the running tactic -- BEFORE asking _beginEscape whether an escape was
-- even possible. On a no-route room that is a destructive no-op repeated on every prompt.
-- Same principle as the arming fix below: do not tear down what you have until you know you can
-- replace it.
-- The reason S._escapeRouteReady() said no, in its own order (v4.7.513).
function S._routeWhyNot()
  if S._bound() then return "bound" end
  local stand = S._standOwnsMove()
  if stand then return stand end -- 2026-11-30
  local stalled = S._escapeBoundWhy() -- 2026-12-07: before the hover's answer (the bound holds outdoors)
  if stalled then return stalled end
  if not S._indoors() and S._canHover(true) then return S.moveLocked() and "a tumble is in flight" or nil end
  if S._skyDoor and S._skyDoor() then return nil end -- 034
  local block = S._retreatBlock()
  if block then return type(block) == "string" and block or "a retreat is blocked" end
  if S._backDir() or S._leftAliveSwapDoor() or S._escapeLastResort() ~= nil then return nil end
  return "no route out"
end

function S._escapeRouteReady()
  if S._bound() then return false end -- bound: no fly AND no leap (deep review, v4.7.321)
  if S._standOwnsMove() then return false end -- 2026-11-30: a queued last-stand shield owns the moment
  if S._escapeBoundWhy() then return false end -- 2026-12-07: two stalled returns here, before the hover's answer
  if not S._indoors() and S._canHover(true) then return not S.moveLocked() end
  if S._skyDoor and S._skyDoor() then return true end -- 034
  if S._retreatBlock() then return false end -- v4.7.370: followed, or a U-turn we are not fit for
  if S._backDir() then return true end
  if S._leftAliveSwapDoor() then return true end -- 2026-12-14 (Opus review)
  return S._escapeLastResort() ~= nil
end

-- `skyOnly`: no door on foot (S.onVitals, the line of 034; S._skyArrived).
function S._beginEscape(why, skyOnly)
  local s = S._cfg()
  -- ARM ONLY ON A PATH THAT COMMITS TO LEAVING (v4.7.314). This used to open with
  -- `S.escapeOn(why or "low HP")` -- muting the basher and printing "ESCAPE MODE -- attacks held
  -- until we are out" BEFORE asking whether we could leave at all -- and the no-route branch then
  -- called `S.escapeOff()`, which un-mutes SILENTLY. Releasing on no-route is correct (fighting in
  -- place is exactly when the basher must not be muted); announcing a hold we are about to drop is
  -- not. Because escapeOn only prints when `_escapeAnnounced` is falsy and only escapeOff clears
  -- that flag, the live log printed the banner SIX TIMES in 1.7s -- six arm/announce/release
  -- cycles, each release a window the prompt dispatcher put a full attack round through.
  -- BOUND IS NOT AN ESCAPE (deep review, v4.7.321). Webbed/entangled/etc. refuse the leap as surely
  -- as the fly: the first cut routed a bound character from a refused hover into a refused ground
  -- retreat, announcing and arming a hold on a path that could not leave (the v4.7.314 pattern).
  -- While bound: arm nothing, announce nothing; curing frees us and the next vitals re-decides.
  if S._bound() then S._escapeNo = "bound"; return false end
  if not S._indoors() and S._canHover() then
    if S.moveLocked() then return false end -- v4.7.243
    S._expectReturn(M.map and M.map.current) -- 2026-12-07: the landing is an entry (the escape bound)
    if M.gaze and M.gaze.mark then M.gaze.mark(M.map and M.map.current) end -- 033: the landing beside him waits for the mind
    S.escapeOn(why or "low HP")
    S.state = "recovering"
    S.recoverStarted = now()
    S.recoverDiagnosed = nil
    S._escapeStartedAt = now()
    S.flying = true
    -- A FRESH HOVER CARRIES NO EARLIER HOVER'S EVIDENCE (deep review, v4.7.321): a stale
    -- flightConfirmed from a hover that ended without the land line counted as "up" before this
    -- fly had even executed.
    S.flightConfirmed, S.hoverSeenUpAt = nil, nil
    -- TAKE THE BALANCE WITH US -- the v4.7.314 rule for `_tacticalGo`, never applied here. FLY needs
    -- balance, and an attack already committed on the standard queue takes it first, delaying the
    -- takeoff by a whole balance. Skipped in lava (the queued lava escape must survive).
    if not (M.roomLava and M.roomLava()) then sendNoted("cq all", "the escape's hover") end
    S._queueMove({ "stand", "fly" }) -- one entry (v4.7.515): a raw `fly` was the same split
    S._armRecoverHold()
    -- The hover loop is SELF-ticking; without this kick the next evaluation would
    -- wait on an outside event -- the exact starvation that killed the Pinnacle run.
    if M._scheduleTick then M._scheduleTick(RECOVER_TICK) end
    S._decide("hover", "<indian_red>" .. (bleedLeaving and "BLEEDING " .. bleedLeaving or "LOW HP") .. " (" .. hpp() .. "%)<reset> -- <cyan>flying to recover<reset> (land at " .. s.recoverAt .. "%).")
    return true
  end
  if S._beginSky and S._beginSky(why) then return true end -- 034: a boss who follows, and an open sky a step or two away
  if skyOnly then S._escapeNo = S._skyWhyNot(); return false end
  -- Both legs broken: the move below is a TUMBLE (S.moveVerb), which needs no legs (v4.7.513).
  local shortBack, longBack, shortFwd, behind = S._escapeDoor() -- 2026-12-04: the player's ESCAPE takes the SAFE door
  local lastResort = false
  if not shortBack then
    -- The way back refused for a room left alive: a cleared room next door (S._leftAliveSwapDoor).
    local cd, cl, cdest = S._leftAliveSwapDoor()
    if cd then
      local MAP = M.map
      local fwd = MAP.OPPOSITE and MAP.OPPOSITE[cl]
      shortBack, longBack, shortFwd, behind = cd, cl, fwd and MAP.shortDir(fwd) or nil, cdest
      S._decide("hold", "<grey>the retreat takes the cleared room " .. cd .. "<reset>" .. S._backWhyNot() .. ".", "retreat door")
    end
  end
  if not shortBack then
    -- No VALIDATED route. If staying is provably lethal, any door beats the floor (v4.7.314).
    shortBack = S._escapeLastResort()
    lastResort = shortBack ~= nil
  end
  -- A CLEARED ROOM BEFORE AN UNEXPLORED ONE (2026-12-14, S._clearedDoor): a door chosen (the way back or the
  -- last resort) that leads to a room we did not clear gives way to a cleared room next door, said. It makes
  -- no route where there was none: with no door chosen, the fallbacks below stand.
  -- Not under Prey (Gemini review of v4.7.669): its escape walls the checked way back (S._escapeWall), and a
  -- swapped door would refuse the escape that S._escapeRouteReady promised.
  local rest = shortBack and (S._doorToTheRest(shortBack) or S._deadlyRest(shortBack)) -- after a reset the swarm room ranks as cleared (v4.7.814)
  if shortBack and (rest or S._exitRank(shortBack) ~= 1) and not S._preyTracks() then
    local cd, cl, cdest = S._clearedDoor(shortBack)
    if cd and cd ~= shortBack then
      local MAP = M.map
      local was = shortBack .. " leads to " .. (rest and (rest .. " that did not follow") or tostring(S._exitRankLabel(shortBack)))
      local fwd = MAP.OPPOSITE and MAP.OPPOSITE[cl]
      shortBack, longBack, shortFwd, behind = cd, cl, fwd and MAP.shortDir(fwd) or nil, cdest
      lastResort = false
      S._decide("hold", "<grey>the retreat takes the cleared room " .. cd .. "<reset> (" .. was
        .. "; never an unexplored room while a cleared one is next door).", "retreat door")
    end
  end
  if not shortBack then
    -- Indoors with no route and not dying fast: shield-in-place remains the fallback, and
    -- fighting in place is exactly when the basher must NOT be muted (v4.7.243). Hand the round
    -- back -- WITHOUT having armed or announced anything (v4.7.314).
    S._escapeNo = "no route out"
    return false
  end
  -- FOLLOWED, OR A U-TURN WE ARE NOT FIT FOR (v4.7.370): fight here instead. Same rule -- arm and
  -- announce nothing on a path that is not leaving.
  local block = S._retreatBlock(shortBack)
  if block then
    S._escapeNo = block
    return false
  end
  -- The door is asked before anything is spent or stamped (2026-12-14, Gemini): S._tacticalGo would refuse it too,
  -- with the exemption used up and this room marked as fled.
  local listed, noDoor = S._doorListed(shortBack)
  if not listed then S._escapeNo = noDoor; return false end
  S._escapeNo = nil
  S._spendExemption(shortBack) -- 2026-11-20 / v4.7.514: an escape on an exemption says why
  S._fled = { room = M.map and M.map.current, num = S._roomNum(), at = now() }
  S._noteEscape(M.map and M.map.current) -- 2026-12-07: an escape, so its return is judged (the escape bound)
  S._escaping = true -- v4.7.378: wherever this lands, we heal there before moving on
  S.escapeOn(why or "low HP")
  S._escapeStartedAt = now()
  S.state = "pulling"
  -- A last-resort exit is NOT a pull: we have no verified forward direction to come back
  -- through, so mode "escape" keeps onTick's pull/funnel bookkeeping from trying to re-enter a
  -- room we never deliberately left. longBack/shortFwd are nil on this path by construction.
  -- UNDER PREY WITH MAKLAK'S PROMISE the escape walls its door (v4.7.581): S._tacticalGo sends the wall
  -- and the leap. Without Prey nothing follows as a rule, so the bare jump stays (it is faster).
  S.mode = lastResort and "escape" or ((S._preyTracks() and S._escapeWall(shortBack)) and "wall" or "pull")
  S.newWall = nil -- that wall is the escape's own
  -- A LAST RESORT HAS NO FUNNEL ROOM (v4.7.378). It used to inherit `explore.fromRoom`, which an
  -- earlier pull's arm had set to the room we were standing in. When the leap was then refused
  -- (both legs broken), the next tick found us "in the funnel room" we never left, printed "the
  -- swarm followed (4) -- holding this room", and for ESCAPE_OWN 8s answered every DYING FAST with
  -- "the escape already under way has it" while nothing was under way.
  S.swarmRoom, S.funnelRoom = (M.map and M.map.current), (not lastResort) and behind or nil
  S.backShort, S.backLong, S.fwdShort = shortBack, longBack, shortFwd
  S.peakFollowers, S.announcedFollow = 0, false
  -- HOLD THE ATTACK (v4.7.235). This is what killed us against Seasone: the hover branch above
  -- arms the hold, this one never did. `_tacticalGo` queues `stand;<jump> <dir>`, and the very
  -- next attack dispatch sends `queue addclearfull <attack>` -- which clears the FULL queue and
  -- throws the escape away. The death log shows THREE complete attack rounds between the
  -- disengage and "pull move lost": we were swinging while trying to leave, and the swings ate
  -- the retreat. Same shape as the lyre (v4.7.232) -- a queued action with nothing holding the
  -- dispatcher off it.
  S._armRecoverHold()
  -- `why` is passed by the caller now: this function is reached from the HP ladder AND from
  -- S.disengage, and reporting "LOW HP (97%)" on a tactical disengage made the log unreadable
  -- (97 was the mana column, and HP was nowhere near the escape threshold).
  local reason = why or ("<indian_red>LOW HP (" .. hpp() .. "%)<reset>" .. (M.priest and M.priest.words and M.priest.words() or "") .. " -- retreating to recover")
  if lastResort then
    -- Say it plainly. A deliberate rule-break that looks identical to a normal retreat is
    -- indistinguishable from a bug the next time this log is read (v4.7.314). And say which kind
    -- of door it took (v4.7.378).
    reason = reason .. " <indian_red>[NO VALIDATED ROUTE -- "
      .. ((S._lockLeaving and not S._dyingFast()) and "the lock retreat" or "dying fast")
      .. ", taking the best exit: " .. S._exitRankLabel(shortBack) .. "]<reset>"
  end
  S._tacticalGo(shortBack, reason)
  return true
end

-- Already airborne (kiting): convert to a recovery hover in place -- no land/fly churn.
-- `up`: the caller knows that we are in the air (the Magi kite's own phase).
-- A KITE THAT IS NOT IN THE AIR IS NO FLIGHT TO HOLD (v4.7.830, OURS). Its `fly` waits for balance at the end of `land;<attack>;fly`, and the
-- next round's `queue addclear` deletes it: 2026-12-21 10:32:56 to 10:33:15 was a whole kite on the ground. "Staying airborne" then sent
-- nothing, and the recovery's first look came 2 s later: 2026-12-10 13:25:12 at 27%, the FLY at 13%, the death. So only a kite that the game
-- shows in the air converts in place; the other takes the normal ladder (S._beginEscape), which flies at once and asks first about a queued
-- shield, a web, a fire and the escape bound.
-- Under the Airborne affix every kite counts: landForAirborne, which each caller asks next, brings it down (a FLY in the queue too).
local function kiteUp()
  if not S.flying then return false end
  return (S._gmcpFlying() or S.flightConfirmed or (M.runHasAffix and M.runHasAffix("Airborne"))) and true or false
end

function S._convertToHover(hp)
  if M.runHasAffix and M.runHasAffix("Airborne") then
    local _, why = S._canFly(true)
    S.reset(why)
    return S._beginEscape(why) -- the newly known affix sends this through the ground ladder
  end
  S.state = "recovering"
  S.recoverStarted = now()
  S.recoverDiagnosed = nil
  -- A fresh hover carries no earlier hover's "seen up" (v4.7.321 review): a stale stamp would let
  -- the knock-down check judge the kite's mid-swing landing as being knocked out of the sky. The
  -- kite's own flightConfirmed is current, so it stays.
  S.hoverSeenUpAt = nil
  S._armRecoverHold()
  -- Kick the self-tick loop (see _beginEscape): a hover must never depend on
  -- outside events to notice it has healed -- or that its fly never happened.
  if M._scheduleTick then M._scheduleTick(RECOVER_TICK) end
  S._decide("hover", "<indian_red>LOW HP (" .. hp .. "%)<reset> -- staying airborne to recover.")
  return true
end

-- A late affix invalidates altitude, but each caller still owns its ground escape contract.
local function landForAirborne()
  if not (S.flying and M.runHasAffix and M.runHasAffix("Airborne")) then
    return false, "no late Airborne flight to land"
  end
  send("land")
  S.flying, S.flightConfirmed, S.flightUpAt, S.hoverSeenUpAt = nil, nil, nil, nil
  return true, "Airborne: continuing on the ground"
end

-- FORCED DISENGAGE (v4.7.215) -- leave the fight on a TACTICAL judgement, not an HP reading.
--
-- The escape ladder above is entirely reactive: it fires when HP is already low. That is the
-- right default, but it cannot answer an enemy whose kill pattern is "apply an unsurvivable
-- lock, then wait" -- by the time HP crosses escapeAt we are locked, and a locked character
-- cannot be relied on to execute an escape at all. Seasone's repeat phial bursts are exactly
-- that shape (see M.onSeasonePhials): burst one is survivable, burst two lands on a spent
-- tattoo and kills. The only winning move there is to leave BEFORE the second lock matures.
--
-- So callers that can RECOGNISE a losing pattern get to say "get out now" while we are still
-- healthy enough to obey. Everything downstream is the proven ladder -- fly-and-hover
-- outdoors, pull back to the cleared room indoors -- including its recovery gate
-- (recoverAt% AND affliction-free), which is what makes this a real disengage: we do not
-- come back until the lock is actually gone.
--
-- Returns true when we are (or already were) out, or when a tumble in the air is taking us out.
-- False means the caller must handle it: disabled, on cooldown, bound, the one retreat already
-- spent (v4.7.482), or indoors with no route back -- and a caller that read the pattern
-- as lethal should treat that as its last chance to spend an emergency cure.
-- Returns true, or false plus the REASON it refused (v4.7.513, "Silent gates"). The basher prints
-- the reason: the Seasone death (2026-11-23) printed "no way out" when the swarm was only OFF.
function S._enabledWhyNot()
  if S._cfg().enabled ~= true then return "swarm tactics are off" end
  if not (M.explore ~= nil and M.explore.on == true) then return "the explorer is off" end
  if not (ataxiaBasher ~= nil and ataxiaBasher.enabled == true) then return "the basher is off" end
  if ataxiaBasher.manual ~= true then return "the basher is not in manual-movement mode" end
  return nil
end

function S.disengage(reason)
  if not S._enabled() then return false, (S._enabledWhyNot() or "swarm tactics are not enabled") end
  if S.state == "recovering" then return true end -- already out and healing; nothing to do
  if S._lastDisengageAt and (now() - S._lastDisengageAt) < DISENGAGE_COOLDOWN then
    return false, "a disengage started " .. string.format("%.1f", now() - S._lastDisengageAt) .. "s ago"
  end
  if S._bound() then return false, "bound" end -- v4.7.321 review: bound -- neither fly nor leap will take
  if kiteUp() and not landForAirborne() then
    -- Mid-kite: convert in place. A land/fly churn here would put us on the ground for a
    -- round, which is the one thing a disengage exists to avoid.
    S._lastDisengageAt = now()
    S._convertToHover(hpp())
    S._decide("disengage", "<indian_red>DISENGAGE<reset>" .. (reason and (" (" .. reason .. ")") or "")
      .. " -- holding altitude until clean.")
    return true
  end
  -- A TUMBLE IN THE AIR IS THE DISENGAGE (v4.7.483). This path never read the move lock: its S.reset
  -- released the lock and its move cancelled the tumble, which is the v4.7.243 bug by another door.
  if S.moveLocked() then return true end
  if S.rideInFlight() then return true end -- the way out is the ride: our `cq all` would delete it (v4.7.846)
  -- ASK BEFORE DESTROYING (v4.7.314). S.reset sends `cq all` and drops the running tactic; doing
  -- that and THEN discovering there is no route leaves us worse off than before, once per prompt
  -- for as long as the caller keeps reading the fight as lethal.
  if not S._escapeRouteReady() then return false, S._routeWhyNot() end
  if S.state ~= "idle" then S.reset(reason or "disengage") end
  -- Stamp only on success: an indoor room with no validated route back returns false, and
  -- that attempt must not burn the cooldown that a later, movable moment depends on.
  if not S._beginEscape("<indian_red>DISENGAGE<reset>"
      .. (reason and (" (" .. reason .. ")") or "") .. " -- breaking off") then
    return false, (S._escapeNo or "no route out")
  end
  S._lastDisengageAt = now()
  S._decide("disengage", "<indian_red>DISENGAGE<reset>" .. (reason and (" (" .. reason .. ")") or "")
    .. " -- breaking off rather than trading.")
  return true
end

-- THE SEASONE PHIAL DISENGAGE (mnemosyne/004 M.onSeasonePhials; 2026-12-07 review, C2). S.disengage with
-- the escape bound lifted for this one call: a repeat phial burst is a truelock that one tree tattoo
-- cannot answer twice, and a bound that keeps us in it trades a regen loop for a death. Every other gate
-- of the disengage still refuses (bound by webs, a queued last-stand shield, the one-retreat latch,
-- followed, Prey, no route). The flag is a file local, set and cleared around ONE pcall. Returns as
-- S.disengage: true, or false and the reason.
function S.disengagePhial(reason)
  phialLeaving = { why = reason }
  local okCall, ok, why = pcall(S.disengage, reason)
  phialLeaving = nil
  if not okCall then return false, "the disengage failed: " .. tostring(ok) end
  return ok, why
end

-- ---------------------------------------------------------------------------
-- THE SAFE ROOM AND THE PLAYER'S ESCAPE (2026-12-04)
-- ---------------------------------------------------------------------------
-- The maintainer, 2026-12-04, wading: "if I walk into a room and see an exit n and ne the map shows like
-- a color for a new room we have not gone into yet and another color for a room that we just left from
-- (maybe write SAFE in the box). So when I look at it I know which room to run to. Also we need to add a
-- button in there for when I want the basher to pause and focus on getting out of the room (fly,
-- tumble, leap, icewall leap). SO I press the button, it stops attacking and focuses on running to the
-- safe room and healing up."
--
-- THE SAFE ROOM is where the escape logic runs, read from its own state and its own choosers, never a
-- guess of the map's (S.safeRoom, read by the ripple map, 006, and by the ESCAPE button):
--   1. a pull, a hit and run or an escape under way in this room: the room it steps back into
--      (S.funnelRoom through S.backShort);
--   2. the validated way back (S._backDir), the door the escape ladder, the pull and the hit and run
--      take, when it leads into a room we cleared (S._exitRank 1: visited, not the room we just fled,
--      not the swarm room, never lava);
--   3. else the panic's ranked scan (S._panicDir), the door the Roll Hide tumble, the lock retreat and a
--      dying-fast last resort take, when it is a room we cleared.
-- Else none: no cleared room is next to this one, and the map marks nothing SAFE.
--
-- THE ESCAPE BUTTON (and `mnem out`), the player's order:
--   1. out by the ladder's own move, to the SAFE door: S._beginEscape with `outLeaving` (a file local),
--      which hands it the SAFE door (S._escapeDoor). The escape arms escape mode and sends `cq all` with
--      the move (our queued attack goes; curing is server-side and is not in those queues). Outdoors with
--      flight it is the ladder's hover. The move is the ladder's choice: a leap, a backflip, a mountjump,
--      a tumble on ice or a bad leg, the wall and leap under Prey with Maklak's Promise;
--   2. THE ORDER WAITS, at most OUT_WAIT s, while bound, our wall shuts the only safe door, a last stand's shield is queued, a Seclusion
--      fling is in flight or the phial tree is queued, and leaves the moment it can. While it waits the
--      basher's ATTACKS are held (ataxia_playerOutWaits, read by basher/001 below the danger level), and
--      nothing else: not escape mode (2026-12-04 review), which also held the danger level's flee and
--      shield and the last stand's re-send, and stamped the dying-fast memory for an escape not started;
--   3. next door the funnel and the recovery heal to `returnAt` (85%) and cured, the lock retreat's bar;
--   4. then back into the room we left (S._outGoBack, as the lock retreat's way back: the maintainer's
--      "Heal up and then go back in", 2026-12-01).
-- The one-retreat rule (v4.7.482) is for the AUTOMATIC retreats: a press is not limited by it (its own
-- exemption, "player"). Pursued, Prey and a queued last-stand shield still refuse, and say why. Every
-- refusal is said. A second press cancels: the order ends, the tactic is reset, the basher fights where
-- we stand. A swarm reset other than the order's own (S.reset: a death, the boon screen, a new ripple,
-- the basher off, another escape) and a death (basher onDeath, S.outForget) end the order and say why.
-- Session state: ataxiaTemp.mnemOut; `outLeaving` only for the length of one call.
-- File locals, not `S.X = S.X or ...` (2026-12-04 review: `S` is saved, so the first save froze them on
-- the profile); the nils drop a value an earlier save carried.
local OUT_WAIT = 10  -- seconds a pressed ESCAPE waits for us to be able to leave
local OUT_MAX = 180  -- seconds an order lives: out, heal, back in
S.OUT_WAIT, S.OUT_MAX = nil, nil
S._outLeaving = nil  -- the old saved flag (now the file local `outLeaving`)
local outOwnReset = false -- true while S._outLeave resets the swarm itself: that reset keeps the order

function S.safeRoom()
  local MAP = M.map
  local cur = MAP and MAP.current
  if cur == nil then return nil, "no room on the map" end
  local function usable(room)
    local r = room ~= nil and MAP.rooms and MAP.rooms[room]
    return r and r.visited and not (M.roomIsLava and M.roomIsLava(room))
  end
  if S.state == "pulling" and cur == S.swarmRoom and S.funnelRoom ~= nil and S.funnelRoom ~= cur
     and S.backShort and S._doorListed(S.backShort) and usable(S.funnelRoom) then
    return { room = S.funnelRoom, dir = S.backShort,
             why = "the room the running " .. (S._hitRun and "hit and run" or (S._escaping and "escape" or "pull")) .. " steps back into" }
  end
  local back, _, _, behind = S._backDir()
  if back and S._exitRank(back) == 1 and usable(behind) then
    return { room = behind, dir = back, why = "the cleared room we came from" }
  end
  local p = S._panicDir()
  local dest = p and exitDest(p)
  if p and S._exitRank(p) == 1 and usable(dest) then
    return { room = dest, dir = p, why = "a cleared room next door (the panic's door)" }
  end
  return nil, "no cleared room next to this one"
end

-- The door S._beginEscape takes: the SAFE door while the player's ESCAPE starts, else the way back.
function S._escapeDoor()
  local L = outLeaving
  if type(L) == "table" and L.dir then
    local MAP = M.map
    local long = MAP and MAP.normDir and MAP.normDir(L.dir)
    local fwd = long and MAP.OPPOSITE and MAP.OPPOSITE[long]
    return L.dir, long, fwd and MAP.shortDir and MAP.shortDir(fwd) or nil, L.room
  end
  return S._backDir()
end

-- The order, or nil. Ends one that is over its time or from another ripple, and says so.
function S.outActive()
  local o = ataxiaTemp and ataxiaTemp.mnemOut
  if type(o) ~= "table" then return nil end
  local age = now() - (tonumber(o.at) or 0)
  local why = (o.ripple ~= rippleNow() and "a new ripple")
    or ((age < 0 or age > OUT_MAX) and (string.format("%.0f", age) .. " s old"))
  if why then
    ataxiaTemp.mnemOut = nil
    S._decide("hold", "<grey>ESCAPE order ends<reset>: " .. why .. " -- the normal rules decide.", "player escape")
    return nil
  end
  return o
end

-- Ends the order, if one is on, and says why (a death: genrunning/001 ataxiaBasher_onDeath; a swarm reset
-- that is not the order's own: S.reset). True when one was on.
function S.outForget(why)
  local o = ataxiaTemp and ataxiaTemp.mnemOut
  outLeaving = nil
  if type(o) ~= "table" then return false end
  ataxiaTemp.mnemOut = nil
  S._decide("hold", "<grey>ESCAPE order ends<reset>: " .. tostring(why) .. " -- the normal rules decide.", "player escape")
  return true
end

-- WHY THE PLAYER'S ESCAPE HOLDS THE ATTACKS NOW, or nil (2026-12-04 review). True only while a pressed
-- ESCAPE waits to leave (bound, a stand's shield queued, a Seclusion fling or the phial tree in flight):
-- the order is "leaving", it said why it waits, we are still in the room it leaves, and it is younger
-- than OUT_WAIT. Read by the basher's round (basher/001 attackRound) BELOW the danger level's flee and
-- shield and the last stand's re-send, which go on; and by ataxia_escapeOwnsEq for the optional
-- spenders. Side-effect-free: the order ends in S._outTick, which says so.
function ataxia_playerOutWaits()
  local o = ataxiaTemp and ataxiaTemp.mnemOut
  if type(o) ~= "table" or o.stage ~= "leaving" or not o.waitWhy then return nil end
  if o.ripple ~= rippleNow() then return nil end
  local age = now() - (tonumber(o.at) or 0)
  if age < 0 or age > OUT_WAIT then return nil end
  local cur = M.map and M.map.current
  if cur == nil or cur ~= o.from then return nil end
  return string.format("%s (%.0f of %d s)", tostring(o.waitWhy), age, OUT_WAIT)
end

local function outEnd(o, msg, colour)
  ataxiaTemp.mnemOut = nil
  S._decide("hold", "<" .. (colour or "grey") .. ">ESCAPE<reset> -- " .. msg .. ".", "player escape")
  return false
end

-- Try to leave now. True when we are out or a move of ours is taking us out; else nil, why, and true
-- when the reason passes (bound, a stand's shield, a Seclusion fling or the phial tree in flight): the
-- order then waits.
function S._outLeave()
  local o = S.outActive()
  if not o or o.stage ~= "leaving" then return false, "no ESCAPE order" end
  local cur = M.map and M.map.current
  if cur ~= o.from then return true, "out" end
  if S.moveLocked() then return true, "a tumble is already taking us out" end
  if S._escapeOwns() then return true, "an escape is already under way" end
  if S._retreatInFlight() then return true, "a retreat is already taking us out" end
  local returnAt = tonumber(S._cfg().returnAt) or 85
  if kiteUp() and not landForAirborne() then
    S._convertToHover(hpp())
    S.recoverTarget, o.hover = returnAt, true
    return true, "airborne: holding altitude to heal"
  end
  -- A MOVE OF OURS IS ALREADY IN THE QUEUE (2026-12-04 review). Our escape's `cq all` would delete it:
  -- a Seclusion fling (S._maybeSeclusion: home, cured, 200% health) or the phial tree and its shield
  -- (mnemosyne/004 M._phialLockResponse, the lock answer). Wait for it, within OUT_WAIT.
  if S.rideInFlight() then
    return nil, "a Seclusion fling is in flight (it takes us home and heals)", true
  end
  if ataxiaTemp and ataxiaTemp.phialHold then
    return nil, "the phial tree and its shield are queued (the lock answer)", true
  end
  local bound, aff = S._bound()
  if bound then return nil, "bound (" .. tostring(aff) .. ")", true end
  local stand = S._standOwnsMove()
  if stand then return nil, stand, true end
  local safe, swhy = S.safeRoom()
  local hover, air = false, nil
  if not S._indoors() then hover, air = S._canHover(nil, safe ~= nil) end -- a fly that never took: the SAFE door, and with none the fly again
  -- The refused leap passes (a hamstring lasts 10 s): the order waits for it, as for a web, and does not end (2026-12-21).
  if not hover and not safe and ataxiaTemp and ataxiaTemp.backWallShut then return nil, WALL_SHUT, true end
  -- `outLeaving` lives for this call only. Everything between its set and its clear runs in ONE pcall,
  -- so an error there cannot leave it set: it is the "player" exemption from the one-retreat rule and
  -- the door of this room for every later escape (2026-12-04 review: it lived on `S`, saved).
  local okCall, ok, no = pcall(function()
    if not hover then
      if not safe then return nil, swhy .. " -- nowhere SAFE to run to" .. (air and " (no flight: " .. tostring(air) .. ")" or "") end
      outLeaving = { dir = safe.dir, room = safe.room }
      local block = S._retreatBlock(safe.dir)
      if block then return nil, block end
    else
      outLeaving = { hover = true }
    end
    if S.state ~= "idle" then
      outOwnReset = true
      S.reset("the player pressed ESCAPE")
      outOwnReset = false
    end
    local went = S._beginEscape("<indian_red>ESCAPE<reset> (the player pressed it) -- "
      .. (hover and "flying up to heal" or ("to the SAFE room (" .. safe.why .. ")")))
    if not went then return nil, tostring(S._escapeNo or "no route out") end
    return true
  end)
  outLeaving, outOwnReset = nil, false
  if not okCall then return nil, "the escape failed: " .. tostring(ok), false end
  if not ok then return nil, tostring(no), false end
  o.waitWhy = nil -- leaving now: the attacks are the escape's (escape mode), not the wait's
  if S.state == "recovering" and not S.recoverGround then S.recoverTarget, o.hover = returnAt, true end
  o.dir = (not hover) and safe.dir or nil
  return true, hover and "flying up" or ("-> " .. safe.dir)
end

-- THE ESCAPE BUTTON (and `mnem out`). True when an order runs after the press.
function S.playerOut()
  ataxiaTemp = ataxiaTemp or {}
  local o = S.outActive()
  if o then return S._outCancel("pressed again") end
  local function no(why)
    S._decide("hold", "<indian_red>ESCAPE<reset> -- not leaving: " .. tostring(why) .. ".", "player escape")
    return false
  end
  if not S._enabled() then return no(S._enabledWhyNot() or "swarm tactics are not enabled") end
  local cur = M.map and M.map.current
  if cur == nil then return no("no room on the map yet") end
  if M.roomLava and M.roomLava() then return no("standing in lava: the lava escape owns the move") end
  local returnAt = tonumber(S._cfg().returnAt) or 85
  if S.state == "recovering" then
    -- THE TUMBLE STILL WAITS (review 2026-12-15): the player wants out too, so health no longer takes it back.
    local w = S._moveWatch
    if S._retreatInFlight() and (S.moveLocked() or (w and w.room == cur)) then
      if w then w.takeBack = nil end
      return no("the tumble " .. tostring(w and w.dir or ataxiaTemp.tumbleDir) .. " is already on its way, and it stays")
    end
    return no("already out and healing (" .. hpp() .. "% of " .. tostring(S.recoverTarget or S._cfg().recoverAt) .. "%)")
  end
  -- NOTHING HERE TO LEAVE (an empty room, or the funnel room next to the fight): heal here, then back in.
  -- The funnel room only while no denizen is here (2026-12-04 review): followers in it are a fight, and
  -- "heal here" there stood still among them; with denizens here the press leaves, as anywhere.
  local denizens = M._roomHasDenizens and M._roomHasDenizens()
  local funnel = S.state == "funnel" and cur == S.funnelRoom and S.swarmRoom ~= nil
  if not denizens then
    ataxiaTemp.mnemOut = { from = funnel and S.swarmRoom or nil, at = now(), ripple = rippleNow(), stage = "out" }
    S._decide("player escape", "<indian_red>ESCAPE<reset> -- the player pressed ESCAPE"
      .. (funnel and " next to the fight" or " in a room with no denizen") .. ": healing here to " .. returnAt
      .. "% and cured" .. (funnel and ", then back in." or "."))
    S._recoverHere("ESCAPE (the player)")
    return true
  end
  -- NO ESCAPE MODE FOR THE PRESS (2026-12-04 review). It armed escape mode here, before it knew it could
  -- leave: that hold sits above the danger level, so a wait (bound, a stand's shield) also held the
  -- flee, the shield and the last stand's re-send for OUT_WAIT s, broke "BOUND IS NOT AN ESCAPE"
  -- (S._beginEscape) and stamped S._leftAt, the dying-fast memory's "an escape started". The escape
  -- arms it when it goes (S._beginEscape); a wait holds the attacks only (ataxia_playerOutWaits).
  ataxiaTemp.mnemOut = { from = cur, at = now(), ripple = rippleNow(), stage = "leaving" }
  local ok, why, waits = S._outLeave()
  if ok then
    S._decide("player escape", "<indian_red>ESCAPE<reset> -- the player pressed ESCAPE: " .. tostring(why)
      .. "; heal to " .. returnAt .. "% and cured, then back in. Press again to cancel.")
    return true
  end
  if waits then
    ataxiaTemp.mnemOut.waitWhy = why
    S._decide("player escape", "<indian_red>ESCAPE<reset> -- the player pressed ESCAPE, but " .. tostring(why)
      .. ": attacks held, leaving the moment we can (up to " .. OUT_WAIT .. " s). Press again to cancel.")
    return true
  end
  outEnd(ataxiaTemp.mnemOut, "not leaving: " .. tostring(why), "indian_red")
  return false
end

function S._outCancel(why)
  ataxiaTemp.mnemOut = nil
  outLeaving = nil
  if S.state ~= "idle" then S.reset("ESCAPE cancelled") end
  S._decide("hold", "<grey>ESCAPE cancelled<reset> (" .. tostring(why) .. ") -- the normal rules, where we stand.",
    "player escape")
  return false
end

-- Back into the room we left, once healed (the end of the recovery, or a quiet room next door when we are
-- fit). True when the move went out. Every refusal ends the order and says why.
function S._outGoBack()
  local o = S.outActive()
  if not o or o.stage == "leaving" then return false end
  local MAP = M.map
  local cur = MAP and MAP.current
  if cur == nil then return false end
  if o.from == nil then return outEnd(o, "healed (" .. hpp() .. "%), with no room to go back to", "green") end
  if cur == o.from then return outEnd(o, "back in the room we left (" .. hpp() .. "%) -- fighting on", "green") end
  if not S._mayReturn() then
    return outEnd(o, "not going back in: " .. hpp() .. "%" .. (S._afflicted() and " and still afflicted" or "")
      .. S._bleedWords() .. S._manaWords() .. " (going back in needs " .. (tonumber(S._cfg().returnAt) or 85) .. "% and cured)")
  end
  local dir = S._doorTo(o.from)
  if not dir then return outEnd(o, "not going back in: no known door from here into the room we left") end
  if (M.edgeIsLava and M.edgeIsLava(cur, dir)) or (M.roomIsLava and M.roomIsLava(o.from)) then
    return outEnd(o, "not going back in: the way back is lava")
  end
  if S.moveLocked() then return false end
  o.tries = (o.tries or 0) + 1
  if o.tries > 2 then return outEnd(o, "not going back in: the move back was lost twice") end
  S.swarmRoom, S.funnelRoom, S.fwdShort = o.from, cur, dir
  S.mode = nil
  S.state = "reenter"
  o.stage = "back"
  S._restoreRetreat() -- going back in, fit, is a new engagement with its own retreat
  local went, noWhy = S._tacticalGo(dir, "<green>healed after ESCAPE<reset> (" .. hpp() .. "%, cured) -- going back in")
  if went == false then
    if S.state == "recovering" then return true end -- heals first (S._tacticalGo); the order stays
    return outEnd(o, "not going back in: " .. (noWhy or "the tumble in costs more than our maximum"))
  end
  return true
end

-- The quiet room next door (the tick's empty-room assess): hold the sweep for the order -- heal here, or
-- go back in. True when it acted.
function S._outHold()
  local o = S.outActive()
  if not o or o.stage == "leaving" then return false end
  if M.map and M.map.current == o.from then return false end
  if not S._mayReturn() then
    return S._recoverHere("ESCAPE (the player): healing before going back in")
  end
  return S._outGoBack()
end

-- Every prompt and room change: a waiting order leaves when it can; a landing is noted; the way back
-- ends the order.
function S._outTick()
  local o = S.outActive()
  if not o then return end
  local cur = M.map and M.map.current
  if o.stage == "leaving" then
    if o.hover then
      if S.state ~= "recovering" then outEnd(o, "landed after the hover (" .. hpp() .. "%)", "green") end
      return
    end
    if cur ~= nil and cur ~= o.from then o.stage, o.outAt = "out", now(); return end
    if S.moveLocked() or S._escapeOwns() or S._retreatInFlight() then return end
    if (now() - (tonumber(o.at) or 0)) > OUT_WAIT then
      outEnd(o, "could not leave in " .. OUT_WAIT .. " s (" .. tostring(o.waitWhy or "the move never went")
        .. ") -- fighting here", "indian_red")
      return
    end
    local ok, why, waits = S._outLeave()
    if ok then o.waitWhy = nil; return end
    if waits then
      -- Still waiting: the attacks stay held by the wait (ataxia_playerOutWaits), not by escape mode.
      o.waitWhy = why
      S._sayOnce("out-wait", "<indian_red>ESCAPE waits<reset>: " .. tostring(why) .. " -- leaving the moment we can.",
        "hold", "player escape")
      return
    end
    outEnd(o, "not leaving: " .. tostring(why), "indian_red")
    return
  end
  if cur ~= nil and cur == o.from then
    outEnd(o, "back in the room we left (" .. hpp() .. "%) -- fighting on", "green")
  end
end

-- Handler ids on ataxiaTemp (session state: `S` is saved, and a saved id would kill another handler).
ataxiaTemp = ataxiaTemp or {}
if ataxiaTemp.mnemOutVitalsH then pcall(killAnonymousEventHandler, ataxiaTemp.mnemOutVitalsH) end
ataxiaTemp.mnemOutVitalsH = registerAnonymousEventHandler("gmcp.Char.Vitals", function()
  pcall(S._outTick)
  pcall(S._hitRunForceCheck)
end)
if ataxiaTemp.mnemOutRoomH then pcall(killAnonymousEventHandler, ataxiaTemp.mnemOutRoomH) end
-- Every gmcp.Room.Info stamps mnemRoomInfoAt (a hit this soon teaches no hazard: S._roomHitSource,
-- HAZARD_SETTLE). A NEW room also stamps mnemRoomEnteredAt (2026-12-04 review): a re-push of the same
-- room (a QL) is no new visit, and the Magi kite's one cast per visit (018 castThisVisit) counts from it.
-- THE LIST THAT CAME FIRST IS THE ARRIVAL'S (2026-12-21): a List the Room.Info claimed (update_stuff/003) came before this
-- arrival by design, so its time is lifted to the arrival's and S._roomListProven holds for it.
function S.onRoomInfo()
  local t = now()
  ataxiaTemp.mnemRoomInfoAt = t
  if ataxia_roomListClaim then pcall(ataxia_roomListClaim) end
  local info = gmcp and gmcp.Room and gmcp.Room.Info
  local num = info and info.num
  if num ~= nil and num ~= ataxiaTemp.mnemRoomNum then
    ataxiaTemp.mnemRoomNum, ataxiaTemp.mnemRoomEnteredAt = num, t
    if ataxiaTemp.denizensRoomClaimed == num and ataxiaTemp.denizensRoom == num then
      ataxiaTemp.denizensRoomAt = math.max(tonumber(ataxiaTemp.denizensRoomAt) or t, t)
    end
  end
  -- The sky lists no wall and has the ground's number, and 7 of 37 landings brought no List (OURS): what it counted says nothing down there.
  if S._gmcpFlying() then ataxiaTemp.icewallsHere = nil end
  pcall(S._wallNoteCheck)
end
ataxiaTemp.mnemOutRoomH = registerAnonymousEventHandler("gmcp.Room.Info", function()
  pcall(S.onRoomInfo)
  pcall(S._outTick)
  pcall(S._hitRunForceCheck)
end)
-- A wall that goes while we stand here is an Items.Remove: no Room.Info follows it.
if ataxiaTemp.mnemWallNoteH then pcall(killAnonymousEventHandler, ataxiaTemp.mnemWallNoteH) end
ataxiaTemp.mnemWallNoteH = registerAnonymousEventHandler("targets updated", function() pcall(S._wallNoteCheck) end)

-- LANDED IN COMPANY, THE ESCAPE OWNS NOTHING MORE (v4.7.847). It owned the next room for the rest of its 8 s, so "the escape already under way has
-- it" held the ladder and the dying-fast tumble in a room where nothing was under way: OURS, 2026-12-23 14:11:52.233 the leap, 52.59 landed, the boss
-- beside us at 52.935, held at 55.040 (55% health) and 57.192 (45%), health 0 at 14:12:00.945; 2026-12-21 11:23:29.829 the jump, 30.635 landed among 10, held at 33.368 (45%)
-- and 35.483 (37%). NOT at the landing itself: a quiet room keeps it (the rate, and both arms out, still say "leave" there, and a second way out
-- goes from a room that heals us into one that we do not know), so a denizen must stand on this room's OWN list. And not in the first
-- EMERGENCY_COOLDOWN s: S.disengage starts no clock, and the next prompt must not send a second escape. S.swarmRoom is the room it started in.
function S._landedInCompany()
  local cur = M.map and M.map.current
  if cur == nil or S.swarmRoom == nil or cur == S.swarmRoom then return false end
  return (M._roomHasDenizens and M._roomHasDenizens() and S._roomListProven()) and true or false
end

function S._escapeOwns()
  local at = tonumber(S._escapeStartedAt)
  if not at then return false end
  if S.state ~= "pulling" and S.state ~= "funnel" then return false end
  local since = now() - at
  if not (since >= 0 and since < (tonumber(S.ESCAPE_OWN) or 8)) then return false end
  if since >= EMERGENCY_COOLDOWN and S._landedInCompany() then return false end
  -- A move the watch has given up on owns nothing (v4.7.515): the ladder may act again.
  if S._escapeMoveState and S._escapeMoveState() == "lost" then return false end
  return true
end

-- THE RECOVERY WATCH (v4.7.389). Called on every recovering tick (RECOVER_TICK, 2s), below the
-- company and hover-premise checks. Returns true when it ENDED the recovery.
--
-- Progress is keyed to `S.recoverStarted`, so every way into a recovery (ground, hover, tumble)
-- starts a fresh record without each entry point having to remember to.
--
-- What counts as progress: an affliction that was holding us is GONE (a set test, not a count --
-- one cured while another lands is still curing), or HP rising while it is still below the bar.
-- HP rising ABOVE the bar is not progress: at 92% against 85 it climbs every tick, and counting
-- it would make the stall unreachable in exactly the case that prompted it.
-- Send DIAGNOSE and stamp it. Never mid-tumble (anything we send can cancel it, v4.7.243) and
-- never in lava (onLava owns the queue). Returns true when it sent.
function S._diagnose()
  if S.moveLocked() or (M.roomLava and M.roomLava()) then return false end
  -- DIAGNOSE costs equilibrium (BASE 1.00 s, AB 1380; OURS 0.85 s, kb/mechanics/balance-and-queueing.md).
  -- In the Dyissan death the arrival DIAGNOSE took it at 10:08:27.34 ("Equilibrium used: 0.78s") and a
  -- class-cure bloodboil queued behind it. Nothing spends it while an escape waits (2026-11-30).
  local owns, ownWhy = ataxia_escapeOwnsEq()
  if owns then
    S._sayOnce("diag-held", "<grey>no DIAGNOSE yet<reset>: " .. tostring(ownWhy) .. ".", "hold", "diagnose")
    return false
  end
  send("diagnose")
  S._diagAt = now()
  return true
end

function S._recoverWatch(s)
  local t = now()
  local hp = hpp()
  local target = tonumber(S.recoverTarget) or tonumber(s.recoverAt) or 95
  local affs = S._blockingAffs()
  local set = {}
  for _, k in ipairs(affs) do set[k] = true end
  local rp = S._rp
  local born = false
  if not rp or rp.started ~= S.recoverStarted then
    born = true
    rp = { started = S.recoverStarted, at = t, echoAt = t, qlAt = t }
    S._rp = rp
  else
    local cured = false
    for k in pairs(rp.affs or {}) do
      if not set[k] then cured = true; break end
    end
    if cured or (hp < target and hp > (rp.hp or hp)) then rp.at = t end
  end
  rp.hp, rp.affs = hp, set

  -- DIAGNOSE: at the start of every recovery (unless one just went out), then every RECOVER_DIAG
  -- while something still holds us.
  local diagAge = S._diagAt and (t - S._diagAt) or math.huge
  if diagAge < 0 then diagAge = math.huge end -- a stamp from the future (rewound clock) is stale
  -- The hidden count alone holds the end (2026-12-16): the checked ask (S._askHidden: balance, equilibrium, not
  -- paralysed, the queue, one per S.HIDDEN_DIAG_GAP s), not the plain one that the game refused for balance.
  if S._hiddenOnly(target) then
    if S._askHidden("the end of the recovery", target) then diagAge = 0 end
  elseif (born and diagAge >= (tonumber(S.DIAG_SETTLE) or 1.5) * 2)
     or (#affs > 0 and diagAge >= (tonumber(S.RECOVER_DIAG) or 8)) then
    if S._diagnose() then diagAge = 0 end
  end

  -- Quicklook on the GROUND, so a denizen arriving (or the room clearing) is read on fresh
  -- Char.Items rather than whatever the last push said. Never airborne (the sky), never mid-tumble
  -- (anything sent cancels it, v4.7.243), never in lava (onLava owns the queue).
  if S.recoverGround and (t - rp.qlAt) >= (tonumber(S.RECOVER_QL) or 5)
     and not S.moveLocked() and not (M.roomLava and M.roomLava()) then
    rp.qlAt = t
    send("ql", false)
  end

  local names = (#affs > 0) and table.concat(affs, ", ") or nil

  -- STALL: HP is met and nothing has cleared for RECOVER_STALL seconds. Standing here is not
  -- curing these; going back in for the next hit-and-run is. Ends the recovery the same way the
  -- `healed` exit does, settle window included.
  -- Only on a FRESH diagnose: one sent after the last progress, and old enough to have answered.
  -- A phantom that the List clears never reaches this line -- the next tick reads it as cured.
  local diagFresh = S._diagAt and S._diagAt >= rp.at and diagAge >= (tonumber(S.DIAG_SETTLE) or 1.5)
  if names and hp >= target and diagFresh and (t - rp.at) >= (tonumber(S.RECOVER_STALL) or 8)
      and not (M._bleedHold and M._bleedHold(S._echo)) then -- the affliction timeout cannot release an active bleed hold
    if S._landWaits() then return true end
    S._rp = nil
    S.recoverDiagnosed = nil
    S.recoverTarget = nil
    S._restoreRetreat() -- v4.7.482: a recovery that ended gives the retreat back, however it ended
    if S.flying then send("land") end
    S.flying = nil
    S.flightConfirmed, S.hoverSeenUpAt = nil, nil
    S.recoverGround = nil
    S._recoverEndHolds(true) -- 2026-12-14 (Gemini round 2): HP met, so escape mode goes with the hold
    S.state = "idle"
    S._decide("go back in", "<gold>afflictions not clearing<reset> (" .. names .. ") at " .. hp
      .. "% -- going back in.")
    S._lockGoBack() -- 2026-12-01: not cured, so a lock retreat's way back is dropped, and says why
    S._outGoBack() -- 2026-12-04: so is the player's ESCAPE's, and it says why
    if M.explore then M.explore.settling = true end
    if M._scheduleTick then M._scheduleTick() end
    return true
  end

  if (t - rp.echoAt) >= (tonumber(S.RECOVER_ECHO) or 6) then
    rp.echoAt = t
    S._echo("<grey>healing: " .. hp .. "%/" .. target .. "%"
      .. (names and (", waiting on " .. names) or "") .. ".")
  end
  return false
end

-- THE SWARM'S OWN PULL: a crowd (S._crowded) that no hit and run took. Asked by the tick, and on the first prompt of a visit (S._arrivalPull).
function S._maybePull()
  local cur = M.map and M.map.current
  if cur and S.noTactics[cur] then return false end
  local n = (M._denizenCount and M._denizenCount()) or 0
  local crowded, why, g = S._crowded(n)
  if not crowded then return false end
  S._standShadow(n, "the pull") -- 2026-12-21: a record only
  -- A swarm that follows every retreat follows a pull too (v4.7.370): fight in place.
  if S._pursued() then
    S._sayOnce("pursued-pull", why .. ", and this swarm follows -- <grey>no pull<reset>, fighting in place.", "hold", "pull")
    return false
  end
  -- A pull leaves the room too (v4.7.482): the one retreat is spent, so these get killed here.
  if S._retreatSpent() then
    S._sayOnce("spent-pull", why .. ", but we already left one room -- <grey>no pull<reset>, fighting in place.", "hold", "pull")
    return false
  end
  -- DYING FAST, THEN A HEAL, IS NOT A PULL (2026-11-30, the Dyissan death): 0.5 s after "DYING FAST
  -- -- bound -- leaving the moment we are free" a potash heal read 93% and this branch started a pull
  -- whose hit was a 4.69 s stormhammer. Within the dying-fast memory no pull hit at all: the escape
  -- goes first (S.onVitals leaves on the memory; the danger level's disengage too).
  do
    local recent, ago = S.dyingFastRecent()
    if recent then
      S._sayOnce("dying-pull", why .. ", but DYING FAST " .. string.format("%.1f", ago or 0)
        .. "s ago -- <grey>no pull hit<reset>: the escape goes first.", "hold", "pull")
      return false
    end
  end
  -- Hit-and-run continuation (user doctrine, Putoran-wildcat log 2026-07-26: nothing
  -- follows, so each cycle is one safe swing -- "continue hit and run until the room
  -- is cleared or below 3 denizens"). A re-entry showing PROGRESS since the last pull
  -- -- fewer denizens (a kill), or the SAME focused target chipped lower -- REFUNDS
  -- the pull budget: the loop is working, keep cycling. Only unproductive cycles
  -- (nothing died, no chip -- e.g. a soldier "tending his wounds" back to full while
  -- we funnel) spend budget, so a true stalemate still caps and fights in place.
  S._pullProgress(cur, n, g)
  local shortBack, longBack, shortFwd = S._backDir()
  if not shortBack then
    -- Refused only by a room left alive (S._backDir): no pull now, and no latch, so the pull comes back
    -- when the mark ends (Opus review, 2026-12-14). The same for our icewall while we cannot leap (2026-12-21).
    if ataxiaTemp and (ataxiaTemp.backLeftAliveRoom ~= nil or ataxiaTemp.backWallShut) then
      S._sayOnce("pull-leftalive", n .. " denizens but <grey>no pull now<reset>" .. S._backWhyNot() .. " -- fighting in place.",
        "hold", "pull")
      return false
    end
    -- No valid pull route (first grid room, stale fromDir): fight in place.
    if cur and not S.noTactics[cur] then
      S.noTactics[cur] = true
      S._decide("hold", n .. " denizens but <grey>no valid pull route<reset>" .. S._backWhyNot() .. " -- fighting in place.", "pull")
    end
    return false
  end
  -- Route by terrain (user-confirmed flow): INDOORS -> wall the door we came through
  -- and leap it (fly is unavailable inside); OUTDOORS -> plain pull, and if the swarm
  -- chases, the funnel branch escalates to the fly-kite.
  --
  -- ROLL HIDE NO LONGER TAKES THE ICEWALL AWAY (the maintainer, 2026-12-22: "We can also icewall and leap"). From v4.7.223 ("if we
  -- have roll hide boon, we dont need to icewall, just tumble out") to v4.7.813 every step out with the boon was the tumble. Now a
  -- pull wants them to follow, so it is the pull without the boon: the wall paces them (they walk through an icewall without
  -- Maklak's Promise). S._escapeCmds takes the tumble instead when we need to get away (S._outTumbles).
  -- ICE OUTRANKS THE ICEWALL TOO (v4.7.370, user: "With ice, try tumbling instead"). The wall is
  -- crossed by a jump, and the jump is what slips; the plain pull's step-out tumbles instead.
  local icy = S._icyHere(cur)
  -- Terror of the Skies sheds them on a plain step (v4.7.447): the same reason, the same pull.
  -- A wall that stands is leapt, whatever the setting (S._crowdWall asks for a new one).
  local stands = cur and S.wallRaised and S.wallRaised[cur]
  local worth, notWorth = S._crowdWall()
  local mode = (S._indoors() and (worth or (stands and S._icewallOn())) and not S._terrorSheds() and not icy) and "wall" or "pull"
  -- The rounds of its seconds put us under the escape line: no new wall (2026-12-14, S._wallCostWhy).
  local wallCost = mode == "wall" and not stands and S._wallCostWhy(n) or nil
  if wallCost then mode = "pull" end
  local began = S._beginPull(shortBack, longBack, shortFwd, n, mode)
  if began and wallCost then S._decide("no wall", "<grey>" .. wallCost .. ".<reset>", "wall the door") end
  if began and not worth and not stands and S._indoors() and S._icewallOn() then S._why("no wall", notWorth, "wall the door") end
  return began
end

-- BEFORE THE FIRST SWING (v4.7.848). The tick decided the pull about 0.5 s after the arrival, and the basher's first attack goes out with the
-- arrival's prompt, 7 ms (median) after the Room.Info. So the pull hit a SECOND time before its step: in 112 of 113 pulls of 2026-12-21 to 23 the
-- attack was already sent, in 99 the balance was gone; one swing in 33 of those visits, two in 49, three in 25 (median stay 3.3 s, 22% of our health).
-- The count rule, which decides on this prompt (S._maybeHitRun in S.onVitals), stayed 1.5 s and lost 16%. UNCHECKED, two counts that agree;
-- kb/mechanics/deadly-rooms.md. Once a visit, in its first second, and only where nothing refuses a hit and run; every other case is the
-- tick's, as before. No trip without a hit: on the way back in the same room gives its first blows again.
local ARRIVAL_LOOK = 1
function S._arrivalPull(hp)
  local at = tonumber(ataxiaTemp and ataxiaTemp.mnemRoomEnteredAt)
  if not at or ataxiaTemp.mnemPullLookAt == at then return false end
  local age = now() - at
  if age < 0 or age > ARRIVAL_LOOK then return false end
  if S.state ~= "idle" or (M.explore and M.explore.moving) or not S._roomListFresh() then return false end
  ataxiaTemp.mnemPullLookAt = at
  if not (M._roomHasDenizens and M._roomHasDenizens()) then return false end
  if (M._navRefusal and M._navRefusal()) or S._hitRunRefusal(hp) then return false end
  if not S._backDir() then return false end -- no way back known YET: S._maybePull would write the room off, the tick asks when it is settled
  return S._maybePull()
end

-- THE SAME QUESTION AT THE ROUND ITSELF (basher/001 attackRound). Our vitals do not always come between the room and the first attack: of the 72 rooms
-- that the count rule took on 2026-12-21 to 23 (OURS, decision logs), it decided before the first attack in 46, later in 26 (13 of them in the next
-- 0.8 s). So the first round of a visit asks before it is built. Once a visit; below the danger level, so the ladder has spoken.
function S.firstLook()
  if not S._enabled() or (S.state ~= "idle" and S.state ~= "reenter") then return false end
  local at = tonumber(ataxiaTemp and ataxiaTemp.mnemRoomEnteredAt)
  if not at or ataxiaTemp.mnemFirstLookAt == at then return false end
  local age = now() - at
  if age < 0 or age > ARRIVAL_LOOK or (M.explore and M.explore.moving) or not S._roomListFresh() then return false end
  ataxiaTemp.mnemFirstLookAt = at
  S._landBackIn()
  return S._maybeHitRun(hpp()) or S._arrivalPull(hpp())
end

-- BACK IN THE ROOM (v4.7.848): the way back in ends on its first prompt, not at the tick 0.5 s later. Until then the state was "reenter", every tactic
-- answered "the swarm is reenter", and the first swing went with no step behind it: 67 of 67 ways back in of a pull, 115 of 119 of a hit and run
-- (OURS, as above). True when it landed.
function S._landBackIn()
  local cur = M.map and M.map.current
  if S.state ~= "reenter" or cur == nil or cur ~= S.swarmRoom then return false end
  S.state = "idle"
  S._hitRun = nil -- a hit-and-run cycle ends back in its room; the assess decides the next one
  return true
end

-- Explorer tick delegation. Returns true when the tick is consumed (the explorer
-- must not navigate/announce this tick); false hands back to the normal flow.
function S.onTick()
  local MAP = M.map
  local cur = MAP and MAP.current
  if not S._enabled() then
    if S.state ~= "idle" then S.reset("disabled") end
    return false
  end
  S._checkPursuit() -- v4.7.370
  S._noteLockTrip() -- 2026-12-01: the lock retreat's landing and its arrival back
  pcall(S._entryWatch) -- 2026-12-07: the escape bound's entries (a fault there never stops the ladder)
  -- THE RETURN HOME STILL WAITS IN THE QUEUE (2026-12-24): a step of the sweep, or the tick's own panic tumble, would take it out
  -- (S.rideReplaced). Thrown into an empty room next door, the sweep walked on. Bounded: S.rideInFlight ends RIDE_MAX + 1 s after the last send.
  local rides, rideWhy = S.rideInFlight()
  if rides then
    S._why("hold", "no move of ours: " .. tostring(rideWhy), "escape")
    if M._scheduleTick then M._scheduleTick(0.5) end
    return true
  end
  -- THE MAGI KITE (v4.7.530, mnemosyne/018): while it runs the tick is its own -- no pull, no
  -- ladder, no navigation. A kite that stopped hands the tick back to the flow below.
  do
    local K = M.magiKite
    if K and K.active and K.active() then
      local okK, owns = pcall(K.step)
      if okK and owns then return true end
    end
  end

  -- AIRBORNE WITH NOTHING THAT WILL LAND US (deep review, v4.7.321). No hover, no kite, and gmcp
  -- says "Flying above": the explorer is reading the SKY as the room (v4.7.125) and every `land` in
  -- this file keys on `S.flying`. A backstop for any path that loses track of flight -- throttled,
  -- and silent after the first line so a refused land cannot spam.
  if S.state == "idle" and not S.flying and S._gmcpFlying() then
    -- Low on health up here, and nobody owns the flight (an import in the middle of a hover): it goes on as a hover. A LAND would put us back into the fight.
    local hp = hpp()
    if not S._strayLandAt and hp > 0 and hp <= S.escapeLine() and S._canHover(true) then
      S.flying = true
      return S._convertToHover(hp)
    end
    if (now() - (tonumber(S._strayLandAt) or 0)) >= 3 then
      if not S._strayLandAt then S._decide("land", "<grey>airborne with no hover or kite running -- landing.") end
      S._strayLandAt = now()
      send("land", false)
    end
    -- THE SKY IS NO CLEARED ROOM (review, 2026-12-24). This LAND too can wait for balance (OURS, 2026-12-23 12:41:27: refused, and our step ran behind it).
    -- The list up here is empty, so the sweep would walk on out of the fight below. Nothing else goes until gmcp names the ground, SKY_WAIT s at the most.
    ataxiaTemp = ataxiaTemp or {}
    local since, t = tonumber(ataxiaTemp.skySince), now()
    if not since or t < since then since = t; ataxiaTemp.skySince = t end
    if t - since < S.SKY_WAIT or S._landHolds() then -- or the landing is held in the free queue (S._landHeld)
      if M._scheduleTick then M._scheduleTick(0.3) end
      return true
    end
  else
    S._strayLandAt = nil
    if ataxiaTemp then ataxiaTemp.skySince = nil end
  end

  -- Roll Hide panic covers EVERY crowded situation, not just the funnel -- the worst HP
  -- floors are hit in the fight-in-place fallback (no-route / MAX_PULLS rooms) and
  -- mid-kite. Gated inside _maybePanic (boon, config, HP, cooldown, a valid exit).
  if (S.state ~= "idle"
      or ((M._roomHasDenizens and M._roomHasDenizens())
          and S._crowded((M._denizenCount and M._denizenCount()) or 0)))
     and S._maybePanic() then
    return true
  end

  -- Recovery hover: stay airborne and gated until FULLY healed -- recoverAt% (default 95)
  -- AND affliction-free (user spec: broken limbs must finish their restoration cycles
  -- before we drop back in) -- or the hard cap.
  if S.state == "recovering" then
    local s = S._cfg()
    -- A GROUND recovery (the Roll Hide tumble) is not untouchable the way the hover is. If
    -- something wanders into the room with us, standing there attack-gated at panic HP is
    -- strictly worse than fighting it -- hand back and let the basher swing.
    if S.recoverGround and M._roomHasDenizens and M._roomHasDenizens() then
      -- COMPANY IS FOUGHT, NEVER FLED (v4.7.482, user: "we should only tumble once. That is it.
      -- If there is a mob in that room. We have to kill it."). v4.7.233 tumbled on from here, up
      -- to two more times per recovery, and the 2026-11-09 death is what that buys: the next room
      -- held company too, so each hop paid another full round and healed nothing.
      --
      -- ARRIVAL IS NOT SETTLED (v4.7.245). `_roomHasDenizens` reads `ataxia.denizensHere`,
      -- which is fed by gmcp Char.Items and lags the room change -- so for a beat after
      -- landing it still lists the mobs we just fled. This tick fires on arrival, reads the
      -- OLD room's company, and tumbles again. The user's log is that loop running four
      -- times: tumble at :31.4, again at :36.0, again at :40.9, again at :46.9, through
      -- rooms whose descriptions name NO denizens at all ("Glowing pools of heat", "Upon a
      -- sluggish stream") -- while the Ablaze affix took ~1,200 per tick. HP went 31% ->
      -- 14% and stayed there, because a recovery that keeps moving never recovers.
      --
      -- The v4.7.243 movement lock does not cover this: it correctly stops a SECOND tumble
      -- while one is in flight, and this is the next one starting after the first properly
      -- resolved. Same symptom, different cause -- the lock is about concurrency, this is
      -- about stale data.
      --
      -- Re-tick instead of deciding: RECOVER_TICK later the denizen list is real.
      local since = S.tumbleResolvedAt and (now() - S.tumbleResolvedAt) or nil
      -- `since >= 0` guards a stamp from the FUTURE. It cannot happen on a monotonic clock,
      -- but a stale stamp that outlives its context would otherwise hold the settle open
      -- forever and the company hand-back would never run -- the failure direction that hurts.
      if since and since >= 0 and since < (tonumber(S.ARRIVE_SETTLE) or 1.5) then
        if M._scheduleTick then M._scheduleTick(RECOVER_TICK) end
        return true
      end
      -- A TUMBLE ALREADY IN FLIGHT IS NOT "NOWHERE TO GO" (v4.7.252). The v4.7.243 move lock
      -- made `dir` falsy while a tumble was mid-air, and the code below reads a falsy `dir` as
      -- "we cannot leave" -- so it abandoned the recovery, cleared the hold and handed the
      -- round back to the basher WHILE THE ESCAPE WAS STILL RESOLVING. The live log has it
      -- exactly: tumble east begins at 13.736, "company arrived mid-recovery (100%) and
      -- nowhere to go -- handing back" at 14.841, then two attack rounds, and only then "You
      -- tumble out of the room."
      --
      -- The lock means "wait, we are already leaving" -- the opposite of "we are stuck".
      --
      -- STILL QUEUED COUNTS AS LEAVING (v4.7.482). The lock is armed by "You begin to tumble",
      -- and a panic tumble can sit in the free queue for most of a balance before that line. The
      -- denizens this tick sees are the ones we are leaving; handing back now would let the next
      -- attack's `queue addclearfull` wipe the tumble. The re-tumble this replaced hid that gap.
      if S.moveLocked() or S._retreatInFlight() then
        S._why("hold", "company here, but our retreat is still leaving: the recovery holds", "fight here")
        S._armRecoverHold()
        if M._scheduleTick then M._scheduleTick(RECOVER_TICK) end
        return true
      end
      S._forgetUnlandedRetreat()
      S.recoverGround = nil
      S.recoverTarget = nil -- v4.7.370
      S._clearHold()
      S.escapeOff() -- both holds: a lost panic tumble leaves escape mode armed for up to 12s
      S.state = "idle"
      S._decide("fight here", "<indian_red>company arrived mid-recovery<reset> (" .. hpp()
        .. "%) -- no second retreat; <cyan>killing it here<reset>.")
      return false
    end
    -- THE HOVER CHECKS ITS OWN PREMISE EVERY TICK (v4.7.321).
    --
    -- JUDGE THE AIR ONLY ONCE WE ARE IN IT (deep review -- four agents independently). The first cut
    -- timed the settle from the fly SEND. FLY needs balance, so at the first 2s tick we were often
    -- still on the ground, gmcp still (correctly) listed the mobs we were fleeing, and "company in
    -- the air" killed the hover before takeoff and latched no-flying for the ripple -- i.e. it
    -- disabled the hover in exactly the case it exists for. Now: airborne evidence for THIS hover
    -- is gmcp's "Flying above" (the mapper strips it as a LEADING prefix) or the fly line after
    -- this hover's send; the settle runs from the first of those; before any of them, the only
    -- question is the budget.
    if not S.recoverGround then
      if M.runHasAffix and M.runHasAffix("Airborne") then
        local _, why = S._canFly(true)
        return S._hoverCompromisedTick(why, false)
      end
      local gUp = S._gmcpFlying()
      if gUp and not S.hoverSeenUpAt then S.hoverSeenUpAt = now() end
      local lineUp = (tonumber(S.flightUpAt) and tonumber(S.flightUpAt) >= (tonumber(S.recoverStarted) or 0))
        and tonumber(S.flightUpAt) or nil
      local tookOff = lineUp or S.hoverSeenUpAt
      if S.hoverSeenUpAt and lineUp and S.hoverSeenUpAt < lineUp then tookOff = S.hoverSeenUpAt end
      if tookOff then
        if (now() - tookOff) >= (tonumber(S.ARRIVE_SETTLE) or 1.5) then
          -- (a) We were seen UP this hover and gmcp no longer says so: knocked, dragged or dropped
          -- out of the sky by ANY line. Keyed on having SEEN "Flying above" this hover, not on
          -- flightConfirmed: a stale confirmation cannot fire it, and most fly sources have no
          -- captured line at all (only the ring's, 022). "Seen" is stamped by the gmcp.Room handler
          -- at the rename itself and by this tick. Skipped under dementia, where the room name is an
          -- invention (005) and could drop the prefix while we are up, and when gmcp names no room.
          local demented = M.map and M.map.drActive and M.map.drActive()
          local named = gmcp and gmcp.Room and gmcp.Room.Info and type(gmcp.Room.Info.name) == "string"
          if S.hoverSeenUpAt and not gUp and named and not demented then
            return S._hoverCompromisedTick("no longer airborne", true)
          end
          -- (b) Company while we are UP. Char.Items reflects the SKY while airborne (v4.7.125),
          -- and own denizens are filtered (008). Only asked when gmcp says we are in the air.
          if gUp and M._roomHasDenizens and M._roomHasDenizens() then
            return S._hoverCompromisedTick("company in the air", true)
          end
        end
      elseif (now() - (tonumber(S.recoverStarted) or 0)) >= (tonumber(S.FLY_CONFIRM_MAX) or 10) then
        -- (c) No airborne evidence at all within the budget: refused, eaten or bound. NOT latched --
        -- every cause is transient (a stupidity-eaten command, balance latency), and the ripple-wide
        -- latch is for things that live on the ripple (a flyer, a dragger).
        -- Remembered for this room only when the whole hover was in it (moved in between: the fly here is a second old).
        if (tonumber(ataxiaTemp and ataxiaTemp.mnemRoomEnteredAt) or 0) <= (tonumber(S.recoverStarted) or 0) then
          S._flyNotTook = { at = now(), room = M.map and M.map.current }
          if ataxiaTemp then ataxiaTemp.mnemFlew = nil end -- 034 S._flightKnown: perhaps we have no flight any more
        end
        return S._hoverCompromisedTick("the fly never took", false)
      end
    end
    -- NEVER SILENT, NEVER STUCK (v4.7.389): status line, quicklook cadence, and the stall release.
    if S._recoverWatch(s) then return true end
    -- The Hot Springs heal while we heal anyway (S._hotSpringsWait): the attack is held here.
    local site = S.recoverGround and "in the ground recovery" or "in the recovery hover"
    -- Not on the tick that ends the recovery (healed, or the cap): its equilibrium would hold the DIAGNOSE and the landing (review, Gemini).
    -- Not in the hover either: a compromised hover's escape tumble waits on the equilibrium (tier 1 review, 2026-12-15).
    if not S._hotSpringsWait(site) and S.recoverGround and not S._recoverHealed() and (now() - (S.recoverStarted or 0)) <= RECOVER_MAX then
      S._boonWait(site)
    end
    -- CONFIRM WITH DIAGNOSE (v4.7.233, user: "when tumbling we should ensure we heal to full
    -- and nothing on diagnose"). `S._afflicted()` reads our CLIENT-SIDE tracking, which is
    -- exactly the thing that is unreliable after a chaotic fight -- the death log has
    -- afflictions arriving faster than they were being cured. So the first time we believe we
    -- are clean, send one DIAGNOSE and require the NEXT tick to still agree; the existing
    -- affliction triggers fold its output back into ataxia.afflictions. One extra tick, once
    -- per recovery, and it is the difference between "we think we are clean" and "we are".
    local healed = S._recoverHealed()
    if healed and not S.recoverDiagnosed then
      -- The confirming DIAGNOSE spends equilibrium too (2026-11-30): it waits while an escape does.
      local owns, ownWhy = ataxia_escapeOwnsEq()
      if owns then
        S._sayOnce("diag-held", "<grey>healed, the confirming DIAGNOSE waits<reset>: " .. tostring(ownWhy) .. ".", "hold", "diagnose")
        S._armRecoverHold()
        if M._scheduleTick then M._scheduleTick(RECOVER_TICK) end
        return true
      end
      S.recoverDiagnosed = true
      if S._recoverConfirmed() then -- 2026-12-24: the game has just said it; a second one only costs its equilibrium and a tick
        S._why("diagnose", string.format("healed (%d%%), and the DIAGNOSE of %.1f s ago confirms it: no second one", hpp(), now() - ataxiaTemp.diagAnswerAt))
      else
        -- One that went out less than 1 s ago and has no answer yet is that DIAGNOSE, also off balance: the game queues it and answers later (kb/mechanics/
        -- balance-and-queueing.md) (the watch above sends one at the start of a recovery): a second
        -- one would take the equilibrium again after the landing.
        local out = tonumber(S._diagAt)
        if out and now() >= out and now() - out < 1 and (tonumber(ataxiaTemp.diagAnswerAt) or -math.huge) < out then
          S._why("diagnose", string.format("healed (%d%%): the DIAGNOSE of %.1f s ago confirms before we land", hpp(), now() - out))
          ataxiaTemp.recoverAskAt = out
        else
          S._why("diagnose", "healed by our own tracking (" .. hpp() .. "%): one DIAGNOSE confirms before we land")
          send("diagnose")
          ataxiaTemp.recoverAskAt = now()
        end
        S._armRecoverHold()
        if M._scheduleTick then M._scheduleTick(RECOVER_TICK) end -- its answer comes sooner and wakes the tick (S.onDiagnoseAnswer)
        return true
      end
    end
    if healed or (now() - (S.recoverStarted or 0)) > RECOVER_MAX then
      if S._landWaits() then return true end
      S.recoverDiagnosed = nil
      S.recoverTarget = nil -- v4.7.370
      S._restoreRetreat() -- v4.7.482: a recovery that ended gives the retreat back, however it ended
      -- Only land if we are actually up: a ground recovery sending "land" every time is
      -- noise, and noise in the escape path is how a real refusal gets missed.
      if S.flying then send("land") end
      S.flying = nil
      S.flightConfirmed, S.hoverSeenUpAt = nil, nil -- v4.7.321: no evidence carries into the next hover
      S.recoverGround = nil
      -- HEALED, ESCAPE MODE GOES TOO (2026-12-14, death 15:38): a hover never changes the room, so escape
      -- mode (S.escapeOn) stood until its 12 s timer and the basher held every attack at 100% for 7.7 s.
      -- At the cap, not healed, it stays: the next escape may need it.
      S._recoverEndHolds(healed)
      S.state = "idle"
      S._decide(healed and "land and resume" or "land at the cap",
        healed and "<green>fully recovered<reset> (" .. hpp() .. "%, aff-free) -- landing and resuming."
        or "<grey>recover cap hit -- landing and handing back.")
      -- THE WAY BACK AFTER A LOCK RETREAT (2026-12-01, user: "Heal up and then go back in."). Healed on
      -- the ground next door: walk back into the room we left. At the cap it is dropped, with the reason.
      if S._lockGoBack() then return true end
      if S._outGoBack() then return true end -- 2026-12-04: the player's ESCAPE goes back in too
      -- LANDING BLINDNESS (live catch 2026-07-27): while airborne, gmcp Char.Items
      -- reflects the SKY, so denizensHere is EMPTY. Handing this tick straight back
      -- made the explorer read the mob-filled ground room as "room clear" and queue
      -- a move that walked OUT of the fight the moment we touched down. Treat the
      -- landing like an ARRIVAL instead: consume the tick, open the settle window,
      -- and let the land's own Room/Items re-push drive the next decision on real
      -- ground data (the scheduled tick is the no-event backstop -- never wedges).
      if M.explore then M.explore.settling = true end
      if M._scheduleTick then M._scheduleTick() end
      return true
    end
    -- The escape's fly can be eaten just like the Pinnacle pull was (stupidity
    -- replaces queued commands with involuntary actions): S.flying is optimistic
    -- until the flight line confirms (trigger 022 -> S.onFlightUp). Grounded-but-
    -- gated is the worst of both worlds, so re-send each tick until we're really
    -- up. gmcp's "Flying above" counts as up too (v4.7.321): only the ring's
    -- line is captured (022), so on every other fly source this used to re-send
    -- `fly` every tick of a hover that was already airborne.
    if S.flying and not S.flightConfirmed and not S._gmcpFlying() then
      local canFly, why = S._canFly()
      if not canFly then return S._hoverCompromisedTick(why, false) end
      S._why("fly again", "the hover's fly is not confirmed (no flight line, gmcp not airborne)")
      S._queueMove({ "stand", "fly" }) -- v4.7.515
    end
    S._armRecoverHold()
    if M._scheduleTick then M._scheduleTick(RECOVER_TICK) end
    return true
  end

  -- A Magi reflection stand holds the room (basher/017): no pull, no ladder, no kite while it does.
  if ataxiaBasher_magiReflectHolds and hpp() <= S.escapeLine() then
    local okR, holds = pcall(ataxiaBasher_magiReflectHolds, hpp())
    if okR and holds then return true end
  end

  -- A Magi below the escape line kites instead of the ladder (v4.7.530, mnemosyne/018).
  do
    local K = M.magiKite
    if K and K.tryStart and hpp() <= S.escapeLine() then
      local okK, started = pcall(K.tryStart, hpp())
      if okK and started then return true end
    end
  end

  -- Low-HP escape (HP-gated only; see _beginEscape). Already-airborne (kiting) just
  -- converts in place -- no land/fly churn.
  do
    local s = S._cfg()
    -- A SPENT RETREAT HAS NO GROUND LADDER TO RUN (v4.7.482), so the states below decide. An early
    -- return here, the way a followed retreat does it, would skip the branch that heals where an
    -- escape lands. The hover needs no retreat, so outdoors this still runs.
    local noLadder = S._spentRefuses() and (S._indoors() or not S._canHover(true)) -- 2026-11-20 exemption
      and not (S._skyDoor and S._skyDoor()) -- 034
    -- AN ESCAPE THAT HAS JUST LANDED IS READ BELOW FIRST (v4.7.847, state "pulling": the funnel, or heal here). The ladder answered false in its first
    -- 2 s (the sweep got the tick) and then true for the rest of its 8 s, and nobody healed in the quiet room.
    local justLanded = S.state == "pulling" and S._escaping and cur ~= nil and cur ~= S.swarmRoom
    if s.escape ~= false and hpp() <= S.escapeLine() and not noLadder and not justLanded then
      -- A QUIET FUNNEL ROOM HEALS (review of 5b5c7d58, 2026-12-14). An exemption from the one retreat (a lethal hit,
      -- recklessness, both arms out, hidden health) runs this branch with the followers dead, and each `return false`
      -- below (the cooldown, bound, "the swarm follows") skipped the funnel branch that heals: the explorer got the
      -- tick and walked into a room we had never seen at 14%. So with nobody here we heal here, as the funnel does. The
      -- hover stays the first choice outdoors where it goes now. Not in the air: the list is the sky's. A list that is
      -- not this room's yet is waited for (S._roomListFresh ends that after LIST_WAIT s). The recovery ends healed and
      -- cured, at RECOVER_MAX, or when a denizen comes.
      if S.state == "funnel" and cur == S.funnelRoom and not upHere()
         and not (M._roomHasDenizens and M._roomHasDenizens()) then
        local cooling = S._lastEmergencyAt and (now() - S._lastEmergencyAt) < EMERGENCY_COOLDOWN
        local hoverGoes = not cooling and not S._escapeOwns() and not S._indoors() and S._canHover(true) and S._escapeRouteReady()
        if not hoverGoes then
          if not S._roomListFresh() then
            if M._scheduleTick then M._scheduleTick(0.5) end
            return true
          end
          S._hitRun = nil -- the cycle ends at the ladder's health (S._beginReenter's rule)
          return S._recoverHere("LOW HP (" .. hpp() .. "%) and nobody is here")
        end
      end
      -- THE SAME BOUND onVitals HAS (v4.7.314). These two paths call _beginEscape for the same
      -- reason and only onVitals was throttled, so this one ran on every tick -- and each pass
      -- reset the tactic (`cq all`) and re-entered the escape machinery. Share the stamp as well
      -- as the constant: two unsynchronised clocks on one emergency is how the churn came back.
      if S._lastEmergencyAt and (now() - S._lastEmergencyAt) < EMERGENCY_COOLDOWN then
        if S._whyOn() and now() - S._lastEmergencyAt >= 0.05 then -- as in S.onVitals: not for the order of this same prompt
          S._why("hold", "LOW HP " .. hpp() .. "%, but an emergency started "
            .. string.format("%.1f", now() - S._lastEmergencyAt) .. "s ago (cooldown " .. EMERGENCY_COOLDOWN .. "s)", "escape")
        end
        return false
      end
      -- Bound: no stamp, so the first free moment acts at once (v4.7.370). onVitals says so.
      if S._bound() then                       -- bound: nothing to do but cure and fight
        S._why("hold", "LOW HP, but bound: cure and fight, leave the moment we are free", "escape")
        return false
      end
      -- Both legs broken does NOT block the ground escape: it tumbles (v4.7.513).
      if S._escapeOwns() then return true end -- v4.7.321 review: an escape is already in flight
      local lastEmergency = S._lastEmergencyAt
      S._lastEmergencyAt = now()
      if kiteUp() and not landForAirborne() then
        return S._convertToHover(hpp())
      end
      -- Followed / U-turn: fight here, and do not tear down what we have first (v4.7.370).
      local block = S._retreatBlock()
      if block then
        S._lastEmergencyAt = lastEmergency -- nothing was sent: no clock (S.onVitals has the reason)
        if S._whyOn() and S._rowDue("block") then S._why("hold", "LOW HP " .. hpp() .. "% -- NOT leaving: " .. tostring(block), "escape") end
        return false
      end
      if S.state ~= "idle" then S.reset("low-hp escape") end
      if S._beginEscape() then return true end
      if S._whyOn() then S._why("hold", "LOW HP " .. hpp() .. "% -- NOT leaving: " .. tostring(S._escapeNo or "no route out"), "escape") end
    end
  end

  if S.state == "pulling" then
    -- IN, HIT, OUT (2026-12-01): sent from next door, the entry has not taken us in yet.
    local hr = S._hitRun
    if hr and hr.inHit and not hr.arrivedIn then
      if S._hitRunArrived() then return true end
      if cur ~= nil and cur == S.funnelRoom then
        if (now() - (tonumber(hr.inHitAt) or now())) <= HOLD_TIMEOUT then return true end -- it waits in the queue
        S._hitRunInLost("no arrival in " .. HOLD_TIMEOUT .. " s")
        return true
      end
    end
    -- A funnel room is somewhere we went TO: never the room we are pulling out of (v4.7.378).
    if cur ~= nil and cur == S.funnelRoom and S.funnelRoom ~= S.swarmRoom then
      S._enterFunnel()
      return true
    elseif cur ~= S.swarmRoom then
      -- AN ESCAPE HEALS WHERE IT LANDS (v4.7.378). This reset and handed the tick back, and the
      -- sweep read the quiet room as cleared and walked on -- at 71%, blind and chased, into two
      -- rooms we had never seen and onto the monstrosity that killed us. Now we stay until we are
      -- fit to go on (the same bar as going back into a room we fled: returnAt and cured).
      -- The player's ESCAPE heals here even when we land fit (2026-12-04): its order is "heal, then back in".
      -- Not beside a denizen (v4.7.847): a recovery holds our attacks and asks no way out for its first 2 s, and the ride home then waited those
      -- 2 s at 30% health. A last-resort door can lead into such a room. Idle, the next prompt decides: the ride, a second way out, or the fight.
      -- The player's own order keeps the recovery: S.reset would forget it.
      local fit, company = S._mayReturn(), S._landedInCompany()
      if S._escaping and (S.outActive() or not (fit or company)) then return S._recoverHere("escaped") end
      S.reset("lost mid-pull")
      -- Fit on landing after a lock retreat (the cures landed in the air): straight back in (2026-12-01). Not fit beside a denizen: the way
      -- back is KEPT (S._lockGoBack would drop it), so this is still where the lock retreat landed: no second one from here.
      if (fit or not company) and S._lockGoBack() then return true end
      return false
    end
    -- Still in the swarm room, chain pending: keep who is here for the next way back in (S._hitRunGoIn).
    if hr then
      hr.seen, hr.names = S._idsHere(), S._namesHere()
      S._hitRunNoteRoom() -- 2026-12-14: the count rule next door (the live count, this room's list only)
    end
    S._endUncarried() -- nothing carries the chain: the tactic ends, and its own tick decides
    return true -- still in the swarm room, chain pending -- hold navigation
  end

  if S.state == "funnel" then
    if cur ~= S.funnelRoom then S.reset("left the funnel room"); return false end
    if M._roomHasDenizens and M._roomHasDenizens() then
      -- A fight in the funnel room: the bleed wait starts again (008 M._bleedWaitReset; the sweep's
      -- M._fightResetsWaits is not reached while the swarm owns the tick).
      if M._bleedWaitReset then M._bleedWaitReset() end
      local n = (M._denizenCount and M._denizenCount()) or 0
      if n > (S.peakFollowers or 0) then S.peakFollowers = n end
      local s = S._cfg()
      if n >= S.threshold() and s.kite and not S.flying
         and S.mode ~= "wall" and not S._indoors() and not S._overFire() and S._canHover() then
        -- NOT OVER A FIRE (2026-12-14, death 2026-12-10 13:25; the PM's ruling), an affix's fire too: the kite lands for
        -- each swing and takes the fire and the smoke. A kite that already flies when the fire is learned is not touched.
        -- The swarm followed us outdoors: fly-kite. The decorator turns every attack
        -- into land;<attack>;fly -- we touch ground only for the swing.
        S.flying = true
        S._queueMove({ "stand", "fly" }) -- v4.7.515
        S._decide("fly-kite", "<indian_red>the swarm followed (" .. n .. ")<reset> outdoors -- <cyan>FLY-KITE<reset> (land/hit/fly each balance).")
      elseif S.flying and n < S.threshold() then
        -- Thinned out: come down and finish the stragglers grounded.
        S.flying = nil
        send("land")
        S._decide("land", "thinned to " .. n .. " -- landing to finish them.")
      elseif not S.announcedFollow then
        if n >= S.threshold() then
          local fire = S._overFire()
          local noKite = fire and s.kite and not S.flying and S.mode ~= "wall" and not S._indoors() and " (no fly-kite: " .. fire .. ")" or ""
          S._decide("hold this room", "<indian_red>the swarm followed (" .. n .. ")<reset> -- "
            .. (S.mode == "wall" and "holding behind the wall" or "holding this room") .. noKite .. ".")
        else
          S._decide("fight followers", n .. " follower(s) -- basher on them.")
        end
      end
      S.announcedFollow = true
      S.funnelAt = now() -- fighting counts as activity; window restarts after the kill
      -- ...and the clock restarts with it, or the refresh only moves a deadline nothing watches.
      S._armFunnelTimer(S._funnelWindow())
      return true
    end
    local window = S._funnelWindow()
    local remain = (S.funnelAt or 0) + window - now()
    S._funnelSayWhole(window)
    if remain > 0 then
      -- Nobody has followed yet: the Hot Springs heal while we wait (S._hotSpringsWait).
      if not S._hotSpringsWait("in the funnel room's wait") then S._boonWait("in the funnel room's wait") end
      -- Up before we go back in (v4.7.821): it lasts until an attack, and a rune waits for it here (024 runeDue).
      if S._hitRun and ataxiaBasher_bloodshieldQuiet then pcall(ataxiaBasher_bloodshieldQuiet, "the wait next door", "swarm") end
      -- The DEDICATED timer, not M._scheduleTick: the shared one is last-call-wins, so an
      -- unrelated caller re-arming it at 1.5s or 3s silently pushed this deadline out.
      local early, what = S._funnelEarly()
      if early == "go" then
        if ataxiaTemp.mnemEarlyIn ~= S.funnelAt then -- one row for each landing: a hit and run asks again while it waits to heal
          ataxiaTemp.mnemEarlyIn = S.funnelAt
          S._why("back in early", string.format("%.1f s before the window of %d s ends: %s", remain, window, tostring(what)))
        end
        S._clearFunnelTimer()
        return S._beginReenter()
      end
      if early == "health" then S._sipWait("the wait behind our wall", what) end
      S._armFunnelTimer(S._funnelLook(remain))
      return true
    end
    if S._shedBalanceWait() then return true end
    -- The short wait can end before the balance of the last swing is back: the step in and its hit would wait in the queue, and the
    -- bloodshield's touch with them. At most until the usual window.
    if window == S.FOLLOW_AGAIN and M._balEqUp and not M._balEqUp() and now() - (tonumber(S.funnelAt) or 0) < FOLLOW_WINDOW then
      S._armFunnelTimer(0.1)
      return true
    end
    S._clearFunnelTimer()
    return S._beginReenter()
  end

  if S.state == "reenter" then
    if S._landBackIn() then -- fall through to a fresh assess of the (changed) room
    elseif cur ~= S.funnelRoom then
      S.reset("lost mid-reenter")
      return false
    else
      S._endUncarried()
      return true -- move pending / retrying
    end
  end

  -- NAVIGATION ENDS HERE WHILE THE SWEEP IS SUSPENDED (v4.7.263).
  --
  -- Everything ABOVE this line is completion or self-preservation -- the panic branch, the
  -- recovery loop, the funnel window, the re-entry -- and must keep running through the boon
  -- screen: "finish escaping, never start hunting". Everything BELOW starts something new: the
  -- wall melt (cleanup for a LATER walk) and the assess -> pull, which commits to a funnel cycle
  -- that walks the grid and spends per-room budgets on a ripple that is already over.
  --
  -- Refused HERE rather than inside S._beginPull, because that helper STAMPS (S.pulls, entrySnap,
  -- swarmPullDir, the arm-timeout timer) and a stamping helper must not survive a caller-side
  -- refusal -- the ataxiaBasher_infGravehands lesson. One gate, at the single call site.
  --
  -- Note S._enabled() is deliberately NOT pause-aware: it gates S.onVitals and S.disengage too,
  -- so a pause check there would kill the escape ladder, the panic tumble, the tincture and the
  -- forced disengage in one line -- the reported bug with its sign flipped.
  if M._navRefusal and M._navRefusal() then return true end

  -- idle: assess the room we're standing in
  if not (M._roomHasDenizens and M._roomHasDenizens()) then
    if S._skyList() then -- v4.7.846: just dragged down, the empty list is the sky's
      if M._scheduleTick then M._scheduleTick(0.25) end
      return true
    end
    S.pursuedAt = nil -- v4.7.370: the fight that followed us is over
    -- THE RETREAT COMES BACK WITH OUR HEALTH (v4.7.482). The room is empty, but at low HP the sweep
    -- must not walk on: it would meet the next room with no retreat left. Heal here first; that
    -- recovery's end gives the retreat back.
    if S._retreatSpent() then
      if not S._mayReturn() then return S._recoverHere("the room is clear") end
      S._restoreRetreat()
    end
    -- The landing room of a lock retreat is clear and we are fit: back into the room we left
    -- (2026-12-01). Unfit, the recovery above heals first and its end walks us back.
    if S._lockReturn then
      if not S._mayReturn() then return S._recoverHere("the room is clear (a lock retreat waits to go back in)") end
      if S._lockGoBack() then return true end
    end
    if S._outHold() then return true end -- 2026-12-04: the player's ESCAPE heals here, then goes back in
    -- Room done. If our icewall from the wall tactic still stands on the funnel
    -- edge, melt it before handing the tick back -- an intact wall makes every
    -- later plain walk on that edge fail (the 008 wall-leap reflex recovers, but
    -- a melted edge walks free). Hardened per review: the melt is balance-gated
    -- and sits in the free queue for a round, so (a) HOLD attack dispatch (a
    -- roamer's arrival would addclearfull the melt away), (b) clear the memory
    -- only on CONFIRMATION (trigger 026 -> onWallMelted) -- a wiped/whiffed melt
    -- re-sends on the next empty assess -- and (c) bound the retries: after 4,
    -- leave the wall to the leap reflex. Consume the tick each attempt so the
    -- explorer's own `queue addclear free` move cannot wipe the queued melt.
    -- GIVING UP THE MELT KEEPS A WALL THE GAME SHOWED (2026-12-07). Until then the give-up ERASED
    -- wallRaised[cur]: the wall still stood, but the explorer's walk (008 M._exploreMove) no longer knew
    -- it, walked into it ("A wall blocks your way.", kb/raw/live/2026-12-07_disrupted_eq_stuck_margam.txt)
    -- and the echo's "walks will leap it" was not true. But wallRaised is also written on our own SEND
    -- (the escape suffix), before the game confirms. So the give-up keeps it only when the room's icewall
    -- line (highlighting/001, S.wallSeenAt) came at or after the first melt try; else it clears it as
    -- before. _meltGaveUp[room] stops the melt from starting again in that room.
    if cur and S.wallRaised and S.wallRaised[cur] and not (S._meltGaveUp and S._meltGaveUp[cur]) then
      S._meltTries = (S._meltRoom == cur) and ((S._meltTries or 0) + 1) or 1
      S._meltRoom = cur
      if S._meltTries == 1 then S._meltFirstAt = now() end
      local flame = S._bracers("flame")
      if S._meltTries > 4 or not flame then
        S._meltGaveUp = S._meltGaveUp or {}
        S._meltGaveUp[cur] = true
        local seen = S.wallSeenAt and tonumber(S.wallSeenAt[cur])
        local shown = seen and seen >= (tonumber(S._meltFirstAt) or math.huge)
        if not shown then S.wallRaised[cur] = nil end
        S._meltRoom, S._meltTries, S._meltFirstAt = nil, nil, nil
        S._decide("leave the wall", "<grey>" .. (flame and "wall didn't melt after 4 tries" or "no Bracers of Flame to melt the wall")
          .. (shown and " -- leaving it (the room shows it: walks will leap it)."
            or " -- leaving it (no icewall line since the first try: forgotten)."))
        return false
      end
      ataxiaTemp.swarmHold = true
      if S._holdT then pcall(killTimer, S._holdT) end
      S._holdT = tempTimer(4, function() S._holdT = nil; ataxiaTemp.swarmHold = nil end)
      sendNoted("queue addclear free point " .. flame .. " at icewall", "the icewall melt")
      if M._scheduleTick then M._scheduleTick(2) end
      if S._meltTries == 1 then
        S._decide("melt the wall", "room done -- melting our wall so the sweep can walk that edge again.")
      end
      return true
    end
    return false
  end
  -- HIT AND RUN WHERE THE DENIZENS HIT HARD (2026-12-01, S._maybeHitRun), at any count, before the
  -- swarm's own pull. It refuses (and says why) or does not apply: the old rules below run unchanged.
  if S._maybeHitRun(hpp()) then return true end
  return S._maybePull()
end

-- Vitals-driven emergency wake-up. The explorer tick is EVENT-driven (arrivals,
-- target-list changes, a 30s watchdog): a stationary slugfest generates almost none,
-- and the Pinnacle death crossed the escape threshold and died between ticks -- the
-- single evaluation in the final seconds landed on a potash heal bounce. This runs
-- on every prompt instead, and unlike the tick path it acts even while a pull is in
-- flight (the explorer `moving` guard blinded the old path for the pull's full 8s).
-- ---------------------------------------------------------------------------
-- WRATH AND RIGHTEOUSNESS (v4.7.372, user-directed)
-- ---------------------------------------------------------------------------
--   "When you would die, the power of Righteous Fire will allow you to restore yourself to full
--    health and instantly slay the non-boss denizen that defeated you. This effect carries a
--    cooldown of 1 hours."
-- User, v4.7.372: "When we have this and die, we should escape the room. and def up."
-- User, 2026-11-23 (v4.7.512), which REPLACES the escape: "with boon wrath and righteousness and
-- we die, we need to continue to attack if more than one denizen in there. We usually turn off
-- all systems."
--
-- The boon saved us at full health and slew the denizen that did it. So: re-raise the current
-- defence profile (systemDefup -- the `defup` alias's own path) and FIGHT ON. The basher stays on
-- and takes the next denizen; with none left the sweep goes on. The fight's pursuit memory and the
-- disengage cooldown are cleared and the one retreat is given back: the next death is real for an
-- hour, and the ladder must be free to leave if this room turns bad again.
--
-- "We usually turn off all systems" is the death path: "You have been slain by" (triggers 407 and
-- mnemosyne/007) disables the basher, clears the queue and stops the sweep. THE GAME PRINTS THAT LINE AT A SAVE TOO, and the
-- fire line after it: 0.00, 0.48 and 0.53 s later in the three saves we have (OURS, 2026-12-07 and 2026-12-19). So a death
-- signal that comes while we hold the boon is HELD for RF_VERIFY seconds (S.deathHold). The fire line in that time is the
-- save. Without it the state is judged: ALIVE in the room we were slain in, it was the save and nothing is turned off;
-- no health, or another room, is a real death, and the held handlers run then. Not "at full
-- health": by then we have fought for RF_VERIFY seconds, and a save judged at 93% was a death
-- (review, v4.7.512). The hold is session state on ataxiaTemp: `S` is saved to disk, and a hold
-- that came back from a save had no timer and held every later death for ever (same review).
--
-- THE PROC LINE (v4.7.518, the maintainer's paste 2026-11-24): trigger mnemosyne/115 matches "Fire
-- surges about you, restoring you from death's cold brink" and calls S.onRighteousFire. The jump in health
-- (S._checkRighteousFire) stays the backstop. It reads the prompt: holding the boon, off its hour,
-- denizens in the room, health jumping by RF_JUMP points or more to RF_FULL% or more in one prompt.
-- A lethal hit can land and the restore apply before the next prompt, so the "before" reading is
-- not required to be low -- only far below full. Heals that size do not otherwise happen mid-fight;
-- the full restores we do know of (Homebound's raido) move us out of the room first.
--
-- OUR HOUR IS A BELIEF, THE FIRE LINE IS THE GAME'S (2026-12-21; two real saves on 2026-12-19 taken for deaths). 12:49:46.129:
-- health 54% -> 100% in one prompt, taken for the save; 3 ms later recklessness was on us, and the 100% was its lie. The
-- real save came at 12:49:49.360 (slain line) and .844 (fire line). The hour was "spent", so the slain line was a death: basher
-- and explorer off with 5 denizens in the room, and a life lost 10 s later. At 16:46:14 the same with a stamp of 30 minutes before.
--   * INSIDE THE HOUR a slain line is held too, and only the fire line makes it a save: a rebirth can stand in the same
--     room, alive (h.needLine). The same when we entered this room less than RF_REBIRTH s before the line: at a death the
--     rebirth's Room.Info comes BEFORE the slain line (2026-12-15 11:56:25), so "the same room" proves nothing there.
--   * A JUMP IN HEALTH IS A CANDIDATE for RF_SETTLE s, and is dropped when our health is hidden (ataxia_healthHidden), when
--     the reading falls back, in another room, and when a slain line is being judged.
S.RF_JUMP = 45
S.RF_FULL = 95
S.RF_COOLDOWN = 3600
S.RF_VERIFY = 1.5 -- seconds a death signal waits for proof that it was the boon's save
local RF_SETTLE = 0.5  -- seconds a jump in health must stand before it counts
local RF_REBIRTH = 1.0 -- a room entered this shortly before the slain line can be the rebirth's
local RF_SAME_LINE = 0.25 -- the readers of ONE slain line (triggers 407 and mnemosyne/007) come within this

local function rfSince() return now() - (tonumber(S._rfAt) or -1e9) end

local function dropDeathHold()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.rfDeathHold = nil
  if ataxiaTemp.rfDeathHoldT then pcall(killTimer, ataxiaTemp.rfDeathHoldT); ataxiaTemp.rfDeathHoldT = nil end
end

-- The live hold, or nil. A hold older than its timer allows is one whose timer was lost.
local function deathHoldNow()
  local h = ataxiaTemp and ataxiaTemp.rfDeathHold
  if h and (now() - (tonumber(h.at) or 0)) > S.RF_VERIFY * 2 then
    dropDeathHold()
    return nil
  end
  return h
end

local function roomNow()
  return (M.map and M.map.current) or (gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num)
end

-- What the save must not cancel (a reason), or nil.
function S._rfKeeps()
  if ataxiaTemp and type(ataxiaTemp.mnemOut) == "table" then return "the player's ESCAPE order" end
  local K = M.magiKite
  if K and K.active and K.active() then return "the Magi kite runs" end
  if S._lockReturn and not S._lockReturn.landed then return "a lock retreat is under way" end
  local stage, label = S._leaveStage()
  if stage >= 1 then return "a lock is forming: " .. tostring(label) end
  return nil
end

-- A swarm escape is under way, and dying fast (the watchdog or its memory, before any escape answered it)
-- is what chose it.
function S._rfRateEscape()
  if not ((ataxiaTemp and ataxiaTemp.escapeMode) or S.state ~= "idle") then return false end
  if ataxiaBasher_isDamageRateExtreme and ataxiaBasher_isDamageRateExtreme() then return true end
  local at = tonumber(S._dyingFastAt)
  if not at then return false end
  local since = now() - at
  return since >= 0 and since < (tonumber(S._cfg().dyingFastMemory) or 8)
end

-- `slainAt`: when the slain line of this save came, if the caller has already taken its hold down.
function S.onRighteousFire(how, slainAt)
  S._rfAt = now()
  if ataxia_hiddenHpReset then pcall(ataxia_hiddenHpReset, "Righteous Fire") end -- the full health is real, no recklessness (basher/018 jumped)
  local h = deathHoldNow()
  dropDeathHold() -- the save is proven: a held death handler must never run
  ataxiaTemp.rfSlainAt = slainAt or (h and h.at) or nil -- this save's own slain line (S.deathHold)
  ataxiaTemp.rfJump = nil
  local left = (M._denizenCount and M._denizenCount()) or 0
  S._decide("fight on", "<gold>RIGHTEOUS FIRE<reset> -- saved from death" .. (how and (" (" .. how .. ")") or "")
    .. "; defences up, " .. (left > 0 and (left .. " denizen(s) here -- fighting on.")
                                       or "the room is clear -- going on."))
  -- THE SAVE ENDS THE ESCAPE THAT CAME BEFORE IT (death 2026-12-07_095040, ripple 41, Magi). A hit and
  -- run had queued "stand/tumble e" on the free queue at 42%; the fire restored us to 100% with one
  -- denizen left, said "fighting on", and the stale tumble fired 30 ms later into the commander and two
  -- colonels we had fled, with 7.1 s of balance gone. S.reset flushes it (`cq all`; never in lava), ends
  -- escape mode and drops the pull. The dying-fast memory (S.dyingFastRecent) is of the hits before the
  -- save: it ends too, or the next prompt would start the same escape again. A new spike restamps it.
  -- ONLY THE DYING-FAST ESCAPE (Gemini review 2026-12-14): a lock retreat, a lock forming, the player's
  -- ESCAPE order and a running Magi kite are not answered by full health; with any of them the queue
  -- and the swarm's state are kept (S._rfKeeps). A swarm move with no dying fast behind it is kept too.
  local keep = S._rfKeeps()
  local rate = S._rfRateEscape()
  S._dyingFastAt, ataxiaTemp.dyingFastReal = nil, nil
  if keep then
    S._decide("keep the escape", "<gold>RIGHTEOUS FIRE<reset> -- the move under way stays: " .. keep .. ".")
  elseif rate then
    S.reset("Righteous Fire: the DYING FAST escape is stale")
  end
  local d = ataxia and ataxia.settings and ataxia.settings.defences
  if systemDefup and d and type(d.current) == "string" and d.current ~= "" then
    pcall(systemDefup, d.current)
  end
  S.pursuedAt, S._lastDisengageAt = nil, nil
  S._restoreRetreat() -- v4.7.482: a full heal gives the one retreat back
  if left > 0 and ataxiaBasher_attack then pcall(ataxiaBasher_attack) end
  return true
end

-- Can the boon still save us? Its hour is counted from the last save we saw.
function S._rfReady()
  if not mnemWrathRighteousness then return false end
  return rfSince() >= S.RF_COOLDOWN
end

-- A death signal ("You have been slain by"). Returns true when the caller must NOT act now:
-- `fn` is kept, and runs only when the death proves real. One hold serves every caller; `key`
-- names the caller so that the same handler is not kept twice.
function S.deathHold(key, fn)
  ataxiaTemp = ataxiaTemp or {}
  -- The slain line of a save we ALREADY saw (its jump in health came first, in Char.Vitals):
  -- nothing to judge and nothing to run later. Only while we are alive, and only ONE line: a save has one, and the
  -- next one in those seconds is a new death, held below (2026-12-21).
  if mnemWrathRighteousness and rfSince() <= S.RF_VERIFY * 2 and hppRawFresh() > 0 then
    ataxiaTemp.rfSlainAt = ataxiaTemp.rfSlainAt or now()
    if now() - ataxiaTemp.rfSlainAt < RF_SAME_LINE then return true end
  end
  if not mnemWrathRighteousness then return false end
  local h = deathHoldNow()
  if not h then
    if ataxia_hiddenHpReset then pcall(ataxia_hiddenHpReset, "slain") end -- a save or a death: the reading before it says nothing any more
    h = { at = now(), room = roomNow(), fns = {}, order = {} }
    local A = ataxiaTemp.roomArrival
    if not S._rfReady() then
      h.needLine = "inside the boon's hour"
    elseif type(A) == "table" and now() - (tonumber(A.at) or 0) < RF_REBIRTH then
      h.needLine = "we came into this room as the line came"
    end
    ataxiaTemp.rfDeathHold = h
    if ataxiaTemp.rfDeathHoldT then pcall(killTimer, ataxiaTemp.rfDeathHoldT) end
    ataxiaTemp.rfDeathHoldT = tempTimer(S.RF_VERIFY, function()
      ataxiaTemp.rfDeathHoldT = nil
      S._resolveDeathHold()
    end)
    S._decide("hold the death", "<gold>slain line with Wrath and Righteousness held<reset> -- " .. S.RF_VERIFY
      .. "s to see if it was the save" .. (h.needLine and (" (" .. h.needLine .. ": only the fire line proves it)") or "")
      .. "; nothing is turned off yet.")
  end
  if not h.fns[key] then h.order[#h.order + 1] = key end
  h.fns[key] = fn
  return true
end

-- A death that is certainly real (our starburst tattoo): run the held handlers now.
function S.deathIsReal(why)
  local h = deathHoldNow()
  if not h then return false end
  dropDeathHold()
  S._decide("stop", "<indian_red>the death is real<reset> (" .. tostring(why) .. ") -- stopping.")
  for _, key in ipairs(h.order) do pcall(h.fns[key]) end
  return true
end

-- RF_VERIFY seconds after the death signal: the save, or a real death?
function S._resolveDeathHold()
  local h = deathHoldNow()
  if not h then return nil end
  if h.needLine then
    S.deathIsReal("no fire line, " .. h.needLine)
    return false
  end
  local hp = hppRawFresh()
  local room = roomNow()
  if hp > 0 and room == h.room then
    dropDeathHold()
    if rfSince() > S.RF_VERIFY * 2 then
      S.onRighteousFire("slain line, then alive at " .. hp .. "% in the same room", h.at)
    end
    return true
  end
  S.deathIsReal(hp .. "% health" .. (room ~= h.room and ", room changed" or ""))
  return false
end

-- The backstop, on every prompt: a jump in health is noted, and counts on a prompt RF_SETTLE s later. True when it ran the save.
function S._checkRighteousFire(hp)
  local prev = tonumber(S._prevHp)
  if hp and hp > 0 then S._prevHp = hp end
  if not mnemWrathRighteousness then return false end
  ataxiaTemp = ataxiaTemp or {}
  if deathHoldNow() then ataxiaTemp.rfJump = nil; return false end -- one judge: the slain line's hold
  local hidden = ataxia_healthHidden and ataxia_healthHidden()
  local c = ataxiaTemp.rfJump
  if c then
    if not hp or hp <= 0 then return false end -- a blackout reading says nothing
    local age = now() - c.at
    local no = (hidden and "our health is hidden (" .. tostring(hidden) .. ")")
      or (roomNow() ~= c.room and "we are in another room")
      or (hp <= c.prev and "the reading fell back to " .. hp .. "%")
      or ((age < 0 or age > S.RF_VERIFY * 2) and "too old")
    if no then
      ataxiaTemp.rfJump = nil
      S._why("note", "health " .. c.prev .. "% -> " .. c.hp .. "% was no Righteous Fire save: " .. no)
      return false
    end
    if age < RF_SETTLE then return false end
    S.onRighteousFire("health " .. c.prev .. "% -> " .. c.hp .. "% in one prompt")
    return true
  end
  if hidden then return false end
  if not (prev and hp and hp >= S.RF_FULL and (hp - prev) >= S.RF_JUMP) then return false end
  if (now() - (tonumber(S._rfAt) or -1e9)) < S.RF_COOLDOWN then return false end
  if not (M._roomHasDenizens and M._roomHasDenizens()) then return false end
  ataxiaTemp.rfJump = { at = now(), prev = prev, hp = hp, room = roomNow() }
  return false
end

-- BLEEDING IS HEALTH WE HAVE ALREADY LOST (2026-12-21, from a death at ripple 47; user: "at a certain level 2 -3K we run and
-- heal up ... we cannot sustain bleeding for very long with numerous mobs also on it (even one)"). Under Haemophiliac each
-- kill adds about 4,100; the whole sum hits every 5.5 s, through a shield. In that death three kills in 7.3 s among eight
-- denizens took the bleeding from 19 to 10,431, and no rule of ours read it. So BLEED_LEAVE bleeding with a denizen here is
-- an escape like the health line: out, clot, heal, and back in only when the bleed hold lets go (S._mayReturn). An empty
-- room is the explorer's own bleed hold (008). Returns the bleeding, or nil.
-- ONE KILL IS OFTEN CLOTTED IN THE SAME INSTANT (11 of 22 spells over 2,500 were over within 0.35 s, OURS, review of v4.7.786), so
-- it must last BLEED_LASTS s; from BLEED_NOW on (two kills) it counts at once.
local BLEED_LEAVE, BLEED_NOW, BLEED_LASTS = 2500, 5000, 0.5 -- 2500: the middle of the user's "2 -3K"
function S._bleedLeave()
  local bleed = tonumber(ataxia and ataxia.vitals and ataxia.vitals.bleed) or 0
  ataxiaTemp = ataxiaTemp or {}
  if bleed < BLEED_LEAVE then ataxiaTemp.mnemBleedHighAt = nil; return nil end
  ataxiaTemp.mnemBleedHighAt = ataxiaTemp.mnemBleedHighAt or now()
  if bleed < BLEED_NOW and now() - ataxiaTemp.mnemBleedHighAt < BLEED_LASTS then return nil end
  if not (M._roomHasDenizens and M._roomHasDenizens()) then return nil end
  return bleed
end

-- WE CANNOT LEAVE: THEN NO MORE KILLS (2026-12-21, the same death: all of them had followed us, so a retreat sheds nobody). Under
-- Haemophiliac the next kill adds 4,100 more. So no attack until the bleeding is under BLEED_LEAVE: our clotting lowers it, and one
-- shield keeps the denizens' hits off meanwhile (the bleeding itself goes through a shield). BLEED_STAND s at most, then as
-- long again with attacks: a wait with no end is a death too. S.bleedStandWhy is read by the basher's round (basher/001).
local BLEED_STAND = 8
function S._bleedStand(bleed, block)
  if mnemHaemophiliac ~= true then return end
  ataxiaTemp = ataxiaTemp or {}
  local at = tonumber(ataxiaTemp.mnemBleedStandAt)
  if at and now() - at < 2 * BLEED_STAND then return end
  ataxiaTemp.mnemBleedStandAt = now()
  local sent, no = true, nil
  if not (ataxia.defences and ataxia.defences.shield) and ataxiaBasher_queueShield then sent, no = ataxiaBasher_queueShield(true) end
  S._decide("bleed stand", "<indian_red>BLEEDING " .. bleed .. "<reset> and we stay (" .. tostring(block) .. ") -- <cyan>no attack until we have clotted<reset> ("
    .. BLEED_STAND .. "s at most): each kill adds about 4,100" .. (sent and "." or "; no shield: " .. tostring(no) .. "."))
end
function S.bleedStandWhy()
  local at = tonumber(ataxiaTemp and ataxiaTemp.mnemBleedStandAt)
  if not at or mnemHaemophiliac ~= true or not (ataxiaBasher and ataxiaBasher.inMnemosyne == true) then return nil end
  local bleed, age = tonumber(ataxia and ataxia.vitals and ataxia.vitals.bleed) or 0, now() - at
  if age < 0 or age >= BLEED_STAND or bleed < BLEED_LEAVE then return nil end
  return "the bleed stand: " .. bleed .. " bleeding, and each kill under Haemophiliac adds about 4,100"
end

-- THE STEP THROUGH A PLANNED LAVA ROOM IS NO ALARM (v4.7.808). A crossing (008 M._lavaCrossAtDoor) and a glanced lava door plan the way out before we
-- step in, and M.onLava sends it at the splash. The vitals of the one expected tick come before that line, and its rate said DYING FAST: the
-- retreat went back through the door we came by. OURS: 3 crossings turned (2026-12-14 14:19:18, 2026-12-19 17:56:19, 2026-12-21 11:35:19: 9,614
-- health for nothing, and the room behind the lava not seen). So, in the room that the plan's door led to, for LAVA_STEP s from the arrival,
-- a rate that holds nothing but that one tick (ataxiaBasher_rateHasOther) moves nobody. A second tick, any other hit IN THIS ROOM, the escape
-- line and the panic floor act as before. A hit of the room we left does not count (v4.7.830: 903 at 12:18:04.125, the step at 12:18:05.078, and
-- the retreat went back through the lava door at 58%): the gate asked our health at the door. True and the planned door, or false.
local LAVA_STEP = 3
function S.lavaStepOwns(hp)
  local cur = M.map and M.map.current
  if cur == nil or type(ataxiaTemp) ~= "table" then return false end
  local plan, st = ataxiaTemp.mnemLavaPlan, ataxiaTemp.mnemLavaStep
  if type(plan) == "table" and plan.fwd and plan.room ~= cur and M._inbound and not (type(st) == "table" and st.plan == plan and st.room == cur) then
    local from, dir = M._inbound()
    if from == plan.room and dir == plan.dir then
      -- FROM THE ARRIVAL, not from the first look: with no splash line the first look can be a later alarm, and its hits counted as the old room's.
      st = { room = cur, at = math.min(tonumber(ataxiaTemp.mnemRoomEnteredAt) or now(), now()), fwd = plan.fwd, plan = plan }
      ataxiaTemp.mnemLavaStep = st
    end
  end
  if type(st) ~= "table" or st.room ~= cur or now() - st.at > LAVA_STEP then return false end
  hp = tonumber(hp) or hppFresh()
  if not hp or hp <= S.escapeLine() or S._panicHpHit(hp) then return false end
  if not ataxiaBasher_rateHasOther or ataxiaBasher_rateHasOther(st.at) then return false end
  return true, st.fwd
end

-- THE DYING-FAST STAMP, and the one thing that takes it back: our own lava tick (2026-12-21). The vitals of a splash come before its text
-- (11 ms on 2026-12-21 11:35:19.885), and one tick (35% of our maximum) is an alarm until the first heal, on every entry. The alarm then went quiet, but its
-- memory (S.dyingFastRecent, 8 s) sent us out of the next room at 99-100% health: 3 of 11 lava entries since v4.7.670 (OURS, no death).
-- So when the window holds ONE splash and nothing else, and our health is back above the escape line + one more tick
-- (ataxiaBasher_lavaOnlyRate), the stamp made by that tick goes. NOT A REAL ALARM: ataxiaTemp.dyingFastReal is the last stamp that had any
-- other hit or drop behind it (ataxiaBasher_rateHasOther), and the memory falls back to that one. The last second of the window
-- is not used: a hit that came just before the tick could have left it by then.
function S._noteRate()
  if ataxiaBasher_isDamageRateExtreme and ataxiaBasher_isDamageRateExtreme() then
    if S.lavaStepOwns() then return true end -- the expected tick of a crossing is no memory: it would turn us round in the next room
    S._dyingFastAt = now()
    if not ataxiaBasher_rateHasOther or ataxiaBasher_rateHasOther() then
      ataxiaTemp = ataxiaTemp or {}
      ataxiaTemp.dyingFastReal = S._dyingFastAt
    end
    return true
  end
  local at = tonumber(S._dyingFastAt)
  if not at or not ataxiaBasher_lavaOnlyRate then return false end
  local only, tick, tickAt = ataxiaBasher_lavaOnlyRate()
  if not only or not tickAt or at < tickAt - 1 or now() - tickAt >= (tonumber(ataxiaBasher_dmgWindowSec) or 5) - 1 then return false end
  local real = ataxiaTemp and tonumber(ataxiaTemp.dyingFastReal)
  if real == at then return false end
  S._dyingFastAt = real
  S._why("note", "DYING FAST forgotten: it was one lava tick of " .. tostring(tick) .. ", nothing else hit us, and we are at " .. tostring(hpp()) .. "%")
  return false
end

function S.onVitals()
  pcall(S._noteRoomIds) -- our room's ids, for the victim of a kill here (S._noteSlain), explorer on or off
  pcall(S._legMendCheck) -- 2026-12-14: a queued leg tumble whose leg has mended, above every early return
  if S._skyArrived then pcall(S._skyArrived); pcall(S._skyLost) end -- 034: under the open sky, or the step there was given up
  local okBack, back = pcall(S._panicTakeBack) -- 2026-12-15: healed before the panic's tumble went
  if okBack and back then return end -- the next prompt decides again
  if not S._enabled() then
    -- THE MAGI KITE RUNS WITHOUT THE EXPLORER (2026-11-30, mnemosyne/018 K.movable): nothing else in
    -- this handler does, but a kite that is running takes its look on every prompt (its own K.TICK
    -- clock is the other driver).
    local K = M.magiKite
    if K and K.active and K.active() then pcall(K.step, hppFresh()) end
    -- 2026-12-14: a crowded room in the tower with the swarm or the explorer off is fought in place: say why, once a room.
    local crowd, _, n = S._hitRunCountHard()
    if crowd and S._roomListFresh() then S._countTank(n, S._enabledWhyNot() or "swarm tactics are not enabled") end
    pcall(S._handLatchCheck) -- 2026-12-14: the one retreat comes back with the explorer off too
    pcall(S._lowLanded) -- the panic goes with the explorer off too: its pause starts here
    pcall(S._leftAliveWatch) -- 2026-12-14: the 'left alive' marks, the explorer off too
    -- 6b (Gemini round 2): the panic sheds with the explorer off, so the dying-fast memory is kept there too
    -- (ataxia_escapeOwnsEq and S._dyingFast read it).
    if not S._panicGateWhyNot() then S._noteRate() end
    return
  end
  -- THE DYING-FAST MEMORY (2026-11-30): stamped on every prompt the watchdog fires, in every state,
  -- so a heal on the next prompt does not erase the intent to leave (S.dyingFastRecent).
  local extreme = S._noteRate()
  S._checkPursuit()  -- v4.7.370
  S._resendWhenFree() -- v4.7.370
  S._hitRunArrived() -- 2026-12-01: in, hit, out -- the step out's watch starts in the room
  S._hitRunNoteRoom() -- 2026-12-14: the live count in the cycle's room (Gemini review)
  S._leftHereNow() -- v4.7.846: who still stands in a room that we left
  S._emptyLook() -- v4.7.846: our hit killed the last one: the step out is taken back
  S._endUncarried() -- 2026-12-21: a pull or a way back in that nothing sends any more
  pcall(S._entryWatch) -- 2026-12-07: the escape bound's entries, before the hover's early return below
  pcall(S._leftAliveWatch) -- 2026-12-14: the 'left alive' marks
  if S._checkRighteousFire(hppRawFresh()) then return end -- v4.7.372; the game's own number (v4.7.512)
  if S.state == "recovering" then -- the hover loop owns it (self-ticking)
    S._rideNotTumble(hppFresh())
    S._recoverWake() -- 2026-12-24: fit is seen at the prompt, not up to 2 s later
    return
  end
  local s = S._cfg()
  local hp = hppFresh()
  if hp <= 0 then return end -- blackout sentinel: vitals unknown, never "dying"
  -- Heal FIRST, then decide whether to leave (v4.7.241): a third of our health back may mean
  -- the retreat is not needed at all, and it costs nothing we were going to spend anyway.
  -- Gated on the boon and on a command being configured, so it is inert for everyone else.
  S._maybeTincture(hp)
  -- THE MOVE LOCK (v4.7.243). This is the worst of the tumble-cancel paths and the reason the
  -- lock exists: a Roll Hide panic tumble leaves `S.state == "pulling"`, so the ONLY early
  -- return above is the `recovering` one -- two seconds later this function fires `cq all` and
  -- `_beginEscape` -> `stand;leap <dir>`, cancelling a tumble that was 2s from landing. It sits
  -- BELOW _maybeTincture on purpose: healing is not movement, and mid-tumble at crash HP is
  -- exactly when we want the tincture.
  if S.moveLocked() then return end
  local rides, rideWhy = S.rideWaits()
  if rides then S._why("hold", "no other escape: " .. rideWhy, "escape") return end
  -- SECLUSION (v4.7.385): at the panic floor, the hermit fling heals AND leaves -- ahead of the
  -- Roll Hide tumble and the ladder. Shares the emergency clock.
  -- NOT BEHIND THAT CLOCK (v4.7.846): it holds back a second escape that would only repeat the first, and the ride heals us to 200%. OURS, wade
  -- 213 ripple 47: Homebound held, the rune laid, 6% health, and "an emergency started 0.2 to 1.1 s ago" refused the ride until we died.
  if S._maybeSeclusion(hp) then return end
  -- THE MAGI KITE (v4.7.530, mnemosyne/018) owns every prompt while it runs: cast, step out, come
  -- back. When it stops it says why and returns false, and the ladder below decides on this prompt.
  local K = M.magiKite
  if K and K.active and K.active() then
    local okK, owns = pcall(K.step, hp)
    if okK and owns then return end
  end
  local wantPanic = s.panic ~= false and S._shedsPursuers() and S._panicHpHit(hp)
  local wantEscape = s.escape ~= false and hp <= S.escapeLine()
  -- THE DAMAGE WATCHDOG, EVALUATED HERE (v4.7.243). It used to live only inside
  -- `ataxiaBasher_attack`, BELOW the three holds -- so it fell silent the moment an escape was in
  -- flight, which is precisely when the question "is this fight killing us faster than we can
  -- leave?" matters. This function runs on every prompt and reads none of the holds.
  --
  -- It is an OR with the HP gate, not a replacement: the HP gate answers "we are nearly dead",
  -- this answers "we will be dead in six seconds" -- and against 2,150 HP/s that fires at ~13,000
  -- HP, near full health, which is the whole point. Costs one arithmetic pass over two short
  -- sample lists; the `wantEscape` short-circuit means it is not even reached on a healthy prompt.
  local byRate, byMemory = false, nil
  if not wantEscape and s.escape ~= false and extreme then
    wantEscape, byRate = true, true
  end
  -- THE INTENT OUTLIVES ONE HEAL (2026-11-30). The Dyissan death read 66% DYING FAST (bound), then
  -- 93% after a potash crystal, and the intent was gone. Within the memory, and with no escape
  -- started since, this prompt still leaves.
  if not wantEscape and s.escape ~= false then
    local recent, ago = S.dyingFastRecent()
    if recent then wantEscape, byRate, byMemory = true, true, ago end
  end
  -- `bleeding` closes the shield and reflection stands for every alarm; `byBleed`: the bleeding itself is the reason.
  local bleeding = S._bleedLeave()
  local byBleed = nil
  if bleeding and s.escape ~= false and not wantPanic and (byRate or not wantEscape) then
    byBleed = bleeding
    wantEscape, byRate, byMemory = true, false, nil
  end
  -- NO DENIZEN HERE: THE RATE IS FROM THE ROOM WE LEFT (death 2026-12-07_090217, S._rateAlarmHere).
  -- A rate-only alarm (not the health line, not the panic floor) neither tumbles nor retreats from an
  -- empty room; the next prompt decides again.
  if byRate and not wantPanic and not S._rateAlarmHere() then
    if S._rowDue("ratenoone") then -- asked on every prompt: 28 of its 82 rows of one wade came within 1 s of the last (OURS, 2026-12-24)
      S._sayOnce("ratenoone", "<indian_red>DYING FAST<reset> -- " .. hp .. "%, but no denizen is here"
        .. " -- NOT leaving: the rate is from the room we left.", "hold", "escape")
    end
    wantEscape, byRate, byMemory = false, false, nil
  end
  if byRate and not wantPanic and not bleeding then
    local owns, fwd = S.lavaStepOwns(hp)
    if owns then
      S._sayOnce("lavastep", "<indian_red>DYING FAST<reset> -- " .. hp .. "%, but it is the one tick of the lava room we cross"
        .. " -- NOT going back: out by <cyan>" .. tostring(fwd) .. "<reset> as planned.", "hold", "escape")
      return
    end
  end
  -- A BOSS WHO FOLLOWS: THE REST IN THE AIR STARTS EARLIER (034 S._skyLine). Only into the air: this line never starts a retreat on foot.
  local bySky = not wantEscape and s.escape ~= false and S._skyLine and S._skyLine(hp) or nil
  if bySky then wantEscape = true end
  if not (wantPanic or wantEscape) then
    -- THE LOCK RETREAT (2026-12-01): a lock coming needs no low health (S._maybeLockRetreat).
    if S._maybeLockRetreat(hp) then return end
    if not (M.explore and M.explore.moving) and S._roomListFresh() then S._landBackIn() end
    -- HIT AND RUN (2026-12-01): a hard hit here starts the cycle on this prompt, not at the next
    -- explorer tick (a fight sends few of those). After the lock retreat: a lock forming is its.
    if S._maybeHitRun(hp) then return end
    S._arrivalPull(hp)
    return
  end
  if S._lastEmergencyAt and (now() - S._lastEmergencyAt) < EMERGENCY_COOLDOWN then
    if S._whyOn() and now() - S._lastEmergencyAt >= 0.05 then -- under 0.05 s it is the order of this same prompt (S.ladderFirst): its own row says it
      S._why("hold", (byRate and "DYING FAST" or bySky and "A BOSS WHO FOLLOWS" or "LOW HP") .. " at " .. hp .. "%, but an emergency started "
        .. string.format("%.1f", now() - S._lastEmergencyAt) .. "s ago (cooldown " .. EMERGENCY_COOLDOWN .. "s)", "escape")
    end
    return
  end
  -- THE LINE SAYS WHAT WE DO (v4.7.370). "DYING FAST ... leaving." printed five times in the death
  -- log on prompts where nothing left: entangled or paralysed, or an escape already under way.
  -- It is now printed only when an escape actually starts, and otherwise says why not.
  local mana = not byRate and not byBleed and M.priest and M.priest.words and M.priest.words() or "" -- "LOW HP 1%" at 88% health: say it is mana
  local alarm = byBleed and "BLEEDING " .. byBleed or byRate and "DYING FAST" or bySky and "A BOSS WHO FOLLOWS" or "LOW HP"
  local head = "<indian_red>" .. alarm .. "<reset> -- " .. hp .. "%" .. mana
    .. ((byRate and byMemory) and (" (the watchdog fired " .. string.format("%.1f", byMemory) .. "s ago; one heal does not end it)")
      or (byRate and (" and ~" .. string.format("%.1f",
      (ataxiaBasher_secondsToLive and ataxiaBasher_secondsToLive()) or 0) .. "s to live at this rate" .. S._transfixWords())) or "")
  -- A ROOM OF SHIELD-SAFE DENIZENS (v4.7.519, the maintainer: "...so we know when to touch shield
  -- instead of running"). When every denizen here has only ever hit the shield, the shield stops
  -- all of it, and a retreat costs a balance and the room. The basher raises it and holds the stand
  -- to the return gate (basher/001, ataxiaBasher_safeStandBegin). One unknown or unsafe denizen, or
  -- any refusal, and the ladder below runs unchanged. Ahead of the bound wait: a stand already
  -- holding owns the moment, and a refused touch ends the stand after two tries.
  if ataxiaBasher_safeStandBegin and not bleeding then -- the bleeding hits through a shield
    local okCall, ok, okWhy = pcall(ataxiaBasher_safeStandBegin, hp,
      (byRate and "DYING FAST" or "LOW HP") .. " at " .. hp .. "%")
    if okCall and ok then
      S._sayOnce("shieldsafe", head .. " -- NOT leaving: " .. tostring(okWhy) .. ".", "hold", "escape")
      return
    end
  end
  -- THE MAGI REFLECTION STAND (basher/017, user 2026-11-28): one denizen, reflection at me and heal
  -- here -- ahead of the kite and the ladder. It ends itself at its floor, on a lethal hit, or when no
  -- reflection rises, and then the kite and the ladder below decide on the same prompt.
  if ataxiaBasher_magiReflectHolds and not bleeding then
    local okR, holds, rwhy = pcall(ataxiaBasher_magiReflectHolds, hp)
    if okR and holds then
      S._sayOnce("reflect", head .. " -- NOT leaving: " .. tostring(rwhy) .. ".", "hold", "escape")
      return
    end
  end
  -- A MAGI BELOW THE ESCAPE LINE KITES INSTEAD (v4.7.530, mnemosyne/018). Only on health: the
  -- damage-rate alarm alone (byRate) is not the user's "in danger". K.tryStart says why it did not.
  if not byRate and not byBleed and not bySky and K and K.tryStart then
    local okK, started = pcall(K.tryStart, hp)
    if okK and started then return end
  end
  -- BOUND: wait for it WITHOUT the cooldown stamp, so the first free prompt leaves at once
  -- (v4.7.370, user: "retry the command when we are free").
  if S._bound() then
    if S._dropPullWall(head) then return end -- 2026-12-14: the cure must fire the leap, not the pull's icewall
    -- THE PROMISE MUST BE TRUE (v4.7.514). The oryx death printed "bound -- leaving the moment we
    -- are free" at 10:09:04.6, and the free prompt at 10:09:08.3 said "NOT leaving: we already left
    -- one room". Ask the same side-effect-free reader the free prompt asks, and say its answer now.
    bleedLeaving = bleeding
    local block = S._retreatBlock()
    bleedLeaving = nil
    if bleeding then S._bleedStand(bleeding, block or "bound") end
    if block then
      S._sayOnce("bound", head .. ", <grey>bound<reset> -- and free we still stay: " .. block .. ".", "hold", "escape")
    else
      S._sayOnce("bound", head .. ", but <grey>bound<reset> -- leaving the moment we are free.", "hold", "escape")
    end
    return
  end
  -- BOTH LEGS BROKEN: no wait (v4.7.513). v4.7.378 waited here for a leg to mend; the tumble
  -- needs no legs, and the wait killed us (Seasone, 2026-11-23: "LOW HP -- 23%, but both legs
  -- are broken -- leaving the moment they are mended.", slain 4 s later).
  -- A REFUSAL STARTS NO CLOCK (v4.7.847). The 2 s are for an escape that was sent, or a tactic that was torn down (`cq all`). They also ran after
  -- "NOT leaving", and held the next alarm at much lower health: 20 of 152 clocks cost 10 or more points of health while held, 10 of them with a way
  -- out within 3 s (OURS, decision logs 2026-12-21 to -23; 2026-12-22 09:28:13.855 refused at 38%, then alarms at 44, 40 and 30% held until the leap of 15.866). So the old stamp comes back where
  -- this prompt sent nothing: a block, an escape that owns the moment, no escape wanted. "No route out" keeps the clock: S.reset has run by then.
  local lastEmergency = S._lastEmergencyAt
  S._lastEmergencyAt = now()
  -- HIT AND RUN TAKES A DYING-FAST ALARM IN ITS ROOM (2026-12-01, S.hitRunOwnsAlarm): above the
  -- escape line and the panic floor, the alarm is the hard hit itself. Out first, one heal, back in,
  -- instead of the ladder's 85%-and-cured recovery. Before the shed below: the cycle's own step out is
  -- the Roll Hide tumble when the boon is up (S._escapeCmds), so the shed still goes first. The health
  -- line and the panic floor (not byRate) stay the panic's and the ladder's; a lock forming is the lock
  -- retreat's (the cycle refuses and the lines below run).
  if byRate and not wantPanic then
    local okH, owns, hwhy, held = pcall(S.hitRunOwnsAlarm, hp)
    if okH and owns then
      -- An alarm that is only held starts no emergency (v4.7.846): its 2 s then refused the panic where the walk landed, at 42% and again at
      -- 24% health (OURS, 2026-12-23 17:11:52.5 and 52.9). So the next prompt may act; one row a second.
      if held then S._lastEmergencyAt = lastEmergency end
      if not held or now() - (tonumber(ataxiaTemp.mnemHeldAlarmAt) or -1e9) >= 1 then
        ataxiaTemp.mnemHeldAlarmAt = now()
        S._why("hold", head .. " -- the hit and run has it: " .. tostring(hwhy), "escape")
      end
      return
    end
  end
  -- ROLL HIDE FIRST FOR A DYING-FAST RETREAT (2026-11-30): with the shed ready, DYING FAST tumbles
  -- (S._maybePanic's `dyingFast`) instead of the mountjump below, which stays the fallback. An escape
  -- already under way keeps it: the shed replaces no move of ours (the HP panic is unchanged).
  local shedOnRate = (byRate or byBleed) and not wantPanic and not S._escapeOwns()
  if (wantPanic or shedOnRate) and S._maybePanic(hp, shedOnRate) then
    if M._disarmMove then M._disarmMove() end -- a stale in-flight move must not gate the aftermath
    return
  end
  -- THE LOCK RETREAT (2026-12-01) before the HP ladder: the same disengage, with the lock's own
  -- exemption from the one-retreat latch and a way back in. The 2026-12-01 log was this prompt: DYING
  -- FAST 7.6 s ago, PRE-LOCK 2/3, and "NOT leaving: we already left one room".
  if S._maybeLockRetreat(hp, wantEscape and not bySky) then return end
  if not wantEscape then S._lastEmergencyAt = lastEmergency return end
  -- AN ESCAPE WE STARTED OWNS THE SITUATION (deep review, v4.7.321). This path used to reset any
  -- non-idle state -- including the escape it had started itself two seconds earlier -- and
  -- re-run the ladder from an anchor `_tacticalArm` had already clobbered: the retreat was
  -- flushed (`cq all`), and the second `_beginEscape` either found no route (fight in place at low
  -- HP) or found one straight BACK into the room we fled. Pre-existing; v4.7.321's hover exit made
  -- it immediate. Bounded by S.ESCAPE_OWN so a stuck escape cannot wedge the ladder.
  if S._escapeOwns() then
    S._lastEmergencyAt = lastEmergency
    if byRate and S._rowDue("owns") then
      -- THE CLAIM MUST BE TRUE (v4.7.515). The malagma death printed "the escape already under way
      -- has it" at 26.86 while nothing was under way. Say what the move is doing.
      local st, why = S._escapeMoveState()
      S._sayOnce("owns", head .. (S._pendingFree and " -- the escape is parked until we can move."
        or (st and (" -- the escape already under way has it (" .. st .. ": " .. tostring(why) .. ")."))
        or " -- the escape already under way has it."), "hold", "escape")
    end
    return
  end
  do
    local st, why = S._escapeMoveState()
    if st == "lost" then
      S._sayOnce("lostmove", head .. " -- the escape move is LOST (" .. tostring(why) .. "); acting again.", "act again")
    end
  end
  if kiteUp() and not landForAirborne() then return S._convertToHover(hp) end
  -- Followed, or the only door is a U-turn we are not fit for: fight here -- and ask BEFORE the
  -- reset, which would flush the round and drop the tactic for nothing (v4.7.314's rule).
  bleedLeaving = bleeding -- cleared on every path below: the block's answer and the escape's start both ask
  local block = S._retreatBlock()
  if block then
    bleedLeaving = nil
    S._lastEmergencyAt = lastEmergency
    if bleeding then S._bleedStand(bleeding, block) end
    if S._rowDue("block") then S._sayOnce("block", head .. " -- NOT leaving: " .. block .. ".", "hold", "escape") end
    return
  end
  if M._disarmMove then M._disarmMove() end -- an in-flight pull dies with the escape's reset
  if S.state ~= "idle" then S.reset("low-hp escape") end
  -- THE REAL REASON, AT THE REAL HEALTH (v4.7.378). The retreat line read the shared vitals
  -- (`hpp()`) and always said LOW HP -- the death log has "LOW HP (100%) -- retreating to recover",
  -- which was the damage-rate watchdog firing at full health.
  local okB, went = pcall(S._beginEscape, "<indian_red>" .. alarm .. " (" .. hp
      .. "%)<reset>" .. mana .. " -- retreating to recover", bySky ~= nil)
  bleedLeaving = nil
  if not okB then error(went, 0) end
  if bleeding and not went then S._bleedStand(bleeding, S._escapeNo or "no route out") end
  if went then
    if byRate then S._echo(head .. "; leaving.") end
  elseif byRate then
    S._sayOnce("noescape", head .. " -- NOT leaving: " .. (S._escapeNo or "no route out") .. ".", "hold", "escape")
  elseif S._whyOn() then
    S._why("hold", head .. " -- NOT leaving: " .. (S._escapeNo or "no route out") .. ".", "escape")
  end
end

-- The explorer's tactical-move timeout gave up (arrival never came).
function S.onMoveFailed(timedOut)
  if M._tacticalDisarm then M._tacticalDisarm() end -- a later look is no step (v4.7.803)
  -- In, hit, out (2026-12-01): the entry sent from next door never took us in.
  if S._hitRunInLost("the move in never arrived (explorer timeout)") then return end
  -- A SLOW WALK THAT IS UNDER WAY, AND A WALK ON A HURT LEG THAT WE HOLD UP, ARE NOT LOST (v4.7.860). Only at the timer: the other callers know that the move has failed.
  -- Under way ("You slowly hobble", also a pull's own step): nothing goes into it; the watch has it (S._checkMoveWatch), from now on for its full time. Still in the queue
  -- (off balance, stunned, bound): the retry below is the walk again and not the tumble of 4 s, for the walk was never tried; so its watch ends here (S._walkWatch).
  -- The bound stays S.PULL_RETRIES.
  local w = timedOut and S.state == "pulling" and S._moveWatch or nil
  local waits
  if w and not w.lost and w.dir == S.backShort and w.room == (M.map and M.map.current) then
    if w.slowAt and now() - w.slowAt < (w.slowFor or S.MOVE_SLOW) then
      w.sentAt = now()
      S.escapeOn("the slow walk is under way")
      S._armRecoverHold()
      if M._tacticalArm then M._tacticalArm(w.dir) end
      return
    end
    waits = w.hurtWalk and not w.ranAt and not S._moveAble()
    if waits then S._stopMoveWatch("it still waits for us") end
  end
  S._clearHold()
  if S.state == "pulling" then
    -- The step-out was eaten (the Pinnacle death: razer stupidity replaces queued
    -- commands with involuntary actions) but the route is still GOOD -- we never
    -- left. _tacticalArm clobbered explore.fromRoom/fromDir with the pull itself,
    -- so without this restore the reassess finds "no valid pull route" and latches
    -- noTactics on exactly the room that most needs tactics. _backDir re-validates
    -- the restored anchor against the exit graph, and MAX_PULLS bounds the retries.
    S._restoreWayBack()
    -- RETRY, do not just reassess (v4.7.235). Going idle here relies on the next tick
    -- re-deciding, and the explorer tick is EVENT-driven -- in a stationary slugfest almost
    -- nothing fires it. Against Seasone that gap was FOURTEEN SECONDS between the lost move
    -- and the next escape attempt, by which point both legs were broken and every action was
    -- refused. Re-send immediately, bounded, with the hold re-armed so the same attack
    -- dispatch cannot eat the retry the way it ate the original.
    local tries = (tonumber(S._pullRetries) or 0) + 1
    if tries <= (tonumber(S.PULL_RETRIES) or 2) and S.backShort and M._tacticalArm then
      S._pullRetries = tries
      S.escapeOn("pull retry") -- v4.7.243
      S._armRecoverHold()
      S._tacticalGo(S.backShort, (waits and "<grey>the walk still waits for us<reset> -- sent again " or "<indian_red>pull move lost<reset> -- retry ") .. tries)
      return
    end
    S._pullRetries = nil
    S._forgetUnlandedRetreat() -- v4.7.482: we never left, so nothing is spent
    S._echo("<grey>pull move lost -- reassessing.")
    S.state = "idle"
    if M._scheduleTick then M._scheduleTick() end -- "reassessing" needs a tick: after a slip on ice nothing sent one, and the 30 s watchdog was the next look
  elseif S.state == "reenter" then
    S._echo("<grey>re-entry move lost -- reassessing.")
    S.state = "idle"
    if M._scheduleTick then M._scheduleTick() end
  end
end

-- THE HOVER IS NOT A SANCTUARY (v4.7.321, from a death). The recovery hover holds every attack
-- for up to RECOVER_MAX (60s) on the premise that the sky is untouchable. Against dream horrors it
-- was not, twice over:
--
--   A dream horror flies up to your level from below.               (they FOLLOW us up)
--   A dream horror swipes at you with one of its tentacles, sending you sprawling to the ground.
--   A dream horror swoops down from the skies to land beside you.   (we are on the ground now)
--
-- ...and then ~52 seconds of being mauled on the ground by two of them with every attack held,
-- the recovery cap, a re-hover that the web refused, and death. The ground recovery has always
-- handed back when company arrives; the hover never checked, because the sky was assumed empty.
--
-- One exit for every way the premise fails. The sky is marked unsafe for the rest of the ripple
-- (the S.grounded latch the tentacle-drag already uses -- whatever did this lives on this ripple),
-- we get out of the air if gmcp says we are still up, the hold is released, and the ladder is re-run
-- ONLY if its own conditions still hold -- otherwise the basher simply fights, which beats being
-- attack-gated while something hits us every time.
-- No flying for the rest of the ripple, whatever a drag before it was laid on (034 S._dragClear).
function S._skyUnsafe()
  S.grounded = true
  if ataxiaTemp then ataxiaTemp.mnemDragBlame = nil end
end

-- WE FIGHT ON, AND THE LAND STILL WAITS (v4.7.854): our next attack's `queue addclearfull` would delete it, and we would fight the flyer and leave the ground to
-- the others. So it goes into the free queue and holds the attack until gmcp names the ground. Looked at after 3 s and then each second: while something still holds the LAND (a FLY
-- took 4.0 s of balance once, a web, a stun) it waits on, LAND_HOLD_MAX s at the most.
-- Each hold of this file has its own timer (S._holdT): the landing's is the one with the landing's, so a tactic or a reset that took the hold over ends the wait by itself.
local LAND_HOLD, LAND_HOLD_MAX = 3, 8
local function landTimer(sec) S._holdT = tempTimer(sec, S._landHeldLook); ataxiaTemp.mnemLandT = S._holdT end
function S._landHolds() return ataxiaTemp ~= nil and ataxiaTemp.mnemLandT ~= nil and S._holdT == ataxiaTemp.mnemLandT end
function S._landHeld()
  S._queueMove({ "stand", "land" })
  S._clearHold()
  ataxiaTemp.swarmHold, ataxiaTemp.mnemLandAt = true, now()
  landTimer(LAND_HOLD)
end
function S._landHeldLook()
  if not S._landHolds() then return end
  if S._stillUp() then
    local held = now() - (tonumber(ataxiaTemp.mnemLandAt) or 0)
    if not S._moveAble() and held < LAND_HOLD_MAX then return landTimer(1) end
    S._decide("land", "<indian_red>still in the air<reset> after " .. string.format("%.0f", held) .. " s -- fighting on.", "landing")
  end
  S._clearHold()
end

function S._hoverCompromised(why, latch)
  if S.state ~= "recovering" or S.recoverGround then return false end
  local s = S._cfg()
  -- Latch "no flying this ripple" only for causes that LIVE on the ripple (a flyer, a knock-down).
  -- A fly that never took is transient; latching on it would ground the whole ripple over one
  -- eaten command (deep review, v4.7.321).
  if latch then S._skyUnsafe() end
  local evidence = S._gmcpFlying() or S.flightConfirmed or S.hoverSeenUpAt
  if evidence then
    send("land", false)
  elseif not (M.roomLava and M.roomLava()) then
    -- No evidence we ever left the ground: the fly may still be QUEUED behind balance. Kill it, or
    -- it lifts us after we have stopped tracking flight (deep review) -- and nothing would land us.
    sendNoted("cq all", "the compromised hover")
  end
  S.flying, S.flightConfirmed, S.flightUpAt, S.hoverSeenUpAt = nil, nil, nil, nil
  S.state = "idle"
  S.recoverStarted, S.recoverDiagnosed = nil, nil
  S._clearHold()
  -- BOTH holds. The hover's `_beginEscape` armed ESCAPE MODE as well as the recovery hold, and
  -- escape mode self-expires only at ESCAPE_MODE_MAX (12s) -- clearing just the recovery hold
  -- would leave attacks held for up to twelve more seconds while we are being hit. (Caught by the
  -- test that asks for a plain hand-back; a re-run escape below re-arms it if it moves us.)
  S.escapeOff()
  -- ONE EMERGENCY, ONE CLOCK (v4.7.314, applied here in review). Without this stamp the very next
  -- prompt's onVitals saw a 2s-old stamp, reset the retreat we are about to start (`cq all`), and
  -- re-ran the ladder from a clobbered anchor.
  S._lastEmergencyAt = now()
  local escaped = false
  if s.escape ~= false and (hpp() <= S.escapeLine() or S._dyingFast()) then
    escaped = S._beginEscape() and true or false -- grounded now; no route -> false -> we fight
  end
  local able, why2 = S._moveAble()
  if not escaped and S._stillUp() and not able and why2 ~= "no balance reading" then S._landHeld() end -- the LAND above waits for the FLY's balance
  S._decide(escaped and "retreat on foot" or "fight here", "<indian_red>hover compromised<reset> (" .. tostring(why) .. ")"
    .. (latch and " -- no flying this ripple" or "")
    .. (escaped and "; retreating on foot." or "; fighting instead of waiting."))
  return true
end

-- From the recovery tick: a compromised hover LANDS, so the tick is consumed and the settle window
-- opened -- the rule the cap-landing below already follows (v4.7.125: a landing settles, never
-- decides). Attacks do not wait on this: the hold is already released, and the basher's own loop is
-- prompt-driven, independent of the explorer tick.
function S._hoverCompromisedTick(why, latch)
  S._hoverCompromised(why, latch)
  if M.explore then M.explore.settling = true end
  if M._scheduleTick then M._scheduleTick() end
  return true
end

-- Three lines that each prove the hover premise false. Classified here, not in the trigger (a
-- guard inside a trigger is a guard the suite cannot see).
function S.onFlightTruth(lineText)
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return end
  if type(lineText) ~= "string" then return end
  local hovering = S.state == "recovering" and not S.recoverGround
  local flew = lineText:match("^(.+) flies up to your level from below")
  if flew and ataxiaBasher_sawFlyer then ataxiaBasher_sawFlyer(flew) end
  if lineText:find("flies up to your level from below", 1, true)
     or lineText:find("swoops down from the skies to land beside you", 1, true) then
    -- A FLYER LIVES ON THIS RIPPLE: nothing we do in the air is out of its reach.
    S._skyUnsafe()
    if hovering then
      return S._hoverCompromisedTick(lineText:find("swoops down", 1, true)
        and "knocked out of the sky" or "a flyer followed us up", true)
    end
    S.flightConfirmed = nil
    -- A KITE whose sky is not safe is just fighting with extra steps; end it properly (reset lands
    -- while `S.flying` is set). Clearing `S.flying` alone -- the first cut -- dropped the kite's
    -- MODE flag without landing us, and every `land` in this file keys on that flag (deep review).
    if S.flying and S.state ~= "idle" then S.reset("a flyer is on this ripple") end
  elseif lineText:find("You are not flying, my friend", 1, true) then
    -- The game's reply to OUR `land`. It corrects the physical belief and nothing else: it can be
    -- STALE (the reply to the cap's land arrived after a NEW hover began -- the death's 12:11:29
    -- sequence -- and the first cut killed that hover), and `S.flying` is the kite's MODE flag,
    -- not the physical state. The recovery tick judges the hover on its own evidence.
    S.flightConfirmed = nil
  end
end

-- "A tentacle shoots up from the ground, wraps itself around you, and drags you back
-- to earth." A denizen on THIS RIPPLE can pull us out of the air, which makes the
-- whole airborne branch of the escape ladder a liability: the recovery hover would
-- keep re-sending `fly` every tick (S.flying stays optimistically true until the
-- flight line confirms, and it never will), holding us attack-GATED at crash HP with
-- the denizens still on us. That is strictly worse than never having flown.
--
-- So: latch grounded for the rest of the ripple (S.onRipple clears it), correct the
-- flight state, and if a hover is in progress convert it to the grounded retreat
-- rather than leaving it to spin until RECOVER_MAX.
--
-- WHAT WAITS IN THE QUEUE GOES, AND THE SKY'S LIST IS NOT THE ROOM'S (v4.7.846). OURS, 2026-12-23 17:35:25 (ripple 54, an elite Quisalis
-- assassin): the hover's second `stand/fly` still waited, took the next balance, and we were dragged down again 0.7 s later; twice "the room
-- is clear -- healing here", because the list in hand was the empty one of the sky and the game sends no new one at a drag; the
-- one retreat was spent, so nothing left the room; two garrotes, 11,371 health. So: `cq all` (never in lava), one QL for the room's list, no
-- decision on the sky's list until it is in (S._skyList), and the drag itself opens the one retreat once (S._draggedBack): the hover never
-- took us out of the room. S._escapeNo is said when no way out was found, and then no emergency is stamped: the next prompt asks again.
local SKY_LIST_MAX, DRAG_OPEN = 1.5, 10
function S._skyList()
  local t = ataxiaTemp and ataxiaTemp.mnemSkyList
  if type(t) ~= "table" then return false end
  local listAt, age = tonumber(ataxiaTemp.denizensRoomAt), now() - t.at
  if age < 0 or age > SKY_LIST_MAX or (listAt and listAt > t.at) or (M.map and M.map.current) ~= t.room then
    ataxiaTemp.mnemSkyList = nil
    return false
  end
  return true
end
function S._draggedBack()
  local d = ataxiaTemp and ataxiaTemp.mnemDragged
  if type(d) ~= "table" or d.used or d.ripple ~= ((M.run and tonumber(M.run.ripple)) or 0) then return false end
  if d.room ~= (M.map and M.map.current) or now() - d.at > DRAG_OPEN or S._mayReturn() then return false end
  return true, "a tentacle pulled us out of the air, so the hover did not take us away"
end

function S.onDraggedDown()
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return end
  local wasHovering = (S.state == "recovering")
  S.flying = nil
  S.flightConfirmed = nil
  local blamed = S._blameDrag and S._blameDrag() -- 034; before the latch: a second drag is for good
  if not S.grounded then
    S.grounded = true
    S._decide("no flying this ripple", "<red>Dragged out of the air<reset> -- " .. (blamed and "no flying where one stands who stood below"
      or "no flying on this ripple") .. "; escapes go grounded.")
  end
  if wasHovering then
    -- We are on the ground, at low HP, gated. Release the hold and re-run the ladder,
    -- which now takes the retreat branch (or the shield fallback with no route).
    S.state = "idle"
    S._clearHold()
    S.escapeOff()               -- v4.7.321 review: release EVERY hold the hover armed
    S._pendingFree = nil
    S._stopMoveWatch("dragged down")
    ataxiaTemp = ataxiaTemp or {}
    local room, ripple, d = M.map and M.map.current, (M.run and tonumber(M.run.ripple)) or 0, ataxiaTemp.mnemDragged
    ataxiaTemp.mnemSkyList = { room = room, at = now() }
    if type(d) ~= "table" or d.ripple ~= ripple then ataxiaTemp.mnemDragged = { room = room, ripple = ripple, at = now() } end
    if not (M.roomLava and M.roomLava()) then sendNoted("cq all", "dragged down: a queued fly would take the next balance") end
    send("ql")
    if S._beginEscape() then
      S._lastEmergencyAt = now()  -- one emergency, one clock
    else
      S._decide("hold", "<indian_red>dragged down<reset> at " .. hpp() .. "% -- no way out now: " .. tostring(S._escapeNo or "no route out") .. ".", "escape")
      if M._scheduleTick then M._scheduleTick(0.25) end
    end
  else
    send("ql") -- who stands below: a drag brings no list, and the one in hand is the sky's (034 S._blameList)
  end
end

-- The game's own refusal of a fly under water (trigger 153). It outranks our affix bookkeeping: an underwater
-- ripple whose affix we do not know yet (or after a restart of Mudlet, when the affix set is empty) is caught here.
-- Sets the Deluge flag (`mnemDeluge`, per ripple: M.affixesOver clears it), so S._canFly refuses every later fly,
-- and a hover that waits on this fly becomes the grounded retreat at once (death 2026-12-17 09:48, ripple 46).
function S.onUnderwaterRefused()
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return end
  local first = not mnemDeluge
  mnemDeluge = true
  S.flying, S.flightConfirmed = nil, nil
  if first then
    S._decide("no flying this ripple", "<red>\"You cannot fly while under water.\"<reset> -- every room is underwater; escapes go grounded.")
  end
  if S.state == "recovering" and not S.recoverGround then
    return S._hoverCompromisedTick("under water", false)
  end
end

-- Fed by trigger 022_Flight_Lines: the last CONFIRMED physical airborne state.
-- Distinct from S.flying, the tactic's mode flag -- kiting keeps S.flying true
-- across the per-swing land/fly churn while this flag flaps with the actual game
-- lines. Consumed by the recovery hover's fly re-send, and by _hoverCompromised as
-- evidence we may be up (land) rather than never having left (cq all the queued fly).
-- v4.7.321: also stamps WHEN, so the hover can tell this takeoff from an earlier one.
function S.onFlightUp() S.flightConfirmed = true; S.flightUpAt = now() end
-- v4.7.531: the land line is stamped too, so the Magi kite (018) can tell its own landing from gmcp.
function S.onFlightDown() S.flightConfirmed = nil; S.flightDownAt = now() end

-- "You send a lash of fire to strike the icewall to the <dir>, and it quickly
-- melts." (trigger 026): a melt LANDED in this room -- ours or a manual one;
-- either way the wall here is gone, so the memory clears (this is the only
-- non-boundary clear: the melt branch above re-sends until this confirms).
-- ONE WALL, TWO ROOMS (2026-12-21). The same wall is noted in the room behind it when we stood there and read
-- its icewall line (highlighting/001), and the melt cleared this room only: we stepped through and melted nothing
-- up to 4 times (10:38:41 to 10:38:49, "Nothing can be seen here by that name."), and escapes there believed in it.
-- So the far note goes too, but only when it names the door that leads back to us: another wall of that room
-- stays known. `dir` is the direction of the game's line; without it, the direction we had noted.
-- The near note has the same guard: a room can have two icewalls, and the one on the other door still stands.
-- A note with no direction (`true`), or a line with none, clears as before.
function S.onWallMelted(dir)
  local cur = M.map and M.map.current
  S._forgetWall(cur, M.map and M.map.normDir and M.map.normDir(dir or (cur and S.wallRaised and S.wallRaised[cur])))
  -- Release the melt hold -- but never a hold that belongs to a live tactic
  -- (a manual melt mid-pull must not expose the queued chain to a wipe).
  if S.state == "idle" then S._clearHold() end
end

-- THE ROOM'S LIST OUTRANKS OUR NOTE OF A WALL (T123, 2026-12-24). The note is written when we ORDER the wall: 7 of 34 such orders never raised one (OURS,
-- the raw records of 2026-12-21 to 12-24), and a note once outlived a melt from the other side. It then stood for the ripple: LEVI melted nothing for 4.6 to
-- 6.2 s (5 of 18 melts), leapt where a step would do, and shut a door to an escape. The game lists "a large wall of ice" for each icewall in our room, so
-- with none in the List the note goes, in two cases only:
--   an EARLIER VISIT wrote it (this visit's own order may still wait in the queue, and its wall is not up yet; so may the order in a hit and run's
--   entry, which is written next door, before we are in), or
--   the last icewall of this room has GONE since it was written (melted by somebody, or its time was over).
-- Not under dementia: the room's key is our own reckoning then. No List of this room, no answer: the note stays. Nor before the Room.Info after the
-- List: a takeoff's empty List comes 2 ms before the name that says it is the sky's. True when it forgot one.
function S._wallNoteCheck()
  local T, MAP = ataxiaTemp, M.map
  local cur = MAP and MAP.current
  if not (cur and S.wallRaised and S.wallRaised[cur]) or type(T) ~= "table" or T.icewallsHere ~= 0 then return false end
  if MAP.drActive and MAP.drActive() then return false end
  if ataxia_roomListClaim then pcall(ataxia_roomListClaim) end
  local num = gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num
  if num == nil or T.denizensRoom ~= num or cur ~= num then return false end
  if (tonumber(T.mnemRoomInfoAt) or 0) < (tonumber(T.icewallsAt) or math.huge) then return false end
  local noted = math.max(tonumber(S.wallNotedAt and S.wallNotedAt[cur]) or 0, tonumber(S.wallSeenAt and S.wallSeenAt[cur]) or 0)
  local came, gone = tonumber(T.mnemRoomEnteredAt), tonumber(T.icewallGoneAt)
  local hr = S._hitRun
  local entry = S.state == "pulling" and cur == S.swarmRoom and type(hr) == "table" and hr.inHit and noted >= (tonumber(hr.inHitAt) or math.huge)
  if not ((came and T.mnemRoomNum == num and noted < came and not entry) or (gone and gone >= noted)) then return false end
  local dir, melting = S.wallRaised[cur], S._meltRoom == cur
  S._forgetWall(cur, MAP.normDir and MAP.normDir(dir))
  if melting and S.state == "idle" then S._clearHold() end
  S._decide("forget the wall", "<grey>no icewall stands in this room: our note of one to the " .. tostring(dir == true and "?" or dir) .. " goes.")
  return true
end

-- AN ORDER WITHOUT THE GAME'S LINE RAISED NO WALL (2026-12-24, three reviews of T123). `cq all` and a new `lvmove` take the step out that still waits, with its
-- `point`, and the note stood: with Maklak's Promise an escape under Prey leapt with nothing behind it, and a lost entry went in again as two leaps.
-- So the note goes with its order, asked by whatever is about to send in its place, and before the way back in is chosen. A live S.wallOrder says that no line
-- has shown the wall: S.onIcewall ends it (28 of 28 walls that rose printed it, OURS), and the room's own icewall line stamps S.wallSeenAt. "Running queued ... LVMOVE"
-- proves nothing: stupidity or a stun can eat the `point` behind it, and a hit in front of it can still hold it for our balance.
-- The wall can have risen in the packet that we read now, for our vitals come before its text. So the drop is remembered for 3 s, and the icewall's line
-- then puts the note back and the move right (S.onIcewall), as after S._dropPullWall. True when a note went.
function S._forgetUnraised()
  local sr = S.swarmRoom
  if not S._unorderWall() then return false end
  ataxiaTemp.mnemWallDropped = { room = sr, at = now() }
  return true
end

-- The order of a wall for the swarm room is off: its note goes, unless the game has shown that wall, or the note is of another wall. True when a note went.
function S._unorderWall()
  local o, sr = S.wallOrder, S.swarmRoom
  if type(o) ~= "table" or sr == nil or o.room ~= sr then return false end
  local only = S._wallOnlyOrdered(sr)
  S.wallOrder = nil
  if not only then return false end
  S.wallRaised[sr] = nil
  if S.wallNotedAt then S.wallNotedAt[sr] = nil end
  return true
end

-- The note of the wall behind the door `long` of our room `cur` goes, on both sides, with the count of its melts.
function S._forgetWall(cur, long)
  local far = long and exitDest(long)
  local farWall = far and S.wallRaised and S.wallRaised[far]
  if farWall and M.map.OPPOSITE and M.map.OPPOSITE[long] == M.map.normDir(farWall) then
    S.wallRaised[far] = nil
    if S.wallNotedAt then S.wallNotedAt[far] = nil end
    if S._meltGaveUp then S._meltGaveUp[far] = nil end
    if S.wallSeenAt then S.wallSeenAt[far] = nil end
  end
  local nearWall = cur and S.wallRaised and M.map.normDir and M.map.normDir(S.wallRaised[cur])
  if cur and not (long and nearWall and nearWall ~= long) then
    if S.wallRaised then S.wallRaised[cur] = nil end
    if S.wallNotedAt then S.wallNotedAt[cur] = nil end
    if S._meltGaveUp then S._meltGaveUp[cur] = nil end
    if S.wallSeenAt then S.wallSeenAt[cur] = nil end
  end
  S._meltRoom, S._meltTries = nil, nil
end

-- Single teardown. Ripple boundaries are covered by the boon screen (every ripple
-- ends there) + run start; death/leave-tower via _exploreStop; reloads via
-- sysLoadEvent; manual `bash` toggle via the "basher disabled" event.
function S.reset(reason)
  local wasActive = S.state ~= "idle"
  if S._skyEnd then S._skyEnd() end -- 034; before S._stopMoveWatch, for it asks whether the step was lost
  -- The hand recovery's clock goes with the tactic (2026-12-14, Gemini review): a stale tick must not act
  -- on the next recovery.
  if ataxiaTemp and ataxiaTemp.handRecoverT then pcall(killTimer, ataxiaTemp.handRecoverT); ataxiaTemp.handRecoverT = nil end
  -- THE PLAYER'S ESCAPE ENDS WITH THE TACTIC (2026-12-04 review). A death, the boon screen, the tower
  -- left, a new ripple, the basher off, another escape (a panic tumble, Seclusion, the low-HP ladder):
  -- the order lived on for OUT_MAX (180) s, and its "heal, then back in" walked into a room of a fight
  -- that was over. Its own reset (S._outLeave, outOwnReset) keeps it.
  if not outOwnReset then S.outForget("the swarm reset (" .. tostring(reason or "no reason given") .. ")") end
  -- The Magi kite (v4.7.530) ends with every swarm teardown: a ripple, the boon screen, a death,
  -- the tower left, the basher off. Not the kite's own reset at its start: no kite runs yet then.
  if M.magiKite and M.magiKite.active and M.magiKite.active() then
    pcall(M.magiKite.stop, "swarm reset" .. (reason and (": " .. reason) or ""))
  end
  if S._pullFallbackT then pcall(killTimer, S._pullFallbackT); S._pullFallbackT = nil end
  if S._againT then pcall(killTimer, S._againT); S._againT = nil end
  S._clearFunnelTimer()
  S._clearHold()
  ataxiaTemp.swarmPullDir = nil
  local wasFlying = S.flying
  S.flying, S.flightConfirmed = nil, nil
  -- NEVER FLUSH THE QUEUE WHILE WE ARE STANDING IN LAVA (v4.7.264).
  --
  -- `cq all` is correct for its usual reason -- a queued pull chain must not fire into the next
  -- context -- but `M.onLava` queues the ESCAPE, and every caller of this function can land while
  -- we are burning: the boon screen (onBoonScreen resets unconditionally), a ripple change, the
  -- basher being toggled. Flushing there destroys the one command keeping us alive, and
  -- `escapeOff()` below then un-mutes the basher, whose next `queue addclearfull` wipes the
  -- re-send as well.
  --
  -- Bounded, not fatal -- onLava re-sends on the next struggle tick -- but a tick is 5,890
  -- UNBLOCKABLE (35% of the pool), and three of them is a death. Skipping the flush costs at worst
  -- a stale pull chain firing once; keeping it can cost the character.
  local burning = M.roomLava and M.roomLava()
  if wasActive then
    if burning then
      S._echo("<indian_red>reset held<reset> -- standing in lava, not flushing the queue"
        .. (reason and (" (" .. reason .. ")") or "") .. ".")
    else
      S._forgetUnraised()
      sendNoted("cq all", "the swarm reset")
      S._echo("<grey>reset" .. (reason and (" (" .. reason .. ")") or "") .. ".")
    end
  end
  -- Never carry flight into a boon screen, a wade or the next context. BELOW the `cq all` (v4.7.854): without balance the game queues the LAND, and the clear deleted it.
  if wasFlying then send("land") end
  S.state = "idle"
  S.mode, S.newWall = nil, nil
  S._hitRun, S._hitRunLeaving = nil, nil -- 2026-12-01: a hit-and-run cycle belongs to the tactic
  -- Same reasoning: escapeOff un-mutes the attack dispatcher, and the very next round's
  -- `queue addclearfull` would wipe the lava escape. Lava owns the hold until we are out of it.
  if not burning then S.escapeOff() end -- v4.7.243: the tactic is over either way (a NEW escape re-arms it)
  S.recoverGround = nil
  S.recoverDiagnosed = nil
  S.recoverTarget = nil -- v4.7.370
  S._rp = nil           -- v4.7.389: the recovery watch
  S._pendingFree = nil  -- v4.7.370: the tactic that owned the refused move is gone
  S._tumbleLeft = nil   -- 2026-12-21: and its last tumble (S._tumbleWaits)
  S._escaping = nil     -- v4.7.378
  S.hoverSeenUpAt = nil -- v4.7.321: per-hover evidence
  S._pullRetries = nil
  S._stopMoveWatch("reset") -- v4.7.515: the watch belongs to the tactic
  if S.onTumbleDone then S.onTumbleDone() end
  S.swarmRoom, S.funnelRoom, S.funnelAt = nil, nil, nil
  S.backShort, S.backLong, S.fwdShort = nil, nil, nil
  S.peakFollowers, S.announcedFollow = nil, nil
  -- The jump ledger belongs to the tactic that wrote it (v4.7.351, deep review). A refusal that
  -- arrives after the tactic was abandoned must not re-send a move nobody still wants.
  if ataxiaTemp then ataxiaTemp.lastJump = nil end
end

-- Fresh ripple / sweep (re)start: new pull budgets. Called both at GENUINE ripple
-- boundaries (GO resume, ripple line) and on a mid-ripple `mnem explore on`
-- restart -- budgets refresh either way, but WALLS ARE PHYSICAL: wipe the wall
-- memory only when the layout actually changed (review catch: a mid-ripple
-- restart wiped `wallRaised` while the wall still stood, so it could never be
-- melted and the sweep walked into it). If the ripple counter is stale the wipe
-- is skipped -- safe: stale memory degrades to leap-only escapes and a bounded
-- melt whiff, both harmless.
function S.onRipple()
  S.pulls = {}
  S.noTactics, S._spentAgain = {}, {}
  S.entrySnap = {}
  -- v4.7.370: a new ripple is a new swarm and new floors
  S.icyRooms = {}
  S.pursuedAt, S._retreat, S._fled, S._said = nil, nil, nil, nil
  S.retreatSpentAt = nil -- v4.7.482
  S._lockRetreats, S._lockReturn, S._lockLeaving = {}, nil, nil -- 2026-12-01: the lock retreat's bound
  -- 2026-12-07: the escape bound's stalled returns. KEPT when the ripple did not change (Opus review, 2026-12-14):
  -- `mnem explore on` mid-ripple runs this, and it wiped the marks of the rooms our escapes left alive. The
  -- marks and the stalled returns are this ripple's facts; only the arrival clock starts again.
  if ataxiaTemp then
    local EB = ataxiaTemp.escapeBound
    local rip = (M.run and tonumber(M.run.ripple)) or 0
    if type(EB) == "table" and EB.ripple == rip and type(EB.rooms) == "table" then
      EB.curRoom, EB.curSince = nil, nil
    else
      ataxiaTemp.escapeBound = nil
    end
    ataxiaTemp.mnemSpentRipple = nil -- the latch's ripple goes with the latch (cleared above)
    ataxiaTemp.mnemLow = nil
  end
  S.grounded = nil -- the denizen that dragged us down is left behind with its ripple
  S._flyNotTook = nil -- v4.7.848: a room id can come back in the next ripple
  if ataxiaTemp then
    ataxiaTemp.swarmLegRefusedAt, ataxiaTemp.swarmHamRefused = nil, nil
  end
  local ripple = (M.run and tonumber(M.run.ripple)) or 0
  if S._wallsRipple ~= ripple then
    S.wallRaised = {}
    S._meltGaveUp, S.wallSeenAt, S.wallNotedAt, S.wallOrder = {}, {}, {}, nil
    S._wallsRipple = ripple
  end
  S.reset("new ripple")
end

-- ---------------------------------------------------------------------------
-- Sleuth recon (fullsense)
-- ---------------------------------------------------------------------------

-- Capture a fullsense block raw. Format is being learned from live logs -- until
-- the parser lands, the value is the echo + the stored lines (mnem swarm status).
function S.sense(why)
  if not (M._captureLines and send) then return end
  send("fullsense")
  -- BOUNDED (v4.7.433). The capture ends on SENSE_TIMEOUT of silence, and a fight is never
  -- silent: a live GO recon took 2659 lines of combat. S.recon lives under the SAVED `ataxia`
  -- namespace, so every one of them went to disk on every save. A fullsense answer is one short
  -- block; stop at SENSE_MAX_LINES or SENSE_MAX_TIME, whichever comes first.
  local started, count = now(), 0
  M._captureLines({
    timeout = SENSE_TIMEOUT,
    onLine = function()
      count = count + 1
      if count > S.SENSE_MAX_LINES or (now() - started) > S.SENSE_MAX_TIME then return "stop" end
    end,
    onDone = function(lines)
      S.recon = { at = now(), ripple = (M.run and M.run.ripple) or 0, lines = lines }
      S._echo("fullsense captured <cyan>" .. #lines .. "<reset> raw line(s)"
        .. (why and (" (" .. why .. ")") or "") .. " -- stored unparsed (the parser learns from your logs).")
    end,
  })
end

-- ---------------------------------------------------------------------------
-- Bloodscent recon ("You sense out your prey upon entering a ripple.")
-- The boon prints, unprompted on every ripple entry:
--   You sense out the location of your prey...
--   You sense a shadowy basilisk (#371988) at Beneath an ancient tree.
--   ... (one row per denizen in the ripple)
-- Trigger 028 feeds the rows here; a short quiet-window commits the batch into
-- S.recon as PARSED data ({name,id,room} + per-room counts) -- the format the
-- Sleuth raw capture was waiting on. Self-gated on the tower (the "You sense"
-- shape could exist elsewhere).
-- ---------------------------------------------------------------------------
function S.onSenseStart()
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return end
  S._senseRows = {}
end

function S.onSenseRow(name, id, room)
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return end
  S._senseRows = S._senseRows or {}
  S._senseRows[#S._senseRows + 1] = { name = name, id = tostring(id), room = room }
  if S._senseT then pcall(killTimer, S._senseT) end
  S._senseT = tempTimer(1.5, function()
    S._senseT = nil
    S._senseCommit()
  end)
end

-- Commit the batch (quiet window elapsed). Pure aside from the echo; unit-tested.
function S._senseCommit()
  local rows = S._senseRows
  S._senseRows = nil
  if not rows or #rows == 0 then return end
  local byRoom, order, greaters = {}, {}, {}
  for _, r in ipairs(rows) do
    if not byRoom[r.room] then byRoom[r.room] = 0; order[#order + 1] = r.room end
    byRoom[r.room] = byRoom[r.room] + 1
    if S._isGreater(r.name) then greaters[r.room] = (greaters[r.room] or 0) + 1 end
  end
  S.recon = {
    at = now(),
    ripple = (M.run and M.run.ripple) or 0,
    mobs = rows, byRoom = byRoom, rooms = order, greaters = greaters,
  }
  local thr = S.threshold()
  local hot = {}
  for _, room in ipairs(order) do
    if (greaters[room] or 0) >= 2 then
      hot[#hot + 1] = room .. " (" .. greaters[room] .. " greaters)"
    elseif byRoom[room] >= thr then
      hot[#hot + 1] = room .. " (" .. byRoom[room] .. ")"
    end
  end
  S._echo("recon: <yellow>" .. #rows .. "<reset> denizens across <yellow>" .. #order
    .. "<reset> rooms" .. (#hot > 0
      and (" -- <indian_red>crowded:<reset> " .. table.concat(hot, ", "))
      or " -- <green>no crowded rooms<reset>") .. ".")
end

-- GO = a new wave. With the Sleuth boon up, recon the ripple before the sweep gets deep.
-- Delayed past the GO burst: onGo's `wade status` (whose effects block runs its own
-- _captureLines) and the explorer's `look` must finish first -- a concurrent capture
-- force-finishes ours and recon would store the wade-status block labeled as fullsense.
-- Returns whether a recon was scheduled (pure gating -- unit-tested).
function S.onGo()
  if not (mnemSleuth and S._cfg().enabled) then return false end
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return false end
  tempTimer(SENSE_DELAY, function() S.sense("Sleuth, on GO") end)
  return true
end

function S.status()
  local s = S._cfg()
  local thr = S.threshold()
  M.echo("<gold>[swarm]<reset> " .. (s.enabled and "<green>ON" or "<grey>off")
    .. "<reset> state=" .. tostring(S.state) .. (S.mode and ("/" .. S.mode) or "")
    .. (S.flying and " <cyan>FLYING<reset>" or "")
    .. " threshold=" .. tostring(thr)
    .. (s.deepAt and (" (deep: >=r" .. tostring(s.deepAt) .. " -> " .. tostring(s.deepThreshold) .. ")") or "")
    .. " icewall=" .. tostring(s.icewall) .. ((s.icewall and not S._icewallOn()) and (s.leap == false and "(needs leap)" or "(no Bracers of Frost)") or "")
    .. (s.leap == false and " leap=off(tumble)" or "") .. (s.fly == false and " fly=off" or "") .. (s.sky == false and " sky=off" or "") .. " kite=" .. tostring(s.kite)
    .. " panic=" .. tostring(s.panic) .. "@" .. tostring(s.panicAt) .. "%"
    .. ((tonumber(s.panicHp) or 0) > 0 and ("/" .. tostring(s.panicHp) .. "hp") or "")
    .. " escape=" .. tostring(s.escape) .. "@" .. tostring(s.escapeAt) .. "%->" .. tostring(s.recoverAt) .. "%"
    .. " hitrun=" .. ((s.hitRun == false) and "off" or ("r" .. tostring(s.hitRunFrom) .. "+/" .. tostring(s.hitRunHit)
      .. "|" .. S._hitRunRateBar() .. "%/" .. HIT_RUN_RATE_WINDOW .. "s" -- 2026-12-04: the room rate
      .. "|" .. ((S._hitRunCountBar() > 0) and (S._hitRunCountBar() .. "+@r" .. tostring(S.hitRunCountFrom())) or "count off") -- 2026-12-14
      .. (S._hitRun and " (cycling)" or "")))
    .. ((ataxiaTemp and ataxiaTemp.mnemHitRunForce) and " <indian_red>HIT AND RUN pressed<reset>" or "")
    .. ((ataxiaTemp and ataxiaTemp.mnemOut) and (" <indian_red>ESCAPE " .. tostring(ataxiaTemp.mnemOut.stage) .. "<reset>") or "")
    .. " greater=" .. ((s.greater == false) and "off" or ("on(" .. S._greaterCount() .. " here"
      .. ((type(s.greaterExtra) == "table" and #s.greaterExtra > 0) and (", +" .. table.concat(s.greaterExtra, "/")) or "")
      .. ")"))
    .. " hold=" .. tostring(ataxiaTemp.swarmHold or false)
    .. " recon=" .. (S.recon and (
      (S.recon.mobs and (#S.recon.mobs .. " mobs/" .. #(S.recon.rooms or {}) .. " rooms")
        or (#(S.recon.lines or {}) .. " raw lines"))
      .. " @r" .. tostring(S.recon.ripple)) or "none"))
end

-- Every prompt: the emergency escape/panic check (see S.onVitals). Cheap fast paths
-- out; guarded by _enabled so it is inert outside an exploring tower run.
-- 2026-12-07 review (SD2): the four handler ids below are on ataxiaTemp, not on S. S is saved, and the
-- load's merge put an earlier session's id on S._vitalsH and the others; a re-run of this script then
-- killed that stale id (it can be another script's handler) and left the live one, so S.onVitals ran
-- twice. The old S fields are cleared, never killed (the ids they hold are not ours). Run here, at load,
-- before the save is merged: a save may still carry the fields, and nothing reads them.
ataxiaTemp = ataxiaTemp or {}
S._vitalsH, S._roomH, S._bashOffH, S._loadH = nil, nil, nil, nil
if ataxiaTemp.mnemSwarmVitalsH then pcall(killAnonymousEventHandler, ataxiaTemp.mnemSwarmVitalsH) end
ataxiaTemp.mnemSwarmVitalsH = registerAnonymousEventHandler("gmcp.Char.Vitals", function() pcall(S.onVitals) end)
-- A leg affliction that GMCP removes (2026-12-14, S.onLegAffRemoved). After 004's own handler (it loads first), so the
-- affliction table is already without it.
if ataxiaTemp.mnemSwarmLegH then pcall(killAnonymousEventHandler, ataxiaTemp.mnemSwarmLegH) end
ataxiaTemp.mnemSwarmLegH = registerAnonymousEventHandler("gmcp.Char.Afflictions.Remove", function()
  local r = gmcp and gmcp.Char and gmcp.Char.Afflictions and gmcp.Char.Afflictions.Remove
  if type(r) == "table" then pcall(S.onLegAffRemoved, r[1]) end
end)

-- Escape mode ends when the room number CHANGES -- the only real evidence we got out. Not
-- gated on the explorer being on, unlike 008's own gmcp.Room handler: escape mode can be armed
-- by a manual `mnem swarm` tactic too, and a flag that mutes the basher must never depend on a
-- second subsystem still running to be released. (S.escapeOn's timer is the other backstop.)
if ataxiaTemp.mnemSwarmRoomH then pcall(killAnonymousEventHandler, ataxiaTemp.mnemSwarmRoomH) end
ataxiaTemp.mnemSwarmRoomH = registerAnonymousEventHandler("gmcp.Room", function()
  pcall(S.escapeCheckRoom)
  pcall(S._hitRunArrived) -- 2026-12-01: in, hit, out -- after escapeCheckRoom ends the next door's escape mode
  pcall(S._noteAirborne) -- v4.7.321: a hover's takeoff, noted when it happens (see _noteAirborne)
  if S._landHolds() and not S._gmcpFlying() then pcall(S._clearHold) end
  -- 2026-12-07: the escape bound reads a target's health only after this. On the prefix event on purpose
  -- (triggers review E1): it stamps only when the room number or the flying flag changes, so the other
  -- gmcp.Room.* events change nothing, and a flight change need not come with a new Room.Info.
  pcall(S._noteRoomArrival)
  pcall(S._leftAliveWatch) -- 2026-12-14: the escape that left a room alive has landed
end)

-- 2026-12-07: when the game sends our target's health (the escape bound's fresh reading, S._readingFresh).
-- The exact event, as the limb counter window registers it (levi_scripts/windows/001). The id on
-- ataxiaTemp (2026-12-07 review, S6): S is saved, and the load's merge would put an earlier session's id
-- there, which a reload then killed (another script's handler). S._targetInfoH is CLEARED, never killed
-- (the clear runs at load, before the save is merged, so a save may still carry the field; nothing reads it).
S._targetInfoH = nil
if ataxiaTemp.mnemTargetInfoH then pcall(killAnonymousEventHandler, ataxiaTemp.mnemTargetInfoH) end
ataxiaTemp.mnemTargetInfoH = registerAnonymousEventHandler("gmcp.IRE.Target.Info", function() pcall(S._noteTargetInfo) end)

-- Manual `bash` toggle mid-tactic: the basher going away invalidates everything.
if ataxiaTemp.mnemSwarmBashOffH then pcall(killAnonymousEventHandler, ataxiaTemp.mnemSwarmBashOffH) end
ataxiaTemp.mnemSwarmBashOffH = registerAnonymousEventHandler("basher disabled", function()
  if S.state ~= "idle" then S.reset("basher disabled") end
  S._stopMoveWatch("basher disabled") -- v4.7.515: also when the tactic was already idle
end)

-- Reload: timers are gone; state must not survive half-alive.
if ataxiaTemp.mnemSwarmLoadH then pcall(killAnonymousEventHandler, ataxiaTemp.mnemSwarmLoadH) end
ataxiaTemp.mnemSwarmLoadH = registerAnonymousEventHandler("sysLoadEvent", function()
  S.state = "idle"
  -- Review 2026-12-07: the saved file merges back on this event, after the clear at load (line 143), so a cycle of the last
  -- session came back and the side panel said "HIT AND RUN" for the rest of the session.
  S._hitRun, S._hitRunLeaving = nil, nil
  S._endWallOrder()
  S.flying, S.flightConfirmed = nil, nil -- 2026-12-24: the flight of the last session, as at the load above
  S.pulls, S.noTactics, S._spentAgain = {}, {}, {}
  S._restoreRetreat() -- v4.7.482: `ataxia` is saved, and a stale latch would outlive the fight
  ataxiaTemp.swarmHold = nil
  ataxiaTemp.swarmPullDir = nil
  ataxiaTemp.tumbleDir, ataxiaTemp.tumbleFrom, ataxiaTemp.tumbleTries = nil, nil, nil
  S.escapeOff() -- v4.7.243: both locks are timer-backed, and the timers did not survive
end)
