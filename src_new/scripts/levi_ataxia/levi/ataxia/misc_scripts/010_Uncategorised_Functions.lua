--[[mudlet
type: script
name: Uncategorised Functions
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

function math.round(number, decimals) 
    decimals = decimals or 0 
    return tonumber(("%."..decimals.."f"):format(number))
end

-- THE SOUND OF AN ALARM (v4.7.856): <profile>/Alerts/<name>.mp3 when the player has put that file there. LEVI ships no sound, and playSoundFile
-- says nothing about a file that is not there: until 2026-12-24 none of the alarms could be heard. Without the file Mudlet's own alert() marks the
-- button in the task bar, and with no number the mark stays until the player looks (alert(3) took it away after 3 s, also Mudlet's own). It does nothing
-- while Mudlet has the focus, and a minimised Mudlet is marked already by its option "Notify on new data". Returns "sound", "window" or nil.
function ataxia_alarmFile(name)
  local path = getMudletHomeDir() .. "/Alerts/" .. name .. ".mp3"
  local file = io.open(path, "rb")
  if not file then return nil end
  file:close()
  return path
end
function ataxia_alarmSound(name)
  local path = ataxia_alarmFile(name)
  if path then
    playSoundFile(path)
    return "sound"
  end
  if alert then
    alert()
    return "window"
  end
end

-- Update the warning text kept by the @warning prompt tag

ataxiaTemp.warningText = ""

function ataxia_setWarning(message, duration)
  ataxiaTemp.warningText = "<a_blue>( <red>" .. message .. " <a_blue>) "
  if ataxiaTemp.warningTimer then killTimer(ataxiaTemp.warningTimer) end
  ataxiaTemp.warningTimer = tempTimer(duration, [[ataxiaTemp.warningTimer = nil; ataxiaTemp.warningText = ""]])
  
  ataxiaBasher_alert("Normal")

end

function ataxia_paused()
  if ataxia.settings.paused then
    return true
  else
    return false
  end
end