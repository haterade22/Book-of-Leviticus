--[[mudlet
type: trigger
name: Mnemosyne Burning Salved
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
- pattern: The raging fire about your skin goes out.
  type: 3
- pattern: The fires consuming you diminish somewhat.
  type: 3
]]--

-- A SALVE ON BURNING (2026-12-15; the raw wade record 2026-12-15_105006_Runewarden): "The raging fire about your skin goes out." when
-- the last stack goes (103 times), "The fires consuming you diminish somewhat." when one stack of several goes (9 times; at
-- 11:25:05.791 "-aff burning (4)" and "+aff burning (3)"). The tender-salve rule (mnemosyne/024_Tender_Salve) prices the cure by it.
local T = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.tender
if T and T.onBurnSalved then T.onBurnSalved(line == "The raging fire about your skin goes out.") end
