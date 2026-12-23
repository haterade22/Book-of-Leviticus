--[[mudlet
type: trigger
name: Consider Lines
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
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
- pattern: ^(.+?) has (?:an? )?(\w+|-?[\d.]+%) resistance (?:against|to) (.+?) damage\.$
  type: 1
- pattern: ^(.+?) has (?:an? )?(\w+|-?[\d.]+%) weakness (?:against|to) (.+?) damage\.$
  type: 1
- pattern: ^(.+?) (?:exudes an aura of|has an air of) (.+?)\.$
  type: 1
- pattern: ^(.+?) (almost glows with nearly god-like power|does not even register your presence as a threat|looks to be crushingly strong|appears to be extraordinarily strong|is quite powerful|is not one to be trifled with|seems strong and confident|exudes a quiet confidence|seems to be unafraid|appears to lack strength|does not look particularly dangerous|is a humble-looking creature|looks relatively helpless|looks weak and feeble)\.$
  type: 1
- pattern: ^Sentience governs this creature's actions\.$
  type: 1
- pattern: ^(?:He|She|It|They|Fae) (?:has|have) (\d+)% health remaining\.$
  type: 1
]]--

-- CONSIDER output -> the denizen resistance database (basher/001, v4.7.306), and HIGHLIGHTED
-- (v4.7.310, user: "Please highlight these lines to make it easier to read"). Two blocks captured
-- live:
--
--   A stout footsoldier exudes an aura of overwhelming power.        (2026-09-15)
--   Sentience governs this creature's actions.
--   He has 86% health remaining.
--   a stout footsoldier has a significant resistance against physical cutting damage.
--   a stout footsoldier has a significant resistance against physical blunt damage.
--
--   A blood-spattered jester has an air of extreme strength.         (2026-09-16)
--   Sentience governs this creature's actions.
--   He has 77% health remaining.
--   a blood-spattered jester has a significant resistance against psychic damage.
--
-- THE STRENGTH LINE HAS SIXTEEN WORDINGS (HELP 4.16.1, kb/raw/help/): "exudes an aura of <x>" and "has an air of <x>" are
-- pattern 3, the other fourteen pattern 4 (2026-12-21). Until then only those two opened the block, and 36 of the 39 denizens
-- considered in our wade of 2026-12-21 "almost glow with nearly god-like power": their blocks were not read. Pattern 1 is the resistance row as seen ("against"), "to" tolerated. Pattern
-- 2 is the WEAKNESS row and has never been seen: the resistance row with the noun swapped, so a
-- line of that shape has somewhere to land. The qualifier ("significant") and the damage type
-- ("physical cutting", "psychic") are stored as printed, lowercased; the name is keyed with its
-- article stripped so "A blood-spattered jester", "a blood-spattered jester" and gmcp's item name
-- land on one row.
--
-- SINCE CHANGES 467 (2026-12-18) the contendersglass prints the EXACT resistance and "several common denizen behaviours". The sentences
-- are not captured yet: patterns 1 and 2 also take a number ("35%"), and the strength line opens a reader for the rest of the block
-- (ataxiaBasher_considerBlock, basher/001), which stores any other percent sentence and keeps unknown lines (`bash resist lines`).
-- Two behaviours are captured and learned for the kind there: "It will track foes who flee." and "It will block those who attempt to
-- flee." (kb/mechanics/denizen-chase.md). They name no denizen: the strength line of their block does.
--
-- COLOURS (every name verified in 007_Custom_Colour_Table, which replaces Mudlet's): strength
-- line `gold` bold -- the threat read; resistance `indian_red` bold -- the thing to route
-- around; weakness `spring_green` bold -- the thing to exploit; sentience `dim_grey` -- noise;
-- health `gold` -- part of the same read.
local function paint(colour, bold)
  selectString(line, 1)
  fg(colour)
  if bold then setBold(true) end
  deselect()
  resetFormat()
end

local name = matches[2]
if matches[4] and line:find(" weakness ", 1, true) then
  paint("spring_green", true)
  if ataxiaBasher_considerWeakness then ataxiaBasher_considerWeakness(name, matches[3], matches[4]) end
elseif matches[4] then
  paint("indian_red", true)
  if ataxiaBasher_considerResist then ataxiaBasher_considerResist(name, matches[3], matches[4]) end
elseif line:find("Sentience governs", 1, true) then
  paint("dim_grey", false)
elseif line:find("% health remaining", 1, true) then
  paint("gold", false)
elseif matches[3] then
  paint("gold", true)
  if ataxiaBasher_considerAura then ataxiaBasher_considerAura(name, matches[3]) end
  if ataxiaBasher_considerBlock then ataxiaBasher_considerBlock(name) end
end
