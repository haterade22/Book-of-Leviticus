--[[mudlet
type: trigger
name: Attack Line
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Basher
- Bashing
- Basher Lines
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
- pattern: You flick out with the point of 
  type: 2
- pattern: You rake your claws across 
  type: 2
- pattern: You roar mightily and sink your teeth into 
  type: 2
- pattern: With a bestial howl you surrender to lycanthropic fury
  type: 2
- pattern: Your blade's song punctuates every jab as your movements
  type: 2
- pattern: ^You weave .+ through the air in a dazzling display
  type: 1
- pattern: Your paean slams into
  type: 2
]]--

-- The line of one of our attacks starts it for the DPS of each attack (basher/022 ataxiaAttackDps). Lines: the Bard flick
-- (bard trigger 038), the Hunter's Avatar's three (kb/raw/live/2026-12-19_lupus_shrine_lycanthropy.txt, the wade record), and the
-- Bard's punctuate, flourish and paean (the death logs of 2026-12-17 and 2026-12-19). A paean comes first and belongs to the swing behind it.
if ataxiaAttackDps then ataxiaAttackDps.onAttack(line) end
if line:find("^With a bestial howl you surrender to lycanthropic fury") and ataxiaBasher_frenzyUsed then ataxiaBasher_frenzyUsed() end
-- Our attack, seen at a glance (the maintainer 2026-12-19: "we need to highlight our attacks to make it easier for us to see"):
-- the LANDED family of the style guide, section 6 (chartreuse, bold), as our Serpent lines (highlighting/083).
if leviHighlight then leviHighlight("landed", line) end
