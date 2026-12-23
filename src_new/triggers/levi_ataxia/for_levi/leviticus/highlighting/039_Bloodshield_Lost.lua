--[[mudlet
type: trigger
name: Bloodshield Lost
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Highlighting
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
- pattern: ^The crimson shield surrounding you winks out of existence\.$
  type: 1
]]--

-- The bloodshield is GONE -- it blocked its one attack (or lapsed). The pair matters more than
-- either line alone: raised (038) then winks out tells us that it did its job. A full cloak
-- raises the next one at once (v4.7.815).
--
-- Echoed as well as highlighted (user request 2026-08-03): the raise is easy to spot because we
-- asked for it, but the LOSS arrives unannounced in the middle of somebody else's attack, and
-- it is the half that changes what we should do next -- we are bare again.
selectString(line, 1)
setBold(true)
fg("firebrick")
deselect()
resetFormat()
ataxiaTemp = ataxiaTemp or {}
ataxiaTemp.bloodshieldUp = nil
-- v4.7.833: some attacks go through it with their full damage; it is counted, and after two of them no more is raised against that denizen alone.
local through = ataxiaBasher_bloodshieldLost and ataxiaBasher_bloodshieldLost()
if ataxiaEcho then
  ataxiaEcho("<firebrick>BLOODSHIELD<reset> gone -- " .. (through and "that attack went THROUGH it" or "that attack is blocked") .. "; we are bare again.")
end
