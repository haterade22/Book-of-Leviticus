--[[mudlet
type: trigger
name: TERT CHARGE
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- Runie
- RUNIE DOM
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
- pattern: ^The (\w+) rune upon .+ flashes as you strike (\w+).$
  type: 1
- pattern: ^The (\w+) rune flashes upon (\w+) as you channel energy into it.$
  type: 1
]]--

-- The attune and the empower lines of our runes. Sleizak and inguz are read by trigger 194 (what the attune proves) and by their
-- effect lines (012, 233): this one called "nausea" to the party at the attune, before the rune had given it (until v4.7.797).
if not ataxiaTemp.ignoreShield and matches[2] == "loshre" then
	moveCursor(0, getLineNumber())
	tarAffed("addiction") -- loshre attunes on an addicted target
	moveCursorEnd()
end
ataxiaTemp.ignoreShield = nil
