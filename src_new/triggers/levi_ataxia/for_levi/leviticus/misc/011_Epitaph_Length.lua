--[[mudlet
type: trigger
name: Epitaph Length
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Classes K-S
- Pariah
- Misc
attributes:
  isActive: 'yes'
  isFolder: 'no'
  isTempTrigger: 'no'
  isMultiline: 'no'
  isPerlSlashGOption: 'no'
  isColorizerTrigger: 'no'
  isFilterTrigger: 'no'
  isSoundTrigger: 'no'
  isColorTrigger: 'no'
  isColorTriggerFg: 'no'
  isColorTriggerBg: 'no'
triggerType: 0
conditonLineDelta: 0
mStayOpen: 0
mCommand: ''
packageName: ''
mFgColor: '#ff0000'
mBgColor: '#ffff00'
mSoundFile: ''
colorTriggerFgColor: '#000000'
colorTriggerBgColor: '#000000'
patterns:
- pattern: ^Your epitaph now consists of (\d+) logographs?\.$
  type: 1
]]--

ataxia.vitals.epitaph = tonumber(matches[2])
-- Phase 2 (2026-12-16): the session state of pariah.dispatch (001 pariah.stamp*). This first-person line is not
-- captured in kb/raw: UNVERIFIED until live check 265 (docs/live-checks.md).
if pariah.stampEpitaph then pariah.stampEpitaph(ataxia.vitals.epitaph) end
if ataxiaBasher.enabled then
  if not ataxiaBasher.manual then
    deleteFull()
  end
else
  selectString(line, 1)
  if ataxia.vitals.epitaph < 2 then
    fg("DimGrey")
    pariah.state.expose = false
  else
    fg("DarkSlateGrey")
    pariah.state.expose = true
  end
  deselect()
  resetFormat()
end
