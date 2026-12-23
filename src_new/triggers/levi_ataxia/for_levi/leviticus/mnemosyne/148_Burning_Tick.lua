--[[mudlet
type: trigger
name: Mnemosyne Burning Tick
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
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
- pattern: Flames lick around you - you are on fire!
  type: 3
]]--

-- A TICK OF OUR OWN BURNING (OURS: 14 in the two raw wade records of 2026-12-15, every one while `burning` was up; 10 s apart).
-- "Health lost: N (fire)." follows in the same packet: 28 to 80 at one to four stacks. Trigger 351 hands that row to
-- mnemosyne/024_Tender_Salve (T.onHit), which counts what burning has cost since it began (the tender-salve rule).
local T = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.tender
if T and T.onTickLine then T.onTickLine() end
