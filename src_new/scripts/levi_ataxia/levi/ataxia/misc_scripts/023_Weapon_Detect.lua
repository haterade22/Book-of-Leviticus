--[[mudlet
type: script
name: Weapon Detect
hierarchy:
- Levi_Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
]]--

---------------------------------------------------------------------------
-- Weapon Detection System
-- Parses WEAPONLIST output to auto-detect weapons and assign to config slots.
-- Usage: ataxia.scanWeapons() or "levi setup weapons scan"
--
-- Flow:
--   1. Sends WEAPONLIST
--   2. Parses each weapon line (type + ID + stats)
--   3. Groups by weapon type, auto-suggests slot assignments
--   4. Displays results and prompts user to confirm or adjust
--   5. "levi setup weapons confirm" saves to ataxia.settings.weapons
---------------------------------------------------------------------------

ataxia.weaponDetect = ataxia.weaponDetect or {}
-- The answers of a scan that wait for `confirm`: of this session only. On `ataxia` they were saved, so `swap` and `confirm` took the answers
-- of an old scan for a new one.
ataxia.weaponDetect.suggested = nil
ataxiaTemp = ataxiaTemp or {}

-- The slots that some attack, basher or trigger reads, in the order of the panels. Until v4.7.806 the scan and the wizard also offered
-- fang, dagger, rapier, bow, daegger, axe, blackjack and stiletto: an ID typed there was stored, and nothing used it (our lines name
-- those weapons by their word).
ataxia.weaponSlots = {"weapon1", "weapon2", "mstar1", "mstar2", "flail1", "flail2", "staff", "staff2", "shield",
  "battleaxe", "longsword", "warhammer", "bastard", "lash", "scythe"}

function ataxia.weaponSlotKnown(slot)
  for _, s in ipairs(ataxia.weaponSlots) do
    if s == slot then return true end
  end
  return false
end

-- Weapon type → config slot mapping
-- Dual-wield types get two slots; single types get one.
local TYPE_SLOTS = {
  scimitar    = {"weapon1", "weapon2"},
  morningstar = {"mstar1", "mstar2"},
  flail       = {"flail1", "flail2"},
  staff       = {"staff", "staff2"},
  battleaxe   = {"battleaxe"},
  longsword   = {"longsword"},
  warhammer   = {"warhammer"},
  bastard     = {"bastard"},
  whip        = {"lash"},
  scythe      = {"scythe"},
  lash        = {"lash"},
}

-- Friendly slot descriptions for display
local SLOT_HINTS = {
  weapon1  = "DWC right hand",
  weapon2  = "DWC left hand",
  mstar1   = "DWB right hand",
  mstar2   = "DWB left hand",
  flail1   = "flail right hand",
  flail2   = "flail left hand",
  staff    = "Magi / primary staff",
  staff2   = "Monk Shikudo staff",
  battleaxe = "2H / DWC execute",
  longsword = "Sword and Board",
  warhammer = "Two-Handed",
  bastard  = "Two-Handed bastard",
  lash     = "whip (Serpent)",
  scythe   = "Depthswalker",
}

--- Clean up any active temp triggers and timer from a scan.
local function cleanupScan()
  local det = ataxia.weaponDetect
  if det.triggers then
    for _, tid in ipairs(det.triggers) do
      killTrigger(tid)
    end
    det.triggers = {}
  end
  if det.timer then
    killTimer(det.timer)
    det.timer = nil
  end
  det.scanning = false
end

--- Extract the weapon type from a full item ID.
-- e.g. "staff569815" -> "staff",  "morningstar511732" -> "morningstar"
local function parseType(fullId)
  return fullId:match("^(%a+)%d+$")
end

--- Auto-suggest slot assignments from detected weapons.
-- Groups weapons by type, assigns to slots in TYPE_SLOTS order.
-- For paired types: sorted by Dmg descending (best weapon = slot 1).
local function suggestSlots(detected)
  local suggested = {}
  local byType = {}

  for _, w in ipairs(detected) do
    byType[w.type] = byType[w.type] or {}
    table.insert(byType[w.type], w)
  end

  for wtype, weapons in pairs(byType) do
    local slots = TYPE_SLOTS[wtype]
    if slots then
      -- Sort by damage descending so best weapon gets slot 1
      table.sort(weapons, function(a, b) return (a.dmg or 0) > (b.dmg or 0) end)
      for i, w in ipairs(weapons) do
        if slots[i] then
          suggested[slots[i]] = w.id
        end
      end
    end
  end

  return suggested
