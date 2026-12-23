--[[mudlet
type: trigger
name: Party Friends
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- PARTY TARGETTING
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
- pattern: '^\(Party\): (\w+) says, "'
  type: 1
- pattern: '^(\w+) has (?:joined|left) the group\.$'
  type: 1
- pattern: '^You have joined (\w+)''s party\.$'
  type: 1
- pattern: '^\(Party\): '
  type: 1
]]--

-- Who is with us: ataxia_typedTarget (ataxia/016) asks before `t NAME` turns our attack on one of them.
if ataxia_noteFriend then ataxia_noteFriend(matches[2]) end
-- A party line proves we are in a party (v4.7.700): our own party calls may go again (ataxia/016 ataxia_inParty).
-- Any "(Party): " line counts, our own "(Party): You say" too: a party that WE formed shows no "You have joined" line.
-- "You have joined Tabethys's party.": kb/raw/logs/2026-11-03_shikudo-group-alias.txt:939.
if ataxia_partySeen and (matches[1]:find("^%(Party%)") or matches[1]:find("^You have joined")) then ataxia_partySeen() end
