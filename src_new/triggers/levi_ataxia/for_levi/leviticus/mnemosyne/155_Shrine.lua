--[[mudlet
type: trigger
name: Mnemosyne Shrine
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Mnemosyne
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
- pattern: ' as a shrine to '
  type: 0
- pattern: SHRINE PREVIEW to see what it offers
  type: 0
- pattern: you abjure the power of a shrine to
  type: 0
- pattern: offering a nod at a shrine to
  type: 0
]]--

-- A shrine in the tower (Season 3): the arrival, the line that offers SHRINE PREVIEW, a rebuke, and a sanctify. We ask for the preview
-- once and report its boons to the run tracker (mnemosyne/004 M.onShrineLine, where the lines are quoted).
-- Plain phrases: the game sends whole lines, and the opening of the arrival is another one for each god.
if ataxia and ataxia.mnemosyne and ataxia.mnemosyne.onShrineLine then
  ataxia.mnemosyne.onShrineLine(line)
end
