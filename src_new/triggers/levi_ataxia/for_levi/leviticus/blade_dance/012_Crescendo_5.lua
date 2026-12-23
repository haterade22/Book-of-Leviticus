--[[mudlet
type: trigger
name: Crescendo 5
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Classes A-J
- Bard
- Bard Rework
- Blade Dance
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
- pattern: You sense that your crescendo is at hand, and it is time to bring the performance that is (\w+) to a close\.$
  type: 1
]]--

-- The finale gate, per target (the second review of the Bard phase 2): the name in the line must be OUR target, and
-- the gate stores that name (bard.finaleAtHand compares it), so a finale at hand on one person is never sent at
-- another. It does not write the count: crescendo has no cap at five (six seen, log A :823), and the count is
-- ataxia_bardCrescendoStep's. UNVERIFIED that the word is the target's name: no capture of this line (live check 257).
if type(target) == "string" and matches[2] and matches[2]:lower() == target:lower() then
  bladefinale = target
  ataxia_boxEcho("CRESCENDO FINALE", "red")
end