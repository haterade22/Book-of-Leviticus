--[[mudlet
type: trigger
name: Nightmare Forms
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
- pattern: ^A twisted nightmare forms in the wake of fresh death
  type: 1
- pattern: ^Pale vapour spills across the ground as a manifested nightmare drifts silently into view
  type: 1
]]--

-- A manifested nightmare (Dreambound, Dreamcursed) formed after a kill, or appeared in our room (the walk-in
-- line may also print when one forms here: "appeared", always this room). Verbatim, from the
-- death records of our own client (<profile>/wades/deaths/):
--   2026-12-14_154419.txt 15:44:04.473 "A twisted nightmare forms in the wake of fresh death, nebulous dreamflames
--     giving way to a haunting melody." (106 columns: one row)
--   2026-12-03_103733.txt 10:33:49.670 "Pale vapour spills across the ground as a manifested nightmare drifts
--     silently into view." (88 columns)
-- The form line comes to the KILLER, also from the room next door (a kill by our damage over time): where the
-- nightmare is, the swarm decides (mnemosyne/009 S.onSpawnFormed, S._spawnPlace). Explorer on or off.
local SW = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
if SW and SW.onSpawnFormed then
  local how = (line and line:find("drifts silently into view", 1, true)) and "appeared" or "formed"
  pcall(SW.onSpawnFormed, how)
end
