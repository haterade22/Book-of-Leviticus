--[[mudlet
type: script
name: Engaged/Disengage
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Basher
- Bashing
- genRunning
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[mudlet
type: script
name: Engaged/Disengage
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Basher
- Bashing
- genRunning
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

autoBashRotation = autoBashRotation or false

function toggleAutoBashRotation()
  autoBashRotation = not autoBashRotation
  if autoBashRotation then
    ataxiaEcho("Auto bash rotation ENABLED")
  else
    ataxiaEcho("Auto bash rotation DISABLED")
  end
end

-- Auto-move with arrival verification and retry
function autoMoveAndBash(destinationRoom, expectedArea, travelTime)
  expandAlias("goto " .. destinationRoom)
  tempTimer(travelTime, function()
    if gmcp.Room.Info.area == expectedArea then
      ataxiaBasher_areabash()
    else
      -- Retry once
      ataxiaEcho("Did not reach " .. expectedArea .. ", retrying...")
      expandAlias("goto " .. destinationRoom)
      tempTimer(travelTime, function()
        if gmcp.Room.Info.area == expectedArea then
          ataxiaBasher_areabash()
        else
          ataxiaEcho("Failed to reach " .. expectedArea .. " after retry.")
        end
      end)
    end
  end)
end


-- ONE SAVE FOR THE END OF A HUNT, 1 s after it. A tower death ends the hunt twice (onDeath, then the explorer's stop) and saved
-- twice in a row, 0.8 s with a stopped client beside the enemy (OURS, 2026-12-21 11:23:41). The LAST end counts, not the first: between
-- the two the explorer puts back `manual`, `areabash` and `autoLearn` (mnemosyne/008), which are the player's own.
local HUNT_SAVE_DELAY = 1
local function dropHuntSave()
  ataxiaTemp = ataxiaTemp or {}
  if ataxiaTemp.huntSaveT then pcall(killTimer, ataxiaTemp.huntSaveT); ataxiaTemp.huntSaveT = nil end
end
local function saveAfterHunt()
  dropHuntSave()
  ataxiaTemp.huntSaveT = tempTimer(HUNT_SAVE_DELAY, function()
    ataxiaTemp.huntSaveT = nil
    ataxia_saveSettings(false, { keepNdb = true })
  end)
end

function basher_disengaged()
	disableTrigger("Denizen Attacks / Misc Lines")
	local times = bashWatcher and stopStopWatch(bashWatcher) or 0
	times = string.format("%2.2f", (times / 60))

	saveAfterHunt()
	ataxiaEcho("Bashing finished. Started at ("..tostring(getCurExp or "?").." / "..tostring(getCurGold or "?").."g) and bashed for "..times.." minutes. ")
	ataxiaBasher_alert("Normal")

	--switchTarget("Nothing")
	
	if gmcp.Char.Status.class == "Bard" then
		send("wield rapier shield",false)
		disableTimer("Bard Performance")
  end
  
  -- Restores the same three names the engage path parks. Was a hardcoded `burning 8`, which
  -- drifted from the table (the base is 9). ataxia_restorePrio reads the table on normal and
  -- that set's own value on a class set, and writes nothing if a class set has no baseline.
  if string.find(ataxiaTemp.class, "fire") and ataxia_getPrio("burning") == 26 then
    for _, b in ipairs({"burning", "burning4", "burning5"}) do ataxia_restorePrio(b) end
  end  
  
  if ataxia.usegui or ataxia.usegui == nil then
    ataxiagui.basherBar:hide()
  end
	ataxiaTemp.basherRooms = nil
	autoHarvesting = false
  autoExtracting = false
  
-- The maintainer's way out of Annwyn. Nobody else asked to be walked there (v4.7.568).
if gmcp.Room.Info.area == "Annwyn" and ataxia_isMaintainer() then
expandAlias("goto 17435")
end

if gmcp.Room.Info.area == "Annwyn" then
clearedannwyn = true
tempTimer(190,[[clearedannwyn = false]])
elseif gmcp.Room.Info.area == "Moghedu" then
clearedmog = true
tempTimer(180,[[clearedmog = false]])
elseif gmcp.Room.Info.area == "the Azdun Catacombs" then
clearedcatacombs = true
tempTimer(180,[[clearedcatacombs = false]])
elseif gmcp.Room.Info.area == "Tir Murann" then
clearedtir = true
tempTimer(240,[[clearedtir = false]])
elseif gmcp.Room.Info.area == "Quartz Peak" then
clearedquartz = true
tempTimer(180,[[clearedquartz = false]])
elseif gmcp.Room.Info.area == "the Den of the Quisalis" then
clearedquisalis = true
tempTimer(180,[[clearedquisalis = false]])
end


--Auto Move to New Area Stuff
if autoBashRotation then
  if gmcp.Room.Info.area == "Moghedu" and (clearedcatacombs == false or clearedcatacombs == nil) then
    autoMoveAndBash("Azdun Catacombs", "the Azdun Catacombs", 15)
  end

  if gmcp.Room.Info.area == "the Azdun Catacombs" and (clearedtir == false or clearedtir == nil) then
    autoMoveAndBash("21552", "Tir Murann", 10)
  end

  if gmcp.Room.Info.area == "Tir Murann" and (clearedquisalis == false or clearedquisalis == nil) then
    autoMoveAndBash("27338", "the Den of the Quisalis", 20)
  end

  if gmcp.Room.Info.area == "the Den of the Quisalis" and (clearedquartz == false or clearedquartz == nil) then
    autoMoveAndBash("20822", "Quartz Peak", 10)
  end

  if gmcp.Room.Info.area == "Quartz Peak" and (clearedmog == false or clearedmog == nil) then
    autoMoveAndBash("Moghedu", "Moghedu", 12)
  end
  end
end
-- THE BASH LINE TRIGGERS FOLLOW THE BASHER, NOT ONLY ITS EVENT (v4.7.425, user: "Your vicious
-- attack cleaves to a nearby enemy. Why isnt this highlighted?").
--
-- The "Denizen Attacks / Misc Lines" folder ships OFF, and only `basher_engaged` (the "basher
-- enabled" event) turns it on. But `ataxiaBasher.enabled` is SAVED: after a reload or a package
-- reimport the folder is back to its shipped OFF while the basher comes back ON with no event,
-- and the explorer's resume sets `enabled` without raising one. Every trigger in the folder then
-- sat dead while we bashed: the cleave splash highlight (026), the denizen charm / recklessness /
-- aeon / weakness / stun state (011-021), the inhibit lines (023-024), the thrall move disruption
-- (025), and the clean-up gags.
--
-- So the vitals dispatch calls this on every update while the basher is on. It asks Mudlet whether
-- the folder is active (a cached flag of our own would survive the reimport that resets the folder)
-- and is throttled to once per BASH_LINES_CHECK seconds. Turning the folder OFF stays with
-- `basher_disengaged`.
local BASH_LINES_CHECK = 2
function ataxiaBasher_syncLineTriggers()
  if not (ataxiaBasher and ataxiaBasher.enabled) then return false end
  ataxiaTemp = ataxiaTemp or {}
  local now = getEpoch()
  local last = ataxiaTemp.bashLinesCheckedAt
  if last and now - last >= 0 and now - last < BASH_LINES_CHECK then return false end
  ataxiaTemp.bashLinesCheckedAt = now
  if (tonumber(isActive("Denizen Attacks / Misc Lines", "trigger")) or 0) > 0 then return false end
  enableTrigger("Denizen Attacks / Misc Lines")
  enableTrigger("Gold Dropped")
  return true
end

-- UNWIELD needs no arm, WIELD needs both (OURS, 2026-12-21 11:52:10: both arms broken, the longsword was gone for seven minutes, 105 attacks
-- refused). With an arm out our hands stay as they are.
local function changeHands(cmd)
  if ataxia_selfArmOut and ataxia_selfArmOut() then
    ataxiaEcho("<yellow>An arm is out:<reset> your hands stay as they are (a wield would be refused).")
    return false
  end
  send(cmd)
  return true
end

function basher_engaged()
  if ataxiagui and ataxiagui.bashConsole then ataxiagui.bashConsole:clear() end -- the old layout only (the Bash Log window went in v4.7.830)
	enableTrigger("Denizen Attacks / Misc Lines")
	enableTrigger("Gold Dropped")
	bashWatcher = bashWatcher or createStopWatch()
	startStopWatch(bashWatcher)
	ataxiaBasher.shielded = false
  
  --Lock Boss Rooms
  lockRoom(32789, true) --Azdun Cata
  lockRoom(37176, true) --Azdun Cata
  lockRoom(37312, true) --Azdun Cata
  lockRoom(8274, true) -- Annwyn Sihde King/Queen
  lockRoom(41018,true)  --Mog
  lockRoom(18678, true)-- Annwyn UnSidhe King\Queen
  lockRoom(9892, true) -- MOG 7 Knight Room
  lockRoom(27663, true) --Den of Qualisis - Grandmaster
  lockRoom(25315, true) -- Den of Qualisus Nishnatoba
  lockRoom(28221, true) -- Den of Qualisus - Enormous FuckHead
  lockRoom(21143, true) -- Quartz Peak 
  lockRoom(33, true) --MOG
  lockRoom(27580, true) -- Gil Den
	dropHuntSave() -- this save has it all
	ataxia_saveSettings(false, { keepNdb = true })
	getCurExp = gmcp.Char.Status.level
	getCurGold = gmcp.Char.Status.gold
	if not autoHarvesting and not autoExtracting then
		search_targets()
	end
	-- CONFIG MAPSHOW is the player's own setting, and nothing here ever put it back (2026-12-24).
	if ataxia_isMaintainer() then send("config mapshow off") end
  
  if ataxiaBasher.gemCloaking and gmcp.Room.Info.area == "Moghedu" then
    send("say Tulahuar")
  end
  -- Glass lilies (v4.7.367): only when one is DUE -- the hourly clock in misc_scripts/024 owns this
  -- now. It used to drop three here unconditionally, and nowhere else.
  if ataxia_lilyDrop then ataxia_lilyDrop("bashing") end
  if gmcp.Char.Status.class == "Pariah" then
    --sendAll("epitaph focus serpent nest bear scarab jackal serpent", "crux let me",false)
    send("epitaph focus serpent nest scales skein scarab jackal serpent;crux let me",false)
    changeHands("unwield left;unwield right;wield right shield")
	elseif ataxia_isClass("Bard") then
    ataxiaBasher_bardCompose()
    tempTimer(1, function()
      local t = (ataxia.bardStuff and ataxia.bardStuff.bashTempo) or "vivace"
      if t ~= "none" then
        send("tempo "..t)
        ataxiaEcho("<green>Bard bash:<reset> tempo set to <cyan>"..t)
      else
        ataxiaEcho("<green>Bard bash:<reset> <yellow>tempo unmanaged (none)")
      end
    end)
    
		bardNeedRapierWield = false
		
		--tempo + compose set here at bash start (compose via ataxiaBasher_bardCompose; config bashCompose)
  elseif tostring(gmcp.Char.Status.class):find("Dragon", 1, true) then -- all six colours: the list had no Black Dragon
    changeHands("unwield left;unwield right;" .. ataxia_dragonHands())
  elseif gmcp.Char.Status.class == "Runewarden" or gmcp.Char.Status.class == "Infernal" then
    local wield = ataxiaBasher_knightWield and ataxiaBasher_knightWield()
    if wield then changeHands("unwield left;unwield right;" .. wield) end
    if gmcp.Char.Status.class == "Infernal" and ataxiaBasher_infernalStart then ataxiaBasher_infernalStart() end
  elseif gmcp.Char.Status.class == "Serpent" then
    -- The saved whip (`levi setup weapons`), as in each round. With no slot both words go out and the one that does not fit is refused at no
    -- cost; the whip comes last, because the rounds wield that word.
    local whip = ataxia.settings.weapons and ataxia.settings.weapons.lash
    changeHands("unwield left;unwield right;" .. (whip and "wield left " .. whip or "wield left lash;wield left whip") .. ";wield right shield")
  elseif gmcp.Char.Status.class == "Shaman" then
    changeHands("unwield left;unwield right;wield right shield")
  elseif gmcp.Char.Status.class == "Magi" then
    -- The same two items as in every round (misc_scripts/038); a hand set to "none" stays as it is.
    local staff, shield = ataxia_magiHands()
    local hands = {}
    if staff then hands[#hands + 1] = "unwield left" end
    if shield then hands[#hands + 1] = "unwield right" end
    if staff then hands[#hands + 1] = "wield left " .. staff end
    if shield then hands[#hands + 1] = "wield right " .. shield end
    if #hands > 0 then changeHands(table.concat(hands, ";")) end
  elseif gmcp.Char.Status.class == "Psion" then
    changeHands("unwield left;unwield right;wield right shield")
  elseif gmcp.Char.Status.class == "Blademaster" then
    send("unwield left;unwield right") -- no wield behind it, so no arm is needed
  elseif gmcp.Char.Status.class == "Depthswalker" then
    changeHands("unwield left;unwield right;wield right shield;wield left scythe")
  elseif gmcp.Char.Status.class == "Apostate" then
    changeHands("unwield left;unwield right;wield right shield")
  elseif gmcp.Char.Status.class == "Monk" then
    -- The staff that every other place wields (`skstaff`, else the one in the inventory): the bare word took an illusion staff, and the form was refused.
    local function monkStaff() return shikudo and shikudo.staffRef and shikudo.staffRef() or ataxia.getWeapon("staff2") end
    local tekura = ataxiaBasher_monkSchool ~= nil and ataxiaBasher_monkSchool() == "tekura" -- also with no stance (basher/002)
    -- An int monk (v4.7.458, ataxiaBasher_monkIntSpec) always bashes in Rain form (Shikudo) or
    -- Dragon stance (Tekura), as crushbash does.
    if ataxia.settings.crushbash or (ataxiaBasher_monkIntSpec and ataxiaBasher_monkIntSpec()) then
      if tekura then
        if ataxia.vitals.stance ~= "Dragon" then
          send("drs")
        end
      elseif ataxia.vitals.form ~= "Rain" then
        send("wield "..monkStaff()..";adopt rain form")
      end
    elseif tekura then
      if ataxia.vitals.stance ~= "Scorpion" then
        send("scs")
      end
    else
      -- `or` here was always true (any form differs from at least one of the three), so every
      -- bash start re-wielded and re-adopted Rain, resetting the kata chain. Only adopt when
      -- actually outside the Willow/Rain/Oak rotation.
      if ataxia.vitals.form ~= "Rain" and ataxia.vitals.form ~= "Oak" and ataxia.vitals.form ~= "Willow" then
        send("wield "..monkStaff()..";adopt rain form")
      end
    end
	elseif ataxia_isClass("Apostate") then
		send("summon daegger")	
	end
  
  -- FIRE CLASSES BURN BY DESIGN, so curing the burn just spends the salve balance forever.
  -- Park the WHOLE FAMILY: since the 2026-08-19 announcement a bare write sets only the
  -- BASE, and the static burning4 = 5 / burning5 = 2 would keep curing hard at exactly the
  -- stacks a permanent burn sits at. `ataxia_getPrio("burning")` stays the sentinel -- it is
  -- the bare key trigger 719 confirms.
  --
  -- KNOWN LIMITATION: this fires on "basher enabled", the same event that arms the PvE bash
  -- curingset, and ataxia_sendCuringPriority drops stored affliction writes while that set
  -- is active. On a fire class with the profile installed the park is silently skipped. The
  -- right home for it is a delta in 008_Bash_Curing_Profile.lua, but that table is not
  -- class-conditional -- recorded rather than half-fixed.
  if string.find(ataxiaTemp.class, "fire") and ataxia_getPrio("burning") ~= 26 then
    ataxia_sendPrioSwap(
      "curing priority burning 26;curing priority burning4 26;curing priority burning5 26", false, true) -- sent once: it waits for the set's list
    send("manifest torch", false)
  end  
end

registerAnonymousEventHandler("basher enabled", "basher_engaged")
registerAnonymousEventHandler("basher disabled", "basher_disengaged")