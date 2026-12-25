--[[mudlet
type: trigger
name: Someone Hit Us
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Curing Stuff
- Priority Management
- Determine Class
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
- pattern: '^As (\w+)(?:''s blow)? (?:carves|crunches) into you, you perceive that'
  type: 1
- pattern: '^(\w+) draws \w+ blade back and plunges it deep into your helpless body'
  type: 1
- pattern: '^The thorny vines of the Viridian (\w+) lash out and rip into your flesh'
  type: 1
- pattern: '^Blood sings in your veins as you move with preternatural grace, slipping out of (\w+)''s line of sight'
  type: 1
- pattern: '^A sharp pain across your throat and a sudden lack of breath comes moments before you register the retreat of (\w+)'
  type: 1
- pattern: '^Lightning-quick, (\w+) jabs you with .+\.$'
  type: 1
- pattern: '^(\w+) slashes into you with .+!$'
  type: 1
- pattern: '^(\w+) swings .+ at you with all (?:his|her|faes) might\.$'
  type: 1
- pattern: '^The blade of (\w+) is a blur as \w+ moves forward, slicing into you\.'
  type: 1
- pattern: '^(\w+)''s prosodion to honour the Gods calls Their might down upon you\.$'
  type: 1
- pattern: '^(\w+) misses you with \w+ dirk by a hair\.$'
  type: 1
]]--

-- Lines that name an attacker and prove no class (two group fights, 2026-12-02). They count for "who is on
-- us" (misc_scripts/036_Group_Danger); the class stays with the triggers next to this one.
-- The fourth line is an attack that EPITOMISE avoided: the attacker is still on us. Lines 6 to 9 are a knight's blade on
-- no named limb (kb/raw/logs/ours/2026-12-16_085948_Arcturus.log; the blur: 2026-12-18_133723_Proficy.log). On a limb the same
-- blows are in 011_Knight_DWC: the jab and the blur from the start, the slash and the swing only since 2026-12-21.
-- The last two are a Bard's prosodion (the only row at us of Eoka, 2026-11-03) and a Serpent's dirk that misses (2026-12-24).
-- When he is the knight we already track, the blow also keeps his curing set (class_detect/001 classDetect.blowOnly).
if classDetect and classDetect.blowOnly then
  classDetect.blowOnly(matches[2])
elseif ataxiaDanger and ataxiaDanger.hit then
  ataxiaDanger.hit(matches[2])
end
