--[[mudlet
type: trigger
name: Mnemosyne Ride Home Answer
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
- pattern: You hear the distant whinny of a wild horse and are carried through the ether back to your rune.
  type: 3
- pattern: 'Alias "lvmove" will now execute: '
  type: 2
- pattern: '[System]: Added LVMOVE to your '
  type: 2
- pattern: '[System]: Running queued '
  type: 2
- pattern: You must regain balance first.
  type: 3
- pattern: You must regain equilibrium first.
  type: 3
- pattern: You are recovering equilibrium and cannot move yet.
  type: 3
- pattern: You are too stunned to be able to do anything.
  type: 3
- pattern: You are paralysed and unable to do that.
  type: 3
]]--

-- THE GAME'S ANSWER TO THE RIDE HOME (Homebound) AND THE HERMIT'S FLING (Seclusion), 2026-12-24. The first line is the raido's landing (OURS, 6 of
-- our 8 rides of 2026-12-21 and 22; "..., and <name> is gone." is another player's). The queue's lines follow our own entry, LVMOVE, and the
-- refusals count only right after it ran (mnemosyne/009 S.onRideLine): a refused return goes again, and is not spent. Gags delete most of these
-- lines (006, 011, 800); this trigger deletes nothing. It does nothing with no return of ours on its way.
local S = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
local text = line or (matches and matches[1])
if not (S and S.onRideLine) or type(text) ~= "string" then return end
S.onRideLine(text)
