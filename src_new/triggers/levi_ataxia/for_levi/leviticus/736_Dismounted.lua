--[[mudlet
type: trigger
name: Dismounted
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Misc Triggers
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
- pattern: ^You step down off of (.+).$
  type: 1
- pattern: ^You lose purchase on (.+).$
  type: 1
]]--

if ataxia.settings.autogallop and mmp.settings and mmp.settings.setOption and mmp.settings.gallop then -- no mapper: no option
	mmp.settings:setOption("gallop", false)
end

-- ...and jumps go back to LEAP (v4.7.345). Both patterns count: "You step down off of ..." is us
-- choosing to, "You lose purchase on ..." is being thrown -- and the one we did not choose is
-- exactly the one a stale belief would get wrong.
if ataxiaBasher_mountedSet then ataxiaBasher_mountedSet(false, "off the mount") end

-- In a fight with a player: stand and vault again, unless the server does it (basher/013 ataxia_thrownRemount).
if ataxia_thrownRemount and line:find("^You lose purchase on ") then ataxia_thrownRemount() end
