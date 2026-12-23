--[[mudlet
type: trigger
name: Icefist Tattoo Refusal
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Basher
- Bashing
- Basher Lines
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
- pattern: The thick rime of ice covering your skin prevents your tattoos from activating.
  type: 3
]]--

-- Icefisted: no tattoo works (kb/afflictions/database.md, icefisted, 15 s BASE). The game's refusal stamps it, a backstop to
-- the tracker's affliction (basher/001 ataxiaBasher_icefisted); every tattoo touch waits on ataxiaBasher_tattoosDead() and
-- comes back by itself when the rime falls away (trigger 828). One line to the player per icefist.
ataxiaTemp = ataxiaTemp or {}
local now = (getEpoch and getEpoch()) or os.time()
local was = ataxiaBasher_icefisted and ataxiaBasher_icefisted()
ataxiaTemp.icefistedAt = now
if not was and leviEcho then
  leviEcho("def", "<goldenrod>HOLD<reset>: icefisted, every tattoo touch waits until the rime falls away; blind, we apply epidermal to the head.")
end
