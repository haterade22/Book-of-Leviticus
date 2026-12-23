--[[mudlet
type: trigger
name: Farsee Flash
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
- pattern: ^You see that (\w+) is located at (.+)\.$
  type: 1
]]--

-- A FARSEE answer blinks the room on the mapper (misc_scripts/056 leviFlashRoomName). The same line feeds the
-- locate relay (locate_relay/003), whose folder is on only during a relay run; this one is always on.
if leviFlashRoomName then
  local n, why = leviFlashRoomName(matches[3])
  if not n and why and leviDebug then leviDebug("locate", "no flash: " .. why) end
end
