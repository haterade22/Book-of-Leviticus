--[[mudlet
type: trigger
name: Corrupted Priest Kills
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
- pattern: ^A terrible flash and an instant of soul searing agony herald the prayer's end\.
  type: 1
]]--

-- "... A corrupted priest's body fractures into blazing radiance streaked with something wrong, and you are wiped from Creation." (OURS, 2026-12-24
-- 15:22:32 and 15:27:57, ripple 60): his blow kills at once while our mana is under half. mnemosyne/032 P.onAbsolved.
if leviHighlight then leviHighlight("danger") end
local P = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.priest
if P and P.onAbsolved then leviEcho("mnem", P.onAbsolved()) end
