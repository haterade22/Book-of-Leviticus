--[[mudlet
type: trigger
name: Attack Evaded
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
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
- pattern: '^(\w+) slips into the darkness, evading your attack\.$'
  type: 1
- pattern: '^(\w+) slips into the darkness, evading the attack of \w+\.$'
  type: 1
]]--

-- Ours is LOUD (goldenrod, bold), an ally's is QUIET: 150 of these lines in two minutes hid our own (OURS, 2026-12-22). The evade
-- itself: kb/mechanics/group-evade.md; the result echo and the engine's "stopped, not refused": misc_scripts/059.
local ours = line:find("evading your attack", 1, true) ~= nil
if leviHighlight then leviHighlight(ours and "loud" or "quiet") end
-- For the group lock engine and the opponent model: stopped, not refused (ataxia/017). Not after a slice that landed in this round:
-- then the evaded half is the shield's, and the engine's piece is the slice's venom.
local slice = ownAttack and ownAttack.sliceLanded and ownAttack.sliceLanded()
if ours and not slice and ataxia_attackBlocked and not (ataxiaBasher and ataxiaBasher.enabled) then
  ataxia_attackBlocked(matches[2], "evade", "line")
end
if ownAttack then return ownAttack.line(line) end
return false, "ownAttack is not loaded"
