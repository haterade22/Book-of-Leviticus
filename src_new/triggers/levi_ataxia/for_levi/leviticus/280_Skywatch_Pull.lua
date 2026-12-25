--[[mudlet
type: trigger
name: Skywatch Pull
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- Defence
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
- pattern: ^(\w+) flits into view directly overhead\.$
  type: 1
]]--

-- A name the player database does not hold stopped this with an error; it stays without a pull.
-- Leviticus pulls everybody of another city whom the database knows. That took the allies of another player, and every neutral, out of
-- the air and wiped the free queue (2026-12-24): for them only the target or a listed enemy, and never one who is with us. The names are
-- compared here: isTargeted completes a shortened target, so after `t gro` an ally Groan who flies past became the target.
local who = matches[2]
local pull
if ataxia_isMaintainer() then
  pull = ataxiaNDB_Exists(who)
else
  pull = ((type(target) == "string" and target:lower() == who:lower()) or table.contains(ataxiaTemp.enemies or {}, who)) and not ataxia_isFriend(who)
end
if pull and not ataxia_ownCitizen(who) then
  send("queue addclear free touch tentacle " .. who)
end
