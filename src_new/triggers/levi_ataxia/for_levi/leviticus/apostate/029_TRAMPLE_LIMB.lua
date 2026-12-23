--[[mudlet
type: trigger
name: TRAMPLE LIMB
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
- pattern: ^.+ (?:breaks|crushes|pulverises|smashes) the (left|right) (arm|leg) of (\w+)\.$
  type: 1
]]--

-- One limb that a trample took ("A phantom jaguar crushes the right leg of Kalys.",
-- kb/raw/logs/2026-12-17_tabethys_apostate-vs-serpent_win_0Ti9rgZs.txt:11423-11426, ANOTHER PLAYER). Only right behind our own
-- whip line (apostate/028), so another player's blow with the same words moves nothing (apostate/015,
-- apostate.noteTrampleLimb).
if apostate and apostate.noteTrampleLimb then apostate.noteTrampleLimb(matches[2], matches[3], matches[4]) end
