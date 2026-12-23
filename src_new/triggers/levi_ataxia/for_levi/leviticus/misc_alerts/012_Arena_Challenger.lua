--[[mudlet
type: trigger
name: Arena Challenger
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Misc Tracking
- Warnings
- Misc Alerts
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
- pattern: '^The tolling of an enormous gong from within the Oniar Estate'
  type: 1
]]--

-- ARENA, the Oniar Estate: the gong means someone joined the combat queue to fight (the maintainer, 2026-12-17: "Highlight and
-- echo this as it means someone has joined combat queue to fight"). The line, verbatim, wrapped after "a new ":
-- kb/raw/logs/2026-12-17_miz_runewarden-vs-apostate_win_zG-BBsqE.txt:11-12. The pattern is the early phrase (the wrap rule).
-- ALERT highlight (style guide section 6), one `[arena]` echo, at most one per 10 s of game time. Sends nothing; no sound
-- (the style guide has no sound rule for alerts).
if leviHighlight then leviHighlight("alert") end
ataxiaTemp = ataxiaTemp or {}
local now = getEpoch()
local last = ataxiaTemp.arenaGongAt
if last and now >= last and now - last < 10 then return end
ataxiaTemp.arenaGongAt = now
leviEcho("arena", "A new challenger is in the combat queue (Oniar Estate).")
