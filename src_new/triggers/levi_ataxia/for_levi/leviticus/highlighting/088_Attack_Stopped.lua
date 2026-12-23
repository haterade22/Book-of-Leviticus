--[[mudlet
type: trigger
name: Attack Stopped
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
- pattern: '^(\w+) is already sprawled upon the ground\.$'
  type: 1
- pattern: '^(\w+) walks in Divine Grace\. You may not harm \w+\.$'
  type: 1
- pattern: '^(\w+) raises an olive branch into the air, a bubble of uttermost serenity surrounding \w+\.$'
  type: 1
- pattern: '^You cannot see that being here\.$'
  type: 1
- pattern: '^Nothing can be seen here by that name\.$'
  type: 1
- pattern: '^You detect nothing here by that name\.$'
  type: 1
]]--

-- What stops our attack, or wastes a part of it (misc_scripts/059). The last three lines name nobody and answer many commands:
-- they get a colour and a word only as the answer to our own round.
if not ownAttack then return false, "ownAttack is not loaded" end
if matches[2] then
  -- The game says that he is down: the next shield attack is another one.
  if line:find("already sprawled", 1, true) and isTargeted(matches[2]) then tarAffed("prone") end
  if leviHighlight then leviHighlight("alert") end
  return ownAttack.line(line)
end
local ours, why = ownAttack.notSeen()
if ours and leviHighlight then leviHighlight("alert") end
return ours, why
