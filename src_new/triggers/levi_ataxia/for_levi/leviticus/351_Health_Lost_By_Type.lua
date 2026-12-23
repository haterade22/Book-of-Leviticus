--[[mudlet
type: trigger
name: Health Lost By Type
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
- pattern: ^Health lost: (\d+) \(([^)]+)\)\.?$
  type: 1
]]--

-- "Health lost: 1488 (physical cutting)."
--
-- INCOMING damage, tallied by type for the session (user request 2026-08-03: "what damage
-- type we are targeted with the most in a session, in the window").
--
-- Kept separate from `bashStats.damageByType`, which is our OUTGOING damage -- the two would
-- be trivially easy to conflate and the resulting panel would be nonsense. Incoming lives in
-- `bashStats.incomingByType` / `incomingTotal` / `incomingHits`.
--
-- The useful output is WHICH TYPE, not how much: it is what picks the resistance paragon, the
-- Blademaster infuse to keep up, and which curing priorities matter -- and it is invisible in
-- the scroll, where each of these lines is one of hundreds.
--
-- The type is captured whole ("physical cutting", not just "cutting"): the game names a
-- category and a subtype, and collapsing them would merge things that want different answers.
-- `[^)]+` rather than `.+` so a trailing parenthesis in some future wording cannot swallow the
-- close bracket, and the final period is optional because that has varied elsewhere.
if ataxiaFightState and ataxiaFightState.onHurt then ataxiaFightState.onHurt(matches[2]) end  -- the PvP advice: he still hits us (misc_scripts/054)
if ataxiaWades then ataxiaWades.onHit(matches[2], matches[3]) end  -- the wade log (mnemosyne/020)
if ataxiaMobs and ataxiaMobs.onHit then pcall(ataxiaMobs.onHit, matches[2], matches[3]) end  -- this player's damage against the table (basher/021)
-- Hidden health (2026-12-04, basher/018): the game's number comes off the estimate while recklessness
-- hides our health; with health visible it measures the inferno tick and the denizen rate.
if ataxia_hiddenHpTyped then pcall(ataxia_hiddenHpTyped, tonumber(matches[2]), matches[3]) end
-- 2026-12-04: the denizens' damage in this room over 6 s, for the hit and run's room rate (mnemosyne/009).
do
  local SW = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
  -- The type too: the first fire row after the Blazing inferno line is the inferno's, not a denizen's.
  if SW and SW.noteRoomHit then pcall(SW.noteRoomHit, tonumber(matches[2]), matches[3]) end
end
if bashStats_recordIncoming then
  bashStats_recordIncoming(tonumber(matches[2]), matches[3])
end
-- 2026-11-20 (manifested nightmare): a blockable hit while a last stand's shield is up means the
-- shield is not stopping this denizen; two of them end the stand (basher/001).
if ataxiaBasher_lastStandHit then
  ataxiaBasher_lastStandHit(tonumber(matches[2]), matches[3])
end
-- v4.7.519: any blockable hit with our shield up (stand or not) is laid on the denizen whose attack
-- line came just before it, so that denizen is never shield-safe (basher/001, ataxiaBasher_shieldHit).
if ataxiaBasher_shieldHit then
  ataxiaBasher_shieldHit(tonumber(matches[2]), matches[3])
end
-- 2026-12-15: a salve's pain under tenderskin, or a tick of our own burning, when its line came just before (mnemosyne/024_Tender_Salve).
if ataxia_tenderHit then pcall(ataxia_tenderHit, tonumber(matches[2]), matches[3]) end
if ataxia_afterDeathNoteHit then pcall(ataxia_afterDeathNoteHit) end  -- the fight gate of the restart after a tower death (mnemosyne/023 part 4)
-- 2026-12-15: the Songstep dance's measured room rate and our healing (basher/002, ataxiaBasher_bardDanceSituation).
if ataxiaBasher_bardDanceHit then pcall(ataxiaBasher_bardDanceHit, tonumber(matches[2])) end
