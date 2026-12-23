--[[mudlet
type: trigger
name: Game Line Counter
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Game Line Counter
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
- pattern: ^
  type: 1
]]--

-- ONE count per GAME line, the first trigger of the package (its folder is the first child of the root in
-- _groups.yaml; Muddler emits a folder's child folders before its items). ataxia/017's line key reads it: a key that
-- neither a cursor move (moveCursor) nor our own output during the pass (a cecho of "\n", an echoed send) can change,
-- as getLineNumber() and getLastLineNumber("main") could (the third review, docs/reviews/rca-blocked-hits-2026-12-17.md).
-- Echoed text runs no trigger (Mudlet TConsoleModel.cpp, development: echo(), print() and printCommand() only write the
-- buffer), so our echoes do not count. Every line that gets a trigger pass counts: the game's lines, and a line fed by
-- feedTriggers (only the hand-typed `echo aliases do that). Session state, never saved.
ataxiaTemp = ataxiaTemp or {}
ataxiaTemp.gameLine = (ataxiaTemp.gameLine or 0) + 1
-- The line before this one (ataxia/017, ataxia_drivenOff asks whose line it was).
ataxiaTemp.prevLine, ataxiaTemp.thisLine = ataxiaTemp.thisLine, line
