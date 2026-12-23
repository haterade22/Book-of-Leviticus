-- test_auto_update.lua -- there is no remote update; the package-name migration stays (v4.7.729)
--
-- Nothing is downloaded at load (until v4.7.729 the load printed "Update check failed: ... 404"); `sysupdate` shows the
-- link to the public page (v4.7.833), and what two installed copies of the package (Levi_Ataxia and Book_of_Leviticus) need is still there.

local mock = require("mock_mudlet")

local UPDATER = "src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/021_Auto_Update.lua"
local ALIAS = "src_new/aliases/levi_ataxia/for_levi/levi_062424/201_Sysupdate.lua"

ataxia = ataxia or {}
ataxiaVersion = "1.0.0"
local realEcho, realAtaxiaEcho, realTimer = ataxia_Echo, ataxiaEcho, tempTimer
local realPackages, realUninstall, realDownload = getPackages, uninstallPackage, downloadFile

local OLD, NEW = "Levi_Ataxia", "Book_of_Leviticus"
local there, refuse, calls, timers, said, downloads

local function runTimers()
  local i = 1
  while i <= #timers do
    local code = timers[i]
    if type(code) == "string" then assert(loadstring(code))() else code() end
    i = i + 1
  end
end

local function heard(part) return table.concat(said, "\n"):find(part, 1, true) ~= nil end
local function names() return table.concat(there, "+") end

