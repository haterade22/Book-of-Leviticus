--[[mudlet
type: trigger
name: Ground Rune Begun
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
- pattern: ^You begin sketching an? (\w+) rune on the ground\.$
  type: 1
- pattern: '^\[System\]: Running queued [\w! ]+ command: SKETCH (\w+) ON GROUND$'
  type: 1
- pattern: There is no need to duplicate runes.
  type: 3
- pattern: There may not be more than two of a single type of rune per room.
  type: 3
]]--

-- A Runewarden's ground rune began: this room has it (basher/002, ataxiaBasher_groundRuneBegun). OURS, wade of 2026-12-21.
-- And the game's answer to a sketch that lies here already: it names no rune, so the queue's run line before it does (OURS, 2026-12-22).
if line:find("no need to duplicate runes", 1, true) or line:find("more than two of a single type", 1, true) then
  if ataxiaBasher_groundRuneDuplicate then ataxiaBasher_groundRuneDuplicate() end
elseif line:find("^%[System%]") then
  if ataxiaBasher_groundRuneRan then ataxiaBasher_groundRuneRan(matches[2]) end
elseif ataxiaBasher_groundRuneBegun then
  ataxiaBasher_groundRuneBegun(matches[2])
end