end

--- Display scan results and prompt user to confirm.
local function presentResults()
  local det = ataxia.weaponDetect
  local detected = det.detected or {}

  if #detected == 0 then
    ataxia_Echo("No weapons detected from WEAPONLIST.")
    return
  end

  local suggested = suggestSlots(detected)
  ataxiaTemp.weaponSuggested = suggested

  -- Group by type for display
  local byType = {}
  local typeOrder = {}
  for _, w in ipairs(detected) do
    if not byType[w.type] then
      byType[w.type] = {}
      typeOrder[#typeOrder + 1] = w.type
    end
    table.insert(byType[w.type], w)
  end

  cecho("\n\n<dark_orchid>" .. string.rep(string.char(226, 148, 128), 60))
  cecho("\n<light_slate_blue>  Weapon Scan Results")
  cecho("\n<dark_orchid>" .. string.rep(string.char(226, 148, 128), 60) .. "\n")

  for _, wtype in ipairs(typeOrder) do
    local weapons = byType[wtype]
    cecho("\n  <NavajoWhite>" .. wtype:sub(1,1):upper() .. wtype:sub(2) .. " <dim_grey>(" .. #weapons .. " found):\n")
    for i, w in ipairs(weapons) do
      local dmgStr = w.dmg and tostring(w.dmg) or "?"
      cecho("    <plum>[" .. i .. "]<lavender> " .. w.id .. "  <dim_grey>Dmg:" .. dmgStr)
      -- Show which slot this is suggested for
      for slot, sid in pairs(suggested) do
        if sid == w.id then
          local hint = SLOT_HINTS[slot] or ""
          cecho("  <green>-> " .. slot)
          if hint ~= "" then cecho(" <dim_grey>(" .. hint .. ")") end
          break
        end
      end
      cecho("\n")
    end
  end

  -- Show summary of assignments
  cecho("\n<dark_orchid>" .. string.rep(string.char(226, 148, 128), 60))
  cecho("\n<light_slate_blue>  Suggested Assignments\n")

  local slotOrder = ataxia.weaponSlots

  local hasAny = false
  for _, slot in ipairs(slotOrder) do
    if suggested[slot] then
      local hint = SLOT_HINTS[slot] or ""
      cecho("\n  <plum>" .. string.format("%-12s", slot) .. "<lavender> = <white>" .. suggested[slot])
      if hint ~= "" then cecho("  <dim_grey>(" .. hint .. ")") end
      hasAny = true
    end
  end
  if not hasAny then
    cecho("\n  <dim_grey>(no automatic assignments)")
  end

  cecho("\n\n<dark_orchid>" .. string.rep(string.char(226, 148, 128), 60))
  cecho("\n<NavajoWhite>  Commands:\n")
  cecho("  <light_slate_blue>levi setup weapons confirm       <dim_grey>Save these assignments\n")
  cecho("  <light_slate_blue>levi setup weapons set <slot> <id> <dim_grey>Change a slot before saving\n")
  cecho("  <light_slate_blue>levi setup weapons swap <s1> <s2>  <dim_grey>Swap two slot assignments\n")
  cecho("  <light_slate_blue>levi setup weapons scan           <dim_grey>Re-scan\n")
  cecho("\n")
end

---------------------------------------------------------------------------
-- Public API
---------------------------------------------------------------------------

--- Send WEAPONLIST and hand the parsed rows to cb(rows), or cb(nil) on a timeout.
-- Each row: {id, type, dmg, tohit, speed, months}. `months` is the item's DECAY column
-- ("n/a" = it does not decay), NOT runic empowerment -- probe the weapon for that.
-- Shared by the setup scan and the runeblade empower job (gear_system/003).
function ataxia.weaponDetect.list(cb)
  local det = ataxia.weaponDetect
  det.detected = {}
  det.scanning = false
  det.state = "waiting"
  cleanupScan()
  det.triggers = {}

  -- Header line: "Weapon                                Dmg ..."
  det.triggers[#det.triggers + 1] = tempRegexTrigger(
    "^Weapon\\s+Dmg\\s+To-hit",
    function()
      if det.state == "waiting" then
        det.state = "header_seen"
        det.scanning = true
      end
    end
  )

  -- Separator lines: "------..."
  det.triggers[#det.triggers + 1] = tempRegexTrigger(
    "^-{10,}",
    function()
      if det.state == "header_seen" then
        det.state = "capturing"
      elseif det.state == "capturing" then
        det.state = "done"
        cleanupScan()
        cb(det.detected)
      end
    end
  )

  -- Weapon data lines: "scimitar405398                        64       180         245         n/a"
  det.triggers[#det.triggers + 1] = tempRegexTrigger(
    "^(\\w+\\d+)\\s+(\\d+)\\s+(\\d+)\\s+(\\d+)\\s+(\\S+)",
    function()
      if det.state ~= "capturing" then return end
      local fullId = matches[2]
      local dmg = tonumber(matches[3])
      local tohit = tonumber(matches[4])
      local speed = tonumber(matches[5])
      local wtype = parseType(fullId)
      if wtype then
        det.detected[#det.detected + 1] = {
          id = fullId,
          type = wtype,
          dmg = dmg,
          tohit = tohit,
          speed = speed,
          months = matches[6],
        }
      end
    end
  )

  -- Timeout safety
  det.timer = tempTimer(8, function()
    if det.state ~= "done" then
      cleanupScan()
      cb(nil)
    end
  end)

  send("WEAPONLIST", false)
end

--- Start a weapon scan by sending WEAPONLIST and parsing output.
function ataxia.scanWeapons()
  ataxiaTemp.weaponSuggested = nil
  ataxia.weaponDetect.list(function(rows)
    if rows then
      presentResults()
    else
      ataxia_Echo("Weapon scan timed out. Make sure you're connected and try again.")
    end
  end)
  ataxia_Echo("Scanning weapons...")
end

--- Store weapon IDs: {slot = id}. The one writer for `set`, `swap` and `confirm`: the settings, the three Infernal offenses that hold
-- their own copy, the answers of a scan that waits for its `confirm` (it would put the old ID back), and the save.
function ataxia.setWeapons(ids)
  ataxia.settings.weapons = ataxia.settings.weapons or {}
  local pending = ataxiaTemp.weaponSuggested
  if pending and not next(pending) then pending = nil end
  for slot, id in pairs(ids) do
    ataxia.settings.weapons[slot] = id
    if pending then pending[slot] = id end
  end
  for _, off in pairs({ infernalDWC or false, infernalGroupLock or false, infernalDWC2L or false }) do
    if off and off.config then
      if ids.weapon1 then off.config.weapon1 = ids.weapon1 end
      if ids.weapon2 then off.config.weapon2 = ids.weapon2 end
      if ids.battleaxe and off ~= infernalGroupLock then off.config.battleaxe = ids.battleaxe end
    end
  end
  ataxia_saveSettings(false)
end

--- Confirm and save the suggested weapon assignments.
function ataxia.confirmWeapons()
  local suggested = ataxiaTemp.weaponSuggested

  if not suggested or not next(suggested) then
    ataxia_Echo("No weapon assignments to confirm. Run: <white>levi setup weapons scan")
    return
  end

  local count = 0
  for _ in pairs(suggested) do count = count + 1 end
  ataxia.setWeapons(suggested)
  ataxia_Echo("Saved " .. count .. " weapon assignments.")
  ataxiaTemp.weaponSuggested = nil
end

--- Swap two slots: the answers of a scan that waits, else what is saved. Both are written and saved. Until v4.7.806 it swapped the
-- waiting answers alone, so without a scan it said "Swapped" and changed nothing.
function ataxia.swapWeaponSlots(slot1, slot2)
  slot1, slot2 = slot1:lower(), slot2:lower()
  for _, slot in ipairs({ slot1, slot2 }) do
    if not ataxia.weaponSlotKnown(slot) then
      ataxia_Echo("No slot <white>" .. slot .. "<lavender>. The slots: " .. table.concat(ataxia.weaponSlots, ", "))
      return
    end
  end
  local pending, saved = ataxiaTemp.weaponSuggested or {}, ataxia.settings.weapons or {}
  local id1, id2 = pending[slot1] or saved[slot1], pending[slot2] or saved[slot2]
  if not id1 or not id2 then
    ataxia_Echo("Nothing to swap: <white>" .. (id1 and slot2 or slot1) .. "<lavender> holds no ID. Run: <white>levi setup weapons scan")
    return
  end
  ataxia.setWeapons({ [slot1] = id2, [slot2] = id1 })
  ataxia_Echo("Swapped and saved: " .. slot1 .. " = <white>" .. id2 .. "<lavender>, " .. slot2 .. " = <white>" .. id1)
end