local function mudlet(packages)
  there, refuse, calls, timers, said, downloads = packages, 0, {}, {}, {}, {}
  ataxia_Echo = function(s) said[#said + 1] = s end
  ataxiaEcho = ataxia_Echo
  tempTimer = function(_, code) timers[#timers + 1] = code end
  downloadFile = function(path, url) downloads[#downloads + 1] = tostring(url) end
  getPackages = function() return { unpack(there) } end
  uninstallPackage = function(name)
    calls[#calls + 1] = "uninstall " .. name
    if refuse > 0 then refuse = refuse - 1; return nil, "a profile save is in progress, try again once it has finished" end
    for i, p in ipairs(there) do
      if p == name then table.remove(there, i); return true end
    end
    return nil, "package '" .. name .. "' is not installed"
  end
end

-- Loads the script and returns the function that it registered for sysLoadEvent.
local function loadScript()
  local realRegister, onLoad = registerAnonymousEventHandler, nil
  registerAnonymousEventHandler = function(event, f) if event == "sysLoadEvent" then onLoad = f end return 1 end
  dofile(UPDATER)
  registerAnonymousEventHandler = realRegister
  return onLoad
end

describe("no remote update", function()
  it("downloads nothing at load, and removes the old name when both are there", function()
    mudlet({ OLD, NEW })
    local onLoad = loadScript()
    expect(onLoad ~= nil).toBe(true)
    expect(onLoad).toBe("ataxia.updater.onLoad") -- by name: a closure is there twice after an import
    ataxia.updater.onLoad()
    runTimers()
    expect(#downloads).toBe(0)
    expect(names()).toBe(NEW)
    expect(heard("Restart Mudlet when you can")).toBe(true)
  end)

  it("has none of the functions of the remote update", function()
    mudlet({ NEW })
    loadScript()
    for _, f in ipairs({ "checkVersion", "doUpdate", "onDownloadDone", "onDownloadError", "installDownload", "swapPackage",
                         "clearLeftover", "removeLeftover", "backupProfile", "downloadPath", "isNewer", "packageName" }) do
      expect(ataxia.updater[f]).toBe(nil)
    end
  end)

  it("sysupdate shows the link to the public page, and downloads nothing", function()
    mudlet({ NEW })
    local realLink, code = cechoLink, nil
    cechoLink = function(_, c) code = c end
    dofile(ALIAS)
    cechoLink = realLink
    expect(#downloads).toBe(0)
    expect(heard("Nothing updates by itself")).toBe(true)
    expect(code).toBe('openUrl("https://github.com/haterade22/Book-of-Leviticus/releases/latest")')
    for _, s in ipairs(said) do expect(s:find("[^\1-\127]") == nil).toBe(true) end -- pure ASCII
  end)
end)

-- Stage 2 of the rename (docs/plans/system-rename.md): the package was Levi_Ataxia until v4.7.585 and is Book_of_Leviticus since then.
describe("the package-name migration", function()
  it("removes the other one after an install by hand, in both directions, also when a save is running", function()
    for _, case in ipairs({ { OLD, NEW }, { NEW, OLD } }) do
      mudlet({ case[1] })
      loadScript()
      refuse = 3
      there[#there + 1] = case[2]
      ataxia.updater.onInstalled("sysInstallPackage", case[2])
      runTimers()
      expect(names()).toBe(case[2])
      expect(heard("Removed the package " .. case[1] .. ": " .. case[2] .. " replaces it")).toBe(true)
    end
  end)

  it("says what to do when Mudlet never lets the other one go, and does not try for ever", function()
    mudlet({ OLD, NEW })
    loadScript()
    refuse = 1000
    ataxia.updater.onInstalled("sysInstallPackage", NEW)
    runTimers()
    expect(#calls < 40).toBe(true)
    expect(heard("each trigger fires twice. Remove Levi_Ataxia in the Package Manager")).toBe(true)
  end)

  it("removes nothing when one of them is alone, or for a package that is not ours", function()
    loadScript()
    for _, case in ipairs({ { { OLD }, OLD }, { { NEW }, NEW }, { { OLD }, NEW }, { { NEW }, OLD }, { { OLD, NEW }, "ataxia-fonts" } }) do
      mudlet(case[1])
      ataxia.updater.removeOther(case[2])
      expect(#calls).toBe(0)
    end
    mudlet({ OLD, NEW })
    ataxia.updater.onInstalled("sysInstallPackage", "mudlet-mapper")
    expect(#timers).toBe(0)
  end)

  it("knows our package by both names", function()
    loadScript()
    for name, ours in pairs({ [OLD] = true, [NEW] = true, ["Levi_Ataxia (1)"] = true, ["mudlet-mapper"] = false, Dementia_Mapper = false }) do
      expect(ataxia.updater.isOurs(name)).toBe(ours)
    end
    expect(ataxia.updater.isOurs(nil)).toBe(false)
  end)

  it("loads the settings after an install under each name, and not for another package", function()
    local realLoad, realCheck, realAtaxia, realFull = ataxia_loadSettings, ataxiaCheckForMissing, ataxiaEcho, ataxia.loaded
    local loads, once, realOnce = 0, 0, ataxia_precacheOnce
    ataxiaEcho = function() end
    ataxia_loadSettings = function() loads = loads + 1 end
    ataxiaCheckForMissing = function() end
    ataxia_precacheOnce = function() once = once + 1 end
    ataxia.loaded = nil
    local before = {}
    for k, v in pairs(_G) do before[k] = v end
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/003_Install_System.lua")
    for _, name in ipairs({ OLD, NEW, "mudlet-mapper" }) do ataxia_updateApplied("sysInstallPackage", name) end
    local loadsBefore = loads
    ataxia.loaded = true -- an import while connected: no load, and no login after it
    ataxia_updateApplied("sysInstallPackage", NEW)
    for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
    for k, v in pairs(before) do _G[k] = v end
    ataxia_loadSettings, ataxiaCheckForMissing, ataxiaEcho, ataxia.loaded = realLoad, realCheck, realAtaxia, realFull
    ataxia_precacheOnce = realOnce
    expect(loadsBefore).toBe(2)
    expect(loads).toBe(2)
    expect(once).toBe(3) -- the carried minerals (rift/002)
  end)
end)

-- Restore what other test files share.
ataxia_Echo, ataxiaEcho, tempTimer = realEcho, realAtaxiaEcho, realTimer
getPackages, uninstallPackage, downloadFile = realPackages, realUninstall, realDownload
