--[[mudlet
type: trigger
name: Third Party Transfix Unblind
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- Mage
- General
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
- pattern: ^(\w+) attempts to transfix (\w+), but succeeds only in curing \w+ blindness\.$
  type: 1
]]--

-- As 010: only the miss of a Magi who is with us, and never at one of us (2026-12-24). The line of an enemy Magi who tried our ally sent
-- our own transfix at that ally, and the clear took every queue. "you" fits the pattern too: a party member who duels us.
if gmcp.Char.Status.class == "Magi" and ataxia_isFriend and ataxia_isFriend(matches[2]) and not ataxia_isFriend(matches[3])
  and matches[3]:lower() ~= "you" then
  send("queue addclear freestand cast transfix " .. matches[3])
end
