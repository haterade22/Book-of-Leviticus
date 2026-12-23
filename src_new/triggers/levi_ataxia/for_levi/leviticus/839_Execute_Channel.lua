--[[mudlet
type: trigger
name: Execute Channel
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Misc Triggers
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
- pattern: ^With a pop of your knuckles, you bury your foot under (\w+)'s back
  type: 1
- pattern: Your chance for execution lost, you lower your whip in disappointment.
  type: 3
]]--

-- Our own EXECUTE (Subterfuge): the start line names the victim (matched on its first words: the line is longer than a wrapped row), the
-- loss line ends it. A fight log of ours, 2026-12-18 13:59:32 and 13:59:34. serpent/002, "EXECUTE IS A CHANNEL".
if matches[2] then
  if serpent and serpent.onExecuteBegun then serpent.onExecuteBegun(matches[2]) end
elseif serpent and serpent.onExecuteLost then
  serpent.onExecuteLost()
end
