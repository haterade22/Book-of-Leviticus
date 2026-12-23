--[[mudlet
type: alias
name: Magi Mode
hierarchy:
- Levi_Ataxia
- For Levi
- Levi_062424
- Magi Things
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^mm(?!ap)\s*(.*)$
command: ''
packageName: ''
]]--

-- Not `mmap`: that is the mapper's view of a room or an area.
-- An option that you type here is kept over a restart (misc_scripts/057); the mode and `mm debug` are not.
local arg = matches[2]:lower():trim()

if arg == "" then
  magi.offense.status()
elseif arg == "fire" or arg == "water" or arg == "lock" or arg == "salve" or arg == "group" then
  magi.offense.setMode(arg)
elseif arg == "waterroute" or arg == "route" then
  -- v4.7.421: Tabethys's water route, the mode ww runs; this sets it without attacking.
  magi.offense.setMode("waterroute")
elseif arg == "glaciate" or arg:match("^glaciate%s") then
  -- v4.7.421: the water route glaciates a frozen target at or under this health (or of unknown
  -- health), else lays hypothermia first. off = always hypothermia first. The default is 100.
  local val = arg:match("^glaciate%s+(.-)$")
  local pct = val and tonumber(val:match("^%d+$") or "")
  if val == "off" then
    magi.offense.config.glaciateKillAt = false
  elseif pct and pct <= 100 then
    magi.offense.config.glaciateKillAt = pct
  elseif val then
    ataxiaEcho("Usage: mm glaciate N (a health percentage, 0-100) | mm glaciate off")
    return
  end
  if val then ataxia_keepSetting("magi.offense.config.glaciateKillAt") end
  local killAt = magi.offense.config.glaciateKillAt
  ataxiaEcho("Water route glaciate first: " .. (killAt and ("at " .. killAt .. "% health or less, or unknown health")
    or "off (hypothermia first)"))
elseif arg == "adaptive" or arg == "adaptive on" or arg == "adaptive off" then
  -- v4.7.718: what xx runs. On (the default): the adaptive offense; off: Pharaus's fire path.
  local want = arg:match("^adaptive (%a+)$")
  if want then
    magi.offense.config.adaptive = (want == "on")
    ataxia_keepSetting("magi.offense.config.adaptive")
  end
  ataxiaEcho("xx runs: " .. (magi.offense.config.adaptive ~= false and "ON, the adaptive offense (mode adaptive)."
    or "OFF, Pharaus's fire path (mode fire).") .. " mm adaptive on|off")
elseif arg == "leash" or arg == "leash on" or arg == "leash off" then
  -- The leash (mage/004 leashPick, the Magi wave 2026-12-17): on by default.
  local want = arg:match("^leash (%a+)$")
  if want then
    magi.offense.config.leash = (want == "on")
    ataxia_keepSetting("magi.offense.config.leash")
  end
  ataxiaEcho("Leash: " .. (magi.offense.config.leash ~= false
    and ("ON. A target that left our room gets staffcast horripilation (the Glacial crystal's waterbond) at "
      .. magi.offense.config.leashBelow .. "% or less, unless a kill is ready. Not in ww.")
    or "OFF.") .. " mm leash on|off")
elseif arg == "overload" or arg == "overload on" or arg == "overload off" then
  -- The water route's OVERLOAD step (mage/004, overloadPick). Saved: a learned ability stays learned.
  local want = arg:match("^overload (%a+)$")
  if want then ataxia.settings.magiOverload = (want == "on") end
  ataxiaEcho("Water route overload: " .. (ataxia.settings.magiOverload
    and "ON. With one piece of the focus lock missing (or asthma, or stupidity against an Alchemist), one spare vibration here (alarm, reverberation, lullaby or tremors) gives it, once per mudslide."
    or "OFF. Turn it on with mm overload on, when you have learned OVERLOAD (Crystalism)."))
elseif arg == "debug" then
  magi.offense.state = magi.offense.state or {}
  magi.offense.state.debug = not magi.offense.state.debug
  ataxiaEcho("Magi debug: " .. (magi.offense.state.debug and "ON" or "OFF"))
elseif arg == "vibes" then
  magi.offense.setupVibes()
elseif arg == "reset" then
  magi.offense.reset()
  ataxiaEcho("Magi offense state reset")
elseif arg == "arachnideye" or arg == "arach" then
  magi.offense.config.useArachnideye = not magi.offense.config.useArachnideye
  ataxia_keepSetting("magi.offense.config.useArachnideye")
  ataxiaEcho("Arachnideye: " .. (magi.offense.config.useArachnideye and "ON" or "OFF"))
elseif arg == "webbomb" or arg == "web" then
  magi.offense.config.useWebbomb = not magi.offense.config.useWebbomb
  ataxia_keepSetting("magi.offense.config.useWebbomb")
  ataxiaEcho("Webbomb: " .. (magi.offense.config.useWebbomb and "ON" or "OFF"))
elseif arg == "echo" or arg == "echo on" or arg == "echo off" then
  -- v4.7.429: the compact cast/resonance echoes and the prompt's stage word (mage/004).
  local want = arg:match("^echo (%a+)$")
  if want then
    magi.offense.config.compactEcho = (want == "on")
  else
    magi.offense.config.compactEcho = not magi.offense.compactOn()
  end
  ataxia_keepSetting("magi.offense.config.compactEcho")
  ataxiaEcho("Magi compact echoes and stage word: " .. (magi.offense.compactOn() and "ON" or "OFF"))
elseif arg == "storm" then
  if magi.storm then
    local modes = {"city", "all", "priority"}
    local current = magi.storm.mode or "city"
    local idx = table.index_of(modes, current) or 0
    local next = modes[(idx % #modes) + 1]
    magi.storm.setMode(next)
    ataxia_keepSetting("magi.storm.mode")
  else
    ataxiaEcho("Stormhammer system not loaded.")
  end
else
  ataxiaEcho("Magi modes: fire | water | lock | salve | group | waterroute (or route; ww runs it)")
  ataxiaEcho("Commands: mm debug | mm vibes | mm reset | mm arach | mm web | mm storm | mm glaciate N|off | mm adaptive [on|off] | mm overload [on|off] | mm leash [on|off] | mm echo [on|off] | mm (status)")
end
