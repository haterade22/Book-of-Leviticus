--[[mudlet
type: trigger
name: FORMED
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- DRAGON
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
- pattern: With an ear-splitting roar, you rear back your draconic head and scream out your triumph.
  type: 3
- pattern: Reveling in your total mastery of the form, you beat your mighty wings, throw your massive head back, and roar
    your challenge to the world. You are Dragon!
  type: 3
]]--

-- GMCP names the Dragon before this line (OURS, 2026-12-23). Should it not, nothing is raised: the profile would be saved as the one of the
-- old class. The notice after the class change (deffing/002) then names it.
local cls = tostring(gmcp.Char.Status.class)
if cls:find("Dragon") then ataxia_raiseClassProfile(cls) end
ataxia.settings.paused = false
ataxiaEcho("System has been "..(ataxia.settings.paused and "<red>paused." or "<green>unpaused."))