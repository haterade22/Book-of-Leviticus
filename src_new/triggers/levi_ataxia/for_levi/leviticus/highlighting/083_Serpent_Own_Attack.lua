--[[mudlet
type: trigger
name: Serpent Own Attack Highlight
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Highlighting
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
- pattern: ^You quickly prick \w+ with your \w+\.$
  type: 1
- pattern: ^Striking like a snake, you prick \w+ a second time with your \w+\.$
  type: 1
- pattern: ^You (?:try to )?flay (?:away |a non-existent |the metallic )
  type: 1
- pattern: ^With your victim exposed, you crack .{1,60} back for a second assault\.
  type: 1
- pattern: ^Your arrow slams into the \w+ of \w+\.$
  type: 1
- pattern: ^You snap your fingers in front of \w+\.
  type: 1
]]--

-- Our Serpent attack lines in the LANDED family (style guide section 6; the maintainer, 2026-12-17: "highlight
-- this in a color I can see (our attack)"): chartreuse, bold, on the game's text only. The [PAR] [CLU] prefix
-- that tarGained inserts keeps its own colours. The bite is 068_Camus_Bite_Highlight (every venom).
-- Highlight only: the readers of these lines (serpent/001, 003, 007, 010, 002, 706) are untouched.
-- Not covered: GARROTE (no second-person line captured in kb/raw/logs/ours) and the backstab (021 line is a prefix only).
if not leviHighlight then return false, "leviHighlight is not loaded" end
return leviHighlight("landed", line)
