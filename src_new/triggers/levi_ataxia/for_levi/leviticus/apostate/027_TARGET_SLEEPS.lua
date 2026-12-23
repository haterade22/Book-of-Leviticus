--[[mudlet
type: trigger
name: TARGET SLEEPS
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Classes A-J
- Apostate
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
- pattern: ^(\w+)'s eyes close suddenly as \w+ falls asleep\.$
  type: 1
]]--

-- Someone falls asleep (kb/raw/logs/2026-11-03_shikudo-group-alias.txt:3688). Whether our own two-sleep DEADEYES prints
-- this same line is a live check (docs/live-checks.md). For our target he sleeps; trigger 429 already marks him prone
-- on this line, so this one does not. The sleep finisher counts from here, and only after OUR sleep round ran
-- (apostate/015, apostate.noteSleep). The Berceuse trigger has the same first line but needs its second line too (a
-- multiline AND), so it does not fire on this line alone.
if isTargeted(matches[2]) then
  tarAffed("sleep")
  if apostate and apostate.noteSleep then apostate.noteSleep(matches[2]) end
end
