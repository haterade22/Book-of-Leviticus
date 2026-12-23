--[[mudlet
type: script
name: PvE Defences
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

-- THE PvE KEEP-LIST (v4.7.708, the waste audit of 2026-12-16, rows 3, 7, 8 and 10).
--
-- While the bash curing set is in force (ataxia_pveListOn below), the defences named here are not kept up and not
-- raised again. Every PvP class set keeps its whole list; with no bash set installed nothing is shortened. The maintainer: "for some reason we keep curing blindness and
-- deafness when in tower and not leaving them alone" (2026-12-16). That "curing" was SSC raising the two
-- DEFENCES again (`curing priority defence blindness 25`, a RIFTEAT ARSENIC / CALAMINE each time; HELP 13.7.1:
-- "Arsenic  Gives blindness.", "Calamine  Gives deafness."), not a cure of an affliction: the affliction
-- priority of both is 26, never cure (kb/curing/server-side-curing.md).
--
-- The counts are OURS, from the four wades of 2026-12-15/16 (D:/LEVI-Data/.wades/raw): RIFTEAT ARSENIC 171,
-- RIFTEAT CALAMINE 202, LIFEVISION 17 (3.11 s of equilibrium each), SHROUD 6 (1.60-1.78 s), DEATHSIGHT 15,
-- SIP LEVITATION 15. Each name, and why it may go:
--   * blindness, deafness: we keep the mindseye tattoo ("See while blind, hear while deaf", HELP 9.65), and the
--     basilisk petrified us WITH blindness and mindseye up (.wades/deaths/2026-12-09_135637.md). The fire scald
--     and ablaze triggers already drop blindness (unknown_checks/005, 006). Blind without mindseye, the explorer
--     sees no room (mnemosyne/008); not blind, that case cannot arise.
--   * lifevision: an anti-illusion defence ("reduces the effectiveness of the lifevision defence", the talisman
--     of obfuscation); no tower affix or denizen uses illusions (kb/mechanics/mnemosyne-affixes.md: none).
--   * shroud, deathsight: information for PvP: who we are, who died. A ripple is ours alone unless a player invades
--     (WADE INVADE, HELP 14.12), and his first blow releases the bash set into his class set (ataxia_pveAttacked).
--   * levitation, only while we own a flying power (ring of flying, misc_scripts/033): HELP 6.2 makes it the
--     rescue for one "who does not have the ability to fly". In the four wades it did not stop a slip on the ice
--     (58 on foot, 228 mounted, while levitating) nor the earth's launch (18 of 18 while levitating).
-- NOT on the list, on purpose: the cloak tattoo. A manifested nightmare summoned us back into its room in two
-- deaths (kb/raw/live/survey_silence_death_2026-12-03.txt:33, .wades/deaths/2026-12-10_133835.md), and whether
-- the cloak stops a denizen's summons is not known. `aconfig pvedefs add cloak` puts it on.
--
-- One switch: `aconfig pvedefs` (status and the list), `on|off`, `add <def>`, `remove <def>`, `reset`.
-- Every skip writes one decision-log row with its reason, once per change of the list or of PvE/PvP.

ataxia = ataxia or {}
ataxiaTemp = ataxiaTemp or {}

ataxia_PVE_DEFENCE_DEFAULT = { "blindness", "deafness", "deathsight", "levitation", "lifevision", "shroud" }

ataxia_PVE_DEFENCE_WHY = {
  blindness  = "mindseye lets us see while blind, and the basilisk petrified us with both up",
  deafness   = "mindseye lets us hear while deaf; a sound-blocker for PvP",
  lifevision = "anti-illusion; no tower denizen or affix casts illusions",
  shroud     = "hides who we are; only an invader sees us in a ripple, and his attack restores it",
  deathsight = "senses deaths; information for PvP",
  levitation = "we own a flying power; in our wades it stopped no ice slip and no launch",
}

-- GMCP and SSC name some defences otherwise than the defup lists do (deffing/_groups buildDefsTable).
local SAME = { levitating = "levitation" }

local function key(def)
  def = tostring(def or ""):lower()
  return SAME[def] or def
end

function ataxia_pveDefenceSettings()
  ataxia.settings = ataxia.settings or {}
  local s = ataxia.settings.pveDefences
  if type(s) ~= "table" then
    s = {}
    ataxia.settings.pveDefences = s
  end
  if s.on == nil then s.on = true end
  if type(s.skip) ~= "table" then
    s.skip = {}
    for _, d in ipairs(ataxia_PVE_DEFENCE_DEFAULT) do s.skip[d] = true end
  end
  return s
end

-- PvE now: the basher runs, or we stand in Mnemosyne (the tower holds it between ripples too). Returns the
-- answer and its reason.
function ataxia_pveMode()
  local b = ataxiaBasher
  if b and b.enabled then return true, "the basher runs" end
  if b and b.inMnemosyne == true then return true, "we are in Mnemosyne" end
  return false, "no basher and not in the tower"
end

-- THE SHORT LIST LIVES ONLY IN THE BASH CURING SET (the coordinator's decision, second review of v4.7.706). A PvP
-- class set is never shortened: a list written there outlived a Mudlet restart (the note was on ataxiaTemp, the
-- game kept the list) and a `basher on` in a fight. So a defence is left down only while the bash set is the set in
-- force, for the list writes and for our own raises alike. THE ONE TEST (third review of v4.7.706): every reader
-- calls this one function (the keepers, checkSSCErrors, systemDefup, `aconfig pvedefs`, the reapply, ENDURE).
-- In force = the profile is active, the server is not `away` on another set (a login's switch to normal, login/001;
-- classDetect's two-attacker switch, ataxia/002 ataxia_switchCuringsetSend), and the bash set is KNOWN to exist
-- (ataxia_curingsetHas == true; unknown writes the whole list). Returns the answer and, when false, why.
function ataxia_pveListOn()
  local s = ataxia.settings and ataxia.settings.bashcuring
  if not (s and s.active == true) then return false, "the bash curing set is not active" end
  if s.away then return false, "the server is on the " .. tostring(s.away) .. " set, not the bash set" end
  if s.setUnknown then return false, "the curing set is unknown (a switch the game did not answer)" end
  if not (ataxia_curingsetHas and ataxia_curingsetHas(s.setname or "bash") == true) then
    return false, "the bash set is not known to exist (curingsets)"
  end
  return true
end

-- Is `def` left down now? `pve` overrides the answer (the bash profile writes its set as it switches to it).
-- Returns true and the reason, or false.
function ataxia_pveSkipsDefence(def, pve)
  local k = key(def)
  local s = ataxia_pveDefenceSettings()
  if not s.on or not s.skip[k] then return false end
  if pve == nil then pve = ataxia_pveListOn() end
  if not pve then return false end
  if k == "levitation" and not (ataxia_artefact and ataxia_artefact("flying")) then
    return false -- no wings: levitation is the rescue from the sky (HELP 6.2)
  end
  return true, ataxia_PVE_DEFENCE_WHY[k] or "on the PvE list (aconfig pvedefs)"
end

-- One decision-log row per change: a new reason for a key, or a change between PvE and PvP. `system` names the row
-- in the decision log (default "defences").
function ataxia_pveNote(what, why, system)
  ataxiaTemp = ataxiaTemp or {}
  local mode = ataxia_pveMode() and "pve" or "pvp"
  if ataxiaTemp.pveNotedMode ~= mode then
    ataxiaTemp.pveNoted, ataxiaTemp.pveNotedMode = {}, mode
  end
  ataxiaTemp.pveNoted = ataxiaTemp.pveNoted or {}
  if ataxiaTemp.pveNoted[what] == why then return false end
  ataxiaTemp.pveNoted[what] = why
  if ataxia_decision then ataxia_decision(system or "defences", "skip " .. what, why) end
  return true
end

-- Splits `names` (a list) into those kept and those left down; notes the skipped ones once.
function ataxia_pveFilterDefences(names, pve)
  local kept, skipped, whys = {}, {}, {}
  for _, def in ipairs(names) do
    local skip, why = ataxia_pveSkipsDefence(def, pve)
    if skip then
      skipped[#skipped + 1] = def
      whys[#whys + 1] = def .. ": " .. why
    else
      kept[#kept + 1] = def
    end
  end
  if #skipped > 0 then
    ataxia_pveNote(table.concat(skipped, ","), "PvE keep-list (aconfig pvedefs): " .. table.concat(whys, "; "))
  end
  return kept, skipped
end

-- A METABOLISE skipped in PvE (deffing/001 ataxia_metaboliseSkip) is owed, and sent once when PvE ends (the basher
-- stops outside the tower, or we leave it) or a player attacks us (`attacker class detected`; an invasion counts).
-- No defence list is restored here: the short list is only ever in the bash set, whose release writes the whole
-- list into the set it returns to (ataxia/008 ataxia_bashProfileOff).
local function owedMetabolise(why)
  if ataxiaTemp.metaboliseOwed and ataxia_metabolise then ataxia_metabolise(why) end
end

function ataxia_pveEnded()
  ataxiaTemp = ataxiaTemp or {}
  if ataxia_pveMode() then return false, "still PvE" end
  owedMetabolise("pve ended")
  return true
end

-- A player attacks us while the bash set is active: classDetect could not switch (it returns while the bash set owns
-- the curingset), and its later hits only refresh the timer. So the bash set is released here, into the attacker's
-- class set with the whole list, in one write (ataxia/008 ataxia_bashProfileOff reads classDetect.state). In the tower
-- too: HELP 14.12 says a wade is "a solitary one", but the same file has WADE INVADE ("begin channeling to invade
-- the target's ripple", kb/raw/help/14.12_the-trials-of-mnemosyne.txt:122), so a player can reach us there. Also
-- on a refreshed blow (classDetect.setAttackerClass), when the set was armed during his fight. The bash set comes back
-- only on a wade-progress line or `basher on`, 60 s after the last player's blow (ataxia/008 ataxia_bashProfileOn).
--
-- THE ONE PLAYER-HIT FUNCTION (fifth review of v4.7.706). Every path that means "a player hit us" calls it: classDetect's
-- noteHit (the class triggers, through setAttackerClass), its refresh branch and its event, and ataxiaDanger.hit
-- (misc_scripts/036), which also takes the lines that name no class (determine_class/032_Someone_Hit_Us). It stamps the
-- clock that keeps the bash set from arming (ataxia_playerHitRecent) and releases a bash set that is active. `cls` is
-- the attacker's class when the line named one.
function ataxia_pveAttacked(who, cls)
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.playerHitAt = getEpoch and getEpoch() or os.time()
  if ataxia_bashProfileActive and ataxia_bashProfileActive() and ataxia_bashProfileOff then
    ataxia_bashProfileOff("attack", who, cls)
  end
  owedMetabolise("attacked")
  return true
end

-- The event `attacker class detected` (class_detect/001): (event, name, class).
function ataxia_pveOnAttackerEvent(_, who, cls)
  return ataxia_pveAttacked(who, cls)
end

-- A player hit in the last `secs` s? Since a login with no hit yet, the login counts as one (the fifth review: after a
-- login the clock was empty and the bash set could arm at once). Returns the answer and the age.
function ataxia_playerHitRecent(secs)
  ataxiaTemp = ataxiaTemp or {}
  local at = tonumber(ataxiaTemp.playerHitAt)
  local login = tonumber(ataxiaTemp.pveLoginAt)
  if login and (not at or at < login) then at = login end
  if not at then return false end
  local age = (getEpoch and getEpoch() or os.time()) - at
  if age >= 0 and age < (tonumber(secs) or 60) then return true, age end
  return false, age
end

-- At login the server keeps whatever set and list it had. Six classes switch to normal and write the list
-- (login/001 ataxia_loginCuringsetNormal); every other class gets the whole list here, once, unless the bash set is
-- the set in force (a reconnect inside the tower).
function ataxia_pveLoginList()
  ataxiaTemp = ataxiaTemp or {}
  if ataxiaTemp.loginListWritten then return false, "the login already wrote the list" end
  if ataxia_pveListOn() then return false, "the bash set is in force" end
  ataxiaTemp.loginListWritten = true
  if ataxia_reapplyDefencePriorities then ataxia_reapplyDefencePriorities(false) end
  return true
end

ataxiaTemp = ataxiaTemp or {}
ataxiaTemp.pveDefenceHandlers = ataxiaTemp.pveDefenceHandlers or {}
local function reg(event, fnName)
  local h = ataxiaTemp.pveDefenceHandlers
  if h[event] then pcall(killAnonymousEventHandler, h[event]) end
  h[event] = registerAnonymousEventHandler(event, fnName)
end
reg("basher disabled", "ataxia_pveEnded")
reg("mnemosyne left", "ataxia_pveEnded")
reg("attacker class detected", "ataxia_pveOnAttackerEvent")

-- ENDURE (ABADMIN 3111): "the bloodroot herb or magnesium mineral will always cure paralysis before other
-- afflictions". The bash curing set already cures paralysis at 2 (ataxia/008), so while that set is on ENDURE
-- orders nothing new, and the game queues it on balance ("endure was added to your balance queue.", 113 of 178
-- sends in four wades). The reason, or nil (PvP, or no bash set: ENDURE goes as before).
function ataxia_endureSkip()
  local s = ataxia_pveDefenceSettings()
  if not s.on then return nil end
  if not ataxia_pveListOn() then return nil end
  return "the bash curing set cures paralysis at 2 already; ENDURE only orders bloodroot to cure paralysis first (ABADMIN 3111)"
end

local function sorted(set)
  local out = {}
  for k, v in pairs(set) do if v then out[#out + 1] = k end end
  table.sort(out)
  return out
end

function ataxia_pveDefenceStatus()
  local s = ataxia_pveDefenceSettings()
  local pve, why = ataxia_pveMode()
  if not ataxiaEcho then return end
  ataxiaEcho("PvE keep-list: " .. (s.on and "<green>ON" or "<red>OFF") .. "<reset> -- now "
    .. (pve and "<green>PvE" or "<white>PvP") .. "<reset> (" .. why .. ").")
  for _, d in ipairs(sorted(s.skip)) do
    local note = ataxia_PVE_DEFENCE_WHY[d] or "added by hand"
    if d == "levitation" and not (ataxia_artefact and ataxia_artefact("flying")) then
      note = "kept: no flying power is known"
    end
    cecho("\n  <NavajoWhite>" .. d .. string.rep(" ", math.max(1, 12 - #d)) .. "<DimGrey>" .. note)
  end
  cecho("\n  <DimGrey>Not kept while the bash curing set is in force (aconfig bashcuring): "
    .. (ataxia_pveListOn() and "<green>it is now" or "<white>it is not now") .. "<DimGrey>. PvP sets keep them all. "
    .. "aconfig pvedefs on|off|add|remove|reset\n")
end

function ataxia_pveDefenceCommand(sub, arg)
  local s = ataxia_pveDefenceSettings()
  sub = tostring(sub or ""):lower()
  arg = key(arg)
  if sub == "on" or sub == "off" then
    s.on = (sub == "on")
  elseif sub == "add" and arg ~= "" then
    s.skip[arg] = true
  elseif sub == "remove" and arg ~= "" then
    s.skip[arg] = nil
  elseif sub == "reset" then
    s.skip = nil
    ataxia_pveDefenceSettings()
  elseif sub ~= "" and sub ~= "status" then
    if ataxiaEcho then ataxiaEcho("Usage: aconfig pvedefs [on|off|add <defence>|remove <defence>|reset]") end
    return false
  end
  if sub ~= "" and sub ~= "status" then
    if ataxia_saveSettings then ataxia_saveSettings(false) end
    -- In the tower, the set we hunt in gets the new list now.
    if ataxia_pveListOn() and ataxia_reapplyDefencePriorities then
      ataxia_reapplyDefencePriorities(true)
    end
  end
  ataxia_pveDefenceStatus()
  return true
end
