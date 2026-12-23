--[[mudlet
type: trigger
name: Our Knight Hits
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
- pattern: '^You slice into (?:the [\w ]+ of )?(\w+) with .+\.$'
  type: 1
- pattern: '^You raze (\w+)''s (?:aura of rebounding|magical shield) with .+\.$'
  type: 1
- pattern: '^You quickly lunge to the side, bringing your shield around to smash into the spine of (\w+)\.$'
  type: 1
- pattern: '^Planting your feet, you drive the edge of your shield with vicious precision into the throat of (\w+)\.$'
  type: 1
- pattern: '^You duck low and smash your shield into the knees of (\w+), causing them to buckle underneath \w+\.$'
  type: 1
- pattern: '^You smash the edge of .+ into the kneecaps of (\w+), causing \w+ to stumble\.$'
  type: 1
- pattern: '^You swing your shield around, smashing the temple of (\w+) with a backhanded blow\.$'
  type: 1
- pattern: '^You pivot rapidly and bring your shield around to batter the head of (\w+)\.$'
  type: 1
- pattern: '^You draw .+ back, then lunge forward with a savage strike to the ribs of (\w+)\.$'
  type: 1
- pattern: '^You lunge downward, slamming the edge of .+ into the shins of (\w+)\.$'
  type: 1
- pattern: '^You lash out at (\w+) as \w+ turns to flee\.$'
  type: 1
- pattern: '^As (\w+) turns away from you, you draw upon the power of isaz and deliver a vicious blow with your runeblade'
  type: 1
]]--

-- Our knight's attack lines in the LANDED family (style guide section 6; the maintainer, 2026-12-22: "it is very difficult to see
-- my attacks during group fights"). The result echo of the round: misc_scripts/059, ownAttack. The readers of these lines (snb/*,
-- 227, 228) are untouched.
if leviHighlight then leviHighlight("landed", line) end
if ownAttack then return ownAttack.line(line) end
return false, "ownAttack is not loaded"
