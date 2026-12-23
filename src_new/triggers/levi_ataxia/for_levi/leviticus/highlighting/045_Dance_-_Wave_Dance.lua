--[[mudlet
type: trigger
name: Dance - Wave Dance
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
- pattern: ^Spiral steps bleed into a perfect staccato as for the briefest moment you move as the crashing waves\.$
  type: 1
]]--

-- BLADEDANCE FIRE LINE (WAVE DANCE). User, 2026-08-06: highlight and echo these.
--
-- These lines are worth more than a highlight: the line is the game's own word that the dance landed, so it
-- feeds ataxiaBasher_bardDanceLanded (basher/002), which the Songstep pick reads as THE dance we dance. The
-- GMCP names (`harrying`, `hawkstep`, `wavedance`, confirmed live 2026-12-15) feed it too; under blackout the
-- defence list kept `harrying` beside `hawkstep` for 55 minutes, so the last dance that landed is the one.
--
-- The three dances are MUTUALLY EXCLUSIVE (AB: "you can only dance one thing at a time, so
-- the hawkstep is exclusive with the dance of the harrying"), so landing one CLEARS the other
-- two. Without that, the first dance of a session would leave its flag set forever and the
-- gate would refuse the dance we actually want for the rest of the run.
--
-- Colour from 007_Custom_Colour_Table, verified present: this package WHOLESALE REPLACES
-- Mudlet's table, so a plausible-but-absent name makes fg() throw on every matching line.
-- Not the orange family (reserved for the user).
if ataxiaBasher_bardDanceLanded then
  ataxiaBasher_bardDanceLanded("wavedance")
elseif ataxia and ataxia.defences then
  ataxia.defences.hawkstep = nil
  ataxia.defences.harrying = nil
  ataxia.defences.wavedance = true
end

selectString(line, 1)
setBold(true)
fg("light_sea_green")
deselect()
resetFormat()
ataxiaEcho("<light_sea_green>WAVE DANCE<reset> -- dancing.")
