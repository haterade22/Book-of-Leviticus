--[[mudlet
type: script
name: Setup Wizard
hierarchy:
- Levi_Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
]]--

---------------------------------------------------------------------------
-- Ataxia Setup Wizard
-- Provides "levi setup" command for guided system configuration.
-- All settings are persisted via ataxia_saveSettings().
---------------------------------------------------------------------------

leviSetup = leviSetup or {}

-- ── colour shortcuts ────────────────────────────────────────────────────
local H  = "<dark_orchid>"       -- header / divider
local HL = "<light_slate_blue>"  -- highlight / label
local V  = "<NavajoWhite>"       -- value text
local G  = "<green>"             -- enabled / good
local R  = "<red>"               -- disabled / bad
local W  = "<white>"             -- white
local D  = "<dim_grey>"          -- dim / hint

-- ── helpers ─────────────────────────────────────────────────────────────
local function header(title)
  local bar = string.rep(utf8.char(9472), 50)
  cecho("\n" .. H .. bar)
  cecho("\n" .. HL .. "  " .. title)
  cecho("\n" .. H .. bar .. "\n")
end

local function row(label, value, hint)
  local pad = string.rep(" ", math.max(1, 22 - #label))
  cecho("\n  " .. V .. label .. pad .. W .. tostring(value or "nil"))
  if hint then cecho("  " .. D .. "(" .. hint .. ")") end
end

local function boolStr(val)
  if val then return G .. "ON" else return R .. "OFF" end
end

local function save()
  ataxia_saveSettings(false)
end

-- One number out of `40`, `40%`, `40 %` or `3s`: nil when it is none or outside lo..hi. Until v4.7.806 `fleepct 40%` stored nothing and
-- said "set to 40%%", and the flee line fell back to 25.
local function numberIn(val, lo, hi)
  local n = tonumber((val:gsub("%s*[%%s]$", "")))
  if not n or n < lo or n > hi then return nil end
  return n
end

-- The line where the basher leaves, as it is read (basher/001, dangerLevel): a percent of our maximum. Reads only.
local function fleeLine()
  local pct = tonumber(ataxiaBasher.fleeThresholdPct)
  local max = tonumber(ataxia.vitals and ataxia.vitals.maxhp) or 0
  if pct then return pct .. "%", max > 0 and ("about " .. math.floor(max * pct / 100) .. " health") or "of your maximum health" end
  local hp = tonumber(ataxiaBasher.fleeThreshold)
  if hp then return hp .. " health", "a percent as soon as the prompt shows your maximum" end
  return "25%", "the default"
end

local function hint(text)
  cecho("\n  " .. D .. text)
end

-- ── dispatch ────────────────────────────────────────────────────────────
function leviSetup.dispatch(args)
  args = (args or ""):match("^%s*(.-)%s*$")  -- trim

  local cmd = args:match("^(%S+)")
  local rest = args:match("^%S+%s+(.+)$") or ""

  if not cmd or cmd == "" then
    leviSetup.showMenu()
  elseif cmd == "class"      then leviSetup.setupClass(rest)
  elseif cmd == "separator" or cmd == "sep" then leviSetup.setupSeparator(rest)
  elseif cmd == "weapons"    then leviSetup.setupWeapons(rest)
  elseif cmd == "basher"     then leviSetup.setupBasher(rest)
  elseif cmd == "sipping" or cmd == "sip" then leviSetup.setupSipping(rest)
  elseif cmd == "tracking"   then leviSetup.setupTracking(rest)
  elseif cmd == "gui"        then leviSetup.setupGui(rest)
  elseif cmd == "ndb"        then leviSetup.setupNdb(rest)
  elseif cmd == "combat"     then leviSetup.setupCombat(rest)
  elseif cmd == "slc"        then leviSetup.setupSlc(rest)
  elseif cmd == "mount"      then leviSetup.setupMount(rest)
  elseif cmd == "artefacts" or cmd == "arties" then leviSetup.setupArtefacts(rest)
  elseif cmd == "earrings"   then leviSetup.setupEarrings(rest)
  elseif cmd == "status"     then leviSetup.showStatus()
  elseif cmd == "install"    then leviSetup.setupInstall(rest)
  elseif cmd == "guide"      then leviSetup.setupGuide(rest)
  elseif cmd == "reporting" or cmd == "report" then leviSetup.setupReporting(rest)
  elseif cmd == "save"       then save(); ataxiaEcho("Settings saved.")
  elseif cmd == "tutorial"   then ataxiaTutorial.dispatch(rest)
  else
    ataxiaEcho("Unknown setup command: " .. W .. cmd)
    cecho("\n  " .. V .. "Type " .. HL .. "levi setup" .. V .. " for a list of commands.")
  end
end

-- ═══════════════════════════════════════════════════════════════════════
-- MAIN MENU
-- ═══════════════════════════════════════════════════════════════════════
function leviSetup.showMenu()
  header("The Book of Leviticus: Setup Wizard")
  cecho("\n  " .. V .. "New here? " .. HL .. "levi tutorial" .. V .. " teaches the package one short lesson at a time:")
  cecho("\n  " .. V .. "setup, hunting, the Mnemosyne, duels and group fights.\n")
  cecho("\n  " .. V .. "Configure your system with these commands:\n")

  local cmds = {
    {"levi setup class",     "Your class (the game tells us; nothing to set)"},
    {"levi setup separator", "Command separator (now: " .. (ataxia.settings.separator or ";") .. ")"},
    {"levi setup weapons",   "Weapon, staff and shield IDs (scan, set, confirm)"},
    {"levi setup mount",     "Set your mount/companion name"},
    {"levi setup artefacts", "Configure artefact IDs (pendant, belt, etc.)"},
    {"levi setup earrings",  "Configure travel earring locations"},
    {"levi setup basher",    "Basher settings (flee, gold pack, etc.)"},
    {"levi setup sipping",   "Health/mana sip thresholds"},
    {"levi setup tracking",  "Affliction tracking (display)"},
    {"levi setup combat",    "Combat toggles (partyrelay, looting, etc.)"},
    {"levi setup slc",       "Self Limb Counter (parry, shield, alerts, etc.)"},
    {"levi setup gui",       "Toggle the GUI on/off"},
    {"levi setup ndb",       "Name Database highlighting colours"},
    {"levi setup install",   "First-time install (atinstall, abinstall, aninstall)"},
    {"levi setup guide",     "List of settings to change (core, basher, ndb)"},
    {"levi setup save",      "Save your settings now"},
    {"levi setup reporting", "Mnemosyne run tracker (token, auto on/off)"},
    {"levi setup status",    "Show all current settings at a glance"},
  }

  for _, c in ipairs(cmds) do
    cecho("\n  " .. HL .. c[1])
    local pad = string.rep(" ", math.max(1, 24 - #c[1]))
    cecho(pad .. D .. c[2])
  end

  hint("\n  Settings save when you change them here, and when you disconnect.")
  cecho("\n")
end

-- ═══════════════════════════════════════════════════════════════════════
-- MNEMOSYNE RUN TRACKER
-- ═══════════════════════════════════════════════════════════════════════
function leviSetup.setupReporting(rest)
  -- Always operate on the persistent config table so token/toggle edits save.
  ataxia.settings = ataxia.settings or {}
  ataxia.settings.reporting = ataxia.settings.reporting
    or { enabled = false, contemplate = true, url = "http://104.128.56.238:8000" }
  local c = ataxia.settings.reporting
  local sub = (rest:match("^(%S+)") or ""):lower()
  local val = rest:match("^%S+%s+(.+)$") or ""

  if sub == "token" then
    if val == "" then
      ataxiaEcho("Usage: levi setup reporting token <token>")
    else
      c.token = val
      save()
      ataxiaEcho("Mnemosyne token saved.")
    end
    return
  elseif sub == "on" then
    c.enabled = true; save(); ataxiaEcho("Mnemosyne auto-reporting ON.")
    return
  elseif sub == "off" then
    c.enabled = false; save(); ataxiaEcho("Mnemosyne auto-reporting OFF.")
    return
  elseif sub == "test" then
    if ataxia.mnemosyne then ataxia.mnemosyne.testHealth() end
    return
  end

  header("Mnemosyne Run Tracker")
  row("Server", c.url or "-")
  row("Token", c.token and "set" or "not set")
  row("Auto reporting", boolStr(c.enabled))
  row("Auto-contemplate", boolStr(c.contemplate))
  cecho("\n")
  hint("levi setup reporting token <token>   Save your API token")
  hint("levi setup reporting on | off        Toggle automatic reporting")
  hint("levi setup reporting test            Ping the server (/health)")
  hint("Or use the mnem alias: mnem token <t>, mnem on, mnem status, mnem test")
  cecho("\n")
end

-- ═══════════════════════════════════════════════════════════════════════
-- CLASS SETUP
-- ═══════════════════════════════════════════════════════════════════════
-- Read only since v4.7.806. The game names the class at each login and at each change; a class that was typed here lasted until the next
-- vitals line and went into a setting that one reader (the self limb counter's class defences) used in place of the real one.
function leviSetup.setupClass(rest)
  header("Class")
  row("Class", (gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class) or "not known yet: log in first")
  cecho("\n\n  " .. V .. "The game tells us your class at each login and at each change. There is nothing to set.")
  cecho("\n")
end

-- ═══════════════════════════════════════════════════════════════════════
-- SEPARATOR
-- ═══════════════════════════════════════════════════════════════════════
-- Also said by `aconfig separator` (2026-12-24: the page called ;; "the Achaea default" and showed it as the example).
leviSetup.SEPARATOR_WARNING = "<yellow>Keep the ;<NavajoWhite> unless you know why not: many rounds are written with it, and the game splits on what "
  .. "CONFIG COMMANDSEPARATOR says, which this setting does not change. Back: <green>levi setup separator default<NavajoWhite>"
-- "default" is the ; for a player whose Mudlet cuts a typed line at each ; (then `separator ;` comes here empty).
function leviSetup.separatorWord(word)
  return tostring(word):lower() == "default" and ";" or word
end
function leviSetup.setupSeparator(rest)
  if rest and rest ~= "" then
    rest = leviSetup.separatorWord(rest)
    ataxia.settings.separator = rest
    save()
    ataxiaEcho("Separator set to: " .. W .. rest)
    if rest ~= ";" then ataxiaEcho(leviSetup.SEPARATOR_WARNING) end
    return
  end

  header("Command Separator")
  row("Current separator", ataxia.settings.separator or ";")

  cecho("\n\n  " .. V .. "The separator joins multiple commands in one line.")
  cecho("\n  " .. V .. "Keep the " .. W .. ";" .. V .. " that atinstall set in the game: the combat code is written with it.")
  cecho("\n\n  " .. HL .. "levi setup separator <sep>")
  hint("  the ; again: levi setup separator default")
  cecho("\n")
end

-- ═══════════════════════════════════════════════════════════════════════
-- WEAPONS
-- ═══════════════════════════════════════════════════════════════════════
function leviSetup.setupWeapons(rest)
  local cmd = rest:match("^(%S+)")
  local cmdRest = rest:match("^%S+%s+(.+)$") or ""

  -- levi setup weapons scan
  if cmd == "scan" then
    if ataxia.scanWeapons then
      ataxia.scanWeapons()
    else
      ataxiaEcho("Weapon detection not loaded.")
    end
    return
  end

  -- levi setup weapons confirm
  if cmd == "confirm" then
    if ataxia.confirmWeapons then
      ataxia.confirmWeapons()
    else
      ataxiaEcho("Weapon detection not loaded.")
    end
    return
  end

  -- levi setup weapons swap <slot1> <slot2>
  if cmd == "swap" then
    local s1, s2 = cmdRest:match("^(%S+)%s+(%S+)$")
    if s1 and s2 and ataxia.swapWeaponSlots then
      ataxia.swapWeaponSlots(s1, s2)
    else
      ataxiaEcho("Usage: " .. W .. "levi setup weapons swap <slot1> <slot2>")
    end
    return
  end

  -- levi setup weapons set <slot> <id>  (or legacy: levi setup weapons <slot> <id>)
  local slot, id
  if cmd == "set" then
    slot, id = cmdRest:match("^(%S+)%s+(%S+)$")
  else
    slot, id = rest:match("^(%S+)%s+(%S+)$")
  end

  if slot and id then
    slot = slot:lower()
    -- Normalize legacy slot names
    if slot == "scim1" then slot = "weapon1" end
    if slot == "scim2" then slot = "weapon2" end
    if slot == "baxe" then slot = "battleaxe" end

    if not ataxia.weaponSlotKnown(slot) then
      ataxiaEcho(R .. "No slot " .. W .. slot .. R .. ". The slots: " .. W .. table.concat(ataxia.weaponSlots, ", "))
      return
    end
    ataxia.setWeapons({ [slot] = id })
    ataxiaEcho(slot .. " set to: " .. W .. id)
    return
  end

  -- No subcommand: show current weapons + help
  header("Weapon Configuration")

  local weapons = ataxia.settings.weapons or {}
  local allSlots = ataxia.weaponSlots or {}

  cecho("\n  " .. HL .. "Current weapon IDs:\n")
  local hasAny = false
  for _, s in ipairs(allSlots) do
    if weapons[s] then
      row(s, weapons[s])
      hasAny = true
    end
  end
  if not hasAny then
    cecho("\n  " .. D .. "(no weapons configured)")
  end

  cecho("\n\n  " .. V .. "Commands:")
  cecho("\n  " .. HL .. "levi setup weapons scan" .. D .. "            Auto-detect from WEAPONLIST")
  cecho("\n  " .. HL .. "levi setup weapons set <slot> <id>" .. D .. " Set a weapon slot")
  cecho("\n  " .. HL .. "levi setup weapons swap <s1> <s2>" .. D .. "  Swap two slots")
  cecho("\n  " .. HL .. "levi setup weapons confirm" .. D .. "         Save scan results")
  cecho("\n")
  cecho("\n  " .. D .. "Slots: " .. table.concat(allSlots, ", ", 1, math.min(7, #allSlots)))
  if #allSlots > 7 then cecho(",\n  " .. D .. "       " .. table.concat(allSlots, ", ", 8)) end
  hint("  e.g.: levi setup weapons set weapon1 scimitar405403")
  hint("  A Magi sets staff and shield. The scan does not list shields, so set that one by hand.")
  hint("  No shield? levi setup weapons set shield none")
  hint("  Recommended: levi setup weapons scan")
  cecho("\n")
end

-- ═══════════════════════════════════════════════════════════════════════
-- MOUNT
-- ═══════════════════════════════════════════════════════════════════════
function leviSetup.setupMount(rest)
  if rest and rest ~= "" then
    ataxia.settings.user = ataxia.settings.user or {}
    ataxia.settings.user.mount = rest
    save()
    ataxiaEcho("Mount set to: " .. W .. rest)
    return
  end

  header("Mount / Companion")

  local current = (ataxia.settings.user and ataxia.settings.user.mount) or "not set"
  row("Mount name", current)

  cecho("\n\n  " .. V .. "Set your mount/companion name:")
  cecho("\n  " .. HL .. "levi setup mount <name>")
  hint("  e.g.: levi setup mount impastus")
  hint("  Used by: flying, dragonform, urn, steed triggers")
  cecho("\n")
end

-- ═══════════════════════════════════════════════════════════════════════
-- ARTEFACTS
-- ═══════════════════════════════════════════════════════════════════════
function leviSetup.setupArtefacts(rest)
  local slot, id = rest:match("^(%S+)%s+(%S+)$")

  if slot and id then
    ataxia.settings.user = ataxia.settings.user or {}
    ataxia.settings.user.artefacts = ataxia.settings.user.artefacts or {}
    local validSlots = {pendant = true, bracelet = true, belt = true, ring = true}
    if validSlots[slot] then
      ataxia.settings.user.artefacts[slot] = id
      save()
      ataxiaEcho(slot .. " set to: " .. W .. id)
    else
      ataxiaEcho("Unknown artefact slot: " .. W .. slot)
      cecho("\n  " .. D .. "Valid slots: pendant, bracelet, belt, ring")
    end
    return
  end

  header("Artefact Configuration")

  local u = ataxia.settings.user or {}
  local a = u.artefacts or {}

  cecho("\n  " .. HL .. "Current artefact IDs:\n")
  row("pendant", a.pendant or "not set")
  row("bracelet", a.bracelet or "not set")
  row("belt", a.belt or "not set")
  row("ring", a.ring or "not set", "icewall ring")

  cecho("\n\n  " .. V .. "Set an artefact ID:")
  cecho("\n  " .. HL .. "levi setup artefacts <slot> <itemID>")
  hint("  e.g.: levi setup artefacts pendant pendant398551")
  hint("  e.g.: levi setup artefacts ring ring379683")
  hint("  Find IDs with: II pendant, II bracelet, etc.")
  cecho("\n")
end

-- ═══════════════════════════════════════════════════════════════════════
-- EARRINGS
-- ═══════════════════════════════════════════════════════════════════════
function leviSetup.setupEarrings(rest)
  if rest == "auto" then
    leviSetup.earringAutoStart()
    return
  end

  local location, id = rest:match("^(%S+)%s+(%S+)$")

  if location and id then
    ataxia.settings.user = ataxia.settings.user or {}
    ataxia.settings.user.artefacts = ataxia.settings.user.artefacts or {}
    ataxia.settings.user.artefacts.earrings = ataxia.settings.user.artefacts.earrings or {}
    location = location:lower()
    ataxia.settings.user.artefacts.earrings[location] = id
    save()
    leviSetup.earringAliases()
    ataxiaEcho("Earring for " .. W .. location .. V .. " set to: " .. W .. id)
    return
  end

  header("Travel Earring Configuration")

  local u = ataxia.settings.user or {}
  local a = u.artefacts or {}
  local e = a.earrings or {}

  local partners = leviSetup.earringPartners(e)
  cecho("\n  " .. HL .. "Current earring partners:\n")
  if #partners == 0 then
    row("(none)", "not set")
  end
  local aliasOf = {}
  for k, p in pairs(leviSetup.earringAliases()) do aliasOf[p] = "h" .. k end
  for _, p in ipairs(partners) do
    row(p, e[p], aliasOf[p] or "no alias")
  end

  cecho("\n\n  " .. V .. "Auto-configure all earrings:")
  cecho("\n  " .. HL .. "levi setup earrings auto")
  hint("  Sends EARRINGS and saves every partner it lists, replacing the old table")

  cecho("\n\n  " .. V .. "Set an earring manually:")
  cecho("\n  " .. HL .. "levi setup earrings <partner> <earringID>")
  hint("  e.g.: levi setup earrings arador earring87118")
  hint("  Find IDs with: EARRINGS")
  hint("  Travel: h + the first 3 letters of the partner (hara = arador)")
  cecho("\n")
end

-- ── earring auto-config ────────────────────────────────────────────────
-- An earring is paired with a PLAYER, and pairings change. The scan used to keep only the
-- partners in a fixed list of 9 names, so a re-paired earring (87118: Axios -> Arador) was
-- dropped, and the old entry stayed and sent us to the wrong partner (2026-11-11).

-- The saved partner names, sorted.
function leviSetup.earringPartners(tbl)
  local out = {}
  for p in pairs(tbl or {}) do out[#out + 1] = p end
  table.sort(out)
  return out
end

-- The partners whose name starts with `prefix` (case-blind), sorted.
function leviSetup.earringFind(prefix)
  local u = ataxia.settings and ataxia.settings.user
  local e = u and u.artefacts and u.artefacts.earrings or {}
  prefix = (prefix or ""):lower()
  local out = {}
  for _, p in ipairs(leviSetup.earringPartners(e)) do
    if p:sub(1, #prefix) == prefix then out[#out + 1] = p end
  end
  return out
end

-- Replace the saved table with a scan. Returns the removed entries as
-- { partner, id, now } (now = the partner that earring is paired with now, or nil).
function leviSetup.earringMerge(saved, results)
  local byId = {}
  for p, id in pairs(results) do byId[id] = p end
  local removed = {}
  for _, p in ipairs(leviSetup.earringPartners(saved)) do
    local id = saved[p]
    if results[p] ~= id then
      removed[#removed + 1] = { partner = p, id = id, now = byId[id] }
    end
  end
  for p in pairs(saved) do saved[p] = nil end
  for p, id in pairs(results) do saved[p] = id end
  return removed
end

-- Travel aliases: h + the first 3 letters of each saved partner (hara = arador).
-- One temporary alias per partner, so other words that start with h never match.
-- A prefix that another alias owns is reserved: `horn` is the horn alias.
leviSetup.EARRING_RESERVED = { orn = true }

function leviSetup.earringTravel(partner)
  local earring = ataxia.getEarring and ataxia.getEarring(partner)
  if not earring then
    ataxiaEcho("No earring saved for " .. partner .. ". Use: levi setup earrings auto")
    return
  end
  send("clearqueue all;queue add free travel to " .. partner .. " with " .. earring)
end

-- (Re)make the aliases from the saved table. Returns { prefix = partner } for the aliases made.
function leviSetup.earringAliases()
  for _, id in ipairs(leviSetup.earringAliasIds or {}) do killAlias(id) end
  leviSetup.earringAliasIds = {}
  local u = ataxia.settings and ataxia.settings.user
  local e = u and u.artefacts and u.artefacts.earrings or {}
  local byPrefix, made = {}, {}
  for _, p in ipairs(leviSetup.earringPartners(e)) do
    local k = p:sub(1, 3)
    byPrefix[k] = byPrefix[k] or {}
    table.insert(byPrefix[k], p)
  end
  for k, list in pairs(byPrefix) do
    if #list == 1 and #k == 3 and not leviSetup.EARRING_RESERVED[k] then
      local partner = list[1]
      local id = tempAlias("^h" .. k .. "$", function() leviSetup.earringTravel(partner) end)
      table.insert(leviSetup.earringAliasIds, id)
      made[k] = partner
    end
  end
  return made
end

if leviSetup.earringLoadHandler then killAnonymousEventHandler(leviSetup.earringLoadHandler) end
leviSetup.earringLoadHandler = registerAnonymousEventHandler("ataxia system loaded",
  function() leviSetup.earringAliases() end)
-- A reload of this script after the settings loaded raises no load event
if ataxia and ataxia.loaded then leviSetup.earringAliases() end

-- One EARRINGS row: "Earring#87118 (M) is paired with Arador."
function leviSetup.earringRecord(num, partner)
  local st = leviSetup.earringAuto
  if not st then return end
  st.results[partner:lower()] = "earring" .. num
end

function leviSetup.earringAutoCleanup()
  local st = leviSetup.earringAuto
  if not st then return end
  for _, tid in ipairs(st.triggers or {}) do
    killTrigger(tid)
  end
  if st.endTimer then killTimer(st.endTimer) end
  if st.dcHandler then killAnonymousEventHandler(st.dcHandler) end
  leviSetup.earringAuto = nil
end

function leviSetup.earringAutoStart()
  if leviSetup.earringAuto then
    ataxiaEcho("Earring auto-config already in progress.")
    return
  end

  leviSetup.earringAuto = {
    triggers = {},
    results = {},
    endTimer = nil,
    dcHandler = nil,
  }

  local st = leviSetup.earringAuto

  -- Cleanup on disconnect
  st.dcHandler = registerAnonymousEventHandler("sysDisconnectionEvent", function()
    if leviSetup.earringAuto then
      leviSetup.earringAutoCleanup()
    end
  end, true)

  ataxiaEcho("Scanning earrings...")

  -- Capture EARRINGS output: "Earring#87118 (M) is paired with Arador."
  local capTrig = tempRegexTrigger(
    [[Earring#(\d+).*is paired with (\w+)\.]],
    function()
      if not leviSetup.earringAuto then return end
      leviSetup.earringRecord(matches[2], matches[3])
      -- Reset end timer on each match
      if leviSetup.earringAuto.endTimer then killTimer(leviSetup.earringAuto.endTimer) end
      leviSetup.earringAuto.endTimer = tempTimer(2.0, function()
        leviSetup.earringAutoFinish()
      end)
    end
  )
  table.insert(st.triggers, capTrig)

  -- Timeout if no output at all
  st.endTimer = tempTimer(3.0, function()
    if leviSetup.earringAuto then
      leviSetup.earringAutoFinish()
    end
  end)

  send("EARRINGS", false)
end

function leviSetup.earringAutoFinish()
  local st = leviSetup.earringAuto
  if not st then return end

  -- Clean triggers
  for _, tid in ipairs(st.triggers) do
    killTrigger(tid)
  end
  st.triggers = {}
  if st.endTimer then killTimer(st.endTimer); st.endTimer = nil end

  -- Apply results: the scan REPLACES the table (an empty scan changes nothing)
  ataxia.settings.user = ataxia.settings.user or {}
  ataxia.settings.user.artefacts = ataxia.settings.user.artefacts or {}
  ataxia.settings.user.artefacts.earrings = ataxia.settings.user.artefacts.earrings or {}
  local saved = ataxia.settings.user.artefacts.earrings

  local partners = leviSetup.earringPartners(st.results)
  local count = #partners
  local removed = {}
  if count > 0 then
    removed = leviSetup.earringMerge(saved, st.results)
    save()
  end
  local made = leviSetup.earringAliases()
  local aliasOf = {}
  for k, p in pairs(made) do aliasOf[p] = "h" .. k end

  -- Display results
  header("Earring Auto-Configuration Results")

  if count > 0 then
    cecho("\n  " .. HL .. "Assigned " .. W .. count .. HL .. " earrings:\n")
    for _, p in ipairs(partners) do
      row(p, st.results[p], aliasOf[p] or "no alias")
    end

    if #removed > 0 then
      cecho("\n\n  " .. D .. "Removed:")
      for _, r in ipairs(removed) do
        local why = r.now and (r.id .. " now " .. r.now) or (r.id .. " not listed")
        cecho("\n  " .. D .. "  " .. r.partner .. " (" .. why .. ")")
      end
    end

    -- "no alias": two partners share the first 3 letters, or another alias owns the word
    for _, p in ipairs(partners) do
      if not aliasOf[p] then
        cecho("\n\n  " .. D .. "No alias for some partners. Use: TRAVEL TO <partner> WITH <earring>")
        break
      end
    end
  else
    cecho("\n  " .. R .. "No earring locations detected.")
    hint("  Set manually: levi setup earrings <location> <earringID>")
  end

  cecho("\n")
  leviSetup.earringAutoCleanup()
end

-- ═══════════════════════════════════════════════════════════════════════
-- BASHER
-- ═══════════════════════════════════════════════════════════════════════
function leviSetup.setupBasher(rest)
  local key, val = rest:match("^(%S+)%s+(.+)$")

  if key and val then
    if key == "goldpack" or key == "gold" then
      ataxiaBasher.goldPack = val
      save()
      ataxiaEcho("Gold pack set to: " .. W .. val)
      return
    elseif key == "flee" then
      local hp = numberIn(val, 1, 1000000)
      if not hp then ataxiaEcho(R .. "Flee at which health? A number above 0, e.g. " .. W .. "levi setup basher flee 2500") return end
      ataxiaBasher_setFleeHp(hp)
      save()
      local line, note = fleeLine()
      ataxiaEcho("Flee at " .. W .. hp .. " health" .. V .. ": " .. line .. " (" .. note .. ").")
      return
    elseif key == "shieldpct" then
      local pct = numberIn(val, 0, 100)
      if not pct then ataxiaEcho(R .. "A percent from 0 to 100, e.g. " .. W .. "levi setup basher shieldpct 40") return end
      ataxiaBasher.shieldThresholdPct = pct
      save()
      ataxiaEcho("Shield threshold set to: " .. W .. pct .. "%")
      return
    elseif key == "fleepct" then
      local pct = numberIn(val, 1, 95)
      if not pct then ataxiaEcho(R .. "A percent from 1 to 95, e.g. " .. W .. "levi setup basher fleepct 40") return end
      ataxiaBasher.fleeThresholdPct = pct
      save()
      local line, note = fleeLine()
      ataxiaEcho("Flee at " .. W .. line .. V .. " (" .. note .. ").")
      return
    elseif key == "shieldtimer" then
      local secs = numberIn(val, 0.1, 60)
      if not secs then ataxiaEcho(R .. "Seconds from 0.1 to 60, e.g. " .. W .. "levi setup basher shieldtimer 3.1") return end
      ataxiaBasher.shieldTimerDefault = secs
      save()
      ataxiaEcho("Default shield timer set to: " .. W .. secs .. "s")
      return
    elseif key == "swap" then
      ataxiaBasher.shieldswap = (val == "on" or val == "true" or val == "yes")
      save()
      ataxiaEcho("Shield swap: " .. boolStr(ataxiaBasher.shieldswap))
      return
    elseif key == "autolearn" then
      ataxiaBasher.autoLearn = (val == "on" or val == "true" or val == "yes")
      save()
      ataxiaEcho("Auto-learn denizens: " .. boolStr(ataxiaBasher.autoLearn))
      return
    end
  end

  header("Basher Configuration")

  row("Gold pack", ataxiaBasher.goldPack or "not set", "container for gold")
  row("Flee at", fleeLine())
  row("Shield at", (ataxiaBasher.shieldThresholdPct or 40) .. "%", "not while a denizen of the target list is here: its blow breaks the shield")
  row("Shield swap", boolStr(ataxiaBasher.shieldswap), "retarget on shielded mob")
  row("Shield timer", (ataxiaBasher.shieldTimerDefault or 3.1) .. "s", "default wait")
  row("Battlerage raze", boolStr(ataxiaBasher.rageraze), "use razing battlerage")
  row("Auto-learn", boolStr(ataxiaBasher.autoLearn), "add denizens to targetList on room entry")

  cecho("\n\n  " .. V .. "Set values:")
  cecho("\n  " .. HL .. "levi setup basher goldpack <packID>")
  cecho("\n  " .. HL .. "levi setup basher fleepct <percent>" .. D .. "   leave the room at this health")
  cecho("\n  " .. HL .. "levi setup basher flee <hp>" .. D .. "           the same, as a health number")
  cecho("\n  " .. HL .. "levi setup basher shieldpct <percent>")
  cecho("\n  " .. HL .. "levi setup basher shieldtimer <seconds>")
  cecho("\n  " .. HL .. "levi setup basher swap <on|off>")
  cecho("\n  " .. HL .. "levi setup basher autolearn <on|off>")
  hint("  e.g.: levi setup basher goldpack pack12345")
  hint("  e.g.: levi setup basher flee 2500")
  cecho("\n")
end

-- ═══════════════════════════════════════════════════════════════════════
-- SIPPING
-- ═══════════════════════════════════════════════════════════════════════
-- The keys that are lines of the GAME's own curing: they are sent (v4.7.804; before, the panel said "set to" and nothing went out).
local SERVER_SIP = { siphealth = true, sipmana = true, mosshealth = true, mossmana = true, manathreshold = true }
-- The other keys a reader has (basher/002, the Monk's transmute). aeonhealth, aeonmana and usemoss had none and are gone.
local OWN_SIP = { manause = true, transmuteat = true, transmuteto = true, sharpmindat = true }
function leviSetup.setupSipping(rest)
  local key, val = rest:match("^(%S+)%s+(%S+)$")

  if key and val then
    local n = tonumber(val)
    if not n then
      ataxiaEcho(R .. "Value must be a number.")
      return
    end
    local sip = ataxia.settings.sipping or {}
    ataxia.settings.sipping = sip
    if SERVER_SIP[key] and (n < 0 or n > 100 or n % 1 ~= 0) then
      ataxiaEcho(R .. "A percent: a whole number from 0 to 100.")
      return
    end
    if SERVER_SIP[key] or OWN_SIP[key] then
      sip[key] = n
      if key == "transmuteat" or key == "transmuteto" then sip.transmuteRev = 2 end -- a choice: ataxia/002 leaves it alone
      local held = false
      if SERVER_SIP[key] then
        sip.chosen = sip.chosen or {} -- the player's own lines: setNormalSip and the install send these, not our literals
        sip.chosen[key] = n
        held = ataxia.retardation == true
        ataxiaTemp = ataxiaTemp or {}
        ataxiaTemp.statusSendingOurs = key == "manathreshold" or nil -- the choice is written down above; what goes out can be LEVI's raised line (mnemosyne/032)
        if not held then send("curing " .. key .. " " .. ((ataxia_sipLine and ataxia_sipLine(key)) or n), false) end -- Font of Creation keeps 90 for mana
        ataxiaTemp.statusSendingOurs = nil
      end
      save()
      ataxiaEcho("Sipping " .. W .. key .. V .. " set to: " .. W .. n .. (held and (V .. " (sent when we are no longer slowed)") or ""))
      return
    else
      ataxiaEcho(R .. "Unknown sipping key: " .. W .. key)
      return
    end
  end

  header("Sipping Thresholds")

  local sip = ataxia.settings.sipping or {}
  -- What we send to the game (misc_scripts/004), not the saved defaults: those were never sent.
  row("siphealth", ataxia_sipLine("siphealth") .. "%", "sip health below this")
  row("sipmana", ataxia_sipLine("sipmana") .. "%", "sip mana below this")
  row("mosshealth", ataxia_sipLine("mosshealth") .. "%", "eat moss below this HP%")
  row("mossmana", ataxia_sipLine("mossmana") .. "%", "eat moss below this mana%")
  row("manathreshold", ataxia_sipLine("manathreshold") .. "%", "no CLOT, no FOCUS below this mana%")
  row("manause", (sip.manause or 30) .. "%", "transmute mana floor")
  row("transmuteat", (sip.transmuteat or 70) .. "%", "transmute below this HP% (off sip bal)")
  row("transmuteto", (sip.transmuteto or 99) .. "%", "transmute until HP%")

  cecho("\n\n  " .. V .. "Set a threshold:")
  cecho("\n  " .. HL .. "levi setup sipping <key> <value>")
  hint("  e.g.: levi setup sipping siphealth 85")
  hint("  e.g.: levi setup sipping sipmana 75")
  cecho("\n")
end

-- ═══════════════════════════════════════════════════════════════════════
-- TRACKING
-- ═══════════════════════════════════════════════════════════════════════
function leviSetup.setupTracking(rest)
  header("Affliction Tracking System")

  row("Current system", "V3 (probability-based)")
  cecho("\n\n  " .. V .. "V3 affliction tracking is always active.")
  cecho("\n  " .. V .. "V2 has been removed -- V2 stubs route to V3 automatically.")
  cecho("\n")
end

-- ═══════════════════════════════════════════════════════════════════════
-- COMBAT TOGGLES
-- ═══════════════════════════════════════════════════════════════════════
function leviSetup.setupCombat(rest)
  local key, val = rest:match("^(%S+)%s*(.*)$")

  if key then
    if key == "partyrelay" or key == "relay" then
      ataxia_setPartyRelay(val == "on" or val == "true" or val == "yes" or val == "")
      ataxiaEcho("Party relay: " .. boolStr(ataxia_relayChoice()))
      return
    elseif key == "looting" then
      ataxia.settings.looting = (val == "on" or val == "true" or val == "yes" or val == "")
      if val == "off" or val == "false" or val == "no" then ataxia.settings.looting = false end
      save()
      ataxiaEcho("Get the pearl of a dead oyster: " .. boolStr(ataxia.settings.looting) .. V .. ". Dropped gold: " .. W .. "aconfig goldgrab <the commands>")
      return
    elseif key == "gagclot" then
      ataxia.settings.gagclot = (val == "on" or val == "true" or val == "yes" or val == "")
      if val == "off" or val == "false" or val == "no" then ataxia.settings.gagclot = false end
      save()
      ataxiaEcho("Gag clot: " .. boolStr(ataxia.settings.gagclot))
      return
    elseif key == "gold" then
      ataxia.settings.goldcommand = (val ~= "" and val) or ataxia.settings.goldcommand
      save()
      ataxiaEcho("Gold command: " .. W .. (ataxia.settings.goldcommand or "not set"))
      return
    end
  end

  header("Combat Settings")

  row("Party relay", boolStr(ataxia_relayChoice()), "callouts to party; the command relay")
  row("Oyster pearls", boolStr(ataxia.settings.looting), "get the pearl of a dead oyster")
  row("Gag clot", boolStr(ataxia.settings.gagclot), "hide clot messages")
  row("Gold command", ataxia.settings.goldcommand or "get gold;put gold in pack")
  row("Auto-gallop", boolStr(ataxia.settings.autogallop))
  row("Screen width", tostring(ataxia.settings.screenwidth), "0 = no line splitting (sent at login)")
  row("See balances", boolStr(ataxia.settings.seebalances), "game prints each cost (off by default; sent at login when on)")
  row("Round delivery", ataxia_roundMode and ataxia_roundMode() or "raw", "alias = one server alias, the default of most classes")
  row("Serpent attack first", boolStr(ataxia.settings.serpentattackfirst), "the attack is a round's first command (off by default)")

  cecho("\n\n  " .. V .. "Toggle:")
  cecho("\n  " .. HL .. "levi setup combat partyrelay <on|off>")
  cecho("\n  " .. HL .. "levi setup combat looting <on|off>" .. D .. "  the pearl of a dead oyster")
  cecho("\n  " .. HL .. "levi setup combat gagclot <on|off>")
  cecho("\n  " .. HL .. "levi setup combat gold <command>")
  hint("  e.g.: levi setup combat partyrelay on")
  cecho("\n")
end

-- ═══════════════════════════════════════════════════════════════════════
-- GUI
-- ═══════════════════════════════════════════════════════════════════════
function leviSetup.setupGui(rest)
  if rest == "on" or rest == "create" then
    ataxia.usegui = true
    if ataxiagui_Create then
      ataxiagui_Create()
      ataxiaEcho("Full Geyser GUI enabled. Restart Mudlet to apply.")
    else
      ataxiaEcho(R .. "GUI creation function not found.")
    end
    save()
    return
  elseif rest == "off" or rest == "destroy" then
    ataxia.usegui = false
    save()
    ataxiaEcho("Full Geyser GUI disabled. Restart Mudlet to fully remove.")
    return
  end

  header("GUI Configuration")

  row("Full Geyser GUI (ataxiagui)", boolStr(ataxia.usegui))

  cecho("\n\n  " .. V .. "The following windows always load on startup:")
  cecho("\n    " .. HL .. "Chat" .. V .. ", " .. HL .. "Map" .. V .. ", " .. HL .. "Bash Window" .. V .. ", " .. HL .. "Limb Counter" .. V .. ", " .. HL .. "Hunter")
  cecho("\n")
  cecho("\n  " .. V .. "The full Geyser GUI (borders, vitals bars, gauges) is separate:")
  cecho("\n  " .. HL .. "levi setup gui on" .. V .. "  -- Enable full Geyser GUI")
  cecho("\n  " .. HL .. "levi setup gui off" .. V .. " -- Disable full Geyser GUI (recommended)")
  cecho("\n")
end

-- ═══════════════════════════════════════════════════════════════════════
-- NDB
-- ═══════════════════════════════════════════════════════════════════════
function leviSetup.setupNdb(rest)
  local key, val = rest:match("^(%S+)%s+(.+)$")

  if key and val and ataxiaNDB and ataxiaNDB.highlighting then
    -- Allow setting city highlight colours
    local cities = {"Ashtan", "Cyrene", "Eleusis", "Hashan", "Mhaldor", "Targossas", "Enemies", "Rogues", "Underworld"}
    for _, city in ipairs(cities) do
      if key:lower() == city:lower() then
        if not (color_table and color_table[val]) then
          ataxiaEcho(R .. "No colour " .. W .. val .. R .. ". " .. W .. "lua showColors()" .. R .. " lists them.")
          return
        end
        ataxiaNDB.highlighting[city] = val
        ataxiaNDB_loadHighlights() -- until v4.7.806 the new colour showed at the next login
        save()
        ataxiaEcho(city .. " highlight set to: <" .. val .. ">" .. val)
        return
      end
    end
    if key == "highlight" then
      ataxiaNDB.highlightNames = (val == "on" or val == "true" or val == "yes")
      ataxiaNDB_loadHighlights()
      save()
      ataxiaEcho("Name highlighting: " .. boolStr(ataxiaNDB.highlightNames))
      return
    elseif key == "priority" then
      val = val:lower()
      if val ~= "city" and val ~= "enemies" then
        ataxiaEcho(R .. "The priority is " .. W .. "city" .. R .. " or " .. W .. "enemies" .. R .. ".")
        return
      end
      ataxiaNDB.highlightPriority = val
      ataxiaNDB_loadHighlights()
      save()
      ataxiaEcho("Highlight priority: " .. W .. val)
      return
    end
  end

  header("Name Database (NDB) Configuration")

  if ataxiaNDB and ataxiaNDB.highlighting then
    row("Highlighting", boolStr(ataxiaNDB.highlightNames))
    row("Priority", ataxiaNDB.highlightPriority or "city", "city or enemies")

    cecho("\n\n  " .. HL .. "  City colours:\n")
    for city, colour in pairs(ataxiaNDB.highlighting) do
      cecho("\n    <" .. colour .. ">" .. city .. W .. string.rep(" ", math.max(1, 14 - #city)) .. colour)
    end
  else
    cecho("\n  " .. R .. "NDB not loaded yet. Connect to Achaea first.")
  end

  cecho("\n\n  " .. V .. "Set a colour:")
  cecho("\n  " .. HL .. "levi setup ndb <city> <colour>")
  cecho("\n  " .. HL .. "levi setup ndb highlight <on|off>")
  cecho("\n  " .. HL .. "levi setup ndb priority <city|enemies>")
  hint("  e.g.: levi setup ndb Mhaldor red")
  hint("  e.g.: levi setup ndb Ashtan purple")
  cecho("\n")
end

-- ═══════════════════════════════════════════════════════════════════════
-- INSTALL (first-time setup)
-- ═══════════════════════════════════════════════════════════════════════
function leviSetup.setupInstall(rest)
  if rest == "core" or rest == "ataxia" or rest == "at" then -- "ataxia": the word before v4.7.577
    ataxiaEcho(W .. "atinstall" .. V .. " sets server-side curing, the prompt and the screen width, and loads the default settings.")
    ataxiaEcho("It erases the settings you have: defence profiles, weapons, artefacts, sipping.")
    ataxiaEcho("Type " .. HL .. "atinstall" .. V .. " twice within 5 seconds.")
    return
  elseif rest == "basher" or rest == "ab" then
    ataxiaEcho("Running " .. W .. "abinstall" .. V .. " -- initialising basher system...")
    local defaults = {
      confOpt = {["True"] = true, yes = true, yep = true, y = true,
                 ["False"] = false, nope = false, no = false, n = false},
      enabled = false,
      manual = false,
      areabash = false,
      paused = false,
      shielded = false,
      targetList = {},
      ignore = {},
      dangerList = {},
      dangerCount = 5,
      fleeThreshold = 1000,
      noShieldBreak = {mobs = {}, threshold = 0},
      rageraze = false,
      autoLearn = true,
    }
    ataxiaBasher = ataxiaBasher or {}
    for k, v in pairs(defaults) do
      if ataxiaBasher[k] == nil then
        ataxiaBasher[k] = v
      end
    end
    ataxiaBasherPaths = ataxiaBasherPaths or {}
    ataxiaEcho("Bashing systems engaged and ready.")
    save()
    return
  elseif rest == "ndb" or rest == "an" then
    -- The database makes itself on the first load, and ataxiaNDB_Install starts an empty one (v4.7.568:
    -- this page, and `all`, erased a full database with no question).
    local known = 0
    for _ in pairs((ataxiaNDB and ataxiaNDB.players) or {}) do known = known + 1 end
    if known > 0 then
      ataxiaEcho("The name database is there already, with " .. W .. known .. V .. " players. Nothing to do.")
      cecho("\n  " .. D .. "To erase it and start again, type " .. HL .. "aninstall" .. D .. " yourself.")
      return
    end
    ataxiaEcho("Running " .. W .. "aninstall" .. V .. " -- initialising Name Database...")
    if ataxiaNDB_Install then
      ataxiaNDB_Install()
      ataxiaEcho("NDB installed successfully.")
    else
      ataxiaEcho(R .. "NDB install function not loaded. Connect to Achaea first.")
    end
    return
  elseif rest == "all" then
    ataxiaEcho("Running full system install: core + basher + NDB")
    cecho("\n")
    ataxiaEcho("Step 1: the core -- type " .. HL .. "atinstall" .. V .. " twice (confirm within 5s)")
    leviSetup.setupInstall("basher")
    cecho("\n")
    leviSetup.setupInstall("ndb")
    return
  end

  header("First-Time Installation")

  cecho("\n  " .. V .. "The Book of Leviticus has three parts that each need a one-time install.")
  cecho("\n  " .. V .. "Run these commands " .. W .. "after connecting to Achaea" .. V .. ":\n")

  cecho("\n  " .. HL .. "Step 1: " .. W .. "Core Combat System")
  cecho("\n  " .. V .. "  Command: " .. G .. "atinstall")
  cecho("\n  " .. D .. "  Configures server-side curing (sipping, clotting, batching), the prompt")
  cecho("\n  " .. D .. "  format and the screen width, and loads the default settings.")
  cecho("\n  " .. D .. "  You will be asked to confirm by typing atinstall again within 5s.")

  cecho("\n\n  " .. HL .. "Step 2: " .. W .. "Basher (Hunting System)")
  cecho("\n  " .. V .. "  Command: " .. G .. "abinstall")
  cecho("\n  " .. D .. "  Makes the tables of the basher (target lists, flee line, danger list).")
  cecho("\n  " .. D .. "  It fills in what is missing. Your own values stay.")

  cecho("\n\n  " .. HL .. "Step 3: " .. W .. "Name Database (NDB)")
  cecho("\n  " .. V .. "  Command: " .. G .. "aninstall")
  cecho("\n  " .. D .. "  Player records from the Achaea API: city colours, enemies, notes.")
  cecho("\n  " .. D .. "  It is made on the first load. " .. W .. "aninstall erases it" .. D .. " and starts an empty one.")

  cecho("\n\n  " .. V .. "Or run them from here:")
  cecho("\n  " .. HL .. "levi setup install all" .. V .. "     -- Install basher + NDB (the core still needs your confirmation)")
  cecho("\n  " .. HL .. "levi setup install core" .. V .. "    -- Guidance for atinstall")
  cecho("\n  " .. HL .. "levi setup install basher" .. V .. "  -- Run abinstall directly")
  cecho("\n  " .. HL .. "levi setup install ndb" .. V .. "     -- Run aninstall directly")

  cecho("\n\n  " .. D .. "After installing, use " .. HL .. "levi setup guide" .. D .. " to learn what to configure.")
  cecho("\n")
end

-- ═══════════════════════════════════════════════════════════════════════
-- GUIDE (post-install configuration walkthrough)
-- ═══════════════════════════════════════════════════════════════════════
function leviSetup.setupGuide(rest)
  if rest == "core" or rest == "ataxia" or rest == "at" then -- "ataxia": the word before v4.7.577
    leviSetup.guideAtaxia()
    return
  elseif rest == "basher" or rest == "bash" then
    leviSetup.guideBasher()
    return
  elseif rest == "ndb" then
    leviSetup.guideNdb()
    return
  end

  header("Configuration Guide")

  cecho("\n  " .. V .. "After installing, configure each subsystem to your playstyle.")
  cecho("\n  " .. V .. "Pick a section below to see what you can change:\n")

  cecho("\n  " .. HL .. "levi setup guide core" .. V .. "    -- Core system (separator, prompt, defences, highlights, etc.)")
  cecho("\n  " .. HL .. "levi setup guide basher" .. V .. "  -- Hunting (target lists, flee, danger, gold, shields)")
  cecho("\n  " .. HL .. "levi setup guide ndb" .. V .. "     -- Player database (city colours, enemy formatting, notes)")

  cecho("\n\n  " .. D .. "Or jump straight into any setting with " .. HL .. "levi setup <section>" .. D .. ".")
  cecho("\n")
end

-- ── Guide: Ataxia Core ────────────────────────────────────────────────
function leviSetup.guideAtaxia()
  header("Guide: Core Configuration")

  cecho("\n  " .. HL .. "ESSENTIAL (do these first)" .. "\n")

  cecho("\n  " .. W .. "1. Command Separator")
  cecho("\n  " .. D .. "   Joins commands into one line. Keep the ; that atinstall set: this setting does not")
  cecho("\n  " .. D .. "   tell the game, so a change also needs CONFIG COMMANDSEPARATOR <sep>.")
  cecho("\n  " .. V .. "   Command:  " .. G .. "aconfig separator <sep>")
  cecho("\n  " .. V .. "   Wizard:   " .. G .. "levi setup separator <sep>")

  cecho("\n\n  " .. W .. "2. Pause Curing")
  cecho("\n  " .. D .. "   Turns server-side curing off and on. The basher has its own pause: bash pause.")
  cecho("\n  " .. V .. "   Command:  " .. G .. "pp")
  cecho("\n  " .. D .. "   (pp again to re-enable)")

  cecho("\n\n  " .. W .. "3. Custom Prompt")
  cecho("\n  " .. D .. "   Your own prompt text, or none.")
  cecho("\n  " .. V .. "   Command:  " .. G .. "aconfig customprompt show" .. V .. " / " .. G .. "none" .. V .. " / " .. G .. "<text>")

  cecho("\n\n  " .. HL .. "DEFENCES" .. "\n")

  cecho("\n  " .. W .. "4. Defence Profiles (defup/keep)")
  cecho("\n  " .. D .. "   Set which defences to automatically maintain.")
  cecho("\n  " .. V .. "   Commands: " .. G .. "aconfig profile create <name>" .. V .. " -- Make a profile")
  cecho("\n  " .. V .. "             " .. G .. "defswitch <name>" .. V .. " -- Work on that profile")
  cecho("\n  " .. V .. "             " .. G .. "defs valid" .. V .. "       -- Your defences, with [D]efup and [K]eepup to click")
  cecho("\n  " .. V .. "             " .. G .. "defup <name>" .. V .. "     -- Raise every defence of the profile")
  cecho("\n  " .. V .. "             " .. G .. "ashow defup" .. V .. "      -- Show the profile")

  cecho("\n\n  " .. W .. "5. Curing Priorities")
  cecho("\n  " .. D .. "   Reorder which afflictions get cured first.")
  cecho("\n  " .. V .. "   Command:  " .. G .. "aconfig prios" .. V .. " -- View/set priorities")

  cecho("\n\n  " .. HL .. "DISPLAY & QUALITY OF LIFE" .. "\n")

  cecho("\n  " .. W .. "6. Item Highlighting")
  cecho("\n  " .. D .. "   Highlight guards, sigils, totems, runes, balances or limbs in the text.")
  cecho("\n  " .. V .. "   Command:  " .. G .. "aconfig highlight <guards|sigils|totems|runes|bals|limbs>")

  cecho("\n\n  " .. W .. "7. Sipping Thresholds")
  cecho("\n  " .. D .. "   Control when health/mana potions are sipped.")
  cecho("\n  " .. V .. "   Command:  " .. G .. "hh" .. V .. "  -- Sip health first, or mana first")
  cecho("\n  " .. V .. "   Wizard:   " .. G .. "levi setup sipping")

  cecho("\n\n  " .. W .. "8. Room Shortening")
  cecho("\n  " .. D .. "   Shorten long room descriptions for a cleaner display.")
  cecho("\n  " .. V .. "   Command:  " .. G .. "aconfig roomshorten <off|normal|notmanual>")

  cecho("\n\n  " .. W .. "9. GUI Toggle")
  cecho("\n  " .. D .. "   Enable/disable the full GUI (map, gauges, chat tabs).")
  cecho("\n  " .. V .. "   Wizard:   " .. G .. "levi setup gui <on|off>")

  cecho("\n\n  " .. W .. "10. Raid Mode")
  cecho("\n  " .. D .. "    Calls for a raid: what we see of the enemy goes to the party.")
  cecho("\n  " .. V .. "    Command:  " .. G .. "raid help" .. V .. " / " .. G .. "raid on" .. V .. " / " .. G .. "raid off")

  cecho("\n\n  " .. W .. "11. Auto-Gallop")
  cecho("\n  " .. D .. "    Automatically gallop when moving with a mount.")
  cecho("\n  " .. V .. "    Command:  " .. G .. "aconfig gallop <on|off>")

  cecho("\n\n  " .. W .. "12. Gag Clotting")
  cecho("\n  " .. D .. "    Hide clot messages from the main output.")
  cecho("\n  " .. V .. "    Command:  " .. G .. "aconfig gagclot <on|off>")

  cecho("\n\n  " .. W .. "13. Screen Width")
  cecho("\n  " .. D .. "    The width the game splits lines at; sent at every login. Keep it 0: a")
  cecho("\n  " .. D .. "    split line breaks every trigger whose pattern runs past the split.")
  cecho("\n  " .. V .. "    Command:  " .. G .. "aconfig screenwidth <width|off>")

  cecho("\n\n  " .. W .. "14. See Balances")
  cecho("\n  " .. D .. "    The game prints each cost (Balance used: 2.8s.). Off by default. When on, it is sent at login, so")
  cecho("\n  " .. D .. "    every fight log holds the true costs.")
  cecho("\n  " .. V .. "    Command:  " .. G .. "aconfig seebalances <on|off>")

  cecho("\n\n  " .. W .. "15. Round Delivery")
  cecho("\n  " .. D .. "    Mudlet splits ; so a queued chain queues only its first command. Alias sends")
  cecho("\n  " .. D .. "    one server alias instead. It is the default of most classes; the row Round delivery of")
  cecho("\n  " .. D .. "    levi setup combat says what yours does.")
  cecho("\n  " .. V .. "    Command:  " .. G .. "aconfig rounds <alias|raw>")

  cecho("\n\n  " .. W .. "16. Serpent Attack First")
  cecho("\n  " .. D .. "    A Serpent round sends its attack first; a wield only when GMCP shows the weapon is not")
  cecho("\n  " .. D .. "    in hand, a stand only when prone. Purge, the adder order and g body/gold go after it.")
  cecho("\n  " .. D .. "    Off by default: it tests whether the commands before the attack delay it.")
  cecho("\n  " .. V .. "    Command:  " .. G .. "aconfig serpent attackfirst <on|off>")

  cecho("\n\n  " .. D .. "See all current values: " .. HL .. "levi setup status")
  cecho("\n")
end

-- ── Guide: Basher ─────────────────────────────────────────────────────
function leviSetup.guideBasher()
  header("Guide: Basher Configuration")

  cecho("\n  " .. HL .. "GETTING STARTED" .. "\n")

  cecho("\n  " .. W .. "1. The keys (full lessons: " .. G .. "levi tutorial hunt" .. W .. ")")
  cecho("\n  " .. V .. "   " .. G .. "F3" .. V .. "  Manual hunt on/off: you walk, it fights")
  cecho("\n  " .. V .. "   " .. G .. "F1" .. V .. "  Area hunt on/off: it walks and fights")
  cecho("\n  " .. V .. "   " .. G .. "F2" .. V .. "  One attack")
  cecho("\n  " .. V .. "   " .. G .. "F12" .. V .. " Start to record a path, " .. G .. "F11" .. V .. " save it")
  cecho("\n  " .. V .. "   " .. G .. "bash pause" .. V .. "  Hold and go on")

  cecho("\n\n  " .. W .. "2. Add Targets for an Area")
  cecho("\n  " .. D .. "   F3 does it while you walk: each denizen you meet joins the area's list.")
  cecho("\n  " .. V .. "   Commands: " .. G .. "bash room" .. V .. "  -- The area's list: [E] moves a target up, [R] removes it")
  cecho("\n  " .. V .. "             " .. G .. "bash add" .. V .. "   -- Denizens here that are not on the list: click to add")

  cecho("\n\n  " .. HL .. "SAFETY & FLEE" .. "\n")

  cecho("\n  " .. W .. "3. Flee Threshold")
  cecho("\n  " .. D .. "   The health at which it leaves the room. It goes back in at 100%.")
  cecho("\n  " .. V .. "   Wizard:   " .. G .. "levi setup basher fleepct <percent>")
  cecho("\n  " .. V .. "   Command:  " .. G .. "bash threshold <hp>" .. V .. "  -- the same, as a health number")
  cecho("\n  " .. V .. "   Shield:   " .. G .. "levi setup basher shieldpct <percent>" .. D .. " (40)")

  cecho("\n\n  " .. W .. "4. Danger Mobs")
  cecho("\n  " .. D .. "   A room with too many denizens from this list is skipped.")
  cecho("\n  " .. V .. "   Commands: " .. G .. "bash danger" .. V .. "      -- The area's targets: [A] marks one, [R] unmarks it")
  cecho("\n  " .. V .. "             " .. G .. "bash dangerc" .. V .. "     -- Mark every target of this area")
  cecho("\n  " .. V .. "             " .. G .. "bash count <n>" .. V .. "   -- Skip a room with more than n of them (5)")

  cecho("\n\n  " .. W .. "5. Ignore List")
  cecho("\n  " .. D .. "   A room with one of these denizens is skipped.")
  cecho("\n  " .. V .. "   Commands: " .. G .. "bash ignore" .. V .. "   -- Denizens here: click to add")
  cecho("\n  " .. V .. "             " .. G .. "bash unignore" .. V .. " -- The list: click to remove")

  cecho("\n\n  " .. HL .. "QUALITY OF LIFE" .. "\n")

  cecho("\n  " .. W .. "6. Gold Pack")
  cecho("\n  " .. D .. "   Container for automatic gold pickup.")
  cecho("\n  " .. V .. "   Wizard:   " .. G .. "levi setup basher goldpack <packID>")
  cecho("\n  " .. D .. "   Your pack's ID is in " .. G .. "II PACK" .. D .. ". With none set it is the word pack.")

  cecho("\n\n  " .. W .. "7. Shield Swap")
  cecho("\n  " .. D .. "   Retarget to a different mob when current target shields.")
  cecho("\n  " .. V .. "   Command:  " .. G .. "aconfig shieldswap" .. D .. " (toggles)")
  cecho("\n  " .. V .. "   Wizard:   " .. G .. "levi setup basher swap <on|off>")

  cecho("\n\n  " .. W .. "8. Shield Timer")
  cecho("\n  " .. D .. "   How long to wait before re-engaging a shielded mob.")
  cecho("\n  " .. V .. "   Wizard:   " .. G .. "levi setup basher shieldtimer <seconds>")

  cecho("\n\n  " .. W .. "9. Rageraze (Battlerage)")
  cecho("\n  " .. D .. "   Use razing battlerage abilities when available.")
  cecho("\n  " .. V .. "   Command:  " .. G .. "bash rageraze <on|off>")

  cecho("\n\n  " .. W .. "10. Tree Blackout")
  cecho("\n  " .. D .. "    Use tree tattoo during blackout to cure afflictions.")
  cecho("\n  " .. D .. "    Not when every other affliction is a boon's permanent one (Mnemosyne).")
  cecho("\n  " .. V .. "    Command:  " .. G .. "aconfig treeblackout" .. D .. " (toggles)")

  cecho("\n\n  " .. W .. "11. Auto-Learn Denizens")
  cecho("\n  " .. D .. "    Automatically add room denizens to the area target list while bashing.")
  cecho("\n  " .. V .. "    Wizard:   " .. G .. "levi setup basher autolearn <on|off>")

  cecho("\n\n  " .. W .. "12. Class-Specific (Dragon)")
  cecho("\n  " .. D .. "    One attack per round, the first that applies:")
  cecho("\n  " .. D .. "    breathstorm (Krenindalan Storm, once per room) > incantation (Spark")
  cecho("\n  " .. D .. "    Extant, 2+ denizens) > tailsweep > trample (procs, 2+ denizens) > blast")
  cecho("\n  " .. D .. "    > incantation > jab (wields a dirk) > whip > rend (Organ Piercer) > gut.")
  cecho("\n  " .. D .. "    Might of Sycaerunax blasts every round, even with the blast weave off.")
  cecho("\n  " .. V .. "    Commands: " .. G .. "bash blast <on|off>" .. D .. "   blast weave")
  cecho("\n  " .. V .. "              " .. G .. "bash incant" .. D .. "           toggle incantation")
  cecho("\n  " .. V .. "              " .. G .. "aconfig jab" .. D .. "           toggle jab")
  cecho("\n  " .. V .. "              " .. G .. "aconfig wot" .. D .. "           toggle whip of taming")

  cecho("\n\n  " .. D .. "See all current values: " .. HL .. "levi setup basher")
  cecho("\n")
end

-- ── Guide: NDB ────────────────────────────────────────────────────────
function leviSetup.guideNdb()
  header("Guide: Name Database (NDB) Configuration")

  cecho("\n  " .. HL .. "HIGHLIGHTING" .. "\n")

  cecho("\n  " .. W .. "1. City Highlight Colours")
  cecho("\n  " .. D .. "   Each city's players are shown in a specific colour.")
  cecho("\n  " .. V .. "   Command:  " .. G .. "anhl <city> <colour>")
  cecho("\n  " .. V .. "   Wizard:   " .. G .. "levi setup ndb <city> <colour>")
  cecho("\n  " .. D .. "   Cities: Ashtan, Cyrene, Eleusis, Hashan, Mhaldor, Targossas")
  cecho("\n  " .. D .. "   Also: Enemies, Rogues, Underworld")
  cecho("\n  " .. V .. "   Example:  " .. D .. "anhl Mhaldor red")

  cecho("\n\n  " .. W .. "2. Toggle Highlighting")
  cecho("\n  " .. D .. "   Turn name highlighting on/off entirely.")
  cecho("\n  " .. V .. "   Command:  " .. G .. "anhl" .. V .. " (toggles)")

  cecho("\n\n  " .. W .. "3. Highlight Priority")
  cecho("\n  " .. D .. "   Whether enemy status or city determines highlight colour.")
  cecho("\n  " .. V .. "   Command:  " .. G .. "an prio <city|enemies>")
  cecho("\n  " .. V .. "   Wizard:   " .. G .. "levi setup ndb priority <city|enemies>")

  cecho("\n\n  " .. HL .. "ENEMY FORMATTING" .. "\n")

  cecho("\n  " .. W .. "4. Enemy Name Format")
  cecho("\n  " .. D .. "   How enemy names appear (bold, italic, underline).")
  cecho("\n  " .. V .. "   Commands: " .. G .. "aneh b" .. V .. " -- bold")
  cecho("\n  " .. V .. "             " .. G .. "aneh i" .. V .. " -- italic")
  cecho("\n  " .. V .. "             " .. G .. "aneh u" .. V .. " -- underline")

  cecho("\n\n  " .. HL .. "PLAYER DATA" .. "\n")

  cecho("\n  " .. W .. "5. Player Notes")
  cecho("\n  " .. D .. "   Attach notes to specific players for reference.")
  cecho("\n  " .. V .. "   Commands: " .. G .. "an noteadd <name> <text>")
  cecho("\n  " .. V .. "             " .. G .. "an noteremove <name> <number>")
  cecho("\n  " .. V .. "             " .. G .. "an noteshow <name>")

  cecho("\n\n  " .. W .. "6. Whois / Honours Lookup")
  cecho("\n  " .. D .. "   Quickly check a player's info from the database.")
  cecho("\n  " .. V .. "   Commands: " .. G .. "whois <name>" .. V .. "   -- The player's record")
  cecho("\n  " .. V .. "             " .. G .. "qwp" .. V .. "            -- Who is online, by city")

  cecho("\n\n  " .. W .. "7. Settings Display")
  cecho("\n  " .. D .. "   View all NDB settings at once.")
  cecho("\n  " .. V .. "   Command:  " .. G .. "anss")

  cecho("\n\n  " .. D .. "See current colours: " .. HL .. "levi setup ndb")
  cecho("\n")
end

-- ═══════════════════════════════════════════════════════════════════════
-- STATUS (overview of all settings)
-- ═══════════════════════════════════════════════════════════════════════
function leviSetup.showStatus()
  header("The Book of Leviticus: Status")

  -- Class
  cecho("\n  " .. HL .. "CLASS")
  row("Class", (gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class) or "not known yet")

  -- Separator
  cecho("\n\n  " .. HL .. "SYSTEM")
  row("Separator", ataxia.settings.separator or ";")
  row("Aff tracking", "V3")
  row("Full Geyser GUI", boolStr(ataxia.usegui))
  row("Party relay", boolStr(ataxia_relayChoice()))
  row("Oyster pearls", boolStr(ataxia.settings.looting))

  -- Mount & Artefacts
  local u = ataxia.settings.user or {}
  cecho("\n\n  " .. HL .. "MOUNT / ARTEFACTS")
  row("Mount", u.mount or "not set")
  local a = u.artefacts or {}
  row("Pendant", a.pendant or "not set")
  row("Bracelet", a.bracelet or "not set")
  row("Belt", a.belt or "not set")
  row("Ring", a.ring or "not set")

  -- Weapons
  local weapons = ataxia.settings.weapons or {}
  cecho("\n\n  " .. HL .. "WEAPONS")
  for _, s in ipairs(ataxia.weaponSlots or {}) do
    if weapons[s] then row(s, weapons[s]) end
  end
  if not next(weapons) then row("(none)", "run: levi setup weapons scan") end

  -- Sipping
  cecho("\n\n  " .. HL .. "SIPPING")
  row("Health sip", ataxia_sipLine("siphealth") .. "%")
  row("Mana sip", ataxia_sipLine("sipmana") .. "%")
  row("Moss health", ataxia_sipLine("mosshealth") .. "%")

  -- Basher
  cecho("\n\n  " .. HL .. "BASHER")
  row("Gold pack", ataxiaBasher.goldPack or "not set")
  row("Flee at", fleeLine())
  row("Shield at", (ataxiaBasher.shieldThresholdPct or 40) .. "%")
  row("Shield swap", boolStr(ataxiaBasher.shieldswap))
  row("Auto-learn", boolStr(ataxiaBasher.autoLearn))

  -- NDB
  if ataxiaNDB then
    cecho("\n\n  " .. HL .. "NDB")
    row("Highlighting", boolStr(ataxiaNDB.highlightNames))
    row("Priority", ataxiaNDB.highlightPriority or "city")
  end

  -- SLC
  if selfLimbDamage and selfLimbDamage.config then
    local slc = selfLimbDamage.config
    cecho("\n\n  " .. HL .. "SLC (Self Limb Counter)")
    row("Enabled", boolStr(slc.enabled))
    row("Auto Parry", boolStr(slc.autoParry and ataxia.settings.use and ataxia.settings.use.parry)) -- the prompt asks for both
    row("Parry Mode", slc.parryMode or "adaptive")
    row("Anti-Shikudo", boolStr(slc.antiShikudo), "only in auto, stand, defend")
    row("Auto Shield", boolStr(slc.autoShield))
    row("SSC Priority", boolStr(slc.sscPriority))
    row("Party Callout", boolStr(slc.partyCallout))
    row("Warning Alerts", boolStr(slc.warningAlerts))
    row("Critical Alerts", boolStr(slc.criticalAlerts))
    row("GUI Window", boolStr(ataxia_selfLimbWindowShown()))
  end

  hint("\n  Use 'levi setup <section>' for details on any section.")
  cecho("\n")
end

-- ═══════════════════════════════════════════════════════════════════════
-- SLC (Self Limb Counter)
-- ═══════════════════════════════════════════════════════════════════════
function leviSetup.setupSlc(rest)
  if not selfLimbDamage or not selfLimbDamage.config then
    ataxiaEcho("SLC not initialized. selfLimbDamage.config missing.")
    return
  end

  local cfg = selfLimbDamage.config

  local function slcToggle(key, label, val)
    if key == "guiWindow" and (val == "on" or val == "off") then
      cecho("\n  " .. V .. label .. ": " .. (ataxia_setSelfLimbWindow(val == "on") and (G .. "ON") or (R .. "OFF")))
      return -- a window of this session: nothing to save
    elseif val == "on" then
      cfg[key] = true
      local why
      if key == "autoParry" then why = ataxia_autoParryStart() elseif key == "enabled" then why = ataxia_autoParryWhyNot() end
      cecho("\n  " .. G .. label .. ": ON" .. (why and V .. "  (no parry goes out: " .. why .. ")" or ""))
      save()
    elseif val == "off" then
      cfg[key] = false
      cecho("\n  " .. R .. label .. ": OFF")
      save()
    else
      local on = cfg[key]
      if key == "guiWindow" then on = ataxia_selfLimbWindowShown() end
      cecho("\n  " .. V .. label .. ": " .. (on and (G .. "ON") or (R .. "OFF")))
      cecho("\n  " .. D .. "Use: " .. HL .. "levi setup slc " .. key .. " <on|off>")
    end
  end

  if rest == "" then
    header("SLC -- Self Limb Counter")
    cecho("\n  " .. V .. "Current configuration:\n")

    local toggles = {
      {"enabled",        "Master Toggle"},
      {"autoParry",      "Auto Parry"},
      {"autoShield",     "Auto Shield"},
      {"sscPriority",    "SSC Priority"},
      {"preRestore",     "Restore Before Break"},
      {"partyCallout",   "Party Callout"},
      {"warningAlerts",  "Warning Alerts (2 hit)"},
      {"criticalAlerts", "Critical Alerts (1 hit)"},
      {"guiWindow",      "GUI Window"},
      {"antiShikudo",    "Anti-Shikudo Parry"},
    }

    for i, t in ipairs(toggles) do
      local on = cfg[t[1]]
      if t[1] == "guiWindow" then on = ataxia_selfLimbWindowShown() end
      if t[1] == "autoParry" then on = on and ataxia.settings.use and ataxia.settings.use.parry end -- `parryy none`
      local state = on and (G .. "ON") or (R .. "OFF")
      cecho("\n  " .. HL .. "[" .. i .. "] " .. V .. t[2])
      local pad = string.rep(" ", math.max(1, 24 - #t[2]))
      cecho(pad .. state)
    end

    cecho("\n  " .. D .. "    (Anti-Shikudo works only in the modes auto, stand and defend)")
    cecho("\n\n  " .. V .. "Parry Mode: " .. HL .. (cfg.parryMode or "adaptive"))
    cecho("\n  " .. V .. "Warning Hits: " .. HL .. (cfg.warningHits or 2))
    cecho("\n  " .. V .. "Critical Hits: " .. HL .. (cfg.criticalHits or 1))

    cecho("\n\n  " .. D .. "Toggle features:")
    cecho("\n  " .. HL .. "levi setup slc <key> <on|off>")
    hint("  e.g.: levi setup slc autoShield on")
    cecho("\n  " .. D .. "Set parry mode:")
    cecho("\n  " .. HL .. "levi setup slc parry <mode>")
    hint("  " .. ataxia_parryModeNames)
    cecho("\n  " .. D .. "Set thresholds:")
    cecho("\n  " .. HL .. "levi setup slc warning <hits>")
    cecho("\n  " .. HL .. "levi setup slc critical <hits>")
    cecho("\n")
    return
  end

  local key, val = rest:match("^(%S+)%s+(%S+)$")
  if not key then key = rest end

  -- Parry mode
  if key == "parry" then
    if val and ataxia_setParryMode(val) then
      local why = val ~= "manual" and ataxia_autoParryWhyNot()
      cecho("\n  " .. G .. "Parry mode set to: " .. HL .. val .. (why and V .. "  (no parry goes out: " .. why .. ")" or ""))
      save()
    else
      cecho("\n  " .. V .. "Current parry mode: " .. HL .. (cfg.parryMode or "adaptive"))
      cecho("\n  " .. D .. "Valid modes: " .. ataxia_parryModeNames)
    end
    return
  end

  -- Thresholds
  if key == "warning" and val then
    local n = tonumber(val)
    if n then cfg.warningHits = n; cecho("\n  " .. G .. "Warning hits set to: " .. n); save() end
    return
  end
  if key == "critical" and val then
    local n = tonumber(val)
    if n then cfg.criticalHits = n; cecho("\n  " .. G .. "Critical hits set to: " .. n); save() end
    return
  end

  -- Boolean toggles
  local boolKeys = {
    enabled = "Master Toggle", autoParry = "Auto Parry", autoShield = "Auto Shield",
    sscPriority = "SSC Priority", preRestore = "Restore Before Break", partyCallout = "Party Callout",
    warningAlerts = "Warning Alerts", criticalAlerts = "Critical Alerts",
    guiWindow = "GUI Window", antiShikudo = "Anti-Shikudo Parry",
  }

  if boolKeys[key] then
    slcToggle(key, boolKeys[key], val)
  else
    cecho("\n  " .. W .. "Unknown SLC setting: " .. key)
    cecho("\n  " .. D .. "Type " .. HL .. "levi setup slc" .. D .. " to see all options.")
  end
end
