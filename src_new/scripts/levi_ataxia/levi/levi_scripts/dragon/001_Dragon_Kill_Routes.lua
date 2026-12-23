--[[mudlet
type: script
name: Dragon Kill Routes
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Leviticus
- DRAGON
- Dragon Offense
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    DRAGON KILL ROUTES (wave B3, 2026-12-17; R1, R5, R7 and R8 of docs/plans/all-classes-adaptive.md)

    The maintainer, 2026-12-17: every class builds ALL its routes to a guaranteed kill, and each moment the round takes
    the route whose kill condition is closest. The Dragon's routes, their sources and their status are in
    .claude/classes/dragon.md, "Kill routes (all)". This file builds the two that the records and our logs can carry:
      lock       the truelock (impatience, paralysis, asthma, slickness, anorexia) and the target's class blocker,
                 then DEVOUR (record 1561): a locked target cannot leave or cure, so the devour finishes.
      darkshade  darkshade held to its kill (the universal route, kb/afflictions/locks.md), by a REND venom: outdoors
                 or with a lightwall in the room; how long is the darkshade clock (ataxia/023: 22 s with a wall, 60 s by day).

    ONE ROUND (the records; kb/raw/abadmin/dragoncraft_*.txt):
      REND <target> <venom>           balance, 2.50 s (record 1557; "significantly faster" without a limb). One venom.
      DRAGONCURSE <target> <aff> <s>  the DELAYED curse (record 1573): no equilibrium, "may only be invoked
                                      periodically", one awaiting curse a target. aff is one of paralysis, impatience,
                                      sensitivity, asthma, stupidity, weariness, recklessness.
      BREATHGUST <target>             equilibrium, 2.50 s, knocks the target down (record 1546).
      DEVOUR <target>                 balance (record 1561): the finisher.
    Another player's Dragon (Zaphael, kb/raw/logs/ours/2026-10-27_135412_Tabethys.log rows 7744-7746, 8051-8053 and
    17 more curse lines) sent exactly this round: a rend, a delayed curse and a breathgust in each balance, the curse every round.

    So a round has TWO slots that give afflictions: the rend's venom and the curse. Impatience comes only from the curse
    (no venom gives it: kb/classes/venom-gaps.md), so the Dragon gives every truelock piece by itself, and the class
    blockers weariness, stupidity, recklessness (by the curse or a venom) and voyria (by a venom): no handaxe (R4). It
    CANNOT give haemophilia (Magi, Sylvan: notechis cannot go on a weapon) or confusion (Psion): against those classes
    the hardlock devours (R.blockerOurs; the PM's ruling of 2026-12-17), and dragon/002 says so once.

    This file is PURE: every function reads a view table and returns a value; it sends nothing and writes no state.
    tools/sim/dragon/dragon_sim.py loads THIS file, so the simulator measures the code that ships. dragon/002 calls it.

    view = { held = { aff = true }, blocker = the target's class blocker or nil, curseReady = bool,
             outdoors = true | false | nil (nil: the room is not read), lightwall = bool,
             darkFor = seconds darkshade has been held or nil }
]]--

dragonRoutes = dragonRoutes or {}
local R = dragonRoutes

-- REND: 2.50 s of balance, BASE (kb/raw/abadmin/dragoncraft_rend_1557.txt). Our own Dragon round is not measured.
R.REND = 2.5
-- The delay we ask of the curse: the shortest the record allows ("between one and ten seconds", record 1573).
R.CURSE_DELAY = 1
-- From the truelock to the devour's end, MODEL: no log has our devour or its time. The record says a devour that
-- takes under six seconds cannot be interrupted by paralysis or a knockdown (record 1561). Live check 433.
R.DEVOUR_AFTER = 6.0
-- The seconds one missing truelock piece adds to the lock's distance: a MODEL weight (the Serpent's; the victim cures
-- a piece while we give the next). Only the darkshade lead reads it.
R.LOCK_ROUND = 3.0

R.TRUELOCK = { "impatience", "paralysis", "asthma", "slickness", "anorexia" }
-- The order the solo round wants the pieces in, and the piece each waits for (GATES: anorexia after impatience, which
-- shuts focus; slickness needs no gate here, because asthma comes before it and always takes the venom first). The simulation chose them
-- (.claude/classes/dragon.md, "The simulation"): PARALYSIS LAST. The engine's group order (paralysis second) sent curare
-- every round, the victim ate it at once, and no lock formed in any cell; this order stacks the pieces the victim cures
-- later and puts paralysis on at the end.
R.ORDER = { "impatience", "asthma", "slickness", "anorexia", "paralysis" }
R.GATES = { anorexia = "impatience" }
-- The venom a rend carries for each affliction (the Venom records; ataxia/001 venom_to_affliction).
R.VENOM = { paralysis = "curare", asthma = "kalmia", slickness = "gecko", anorexia = "slike", weariness = "vernalius",
  stupidity = "aconite", recklessness = "eurypteria", voyria = "voyria", darkshade = "darkshade",
  addiction = "vardrax", nausea = "euphorbia" }
