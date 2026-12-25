--[[mudlet
type: trigger
name: Green Inhitbit
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- Illusions
attributes:
  isActive: 'yes'
  isFolder: 'no'
  isTempTrigger: 'no'
  isMultiline: 'no'
  isPerlSlashGOption: 'no'
  isColorizerTrigger: 'yes'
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
mFgColor: '#00ff00'
mBgColor: '#ffffff'
mSoundFile: ''
colorTriggerFgColor: '#000000'
colorTriggerBgColor: '#000000'
patterns:
- pattern: ^You spit a thick gob of slime at (.+), coating (\w+) and inhibiting (\w+) ability to heal\.$
  type: 1
]]--

-- The words are Leviticus's; the party of another player reads what happened (2026-12-24).
if ataxia_partyCallAllowed(matches[2]) then
  if ataxia_isMaintainer() then
    send("pt Inhibt delivered to the fat slut " ..matches[2]..  " It will not heal!")
  else
    send("pt " .. matches[2] .. ": inhibited, no healing")
  end
end


