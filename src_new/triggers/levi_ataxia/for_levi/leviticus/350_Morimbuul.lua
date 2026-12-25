--[[mudlet
type: trigger
name: Morimbuul
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Basher
- Bashing
- Basher Lines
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
- pattern: You begin to struggle free of your entanglement.
  type: 3
]]--

-- Not in the tower while the card layer is on (basher/010): it draws the card itself, and this `cq all` would delete a queued step out or shield.
local layer = ataxiaBasher.inMnemosyne and ataxiaBasher.mnemLdeck and ataxiaBasher.mnemLdeck.enabled
if ataxiaBasher.morimbuul == true and ataxiaBasher.enabled and not layer then
send("cq all;queue addclear free ldeck draw morimbuul")
end