-- What the delayed curse can give (record 1573).
R.CURSE = { paralysis = true, impatience = true, sensitivity = true, asthma = true, stupidity = true, weariness = true,
  recklessness = true }
-- The ginseng buffer a rend can carry, in order: one ginseng eat takes ONE held ginseng affliction at random
-- (kb/CONFLICTS.md #107), so each piece lowers the chance an eat takes darkshade.
R.BUFFER = { "addiction", "nausea" }

local function held(view, aff)
  return view and view.held and view.held[aff] and true or false
end

-- Darkshade's kill in the view's room: the darkshade clock (ataxia/023; view nil: the room now). nil indoors with no
-- lightwall, or with no clock loaded (tools/sim/dragon/dragon_sim.py loads ataxia/023 too).
function R.darkKill(view)
  if not ataxia_darkshadeClock then return nil end
  local cond
  if view then cond = { lightwall = view.lightwall == true, outdoors = view.outdoors } end
  return (ataxia_darkshadeClock(cond))
end

-- Where the darkshade clock runs: outdoors, or a lightwall in the room (also indoors: ataxia/023).
local function darkRoom(view)
  return view ~= nil and (view.outdoors == true or view.lightwall == true)
end

--- "truelock" (the five pieces and the blocker, when it is ours to give), "hardlock" (the five), "softlock" (asthma, slickness, anorexia) or
--- "none": the engine's lockLevel (ataxia/012) on a board of true or false.
--- Can the Dragon give this class blocker? (a venom on the rend, or the curse). haemophilia and confusion: no.
function R.blockerOurs(b)
  return b ~= nil and (R.VENOM[b] ~= nil or R.CURSE[b] ~= nil)
end

--- The blocker the lock waits for: the target's, when the Dragon can give it; nil otherwise.
local function lockBlocker(view)
  local b = view and view.blocker
  if b and R.blockerOurs(b) then return b end
  return nil
end

function R.level(view)
  local soft = held(view, "asthma") and held(view, "slickness") and held(view, "anorexia")
  local hard = soft and held(view, "impatience") and held(view, "paralysis")
  -- A blocker we cannot give (haemophilia, confusion) does not hold the devour back: the hardlock devours.
  local b = lockBlocker(view)
  local tru = hard and (not b or held(view, b))
  return (tru and "truelock") or (hard and "hardlock") or (soft and "softlock") or "none"
end

--- The afflictions the solo round wants now, in order (R.ORDER), each a { aff, why }, with the gate that keeps a piece
--- from being cured at once (anorexia after impatience: focus is shut); then the class blocker.
function R.wants(view)
  local out = {}
  local function add(aff, why) out[#out + 1] = { aff = aff, why = why } end
  for _, aff in ipairs(R.ORDER) do
    local gate = R.GATES[aff]
    if not held(view, aff) and (not gate or held(view, gate)) then
      add(aff, gate and ("missing; " .. gate .. " is held") or "missing")
    end
  end
  local b = view and view.blocker
  if b and not held(view, b) and (R.VENOM[b] or R.CURSE[b]) then
    local isPiece = false
    for _, p in ipairs(R.TRUELOCK) do if p == b then isPiece = true end end
    if not isPiece then add(b, "the class blocker of the target") end
  end
  return out
end

--- Two slots from an ordered list of wanted afflictions ({ aff } each, or plain strings): the curse slot and the
--- venom slot. A piece only the curse gives takes the curse; a piece a venom gives takes the venom, and the curse when
--- the venom is taken. Returns curseAff, venomAff (each nil when nothing in the list fits).
function R.slots(list, curseReady)
  local curse, venom
  for _, w in ipairs(list or {}) do
    local aff = type(w) == "table" and w.aff or w
    if curse and venom then break end
    if aff ~= curse and aff ~= venom then
      if not R.VENOM[aff] then
        if R.CURSE[aff] and curseReady and not curse then curse = aff end
      elseif not venom then
        venom = aff
      elseif R.CURSE[aff] and curseReady and not curse then
        curse = aff
      end
    end
  end
  return curse, venom
end

--- The distance of each route in MODEL seconds (the kill factor), and the closer one. Darkshade counts only outdoors or
--- with a lightwall in the room.
function R.closest(view)
  local missing = 0
  for _, p in ipairs(R.TRUELOCK) do if not held(view, p) then missing = missing + 1 end end
  local b = lockBlocker(view)
  if b and not held(view, b) then missing = missing + 1 end
  -- Two slots a round: a missing piece costs half a round's weight.
  local lock = missing * R.LOCK_ROUND / 2 + R.DEVOUR_AFTER
  local dark = math.huge
  local kill = darkRoom(view) and R.darkKill(view) or nil
  if kill then
    if held(view, "darkshade") then dark = math.max(0, kill - (view.darkFor or 0))
    else dark = kill + R.REND end
  end
  return (dark < lock) and "darkshade" or "lock", lock, dark
end

--- The venom that serves the darkshade route now, or nil: darkshade itself, then a ginseng buffer piece. Outdoors (or a
--- lightwall in the room) only
--- and never under anorexia (no ginseng eat to beat, and the lock is near).
function R.darkLead(view)
  if not darkRoom(view) or held(view, "anorexia") then return nil end
  if not held(view, "darkshade") then return "darkshade" end
  for _, b in ipairs(R.BUFFER) do
    if not held(view, b) then return b end
  end
  return nil
end

--- The solo round: { main = "rend" | "devour", venomAff, curseAff, route, why }. The truelock devours. Otherwise the
--- wanted pieces fill the two slots. When the darkshade route is the closer one, its lead takes the venom (paralysis
--- first: a paralysed target cannot leave the room it dies in). An empty venom slot carries the darkshade lead outdoors
--- and curare otherwise (paralysis is the piece the tree and the eat take most); an empty curse slot backs up the
--- first truelock piece the venom does not carry, so a cure between the curse and its strike is undone.
function R.round(view)
  local level = R.level(view)
  local curseReady = view and view.curseReady and true or false
  local wants = R.wants(view)
  local route = R.closest(view)
  local r = { route = route, level = level }
  if level == "truelock" then
    r.main = "devour"
    r.why = "truelock: devour"
  else
    r.main = "rend"
  end
  local curse, venom = R.slots(wants, curseReady)
  local lead = R.darkLead(view)
  if r.main == "rend" and route == "darkshade" and lead and held(view, "paralysis") then
    -- The lead takes the venom; the curse takes the first wanted piece it can give.
    curse = nil
    if curseReady then
      for _, w in ipairs(wants) do
        if R.CURSE[w.aff] then curse = w.aff break end
      end
    end
    r.venomAff, r.why = lead, "darkshade route is closer: " .. lead
  else
    r.venomAff = venom
  end
  if r.main == "rend" and not r.venomAff then
    if lead then r.venomAff = lead else r.venomAff = "paralysis" end
  end
  if not curse and curseReady then
    for _, p in ipairs({ "impatience", "paralysis", "asthma" }) do
      if p ~= r.venomAff then curse = p break end
    end
  end
  -- No curse on a devour round (the review's M3): the devour is the round.
  r.curseAff = (curseReady and r.main ~= "devour") and curse or nil
  r.venom = r.main == "rend" and R.VENOM[r.venomAff] or nil
  if not r.why then
    r.why = string.format("%s: venom %s, curse %s", level, tostring(r.venomAff), tostring(r.curseAff or "not ready"))
  end
  return r
end

--- The piece table for the group truelock engine (ataxia/012, ataxiaGroupLock). Every piece costs one round, so the
--- engine's order (G.PIECES) decides; dragon/002 maps the picks onto the two slots with R.slots. Impatience needs the
--- curse ready.
function R.groupSpec(curseReady)
  local function curseOnly(aff)
    return { cmd = "dragoncurse " .. aff, curse = aff, clock = "free", cost = R.REND,
             needs = function() return curseReady and true or false, "the delayed curse is not ready" end }
  end
  local function both(aff)
    return { cmd = R.VENOM[aff], venom = R.VENOM[aff], curse = R.CURSE[aff] and aff or nil, clock = "bal", cost = R.REND }
  end
  return {
    class = "Dragon", slots = 2,
    pieces = { impatience = curseOnly("impatience"), paralysis = both("paralysis"), asthma = both("asthma"),
               slickness = both("slickness"), anorexia = both("anorexia"), weariness = both("weariness"),
               stupidity = both("stupidity"), recklessness = both("recklessness"), voyria = both("voyria") },
    universal = { darkshade = both("darkshade"), addiction = both("addiction"), nausea = both("nausea") },
    handaxe = false,
    onDamage = "devour on a truelock, else the solo round",
  }
end
