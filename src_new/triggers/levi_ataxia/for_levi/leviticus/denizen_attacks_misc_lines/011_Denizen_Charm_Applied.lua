--[[mudlet
type: trigger
name: Denizen Charm Applied
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Basher
- Bashing
- Basher Lines
- Denizen Attacks / Misc Lines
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
- pattern: Your foe's eyes glaze over as they stay their hand against you, their wrath slowly shifting toward others nearby.
  type: 3
]]--

-- A battlerage CHARM procced on our current target (the line says "your foe" -- no
-- name -- so it is always the current `target`). HELP 9.61: "The denizen has a 20%
-- chance to do nothing when attacking, and they deal 20% less damage for 7 seconds." Whether it also
-- hits the others, as the line says, is not settled (kb/CONFLICTS.md, row 98). Record it (auto-expires
-- after the 7 s of basher/008 or on the charm-end line). Denizen + basher only -- numeric target guards it out of PvP.
if type(target) == "number" and ataxiaBasher and ataxiaBasher.enabled and ataxiaBasher_dsSetAff then
  ataxiaBasher_dsSetAff(target, "charm")
  ataxiaTemp.bardCharmWaits = nil -- the Bard's own charm landed: do not send it again (ataxiaBasher_bardCharmReady)
  if ataxiaBasher_dsAlert then
    ataxiaBasher_dsAlert("CHARM on " .. tostring(target) .. " -- 20% less damage, 1 attack in 5 does nothing", "cyan")
  end
end
