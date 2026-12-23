--[[mudlet
type: trigger
name: Mnemosyne Tender Salve Pain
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
- pattern: The pain of your burned skin meeting salve makes your head spin.
  type: 3
]]--

-- TENDERSKIN MAKES A SALVE HURT (2026-12-15, ripple 52, Tenderised Flesh; raw wade record 2026-12-15_105006_Runewarden).
-- Each salve SSC applied (mending to the body for burning, to the legs for a broken leg, caloric for insulation) printed this
-- line and then "Health lost: 920 (unblockable)." (5.59% of 16,467). The `Health lost:` row is read by trigger 351, which
-- hands it to mnemosyne/024_Tender_Salve (T.onHit) when this line came just before it. kb/mechanics/mnemosyne-affixes.md.
local T = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.tender
if T and T.onPainLine then T.onPainLine() end
