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

-- A rune ATTUNED on our hit: it proves what the target HAS (the attune condition), it gives nothing yet (AB RUNELORE, 2026-12-21).
--   sleizak: "strikes a weary or lethargic target"    inguz: "strikes a paralysed target"
-- The effect has its own line when the empower fires: double_slash/012 (nausea, or voyria) and 233 (a cracked rib). Until v4.7.797
-- this gave the effect here too, so a sleizak was nausea at the attune and then voyria at the effect.
if isTargeted(matches[3]) then
  if matches[2] == "sleizak" and not haveAff("weariness") and not haveAff("lethargy") then
    tarAffed("weariness")
  elseif matches[2] == "inguz" and not haveAff("paralysis") then
    tarAffed("paralysis")
  end
end
