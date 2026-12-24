--[[mudlet
type: trigger
name: Sleizak
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- Runie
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
- pattern: ^The (\w+) rune upon .+ flashes as you strike (\w+)\.$
  type: 1
]]--

-- "flashes as you strike" is the HIT of an empowered sleizak, not its attune (v4.7.847). OURS, fightlogs/2026-12-22_175548_Minkai.log: 5
-- attunes print "grows warm in your hand as you feel yourself become attuned" and none prints this line; of 5 sleizak empowers 4 end in
-- "The empowerment of the sleizak rune fades." and the fifth ends in this line, with no fade. ONE such line exists. So it gives the
-- nausea, or voyria. Until v4.7.847 it was read as the attune and gave a weariness that the target could have cured by then.
-- Inguz has its own effect line (233); loshre (runie_dom/015) is ASSUMED: no line of it is captured.
if matches[2] == "sleizak" and isTargeted(matches[3]) then ataxia_sleizakHit() end
