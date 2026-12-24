--[[mudlet
type: trigger
name: Curing Status Sip Line
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- Curing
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
- pattern: ^Curing Status:\s*$
  type: 1
- pattern: ^Sipping:\s+(Yes|No)\s*$
  type: 1
- pattern: ^Sip health at:\s+(\d+)%\s*$
  type: 1
- pattern: ^Sip mana at:\s+(\d+)%\s*$
  type: 1
- pattern: ^Clot at:\s+([\d,]+) bleeding\s*$
  type: 1
- pattern: ^Will use mana above:\s+(\d+)% mana\s*$
  type: 1
- pattern: ^Focus with fulminated:\s+(Yes|No)\s*$
  type: 1
]]--

-- THE SIP LINE AND THE CLOT LINE FROM THE GAME (2026-12-04, 2026-12-15). Rows of CURING STATUS (verbatim in
-- kb/raw/live/2026-12-04_curing-status.txt): "Sip health at:             80%" is the line server-side
-- curing sips health under, and "Sipping:                   Yes" says whether it sips at all. The
-- hidden-health sip floor (basher/018 floorLine) reads both; "Sip mana at:" is read by mnemosyne/030. "Clot at:                   100 bleeding" is the
-- bleeding from which it clots (ataxia_clotLine: the waits of the tower, the end of corruption); "Curing Status:" opens the gag of the
-- block when it answers the one CURING STATUS that 018 sends itself (ataxia_curingStatusRow).
-- "Will use mana above:       45% mana": the player's own line for CLOT and FOCUS, which mnemosyne/032 puts back (v4.7.849).
if ataxia_curingStatusRow then pcall(ataxia_curingStatusRow, line) end
-- "Focus with fulminated:     No" (2026-12-17): the Magi focus rule's flag follows the game (Algedonic.magiFocusStatus).
local fw = line:match("^Focus with fulminated:%s+(%a+)")
if fw and Algedonic and Algedonic.magiFocusStatus then pcall(Algedonic.magiFocusStatus, fw) end
