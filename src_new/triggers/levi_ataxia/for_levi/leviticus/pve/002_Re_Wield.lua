--[[mudlet
type: trigger
name: Re Wield
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- PVE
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
- pattern: You haven't got a weapon to do that with.
  type: 3
]]--

-- Leviticus holds his two hunting items again. For every other player that was a wield of an item he does not own, after each
-- such refusal and in every class (2026-12-24). A knight on a hunt who has set the weapon slots OF THIS SPEC gets those weapons back in the
-- hands, once in 5 s (the stamp of 377, which does the same for a sword and shield). Else one line a minute: where the slots are set, for
-- the classes that have some; for the others only what the game said, because no setting changes their round.
local SLOTS = { runewarden = true, infernal = true, paladin = true, unnamable = true, magi = true, depthswalker = true, monk = true, serpent = true }
local READS = { ["Dual Cutting"] = { "weapon1", "weapon2" }, ["Dual Blunt"] = { "mstar1", "mstar2" }, ["Sword and Shield"] = { "longsword" },
  ["Two Handed"] = { "bastard", "warhammer", any = true } }
local function slotsSet()
  local mine, need = ataxia.settings and ataxia.settings.weapons, READS[tostring(ataxia.vitals and ataxia.vitals.knight)]
  if type(mine) ~= "table" or not need then return false end
  local n = 0
  for _, slot in ipairs(need) do if mine[slot] then n = n + 1 end end
  return n == #need or (need.any and n > 0) or false
end
-- A knight on a hunt is no Dragon, also when he is Leviticus: fang and shield took both weapons out of an Infernal's hands (2026-12-24).
local KNIGHT = { runewarden = true, infernal = true, paladin = true, unnamable = true }
local myClass = tostring(gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class):lower()
if ataxia_isMaintainer() and not (KNIGHT[myClass] and ataxiaBasher and ataxiaBasher.enabled) then
  send(ataxia_dragonHands())
else
  ataxiaTemp = ataxiaTemp or {}
  local now, at = getEpoch(), tonumber(ataxiaTemp.noWeaponSaidAt)
  local wield = ataxiaBasher and ataxiaBasher.enabled and ataxiaBasher_knightWield and ataxiaBasher_knightWield()
  if wield and not slotsSet() then -- empty slots: only for a pair that LEVI found in the inventory (misc_scripts/022 ataxia.getWeapon)
    local a, b = wield:match("^wield left (%S+);wield right (%S+)$")
    if not (a and ataxia.weaponCarried and ataxia.weaponCarried(a) and ataxia.weaponCarried(b)) then wield = nil end
  end
  if wield then
    local last = tonumber(ataxiaTemp.rewieldAt)
    if not last or now - last >= 5 or now < last then
      ataxiaTemp.rewieldAt = now
      send(wield, false)
    end
  elseif not at or now - at >= 60 or now < at then
    ataxiaTemp.noWeaponSaidAt = now
    local class = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class or ""
    ataxiaEcho("The game says that you hold no weapon for this attack. " .. (SLOTS[class:lower()]
      and "Its slot is on the page <green>levi setup weapons<NavajoWhite>, and it must be in your inventory." or "It must be in your inventory or in your hands."))
  end
end
