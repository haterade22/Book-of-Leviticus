--[[mudlet
type: trigger
name: Vodun Status
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Class Stuff
- Vodun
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
- pattern: ^You gaze into the eyes of the doll and see that \w+ has a health of (\d+)/(\d+) and a mana of (\d+)/(\d+)
  type: 1
]]--

-- Classlead #451 (approved, "We'll give some bleed feedback on status, form tbd"): the line will grow. The pattern ends
-- after the mana, with no full stop and no `$`, so a longer line still matches and the readout lives on its live day
-- (test_shaman_wave_b2.lua). Reading the bleed from it waits for the captured form (kb/classleads/round-2026-12.md).
local mp, mmp, hp, mhp = matches[4], matches[5], matches[2], matches[3]
deleteLine()
local who = tostring(target or "?"):title() -- a denizen target is a number
cecho("\n<orange>  [<white>"..who.."<orange>]  <red>HP: <firebrick>"..math.floor((hp/mhp)*100).."%<white>  |  <blue>MP: <DodgerBlue>"..math.floor((mp/mmp)*100).."%<orange>  [<white>"..who.."<orange>]")
manapercent = math.floor((mp/mmp)*100)
-- What the line says after the mana (#451's bleed, the wave B2 review F6): deleteLine took the whole line, so it is
-- shown again after our readout. Today's line ends with a lone full stop, which shows nothing.
-- `line` is the whole game line; matches[1] is only what the pattern took (it ends at the mana).
local whole = (type(line) == "string" and line) or matches[1] or ""
local _, stop = whole:find("and a mana of %d+/%d+")
local rest = stop and whole:sub(stop + 1) or ""
rest = rest:gsub("^[%s%.,;]+", ""):gsub("%s+$", "")
if rest ~= "" then cecho("  <white>" .. rest) end