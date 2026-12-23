--[[mudlet
type: trigger
name: Hit Dodged
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Classes K-S
- Double Slash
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
- pattern: ^(\w+) twists \w+ body out of harm\'s way\.$
  type: 1
- pattern: ^(\w+) quickly jumps back, avoiding the attack.$
  type: 1
- pattern: ^(\w+) dodges nimbly out of the way.$
  type: 1
- pattern: ^A reflection of (\w+) blinks out of existence.$
  type: 1
- pattern: The attack rebounds back onto you!
  type: 3
- pattern: ^You lash out at (\w+) with (.+), but miss\.$
  type: 1
]]--

-- Check if this is rebounding specifically
local isRebounding = (line == "The attack rebounds back onto you!")

-- If rebounding, the affliction the swing line just gave never landed. Since 2026-12-18 the tracker takes it back
-- itself (ataxia/017 ataxia_attackBlocked, from 274 or this line): exactly what the swing gave, and NO cure. This used
-- erAff, which raised "target cured aff" for an attack that never landed (a rebound counted as his cure) and erased an
-- affliction he already had before the swing.
-- A miss names us too ("You lash out at X with Y, but miss."): it is a block of our swing.
if ataxia_attackBlocked then
    if isRebounding then
        ataxia_attackBlocked(nil, "rebounding", "double_slash/007")
    elseif matches[3] and line:find(", but miss.", 1, true) then
        ataxia_attackBlocked(matches[2], "miss", "double_slash/007")
    end
end
if isRebounding and ataxiaTemp.lastAffAdded then
    ataxiaEcho("[REBOUND] Attack rebounded - " .. ataxiaTemp.lastAffAdded .. " did not land")
    ataxiaTemp.lastAffAdded = nil
    ataxiaTemp.lastAffAddedExtra = nil
    -- DON'T increment hitCount on rebound - the attack didn't land
    -- Also decrement hitCount since the swing trigger already incremented it
    ataxiaTemp.hitCount = (ataxiaTemp.hitCount or 0) - 1
    return
end

ataxiaTemp.hitCount = (ataxiaTemp.hitCount or 0) + 1
