--[[mudlet
type: trigger
name: Shattered Glass Wasted
hierarchy:
- Levi_Ataxia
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
- pattern: tattoo and smashes your magical shield
  type: 0
- pattern: exploding your magical shield
  type: 0
- pattern: Your shield breaks into shimmering shards
  type: 2
- pattern: your shield in a futile attempt
  type: 0
- pattern: Your action causes the nearly invisible magical shield around you to fade away.
  type: 3
- pattern: Your movement causes your magical shield to dissipate.
  type: 3
]]--

-- What became of Shattered Glass's shield (v4.7.840, 020 R.onShieldWaste): a denizen razed it, struck it in vain, or we dropped it ourselves.
-- Lines: kb/raw/live/shattered_glass_2026-12-23.txt, kb/raw/live/firestorm_elemental_deaths_2026-12-03.txt. Always on, as the shield's own line
-- (138) is; the shield breakers are learned elsewhere (denizen_attacks_misc_lines/029).
if ataxiaWades and ataxiaWades.onShieldWaste then
  ataxiaWades.onShieldWaste(line:find("^Your [am]") and "ours" or line:find("in a futile attempt", 1, true) and "vain" or "razed")
end
