--[[mudlet
type: trigger
name: Wade Stone Row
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
- pattern: ^\s+stone(\d+)\s+an? wade stone of (\w+)\s*$
  type: 1
]]--

-- One row of `ii stone`, verbatim from the maintainer's paste (kb/raw/live/wade_stones_2026-12-14.txt):
--   "   stone607604         a wade stone of Classes"
-- The wade stones (mnemosyne/022) count what we hold per kind; `mnem stones check` and the first safe moment
-- of each climb send `ii stone`. The row is short (about 50 columns): it never wraps.
if ataxiaStones and ataxiaStones.onStockRow then pcall(ataxiaStones.onStockRow, matches[2], matches[3]) end
