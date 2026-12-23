--[[mudlet
type: trigger
name: Gear Rage Threshold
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
- pattern: ^Your attacks will deal (\d+)% bonus damage so long as you have (\d+) battlerage or more
  type: 1
- pattern: ^Status:\s+\w+
  type: 1
- pattern: ^This effect persists only within the waters of the Mnemosyne\.$
  type: 1
- pattern: '----------'
  type: 2
- pattern: '[Type MORE'
  type: 2
- pattern: ''
  type: 7
]]--

-- THE GAME TELLS US THE RAGE FLOOR (v4.7.231). From the gear TOTAL BONUSES summary:
--
--   "Your attacks will deal 23% bonus damage so long as you have 40 battlerage or more."
--
-- `bash floor 40` was always a manual restatement of this number, and a manual restatement
-- goes stale the moment the gear changes. Reading it from the game's own summary means the
-- floor is right by construction -- swap the chest and the floor follows.
--
-- ANCHORED (2026-12-15): a tell or a chat that quotes the sentence must not change our floor.
-- GEAR PROBE prints the same line, also for a piece we do not wear, so the probe's `Status:` line is
-- read, with the rules, the pager line and the prompt that say where the probe ends.
--
-- The work lives in gearAudit.onFloorLine (gear_system/001) so it is unit-testable; this body only
-- routes. Nil-guarded because triggers load independently of scripts.
if gearAudit and gearAudit.onFloorLine then
  gearAudit.onFloorLine(line, isPrompt and isPrompt())
end
