--[[mudlet
type: trigger
name: Mnemosyne Hamstrung Jump Refused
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
- pattern: You can not do that with your legs in their current state.
  type: 3
- pattern: ^You feel the tightness in your hamstring subside
  type: 1
]]--

-- HAMSTRUNG (2026-12-21; two lives on 2026-12-19). The game refuses a jump with the first line: 52 of 52 backflips of a
-- Bard (OURS); for a leap or a mountjump 2 cases of another player, who queued both. The swarm answers a refused jump of
-- ours with ONE walk out or tumble (mnemosyne/009 S.onHamstrungRefusal, S._hurtWalks), and goes back to the fast jump when the hamstring ends (the
-- second line; the GMCP removal comes first). It does nothing when no jump of ours is out: another command can print it.
-- Not in trigger 345: the rest of that body is about two broken legs, and a hamstring breaks no leg.
local S = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
local text = line or (matches and matches[1])
if not (S and S.onHamstrungRefusal) or type(text) ~= "string" then return end
if text:find("^You feel the tightness") then S._hamstringEnded() else S.onHamstrungRefusal() end
