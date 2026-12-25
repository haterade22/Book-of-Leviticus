--[[mudlet
type: trigger
name: Ruku arm (clumsiness/healthleech)
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Third Person
- 3rd Person Shikudo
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
- pattern: ^The staff connects to the (left|right) arm of (\w+) with a resounding crack, the limb flopping uselessly\.$
  type: 1
]]--
-- An ally's ruku to the arm. Our own prints the line with no name ("...to the right arm with a resounding crack"), and goes
-- through the strike ledger (shikudo/010, trigger 789), so this line is never ours. As ours: clumsiness, then healthleech.
if isTargeted(matches[3]) then
  tarAffed(haveAff("clumsiness") and "healthleech" or "clumsiness")
end
