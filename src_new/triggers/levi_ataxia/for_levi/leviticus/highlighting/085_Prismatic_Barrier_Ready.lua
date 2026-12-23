--[[mudlet
type: trigger
name: Prismatic Barrier Ready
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
- pattern: You may weave another barrier of prismatic light about your person.
  type: 3
]]--

-- The cooldown of the prismatic barrier is over (OURS, 2026-12-22: 2 to 3 s after the last one dissolved). It blocks most attacks, and
-- nearly each thing that we do ends it. It comes from the lyre, or from the boon Crystal Blue Protection (10% of our kills); that one
-- needs no press. kb/raw/live/2026-12-22_prismatic_barrier.txt. OURS family (style guide, section 6).
if leviHighlight then leviHighlight("ours") end
if leviEcho then leviEcho("def", "<white>prismatic barrier<reset> <green>READY<reset> again: the last one is gone, and a new one can go up.") end
