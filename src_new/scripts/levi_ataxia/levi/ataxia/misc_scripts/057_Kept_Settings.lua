--[[mudlet
type: script
name: Kept Settings
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    KEPT SETTINGS (v4.7.807). A class option lives in the `config` table of its own script, and that script sets it again at each load. So a
    word that a player typed (`srevade off`, `dwscythe 12345`) was gone after a restart of Mudlet and after each import of the package, and
    nothing said so. The saved copy is ataxia.settings.kept["<path>"].

    ataxia_keepSetting(path)   a command calls it right after it changed the value at `path`: save it. true, or false and why (also said)
    ataxia_applyKept()         after a load: note the defaults that the scripts just set, then put the kept values over them

    ONLY WHAT DIFFERS FROM THE DEFAULT IS KEPT. A player who types the default again has nothing saved, so a better default of a later version
    reaches that player too. A new option of this kind needs a row in PATHS and the call in its command, no more.
    The default is what the script set when it ran. A script with `config = config or {}` leaves the typed value there at an import, so such a
    row names its default itself, in the third field (tools/check_import.py compares it with the script).
    The mutes (`mute <name>`) are kept as a whole list, ataxia.settings.muted: ataxia_keepMutes().
]]--

ataxiaTemp = ataxiaTemp or {}

-- { where the value lives, the command that sets it, the default when the script keeps its table over an import }
local PATHS = {
  {"bard.config.echoStrategy", "bardecho", true},
  {"blademaster.state.autoRetry", "bmretry"},
  {"blademaster.config.retryWindow", "bmretry"},
  {"chasing_Targets", "tch", false},
  {"depthswalker.config.scytheId", "dwscythe"},
  {"depthswalker.config.assess", "dwassess"},
  {"depthswalker.config.attuneEvery", "dwattune"},
  {"magi.offense.config.adaptive", "mm adaptive", true},
  {"magi.offense.config.compactEcho", "mm echo", true},
  {"magi.offense.config.glaciateKillAt", "mm glaciate", 100},
  {"magi.offense.config.leash", "mm leash", true},
  {"magi.offense.config.useArachnideye", "mm arach", false},
  {"magi.offense.config.useWebbomb", "mm web", false},
  {"magi.storm.mode", "mm storm", "city"},
  {"pariah.config.sand", "pariah sand"},
  {"reboundHold.config.enabled", "rbhold"},
  {"rw2h.config.overwhelmProne", "rw2h", "tendons"},
  {"serpent.config.autoEvade", "srevade"},
  {"serpent.config.engagedEvade", "srevade engaged"},
  {"serpent.config.hypnosisRider", "srhypno"},
  {"serpent.config.hypnoWaitStuck", "srhypno wait"},
  {"serpent.config.killRoutes", "srroutes"},
  {"serpent.config.adaptive", "srroutes adapt"},
  {"serpent.config.curareByModel", "srroutes curare"},
  {"serpent.config.pairHerbs", "srroutes pair"},
  {"serpent.config.darkshadeKill", "srroutes darkshade"},
}
local KNOWN = {}
for _, row in ipairs(PATHS) do KNOWN[row[1]] = row[2] end

-- The scripts set their defaults again only when they run: this mark says that they just did. The two events below also come without
-- that (sysInstallPackage names every package), and what the options hold then is no default.
ataxiaTemp.keptFresh = true
ataxiaTemp.keptDefaults = ataxiaTemp.keptDefaults or {} -- path -> { v = the default }

-- The table that holds the value, and its key there.
local function holder(path)
  local t, key = _G, nil
  for part in path:gmatch("[^.]+") do
    if key then t = t[key] end
    if type(t) ~= "table" then return nil end
    key = part
  end
  return t, key
end

local function loaded()
  return type(ataxia) == "table" and ataxia.loaded and type(ataxia.settings) == "table"
end

local function store(name)
  if type(ataxia.settings[name]) ~= "table" then ataxia.settings[name] = {} end
  return ataxia.settings[name]
end

local function save()
  if ataxia_saveSettings then ataxia_saveSettings(false, {keepNdb = true}) end
end

local function refused(what, why)
  ataxiaEcho(what .. " holds until the next load only: " .. why)
  return false, why
end

local NOT_LOADED = "your settings are not loaded yet. Type it again after the login."

function ataxia_keepSetting(path)
  if not KNOWN[path] then return refused(tostring(path), "it has no row in misc_scripts/057_Kept_Settings.") end
  if not loaded() then return refused(KNOWN[path], NOT_LOADED) end
  local t, key = holder(path)
  if not t then return refused(KNOWN[path], path .. " is not there.") end
  local v, default, kept = t[key], ataxiaTemp.keptDefaults[path], store("kept")
  if default and default.v == v then v = nil end
  if kept[path] ~= v then
    kept[path] = v
    save()
  end
  return true
end

function ataxia_applyKept()
  if not (loaded() and ataxiaTemp.keptFresh) then return 0 end
  ataxiaTemp.keptFresh = nil
  local kept, said, count = store("kept"), {}, 0
  for _, row in ipairs(PATHS) do
    local path, t, key = row[1], holder(row[1])
    if t then
      local v, default = kept[path], row[3]
      if default == nil then default = t[key] end
      ataxiaTemp.keptDefaults[path] = {v = default}
      if v ~= nil then
        t[key] = v
        count = count + 1
        said[#said + 1] = row[2] .. " (" .. key .. " " .. (v == true and "on" or v == false and "off" or tostring(v)) .. ")"
      end
    end
  end
  if type(ataxia.settings.muted) == "table" then
    muteList = ataxia.settings.muted
  elseif next(muteList or {}) then -- muted in a session of a version before this store
    ataxia_keepMutes()
  end
  local mutes = 0
  for _ in pairs(muteList or {}) do mutes = mutes + 1 end
  if mutes > 0 then said[#said + 1] = mutes .. " muted (mute show)" end
  if #said > 0 then ataxiaEcho("Kept from before: " .. table.concat(said, ", ") .. ".") end
  return count
end

function ataxia_keepMutes()
  if not loaded() then return refused("This", NOT_LOADED) end
  ataxia.settings.muted = muteList
  save()
  return true
end

-- A start of Mudlet raises the first event (after the settings are read), an import into a running session only the second.
for _, id in ipairs(ataxiaTemp.keptHandlers or {}) do killAnonymousEventHandler(id) end
ataxiaTemp.keptHandlers = {
  registerAnonymousEventHandler("ataxia system loaded", "ataxia_applyKept"),
  registerAnonymousEventHandler("sysInstallPackage", "ataxia_applyKept"),
}
