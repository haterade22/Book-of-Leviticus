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

-- The strike and the empower lines of our runes. Sleizak is read by trigger 194 (its strike line) and 012, inguz by its effect line (233).
-- ASSUMED: loshre and addiction. No loshre line of ours is captured; for sleizak the strike line proved to be the HIT (194, v4.7.847), and
-- loshre's own effect is anorexia, so this can be wrong.
if not ataxiaTemp.ignoreShield and matches[2] == "loshre" then
	moveCursor(0, getLineNumber())
	tarAffed("addiction") -- ASSUMED: loshre attunes on an addicted target
	moveCursorEnd()
end
ataxiaTemp.ignoreShield = nil
