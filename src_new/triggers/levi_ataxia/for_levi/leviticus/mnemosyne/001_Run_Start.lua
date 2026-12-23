--[[mudlet
type: trigger
name: Mnemosyne Run Start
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
- pattern: ^You begin to wade out into the depths of the Mnemosyne
  type: 1
]]--

if ataxiaGoWade_onWadeStart then ataxiaGoWade_onWadeStart() end  -- gowade (019)
-- Does this wade resume the stilled climb? One answer for the two logs and for onRunStart (mnemosyne/007), read before onRunStart
-- changes it: `run.paused` alone said "resume" for a climb that was over, and "new" for a resume after a restart (issue #180).
local resuming = ataxia.mnemosyne._wadeResumes and ataxia.mnemosyne._wadeResumes() or false
if ataxiaFight and ataxiaFight.wade then  -- the raw wade record (misc_scripts/026)
  ataxiaFight.safely("wade", ataxiaFight.wade.newWade, resuming)
end
if ataxiaWades then ataxiaWades.onStart(resuming) end  -- the wade log (020)
ataxia.mnemosyne.onRunStart()
-- EVERY boon flag goes (v4.7.351, deep review: a hand list here once missed 13 of the registry's 20,
-- so a run that ended without its confirmation line left those boons live into normal bashing).
-- One list for the run start, the confirmed end and the way out of the tower: M.clearTowerFlags (004).
if ataxia.mnemosyne.clearTowerFlags then ataxia.mnemosyne.clearTowerFlags("the run start") end
-- Defensive: a run that ended WITHOUT a confirmed run-end (a crash, a relog) would leave
-- the rage floor pinned from the last dive. A fresh wade is always the right moment to
-- put it back, whether or not the boon's own confirmed-end revert already ran.
if ataxiaBasher_berserkersEdgeRevert then ataxiaBasher_berserkersEdgeRevert() end
-- No affix of an older ripple is up: the next WADE STATUS switches on what this one has (004, v4.7.597).
if ataxia and ataxia.mnemosyne and ataxia.mnemosyne.affixesOver then ataxia.mnemosyne.affixesOver(true) end
if ataxiaTemp then ataxiaTemp.mnemBoonsRelatched = nil end -- re-latch boons this run
if ataxiaTemp then ataxiaTemp.brFreeCharge = nil end
if ataxiaTemp then ataxiaTemp.tantrumRipple = nil end -- Tantrum re-banks on the first ripple

-- The wade lifecycle is the AUTHORITY on being in the tower -- this line and the confirmed
-- run-end bracket it exactly. Do not infer it from gmcp: the boon "Creville's Legacy" (attack
-- 20% faster, INCURABLE dementia, echoes 3x) fakes gmcp.Room.Info wholesale, so the area/num/
-- exits can all name a real place while we are still inside. Set unconditionally (independent
-- of telemetry), mirroring the boon flags above. SURVEY (351/352) re-syncs on demand.
if ataxiaBasher_mnemHere then ataxiaBasher_mnemHere("wade started") end
if ataxia_sipLineRepair then ataxia_sipLineRepair() end -- basher/018: a sip line left low is raised to our setting
