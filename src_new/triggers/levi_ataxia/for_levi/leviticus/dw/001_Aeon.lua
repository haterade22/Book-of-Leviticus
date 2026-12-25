--[[mudlet
type: trigger
name: Aeon
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- DW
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
- pattern: ^Invoking the might of Aeon, you bring down a curse of terrible proportions upon (\w+).$
  type: 1
]]--

dwaeon = false

 selectString(line,1)
  setBold(true)
  fg("DodgerBlue")
  deselect()
  resetFormat()
  
-- The words are Leviticus's; the party of another player reads what happened (2026-12-24).
if ataxia_partyCallAllowed(target) then
  send("pt " .. target .. (ataxia_isMaintainer() and ": AEONED, hit that fucker with asthma!" or ": aeon, asthma next"))
end
