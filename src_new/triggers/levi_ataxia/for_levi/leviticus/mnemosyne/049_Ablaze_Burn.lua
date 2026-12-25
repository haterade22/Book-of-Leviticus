--[[mudlet
type: trigger
name: Mnemosyne Ablaze Burn
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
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
- pattern: ^The roaring inferno engulfs you as you fight to find a way out\.$
  type: 1
]]--

--[[
    A BURNING ROOM (live 2026-07-30). The room description carries "The area is
    ablaze!" and the ground then burns for ~700-880 every few seconds for as long as
    we stand in it -- roughly 6% of max HP per tick, indefinitely, on top of whatever
    the denizens are doing.

    We latch on the BURN LINE, not on the room description. Two reasons: the room text
    arrives mid-line ("The sky darkens with the onset of night. The area is ablaze!"),
    and more importantly the burn line is the thing that proves the fire is still
    hurting US -- it self-expires when we leave, with no "the fire goes out" line
    needed (we have never captured one).

    Read by the swarm low-HP escape ladder (009 S._canHover): over ONE burning room it
    takes a door, not the hover. The affix Blazing prints this same line in every room;
    there the hover goes (2026-12-24), for next door burns too and the smoke in the air
    is less than the fire on the ground. Volcanic prints it as well: there as before.
]]--

if ataxia and ataxia.mnemosyne and ataxia.mnemosyne.onAblazeBurn then
	ataxia.mnemosyne.onAblazeBurn()
end
-- Hidden health (2026-12-04, basher/018): while recklessness hides our health, one tick comes off the estimate.
if ataxia_hiddenHpInferno then pcall(ataxia_hiddenHpInferno) end
