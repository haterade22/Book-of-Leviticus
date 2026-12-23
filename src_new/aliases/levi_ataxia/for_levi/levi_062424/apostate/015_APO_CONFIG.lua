--[[mudlet
type: alias
name: apoconfig
hierarchy:
- Levi_Ataxia
- Classes
- Apostate
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^apoconfig(?: (\w+))?(?: (\w+))?$
command: ''
packageName: ''
]]--

-- `apoconfig` shows the Apostate's saved switches; `apoconfig sleep on|off` (the sleep finisher, OFF by default: its
-- premise is not proven, .claude/classes/apostate.md); `apoconfig opener on|off` (the pentagram and daemon opener, ON
-- by default). Phase 3 (2026-12-18): `check` (the asthma check, ON), `fork` (the LOCK/MENTAL loop, ON), `paraslot`
-- (paralysis leaves its second slot while the opponent model is confident, OFF), `hunt` (DAEGGER HUNT on the MENTAL
-- route, OFF). Saved in ataxia.settings.apostate (apostate/015, apostate.setting).
-- Case does not matter: `apoconfig SLEEP On` is `apoconfig sleep on`.
local key = type(matches[2]) == "string" and matches[2] ~= "" and matches[2]:lower() or nil
local value = type(matches[3]) == "string" and matches[3] ~= "" and matches[3]:lower() or nil
local names = "<white>sleep<NavajoWhite>, <white>opener<NavajoWhite>, <white>check<NavajoWhite>, "
  .. "<white>fork<NavajoWhite>, <white>paraslot<NavajoWhite> or <white>hunt<NavajoWhite>"
if value and value ~= "on" and value ~= "off" then
  ataxiaEcho("apoconfig: on or off, after " .. names .. ".")
  return
end
ataxia.settings.apostate = ataxia.settings.apostate or {}
local known = { sleep = true, opener = true, check = true, fork = true, paraslot = true, hunt = true }
if key and not known[key] then
  ataxiaEcho("apoconfig: " .. names .. ", then on or off.")
  return
end
if key and value then
  ataxia.settings.apostate[key] = (value == "on")
  ataxia_saveSettings(false)
end
local function state(k) return apostate and apostate.setting and apostate.setting(k) and "<green>on" or "<white>off" end
ataxiaEcho("Apostate: sleep finisher " .. state("sleep") .. "<NavajoWhite>, opener " .. state("opener")
  .. "<NavajoWhite>, asthma check " .. state("check") .. "<NavajoWhite>, lock/mental fork " .. state("fork")
  .. "<NavajoWhite>, learned paralysis slot " .. state("paraslot") .. "<NavajoWhite>, daegger hunt " .. state("hunt")
  .. "<NavajoWhite>. Change: <white>apoconfig <name> on|off<NavajoWhite>.")
