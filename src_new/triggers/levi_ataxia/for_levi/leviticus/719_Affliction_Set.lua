--[[mudlet
type: trigger
name: Affliction Set
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Curing Stuff
- Priority Management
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
- pattern: ^You have set the \'(.+)\' affliction to the (\d+) priority.$
  type: 1
]]--

-- The game names a stack `burning(5)` here (live capture 2026-12-15: "You have set the 'burning(5)' affliction to the 4
-- priority."); our key is `burning5`. One form for every use below (v4.7.697).
local aff, num = matches[2]:lower():gsub("%s*%((%d+)%)", "%1"), tonumber(matches[3])
ataxia.curingprio = ataxia.curingprio or {}
-- The mirror holds the active set; a line of a set the curing sync visits is not its (ataxia/010, 2026-12-16).
if not (ataxia_curingSyncVisiting and ataxia_curingSyncVisiting()) then ataxia.curingprio[aff] = num end
if ataxia_prioTuned then ataxia_prioTuned(aff, num) end
-- 2026-12-15: the game's line ends a swap on the bash set (008), and the tender-salve rule's wait (mnemosyne/024_Tender_Salve).
if ataxia_bashSetConfirmed then ataxia_bashSetConfirmed(aff, num) end
if ataxia_tenderPrioLine then pcall(ataxia_tenderPrioLine, aff, num) end
-- 2026-12-16: the curing sync (ataxia/010) counts a write as done only on this line.
if ataxia_curingSyncLine then pcall(ataxia_curingSyncLine, aff, num) end
if aff == "impatience" and num == 1 and Algedonic and Algedonic.AstImpPutBack then
  Algedonic.AstImpPutBack()
end