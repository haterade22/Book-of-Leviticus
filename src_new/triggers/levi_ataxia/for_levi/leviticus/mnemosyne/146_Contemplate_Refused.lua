--[[mudlet
type: trigger
name: Mnemosyne Contemplate Refused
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
- pattern: I'm sorry, I don't know what "boon" does.
  type: 3
- pattern: I cannot fathom the meaning of "boon".
  type: 3
]]--

-- BOON CONTEMPLATE outside a wade (captured live in Mhaldor, 2026-12-15): the game does not know the
-- command there, and answers one of these two lines to every name. `M.onContemplateRefused`
-- (004_Parsers) stops the chain, but only while a contemplate of ours is in flight.
if ataxia and ataxia.mnemosyne and ataxia.mnemosyne.onContemplateRefused then
  ataxia.mnemosyne.onContemplateRefused()
end
