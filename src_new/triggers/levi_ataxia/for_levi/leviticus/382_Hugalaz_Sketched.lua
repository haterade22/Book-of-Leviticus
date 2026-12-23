--[[mudlet
type: trigger
name: Hugalaz Sketched
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Basher
- Bashing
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
- pattern: ^With a flourish, you finish sketching a hugalaz rune\.$
  type: 1
- pattern: ^There is no need to duplicate runes\.$
  type: 1
- pattern: ^You begin sketching a hugalaz rune on .+\.$
  type: 1
]]--

-- The rune is on the blade: finished now, or there already. Nothing happens unless we wait for it. The runeblade job (gear_system/003)
-- and gowade (mnemosyne/128) read the second line too, each only for its own sketch; while a basher round waits for hugalaz neither runs.
if matches[1]:find("^You begin") then
  if ataxiaBasher_rwHugalazBegun then ataxiaBasher_rwHugalazBegun() end
elseif ataxiaBasher_rwHugalazDone then
  ataxiaBasher_rwHugalazDone()
end
