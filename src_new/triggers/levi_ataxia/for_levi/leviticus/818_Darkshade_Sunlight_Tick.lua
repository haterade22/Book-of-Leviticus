--[[mudlet
type: trigger
name: Darkshade Sunlight Tick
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
- pattern: ^Sunlight shines down upon you mercilessly, rippling across your skin like fire\.$
  type: 1
- pattern: ^The sun has rendered you too weak to move a muscle\.$
  type: 1
]]--

-- Our darkshade's sunlight ticks (2026-12-17; ataxia/023, the darkshade clock): a tick every 2.0 s with a lightwall in
-- the room, every 6.0 s in daylight without one, and the 7th is the paralysis line (ANOTHER PLAYER:
-- kb/raw/logs/2026-11-01_nikita_depthswalker-vs-serpent_win_X8pRorzR.txt:1181, :1520; the Claes log :3640-3868).
-- The 5th tick prioritises our darkshade cure (ataxia/004 ataxia_darkshadeTick).
if ataxia_darkshadeTick then
  ataxia_darkshadeTick(matches[1]:find("too weak", 1, true) and "paralysis" or "tick")
end
