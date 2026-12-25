--[[mudlet
type: trigger
name: BATTLECRY STUN
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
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
- pattern: ^(\w+) falls to (?:his|her|faes) knees and clutches (?:his|her|faes) ears as the shaft of sound strikes (?:him|her|faen)\.$
  type: 1
]]--

selectCurrentLine() fg("a_yellow") bg("black")
replace(matches[2] .. " [STUNNED+PRONE]")
-- The row names the one who fell (2026-12-24): only the target's fall is the target's, and the party gets no call to kill one of ours.
-- isTargeted completes a shortened target (`t gro`), so it is not asked about one who is with us.
if (type(target) == "string" and target:lower() == matches[2]:lower()) or (not ataxia_isFriend(matches[2]) and isTargeted(matches[2])) then tarAffed("prone", "stun") end
if ataxia_partyCallAllowed(matches[2]) and not ataxia_isFriend(matches[2]) then send("pt " .. matches[2] .. ": Stunned Proned") end
