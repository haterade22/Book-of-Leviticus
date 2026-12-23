--[[mudlet
type: trigger
name: OUR TRAMPLE
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Classes A-J
- Apostate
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
- pattern: ^You whip .+ into a fury, bucking and racing dangerously in a circle
  type: 1
]]--

-- Our own TRAMPLE ran (kb/raw/logs/2026-12-17_tabethys_apostate-vs-serpent_win_0Ti9rgZs.txt:11421, ANOTHER PLAYER). The limb
-- lines after it (apostate/029) count only behind this one (apostate/015, apostate.noteWhip). Trigger 008 Phantom Mount
-- Whip wants all four limb lines in one block; Pharaus's first trample broke three.
if apostate and apostate.noteWhip then apostate.noteWhip() end
