--[[mudlet
type: script
name: User Config
hierarchy:
- Levi_Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
]]--

---------------------------------------------------------------------------
-- User Config Helpers
-- Centralizes access to user-configurable weapon IDs, mount name,
-- artefact IDs, and earring locations. All values read from
-- ataxia.settings at call time (not cached at init), so changes
-- via the Setup Wizard take effect immediately.
---------------------------------------------------------------------------

--- Initialise ataxia.settings.user subtable with defaults.
-- Called from ataxiaCheckForMissing() and on first load.
function ataxia_initUserConfig()
  ataxia.settings.user = ataxia.settings.user or {}
  local u = ataxia.settings.user

  u.mount = u.mount or nil
  u.artefacts = u.artefacts or {}
  u.artefacts.pendant = u.artefacts.pendant or nil
  u.artefacts.bracelet = u.artefacts.bracelet or nil
  u.artefacts.belt = u.artefacts.belt or nil
  u.artefacts.ring = u.artefacts.ring or nil
  u.artefacts.talon = u.artefacts.talon or false  -- Vulture's talon: SCRATCH MYSELF WITH TALON for caloric
  u.artefacts.earrings = u.artefacts.earrings or {}

  -- The weapon IDs by slot; the slots are ataxia.weaponSlots (misc_scripts/023)
  ataxia.settings.weapons = ataxia.settings.weapons or {}
end

