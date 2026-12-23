--[[mudlet
type: trigger
name: Lightwall
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- Serpent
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
- pattern: ^You form a ball of light in your palm and hurl it (\w+)\.$
  type: 1
- pattern: ^There is already a lightwall in that direction\.$
  type: 1
]]--

lightwall = true
-- Searing Light (v4.7.307): the basher's conjure named an exit that already carries a wall, so that
-- direction is spent for this room and the attempt is forgotten -- the next round tries another.
-- Only on the refusal's own line (v4.7.839): the first pattern is a cast that WORKED. Read as a refusal it re-opened the room, and a second
-- wall went up at the next exit: 93 of 217 casts of one wade, 316 s of equilibrium (2026-12-23).
if line:find("already a lightwall", 1, true) and ataxiaBasher_lightwallRefused then ataxiaBasher_lightwallRefused() end