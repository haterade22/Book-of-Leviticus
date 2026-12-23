--[[mudlet
type: trigger
name: Gold Dropped
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Misc Triggers
- Clean-up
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
- pattern: Golden sovereigns spill onto the ground from
  type: 2
- pattern: drops some golden sovereigns onto the ground.
  type: 0
- pattern: ^[A-z ]+ sovereigns? spills? from the corpse\.$
  type: 1
]]--

if not ataxia_paused() then
	if not found_target then
    -- `queue add eqbal`, not `queue addclear free` (2026-12-14): the clear deleted the sweep's step that waited
    -- in the free queue for balance after a kill (mnemosyne/008 M._stepPoll; 07-explorer.md, "Downtime
    -- between rooms"). The eqbal queue waits for the same balances, and the step's own `addclear free` no
    -- longer deletes the gold either.
    ataxia_queueGold(ataxia_goldCommand()) -- misc_scripts/038: one entry at a time
	end
end

if type(target) == "number" and ataxiaBasher.enabled then
	bashConsoleEcho("gold", "Nicely dropped gold for us!")
    if not ataxiaBasher.manual then
			deleteFull()
		end
end
