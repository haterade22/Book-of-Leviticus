--[[mudlet
type: script
name: Auto_Update
hierarchy:
- Levi_Ataxia
- Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--


-- The package-name migration. Nothing updates by itself (v4.7.729): the player imports the package by hand, from the
-- public page that `sysupdate` links (v4.7.833) or from a local build. Only what two installed copies of
-- our package need is left here.
ataxia.updater = ataxia.updater or {}

-- The names that our package can have: the one before v4.7.586, and the one since then (docs/plans/system-rename.md,
-- stage 2). Mudlet takes the name from the package's config.lua, not from the file.
local OLD_NAME, NEW_NAME = "Levi_Ataxia", "Book_of_Leviticus"
-- Mudlet refuses uninstallPackage while a profile save runs, so the removal retries once a second.
local UNINSTALL_MAX_TRIES = 30

local function installed(name)
  for _, p in ipairs(getPackages and getPackages() or {}) do
    if p == name then return true end
  end
  return false
end

-- Is this one of our packages? Loose, as it always was: a copy from the loose XML has the name of that file.
function ataxia.updater.isOurs(name)
  local n = tostring(name or ""):lower()
  return n:find("ataxia", 1, true) ~= nil or n:find(NEW_NAME:lower(), 1, true) ~= nil
end

-- With both packages installed, each trigger fires twice. `keep` stays, the other name goes. Called from a
-- string timer, because it can remove the package that this function came from.
function ataxia.updater.removeOther(keep, tries)
  tries = tries or 1
  local other = (keep == NEW_NAME and OLD_NAME) or (keep == OLD_NAME and NEW_NAME) or nil
  if not other or not installed(keep) or not installed(other) then
    return
  end
  local _, err = uninstallPackage(other)
  if not installed(other) then
    ataxia_Echo("Removed the package " .. other .. ": " .. keep .. " replaces it. Your settings stay.")
    ataxia_Echo("Restart Mudlet when you can: the old scripts are in memory until then.")
  elseif tries < UNINSTALL_MAX_TRIES then
    tempTimer(1, string.format("ataxia.updater.removeOther(%q, %d)", keep, tries + 1))
  else
    ataxia_Echo("<red>Both " .. keep .. " and " .. other .. " are installed, so each trigger fires twice. Remove "
      .. other .. " in the Package Manager." .. (type(err) == "string" and (" (" .. err .. ")") or ""))
  end
end

-- An import by hand of our package: with the other name still installed, each trigger fires twice.
function ataxia.updater.onInstalled(_, name)
  if not ataxia.updater.isOurs(name) then
    return
  end
  tempTimer(1, string.format("ataxia.updater.removeOther(%q)", name))
end

-- By name, and never by a kept id: `ataxia` is saved to disk, so a kept id is from an earlier session, and
-- killAnonymousEventHandler then removes the handler of another script that has this number now. Mudlet replaces a
-- handler of the same name by itself.
if registerNamedEventHandler then
  registerNamedEventHandler("LEVI updater", "sysInstallPackage", "sysInstallPackage", ataxia.updater.onInstalled)
else
  registerAnonymousEventHandler("sysInstallPackage", ataxia.updater.onInstalled) -- a Mudlet before 4.14
end

-- Both there from an earlier session: the new name stays.
function ataxia.updater.onLoad()
  tempTimer(2, string.format("ataxia.updater.removeOther(%q)", NEW_NAME))
end
registerAnonymousEventHandler("sysLoadEvent", "ataxia.updater.onLoad") -- by name: a closure is added again by each import
