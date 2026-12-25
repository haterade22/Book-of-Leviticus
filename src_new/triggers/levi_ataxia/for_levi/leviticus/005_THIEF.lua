--[[mudlet
type: trigger
name: THIEF
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- MINE ALL MINE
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
- pattern: ^(\w+) snaps (\w+) fingers in front of you.$
  type: 1
]]--

-- NOT IN A HUNT (2026-12-24). Anybody can snap their fingers, and the target became that player while the basher was on: the next prompt sent
-- one round at them, until the target search took a denizen again. The rule "attacked while bashing" (genrunning/001 ataxiaBasher_onAttacked)
-- turns the basher off at the same line, but not with the class detection off, and not for the same player again within 30 s.
-- The line names F1 before `t <name>`: with the basher on, the target search takes a denizen again at the next look.
local hunting = ataxiaBasher ~= nil and ataxiaBasher.enabled == true
-- Leviticus alone takes the one who snapped as the target, and never one who is with us. For another player this is an alarm: anybody could
-- take their target away in the middle of a fight, an ally too.
if not hunting and ataxia_isMaintainer() and not ataxia_isFriend(matches[2]) then target = matches[2] end
moveCursor(0,getLineCount())
deleteFull()
if hunting then
  ataxiaEcho("<white>" .. matches[2] .. "<NavajoWhite> snapped their fingers in front of you. A thief? LEVI hunts, so the target stays. To fight: press <green>F1<NavajoWhite> (the hunt stops), then <green>t "
    .. matches[2]:lower() .. "<NavajoWhite>.")
  return
end
cecho("\n<white>(((((((((((((((((((( " .. matches[2] .. " ))))))))))))))))))))\n ((((((((((((((( YOU WERE SNAPPED! A THIEF? )))))))))))))))")
if not ataxia_isMaintainer() then ataxiaEcho("To fight: <green>t " .. matches[2]:lower() .. "<NavajoWhite>.") end

