--[[mudlet
type: trigger
name: Latency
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
- pattern: ^(\w+) looks suddenly nauseous, a ghostly pallor suffusing \w+ features.$
  type: 1
]]--

if isTargeted(matches[2]) then
  tarAffed("burrow")
  -- Phase 2 (2026-12-16): the session state of pariah.dispatch (001 pariah.stamp*). This first-person line is not
  -- captured in kb/raw: UNVERIFIED until live check 265 (docs/live-checks.md).
  if pariah.stampLatency then pariah.stampLatency() end

  if pariah.state.latencyTimer then killTimer(pariah.state.latencyTimer) end
  pariah.state.latencyTimer = tempTimer(12, [[ pariah.state.latencyTimer = nil ]])

  if haveAff("voyria") then
    ataxia_boxEcho("TARGET PRIMED FOR DEATH", "DimGrey")
  end
end

ataxia_boxEcho("TARGET HAS LATENCY", "DimGrey")