-- A PAIR NEEDS TWO IDS (q37, 2026-12-24). With both slots empty each hand got the same word, and the game takes the word for the weapon that is in
-- a hand already: `wield right scimitar` was "You are already wielding that.", and nine attacks were refused with one blade in hand (OURS,
-- kb/raw/logs/ours/2026-11-06_120238_Aegoth.log, 12:04:09). The word without a hand is no way out: it took the free blade once (12:04:16) and once it did
-- not (2026-10-27_135412_Tabethys.log, 13:54:25). So an empty slot of a pair gets the ID of a weapon that we carry: by its name in the inventory list of GMCP
-- (basher/015 ataxiaTemp.pairInv), or by the type in the last scan (`levi setup weapons scan`): "a daemonic sword of flesh and bone" is a scimitar too
-- (another player's, kb/raw/logs/2026-12-17_tabethys_infernal-vs-priest_loss_cbL3jC.txt:2914). Before that list came: the scan alone. What is in a hand
-- goes first and keeps its hand, then the one with the most damage. A SAVED weapon that the list does not show (sold, on the ground after a disarm)
-- counts as an empty slot, and stays the answer when nothing else is there.
local PAIR = { weapon1 = { "scimitar", "weapon2", 1 }, weapon2 = { "scimitar", "weapon1", 2 }, mstar1 = { "morningstar", "mstar2", 1 },
  mstar2 = { "morningstar", "mstar1", 2 }, flail1 = { "flail", "flail2", 1 }, flail2 = { "flail", "flail1", 2 } }
-- The items that we carry (id -> anything but nil), or nil: no full list came for this character yet. `twoHandListed` alone says less: it stands from
-- before a new import, and one item that comes in later made an empty `pairInv` look like the whole inventory.
local function carriedItems()
  local T = ataxiaTemp
  return T and T.pairListed ~= nil and T.pairListed == (T.me or true) and T.twoHandInv or nil
end
--- Do we carry this weapon ("scimitar7", "7")? true, false, or nil: not known (no list yet, or a name with no ID).
function ataxia.weaponCarried(name)
  local inv, id = carriedItems(), tostring(name):match("%d+$")
  if not inv or not id then return nil end
  return inv[id] ~= nil
end
local function pairId(slot, saved)
  local p = PAIR[slot]
  if not p then return nil end
  local word, dmg, full, ids, seen = p[1], {}, {}, {}, {}
  local inv = carriedItems()
  local hand, kind = inv and ataxiaTemp.handOf or {}, inv and ataxiaTemp.pairInv or {}
  local other = saved and saved[p[2]] and ataxia.weaponCarried(saved[p[2]]) ~= false and tostring(saved[p[2]]):match("%d+$") or nil
  -- DSL takes "two scimitars or battleaxes": battleaxes when the other slot names one, or when he holds two of them.
  if word == "scimitar" then
    local axes = 0
    for id in pairs(hand) do if kind[id] == "battleaxe" then axes = axes + 1 end end
    if other and kind[other] == "battleaxe" or not other and axes == 2 then word = "battleaxe" end
  end
  for _, s in ipairs(ataxia.weaponDetect and ataxia.weaponDetect.detected or {}) do
    local id = type(s) == "table" and s.type == word and tostring(s.id):match("%d+$")
    if id then dmg[id], full[id] = tonumber(s.dmg) or 0, tostring(s.id) end
  end
  local now = getEpoch and getEpoch() or 0
  if not inv and ataxiaTemp and sendGMCP and now - (ataxiaTemp.twoHandInvAskAt or -1e9) >= 30 then
    ataxiaTemp.twoHandInvAskAt = now
    pcall(sendGMCP, "Char.Items.Inv")
  end
  if saved and saved[slot] and ataxia.weaponCarried(saved[slot]) ~= false then return saved[slot] end
  local function add(id)
    if id ~= other and not seen[id] and (not inv or inv[id] ~= nil) then seen[id], ids[#ids + 1] = true, id end
  end
  for id, of in pairs(kind) do if of == word then add(id) end end
  for id in pairs(dmg) do add(id) end
  table.sort(ids, function(a, b)
    if (hand[a] ~= nil) ~= (hand[b] ~= nil) then return hand[a] ~= nil end
    local x, y = dmg[a] or 0, dmg[b] or 0
    if x ~= y then return x > y end
    return a < b
  end)
  local id = ids[1]
  if not other then
    local a, b = ids[1], ids[2]
    if not b then return nil end
    if (hand[a] == "right" and hand[b] ~= "right") or (hand[b] == "left" and hand[a] ~= "left") then a, b = b, a end
    id = p[3] == 1 and a or b
  end
  return id and (full[id] or id)
end

--- Get a configured weapon by slot name.
-- @param slot string  Slot key (e.g. "weapon1", "mstar1", "staff")
-- @return string  The weapon ID string, or a generic fallback
function ataxia.getWeapon(slot)
  local w = ataxia.settings and ataxia.settings.weapons
  local id = pairId(slot, w)
  if id then return id end
  if w and w[slot] then return w[slot] end

  -- Generic fallback: just the base weapon type name
  local fallbacks = {
    weapon1 = "scimitar", weapon2 = "scimitar",
    mstar1 = "morningstar", mstar2 = "morningstar",
    flail1 = "flail", flail2 = "flail",
    staff = "staff", staff2 = "staff",
    battleaxe = "battleaxe",
    longsword = "longsword", warhammer = "warhammer",
    bastard = "bastard", lash = "whip",
    fang = "dirk", scythe = "scythe",
    dagger = "dagger", rapier = "rapier",
    bow = "bow", daegger = "daegger",
  }
  return fallbacks[slot] or slot
end

--- Get the configured mount/companion name.
-- @return string  The mount name, or "mount" as fallback
function ataxia.getMount()
  local u = ataxia.settings and ataxia.settings.user
  if u and u.mount then return u.mount end
  return "mount"
end

--- Get a configured artefact by slot.
-- @param slot string  Artefact slot (e.g. "pendant", "bracelet", "belt", "ring")
-- @return string|nil  The artefact ID string, or nil if not configured
function ataxia.getArtefact(slot)
  local u = ataxia.settings and ataxia.settings.user
  if u and u.artefacts and u.artefacts[slot] then
    return u.artefacts[slot]
  end
  return nil
end

--- Get a configured earring by location name.
-- @param location string  Location shortname (e.g. "axios", "aegoth")
-- @return string|nil  The earring ID string, or nil if not configured
function ataxia.getEarring(location)
  local u = ataxia.settings and ataxia.settings.user
  if u and u.artefacts and u.artefacts.earrings then
    return u.artefacts.earrings[location]
  end
  return nil
end
