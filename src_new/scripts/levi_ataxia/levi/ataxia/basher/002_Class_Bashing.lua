--[[mudlet
type: script
name: Class Bashing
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

--[[mudlet
type: script
name: Class Bashing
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

-- THE DECISION LOG for the class rounds below (misc_scripts/034, docs/plans/decision-log.md Stage 3).
-- `wSkip` records a choice that was looked at and not taken; `wNil` does that and returns nil, for a
-- helper whose refusal is `return nil`. Both are a no-op with no frame open or the log off, and the
-- reason is a string.format pattern formatted only while recording. They never change a return.
local function wSkip(name, why, ...)
  local W = ataxiaWhy
  if W then W.skip(name, why, ...) end
end
local function wNil(name, why, ...)
  local W = ataxiaWhy
  if W then W.skip(name, why, ...) end
  return nil
end
-- Every attack of ours on the whole room asks for him right behind its boon (the list: .claude/projects/basher/05-safety-systems.md, "No attack on the whole room").
local GUEST_HERE = "Ironbeard is our guest: it hits the whole room, and he strikes back" -- ataxiaTemp.giftGiver, update_stuff/003
local function wStr(name, why, ...)
  local W = ataxiaWhy
  if W then W.skip(name, why, ...) end
  return ""
end
local function riderList(r)
  return r and (#r > 0 and table.concat(r, ", ") or "none") or ""
end
local function wFalse(name, why, ...)
  local W = ataxiaWhy
  if W then W.skip(name, why, ...) end
  return false
end
-- A CLASS RIDER WAITS FOR A PULL'S STEP OUT (2026-12-01; basher/001 ataxiaBasher_classRiderHeld).
-- Every rider below that costs equilibrium (or balance) in front of, or behind, a class's swing asks
-- this BEFORE its helper is called (a helper stamps its hold when it picks): true means the escape
-- owns the equilibrium, the rider stands down, and a skip names each rider and the reason. The swing
-- itself is unchanged. Riders that cost neither (pet orders, battlerage, a boosted distortion) and
-- abilities that ARE the round do not ask. Every gated site: .claude/projects/basher/README.md,
-- "Rider rounds".
local function riderHeld(...)
  local why = ataxiaBasher_classRiderHeld and ataxiaBasher_classRiderHeld()
  if not why then return false end
  for i = 1, select("#", ...) do
    wSkip(select(i, ...), "held: %s (a pull's step out rides the swing)", why)
  end
  return true
end

-- Would `secs` more among these `kinds` bring us under the escape line? A denizen with no record is not harmless: S.hitMayCost counts it as nothing, so it is asked again with the usual denizen of this ripple in its place
-- (mnemosyne/008 M._roomSum, the price of a room behind a door).
local function tooDear(kinds, secs)
  local M = ataxia.mnemosyne
  local S = M and M.swarm
  if not (S and S._knownRate and S.escapeLine) then return false end
  local hp = tonumber(ataxiaBasher_safeHp and ataxiaBasher_safeHp() or ataxia.vitals.hp)
  local max = tonumber(ataxia.vitals.maxhp) or 0
  if type(kinds) ~= "table" or not hp or max <= 0 or (ataxia_healthHidden and ataxia_healthHidden()) then return true end
  local sum = M._roomSum and M._roomSum(kinds) -- % of our health in 10 s
  return hp * 100 / max - (sum and sum / 10 or S._knownRate(kinds)) * secs <= S.escapeLine()
end

-- AN ATTACK ON THE WHOLE ROOM IN FRONT OF A STEP OUT (q37, 2026-12-24): the step waits for its balance, among all of them. So with a step out behind the
-- round it goes only when those seconds leave us above the escape line (mnemosyne/009 S.hitMayCost, the rule of the room riders in basher/001
-- ataxiaBasher_pullHitRider). Nil: it may go; else why not.
local ARC_SECS, TYRANNY_SECS = 4.4, 3 -- OURS (kb/raw/logs/ours/2026-11-06_120238_Aegoth.log, twice) and BASE (kb/raw/abadmin/oppression_tyranny_2831.txt)
local function tooLongForStepOut(secs)
  if not (ataxiaBasher_classRiderHeld and ataxiaBasher_classRiderHeld()) then return nil end
  local S = ataxia.mnemosyne and ataxia.mnemosyne.swarm
  if not (S and S.hitMayCost) or (S.hitMayCost(secs) and not (S._kindsHere and tooDear(S._kindsHere(), secs))) then return nil end
  return string.format("a step out waits for its %.1f s of balance, and who stands here would bring us under the escape line by then", secs)
end

-- Is our "eq" or "bal" up? true, false, or nil when GMCP has not said.
local function channelUp(name)
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals
  if v and v[name] ~= nil then return tostring(v[name]) == "1" end
  local av = ataxia and ataxia.vitals
  if av and av[name] ~= nil then return av[name] == true end
  return nil
end

-- A ONE-SHOT PIECE IS REPLAYED BEFORE ITS LOCKOUT HOLDS IT (v4.7.809). Off balance the game refuses a
-- piece and holds it, and the next rebuild's `queue addclearfull` deletes what it holds. A piece that was
-- stamped at the first build and left out of the second never ran, and its lockout kept it away.
--
--   at      the stamp of the first try; the lockout still counts from it
--   hold    the lockout in seconds
--   channel what the piece spends, "eq" or "bal": once up and then down, the piece ran
--   window  how long it is replayed (default REPLAY_WINDOW)
--
-- Returns whether the piece goes in this round, and the stamp to keep. The caller asks only while the
-- piece is still wanted (its defence is down), so the defence ends a replay too. A stamp that another
-- place wrote (a confirm line) is not ours to replay. With the channel unknown the landing cannot be
-- seen, so nothing is replayed. NOT for a piece that runs off balance (SHIN AUGMENT): it would run again
-- at each rebuild.
--
-- TWO ENDS MORE (the review of v4.7.809):
--   * A ROUND WENT WITHOUT IT (piecesLeftOut): a RESTORE, a mindseye, a higher rider of the same class, health over the line for a moment.
--     That round deleted the held piece, and the balance that falls next is the other round's. So the piece did not run: it is due again as
--     a new one. ONE rule for each class: after a build, each open try that pieceDue did not put in that round was left out.
--   * THE GAME ANSWERED: built with both balances up and nothing in the way, and what it spends is still up 1 s later. It was refused
--     (ENACT WRATH inside its own 3 minutes), so it is not sent again and the riders behind it go.
-- `once` (the last argument): a second one is a real loss and nothing else stops it (the priestess card). Then it is due again only when we
-- saw its balance up and not spent; a balance that came back and went between two builds is not seen.
--
-- ANOTHER ORDER TOOK THE EQUILIBRIUM (v4.7.859). SATIATION (misc_scripts/022) and a DIAGNOSE go beside the round. When the game runs one of them first, the
-- equilibrium that falls is not the piece's: read as "it ran", the piece was left out of the next rebuild and stayed away for its lockout (6 s for Spirit
-- Rend and the Kai choke, 2 minutes for a Psion's ENACT WRATH). The game's own line of that order calls ataxiaBasher_eqTaken, and a COUNT says whether the
-- piece can have run before: it spends the equilibrium, so then the equilibrium came back once more than the piece had to wait for (`waits`). Not a time
-- since our last look: while a DIAGNOSE is on its way no round is built for up to 4 s. GMCP tells the fall some ms BEFORE the line (kb/mechanics/
-- balance-and-queueing.md), and a round can be built in between, so a piece that "ran" stays in the table (`ended`) and the line takes that back.
-- NOT SEEN: a piece built with the equilibrium down that ran at a return which GMCP did not show. It goes once more; what stops it is its defence, its
-- confirm line or the game's own cooldown (a Psion's wrath: one refused command).
-- A drawn card needs none of this: it has a round of its own, and the two that go beside the round (basher/010) cost no balance.
local REPLAY_WINDOW, ANSWER_SECS = 4, 1
local PIECE_BLOCKERS = { "prone", "paralysis", "webbed", "bound", "transfixed", "impaled", "stun", "stunned", "unconscious", "sleeping" }
local function pieceFree()
  if not (channelUp("eq") and channelUp("bal")) then return false end
  local a = ataxia and ataxia.afflictions or {}
  for _, k in ipairs(PIECE_BLOCKERS) do if a[k] then return false end end
  return true
end
-- How often our equilibrium has come back, and whether it is up. Told on each vitals reading, before a round is built (basher/024 ataxiaBasher_queueRested).
function ataxiaBasher_eqBacks()
  ataxiaTemp = ataxiaTemp or {}
  local T, up = ataxiaTemp, channelUp("eq")
  if up and T.eqWas == false then T.eqBacks = (T.eqBacks or 0) + 1 end
  if up == false and T.eqWas ~= false then T.eqFellAt = (getEpoch and getEpoch()) or os.time() end
  if up ~= nil then T.eqWas = up end
  return T.eqBacks or 0, up
end
-- The game's line of an order beside the round that spends equilibrium: it ran NOW. Each piece that cannot have run before it is due again.
-- The equilibrium has been down for longer than its own fall takes: it came back and was gone before GMCP said "up" (122 of 1,378 lines, OURS), one return more.
local OWN_FALL = 0.3
function ataxiaBasher_eqTaken()
  local n, up = ataxiaBasher_eqBacks()
  local T, nowT = ataxiaTemp, (getEpoch and getEpoch()) or os.time()
  local fell = tonumber(T.eqFellAt) or nowT
  if up == false and nowT - fell >= OWN_FALL then
    n = n + 1
    T.eqBacks, T.eqFellAt = n, nowT
  end
  for _, try in pairs(T.pieceTry or {}) do
    local refused = try.freeAt and fell - try.freeAt >= ANSWER_SECS -- THE GAME ANSWERED, above: also when no round asked in that second
    if try.waits and n <= try.waits and not refused then try.again = true end
  end
  if ataxiaBasher_dwAeonicNotMine then ataxiaBasher_dwAeonicNotMine(nowT) end -- a Depthswalker's cash-in keeps its own book
end
-- The count at which a piece built now runs: this one, or with the equilibrium down the next one. nil: another balance.
local function waitsFor(channel)
  if channel ~= "eq" then return nil end
  local n, up = ataxiaBasher_eqBacks()
  return up and n or n + 1
end
local function pieceDue(key, at, hold, channel, window, once)
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.pieceTry = ataxiaTemp.pieceTry or {}
  local tries, up = ataxiaTemp.pieceTry, channelUp(channel)
  local nowT = (getEpoch and getEpoch()) or os.time()
  at = tonumber(at) or 0
  local try = tries[key]
  if nowT - at >= hold or (try and try.at == at and try.again and up ~= nil) then
    tries[key] = { at = nowT, up = up, waits = waitsFor(channel), channel = channel, window = window or REPLAY_WINDOW, freeAt = pieceFree() and nowT or nil, once = once, rides = true }
    return true, nowT
  end
  if not try or try.ended or try.at ~= at or up == nil or nowT - at >= try.window then return false, at end
  if try.up and not up then
    try.ended = true -- it ran, unless the next line says that another order did
    return false, at
  end
  if up and try.freeAt and nowT - try.freeAt >= ANSWER_SECS then
    tries[key] = nil -- the game refused it
    return false, at
  end
  try.up, try.rides = up, true
  if not try.freeAt and pieceFree() then try.freeAt = nowT end
  return true, at
end

-- The open tries (built: those that do not ride the round just built) are not in the round that goes out now, and that round deletes what is
-- held. One whose balance fell before it ran. One built free runs or is refused at once, so its answer is still to come. Any other is due
-- again (pieceDue).
local function piecesLeftOut(built)
  local nowT = (getEpoch and getEpoch()) or os.time()
  for _, try in pairs(ataxiaTemp and ataxiaTemp.pieceTry or {}) do
    if not (built and try.rides) and not try.ended and nowT - try.at < try.window then
      if try.up and channelUp(try.channel) == false then try.ended = true
      elseif not try.freeAt and (try.up or not try.once) then try.again = true end
    end
    try.rides = nil
  end
end

-- The class's round was built (basher/001 ataxiaBasher_assembleAttack).
function ataxiaBasher_piecesNoteBuilt() piecesLeftOut(true) end

-- A line of ours went out (basher/001 ataxiaBasher_diagnoseNoteSent). The rounds that delete held commands and carry no class piece: all but
-- the attack round, which calls ataxiaBasher_piecesNoteBuilt (or this with no line: the Hunter's Avatar round, the round with both arms out).
function ataxiaBasher_piecesNoteSent(line, who)
  if line then
    if who == "the attack round" then return end
    local low = tostring(line):lower()
    if not (low:find("^%s*queue%s+addclearfull%f[%A]") or low:find("^%s*cq%s+all") or low:find("^%s*clearqueue%s+all")) then return end
  end
  piecesLeftOut()
end

-- The dragon round's rungs in order: the shielded ones first, then the unshielded chain.
local SUMMON_MANA = 300 -- BASE (kb/raw/abadmin/dragoncraft_summon_1543.txt)
local INCANT_MANA = 250 -- BASE (kb/raw/abadmin/dragoncraft_incantation_1568.txt)
local STORM_MANA = 400
local DRAGON_LADDER = { "raze (rage)", "shield blast", "replay", "breathstorm", "incantation (spark)",
  "tailsweep", "trample", "blast", "attack" }

-- The blast at `id` with its summons, and why not when they would take us under a corrupted priest's floor (then it comes without the last one).
-- Each SUMMON costs mana too (BASE 300, 2% of ours): there a blast whose summons do not fit is no round (gut, rend, jab or whip is), and a shield round
-- leaves out the one behind it (v4.7.849).
function ataxiaBasher_dragonBlastCmd(id)
  local sp, ele = ataxia.settings.separator, getDragonBreath()
  local cmd, summons = "blast " ..id, 0
  if ele and not (ataxia.defences and ataxia.defences.dragonbreath) then cmd, summons = "summon " ..ele.. sp ..cmd, 1 end
  if ele and not ataxiaBasher_towerBoon(dragonMightSycaerunax) then
    local may, noMana = ataxia_manaMaySpend((summons + 1) * SUMMON_MANA)
    if not may then return cmd, noMana end
    cmd = cmd.. sp .. "summon " ..ele
  elseif summons > 0 then
    local may, noMana = ataxia_manaMaySpend(SUMMON_MANA)
    if not may then return cmd, noMana end
  end
  return cmd
end
-- A PIECE OF A KEPT HIT (basher/001 ataxiaBasher_refreshHit), WITH THE BREATH AND THE MANA OF NOW (v4.7.849). The text was made at another moment: a shield
-- round without the summon behind it is `blast 9001` alone, and the next trips blasted with no breath, which the game refuses; and a `summon` of 80% mana went
-- out at 52%. So the blast brings its own summons, else it is GUT. Nil: no such piece; "" : nothing goes in its place. A kept BREATHSTORM too (v4.7.853):
-- 4.7.849 took the summon before it away, and each way in sent a storm without a breath.
function ataxiaBasher_dragonKept(piece, id)
  local ele = getDragonBreath and getDragonBreath()
  id = tonumber(id) or tonumber(piece:match("%d+"))
  if ele and piece == "summon " ..ele then return "" end
  local cmd, noMana
  if piece:find("^blast %d") then cmd, noMana = ataxiaBasher_dragonBlastCmd(id)
  elseif piece:find("^incantation %d") then
    local may, why = ataxia_manaMaySpend(INCANT_MANA)
    cmd, noMana = piece, not may and why or nil
  elseif piece == "breathstorm" then
    local down = ele and not (ataxia.defences and ataxia.defences.dragonbreath)
    local may, why = ataxia_manaMaySpend(STORM_MANA + (down and SUMMON_MANA or 0))
    cmd, noMana = down and ("summon " ..ele.. ataxia.settings.separator ..piece) or piece, not may and why or nil
  end
  if noMana then return id and "gut " ..id or "", noMana end
  return cmd
end

function ataxiaBasher_dragonBashing()
  local command, sp = "", ataxia.settings.separator
  -- Golden Dragon owns its battlerage (aeon/amnesia control rotation below); the other
  -- colours still go through the generic assembler. LAZY on purpose (review MEDIUM):
  -- the golden rotation stamps cooldowns when it picks, so it must only be called on
  -- branches that actually SEND the pick -- the shielded+rageraze round spends its
  -- rage on the raze and emits no battlerage, and an eager call there would burn a
  -- 35-41s control stamp unsent.
  local function brage()
    if gmcp.Char.Status.class == "Golden Dragon" then
      return ataxiaBasher_brCommit(ataxiaBasher_goldenDragonBattlerage(sp))
    end
    return ataxiaBasher_assembleBattlerage()
  end
  local colour = string.match(gmcp.Char.Status.class, "%w+")
  local raze = ataxiaBasher.battlerage[colour.." Dragon"].raze
  -- Breath element is derived from the dragon's colour (Blue = ice, Silver = lightning,
  -- Red = dragonfire, Green = venom, Black = acid, Golden = psi). No hardcoded default.
  local ele = getDragonBreath()
  local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
  if W then W.useLadder("basher.Dragon", DRAGON_LADDER) end

  -- ONE ATTACK PER ROUND (user, v4.7.438): "It should be Blast or Incantation or Jab or Rend
  -- or Gut." A round used to send `blast;gut` (blast on equilibrium beside a balance swing);
  -- now the round is the FIRST of these that applies:
  --   breathstorm        Krenindalan Storm: once in each room, 400+ mana (v4.7.442)
  --   incantation        Spark Extant at 2+ denizens, willpower above 5% (v4.7.440)
  --   tailsweep/trample  Draconic Sweep / Rampage proc ready at 2+ denizens (the whole round)
  --   blast              breath up and the weave on (`bash blast`, or Might of Sycaerunax)
  --                      (breath down: summon first -- summon is off-eq, v4.7.439)
  --   incantation        `bash incant`, willpower above 5%
  --   jab                `aconfig jab`, or the incantation at 5% willpower or less
  --   whip               `aconfig wot`
  --   rend               Organ Piercer claimed (3% vitals strike on REND)
  --   gut                otherwise
  -- LOW WILLPOWER is read per round (v4.7.437). The prompt used to REWRITE the saved settings
  -- at 5% wp (jabBash on, dragonIncant off) and nothing undid it, so a character that once ran
  -- dry jabbed for good. JAB NEEDS A DIRK IN HAND (user, v4.7.438): a jab round wields it first,
  -- like the Serpent backstab's per-round wield (v4.7.394); a dirk already in hand costs nothing.
  local jab = "wield dirk" ..sp.. "jab " ..target
  local function balAttack()
    local wpp = ataxia.vitals.wpp
    local lowWp = wpp and wpp <= 5
    local wide = ataxiaTemp and ataxiaTemp.giftGiver and ataxiaBasher_towerBoon(dragonSparkExtant) -- GUEST_HERE: with the boon each incantation hits the room
    if ataxiaBasher.dragonIncant and not wide and not lowWp and (ataxia_manaMaySpend(INCANT_MANA)) then
      return "incantation " ..target
    elseif ataxiaBasher.jabBash or ataxiaBasher.dragonIncant and lowWp then
      return jab
    elseif ataxiaBasher.wotBash then
      return "whip " ..target
    elseif ataxiaBasher_towerBoon(dragonOrganPiercer) then
      return "rend " ..target
    end
    return "gut " ..target
  end

  -- The blast. Without Might of Sycaerunax it needs `bash blast on`, re-summons the breath
  -- behind it, and stays out of the jab/whip setups (the low-willpower ones). Might of
  -- Sycaerunax (+25% damage, the breath PERSISTS): BLAST AS MUCH AS POSSIBLE (user, v4.7.434)
  -- -- no re-summon, and it ignores the toggle and the jab/whip exclusion.
  -- SUMMON IS OFF-EQUILIBRIUM (user, v4.7.439: "i have a trait that can be used off eq"), so
  -- a downed breath is summoned and BLASTED in the same round: `summon;blast;summon` (no
  -- trailing re-summon under Might, which keeps the breath). The breath-down round used to
  -- be `summon;<swing>`, a round with no blast.
  local function blastRound()
    local weave = ataxiaBasher.dragonBlast or ataxiaBasher_towerBoon(dragonMightSycaerunax)
    local weaveable = ataxiaBasher_towerBoon(dragonMightSycaerunax)
      or (not ataxiaBasher.jabBash and not ataxiaBasher.wotBash)
    if not (weave and weaveable and ele) then
      return wNil("blast", "%s", not weave and "bash blast is off and no Might of Sycaerunax"
        or not weaveable and "a jab or whip setup is on"
        or "no breath element for this colour")
    end
    local cmd, noMana = ataxiaBasher_dragonBlastCmd(target)
    if noMana then return wNil("blast", "%s", noMana) end
    return cmd
  end

  if ataxiaBasher.shielded then
    if ataxiaBasher.rageraze and ataxia.vitals.rage >= 17 and not ataxiaBasher_brBlocked() then
      if W then W.pick("raze (rage)", "a denizen shield is up, rageraze is on and rage %s is 17 or more", ataxia.vitals.rage) end
      command = command..raze..sp..(blastRound() or balAttack())
    else
      -- Shield MUST be broken: blast unconditionally (re-summon the breath unless Might of
      -- Sycaerunax keeps it). Shield rounds skip tailsweep/trample -- the Kai Choke rule.
      if W then
        W.skip("raze (rage)", "%s", ataxiaBasher.rageraze and ("rage " .. tostring(ataxia.vitals.rage) .. " is under 17, or we are indifferent") or "the rageraze setting is off")
        W.pick("shield blast", "a denizen shield is up: blast breaks it (shield rounds skip tailsweep and trample)")
      end
      command = command..sp..(ataxiaBasher_dragonBlastCmd(target))..sp..brage()
    end
  else
    -- SPARK EXTANT (Mnemosyne boon, user v4.7.440): incantation hits EVERY enemy denizen in
    -- the room for 33% less willpower, so at 2+ denizens it outranks tailsweep, trample and
    -- blast ("Incantation (with boon) > Tail > Trample > Blast"). Willpower above 5% only.
    -- A tailsweep/trample still in its in-flight hold replays first: the queue is cleared each
    -- round, so dropping a queued one would leave its cooldown stamped for a swing never sent.
    -- The AoE pick stamps its cooldown, so it is asked only on a round that sends its pick.
    -- KRENINDALAN STORM (Mnemosyne boon, user v4.7.442: "We should do this in every room"):
    -- BREATHSTORM first in each new room, so its unblockable room ticks run the longest.
    local round = ataxiaBasher_dragonAoeHeld()
    local early = round and "replay" or nil
    if not round and ataxiaBasher_dragonStormPick() then
      round = ataxia.defences.dragonbreath and "breathstorm" or ("summon " ..ele.. sp .. "breathstorm")
      early = "breathstorm"
    end
    if not round and ataxiaBasher_dragonSparkPick() then round = "incantation " ..target; early = "incantation (spark)" end
    round = round or ataxiaBasher_dragonAoePick() or blastRound() or balAttack()
    if W then
      local rung = early or ((round == "tailsweep" or round == "trample") and round)
        or (round:find("blast", 1, true) and "blast") or "attack"
      local why = {
        replay = "a tailsweep or trample is in its 3 s in-flight hold: it replays",
        breathstorm = "Krenindalan Storm: this room has had no storm, mana allows",
        ["incantation (spark)"] = "Spark Extant: the incantation hits every denizen here",
        tailsweep = "the Draconic Sweep proc is ready with 2 or more denizens here",
        trample = "the Draconic Rampage proc is ready with 2 or more denizens here",
        blast = ataxiaBasher_towerBoon(dragonMightSycaerunax) and "Might of Sycaerunax: blast as much as possible" or "bash blast is on and the breath weave is up",
        attack = "no room nuke or blast applies: " .. tostring(round),
      }
      W.skip("raze (rage)", "no denizen shield up")
      W.skip("shield blast", "no denizen shield up")
      W.skip("replay", "no tailsweep or trample is in its in-flight hold")
      W.pick(rung, "%s", why[rung])
    end
    command = command..sp..brage()..sp..round
  end
  return command
end

-- Draconic Rampage pick: "Your draconic trample now deals a large amount of cutting
-- damage to all denizens in your room. This effect has a 40 seconds cooldown." AB
-- Trample (1564): TRAMPLE, room, 2.75s of balance. Off the proc, plain trample only
-- hits prone targets -- so the swing is spent ONLY when the proc is ready and 2+
-- denizens share the room (user-directed). Send-side stamp with the v4.7.129
-- in-flight hold (the trample round replays verbatim across the 0.3s re-queue loop);
-- upgrade to a confirmed proc line once captured.
-- Rampage proc CONFIRMED (trigger highlighting/033, "Iron-sharp claws rip and tear
-- into all around you..."): restart the 40s proc cooldown from the LANDED moment
-- (the queued trample can land seconds after the pick's send stamp) and release the
-- in-flight trample hold.
function ataxiaBasher_dragonRampageProc()
  local nowT = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.dragonRampageAt = nowT
  ataxiaTemp.dragonRampagePendingAt = nil
end

function ataxiaBasher_dragonRampagePick()
  if not ataxiaBasher_towerBoon(dragonRampage) then return wNil("trample", ataxiaBasher_boonWhy(dragonRampage, "no Draconic Rampage boon")) end
  if ataxiaTemp and ataxiaTemp.giftGiver then return wNil("trample", GUEST_HERE) end
  local nowT = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp = ataxiaTemp or {}
  local pend = ataxiaTemp.dragonRampagePendingAt
  if pend and (nowT - (tonumber(pend) or 0)) < 3 then return "trample" end
  ataxiaTemp.dragonRampagePendingAt = nil
  local M = ataxia.mnemosyne
  local n = (M and M._denizenCount and M._denizenCount()) or 0
  if n < 2 then return wNil("trample", "%s denizen(s) here, the line is 2", n) end
  if (nowT - (tonumber(ataxiaTemp.dragonRampageAt) or 0)) < 40 then
    return wNil("trample", "the proc's 40 s clock: %.0f s left", 40 - (nowT - (tonumber(ataxiaTemp.dragonRampageAt) or 0)))
  end
  ataxiaTemp.dragonRampageAt = nowT
  ataxiaTemp.dragonRampagePendingAt = nowT
  return "trample"
end

-- Draconic Sweep pick: "Your draconic tailsweep ability now deals a large amount of
-- blunt damage to all denizens in your location. This can only occur once every 30
-- seconds." TAILSWEEP takes balance. The Rampage shape exactly: 2+ denizens, proc
-- ready, send-side 30s stamp, and the in-flight hold so the round replays across the
-- 0.3s re-queue loop. Proc CONFIRMED (trigger highlighting/072, "Your draconic muscles
-- flex like steel coils as you continue your sweep..."): `ataxiaBasher_dragonSweepProc`
-- restarts the 30s from the LANDED moment and releases the hold (v4.7.436).
function ataxiaBasher_dragonSweepProc()
  local nowT = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.dragonSweepAt = nowT
  ataxiaTemp.dragonSweepPendingAt = nil
end

function ataxiaBasher_dragonSweepPick()
  if not ataxiaBasher_towerBoon(dragonSweep) then return wNil("tailsweep", ataxiaBasher_boonWhy(dragonSweep, "no Draconic Sweep boon")) end
  if ataxiaTemp and ataxiaTemp.giftGiver then return wNil("tailsweep", GUEST_HERE) end
  local nowT = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp = ataxiaTemp or {}
  local pend = ataxiaTemp.dragonSweepPendingAt
  if pend and (nowT - (tonumber(pend) or 0)) < 3 then return "tailsweep" end
  ataxiaTemp.dragonSweepPendingAt = nil
  local M = ataxia.mnemosyne
  local n = (M and M._denizenCount and M._denizenCount()) or 0
  if n < 2 then return wNil("tailsweep", "%s denizen(s) here, the line is 2", n) end
  if (nowT - (tonumber(ataxiaTemp.dragonSweepAt) or 0)) < 30 then
    return wNil("tailsweep", "the proc's 30 s clock: %.0f s left", 30 - (nowT - (tonumber(ataxiaTemp.dragonSweepAt) or 0)))
  end
  ataxiaTemp.dragonSweepAt = nowT
  ataxiaTemp.dragonSweepPendingAt = nowT
  return "tailsweep"
end

-- Krenindalan Storm: "Each tick of your breathstorm ability deals unblockable damage to all
-- denizens in your location, so long as you remain within the same room." AB 1548 BREATHSTORM:
-- room, 3.50s of balance, 400 mana, requires summoned breath (summon is off-eq for this user,
-- v4.7.439). ONCE PER ROOM (user, v4.7.442): the ticks stop when we leave, so each new room gets
-- one cast. Keyed on the room number, stamped at send, with the 3s in-flight hold the other room
-- nukes use. STORM_FLOOR is the Depthswalker distortion lesson (v4.7.266): in the tower the room
-- number can change on a LOOK without a move, and a room key alone would then re-cast every few
-- seconds. The refusal ("Clouds of draconic fury already exist here.") and the GOLDEN cast line
-- are captured (trigger highlighting/073, v4.7.443): both call ataxiaBasher_dragonStormMark. The
-- other colours' cast lines differ and are not captured; their storms rely on the send stamp and
-- the hold's own 3s expiry, which is all the cast line ever shortens.
local STORM_FLOOR, STORM_HOLD = 10, 3

-- The cast landed, or the game refused because clouds are already here: either way this room has
-- a storm. Record the room and release the in-flight hold. A refusal restarts the floor too -- it
-- is the only evidence when the room key is wrong.
function ataxiaBasher_dragonStormMark(refused)
  local nowT = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.dragonStormRoom = (gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num) or "unknown"
  ataxiaTemp.dragonStormPendingAt = nil
  if refused then ataxiaTemp.dragonStormAt = nowT end
end

-- THE MANA THAT OUR OWN ATTACKS LEAVE (v4.7.849). The server's curing stops at its line, but one TRANSMUTE of a Monk took us from 80% to the `manause` floor of
-- 30%, and 1,200 for a stormhammer from 57% to 49%. While a corrupted priest can come the floor is 032's. `pct`: the floor of the caller, else `manause`.
-- Returns the number of mana to keep, and the percent.
function ataxia_manaKeep(pct)
  local sip = ataxia and ataxia.settings and ataxia.settings.sipping
  pct = tonumber(pct) or tonumber(sip and sip.manause) or 30
  local P = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.priest
  if P and P.holds and P.holds() then pct = math.max(pct, P.floor()) end
  return (tonumber(ataxia and ataxia.vitals and ataxia.vitals.maxmp) or 0) * pct / 100, pct
end
-- May we spend `cost` mana on a nicety? Only the priest's floor asks: without him the caller's own test stands.
function ataxia_manaMaySpend(cost)
  local keep, pct = ataxia_manaKeep(0)
  local mp = tonumber(ataxia and ataxia.vitals and ataxia.vitals.mp)
  if pct <= 0 or not mp or mp - cost >= keep then return true end
  return false, "mana " .. mp .. " - " .. cost .. " would go under " .. pct .. "%: a corrupted priest can come"
end

function ataxiaBasher_dragonStormPick()
  if not ataxiaBasher_towerBoon(dragonKrenindalan) then return wFalse("breathstorm", ataxiaBasher_boonWhy(dragonKrenindalan, "no Krenindalan Storm boon")) end
  if ataxiaTemp and ataxiaTemp.giftGiver then return wFalse("breathstorm", GUEST_HERE) end
  if not getDragonBreath() then return wFalse("breathstorm", "no breath element for this colour") end
  local nowT = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp = ataxiaTemp or {}
  local pend = tonumber(ataxiaTemp.dragonStormPendingAt)
  if pend and (nowT - pend) < STORM_HOLD then return true end -- replay the queued cast
  ataxiaTemp.dragonStormPendingAt = nil
  if (tonumber(ataxia.vitals and ataxia.vitals.mp) or 0) < STORM_MANA then return wFalse("breathstorm", "mana %s is under %s", ataxia.vitals and ataxia.vitals.mp, STORM_MANA) end
  local may, noMana = ataxia_manaMaySpend(STORM_MANA + (ataxia.defences and ataxia.defences.dragonbreath and 0 or SUMMON_MANA)) -- no breath: `summon` goes first
  if not may then return wFalse("breathstorm", "%s", noMana) end
  local room = (gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num) or "unknown"
  if ataxiaTemp.dragonStormRoom == room then return wFalse("breathstorm", "this room has had its storm") end
  if (nowT - (tonumber(ataxiaTemp.dragonStormAt) or 0)) < STORM_FLOOR then
    return wFalse("breathstorm", "the %s s floor between storms: %.0f s left", STORM_FLOOR, STORM_FLOOR - (nowT - (tonumber(ataxiaTemp.dragonStormAt) or 0)))
  end
  ataxiaTemp.dragonStormRoom, ataxiaTemp.dragonStormAt = room, nowT
  ataxiaTemp.dragonStormPendingAt = nowT
  return true
end

-- Spark Extant: incantation is a room nuke at 2+ denizens, while willpower is above 5%.
function ataxiaBasher_dragonSparkPick()
  if not ataxiaBasher_towerBoon(dragonSparkExtant) then return wFalse("incantation (spark)", ataxiaBasher_boonWhy(dragonSparkExtant, "no Spark Extant boon")) end
  if ataxiaTemp and ataxiaTemp.giftGiver then return wFalse("incantation (spark)", GUEST_HERE) end
  local wpp = ataxia.vitals and ataxia.vitals.wpp
  if wpp and wpp <= 5 then return wFalse("incantation (spark)", "willpower %s%% is 5%% or less", wpp) end
  local M = ataxia.mnemosyne
  local n = (M and M._denizenCount and M._denizenCount()) or 0
  if n < 2 then return wFalse("incantation (spark)", "%s denizen(s) here, the line is 2", n) end
  local may, noMana = ataxia_manaMaySpend(INCANT_MANA)
  if not may then return wFalse("incantation (spark)", "%s", noMana) end
  return true
end

-- The tailsweep/trample round still in its in-flight hold, or nil.
function ataxiaBasher_dragonAoeHeld()
  local nowT = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp = ataxiaTemp or {}
  if ataxiaTemp.giftGiver then return nil end -- the picks say why
  local function held(key)
    local pend = ataxiaTemp[key]
    return pend and (nowT - (tonumber(pend) or 0)) < 3
  end
  if ataxiaBasher_towerBoon(dragonRampage) and held("dragonRampagePendingAt") then return "trample" end
  if ataxiaBasher_towerBoon(dragonSweep) and held("dragonSweepPendingAt") then return "tailsweep" end
  return nil
end

-- Both room nukes in one balance slot. A round already in flight replays first, so a
-- proc that comes ready mid-hold cannot abandon the other's queued swing. When both
-- are ready, TAILSWEEP goes first: it can prone the room, and a plain trample also
-- hits prone targets, so the trample that follows hits harder.
function ataxiaBasher_dragonAoePick()
  return ataxiaBasher_dragonAoeHeld()
    or ataxiaBasher_dragonSweepPick() or ataxiaBasher_dragonRampagePick()
end

-- Golden Dragon OWNS its battlerage (the Psion lesson, v4.7.128): the generic
-- fallback gates small behind battleRage_Timers.small, which trigger 330 never sets
-- for Golden Dragon (no Overwhelm fire-line) -- so Overwhelm was re-sent into its own
-- 16s cooldown every swing AND, because small always won the elseif, Psiblast could
-- NEVER fire. Deaden/Psidaze weren't wired at all. Timer-free send-side epoch stamps
-- with the AB cooldowns. Priority is CONTROL first (user-directed -- denizen aeon and
-- amnesia gut incoming damage): Deaden 24r/35s (AEON: every action slowed) >
-- Psidaze 28r/41s (AMNESIA: recurring forgets) > Psiblast 36r/23s > Overwhelm
-- 14r/16s filler. When a control cast is off cooldown but rage can't cover it yet,
-- the damage fillers are SKIPPED so the rage banks toward the control cast instead
-- of Overwhelm starving it 14 rage at a time.
-- RAGE-FUELLED PICK ORDER (v4.7.189). Each owned rotation's table is ordered by VALUE PER
-- RAGE -- cheap reliable fillers sit near the top precisely because they are affordable.
-- With a Rage-Fuelled charge banked that ordering answers the wrong question: the ability is
-- FREE, so cost stops being a constraint and the only thing that matters is getting the
-- biggest ability we are actually allowed to fire. Spend the charge on the most EXPENSIVE
-- ready ability; the cheap ones we can afford out of pocket anyway.
--
-- Returns the table UNTOUCHED when no charge is banked, so normal play is byte-identical --
-- the pre-existing rotation suites are the proof of that.
--
-- Ties break on the table's own priority rather than being left to table.sort, which is NOT
-- stable in Lua: several rotations have two abilities at the same cost (RW onslaught 36 vs
-- culling's 36, PSION devastate 36), and an unstable sort would make the pick vary between
-- otherwise identical rounds -- which the in-flight replay would then faithfully repeat.
--
-- Culling reap needs no help here: it is checked ahead of these loops and is already the
-- joint-most-expensive thing most rotations own.
local function brPickOrder(tbl)
  local base = tbl
  if ataxiaBasher_brFree and ataxiaBasher_brFree() then
    local ranked = {}
    for i, ab in ipairs(tbl) do ranked[i] = { ab = ab, i = i } end
    table.sort(ranked, function(a, b)
      local ra, rb = tonumber(a.ab.rage) or 0, tonumber(b.ab.rage) or 0
      if ra ~= rb then return ra > rb end
      return a.i < b.i
    end)
    base = {}
    for i, e in ipairs(ranked) do base[i] = e.ab end
  end

  -- CONTROL-FIRST DENIZENS (v4.7.198). Against a mob on `ataxiaBasher.controlMobs` the
  -- threat is its own attacks, so float every `slows` ability to the front -- the ones that
  -- spend ITS balance rather than its health.
  --
  -- `slows`, NOT `control`: in dwBattlerage and goldenDragonBattlerage `control` already
  -- means "BANK rage until this is affordable", and v4.7.145 removed that from chrono curse
  -- after measuring aeon at ~5.6s against a 35s cooldown (~16% uptime -- banking lost more
  -- damage than the mitigation was worth). Overloading the key would have silently restored
  -- it; the existing Depthswalker test caught exactly that.
  --
  -- Layered ON TOP of the free-charge sort rather than replacing it, and stable within each
  -- group, so the two compose: with a Rage-Fuelled charge banked we still take the DEAREST
  -- control ability, and only then fall through to the dearest damage one.
  if not (ataxiaBasher_controlFirst and ataxiaBasher_controlFirst()) then return base end
  local out, rest = {}, {}
  for _, ab in ipairs(base) do
    if ab.slows then out[#out + 1] = ab else rest[#rest + 1] = ab end
  end
  for _, ab in ipairs(rest) do out[#out + 1] = ab end
  return out
end

local GDRAGON_BR = {
  { key = "deaden",    cmd = "deaden",    rage = 24, cd = 35, control = true, slows = true },
  { key = "psidaze",   cmd = "psidaze",   rage = 28, cd = 41, control = true, slows = true },
  { key = "psiblast",  cmd = "psiblast",  rage = 36, cd = 23 },
  { key = "overwhelm", cmd = "overwhelm", rage = 14, cd = 16 },
}
-- Fire-line confirmation (the Monk-ripplestrike direction): a captured fire line
-- proves the cast LANDED, so (a) the cooldown restarts from the confirmed moment
-- (send stamps are pick-time -- the queued cast can fire seconds later) and (b) the
-- in-flight pick hold is released early, letting the rotation advance on the next
-- rebuild instead of re-sending a cast that already fired. Wired so far: PSIDAZE
-- (trigger highlighting/028). Wire the other three as their lines are captured.
function ataxiaBasher_gdragonConfirm(key)
  local nowT = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp.gdragonBrAt = ataxiaTemp.gdragonBrAt or {}
  ataxiaTemp.gdragonBrAt[key] = nowT
  local pend = ataxiaTemp.gdragonBrPending
  if pend and pend.verb == key then ataxiaTemp.gdragonBrPending = nil end
end

function ataxiaBasher_goldenDragonBattlerage(sp)
  local rage = tonumber(ataxia.vitals.rage) or 0
  if ataxiaBasher_brHold("gdragonBrPending", "gdragonBrAt") then return wStr("battlerage", "indifference: no battlerage works while it stands") end
  -- Rage conservation: same rule the generic assembler applies. Clears any in-flight
  -- pick so a stale cast can't resume on the NEXT mob.
  if ataxiaBasher.rageConserveThreshold then
    local mobhp = ataxiaBasher_infoHp() or 100
    if mobhp > 0 and mobhp <= ataxiaBasher.rageConserveThreshold then
      ataxiaTemp.gdragonBrPending = nil
      return wStr("battlerage", "the target is at %s%%, under the rage-conserve line %s%%", mobhp, ataxiaBasher.rageConserveThreshold)
    end
  end
  local nowT = (getEpoch and getEpoch()) or os.time()
  -- In-flight pick REPLAY (review HIGH): the basher REBUILDS this command every
  -- prompt/vitals event (0.3s addclearfull re-queue loop) while a swing's balance is
  -- down, and each rebuild wipes the previously queued line. Stamping a fresh pick
  -- per rebuild burned the whole rotation phantom-style -- the top-priority controls
  -- got stamped-then-wiped and only the LAST rebuild's filler ever fired (priority
  -- inversion). So a pick stays PENDING for ~one balance round and is replayed
  -- verbatim (the bloodboil stability rule: the returned command must stay stable
  -- across the re-queue loop); the rotation only advances once the hold expires.
  local pend = ataxiaTemp.gdragonBrPending
  if pend and pend.verb and (nowT - (tonumber(pend.at) or 0)) < 3 then
    return pend.verb.." "..target..sp
  end
  ataxiaTemp.gdragonBrPending = nil
  if ataxiaBasher.cullingBlade and not ataxiaTemp.bladeCooldown and ataxiaBasher_cullAfford(rage, 36)
     and gmcp.Room.Info.area ~= "the Fathomless Expanse of the World Tree" then
    return "reap "..target..sp
  end
  ataxiaTemp.gdragonBrAt = ataxiaTemp.gdragonBrAt or {}
  for _, ab in ipairs(brPickOrder(GDRAGON_BR)) do
    if (nowT - (tonumber(ataxiaTemp.gdragonBrAt[ab.key]) or 0)) >= ab.cd then
      -- Rage floor (v4.7.141): with ataxiaBasher.rageFloor = N an ability costing C
      -- needs C + N, so gear paying a bonus above N keeps paying. Composes with the
      -- banking rule below: a control simply banks until cost + floor.
      if ataxiaBasher_rageAfford(rage, ab.rage) then
        ataxiaTemp.gdragonBrAt[ab.key] = nowT
        ataxiaTemp.gdragonBrPending = { verb = ab.cmd, at = nowT }
        return ab.cmd.." "..target..sp
      elseif ab.control then
        return wStr("battlerage", "banking rage (%s) for the %s cast", rage, ab.cmd) -- bank rage for the pending aeon/amnesia cast
      end
    end
  end
  return wStr("battlerage", "every ability is on its cooldown")
end

function ataxiaBasher_fEleBashing()
	local command, sp = "", ataxia.settings.separator
	local brage = ataxiaBasher_assembleBattlerage()
	local raze = ataxiaBasher.battlerage["Fire Elemental"].raze
	local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
	if W then W.useLadder("basher.FireElemental", { "raze (rage)", "superheat", "flamewhip" }) end
	
	if ataxiaBasher.shielded then
		if ataxiaBasher.rageraze and ataxia.vitals.rage >= 17 and not ataxiaBasher_brBlocked() then
			if W then W.pick("raze (rage)", "a denizen shield is up, rageraze is on and rage %s is 17 or more", ataxia.vitals.rage) end
			command = command..raze..sp.."ignite flamewhip "..target
		else
			if W then
				W.skip("raze (rage)", "%s", ataxiaBasher.rageraze and ("rage " .. tostring(ataxia.vitals.rage) .. " is under 17, or we are indifferent") or "the rageraze setting is off")
				W.pick("superheat", "a denizen shield is up: superheat breaks it")
			end
			command = command..sp.."manifest superheat "..target..sp..brage
		end
	else
		if W then
			W.skip("raze (rage)", "no denizen shield up"); W.skip("superheat", "no denizen shield up")
			W.pick("flamewhip", "the default hit: no denizen shield up")
		end
		command = command..brage..sp.."ignite flamewhip "..target	
	end
	return command  

end

function ataxiaBasher_eEleBashing()
	local command, sp = "", ataxia.settings.separator
	local brage = ataxiaBasher_assembleBattlerage()
	local raze = ataxiaBasher.battlerage["Earth Elemental"].raze
	local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
	if W then W.useLadder("basher.EarthElemental", { "raze (rage)", "crunch", "pulverise" }) end
	
	if ataxiaBasher.shielded then
		if ataxiaBasher.rageraze and ataxia.vitals.rage >= 17 and not ataxiaBasher_brBlocked() then
			if W then W.pick("raze (rage)", "a denizen shield is up, rageraze is on and rage %s is 17 or more", ataxia.vitals.rage) end
			command = command..raze..sp.."terran pulverise "..target
		else
			if W then
				W.skip("raze (rage)", "%s", ataxiaBasher.rageraze and ("rage " .. tostring(ataxia.vitals.rage) .. " is under 17, or we are indifferent") or "the rageraze setting is off")
				W.pick("crunch", "a denizen shield is up: crunch breaks it")
			end
			command = command..sp.."terran crunch "..target..sp..brage
		end
	else
		if W then
			W.skip("raze (rage)", "no denizen shield up"); W.skip("crunch", "no denizen shield up")
			W.pick("pulverise", "the default hit: no denizen shield up")
		end
		command = command..brage..sp.."terran pulverise "..target	
	end
	return command  

end


function ataxiaBasher_aEleBashing()
   local command = ""   
   local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
   if W then W.useLadder("basher.AirElemental", { "gale", "buffet" }) end
   if ataxiaBasher.shielded then
      if W then W.pick("gale", "a denizen shield is up: gale breaks it, the battlerage follows") end
      command = command.."manifest gale "..target..ataxia.settings.separator
   elseif W then
      W.skip("gale", "no denizen shield up")
      W.pick("buffet", "the default hit: no denizen shield up")
   end
   
   command = command..ataxiaBasher_assembleBattlerage()
   
   if not ataxiaBasher.shielded then   
      command = command.."manifest buffet "..target
   end
   
   return command   
end

-- ALCHEMIST MNEMOSYNE BOONS (v4.7.424). Each is gated on its flag (mnemosyne/004 M.BOON_FLAGS).
--
--   PURIFYING SALT: "Your alchemy salt ability deals magic damage to all denizens in your location."
--     EDUCE SALT is 3.00s of equilibrium (the wiki; no separate cooldown) against educe iron's 4.00s,
--     and it hits the whole room, so in a crowd it replaces the iron. It still purges an affliction
--     from us. Stupidity stops it, so a stupid round stays on iron.
--   PAVONIAN: "Your physiology wrack ability now does unblockable damage and deals 25% more damage."
--     WRACK is 2.00s of BALANCE; educe is EQUILIBRIUM. So the wrack rides beside the educe in the
--     same round instead of replacing it. NOT FREE (v4.7.553): each needs the other's resource up,
--     so the wrack waits out the educe's equilibrium (kb/mechanics/balance-and-queueing.md, "An equilibrium rider is not free");
--     kept: the user's boon, unblockable damage. A denizen has no tempered humour, so it must name an
--     affliction (a balance penalty, per the AB). The damage is unblockable, so the humour's damage
--     type does not matter; `ataxiaBasher.alchemistWrackAff` picks it (default paralysis).
--   RUST: "Educe Iron now deals fire damage and afflicts your foe with sensitivity." Iron stays the
--     attack, so the rotation does not change; the flag only shows the boon is known.
function ataxiaBasher_alchemistSaltCrowd()
	if not ataxiaBasher_towerBoon(mnemPurifyingSalt) then return wFalse("educe salt", ataxiaBasher_boonWhy(mnemPurifyingSalt, "no Purifying Salt boon")) end
	if ataxiaTemp and ataxiaTemp.giftGiver then return wFalse("educe salt", GUEST_HERE) end
	if ataxia.afflictions and ataxia.afflictions.stupidity then return wFalse("educe salt", "stupidity stops the salt") end
	local M = ataxia.mnemosyne
	local n = (M and M._denizenCount and M._denizenCount())
		or (ataxia.denizensHere and #ataxia.denizensHere) or 0
	if n < (tonumber(ataxiaBasher.alchemistSaltAt) or 2) then
		return wFalse("educe salt", "%s denizen(s) here, the line is %s", n, tonumber(ataxiaBasher.alchemistSaltAt) or 2)
	end
	return true
end

function ataxiaBasher_alchemistBashing()
	local command, sp = "", ataxia.settings.separator
	local brage = ataxiaBasher_assembleBattlerage()
	local raze = ataxiaBasher.battlerage.Alchemist.raze
	-- A shield in hand while bashing (v4.7.422, user: "Alchie should be wielding a shield when
	-- bashing"). Educe needs no weapon, so the shield costs nothing; the same lead-in as the
	-- Shaman and Pariah rotations.
	local wield = "wield shield"..sp
	local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
	if W then W.useLadder("basher.Alchemist", { "raze (rage)", "educe copper", "educe salt", "educe iron" }) end

	if ataxiaBasher.shielded then
		if ataxiaBasher.rageraze and ataxia.vitals.rage >= 17 and not ataxiaBasher_brBlocked() then
			if W then W.pick("raze (rage)", "a denizen shield is up, rageraze is on and rage %s is 17 or more", ataxia.vitals.rage) end
			command = wield..raze..sp.."educe iron "..target
		else
			if W then
				W.skip("raze (rage)", "%s", ataxiaBasher.rageraze and ("rage " .. tostring(ataxia.vitals.rage) .. " is under 17, or we are indifferent") or "the rageraze setting is off")
				W.pick("educe copper", "a denizen shield is up: copper breaks it")
			end
			command = wield.."educe copper "..target..sp..brage
		end
	else
		local educe = ataxiaBasher_alchemistSaltCrowd() and "educe salt" or ("educe iron "..target)
		local wrack = ""
		-- The wrack's 2.00 s of balance comes after the educe, and so before the step out that rides the
		-- round: not while an escape owns the equilibrium (ataxiaBasher_classRiderHeld).
		if ataxiaBasher_towerBoon(mnemPavonian) and not riderHeld("wrack") then
			wrack = sp.."wrack "..target.." "..(ataxiaBasher.alchemistWrackAff or "paralysis")
		elseif W and not ataxiaBasher_towerBoon(mnemPavonian) then
			W.skip("wrack", "no Pavonian boon")
		end
		if W then
			W.skip("raze (rage)", "no denizen shield up"); W.skip("educe copper", "no denizen shield up")
			if educe == "educe salt" then W.pick("educe salt", "Purifying Salt: the salt hits the whole room%s", wrack ~= "" and ", wrack rides" or "")
			else W.pick("educe iron", "the default educe: no shield, no salt crowd%s", wrack ~= "" and ", wrack rides" or "") end
		end
		command = wield..brage..sp..educe..wrack
	end

	return command
end

-- How long a gravehands summon has to show its line before we treat it as lost (v4.7.347).
-- Its cooldown is 3s (BASE), so this outlasts the action it guards -- the rule the
-- tumble confirmation had to learn the hard way (a retry window shorter than the action
-- re-sends something that was working).
local GRAVEHANDS_CONFIRM = 6

function ataxiaBasher_apostateBashing()
	local command, sp = "", ataxia.settings.separator 
	local brage = ataxiaBasher_assembleBattlerage()
	local raze = ataxiaBasher.battlerage.Apostate.raze
	-- ARMY OF THE DEAD (v4.7.347, user: "For Apostate"). SUMMON HANDS OF THE GRAVE takes the
	-- balance that `deadeyes` waits for (user, v4.7.354: "Gravehands takes balance"; the logs show
	-- equilibrium, see ataxiaBasher_infGravehands), so on its round it REPLACES the swing, exactly like the
	-- Infernal's TYRANNY. v4.7.347 had it riding beside the swing, and the swing behind it was
	-- refused every time. The helper self-guards on `shielded`, returning "" there, so the
	-- shielded branch below is unchanged: break the shield first is every rider's rule.
	local graveHands = ataxiaBasher_infGravehands(sp)
	-- NECROTIC AURA, same story (v4.7.348). `ataxiaBasher_infDeathaura` gates on its own boon
	-- flag and on the defence being down, and DEATHAURA is a Necromancy defence the Apostate
	-- has -- nothing in it is Infernal. It was simply never called from this round, so the boon
	-- was inert here exactly as Army of the Dead was (v4.7.347). It matters more than it looks:
	-- Necrotic Aura is one of the three components GRAVEBORN is unlocked by, so an Apostate on
	-- the combo path is holding it by definition.
	--
	-- It rides BOTH branches, shielded or not: raising a defence is not an attack, and a shield
	-- on the denizen has nothing to do with whether our own aura is up.
	-- DEATHAURA costs 3.50 s of equilibrium (kb/classes/apostate.md), so the swing waits for it; not
	-- while an escape owns the equilibrium (ataxiaBasher_classRiderHeld).
	local aura = riderHeld("deathaura") and "" or ataxiaBasher_infDeathaura(sp)
	local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
	if W then W.useLadder("basher.Apostate", { "raze (rage)", "deadeyes (shield)", "gravehands", "deadeyes" }) end
	
	if ataxiaBasher.shielded then
		if ataxiaBasher.rageraze and ataxia.vitals.rage >= 17 and not ataxiaBasher_brBlocked() then
			if W then W.pick("raze (rage)", "a denizen shield is up, rageraze is on and rage %s is 17 or more%s", ataxia.vitals.rage, aura ~= "" and "; the aura rides" or "") end
			command = aura..raze..sp.."deadeyes "..target.." bleed bleed; "
		else
			if W then
				W.skip("raze (rage)", "%s", ataxiaBasher.rageraze and ("rage " .. tostring(ataxia.vitals.rage) .. " is under 17, or we are indifferent") or "the rageraze setting is off")
				W.pick("deadeyes (shield)", "a denizen shield is up: deadeyes breaks it%s", aura ~= "" and "; the aura rides" or "")
			end
			command = aura.."deadeyes "..target.." bleed bleed; "
		end
	else
		-- No empty command when there is no battlerage (v4.7.351, deep review): `brage..sp` put a
		-- bare separator in front of the swing, and with a rider ahead of it that became ";;".
		-- Harmless to the server, but it is our command and it should say what it means.
		local lead = aura..(brage ~= "" and (brage..sp) or "")
		if graveHands ~= "" then
			-- The summon IS this round's balance action (v4.7.354). It takes the primary slot, so
			-- it carries no trailing separator -- the same shape as the Infernal's Tyranny round.
			local summon = graveHands
			if summon:sub(-#sp) == sp then summon = summon:sub(1, -#sp - 1) end
			if W then
				W.skip("raze (rage)", "no denizen shield up"); W.skip("deadeyes (shield)", "no denizen shield up")
				W.pick("gravehands", "Army of the Dead: the summon is this round's balance action%s", aura ~= "" and "; the aura rides" or "")
			end
			command = lead..summon
		else
			if W then
				W.skip("raze (rage)", "no denizen shield up"); W.skip("deadeyes (shield)", "no denizen shield up")
				W.pick("deadeyes", "the default swing: no shield and no gravehands summon%s", aura ~= "" and "; the aura rides" or "")
			end
			command = lead.."deadeyes "..target.." bleed bleed; "
		end
	end
	    
	return command	
end

-- Wield the lyre and (re)compose the bash performance, then (re)start the 15-min
-- "Bard Performance" timer. Called at bash start (basher_engaged), when the 15-min timer
-- expires, and off the "not performing" / performance-ended lines.
--
-- THE ATTACK WAS EATING THE LYRE (v4.7.232). Live log:
--
--   (LEVI): Bard bash: composed paean prelude scherzo sonata maqam
--   You aren't wearing a Lasallian lyre.
--   How are you going to perform a song without your instrument wielded?
--
-- The three commands went out RAW, and the basher dispatches an attack on the very next
-- prompt -- sub-second. That attack re-wields the SHIELD into the left hand (the comment this
-- replaces said so itself), so the lyre was pulled back out between `wield` and `compose`, and
-- compose landed with nothing in hand. The echo still claimed success, which is why this went
-- unnoticed: we announced a performance that never started.
--
-- THE SONG IS OWED UNTIL THE GAME SAYS THAT IT PLAYS (2026-12-24, the readiness check of a Bard's wade). v4.7.232 sent
-- `queue addclear free remove lyre;wield lyre;compose ...` and held the attack for 3 s. Mudlet splits that line at `;`: only `remove lyre`
-- waited in the queue, `wield lyre` and `compose` went out raw, and nothing read the answer. OURS (UNCHECKED, six Bard logs of 2026-12-15 to
-- 19): 1 of 17 composes with denizens here started a song; the next one came 38 to 803 s later (no scherzo, no sonata). Now:
--   1. ONE ALIAS. `setalias lvsong unwield shield/remove lyre/wield lyre/compose ...`, then `queue addclearfull free lvsong` (ataxia/003): all of
--      it waits for our balance and equilibrium, and a held swing cannot take them first. `unwield shield` because `wield lyre` needs a hand:
--      "You have no free hands to wield a Lasallian lyre." (OURS, raw record 2026-12-19 16:46:23.119). The next class round wields both again.
--   2. IT ASKS FIRST WHO OWNS THE QUEUE (ataxiaBasher_queueOwnedWhy: an escape, a pull, a tumble, a last stand, a shield, a DIAGNOSE of the kite).
--      It asked nothing, and deleted a step out that waited among 4 denizens (OURS, 2026-12-16 16:27:41.337: about 2 s later out of the room).
--   3. THE GAME'S LINE ENDS IT: the song starts (performance_tracking/007), it plays already (001, 006). Without one it is asked again, `gap`
--      seconds after the last send: `crowdTries` times in one room with denizens, then in a clear or another room, `tries` times in all.
--   4. THE HOLD (user: "this should be done before bashing attack") stays: ataxiaTemp.bardComposeHold keeps the attack, which wields the
--      shield, off for BARD_COMPOSE_HOLD s at most. An emergency ends it and takes the song out of the queue: ataxiaBasher_bardComposeHolds,
--      basher/001.
ataxiaBasher_BARD_COMPOSE_HOLD = 3
ataxiaBasher_BARD_SONG = { gap = 5, crowdTries = 3, tries = 8, queued = 30 } -- `queued`: ataxiaBasher_bardSongDrop

-- Why the song must wait now, or nil. `n`: the denizens here.
local function songWaits(o, n, nowT)
   local T, C = ataxiaTemp, ataxiaBasher_BARD_SONG
   if T.bardComposeHold then return "a compose is in flight" end
   local since = nowT - (tonumber(T.bardSongAt) or -math.huge)
   if since >= 0 and since < C.gap then return "the last compose is younger than " .. C.gap .. " s" end
   if ataxiaBasher and ataxiaBasher.paused or ataxia_paused and ataxia_paused() then return "paused" end
   local SW = ataxia.mnemosyne and ataxia.mnemosyne.swarm -- a recovery only keeps attacks off: its quiet room is a good place
   local owned = ataxiaBasher_queueOwnedWhy and ataxiaBasher_queueOwnedWhy(SW and SW._recoverHoldOnly and SW._recoverHoldOnly())
   if owned then return owned end
   for _, aff in ipairs({ "prone", "aeon", "stun", "sleep", "paralysis", "webbed", "entangled", "transfixation", "impaled" }) do
      if ataxia.afflictions and ataxia.afflictions[aff] then return "afflicted: " .. aff end
   end
   local danger = ataxiaBasher_bardDanger and ataxiaBasher_bardDanger() -- its 2.12 s of equilibrium (OURS) may be an escape's
   if danger then return danger end
   if n > 0 and o.crowd >= C.crowdTries then return "it failed " .. o.crowd .. " times with denizens here: the next clear room" end
   return nil
end

-- One try, or the reason why not. While the song is owed this asks itself again each second, as long as a Bard bashes.
function ataxiaBasher_bardSongTry()
   local o = ataxiaTemp and ataxiaTemp.bardSongOwed
   if not o then return end
   if ataxiaBasher_bardSongT then pcall(killTimer, ataxiaBasher_bardSongT) end
   ataxiaBasher_bardSongT = tempTimer(1, function()
      ataxiaBasher_bardSongT = nil
      local class = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
      if class == "Bard" and ataxiaBasher and ataxiaBasher.enabled then return ataxiaBasher_bardSongTry() end
      if ataxiaTemp then ataxiaTemp.bardSongOwed = nil end
   end)
   local M = ataxia and ataxia.mnemosyne
   local n = M and M._denizenCount and M._denizenCount() or 0
   local nowT = (getEpoch and getEpoch()) or os.time()
   local room = gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num
   if o.room ~= room then o.room, o.crowd = room, 0 end -- three failures in one crowd say nothing about the next room
   local why = songWaits(o, n, nowT)
   if why then
      if not o.said and ataxia_decision then ataxia_decision("basher.BardSong", "hold", "the song waits: " .. why) end
      o.said = true
      return why
   end
   if o.tries >= ataxiaBasher_BARD_SONG.tries then
      ataxiaTemp.bardSongOwed = nil
      ataxiaEcho("<green>Bard bash:<reset> the song did not start in " .. o.tries .. " tries. Do you have your lyre?")
      return "given up"
   end
   o.tries, o.said = o.tries + 1, nil
   if n > 0 then o.crowd = o.crowd + 1 end
   ataxiaTemp.bardSongAt = nowT

   -- Hold BEFORE sending, or the dispatch this is racing can slip in first.
   ataxiaTemp.bardComposeHold = true
   if ataxiaBasher_bardComposeT then pcall(killTimer, ataxiaBasher_bardComposeT) end
   ataxiaBasher_bardComposeT = tempTimer(tonumber(ataxiaBasher_BARD_COMPOSE_HOLD) or 3, function()
      ataxiaBasher_bardComposeT = nil
      if ataxiaTemp then ataxiaTemp.bardComposeHold = nil end
   end)

   local c = (ataxia.bardStuff and ataxia.bardStuff.bashCompose) or "paean prelude scherzo sonata maqam"
   local chain = { "unwield shield", "remove lyre", "wield lyre", "compose " .. c }
   local line = "queue addclearfull free lvsong"
   if not (ataxia_setChainAlias and ataxia_setChainAlias("lvsong", chain)) then
      line = "queue addclearfull free " .. table.concat(chain, (ataxia.settings and ataxia.settings.separator) or ";")
   end
   send(line)
   ataxiaTemp.bardSongQueuedAt = nowT -- after the send: the line itself empties `free` (ataxiaBasher_bardSongSeen)
   if ataxiaBasher_diagnoseNoteSent then ataxiaBasher_diagnoseNoteSent(line, "the song") end
   enableTimer("Bard Performance")
   ataxiaEcho("<green>Bard bash:<reset> composing <cyan>"..c.."<reset> (holding the swing)")
end

-- The song is not up, or we cannot tell. Called at the bash start (basher_engaged), at the end of a performance (triggers performance_tracking
-- 002 and 005), when the ripple's PERFORMANCE SHOW has no answer (mnemosyne/008), and by the 15 minute timer.
function ataxiaBasher_bardCompose()
   ataxiaTemp = ataxiaTemp or {}
   ataxiaTemp.bardPerfProbe = nil
   ataxiaTemp.bardSongOwed = ataxiaTemp.bardSongOwed or { tries = 0, crowd = 0 }
   return ataxiaBasher_bardSongTry()
end

-- THE SONG WAITS IN `free`, AND NOTHING ELSE OF OURS DOES: that is what `bardSongQueuedAt` says. `free` waits for balance, equilibrium and every bind,
-- and runs at the cure (kb/mechanics/balance-and-queueing.md, 2026-12-18), so a song sent before a paralysis at 20% health took its 2.12 s of
-- equilibrium before the shield or the step out. The send wrapper (misc_scripts/031) shows each line that leaves: one that empties `free`, or
-- puts another command into it, ends the mark, so the drop below never deletes a step out. `lvbash` and a DIAGNOSE may go with it: ataxia/003 and
-- the rounds ask for them again.
function ataxiaBasher_bardSongSeen(line)
   if not (ataxiaTemp and ataxiaTemp.bardSongQueuedAt) or type(line) ~= "string" then return end
   for piece in line:lower():gmatch("[^;]+") do
      local other = piece:match("^%s*queue%s+%a+%s+free%s+(%S+)")
      if ataxiaBasher_diagnoseLineDeletes(piece, "free") or other and other ~= "lvbash" and other ~= "diagnose" then
         ataxiaTemp.bardSongQueuedAt = nil
         return
      end
   end
end

-- Take the song out of the queue. True when a line went. The game may have run it with no answer that we know, so the mark is good for `queued` s only.
function ataxiaBasher_bardSongDrop()
   local at = ataxiaTemp and tonumber(ataxiaTemp.bardSongQueuedAt)
   if not at then return false end
   ataxiaTemp.bardSongQueuedAt = nil
   if ((getEpoch and getEpoch()) or os.time()) - at >= ataxiaBasher_BARD_SONG.queued then return false end
   send("clearqueue free")
   if ataxiaBasher_diagnoseNoteSent then ataxiaBasher_diagnoseNoteSent("clearqueue free", "a queued song's drop") end
   return true
end

-- The hold ends and the song stays owed: the game refused it (performance_tracking/008), or an emergency needs the round.
function ataxiaBasher_bardComposeFree()
   if ataxiaBasher_bardComposeT then
      pcall(killTimer, ataxiaBasher_bardComposeT)
      ataxiaBasher_bardComposeT = nil
   end
   if ataxiaTemp then ataxiaTemp.bardComposeHold, ataxiaTemp.bardSongQueuedAt = nil, nil end
end

-- A performance is running, by the game's own line (performance_tracking/001, 006, 007): nothing is owed and nothing holds.
function ataxiaBasher_bardComposeDone()
   ataxiaBasher_bardComposeFree()
   if ataxiaTemp then ataxiaTemp.bardSongOwed, ataxiaTemp.bardPerfProbe = nil, nil end
   if ataxiaBasher_bardSongT then
      pcall(killTimer, ataxiaBasher_bardSongT)
      ataxiaBasher_bardSongT = nil
   end
end

-- SONGSTEP (Mnemosyne legendary boon, v4.7.200): "Your dances gain additional bonuses.
-- Hawkstep: Gain 25% resistance to damage. Wavedance: Ignore 75% of a denizen's resistance.
-- Harrying: Deal 50% bonus damage."
--
-- WHICH DANCE, FROM THE NUMBERS (the maintainer, 2026-12-15: "automatically choose the correct dance based on the
-- situation"). The bare rule of 2026-08-03 (Hawkstep at 2+ denizens, Wavedance on a boss, Harrying else) switched
-- 93 times in one wade of 30 ripples, flipping Harrying <-> Hawkstep at each arrival and kill
-- (.claude/classes/bard.md, "Songstep: which dance"). What that wade measured, OURS:
--   * a switch costs a balance: "Balance used: 2.3s." (Harrying, Hawkstep; 1.8 s Wavedance), where a flick is 1.9 s;
--   * Harrying: a swing hits about x1.5 (ripples 0-9, the medians 1.57 and 1.59);
--   * Hawkstep: a blow of the same denizen and type is x0.75 (the middle of 11 pairs);
--   * the room's damage was mostly healed again (taken 2.3 to 8.9 % of max health a second, healed 1.6 to 5.7).
-- So killing faster IS the defence while we out-heal the room: over one fight Harrying takes 1/1.5 = 0.67 of the
-- damage and Hawkstep 0.75. Hawkstep pays only when the room's damage outruns our healing, and the drain would
-- take us low before the fight ends. The rule (ataxiaBasher_bardDancePick, pure):
--   1. DANGER -> Hawkstep. Over the next `horizon` s (or the fight, if shorter) our health in Harrying would end
--      below `floor` %, and Hawkstep would end at least `gain` points higher. The room's damage is the larger of the
--      measured one (the last `window` s of "Health lost", divided by the dance's factor) and the mob database's
--      (ataxiaMobs.room, basher/021); our healing is what we took minus what our health fell. Hawkstep stays until
--      the Harrying projection is back at floor + `exit` (hysteresis).
--   2. THE RIPPLE-25 FLOOR (the review of 2026-12-15): from ripple 25, Hawkstep in a room of 2+ denizens or where the
--      database's biggest single blow is 30% of our health or more (see the pick below for the bursts behind it).
--   3. A target whose resistance is worth it -> Wavedance: the boss of the ripple (the user's rule of 2026-08-03; it
--      stands under the floor), or below the floor a denizen that CONSIDER showed resisting the damage type of the swing
--      we use (flick psychic, punctuate cutting).
--   4. Else Harrying.
--   A switch must pay. One into Harrying or Wavedance must leave a fight of at least 3 x (dance + swing) s in the
--   dance we have now: the +50% gives back a third of that time. One into Hawkstep must leave a fight longer than
--   the dance and a swing. The fight left is the target's health and the other denizens, at `killBase` +
--   `killPerRipple` x ripple s per denizen in Harrying (OURS, 2026-12-15), x1.5 in any other dance, and a boss counts
--   `bossKills` denizens. So a last denizen at low health is never worth a dance.
--
-- ONE SEND, AND A HELD QUEUE. The dance goes out as a raw command in the round (the `;` chain); off balance the
-- game queues it ("dance harrying was added to your balance queue."), and in that wade the next round's
-- `queue addclearfull` wiped 41 of the 139 sends. So after a send no round goes until the dance lands (its GMCP
-- Char.Defences.Add, or its fire line, highlighting/043-045) or `confirm` s pass (ataxiaBasher_bardDanceWaiting,
-- asked by the dispatcher in basher/001, below its emergency layer); then the same dance is not tried for `backoff` s.
-- A clear of ours that wipes it drops it with no backoff (ataxiaBasher_bardDanceNoteSent); the game's paralysis refusal
-- releases it for `refused` s. A prone round never waits: the dance needs us standing, and the round's `stand` goes.
--
-- WHAT IS DANCED NOW. The GMCP names are `harrying`, `hawkstep` and `wavedance` (the maintainer, live, 2026-12-15).
-- The last dance that LANDED is the one we dance (ataxiaTemp.bardDanceNow): the game's defence list is not enough,
-- because on 2026-12-15 it added `hawkstep` under blackout without removing `harrying`, and listed both for 55 minutes;
-- the old gate read `harrying` as up and never switched back.
local BARD_DANCES = {
  hawkstep  = { cmd = "dance hawkstep",  cost = 2.3 },
  wavedance = { cmd = "dance wavedance", cost = 1.8 },
  harrying  = { cmd = "dance harrying",  cost = 2.3 },
}

-- The numbers of the rule. Read at each pick, so a test or the replay (tools/songstep_report.py) can set them. A key is
-- filled only when it is missing: a changed default reaches a running session at its next restart, not at a reload.
ataxiaBasher_BARD_DANCE = ataxiaBasher_BARD_DANCE or {}
do
  local C = ataxiaBasher_BARD_DANCE
  local defaults = {
    swing = 1.9,          -- a flick, OURS
    hawkTaken = 0.75,     -- Hawkstep: the damage we take
    harryDealt = 1.5,     -- Harrying: the damage we deal
    floor = 50,           -- % health, projected: below it the room is a danger
    exit = 15,            -- Hawkstep ends only when the Harrying projection is at floor + exit
    gain = 5,             -- Hawkstep must end at least this many points higher than Harrying
    horizon = 10,         -- s the projection looks ahead
    window = 20,          -- s of hits and health behind the measured rates (a sip heals in lumps)
    calm = 10,            -- s without danger before Hawkstep gives way
    confirm = 3.5,        -- s a sent dance may take to land
    backoff = 10,         -- s before a dance that never landed is tried again
    killBase = 4.0,       -- s per denizen in Harrying at ripple 0, OURS
    killPerRipple = 0.18, -- and this much more each ripple
    bossKills = 10,       -- a boss lasts as long as this many denizens
    floorRipple = 25,     -- from this ripple Harrying is never chosen in a room of 2+ denizens or with a big blow
    floorBlow = 30,       -- % of our maximum health: the database's biggest single blow that counts as big (B.ONE)
    refused = 2,          -- s before a dance the game refused (paralysis) is tried again
    calLeast = 30,        -- %-seconds of the database's rate before its measured share is used
    calMin = 0.2,         -- the share of the database's rate that reaches us: at least
    calMax = 1.0,         -- and at most (and before it is measured)
  }
  for k, v in pairs(defaults) do if C[k] == nil then C[k] = v end end
end

local function danceNow()
  ataxiaTemp = ataxiaTemp or {}
  local d = ataxiaTemp.bardDanceNow
  if d and BARD_DANCES[d] then return d end
  -- Nothing landed in this session yet: the defence list, when it names exactly one dance.
  local defs, one = ataxia and ataxia.defences or {}, nil
  for name in pairs(BARD_DANCES) do
    if defs[name] then
      if one then return nil end
      one = name
    end
  end
  return one
end
ataxiaBasher_bardDanceNow = danceNow

-- A dance landed (GMCP Char.Defences.Add, or its fire line). The dances exclude each other, so it is THE dance.
function ataxiaBasher_bardDanceLanded(name)
  if not BARD_DANCES[name] then return false end
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.bardDanceNow = name
  local p = ataxiaTemp.bardDancePending
  if p and p.name == name then ataxiaTemp.bardDancePending = nil end
  if ataxia and ataxia.defences then
    for other in pairs(BARD_DANCES) do ataxia.defences[other] = (other == name) or nil end
  end
  return true
end

-- GMCP Char.Defences.Remove of the dance we dance: none is up.
function ataxiaBasher_bardDanceLost(name)
  ataxiaTemp = ataxiaTemp or {}
  if not BARD_DANCES[name] then return end
  if ataxiaTemp.bardDanceNow == name then ataxiaTemp.bardDanceNow = nil end
  if ataxia and ataxia.defences then ataxia.defences[name] = nil end   -- danceNow's fallback must not bring it back
end

-- GMCP Char.Defences.List (names): when it names no dance, none is up. One that names ours keeps it (the list can hold
-- two, see above).
function ataxiaBasher_bardDanceListed(names)
  ataxiaTemp = ataxiaTemp or {}
  for _, n in ipairs(names or {}) do
    if BARD_DANCES[n] then return false end
  end
  ataxiaTemp.bardDanceNow = nil
  if ataxia and ataxia.defences then
    for d in pairs(BARD_DANCES) do ataxia.defences[d] = nil end
  end
  return true
end

-- One "Health lost: N" (trigger 351). `factor` is for the replay: the dance's factor when the hit came.
function ataxiaBasher_bardDanceHit(amount, nowT, factor)
  amount = tonumber(amount) or 0
  if amount <= 0 or not ataxiaBasher_towerBoon(mnemSongstep) then return end
  ataxiaTemp = ataxiaTemp or {}
  nowT = tonumber(nowT) or (getEpoch and getEpoch()) or 0
  local C = ataxiaBasher_BARD_DANCE
  local f = tonumber(factor) or (danceNow() == "hawkstep" and C.hawkTaken or 1)
  local list = ataxiaTemp.bardHits
  if type(list) ~= "table" then list = {}; ataxiaTemp.bardHits = list end
  list[#list + 1] = { t = nowT, amount = amount, f = f }
  while #list > 0 and nowT - list[1].t > C.window * 2 do table.remove(list, 1) end
end

local function hpPct()
  local v = ataxia and ataxia.vitals or {}
  local hp, max = tonumber(v.hp), tonumber(v.maxhp)
  if not (hp and max and max > 0) then return nil, nil end
  return hp * 100 / max, max
end

-- The mob database's damage of this room, % of our maximum health a second (raw: before a dance), or nil.
local function expectedRate(maxhp, ripple)
  local B = ataxiaMobs
  if not (B and B.room and B.key and maxhp) then return nil end
  local here = {}
  for id, name in pairs((ataxia and ataxia.denizensHere) or {}) do
    local k = B.key(name)
    local own = ataxiaBasher_isOwnDenizen and ataxiaBasher_isOwnDenizen(name)
    local mount = ataxiaBasher_isMount and ataxiaBasher_isMount(id)
    if k and not own and not mount then here[k] = (here[k] or 0) + 1 end
  end
  local ok, r = pcall(B.room, here, maxhp, ripple)
  if ok and type(r) == "table" and tonumber(r.ten) then
    return r.ten / 10, type(r.worst) == "table" and tonumber(r.worst.one) or nil
  end
  return nil
end

-- The swing the Bard round will use, and its damage type (ataxiaBasher_bardBashing picks the same way).
local function swingType()
  local M = ataxia and ataxia.mnemosyne
  local nulled = M and M.damageNulled and M.damageNulled("psychic")
  local resisted = ataxiaBasher_targetResists and ataxiaBasher_targetResists("psychic")
  if (ataxia.bardStuff and ataxia.bardStuff.bashPunctuate) or nulled or resisted then return "cutting" end
  return "psychic"
end

-- What the pick needs, read from the world. Samples our health into a ring on each call.
function ataxiaBasher_bardDanceSituation(nowT)
  ataxiaTemp = ataxiaTemp or {}
  local C = ataxiaBasher_BARD_DANCE
  nowT = tonumber(nowT) or (getEpoch and getEpoch()) or 0
  local M = ataxia and ataxia.mnemosyne
  local s = { now = nowT, dance = danceNow() }
  s.n = (M and M._denizenCount and M._denizenCount()) or 0
  -- The ripple only until we are sure we are outside (misc_scripts/005): `M.run.ripple` outlives the way out, and the
  -- ripple-25 floor is a rule of the tower (2026-12-16: "the ripple-25 floor: 2 denizens here" in Tasur'ke).
  s.ripple = (not ataxiaBasher_outsideConfirmed()) and tonumber(M and M.run and M.run.ripple) or 0
  s.boss = (ataxiaBasher_targetIsBoss and ataxiaBasher_targetIsBoss()) and true or false   -- basher/001
  s.swingType = swingType()
  s.resists = (ataxiaBasher_targetResists and ataxiaBasher_targetResists(s.swingType)) and true or false
  local ti = gmcp and gmcp.IRE and gmcp.IRE.Target and gmcp.IRE.Target.Info
  s.tgt = tonumber(ti and tonumber(ti.id) == target and (tostring(ti.hpperc or ""):gsub("%%", ""))) or 100
  local hp, max = hpPct()
  s.hp = hp or 100
  -- Our health and the hits over the same span: from the newest sample at least a window old (never older than two
  -- windows) to now. What we took minus what our health fell is what we healed.
  local ring = ataxiaTemp.bardHpRing
  if type(ring) ~= "table" then ring = {}; ataxiaTemp.bardHpRing = ring end
  if hp then ring[#ring + 1] = { t = nowT, hp = hp } end
  while #ring > 1 and (nowT - ring[2].t >= C.window or nowT - ring[1].t > 2 * C.window) do table.remove(ring, 1) end
  local first = ring[1]
  local t0 = first and first.t or nowT
  local w = math.max(nowT - t0, C.window / 2)   -- a short span is not a fast rate
  local taken, raw = 0, 0
  for _, h in ipairs(ataxiaTemp.bardHits or {}) do
    if h.t > t0 and h.t <= nowT then taken, raw = taken + h.amount, raw + h.amount / (h.f or 1) end
  end
  if max then
    s.takenRate = taken * 100 / max / w
    s.rawRate = raw * 100 / max / w
    s.dropRate = first and (first.hp - s.hp) / w or 0
    -- The room: the database speaks for it until we have half a window of our own numbers in it.
    local room = gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num
    if ataxiaTemp.bardDanceRoom ~= room or not ataxiaTemp.bardDanceRoomAt then
      ataxiaTemp.bardDanceRoom, ataxiaTemp.bardDanceRoomAt = room, nowT
    end
    s.roomAge = nowT - ataxiaTemp.bardDanceRoomAt
    local exp, worstOne = expectedRate(max, s.ripple)
    s.worstOne = worstOne
    -- The database is damage before our shield, our evasion and our dance; this wade's measured rooms say how much
    -- of it reaches us (the sum of both rates over the samples where a room was ours for half a window).
    local cal = ataxiaTemp.bardDanceCal
    if type(cal) ~= "table" then cal = { meas = 0, exp = 0 }; ataxiaTemp.bardDanceCal = cal end
    local dt = math.min(1, math.max(0, nowT - (tonumber(cal.at) or nowT)))
    cal.at = nowT
    if exp and exp > 0 and s.roomAge >= C.window / 2 then
      cal.meas, cal.exp = cal.meas + s.rawRate * dt, cal.exp + exp * dt
    end
    s.expRaw = exp
    if exp then
      local ratio = cal.exp >= C.calLeast and math.max(C.calMin, math.min(C.calMax, cal.meas / cal.exp)) or C.calMax
      s.expRate, s.expRatio = exp * ratio, ratio
    end
  end
  return s
end

-- THE RULE. Pure: a situation in, then the dance wanted (or nil), whether a switch to it pays, why, and the numbers.
function ataxiaBasher_bardDancePick(s)
  local C = ataxiaBasher_BARD_DANCE
  if type(s) ~= "table" then return nil, false, "no situation" end
  local cur = s.dance
  local per = C.killBase + C.killPerRipple * (tonumber(s.ripple) or 0)
  local n = math.max(1, tonumber(s.n) or 1)
  local tgtShare = math.max(0, math.min(100, tonumber(s.tgt) or 100)) / 100
  local Th = per * ((s.boss and C.bossKills or 1) * tgtShare + (n - 1))    -- the fight left, in Harrying
  local Tother = Th * C.harryDealt                                         -- in any other dance
  local Tcur = (cur == "harrying") and Th or Tother
  -- The room's damage before a dance, and how fast our health FELL over the window (a rise is a negative fall): the
  -- fall already holds our healing, which comes in lumps and grows with the need, so it is not estimated apart.
  -- Switching dance changes only the damage taken: Hawkstep takes off (1 - hawkTaken) of the room, so from Hawkstep
  -- Harrying adds it back. In a room younger than half a window, the database's rate (its share that reaches us) sizes
  -- the room where it is higher than ours. It is NOT added to the fall: in the wade of 2026-12-15, the 52 rounds where
  -- it would have projected a fall of 4%/s or more at a room's entry had a real worst fall of 0.7%/s (median), and none
  -- reached 3%/s; our healing met the new room every time (tools/songstep_report.py --projection).
  local D = tonumber(s.rawRate) or 0
  local fall = tonumber(s.dropRate) or 0
  if (tonumber(s.roomAge) or 0) < C.window / 2 and (tonumber(s.expRate) or 0) > D then D = s.expRate end
  local cut = (1 - C.hawkTaken) * D
  local fallH, fallK
  if cur == "hawkstep" then fallH, fallK = fall + cut, fall else fallH, fallK = fall, fall - cut end
  local hp = tonumber(s.hp) or 100
  local endH = hp - math.max(0, fallH) * math.min(Th, C.horizon)
  local endK = hp - math.max(0, fallK) * math.min(Tother + BARD_DANCES.hawkstep.cost, C.horizon)
  local num = { Th = Th, Tcur = Tcur, D = D, fallH = fallH, fallK = fallK, endH = endH, endK = endK }
  local proj = string.format("room %.1f%%/s, health %d%% and falling %.1f%%/s: in %.0f s Harrying ends at %d%%, Hawkstep at %d%%",
    D, math.floor(hp + 0.5), fallH, math.min(Th, C.horizon), math.floor(endH + 0.5), math.floor(endK + 0.5))
  local danger
  if cur == "hawkstep" then
    danger = endH < C.floor + C.exit and endK > endH
  else
    danger = endH < C.floor and endK >= endH + C.gain
  end
  -- THE RIPPLE-25 FLOOR (the coordinator's ruling of 2026-12-15 on the review, from the maintainer's number of 2026-08-03):
  -- deep in the tower a burst outruns any projection. At ripples 25-28 of the wade of 2026-12-15 the worst 2 s took
  -- 6,740 / 7,978 / 7,028 / 6,807 (49-57% of our maximum health; 12,863 -> 5,956 in 4 s at 14:46:39-43), and no projection
  -- saw one coming (tools/songstep_report.py --projection). So from `floorRipple`, in a room of 2+ denizens or where the
  -- database's biggest single blow is `floorBlow`% of our health or more, Hawkstep; the boss's Wavedance still stands.
  local worst = tonumber(s.worstOne)
  local floorHere = (tonumber(s.ripple) or 0) >= C.floorRipple and (n >= 2 or (worst ~= nil and worst >= C.floorBlow))
  if floorHere then
    proj = string.format("the ripple-%d floor: %s; %s", C.floorRipple,
      n >= 2 and (n .. " denizens here") or string.format("its biggest blow is %d%% of our health", math.floor(worst + 0.5)), proj)
  end
  num.danger, num.floor = danger or floorHere, floorHere
  local calmFor = tonumber(s.calmFor)
  if cur == "hawkstep" and not num.danger and calmFor and calmFor < C.calm then
    return "hawkstep", false, string.format("staying in hawkstep: calm for %.1f of %s s; %s", calmFor, C.calm, proj), num
  end
  local want, why
  if danger then
    want, why = "hawkstep", "danger: " .. proj
  elseif s.boss or (s.resists and not floorHere) then
    want = "wavedance"
    why = string.format("%s (75%% of its resistance ignored); %s",
      s.boss and "the boss of the ripple" or ("it resists " .. tostring(s.swingType)), proj)
  elseif floorHere then
    want, why = "hawkstep", proj
  else
    want, why = "harrying", (cur == "hawkstep" and "the danger is over: " or "no danger: ") .. proj
  end
  if want == cur then return want, false, "already dancing " .. want .. ": " .. why, num end
  local cost = BARD_DANCES[want].cost
  -- From no dance at all the first one is bought once and held through the next rooms: it pays when the fight
  -- outlasts it. Between two dances only this room is counted.
  local need = (want == "hawkstep" or cur == nil) and (cost + C.swing) or 3 * (cost + C.swing)
  -- THE ROUND TRIP (the coordinator's ruling of 2026-12-15): from the floor's ripple a hand-back to Harrying almost always
  -- buys the switch back to Hawkstep at the next room of 2+ (23 of 56 replayed switches were at ripples 25-29), so it must
  -- pay for both. A lone big hitter never gets one: the floor itself keeps Hawkstep there (`floorBlow`, above).
  if want == "harrying" and cur == "hawkstep" and (tonumber(s.ripple) or 0) >= C.floorRipple then need = 2 * need end
  num.need = need
  if Tcur < need then
    return want, false, string.format("%s wanted, but the fight has %.1f s left in %s and the switch pays from %.1f s: %s",
      want, Tcur, cur or "no dance", need, why), num
  end
  return want, true, string.format("%s: %.1f s of fight left (pays from %.1f s); %s", want, Tcur, need, why), num
end

-- The dance wanted now, for a look by hand (`lua ataxiaBasher_bardWantDance()`). It samples our health like a round.
function ataxiaBasher_bardWantDance()
  if not ataxiaBasher_towerBoon(mnemSongstep) then return nil end
  return (ataxiaBasher_bardDancePick(ataxiaBasher_bardDanceSituation()))
end

-- A dance sent and not landed holds every round (basher/001 asks this). The name and its age, or nil.
-- Past `confirm` s it is given up, and that dance waits `backoff` s.
function ataxiaBasher_bardDanceWaiting(nowT)
  ataxiaTemp = ataxiaTemp or {}
  local p = ataxiaTemp.bardDancePending
  if type(p) ~= "table" then return nil end
  local C = ataxiaBasher_BARD_DANCE
  nowT = tonumber(nowT) or (getEpoch and getEpoch()) or 0
  local age = nowT - (tonumber(p.at) or 0)
  if ataxia and ataxia.afflictions and ataxia.afflictions.prone then
    ataxiaTemp.bardDancePending = nil
    return nil, "prone: the round's stand goes, and the dance is asked again"
  end
  if age >= C.confirm or age < 0 then
    ataxiaTemp.bardDancePending = nil
    ataxiaTemp.bardDanceBackoff = ataxiaTemp.bardDanceBackoff or {}
    ataxiaTemp.bardDanceBackoff[p.name] = { untilT = nowT + C.backoff, why = string.format("it did not land in %.1f s", age) }
    return nil, string.format("%s did not land in %.1f s: given up, not tried for %s s", p.name, age, C.backoff)
  end
  return p.name, age
end

-- One of OUR sends went (basher/001 ataxiaBasher_diagnoseNoteSent sees each). The first one after a dance is that dance's
-- own round; a later one that clears the balance queue (`cq all`, `queue addclearfull`: the shield's flush, the
-- bloodshield, the wand, Maran, a rider, the class cure) wiped the queued dance. That is not a dance that failed to land:
-- it is dropped with no backoff, and the next round asks again. True when it dropped one.
function ataxiaBasher_bardDanceNoteSent(line, who)
  local p = ataxiaTemp and ataxiaTemp.bardDancePending
  if type(p) ~= "table" then return false end
  if p.own then p.own = nil; return false end
  if not (ataxiaBasher_diagnoseLineDeletes and ataxiaBasher_diagnoseLineDeletes(line, "bal")) then return false end
  ataxiaTemp.bardDancePending = nil
  wSkip("dance", "%s wiped the queued %s (%s): asked again, no backoff", tostring(who or "a send"), p.name, tostring(line))
  return true
end

-- The game refused the action (trigger clean-up/015: "Your state of paralysis prevents you from doing that."). A dance
-- on its way is released at once, and waits `refused` s, not the whole backoff. True when one was waiting.
function ataxiaBasher_bardDanceRefused(why)
  local p = ataxiaTemp and ataxiaTemp.bardDancePending
  if type(p) ~= "table" then return false end
  local nowT = (getEpoch and getEpoch()) or 0
  ataxiaTemp.bardDancePending = nil
  ataxiaTemp.bardDanceBackoff = ataxiaTemp.bardDanceBackoff or {}
  ataxiaTemp.bardDanceBackoff[p.name] = { untilT = nowT + ataxiaBasher_BARD_DANCE.refused, why = "refused: " .. tostring(why) }
  return true
end

-- Is this round the hit of a pull? (mnemosyne/009 S.pullHitPending)
function ataxiaBasher_bardPullHit()
  local S = ataxia.mnemosyne and ataxia.mnemosyne.swarm
  return S and S.pullHitPending and S.pullHitPending() or false
end

-- The command to switch dance this round, or "" to swing. Every refusal is a decision-log row with its numbers.
-- `only`: the one dance that may go (the Hunter's Avatar asks for "hawkstep", basher/001 ataxiaBasher_lycanRound).
function ataxiaBasher_bardDance(sp, only)
  if not ataxiaBasher_towerBoon(mnemSongstep) then return wStr("dance", ataxiaBasher_boonWhy(mnemSongstep, "no Songstep boon")) end
  if ataxiaBasher.shielded then return wStr("dance", "a denizen shield is up: break it first") end -- break the shield first
  if type(target) ~= "number" then return wStr("dance", "the target is not a denizen") end
  if ataxia.afflictions and ataxia.afflictions.prone then return wStr("dance", "prone: a dance needs us standing") end
  -- A hit and run keeps the hit for its next ways in: a dance there was a trip with no hit at all, up to three times (2026-12-24).
  if ataxiaBasher_bardPullHit() then return wStr("dance", "a pull's hit is a swing: the dance waits for a round of a plain fight") end
  ataxiaTemp = ataxiaTemp or {}
  local C = ataxiaBasher_BARD_DANCE
  local nowT = (getEpoch and getEpoch()) or os.time()
  local waiting, age = ataxiaBasher_bardDanceWaiting(nowT)
  if waiting then
    return wStr("dance", "%s was sent %.1f s ago and has not landed: no other dance before it does", waiting, age)
  end
  local s = ataxiaBasher_bardDanceSituation(nowT)
  local dangerAt = tonumber(ataxiaTemp.bardDangerAt)
  s.calmFor = dangerAt and (nowT - dangerAt) or nil
  local want, pays, why, num = ataxiaBasher_bardDancePick(s)
  if type(num) == "table" and num.danger then ataxiaTemp.bardDangerAt = nowT end
  if not want then return wStr("dance", "%s", tostring(why)) end
  if only and want ~= only then return wStr("dance", "under the claws only %s goes, and the pick is %s: %s", only, want, tostring(why)) end
  if not pays then return wStr("dance", "%s", why) end
  local off = ataxiaTemp.bardDanceBackoff and ataxiaTemp.bardDanceBackoff[want]
  if type(off) == "table" and nowT < (tonumber(off.untilT) or 0) then
    return wStr("dance", "%s waits %.1f s more (%s): %s", want, off.untilT - nowT, tostring(off.why), why)
  end
  ataxiaTemp.bardDancePending = { name = want, at = nowT, own = true }
  ataxiaTemp.bardDanceWhy = why
  return BARD_DANCES[want].cmd .. sp
end

-- GMCP: the dance that lands, the dance that goes. The handler ids live on ataxiaTemp (never saved) and are
-- killed first on a reload, so they cannot stack.
ataxiaTemp = ataxiaTemp or {}
if registerAnonymousEventHandler then
  for _, k in ipairs({ "bardDanceAddHandler", "bardDanceRemoveHandler", "bardDanceListHandler" }) do
    if ataxiaTemp[k] and killAnonymousEventHandler then pcall(killAnonymousEventHandler, ataxiaTemp[k]) end
    ataxiaTemp[k] = nil
  end
  ataxiaTemp.bardDanceAddHandler = registerAnonymousEventHandler("gmcp.Char.Defences.Add", function()
    local add = gmcp and gmcp.Char and gmcp.Char.Defences and gmcp.Char.Defences.Add
    local name = type(add) == "table" and (add.name or add[1]) or add
    if type(name) == "string" and ataxiaBasher_bardDanceLanded then ataxiaBasher_bardDanceLanded(name) end
  end)
  -- A Remove is a LIST of names: a death removes about 20 at once (the Runewarden record, 10:06:37.902).
  ataxiaTemp.bardDanceRemoveHandler = registerAnonymousEventHandler("gmcp.Char.Defences.Remove", function()
    local rem = gmcp and gmcp.Char and gmcp.Char.Defences and gmcp.Char.Defences.Remove
    if type(rem) ~= "table" then rem = { rem } end
    for _, name in ipairs(rem) do
      if type(name) == "table" then name = name.name end
      if type(name) == "string" and ataxiaBasher_bardDanceLost then ataxiaBasher_bardDanceLost(name) end
    end
  end)
  -- A whole list that names no dance: none is up (a death, a login).
  ataxiaTemp.bardDanceListHandler = registerAnonymousEventHandler("gmcp.Char.Defences.List", function()
    local list = gmcp and gmcp.Char and gmcp.Char.Defences and gmcp.Char.Defences.List
    if type(list) ~= "table" or not ataxiaBasher_bardDanceListed then return end
    local names = {}
    for _, d in ipairs(list) do names[#names + 1] = type(d) == "table" and d.name or d end
    ataxiaBasher_bardDanceListed(names)
  end)
end

-- DEADLY FLOURISH (Mnemosyne boon, user-directed 2026-09-14): "Your bladedance flourish ability
-- now deals additional cutting damage to all denizens in your location when used on a denizen.
-- This can only occur once every 15 seconds." User: "if we have this boon, we should use
-- flourish every 15 seconds."
--
-- AB Flourish (Bladedance, wiki.achaea.com/Bladedance): `BLADE FLOURISH <target>`, 2.10s of
-- BALANCE, "Works against: Adventurers", "may not inflict any harm" -- in its base form it deals
-- NOTHING and exists to "advance two positions through the bladedance immediately (so from front
-- to back, side to front, back to side)". Three facts, each of which is a gate below:
--
--   * BALANCE, the same 2.10s as flick. So it REPLACES the swing; it cannot ride beside it (the
--     Songstep rule: equilibrium rides, balance replaces). A flourish round is a round with no
--     flick in it, and that is the price the user has decided the AoE is worth.
--   * Adventurers only. The BOON is the denizen permit, so `type(target) == "number"` gates it
--     exactly as Spirit Rend is gated -- without the boon a denizen flourish is a refusal that
--     still costs the balance.
--   * TWO POSITIONS. The whole bard basher is built around FOOTWORK -- the back-position damage
--     bonus (AB Footwork), doubled by Shadow Tempo -- and a flourish MOVES us:
--         front -> back   the best possible outcome: straight to the bonus position, skipping
--                         every front and side swing the tempo would have charged us
--         back  -> side   forfeits the remaining back swings but lands two hits from back again,
--                         where the natural cycle (back -> front) would be five away
--         side  -> front  the ONE bad case: two hits from back becomes five
--     So: NEVER FROM SIDE while the position is readable. That hold is bounded twice over -- the
--     dance itself carries us out of side after at most four hits (adagio), and
--     FLOURISH_SIDE_HOLD_MAX caps it in case `bardtempo` goes stale, because a hold released
--     only by a game line becomes a livelock the moment that line stops arriving (the Burning
--     Rooms rule, v4.7.167). An UNREADABLE position (nil/false) fires: the user's rule is "every
--     15 seconds", and a hold on a fact we cannot read is a hold we cannot justify.
--
-- THE BOON PATH NEEDS 2+ DENIZENS (v4.7.313). v4.7.302 removed the crowd gate at the user's
-- request ("regardless of the denizens in the room, 1 or 50"); on 2026-09-16, after a log of the
-- flourish firing every balance, the user restated the rule as "only use flourish with multiple
-- denizens and the boon, or in the front stance to get to the back stance (just once)". The later
-- instruction stands: the boon's AoE wants company, and the footwork policy covers the lone mob.
--
-- SEND-SIDE STAMP with the v4.7.129 in-flight hold, AND a confirmed line (the Draconic Rampage
-- shape exactly). The fire line, captured live 2026-09-15 (trigger highlighting/062):
--
--   "You weave a Soulpiercer through the air in a dazzling display, the music of your bladesong
--    sweeping forth to wash over Seasone the Industrious while your feet shift to a new stance."
--
-- `ataxiaBasher_bardFlourishConfirm` restarts the 15s from the LANDED moment (the queued flourish
-- can land a balance after the send stamp) and releases the in-flight hold. The send-side stamp
-- stays as a FLOOR rather than being replaced: the line does not contain the word "flourish",
-- wraps at the player's width, and prints for a flourish with or without the boon, so a missed
-- confirmation must cost one 15s window, never a re-fire every replay hold. (The word "flourish"
-- is deliberately not matched anywhere: the only "flourish" lines in the tree are HIGHSUN's --
-- "With a flourish of <weapon> you step smoothly into...", blade_dance/005 -- and an enemy bard's.)
local FLOURISH_CD = 15            -- the boon's own proc cooldown
local FLOURISH_HOLD = 4           -- replay window across the 0.3s re-queue loop (~two balances)
local FLOURISH_SIDE_HOLD_MAX = 10 -- longest we will wait at "side" for the dance to carry us on

-- FOOTWORK FLOURISH -- the boon-free policy (v4.7.311; the numbers are the game's since v4.7.562).
-- A flourish at a RETURN TO FRONT costs one balance of nothing and jumps to the back, so a cycle is
-- [flourish, the back hits]. Whether that pays is arithmetic, from two things:
--   * the tempo's cycle: front, side, back (ABADMIN 3159, captured 2026-11-13). Vivace is 1, 6, 3. The AB text
--     that was pasted on 2026-09-16 said 1, 6, 5, and with 5 a flourish always paid;
--   * the bonus of a back hit: 100% with Shadow Tempo. Without it no text has the number, so the package
--     measures it (ataxiaBasher_bardBackHit) and uses a guess of 50% until it has 20 pairs.
-- Vivace pays from a bonus of 56%, Adagio from 53%, Moderato from 88%, Allegro from 200%.
-- The tempo is read from `bardtempostance`, the GAME's own line, never from config: a Tempo the character has
-- not learned prints no line, leaves the stance at "none", and the policy stays off. ON by default since v4.7.312
-- (user: "We should flourish from the front to get to the back"); `bashflourish off` disables it, and
-- `bashflourish always` flourishes at every return to front, whatever the numbers say.
local DANCE = { vivace = { 1, 6, 3 }, adagio = { 4, 4, 3 }, moderato = { 3, 2, 2 }, allegro = { 2, 1, 1 } }
local BACK_GUESS, BACK_PAIRS, BACK_KEEP = 0.5, 20, 200
-- The rule that made a saved bonus. Until 2026-12-24 every damage row counted, the venom and the ticks too, and the saved bonus was 98% from 53 pairs
-- with none of our flicks among them (OURS): Vivace then paid a balance for a flourish at each front. A bonus of another rule is measured again.
local BACK_RULE = 2

-- The bonus of a back hit over a front or side hit (1 = twice the damage), and where the number is from.
function ataxiaBasher_bardBackBonus()
  if (ataxiaBasher_shadowTempo and ataxiaBasher_shadowTempo()) then return 1, "Shadow Tempo" end
  local m = ataxia.bardStuff and ataxia.bardStuff.backBonus
  if m and m.v ~= BACK_RULE then m = nil end
  if m and (m.n or 0) >= BACK_PAIRS then return m.sum / m.n, "measured, " .. m.n .. " back hits" end
  return BACK_GUESS, "a guess: " .. (m and m.n or 0) .. " of " .. BACK_PAIRS .. " back hits measured"
end

-- Damage for each balance in front hits: the dance alone, and with a flourish at each return to front.
function ataxiaBasher_bardDanceRates(stance, bonus)
  local d = DANCE[tostring(stance):lower()]
  if not d then return nil end
  local front, side, back = d[1], d[2], d[3]
  return 1 + bonus * back / (front + side + back), back * (1 + bonus) / (back + 1)
end

-- Called for every hit that the game prints ("Damage dealt", trigger 350). It compares a back hit with the mean of
-- the front and side hits on the SAME denizen by the same attack: the first damage row after the line of a flick or a punctuate
-- (basher/022 ataxiaAttackDps.firstRow), as the rows after it are the venom and the ticks. Critical hits, Shadow Tempo and the first
-- 0.5 s after the dance moved us are left out: we do not know if the move prints before or after its own hit.
function ataxiaBasher_bardBackHit(amount, _, crit)
  if crit or (ataxiaBasher_shadowTempo and ataxiaBasher_shadowTempo()) or type(target) ~= "number" then return end
  if not (ataxia_isClass and ataxia_isClass("bard")) then return end
  if bardtempo ~= "front" and bardtempo ~= "side" and bardtempo ~= "back" then return end
  local swing = ataxiaAttackDps and ataxiaAttackDps.firstRow and ataxiaAttackDps.firstRow()
  if swing ~= "flick" and swing ~= "punctuate" then return end
  amount = tonumber(amount)
  if not amount or amount <= 0 then return end
  ataxiaTemp = ataxiaTemp or {}
  if getEpoch() - (ataxiaTemp.bardPosAt or 0) < 0.5 then return end
  local t = ataxiaTemp.bardBase
  if not t or t.id ~= target then
    t = { id = target, by = {} }
    ataxiaTemp.bardBase = t
  end
  t.by[swing] = t.by[swing] or { sum = 0, n = 0 }
  t = t.by[swing]
  if bardtempo ~= "back" then
    t.sum, t.n = t.sum + amount, t.n + 1
    return
  end
  if t.n == 0 then return end
  local bonus = amount / (t.sum / t.n) - 1
  if bonus < -0.5 or bonus > 3 then return end -- another attack, or a hit that the denizen's death cut short
  ataxia.bardStuff = ataxia.bardStuff or {}
  local m = ataxia.bardStuff.backBonus
  if not m or m.v ~= BACK_RULE then m = { sum = 0, n = 0, v = BACK_RULE } end
  if m.n >= BACK_KEEP then m.sum, m.n = m.sum / 2, m.n / 2 end -- old hits fade
  m.sum, m.n = m.sum + bonus, m.n + 1
  ataxia.bardStuff.backBonus = m
end

function ataxiaBasher_bardFootworkFlourishPays()
  local mode = ataxia.bardStuff and ataxia.bardStuff.footworkFlourish
  if not mode then return false end
  if mode == "always" then return true end
  local alone, flourish = ataxiaBasher_bardDanceRates(bardtempostance or "none", (ataxiaBasher_bardBackBonus()))
  return alone ~= nil and flourish > alone
end

function ataxiaBasher_bardFlourish()
  ataxiaTemp = ataxiaTemp or {}
  -- ONCE PER VISIT TO THE FRONT (v4.7.313, from a live log). The footwork policy fires from FRONT
  -- only, and a live log showed it firing on EVERY balance: the position triggers could not read
  -- a multi-word denizen name (fixed in tempo/001-003), so `bardtempo` sat at "front" forever and
  -- "front" was true every round. The trigger fix removes the cause; this latch removes the
  -- CLASS of failure -- one flourish per arrival at the front, released only when the position is
  -- seen to LEAVE the front. A stuck flag now costs one balance, never every balance.
  if bardtempo ~= "front" then ataxiaTemp.bardFlourishFrontUsed = nil end
  local pullHit = ataxiaBasher_bardPullHit() -- a footwork flourish does no harm: never the hit of a pull
  -- THE BOON NEEDS A CROWD (v4.7.313, user: "only use flourish with multiple denizens and the
  -- boon, or in the front stance to get to the back stance"). v4.7.302 had removed this gate at
  -- the user's request; this is the later instruction and it stands. The count is read only on
  -- the boon path -- the footwork path is about position, not company.
  local boon = false
  if ataxiaBasher_towerBoon(mnemDeadlyFlourish) then
    if ataxiaTemp.giftGiver then return wNil("flourish", GUEST_HERE) end -- the footwork flourish too: with the boon each one hits the room
    local M = ataxia.mnemosyne
    local n = (M and M._denizenCount and M._denizenCount()) or 0
    boon = n >= 2
  end
  if ataxiaBasher.shielded then return wNil("flourish", "a denizen shield is up: break it first") end    -- break the shield first (the dance's rule)
  if type(target) ~= "number" then return wNil("flourish", "the target is not a denizen") end -- PvE only: the basher's targets are denizens
  local nowT = (getEpoch and getEpoch()) or os.time()
  local cmd = "blade flourish "..target

  -- In flight: replay verbatim until balance spends it. Stamping per rebuild would flip the
  -- queued line back to a flick before the flourish ever executed (the phantom-stamp trap).
  -- BEFORE the footwork reason is asked (2026-12-24): the pick itself ends that reason (the latch above), so the next rebuild sent a
  -- flick, and its `queue addclearfull` wiped the flourish: 85 of the 99 that went off balance on 2026-12-15 (OURS).
  -- A footwork flourish is replayed at the front only, and on the same denizen.
  local pend, step = tonumber(ataxiaTemp.bardFlourishPendingAt), ataxiaTemp.bardFlourishStepFor -- step: the denizen of a footwork one
  if pend and (nowT - pend) < FLOURISH_HOLD
     and (step == nil and boon or step ~= nil and step == target and bardtempo == "front" and not pullHit) then return cmd end
  ataxiaTemp.bardFlourishPendingAt, ataxiaTemp.bardFlourishStepFor = nil, nil

  local footwork = bardtempo == "front" and not ataxiaTemp.bardFlourishFrontUsed and not pullHit
    and ataxiaBasher_bardFootworkFlourishPays()
  if not (boon or footwork) then return wNil("flourish", "neither the boon with 2 or more denizens nor the footwork policy applies") end

  -- The 15s clock is the BOON's (its AoE proc cooldown); the footwork policy has no clock but the
  -- dance itself -- it fires once per return to front, however often that comes.
  if not footwork and (nowT - (tonumber(ataxiaTemp.bardFlourishAt) or 0)) < FLOURISH_CD then
    return wNil("flourish", "the boon's %d s clock: %.0f s left", FLOURISH_CD, FLOURISH_CD - (nowT - (tonumber(ataxiaTemp.bardFlourishAt) or 0)))
  end

  -- Footwork: never from side while readable, bounded (see above).
  if bardtempo == "side" then
    local since = tonumber(ataxiaTemp.bardFlourishSideSince) or nowT
    ataxiaTemp.bardFlourishSideSince = since
    if (nowT - since) < FLOURISH_SIDE_HOLD_MAX then return wNil("flourish", "at the side position: waiting for the dance to move us on (%.0f of %s s)", nowT - since, FLOURISH_SIDE_HOLD_MAX) end
  end
  ataxiaTemp.bardFlourishSideSince = nil

  if footwork then ataxiaTemp.bardFlourishFrontUsed = true end -- this front visit is spent
  local proc = boon and (nowT - (tonumber(ataxiaTemp.bardFlourishAt) or 0)) >= FLOURISH_CD -- this one does harm
  ataxiaTemp.bardFlourishStepFor = not proc and target or nil
  ataxiaTemp.bardFlourishAt = nowT
  ataxiaTemp.bardFlourishPendingAt = nowT
  return cmd
end

-- Flourish LANDED (trigger highlighting/062). Restart the boon's 15s from now -- the queued
-- flourish executes a balance after the pick's send stamp, so counting from the send would let
-- the next one go out early -- and release the in-flight replay. Not self-proving of the boon:
-- the base ability prints this line too, so the flag is NOT latched here.
function ataxiaBasher_bardFlourishConfirm()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.bardFlourishAt = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp.bardFlourishPendingAt, ataxiaTemp.bardFlourishStepFor = nil, nil
end

-- THE SWING, for the denizen `id`: the command, and why it is a punctuate (nil for the flick).
--   * A DENIZEN SHIELD IS UP: `blade punctuate <id> nomos`, one attack (2026-12-24). Punctuate goes past the shield (ABADMIN 3158), a flick is
--     blocked by it (3211), and the nomos refrain breaks it (3175) before the blade lands (3172). It costs BALANCE (3158: 2.00 s; OURS: 1.8 to
--     1.9 s), so the flick that followed it in the same round until then never ran: our next rebuild wiped it.
--   * PSYCHIC IS TAXED: the `bashpunctuate` toggle, a ripple that suppresses psychic damage (Blank Mind: 33% less, v4.7.187), or a denizen
--     that CONSIDER has shown to resist it (v4.7.306). Punctuate is cutting, a flick is psychic.
--   * The refrain with no shield up: `paean` with the Warmarch boon (it then hits a denizen, +100% psychic), on the punctuate too: the
--     refrain costs nothing more, and nomos does nothing to a denizen with no shield. Else nomos.
function ataxiaBasher_bardSwing(id)
  if ataxiaBasher.shielded then
    return "blade punctuate " .. id .. " nomos", "a denizen shield is up: punctuate goes past it, and nomos breaks it"
  end
  local M = ataxia and ataxia.mnemosyne
  local why
  if ataxia.bardStuff and ataxia.bardStuff.bashPunctuate then why = "the bashPunctuate toggle is on"
  elseif M and M.damageNulled and M.damageNulled("psychic") then why = "a ripple suppresses psychic damage"
  elseif ataxiaBasher_targetResists and ataxiaBasher_targetResists("psychic") then why = "the denizen resists psychic" end
  return "blade " .. (why and "punctuate " or "flick ") .. id .. (ataxiaBasher_towerBoon(bardWarmarch) and " paean" or " nomos"), why
end

-- A FLOURISH THAT A PULL OR THE LAST SWING KEPT (basher/001 ataxiaBasher_refreshHit, ataxiaBasher_swingOf; 2026-12-24). It does harm once in
-- 15 s and with Deadly Flourish only, so the next way in swings, unless the boon is ready again.
function ataxiaBasher_bardKept(piece)
  local id = piece:match("^blade flourish (%d+)$")
  if not id then return piece end
  local nowT = (getEpoch and getEpoch()) or os.time()
  if ataxiaBasher_towerBoon(mnemDeadlyFlourish) and nowT - (tonumber(ataxiaTemp and ataxiaTemp.bardFlourishAt) or 0) >= FLOURISH_CD then return piece end
  return (ataxiaBasher_bardSwing(id))
end

-- The Bard round's rungs in order: one attack a round, each costs balance (the battlerage rides in front of all of them).
local BARD_LADDER = { "dance", "flourish", "punctuate", "flick" }

function ataxiaBasher_bardBashing()
   local command = ""
   local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
   if W then W.useLadder("basher.Bard", BARD_LADDER) end
   if bardNeedRapierWield then
      bardNeedRapierWield = false
      command = command.."wield right rapier;wield left shield"..ataxia.settings.separator
   end
    command = command..ataxiaBasher_assembleBattlerage()

    -- Songstep: a dance costs a BALANCE (2.3 s OURS), so on a switching round it REPLACES the swing
    -- (the battlerage above still rides -- that is rage, not balance). Returns "" on every
    -- other round, which is almost all of them: the dance is a state we hold, not a rider.
    -- After the send, basher/001 holds the rounds until it lands (ataxiaBasher_bardDanceWaiting).
    local dance = ataxiaBasher_bardDance(ataxia.settings.separator)
    if dance ~= "" then
       if W then W.pick("dance", "Songstep: the dance replaces the swing; %s", tostring(ataxiaTemp.bardDanceWhy or dance)) end
       return command..dance:gsub(ataxia.settings.separator.."$", "")
    end

    -- Deadly Flourish: the same rule as the dance -- BALANCE, so on a flourish round it REPLACES
    -- the flick (the battlerage above still rides). The dance switch outranks it because a
    -- dance is a state we then hold for a whole fight and its window is the rarer one.
    local flourish = ataxiaBasher_bardFlourish()
    if flourish then
       if W then W.pick("flourish", "the flourish replaces the swing (the boon's crowd proc or the footwork policy)") end
       return command.."wield right rapier;wield left shield;"..flourish
    end

    -- The swing (ataxiaBasher_bardSwing). Compose and tempo are handled at bash start and by the timer.
    local atk, punct = ataxiaBasher_bardSwing(target)
    if W then
       if punct then
          W.pick("punctuate", "%s", punct)
       else
          W.skip("punctuate", "no shield, no toggle, no psychic suppression, no psychic resistance")
          W.pick("flick", "%s", ataxiaBasher_towerBoon(bardWarmarch) and "the Warmarch boon: flick on the paean refrain" or "the default swing: flick on nomos")
       end
    end
    command = command.."wield right rapier;wield left shield;"..atk

   return command
end

-- The Blademaster round's rungs: the main attack, in the order of the if chain at the end. The shin
-- spenders (phoenix, augment, storm, infuse) ride beside it; each is a skip when refused and is named
-- in the pick's reason when taken.
local BM_LADDER = { "raze (rage)", "raze", "slash" }

function ataxiaBasher_blademasterBashing()
	local command, sp = "", ataxia.settings.separator
	local brage = ataxiaBasher_assembleBattlerage()
	local raze = ataxiaBasher.battlerage.Blademaster.raze
	local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
	local riders = W and {} or nil
	if W then W.useLadder("basher.Blademaster", BM_LADDER) end
	-- Has something in this round already claimed the shin/equilibrium slot? See the
	-- Divine Thunder block below for why one round may only ever hold one of them.
	local shinSpent = false
	-- The augment (4 s to activate, user 2026-08-12) and the storm (4.00 s eq) cost the swing their
	-- time, and so the step out that rides it: neither goes while an escape owns the equilibrium
	-- (ataxiaBasher_classRiderHeld). PHOENIX is not held: ABADMIN 321 has no cost line (UNVERIFIED free), and it is the
	-- full heal at low health.
	local eqHeld = riderHeld("shin augment", "shin storm")

	-- White Heaven's Shattered Star boon (Mnemosyne): multislash strikes 3 EXTRA times
	-- (6 total), so it out-damages the single drawslash -- swap to it while the boon is up.
	-- bmShatteredStar is set by the BOONS-list trigger / boon-claim alias and reset each run (mirrors bardWarmarch); nil/false -> drawslash.
	-- Not for the hit of a pull (2026-12-24): the step out waits for the swing's balance, 4.50 s against 2.50 s (ABADMIN, BASE).
	local SW = ataxia.mnemosyne and ataxia.mnemosyne.swarm
	local pullHit = SW and SW.pullHitPending and SW.pullHitPending() or false
	local slashVerb = ataxiaBasher_towerBoon(bmShatteredStar) and not pullHit and "multislash" or "drawslash"

	-- SHIN PHOENIX -- the emergency reset, and it outranks every other shin spender (v4.7.269).
	--
	-- AB 321: `SHIN PHOENIX`, self, requires 80 shin and CONSUMES ALL OF IT, "cleansed almost all
	-- ailments and afflictions" -- and, user-confirmed 2026-08-12, it also RETURNS US TO FULL
	-- HEALTH. The AB states only the cleanse, so the heal is knowledge its text does not carry and
	-- is the reason this is worth automating at all: a full reset for 80 shin is the strongest
	-- button in the kit, and it is what the infuse budget below exists to protect.
	--
	-- FIRST IN THE ROUND, deliberately. There is no round planner here -- shin priority is
	-- hardcoded position, and the augment used to win simply by being written first. Phoenix must
	-- outrank it: at 10% HP a 20% damage reduction is not the answer, and since Phoenix takes the
	-- whole pool it cannot share a round with anything.
	--
	-- `hpp > 0` IS NOT REDUNDANT. A zero reading means BLACKOUT -- vitals unknown, not nearly dead
	-- -- which ataxiaBasher_dangerLevel already encodes as `if hpp == 0 then return "wait" end`. A
	-- bare `hpp <= 10` would empty the shin pool every time we lose sight of our own health.
	--
	-- NOT THE ONLY ORDER since 2026-12-24: ataxiaBasher_bmPhoenixNow (the end of this file, asked by basher/024) sends it at once, also while no
	-- round goes. The copy in this round stays for a game in which it does need balance (UNVERIFIED).
	--
	-- No cooldown stamp and no confirm line: consuming ALL shin means the `>= 80` gate is its own
	-- re-fire guard, and our own cast line is uncaptured (the only phoenix trigger in the tree,
	-- passive_active/010, is the OPPONENT-side line for an enemy Blademaster).
	local phoenixGoes = false
	if not shinSpent then
		-- The gate is ataxiaBasher_bmPhoenixDue (the end of this file; the Avatar's riders ask it too): the estimate while health is hidden (basher/018)
		local phoenixDue, hpp = ataxiaBasher_bmPhoenixDue()
		if phoenixDue then
			command = command.."shin phoenix"..sp
			if ataxia_fullHealSent then ataxia_fullHealSent() end
			shinSpent, phoenixGoes = true, true
			if riders then riders[#riders + 1] = "shin phoenix" end
			ataxiaBasher_bmPhoenixSay(hpp)
		elseif W then
			W.skip("shin phoenix", "%s", hpp == 0 and "health reads 0 (blackout), not nearly dead"
				or hpp > ataxiaBasher_bmPhoenixLine() and ("health " .. hpp .. "% is above the " .. ataxiaBasher_bmPhoenixLine() .. "% line")
				or ("shin " .. ataxiaBasher_shinNow() .. " is under 80"))
		end
	end

	-- Bladed Reflexes boon (Mnemosyne): "You take 20% reduced damage while your reflexes are
	-- augmented with Shin energy via your Shindo augment ability." SHIN AUGMENT <ALL|amount>
	-- (AB 316) channels shin into the reflex augment, tracked as the `bodyaugment` defence.
	--
	-- THE MECHANIC, user-confirmed 2026-08-12 (none of it is in AB 316):
	--   * duration SCALES with the shin spent -- roughly 10 seconds at the bottom to ~1.5 minutes
	--     at the top -- but the CURVE IS UNKNOWN. It is explicitly NOT 1 shin = 1 second.
	--   * 4 SECONDS TO ACTIVATE, in all cases: a fixed overhead, not proportional to the spend.
	--   * when it ENDS it goes on COOLDOWN EQUAL TO THE DURATION IT WAS UP FOR.
	--
	-- The old default of 3 is wrong regardless of the curve -- it sits at or under the 10s floor,
	-- which is what the v4.7.126 log showed when `shin augment 1` visibly dissipated 12ms later.
	-- 20 is a provisional middle, NOT a computed optimum: choosing properly needs the curve, which
	-- is what `bash shinprobe` (basher/012) is for -- it records every (spend -> measured duration)
	-- pair from live play, the same way the rage probe measures a damage threshold.
	--
	-- What the mechanic already tells us without the curve: because the cooldown equals the
	-- duration, uptime can never exceed 50% however much is spent, and the 4s activation is a
	-- fixed tax that a SHORT augment pays proportionally more of. So the useful range is bounded at
	-- both ends, and the question the probe answers is where in it the shin is best spent.
	--
	-- THE COOLDOWN NEEDS NO CURVE. "Equal to the duration it was up for" is directly OBSERVABLE:
	-- watch the `bodyaugment` defence, time up -> down, and hold for exactly that long. That is
	-- what the block below does, and it is why this is correct today despite the unknown.
	--
	-- DELIBERATELY EXEMPT FROM THE SHIN FLOOR (user rule): this may spend below the 90 the infuse
	-- budget protects, and therefore below Phoenix's 80. That is the right trade -- 20% damage
	-- reduction held continuously beats banking a panic button we may never need -- and the
	-- ORDERING resolves the conflict on its own: Phoenix is evaluated above this block, so at 10%
	-- HP it claims the pool and the augment never runs. Only while healthy can the augment take us
	-- under Phoenix's floor, and while healthy is exactly when that does not matter.
	--
	-- Gated on the GMCP-tracked defence (expiry arrives via Char.Defences.Remove, no duration
	-- guessing) plus an attempt-hold so the channel wind-up isn't respammed every swing. The hold
	-- is 7s, not 5: a live capture recorded a ~6s re-augment lockout ("Regardless of your skill,
	-- augmenting yourself with shin energy so soon would be fatal") whose refusal line has no
	-- trigger, so a 5s hold walked into a rejection nothing could see. Flag mirrors
	-- bmShatteredStar (claim alias + BOONS row trigger 019, reset each run).
	-- `not shinSpent` and the APPEND are both new in v4.7.269, and both were latent traps rather
	-- than style: this block used to be the first thing in the round, so it needed neither. It had
	-- no shinSpent check because nothing could precede it, and it wrote `command = "shin augment "..`
	-- -- an ASSIGNMENT -- which silently DESTROYS anything already in the buffer. Putting Phoenix
	-- above it exposed both at once: the phoenix was built and then thrown away, and the round went
	-- out with the augment alone. A "one spender per round" rule enforced by position alone breaks
	-- the moment the positions change.
	-- Honour the COOLDOWN without knowing the duration curve. As of v4.7.271 the game tells us both
	-- edges -- `The shin energy enhancing your body dissipates.` starts it and `You may augment
	-- yourself with shin energy once again.` ends it (triggers highlighting/053-054) -- so this
	-- usually returns 0 and the derived wait is only the backstop for a missed line. It still feeds
	-- the probe, so every cycle we live through becomes a data point.
	local augCdUntil = ataxiaBasher_bmAugmentWatch and ataxiaBasher_bmAugmentWatch() or 0
	local nowAug = (getEpoch and getEpoch()) or os.time()
	if W then
		if shinSpent then W.skip("shin augment", "phoenix took the shin")
		elseif not ataxiaBasher_towerBoon(bmBladedReflexes) then W.skip("shin augment", ataxiaBasher_boonWhy(bmBladedReflexes, "no Bladed Reflexes boon"))
		elseif ataxia.defences and ataxia.defences.bodyaugment then W.skip("shin augment", "the reflex augment is already up")
		elseif nowAug < augCdUntil then W.skip("shin augment", "the post-drop cooldown: %.0f s left", augCdUntil - nowAug)
		elseif ataxiaTemp.bmAugmentAttempted then W.skip("shin augment", "an augment was tried less than 7 s ago")
		end
	end

	if not shinSpent and not eqHeld and ataxiaBasher_towerBoon(bmBladedReflexes)
		 and not (ataxia.defences and ataxia.defences.bodyaugment)
		 and nowAug >= augCdUntil -- the post-drop cooldown, MEASURED (see the watcher)
		 and not ataxiaTemp.bmAugmentAttempted then
		local shin = ataxiaBasher_shinNow()
		local amt = tonumber(ataxiaBasher.bmAugmentAmount) or 20
		if shin >= amt then
			ataxiaTemp.bmAugmentAttempted = true
			-- 7s covers the 4s activation with margin. It is only the ATTEMPT hold; the real
			-- post-drop wait is the measured cooldown above, which can be up to ~90s -- retrying
			-- every 7s through that would have been a rejected command a dozen times over.
			tempTimer(7, [[ataxiaTemp.bmAugmentAttempted = nil]])
			ataxiaTemp.bmAugmentSpent = amt -- what this cycle cost, for the probe
			command = command.."shin augment "..amt..sp
			shinSpent = true
			if riders then riders[#riders + 1] = "shin augment" end
		elseif W then
			W.skip("shin augment", "shin %s is under the %s the augment spends", shin, amt)
		end
	end

	-- Divine Thunder Cataclysm: an EQUILIBRIUM room nuke that rides ahead of the balance swing.
	-- NOT FREE (v4.7.553): the swing waits for its equilibrium (kb/mechanics/balance-and-queueing.md, "An equilibrium rider is not free");
	-- kept: a room hit in a crowd, on its own cooldown. Self-gates on the boon, the crowd, shin and its
	-- own cooldown, returning "" whenever any of those says no.
	--
	-- ONE SHIN SPENDER PER ROUND (v4.7.193, Codex). The previous note here said the storm
	-- "sits queued behind the augment channel and can be wiped by the next addclearfull",
	-- and called that tolerable. That model was wrong in a way that mattered: the whole
	-- `;`-chain is ONE queue entry, so when it fires both commands execute back to back in
	-- the same instant. `shin augment` takes the equilibrium and `amt` shin, and the storm
	-- lands on the very next command with neither -- a DETERMINISTIC rejection, not a race
	-- we sometimes lose. And the shin arithmetic fails even where the equilibrium would
	-- not: the storm's `shin >= 30` gate reads the pool BEFORE the augment spends from it,
	-- so at 32 shin both pass their own gate and only the first can actually pay.
	--
	-- Worse, `bmShinStormAt` is stamped on SEND, so the rejected cast still bought a 4s
	-- cooldown. Skipping the call entirely (rather than discarding its result) is the point
	-- -- the stamp lives inside the helper, so calling it at all is what costs us.
	-- ONE shin/equilibrium spender per round (v4.7.193), and as of v4.7.195 the storm itself
	-- is a CHOICE of damage type -- thunderstorm (electric) or blizzard (cold), identical in
	-- cost, so the picker takes whichever the ripple is not suppressing.
	local storm = (not shinSpent and not eqHeld) and ataxiaBasher_bmShinStorm(sp) or ""
	if W then
		if storm ~= "" then riders[#riders + 1] = "shin storm"
		elseif shinSpent and not eqHeld then W.skip("shin storm", "one shin spender per round: phoenix or the augment took it") end
	end

	-- THE SHIN BUDGET (v4.7.269, user rule: "only infuse if above 90 shin").
	--
	-- `infuse` was the ONLY shin spender in this function with no arithmetic behind it -- no cost
	-- check, no hold, no cooldown, no place in the one-spender rule -- and the only one that fired
	-- on EVERY round, which makes it plausibly the largest sustained draw in the whole economy.
	--
	-- 90 IS DERIVED, NOT ARBITRARY: Phoenix needs 80, so infusing only above 90 means that after
	-- paying for one infuse we still hold more than 80. An infuse can therefore never be the action
	-- that takes Phoenix off the table. Keep that relationship in mind before tuning either number.
	--
	-- The cost is 5 shin (ABADMIN 242, 247, 250, 253). OURS 2026-12-24: a swing in Sanya gave 3 or 4 back, so an infused swing is about 1 down.
	--
	-- Only in the tower: elsewhere nothing is saved for, and every draw is infused.
	--
	-- ONE CHARGE FOR EACH DRAW, AS A COMMAND OF ITS OWN (v4.7.857; ataxiaBasher_bmInfuseDue below holds the gate and the facts, ataxiaBasher_bmInfuse
	-- only chooses the element). The free raze is no swing.
	local freeRaze = ataxiaBasher.shielded and not (ataxiaBasher.rageraze and ataxia.vitals.rage >= 17 and not ataxiaBasher_brBlocked())
	local infuse = ""
	local due, notDue, shinHeld = ataxiaBasher_bmInfuseDue(slashVerb == "multislash")
	if phoenixGoes then
		if W then W.skip("infuse", "the phoenix of this round spends all the shin") end
	elseif freeRaze then
		if W then W.skip("infuse", "this round is the free raze, no swing") end
	elseif due then
		local element = ataxiaBasher_bmInfuse()
		infuse = "infuse " .. element .. sp
		-- `aconfig bashround alias`: this text is the body of an alias and runs when the queue reaches it, so it keeps the infusion until the charge line.
		if not (ataxiaBasher_bashMode and ataxiaBasher_bashMode() == "alias") then ataxiaTemp.bmInfuseSentAt = getEpoch() end
		if riders then riders[#riders + 1] = "infuse " .. element end
	elseif W then
		W.skip("infuse", "%s", notDue)
	end
	if not phoenixGoes and shinHeld and ataxia.mnemosyne and ataxia.mnemosyne.damageNulled
		 and ataxia.mnemosyne.damageNulled("cutting") and not ataxiaTemp.bmCuttingWarned then
		-- SAY IT OUT LOUD, once per ripple. Our base bashing damage IS physical cutting, so under a
		-- ripple that suppresses it the infuse stops being a bonus and becomes the only real damage
		-- we have -- and the user's rule is that the floor holds anyway, so we are knowingly
		-- swinging into a resistance to keep Phoenix available. A deliberate trade the log never
		-- mentions is indistinguishable from a bug, and this is the one place to mention it.
		ataxiaTemp.bmCuttingWarned = true
		if ataxiaBasher_dsAlert then
			ataxiaBasher_dsAlert("<indian_red>cutting damage is suppressed this ripple<reset> and shin is"
				.. " below " .. (tonumber(ataxiaBasher.bmInfuseAt) or 90) .. " -- holding it for PHOENIX."
				.. " <a_darkmagenta>infuse manually if you would rather have the damage.")
		end
	end

	-- MULTISLASH IS `MULTISLASH <target>` AND NOTHING ELSE (2026-12-24): ABADMIN 251 gives that syntax and "does not permit an accompanying strike".
	local slash = slashVerb.." "..target..(slashVerb == "multislash" and "" or " sternum")

	local riderText = riders and (#riders > 0 and table.concat(riders, ", ") or "none") or ""
	if ataxiaBasher.shielded then
		if not freeRaze then
			if W then W.pick("raze (rage)", "a denizen shield is up, rageraze is on and rage %s is 17 or more; riders: %s", ataxia.vitals.rage, riderText) end
			command = command..raze..sp..infuse..slash
		else
			if W then
				W.skip("raze (rage)", "%s", ataxiaBasher.rageraze and ("rage " .. tostring(ataxia.vitals.rage) .. " is under 17, or we are indifferent") or "the rageraze setting is off")
				W.pick("raze", "a denizen shield is up: the free raze strips it; riders: %s", riderText)
			end
			command = command.."raze "..target..sp..brage
		end
	else
		if W then
			W.skip("raze (rage)", "no denizen shield up")
			W.skip("raze", "no denizen shield up")
			W.pick("slash", "%s: the default swing; riders: %s", slashVerb, riderText)
		end
		command = command..storm..brage..sp..infuse..slash
	end

	return command
end

-- BLADEMASTER INFUSE PICKER (v4.7.186). Shindo INFUSE sets the damage type our slashes
-- deal, and the tower can suppress a damage type for a whole ripple:
--     Null Magic:   All magic damage you deal is reduced by 33%.
-- Losing a third of our damage for the whole wave is a lot to pay for a hardcoded element,
-- and unlike most affixes this one we can simply step around -- there are four infuses and
-- the affix only nulls one type.
--
--   infuse fire      -> fire damage
--   infuse void      -> MAGIC damage
--   infuse lightning -> ELECTRICITY damage
--   infuse ice       -> COLD damage
--
-- Note the two that do not match their own name: VOID deals magic and ICE deals cold, so a
-- "Null Magic" ripple must move us off VOID, not off some element called magic. Mapping
-- element -> damage type here rather than assuming they are the same word is the whole
-- point of the function.
--
-- Synonyms are accepted per type because only the "magic" wording has been seen live; the
-- others are inferred from the damage types Achaea uses, and a miss would silently leave us
-- infusing the suppressed element.
local BM_INFUSE = {
  fire      = { "fire" },
  lightning = { "electricity", "electric", "lightning" },
  ice       = { "cold", "ice", "frost" },
  void      = { "magic", "void" },
}

-- CURRENT SHIN, one accessor (v4.7.269). This two-line expression was copy-pasted verbatim at
-- three call sites (the augment block, thunderstorm, blizzard) and the shin budget below would have
-- made it four.
--
-- The `ataxia.vitals.class` fallback those copies carried is DEAD and is deliberately not
-- reproduced: `blademaster.getShin()` is declared unconditionally regardless of class and returns
-- `0` rather than nil when the charstat is missing -- and `0` is truthy in Lua, so the `or` branch
-- could never run. That matters because it hides the failure mode: if Achaea ever rewords the
-- `Shin:` charstat, shin reads 0, the augment and both storms gate themselves off, and (before this
-- version) `infuse` carried on firing unpriced. One accessor makes that one place to fix.
--
-- Never nil, so callers may compare directly.
function ataxiaBasher_shinNow()
  if blademaster and blademaster.getShin then
    return tonumber(blademaster.getShin()) or 0
  end
  return 0
end

-- Preference order, tunable via ataxiaBasher.bmInfusePrefs.
--
-- LIGHTNING FIRST (v4.7.269, user-directed). The old order led with `fire`, and that was never a
-- damage judgement: v4.7.186 introduced this function to replace a hardcoded `infuse fire` and put
-- fire first purely so an unaffected ripple behaved exactly as before. That caution has outlived
-- its purpose -- and the class's own PvP offense has always disagreed with it, since
-- the old PvP script (deleted in v4.7.591) infused LIGHTNING in every branch. The PvE basher
-- was the odd one out.
local BM_INFUSE_ORDER = { "lightning", "fire", "ice", "void" }

-- A MASTERY THAT WE HOLD GOES FIRST (v4.7.857): "Your cold damage is increased by 15%" and so on (010_Boon_Seed). OURS 2026-12-24: Cold Mastery was held
-- and all 73 infusions up to the Iceproof ripple were lightning. Below a known weakness of the denizen, and never into a damage type that is suppressed or resisted.
local BM_MASTERY = { lightning = "electric mastery", fire = "fire mastery", ice = "cold mastery", void = "arcane mastery" }
local function masteryFirst(M)
  local held = M and M._heldBoons and M._heldBoons()
  if not held or not next(held) then return BM_INFUSE_ORDER end
  local have, order = {}, {}
  for name in pairs(held) do have[tostring(name):lower()] = true end -- a claim typed by hand keeps its own capitals ("cold Mastery")
  for _, element in ipairs(BM_INFUSE_ORDER) do if have[BM_MASTERY[element]] then order[#order + 1] = element end end
  for _, element in ipairs(BM_INFUSE_ORDER) do if not have[BM_MASTERY[element]] then order[#order + 1] = element end end
  return order
end

-- ONE CHARGE FOR EACH DRAW (v4.7.857). ABADMIN 247: "A weapon so empowered will strike as lightning the next time it is drawn", 5 shin.
--   * THE CHARGE STAYS IN THE BLADE AND NEEDS NO BALANCE (OURS, kb/raw/logs/2026-08-19_leviticus_blademaster-vs-sentinel_loss_Sentinel.txt): a slash at row
--     302, the infusion at row 309, balance back at row 338, and the next slash (row 398) struck as lightning (row 401).
--   * THE WORD IN THE ATTACK (`drawslash 1 infuselightning sternum`, announcement 174; our form from v4.7.273 to v4.7.856) IS LOST IN THE GAME'S QUEUE: a swing
--     sent off balance came back as "drawslash 1 sternum was added to your balance queue." OURS 2026-12-24: 1,940 such answers in one wade,
--     none with it; 203 of the 930 swings had it, those that ran at once. A plain round was 1,074 base damage, an infused one 1,247.
-- So `infuse <element>` goes as its own command, once for each draw: not while the blade is charged. The game's lines say it (trigger Blade Charge):
-- charged at "You tap into your reserves of Shin, ..." and at "Your blade is already empowered with that infusion.", empty at our next draw. Without that
-- memory the command would go with each round that we rebuild (three a second), which is why v4.7.273 had left this form.
-- A RETALIATION STRIKE ("With a swift turn, you draw your blade from its scabbard ...") KEEPS THE CHARGE (the same log: rows 25, 193, 231, then 306).
-- Where the draw's line does not reach us, the memory is short; a needless infusion costs one command, for the game refuses it:
--   * BLACKOUT hides the line of the draw and shows the one of the infusion (OURS, record of 2026-12-24 19:50:39): no memory, we ask once a second;
--   * MULTISLASH: its line was never captured (live check 952), and its balance is 4.50 s BASE: 3 s;
--   * anything else: 10 s.
local CHARGE_STALE, CHARGE_MULTI, CHARGE_GAP = 10, 3, 1
function ataxiaBasher_bmCharge(charged)
  ataxiaTemp = ataxiaTemp or {}
  if charged and ataxia and ataxia.afflictions and ataxia.afflictions.blackout then return end
  ataxiaTemp.bmChargedAt = charged and getEpoch() or nil
  ataxiaTemp.bmInfuseSentAt = nil
end
-- Does an infusion go now? `multi`: the swing is a multislash. False with the reason; the third value: the shin is held for phoenix.
function ataxiaBasher_bmInfuseDue(multi)
  local now, line = getEpoch(), tonumber(ataxiaBasher.bmInfuseAt) or 90
  if ataxiaBasher.inMnemosyne and ataxiaBasher_shinNow() <= line then
    return false, ("shin %s is not above the %s line: held for phoenix"):format(ataxiaBasher_shinNow(), line), true
  end
  if now - (tonumber(ataxiaTemp.bmChargedAt) or -99) < (multi and CHARGE_MULTI or CHARGE_STALE) then return false, "the blade is charged" end
  if now - (tonumber(ataxiaTemp.bmInfuseSentAt) or -99) < CHARGE_GAP then return false, "the infusion was sent less than 1 s ago" end
  return true
end

function ataxiaBasher_bmInfuse()
  local M = ataxia and ataxia.mnemosyne
  local nulled = M and M.damageNulled
  local order = ataxiaBasher.bmInfusePrefs or (ataxiaBasher.inMnemosyne and masteryFirst(M)) or BM_INFUSE_ORDER
  local first
  -- THE MOB'S OWN RESISTANCES ROUTE THE ELEMENT TOO (v4.7.306): a WEAKNESS the database knows
  -- outranks the preference order outright, and an element the mob RESISTS is skipped exactly as
  -- an affix-suppressed one is. Same query shape as the affix (`damageNulled` per type), same
  -- fall-through: if everything is resisted or suppressed the first preference still goes out,
  -- because a resisted infuse beats no infuse.
  local weakTo, resists = ataxiaBasher_targetWeakTo, ataxiaBasher_targetResists
  if weakTo then
    for _, element in ipairs(order) do
      for _, t in ipairs(BM_INFUSE[element] or {}) do
        if weakTo(t) and not (nulled and M.damageNulled(t)) then return element end
      end
    end
  end
  for _, element in ipairs(order) do
    local types = BM_INFUSE[element]
    if types then
      first = first or element
      local suppressed = false
      for _, t in ipairs(types) do
        if (nulled and M.damageNulled(t)) or (resists and resists(t)) then suppressed = true; break end
      end
      if not suppressed then return element end
    end
  end
  -- Every element suppressed (or a garbage prefs list): fall back to the first valid one
  -- rather than returning nil, which would drop the infuse from the attack string entirely.
  -- `first` covers any usable list, so the literal is only reached when bmInfusePrefs is garbage
  -- (no recognised element at all). Match the head of BM_INFUSE_ORDER so the last resort agrees
  -- with the module's own first choice.
  return first or "lightning"
end

-- Depthswalker OWNS its battlerage (the Psion/Golden Dragon pattern). Unlike those two
-- this was NOT the missing-fire-line bug -- triggers 330:43 and 331:43 do carry the
-- Shadow Drain / Shadow Lash lines. The rotation was dead for a different reason: the
-- SHARED culling branch (001_Bashing_Functions) heads the elseif chain and excludes only
-- Bard/Blademaster/Magi/Psion, so with `bash culling on` Depthswalker returned "" on
-- every round below 36 rage and neither drain nor lash ever fired. Owning the rotation
-- (plus excluding DW there) fixes that, and wires the FOUR denizen-legal abilities the
-- old two-ability config never touched.
--
-- Every ability in the DW battlerage kit is "Works on: Denizens" (AB) -- unusually, the
-- whole kit is PvE-legal:
--   Drain 14r/16s  Nakail 17r (raze)  Curse 24r/35s (AEON)  Erasure 25r/23s
--   Boinad 32r/38s (CHARM 7s)  Lash 36r/23s
--
-- Priority: culling reap > Erasure (only when the mob actually carries weakness/amnesia
-- -- it CONSUMES one for a damage spike, and DW can apply neither itself, so solo it
-- costs nothing and never fires; it lights up beside a Blademaster's Nerveslash or a
-- Golden Dragon's Psidaze) > Curse (denizen AEON = every mob action slowed = the biggest
-- incoming-damage cut in the kit) > Boinad (opt-in crowd charm) > Lash > Drain filler.
local DW_BR = {
  { key = "erasure", cmd = "chrono erasure", rage = 25, cd = 23, needsAff = true },
  -- NO banking for curse (v4.7.145, measured): the live log timed denizen aeon at ~5.6s
  -- against curse's 35s cooldown -- about 16% uptime. Holding 24 rage back and skipping
  -- the cheap filler to guarantee that window loses more damage than the mitigation
  -- saves, so curse fires when affordable and otherwise yields to Lash/Drain.
  -- `control`: chrono curse applies AEON -- the mob acts once per lengthy balance. The
  -- archetypal attack-slower, so it leads the rotation against a control-first denizen.
  { key = "curse",   cmd = "chrono curse",   rage = 24, cd = 35, skipIfAff = "aeon", slows = true },
  { key = "boinad",  cmd = "intone boinad",  rage = 32, cd = 38, optIn = true, word = true, multi = true, skipIfAff = "charm" },
  { key = "lash",    cmd = "shadow lash",    rage = 36, cd = 23 },
  { key = "drain",   cmd = "shadow drain",   rage = 14, cd = 16 },
}

-- Confirmation hook (the gdragonConfirm shape): a captured fire line restarts the
-- cooldown from the LANDED moment and releases the in-flight hold.
function ataxiaBasher_dwConfirm(key)
  local nowT = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp.dwBrAt = ataxiaTemp.dwBrAt or {}
  ataxiaTemp.dwBrAt[key] = nowT
  local pend = ataxiaTemp.dwBrPending
  if pend and pend.verb == key then ataxiaTemp.dwBrPending = nil end
end

local function dwHasAff(aff)
  return ataxiaBasher_dsHasAff and ataxiaBasher_dsHasAff(target, aff) or false
end

-- THE CULLING BLADE IS HELD LIKE EVERY PICK (v4.7.804). `reap` armed the shared 1 s cooldown and was not held, so the next three rebuilds
-- (0.3 s each) had no battlerage. Where the whole round is ONE queue entry (`aconfig bashround alias`) that took the reap out before it ran.
-- On the default raw delivery Mudlet splits the round, the reap goes at once, and the hold only repeats it until the fire line.
-- The hold ends when the blade fired (trigger 342), the target changed, the area hit is held, or the rage that was to pay is gone (a rage
-- raze) and no free charge was meant to.
function ataxiaBasher_reapHoldCheck(name)
  local p = ataxiaTemp[name]
  if not (p and p.verb == "reap") then return end
  local broke = not p.free and (tonumber(ataxia.vitals.rage) or 0) < 36
  if ataxiaTemp.bladeCooldown or p.target ~= target or broke or ataxiaBasher_areaHeld() then ataxiaTemp[name] = nil end
end

-- `wordUsed` says a keeper word has ALREADY been appended to this round's chain
-- (v4.7.193, Codex). The intoned-word gate below reads `ataxiaTables.depthswalker.wordBal`,
-- which is the word balance we hold RIGHT NOW -- and that is still true while the keeper is
-- only a string in the buffer. The whole `;`-chain is one queue entry, so both intones run
-- back to back the instant it fires: the keeper takes the word balance and boinad is
-- rejected, having already stamped a 38s cooldown, armed the pending replay, armed the
-- global battlerage cooldown and possibly spent a Rage-Fuelled charge. Current-state gates
-- cannot see what the same round has already claimed; the caller has to tell us.
function ataxiaBasher_dwBattlerage(sp, wordUsed)
  local rage = tonumber(ataxia.vitals.rage) or 0
  if ataxiaBasher_brHold("dwBrPending", "dwBrAt") then return wStr("battlerage", "indifference: no battlerage works while it stands") end
  -- Rage conservation: same rule the generic assembler applies; clears any in-flight
  -- pick so a stale cast can't resume on the NEXT mob.
  if ataxiaBasher.rageConserveThreshold then
    local mobhp = ataxiaBasher_infoHp() or 100
    if mobhp > 0 and mobhp <= ataxiaBasher.rageConserveThreshold then
      ataxiaTemp.dwBrPending = nil
      return wStr("battlerage", "the target is at %s%%, under the rage-conserve line %s%%", mobhp, ataxiaBasher.rageConserveThreshold)
    end
  end
  local nowT = (getEpoch and getEpoch()) or os.time()
  -- In-flight pick REPLAY (v4.7.129 lesson): the basher rebuilds this command every
  -- prompt/vitals event and each rebuild's `queue addclearfull` wipes the previously
  -- queued line, so a pick stays pending ~one balance round and is replayed verbatim.
  ataxiaBasher_reapHoldCheck("dwBrPending")
  local pend = ataxiaTemp.dwBrPending
  if pend and pend.cmd and (nowT - (tonumber(pend.at) or 0)) < 3 then
    return pend.cmd
  end
  ataxiaTemp.dwBrPending = nil
  -- Shared ~1s global battlerage cooldown (as Blademaster/Magi): queueing another BR
  -- while it is up gets it rejected and the rage goes unspent. AFTER the replay so a
  -- held command stays byte-stable.
  if getEpoch and getEpoch() < (ataxiaTemp.brGlobalReadyAt or 0) then return wStr("battlerage", "the shared 1 s battlerage cooldown: %.1f s left", (ataxiaTemp.brGlobalReadyAt or 0) - getEpoch()) end

  -- Culling reap, owned here (never floored -- an execute beats a per-swing multiplier).
  if ataxiaBasher.cullingBlade and not ataxiaTemp.bladeCooldown and ataxiaBasher_cullAfford(rage, 36)
     and gmcp.Room.Info.area ~= "the Fathomless Expanse of the World Tree" then
    ataxiaBasher_brSent()
    ataxiaTemp.dwBrPending = { verb = "reap", cmd = "reap "..target..sp, at = nowT, target = target, free = rage < 36 }
    return ataxiaTemp.dwBrPending.cmd
  end

  ataxiaTemp.dwBrAt = ataxiaTemp.dwBrAt or {}
  for _, ab in ipairs(brPickOrder(DW_BR)) do
    local ready = (nowT - (tonumber(ataxiaTemp.dwBrAt[ab.key]) or 0)) >= ab.cd
    local gated = false
    if ab.optIn and not ataxiaBasher.dwBoinad then gated = true end
    -- Erasure consumes an existing weakness/amnesia; without one it is wasted rage.
    if ab.needsAff and not (dwHasAff("weakness") or dwHasAff("amnesia")) then gated = true end
    if ab.skipIfAff and dwHasAff(ab.skipIfAff) then gated = true end
    -- Intoned words share ONE word balance with the nakail shield-break, which always
    -- outranks them: never spend it on a charm while a shield is standing.
    if ab.word then
      if ataxiaBasher.shielded then gated = true end
      if wordUsed then gated = true end -- a keeper already claimed it in THIS chain
      if ataxiaTables and ataxiaTables.depthswalker
         and ataxiaTables.depthswalker.wordBal == false then gated = true end
    end
    -- Crowd abilities want a SECOND denizen, and charm the one we are not killing.
    local tgt = target
    if ab.multi then
      if not (ataxiaBasher_validTargets and ataxiaBasher_validTargets() >= 2) then gated = true end
      tgt = (stormhammerTargets and stormhammerTargets[2]) or target
    end
    if ready and not gated then
      if ataxiaBasher_rageAfford(rage, ab.rage) then
        local cmd = ab.cmd.." "..tgt..sp
        ataxiaTemp.dwBrAt[ab.key] = nowT
        ataxiaTemp.dwBrPending = { verb = ab.key, cmd = cmd, at = nowT }
        ataxiaBasher_brSent()
        if ab.key == "boinad" then ataxiaTemp.brCharmTgt = tgt end
        return cmd
      elseif ab.control then
        return wStr("battlerage", "banking rage (%s) for the %s cast", rage, ab.cmd) -- bank rage for the pending aeon cast instead of trickling it away
      end
    end
  end
  return wStr("battlerage", "no ability is ready, ungated and affordable at %s rage", rage)
end

-- Terminus PvE buffs (user's live AB TERMINUS, 2026-07-29). Terminus words are almost
-- all ONE-TIME defences -- you intone them once and they persist (only the ones with a
-- "Works against" field, e.g. Laiad vs denizens, are repeatable actions). So this is NOT
-- a rotation rider that re-asserts on a timer: it re-ups a buff only when GMCP says the
-- defence actually DROPPED. Raising them in the first place is `dw setup`, which chains
-- the full list off the word-balance-returned line.
--
-- Only GMCP-tracked words belong here, because only they can be observed to have fallen:
--   trusad   -- raises critical-hit chance vs DENIZENS   (defence: precision)
--   tsuura   -- reduces damage taken from DENIZENS       (defence: durability)
--   mainaas  -- augments skin vs cutting/blunt           (defence: bodyaugment)
-- The weapon augments (mainaad/balateth) have no defence flag to watch, so re-asserting
-- them mid-bash would be blind spam -- they live in `dw setup` only.
local DW_KEEPERS = {
  { word = "trusad",   cmd = "intone trusad",  def = "precision" },
  { word = "tsuura",   cmd = "intone tsuura",  def = "durability" },
  { word = "mainaas",  cmd = "intone mainaas", def = "bodyaugment" },
}

function ataxiaBasher_dwKeeper(sp)
  if ataxiaBasher.dwKeepers == false then return wStr("terminus keeper", "the dwKeepers setting is off") end
  if ataxiaBasher.shielded then return wStr("terminus keeper", "a denizen shield is up: the word balance belongs to nakail") end -- the word balance belongs to nakail
  -- Not while we're in trouble (v4.7.145, live log): the keeper intoned MAINAAS at 12%
  -- HP, prone, with two mobs on us. A standing buff is worth having BEFORE a fight, not
  -- during the part where we are losing one -- and in a no-flee area every action spent
  -- not-killing is an action that prolongs the damage. `dangerLevel()` already encodes
  -- the shield/flee thresholds.
  if ataxiaBasher_dangerLevel then
    local ok, lvl = pcall(ataxiaBasher_dangerLevel)
    if ok and lvl and lvl ~= "attack" then return wStr("terminus keeper", "the danger level is %s, not attack", lvl) end
  end
  local dw = ataxiaTables and ataxiaTables.depthswalker
  if not dw or dw.wordBal == false then return wStr("terminus keeper", "the word balance is not up") end
  -- Fail CLOSED on an unknown word list is wrong (ataxia_depthswalkerReset wipes it and
  -- only the `Ab terminus` scrape refills it), but a word we KNOW we lack is skipped.
  local known = dw.abilities
  local nowT = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp.dwKeepAt = ataxiaTemp.dwKeepAt or {}
  for _, k in ipairs(DW_KEEPERS) do
    local haveIt = (not known) or known[k.word] == true
    local upAlready = k.def and ataxia.defences and ataxia.defences[k.def]
    local held = (nowT - (tonumber(ataxiaTemp.dwKeepAt[k.word]) or 0)) < (k.hold or 20)
    if haveIt and not upAlready and not held then
      ataxiaTemp.dwKeepAt[k.word] = nowT
      return k.cmd..sp
    end
  end
  return wStr("terminus keeper", "every word is up, unknown or in its hold")
end

-- Flashforward (Mnemosyne boon): "You deal 20% bonus damage while you possess the chrono
-- blur defence." `blur` is GMCP-tracked, so this is a straight keep-it-up job -- but
-- CHRONO BLUR is an Aeonics command paid in equilibrium, NOT the word balance, so
-- it rides beside the balance swing instead of competing with nakail and the Terminus
-- buffs. It fires on shielded rounds too: the buff is on US, and a shield round still
-- ends with a swing.
--
-- NO AGE CAP (v4.7.859): this blur is not boosted, and the game says that the age costs of the ability files are "specifically
-- the cost of the ability if boosted" (ABADMIN 2404, Regression). Until then an age over 400 from two boosted distortions kept the
-- 20% away for about 15 s. The 8s attempt-hold covers the lag before the defence line lands.
function ataxiaBasher_dwFlashforward(sp)
  if not ataxiaBasher_towerBoon(dwFlashforward) then return wStr("chrono blur", ataxiaBasher_boonWhy(dwFlashforward, "no Flashforward boon")) end
  if ataxia.defences and ataxia.defences.blur then return wStr("chrono blur", "the blur defence is up") end
  local dw = ataxiaTables and ataxiaTables.depthswalker
  local age = tonumber(dw and dw.age) or 0
  local nowT = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp = ataxiaTemp or {}
  local go, stamp = pieceDue("chrono blur", ataxiaTemp.dwBlurAt, 8, "eq")
  -- An age that ROSE ends the replay (v4.7.809): should a blur cost age after all, a second one would cost it again.
  if go and nowT - (tonumber(ataxiaTemp.dwBlurAt) or 0) < 8 and age > (tonumber(ataxiaTemp.dwBlurAge) or 0) then go = false end
  if not go then return wStr("chrono blur", "tried %.0f s ago, the hold is 8 s", nowT - (tonumber(ataxiaTemp.dwBlurAt) or 0)) end
  ataxiaTemp.dwBlurAt, ataxiaTemp.dwBlurAge = stamp, age
  return "chrono blur"..sp
end

-- TIMEQUAKE (Mnemosyne boon, v4.7.264): "Your aeonics distortion ability now deals magic damage
-- to all denizens when distorting a location." User-directed: at 2+ denizens, ON ENTRANCE, once.
--
-- AB Distortion (2426): `CHRONO DISTORTION [BOOST]`, works on "Adventurers and room", costs
-- **300 AGE**. Read the Syntax line, not just the boon text -- three facts follow from it:
--
--   * BOOSTED (2026-12-01, the maintainer's decision; `ataxiaBasher.dwDistortBoost`, read as `~= false`
--     so every existing save boosts without a migration; `bash dw distortboost off` sends it plain).
--     AB (kb/raw/abadmin/aeonics_distortion_2426.txt): "boosting this ability removes the eq cost.
--     However, the older you are, the less able you are to maintain this spell, resulting in it
--     becoming progressively less potent the older you grow." Until then it went out plain, on the
--     note that "an eq ability RIDES beside the balance swing, so the cost is already free" -- FALSE
--     (v4.7.553): the swing waits for that equilibrium (kb/mechanics/balance-and-queueing.md, "An
--     equilibrium rider is not free"). Boost removes the equilibrium the swing waits for. The potency
--     penalty grows with age, and this helper casts only at age <= dwAgeCap (400), so we are young when
--     we cast; the escape block's potency is not relied on (see the end of this note). UNCONFIRMED:
--     whether the potency also scales the Timequake DAMAGE -- nothing captured says, so if boosted rooms
--     hit softer, `bash dw distortboost off` is the switch.
--   * AGE-CAPPED (`ataxiaBasher.dwAgeCap`, 400). Age is the class's PvP currency and 300 is a large
--     spend; bashing must not price out the chrono kit. A boosted cast adds its cost to the age (ANOTHER
--     PLAYER, kAQnlFAW:349, a boosted TIMELOOP: `You have now aged yourself by 350 years.`), and the age fades by about 75 in 5 s,
--     so over the cap the room waits some seconds for it: it is not marked.
--   * ONCE PER ROOM (the sowulu/uruz guard). Distortion is a persistent room effect, so re-casting
--     it in a room that already has ours is refused. Each room of the ripple is kept (dwDistortRooms, v4.7.859): with the last one
--     alone a step out into a second room and back sent it again, and that refusal held the next room's for 20 s. A new ripple uses the room
--     numbers again and empties it (mnemosyne/008).
--   * REPLAYED UNTIL THE GAME ANSWERS (v4.7.859), for DW_DISTORT_TRY s in which the rounds carry it. A pause (a denizen's shield, a web, a step out)
--     starts the time again, DW_DISTORT_PAUSES times at most. The room was marked when the round was BUILT, and that
--     is mostly off balance; if the game holds a boosted cast then, the next rebuild left it out and deleted what was held, so the
--     room counted as distorted and never was. The answers: the cast line (trigger mnemosyne/073), the hit of the boon (highlighting/048)
--     and the refusal (074). Whether a boosted cast needs balance is not captured (live check 965).
--   * NOT WHILE AREA HITS ARE HELD (Haemophiliac, ataxiaBasher_areaHeld): it hits every denizen here, and kills that come together stack
--     the bleed. The room is not marked, so it goes when the rule ends.
--
-- Worth knowing and NOT relied upon: distortion stops *enemies* leaving, not us, so it cannot
-- strand the escape ladder -- and it should incidentally hold a fleeing boss (Lyaeus) in the room.
-- Neither is asserted anywhere, because neither has been observed.
local DW_DISTORT_TRY, DW_DISTORT_PAUSES = 4, 3
function ataxiaBasher_dwTimequake(sp)
	if not ataxiaBasher_towerBoon(dwTimequake) then return wStr("chrono distortion", ataxiaBasher_boonWhy(dwTimequake, "no Timequake boon")) end
	if ataxiaTemp and ataxiaTemp.giftGiver then return wStr("chrono distortion", GUEST_HERE) end
	if ataxiaBasher.shielded then return wStr("chrono distortion", "a denizen shield is up: break it first") end -- break the shield first; the nuke keeps
	if ataxiaBasher_areaHeld() then return wStr("chrono distortion", "Haemophiliac: no hit on the whole room") end
	local M = ataxia.mnemosyne
	local n = (M and M._denizenCount and M._denizenCount()) or 0
	if n < (tonumber(ataxiaBasher.distortionAt) or 2) then return wStr("chrono distortion", "%s denizen(s) here, the line is %s", n, tonumber(ataxiaBasher.distortionAt) or 2) end
	local dw = ataxiaTables and ataxiaTables.depthswalker
	local age = tonumber(dw and dw.age) or 0
	if age > (tonumber(ataxiaBasher.dwAgeCap) or 400) then return wStr("chrono distortion", "age %s is over the cap %s", age, tonumber(ataxiaBasher.dwAgeCap) or 400) end
	ataxiaTemp = ataxiaTemp or {}
	local nowT = (getEpoch and getEpoch()) or os.time()
	-- THE GAME'S REFUSAL IS THE GROUND TRUTH, NOT OUR ROOM KEY (captured live 2026-08-12).
	-- `You have already distorted time in this location.` arrived TWICE in the user's log, which
	-- is what a room-keyed guard looks like when the key is a lie -- and in the tower it often is,
	-- because dementia mints a new room id on every look. Same lesson as the legend deck, where
	-- the game's "lacks the power to invoke" rejection outranks ldm's own charge count. A global
	-- hold after a refusal covers the case the per-room guard cannot see.
	if (nowT - (tonumber(ataxiaTemp.dwDistortRefusedAt) or 0)) < 20 then return wStr("chrono distortion", "the game refused %.0f s ago: a 20 s hold", nowT - (tonumber(ataxiaTemp.dwDistortRefusedAt) or 0)) end
	local room = (gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num) or "unknown"
	if (ataxiaTemp.dwDistortRooms or {})[room] then return wStr("chrono distortion", "this room is already distorted") end
	local try = ataxiaTemp.dwDistortTry
	if not try or try.room ~= room then
		try = { room = room, at = nowT, pauses = 0 }
		ataxiaTemp.dwDistortTry = try
	elseif nowT - try.last > 1 and try.pauses < DW_DISTORT_PAUSES then
		try.at, try.pauses = nowT, try.pauses + 1
	end
	try.last = nowT
	if nowT - try.at >= DW_DISTORT_TRY then return wStr("chrono distortion", "no answer to the tries in this room") end
	if ataxiaBasher.dwDistortBoost ~= false then return "chrono distortion boost"..sp end
	return "chrono distortion"..sp
end

-- Both outcomes of a distortion mean the same thing operationally: THIS LOCATION IS DISTORTED,
-- do not spend 300 age on it again. Called from the confirmation line, the hit of the boon and the
-- refusal line (triggers mnemosyne/073, highlighting/048 and mnemosyne/074). The refusal additionally
-- arms a global hold, because it is the only evidence available when our room key is wrong -- but not in
-- a room that is marked already: that is the replay's second copy, sent before the first one's line came.
function ataxiaBasher_dwDistortMark(refused)
	ataxiaTemp = ataxiaTemp or {}
	local room = (gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num) or "unknown"
	ataxiaTemp.dwDistortRooms = ataxiaTemp.dwDistortRooms or {}
	local known = ataxiaTemp.dwDistortRooms[room]
	ataxiaTemp.dwDistortRooms[room] = true
	if refused and not known then
		ataxiaTemp.dwDistortRefusedAt = (getEpoch and getEpoch()) or os.time()
	end
end

-- ---------------------------------------------------------------------------
-- Dragon SCORCH -- react to a denizen healing itself (v4.7.266)
-- ---------------------------------------------------------------------------
--
-- `Swallowing the morsel, a monstrous hellhound crouches low, seeming invigorated.` -- the mob
-- ate someone and healed. SCORCH (AB 2299: 18 rage, 25.00s cooldown, denizens only) applies
-- INHIBIT, which slows exactly that healing, so the heal line is the cue.
--
-- REACTIVE, so it is SENT DIRECTLY rather than queued. The standing rule -- anything queued that
-- is not an attack must hold the dispatcher, because every attack sends `queue addclearfull` --
-- exists because a QUEUED command can be wiped before it fires. A direct send executes now, which
-- is what a counter to a heal that already happened wants, and battlerage carries no balance cost
-- to wait for.
--
-- It still has to respect the rotation's economy, or the next assembled round queues a second
-- battlerage and one of the two is rejected: it honours `brGlobalReadyAt` and calls
-- `ataxiaBasher_brSent()` on the way out, exactly as every rotation pick does.
--
-- WHY THE TARGET IS RESOLVED RATHER THAN ASSUMED: the hellhound in the capture lunged at a PARTY
-- MEMBER, not at us, so the healer is very often NOT our current target -- which is the whole
-- reason this cannot simply ride the attack round. Prefer the numeric id from the denizen model
-- (unambiguous, and what the package targets with everywhere else) and fall back to the last word
-- of the captured name, which is the keyword form a player would type.
--
-- Colour: gated on class Dragon rather than RED specifically. The AB records no colour
-- restriction, and gating on an unconfirmed one would silently disable the feature for whoever
-- the restriction does not apply to -- the failure direction that hides itself.
function ataxiaBasher_dragonScorch(name)
	if not (ataxiaBasher and ataxiaBasher.enabled) or ataxiaBasher.paused then return false end
	if ataxiaBasher.scorchAuto == false then return false end
	local class = string.lower((gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class) or "")
	if not class:find("dragon", 1, true) then return false end

	local nowT = (getEpoch and getEpoch()) or os.time()
	ataxiaTemp = ataxiaTemp or {}
	if nowT < (tonumber(ataxiaTemp.brGlobalReadyAt) or 0) then return false end
	if (nowT - (tonumber(ataxiaTemp.scorchAt) or 0)) < 25 then return false end -- AB cooldown
	if not ataxiaBasher_rageAfford(tonumber(ataxia.vitals.rage) or 0, 18) then return false end

	-- Resolve the healer. It is usually not `target` -- see above.
	local id
	if ataxiaBasher_dsResolveNameToId then
		id = ataxiaBasher_dsResolveNameToId(name, ataxia.denizensHere, nil, nowT)
	end
	-- Already inhibited: the heal is already slowed, and a second scorch is 18 rage for nothing.
	if id and ataxiaBasher_dsHasAff and ataxiaBasher_dsHasAff(id, "inhibit", nowT) then return false end

	local ref = id or (type(name) == "string" and name:match("(%a+)%s*$"))
	if not ref then return false end

	ataxiaTemp.scorchAt = nowT
	send("scorch " .. ref, false)
	ataxiaBasher_brSent() -- arm the shared ~1s global BR cooldown, as every rotation pick does
	if ataxiaBasher_dsAlert then
		ataxiaBasher_dsAlert("<gold>" .. tostring(name) .. "<reset> healed itself -- <cyan>SCORCH<reset>.")
	end
	return true
end

-- ---------------------------------------------------------------------------
-- Aeonic cash-in: DEGENERATE / DETERIORATE (v4.7.265)
-- ---------------------------------------------------------------------------
--
-- These are NOT boon-gated (user-directed). The base abilities already deal "significant magical
-- damage" to a denizen carrying the right affliction; Herald of Infirmity only adds 25% on top.
--
-- AB 2423 CHRONO DEGENERATE <target>, 700 age -- fires on a PHYSICALLY-PLAGUED denizen:
--     inhibit, weakness, sensitivity, clumsiness
-- AB 2425 CHRONO DETERIORATE <target>, 300 age -- fires on a MIND-ADDLED denizen:
--     recklessness, charm, fear, aeon, amnesia
--
-- All nine are already modelled by basher/008 (`ataxiaBasher_BR_AFFS`), which is the whole
-- reason this is cheap to build: the denizen-state layer was written for exactly this shape of
-- question and `dwHasAff` already asks it. Note the two naming mismatches between the AB prose
-- and the tracked keys -- "clumsiness" is `clumsy`, "fear" is `feared`.
--
-- THE LOOP IS SELF-FEEDING, which is the point. Depthswalker's own battlerage applies two of the
-- five mental triggers: `chrono curse` -> AEON (DW_BR, `skipIfAff = "aeon"`) and `intone boinad`
-- -> CHARM. So the rotation plants the affliction and this cashes it in a round or two later --
-- the same shape as the Blademaster cashing reckless/feared denizens into Headstrike.
--
-- NEVER BOOSTED. Both ABs say so explicitly for the denizen case ("cannot be boosted"), so the
-- BOOST suffix is not merely unhelpful here, it is invalid.
--
-- IT REPLACES THE SWING rather than riding beside it. The balance type is NOT stated in either AB
-- -- unlike distortion, whose AB names an eq cost by saying boost removes it -- so this is a
-- judgement made in the safe direction. If these are balance abilities and we appended them, the
-- swing would be REJECTED after the chain had already spent the age; if they are equilibrium and
-- we replace, we lose one `shadow reap` per cash-in, which "significant magical damage" should
-- comfortably beat. Losing a swing is recoverable, spending 300-700 age on a rejected command is
-- not. Correct this the moment the resource is confirmed.
--
-- DETERIORATE IS PREFERRED WHEN BOTH ARE AVAILABLE: 300 age against 700 for the same stated
-- effect. Age is the class's PvP currency, and the cap below is shared with the distortion so
-- bashing cannot price out the chrono kit. (The game's text says that the age costs are those of a
-- BOOSTED cast, and this one cannot be boosted: whether it costs any age is live check 966.)
--
-- AMNESIA IS SORTED LAST, deliberately. `chrono erasure` (DW_BR) CONSUMES weakness or amnesia,
-- so the two cash-ins compete for the same affliction; preferring any other trigger first means
-- the rotation and this rarely fight over one. Same reason weakness is last in the physical set.
local DW_DETERIORATE_AFFS = { "aeon", "charm", "feared", "recklessness", "amnesia" }
local DW_DEGENERATE_AFFS  = { "inhibit", "sensitivity", "clumsy", "weakness" }

-- Which cash-in is live, or nil. Returns command, the affliction that enabled it, and the age
-- cost -- named rather than inlined so `bash dwaeonic` and the tests can report WHY.
function ataxiaBasher_dwAeonicPick()
  if type(target) ~= "number" then return nil end -- PvE only; these read the denizen model
  for _, aff in ipairs(DW_DETERIORATE_AFFS) do
    if dwHasAff(aff) then return "chrono deteriorate "..target, aff, 300 end
  end
  for _, aff in ipairs(DW_DEGENERATE_AFFS) do
    if dwHasAff(aff) then return "chrono degenerate "..target, aff, 700 end
  end
  return nil
end

-- `eqRider`: a piece in front of it in this round spends equilibrium (CHRONO BLUR, a plain distortion).
function ataxiaBasher_dwAeonicCashIn(eqRider)
  if ataxiaBasher.dwAeonic == false then return wStr("aeonic cash-in", "the dwAeonic setting is off") end
  if ataxiaBasher.shielded then return wStr("aeonic cash-in", "a denizen shield is up: break it first") end -- break the shield first; the affliction keeps
  local dw = ataxiaTables and ataxiaTables.depthswalker
  local age = tonumber(dw and dw.age) or 0
  if age > (tonumber(ataxiaBasher.dwAgeCap) or 400) then return wStr("aeonic cash-in", "age %s is over the cap %s", age, tonumber(ataxiaBasher.dwAgeCap) or 400) end
  if ataxiaTemp and ataxiaTemp.dwAeonicPending and ataxiaTemp.dwAeonicPending.ran then ataxiaBasher_dwAeonicEnd() end
  local cmd, aff = ataxiaBasher_dwAeonicPick()
  if not cmd then return wStr("aeonic cash-in", "no cash-in affliction on a denizen target") end
  -- IN-FLIGHT REPLAY, NOT A HOLD (corrected v4.7.267 from a live log).
  --
  -- v4.7.265 shipped a 4s hold here, reasoning that re-sending every 0.3s would waste the
  -- affliction. That is the exact opposite of what this round needs, and the log shows it: the
  -- echo fired twice while almost nothing landed. The basher rebuilds the round every prompt and
  -- every rebuild sends `queue addclearfull`, which WIPES the line queued 0.3s earlier -- so a
  -- hold means the very next rebuild replaces our queued `chrono deteriorate` with a plain swing
  -- before balance ever comes up. The command is only sent once and then deleted.
  --
  -- The owned battlerage rotations solved this years ago (`dwBrPending`, v4.7.129): hold the PICK
  -- and re-emit the SAME command verbatim on every rebuild until it fires, so each addclearfull
  -- re-queues it rather than dropping it. Byte-stable on purpose -- a command that changes between
  -- rebuilds is a command that never survives one.
  local nowT = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp = ataxiaTemp or {}
  --
  -- IT RAN when the game's run line names it and no refusal follows (ataxiaBasher_dwAeonicRan; often the only sign: before more than half of our
  -- queued swings GMCP never showed our balance up since the swing before, OURS, six raw records, Serpent and Blademaster), when our balance or our equilibrium went down after it was up, or when our age rose
  -- (v4.7.859; which of the two it spends is not captured). An equilibrium that a rider in front of it takes says nothing. Until then the line `Time wreaks ruin upon <t>, deteriorating before your eyes.` was read as its landing, but that is
  -- the ATROPHY of our gear, on each class (highlighting/029; our SERPENT log of 2026-12-10): a tick took the affliction out of the model
  -- and the held cash-in out of the queue, and with no atrophy nothing ended the replay.
  local pend = ataxiaTemp.dwAeonicPending
  local bal, eq, late = channelUp("bal"), channelUp("eq"), nil
  if pend and pend.cmd and pend.target == target and (nowT - (tonumber(pend.at) or 0)) < 3 then
    if not (pend.bal and bal == false or pend.eq and eq == false or age > pend.age) then
      pend.bal, pend.eq, pend.age = bal, eq and not eqRider, age
      return pend.cmd
    end
    ataxiaBasher_dwAeonicEnd(not (pend.bal and bal == false or age > pend.age) and nowT)
    cmd, aff = ataxiaBasher_dwAeonicPick()
    if not cmd then return wStr("aeonic cash-in", "it ran") end
    late = nowT + 0.3 -- the run line of the one that just ended can come after its GMCP, and it reads the same
  end
  ataxiaTemp.dwAeonicPending = { cmd = cmd, aff = aff, target = target, at = nowT, late = late, bal = bal, eq = eq and not eqRider, age = age }
  -- Announced once per PICK, not per rebuild: the replay above returns before reaching this.
  if ataxiaBasher_dsAlert then
    ataxiaBasher_dsAlert("aeonic cash-in on <cyan>" .. aff .. "<reset>"
      .. (ataxiaBasher_towerBoon(dwHeraldInfirmity) and " <pale_green>(+25% Herald)<reset>" or "") .. ".")
  end
  return cmd
end

-- The run line of a queued command (clean-up/001, each one); on the bash alias it names the alias, and the chain behind it counts. The game prints it
-- for a command that it then refuses, too: `Running queued balance command: LEAP SW`, `You must regain equilibrium first.`, `leap sw was added to your
-- equilibrium queue.` (OURS, 2026-12-23 12:56:19). A blur in front of the cash-in does that. So the line that it was held again takes the landing back
-- (ataxia/003 ataxia_roundHeld), and the next build decides.
function ataxiaBasher_dwAeonicRan(ran)
  local pend = ataxiaTemp and ataxiaTemp.dwAeonicPending
  if not pend or ((getEpoch and getEpoch()) or os.time()) < (pend.late or 0) then return end
  ran = ataxia_roundRan and ataxia_roundRan(ran) or ran
  if tostring(ran):lower():find(pend.cmd .. "%f[%D]") then pend.ran = true end
end
function ataxiaBasher_dwAeonicHeld(text)
  local pend = ataxiaTemp and ataxiaTemp.dwAeonicPending
  if pend and tostring(text):lower() == pend.cmd then pend.ran = nil end
end

-- ANOTHER ORDER TOOK THE EQUILIBRIUM (v4.7.860; ataxiaBasher_eqTaken, SATIATION and DIAGNOSE): its fall is no landing of the cash-in. GMCP tells the
-- fall some ms before that order's line, and a round built in between has ended the cash-in already: then the affliction is back, with its own end
-- (dsSetAff would start its clock again), and the next round picks it.
function ataxiaBasher_dwAeonicNotMine(nowT)
  local T = ataxiaTemp
  local was = T.dwAeonicEnded
  T.dwAeonicEnded = nil
  if was and nowT - was.at < OWN_FALL then was.affs[was.aff] = was.entry end
  local pend = T.dwAeonicPending
  if pend and not pend.ran then pend.eq = nil end
end

-- The cast ran: release the replay instead of re-queueing it for the rest of the 3s window. Its own line is not captured. `eqAt`: the time, when the only
-- sign is that our equilibrium fell (ataxiaBasher_dwAeonicNotMine).
function ataxiaBasher_dwAeonicEnd(eqAt)
  ataxiaTemp = ataxiaTemp or {}
  local pend = ataxiaTemp.dwAeonicPending
  ataxiaTemp.dwAeonicPending = nil
  local ds = eqAt and pend and ataxiaBasher_dsGet and ataxiaBasher_dsGet(pend.target)
  ataxiaTemp.dwAeonicEnded = ds and { at = eqAt, affs = ds.affs, aff = pend.aff, entry = ds.affs[pend.aff] } or nil
  -- SPEND THE AFFLICTION IN OUR MODEL. Without this the replay releases, the next rebuild sees
  -- the same affliction still recorded, and cashes in AGAIN -- 300-700 age every round for as
  -- long as it lasts. Amnesia runs 30s, so that is up to five casts on one application.
  --
  -- Clearing it is also the honest reading of the AB: the ability "drastically accelerates the
  -- effects of said afflictions", which is a consumption. If it turns out not to consume, the
  -- cost of being wrong is that we may re-apply an affliction the denizen still has -- cheap,
  -- and self-correcting the moment the rotation's own tracking updates. The cost of the other
  -- error is hundreds of age a round.
  if pend and pend.aff and type(pend.target) == "number" and ataxiaBasher_dsClearAff then
    ataxiaBasher_dsClearAff(pend.target, pend.aff)
  end
end

-- A PIECE OF A KEPT HIT (basher/001 ataxiaBasher_refreshHit), as it may go NOW (v4.7.859). The hit and run sends the round of the pull again on each
-- way in. A round of the cash-in has no swing: `chrono deteriorate 9001` went in up to 12 times in a row for a denizen that had no affliction any
-- more, and no blow fell. So the plain swing goes in its place, always: next door the model of the denizen is not kept. A distortion is once per
-- room, and its refusal held the next room's for 20 s. A word of power needs the word balance, a keeper's word only while its defence is down;
-- NAKAIL was for a shield of that moment. Nil: no such piece; "": nothing goes in its place.
function ataxiaBasher_dwKept(piece, id)
	local verb, what = piece:lower():match("^(%a+)%s+(%a+)")
	if verb == "chrono" and (what == "deteriorate" or what == "degenerate") then
		id = tonumber(piece:match("%d+")) or tonumber(id)
		return id and (ataxiaBasher.dwCull and "shadow cull " or "shadow reap ") .. id or "", "the affliction is of another moment"
	elseif verb == "chrono" and what == "distortion" then return "", "once per room"
	elseif verb == "chrono" and what == "blur" then
		if ataxia.defences and ataxia.defences.blur then return "", "the defence is up" end
	elseif verb == "intone" then
		local dw = ataxiaTables and ataxiaTables.depthswalker
		if what == "nakail" then return "", "for a shield of that moment" end
		if dw and dw.wordBal == false then return "", "the word balance is not up" end
		for _, k in ipairs(DW_KEEPERS) do
			if k.word == what and ataxia.defences and ataxia.defences[k.def] then return "", "the defence is up" end
		end
	end
end

function ataxiaBasher_depthswalkerBashing()
	local command, sp = "", ataxia.settings.separator
	-- Equilibrium rider: rides every round, shielded or not (see above). Not while an escape owns the
	-- equilibrium (ataxiaBasher_classRiderHeld, basher/001): a pull's step out rides the swing.
	local ff = riderHeld("chrono blur") and "" or ataxiaBasher_dwFlashforward(sp)
	-- ONE EQUILIBRIUM SPENDER PER ASSEMBLED ROUND (the v4.7.193 rule). The blur keeper wins the tie
	-- because it only fires when a defence has actually dropped and holds 8s between attempts;
	-- distortion is once per room and can wait a round. A BOOSTED distortion (2026-12-01,
	-- ataxiaBasher_dwTimequake) spends no equilibrium, so the reason for the tie is gone for it, and
	-- the tie is KEPT anyway: whether a boosted cast still needs equilibrium UP (as the Psion's free
	-- shatter does) is not captured, and with the blur ahead of it a refusal would come after its
	-- once-per-room stamp. A plain distortion spends equilibrium and is held while an escape owns it;
	-- a boosted one is not.
	local boost = ataxiaBasher.dwDistortBoost ~= false
	local tq = ""
	if ff == "" and (boost or not riderHeld("chrono distortion")) then tq = ataxiaBasher_dwTimequake(sp) end
	ff = ff .. tq
	-- `shadow cull` is the slow/high-damage swing, `shadow reap` the fast/low one; the
	-- wiki gives numbers for neither, so reap stays the default until measured
	-- (`bash dwcull on` flips it -- see the A/B note in the class doc).
	local primary = (ataxiaBasher.dwCull and "shadow cull " or "shadow reap ")..target
	local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
	local riders = W and {} or nil
	local swing = ataxiaBasher.dwCull and "shadow cull" or "shadow reap"
	if W then
		W.useLadder("basher.Depthswalker", { "nakail (rage)", "aeonic cash-in", swing })
		if ff ~= "" then
			riders[#riders + 1] = (tq == "") and "chrono blur"
				or (boost and "chrono distortion boost (no equilibrium)" or "chrono distortion (plain: dwDistortBoost is off)")
		end
	end

	if ataxiaBasher.shielded then
		-- RAGE IS NEVER SPENT ON SHIELDS (user doctrine, v4.7.143; the same reason Magi
		-- never fires Disintegrate and Monk never fires Splinterkick). NAKAIL is a
		-- 17-rage battlerage, so the default answer to a shielded denizen is: keep
		-- swinging and let it lapse. (SHADOW STRIKE breaks a denizen's shield for no
		-- rage, ABADMIN 2382, but it needs the dagger in the hand, and its balance is
		-- not captured: live check 967.) Trigger 336 sets
		-- `shielded` with a ~3.1s self-clearing timer and retargets outright when
		-- `shieldswap` is on with another mob available, so nothing stalls.
		-- `bash rageraze on` is the explicit opt-in for people who want the rage spent.
		if ataxiaBasher.rageraze then
			local rage = tonumber(ataxia.vitals.rage) or 0
			local dw = ataxiaTables and ataxiaTables.depthswalker
			if rage >= 17 and not (dw and dw.wordBal == false) and not ataxiaBasher_brBlocked() then
				if W then W.pick("nakail (rage)", "a denizen shield is up, rageraze is on, rage %s is 17 or more and the word balance is up; riders: %s", rage, riderList(riders)) end
				return ff.."intone nakail "..target..sp..primary
			end
		end
		if W then
		  W.skip("nakail (rage)", "%s", not ataxiaBasher.rageraze and "the rageraze setting is off: rage is never spent on shields by default" or "rage is under 17 or the word balance is down")
		  W.pick(swing, "a denizen shield is up: keep swinging and let it lapse; riders: %s", riderList(riders))
		end
		return ff..primary
	end

	-- Battlerage computed LAZILY, only on branches that SEND it (the Psion rule): the
	-- rotation stamps cooldowns when it picks, and the shielded branch above emits no
	-- battlerage -- an eager call there would burn a 23-38s stamp unsent.
	-- Keeper FIRST, and its result is passed on: whichever of the two claims the single
	-- word balance, the other must stand down for this chain (see ataxiaBasher_dwBattlerage).
	-- The keeper wins the tie because it only ever fires when a defence has actually
	-- dropped, and it holds 20s between attempts -- boinad gets every other round.
	local keeper = ataxiaBasher_dwKeeper(sp)
	local br = ataxiaBasher_dwBattlerage(sp, keeper ~= "")
	if riders then
	  if keeper ~= "" then riders[#riders + 1] = "terminus keeper" end
	  if br ~= "" then riders[#riders + 1] = "battlerage" end
	end
	-- THE CASH-IN REPLACES THE SWING (see the block above for why that direction). The battlerage
	-- still rides -- it is paid in rage, not balance -- and it is what plants the affliction in
	-- the first place, so cutting it here would starve the very loop this feeds.
	-- It occupies the PRIMARY slot, so it carries no trailing separator (as  does not).
	-- v4.7.265 appended one and stripped it with gsub("%s*$") -- which strips WHITESPACE and the
	-- separator is ";", so the round went out with a trailing empty command.
	local aeonic = ataxiaBasher_dwAeonicCashIn(ff ~= "" and not (tq ~= "" and boost))
	if aeonic ~= "" then
		if W then W.pick("aeonic cash-in", "an affliction on the denizen can be cashed in: it replaces the swing; riders: %s", riderList(riders)) end
		return ff..keeper..br..aeonic
	end
	if W then
	  W.skip("nakail (rage)", "no denizen shield up")
	  W.pick(swing, "the default swing: no cash-in this round; riders: %s", riderList(riders))
	end
	command = ff..keeper..br..primary
	return command
end

-- Army of the Dead (Mnemosyne boon): "When summoning the hands of the grave, you will
-- deal damage to all denizens in the location."
--
-- IMPORTANT (user, v4.7.149): for INFERNAL the ability is **TYRANNY**, not the literal
-- "summon hands of the grave" (that phrasing is the APOSTATE command -- see the two
-- branches in aliases/.../118_GRAVEHANDS). And it is a **ONE-TIME** summon: the hands
-- persist, so it is cast once rather than re-cast on a cooldown. It costs **3% life
-- essence**, which is a slowly-recovering resource -- spamming it is genuinely expensive,
-- which is exactly what the first cut of this function did.
--
-- So: cast once, gated on a crowd being present (the boon's damage wants targets), an
-- essence floor, and a long re-arm that only exists as a backstop in case the summon is
-- lost. Capture the "hands expire/die" line to make the re-arm precise.
--
-- ============================================================================
-- IT SERVES THE APOSTATE TOO  (v4.7.347, user: "For Apostate")
-- ============================================================================
--
-- The class branch at the bottom has always known the Apostate command; nothing ever
-- CALLED the function from the Apostate round, so on that class the boon did nothing at
-- all. `ataxiaBasher_apostateBashing` now asks for it.
--
-- TWO THINGS DIFFER ON THIS CLASS, and both come from the user's ABADMIN paste:
--
--     Gravehands (Necromancy)  ABADMIN ID: 144
--     Syntax:     SUMMON HANDS OF THE GRAVE
--     Cooldown:   3.00 seconds of EQUILIBRIUM
--     Resource:   1.50% life essence and 350 mana
--
--   * IT REPLACES THE SWING (corrected v4.7.354). v4.7.347 read the AB block above --
--     "3.00 seconds of EQUILIBRIUM" -- and prepended the summon beside the belch and the
--     soulstorm. The user, in game: "Gravehands takes balance." So it collides with
--     `deadeyes <t> bleed bleed` (also balance): chained, the summon went first and the
--     swing behind it was refused on every gravehands round. Now, exactly like the
--     Infernal's TYRANNY, the summon takes that round's balance and the swing waits for the
--     next one. WHICH balance (q37): "You have recovered equilibrium." 2.55 s after the summon, in
--     three logs of another player (kb/CONFLICTS.md), as the AB block says. The swing needs both, so
--     the refusal in front of the user is the same; only the replay below asks for the right one.
--   * IT COSTS MANA -- 350 of it, which the Infernal path never had to think about. Mana
--     is the curing pool as well as the ammunition, so there is a floor.
--
-- The 1.5% life essence is covered by the essence floor already below (the Infernal's 3%
-- is the more expensive of the two, so a floor sized for that is safe for this).
function ataxiaBasher_infGravehands(sp)
	if not ataxiaBasher_towerBoon(infArmyOfDead) then return wStr("gravehands", ataxiaBasher_boonWhy(infArmyOfDead, "no Army of the Dead boon")) end
	if ataxiaTemp and ataxiaTemp.giftGiver then return wStr("gravehands", GUEST_HERE) end -- before the stamp of the room below
	-- SHIELDED SELF-GUARD (v4.7.193, Codex). This is not a nicety, it is what keeps the
	-- once-per-room latch honest. `ataxiaBasher_infernalBashing` calls this eagerly and
	-- then DISCARDS the result on its shielded branch -- but the stamp below had already
	-- burned `infTyrannyRoom` for this room. Because that latch is only ever overwritten
	-- by a DIFFERENT room number and is never reset, one shielded first contact meant
	-- Tyranny never fired in that room again for the whole session.
	--
	-- Every sibling helper already self-guards this way (rwSowulu, rwBisect,
	-- bmThunderstorm, winterDeepfreeze); this one was the exception. The rule: a helper
	-- that STAMPS must refuse on exactly the conditions its caller refuses on, because
	-- the caller's branch is far away from the stamp.
	if ataxiaBasher.shielded then return wStr("gravehands", "a denizen shield is up: break it first") end
	local M = ataxia.mnemosyne
	local n = (M and M._denizenCount and M._denizenCount()) or 0
	-- RESOURCEFUL boon (user, v4.7.162): "defeating a denizen restores 10% of your class
	-- resources" -- for Infernal that resource is LIFE ESSENCE, so every kill refunds more
	-- than three Tyrannies cost. The essence economy that justified holding back for a
	-- crowd stops applying: cast in EVERY room that has a denizen at all.
	--
	-- GRAVEBORN does the same thing from the other direction (v4.7.348, user: "We need to
	-- ensure we gravehands every room to maximize this"):
	--
	--   Graveborn -- rare, Offence, unlocked by Army of the Dead, Maliceborn and Necrotic Aura
	--   "While standing in gravehands, your attacks will command them to ravage your enemies,
	--    damaging all denizens in your location. This can only trigger every 15 seconds."
	--
	-- The crowd gate existed because the summon was ONE AoE hit -- one denizen did not repay
	-- the cast. Graveborn makes the hands an ENGINE instead: every 15 seconds, for as long as
	-- we stand in them and keep swinging. A single denizen that takes 30 seconds to kill is
	-- two free room-wide hits, and a room we skip is an engine we never built. So: one denizen
	-- is enough, which is what "every room" means here.
	local need = tonumber(ataxiaBasher.infTyrannyAt)
		or ((ataxiaBasher_towerBoon(infArmyOfDead) and (ataxiaBasher_towerBoon(mnemResourceful) or ataxiaBasher_towerBoon(mnemGraveborn))) and 1 or 2)
	if n < need then return wStr("gravehands", "%s denizen(s) here, the line is %s", n, need) end
	-- 3% life essence a cast: never dip below the floor for a bashing nicety. Resourceful
	-- pays that back on every kill, so the floor drops with it -- and so does GRAVEBORN, for
	-- a reason built into the combo itself: it is UNLOCKED BY Maliceborn ("Slaying a denizen
	-- will now restore 5% of your life essence"), so holding Graveborn means holding the
	-- refund. A kill pays back more than three Apostate casts.
	local essence = tonumber(ataxia.vitals and ataxia.vitals.essence)
	local floor = tonumber(ataxiaBasher.infEssenceFloor)
		or ((ataxiaBasher_towerBoon(mnemResourceful) or ataxiaBasher_towerBoon(mnemGraveborn)) and 10 or 20)
	if essence and essence < floor then return wStr("gravehands", "essence %s is under the floor %s", essence, floor) end
	ataxiaTemp = ataxiaTemp or {}
	-- ONCE PER ROOM (user, v4.7.161): the gravehands belong to the room they were summoned
	-- in, so every new room can have its own. Not once per session (the v4.7.149 cut used a
	-- 600s timer, which skipped rooms) and not on a rotation cooldown (v4.7.148 re-cast
	-- every 20s, burning 3% essence each time). The last-cast room IS the gate; walking
	-- somewhere new re-arms it.
	--
	-- A nil room (gmcp blind) collapses to one "unknown" slot rather than casting every
	-- round while we cannot tell rooms apart.
	local room = (gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num) or "unknown"
	local isApostate = (gmcp.Char.Status.class == "Apostate")
	local cmd = isApostate and "summon hands of the grave" or "tyranny"

	-- Asked before the stamp: the room keeps its one cast for a round that may take the time.
	local long = tooLongForStepOut(TYRANNY_SECS)
	if long then return wStr("gravehands", "%s", long) end

	-- 350 MANA on the Apostate command (ABADMIN 144). Only that branch is gated: TYRANNY
	-- is a different ability and its cost is not this one. Mana is the curing pool as well
	-- as the ammunition, so the floor is what stops a bashing nicety emptying it -- but
	-- this is a ONCE-PER-ROOM cast rather than the belch's every-five-seconds, so it can
	-- afford to sit lower than the belch's 50.
	if isApostate then
		local mp = tonumber(ataxia.vitals and ataxia.vitals.mp)
		local maxmp = tonumber(gmcp.Char and gmcp.Char.Vitals and gmcp.Char.Vitals.maxmp)
		if mp then
			if mp < 350 then return wStr("gravehands", "mana %s is under 350", mp) end
			local may, noMana = ataxia_manaMaySpend(350)
			if not may then return wStr("gravehands", "%s", noMana) end
			-- The floor drops with GRAVEBORN (v4.7.348). Skipping a room used to cost one
			-- AoE hit; with the engine up it costs every proc that room would have fired,
			-- which is the whole point of the boon. Still a floor, not a waiver -- mana is
			-- the curing pool, and no bashing nicety is worth arriving at the next room dry.
			local mfloor = tonumber(ataxiaBasher.gravehandsManaFloor)
				or (ataxiaBasher_towerBoon(mnemGraveborn) and 25 or 40)
			if mfloor > 0 and maxmp and maxmp > 0 and ((mp - 350) / maxmp) * 100 < mfloor then
				return wStr("gravehands", "mana %s - 350 would leave under %s%% of the maximum", mp, mfloor)
			end
		end
	end

	local nowT = (getEpoch and getEpoch()) or os.time()
	local same = ataxiaTemp.infTyrannyRoom == room
	if same and ataxiaTemp.gravehandsSeen then return wStr("gravehands", "the hands are up in this room") end
	-- ONE RETRY FOR A SUMMON THAT WAS NEVER CONFIRMED (v4.7.347, Apostate only): the stamp is written when we send, so a refusal or a lost line burnt the
	-- room for good, and here silence is evidence ("You mutter words of death and decay...", trigger 782). Not the Infernal: his line there comes from our
	-- logs outside the tower, and if it read otherwise in there, each room would cost him a second 3% essence (the v4.7.148 bug).
	local wait = GRAVEHANDS_CONFIRM - (nowT - (tonumber(ataxiaTemp.gravehandsAt) or 0))
	local again = same and isApostate and not ataxiaTemp.gravehandsRetried and wait <= 0
	-- BUILT OFF BALANCE IT NEVER RAN (q37): the game held it, and the next rebuild's `queue addclearfull` wiped it 0.3 s later, with the room stamped. So it
	-- stays in the round until what it costs falls (pieceDue): TYRANNY takes balance, the hands of an Apostate equilibrium (3 s BASE each; ABADMIN 2831, 144). The
	-- line ends it sooner (gravehandsSeen, trigger 782). 6 s: a deepfreeze (3.4 s) or an arc (4.4 s) in front of it is over by then.
	local go, stamp = pieceDue("gravehands", same and not again and ataxiaTemp.gravehandsAt or -math.huge, math.huge, isApostate and "eq" or "bal", GRAVEHANDS_CONFIRM, true)
	if not go then
		if not isApostate then return wStr("gravehands", "tyranny is one-time and was already cast in this room") end
		if ataxiaTemp.gravehandsRetried then return wStr("gravehands", "the hands were already retried in this room") end
		return wStr("gravehands", "waiting %.0f s more for the hands line", wait)
	end
	if not same then ataxiaTemp.gravehandsRetried, ataxiaTemp.gravehandsSeen = false, false
	elseif again then ataxiaTemp.gravehandsRetried = true end
	ataxiaTemp.infTyrannyRoom, ataxiaTemp.gravehandsAt = room, stamp
	return cmd..sp
end

-- "You mutter words of death and decay, and suddenly the ground breaks open all around as
-- hands of rotting flesh and white bone push out of the ground." (live, 2026-09-24)
--
-- The hands are up. That is all this records -- the once-per-room latch is already set
-- optimistically at send time, and this is what turns it from a guess into a fact so the
-- retry above knows not to fire.
--
-- It does NOT latch the boon. The base ability prints this line with or without Army of
-- the Dead, and the boon is what costs us 1.5% life essence and 350 mana a room -- a
-- wrong latch is paid for in every room after it. The BOONS row (mnemosyne/039) and the
-- claim line own that fact, and both are unambiguous.
function ataxiaBasher_gravehandsUp()
	ataxiaTemp = ataxiaTemp or {}
	ataxiaTemp.gravehandsSeen = true
	ataxiaTemp.gravehandsAt = (getEpoch and getEpoch()) or os.time()
	return true
end

-- Fury of Ages (Mnemosyne boon): "You can now use your fury ability for 45 minutes out of
-- every hour, and it grants an additional 4 strength (8 in Season 2) and 20% faster balance recovery, but
-- endurance costs are quadrupled under its effect."
--
-- Base FURY is +2 strength, 500 willpower after the first daily use, capped at 4 uses per
-- Achaean day -- which is why it is deliberately NOT automated normally. The boon changes
-- the economics completely: 45 minutes of every hour, +4 more strength and 20% faster
-- balance. That is a bashing buff worth holding up almost permanently.
--
-- The catch is QUADRUPLED ENDURANCE. Endurance is what runs out on a long grind, so this
-- watches EP and drops fury before it strands us:
--   * ON  at EP >= infFuryOnAt   (default 60%)
--   * OFF at EP <  infFuryOffAt  (default 25%)
-- The gap between the two is hysteresis on purpose -- flapping would be worse than not
-- using it, because each activation may cost 500 willpower. A 30s minimum between toggles
-- backs that up.
--
-- NOT INFERNAL-ONLY (v4.7.285). Fury is a RUNEWARDEN ability too -- the SnB combos in
-- `aliases/.../snb/003` and `snb/004` have sent `fury on` beside `falcon slay` for as long as
-- they have existed, and a falcon is a Runewarden's bird. This helper was reachable only from
-- `ataxiaBasher_infernalBashing`, so a Runewarden holding the boon got nothing: the same
-- one-class-at-a-time gap as Arc (v4.7.244) and the falcon/hyena redeploy (v4.7.284). It is
-- now called from the Runewarden round as well.
--
-- The `inf` PREFIX ON EVERY NAME IS KEPT DELIBERATELY (`infFuryOfAges`, `infFuryOn`,
-- `infFuryAt`, `infFuryOnAt`, `infFuryOffAt`) -- exactly the call made for `infIndiscriminate`
-- in v4.7.244. The boon flag is reset in three separate places, and a rename that missed one
-- would leave fury armed outside the tower, quadrupling endurance costs on a normal grind.
--
-- STATE IS NOW CONFIRMED, NOT OPTIMISTIC (v4.7.285). The note here used to say "no fury on/off
-- game line has been captured yet -- if one shows up, confirm from it instead." Two showed up:
--
--     Your eyes rage with fury.        -> it went up          (highlighting/055)
--     You're already raged with fury!  -> it was ALREADY up   (highlighting/056)
--
-- Both mean the same thing for our purposes, which is why one handler takes both: the refusal
-- is not a failure, it is the game telling us the state we wanted is the state we have.
--
-- THE END (v4.7.810): FURY lasts 45 min 15 s (OURS, 2026-12-21, twice). GMCP takes the defence `fury` away and lostDef (deffing/001) clears our
-- flag, so the next round raises it again (accepted 82 s after the lapse). A `fury on` that never ran (a later round deleted it) is asked
-- again after the 30 s hold when GMCP shows no `fury`. A raise costs 1.36 s and 1.42 s of equilibrium (OURS); with it a COMBINATION takes
-- 1.2 s and without it 1.6 s.
--
-- THE LIMIT (v4.7.847): "Too much fury in a day is unhealthy!" (highlighting/090) refuses a raise. OURS, 2026-12-22: 11 refusals from
-- 09:51:38 to 09:59:07, accepted at 09:59:59. The rule is UNKNOWN (.claude/classes/runewarden.md, "The limit of FURY"). So after a refusal we ask again
-- every 5 minutes and at the turn of the real hour, not every 30 s.
ataxiaBasher_FURY_ASK = 300
function ataxiaBasher_furyHeld()
	local at = ataxiaTemp and tonumber(ataxiaTemp.infFuryRefusedAt)
	if not at then return nil end
	local nowT = getEpoch()
	local left = ataxiaBasher_FURY_ASK - (nowT - at)
	if nowT < at or left <= 0 or math.floor(nowT / 3600) ~= math.floor(at / 3600) then return nil end
	return left
end

function ataxiaBasher_furyRefused()
	ataxiaTemp = ataxiaTemp or {}
	ataxiaTemp.infFuryOn, ataxiaTemp.infFuryOurs, ataxiaTemp.infFurySentAt = nil, nil, nil
	ataxiaTemp.infFuryRefusedAt = getEpoch()
	if infFuryOfAges and not ataxiaTemp.infFuryRefusedSaid then
		ataxiaTemp.infFuryRefusedSaid = true
		if leviEcho then
			leviEcho("bash", "<goldenrod>FURY is down<reset> -- the game says too much of it in one day. LEVI asks again every 5 minutes and at the full hour.")
		end
	end
end

function ataxiaBasher_infFury(sp)
	if not ataxiaBasher_towerBoon(infFuryOfAges) then return wStr("fury", ataxiaBasher_boonWhy(infFuryOfAges, "no Fury of Ages boon")) end
	local gv = (gmcp.Char and gmcp.Char.Vitals) or {}
	local ep, maxep = tonumber(gv.ep), tonumber(gv.maxep)
	if not ep or not maxep or maxep <= 0 then return wStr("fury", "the essence points cannot be read") end
	local pct = (ep / maxep) * 100
	local nowT = (getEpoch and getEpoch()) or os.time()
	ataxiaTemp = ataxiaTemp or {}
	-- 30 s between two changes; until our equilibrium falls the same one stays in the round (pieceDue): built off balance it was wiped 0.3 s later (q37).
	local function due()
		local go, stamp = pieceDue("fury", ataxiaTemp.infFuryAt, 30, "eq")
		if go then ataxiaTemp.infFuryAt = stamp end
		return go
	end
	local function waits() return wStr("fury", "changed %.0f s ago, the hold is 30 s", nowT - (tonumber(ataxiaTemp.infFuryAt) or 0)) end
	local onAt = tonumber(ataxiaBasher.infFuryOnAt) or 60
	local offAt = tonumber(ataxiaBasher.infFuryOffAt) or 25
	-- Sent and never confirmed (furyConfirmed takes the stamp off), and GMCP has no such defence: it did not run.
	if ataxiaTemp.infFuryOn and ataxiaTemp.infFurySentAt and pct >= onAt and ataxia.defences and not ataxia.defences.fury then
		ataxiaTemp.infFuryOn = nil
	end
	if not ataxiaTemp.infFuryOn and pct >= onAt then
		local held = ataxiaBasher_furyHeld()
		if held then return wStr("fury", "the game refused it (too much fury in a day): asked again in %.0f s or at the full hour", held) end
		if not due() then
			if ataxiaTemp.infFurySentAt then ataxiaTemp.infFuryOn = true end -- ours is under way. Without a send it stays down: GMCP says that it dropped
			return waits()
		end
		ataxiaTemp.infFuryOn = true
		ataxiaTemp.infFurySentAt = nowT -- ours if the game's raise line follows (ataxiaBasher_furyConfirmed)
		return "fury on"..sp
	-- Off: asked again after the hold while GMCP still shows the defence (a round that was replaced took `fury off` with it).
	-- Whose it is stays until it dropped (deffing/001 lostDef), so the end of the run can still turn ours off.
	elseif pct < offAt and (ataxiaTemp.infFuryOn or (ataxia.defences and ataxia.defences.fury)) then
		if not due() then return waits() end
		ataxiaTemp.infFuryOn = nil
		return "fury off"..sp
	end
	return wStr("fury", "essence %.0f%% is between the off line %s and the on line %s", pct, offAt, onAt)
end

-- FURY IS UP, from the game rather than from our own send (v4.7.285, triggers
-- highlighting/055-056). `Your eyes rage with fury.` and `You're already raged with fury!` both
-- resolve to the same fact, so both land here -- the second is a refusal only in wording.
--
-- It also stamps `infFuryAt`, which is the 30s anti-flap floor: a confirmation arriving from
-- the wade-entry check must not be followed a second later by the EP keeper deciding to toggle.
--
-- WHOSE FURY (review of 2026-12-16): `how` is "raised" (055, `Your eyes rage with fury.`) or "already" (056). A raise within
-- 10 s of our own `fury on` (ataxiaBasher_infFury, mnemosyne/008 M._furyCheck) is OURS, and only ours is turned off
-- when the boon goes (mnemosyne/004 M.clearTowerFlags): AB #558, FURY off and on again in one Achaean day costs 500 willpower,
-- and a FURY the player raised himself is his. "already" changes nothing: it was up before, whoever raised it.
function ataxiaBasher_furyConfirmed(how)
	ataxiaTemp = ataxiaTemp or {}
	local wasOn = ataxiaTemp.infFuryOn
	local nowT = (getEpoch and getEpoch()) or os.time()
	ataxiaTemp.infFuryOn = true
	ataxiaTemp.infFuryAt = nowT
	ataxiaTemp.infFuryRefusedAt, ataxiaTemp.infFuryRefusedSaid = nil, nil
	if how == "raised" then
		local sent = tonumber(ataxiaTemp.infFurySentAt)
		ataxiaTemp.infFuryOurs = (sent ~= nil and nowT - sent >= 0 and nowT - sent <= 10) or nil
	end
	ataxiaTemp.infFurySentAt = nil
	return wasOn and "already" or "raised"
end

-- Necrotic Aura (Mnemosyne boon): "While you are empowered by an aura of death, your
-- attacks will infect the body of your enemy, inhibiting them from healing."
--
-- The "aura of death" is the DEATHAURA defence (GMCP-tracked, `ataxia.defences.deathaura`,
-- raised by the bare `deathaura` command). So the boon turns an ordinary standing defence
-- into a damage multiplier against every self-healing denizen -- exactly the mobs that
-- otherwise out-heal a slow kill ("...ceases tending to his wounds"). Keep it up.
--
-- Defence-gated, so it re-ups ONLY when GMCP says it actually dropped, with a 10s
-- attempt-hold for the defence line to land. Not gated on danger level: unlike a word-
-- balance buff this is the thing making our attacks land harder, and it costs nothing
-- per swing once standing.
function ataxiaBasher_infDeathaura(sp)
	if not ataxiaBasher_towerBoon(infNecroticAura) then return wStr("deathaura", ataxiaBasher_boonWhy(infNecroticAura, "no Necrotic Aura boon")) end
	if ataxia.defences and ataxia.defences.deathaura then return wStr("deathaura", "the deathaura defence is up") end
	local nowT = (getEpoch and getEpoch()) or os.time()
	ataxiaTemp = ataxiaTemp or {}
	-- It costs equilibrium for the Infernal too, and the defence comes with the cast (OURS,
	-- kb/raw/logs/ours/2026-10-27_135412_Tabethys.log:13074-13080), so the replay ends there (v4.7.809).
	local may, noMana = ataxia_manaMaySpend(300) -- BASE (kb/raw/abadmin/necromancy_deathaura_138.txt)
	if not may then return wStr("deathaura", "%s", noMana) end
	local go, stamp = pieceDue("deathaura", ataxiaTemp.infDeathauraAt, 10, "eq")
	if not go then return wStr("deathaura", "tried %.0f s ago, the hold is 10 s", nowT - (tonumber(ataxiaTemp.infDeathauraAt) or 0)) end
	ataxiaTemp.infDeathauraAt = stamp
	return "deathaura"..sp
end

-- Indiscriminate (Mnemosyne boon): "Your Arc is now effective against denizens."
--
-- ARC is WEAPONMASTERY, not an Infernal ability -- so it belongs to EVERY knight
-- (Infernal, Paladin, Runewarden, Unnamable) and to all four specs. It shipped
-- Infernal-only in v4.7.145 purely because that was the class in the tower when the boon
-- was first captured, which left the other three knights holding a boon that did nothing
-- (user, 2026-08-10: "When a knight class, and this boon, if denizens is more than 2
-- please use arc instead"). Renamed from `ataxiaBasher_infArc` to match what it covers.
-- The boon FLAG keeps its legacy `infIndiscriminate` name: it is reset in three separate
-- places (run start, confirmed run end, the claim alias) and a missed rename there would
-- silently leave arc armed outside the tower, where it is a 4.75s swing that does nothing.
--
-- Arc normally reads "Works on: Adventurers and room", so it is dead weight in PvE; the
-- boon is what makes it hit denizens. The UNTARGETED form damages EVERYONE in the room
-- for 4.75s of balance; naming a target hits only them for 3.00s. We always want the room
-- form -- one wide swing instead of several narrow ones.
--
-- THE THRESHOLD IS 3, NOT 2 (v4.7.244, user-directed: "more than 2"). It spends BALANCE,
-- so like Tyranny it REPLACES the round's swing rather than riding alongside it, and the
-- arithmetic says the same thing the user did: 4.75s of arc against a ~2s dsl is 2.375
-- normal swings, so at TWO denizens arc lands 2 hits where focused swinging lands ~2.4 --
-- a loss. At three it lands 3 and wins, and the margin widens with every extra mob. Two
-- was the old default and was one denizen short of paying for itself.
--
-- `ataxiaBasher.arcAt` tunes it; the old `ataxiaBasher.infArcAt` is still honoured so an
-- existing hand-tuned value is not silently discarded. Neither is ever WRITTEN, so this is
-- a pure read-time default change with no migration to get wrong.
local function arcLine() return tonumber(ataxiaBasher.arcAt or ataxiaBasher.infArcAt) or 3 end
function ataxiaBasher_knightArc()
	if not ataxiaBasher_towerBoon(infIndiscriminate) then return wStr("arc", ataxiaBasher_boonWhy(infIndiscriminate, "no Indiscriminate boon")) end
	if ataxiaBasher.shielded then return wStr("arc", "a denizen shield is up: break it first") end -- break the shield first
	local areaHeld, areaWhy = false, nil
	if ataxiaBasher_areaHeld then areaHeld, areaWhy = ataxiaBasher_areaHeld() end
	if areaHeld then return wStr("arc", "%s", areaWhy) end
	local M = ataxia.mnemosyne
	local n = (M and M._denizenCount and M._denizenCount()) or 0
	if n < arcLine() then return wStr("arc", "%s denizen(s) here, the line is %s", n, arcLine()) end
	local long = tooLongForStepOut(ARC_SECS) -- in front of the count of tries: a held arc is none
	if long then return wStr("arc", "%s", long) end
	-- PROOF OF LIFE (v4.7.245). Arc has no cooldown and no in-flight replay, so nothing here
	-- ever knew whether it actually fired -- and v4.7.244 handed it to three knights that have
	-- never run it. A silent refusal (wrong spec, nothing wielded, some prerequisite we do not
	-- know about) would spend EVERY round at 3+ denizens on nothing, in a crowded tower room:
	-- the exact "a feature that quietly never fires" shape this codebase keeps getting bitten
	-- by, in the exact situation v4.7.243 exists to survive.
	--
	-- The fire line (highlighting/046) sets `arcOk`, and that short-circuits this for good --
	-- once arc is proven for this character we stop policing it.
	--
	-- COUNT ATTEMPTS, NOT CALLS. This function runs on every 0.3s `queue addclearfull` rebuild,
	-- so a naive counter would reach three before the first arc had left the queue -- the same
	-- phantom-stamp trap that burned the battlerage rotations. The 4s gate (one arc's 4.75s
	-- balance, minus slack) collapses a round's rebuilds into a single attempt, and a gap
	-- between fights simply reads as the next attempt, which is correct.
	--
	-- It WARNS and does not disable: the diagnosis is a guess until the user confirms it, and
	-- a wrong auto-disable would silently remove a working ability. Worst case is one echo.
	if not ataxiaTemp.arcOk then
		local nowT = (getEpoch and getEpoch()) or os.time()
		if (nowT - (tonumber(ataxiaTemp.arcTryAt) or 0)) > 4 then
			ataxiaTemp.arcTryAt = nowT
			ataxiaTemp.arcTries = (tonumber(ataxiaTemp.arcTries) or 0) + 1
			if ataxiaTemp.arcTries >= 3 and not ataxiaTemp.arcWarned then
				ataxiaTemp.arcWarned = true
				ataxiaEcho("ARC swung 3 times with no fire line -- it may not be landing for this "
					.. "spec. Check it, or set <a_darkmagenta>ataxiaBasher.arcAt = 99<reset> to park it.")
			end
		end
	end
	-- No venom: denizens ignore the affliction, and a venom-less arc keeps the line short.
	return "arc"
end

-- THE SPEC'S OWN SWING at denizen `id`, with whatever that knight has in his hands. For a kept hit (below); the four knight rounds build the same text.
local KNIGHT_SWING = { ["Dual Cutting"] = "dsl %d", ["Two Handed"] = "slaughter %d speed", ["Dual Blunt"] = "doublewhirl %d" }
function ataxiaBasher_knightSwing(id)
	id = tonumber(id)
	return id and string.format(KNIGHT_SWING[ataxia.vitals.knight] or "combination %d slice smash", id) or nil
end

-- A PIECE OF A KEPT HIT THAT STRIKES THE WHOLE ROOM (basher/001 ataxiaBasher_refreshHit), as it may go NOW (q37). The hit and run sends the hit of its first
-- trip again on each way in.
--   * TYRANNY and the hands of the grave stand once in a room: "Undead hands already claw at the living in this location." (OURS), and no blow. The
--     swing goes in their place, for an Apostate too: his summon is the whole round (ataxiaBasher_apostateBashing), with a battlerage at the most beside it.
--   * ARC holds us in there for 4.4 s, against 1.9 s of a dsl (OURS): not when who we saw in there would bring us under the escape line by then, not when the
--     trips began for one blow over the bar or for the measured rate of that room, and not for fewer denizens than ARC needs. We stand next door, so
--     S.hitMayCost cannot answer: it prices the room we are in.
-- Nil: no such piece, or it goes as it is.
function ataxiaBasher_areaKept(piece, id)
	piece = piece:lower()
	if piece == "summon hands of the grave" then return tonumber(id) and "deadeyes " .. id .. " bleed bleed" or "", "once in a room" end
	if piece == "tyranny" then return ataxiaBasher_knightSwing(id) or "", "once in a room" end
	if piece ~= "arc" then return end
	local S = ataxia.mnemosyne and ataxia.mnemosyne.swarm
	local hr = S and S._hitRun
	if type(hr) ~= "table" then return end
	local left = 0
	for i in pairs(type(hr.seen) == "table" and hr.seen or {}) do if not (hr.gone and hr.gone[i]) then left = left + 1 end end
	local why
	if left < arcLine() then why = string.format("%d in there, the line is %d", left, arcLine())
	elseif tonumber(hr.big) then why = "one blow in there took " .. hr.big
	elseif S._roomRateHard and S._roomRateHard(hr.room) then why = select(2, S._roomRateHard(hr.room))
	elseif tooDear(hr.kinds, ARC_SECS) then why = string.format("%.1f s in there would bring us under the escape line", ARC_SECS)
	end
	if why then return ataxiaBasher_knightSwing(id) or "", why end
end

-- QUASH (Oppression): "Adventurers and denizens", 4.00 seconds of EQUILIBRIUM, deals
-- damage and strips magical shields. That makes it the right answer to a shielded denizen
-- for Infernal -- it costs equilibrium, so it strips the shield WITHOUT spending rage (the
-- standing doctrine). NOT FREE (v4.7.553): the swing behind it waits for that equilibrium
-- (kb/mechanics/balance-and-queueing.md, "An equilibrium rider is not free"). Shielded rounds only; short attempt-hold
-- because the eq cost means one per round at most.
function ataxiaBasher_infQuash(sp)
	if not ataxiaBasher.shielded then return wStr("quash", "no denizen shield up") end
	if ataxiaBasher.infQuash == false then return wStr("quash", "the infQuash setting is off") end
	local nowT = (getEpoch and getEpoch()) or os.time()
	ataxiaTemp = ataxiaTemp or {}
	if (nowT - (tonumber(ataxiaTemp.infQuashAt) or 0)) < 4 then return wStr("quash", "tried %.0f s ago, the hold is 4 s", nowT - (tonumber(ataxiaTemp.infQuashAt) or 0)) end
	ataxiaTemp.infQuashAt = nowT
	return "quash "..target..sp
end

function ataxiaBasher_infernalBashing()
	local command, sp = "", ataxia.settings.separator
	local raze, bash, spec = "", "", ataxia.vitals.knight
	local brage = ataxiaBasher_assembleBattlerage()
	local braze = ataxiaBasher.battlerage.Infernal.raze
	local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
	if W then W.useLadder("basher.Infernal", { "raze (rage)", "raze", "gravehands", "arc", "bash" }) end
	if W and not ataxiaBasher.shielded then W.skip("raze (rage)", "no denizen shield up"); W.skip("raze", "no denizen shield up") end
	-- Boon-gated room nuke; rides ahead of the swing (see above).
	local graveHands = ataxiaBasher_infGravehands(sp)
	-- Necrotic Aura keeper: re-raises the deathaura defence when it drops, so every
	-- attack keeps inhibiting denizen healing. Prefixed to whatever the round does.
	-- DEATHAURA (3.50 s eq, AB) and FURY (2.00 s eq, WIKI) are NOT FREE (v4.7.553): the swing
	-- waits for them. While an escape owns the equilibrium (a pull's step out rides the swing)
	-- neither goes (ataxiaBasher_classRiderHeld, basher/001).
	-- Winter's Heart deepfreeze no longer rides here (2026-12-01): with no cooldown of its own it
	-- could hold the swing back every round in a crowd, so it is its own rider round
	-- (ataxiaBasher_deepfreezeRider, sent from the assembler in basher/001).
	-- Nor in the round of a TYRANNY: it goes once in a room, and behind their equilibrium the game held it. Our balance stayed up, so pieceDue read that as a
	-- refusal, the next rebuild wiped the held one, and the room went without. They go in the next round.
	local held = graveHands ~= "" or riderHeld("deathaura", "fury")
	if graveHands ~= "" then wSkip("deathaura", "tyranny goes first"); wSkip("fury", "tyranny goes first") end
	local aura = held and "" or (ataxiaBasher_infDeathaura(sp)..ataxiaBasher_infFury(sp))

	-- HYENA MAUL is a PET order -- it costs us no balance and no equilibrium, so the only
	-- thing limiting it is its own cooldown. It used to be baked INSIDE each spec's swing
	-- string, which meant every round that replaces the swing silently dropped it:
	-- Tyranny rounds, Arc rounds, shielded-without-rageraze rounds, and Dual Blunt (which
	-- never had it at all). Hoisted into its own rider so it rides EVERY round (user:
	-- "hyena maul should be used as much as it can be").
	--
	-- The one exception is a shielded denizen: the maul would splash off the shield and
	-- burn the full cooldown for nothing, so we hold it the ~3s until the shield lapses.
	-- Skipping there is what MAXIMISES landed mauls.
	local maul = ""
	if not ataxiaBasher.shielded and ataxiaBasher_petAsk("hyena") then
		maul = "hyena maul "..target..sp
	end
	-- Dying, the 20 rage are for SOULSHIELD (basher/001): the rage raze took 17 of them, and the balance razes the shield as well.
	-- Only then: with two denizens here the normal order picks SOULSHIELD at full health too, and the rage raze is worth more.
	local saves = brage ~= "" and brage == tostring(ataxiaBasher.battlerage.Infernal.special)..sp and ataxiaBasher_dyingNow()

	if spec == "Dual Cutting" then
		-- RAZESLASH, spelled out (user, v4.7.151). RSL is the game's own short form too ("Syntax: RAZESLASH|RSL",
		-- kb/raw/abadmin/weaponmastery_razeslash_534.txt); this text called it a personal alias until 2026-12-24.
		raze = "razeslash "..target
		bash = "dsl "..target..sp
	elseif spec == "Two Handed" then
		-- SPEED rides at the END of the weaponmastery attack (the game, 2026-12-07: "Battlefury speed/precision
		-- can now be added inline at the end of a weaponmastery attack"); no separate BATTLEFURY FOCUS.
		raze = (ataxiaBasher_twoHandRaze and ataxiaBasher_twoHandRaze(target, "splinter") or "splinter "..target).." speed"
		-- The weapon with the higher measured DPS (basher/015, v4.7.455).
		local wield = ataxiaBasher_twoHandPick and ataxiaBasher_twoHandWield(ataxiaBasher_twoHandPick(), sp) or ""
		bash = wield.."slaughter "..target.." speed"..sp
	elseif spec == "Dual Blunt" then
		raze = "fracture "..target
		bash = "doublewhirl "..target
	else
		raze = "combination "..target.." raze smash"
		bash = "combination "..target.." slice smash"
	end
	
	-- Which kind of round this is, for the Two Handed DPS ledger: only "single" is recorded.
	ataxiaTemp.twoHandRound = "other"
	if ataxiaBasher.shielded then
		-- QUASH rides the equilibrium here (strips the shield + damages, works on
		-- denizens) while the balance razer does its own job -- see ataxiaBasher_infQuash.
		-- Not while an escape owns the equilibrium: the raze still strips the shield.
		local quash = riderHeld("quash") and "" or ataxiaBasher_infQuash(sp)
		if ataxiaBasher.rageraze and ataxia.vitals.rage >= 17 and not ataxiaBasher_brBlocked() and not saves then
			if W then W.pick("raze (rage)", "a denizen shield is up, rageraze is on and rage %s is 17 or more", ataxia.vitals.rage) end
			command = aura..quash..braze..sp..bash
		else
			if W then
			  W.skip("raze (rage)", "%s", saves and "the rage is for soulshield: we are dying" or ataxiaBasher.rageraze and ("rage " .. tostring(ataxia.vitals.rage) .. " is under 17, or we are indifferent") or "the rageraze setting is off")
			  W.pick("raze", "a denizen shield is up: the spec's raze strips it")
			end
			command = aura..quash..raze..sp..brage
		end
	elseif graveHands ~= "" then
		-- TYRANNY spends 3.00s of BALANCE, so it IS the round -- it cannot ride alongside
		-- the swing the way an eq ability would. The battlerage still goes with it (rage
		-- is its own resource). One-time, so it only pre-empts the swing once. The maul
		-- still rides: it is a pet order, not one of OUR balances.
		if W then W.pick("gravehands", "Army of the Dead: the summon is this round's balance action and replaces the swing") end
		command = aura..maul..brage..graveHands:gsub(sp.."$", "")
	else
		-- ARC (Indiscriminate boon) likewise spends balance and so replaces the swing --
		-- one 4.75s room-wide hit instead of several single-target ones. The maul still
		-- rides: it is a pet order, not one of OUR balances.
		local arc = ataxiaBasher_knightArc()
		if arc ~= "" and spec == "Two Handed" and ataxiaBasher_twoHandWield then
			-- Arc swings a sword: a warhammer in hand gets it refused (user, v4.7.455).
			arc = ataxiaBasher_twoHandWield("bastard", sp)..arc
		end
		if arc == "" and spec == "Two Handed" then ataxiaTemp.twoHandRound = "single" end
		if spec == "Two Handed" and ataxiaBasher_twoHandSay then
			ataxiaBasher_twoHandSay((arc ~= "") and "arc" or "normal")
		end
		if W then
		  if arc ~= "" then W.pick("arc", "Indiscriminate: the arc hits every denizen here")
		  else W.pick("bash", "the %s swing: no shield and no arc", tostring(spec)) end
		end
		command = aura..maul..brage..sp..((arc ~= "") and arc or bash)
	end

	return command
end

-- ELUSIVE FOOLERY (Mnemosyne boon, v4.7.258): "While slippery, your dexterity is increased by
-- 2, the defence allows you to shrug off webs, ropes, and other entanglements, but your
-- constitution is reduced by 1."
--
-- Everything it gives is conditional on the SLIPPERY defence being up, so the whole handling is
-- "keep slippery raised" -- the same defence-keeper shape as infDeathaura / senselessFlurryNumb
-- / dwFlashforward: defence-gated on the GMCP read, attempt-held so an unconfirmed raise cannot
-- cost every round, and prefixed to the round rather than replacing anything.
--
-- `slippery` is a KNOWN Jester defence in this package (the defences map and classDefences both
-- carry it), so neither the name nor the raising command is invented.
--
-- The -1 constitution is accepted rather than managed: it is the price of the boon and there is
-- nothing to decide about it. Shrugging off entanglements is worth having in the tower on its
-- own -- webs and ropes are exactly what strands an escape.
function ataxiaBasher_jesterSlippery(sp)
	if not ataxiaBasher_towerBoon(mnemElusiveFoolery) then return wStr("slippery", ataxiaBasher_boonWhy(mnemElusiveFoolery, "no Elusive Foolery boon")) end
	if ataxia.defences and ataxia.defences.slippery then return wStr("slippery", "the slippery defence is up") end
	local nowT = (getEpoch and getEpoch()) or os.time()
	ataxiaTemp = ataxiaTemp or {}
	if (nowT - (tonumber(ataxiaTemp.jesterSlipperyAt) or 0)) < 10 then return wStr("slippery", "tried %.0f s ago, the hold is 10 s", nowT - (tonumber(ataxiaTemp.jesterSlipperyAt) or 0)) end
	ataxiaTemp.jesterSlipperyAt = nowT
	return "slippery"..sp
end

-- Is it safe to BADJOKE right now? Only interesting while TOUGH CROWD is held, because that is
-- the boon that turns our own joke into a self-affliction.
--
-- "Telling a bad joke will cause psychic damage to all denizens present, but your comedic flair
-- is so horrific that doing so will cause you to become STUPID AND STUNNED."
--
-- Stun blocks every action outright, and stupidity is the affliction this codebase already
-- documents as EATING QUEUED COMMANDS (the Pinnacle death, v4.7.116). So each use buys AoE
-- damage at the price of a window in which we cannot act or reliably queue -- which is fine in
-- a fight we are winning and lethal in one we are leaving. Every escape this session has been
-- lost to something that stopped us moving; deliberately stunning ourselves mid-retreat would
-- be doing it on purpose.
function ataxiaBasher_jesterJokeSafe()
	if not ataxiaBasher_towerBoon(mnemToughCrowd) then return true end -- no self-affliction: nothing to weigh
	if ataxiaTemp and ataxiaTemp.escapeMode then return false end
	local M = ataxia.mnemosyne
	if M and M.roomLava and M.roomLava() then return false end
	if M and M.swarm and M.swarm.state == "recovering" then return false end
	if ataxia.afflictions and (ataxia.afflictions.stun or ataxia.afflictions.paralysis) then
		return false -- already unable to act; a second stun only extends it
	end
	-- Defaulted, not conditional (the v4.7.255 rule): a guard that evaporates because a config
	-- key is missing would stun us at crash HP on a fresh profile.
	local s = M and M._cfg and M._cfg()
	local esc = (s and s.swarm and tonumber(s.swarm.escapeAt)) or 35
	local hp = ((ataxiaBasher_safeHpp and ataxiaBasher_safeHpp()) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.hpp)) -- the estimate while health is hidden (basher/018)
	if hp and hp <= esc then return false end
	return true
end

-- BADJOKE. Base ability (AB 681): syntax `BADJOKE`, works on "Adventurers, denizens, and room",
-- 3.00s of EQUILIBRIUM, 100 mana, and it strips the rebounding aura and shield defences from
-- everyone who hears it.
--
-- SYNTAX CORRECTION (v4.7.258): this was sent as `badjoke <target>`. The ability takes NO
-- target -- it is a room effect -- so every shield-break the Jester basher has ever thrown was
-- a malformed command. Nothing surfaced it because a rejected command is silent here.
--
-- TOUGH CROWD adds psychic damage to all denizens, which makes it worth throwing on an
-- UNSHIELDED round too. It costs equilibrium and rides beside the balance swing; NOT FREE
-- (v4.7.553): the swing waits for that equilibrium (kb/mechanics/balance-and-queueing.md, "An equilibrium rider is not free"). And the boon's self-stun means the limit is not equilibrium, it is
-- how often we can afford to be unable to act. Hence a cooldown far longer than the 3s eq, a
-- crowd gate (it is AoE), a mana floor (100 a throw, and mana is one-way under Corrupted
-- Breath), and jesterJokeSafe above.
function ataxiaBasher_jesterBadjoke(sp, shielded)
	if not ataxiaBasher_jesterJokeSafe() then return wStr("badjoke", "not safe: escape mode, lava, a recovering swarm, already stunned or paralysed, or health at or under the escape line") end
	-- 100 mana a throw. Keep headroom rather than bottoming out the pool: running out of mana
	-- is a kill condition, and with a manaleech boon it does not come back.
	local mp = tonumber(ataxia.vitals and ataxia.vitals.mp) or 0
	if mp < (tonumber(ataxiaBasher.jesterJokeMana) or 300) then return wStr("badjoke", "mana %s is under %s", mp, tonumber(ataxiaBasher.jesterJokeMana) or 300) end
	if shielded and not (ataxiaTemp and ataxiaTemp.giftGiver and ataxiaBasher_towerBoon(mnemToughCrowd)) then return "badjoke"..sp end -- the shield strip: no boon or crowd needed
	if not ataxiaBasher_towerBoon(mnemToughCrowd) then return wStr("badjoke", ataxiaBasher_boonWhy(mnemToughCrowd, "no Tough Crowd boon")) end
	if ataxiaTemp and ataxiaTemp.giftGiver then return wStr("badjoke", GUEST_HERE) end
	local M = ataxia.mnemosyne
	local n = (M and M._denizenCount and M._denizenCount()) or 0
	if n < (tonumber(ataxiaBasher.jesterJokeAt) or 2) then return wStr("badjoke", "%s denizen(s) here, the line is %s", n, tonumber(ataxiaBasher.jesterJokeAt) or 2) end
	local nowT = (getEpoch and getEpoch()) or os.time()
	ataxiaTemp = ataxiaTemp or {}
	if (nowT - (tonumber(ataxiaTemp.jesterJokeAt) or 0)) < (tonumber(ataxiaBasher.jesterJokeCd) or 12) then
		return wStr("badjoke", "tried %.0f s ago, the cooldown is %s s", nowT - (tonumber(ataxiaTemp.jesterJokeAt) or 0), tonumber(ataxiaBasher.jesterJokeCd) or 12)
	end
	ataxiaTemp.jesterJokeAt = nowT
	return "badjoke"..sp
end

-- APOSTATIC (Mnemosyne boon): "Your priestess tarot now deals magic damage to denizens instead
-- of healing them."
--
-- AB 605 (captured 2026-10-07): `FLING PRIESTESS AT <target>`, works on denizens, **3.00 seconds
-- of BALANCE**. That is the same balance as BOP, so the card can only ever REPLACE the swing on
-- its round. Until v4.7.385 it was appended BESIDE the bop (the old comment guessed equilibrium),
-- which made one of the two a refusal on every card round.
--
-- OFF BY DEFAULT (user, 2026-10-07: "Just account for it, dont use it for now"). Holding the boon
-- arms nothing; `ataxiaBasher.jesterPriestess = true` opts in. Whether a fling consumes an
-- INSCRIBED card is still unconfirmed, so the generous cooldown stays
-- (`ataxiaBasher.jesterPriestessCd`, default 20s).
--
-- Returns the full replacement command (no trailing separator) or "".
function ataxiaBasher_jesterPriestess()
	if not ataxiaBasher_towerBoon(mnemApostatic) then return wStr("priestess", ataxiaBasher_boonWhy(mnemApostatic, "no Apostatic boon")) end
	if not ataxiaBasher.jesterPriestess then return wStr("priestess", "the jesterPriestess setting is off") end
	if type(target) ~= "number" then return wStr("priestess", "the target is not a denizen") end
	if ataxiaBasher.shielded then return wStr("priestess", "a denizen shield is up: break it first") end -- break the shield first
	local nowT = (getEpoch and getEpoch()) or os.time()
	ataxiaTemp = ataxiaTemp or {}
	-- Refused and held off balance (ANOTHER PLAYER, 2026-12-17 ZFg8NcfR:122-125). Replayed for no longer than
	-- the 3 s of balance it costs, so a second card can never run (v4.7.809).
	local go, stamp = pieceDue("priestess", ataxiaTemp.jesterPriestessAt, tonumber(ataxiaBasher.jesterPriestessCd) or 20, "bal", 3, true)
	if not go then
		return wStr("priestess", "tried %.0f s ago, the cooldown is %s s", nowT - (tonumber(ataxiaTemp.jesterPriestessAt) or 0), tonumber(ataxiaBasher.jesterPriestessCd) or 20)
	end
	ataxiaTemp.jesterPriestessAt = stamp
	return "fling priestess at "..target
end

-- The balance swing: BOP or GALLOWSHUMOUR.
--
-- GALLOWSHUMOUR vs BOP (AB 2680, confirmed 2026-08-11). Against a denizen gallowshumour needs no
-- puppet, deals PSYCHIC damage off the better of intellect or strength, and "the closer they are
-- to death, the sharper your wit cuts": increased damage under 50% health, and further under 25%.
-- So 50% is the documented breakpoint. 2.10s of balance, and it takes a TARGET.
--
-- MOTLEY BOP (Mnemosyne boon, v4.7.385): "Your pranks bop ability has a 50% chance to strike
-- another denizen in your location, dealing blunt damage." (Bop, AB 661: 3.00s balance, needs a
-- wielded blackjack.) Switching to gallowshumour throws that splash away, so with the boon and a
-- crowd (`ataxiaBasher.jesterMotleyAt`, default 2) we keep bopping however low the target is
-- (user: keep bopping in crowds). Alone, the execute bonus wins as before.
function ataxiaBasher_jesterAttack(mobhp)
	if (tonumber(mobhp) or 100) >= 50 then return "bop " end
	if ataxiaBasher_towerBoon(mnemMotleyBop) then
		local M = ataxia.mnemosyne
		local n = (M and M._denizenCount and M._denizenCount())
			or (ataxia.denizensHere and #ataxia.denizensHere) or 0
		if n >= (tonumber(ataxiaBasher.jesterMotleyAt) or 2) then return "bop " end
	end
	return "gallowshumour "
end

function ataxiaBasher_jesterBashing()
	local command, sp = "", ataxia.settings.separator
	local brage = ataxiaBasher_assembleBattlerage()
	local raze = ataxiaBasher.battlerage.Jester.raze
	local wield = "wield blackjack;wield shield"..sp
	-- ataxiaBasher_infoHp (basher/001): never the health of the denizen that just died
	local mobhp = ataxiaBasher_infoHp() or 100
	local attack = ataxiaBasher_jesterAttack(mobhp)
	local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
	if W then W.useLadder("basher.Jester", { "raze (rage)", "badjoke", "raze", "priestess", "swing" }) end
	if W and not ataxiaBasher.shielded then W.skip("raze (rage)", "no denizen shield up"); W.skip("raze", "no denizen shield up") end
	-- Keep SLIPPERY up (Elusive Foolery) ahead of everything: it is a defence, not a swing.
	local slip = ataxiaBasher_jesterSlippery(sp)

	if ataxiaBasher.shielded then
		local joke = ataxiaBasher_jesterBadjoke(sp, true)
		if ataxiaBasher.rageraze and ataxia.vitals.rage >= 17 and not ataxiaBasher_brBlocked() then
			if W then W.pick("raze (rage)", "a denizen shield is up, rageraze is on and rage %s is 17 or more", ataxia.vitals.rage) end
			command = slip..wield..raze..sp..attack..target
		elseif joke ~= "" then
			if W then
			  W.skip("raze (rage)", "%s", ataxiaBasher.rageraze and ("rage " .. tostring(ataxia.vitals.rage) .. " is under 17, or we are indifferent") or "the rageraze setting is off")
			  W.pick("badjoke", "a denizen shield is up and the joke is safe: badjoke strips it")
			end
			command = slip..wield..joke..brage
		else
			-- Tough Crowd made the joke unsafe (or mana is short): fall back to the rage raze
			-- rather than standing there shielded. Better a spent battlerage than a stun at
			-- crash HP or a round that does nothing.
			if W then
			  W.skip("raze (rage)", "%s", ataxiaBasher.rageraze and ("rage " .. tostring(ataxia.vitals.rage) .. " is under 17, or we are indifferent") or "the rageraze setting is off")
			  W.pick("raze", "a denizen shield is up and the joke is not available: the free raze strips it")
			end
			command = slip..wield..(ataxiaBasher_brBlocked() and (attack..target) or (raze..sp..brage))
		end
	else
		-- The joke spends equilibrium and rides beside the swing (the swing waits for it: NOT FREE,
		-- v4.7.553). The priestess card spends
		-- BALANCE (AB 605) and so takes the swing's place on its round (opt-in only).
		-- Not while an escape owns the equilibrium (ataxiaBasher_classRiderHeld): the swing goes alone.
		local joke = riderHeld("badjoke") and "" or ataxiaBasher_jesterBadjoke(sp, false)
		local card = ataxiaBasher_jesterPriestess()
		local swing = (card ~= "") and card or (attack..target)
		if W then
		  if card ~= "" then W.pick("priestess", "Apostatic: the priestess card replaces the swing")
		  else W.pick("swing", "%s%s", attack .. target, joke ~= "" and "; badjoke rides" or "") end
		end
		command = slip..wield..joke..brage..sp..swing
	end

	return command
end

-- Stormhammer/GUI prep, split out of magiBashing. The autobash loop pre-calls this once BEFORE
-- the attack (genrunning/004) so stormhammerTargets/GUI are current. It must NOT run the
-- battlerage: magiBashing is invoked twice per cycle (that pre-call + the real assembleAttack
-- call), and now that magiBattlerage ARMS its cooldowns on fire, a full pre-call would arm them
-- and the real call would then return "" -- Magi would send no battlerage at all. So the pre-call
-- does prep only; the send-path magiBashing does prep + battlerage. Cache-gated, so running the
-- prep in both is cheap.
function ataxiaBasher_magiStormPrep()
   -- GUI updates only when room contents have changed (dirty flag set by stormhammer invalidation)
   if ataxiaBasher_stormhammerDirty then
      ataxia_Update_RoomContents()
      if zgui then zgui.showRoomInfo() end
   end
   ataxiaBasher_stormhammer()
end

-- Winter's Heart (Mnemosyne boon): "Your deepfreeze spell can now be used against denizens
-- and deals cold damage to all denizens in the location."
--
-- DEEPFREEZE is Elementalism, but it is ALSO granted by the Bracers of Frost artefact --
-- the same bracers the swarm module points for icewalls -- so this is not Magi-only and
-- the helper is deliberately class-agnostic.
--
-- It is an equilibrium CAST: for Magi it takes the same eq slot horripilation/elemental surge
-- would have used, and is the round. For a class whose attacks spend balance it is NOT FREE
-- (v4.7.553): the swing waits for its equilibrium (kb/mechanics/balance-and-queueing.md, "An
-- equilibrium rider is not free"). No client cooldown here: one cast per equilibrium is its own
-- limit, exactly as Kkractle's elemental surge works. So the Infernal no longer puts it in front of
-- the swing: since 2026-12-01 it is its own rider round with a landing and a gap
-- (ataxiaBasher_deepfreezeRider below, sent from the assembler in basher/001).
--
-- Crowd-gated at 2+ (user-directed): the whole value is hitting the room, and against a
-- lone denizen an ordinary attack is better than a spread nuke.
-- DIVINE THUNDER CATACLYSM (Mnemosyne boon, v4.7.190): "Your Shindo thunderstorm ability
-- now deals electric damage to all denizens in your location." SHIN THUNDERSTORM is already
-- a room ability (AB 314, "Works on/against: Room"); the boon is what makes it hurt
-- DENIZENS, turning it into free crowd damage while we bash.
--
-- IT RIDES, IT DOES NOT REPLACE. AB says 4.00s of EQUILIBRIUM, so unlike the Thunderclap bisect
-- (4s BALANCE, which displaces the swing) this is prefixed alongside. NOT FREE (v4.7.553): the
-- swing waits for that equilibrium (kb/mechanics/balance-and-queueing.md, "An equilibrium rider is not free"). That resource-type distinction is the whole
-- reason these two crowd abilities are wired so differently.
--
-- Gated at 3+ denizens (user rule), higher than the 2+ used for the balance-spending crowd
-- swings, and the reason is the OTHER resource: 30 Shin energy is a large chunk of a pool
-- that infuse and the Bladed Reflexes SHIN AUGMENT are both drawing on. At two mobs a
-- room nuke does not repay emptying the pool the rest of the round depends on.
--
-- Cooldown is stamped on SEND and then RE-STAMPED from the confirmed strike line (trigger
-- 054 -> ataxiaBasher_bmThunderstormConfirm), so the 4s runs from the moment it actually
-- landed rather than from the moment we queued it. The send-side stamp is still the
-- backstop: an eaten cast then costs us one window instead of jamming the loop.
--
-- Not modelled: "likely to jangle the nerves of those struck" is presumably epilepsy on the
-- denizens, but ataxiaBasher_BR_AFFS carries no epilepsy entry and the apply line is
-- uncaptured, so nothing reads it yet.
function ataxiaBasher_bmThunderstorm(sp)
	if not ataxiaBasher_towerBoon(mnemDivineThunder) then return wStr("thunderstorm", ataxiaBasher_boonWhy(mnemDivineThunder, "no Divine Thunder boon")) end
	if ataxiaTemp and ataxiaTemp.giftGiver then return wStr("thunderstorm", GUEST_HERE) end
	if ataxiaBasher.shielded then return wStr("thunderstorm", "a denizen shield is up: break it first") end -- break the shield first
	local M = ataxia.mnemosyne
	local n = (M and M._denizenCount and M._denizenCount()) or 0
	if n < (tonumber(ataxiaBasher.thunderstormAt) or 3) then return wStr("thunderstorm", "%s denizen(s) here, the line is %s", n, tonumber(ataxiaBasher.thunderstormAt) or 3) end

	-- 30 Shin, and the pool is contested (infuse, SHIN AUGMENT). `thunderstormReserve`
	-- keeps a configurable buffer back for them; 0 by default, i.e. spend down to empty.
	local shin = ataxiaBasher_shinNow()
	if shin < (30 + (tonumber(ataxiaBasher.thunderstormReserve) or 0)) then return wStr("thunderstorm", "shin %s is under %s", shin, 30 + (tonumber(ataxiaBasher.thunderstormReserve) or 0)) end

	local nowT = (getEpoch and getEpoch()) or os.time()
	ataxiaTemp = ataxiaTemp or {}
	local go, stamp = pieceDue("thunderstorm", ataxiaTemp.bmShinStormAt, 4, "eq", 3) -- (v4.7.809)
	if not go then return wStr("thunderstorm", "the shared 4 s storm clock: %.0f s left", 4 - (nowT - (tonumber(ataxiaTemp.bmShinStormAt) or 0))) end
	ataxiaTemp.bmShinStormAt = stamp
	return "shin thunderstorm"..sp
end

-- MIDNIGHT SNOW'S ICY HEART (Mnemosyne boon, v4.7.195): "Your Shindo blizzard ability now
-- deals cold damage to all denizens in your location." The exact twin of Divine Thunder
-- Cataclysm, and AB BLIZZARD (315) confirms it down to the numbers -- SHIN BLIZZARD,
-- "Works on/against: Room", 4.00s of EQUILIBRIUM, 30 Shin energy. Only the damage TYPE
-- differs: cold, where the thunderstorm is electric.
--
-- Because every cost is identical, these two are not two riders -- they are ONE slot with a
-- choice of damage type, which is why the picker below exists rather than a second copy of
-- the crowd gate. Casting both in a round would be the v4.7.193 same-resource collision:
-- 60 shin, two 4s equilibrium spends, one of them rejected outright.
--
-- Not modelled, deliberately: the AB says blizzard also "destroys any heat vibration" and
-- leaves "a temporary obscuring snowstorm" in the room. Whether that snowstorm hinders our
-- own targeting or denizen visibility has never been observed, so nothing here reads it --
-- but it is the first thing to check if the basher starts losing track of mobs in rooms it
-- has just blizzarded. (Heat-vibration destruction is a Magi crystalism concern, not ours.)
function ataxiaBasher_bmBlizzard(sp)
	if not ataxiaBasher_towerBoon(mnemIcyHeart) then return wStr("blizzard", ataxiaBasher_boonWhy(mnemIcyHeart, "no Midnight Snow's Icy Heart boon")) end
	if ataxiaTemp and ataxiaTemp.giftGiver then return wStr("blizzard", GUEST_HERE) end
	if ataxiaBasher.shielded then return wStr("blizzard", "a denizen shield is up: break it first") end -- break the shield first
	local M = ataxia.mnemosyne
	local n = (M and M._denizenCount and M._denizenCount()) or 0
	if n < (tonumber(ataxiaBasher.blizzardAt) or tonumber(ataxiaBasher.thunderstormAt) or 3) then
		return wStr("blizzard", "%s denizen(s) here, the line is %s", n, tonumber(ataxiaBasher.blizzardAt) or tonumber(ataxiaBasher.thunderstormAt) or 3)
	end

	local shin = ataxiaBasher_shinNow()
	if shin < (30 + (tonumber(ataxiaBasher.thunderstormReserve) or 0)) then return wStr("blizzard", "shin %s is under %s", shin, 30 + (tonumber(ataxiaBasher.thunderstormReserve) or 0)) end

	local nowT = (getEpoch and getEpoch()) or os.time()
	ataxiaTemp = ataxiaTemp or {}
	local go, stamp = pieceDue("blizzard", ataxiaTemp.bmShinStormAt, 4, "eq", 3) -- (v4.7.809)
	if not go then return wStr("blizzard", "the shared 4 s storm clock: %.0f s left", 4 - (nowT - (tonumber(ataxiaTemp.bmShinStormAt) or 0))) end
	ataxiaTemp.bmShinStormAt = stamp
	return "shin blizzard"..sp
end

-- Damage-type synonyms, matching the BM_INFUSE table: the tower's suppression affixes name
-- the TYPE in their sentence ("All cold damage you deal is reduced by 33%"), not the ability.
local BM_STORM = {
	lightning = { cmd = ataxiaBasher_bmThunderstorm, types = { "electricity", "electric", "lightning" } },
	ice       = { cmd = ataxiaBasher_bmBlizzard,     types = { "cold", "ice", "frost" } },
}
-- Thunderstorm first so a player who only owns Divine Thunder behaves exactly as before.
local BM_STORM_ORDER = { "lightning", "ice" }

-- ONE shin room-nuke per round, choosing the damage type the ripple is NOT suppressing.
--
-- This is the payoff for owning both boons: Iceproof ("All cold damage you deal is reduced
-- by 33%") makes us thunderstorm, and an electric-suppressing ripple makes us blizzard. It
-- is the same trick ataxiaBasher_bmInfuse plays with the four infuses, and it works for the
-- same reason -- the affix nulls a damage TYPE, and we happen to have two ways to deal it.
--
-- If both are suppressed, or neither, the preference order decides. Each helper self-gates
-- (boon, shield, crowd, shin, cooldown) and stamps only when it actually returns a command,
-- so calling them in order costs nothing on a round where the first says no.
function ataxiaBasher_bmShinStorm(sp)
	local M = ataxia and ataxia.mnemosyne
	local order = ataxiaBasher.bmStormPrefs or BM_STORM_ORDER
	local fallback
	for _, element in ipairs(order) do
		local entry = BM_STORM[element]
		if entry then
			fallback = fallback or entry
			local suppressed = false
			if M and M.damageNulled then
				for _, t in ipairs(entry.types) do
					if M.damageNulled(t) then suppressed = true; break end
				end
			end
			if not suppressed then
				local cmd = entry.cmd(sp)
				if cmd ~= "" then return cmd end
				-- That storm's own gate said no (boon not held, shin short, on cooldown);
				-- try the next damage type rather than forfeiting the round's nuke.
			end
		end
	end
	-- Everything suppressed: a 33% reduction still beats no AoE at all, so cast anyway.
	return (fallback and fallback.cmd(sp)) or ""
end

-- Fire-line confirmation for the storm (trigger 054, captured live 2026-08-01). Restamps the
-- cooldown from the LANDED moment. Every owned rotation ability wants both a fire line to
-- confirm and a refusal line to cancel; this is the confirm half. No refusal line has been
-- seen yet -- the send-side stamp covers that gap in the meantime.
-- Restamps the SHARED shin-storm slot: thunderstorm and blizzard cost the same 30 shin and
-- the same 4s of equilibrium, so one stamp covers both (v4.7.195). No blizzard fire line has
-- been captured yet -- when it is, point its trigger here too.
function ataxiaBasher_bmThunderstormConfirm()
	ataxiaTemp = ataxiaTemp or {}
	ataxiaTemp.bmShinStormAt = (getEpoch and getEpoch()) or os.time()
end

-- THE DECISION LOG (misc_scripts/034). A helper that refuses records why, as a skip of the open
-- frame (the basher's, opened by ataxiaBasher_attack), and returns "" exactly as before. The reason
-- is a string.format pattern formatted only while the log records, so the off path builds no string.
-- No frame open (a test, another caller): nothing is recorded.
local function refuse(name, why, ...)
  local W = ataxiaWhy
  if W then W.skip(name, why, ...) end
  return ""
end

-- MAY A MAGI'S ROOM CAST BE PAID? Never with less mana than it costs (v4.7.860): the game refuses it, and a DEEPFREEZE has no clock that ends the
-- tries. Else the priest's floor (ataxia_manaMaySpend). An unknown reading (0, blackout) stops nothing.
local function magiMaySpend(cost)
  local mp = tonumber(ataxia and ataxia.vitals and ataxia.vitals.mp)
  if mp and mp > 0 and mp < cost then return false, "mana " .. mp .. ", and it costs " .. cost end
  return ataxia_manaMaySpend(cost)
end

function ataxiaBasher_winterDeepfreeze(sp)
  if not ataxiaBasher_towerBoon(mnemWintersHeart) then return refuse("deepfreeze", ataxiaBasher_boonWhy(mnemWintersHeart, "no Winter's Heart boon")) end
  if ataxiaTemp and ataxiaTemp.giftGiver then return refuse("deepfreeze", GUEST_HERE) end
  if ataxiaBasher.shielded then return refuse("deepfreeze", "a denizen shield is up: erode first") end -- break the shield first
  local M = ataxia.mnemosyne
  local n = (M and M._denizenCount and M._denizenCount()) or 0
  if n < (tonumber(ataxiaBasher.deepfreezeAt) or 2) then
    return refuse("deepfreeze", "%s denizen(s) here, the line is %s", n, tonumber(ataxiaBasher.deepfreezeAt) or 2)
  end
  local may, noMana = magiMaySpend(500) -- BASE (kb/raw/abadmin/elementalism_deepfreeze_723.txt), each round of a crowd
  if not may then return refuse("deepfreeze", "%s", noMana) end
  return "cast deepfreeze"..sp
end

-- THE INFERNAL'S DEEPFREEZE IS ITS OWN ROUND (2026-12-01). Until then ataxiaBasher_infernalBashing put
-- it in front of every round at 2+ denizens. It has no cooldown of its own, so it was in every rebuild,
-- and the swing waits for its equilibrium in either order (kb/mechanics/balance-and-queueing.md, "An
-- equilibrium rider is not free"): in a crowd it could take each recovery ahead of the swing. Now the
-- assembler (basher/001) sends it ALONE with ataxiaBasher_riderRound, after the soulstorm.
--
-- THE LANDING. No first-person deepfreeze line against a denizen is captured (only another player's
-- third-person "Kaden gestures grandly, and causes a deepfreeze to settle over his enemies.",
-- kb/raw/logs/ours/2026-11-03_081009_Froedine.log:1931; the PvP trigger magi_offense_tracking/014
-- matches "You drain the heat from the air around your enemies", not confirmed against denizens). So
-- the landing is OUR EQUILIBRIUM FALLING after the send: the cast starts only with equilibrium up, the
-- round is the cast alone, and the next equilibrium spend in that window is the cast (gmcp.Char.Vitals.eq,
-- which update_stuff/004 copies to ataxia.vitals.eq; the dispatch rebuilds on every vitals change,
-- genrunning/004). Until it falls, every rebuild replays the same command (`queue addclearfull` wipes the
-- queued one each 0.3 s), for DEEPFREEZE_HOLD s at most. After the landing or the bound, deepfreeze waits
-- DEEPFREEZE_GAP s: 3.40 s of its equilibrium (OURS) plus one swing, so the swing has the next recovery.
-- A false landing (another action took the equilibrium, e.g. a class cure's round) costs one deepfreeze.
-- Infernal only: Magi casts it as its round (ataxiaBasher_magiBashing), and no other round called it.
-- The command, or "" with the reason recorded.
local DEEPFREEZE_HOLD = 4
local DEEPFREEZE_GAP = 6

function ataxiaBasher_deepfreezeRider(sp, class)
  sp = sp or ((ataxia.settings and ataxia.settings.separator) or ";")
  ataxiaTemp = ataxiaTemp or {}
  local T = ataxiaTemp
  if not ataxiaBasher_towerBoon(mnemWintersHeart) then
    T.deepfreezePendingAt = nil
    return refuse("deepfreeze", "no Winter's Heart boon")
  end
  if class ~= "Infernal" then
    return refuse("deepfreeze", "the rider round is the Infernal's; %s does not cast it here", tostring(class))
  end
  local nowT = (getEpoch and getEpoch()) or os.time()
  local room = (gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num) or "unknown"
  local eqUp = channelUp("eq")
  local pend = tonumber(T.deepfreezePendingAt)
  if pend then
    if eqUp == false then
      T.deepfreezePendingAt, T.deepfreezeGapAt = nil, nowT
      return refuse("deepfreeze", "landed: our equilibrium fell after the send; the swing has the next recovery")
    elseif T.deepfreezePendingRoom ~= room then
      T.deepfreezePendingAt = nil -- we moved: nothing is known to have run
    elseif (nowT - pend) >= DEEPFREEZE_HOLD then
      T.deepfreezePendingAt, T.deepfreezeGapAt = nil, nowT
      return refuse("deepfreeze", "no landing within %d s: the swing goes first", DEEPFREEZE_HOLD)
    else
      -- The replay, while the crowd and the shield still allow it (winterDeepfreeze says why not).
      local again = ataxiaBasher_winterDeepfreeze(sp)
      if again == "" then T.deepfreezePendingAt = nil end
      return again
    end
  end
  local gap = tonumber(T.deepfreezeGapAt)
  if gap and (nowT - gap) < DEEPFREEZE_GAP then
    return refuse("deepfreeze", "the swing's turn: %.1f s of the %d s gap left", DEEPFREEZE_GAP - (nowT - gap), DEEPFREEZE_GAP)
  end
  local cmd = ataxiaBasher_winterDeepfreeze(sp)
  if cmd == "" then return "" end
  if eqUp ~= true then
    return refuse("deepfreeze", "our equilibrium is %s: the landing is read off its fall, so the cast starts with it up",
      eqUp == false and "down" or "unknown")
  end
  T.deepfreezePendingAt, T.deepfreezePendingRoom = nowT, room
  return cmd
end

-- Evocation of Fire (Mnemosyne boon): "Your elementalism hellfumes ability now deals fire damage to
-- all denizens in your location and afflicts them with inhibit for 5 seconds. This can only occur
-- once every 30 seconds." CAST HELLFUMES (Elementalism, ABADMIN 724: channels air and earth, room,
-- BASE 4.00 s eq, ours 3.12 s observed; kb/raw/live/hellfumes_evocation_2026-11-27.txt).
-- Cast it each time the 30 s proc is ready and the room has a crowd. The two clocks are stamped
-- ON THE GAME'S LINES (triggers magi_offense_tracking/019 and 020), not here: the round is rebuilt
-- every prompt and queued with addclearfull, so a stamp made at build time would make the next
-- rebuild replace the queued cast.
function ataxiaBasher_magiHellfumes(sp)
  if not ataxiaBasher_towerBoon(mnemEvocationFire) then return refuse("hellfumes", ataxiaBasher_boonWhy(mnemEvocationFire, "no Evocation of Fire boon")) end
  if ataxiaTemp and ataxiaTemp.giftGiver then return refuse("hellfumes", GUEST_HERE) end
  if ataxiaBasher.shielded then return refuse("hellfumes", "a denizen shield is up: erode first") end -- break the shield first
  local M = ataxia.mnemosyne
  local n = (M and M._denizenCount and M._denizenCount()) or 0
  if n < (tonumber(ataxiaBasher.hellfumesAt) or 2) then
    return refuse("hellfumes", "%s denizen(s) here, the line is %s", n, tonumber(ataxiaBasher.hellfumesAt) or 2)
  end
  local nowT = (getEpoch and getEpoch()) or os.time()
  local t = ataxiaTemp or {}
  local procAt, castAt = tonumber(t.evocationFireAt) or 0, tonumber(t.hellfumesCastAt) or 0
  if nowT - procAt < 30 then return refuse("hellfumes", "the proc's 30 s clock: %.0f s left", 30 - (nowT - procAt)) end
  -- NO-PROC HOLD: a cast landed after the last proc and gave no proc, so our 30 s clock was wrong
  -- (the boon's own clock is still running). Do not cast again until 10 s after that cast, or
  -- every round would spend 4 s of equilibrium on a cast that does nothing extra.
  if castAt > procAt and nowT - castAt < 10 then
    return refuse("hellfumes", "no-proc hold: the last cast gave no proc, %.0f s left", 10 - (nowT - castAt))
  end
  local may, noMana = magiMaySpend(200) -- BASE (kb/raw/abadmin/elementalism_hellfumes_724.txt)
  if not may then return refuse("hellfumes", "%s", noMana) end
  return "cast hellfumes"..sp
end

-- Master of Four (Mnemosyne boon): "Casting simultaneity deals four elemental bursts of damage to
-- all denizens in your location as fire, cold, electric, and blunt damage. There is a 30 seconds
-- cooldown before this effect can occur again." SIMULTANEITY: Self, BASE 4.00 s eq (ours 3.27 s),
-- 1000 mana (kb/raw/live/evocation_earth_master_of_four_2026-11-27.txt). The proc line was captured 2026-11-29 (trigger 032 paints it), but
-- the CAST line is the clock, stamped by triggers general/012_Fortify (ataxiaTemp.simultaneityCastAt).
-- Mana: never spend past the `manause` floor (the pattern of ataxiaBasher_monkMindCrush).
function ataxiaBasher_magiMasterOfFour(sp)
  if not ataxiaBasher_towerBoon(mnemMasterOfFour) then return refuse("masteroffour", ataxiaBasher_boonWhy(mnemMasterOfFour, "no Master of Four boon")) end
  if ataxiaTemp and ataxiaTemp.giftGiver then return refuse("masteroffour", GUEST_HERE) end
  if ataxiaBasher.shielded then return refuse("masteroffour", "a denizen shield is up: erode first") end
  local M = ataxia.mnemosyne
  local n = (M and M._denizenCount and M._denizenCount()) or 0
  if n < (tonumber(ataxiaBasher.masterOfFourAt) or 2) then
    return refuse("masteroffour", "%s denizen(s) here, the line is %s", n, tonumber(ataxiaBasher.masterOfFourAt) or 2)
  end
  local nowT = (getEpoch and getEpoch()) or os.time()
  local castAt = tonumber((ataxiaTemp or {}).simultaneityCastAt) or 0
  if nowT - castAt < 30 then return refuse("masteroffour", "on its 30 s cooldown: %.0f s left", 30 - (nowT - castAt)) end
  local mp = tonumber(ataxia.vitals.mp) or 0
  local floor = ataxia_manaKeep()
  if mp - 1000 < floor then return refuse("masteroffour", "mana %s - 1000 would cross the manause floor %.0f", mp, floor) end
  return "simultaneity"..sp
end

-- Evocation of Earth (Mnemosyne boon): "Your elementalism quake ability now deals blunt damage to
-- all denizens in your location and stuns them for 3 seconds when cast. This can only occur once
-- every 30 seconds." CAST QUAKE: channel earth, Room, BASE 3.20 s eq, 250 mana. The proc line
-- "Elemental Earth manifests in a seismic wave of Garash's wrath, stunning all around you." (kb/raw/
-- live/evocation_earth_proc_2026-11-28.txt) is the 30 s clock (trigger magi_offense_tracking/027 ->
-- ataxiaTemp.evocationEarthAt); the cast line (021 -> quakeCastAt) feeds the no-proc hold, like
-- hellfumes.
function ataxiaBasher_magiQuake(sp)
  if not ataxiaBasher_towerBoon(mnemEvocationEarth) then return refuse("quake", ataxiaBasher_boonWhy(mnemEvocationEarth, "no Evocation of Earth boon")) end
  if ataxiaTemp and ataxiaTemp.giftGiver then return refuse("quake", GUEST_HERE) end
  if ataxiaBasher.shielded then return refuse("quake", "a denizen shield is up: erode first") end
  local M = ataxia.mnemosyne
  local n = (M and M._denizenCount and M._denizenCount()) or 0
  if n < (tonumber(ataxiaBasher.quakeAt) or 2) then
    return refuse("quake", "%s denizen(s) here, the line is %s", n, tonumber(ataxiaBasher.quakeAt) or 2)
  end
  local nowT = (getEpoch and getEpoch()) or os.time()
  local t = ataxiaTemp or {}
  local procAt, castAt = tonumber(t.evocationEarthAt) or 0, tonumber(t.quakeCastAt) or 0
  if nowT - procAt < 30 then return refuse("quake", "the proc's 30 s clock: %.0f s left", 30 - (nowT - procAt)) end
  -- NO-PROC HOLD (as hellfumes): a cast after the last proc that gave no proc -> no recast for 10 s.
  if castAt > procAt and nowT - castAt < 10 then
    return refuse("quake", "no-proc hold: the last cast gave no proc, %.0f s left", 10 - (nowT - castAt))
  end
  local may, noMana = magiMaySpend(250) -- BASE (kb/raw/abadmin/elementalism_quake_2039.txt)
  if not may then return refuse("quake", "%s", noMana) end
  return "cast quake"..sp
end

-- Evocation of Water (Mnemosyne boon, v4.7.539): "Your elementalism flood ability now deals cold
-- damage to all denizens in your location and afflicts them with clumsiness for 5 seconds. This can
-- only occur once every 30 seconds." CAST FLOOD (ABADMIN 726: channel water, Room, BASE 4.00 s eq,
-- 250 mana; kb/raw/live/evocation_water_boon_2026-11-29.txt). NO flood cast line and NO proc line is
-- captured. Two lines are therefore INFERRED: the proc "Elemental Water manifests in ..." (trigger
-- magi_offense_tracking/029 -> evocationWaterAt) and the game's queue run line (030 -> floodCastAt).
-- Gates as quake. BACKSTOP for the case that neither line matches (flood every round, ~3.4 s of eq
-- each): floodFirstPickAt is the first pick of an attempt. The round is rebuilt every prompt and
-- queued with addclearfull, so the cast must keep being returned for 8 s (a stamp that suppressed it
-- at build time would replace the queued cast before it fires). After 8 s with no cast or proc line
-- newer than the first pick, refuse until 30 s after it. A cast line seen but no proc after it: a
-- recast inside the boon's own 30 s gives no proc, so hold until 30 s after the first pick too.
function ataxiaBasher_magiFlood(sp)
  if not ataxiaBasher_towerBoon(mnemEvocationWater) then return refuse("flood", ataxiaBasher_boonWhy(mnemEvocationWater, "no Evocation of Water boon")) end
  if ataxiaTemp and ataxiaTemp.giftGiver then return refuse("flood", GUEST_HERE) end
  if ataxiaBasher.shielded then return refuse("flood", "a denizen shield is up: erode first") end
  local M = ataxia.mnemosyne
  local n = (M and M._denizenCount and M._denizenCount()) or 0
  if n < (tonumber(ataxiaBasher.floodAt) or 2) then
    return refuse("flood", "%s denizen(s) here, the line is %s", n, tonumber(ataxiaBasher.floodAt) or 2)
  end
  local nowT = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp = ataxiaTemp or {}
  local t = ataxiaTemp
  local procAt, castAt = tonumber(t.evocationWaterAt) or 0, tonumber(t.floodCastAt) or 0
  if nowT - procAt < 30 then return refuse("flood", "the proc's 30 s clock: %.0f s left", 30 - (nowT - procAt)) end
  if castAt > procAt and nowT - castAt < 10 then
    return refuse("flood", "no-proc hold: the last cast gave no proc, %.0f s left", 10 - (nowT - castAt))
  end
  local may, noMana = magiMaySpend(250) -- BASE (kb/raw/abadmin/elementalism_flood_726.txt); before the first pick is stamped
  if not may then return refuse("flood", "%s", noMana) end
  local firstAt = tonumber(t.floodFirstPickAt)
  if not firstAt or nowT - firstAt >= 30 then
    firstAt = nowT
    t.floodFirstPickAt = nowT -- a new attempt
  end
  local age = nowT - firstAt
  if castAt > firstAt and procAt < firstAt and age < 30 then
    return refuse("flood", "the cast after the first pick gave no proc: hold to 30 s, %.0f s left", 30 - age)
  end
  if age > 8 and castAt <= firstAt and procAt <= firstAt then
    return refuse("flood", "no cast or proc line seen %.0f s after the first pick: lines not recognised, hold to 30 s", age)
  end
  return "cast flood"..sp
end

-- Evocation of Air (Mnemosyne boon, v4.7.543): "Your elementalism gust ability now deals cutting
-- damage to all denizens in your location and afflicts them with sensitivity for 5 seconds. This can
-- only occur once every 30 seconds." CAST GUST (ABADMIN 702: channel air, BASE 3.00 s eq, 40 mana;
-- kb/raw/live/evocation_air_boon_2026-11-30.txt). The command is the ROOM form: never `at <target>
-- <direction>`, which blows an adventurer. NO gust cast line and NO proc line is captured: the proc
-- "Elemental Air manifests in ..." (trigger magi_offense_tracking/035 -> evocationAirAt) and the
-- queue run line (036 -> gustCastAt) are INFERRED. Same gates, no-proc hold and first-pick backstop
-- as flood (gustFirstPickAt: cast for up to 8 s, then refuse until 30 s after the first pick).
function ataxiaBasher_magiGust(sp)
  if not ataxiaBasher_towerBoon(mnemEvocationAir) then return refuse("gust", ataxiaBasher_boonWhy(mnemEvocationAir, "no Evocation of Air boon")) end
  if ataxiaTemp and ataxiaTemp.giftGiver then return refuse("gust", GUEST_HERE) end
  if ataxiaBasher.shielded then return refuse("gust", "a denizen shield is up: erode first") end
  local M = ataxia.mnemosyne
  local n = (M and M._denizenCount and M._denizenCount()) or 0
  if n < (tonumber(ataxiaBasher.gustAt) or 2) then
    return refuse("gust", "%s denizen(s) here, the line is %s", n, tonumber(ataxiaBasher.gustAt) or 2)
  end
  local nowT = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp = ataxiaTemp or {}
  local t = ataxiaTemp
  local procAt, castAt = tonumber(t.evocationAirAt) or 0, tonumber(t.gustCastAt) or 0
  if nowT - procAt < 30 then return refuse("gust", "the proc's 30 s clock: %.0f s left", 30 - (nowT - procAt)) end
  if castAt > procAt and nowT - castAt < 10 then
    return refuse("gust", "no-proc hold: the last cast gave no proc, %.0f s left", 10 - (nowT - castAt))
  end
  local firstAt = tonumber(t.gustFirstPickAt)
  if not firstAt or nowT - firstAt >= 30 then
    firstAt = nowT
    t.gustFirstPickAt = nowT -- a new attempt
  end
  local age = nowT - firstAt
  if castAt > firstAt and procAt < firstAt and age < 30 then
    return refuse("gust", "the cast after the first pick gave no proc: hold to 30 s, %.0f s left", 30 - age)
  end
  if age > 8 and castAt <= firstAt and procAt <= firstAt then
    return refuse("gust", "no cast or proc line seen %.0f s after the first pick: lines not recognised, hold to 30 s", age)
  end
  return "cast gust"..sp
end

-- HIS ARRIVAL TAKES THE QUEUED ROUND AWAY (update_stuff/003 builds it again without the attacks on the whole room). What such an attack stamped when it was
-- picked is given back, or its room or its clock counts as used for a cast that never ran: a storm never came back in that room. If the old round runs after
-- all (no new one goes out while we are stunned), the game's own lines stamp it again: highlighting/033, 072 and 073, magi_offense_tracking/030 and 036.
-- TYRANNY and CHRONO DISTORTION keep their stamp: they have no replay, so each later round takes them out of the queue as well.
function ataxiaBasher_guestCame()
  local t, nowT = ataxiaTemp or {}, (getEpoch and getEpoch()) or os.time()
  local function giveBack(pending, hold, stamp)
    local at = tonumber(t[pending])
    if at and nowT - at < hold then t[pending], t[stamp] = nil, nil end
  end
  giveBack("dragonRampagePendingAt", 3, "dragonRampageAt")
  giveBack("dragonSweepPendingAt", 3, "dragonSweepAt")
  giveBack("dragonStormPendingAt", STORM_HOLD, "dragonStormRoom") -- its floor of 10 s and the flourish's 15 s are over when he goes, after 20 s
  giveBack("bardFlourishPendingAt", FLOURISH_HOLD, "bardFlourishFrontUsed")
  for first, cast in pairs({ floodFirstPickAt = "floodCastAt", gustFirstPickAt = "gustCastAt" }) do
    local at = tonumber(t[first]) -- an attempt whose cast line did not come yet
    if at and (tonumber(t[cast]) or 0) <= at then t[first] = nil end
  end
end

-- STORMHAMMER AT 3+ DENIZENS IN THE TOWER (user, 2026-11-27: "use stormhammer if 3 or more denizens
-- are in the room in wading"; and "stormhammer only for denizens 3 plus, not 1 or 2. Staffcast is
-- better usage there"). CAST STORMHAMMER AT <t> [AND <t> [AND <t>]] (ABADMIN 741: adventurers and
-- denizens, BASE 6.00 s eq, 1200 mana). The old branch in magiBashing needs the saved toggle
-- `abshuse` AND stormhammerTargets, which holds only denizens named in targetList[areaKey]; this one
-- takes its targets straight from ataxia.denizensHere (non-own only), and in the tower it does not
-- need the toggle. "In the tower" is ataxiaBasher.inMnemosyne (the wade lifecycle's flag, the one
-- ataxiaBasher_areaKey and ataxiaBasher_isNoFleeArea read; basher/001), NOT M._inRun(), which also
-- needs the reporting token. Targets: up to 3 ids, the current `target` first, the rest by id.
--
-- The non-own denizen ids here, the current `target` first, the rest by id. Shared by the tower
-- stormhammer and the Magi kite's hit (mnemosyne/018).
function ataxiaBasher_magiRoomIds()
  local own = ataxiaBasher_isOwnDenizen
  local ids, tid = {}, tonumber(target)
  for id, name in pairs(ataxia.denizensHere or {}) do
    local n = tonumber(id)
    if n and not (own and own(name)) then ids[#ids + 1] = n end
  end
  table.sort(ids, function(a, b)
    if (a == tid) ~= (b == tid) then return a == tid end
    return a < b
  end)
  return ids
end

-- 1200 mana for stormhammer, never past the `manause` floor (the pattern of ataxiaBasher_monkMindCrush).
function ataxiaBasher_magiStormMana()
  return (tonumber(ataxia.vitals and ataxia.vitals.mp) or 0) - 1200 >= (ataxia_manaKeep())
end

local function stormAt(ids)
  local list = {}
  for i = 1, math.min(3, #ids) do list[i] = tostring(ids[i]) end
  return "cast stormhammer at "..table.concat(list, " and ")
end

function ataxiaBasher_magiTowerStormhammer(sp)
  if not (ataxiaBasher.inMnemosyne) then return refuse("tower stormhammer", "not in the tower") end
  if ataxiaBasher.shielded then return refuse("tower stormhammer", "a denizen shield is up: erode first") end
  local ids = ataxiaBasher_magiRoomIds()
  if #ids < (tonumber(ataxiaBasher.towerStormAt) or 3) then
    return refuse("tower stormhammer", "%s denizen(s) here, the line is %s", #ids, tonumber(ataxiaBasher.towerStormAt) or 3)
  end
  if not ataxiaBasher_magiStormMana() then return refuse("tower stormhammer", "mana: 1200 would cross the manause floor") end
  return stormAt(ids)..sp
end

-- THE MAGI WIELD RULE (maintainer, 2026-11-30, verbatim): "For magi we should always be wielding
-- these two things / Wielded: Left hand: staff569815 a primordial staff / Right hand: shield45368 a
-- Shield of Absorption / For every attack too!" Returns `wield left <staff><sp>wield right <shield><sp>`,
-- which magiBashing puts in front of EVERY round it returns, inside the same queued line as the spell
-- (never a separate send: the next `queue addclearfull` would delete it). The items are the player's
-- own, from ataxia_magiHands (misc_scripts/038), the same ones as in PvP. The text is magi.wieldPrefix
-- (levi_scripts/mage/004_Magi_Offense); the fallback below covers a load order where it is not defined
-- yet, and `magi` being nil (this file loads for every class). INFERRED SYNTAX: `WIELD LEFT|RIGHT
-- <item>`; no help file is captured, only `wield left lyre` in our own code and memory.
function ataxiaBasher_magiWield(sp)
  sp = sp or (ataxia and ataxia.settings and ataxia.settings.separator) or ";"
  if type(magi) == "table" and type(magi.wieldPrefix) == "function" then return magi.wieldPrefix(sp) end
  local staff, shield = ataxia_magiHands()
  return (staff and ("wield left " .. staff .. sp) or "") .. (shield and ("wield right " .. shield .. sp) or "")
end

-- THE MAGI KITE'S HIT (v4.7.530, mnemosyne/018). While the kite is in its cast phase in the fight
-- room, this is the round's hit: STORMHAMMER at 3 when 3 or more non-own denizens are here and the
-- mana allows it, otherwise the STAFFCAST the round uses today (`staff cast horripilation at <t>`).
-- User, 2026-11-27: "stormhammer only for denizens 3 plus, not 1 or 2. Staffcast is better usage
-- there." ELEMENTAL SURGE comes first when it is ready (v4.7.579, ataxiaBasher_magiSurgeReady). The kite
-- steps out on the game's line for the one that went out (triggers magi_offense_tracking/022, 023, 038). Returns the command (no separator added when sp is "") and
-- its kind, or "" and the reason.
function ataxiaBasher_magiKiteHit(sp)
  sp = sp or ""
  local K = ataxia.mnemosyne and ataxia.mnemosyne.magiKite
  if not (K and K.castReady) then return refuse("kite", "no kite loaded"), "no kite loaded" end
  local ready, why = K.castReady()
  if not ready then return refuse("kite", why), why end
  local ids = ataxiaBasher_magiRoomIds()
  if #ids == 0 then return refuse("kite", "no denizen here"), "no denizen here" end
  if ataxiaBasher_magiSurgeReady(#ids) then return "elemental surge"..sp, "elemental surge" end
  if #ids >= 3 and ataxiaBasher_magiStormMana() then return stormAt(ids)..sp, "stormhammer" end
  -- The staffcast hits our target if it is in this room, else the first denizen here: after a step
  -- the basher's `target` can still name a denizen of the room we left.
  local tid, here = tonumber(target), false
  for _, id in ipairs(ids) do if id == tid then here = true end end
  local pick = here and tid or ids[1]
  -- A SHIELD ON OUR TARGET (fix review 2026-12-04): the round skips the erode while the kite's hit is
  -- due, and a staffcast into the shield rebounds ("A dizzying beam of energy strikes you", trigger 336):
  -- dizziness threw us from the saddle in the fire elementals death. Hit another denizen here; with
  -- none, no kite hit this round, so the erode goes first.
  if here and ataxiaBasher.shielded then
    local other
    for _, id in ipairs(ids) do if id ~= tid then other = id; break end end
    if not other then
      local why = "our target's shield is up and no other denizen is here: the erode goes first"
      return refuse("kite", why), why
    end
    pick = other
  end
  return "staff cast horripilation at "..tostring(pick)..sp, "staffcast"
end

-- The Magi round's rungs in the order of the if/elseif ladder below (the decision log's
-- ataxiaWhy.useLadder): a rung above the pick with no skip recorded shows as "not taken".
local MAGI_LADDER = { "pull hit", "bloodboil", "erode", "masteroffour", "hellfumes", "quake", "flood", "gust", "kite", "deepfreeze",
  "summon ashbeast", "elemental surge", "tower stormhammer", "stormhammer", "horripilation" }

-- THE SWARM'S PULL HIT IS SHORT (2026-11-30, the Dyissan death). The pull (mnemosyne/009, "hit once
-- and pull back") rides its step out on THIS round (S.decorate), and the step waits in the free queue
-- for our equilibrium. The death's pull hit was the tower stormhammer: "Equilibrium used: 4.69s"
-- (OURS), and the escape behind it waited at 65 -> 49%. Equilibrium of the other rungs, with whose
-- figure it is (kb/mechanics/balance-and-queueing.md, .claude/classes/magi.md):
--   staff cast horripilation 1.56 s OURS          stormhammer 4.69 s OURS (BASE 6.00)
--   bloodboil 3.12 s OURS (this log; BASE 4.00)  simultaneity 3.27 s OURS (BASE 4.0)
--   hellfumes 3.12 s OURS (BASE 4.00)            flood BASE 4.0, quake BASE 3.2, elemental surge BASE 3.6
--   (a BASE figure is ours x0.85, the Aldar Diadem: 2.7-3.4 s)
--   deepfreeze: no figure recorded; erode: no figure recorded
-- Every rung but the staffcast is at least ~1.7x its cost. v4.7.543 made the staffcast the pull's hit
-- always. User, 2026-12-01 (a pull at 3 gnolls, 2026-11-30 log): "We should be stormhammering here
-- at 3 targets in the room" -- the rule of 2026-11-27 ("stormhammer only for denizens 3 plus, not 1
-- or 2"). So the pull's hit is the kite's hit: STORMHAMMER at 3+ non-own denizens here when the mana
-- allows it, else the staffcast. User, 2026-12-01: "if we are dying fast, we should leave, heal up and
-- then stormhammer once and run out of the room again". The Dyissan cause stays covered by
-- S.dyingFastRecent: no pull starts within its memory, the escape goes first, the swarm recovers to
-- `returnAt` (85%), and the next pull's hit is this stormhammer.
-- The staffcast hits our target when it is here, else the first denizen here.
-- ELEMENTAL SURGE comes first at 2+ when it is ready (v4.7.579): more base damage on each denizen than
-- stormhammer, in 2.81 s against 4.69 s, so the step out goes 1.88 s sooner (.claude/classes/magi.md, "Which AOE").
-- Returns the command and its kind ("elemental surge", "stormhammer" or "staffcast"), or nil.
-- OUR TARGET'S SHIELD IS UP (v4.7.860, as ataxiaBasher_magiKiteHit): the staffcast rebounds and makes us dizzy, and the trip had no hit. It goes at another denizen
-- here; with no other the erode goes ("erode": S.decorate marks the round as a strip; the way in then takes the last swing, or the staffcast, basher/001 noManaFor).
function ataxiaBasher_magiPullHit()
  local S = ataxia.mnemosyne and ataxia.mnemosyne.swarm
  if not (S and S.pullHitPending and S.pullHitPending()) then return nil end
  local ids = ataxiaBasher_magiRoomIds and ataxiaBasher_magiRoomIds() or {}
  if ataxiaBasher_magiSurgeReady(#ids) then return "elemental surge", "elemental surge" end
  if #ids >= 3 and ataxiaBasher_magiStormMana() then return stormAt(ids), "stormhammer" end
  local tid, here = tonumber(target), false
  for _, id in ipairs(ids) do if id == tid then here = true end end
  local at = here and tid or ids[1] or target
  if at == nil then return nil end
  if here and ataxiaBasher.shielded then
    if not ids[2] then return "cast erode at " .. tostring(tid), "erode" end
    at = ids[2] -- the target stands first in this list
  end
  return "staff cast horripilation at " .. tostring(at), "staffcast"
end

-- A KEPT ROOM CAST FOR THOSE WHO STILL LIVE IN THERE (v4.7.860; mnemosyne/009 reaim). `ids`: them, the aim first. The piece to send, or nil when this
-- piece is not one of them. The same lines as above: stormhammer at 3 or more, the surge at SURGE_AT or more, else the staffcast.
function ataxiaBasher_magiKeptCast(piece, ids)
  piece = piece:lower()
  if piece:find("^cast stormhammer at ") then
    if #ids >= 3 then return stormAt(ids) end
  elseif piece == "elemental surge" then
    if #ids >= 2 then return piece end
  else
    return nil
  end
  return "staff cast horripilation at " .. tostring(ids[1])
end

-- WHY THE PULL HIT IS NOT TAKEN (the decision log, 2026-12-04). The 2026-12-03 decision files said
-- "pull hit: not taken (no reason recorded)" in 4,634 Magi rows: the rung is first on MAGI_LADDER and
-- nothing recorded why ataxiaBasher_magiPullHit returned nil. This names the first condition of
-- S.pullHitPending (mnemosyne/009) that fails, in its own order, or the staffcast's missing target.
-- Read-only, and called only while a frame records (no string is built with the log off).
function ataxiaBasher_magiPullHitWhyNot()
  local M = ataxia.mnemosyne
  local S = M and M.swarm
  if not (S and S.pullHitPending) then return "no swarm tactics loaded (ataxia.mnemosyne.swarm)" end
  local inRun = M.run and M.run.active
  local armed = ataxiaTemp and ataxiaTemp.swarmPullDir ~= nil
  local state = tostring(S.state or "?")
  if not armed then
    if S.state == "pulling" then return "the swarm pull's one hit is spent: its step out rode an earlier round" end
    return "no swarm pull armed (swarm " .. state .. (inRun and "" or ", not in a Mnemosyne run") .. ")"
  end
  if S.state ~= "pulling" then return "a pull step is armed but the swarm is " .. state .. ", not pulling" end
  local cur = M.map and M.map.current
  if cur == nil or cur ~= S.swarmRoom then
    return "not in the swarm room (the pull began in " .. tostring(S.swarmRoom) .. ", we are in " .. tostring(cur) .. ")"
  end
  if S.pullHitPending() then return "the pull is due, but no denizen and no target is here for the staffcast" end
  return "no pull hit pending"
end

local function magiCount()
  local M = ataxia.mnemosyne
  return (M and M._denizenCount and M._denizenCount()) or 0
end

-- Elemental surge needs a summoned ashbeast: without one the game says `I'm sorry, I don't know what
-- "elemental" does.` (trigger magi_offense_tracking/028). That line stamps ataxiaTemp.elementalSurgeRefusedAt;
-- seeing an ashbeast in the room (ataxia.denizensHere, filled from GMCP items) ends the belief.
local function magiSurgeRefused()
  local T = ataxiaTemp
  if not (T and T.elementalSurgeRefusedAt) then return false end
  for _, name in pairs(ataxia.denizensHere or {}) do
    if tostring(name):lower():find("ashbeast", 1, true) then
      T.elementalSurgeRefusedAt, T.ashbeastSummon = nil, nil
      return false
    end
  end
  return true
end

-- SUMMON THE ASHBEAST (user, 2026-12-03: "We need to elemental summon ashbeast ... For wades with the
-- boon"; kb/raw/live/ashbeast_summon_2026-12-03.txt). The need is the game's refusal of the surge, not
-- an empty room: in that log the surge worked in a room whose description showed no ashbeast. The
-- summon's line (trigger magi_offense_tracking/037) ends the refusal, and the surge is back.
-- The round is rebuilt many times a second, so tries are counted in time: SUMMON_TRY_S of rounds in a
-- row with no summon line (no treaty, or a refusal we have not captured) gives the rung up for
-- SUMMON_REST_S, and the normal attacks go on. A gap between the rounds (a walk) starts a new try.
-- SURGE_AT: one denizen gets the staffcast (user, 2026-12-03: "Why are we using this elemental surge against 1
-- denizen??? we should be staffcasting"). OURS: staffcast 1.56 s, surge 2.81 s. The summon has the same gate.
local SURGE_AT = 2
local SUMMON_TRY_S, SUMMON_GAP_S, SUMMON_REST_S = 8, 3, 120
function ataxiaBasher_magiSummonAshbeast()
  if not ataxiaBasher_towerBoon(magiKkractle) then return refuse("summon ashbeast", ataxiaBasher_boonWhy(magiKkractle, "no Aspect of Kkractle boon")) end
  if not magiSurgeRefused() then return refuse("summon ashbeast", "the game has not refused the surge") end
  if magiCount() < SURGE_AT then return refuse("summon ashbeast", "one denizen: the staffcast") end
  local now = getEpoch()
  local S = ataxiaTemp.ashbeastSummon or {}
  ataxiaTemp.ashbeastSummon = S
  if S.restUntil and now < S.restUntil then
    return refuse("summon ashbeast", "the last try brought no ashbeast: next try in %d s", math.ceil(S.restUntil - now))
  end
  if S.restUntil or not S.from or now - S.last > SUMMON_GAP_S then S.from, S.restUntil = now, nil end
  S.last = now
  if now - S.from > SUMMON_TRY_S then
    S.restUntil = now + SUMMON_REST_S
    ataxiaEcho("No ashbeast came. Normal attacks for "..SUMMON_REST_S.." s, then a new try. Check TREATY LIST.")
    return refuse("summon ashbeast", "%d s of tries brought no ashbeast", SUMMON_TRY_S)
  end
  return "elemental summon ashbeast"
end

-- The game's line: the ashbeast is here (trigger magi_offense_tracking/037).
function ataxiaBasher_magiAshbeastSummoned()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.elementalSurgeRefusedAt, ataxiaTemp.ashbeastSummon, ataxiaTemp.surgeTry = nil, nil, nil
end

-- THE SURGE ROUND (user, 2026-12-03: "it wont get past this to attack and keep spaming"). The beast can
-- stay behind when we walk; the surge is then answered "A blazing ashbeast is not by your side." (trigger
-- 039) and costs nothing, so the round was sent again for 12 minutes
-- (kb/raw/live/ashbeast_not_by_your_side_2026-12-03.txt). Two rules on ataxiaTemp.surgeTry:
--   away  ELEMENTAL CALL goes in front of the surge (the game: no equilibrium, "only ... every so often";
--         the time is not known). Refused again after a call = normal attacks for CALL_REST_S, then again.
--   limit SURGE_TRY_S of surge rounds in a row with no surge line, for ANY reason (a refusal we have not
--         captured too) = normal attacks for SURGE_REST_S. A gap between the rounds starts a new count.
-- The surge's own line (trigger 038) ends both.
local CALL_REST_S, SURGE_TRY_S, SURGE_GAP_S, SURGE_REST_S = 10, 8, 3, 30
function ataxiaBasher_magiSurge(sp)
  if not ataxiaBasher_towerBoon(magiKkractle) or magiSurgeRefused() then return "" end -- the reason is recorded by magiBashing
  if ataxiaTemp and ataxiaTemp.giftGiver then return refuse("elemental surge", GUEST_HERE) end
  if magiCount() < SURGE_AT then return refuse("elemental surge", "one denizen: the staffcast") end
  local now = getEpoch()
  ataxiaTemp = ataxiaTemp or {}
  local S = ataxiaTemp.surgeTry or {}
  ataxiaTemp.surgeTry = S
  if S.restUntil and now < S.restUntil then
    return refuse("elemental surge", "the last tries gave no surge: next try in %d s", math.ceil(S.restUntil - now))
  end
  if S.restUntil or not S.from or now - S.last > SURGE_GAP_S then S.from, S.restUntil = now, nil end
  S.last = now
  if now - S.from > SURGE_TRY_S then
    S.restUntil, S.called = now + SURGE_REST_S, nil
    ataxiaEcho("Elemental surge does not work. Normal attacks for "..SURGE_REST_S.." s, then a new try.")
    return refuse("elemental surge", "%d s of tries gave no surge", SURGE_TRY_S)
  end
  if S.away then
    S.called = true
    return "elemental call"..sp.."elemental surge"
  end
  return "elemental surge"
end

-- May ONE surge be the hit of a pull or of the kite, at n denizens? Only with the beast known to be near: that
-- round carries the way out, so it is no place for a call or a try. Counts no try and changes nothing.
function ataxiaBasher_magiSurgeReady(n)
  if not ataxiaBasher_towerBoon(magiKkractle) or (tonumber(n) or 0) < SURGE_AT or magiSurgeRefused() then return false end
  if ataxiaTemp and ataxiaTemp.giftGiver then return false end -- GUEST_HERE
  local S = ataxiaTemp and ataxiaTemp.surgeTry
  return not (S and (S.away or (S.restUntil and getEpoch() < S.restUntil)))
end

-- "A blazing ashbeast is not by your side." (trigger 039).
function ataxiaBasher_magiAshbeastAway()
  ataxiaTemp = ataxiaTemp or {}
  local S = ataxiaTemp.surgeTry or {}
  ataxiaTemp.surgeTry = S
  if S.called then
    S.called, S.restUntil = nil, getEpoch() + CALL_REST_S
  elseif not S.away and ataxiaBasher_towerBoon(magiKkractle) then
    ataxiaEcho("The ashbeast is not here. Calling it.")
  end
  S.away = true
end

-- "You have already called up a blazing ashbeast." (trigger 040): it exists, so a summon is never the answer.
function ataxiaBasher_magiAshbeastExists()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.elementalSurgeRefusedAt, ataxiaTemp.ashbeastSummon = nil, nil
  ataxiaTemp.surgeTry = ataxiaTemp.surgeTry or {}
  ataxiaTemp.surgeTry.away = true
end

-- The surge's own line (trigger 038): the beast is here and the surge works.
function ataxiaBasher_magiSurgeLanded()
  if ataxiaTemp then ataxiaTemp.surgeTry = nil end
end

-- A SURGE THAT HITS NOTHING (user, 2026-12-03: "we dont see it hit anything, why continue to do it"). The surge
-- names no target, so an empty room refuses nothing and the "Target is gone" QL (Target Not Here) never runs.
-- Each surge's second line counts one; any "Damage dealt" (trigger 350) starts over. The third in a row means
-- two surges hit nothing: the room is read again, and the surge rests for CALL_REST_S.
function ataxiaBasher_magiSurgeCast()
  ataxiaTemp = ataxiaTemp or {}
  local n = (tonumber(ataxiaTemp.surgeEmpty) or 0) + 1
  if n < 3 then ataxiaTemp.surgeEmpty = n return end
  ataxiaTemp.surgeEmpty = nil
  ataxiaTemp.surgeTry = { restUntil = getEpoch() + CALL_REST_S }
  local MAP = ataxia.mnemosyne and ataxia.mnemosyne.map
  if MAP and MAP.lookWouldStep and MAP.lookWouldStep() then return end -- a step is on its way: its landing shows the room
  ataxiaEcho("The elemental surge hits nothing. Looking at the room again.")
  send("ql", false)
end
function ataxiaBasher_magiSurgeHit()
  if ataxiaTemp then ataxiaTemp.surgeEmpty = nil end
end

function ataxiaBasher_magiBashing()
   local command, sp = "", ataxia.settings.separator
   local brage = ataxiaBasher_assembleBattlerage()
   local surgeRefused = ataxiaBasher_towerBoon(magiKkractle) and magiSurgeRefused()
   local summon, surge = "", "" -- set by their rungs' conditions, so a try is counted once for each round
   ataxiaBasher_magiStormPrep()
   -- The decision log: W is set only while a frame records (one read when the log is off). The
   -- inline rungs (no helper of their own) record their reason here; the log drops the ones below
   -- the pick. Each record is a statement beside the ladder: no condition or return changes.
   local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
   if W then
      W.useLadder("basher.Magi", MAGI_LADDER)
      if not ataxiaBasher.shielded then W.skip("erode", "no denizen shield up") end
      if not ataxiaBasher_towerBoon(magiKkractle) then W.skip("elemental surge", ataxiaBasher_boonWhy(magiKkractle, "no Aspect of Kkractle boon"))
      elseif surgeRefused then W.skip("elemental surge", "the game refused ELEMENTAL: no ashbeast summoned") end
      if not ataxiaBasher.stormhammer then W.skip("stormhammer", "abshuse is off")
      elseif #(stormhammerTargets or {}) < 3 then W.skip("stormhammer", "fewer than 3 targets listed for this area")
      elseif ataxiaBasher_validTargets() > 2 and not ataxiaBasher_magiStormMana() then W.skip("stormhammer", "its 1200 mana would cross the floor")
      else W.skip("stormhammer", "fewer than 3 valid targets here") end
   end

   -- The swarm's pull hit first (2026-11-30): one hit, never a cure; stormhammer at 3+ denizens, else
   -- the short staffcast (2026-12-01, ataxiaBasher_magiPullHit).
   local pullHit, pullKind = ataxiaBasher_magiPullHit()
   if pullHit then
      if W then
         if pullKind == "stormhammer" then W.pick("pull hit", "the swarm's pull at %s denizens: stormhammer (4.69 s OURS), the user's 3+ rule", magiCount())
         elseif pullKind == "erode" then W.pick("pull hit", "the swarm's pull: the shield of the only denizen here is up, erode strips it")
         elseif pullKind == "elemental surge" then W.pick("pull hit", "the swarm's pull at %s denizens: the surge (2.81 s OURS) hits harder than stormhammer", magiCount())
         else W.pick("pull hit", "the swarm's pull: the staffcast (1.56 s OURS): under 3 denizens or low mana") end
      end
      if pullKind == "erode" then return ataxiaBasher_magiWield(sp)..pullHit..sp..brage end -- the strip first, as below
      return ataxiaBasher_magiWield(sp)..brage..sp..pullHit
   end
   if W then W.skip("pull hit", "%s", ataxiaBasher_magiPullHitWhyNot()) end

   -- Bloodboil takes the equilibrium slot for the Hot Springs heal (ataxiaBasher_magiHotSpringsHeal:
   -- health, the heal's 30 s clock from the run line) or the class cure (3+ afflictions a random cure
   -- can take). It is a main skill, not a battlerage, so it replaces the eq staff-bash for this cycle;
   -- battlerage (rage) still fires alongside. addclearfull-queued, so it self-dedups and just waits
   -- for eq. See ataxiaBasher_magiShouldBloodboil (basher/001).
   -- THE KITE'S ONE CAST GOES FIRST IN THE FIGHT ROOM (2026-12-04, the fire elementals death: D 3611
   -- queued the kite's surge, and 0.6 s later D 3612's bloodboil at 39% replaced it with `queue
   -- addclearfull`; no cast went out, so no step out was queued). The maintainer: "1 AOE, run, and then
   -- return". In the kite's cast phase the round is the cast (a ready 30 s proc or the kite's hit, the
   -- rungs below) and its line steps us out; the heal belongs next door, where the kite casts it
   -- (mnemosyne/018 boilOnce). A lethal hit here makes the kite leave with no cast (018 K.step).
   local kiteCast = ataxiaBasher_magiKiteHit("") ~= ""
   local boil, boilKind, boilWhy = false, nil, "the kite's one cast in the fight room goes first; the heal is next door"
   if not kiteCast then boil, boilKind, boilWhy = ataxiaBasher_magiShouldBloodboil() end
   if boil then
      if W then
         W.pick("bloodboil", "%s: %s", boilKind == "heal" and "the Hot Springs heal" or "the class cure", tostring(boilWhy))
      end
      return ataxiaBasher_magiWield(sp)..brage..sp.."cast bloodboil"
   end
   if W then W.skip("bloodboil", "%s", tostring(boilWhy or "no heal or class cure due")) end

   -- Not the erode either while the kite's one cast is due (review 2026-12-04): it is a second
   -- equilibrium in a one-cast room. The kite's AoE goes; a shield on one denizen is the next visit's.
   if ataxiaBasher.shielded and kiteCast and W then
      W.skip("erode", "a denizen shield is up, but the kite's one cast in the fight room goes first")
   end
   if ataxiaBasher.shielded and not kiteCast then
      -- erode is Magi's free shield strip (why Disintegrate is never fired -- see magiBattlerage).
      -- Strip FIRST, then battlerage -- a still-up denizen shield absorbs the BR otherwise
      -- (matches blademasterBashing's raze..sp..brage order).
      if W then W.pick("erode", "a denizen shield is up: erode strips it") end
      command = "cast erode at "..target..sp..brage
   elseif ataxiaBasher_magiMasterOfFour(sp) ~= "" then
      -- The five boon procs below are all once per 30 s and outrank the every-round fillers.
      -- Master of Four is four bursts of damage (fire, cold, electric, blunt), Hellfumes is fire
      -- plus inhibit, Quake is blunt plus stun, Flood is cold plus clumsiness, Gust is cutting plus sensitivity: the order matters only when two are ready at once.
      if W then W.pick("masteroffour", "the 30 s cooldown is up, %s denizens here, mana allows", magiCount()) end
      command = brage..sp.."simultaneity"
   elseif ataxiaBasher_magiHellfumes(sp) ~= "" then
      -- Evocation of Fire boon: HELLFUMES deals fire (6612 in the capture) to every denizen in the
      -- room plus inhibit, but only once per 30 s, so it outranks deepfreeze and elemental surge,
      -- which are every-round fillers: cast it the moment the proc is ready, fall back to them
      -- while it is not (the helper returns "" then). Crowd-gated inside the helper.
      if W then W.pick("hellfumes", "the Evocation of Fire proc is ready, %s denizens here", magiCount()) end
      command = brage..sp.."cast hellfumes"
   elseif ataxiaBasher_magiQuake(sp) ~= "" then
      if W then W.pick("quake", "the Evocation of Earth proc is ready, %s denizens here", magiCount()) end
      command = brage..sp.."cast quake"
   elseif ataxiaBasher_magiFlood(sp) ~= "" then
      if W then W.pick("flood", "the Evocation of Water proc is ready, %s denizens here", magiCount()) end
      command = brage..sp.."cast flood"
   elseif ataxiaBasher_magiGust(sp) ~= "" then
      if W then W.pick("gust", "the Evocation of Air proc is ready, %s denizens here", magiCount()) end
      command = brage..sp.."cast gust"
   elseif ataxiaBasher_magiKiteHit("") ~= "" then
      -- THE MAGI KITE (v4.7.530, mnemosyne/018): in danger in the tower the hit is stormhammer at
      -- 3+ denizens or the staffcast at 1-2, and the kite steps out on its cast line. Below the
      -- 30 s procs (the user's order: "Cooldown Abilities via Boons > Stormhammer if not in danger
      -- > Run if in danger > hit and run with stormhammer"); above the every-round fillers, which
      -- would otherwise take every equilibrium and the kite would never step out.
      if W then W.pick("kite", "the kite's cast phase in the fight room: hit, then out") end
      command = brage..sp..ataxiaBasher_magiKiteHit("")
   elseif ataxiaBasher_winterDeepfreeze(sp) ~= "" then
      -- Winter's Heart boon: DEEPFREEZE hits every denizen in the room for cold. Same eq
      -- slot as horripilation/elemental surge, and it outranks Kkractle only in that it is
      -- checked first -- if you hold both, keep whichever you prefer by disabling the
      -- other's flag. Crowd-gated inside the helper.
      if W then W.pick("deepfreeze", "Winter's Heart: %s denizens here", magiCount()) end
      command = brage..sp.."cast deepfreeze"
   elseif (function() summon = ataxiaBasher_magiSummonAshbeast() return summon ~= "" end)() then
      -- The same place as the surge it makes possible: below the 30 s procs and the kite.
      if W then W.pick("summon ashbeast", "the game refused the surge: no ashbeast, so summon it (3.12 s OURS)") end
      command = brage..sp..summon
   elseif (function() surge = ataxiaBasher_magiSurge(sp) return surge ~= "" end)() then
      -- Aspect of Kkractle boon (Mnemosyne): ELEMENTAL SURGE deals fire to ALL denizens in the
      -- room (AoE, no target), out-clearing single-target horripilation and stormhammer's 3-cap.
      -- Set by the BOONS-list trigger / boon-claim alias, reset each run (mirrors bmShatteredStar).
      -- Same eq-cast slot horripilation used, so no extra spam vs the old unconditional attack.
      -- Needs a summoned ashbeast (the rung above summons it; kept off the target list via ownDenizens = ...ashbeast).
      if W then W.pick("elemental surge", "Aspect of Kkractle: fire on every denizen here") end
      command = brage..sp..surge
   elseif ataxiaBasher_magiTowerStormhammer(sp) ~= "" then
      -- In the tower the user wants stormhammer at 3+ denizens, AFTER the boon abilities (user,
      -- 2026-11-27: "elemental surge or any ability on cooldown should be used first and then
      -- stormhammer"). So with Aspect of Kkractle held, elemental surge (no cooldown, 3.60 s eq)
      -- takes every round and this branch is reached only without that boon (or while the surge rests).
      if W then W.pick("tower stormhammer", "in the tower with %s denizens here, mana allows", magiCount()) end
      command = brage..sp..ataxiaBasher_magiTowerStormhammer("")
   elseif ataxiaBasher.stormhammer and ataxiaBasher_validTargets() > 2 and #stormhammerTargets >= 3 and ataxiaBasher_magiStormMana() then
      if W then W.pick("stormhammer", "abshuse is on and 3 listed targets are here") end
      command = brage..sp.."cast stormhammer at "..stormhammerTargets[1].. " and " ..stormhammerTargets[2].. " and " ..stormhammerTargets[3]
   else
      if W then W.pick("horripilation", "the default hit: no rung above it was ready") end
      command = brage..sp.."staff cast horripilation at "..target
   end
   -- The wield rule: every rung above, battlerage-only rounds included, goes out wielding.
   return ataxiaBasher_magiWield(sp)..command
end


-- Willow is the damage form (speed is king), and Willow -> Rain -> Oak -> Willow is the
-- shortest legal cycle back to it (see shikudo.transitions), so ride Willow to a chain of 12
-- (policy, not a game cap: kb/CONFLICTS.md #8) and leave Rain/Oak once a transition is LEGAL.
--
-- leaveAt is the kata the chain must ALREADY be at, read *before* this combo is sent.
-- A TRANSITION needs a chain of at least 5 ("A kata of at least 5 must be performed in order
-- to flow from the Willows Shaken by the Wind to another."), judged on the chain when it
-- resolves; an inline one resolves after this combo's strikes (attacker log 2026-10-11:960-961,
-- the chain line "3", then the refusal). With leaveAt >= 5 the chain we read is legal already,
-- whatever the combo adds. A refusal costs only the form change: the combo lands and the game
-- KEEPS the chain (3, refused, then 6 and 9, :960-1198). v4.7.68's "it reset the chain into an
-- endless loop" was our own Reset_Failsafe zeroing the kata; v4.7.69 retracted it.
--
-- Combos are 3 actions, so the chain steps 0,3,6,9,12 and first satisfies >= 5 at 6.
-- That gives 4 combos in Willow (0,3,6,9) and 3 in each of Rain/Oak (0,3,6) -- ~40% Willow.
-- Tykonos is where a stumble dumps you, and it transitions straight back to Willow. These are
-- PvE's own literals: `skata` (monk/004) tunes the shared PvP kata policy and must not change bashing.
local SHIKUDO_BASH_ROTATION = {
  Willow    = {nextForm = "Rain",   leaveAt = 9},
  Rain      = {nextForm = "Oak",    leaveAt = 5},
  Oak       = {nextForm = "Willow", leaveAt = 5},
  Tykonos   = {nextForm = "Willow", leaveAt = 5},
  Gaital    = {nextForm = "Rain",   leaveAt = 5},
  Maelstrom = {nextForm = "Oak",    leaveAt = 5},
}

-- AN INT MONK STAYS IN RAIN (v4.7.458, user: "for int specced monk, they will always be in rain
-- form for Shikudo and Dragon (DRS) for tekura"). Rain is where the MIND CRUSH rider goes out every
-- round and where Kaido works, so an int monk never leaves it. Bash start ADOPTs Rain
-- (genrunning/003); if the monk is in another form anyway, each combo transitions on toward Rain as
-- soon as the chain allows (kata 5): Oak/Tykonos -> Willow -> Rain, Gaital -> Rain, Maelstrom -> Oak.
local SHIKUDO_INT_ROTATION = {
  Willow    = {nextForm = "Rain",   leaveAt = 5},
  Oak       = {nextForm = "Willow", leaveAt = 5},
  Tykonos   = {nextForm = "Willow", leaveAt = 5},
  Gaital    = {nextForm = "Rain",   leaveAt = 5},
  Maelstrom = {nextForm = "Oak",    leaveAt = 5},
}

-- shieldbreak variants swap a hit for shatter. Gaital/Maelstrom combos are built from
-- shikudo.formAttacks rather than copied from known-good code -- verify in game. Their words follow the game's records since 2026-12-24
-- (ABADMIN 2046 DAWNKICK takes no side, 2499 RUKU needs a limb).
local SHIKUDO_BASH_COMBOS = {
  Willow    = {normal = "hiru hiraku flashheel left",             shieldbreak = "shatter hiru flashheel left"},
  Rain      = {normal = "ruku torso kuro left frontkick left",    shieldbreak = "shatter hiru frontkick left"},
  Oak       = {normal = "livestrike nervestrike risingkick head", shieldbreak = "shatter livestrike risingkick head"},
  Tykonos   = {normal = "thrust head thrust head risingkick head", shieldbreak = "shatter thrust head risingkick head"},
  Gaital    = {normal = "ruku torso kuro left dawnkick",          shieldbreak = "shatter ruku torso dawnkick"},
  Maelstrom = {normal = "ruku torso livestrike risingkick head",  shieldbreak = "shatter ruku torso risingkick head"},
}

-- The focused target's health as a percentage, or nil when we genuinely cannot read it.
--
-- Hoisted to a named global (v4.7.292) because a SECOND class helper now needs it: it lived as a
-- file-local `bisectTargetHp` defined ~650 lines below, which Lua would not let anything above it
-- call. `bisectTargetHp` is kept as a thin wrapper so the Runewarden call sites and their tests are
-- untouched.
--
-- `gmcp.IRE.Target.Info.hpperc` first (live, server-fed, needs the IRE.Target module negotiated and
-- a server target set -- see `ataxiaBasher_setServerTarget`), then our own denizen-state model.
-- Returns NIL rather than a guess: every caller has to decide for itself what an unreadable target
-- means, and the two current callers answer differently on purpose.
function ataxiaBasher_targetHpPct()
  -- Not the reading of the denizen that just died: ataxiaBasher_infoHp (basher/001) asks the id.
  local hp = ataxiaBasher_infoHp()
  if hp and hp > 0 then return hp end
  if ataxiaBasher_dsGet and type(target) == "number" then
    local ds = ataxiaBasher_dsGet(target)
    local dhp = ds and tonumber(ds.hpp)
    if dhp and dhp > 0 then return dhp end
  end
  return nil
end

-- ---------------------------------------------------------------------------
-- SPIRIT REND (Mnemosyne boon, v4.7.292, user-directed)
-- ---------------------------------------------------------------------------
--
--   "Your kaido enfeeble ability costs no kai and can target denizens, halving the target's
--    current health. You can only use this ability against denizens every 60 seconds."
--
-- AB Enfeeble (Kaido, ID 901): `KAI ENFEEBLE <target>`, **3.00 seconds of EQUILIBRIUM**, 61 kai.
--
-- The boon rewrites three of those facts and each one shapes the code:
--   * "costs no kai"      -> NO kai gate. The AB's 61 is what the boon removes.
--   * "can target denizens" -> the AB says "Works on/against: Adventurers"; the boon is the only
--     reason this is legal in PvE at all. So it is `type(target) == "number"` gated -- against a
--     player it would be an ordinary 61-kai ability and the basher has no business spending it.
--   * "every 60 seconds"  -> a denizen-only cooldown the AB does not mention.
--
-- HALVING CURRENT HEALTH IS WORTH MOST AT FULL HEALTH, which is why the user's rule is a floor
-- rather than a ceiling: fire above `ataxiaBasher.spiritRendAt` (50). At 100% it removes half the
-- mob; at 20% it removes a tenth of one. There is no wasted-overkill case to guard against, only a
-- diminishing one.
--
-- NO PRONE GATE, deliberately. The AB carries "if your opponent does not lie prone before you,
-- this will be reduced to a 25% reduction" -- but that sentence is in the ADVENTURER ability, and
-- the boon restates the denizen effect flatly as "halving the target's current health" with no
-- such clause. Adding a prone requirement would be inventing a mechanic from the wrong paragraph;
-- if a live capture ever shows a reduced effect on a standing denizen, this is the note to revisit.
--
-- NO MANA FLOOR, unlike the Kai Choke beside it. Choke has one because its AB lists 50 mana; this
-- AB lists kai and nothing else, and the boon removes the kai.
--
-- IT RIDES, IT DOES NOT REPLACE. It goes in front of the combo, as Kai Choke and NUMB do. NOT FREE
-- (v4.7.553): the combo needs equilibrium up, so it waits for the enfeeble's (kb/mechanics/balance-and-queueing.md, "An equilibrium rider is not free");
-- kept: at most twice a minute, the user's boon.
-- 30 s since Changes 427 (2026-09-18, BASE, kb/raw/announcements/old_changes_2026.txt:1221: "now 30 seconds instead of 60"); 60 here until v4.7.847.
local SPIRIT_REND_CD = 30     -- the boon's own denizen cooldown, timed from the CONFIRMED line
local SPIRIT_REND_RETRY = 6   -- an eaten/refused send retries this often rather than locking out

-- TEKURA OR SHIKUDO-RAIN (user-directed, 2026-09-03) -- shared by all three Kaido eq riders
-- below (Spirit Rend, Kai Choke, the Senseless Flurry numb refresh). Kaido is the class skill
-- COMMON to both specs (CLAUDE.md: "Monk: Tekura/Shikudo, Kaido, Telepathy"), so none of these
-- abilities is Shikudo-exclusive -- "Rain form" was always user doctrine for WHICH Shikudo form
-- to use them in, never a restriction to Shikudo itself. It shipped as a bare `form ~= "Rain"`
-- gate anyway, which silently blocked all three for a Tekura Monk (`form` is nil in Tekura, so
-- the check always failed) for as long as they have existed.
--
-- NO STANCE-NAME FILTER FOR TEKURA, deliberately. `ataxiaBasher_monkBashing2` already uses
-- `ataxia.vitals.stance and true or false` as its Tekura/Shikudo discriminator, and that is all
-- this needs too: during ordinary bashing a Tekura Monk sits in exactly ONE stance the whole
-- time (Horse/Bear only appear in the TK6 backbreaker's FINISHING sequence against a target
-- already being killed, per `.claude/classes/tekura.md`), so there is nothing to filter beyond
-- "are we in Tekura at all". Filtering by stance NAME would be inventing a restriction the boon
-- text never states, in the direction that costs damage rather than the direction that is safe.
local function ataxiaBasher_monkKaidoReady()
  return (ataxia.vitals.stance and true or false) or ataxia.vitals.form == "Rain"
end

-- TEKURA OR SHIKUDO (2026-12-24, board q34). The round asked for a Stance row, and else for a Form. A Tekura Monk who has no stance (a death, a CLASS
-- SWITCH) has neither or the row "None": he was sent the staff and `adopt rain form`, or no round at all. Which row GMCP sends then is not captured.
-- So: a stance or a form that stands now; else the game's own skill list of this session (misc_scripts/030); else "Stance: None"; else the last form.
-- With nothing to go by the skill list is asked for, once a minute. Returns "tekura", "shikudo" or nil.
-- The stance is read from the game's rows too, not only from ataxia.vitals: the login empties that table and asks before the next vitals (review, 2026-12-24).
local function noneOf(v) return v == nil or v == false or v == "" or tostring(v):lower() == "none" end
local SKILLS_AGAIN = 60 -- s
function ataxiaBasher_monkSchool()
  local v, T = ataxia.vitals or {}, ataxiaTemp or {}
  local stance, form = v.stance, nil
  local rows = gmcp and gmcp.Char and gmcp.Char.Vitals and gmcp.Char.Vitals.charstats
  for _, row in ipairs(type(rows) == "table" and rows or {}) do
    stance = tostring(row):match("^Stance: (.+)$") or stance
    form = tostring(row):match("^Form: (.+)$") or form
  end
  if not noneOf(stance) then return "tekura" end
  if not noneOf(form) then return "shikudo" end
  local has = {}
  for name in pairs(T.skillsAt and type(ataxia.skills) == "table" and ataxia.skills or {}) do has[tostring(name):lower()] = true end
  if has.tekura ~= has.shikudo then return has.tekura and "tekura" or "shikudo" end
  if sendGMCP and getEpoch() - (tonumber(T.skillsAsked) or -math.huge) >= SKILLS_AGAIN then
    T.skillsAsked = getEpoch()
    pcall(sendGMCP, "Char.Skills.Get {}")
  end
  if stance then return "tekura" end
  return v.form ~= nil and "shikudo" or nil
end

function ataxiaBasher_spiritRend(useShieldbreak)
  if not ataxiaBasher_towerBoon(mnemSpiritRend) then return wNil("spirit rend", ataxiaBasher_boonWhy(mnemSpiritRend, "no Spirit Rend boon")) end
  if useShieldbreak then return wNil("spirit rend", "a shielded round: the shield breaks first") end -- shielded round: break it first, as the choke does
  if not ataxiaBasher_monkKaidoReady() then return wNil("spirit rend", "not Tekura and not Shikudo Rain form") end
  if type(target) ~= "number" then return wNil("spirit rend", "the target is not a denizen (the boon permits denizens only)") end     -- PvE only; the boon is the denizen permit

  local nowT = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp = ataxiaTemp or {}
  if (nowT - (tonumber(ataxiaTemp.spiritRendAt) or 0)) < SPIRIT_REND_CD then
    return wNil("spirit rend", "on its %d s cooldown: %.0f s left", SPIRIT_REND_CD, SPIRIT_REND_CD - (nowT - (tonumber(ataxiaTemp.spiritRendAt) or 0)))
  end

  -- AN UNREADABLE TARGET DOES NOT FIRE, and says so once per run. The rule matches
  -- `ataxiaBasher_rwBisect`'s: a threshold we cannot evaluate is not a threshold we may assume.
  -- But refusing silently is this package's most common failure -- a feature that quietly never
  -- fires -- and here the refusal would be invisible, because the ability costs no balance and
  -- nothing else would look wrong. So it warns, once, naming the reason (the Arc proof-of-life
  -- shape, v4.7.245).
  local hp = ataxiaBasher_targetHpPct()
  if not hp then
    if not ataxiaTemp.spiritRendNoHpWarned then
      ataxiaTemp.spiritRendNoHpWarned = true
      ataxiaEcho("<gold>SPIRIT REND<reset> held, but the target's health cannot be read -- "
        .. "holding off. Check the server target (IRE.Target) if this persists.")
    end
    return wNil("spirit rend", "the target's health cannot be read")
  end
  if hp <= (tonumber(ataxiaBasher.spiritRendAt) or 50) then
    return wNil("spirit rend", "the target is at %s%%, not above the %s%% line", hp, tonumber(ataxiaBasher.spiritRendAt) or 50)
  end

  -- It stays in each rebuild until it ran (pieceDue, 2026-12-24): stamped at the first build and left out of the next one 0.3 s later, it was deleted from
  -- the queue before the game ran it, and then it waited its 6 s. The fault of the numb refresh until v4.7.809.
  local go, stamp = pieceDue("spirit rend", ataxiaTemp.spiritRendPendingAt, SPIRIT_REND_RETRY, "eq")
  if not go then return wNil("spirit rend", "a send is pending, no retry for %.0f s", SPIRIT_REND_RETRY - (nowT - (tonumber(stamp) or 0))) end
  ataxiaTemp.spiritRendPendingAt = stamp
  return "kai enfeeble "..target.."; "
end

-- Enfeeble CONFIRMED (trigger 080, live-captured 2026-09-02): "You violently propel your kai
-- energy at <mob>, enfeebling him." The REAL 60s cooldown starts HERE rather than at send, for
-- the reason the choke's does: a command the server ate or refused has not spent the cooldown, and
-- stamping on send would lock the ability out for a minute over a round that never happened.
-- Self-proving, so it re-latches the flag too -- a missed BOONS row cannot desync it.
function ataxiaBasher_spiritRendConfirm()
  mnemSpiritRend = true
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.spiritRendAt = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp.spiritRendPendingAt = nil
end

-- Kai Unleashed boon (Mnemosyne, legendary): "Kai choking a denizen deals a burst of
-- magic damage to all denizens in its location, including itself. This effect has a
-- 30 seconds cooldown before it can trigger again." User doctrine: RAIN form only,
-- off cooldown, priority when 2+ denizens share the room (the burst hits them all).
-- AB Kaichoke (ID 896) facts: KAI CHOKE <target>, 4.00s of EQUILIBRIUM (the base: our logs show
-- 2.60s in Rain, x4, which fits neither the Aldar Diadem's 0.85 nor 0.72 with Rain -- open), 10 kai +
-- 50 mana -- but **against a denizen it requires and consumes NO kai** (same-room
-- only, which bashing always is), so there is no kai gate here, just a small mana
-- floor. The choke PREPENDS to the round's combo rather than replacing it. NOT FREE (v4.7.553):
-- the combo needs equilibrium up and waits for the choke's 2.60 s (OURS, in Rain;
-- kb/mechanics/balance-and-queueing.md, "An equilibrium rider is not free"). Kept: a room burst, once per 30 s. The rotation re-visits Rain every cycle, so no form-forcing. Cooldown
-- (the BOON's 30s burst, not the ability's 4s eq) stamped at send into ataxiaTemp
-- (survives a SYSUPDATE reload; cleared on run end).
local KAI_UNLEASHED_CD = 30 -- the boon burst's cooldown, from the CONFIRMED burst line
local KAI_CHOKE_RETRY = 6   -- unconfirmed choke (eaten/wiped/no proc): retry this often
function ataxiaBasher_kaiUnleashedChoke(useShieldbreak)
  if not ataxiaBasher_towerBoon(mnemKaiUnleashed) then return wNil("kai choke", ataxiaBasher_boonWhy(mnemKaiUnleashed, "no Kai Unleashed boon")) end
  if ataxiaTemp and ataxiaTemp.giftGiver then return wNil("kai choke", GUEST_HERE) end
  if useShieldbreak then return wNil("kai choke", "a shielded round: shatter lands first") end -- shielded target: let shatter land first
  if not ataxiaBasher_monkKaidoReady() then return wNil("kai choke", "not Tekura and not Shikudo Rain form") end
  if (tonumber(ataxia.vitals.mp) or 9999) < 250 then return wNil("kai choke", "mana %s is under 250 (the choke costs 50)", ataxia.vitals.mp) end -- 50-mana cost; never scrape a dry pool
  local M = ataxia.mnemosyne
  local n = (M and M._denizenCount and M._denizenCount()) or 0
  if n < 2 then return wNil("kai choke", "%s denizen(s) here, the line is 2", n) end
  local nowT = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp = ataxiaTemp or {}
  if (nowT - (tonumber(ataxiaTemp.kaiUnleashedAt) or 0)) < KAI_UNLEASHED_CD then
    return wNil("kai choke", "the burst's %d s cooldown: %.0f s left", KAI_UNLEASHED_CD, KAI_UNLEASHED_CD - (nowT - (tonumber(ataxiaTemp.kaiUnleashedAt) or 0)))
  end
  local go, stamp = pieceDue("kai choke", ataxiaTemp.kaiChokePendingAt, KAI_CHOKE_RETRY, "eq") -- in each rebuild until it ran, as Spirit Rend above
  if not go then return wNil("kai choke", "a choke is unconfirmed, no retry for %.0f s", KAI_CHOKE_RETRY - (nowT - (tonumber(stamp) or 0))) end
  ataxiaTemp.kaiChokePendingAt = stamp
  return "kai choke "..target.."; "
end

-- Burst CONFIRMED (trigger 031, live-captured 2026-07-27): "Your surroundings ripple
-- like a lake's surface struck as a transparent wave of kai energy surges outwards
-- from <mob>, wracking mind and body." (8472 magical in the capture). The line only
-- prints with the boon up (self-proving, like the Reaper tithe), so it also sets the
-- flag. The REAL 30s cooldown starts HERE, not at send -- an eaten/wiped choke must
-- not lock the burst out; it just retries after KAI_CHOKE_RETRY.
function ataxiaBasher_kaiUnleashedBurst()
  mnemKaiUnleashed = true
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.kaiUnleashedAt = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp.kaiChokePendingAt = nil
end

-- Senseless Flurry boon (Mnemosyne): "Your balance recovers 30% faster while you
-- have the numbness defence." AB Numbness (ID 894): NUMB, self-only, 3.00s of
-- EQUILIBRIUM (NOT FREE, v4.7.553: the combo waits for it, kb/mechanics/balance-and-queueing.md, "An equilibrium rider is not free") -- and it
-- DEFERS incoming damage (delivered later in one blow at -40%: strictly good while
-- bashing, and the swarm module's per-prompt vitals watchdog already covers the
-- deferred hit landing). User doctrine: keep numbness up in RAIN form. Gated on
-- the GMCP-tracked defence (expiry arrives via Char.Defences.Remove -- no duration
-- guessing; fire line "You grit your teeth and will your pain out of existence."
-- live-captured 2026-07-27) + a 5 s attempt-hold against respam (replayed for its first 4 s, pieceDue).
-- Kai Choke OUTRANKS it for a round's eq (see the call site): the 30s AoE burst
-- is worth more than a numb refresh. Self-targeted, so shielded rounds still numb.
function ataxiaBasher_senselessFlurryNumb()
  if not ataxiaBasher_towerBoon(mnemSenselessFlurry) then return wNil("numb", ataxiaBasher_boonWhy(mnemSenselessFlurry, "no Senseless Flurry boon")) end
  if not ataxiaBasher_monkKaidoReady() then return wNil("numb", "not Tekura and not Shikudo Rain form") end
  if ataxia.defences and ataxia.defences.numbness then return wNil("numb", "numbness is already up") end
  -- THE RECOVERY (v4.7.512): for 2-3 s after numbness fades the game refuses NUMB ("You may not
  -- numb again so soon."). A send then wastes the round's rider and arms the 5 s hold below, so
  -- the next numb came 5 s after the fade, not 2-3 (basher/016, ataxia_numbCooling).
  if ataxia_numbCooling and ataxia_numbCooling() then return wNil("numb", "numbness has just faded: the game refuses NUMB for 2-3 s") end
  -- CROWD GATE (review HIGH): while numb is up HP does not move, so EVERY HP-based
  -- safety goes blind -- the damage-rate watchdog records nothing, danger levels
  -- never trip, and the swarm escape ladder (HP-gated) stays silent -- then the
  -- deferred lump lands as ONE blow (-40%) that in a deep-ripple crowd can exceed
  -- max HP: death from "full HP" with every alarm quiet. Numb only in THIN rooms,
  -- where the lump is survivable and the next prompt's huge hp-delta trips the
  -- rate-shield normally; in swarm-threshold crowds (or mid-tactic) live HP data
  -- is worth more than 30% balance.
  -- SINCE v4.7.512 the safeties are no longer blind: basher/016_Numb_Debt.lua counts each
  -- absorbed hit and they read health minus that debt. The debt is an ESTIMATE (the game prints
  -- no figure), so this gate stays for the rooms where an estimate is not good enough.
  local M = ataxia.mnemosyne
  local n = (M and M._denizenCount and M._denizenCount()) or 0
  local thr = (M and M.swarm and M.swarm.threshold and M.swarm.threshold()) or 3
  if n >= thr then return wNil("numb", "%s denizens here, the swarm line is %s: live health is worth more", n, thr) end
  if M and M.swarm and M.swarm.state and M.swarm.state ~= "idle" then return wNil("numb", "the swarm state is %s", M.swarm.state) end
  ataxiaTemp = ataxiaTemp or {}
  local go, stamp = pieceDue("numb", ataxiaTemp.numbAttempted, 5, "eq") -- the stamp of the try, no timer (v4.7.809)
  if not go then return wNil("numb", "a numb was tried less than 5 s ago") end
  ataxiaTemp.numbAttempted = stamp
  return "numb; "
end

-- MIND CRUSH, THE INT MONK'S ATTACK (v4.7.457-459, user: "They should use mind crush for normal
-- bashing attacks instead of kai choke. Only kai choke when they have the kai unleashed boon";
-- "mind crush is the combo for Int monk" / "mind crush will be the attack and take EQ").
-- Telepathy, not Kaido: MIND CRUSH <t>, 150 mana, 3.40s of EQUILIBRIUM (the base; ours 2.89s, and
-- 2.45s in Rain: the Aldar Diadem and Rain, ataxia_eqFactor in misc_scripts/033), adventurers and
-- denizens, physical and mental damage (kb/classes/monk.md:320). For an int monk the round is ONE
-- equilibrium attack and NO balance combo (ataxiaBasher_monkIntRound): Spirit Rend, the Kai
-- Unleashed choke when one is ready, else MIND CRUSH. Kai Choke without the
-- boon is never sent. v4.7.457 sent it as a rider BESIDE the combo; that was wrong.
--   * int spec: `ataxiaBasher.monkMindCrush` = "on" / "off" / "auto" (nil). Auto = intelligence
--     above strength in the last STAT read (ataxiaTemp.charStats, else ataxia.data.char) AND the
--     QUICK-WITTED trait (v4.7.458, user: "If they have nimble they use balance, quick-witted is
--     eq (which is mind crush and kai choke, etc)"; misc_scripts/031 ataxia_hasTrait). An unread
--     stat or trait list is NOT int, so nothing changes until both are read or `bash mindcrush on`.
--   * mana: never below the `manause` floor (sipping, default 30%) after the 150 -- mana is the
--     curing pool and transmute's.
--   * shielded round: skipped, shatter/rhk first (whether a mental attack passes a denizen shield
--     is unconfirmed).
--   * no eq gate: the round goes out as `queue addclearfull freestand`, which waits for balance
--     and equilibrium.
local MIND_CRUSH_MANA = 150
function ataxiaBasher_monkIntSpec()
  local mode = ataxiaBasher and ataxiaBasher.monkMindCrush
  if mode == "on" or mode == true then return true end
  if mode == "off" or mode == false then return false end
  local cs = ataxiaTemp and ataxiaTemp.charStats
  local ch = ataxia.data and ataxia.data.char
  local int = tonumber(cs and cs.intelligence) or tonumber(ch and ch.int)
  local str = tonumber(cs and cs.strength) or tonumber(ch and ch.str)
  if not (int ~= nil and str ~= nil and int > str) then return false end
  return (ataxia_hasTrait and ataxia_hasTrait("quick-witted")) and true or false
end

function ataxiaBasher_monkMindCrush(useShieldbreak)
  if useShieldbreak then return wNil("mind crush", "a shielded round: shatter or rhk break the shield first") end
  if not ataxiaBasher_monkIntSpec() then return wNil("mind crush", "not an int monk") end
  local mp = tonumber(ataxia.vitals.mp) or 0
  local floor = ataxia_manaKeep()
  if mp - MIND_CRUSH_MANA < floor then return wNil("mind crush", "mana %s - %s would cross the manause floor %.0f", mp, MIND_CRUSH_MANA, floor) end
  return "mind crush "..target.."; "
end

-- These fire from the attack path, which runs on every prompt — latch them so an
-- unrecognised form or spec warns once rather than flooding the screen.
local shikudoWarnedForm = nil
local monkWarnedNoSpec = false

-- THE STAFF IS NOT IN OUR HAND (2026-12-24, board q34): "You may not carry out a combination utilising Shikudo strikes without the required staff." (trigger
-- 794). A form outlasts the staff (OURS, 2026-10-27: the bare word had wielded an illusion staff), the start of the basher wields it only when it also adopts,
-- and nothing else did: each round was refused until the player wielded it. So for STAFF_WIELD s after a refusal each round wields it first, as our rounds
-- against players always do (WIELD takes no balance). Refused again behind that wield, the id is the wrong item and shikudo.staffRefused forgets it, but only
-- when the game's item list says that this staff is in our hand: stupidity can eat the wield (ANOTHER PLAYER, 2026-10-11), and a refusal can belong to a
-- round that went out before the wield. Without that word it takes STAFF_TRIES refusals. Not with an arm out: the game then wants both hands.
local STAFF_WIELD, STAFF_TRIES = 20, 3
function ataxiaBasher_monkStaffRefused()
  if not (ataxiaBasher and ataxiaBasher.enabled) or type(target) ~= "number" then return false end
  ataxiaTemp = ataxiaTemp or {}
  local u, armOut = ataxiaTemp.monkNoStaff, ataxia_selfArmOut and ataxia_selfArmOut()
  if not u and ataxiaEcho then ataxiaEcho("<red>The staff is not in your hand<reset>: LEVI wields it in front of the next combos.") end
  local tries = u and u.tries or 0
  if u and u.wielded and not armOut and not (ataxia.afflictions or {}).stupidity and shikudo and shikudo.staffRefused then
    local id = shikudo.staffRef and tostring(shikudo.staffRef()):match("^staff(%d+)$")
    local item = id and (ataxiaTemp.shikudoStaves or {})[id]
    tries = tries + 1
    if (item and item.wielded) or tries >= STAFF_TRIES then tries = 0 shikudo.staffRefused() end
  end
  ataxiaTemp.monkNoStaff = { at = getEpoch(), tries = tries }
  return true
end
local function staffWield()
  local u = ataxiaTemp and ataxiaTemp.monkNoStaff
  if not u or (ataxia_selfArmOut and ataxia_selfArmOut()) then return "" end
  if getEpoch() - u.at >= STAFF_WIELD then ataxiaTemp.monkNoStaff = nil return "" end
  u.wielded = true
  return "wield "..(shikudo and shikudo.staffRef and shikudo.staffRef() or ataxia.getWeapon("staff2"))..ataxia.settings.separator
end

-- The combo of the form and the kata that stand NOW, and whether it ends with a transition; nil: no combo for this form. It changes nothing: the kept hit
-- of a hit and run asks it more than once for one way in (ataxiaBasher_monkKept).
local function shikudoComboNow(tar, useShieldbreak)
  local form = ataxia.vitals.form
  local combos, rot = SHIKUDO_BASH_COMBOS[form], SHIKUDO_BASH_ROTATION[form]
  if ataxiaBasher_monkIntSpec and ataxiaBasher_monkIntSpec() then rot = SHIKUDO_INT_ROTATION[form] or (form == "Rain" and {}) or nil end
  if not combos or not rot then return nil end
  local cmd = staffWield().."combo "..tar.." "..(useShieldbreak and combos.shieldbreak or combos.normal)
  if rot.leaveAt and (ataxia.vitals.kata or 0) >= rot.leaveAt then return cmd.." transition "..rot.nextForm:lower(), true end
  return cmd
end

-- A PIECE OF A KEPT HIT OF A MONK (basher/001 ataxiaBasher_refreshHit), as it goes NOW (2026-12-24, board q34). The text was made in another form: a Rain
-- combo with its transition was kept, we stood in Oak, and each way in carried a combo that the game refuses, up to 13 empty trips into a room that we had
-- left as deadly. So a Shikudo combo is built again. A form or a stance alone is no hit. KAI ENFEEBLE and KAI CHOKE inside the 30 s of their boon do
-- nothing: an int Monk's whole hit is then MIND CRUSH, and beside a combo they are left out. Returns nil: no such piece. "" and why: nothing goes for it.
function ataxiaBasher_monkKept(piece, id)
  id = tonumber(id) or tonumber(piece:match("%d+"))
  if piece:find("^adopt ") or piece == "scs" or piece == "drs" then return "", "a form or a stance is no hit" end
  local T = ataxiaTemp or {}
  local kai = piece:match("^kai (%a+) %d")
  local at = kai == "enfeeble" and T.spiritRendAt or kai == "choke" and T.kaiUnleashedAt or nil
  local left = at and (kai == "choke" and KAI_UNLEASHED_CD or SPIRIT_REND_CD) - (getEpoch() - tonumber(at)) or 0
  if left > 0 then return ataxiaBasher_monkIntSpec() and id and "mind crush "..id or "", string.format("on its cooldown for %.0f s", left) end
  if ataxiaBasher_monkSchool() ~= "shikudo" then return nil end
  if piece:find("^wield ") then return "", nil end -- the combo below brings its own when the staff is out of our hand
  if not (id and piece:find("^combo %d")) then return nil end
  local combo = shikudoComboNow(id, ataxiaBasher.shielded and id == tonumber(target))
  if not combo then return "", "no combo for the form '"..tostring(ataxia.vitals.form).."'" end
  return combo
end

-- A round of a Monk that only takes a form or a stance: no hit of a hit and run (mnemosyne/009 S.decorate).
function ataxiaBasher_monkNoHit(hit)
  hit = ";"..tostring(hit or "")..";"
  if hit:find("combo %d") or hit:find("mind crush ", 1, true) or hit:find("kai %a+ %d") then return false end
  return (hit:find("adopt rain form", 1, true) or hit:find("%Wscs%W") or hit:find("%Wdrs%W")) ~= nil
end

local function shikudoBashCombo(tar, useShieldbreak)
  local form = ataxia.vitals.form
  local cmd, transition = shikudoComboNow(tar, useShieldbreak)
  if not cmd then
    -- NO FORM: ADOPT ONE, as its own round (2026-12-24). A death or CLASS SWITCH drops the form, and the start of the basher adopts Rain once only: when the
    -- game refused that ("You must be wielding your trusty staff", trigger 168 then wields it) nothing asked again, and each round was empty.
    if shikudoWarnedForm ~= form then
      shikudoWarnedForm = form
      ataxiaEcho("Shikudo: no combo for the form '"..tostring(form).."': adopting Rain form first.")
    end
    wSkip("shikudo combo", "no combo or rotation for the form '%s': adopt rain form first", tostring(form))
    return "adopt rain form"..ataxia.settings.separator
  end
  shikudoWarnedForm = nil

  -- COMBO takes an inline TRANSITION suffix -- per AB SHIKUDO COMBO:
  --   COMBO <target> <attack1> [limb] [attack2] [limb] [attack3] [limb] [TRANSITION <form>]
  -- Use that rather than a separate `transition to the <form> form` command: the inline form
  -- resolves inside the combo's own flow instead of racing the three attacks that build the
  -- chain it depends on. kata is absent from charstats until a chain starts, hence `or 0`.
  if transition then
    -- A successful TRANSITION resets the chain to 0, but charstats keeps reporting the OLD
    -- kata for a tick. Without zeroing it here the very next prompt still reads the pre-
    -- transition kata (e.g. 6), re-appends a transition, and that one resolves against a
    -- chain of only 3 -> "A kata of at least 5 must be performed..." -> a wasted attempt after
    -- every single form change. Zero it optimistically; charstats re-reports the true value on
    -- its next tick, so a wrong guess here self-corrects within one tick (since v4.7.417,
    -- 002_Reset_Failsafe no longer zeroes it on a refusal, because the game keeps the chain).
    ataxia.vitals.kata = 0
  end
  return cmd.."; "
end

-- THE STANCE OF A TEKURA MONK, as its own round (2026-12-24, board q34). A death or a CLASS SWITCH can leave him with none, and only the start of the basher
-- sent SCS, once: he fought on without its damage and without the boon Way of The Empty Hand. An int Monk never takes Scorpion, also not for a shielded round. SCS costs 2.00 s of balance (BASE, ABADMIN 864), so not in a
-- pull or an escape: the combo needs no stance. Another stance than Scorpion is the player's own choice and stays; an int Monk's is always Dragon (DRS).
-- pieceDue: it rides each round until it ran; refused, the attack goes and the stance is tried again after STANCE_AGAIN s.
local STANCE_AGAIN = 10
local function monkStanceRound(int)
  local stance = ataxia.vitals.stance
  if (int and stance == "Dragon") or (not int and not noneOf(stance)) then return nil end
  if riderHeld("stance") then return nil end
  local go, stamp = pieceDue("stance", ataxiaTemp and ataxiaTemp.monkStanceAt, STANCE_AGAIN, "bal")
  if not go then return wNil("stance", "%s was tried less than %d s ago", int and "drs" or "scs", STANCE_AGAIN) end
  ataxiaTemp.monkStanceAt = stamp
  return (int and "drs" or "scs")..ataxia.settings.separator
end

-- THE INT MONK'S ROUND (v4.7.459): one equilibrium attack, no balance combo. Rain form (Shikudo)
-- or Dragon stance (Tekura) is put back first when GMCP shows another (user: "they will always be
-- in rain form for Shikudo and Dragon (DRS) for tekura"); ADOPT needs no kata.
-- ADOPT IS ITS OWN ROUND (user, 2026-11-02: "adopt rain form, then when we get balance back mind
-- crush"). ADOPT spends balance (about 4.1 s), and MIND CRUSH needs balance up, so a crush in the same
-- round is refused and held (kb/raw/live/probes_2026-11-01.txt). The next round crushes, because the
-- freestand queue waits for balance. DRS is its own round too since 2026-12-24 (monkStanceRound): 2.00 s of balance (BASE, the
-- game's record of the Dragon stance), and a crush behind it was refused and held. Returns nil -- the
-- caller then swings the normal balance combo -- on a SHIELDED round (shatter / rhk break it) and
-- when no equilibrium attack is affordable (MIND CRUSH under the mana floor), so bashing goes on.
function ataxiaBasher_monkIntRound(tekura, useShieldbreak)
  if useShieldbreak then return wNil("int round", "a shielded round: the normal combo breaks the shield") end
  local sp = ataxia.settings.separator
  local stance = tekura and ataxiaBasher_monkMindCrush(false) and monkStanceRound(true)
  if stance then return stance end
  -- Same order as the rider chain below: the ability whose window closes first. NO numb refresh:
  -- Senseless Flurry speeds BALANCE, and this round spends equilibrium only.
  local eq = ataxiaBasher_spiritRend(false)
  eq = eq or ataxiaBasher_kaiUnleashedChoke(false)
  eq = eq or ataxiaBasher_monkMindCrush(false)
  if not eq then return wNil("int round", "no equilibrium attack was affordable (rend, choke and mind crush all refused)") end
  if not tekura and ataxia.vitals.form ~= "Rain" then return "adopt rain form"..sp end
  return eq
end

-- The Monk round's rungs in the order of the if/elseif chain in ataxiaBasher_monkBashing2.
local MONK_LADDER = { "crushbash", "int round", "stance", "tekura combo", "shikudo combo" }

-- How much mana goes into health now, or nil and why not. The rule is told in the round below, which asks here; so does the order beside the queue.
local XMUTE_GAP = 1 -- s after one that went beside the queue: its heal is not in our health yet
function ataxiaBasher_monkTransmute()
  local sip, v = ataxia.settings.sipping or {}, ataxia.vitals
  local maxhp = v.maxhp or 0
  local sharpMind = ataxiaBasher_towerBoon(mnemSharpMind) and ataxiaBasher.inMnemosyne and true or false
  local at = sharpMind and (sip.sharpmindat or 90) or (sip.transmuteat or 70)
  -- The health the safeties read: the estimate while recklessness hides it (basher/018, 2026-12-04).
  local hp = tonumber((ataxiaBasher_safeHp and ataxiaBasher_safeHp("health")) or v.hp) or 0
  -- NO TRANSMUTE WHILE HEALTH IS HIDDEN (2026-12-04 review). The amount would come from the estimate and
  -- from a mana reading that is the fake full one (recklessness and Bravado read both full), and no line
  -- shows the heal, so the estimate never rises with it: each round would transmute again.
  local hiddenWhy = ataxia_healthHidden and ataxia_healthHidden()
  if hiddenWhy then return nil, "health is hidden (" .. tostring(hiddenWhy) .. "): mana reads full and no line shows the heal" end
  if not (sharpMind or v.sipbal == false) then return nil, "sip balance is not down" end
  if maxhp <= 0 or hp <= 0 then return nil, "no reading of our health" end
  if hp / maxhp * 100 > at then return nil, "health is above the transmute line" end
  local age = getEpoch() - (tonumber(ataxiaTemp.monkXmuteAt) or -math.huge)
  if age >= 0 and age < XMUTE_GAP then return nil, "one went beside the queue a moment ago" end
  local need = math.ceil(maxhp * ((sip.transmuteto or 99) / 100)) - hp
  if need <= 1 then return nil, "health is within 1 of the transmuteto line" end
  -- FONT OF CREATION: the lower share of health and mana is our life (basher/016), so mana goes into health only until the two are equal. At 40% health
  -- and 40% mana the old rule took that life to 30%, under the escape line.
  if ataxia_fontMana and ataxia_fontMana() then
    local maxmp = tonumber(v.maxmp) or 0
    if maxmp <= 0 then return nil, "Font of Creation: no reading of our highest mana" end
    need = math.min(need, ((tonumber(v.mp) or 0) / maxmp - hp / maxhp) / (1 / maxmp + 1 / maxhp))
  end
  local mp, keep, pct = tonumber(v.mp) or 0, ataxia_manaKeep()
  local spare = mp - keep
  -- WHERE NO DENIZEN IS, the way in waits for more mana than that floor before a corrupted priest's room (mnemosyne/032 P.restKeep, v4.7.859): down to 56%, and
  -- each trip waited for a mana elixir. Under that higher line only what brings our health to the half, which goes first at the elixirs too.
  local P = ataxia.mnemosyne and ataxia.mnemosyne.priest
  local rest, half
  if P and P.restKeep then rest, half = P.restKeep() end
  if rest and rest > pct then spare = math.max(mp - (tonumber(v.maxmp) or 0) * rest / 100, math.min(spare, maxhp * half / 100 - hp)) end
  -- floor(): the mana floor is fractional, so the min can be too, and `transmute 1234.5` is not a valid command.
  local amount = math.floor(math.min(need, spare))
  if amount <= 100 then
    return nil, "only " .. amount .. " mana may go into health, 100 or less (the manause floor; under Font of Creation the share of our health; with no denizen here"
      .. " the mana that the way in to a corrupted priest waits for)"
  end
  return amount
end

-- TRANSMUTE WHILE NO ROUND GOES (2026-12-24, board q31): an escape, the swarm hold, a last stand and danger "wait" hold the round, so the mana stayed
-- mana. ABADMIN 893: it needs balance (and takes none, .claude/classes/monk.md), no arms and no legs, and is refused when we are entangled or paralysed.
-- Equilibrium too: the game refused a card draw, which costs balance, for the equilibrium that was down, and queued it (OURS, 2026-12-21 11:42:13).
-- "non-aggressive": also behind our shield (that it leaves the shield up is not measured yet). Asked by basher/024 on each vitals reading and prompt.
-- What waits in the game's queue goes first (ataxiaBasher_queueRested): a round with its own transmute, or the step out that takes the balance.
function ataxiaBasher_monkTransmuteNow()
  if ataxiaBasher_classLower() ~= "monk" then return false, "no Monk" end
  local T, a = ataxiaTemp, ataxia.afflictions or {}
  local rested, busy = ataxiaBasher_queueRested()
  if not rested then return false, busy end
  if not ataxiaBasher.inMnemosyne and (ataxiaBasher.paused or T.fleeReturning) then return false, "paused outside the tower" end
  if a.aeon or a.retardation then return false, "each command counts now: the cure goes first" end
  local amount, why = ataxiaBasher_monkTransmute()
  if not amount then return false, why end
  T.monkXmuteAt = getEpoch()
  send("transmute " .. amount, false)
  if ataxia_decision then ataxia_decision("basher", "transmute " .. amount, "beside the queue: no round has carried it") end
  return true
end

function ataxiaBasher_monkBashing2()
	local command, sp = "", ataxia.settings.separator
	local brage = ataxiaBasher_assembleBattlerage()
  -- Resolve the spec by charstats *key* via the vitals parser, not by the positional
  -- index charstats[4]: a shifted index silently made both flags false (= no attack).
  -- With no stance and no form up: ataxiaBasher_monkSchool says what decides.
  local school = ataxiaBasher_monkSchool()
  local tekura, shikudo = school == "tekura", school == "shikudo"
  local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
  if W then
    W.useLadder("basher.Monk", MONK_LADDER)
    if not ataxia.settings.crushbash then W.skip("crushbash", "the crushbash setting is off") end
    if not tekura then W.skip("tekura combo", "no Stance in charstats, and the skill list does not say Tekura") end
    if not shikudo then W.skip("shikudo combo", tekura and "a Monk of Tekura" or "no Form in charstats") end
  end

  -- Transmute is a GAP-FILLER, not a top-up. Health sipping is server-side (CURING SIPHEALTH,
  -- default 80), so while sip balance is UP the server is already healing us -- transmuting back
  -- to 90% on every single balance (the old behaviour) just burned the mana that Regeneration
  -- converts into health anyway, plus everything else that needs mana. Only fire in the window
  -- sipping cannot cover: sip balance DOWN and actually low on health.
  --   transmuteat : hp% at/below which transmute may fire  (default 70)
  --   transmuteto : hp% to top back up to                  (default 99)
  --   manause     : mp% floor we never spend past          (default 30)
  -- `sipbal == false` and NOT `not sipbal`: ataxia.vitals is reset to {} on login and only the
  -- sip triggers (balances/002,003) ever set it, so it is nil until the first sip of a session
  -- -- nil must not read as "off balance" or we would transmute with sip balance in hand.
  --
  -- SHARP MIND MAKES MANA CHEAP (v4.7.320, Mnemosyne boon, user-directed). "Critical strikes
  -- restore 5% of your mana" (15% echoed), and the Monk round is a three-strike combo -- three
  -- chances to crit every balance. The reason this block is stingy is that transmute burns mana
  -- we would otherwise keep; with the boon the crits refill it, so it becomes a plain top-up:
  -- fire whenever HP is at or below `sharpmindat` (90), WITH OR WITHOUT sip balance, still
  -- topping to `transmuteto` and still never past the `manause` floor. Tower-only as well as
  -- boon-gated: the registry flag (004 M.BOON_FLAGS) is cleared on a confirmed run end but not
  -- at run start, and outside the tower there are no crits refilling anything.
  --
  -- AB Transmute (Kaido 893): TRANSMUTE <amount>, "Extra Information: Balance", self --
  -- "instantly turn the specified amount of mana into health, minus a bit that is lost in the
  -- transfer." It REQUIRES balance but does not consume it (user), so it can only execute when
  -- the round actually fires -- once per swing, never on every 0.3s rebuild (the v4.7.270
  -- shin-augment trap) -- and it costs the combo nothing.
  --
  -- NOT THE ONLY ORDER since 2026-12-24: while no round goes out, ataxiaBasher_monkTransmuteNow (below) sends it, by the same rule.
  local tomute, noMute = ataxiaBasher_monkTransmute()
  if tomute then
    command = command.."transmute "..tomute..sp
  elseif W then W.skip("transmute", "%s", noMute) end

  -- Monk NEVER spends rage to break a denizen shield: both specs carry a free shield breaker
  -- (Shikudo `shatter` -- uniquely usable in the flow of ANY form -- and Tekura `rhk`), so the
  -- 17-rage Splinterkick raze (battlerage.Monk.raze = "spk") is always the worse trade; that
  -- rage is worth more on damage/afflictions. `ataxiaBasher.rageraze` is deliberately ignored
  -- here -- it still governs every other class. Shielded => skip battlerage and let the combo
  -- break the shield itself.
  -- CAVEAT: the crushbash branch below ignores useShieldbreak -- `mind crush` neither breaks a
  -- shield nor spends rage, so a shielded mob in crushbash mode is only handled if mind crush
  -- (being mental) bypasses shielding. Pre-existing; unconfirmed in game.
  local useShieldbreak = ataxiaBasher.shielded and true or false
  if not useShieldbreak then
    command = command..brage..sp
  end

  -- Under a corrupted priest's floor the mind crush (150 BASE) waits, and the combo of the spec goes. With no spec to be read it is all we have.
  local crush, noCrush = ataxia.settings.crushbash, nil
  if crush and (tekura or shikudo) then crush, noCrush = ataxia_manaMaySpend(MIND_CRUSH_MANA) end
  local intRound = (not ataxia.settings.crushbash) and (tekura or shikudo)
    and ataxiaBasher_monkIntSpec() and ataxiaBasher_monkIntRound(tekura, useShieldbreak) or nil
  if W and not intRound and not ataxia.settings.crushbash then
    if not (tekura or shikudo) then W.skip("int round", "no Stance or Form in charstats")
    elseif not ataxiaBasher_monkIntSpec() then W.skip("int round", "not an int monk") end
  end

  if W and noCrush then W.skip("crushbash", "%s", noCrush) end
  if crush then
    if W then W.pick("crushbash", "the crushbash setting is on: mind crush every round") end
    command = command.."mind crush "..target.."; "
  elseif intRound then
    if W then W.pick("int round", "an int monk: one equilibrium attack (%s), no balance combo", intRound) end
    monkWarnedNoSpec = false
    command = command..intRound
  elseif tekura and not (ataxiaBasher_monkIntSpec and ataxiaBasher_monkIntSpec()) and monkStanceRound(false) then
    monkWarnedNoSpec = false
    if W then W.pick("stance", "a Tekura Monk with no stance: SCS first, as its own round") end
    command = command.."scs"..sp
  elseif tekura then
    monkWarnedNoSpec = false
    -- Same eq-rider chain as Shikudo below (Kaido is shared by both specs -- see
    -- ataxiaBasher_monkKaidoReady). Tekura's balance combo is unarmed (`combo ... rhk/sdk ucp
    -- ucp`), not the staff flow, but it is still a BALANCE action with idle equilibrium beside
    -- it, so the riders prepend exactly as they do for Shikudo.
    -- Not while an escape owns the equilibrium (ataxiaBasher_classRiderHeld): the combo goes alone,
    -- and none of the three helpers is asked (each stamps its hold when it picks).
    local tHeld = riderHeld("spirit rend", "kai choke", "numb")
    local tRend = (not tHeld) and ataxiaBasher_spiritRend(useShieldbreak) or nil
    local tChoke = (not tHeld and not tRend) and ataxiaBasher_kaiUnleashedChoke(useShieldbreak) or nil
    local tRider = (not tHeld) and (tRend or tChoke or ataxiaBasher_senselessFlurryNumb()) or nil
    command = command..(tRider or "")
    if W then
      W.pick("tekura combo", "Tekura stance %s, %s, rider: %s", tostring(ataxia.vitals.stance),
        useShieldbreak and "rhk breaks the shield" or "sdk ucp ucp",
        tRend and "spirit rend" or tChoke and "kai choke" or tRider and "numb" or "none")
    end
    command = command.."unwield all"..sp.."combo "..target..(useShieldbreak and " rhk ucp ucp; " or " sdk ucp ucp; ")
  elseif shikudo then
    monkWarnedNoSpec = false
    -- EQ riders in front of the balance combo. NOT FREE (v4.7.553): the combo waits for the rider's
    -- equilibrium (kb/mechanics/balance-and-queueing.md, "An equilibrium rider is not free"). ONE eq spender per
    -- round, and the order below is the whole decision -- the `or` chain short-circuits, so a
    -- helper further down is not even CALLED when an earlier one fires, and none of them stamps
    -- anything before it is chosen.
    --
    -- SPIRIT REND FIRST, because its window CLOSES. It is legal only while the target is above
    -- `spiritRendAt` (50%), and every round we spend elsewhere is a round the mob drops closer to
    -- the floor that makes it illegal -- and halving current health is worth twice as much at 80%
    -- as at 40%. Kai Choke has no such window: at 2+ denizens it is just as good next round, and
    -- its own 30s clock keeps running whether we cast it now or in six seconds. The numb refresh
    -- is a self-buff and waits happily. **The ability whose opportunity expires outranks the ones
    -- that merely recur** -- the same reasoning that puts Stormcleaver's execute ahead of the
    -- Thunderclap crowd gate in `ataxiaBasher_rwBisect`.
    -- Not while an escape owns the equilibrium (ataxiaBasher_classRiderHeld): the combo goes alone.
    local sHeld = riderHeld("spirit rend", "kai choke", "numb")
    local rend = (not sHeld) and ataxiaBasher_spiritRend(useShieldbreak) or nil
    local choke = (not sHeld and not rend) and ataxiaBasher_kaiUnleashedChoke(useShieldbreak) or nil
    local rider = (not sHeld) and (rend or choke or ataxiaBasher_senselessFlurryNumb()) or nil
    command = command..(rider or "")
    local kata0 = ataxia.vitals.kata
    local combo = shikudoBashCombo(target, useShieldbreak)
    command = command..combo
    if W and combo ~= "" and not combo:find("^adopt ") then -- no form: the skip above says it
      W.pick("shikudo combo", "Shikudo %s form, kata %s, %s, rider: %s", tostring(ataxia.vitals.form),
        tostring(kata0), useShieldbreak and "shatter breaks the shield" or "the form's combo",
        rend and "spirit rend" or choke and "kai choke" or rider and "numb" or "none")
    end
  elseif not monkWarnedNoSpec then
    monkWarnedNoSpec = true
    ataxiaEcho("Monk: no Stance or Form in charstats -- can't tell Tekura from Shikudo, not bashing.")
  end
  if W and not (ataxia.settings.crushbash or intRound or tekura or shikudo) then
    W.hold("no Stance or Form in charstats: Tekura cannot be told from Shikudo")
  end

	return command   
end









function ataxiaBasher_occultistBashing()
   local command = ""   
   
   command = command..ataxiaBasher_assembleBattlerage()
   if ataxiaWhy then ataxiaWhy.pick("warp", "the only attack of this round") end
   command = command.."warp "..target

   return command   
end

function ataxiaBasher_pariahBashing()
	local command, sp = "", ataxia.settings.separator
	local brage = ataxiaBasher_assembleBattlerage()
	local raze = ataxiaBasher.battlerage.Pariah.raze
	local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
	if W then W.useLadder("basher.Pariah", { "trace fissure", "swarm devour", "epitaph advance" }) end

	if ataxiaBasher.shielded then
		-- Target is shielded, use raze to break it
		if W then W.pick("trace fissure", "a denizen shield is up: fissure strips it") end
		command = "trace fissure "..target
	elseif ataxiaBasher.swarmDevourReady then
		-- Swarm devour ready: devour, then epitaph advance. No free hand is needed against a denizen (changes 361, v4.7.848)
		if W then W.skip("trace fissure", "no denizen shield up"); W.pick("swarm devour", "the swarm devour is ready (swarmDevourReady)") end
		command = "swarm devour flushings "..target..sp..brage.."epitaph advance "..target
	else
		-- Swarm devour on cooldown - wield shield and epitaph advance
		if W then W.skip("trace fissure", "no denizen shield up"); W.skip("swarm devour", "the swarm devour is not ready (swarmDevourReady is false)"); W.pick("epitaph advance", "the default hit: no shield, no devour ready") end
		command = "wield shield"..sp..brage.."epitaph advance "..target
	end

	return command
end

function ataxiaBasher_paladinBashing()
	local command, sp = "", ataxia.settings.separator
	local raze, bash, spec = "", "", ataxia.vitals.knight
	local brage = ataxiaBasher_assembleBattlerage()
	local braze = ataxiaBasher.battlerage.Paladin.raze
	local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
	if W then W.useLadder("basher.Paladin", { "raze (rage)", "raze", "arc", "bash" }) end
	if W and not ataxiaBasher.shielded then W.skip("raze (rage)", "no denizen shield up"); W.skip("raze", "no denizen shield up") end

	if spec == "Dual Cutting" then
		raze = "razeslash "..target
		bash = "dsl "..target
	elseif spec == "Two Handed" then
		-- SPEED rides at the END of the weaponmastery attack (the game, 2026-12-07: "Battlefury speed/precision
		-- can now be added inline at the end of a weaponmastery attack"); no separate BATTLEFURY FOCUS.
		raze = (ataxiaBasher_twoHandRaze and ataxiaBasher_twoHandRaze(target, "carve") or "carve "..target).." speed"
		bash = "slaughter "..target.." speed"
	elseif spec == "Dual Blunt" then
		raze = "fracture "..target
		bash = "doublewhirl "..target
	else
		raze = "combination "..target.." raze smash"
		bash = "combination "..target.." slice smash"
	end

	if ataxiaBasher.shielded then
		if ataxiaBasher.rageraze and ataxia.vitals.rage >= 17 and not ataxiaBasher_brBlocked() then
			if W then W.pick("raze (rage)", "a denizen shield is up, rageraze is on and rage %s is 17 or more", ataxia.vitals.rage) end
			command = braze..sp..bash
		else
			if W then
			  W.skip("raze (rage)", "%s", ataxiaBasher.rageraze and ("rage " .. tostring(ataxia.vitals.rage) .. " is under 17, or we are indifferent") or "the rageraze setting is off")
			  W.pick("raze", "a denizen shield is up: the spec's raze strips it")
			end
			command = raze..sp..brage
		end
	else
		-- ARC (Indiscriminate boon): Weaponmastery, so Paladin gets it too. Spends balance,
		-- therefore REPLACES the swing rather than riding it. The battlerage still goes --
		-- rage is its own resource.
		local arc = ataxiaBasher_knightArc()
		if W then
		  if arc ~= "" then W.pick("arc", "Indiscriminate: the arc hits every denizen here")
		  else W.pick("bash", "the %s swing: no shield and no arc", tostring(spec)) end
		end
		command = brage..sp..((arc ~= "") and arc or bash)
	end

	-- Fury of Ages (stage 2 of the boon use, 2026-12-15): "Runewarden, Infernal, Paladin, Unnamable". The same keeper as theirs
	-- (ataxiaBasher_infFury: on at 60% essence, off at 25%), so the quadrupled endurance cost is switched off too.
	local fury = riderHeld("fury") and "" or ataxiaBasher_infFury(sp)
	return fury .. command
end

-- Psion OWNS its battlerage (the Blademaster/Magi pattern): the generic assembler's
-- old Psion branch gated Barbedblade/Whirlwind behind `battleRage_Timers.special`,
-- but triggers 330-332 have NO Psion fire-lines -- the timers were never set, so the
-- rotation was Regrowth-only forever. This is timer-FREE: send-side epoch stamps with
-- the wiki cooldowns (Devastate/Whirlwind 23s, Barbedblade 16s, Regrowth 35s), so it
-- depends on nothing unwired. Priority: reap (culling) > Devastate (the 36-rage nuke
-- the old table lacked) > Whirlwind > Barbedblade filler. Regrowth (anti-heal vines)
-- only pays vs self-healing denizens ("tending his wounds"), so it is OPT-IN via
-- `ataxiaBasher.psionRegrowth` and takes priority when enabled.
local PSION_BR = {
  { key = "regrowth",   cmd = "enact regrowth",   rage = 24, cd = 35, optIn = true },
  { key = "devastate",  cmd = "psi devastate",    rage = 36, cd = 23 },
  { key = "whirlwind",  cmd = "weave whirlwind",  rage = 25, cd = 23 },
  { key = "barbedblade", cmd = "weave barbedblade", rage = 14, cd = 16 },
}
function ataxiaBasher_psionBattlerage(sp)
  local rage = tonumber(ataxia.vitals.rage) or 0
  if ataxiaBasher_brHold("psionBrPending", "psionBrAt") then return wStr("battlerage", "indifference: no battlerage works while it stands") end
  -- Rage conservation: same rule the generic assembler applies. Clears any in-flight
  -- pick so a stale cast can't resume on the NEXT mob.
  if ataxiaBasher.rageConserveThreshold then
    local mobhp = ataxiaBasher_infoHp() or 100
    if mobhp > 0 and mobhp <= ataxiaBasher.rageConserveThreshold then
      ataxiaTemp.psionBrPending = nil
      return wStr("battlerage", "the target is at %s%%, under the rage-conserve line %s%%", mobhp, ataxiaBasher.rageConserveThreshold)
    end
  end
  local nowT = (getEpoch and getEpoch()) or os.time()
  -- In-flight pick REPLAY (v4.7.129 review HIGH, found on the Golden Dragon copy of
  -- this pattern): the basher rebuilds this command every prompt/vitals event while
  -- balance is down, and each rebuild's addclearfull wipes the previously queued
  -- line -- stamping per rebuild burned the rotation phantom-style. A pick stays
  -- pending ~one balance round and is replayed verbatim (command stability across
  -- the 0.3s re-queue loop); the rotation advances only after the hold expires.
  local pend = ataxiaTemp.psionBrPending
  if pend and pend.cmd and (nowT - (tonumber(pend.at) or 0)) < 3 then
    return pend.cmd
  end
  ataxiaTemp.psionBrPending = nil
  if ataxiaBasher.cullingBlade and not ataxiaTemp.bladeCooldown and ataxiaBasher_cullAfford(rage, 36)
     and gmcp.Room.Info.area ~= "the Fathomless Expanse of the World Tree" then
    return "reap "..target..sp
  end
  ataxiaTemp.psionBrAt = ataxiaTemp.psionBrAt or {}
  for _, ab in ipairs(brPickOrder(PSION_BR)) do
    -- Rage floor (v4.7.141): see ataxiaBasher_rageAfford (001).
    if (not ab.optIn or ataxiaBasher.psionRegrowth) and ataxiaBasher_rageAfford(rage, ab.rage)
       and (nowT - (tonumber(ataxiaTemp.psionBrAt[ab.key]) or 0)) >= ab.cd then
      ataxiaTemp.psionBrAt[ab.key] = nowT
      -- `verb` must be the ROTATION KEY, not the command (v4.7.193, Codex). The ready-line
      -- feed (011) releases a held pick with `pend.verb == field`, where field is the map
      -- key ("barbedblade"). Storing "weave barbedblade" here meant that comparison never
      -- matched for ANY of the four Psion abilities, so a pick kept being replayed for the
      -- rest of its 3s window after the game had already said the ability was ready again.
      -- `cmd` is carried alongside so the replay stays byte-stable. Golden Dragon dodged
      -- this only because its four commands happen to equal their keys; Runewarden and
      -- Depthswalker always stored the key.
      ataxiaTemp.psionBrPending = { verb = ab.key, cmd = ab.cmd.." "..target..sp, at = nowT }
      return ab.cmd.." "..target..sp
    end
  end
  return wStr("battlerage", "no ability is affordable, off cooldown and opted in at %s rage", rage)
end

-- ---------------------------------------------------------------------------
-- PSION EMULATION KEEPERS -- Razor Clarity and Bloodletter's Fury (v4.7.349)
-- ---------------------------------------------------------------------------
--
-- Two Mnemosyne boons that pay out for as long as a DEFENCE is standing, which makes them
-- keepers rather than attacks (user, pasting both):
--
--   Razor Clarity        "You deal 50% bonus damage and have 2% bonus critical chance while
--                         benefitting from the emulation clarity defence."
--   Bloodletter's Fury   "Your emulation rupture ability is now effective against denizens.
--                         While you possess the rupturesight defence, your weaving attacks
--                         against denizens will now deal unblockable damage and 50% increased
--                         base damage, and you will recover balance 20% faster."
--
-- THEY RIDE THE ROUND, because ENACT costs EQUILIBRIUM (2.30s, wiki; x0.85 with an Aldar Diadem) and every Psion weave
-- spends BALANCE -- the idle-channel rule this file already applies to `psi transcend` and
-- `enact wrath` directly above. A defence worth 50% damage is worth an equilibrium we were not
-- spending.
--
-- BOTH COMMANDS ARE CONFIRMED, not guessed: `enact clarity` and `enact rupture` are the
-- package's own long-standing aliases (aliases/.../emulation/004, 005), and the wiki agrees.
-- The defence NAMES come from the game rather than from us as well -- `rupturesight` and
-- `clarity` are both already in `ataxiaTables.defences`, and the boon text the user pasted
-- names `rupturesight` itself.
--
-- THE HOLDS DIFFER, AND THE SHORT ONE IS DELIBERATE. `clarity` reads as an ordinary lasting
-- defence. `rupture` may not be: the ability text is "Your next four blows shall all deal
-- significantly increased bleeding" (AB 2736, pasted 2026-09-26; the wiki had "three"), which
-- would make `rupturesight` a CHARGE that expires after four swings rather than a defence that
-- sits there. This code does not need to know
-- which: it asks gmcp every round and re-enacts whenever the defence is down. The hold is only
-- an anti-spam guard for the seconds between sending and seeing, so the uncertain one gets the
-- shorter guard -- a redundant `enact` costs one equilibrium we were not using, while a missed
-- re-up costs 50% of the round's damage.
local PSION_KEEP_HOLD = { clarity = 12, rupturesight = 4 }

-- "" when the defence is already up or an attempt is still in flight, else the command plus the
-- separator, so the caller can concatenate it blind.
--
-- A TIMESTAMP HOLD, NOT A TIMER (v4.7.351, deep review). The hold used to be a flag cleared by a
-- tempTimer, and a timer that never fired -- a profile reset mid-hold -- left the flag set and the
-- keeper silently OFF for the rest of the session, while a boon worth 50% sat unused. A stamp
-- expires on its own; nothing has to remember to clear it.
local function psionKeep(def, cmd, sp)
  if ataxia.defences and ataxia.defences[def] then return wStr(cmd, "the %s defence is up", def) end
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.psionKeepAt = ataxiaTemp.psionKeepAt or {}
  local hold = tonumber(ataxiaBasher.psionKeepHold) or PSION_KEEP_HOLD[def] or 10
  local nowT = (getEpoch and getEpoch()) or os.time()
  -- 3 s, inside rupture's 4 s hold, so clarity gets a round between two tries of rupture (v4.7.809).
  local go, stamp = pieceDue(def, ataxiaTemp.psionKeepAt[def], hold, "eq", 3)
  if not go then
    return wStr(cmd, "tried %.0f s ago, the hold is %s s", nowT - (tonumber(ataxiaTemp.psionKeepAt[def]) or 0), hold)
  end
  ataxiaTemp.psionKeepAt[def] = stamp
  return cmd .. sp
end

-- RUPTURE, BY THE GAME'S OWN LINES (v4.7.361). User: "With bloodletter we should be using enact
-- rupture every time it is available", with the three lines:
--
--   up       "Your vision sharpens, allowing you to perceive the locations of every vein and artery
--             that lies beneath the skin."                                     (psion/007)
--   already  "Your blows will already rupture veins and arteries."             (psion/007)
--   down     "Distractions reassert themselves, your mental clarity returning to mundane levels."
--                                                                              (psion/008)
--
-- The keeper used to read only gmcp's `rupturesight` defence. Rupture is a four-blow CHARGE, and
-- there is no evidence gmcp lists it under that name -- if it does not, the keeper re-enacted every
-- 4s whether the charge stood or not. Now the lines are the belief: up/already mark it standing,
-- down clears it AND the anti-spam hold, so the very next round re-enacts ("every time it is
-- available"). The belief EXPIRES after RUPTURE_BELIEF seconds, because a four-blow charge is gone
-- in a few swings and a missed down line must not park the keeper forever; the worst an early
-- expiry costs is one `enact rupture` answered by "already".
--
-- The down line reads like CLARITY's ("your mental clarity returning to mundane levels"), but the
-- user confirmed it: "It is rupture dropping" (2026-09-26).
local RUPTURE_BELIEF = 20

function ataxiaBasher_psionRuptureUp()
  ataxiaTemp = ataxiaTemp or {}
  local nowT = (getEpoch and getEpoch()) or os.time()
  return (nowT - (tonumber(ataxiaTemp.psionRuptureUpAt) or -1e9)) < RUPTURE_BELIEF
end

function ataxiaBasher_psionRuptureSeen(up)
  ataxiaTemp = ataxiaTemp or {}
  if up then
    ataxiaTemp.psionRuptureUpAt = (getEpoch and getEpoch()) or os.time()
  else
    ataxiaTemp.psionRuptureUpAt = nil
    if ataxiaTemp.psionKeepAt then ataxiaTemp.psionKeepAt.rupturesight = nil end
  end
end

-- At most ONE keeper per round, and none when the round's equilibrium is already spent.
--
-- ONE EQUILIBRIUM ACTION PER ROUND (v4.7.351, deep review). v4.7.349 could send `enact clarity;
-- enact rupture;` together, and a queued chain runs its commands back to back: the second
-- ENACT (2.30s of equilibrium, like the first) is refused, while its hold is stamped as if it
-- had been sent -- the collision CLAUDE.md records three times already (shin augment + shin
-- thunderstorm, intone keeper + intone boinad). The test for it asserted the colliding pair as
-- correct. Now the caller says whether equilibrium is spent (`eqSpent` -- roth or psi transcend
-- already went this round), and this sends one or nothing.
--
-- RUPTURE FIRST. Bloodletter's Fury is the larger of the two (unblockable, +50% base damage AND
-- balance 20% faster, which compounds every round it holds), and `rupturesight` may be a
-- four-blow charge that needs re-upping more often -- so on a round where both are down it
-- goes first, and clarity follows on the next idle equilibrium.
function ataxiaBasher_psionEmulationKeepers(sp, eqSpent)
  if eqSpent then return wStr("emulation keepers", "the round's equilibrium is already spent") end
  sp = sp or ((ataxia.settings and ataxia.settings.separator) or ";")
  if ataxiaBasher_towerBoon(psionBloodletter) and not ataxiaBasher_psionRuptureUp() then
    local c = psionKeep("rupturesight", "enact rupture", sp)
    if c ~= "" then return c end
  elseif not ataxiaBasher_towerBoon(psionBloodletter) then
    wSkip("enact rupture", "no Bloodletter's Fury boon")
  else
    wSkip("enact rupture", "rupture is believed up (the game's line, %s s belief)", RUPTURE_BELIEF)
  end
  if ataxiaBasher_towerBoon(psionRazorClarity) then return psionKeep("clarity", "enact clarity", sp) end
  return wStr("enact clarity", "no Razor Clarity boon")
end

-- EARTHQUAKE (v4.7.357, Mnemosyne rare boon, `psionEarthquake`):
--
--   "Your emulation upheaval ability deals significant blunt damage to all denizens in the
--    location when it summons rubble."
--   Upheaval (Emulation)  ABADMIN ID: 2730 -- Syntax: ENACT UPHEAVAL -- 2.30 seconds of equilibrium
--   "cracks opening and forming great piles of rubble to block some of the exits from your
--    location."
--
-- A room-wide hit on EQUILIBRIUM, so it rides the round on the equilibrium nothing else took (the
-- weave waits for it: NOT FREE, v4.7.553, kb/mechanics/balance-and-queueing.md, "An equilibrium rider is not free") --
-- after roth, the transcend keeper and the boon keepers (one equilibrium spender per round).
--
-- WHAT IT COSTS, counted first this time (v4.7.356's lesson: a per-cast damage number is not a
-- rotation comparison -- count what the new action delays):
--   * The round fires when equilibrium AND balance are both back. Upheaval's 2.30s (the wiki's base)
--     against deathblow's 2.20s stretches a deathblow round by 0.10s (~5%); flurry (2.60s) not at
--     all. With an Aldar Diadem (faster_eq 15%, ataxia_eqFactor) upheaval is about 1.96s and
--     stretches neither. Nothing in the code reads these figures.
--   * RUBBLE ON OUR OWN EXITS. The PvE audit (.claude/classes/psion.md) filed upheaval under "blocks
--     our own escape routes", and leaving over rubble is a slow clamber ("You begin to slowly
--     clamber over the rubble that blocks your way."). So only in a CROWD (2+ denizens by default,
--     `ataxiaBasher.upheavalAt`; one mob is the weave's job), and never below HALF health: the
--     escape ladder fires at 35%, and piling more rubble on the doors we may need is the last thing
--     to do on the way down. The explorer gives a clamber time to finish (008 M.onClamber) instead
--     of re-sending the move.
--   * Not on a shielded round -- the caller's shielded branch has already returned.
--
-- Every round while that holds: the damage comes "when it summons rubble", and there is no captured
-- line yet saying when a cast stops summoning any.
local UPHEAVAL_MIN_HP = 50

function ataxiaBasher_psionUpheaval(sp, eqSpent)
  if not ataxiaBasher_towerBoon(psionEarthquake) then return wStr("upheaval", ataxiaBasher_boonWhy(psionEarthquake, "no Earthquake boon")) end
  if ataxiaTemp and ataxiaTemp.giftGiver then return wStr("upheaval", GUEST_HERE) end
  if eqSpent then return wStr("upheaval", "the round's equilibrium is already spent") end
  local upHp = ((ataxiaBasher_safeHpp and ataxiaBasher_safeHpp()) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.hpp)) or 100 -- the estimate while health is hidden (basher/018)
  if upHp < UPHEAVAL_MIN_HP then
    return wStr("upheaval", "health %s%% is under %s%%: rubble on our own exits", upHp, UPHEAVAL_MIN_HP)
  end
  local M = ataxia.mnemosyne
  local n = (M and M._denizenCount and M._denizenCount()) or 0
  if n < (tonumber(ataxiaBasher.upheavalAt) or 2) then return wStr("upheaval", "%s denizen(s) here, the line is %s", n, tonumber(ataxiaBasher.upheavalAt) or 2) end
  return "enact upheaval" .. (sp or ";")
end

-- PROPHET OF CREATION (v4.7.359, legendary boon, `psionProphet`) -- FORESIGHT ON DENIZENS:
--
--   "Your foresight ability now works against denizens and causes the next attack against you to
--    miss."
--   User: "It should be psi foresight target. No tree or shield that is optional."
--
-- In game (the user's log, 2026-09-25) the prediction is simply the denizen's NEXT ATTACK:
--   "Your prediction comes to pass, and you effortlessly avoid the attack from a halfling
--    semi-soldier." -- true in under 0.3s, no balance or equilibrium spent, and a cooldown of
--   "maybe 30 seconds" (refused with "Your mind has not yet recovered enough to pierce the fabric of
--   time once again.").
--
-- So: one free dodge every ~30s, at the FRONT of the round (like the free shatter, in case it
-- needs equilibrium to execute), shielded rounds included -- a shielded denizen still swings.
--
-- THE STUN. The AB: "If your foresight fails however, and the action is not performed, you will be
-- stunned." Against a denizen the action is its attack, so the risk is a target that dies before it
-- swings. Hence only while the target is at half health or more, and never when that is unreadable
-- (`ataxiaBasher_targetHpPct` returns nil rather than guess).
--
-- THE COOLDOWN IS STAMPED BY THE GAME, NOT AT BUILD. Rounds are rebuilt every 0.3s and each `queue
-- addclearfull` REPLACES the entry before it, so a 30s stamp at build would lose the dodge for 30s
-- whenever the round carrying it was replaced before it fired. The cast line (psion/005) starts the
-- cooldown; the refusal (psion/006) retries in FORESIGHT_RETRY. The build only takes a short
-- in-flight hold, so the rounds rebuilt while the cast line is on its way do not repeat it.
local FORESIGHT_CD, FORESIGHT_RETRY, FORESIGHT_INFLIGHT, FORESIGHT_MIN_HP = 30, 5, 2, 50

function ataxiaBasher_psionForesight(sp)
  if not ataxiaBasher_towerBoon(psionProphet) then return wStr("foresight", ataxiaBasher_boonWhy(psionProphet, "no Prophet of Creation boon")) end
  ataxiaTemp = ataxiaTemp or {}
  local nowT = (getEpoch and getEpoch()) or os.time()
  if (nowT - (tonumber(ataxiaTemp.psionForesightAt) or 0)) < FORESIGHT_CD then
    return wStr("foresight", "on its %d s cooldown: %.0f s left", FORESIGHT_CD, FORESIGHT_CD - (nowT - (tonumber(ataxiaTemp.psionForesightAt) or 0)))
  end
  if (nowT - (tonumber(ataxiaTemp.psionForesightTry) or 0)) < FORESIGHT_INFLIGHT then return wStr("foresight", "a cast is in flight (%d s hold)", FORESIGHT_INFLIGHT) end
  local hp = ataxiaBasher_targetHpPct and ataxiaBasher_targetHpPct()
  if not hp or hp < FORESIGHT_MIN_HP then
    return wStr("foresight", "%s", hp and ("the target is at " .. hp .. "%, under " .. FORESIGHT_MIN_HP .. "%: it could die before it swings") or "the target's health cannot be read")
  end
  ataxiaTemp.psionForesightTry = nowT
  return "psi foresight " .. target .. (sp or ";")
end

-- The cast line (trigger psion/005): the cooldown starts now.
function ataxiaBasher_psionForesightCast()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.psionForesightAt = (getEpoch and getEpoch()) or os.time()
end

-- The refusal (trigger psion/006): still recovering, for an unknown remainder -- try again in
-- FORESIGHT_RETRY rather than waiting out a whole fresh cooldown.
function ataxiaBasher_psionForesightRefused()
  ataxiaTemp = ataxiaTemp or {}
  local nowT = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp.psionForesightAt = nowT - FORESIGHT_CD + FORESIGHT_RETRY
end

-- WHAT FULL TRANSCENDENCE IS SPENT ON -- and the ONLY time a shatter goes out (v4.7.356).
--
-- At full harmony one psionics action costs no equilibrium, though it still REQUIRES equilibrium
-- and balance to execute (user, v4.7.353: "it does need EQ and Balance to execute but costs no EQ.
-- Just requires it"). That action is `psi shatter <target>` -- or, with PSIWAVE ("Your psionics
-- radiate ability now deals magic damage to all denizens in your location"), `psi radiate` (AB 2714,
-- no target; user, v4.7.355: "When we have this boon please use this instead of shatter").
--
-- ONLY here. v4.7.352-355 also sent a PAID shatter (3.10s of equilibrium) on every idle
-- equilibrium, and the user: "you keep using Psi shatter when we should be using weavings.
-- Therefore, we should only use PSI Shatter when at 100 transcendence!" The queued round needs
-- equilibrium AND balance to fire, so a paid shatter every round held every weave back to
-- shatter's equilibrium -- and the weaves are what BUILD transcendence, so it slowed the free
-- shatters too. The weave is the rotation; this is the reward for keeping it going.
local function psionTranscendSpend(sp)
  if ataxiaBasher_towerBoon(psionPsiwave) and not (ataxiaTemp and ataxiaTemp.giftGiver) then return "psi radiate" .. sp, "psi radiate" end -- GUEST_HERE
  return "psi shatter " .. target .. sp, "free psi shatter"
end

-- The Psion round's rungs in order of the main attack; the riders (foresight, the free shatter, wrath,
-- the transcend keeper, the emulation keepers, upheaval, battlerage) ride beside it and are named in the
-- pick's reason when taken.
local PSION_LADDER = { "pulverise", "cleave", "secondskin", "weave" }

local function riderList(r)
  return r and (#r > 0 and table.concat(r, ", ") or "none") or ""
end

function ataxiaBasher_psionBashing()
  local command, sp = "", ataxia.settings.separator
  local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
  local riders = W and {} or nil
  if W then W.useLadder("basher.Psion", PSION_LADDER) end
  -- NOTE: the battlerage is computed LAZILY below, after the shielded early-return
  -- (v4.7.129 review): psionBattlerage stamps cooldowns when it picks, and the
  -- shielded branch emits no battlerage -- an eager call there burned the pick's
  -- cooldown stamp unsent every shielded round.

  -- Panoply boon (Mnemosyne, legendary): "The damage dealt by your weaving flurry
  -- ability scales directly to the number of strikes landed, randomly dealing 60% to
  -- 200% of its damage with each attack." AB Flurry (ID 2704): WEAVE FLURRY <target>,
  -- works on denizens, 2.60s of balance. With the boon up it out-damages the deathblow
  -- bash, so it becomes the primary (user-directed). Straight verb swap mirroring
  -- bmShatteredStar; psi shatter keeps its transcendence slot.
  local weave = ataxiaBasher_towerBoon(psionPanoply) and ("weave flurry "..target) or ("weave deathblow "..target)

  -- PROPHET OF CREATION (v4.7.359): the free foresight dodge goes at the very front -- see
  -- ataxiaBasher_psionForesight.
  local fore = ataxiaBasher_psionForesight(sp)
  if riders and fore ~= "" then riders[#riders + 1] = "foresight" end
  command = command..fore

  -- THE FREE SHATTER GOES FIRST (v4.7.353). User: "it does need EQ and Balance to execute but
  -- costs no EQ. Just requires it." A queued chain runs back to back, so anything ahead of it that
  -- SPENDS equilibrium (roth, psi transcend, a keeper) would leave it none to require -- and
  -- v4.7.352 put it after all of them, believing the wiki's "while off equilibrium". At the FRONT it
  -- needs the equilibrium, leaves it, and whatever comes next can still spend it.
  --
  -- The round is then exactly the user's: "PSI Shatter target;Weave deathblow target".
  --
  -- Held on a shielded round: the shield comes first, and transcendence waits for the round that
  -- can use it.
  if (tonumber(ataxiaTemp.transcendence) or 0) >= 100 and not ataxiaBasher.shielded then
    local spend, named = psionTranscendSpend(sp)
    command = command..spend
    if riders then riders[#riders + 1] = named end
  elseif W then
    W.skip("free shatter", "%s", ataxiaBasher.shielded and "a denizen shield is up: the shield comes first"
      or ("transcendence " .. tostring(tonumber(ataxiaTemp.transcendence) or 0) .. " is under 100"))
  end

  -- EQ riders. Equilibrium is NOT idle while a weave spends balance (v4.7.553): the weave waits for
  -- each rider's equilibrium (kb/mechanics/balance-and-queueing.md, "An equilibrium rider is not free").
  -- WRATH is the emergency heal -- it belongs BEFORE any shield/flee response fires.
  --
  --   Wrath (Emulation)  ABADMIN ID: 2739 -- Syntax: ENACT WRATH -- 1.30 seconds of equilibrium
  --   "bolstering your health and granting you both the clarity and rupture defences" -- only
  --   "below half of your maximum health", and only "every three minutes".
  --
  -- THE COMMAND WAS WRONG UNTIL v4.7.360. This sent `enact roth` -- "Roth" is the MNEMOSYNE BOON's
  -- name, not the ability's -- so the heal never fired in any release; the package's own alias
  -- (emulation/007_Wrath) always sent `enact wrath`. Every test asserted `enact roth`, so every
  -- test agreed with the bug. The variable names (psionRothAt, rothFired) keep the old word.
  --
  -- ROTH, the combo boon (Razor Clarity + Bloodletter's Fury): "Your emulation wrath ability now
  -- has a cooldown of 30 seconds, and only requires you to be under 75% of your maximum health."
  -- With it, wrath is a 30s heal-plus-both-defences, not a 3-minute emergency.
  --
  -- THE LOCKOUTS ARE THE USER'S (v4.7.361): "below 50 percent health we should be using enact
  -- wrath (Normally). Put the cooldown for this probably at 2 minutes" -- and with Roth, "below 75
  -- percent health ... on a 30 second cooldown". (v4.7.360 had 185s / 35s: the AB's three minutes
  -- and the boon's 30s, each plus a 5s margin.) They count from the first try. Until v4.7.809 a round that
  -- was replaced before it fired lost the heal for that long; now pieceDue replays it for at most 4 s, until our
  -- equilibrium falls or health is back over the line (no wrath line is captured to end it on).
  ataxiaTemp.psionRothAt = ataxiaTemp.psionRothAt or 0
  local nowT = (getEpoch and getEpoch()) or os.time()
  local rothFired = false
  -- WHILE AN ESCAPE OWNS THE EQUILIBRIUM (ataxiaBasher_classRiderHeld, basher/001) none of the
  -- equilibrium riders below goes -- wrath, transcend, the emulation keepers, upheaval -- and the weave
  -- goes alone with the step out that rides it. The foresight and the free shatter above spend no
  -- equilibrium and are not held.
  local eqHeld = riderHeld("enact wrath", "psi transcend", "emulation keeper", "upheaval")
  local wrathBelow = ataxiaBasher_towerBoon(psionRoth) and 75 or 50
  local wrathLockout = ataxiaBasher_towerBoon(psionRoth) and 30 or 120
  -- The health the safeties read: the estimate while recklessness hides it (basher/018, 2026-12-04).
  local wrathHp = (ataxiaBasher_safeHpp and ataxiaBasher_safeHpp("health")) or tonumber(ataxia.vitals.hpp) or 100
  if not eqHeld and wrathHp < wrathBelow then
    rothFired, ataxiaTemp.psionRothAt = pieceDue("wrath", ataxiaTemp.psionRothAt, wrathLockout, "eq")
  end
  if eqHeld then
    -- held: the skips are recorded above
  elseif rothFired then
    command = command.."enact wrath"..sp
    if riders then riders[#riders + 1] = "enact wrath" end
  elseif W then
    W.skip("enact wrath", "%s", wrathHp >= wrathBelow
      and ("health " .. tostring(wrathHp) .. "% is not under " .. wrathBelow .. "%")
      or ("the " .. wrathLockout .. " s lockout: " .. string.format("%.0f", wrathLockout - (nowT - (tonumber(ataxiaTemp.psionRothAt) or 0))) .. " s left"))
  end
  -- ONE EQUILIBRIUM ACTION PER ROUND (v4.7.351, deep review). Roth, psi transcend and the two
  -- emulation keepers all spend EQUILIBRIUM, and a queued chain runs back to back -- so a second
  -- one in the same round is refused while its hold is stamped as if it went. Priority: roth
  -- (the emergency heal), then transcend (the shatter loop needs it), then the boon keepers.
  local eqSpent = rothFired or eqHeld
  -- Transcendence keeper: the shatter loop assumes PSI TRANSCEND is active, but
  -- nothing ever re-upped it after a drop/death. The psitranscend defence is
  -- GMCP-tracked; re-up on eq (rides the swing) with a 10s attempt-hold -- a TIMESTAMP
  -- since v4.7.351, for the same reason as psionKeep's: a lost timer wedged it off.
  local transcend = false
  if not eqSpent and not (ataxia.defences and ataxia.defences.psitranscend) then
    transcend, ataxiaTemp.psionTranscendAt = pieceDue("transcend", ataxiaTemp.psionTranscendAt, 10, "eq") -- (v4.7.809)
  end
  if transcend then
    eqSpent = true
    command = command.."psi transcend"..sp
    if riders then riders[#riders + 1] = "psi transcend" end
  elseif W and not eqHeld then
    W.skip("psi transcend", "%s", eqSpent and "wrath took the round's equilibrium"
      or (ataxia.defences and ataxia.defences.psitranscend) and "the psitranscend defence is up"
      or "an attempt was made less than 10 s ago")
  end
  -- Boon-gated emulation keepers (v4.7.349). With the other equilibrium riders and BEFORE the
  -- shielded branch on purpose: raising a defence is not an attack, and a shield on the denizen
  -- has nothing to do with whether our own clarity is up. They wait whenever roth or transcend
  -- took this round's equilibrium -- and roth hands us both of them free anyway.
  -- ...and a keeper that went DOES spend it (v4.7.352, when a paid shatter followed). Nothing
  -- below reads eqSpent since v4.7.356 dropped that shatter -- but anything added later that
  -- spends equilibrium must, or it collides with the keeper the way v4.7.351 fixed.
  local keep = ataxiaBasher_psionEmulationKeepers(sp, eqSpent)
  if keep ~= "" then eqSpent = true end
  if riders and keep ~= "" then riders[#riders + 1] = "emulation keeper" end
  command = command..keep

  if ataxiaBasher.shielded then
    -- Review fix: this branch could build an EMPTY command (no cleave fallback
    -- without rageraze) or DOUBLE-break (pulverise + cleave, wasting the balance).
    -- Pulverise breaks on RAGE -- no balance -- so pair it with the damage weave in
    -- the same round; otherwise cleave (balance) is the always-available breaker.
    if ataxiaBasher.rageraze and (tonumber(ataxia.vitals.rage) or 0) >= 17 and not ataxiaBasher_brBlocked() then
      if W then W.pick("pulverise", "a denizen shield is up, rageraze is on and rage %s is 17 or more: pulverise breaks it, the weave follows; riders: %s", ataxia.vitals.rage, riderList(riders)) end
      command = command.."weave pulverise "..target..sp..weave
    else
      if W then
        W.skip("pulverise", "%s", ataxiaBasher.rageraze and ("rage " .. tostring(ataxia.vitals.rage) .. " is under 17, or we are indifferent") or "the rageraze setting is off")
        W.pick("cleave", "a denizen shield is up: cleave is the always-available breaker; riders: %s", riderList(riders))
      end
      command = command.."weave cleave "..target
    end
    return command
  end

  -- Battlerage only from here down -- every remaining branch sends it, so the pick's
  -- cooldown stamp can no longer burn unsent.
  local brage = ataxiaBasher_brCommit(ataxiaBasher_psionBattlerage(sp))
  if W then
    W.skip("pulverise", "no denizen shield up")
    W.skip("cleave", "no denizen shield up")
    if brage ~= "" then riders[#riders + 1] = "battlerage" end
  end

  -- NO PAID SHATTER (v4.7.356, user: "you keep using Psi shatter when we should be using
  -- weavings. Therefore, we should only use PSI Shatter when at 100 transcendence!"). The free one
  -- at full transcendence went at the front of the chain above; that is the only shatter. See
  -- psionTranscendSpend for why the paid one cost more than it earned.

  -- EARTHQUAKE (v4.7.357): the room-wide upheaval on the equilibrium no other rider took (the weave
  -- waits for it: NOT FREE, v4.7.553). Rides a
  -- secondskin round too (secondskin spends balance).
  local quake = ataxiaBasher_psionUpheaval(sp, eqSpent)
  if quake ~= "" then eqSpent = true end
  if riders and quake ~= "" then riders[#riders + 1] = "upheaval" end
  command = command..quake

  -- Secondskin keeper: resistance to ALL damage types; it drops rarely, so spending
  -- one round's balance re-weaving it (3.00s bal -- it REPLACES the swing) is cheap
  -- insurance. Skipped on shielded rounds above (break the shield first). A free shatter at the
  -- front of the chain still rides: secondskin spends BALANCE.
  local skin = false
  if not (ataxia.defences and ataxia.defences.secondskin) then
    skin, ataxiaTemp.psionSecondskinAt = pieceDue("secondskin", ataxiaTemp.psionSecondskinAt, 10, "bal") -- (v4.7.809)
  end
  if skin then
    local ago = nowT - ataxiaTemp.psionSecondskinAt
    if W then W.pick("secondskin", "the secondskin defence is down, %s: it replaces the swing; riders: %s",
      ago > 0 and string.format("sent again, first tried %.1f s ago", ago) or "no attempt in the last 10 s", riderList(riders)) end
    return command..brage.."weave secondskin"
  end

  if W then
    W.skip("secondskin", "%s", (ataxia.defences and ataxia.defences.secondskin) and "the secondskin defence is up"
      or "an attempt was made less than 10 s ago")
    W.pick("weave", "%s: the default swing; riders: %s", ataxiaBasher_towerBoon(psionPanoply) and "weave flurry (Panoply)" or "weave deathblow", riderList(riders))
  end
  command = command..brage..weave
  return command
end

function ataxiaBasher_priestBashing()
	local command, sp = "", ataxia.settings.separator
	local brage = ataxiaBasher_assembleBattlerage()
	local raze = ataxiaBasher.battlerage.Priest.raze
	local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
	if W then W.useLadder("basher.Priest", { "raze (rage)", "smite (shield)", "smite" }) end
	
	if ataxiaBasher.shielded then
		if ataxiaBasher.rageraze and ataxia.vitals.rage >= 17 and not ataxiaBasher_brBlocked() then
			if W then W.pick("raze (rage)", "a denizen shield is up, rageraze is on and rage %s is 17 or more", ataxia.vitals.rage) end
			command = raze..sp.."smite "..target
		else
			if W then
			  W.skip("raze (rage)", "%s", ataxiaBasher.rageraze and ("rage " .. tostring(ataxia.vitals.rage) .. " is under 17, or we are indifferent") or "the rageraze setting is off")
			  W.pick("smite (shield)", "a denizen shield is up: smite strips it")
			end
			command = "smite "..target
		end
	else
		if W then W.skip("raze (rage)", "no denizen shield up"); W.skip("smite (shield)", "no denizen shield up"); W.pick("smite", "the default hit: no denizen shield up") end
		command = brage..sp.."smite "..target
	end
	-- ANGEL POWER costs 2.75 s of equilibrium (kb/classes/priest.md, WIKI) behind the smite, and so
	-- before the step out that rides the round: not while an escape owns the equilibrium
	-- (ataxiaBasher_classRiderHeld).
	if empathyTick and empathyTick >= 2 and not riderHeld("angel power") then
		command = command..sp.."angel power"
	end   
	return command 
end

function ataxiaBasher_knightBashing()
	local command, sp = "", ataxia.settings.separator
	local raze, bash, spec = "", "", ataxia.vitals.knight
	local brage = ataxiaBasher_assembleBattlerage()
	local braze = ataxiaBasher.battlerage[ataxiaTemp.class].raze
	local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
	if W then W.useLadder("basher.Knight", { "raze (rage)", "raze", "arc", "bash" }) end
	if W and not ataxiaBasher.shielded then W.skip("raze (rage)", "no denizen shield up"); W.skip("raze", "no denizen shield up") end

	if spec == "Dual Cutting" then
		raze = "razeslash "..target
		bash = "dsl "..target
	elseif spec == "Two Handed" then
		-- SPEED rides at the END of the weaponmastery attack (the game, 2026-12-07: "Battlefury speed/precision
		-- can now be added inline at the end of a weaponmastery attack"); no separate BATTLEFURY FOCUS.
		raze = (ataxiaBasher_twoHandRaze and ataxiaBasher_twoHandRaze(target, "carve") or "carve "..target).." speed"
		bash = "slaughter "..target.." speed"
	elseif spec == "Dual Blunt" then
		raze = "fracture "..target
		bash = "doublewhirl "..target
	else
		raze = "combination "..target.." raze smash"
		bash = "combination "..target.." slice smash"
	end

	if ataxiaBasher.shielded then
		if ataxiaBasher.rageraze and ataxia.vitals.rage >= 17 and not ataxiaBasher_brBlocked() then
			if W then W.pick("raze (rage)", "a denizen shield is up, rageraze is on and rage %s is 17 or more", ataxia.vitals.rage) end
			command = braze..sp..bash
		else
			if W then
			  W.skip("raze (rage)", "%s", ataxiaBasher.rageraze and ("rage " .. tostring(ataxia.vitals.rage) .. " is under 17, or we are indifferent") or "the rageraze setting is off")
			  W.pick("raze", "a denizen shield is up: the spec's raze strips it")
			end
			command = raze..sp..brage
		end
	else
		-- ARC (Indiscriminate boon): this is the generic knight path -- Unnamable today, and
		-- whatever else routes here later. Weaponmastery is shared, so the boon is too.
		local arc = ataxiaBasher_knightArc()
		if W then
		  if arc ~= "" then W.pick("arc", "Indiscriminate: the arc hits every denizen here")
		  else W.pick("bash", "the %s swing: no shield and no arc", tostring(spec)) end
		end
		command = brage..sp..((arc ~= "") and arc or bash)
	end

	-- Fury of Ages for the Unnamable too (stage 2 of the boon use): see ataxiaBasher_paladinBashing.
	local fury = riderHeld("fury") and "" or ataxiaBasher_infFury(sp)
	return fury .. command
end

-- Hammer and Nail (Mnemosyne boon, Runewarden): "While a sowulu rune is present, your
-- attacks will cause damage to another random denizen in the location." So the rune turns
-- every ordinary swing into a two-target hit -- worth laying BEFORE we start attacking,
-- and only worth it with something else in the room to splash onto.
--
-- ONCE PER ROOM, gated on the room number exactly like Tyranny: the rune sits on this
-- room's ground, so a new room needs its own; a room of this ripple keeps it (v4.7.821). It goes ahead
-- of the swing and costs 0.6 s of balance (OURS, 2026-12-21). The nails fire for the Avatar's CLAW too, and for each denizen
-- that FRENZY hits (the same record): 184 nails, about 7,800 damage each with the criticals.
-- URUZ ON THE GROUND -- health regeneration, laid FIRST in a crowded room (v4.7.248).
--
-- User, 2026-08-11: "in rooms of 3 or more denizens, the first thing we should do is sketch
-- uruz on ground for healing of health", "when in runewarden".
--
-- Runewarden-only because RUNELORE is: the helper is called from ataxiaBasher_runewardenBashing
-- and nowhere else. Corroborated inside this package -- the rune identification tables
-- (triggers 738/740, totem/001) already map uruz to "hp regen" from its totem description
-- ("like a lightning bolt"), which is independent confirmation of what the rune does.
--
-- THREE DIFFERENCES FROM ITS SIBLING ataxiaBasher_rwSowulu, all deliberate:
--
--   1. NOT boon-gated. Sowulu's splash only exists while Hammer and Nail is held; uruz
--      regeneration is base Runelore and always available.
--
--   2. NOT shield-gated. Sowulu skips a shielded round because splash damage is pointless
--      while we are still breaking a shield -- that reasoning does not transfer. Uruz heals
--      US, so its value has nothing to do with the target's shield, and "the first thing we
--      should do" means the first round, not the first round after the shield falls. A
--      crowded room where the opener is a raze is precisely the one we most need to be
--      healing through.
--
--   3. Threshold 3, not 2 (`ataxiaBasher.uruzAt`) -- the user's number. Tunable rather than
--      clamped: unlike bisect's floor-of-2 (where at one denizen there is literally nothing
--      to splash to) there is no count at which regeneration becomes *wrong*, only counts at
--      which it is not worth the round. So this is a default, not a rule.
--
-- ONCE PER ROOM and ripple, exactly like sowulu (since v4.7.821 a room that we come back to keeps its runes).
-- A SKETCH COUNTS WHEN THE GAME SAYS IT BEGAN (2026-12-21). Both runes marked the room as done when the round was built, and the next
-- round's `queue addclearfull` could delete the sketch first: that day 47 sowulu sketches were sent and 27 began (OURS). So
-- the sketch goes with each round until "You begin sketching a sowulu rune on the ground." (trigger mnemosyne/157). With
-- no line after RUNE_ASK s and four rounds the game refuses it (no ink) or stuns wipe it: given up for RUNE_REST s. A pause of
-- RUNE_GAP s between two asks (a denizen's shield, a hold) starts the count again.
-- MEASURED (OURS): balance 0.6 s for sowulu, 1.5 s for uruz. The older words "free queue, costs no balance" were wrong.
local RUNE_ASK, RUNE_GAP = 6, 3
-- THE RUNES OF EACH ROOM (v4.7.821). TRUESKETCH: "three separate earth magics within the same space" (ABADMIN 1154), so three at most.
-- They lie until the ripple ends: seen again up to 405 s later, never gone within a ripple (OURS, four records of 2026-12-21 and 22). So a
-- room that we come back to is not sketched again. Outside the tower how long they last is not known: only the room we stand in counts.
local RUNE_MOST = 3
local RUNE_LOOK = { ["like a lightning bolt"] = "uruz", ["like a rising sun"] = "dagaz", ["that looks like a nail"] = "sowulu",
	["resembling a horse"] = "raido" }
local RUNE_REST = 60 -- s: a rune that never began is asked for again after this (ASSUMED): stuns wiped the asks, the room did not refuse it
local LONG_FIGHT, LONG_LEFT, LONG_GAP = 10, 40, 5 -- s in this room, % of the target's health left, s with no round that end the fight
local LONG_HURT = 80 -- %: uruz goes in such a fight only at this health or less (staysHere)
local function runeHere() return (gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num) or "unknown" end
local function runeKey(room)
	local M = ataxia and ataxia.mnemosyne
	if ataxiaBasher.inMnemosyne then return "ripple:" .. tostring(M and M.map and M.map._ripple) end
	return "outside:" .. tostring(room)
end
local function runeRoom()
	ataxiaTemp = ataxiaTemp or {}
	local room = runeHere()
	local key = runeKey(room)
	local g = ataxiaTemp.rwRunes
	if type(g) ~= "table" or g.key ~= key then g = { key = key, rooms = {} }; ataxiaTemp.rwRunes = g end
	g.rooms[room] = g.rooms[room] or { lies = {}, off = {} }
	return g.rooms[room], room
end
-- The game's line "You begin sketching an uruz rune on the ground." (trigger mnemosyne/157).
function ataxiaBasher_groundRuneBegun(rune)
	runeRoom().lies[rune] = true
	if ataxiaTemp.rwRuneAsk then ataxiaTemp.rwRuneAsk[rune] = nil end
end
-- "There is no need to duplicate runes." comes right behind the queue's run line of the sketch, and takes no balance (OURS, three times on
-- 2026-12-22): that rune lies here. Both lines: trigger mnemosyne/157.
function ataxiaBasher_groundRuneRan(rune) ataxiaTemp = ataxiaTemp or {}; ataxiaTemp.rwRuneRan = { rune = tostring(rune):lower(), at = getEpoch() } end
function ataxiaBasher_groundRuneDuplicate()
	local r = ataxiaTemp and ataxiaTemp.rwRuneRan
	if not r or getEpoch() - r.at > 1 then return false end
	ataxiaBasher_groundRuneBegun(r.rune)
	return true
end
-- "Upon shimmering sands. (indoors)" is the title line of gmcp's "Upon shimmering sands (indoors)".
local function roomTitle(s)
	return (tostring(s or ""):lower():gsub("^flying above ", ""):gsub("%s*%b()%s*$", ""):gsub("[%.%s]+$", ""))
end
-- The room's own row names the runes that lie here, whoever laid them (trigger mnemosyne/164). `title` is the line above the row.
-- Not the row of a room we only glance at (the mark lives 3 s, as in MAP.onExitsLine), and ONLY UNDER THE NAME OF THE ROOM THAT GMCP SAYS WE
-- ARE IN: two steps in one packet (a hit and run's in, hit, out) print the first room's row when GMCP is already at the second (OURS,
-- 2026-12-22 15:45:53: the swarm room's uruz was noted for the room next door). A row that counts replaces what we knew.
-- A rune we miss costs no balance for uruz (the duplicate answer above), and 0.5 s for a second sowulu; a rune we invent leaves the room
-- without one. KNOWN LIMIT: two neighbours with one name in one packet (seen once, 2026-12-22 16:15:22, no rune there).
function ataxiaBasher_groundRunesSeen(text, title)
	local M = ataxia and ataxia.mnemosyne
	local g = M and M.map and M.map._glanceSkip
	if g and getEpoch() - (type(g) == "table" and tonumber(g.at) or 0) <= 3 then return false end
	local name = roomTitle(gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.name)
	if name == "" or roomTitle(title) ~= name then return false end
	local r = runeRoom()
	r.lies = {}
	for look in tostring(text or ""):gmatch("A rune (.-) has been sketched into the ground here%.") do r.lies[RUNE_LOOK[look] or look] = true end
	return true
end
-- The runes of this room, by name, sorted (the Room window, mnemosyne/031). A PURE READ: runeRoom() starts a new record when the key changes,
-- and a window draws at moments when a guessed leave has the tower flag down for a second: the ripple's runes would be forgotten.
function ataxiaBasher_groundRunesHere()
	local out, room, g = {}, runeHere(), ataxiaTemp and ataxiaTemp.rwRunes
	local r = type(g) == "table" and g.key == runeKey(room) and g.rooms[room]
	for rune in pairs(r and r.lies or {}) do out[#out + 1] = rune end
	table.sort(out)
	return out
end
-- Is there a place for this rune here? true, or false and why.
function ataxiaBasher_groundRuneFree(rune)
	local r = runeRoom()
	if r.lies[rune] then return false, "already sketched in this room" end
	if r.off[rune] and getEpoch() - r.off[rune] < RUNE_REST then return false, string.format("asked for %s s and the sketch never began: given up for %s s", RUNE_ASK, RUNE_REST) end
	local n = 0
	for _ in pairs(r.lies) do n = n + 1 end
	if n >= RUNE_MOST then return false, "three runes lie here: no place for a fourth" end
	return true
end
local function sketchGround(rune, sp)
	local free, why = ataxiaBasher_groundRuneFree(rune)
	if not free then return wStr(rune, "%s", why) end
	local r, room = runeRoom()
	ataxiaTemp.rwRuneAsk = ataxiaTemp.rwRuneAsk or {}
	local a, now = ataxiaTemp.rwRuneAsk[rune], getEpoch()
	if not a or a.room ~= room or now - (a.last or now) > RUNE_GAP then a = { room = room, at = now, n = 0 }; ataxiaTemp.rwRuneAsk[rune] = a end
	if a.n >= 4 and now - a.at > RUNE_ASK then
		r.off[rune] = now
		return wStr(rune, "asked for %s s and the sketch never began: given up for %s s", RUNE_ASK, RUNE_REST)
	end
	a.n, a.last = a.n + 1, now
	return "sketch " .. rune .. " on ground" .. sp
end

-- WHERE A RUNE FOR US PAYS IN A FIGHT (v4.7.821, user: "we should use dagaz and uruz runes for tougher situations"). URUZ heals 5.3% of our
-- full health every 6.0 s, on one clock and with no line of its own (OURS; kb/mechanics/ground-runes.md), for 1.5 s
-- of balance. So it pays where we stay or come back: three denizens and more, the room where we fight a swarm's followers, and a fight
-- that already lasts 10 s with much of the target left. Returns why, or nil and why not.
-- THE LONG FIGHT NEEDS A HURT US, for uruz (v4.7.829). In 35 such sketches with one denizen here (OURS, 2026-12-22 and 23) we had 80% health
-- or more each time: the rune healed 4.2% of our health, the 2.3 s without an attack cost 4.0%, and 17 of them never healed anything.
-- Three denizens and more keep the rule at any health (the maintainer's): 11.8% healed for 8.8%.
local function staysHere(n, rune)
	local M, now, room = ataxia.mnemosyne, getEpoch(), runeHere()
	local f = ataxiaTemp.rwFight
	if type(f) ~= "table" or f.room ~= room or now - f.last > LONG_GAP then f = { room = room, at = now }; ataxiaTemp.rwFight = f end
	f.last = now
	local line = tonumber(ataxiaBasher.uruzAt) or 3
	if n >= line then return n .. " denizens here" end
	local S = M and M.swarm
	if n > 0 and S and S.state == "funnel" and M.map and M.map.current ~= nil and M.map.current == S.funnelRoom then return "we fight the followers here" end
	local left = ataxiaBasher_infoHp and ataxiaBasher_infoHp()
	if n > 0 and now - f.at >= LONG_FIGHT and left and left >= LONG_LEFT then
		local hp = rune == "uruz" and ataxiaBasher_safeHpp and tonumber((ataxiaBasher_safeHpp("health"))) or nil
		if hp and hp > LONG_HURT then return nil, string.format("a long fight, but our health is %d%% (it heals at %d%% or less)", hp, LONG_HURT) end
		return string.format("%.0f s in this fight, and the target has %d%% left", now - f.at, left)
	end
	return nil, string.format("%s denizen(s) here, the line is %s, and it is no long fight", n, line)
end
local function denizensNow()
	local M = ataxia.mnemosyne
	return (M and M._denizenCount and M._denizenCount()) or 0
end

-- THE PRICE OF A RUNE IS THE DAMAGE WE TAKE WHILE WE SKETCH (v4.7.830, two deaths of 2026-12-23, 12:37:27 and 12:38:11). Three giant honey bees
-- brought about 18% of our health a second (OURS); uruz and dagaz went first, 1.8 s of balance each, and we fell from 100% to 29% with no
-- attack. Uruz gives 0.9% a second. At 6.5% a second its 1.8 s cost 12%, which it needs 13 s to give back; dagaz takes one affliction in 15 s.
-- The rate is the higher of what hits us now (ataxiaBasher_incomingRate) and 0.54 of what the denizens here deal by our records (ataxiaMobs.expect):
-- at the start of a fight nothing has hit us yet, and the records count every blow as a hit. WHY 0.54 (OURS, 45 uruz sketches with 3+ denizens, 7
-- records of 2026-12-21 to 23): the whole sum stopped 31 of them, 15 of those had paid; 0.54 of it stops 12, and the bees are still among them.
-- Lines, ASSUMED: ataxiaBasher.uruzRate 6.5, ataxiaBasher.dagazRate 3. Returns % of our full health per second; 0 when neither is known.
-- `share` 1 = the whole sum: BISECT asks so, because its short swing costs next to nothing (two bees: 9.2% whole, 5.0% at 0.54).
local MODEL_SHARE = 0.54
function ataxiaBasher_roomRatePct(share)
	local v = (ataxia and ataxia.vitals) or {}
	local max = tonumber(v.maxhp) or 0
	if max <= 0 then return 0 end
	local rate, sum = ataxiaBasher_incomingRate and tonumber((ataxiaBasher_incomingRate())) or 0, 0
	local S = ataxia.mnemosyne and ataxia.mnemosyne.swarm
	if S and S._kindsHere and ataxiaMobs and ataxiaMobs.expect then
		for _, name in ipairs(S._kindsHere()) do
			local e = ataxiaMobs.expect(name)
			if e and tonumber(e.blow) and (tonumber(e.every) or 0) > 0 then sum = sum + e.blow / e.every end
		end
	end
	return math.max(rate, sum * (share or MODEL_SHARE)) * 100 / max
end
local function runeTooDear(line)
	if ataxiaBasher_isDamageRateExtreme and ataxiaBasher_isDamageRateExtreme() then return "we are dying fast: an attack or a way out, no rune" end
	local pct = ataxiaBasher_roomRatePct()
	if pct > line then return string.format("this room deals about %.1f%% of our health a second, over %.1f%%: the rune cannot pay for its 1.8 s", pct, line) end
end

function ataxiaBasher_rwUruz(sp)
	ataxiaTemp = ataxiaTemp or {}
	local stays, why = staysHere(denizensNow(), "uruz")
	if not stays then return wStr("uruz", "%s", why) end
	local dear = runeTooDear(tonumber(ataxiaBasher.uruzRate) or 6.5)
	if dear then return wStr("uruz", "%s", dear) end
	return sketchGround("uruz", sp)
end

-- DAGAZ takes one random affliction from us about every 15.05 s (kb/mechanics/ground-runes.md). In a fight it costs an attack, so only when three
-- of them are on us and uruz already lies here (or cannot); the free moments lay it earlier (mnemosyne/024 U.RULES["Dagaz rune"]).
function ataxiaBasher_rwDagaz(sp)
	ataxiaTemp = ataxiaTemp or {}
	local stays, why = staysHere(denizensNow())
	if not stays then return wStr("dagaz", "%s", why) end
	if staysHere(denizensNow(), "uruz") and ataxiaBasher_groundRuneFree("uruz") then return wStr("dagaz", "uruz goes first") end
	local n = ataxia_randomCurableCount and tonumber((ataxia_randomCurableCount())) or 0
	local line = tonumber(ataxiaBasher.dagazAt) or 3
	if n < line then return wStr("dagaz", "%s affliction(s) that a random cure takes, the line is %s", n, line) end
	local dear = runeTooDear(tonumber(ataxiaBasher.dagazRate) or 3)
	if dear then return wStr("dagaz", "%s", dear) end
	return sketchGround("dagaz", sp)
end

function ataxiaBasher_rwSowulu(sp)
	if not ataxiaBasher_towerBoon(mnemHammerAndNail) then return wStr("sowulu", ataxiaBasher_boonWhy(mnemHammerAndNail, "no Hammer and Nail boon")) end
	if ataxiaBasher.shielded then return wStr("sowulu", "a denizen shield is up: break it first") end -- break the shield first
	local M = ataxia.mnemosyne
	local n = (M and M._denizenCount and M._denizenCount()) or 0
	if n < (tonumber(ataxiaBasher.sowuluAt) or 2) then return wStr("sowulu", "%s denizen(s) here, the line is %s", n, tonumber(ataxiaBasher.sowuluAt) or 2) end
	local areaHeld, areaWhy = false, nil
	if ataxiaBasher_areaHeld then areaHeld, areaWhy = ataxiaBasher_areaHeld() end
	if areaHeld then return wStr("sowulu", "the nails hit the others too: %s", areaWhy) end
	return sketchGround("sowulu", sp)
end

-- Runewarden OWNS its battlerage (the Psion/Golden Dragon pattern).
--
-- CORRECTION (v4.7.164): this was NOT the missing-fire-line bug. Runewarden's lines DO
-- exist and DO set the shared timers -- collide at 330:47 ("You charge at <t>, slamming
-- into him and throwing him back.") and onslaught at 331:47 ("You unleash a ferocious
-- onslaught on <t>...") -- their trigger bodies are class-AGNOSTIC. The v4.7.163 claim
-- that onslaught could never fire was wrong; it came from grepping those files for the
-- word "Runewarden", which only appears in class-gated blocks.
--
-- What was genuinely broken, and what this rotation buys:
--   * BULWARK sat behind `validTargets() >= 2` in standardBattlerage, so the class's
--     headline mitigation was skipped in every single-mob fight. It is Self-targeted --
--     mob count is irrelevant.
--   * ETCH was not wired AT ALL (the config only has small/large/raze/special), so its
--     aeon/stun bonus damage was never taken.
--   * Real AB cooldowns instead of the shared 17s/24s trigger timers, plus the rage
--     floor, the in-flight pick replay, and owned culling.
--
-- AB values (all "Works on/against: Denizens" except Bulwark, which is Self):
--   Bulwark  28r / 45s cd -- negates 25% of ALL damage for 15s   <- the 15s is the
--            DURATION, not the cooldown; 45s is as often as it can be held.
--   Etch     25r / 23s -- ETCH RUNE AT <t>. The game's record (ABADMIN 2278,
--            kb/raw/abadmin/attainment_etch_2278.txt): "Uses denizen afflictions: Aeon or
--            Stun", and the rune does damage, "doing extra damage if the target is unable to
--            dodge the attack because of aeon or stun". So aeon or stun adds damage; etch
--            does not need one. With one on the denizen it fires in its turn. Without one
--            it is a LAST RESORT (2026-11-13): only when nothing else fired, and only from
--            rage above the dearest other ability's cost, so it never delays onslaught.
--            Before 2026-11-13 it never fired without the affliction, so solo etch was
--            never sent. Whether etch takes the aeon or stun away is not known.
--   Onslaught 36r / 23s -- big damage.
--   Collide   14r / 16s -- filler.
local RW_BR = {
  -- `control` is a slight stretch here and deliberately so: Runewarden has NO battlerage
  -- that slows a DENIZEN (etch only does more damage to a mob with aeon or stun, onslaught
  -- and collide are pure damage; kb/classes/battlerage.md). Bulwark is the nearest
  -- equivalent -- negate 25% of ALL damage for 15s -- and against a control-first mob that mitigation must not be
  -- displaced by the Rage-Fuelled "spend the dearest first" rule, which would otherwise
  -- pick onslaught (36r) over it.
  { key = "bulwark",   cmd = "bulwark",       rage = 28, cd = 45, noTarget = true, slows = true },
  { key = "etch",      cmd = "etch rune at",  rage = 25, cd = 23, needsAff = { "aeon", "stun" },
    lastResort = true },
  { key = "onslaught", cmd = "onslaught",     rage = 36, cd = 23 },
  { key = "collide",   cmd = "collide",       rage = 14, cd = 16 },
}
-- The classes that own their battlerage: their rows and the table of their stamps, for ataxiaBasher_refreshHit (basher/001).
ataxiaBasher_brRows = {
  Runewarden = { at = "rwBrAt", rows = RW_BR }, Psion = { at = "psionBrAt", rows = PSION_BR },
  Depthswalker = { at = "dwBrAt", rows = DW_BR }, ["Golden Dragon"] = { at = "gdragonBrAt", rows = GDRAGON_BR },
}

-- Fire-line confirmation (trigger 332 already matches the bulwark line for Runewarden):
-- restart the cooldown from the LANDED moment and release the in-flight hold.
function ataxiaBasher_rwConfirm(key)
  local nowT = (getEpoch and getEpoch()) or os.time()
  ataxiaTemp.rwBrAt = ataxiaTemp.rwBrAt or {}
  ataxiaTemp.rwBrAt[key] = nowT
  local pend = ataxiaTemp.rwBrPending
  if pend and pend.verb == key then ataxiaTemp.rwBrPending = nil end
end

function ataxiaBasher_rwBattlerage(sp)
  local rage = tonumber(ataxia.vitals.rage) or 0
  if ataxiaBasher_brHold("rwBrPending", "rwBrAt") then return wStr("battlerage", "indifference: no battlerage works while it stands") end
  if ataxiaBasher.rageConserveThreshold then
    local mobhp = ataxiaBasher_infoHp() or 100
    if mobhp > 0 and mobhp <= ataxiaBasher.rageConserveThreshold then
      ataxiaTemp.rwBrPending = nil
      return wStr("battlerage", "the target is at %s%%, under the rage-conserve line %s%%", mobhp, ataxiaBasher.rageConserveThreshold)
    end
  end
  local nowT = (getEpoch and getEpoch()) or os.time()
  -- In-flight pick replay: the basher rebuilds this command every prompt while balance is
  -- down and each rebuild's addclearfull wipes the queued line, so a pick is held ~one
  -- balance round and replayed verbatim (see the v4.7.129 lesson).
  ataxiaBasher_reapHoldCheck("rwBrPending")
  local pend = ataxiaTemp.rwBrPending
  if pend and pend.cmd and (nowT - (tonumber(pend.at) or 0)) < 3 then return pend.cmd end
  ataxiaTemp.rwBrPending = nil
  if getEpoch and getEpoch() < (ataxiaTemp.brGlobalReadyAt or 0) then return wStr("battlerage", "the shared 1 s battlerage cooldown: %.1f s left", (ataxiaTemp.brGlobalReadyAt or 0) - getEpoch()) end

  if ataxiaBasher.cullingBlade and not ataxiaTemp.bladeCooldown and ataxiaBasher_cullAfford(rage, 36)
     and gmcp.Room.Info.area ~= "the Fathomless Expanse of the World Tree" then
    ataxiaBasher_brSent()
    ataxiaTemp.rwBrPending = { verb = "reap", cmd = "reap "..target..sp, at = nowT, target = target, free = rage < 36 }
    return ataxiaTemp.rwBrPending.cmd
  end

  -- BULWARK BELOW THE RAGE FLOOR WHEN DYING (2026-12-07, ripple 26 death): at 33 rage with a
  -- floor above 5, Bulwark (28) was refused for 2.2 s while two Death Knights did 5,145 to our
  -- 5,145 health; 25% less would have left about 1,286. The floor keeps a damage bonus; it is
  -- not worth the character. So while the swarm says DYING FAST, or health is at or under its
  -- escape line (basher/001 ataxiaBasher_dyingNow), Bulwark pays only its own cost. Every other ability keeps the floor.
  local dying = ataxiaBasher_dyingNow()
  ataxiaTemp.rwBrAt = ataxiaTemp.rwBrAt or {}
  for _, ab in ipairs(brPickOrder(RW_BR)) do
    local ready = (nowT - (tonumber(ataxiaTemp.rwBrAt[ab.key]) or 0)) >= ab.cd
    local gated = false
    if ab.needsAff then
      local got = false
      for _, aff in ipairs(ab.needsAff) do
        if ataxiaBasher_dsHasAff and ataxiaBasher_dsHasAff(target, aff) then got = true end
      end
      if not got then gated = true end
    end
    local afford = ataxiaBasher_rageAfford(rage, ab.rage)
                   or (dying and ab.key == "bulwark" and rage >= ab.rage)
    if ready and not gated and afford then
      local cmd = ab.cmd..(ab.noTarget and "" or (" "..target))..sp
      ataxiaTemp.rwBrAt[ab.key] = nowT
      ataxiaTemp.rwBrPending = { verb = ab.key, cmd = cmd, at = nowT }
      ataxiaBasher_brSent()
      return cmd
    end
  end
  -- The last resort: an ability whose affliction only adds damage (etch, above) fires
  -- without it when nothing else did. It spends only the rage above the dearest other
  -- ability's cost, so a held onslaught can still pay when it comes back. A Rage-Fuelled
  -- charge is kept for an ability that is worth more.
  if ataxiaBasher_brFree and ataxiaBasher_brFree() then return wStr("battlerage", "a rage-fuelled charge is banked: no last-resort ability") end
  for _, ab in ipairs(RW_BR) do
    if ab.lastResort and (nowT - (tonumber(ataxiaTemp.rwBrAt[ab.key]) or 0)) >= ab.cd then
      local reserve = 0
      for _, other in ipairs(RW_BR) do
        if other ~= ab then reserve = math.max(reserve, tonumber(other.rage) or 0) end
      end
      if ataxiaBasher_rageAfford(rage, ab.rage + reserve) then
        local cmd = ab.cmd.." "..target..sp
        ataxiaTemp.rwBrAt[ab.key] = nowT
        ataxiaTemp.rwBrPending = { verb = ab.key, cmd = cmd, at = nowT }
        ataxiaBasher_brSent()
        return cmd
      end
    end
  end
  return wStr("battlerage", "no ability is ready, ungated and affordable at %s rage", rage)
end

-- THUNDERCLAP (Mnemosyne boon, v4.7.181): "Your bisect ability now strikes a third time,
-- dealing bonus electric damage to ALL denizens in your location." That turns a
-- single-target finisher into a room hit, so the boon makes BISECT a crowd swing.
--
-- Economics. The two swings are not comparable per-hit, because BISECT HITS MULTIPLE AND
-- COMBINATION HITS ONE. Over a 4s window:
--     combination -> 2 swings, both on ONE mob
--     bisect      -> 1 empowered strike on the target, PLUS electric on EVERY denizen
-- So the trade is "twice the balance for room-wide coverage". At 1 denizen there is nothing
-- to splash to and the extra 2s buys nothing, which is the ONLY case the gate exists to
-- exclude. From 2 upward bisect is already covering ground combination cannot reach, and
-- the advantage widens with every additional mob -- and in the tower the objective is
-- CLEARING THE ROOM, not killing one thing fastest, which is exactly the situation spread
-- damage wins. Same shape as the Infernal Arc gate (4.75s vs ~2s dsl, also 2+).
--
-- `ataxiaBasher.bisectAt` tunes it UPWARD only -- the floor of 2 is enforced below.
-- (An earlier comment framed this as "gated on the balance cost, not on it being AoE".
-- That was backwards: it is gated on the AoE, and the balance cost only sets WHERE the
-- crossover falls. Corrected 2026-07-31 -- user's point that bisect hits multiple.)
--
-- It REPLACES the swing rather than riding alongside it: both spend balance.
--
-- STORMCLEAVER (v4.7.246) turns on the OTHER half of this ability. AB Bisect 3107:
--
--   ** If your target is an ADVENTURER and at 20% of their health or lower when the cutting
--      damage would be applied, they will be slain outright instead.
--
-- That clause was always present and always worthless while bashing -- this function used to
-- carry a note saying exactly that. The boon ("Your bisect attack now executes denizens with
-- less than 20% of their maximum health") drops the "adventurer" qualifier, so there is now a
-- single-target finisher worth 4s of balance: an EXECUTE is a guaranteed instant kill, which
-- beats two combinations that merely probably finish the job -- and in the tower, where
-- incoming damage is the real constraint, guaranteed-now beats probably-soon. It also denies
-- the self-healing denizens ("...ceases tending to his wounds") any chance to climb back out.
--
-- THE TWO BISECT BOONS PULL IN OPPOSITE DIRECTIONS and are independent of each other:
--   * Thunderclap  -> swing bisect at 2+ denizens (room-wide electric)
--   * Stormcleaver -> swing bisect at ONE denizen under the execute threshold
-- so the old `if not mnemThunderclap then return nil end` head-gate had to go: it would have
-- made Stormcleaver silently inert for anyone who held it without Thunderclap.
--
-- Notes from the AB entry that deliberately do NOT appear in this logic:
--   * It bypasses rebounding and reflections but leaves them intact, so it needs no raze
--     handling and gives none. The shielded branch is untouched: a shield must still be
--     broken first -- the execute does not change that, since a shield stops the strike
--     before any damage type is applied.
--   * `BISECT <target> [venom]` takes an optional venom; unused for bashing.
--
-- PREREQUISITE: an edged runeblade with the HUGALAZ rune on the blade (the block below, v4.7.683).
-- Denizen health for the Stormcleaver execute, as a percentage, or nil when we have no
-- reading. Fully guarded: `hpperc` is "-1" when the server has told us nothing, and the
-- denizen-state mirror can be nil or negative for the same reason.
--
-- NO READING MEANS NO EXECUTE -- the opposite default from the legend deck's
-- `targetNearlyDead`, which treats a missing reading as "never block". The asymmetry is
-- deliberate: there, a wrong guess withholds a card; here, it spends 4s of balance on a
-- finisher that will not finish anything.
-- Kept as a name so the Runewarden sites and their tests read unchanged; the body moved up to
-- `ataxiaBasher_targetHpPct` when Spirit Rend needed the same read from above this point in the
-- file (v4.7.292). One implementation, two callers that disagree about what nil means.
local function bisectTargetHp()
	return ataxiaBasher_targetHpPct()
end

-- THE HUGALAZ RUNE (v4.7.683). The maintainer, in a wade, 2026-12-15: "to use bisect we have to have our weapon with hugalaz on it",
-- `sketch hugalaz on longsword`. Without it the game refuses each bisect, so the whole round is lost, every time:
--   "Valafar, a crimson-tinged hellforged longsword does not have the hugalaz rune sketched upon it."  (trigger 381)
-- ONLY THAT LINE STARTS THE WORK (v4.7.808). Until then the claim of a bisect boon did it too, "so that the first crowd does not cost a
-- refusal". OURS, 2026-12-20 08:15:51: Stormcleaver claimed, two sketches with no answer that we know, and BISECT was off for that wade and
-- the next one (1,011 rounds said "the hugalaz rune is not on the blade yet"). The rune was very likely there: RUNEBLADESLIST of the next
-- day shows it as the core of that sword, and BISECT ran that day with no sketch. A refusal costs one round; a wrong belief cost two wades.
-- After the line bisect stands down (the normal swing goes on) and ONE round is the sketch (3 s of balance,
-- 1 blue ink: kb/raw/abadmin/runelore_hugalaz_1153.txt). It is over when the game says so (trigger 382): the finish line, or
-- "There is no need to duplicate runes." The live sketch (kb/raw/live/hugalaz_bisect_2026-12-15.txt): "You begin sketching a
-- hugalaz rune on ...", 2.9 s of balance, then the finish line. A refusal that we do not know (no ink, another rune on the blade)
-- costs no balance, so each rebuilt round would be the sketch again and no swing goes: hence only HUGALAZ_TRIES times
-- HUGALAZ_WAIT s without the begin line; then we say it once and bisect is off for HUGALAZ_AGAIN s.
-- The same when the game says "the rune is there" and still refuses the bisect: the sketch went to another sword (the review).
-- OFF IS NEVER FOR GOOD (v4.7.808): after HUGALAZ_AGAIN s one bisect asks the game again. Refused: the rune is really not there, so ONE more sketch
-- (with a bisect boon held, and not when the last sketch went to another sword). No answer again: off for twice as long, HUGALAZ_MAX s at most, not
-- said twice. A belief that is not off (no sketch went, or the boon went with the wade before its answer) lets one bisect ask after a pause too.
-- It ran ("Lightning follows the path of ...", highlighting/035): the rune is there and the belief goes (ataxiaBasher_rwBisectRan).
-- State: ataxiaTemp.rwHugalaz = { on = weapon or nil, sentAt, tries, at, off, offAt, pause, againAt, wrong }; ataxiaTemp.rwHugalazDoneAt.
local HUGALAZ_WAIT, HUGALAZ_TRIES, HUGALAZ_HP, HUGALAZ_WRONG, HUGALAZ_AGAIN, HUGALAZ_MAX = 5, 2, 60, 15, 60, 240

local function hugalazBoon() return (ataxiaBasher_towerBoon(mnemThunderclap) or ataxiaBasher_towerBoon(mnemStormcleaver)) and true or false end

-- The pause is over: one bisect asks the game.
local function hugalazAsks(h)
	local from = h.off and (tonumber(h.offAt) or 0) or math.max(h.at or 0, h.sentAt or 0, h.againAt or 0)
	return getEpoch() - from >= (h.pause or HUGALAZ_AGAIN)
end

-- Is BISECT held for the rune now? `off` and its time are over: no, one bisect asks.
function ataxiaBasher_rwHugalazHolds()
	local h = ataxiaTemp and ataxiaTemp.rwHugalaz
	if not h then return false end
	return not hugalazAsks(h)
end

-- The game ran our bisect: the rune is on the blade, whatever we believed.
function ataxiaBasher_rwBisectRan()
	if not (ataxiaTemp and ataxiaTemp.rwHugalaz) then return end
	ataxiaTemp.rwHugalaz = nil
	if ataxiaEcho then ataxiaEcho("<green>The hugalaz rune is on the blade<reset> (the bisect ran): bisect is on.") end
end

-- The weapon word for the command: the wielded one of that name with its id, else its type ("longsword", as the maintainer types it).
local function hugalazWeapon(name)
	local low = type(name) == "string" and name:lower() or ""
	local word = low:find("bastard", 1, true) and "bastard" or low:match("(%a+)%s*$")
	if not word then
		local spec = ataxia.vitals and ataxia.vitals.knight
		word = spec == "Two Handed" and "bastard" or "longsword"
	end
	for id, item in pairs((ataxiaTemp and ataxiaTemp.wieldedItems) or {}) do
		local n = type(item) == "string" and item:lower() or ""
		if tonumber(id) and n ~= "" and n:find(word, 1, true) and (low == "" or low:find(n, 1, true) or n:find(low, 1, true)) then return word .. id end
	end
	return word
end

-- `name`: the weapon of the refusal.
function ataxiaBasher_rwHugalazMissing(name)
	if not (gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class == "Runewarden") then return end
	local h = ataxiaTemp.rwHugalaz
	if h and name and h.on == name then -- a burst of refusals is one
		if h.off and hugalazAsks(h) and hugalazBoon() and not h.wrong then -- the bisect that asked again was refused: one more sketch
			h.off, h.offAt, h.sentAt, h.tries, h.againAt = nil, nil, nil, HUGALAZ_TRIES - 1, getEpoch()
		elseif h.off then h.offAt = getEpoch()
		else h.at = getEpoch() end
		return
	end
	local doneAt = name and ataxiaTemp.rwHugalazDoneAt
	if doneAt and getEpoch() - doneAt < HUGALAZ_WRONG then
		ataxiaTemp.rwHugalaz = { on = name, tries = 0, at = getEpoch(), off = true, offAt = getEpoch(), wrong = true }
		if ataxiaEcho then ataxiaEcho("<red>The hugalaz rune went to another sword<reset>, not to " .. name .. ". Sketch it by hand on the right one; one bisect tries again every " .. HUGALAZ_AGAIN .. " s.") end
		return
	end
	ataxiaTemp.rwHugalaz = { on = name, tries = 0, at = getEpoch() }
	if name and ataxiaEcho then
		-- Only the boons' bisect sketches by itself (ataxiaBasher_rwHugalazRound). A fight with a player never spends 3 s on it.
		ataxiaEcho("<yellow>No hugalaz rune<reset> on the blade, and bisect needs it: " .. (hugalazBoon()
			and "one round sketches it, the normal attack goes on until then."
			or "sketch it by hand after the fight (SKETCH HUGALAZ ON LONGSWORD). Until then one bisect asks every " .. HUGALAZ_AGAIN .. " s."))
	end
end

-- "You begin sketching a hugalaz rune on ...": the game took it, so the wait starts again and it counts as no try.
function ataxiaBasher_rwHugalazBegun()
	local h = ataxiaTemp and ataxiaTemp.rwHugalaz
	if h then h.sentAt, h.tries, h.off, h.offAt = getEpoch(), 1, nil, nil end
end

function ataxiaBasher_rwHugalazDone()
	local h = ataxiaTemp and ataxiaTemp.rwHugalaz
	if not h then return end
	ataxiaTemp.rwHugalaz, ataxiaTemp.rwHugalazDoneAt = nil, getEpoch()
	if ataxiaEcho then ataxiaEcho("<green>The hugalaz rune is on the blade<reset>: bisect is on.") end
end

-- The sketch as this round, or nil. Not with a step out on the round, and not while we are low: 3 s without a hit is the price.
function ataxiaBasher_rwHugalazRound()
	local h = ataxiaTemp and ataxiaTemp.rwHugalaz
	if not h or h.off or not hugalazBoon() then return nil end -- no boon, no bisect, no rune needed
	local nowT = getEpoch()
	local since = h.sentAt and nowT - h.sentAt
	if since and since >= HUGALAZ_WAIT and h.tries >= HUGALAZ_TRIES then
		h.off, h.offAt = true, nowT
		if h.againAt then
			h.pause = math.min((h.pause or HUGALAZ_AGAIN) * 2, HUGALAZ_MAX)
			return wNil("hugalaz", "no answer to the sketch again: one bisect asks in %s s", h.pause)
		end
		if ataxiaEcho then ataxiaEcho("<red>The hugalaz sketch got no answer " .. HUGALAZ_TRIES .. " times<reset> (ink? another rune on the blade?). Sketch it by hand; one bisect asks again in " .. HUGALAZ_AGAIN .. " s, then less often (every " .. HUGALAZ_MAX .. " s at least).") end
		return nil
	end
	if ataxiaBasher_classRiderHeld and ataxiaBasher_classRiderHeld() then return wNil("hugalaz", "a step out rides the round") end
	local hpp = (ataxiaBasher_safeHpp and ataxiaBasher_safeHpp()) or tonumber(ataxia.vitals and ataxia.vitals.hpp)
	if hpp and hpp < HUGALAZ_HP then return wNil("hugalaz", "health %s%% is under %s%%", hpp, HUGALAZ_HP) end
	-- The round is built again at each prompt until it fires: that is the same try.
	if not since or since >= HUGALAZ_WAIT then h.sentAt, h.tries = nowT, h.tries + 1 end
	return "sketch hugalaz on " .. hugalazWeapon(h.on)
end

-- THE BLADE IS NOT IN OUR HAND (v4.7.787). OURS, 2026-12-21 11:52:10: the engage step sent `unwield left;unwield right;wield left ...` with both
-- arms broken. UNWIELD needs no arm, WIELD needs both: the sword was gone, and from 11:54:21 to 11:59:51 the game refused 105 BISECTs with
-- "You are not wielding your runeblade." (trigger 829). So: BISECT stands down at that line, the wield goes again when no arm is out
-- (WIELD costs no balance), and "You begin to wield ... in your left hand." (trigger 830) ends it. After BLADE_AGAIN s one BISECT asks the
-- game again, so a missed line never costs more than that.
local BLADE_GAP, BLADE_TRIES, BLADE_REST, BLADE_AGAIN = 3, 3, 30, 60

-- The wield half of a knight's hands, by class and specialisation, or nil: the one copy (genrunning/003 puts the unwields before it).
function ataxiaBasher_knightWield()
	local class = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
	local spec = ataxia and ataxia.vitals and ataxia.vitals.knight
	if not ({ Runewarden = 1, Infernal = 1, Paladin = 1, Unnamable = 1 })[class or ""] then return nil end
	local function w(name) return tostring(ataxia.getWeapon(name)) end
	-- The same word for both hands: LEVI knows no two weapons of that word (misc_scripts/022 ataxia.getWeapon). `wield right` is then always refused, and the
	-- word without a hand took the free one once in two tries (OURS). One command with the word twice filled two EMPTY hands (another player's WIELD SCIMITAR
	-- SCIMITAR, kb/raw/logs/2026-12-17_tabethys_infernal-vs-priest_loss_cbL3jC.txt:2909-2914).
	local function both(a, b)
		if a == b then return "wield " .. a .. " " .. b end
		return "wield left " .. a .. ";wield right " .. b
	end
	if spec == "Dual Cutting" then return both(w("weapon1"), w("weapon2")) end
	if spec == "Dual Blunt" then return both(w("mstar1"), w("mstar2")) end
	if spec == "Sword and Shield" then return "wield left " .. w("longsword") .. ";wield right shield" end
	if spec == "Two Handed" then
		-- A Runewarden's is always the sword: this is also the wield that puts the RUNEBLADE back (ataxiaBasher_rwBladeOut). The Infernal's is
		-- the hammer, unless `bash twohand bastard` or a character with no hammer says the sword. Not ataxiaBasher_twoHandWield: the unwields
		-- go out in the same line, and GMCP still shows the weapon in hand.
		-- A Paladin or an Unnamable (trigger pve/002 only): the slot that is set, the sword first; no round of theirs reads one.
		local mine = ataxia.settings and ataxia.settings.weapons or {}
		if class == "Paladin" or class == "Unnamable" then return "wield " .. w((mine.bastard or not mine.warhammer) and "bastard" or "warhammer") end
		local sword = class == "Runewarden" or ataxiaBasher.twoHandMode == "bastard"
			or (ataxiaBasher.twoHandMode ~= "warhammer" and ataxiaBasher_twoHandMissing and ataxiaBasher_twoHandMissing("warhammer"))
		return "wield " .. w(sword and "bastard" or "warhammer")
	end
	return nil
end

-- A BLADE IS GONE (q37): "You must be wielding two scimitars or battleaxes to use this ability." (OURS, nine times in a row) or "You have no scimitars or
-- battleaxes in your hands!" (trigger 842). Dual Cutting had no answer: each dsl was refused until the basher was switched off and on. Both hands are
-- emptied first, so no weapon stands in the wrong hand, but only for two weapons that we carry: with a word or a lost weapon in the command nothing may come back
-- into a hand that we emptied (two battleaxes, and LEVI's word is `scimitar`). WIELD needs both arms and takes no balance; off balance the game holds it, and the
-- next round's `queue addclearfull` wipes it (as in ataxiaBasher_rwBladeOut). GRIP resists the next disarm (trigger 377). Only in a bash, once in 5 s; once
-- in 30 s when LEVI cannot name two.
function ataxiaBasher_knightDisarmed()
	if not (ataxiaBasher and ataxiaBasher.enabled) or type(target) ~= "number" then return false end
	if ataxia_selfArmOut and ataxia_selfArmOut() then return false end
	if channelUp("eq") == false or channelUp("bal") == false then return false end
	ataxiaTemp = ataxiaTemp or {}
	local t = getEpoch()
	local wield = ataxiaBasher_knightWield()
	if not wield then return false end
	-- `word`: a hand of the pair has a name with no ID, also when the other one has its own.
	local word, gone = wield:match("^wield (%S+) %1$"), nil
	local a, b = wield:match("^wield left (%S+);wield right (%S+)$")
	local spec = ataxia.vitals and ataxia.vitals.knight
	if a and (spec == "Dual Cutting" or spec == "Dual Blunt") and not (a:find("%d$") and b:find("%d$")) then word = a:find("%d$") and b or a end
	for id in wield:gmatch("%S*%d") do
		if ataxia.weaponCarried and ataxia.weaponCarried(id) == false then gone = gone or id end
	end
	if ataxiaTemp.rewieldAt and t - ataxiaTemp.rewieldAt < ((word or gone) and 30 or 5) then return false end
	ataxiaTemp.rewieldAt = t
	send(((word or gone) and "" or "unwield left;unwield right;") .. wield .. ";grip", false)
	if ataxiaEcho then
		local fix = "pick up the lost one, then <cyan>levi setup weapons scan<reset> and <cyan>levi setup weapons confirm<reset>. "
			.. "Two battleaxes: <cyan>levi setup weapons set weapon1 (id)<reset>, and the same for weapon2."
		ataxiaEcho("<red>A weapon is not in your hands<reset>: " .. (word and "LEVI knows no two weapons of yours by ID: " .. fix
			or gone and "<cyan>" .. gone .. "<reset> is not in your inventory: " .. fix or "LEVI wields both again."))
	end
	return true
end

function ataxiaBasher_rwUnarmed()
	-- Only in a bash. In a fight with a player a finisher wields its own weapon (`wield bastard;bisect`), and ours would take it away.
	if not (ataxiaBasher and ataxiaBasher.enabled) or type(target) ~= "number" then return false end
	ataxiaTemp = ataxiaTemp or {}
	local u, t = ataxiaTemp.rwNoBlade, getEpoch()
	if not u and ataxiaEcho then ataxiaEcho("<red>The runeblade is not in your hand<reset>: no bisect until it is. LEVI wields it when both arms are whole.") end
	u = u or { tries = 0 }
	u.at, ataxiaTemp.rwNoBlade = t, u
	return ataxiaBasher_rwBladeOut()
end

function ataxiaBasher_rwArmed(what)
	if not (ataxiaTemp and ataxiaTemp.rwNoBlade) or tostring(what):lower():find("shield") then return false end
	ataxiaTemp.rwNoBlade = nil
	return true
end

-- true while the game says that we hold no runeblade. Asked by each round that would BISECT; it sends the wield, bounded by the clock.
function ataxiaBasher_rwBladeOut()
	local u = ataxiaTemp and ataxiaTemp.rwNoBlade
	if not u then return false end
	local t = getEpoch()
	if t - u.at >= BLADE_AGAIN then ataxiaTemp.rwNoBlade = nil; return false end
	if ataxia_selfArmOut and ataxia_selfArmOut() then return true end
	-- Off equilibrium or balance the game queues the wield, and the next round's `queue addclearfull` wipes it (review): no try is spent.
	local v = gmcp and gmcp.Char and gmcp.Char.Vitals
	if type(v) == "table" and (tostring(v.eq) == "0" or tostring(v.bal) == "0") then return true end
	if t - (u.sentAt or -math.huge) >= (u.tries < BLADE_TRIES and BLADE_GAP or BLADE_REST) then
		local wield = ataxiaBasher_knightWield()
		if wield then u.sentAt, u.tries = t, u.tries + 1; send(wield) end
	end
	return true
end

function ataxiaBasher_rwBisect()
	if ataxiaBasher_rwBladeOut() then return wNil("bisect", "the runeblade is not in our hand") end
	if ataxiaBasher_rwHugalazHolds() then return wNil("bisect", "the hugalaz rune is not on the blade yet") end
	if ataxiaBasher.shielded then return wNil("bisect", "a denizen shield is up: break it first") end -- break the shield first
	if type(target) ~= "number" then return wNil("bisect", "the target is not a denizen") end

	-- EXECUTE FIRST (Stormcleaver). A kill outranks any amount of spread damage, so this is
	-- checked before the crowd gate and is deliberately NOT crowd-gated itself: one denizen
	-- under the threshold is the entire case the boon exists for.
	--
	-- `<=` rather than `<`, though the boon says "less than 20%" while the AB says "at 20% of
	-- their health or lower". They are describing the same mechanic with different wording and
	-- we cannot tell which is exact -- but `hpperc` is LAST-PROMPT data on a mob we are
	-- actively hitting, so the real figure when the cutting damage lands is already lower than
	-- what we read. Firing at the boundary is therefore safe in the direction that matters,
	-- and the cost of being wrong is one bisect that deals damage instead of executing.
	-- Under Thunderclap the execute hits the others too: not with Ironbeard as our guest. The hold below names him.
	local guest = ataxiaTemp and ataxiaTemp.giftGiver and ataxiaBasher_towerBoon(mnemThunderclap)
	if not guest and ataxiaBasher_towerBoon(mnemStormcleaver) then
		local hp = bisectTargetHp()
		if hp and hp <= (tonumber(ataxiaBasher.bisectExecuteAt) or 20) then
			return "bisect "..target
		end
	end

	if not ataxiaBasher_towerBoon(mnemThunderclap) then return wNil("bisect", ataxiaBasher_boonWhy(mnemThunderclap, "no Thunderclap boon, and the Stormcleaver execute line is not met")) end
	local M = ataxia.mnemosyne
	local n = (M and M._denizenCount and M._denizenCount()) or 0
	-- FLOOR OF 2 IS A RULE, NOT A DEFAULT (user, 2026-07-31: "bisect should only be used if
	-- it is 2 denizens plus"). At a single denizen there is nothing for the third strike to
	-- splash to, so the extra 2s of balance buys literally nothing -- there is no
	-- configuration in which that is correct, so it is CLAMPED rather than merely defaulted.
	-- Same shape as `mnem swarm assess <n>`, which validates n >= 2 for the same reason.
	-- The execute above is exempt: it is a KILL, not splash damage, so the floor's reasoning
	-- ("nothing to splash to") simply does not apply to it.
	local areaHeld, areaWhy = false, nil
	if ataxiaBasher_areaHeld then areaHeld, areaWhy = ataxiaBasher_areaHeld() end
	if areaHeld then return wNil("bisect", "%s", areaWhy) end
	if n < math.max(2, tonumber(ataxiaBasher.bisectAt) or 2) then return wNil("bisect", "%s denizen(s) here, the line is %s", n, math.max(2, tonumber(ataxiaBasher.bisectAt) or 2)) end
	-- THE STEP OUT WAITS FOR THE SWING'S BALANCE (v4.7.830): 2.9 s after BISECT, 1.5 s after slice and smash (OURS). In a hit and run on the bees of
	-- 2026-12-23 those 1.4 s were two blows, 5,700 health. So with a step out behind this swing, in a room as hard as that, the short swing goes.
	local out = ataxiaBasher_classRiderHeld and ataxiaBasher_classRiderHeld()
	local pct, hard = ataxiaBasher_roomRatePct(1), tonumber(ataxiaBasher.bisectOutRate) or 6.5
	if out and pct > hard then return wNil("bisect", "a way out waits for this swing's balance, and the room deals about %.1f%% of our health a second (line %.1f%%): the short swing", pct, hard) end
	return "bisect "..target
end

function ataxiaBasher_runewardenBashing()
	ataxiaBasher_rwBladeOut() -- the wield goes in a shielded round and in a sketch round too
	local command, sp = "", ataxia.settings.separator
	local raze, bash, spec = "", "", ataxia.vitals.knight
	local brage = ataxiaBasher_rwBattlerage(sp)
	local braze = ataxiaBasher.battlerage.Runewarden.raze
	local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
	if W then W.useLadder("basher.Runewarden", { "hugalaz", "raze (rage)", "raze", "bisect", "arc", "bash" }) end
	local sketch = ataxiaBasher_rwHugalazRound()
	if sketch then
		if W then W.pick("hugalaz", "%s: bisect needs the rune on the blade", sketch) end
		ataxiaTemp.twoHandRound = "other"
		return (brage ~= "" and brage .. sp or "") .. sketch -- the battlerage costs no balance and was picked already: it still goes
	end
	if W and not ataxiaBasher.shielded then W.skip("raze (rage)", "no denizen shield up"); W.skip("raze", "no denizen shield up") end
	-- URUZ FIRST (user: "the first thing we should do"). Health regeneration for a crowded
	-- room, laid ahead of everything else including the shield-break -- see rwUruz for why it
	-- does not share sowulu's shielded skip.
	-- Not while an escape owns the equilibrium (ataxiaBasher_classRiderHeld): uruz, fury and sowulu stand
	-- down and the swing goes alone with the step out that rides it. Uruz and sowulu cost 5.00 s and
	-- 2.00 s of BALANCE in the AB (kb/classes/runewarden.md, WIKI), not the "free queue" the note below
	-- says (UNCONFIRMED which is right); a raise of fury costs 1.36 s of equilibrium (OURS, 2026-12-21; 2.00 s
	-- in the AB, WIKI). Either way each delays the step out, so each is held.
	local rwHeld = riderHeld("uruz", "dagaz", "fury", "sowulu")
	local uruz = rwHeld and "" or (ataxiaBasher_rwUruz(sp) .. ataxiaBasher_rwDagaz(sp)) -- never both: dagaz waits for uruz
	-- Fury of Ages keeper (v4.7.285). Prefixed to EVERY branch including the shielded one, the
	-- way the Infernal prefixes its `aura`: one raise in 45 minutes, so its equilibrium delays one round.
	--
	-- This is the OFF switch as much as the on: the boon quadruples endurance costs, and turning
	-- fury on for a class with nothing to turn it off would strand a Runewarden mid-grind. That
	-- is the hazard `ataxiaBasher_infFury`'s EP hysteresis was written for, and it applies to
	-- both classes identically.
	local fury = rwHeld and "" or ataxiaBasher_infFury(sp)
	-- Lay the Hammer and Nail rune before swinging (0.6 s of balance, OURS).
	local sowulu = rwHeld and "" or ataxiaBasher_rwSowulu(sp)

	-- Falcon rake: free pet attack on a 30s cooldown (AB Rake 3264: "Works on/against:
	-- Denizens", "Every 30 seconds"). Mirrors the Infernal hyena maul; cooldown tracked in
	-- 005_Falcon_Cooldowns.lua and shortened by the Falconer's Tactics boon.
	-- A raze without rage carries no rake (below), so it does not ask (each question counts: ataxiaBasher_petAsk).
	local rageRaze = ataxiaBasher.shielded and ataxiaBasher.rageraze and ataxia.vitals.rage >= 17 and not ataxiaBasher_brBlocked()
	local falcon = ((not ataxiaBasher.shielded or rageRaze) and ataxiaBasher_petAsk("falcon") and ("falcon rake "..target..sp)) or ""

	if spec == "Dual Cutting" then
		raze = "razeslash "..target
		bash = falcon.."dsl "..target
	elseif spec == "Two Handed" then
		-- SPEED rides at the END of the weaponmastery attack (the game, 2026-12-07: "Battlefury speed/precision
		-- can now be added inline at the end of a weaponmastery attack"); no separate BATTLEFURY FOCUS.
		raze = (ataxiaBasher_twoHandRaze and ataxiaBasher_twoHandRaze(target, "carve") or "carve "..target).." speed"
		-- The weapon with the higher measured DPS (basher/015, v4.7.455).
		local wield = ataxiaBasher_twoHandPick and ataxiaBasher_twoHandWield(ataxiaBasher_twoHandPick(), sp) or ""
		bash = falcon..wield.."slaughter "..target.." speed"
	elseif spec == "Dual Blunt" then
		raze = "fracture "..target
		bash = falcon.."doublewhirl "..target
	else
		raze = "combination "..target.." raze smash"
		bash = falcon.."combination "..target.." slice smash"
	end

	-- Which kind of round this is, for the Two Handed DPS ledger: only "single" is recorded.
	ataxiaTemp.twoHandRound = "other"
	if ataxiaBasher.shielded then
		-- uruz rides the shielded round too: it heals US, so the target's shield is irrelevant
		-- to it, and a crowded room whose opener is a raze is exactly when we want it down.
		if rageRaze then
			if W then W.pick("raze (rage)", "a denizen shield is up, rageraze is on and rage %s is 17 or more", ataxia.vitals.rage) end
			command = fury..uruz..braze..sp..bash
		else
			if W then
			  W.skip("raze (rage)", "%s", ataxiaBasher.rageraze and ("rage " .. tostring(ataxia.vitals.rage) .. " is under 17, or we are indifferent") or "the rageraze setting is off")
			  W.pick("raze", "a denizen shield is up: the spec's raze strips it")
			end
			command = fury..uruz..raze..sp..brage
		end
	else
		-- Two crowd swaps can want this slot, and both spend BALANCE, so at most one lands.
		--
		-- BISECT (Thunderclap) WINS when it is available. It is an ordinary-cost swing that
		-- gains a third strike plus electric damage to every denizen in the room -- room-wide
		-- coverage for the price of the normal attack. ARC (Indiscriminate) buys the same
		-- coverage for 4.75s of balance, i.e. more than two normal swings. Given both boons,
		-- taking the cheap one is free money; arc is the answer only when Thunderclap is not
		-- held (or the target/spec puts bisect out of reach).
		--
		-- The falcon rake is folded into BOTH because it is a FREE pet order, not part of the
		-- balance swing -- dropping it with `bash` would quietly cost us a free hit.
		-- No separator argument: both are placed at the TAIL of the command, so unlike their
		-- sibling helpers they return a bare verb. Anything appended must add its own.
		local bisect = ataxiaBasher_rwBisect()
		local arc = ataxiaBasher_knightArc()
		-- Bisect needs an edged runeblade and arc a sword: in Two Handed both go out with the
		-- bastard sword in hand, never the warhammer (user, v4.7.455).
		local sword = ""
		if spec == "Two Handed" and ataxiaBasher_twoHandWield then
			sword = ataxiaBasher_twoHandWield("bastard", sp)
		end
		local swing = bash
		if bisect then
			swing = falcon..sword..bisect
		elseif arc ~= "" then
			swing = falcon..sword..arc
		elseif spec == "Two Handed" then
			ataxiaTemp.twoHandRound = "single"
		end
		if spec == "Two Handed" and ataxiaBasher_twoHandSay then
			ataxiaBasher_twoHandSay((bisect and "bisect") or ((arc ~= "") and "arc") or "normal")
		end
		if W then
		  if bisect then W.pick("bisect", "%s", bisect)
		  elseif arc ~= "" then W.pick("arc", "Indiscriminate: the arc hits every denizen here")
		  else W.pick("bash", "the %s swing: no shield, no bisect, no arc", tostring(spec)) end
		end
		command = fury..uruz..sowulu..brage..sp..swing
	end

	return command
end

function ataxiaBasher_sentinelBashing()
   local command = ""
   if ataxiaBasher.shielded then
      if ataxiaWhy then ataxiaWhy.pick("rivestrike", "a denizen shield is up: rivestrike strips it, the battlerage follows") end
      command = command.."rivestrike "..target..ataxia.settings.separator
   end
   
   command = command..ataxiaBasher_assembleBattlerage()
      
   if not ataxiaBasher.shielded then 
      if ataxiaWhy then ataxiaWhy.skip("rivestrike", "no denizen shield up"); ataxiaWhy.pick("thrust", "the default hit: no denizen shield up") end
      command = command.."thrust "..target
   end
 
   return command 
end

-- SEARING LIGHT (Mnemosyne boon, v4.7.307, user-directed): "Conjuring a lightwall now deals fire
-- damage to all denizens in your location." User: "in a room of 2 or more denizens the first thing
-- we need to do is conjure lightwall in any direction."
--
-- AB Lightwall (Subterfuge 1244): `CONJURE LIGHTWALL <direction>`, `SNUFF LIGHTWALLS`, "Works
-- on/against: Adventurers and room", **4.00 seconds of EQUILIBRIUM**, 45 mana. It goes FIRST in the
-- chain because the user said first. NOT FREE (v4.7.553): the garrote needs equilibrium up, so it
-- waits for the wall's (kb/mechanics/balance-and-queueing.md, "An equilibrium rider is not free"); kept: once per room per
-- ripple, the user's rule.
--
--   * TWO DENIZENS OR MORE (the maintainer's yes, 2026-12-24; it was "regardless of denizen" from v4.7.309 on, because the cast was taken
--     for free). OURS, 2026-12-23, ripples 36-50, no criticals: about 3,400 fire to each denizen for 3.40 s of equilibrium = 1,000 a second
--     against one, 2,000 against two; the bite that waits for it does 1,440 a second. Alone in a room a denizen gets the bite only. The room
--     is not done then: the cast goes when a second one comes. A cast that is still queued when only one is left is taken back.
--   * MANA FLOOR (`LIGHTWALL_MANA`, 250): a 45-mana ability, and the Kai Choke floor for the same
--     reason -- never scrape a dry pool for a rider.
--   * ONCE PER ROOM PER RIPPLE, FULL STOP (user, v4.7.310: "only do the lightwall attack one time
--     per room"). v4.7.307 re-armed the same room after 60s for roamers; withdrawn. The rooms
--     conjured this ripple live in `ataxiaTemp.lightwallRooms`, keyed on the MAP's current room
--     (the one stable key under dementia) and wiped when the MAP's ripple counter moves -- so a
--     room walked back into on a patrol is not conjured twice, and a new ripple's rooms are new.
--   * DIRECTION: "any direction" (user). A wall needs an exit, so it is the first PLANAR exit of
--     the room's known exits, sorted -- deterministic, so the log is readable -- skipping any the
--     game has refused. "There is already a lightwall in that direction." (trigger serpent/001,
--     captured long ago) marks that direction spent for the room and clears the attempt, so the
--     next rebuild tries the next exit rather than replaying the refusal.
--   * Send-side stamp as a FLOOR + the v4.7.129 in-flight replay hold, and BOTH lines captured
--     live (trigger mnemosyne/088): the conjure itself -- "You form a ball of light in your palm
--     and hurl it northwards." -- releases the replay and restamps the room from the LANDED
--     moment; the boon's proc -- "A bright, fiery detonation flares outwards as the lightwall
--     takes shape, searing the location with solar force." -- prints only with the boon, so it
--     also re-latches the flag.
--
-- OPEN QUESTION, DELIBERATELY NOT GUESSED: whether OUR OWN lightwall darkshades US when we walk
-- through it (the sweep and the escape ladder both use every exit sooner or later). The user, a
-- Serpent, said "any direction"; if a self-darkshade ever shows up, `SNUFF LIGHTWALLS` on room
-- clear is the fix and the explorer's room-clear hook is where it goes.
local LIGHTWALL_HOLD = 4
local LIGHTWALL_MANA = 250
local LIGHTWALL_CROWD = 2 -- denizens in the room, ours not counted

local function lightwallRippleKey()
  local M = ataxia and ataxia.mnemosyne
  local MAP = M and M.map
  local r = MAP and MAP._ripple
  if r == nil then r = M and M.run and M.run.ripple end
  return tonumber(r) or 0
end

function ataxiaBasher_searingLightwall(sp)
  if not ataxiaBasher_towerBoon(mnemSearingLight) then return wStr("lightwall", ataxiaBasher_boonWhy(mnemSearingLight, "no Searing Light boon")) end
  if type(target) ~= "number" then return wStr("lightwall", "the target is not a denizen") end
  if (tonumber(ataxia.vitals and ataxia.vitals.mp) or 9999) < LIGHTWALL_MANA then
    return wStr("lightwall", "mana %s is under %s", ataxia.vitals and ataxia.vitals.mp, LIGHTWALL_MANA)
  end
  local may, noMana = ataxia_manaMaySpend(LIGHTWALL_MANA)
  if not may then return wStr("lightwall", "%s", noMana) end
  local M = ataxia.mnemosyne
  local MAP = M and M.map
  ataxiaTemp = ataxiaTemp or {}
  local nowT = (getEpoch and getEpoch()) or os.time()
  sp = sp or ((ataxia.settings and ataxia.settings.separator) or ";")

  local rip = lightwallRippleKey()
  if ataxiaTemp.lightwallRipple ~= rip then
    ataxiaTemp.lightwallRipple, ataxiaTemp.lightwallRooms = rip, {}
  end
  ataxiaTemp.lightwallRooms = ataxiaTemp.lightwallRooms or {}

  local room = (MAP and MAP.current) or (gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num) or 0
  if ataxiaTemp.lightwallRoom ~= room then
    -- Left before the cast (a hit and run): that room is not done. No wait of ours is open once the cast's line came.
    if ataxiaTemp.lightwallPendingAt and ataxiaTemp.lightwallRoom ~= nil then ataxiaTemp.lightwallRooms[ataxiaTemp.lightwallRoom] = nil end
    ataxiaTemp.lightwallRoom = room
    ataxiaTemp.lightwallPendingAt, ataxiaTemp.lightwallDir = nil, nil
    ataxiaTemp.lightwallBlocked = {}
  end

  local here, guest = M and M._denizenCount and tonumber(M._denizenCount()) or 0, ataxiaTemp.giftGiver
  if here < LIGHTWALL_CROWD or guest then
    -- Queued and not cast: the room is not done. When it was cast after all, its line marks the room (ataxiaBasher_searingLightConfirm).
    if ataxiaTemp.lightwallPendingAt then ataxiaTemp.lightwallRooms[room], ataxiaTemp.lightwallPendingAt = nil, nil end
    if guest then return wStr("lightwall", "Ironbeard is our guest: the wall burns the whole room, and he strikes back") end
    return wStr("lightwall", "%s denizen%s here: the attack that waits for the cast does more", here, here == 1 and "" or "s")
  end

  local pend = tonumber(ataxiaTemp.lightwallPendingAt)
  if pend and (nowT - pend) < LIGHTWALL_HOLD and ataxiaTemp.lightwallDir then
    return "conjure lightwall "..ataxiaTemp.lightwallDir..sp
  end
  if ataxiaTemp.lightwallRooms[room] then return wStr("lightwall", "one per room per ripple: this room is done") end -- one per room, this ripple; never a second

  local r = MAP and MAP.rooms and MAP.rooms[room]
  local dirs = {}
  for d in pairs((r and r.exits) or {}) do
    local nd = MAP.normDir and MAP.normDir(d) or d
    if MAP.OFFSETS and MAP.OFFSETS[nd] and not (ataxiaTemp.lightwallBlocked or {})[nd] then
      dirs[#dirs + 1] = nd
    end
  end
  table.sort(dirs)
  local dir = dirs[1]
  if not dir then return wStr("lightwall", "no planar exit of this room is free of a refusal") end
  local short = (MAP.shortDir and MAP.shortDir(dir)) or dir

  ataxiaTemp.lightwallRooms[room] = true
  ataxiaTemp.lightwallPendingAt, ataxiaTemp.lightwallDir = nowT, short
  return "conjure lightwall "..short..sp
end

-- "There is already a lightwall in that direction." (trigger serpent/001): that exit is spent for
-- this room and the attempt bought nothing, so the ROOM is not done -- un-mark it and forget the
-- attempt; the next rebuild picks the next exit, and a room with none left simply conjures nothing.
--
-- Only while a cast is under way (v4.7.839). A replay that is still queued when our cast lands is refused by OUR OWN new wall (OURS, 2026-12-23
-- 16:11:06, 3.2 s after the cast): that room is done. The stamp is set at each new cast and cleared by its landing.
function ataxiaBasher_lightwallRefused()
  ataxiaTemp = ataxiaTemp or {}
  if not ataxiaTemp.lightwallPendingAt then return end
  local M = ataxia and ataxia.mnemosyne
  local MAP = M and M.map
  local dir = ataxiaTemp.lightwallDir
  if dir then
    local nd = (MAP and MAP.normDir and MAP.normDir(dir)) or dir
    ataxiaTemp.lightwallBlocked = ataxiaTemp.lightwallBlocked or {}
    ataxiaTemp.lightwallBlocked[nd] = true
  end
  if ataxiaTemp.lightwallRooms and ataxiaTemp.lightwallRoom ~= nil then
    ataxiaTemp.lightwallRooms[ataxiaTemp.lightwallRoom] = nil
  end
  ataxiaTemp.lightwallPendingAt, ataxiaTemp.lightwallDir = nil, nil
end

-- The conjure LANDED (trigger mnemosyne/088). `proc` is true for the boon's own detonation line,
-- which is self-proving and re-latches the flag; the plain conjure line is not (a lightwall is a
-- base Serpent ability). Both release the replay and mark the room done: the send's own mark is taken back when only one denizen is left.
function ataxiaBasher_searingLightConfirm(proc)
  ataxiaTemp = ataxiaTemp or {}
  if proc then mnemSearingLight = true end
  if ataxiaTemp.lightwallRooms and ataxiaTemp.lightwallRoom ~= nil then ataxiaTemp.lightwallRooms[ataxiaTemp.lightwallRoom] = true end
  ataxiaTemp.lightwallPendingAt = nil
end

-- WE ARE HIDDEN (v4.7.408). GMCP's `hiding` defence is the truth, but Darkwalker's own line
--
--   You swiftly return to concealment in the wake of your triumph.
--
-- (trigger serpent/020, user: "this rehides us also") -- and the refusal "You are already hidden."
-- (v4.7.409, same trigger: a refusal is a free state probe) -- and a successful HIDE, "You conceal
-- yourself using all the guile you possess." (v4.7.410) -- arrives the instant the denizen dies, which
-- is exactly when the next round is built for the next denizen -- before any Defences.Add. So the
-- line also counts for SERPENT_CONCEAL_WINDOW seconds. A stamp, never a write to ataxia.defences:
-- GMCP owns the state, and a belief it never confirmed is one it will never Remove. A Remove of
-- `hiding` (lostDef) clears the stamp at once, so a revealed Serpent stops backstabbing.
local SERPENT_CONCEAL_WINDOW = 3

function ataxiaBasher_serpentHidden()
   if ataxia.defences and (ataxia.defences.hiding or ataxia.defences.hide) then return true end
   local at = ataxiaTemp and tonumber(ataxiaTemp.serpentConcealAt)
   if not at then return false end
   local nowT = (getEpoch and getEpoch()) or os.time()
   return nowT - at >= 0 and nowT - at <= SERPENT_CONCEAL_WINDOW
end

-- Trigger serpent/020. Stamps the concealment and re-queues the round at once, so the backstab
-- replaces whatever was queued for the next denizen rather than waiting for the next prompt.
function ataxiaBasher_serpentConcealed()
   ataxiaTemp = ataxiaTemp or {}
   ataxiaTemp.serpentConcealAt = (getEpoch and getEpoch()) or os.time()
   if ataxiaBasher_towerBoon(mnemAssassinsBlade) and ataxiaBasher_requeueNow then ataxiaBasher_requeueNow("concealed") end
end

-- THE BACKSTAB LANDED (trigger serpent/021, v4.7.411), or the game says so outright (serpent/022,
-- v4.7.412: "Your attack has brought you out of hiding."):
--
--   You leap from the shadows and plunge your dagger into a fairy Lady of Sidhe's unsuspecting back!
--
-- Leaping from the shadows brings us out of hiding (user: "When we backstab we become unhidden"), so
-- the concealment stamp no longer stands AND the `hiding` defence is cleared here rather than waiting
-- for GMCP's Remove, which can arrive after the next round is built and would send a second, refused
-- backstab. Clearing is the safe direction: a GMCP Add re-sets it, and the worst case is one normal
-- swing. The next round swings normally until a fresh line (Darkwalker on the kill, a HIDE) hides us.
function ataxiaBasher_serpentBackstabbed()
   ataxiaTemp = ataxiaTemp or {}
   ataxiaTemp.serpentConcealAt = nil
   if ataxia and ataxia.defences then
      ataxia.defences.hiding, ataxia.defences.hide = nil, nil
   end
end

-- THE BACKSTAB WAS REFUSED (trigger serpent/023, v4.7.413):
--
--   You must be hiding or phased to backstab.
--
-- User: "this should mean that we are not hidden and need to continue with attacking with garrote or
-- biting". So: not hidden (as serpentBackstabbed), and the round is re-sent at once -- the refused
-- backstab cost nothing, and waiting for the next prompt would waste the balance we still have.
function ataxiaBasher_serpentBackstabRefused()
   ataxiaBasher_serpentBackstabbed()
   if ataxiaBasher_requeueNow then ataxiaBasher_requeueNow("backstab refused") end
end

-- THE WAY OUT WAITS FOR THE BITE (v4.7.833): 2.8 s of balance, the garrote 1.7 (OURS). The death of 2026-12-23 13:43:28: two swamp pythons and a toad,
-- 14,100 damage in 4.3 s; the bite went as we came in, the escape was wanted 0.06 s later and stood behind the bite's balance until we died. So the
-- garrote goes in a room whose denizens deal more than ataxiaBasher.biteRate % (10) of our full health a second by our records (that room: 21%),
-- as the first swing and as the hit of a pull. The hit of a pull in an easier room stays the bite: 644 damage for each second in there, the garrote 479
-- (OURS), so the garrote would need about twice the trips. While an escape waits no round goes at all (basher/001 attackRound).
-- THE LINE IS MEASURED (2026-12-24, OURS, 805 first bites and 171 first garrotes of 2026-12-23 and -24): up to 10% none of 778 bites ended under 35% health,
-- over it 5 of 27 did, and none of 27 garrotes. A line of 8 or 6 finds no sixth and gives up 43 or 161 more bites; one that reads our health
-- too finds the same five. With the second swing of 4.7.849 the garrote is no longer dear there: .claude/classes/serpent.md, "short_swing_line".
-- A PULL'S HIT ASKS OUR OWN RECORD OF THE BLOWS TOO (v4.7.846): one round of all of them (S._roomRound) in S.roundSec() s. After the first
-- blow, or for a kind with no record, the rate above is low; the same decision had just priced one round at 9,516 or 10,624 (15 and 17% a second)
-- and the bite went: 78 to 40%, 66 to 43% and 71 to 50% health behind its 2.8 s (OURS, wade 2026-12-23, 17:11:03, 17:15:28, 17:35:11).
local function knownRoundPct()
   local S = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
   local max = tonumber(ataxia and ataxia.vitals and ataxia.vitals.maxhp) or 0
   if max <= 0 or not (S and S._roomRound) then return 0 end
   local ok, round = pcall(S._roomRound)
   round = ok and tonumber(round) or 0
   return round / (S.roundSec and S.roundSec() or 2) * 100 / max, round
end

-- THE FIRST SWING IS THE FIRST ONE THAT WENT, not a swing of the first 1.5 s (v4.7.846). OURS, 2026-12-23 16:35:44: the bloodshield went first,
-- the bite was picked 1.67 s after we came in, and the tumble waited behind it from 57 to 31%. The room's own stamp (S.onRoomInfo), so a way back
-- in counts as well; under dementia each look gives a new room number, so there only the sweep's own step counts. The swing's line is trigger
-- serpent/026: a round that is only queued can still be replaced. `text` is that line; nil in blackout, where only the balance line comes (trigger 825).
function ataxiaBasher_serpentSwung(text)
   ataxiaTemp = ataxiaTemp or {}
   ataxiaTemp.serpentSwungAt = getEpoch()
   ataxiaTemp.serpentGarroted = text ~= nil and text:sub(1, 16) == "You slip behind "
end
-- WHERE THE GARROTE IS QUICK, EVERY SWING IN A HARD ROOM IS SHORT (T129, 2026-12-24). OURS, 2026-12-24 14:58:01, ripple 55: three assassins and a lancer,
-- 17% of our health a second; the garrote went first, 1.3 s later the bite, and the tumble waited behind it from 100 to 33% health. In that run the garrote
-- cost 1.1 to 1.2 s and did 24% less damage a second than the bite; there the way out gains more than the longer fight costs. At its usual 1.7 s it does
-- 58% less, and a hard room would cost us about five times what it gives (an estimate, UNCHECKED): the later swings stay the bite. .claude/classes/serpent.md, "short_swing_later".
-- What a garrote costs is the game's own line right after it ("Balance used: 1.2s.", trigger 825), the last one we saw.
local QUICK_GARROTE = 1.3
function ataxiaBasher_serpentBalance(sec)
   local T = ataxiaTemp or {}
   if not T.serpentGarroted then return end
   T.serpentGarroted = nil
   if getEpoch() - (tonumber(T.serpentSwungAt) or 0) <= 0.2 then T.serpentGarroteBal = tonumber(sec) end
end
local function quickGarrote() return (tonumber(ataxiaTemp and ataxiaTemp.serpentGarroteBal) or math.huge) <= QUICK_GARROTE end
local function firstSwingHere()
   local T = ataxiaTemp or {}
   local map = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.map
   local demented = map and map.drActive and map.drActive()
   local at = (not demented and tonumber(T.mnemRoomEnteredAt)) or (type(T.mnemArrival) == "table" and tonumber(T.mnemArrival.at)) or nil
   return at ~= nil and (tonumber(T.serpentSwungAt) or -math.huge) < at
end

-- True and the reason, or false.
function ataxiaBasher_serpentShortSwing()
   local ok, owns, _, kind = pcall(ataxia_escapeOwnsEq or function() end, true)
   local pull = ok and owns and kind == "pull"
   local first = not pull and firstSwingHere()
   if not (pull or first or quickGarrote()) then return false end
   local pct, line = ataxiaBasher_roomRatePct(1), tonumber(ataxiaBasher.biteRate) or 10
   local by = ""
   if pull then
      local known, round = knownRoundPct()
      if known > pct then pct, by = known, string.format(" by the blows we know of them (one round ~%d)", round) end
   end
   if pct <= line then return false end
   return true, string.format("%s where we take about %.0f%% of our health a second%s (line %.0f%%): the garrote gives our balance back sooner (1.1 to 1.7 s, the bite 2.8 s)",
      pull and "a pull's hit" or first and "the first swing" or "a later swing, with a quick garrote,", pct, by, line)
end

-- The Serpent round's rungs in order (the lightwall and battlerage ride beside whichever is picked).
local SERPENT_LADDER = { "backstab", "flay", "bite", "garrote" }

function ataxiaBasher_serpentBashing()
   local command = ""
	 local brage = ataxiaBasher_assembleBattlerage()

   local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
   if W then
      W.useLadder("basher.Serpent", SERPENT_LADDER)
      if ataxiaBasher.shielded then W.skip("backstab", "a denizen shield is up: flay it first")
      elseif not ataxiaBasher_towerBoon(mnemAssassinsBlade) then W.skip("backstab", ataxiaBasher_boonWhy(mnemAssassinsBlade, "no Assassin's Blade boon"))
      elseif not ataxiaBasher_serpentHidden() then W.skip("backstab", "not hidden: no hiding defence and no concealment in the last %d s", SERPENT_CONCEAL_WINDOW) end
      if not ataxiaBasher.shielded then W.skip("flay", "no denizen shield up") end
      if not (ataxiaBasher_towerBoon(mnemSerpentsMaw) or ataxiaBasher_towerBoon(mnemToxicologist)) then W.skip("bite", ataxiaBasher_boonWhy((mnemSerpentsMaw or mnemToxicologist), "no Serpent's Maw or Toxicologist boon")) end
   end

   -- ASSASSIN'S BLADE (Mnemosyne boon, v4.7.393): "When hidden from sight, your backstab will
   -- resolve instantly without a need to channel." BACKSTAB (AB 1250): `BACKSTAB <target> [<venom>]`,
   -- 2.00s of balance, "only useable while hidden in the shadows" -- normally a delayed, channelled
   -- strike, which the boon makes instant. User: with Darkwalker ("Defeating a denizen will render
   -- you hidden") "it should always open with backstab". Darkwalker needs no flag here: what gates
   -- the backstab is the game's own `hiding` defence, however we came to be hidden.
   --
   -- FIRST in the round: the lightwall and the battlerage that normally lead it could bring us out
   -- of hiding before the backstab lands. They follow it instead. A shielded target still gets its
   -- shield flayed first (below), so no backstab then.
   if not ataxiaBasher.shielded and ataxiaBasher_towerBoon(mnemAssassinsBlade)
      and ataxiaBasher_serpentHidden() then
      local sp = ataxia.settings.separator
      -- The lightwall (4.00 s eq) behind the backstab delays the step out: not while an escape owns
      -- the equilibrium (ataxiaBasher_classRiderHeld).
      local rest = (riderHeld("lightwall") and "" or ataxiaBasher_searingLightwall(sp))..brage
      if rest:sub(-#sp) == sp then rest = rest:sub(1, -#sp - 1) end -- no bare trailing separator
      if W then W.pick("backstab", "hidden with Assassin's Blade: the backstab resolves instantly, lightwall and battlerage follow it") end
      -- THE DIRK (v4.7.394, user: "backstab needs a dirk in our hand"). `wield shield dirk` is the
      -- same command the Serpent PvP offense uses before its dirk attacks (serpent/002). (v4.7.408
      -- briefly sent `wield dirk`; user, v4.7.409: "wield shield dirk is fine".)
      return "wield shield dirk"..sp.."backstab "..target..((rest ~= "") and (sp..rest) or "")
   end

   -- Searing Light rides FIRST (see above): an eq cast, so the balance garrote still swings.
   -- Not while an escape owns the equilibrium (ataxiaBasher_classRiderHeld): the swing goes alone.
   if not riderHeld("lightwall") then
      command = command..ataxiaBasher_searingLightwall(ataxia.settings.separator)
   end

   -- THE WHIP (v4.7.503). FLAY needs a whip in hand, and no other Serpent basher round wields one:
   -- the Assassin's Blade backstab above wields the dirk, and the camus bite needs no weapon. In the
   -- 2026-11-19 tash'la miner log every shielded round was refused ("You must be wielding a whip in
   -- order to flay someone.") until the shield fell by itself. `wield shield whip` is the command the
   -- PvP offense sends before each of its flays (serpent/002, wieldWhip).
   if ataxiaBasher.shielded then
      local sp = ataxia.settings.separator
      command = command.."wield shield whip"..sp.."flay "..target.." shield"..sp
      if W then W.pick("flay", "a denizen shield is up: wield the whip and flay it") end
   end

   command = command..brage

   if not ataxiaBasher.shielded then
      -- VENOM, NOT GARROTE, WITH THE VENOM BOONS (v4.7.381, user: "we should use venom instead of
      -- garrote with these boons" -- "secrete camus;bite target").
      --
      --   Serpent's Maw  "Your venoms now deal unblockable damage against denizens and their base
      --                   damage is increased by 50%."
      --   Toxicologist   "Your venoms now relapse against denizens, dealing damage again after a
      --                   delay."
      --   Camus (Venom)  ABADMIN ID 1292 -- SECRETE CAMUS / BITE <target>, works on denizens --
      --                  "A more powerful version of Sumac poison. This venom can not be used to
      --                   envenom a weapon." -- so it is secreted and BITTEN, never envenomed.
      --
      -- Either boon makes the venom the damage, so the swing becomes the bite. A shielded round
      -- still flays the shield instead (above).
      --
      -- PURGE FIRST (v4.7.383, user: "It should be purge;secrete camus;bite target"): clear
      -- whatever is already secreted, so the bite always carries camus.
      local venom = ataxiaBasher_towerBoon(mnemSerpentsMaw) or ataxiaBasher_towerBoon(mnemToxicologist)
      local short, shortWhy = false, nil
      if venom then short, shortWhy = ataxiaBasher_serpentShortSwing() end
      if venom and not short then
         local sp = ataxia.settings.separator
         command = command.."purge"..sp.."secrete camus"..sp.."bite "..target
         if W then W.pick("bite", "a venom boon makes the venom the damage: purge, secrete camus, bite") end
      else
         if W and short then W.skip("bite", "%s", shortWhy) end
         if W then W.pick("garrote", short and "the short swing" or "the default swing: no shield, no hiding backstab, no venom boon") end
         -- The backstab of Assassin's Blade left the dirk in our hand, and a garrote needs the whip (trigger highlighting/016 is the refusal). Costs no balance.
         if ataxiaBasher_towerBoon(mnemAssassinsBlade) then command = command.."wield shield whip"..ataxia.settings.separator end
         command = command.."garrote "..target
      end
   end

   return command
end

-- THRICE CURSED (Mnemosyne boon, v4.7.386): "Your swiftcurses now build jinx charges, and your
-- jinxes deal one extra bleed curse when used."
--
-- User: "swiftcurse target, get jinx charge, then jinx target to use jinx charge and then
-- swiftcurse". Without the boon only a REGULAR curse charges a jinx, so the swiftcurse rotation never
-- had one to spend; with it, every swiftcurse banks one, and the basher spends it on the very next
-- round. The charge is the one jinx/001 latches ("Your malign power may be unleashed in the form of a
-- jinx against your victim.") and jinx/002 spends (the jinx line itself, or "You have not built up
-- enough malign power").
--
-- A jinx that is refused with any OTHER line would leave `canJinx` up and the basher jinxing every
-- round for ever, never swiftcursing again. So the first send is stamped, and a charge still
-- unspent THRICE_JINX_STALE seconds later is treated as not there: back to swiftcurse, whose next
-- charge line re-arms it. jinx/002 clears the stamp when a jinx resolves.
--
-- Returns the jinx command, or nil when there is no charge to spend.
THRICE_JINX_STALE = 6
function ataxiaBasher_shamanThriceJinx()
  if not ataxiaBasher_towerBoon(mnemThriceCursed) then return wNil("thrice jinx", ataxiaBasher_boonWhy(mnemThriceCursed, "no Thrice Cursed boon")) end
  ataxiaTemp = ataxiaTemp or {}
  if not ataxiaTemp.canJinx then
    ataxiaTemp.thriceJinxAt = nil
    return wNil("thrice jinx", "no jinx charge to spend")
  end
  local nowT = getEpoch()
  local sent = ataxiaTemp.thriceJinxAt
  if sent and nowT - sent >= THRICE_JINX_STALE then
    ataxiaTemp.canJinx, ataxiaTemp.jinxCharge, ataxiaTemp.thriceJinxAt = false, 0, nil
    return wNil("thrice jinx", "the charge was unspent %s s after the jinx was sent: back to swiftcurse", THRICE_JINX_STALE)
  end
  ataxiaTemp.thriceJinxAt = sent or nowT
  return "stand;wield shield;jinx bleed bleed "..target
end

function ataxiaBasher_shamanBashing()	
-- The health the safeties read: the estimate while recklessness hides it (basher/018, 2026-12-04).
local healAbs = (ataxiaBasher_safeHp and ataxiaBasher_safeHp("health")) or ataxia.vitals.hp
local healhealth = tonumber(math.floor((healAbs/ataxia.vitals.maxhp)*100))


	local command, sp = "", ataxia.settings.separator
	local brage = ataxiaBasher_assembleBattlerage()
	local raze = ataxiaBasher.battlerage.Shaman.raze
  
  -- Default was "swiftcure" -- a typo. It never equalled the "swiftcurse" branch below, so the
  -- default bashType silently fell through to jinx/curse and swiftcurse was never actually the
  -- default. Set via `sp bash <jinx|swiftcurse|arius>` (shaman_system/005).
  if not shaman.spiritlore.bashType then shaman.spiritlore.bashType = "swiftcurse" end
	local bash_type = shaman.spiritlore.bashType

  -- Thrice Cursed: a swiftcurse banked a jinx charge -- spend it, then swiftcurse again. Asked only
  -- on a round that would otherwise swiftcurse, so a regeneration round does not start its clock.
  local thrice = (healhealth >= 60 and bash_type == "swiftcurse") and ataxiaBasher_shamanThriceJinx() or nil
  local W = ataxiaWhy and ataxiaWhy.live() and ataxiaWhy or nil
  if W then
    W.useLadder("basher.Shaman", { "regeneration", "roar", "thrice jinx", "swiftcurse", "jinx", "curse" })
    if healhealth >= 60 then W.skip("regeneration", "health %s%% is not under 60%%", healhealth) end
  if bash_type ~= "arius" then W.skip("roar", "the bash type is %s, not arius", tostring(bash_type)) end
  if not thrice and (healhealth < 60 or bash_type ~= "swiftcurse") then
      W.skip("thrice jinx", "%s", healhealth < 60 and ("health " .. healhealth .. "% is under 60%") or ("the bash type is " .. tostring(bash_type)))
    end
  end

  local atk
  if healhealth < 60 then
    if W then W.pick("regeneration", "health %s%% is under 60%%: heal first", healhealth) end
    atk = "stand;wield shield;invoke regeneration"
  elseif bash_type == "arius" and shaman.spiritisbound("arius") then
    if W then W.pick("roar", "the bash type is arius and arius is bound") end
    atk = "invoke roar "..target
  elseif thrice then
    if W then W.pick("thrice jinx", "Thrice Cursed: a jinx charge is ready, spend it") end
    atk = thrice
  elseif bash_type == "swiftcurse" then
    -- No spirit-binding check: swiftcurse is used regardless of whether aelkesh is bound.
    --
    -- `curseCharge or 0`: it is a plain global with three writers -- shaman/011 (the real
    -- "You weave your fingers together..." line -> 14), shaman/012 (the authoritative "empowered
    -- with another N curses" -> N), and the ataxiaBasher_detectSwiftcurseCharge heuristic
    -- (genrunning/004). None run before the first charge of a session, so it is nil until then,
    -- and a bare `curseCharge <= 1` throws "attempt to compare nil with number", killing the
    -- whole attack. 004:61 already guards it the same way.
    if (curseCharge or 0) <= 1 then
      -- Recharge -- and only ONE at a time. `swiftcursing` is an in-flight guard: shaman/011
      -- ("You weave your fingers together...") and shaman/012 ("empowered with another N
      -- curses") both clear it, but NOTHING ever set it and nothing ever read it, so the guard
      -- was dead. The recharge therefore re-fired on the next prompt before the confirm-line
      -- landed -- weaving twice and paying a balance for each. Set it here (the missing half)
      -- and skip while a weave is outstanding.
      -- Paired with a TIMESTAMP so a swallowed/gagged confirm-line cannot strand the shaman
      -- unable to ever recharge again: after 3s we assume the weave was lost and retry.
      -- IN FLIGHT IS NOT LANDED (v4.7.809). The curse that spends the last charge also takes our balance,
      -- so the weave is nearly always built off balance; the empty round that followed deleted it from
      -- the queue. The same weave goes again until our equilibrium falls: then its line is on the way.
      local go, stamp = pieceDue("swiftcurse", swiftcursing and ataxiaTemp.swiftcurseSentAt or nil, 3, "eq")
      if not go then
        if W then W.pick("swiftcurse", "the weave was sent %.1f s ago and our equilibrium fell since, or the game answered: no second one is bought", ((getEpoch and getEpoch()) or os.time()) - (tonumber(ataxiaTemp.swiftcurseSentAt) or 0)) end
        atk = "" -- the weave ran; don't buy a second one
      else
        swiftcursing = true
        ataxiaTemp.swiftcurseSentAt = stamp
        if W then W.pick("swiftcurse", "the curse charge is %s, 1 or less: weave a new charge", tostring(curseCharge or 0)) end
        atk = "stand;wield shield;swiftcurse"
      end
    else
      if W then W.pick("swiftcurse", "the curse charge is %s: spend it on the target", tostring(curseCharge)) end
      atk = "stand;wield shield;swiftcurse "..target.." bleed"
    end
  else
    if ataxiaTemp.canJinx then
      if W then W.pick("jinx", "the bash type is jinx and a jinx charge is ready (canJinx)") end
      atk = "jinx bleed bleed "..target
    else
      if W then W.pick("curse", "the bash type is curse and no jinx charge is ready") end
      atk = "curse "..target.." bleed"
    end
  end
  
	
  -- atk is "" while a swiftcurse weave is in flight -- send the battlerage alone rather than
  -- `brage..sp..""`, which would trail a bare separator onto the queued command.
  if brage == "" or atk == "" then
  		command = (brage ~= "" and brage or atk)

  else
		command = brage..sp..atk
	end
	return command   
end



function ataxiaBasher_sylvanBashing()
   local command = ""
         
   command = command..ataxiaBasher_assembleBattlerage()
   if ataxiaWhy then ataxiaWhy.pick("synchronise shear windwhip", "the only attack of this round") end
   command = command.."synchronise shear windwhip "..target

   return command 
end

function ataxiaBasher_wEleBashing()
   local command = ""   
   if ataxiaBasher.shielded then
      if ataxiaWhy then ataxiaWhy.pick("manifest blade (shield)", "a denizen shield is up: blade strips it, the battlerage follows") end
      command = command.."manifest blade "..target..ataxia.settings.separator
   end
   
   command = command..ataxiaBasher_assembleBattlerage()
   
   if not ataxiaBasher.shielded then   
      if ataxiaWhy then ataxiaWhy.skip("manifest blade (shield)", "no denizen shield up"); ataxiaWhy.pick("manifest blade", "the default hit: no denizen shield up") end
      command = command.."manifest blade "..target
   end
   
   return command   
end

-- Is the Blademaster's SHIN PHOENIX due? (T16: one gate for the class round above and the Avatar's riders (basher/001); here, beside the round that needs it, so 002 stands alone.) Health 1 to phoenixAt % (default 10;
-- 0 is a blackout, not death: basher/018 estimates the health then) and 80 shin or more, which it spends all of. Returns due, health, shin.
function ataxiaBasher_bmPhoenixDue()
  local hpp = ((ataxiaBasher_safeHpp and ataxiaBasher_safeHpp("health")) or tonumber(ataxia and ataxia.vitals and ataxia.vitals.hpp)) or 0
  local shin = ataxiaBasher_shinNow and ataxiaBasher_shinNow() or 0
  return hpp > 0 and hpp <= ataxiaBasher_bmPhoenixLine() and shin >= 80, hpp, shin
end

-- THE HEALTH LINE: 10%, and 25% in the tower (ataxiaBasher.phoenixTowerAt; the higher of the two counts). OURS, the 16 tower deaths in the raw records of
-- 2026-12-21 to 12-24: health stood at 10% or less for 0.3 s or more before 8 of them, at 25% or less before 12, and 10 of the 17 times that it was at 25%
-- ended in a death within 15 s. At 30% it was 26 times, for the same 12 deaths.
function ataxiaBasher_bmPhoenixLine()
  local line = tonumber(ataxiaBasher.phoenixAt) or 10
  if ataxiaBasher.inMnemosyne then line = math.max(line, tonumber(ataxiaBasher.phoenixTowerAt) or 25) end
  return line
end

-- SHIN PHOENIX OUTSIDE THE ROUND (2026-12-24). The class round held the only order, and there is no class round while an escape or the swarm hold owns the
-- queue, while a last stand shields, or while the danger level says wait: from 35% health down that is nearly always, so the full heal never went out in the
-- tower. It is sent at once, beside the queue: no `cq all` and no addclear, so the step out or the shield that waits there stays. ABADMIN 321 has no balance
-- cost (free is UNVERIFIED); prone stops it, so a stand goes first. Asked on each vitals reading and each prompt (genrunning/004) while the basher is on,
-- its pauses too (not the player's pause of the whole system). Full health or no shin ends it; until then again each PHOENIX_GAP s (a stun or a bind
-- refuses it), and slower after PHOENIX_TRIES.
-- OFF BALANCE THE GAME QUEUES WHAT IT REFUSES ("stand was added to your balance queue."), and ten entries fill all the queues (HELP QUEUEING): then the step
-- out that waits there is lost. So a prone body waits for balance and equilibrium (without them no stand helps), and else the gap is the slow one.
local PHOENIX_GAP, PHOENIX_SLOW, PHOENIX_TRIES = 0.5, 2, 12
function ataxiaBasher_bmPhoenixNow()
  local class = tostring(gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class or "")
  if class:lower() ~= "blademaster" then return false, "no Blademaster" end
  if not (ataxiaBasher and ataxiaBasher.enabled) then return false, "the basher is off" end
  if ataxia_paused and ataxia_paused() then return false, "the system is paused" end
  local due, hpp, shin = ataxiaBasher_bmPhoenixDue()
  local T = ataxiaTemp
  if not due then T.bmPhoenixTries, T.bmPhoenixTold = nil, nil; return false, "not due" end
  local now, a, tries = getEpoch(), ataxia.afflictions or {}, tonumber(T.bmPhoenixTries) or 0
  local v = gmcp.Char.Vitals or {}
  local ready = tostring(v.bal or "1") == "1" and tostring(v.eq or "1") == "1"
  if a.prone and not ready then return false, "prone, and no stand without balance and equilibrium" end
  local gap = (tries >= PHOENIX_TRIES or a.aeon or not ready) and PHOENIX_SLOW or PHOENIX_GAP
  local age = now - (tonumber(T.bmPhoenixAt) or -math.huge)
  if age >= 0 and age < gap then return false, "sent a moment ago" end
  T.bmPhoenixAt, T.bmPhoenixTries = now, tries + 1
  if a.prone then send("stand", false) end
  -- In aeon a second command within a second replaces the first one: the stand alone now, the phoenix with the next turn.
  if a.prone and a.aeon then return true, "aeon: the stand first" end
  send("shin phoenix", false)
  if ataxia_fullHealSent then ataxia_fullHealSent() end
  if not T.bmPhoenixTold then
    T.bmPhoenixTold = true
    ataxiaBasher_bmPhoenixSay(hpp)
    if ataxia_decision then
      ataxia_decision("basher", "shin phoenix", string.format("health %d%% is at or under the %d%% line, shin %d", hpp, ataxiaBasher_bmPhoenixLine(), shin))
    end
  end
  return true
end

-- Said once for each time that the health falls below the line: the round and the order above both ask.
function ataxiaBasher_bmPhoenixSay(hpp)
  local now = getEpoch()
  local age = now - (tonumber(ataxiaTemp.bmPhoenixSaidAt) or -math.huge)
  if age >= 0 and age < 5 then return end
  ataxiaTemp.bmPhoenixSaidAt = now
  if ataxiaBasher_dsAlert then
    ataxiaBasher_dsAlert("<indian_red>" .. hpp .. "% HP<reset> -- <cyan>SHIN PHOENIX<reset> (full heal + cleanse, spends all shin).")
  end
end
