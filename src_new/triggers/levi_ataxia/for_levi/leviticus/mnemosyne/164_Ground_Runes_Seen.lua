--[[mudlet
type: trigger
name: Ground Runes Seen
hierarchy:
- Levi_Ataxia
- Ataxia
- Mnemosyne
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
- pattern: has been sketched into the ground here.
  type: 0
]]--

-- The room's row names the runes on its ground: "The sun shines brightly overhead. A rune like a lightning bolt has been sketched into the
-- ground here. A rune that looks like a nail has been sketched into the ground here." (OURS, 2026-12-22). basher/002 keeps them for each room.
-- The line above is the room's title: it says whose row this is.
if ataxiaBasher_groundRunesSeen then
  local n = getLineNumber()
  local above = n and n > 0 and getLines(n - 1, n)
  ataxiaBasher_groundRunesSeen(line, type(above) == "table" and above[1] or nil)
end
