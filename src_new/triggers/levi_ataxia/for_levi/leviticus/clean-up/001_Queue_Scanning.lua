--[[mudlet
type: trigger
name: Queue Scanning
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Misc Triggers
- Clean-up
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
- pattern: '^\[System\]\: Running queued [\w! ]+ command: (.+)'
  type: 1
- pattern: '^\[System\]: Queued ([\w! ]+) commands cleared\.'
  type: 1
- pattern: '[System]: All queued commands cleared.'
  type: 3
]]--

-- Observe clears for every queue without dispatching a run or resetting the basher.
-- clean-up/016 owns the basher's free/all-clear callback and keeps its narrow patterns.
local cleared = matches[1]:match("^%[System%]: Queued ([%w! ]+) commands cleared%.")
if matches[1] == "[System]: All queued commands cleared." then cleared = "all" end
if cleared then
  -- The Apostate's pending counters: a clear we did not send empties them, uncharged (apostate/015).
  if type(apostate) == "table" and apostate.queueCleared then apostate.queueCleared() end
  -- The Psion's group round (psion/003): a cleared queue will not run its weave, so nothing is charged later (F9).
  if type(psionGroupLock) == "table" and psionGroupLock.queueCleared then psionGroupLock.queueCleared() end
  if ataxia_attackQueueCleared then return ataxia_attackQueueCleared(cleared) end
  return false, "queue recorder is unavailable"
end

-- The bash alias (ataxia/003, stage A): our `lvbash` ran, so the next rebuild queues it again (never here).
if ataxia_attackQueueRan then
  ataxia_attackQueueRan(matches[2], matches[1]:match("Running queued ([%w! ]+) command:"))
end
if ataxiaBasher_bashRan then ataxiaBasher_bashRan(matches[2]) end
if ataxiaBasher_dwAeonicRan then ataxiaBasher_dwAeonicRan(matches[2]) end -- the Depthswalker's cash-in (basher/002)
-- The one-shots of our round (ataxia/015): FLAMEFIST, the doll, OVERWHELM, BRAIN, the rune priority and ENGAGE count when they ran.
if ataxiaRoundMark then ataxiaRoundMark.ran(matches[2]) end
queue_Scan(matches[2]:lower())
-- The Bard's queued ENDBRINGER ran: its voice clock starts (bard/001).
if ataxia_bardQueueRan then ataxia_bardQueueRan(matches[2]) end
-- The Bard's group round (bard/002): the engine's pieces it carried are charged when the game runs it.
if type(bard) == "table" and bard.groupRan then bard.groupRan(matches[2]) end
-- The Shaman round (shaman/028): the engine's curse and invoke it carried are charged when the game runs it.
if type(shamanOffense) == "table" and shamanOffense.groupRan then shamanOffense.groupRan(matches[2]) end
-- The Runewarden's group round (dwc_runie/009): the engine's pieces of its DSL, COMBINATION or 2H hit, charged when it runs.
if type(rwGroupLock) == "table" and rwGroupLock.ran then rwGroupLock.ran(matches[2]) end
-- The Blademaster's group lock round (blademaster/005, wave B2): its engine pieces are charged when the game runs it.
if type(blademaster) == "table" and blademaster.groupRan then blademaster.groupRan(matches[2]) end
-- The Depthswalker's group round (depthswalker/016, wave B3): the engine's pieces of its reap or cull, charged when it runs.
if type(depthswalkerGroup) == "table" and depthswalkerGroup.ran then depthswalkerGroup.ran(matches[2]) end
-- The Depthswalker's solo ATTUNE queued after the reap (dwattune off): believed when it runs (depthswalker/015).
if type(depthswalker) == "table" and depthswalker.queueRan then depthswalker.queueRan(matches[2]) end
-- The Alchemist lock round (class_things/006, wave B3): its engine pieces are charged, and a REAVE starts its channel,
-- when the game runs it.
if type(alchemistGroup) == "table" and alchemistGroup.groupRan then alchemistGroup.groupRan(matches[2]) end
-- The Psion's group round (psion/003, wave B3): the engine pieces of its weave, preparation and psionic, charged when the weave runs.
if type(psionGroupLock) == "table" and psionGroupLock.ran then psionGroupLock.ran(matches[2]) end
-- The Monk's group truelock round (monk/005, wave B3): Tekura's MIND command or Shikudo's MIND or combo, charged when it runs.
if type(monkGroupLock) == "table" and monkGroupLock.ran then monkGroupLock.ran(matches[2]) end
-- The Dragon round (dragon/002): its venom and curse are charged when the game runs it, never on the key press.
if type(dragonOffense) == "table" and dragonOffense.ran then dragonOffense.ran(matches[2]) end
-- The Apostate round (apostate/015): its counters move when the game runs it, never on the key press.
if type(apostate) == "table" and apostate.queueRan then apostate.queueRan(matches[2]) end
-- The Pariah round (pariah/001): its queued ENSORCELL or ETERNITY ran.
if type(pariah) == "table" and pariah.queueRan then pariah.queueRan(matches[2]) end
-- The wade log (mnemosyne/020) stamps the pick of a basher round on the line that runs its command.
if ataxiaWades and ataxiaWades.onRan then ataxiaWades.onRan(matches[2]) end
-- The registry of the boons' own commands (mnemosyne/024): ours ran; its answer is judged from here.
if ataxiaBoonUse then ataxiaBoonUse.onRan(matches[2]) end
