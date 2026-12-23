--[[mudlet
type: trigger
name: Icefist Ends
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
- pattern: The rime of ice covering your body cracks and falls away in glassy shards.
  type: 3
]]--

-- Icefisted ends (its expire line, kb/raw/live/affliction_show/icefisted.txt): the backstop stamp of trigger 827 is
-- cleared, so the tattoo touches (shield, tree, mindseye and the keepers) are sent again at their next turn.
ataxiaTemp = ataxiaTemp or {}
ataxiaTemp.icefistedAt = nil
if leviEcho then leviEcho("def", "<green>READY<reset>: the rime fell away, the tattoos work again.") end
