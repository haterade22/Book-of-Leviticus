--[[mudlet
type: trigger
name: Wall
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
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
- pattern: A wall blocks your way.
  type: 3
- pattern: A wall bars your path.
  type: 3
- pattern: ^(.+) stops you from moving that way.$
  type: 1
]]--

walkblocked = true

-- A WALL ON A WALK OF OURS: by hand, by the mapper, or by a chase. `ataxiaBasher_wallBlocked`
-- (basher/013) jumps the direction we SENT last: mountjump from the saddle, leap on foot. The reasons,
-- and the two faults of the code that was here until v4.7.558, are in that file.
--
-- During a Mnemosyne auto-sweep the explorer owns wall recovery (mnemosyne/025 -> onWallBlocked). A
-- second jump from here would `addclearfull`-wipe the one the explorer queued.
local exploring = ataxia.mnemosyne and ataxia.mnemosyne.explore and ataxia.mnemosyne.explore.on
-- There a denizen that blocks the swarm's step out is answered with the jump at once (mnemosyne/009, 2026-12-23).
local swarm = exploring and ataxia.mnemosyne.swarm
if swarm and swarm.onStepBlocked and matches and matches[2] then swarm.onStepBlocked(matches[2]) end
-- Nor while `pvpleave` waits: it has its own answer to a wall (misc_scripts/055, trigger 819).
if not exploring and ataxiaBasher_wallBlocked and not (ataxia_leaving and ataxia_leaving()) then ataxiaBasher_wallBlocked() end
