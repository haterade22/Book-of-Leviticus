--[[mudlet
type: script
name: Own Items
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

---------------------------------------------------------------------------
-- What is the maintainer's own, and what everybody else gets (v4.7.568)
--
-- The package was written on one character, and some of that character's things stood in the code as
-- constants: the two items a Magi wields, the pack and the hat the gold goes into, the city we run to
-- when a player attacks us on a hunt. Other people install this package too. For them each of those
-- was a refused command, or a walk to a city that is not theirs.
--
-- Each thing is now asked for here. The order is always the same: what the player has set, then (for
-- Leviticus only) the constant from before, then a word that fits everybody. Do not write an item ID
-- or a city into a new script. Add a question here.
---------------------------------------------------------------------------
local LEVITICUS = {
  wings = "say *mhaldorian Duanatharan.",
  frost = "bracers417868", flame = "bracers151113", -- Bracers of Frost (ICEWALL), of Flame (melts it)
  staff = "staff569815", shield = "shield45368", -- the Magi wield rule (maintainer, 2026-11-30; mage/004)
  scythe = "scythe20431", flail = { "flail343168", "flail408566" }, morningstar = { "morningstar511732", "morningstar511735" },
  bastard = "bastard405364", warhammer = "warhammer109410", longsword = "longsword441711",
  goldPack = "pack436363", goldHat = "tophat", city = "Mhaldor",
  goldStore = "pack409321", -- the wyrmskin pack: the maintainer took restock gold from it (2026-12-16 13:19)
}

function ataxia_isMaintainer()
  local c = gmcp and gmcp.Char
  return ((c and c.Name and c.Name.name) or (c and c.Status and c.Status.name)) == "Leviticus"
end

--- A command or an answer that is Leviticus's alone: an item of his, his clan, his tutor. True for him. Another player gets
-- false, and for a TYPED command one line that says what it needs (`what`) and what to type instead (`instead`). An automatic
-- one gives no `what`: nothing is sent and nothing is said (2026-12-24).
function ataxia_ownOnly(what, instead)
  if ataxia_isMaintainer() then return true end
  if what then
    ataxiaEcho("Nothing sent: this command uses " .. what .. " of the package's author." .. (instead and (" " .. instead) or ""))
  end
  return false
end

--- Our own name, for a text that another player reads (an illusion, a hallucination): the game's, else "Someone".
function ataxia_myName()
  local c = gmcp and gmcp.Char
  return (c and c.Name and c.Name.name) or (c and c.Status and c.Status.name) or "Someone"
end

--- The pages of a long answer to a question of ours (2026-12-24). CONFIG PAGELENGTH is the player's own, so the answer can stop at
-- "[Type MORE if you wish to continue reading. (29% shown)]", and nothing else answers that row: triggers 752 and 756 run under
-- `who groups` only (their parent 750 is off). Call this before the question, and ataxia_pagesRead(name) at the last row of the
-- answer. After `secs` with no new page it stops by itself and runs `late`, so a wait for the last row always has an end.
function ataxia_readPages(name, secs, late)
  ataxia_pagesRead(name)
  local all = ataxiaTemp.pages or {}
  ataxiaTemp.pages = all
  local j = {}
  local function wait()
    if j.timer then killTimer(j.timer) end
    j.timer = tempTimer(secs, function()
      if all[name] ~= j then return end
      j.timer = nil
      ataxia_pagesRead(name)
      if late then late() end
    end)
  end
  all[name] = j
  j.trig = tempRegexTrigger([[^\[Type MORE if you wish]], function() send("more", false); wait() end)
  wait()
end

function ataxia_pagesRead(name)
  ataxiaTemp = ataxiaTemp or {}
  local j = ataxiaTemp.pages and ataxiaTemp.pages[name]
  if not j then return end
  if j.trig then killTrigger(j.trig) end
  if j.timer then killTimer(j.timer) end
  ataxiaTemp.pages[name] = nil
end

--- What a Dragon holds on a hunt, beside the shield. Leviticus: his artefact dirk, by the word "fang". Nobody else owns one, and
-- a Dragon's attacks need no weapon.
function ataxia_dragonHands()
  return ataxia_isMaintainer() and "wield left fang;wield right shield" or "wield right shield"
end

--- The two items a Magi holds: staff (left hand), shield (right hand).
-- Set with `levi setup weapons set staff <id>` and `... set shield <id>`. The word "none" in a slot
-- means "leave that hand alone", and gives nil here.
--   * `magi.staff` / `magi.shield` come first. For everybody else Leviticus's two ids there mean "not set":
--     the version before v4.7.568 wrote them, and they stay in memory over a SYSUPDATE.
--   * For Leviticus the two items come before the weapon slots. The weapon scan puts the staff with the most
--     damage in the slot `staff`, and the rule is "we should always be wielding these two things".
function ataxia_magiHands()
  local w = (ataxia and ataxia.settings and ataxia.settings.weapons) or {}
  local m = type(magi) == "table" and magi or {}
  local function hand(slot)
    local set, known = m[slot], LEVITICUS[slot]
    if ataxia_isMaintainer() then return set or known end
    if set == known then set = nil end
    return set or w[slot] or slot
  end
  local staff, shield = hand("staff"), hand("shield")
  return staff ~= "none" and staff or nil, shield ~= "none" and shield or nil
end

--- The Depthswalker's scythe: `dwscythe <id>` or the weapon slot, else the word.
function ataxia_scythe()
  local c = type(depthswalker) == "table" and depthswalker.config or {}
  local w = (ataxia and ataxia.settings and ataxia.settings.weapons) or {}
  return c.scytheId or (ataxia_isMaintainer() and LEVITICUS.scythe) or w.scythe or "scythe"
end

--- The mapper is a package of its own. Without it every `mmp.pause("off")` and `mmp.speedWalkCounter < 1`
-- of the basher, the flee and the harvester stopped with a Lua error, so F3 did nothing (v4.7.568). Called
-- when our settings are loaded and at login: every package of the profile is there by then, and a mapper
-- that is there is not touched. Returns true when there is none.
function ataxia_mapperStub()
  if type(mmp) ~= "table" then mmp = {} end
  if mmp.startup then return false end
  mmp.standIn = true
  mmp.speedWalkCounter = tonumber(mmp.speedWalkCounter) or 0
  mmp.pause = mmp.pause or function() end
  -- The room window asks the mapper to shorten a name at each room change (update_windows/008).
  local function same(s) return tostring(s or "") end
  mmp.cleanAreaName = mmp.cleanAreaName or same
  mmp.cleanroomname = mmp.cleanroomname or same
  -- The locate triggers and `to` / `top` (v4.7.806). Not searchRoomExact: its absence is how a caller sees that there is no mapper.
  mmp.locateAndEcho = mmp.locateAndEcho or function() end
  mmp.locateAndEchoSide = mmp.locateAndEchoSide or function() end
  mmp.pdb = mmp.pdb or {}
  mmp.pdb_lastupdate = mmp.pdb_lastupdate or {}
  mmp.echo = mmp.echo or function(text) ataxiaEcho(tostring(text)) end
  return true
end

--- True when nothing can walk for us: `goto` is an alias of the mapper package, and without it the word goes to the game.
function ataxia_noMapper()
  return type(mmp) == "table" and mmp.standIn == true and not mmp.startup
end

--- The words that make a pair of wings lift us out of the room, or nil when we know of no wings. The
-- mapper's own settings say which pair a player has (`mconfig duanathar on` for eagle wings, `mconfig
-- duanatharan on` for atavian wings).
function ataxia_wings()
  if ataxia_isMaintainer() then return LEVITICUS.wings end
  local has = type(mmp) == "table" and mmp.settings or {}
  return has.duanatharan and "say duanatharan" or has.duanathar and "say duanathar" or nil
end

--- The bracers that raise an icewall ("frost") or melt one ("flame"), or nil when we hold none.
-- `set` is the id in the swarm's settings. It holds Leviticus's id in every save from before v4.7.568, so
-- for another player that id means "not set", and the artefact list decides (ARTEFACT POWER LIST OWNED,
-- misc_scripts/033; `aconfig artefact scan` reads it again).
function ataxia_bracers(kind, set)
  local known = LEVITICUS[kind]
  if ataxia_isMaintainer() then return set or known end
  if set and set ~= known then return set end
  local own = ataxia_artefact and ataxia_artefact(kind == "frost" and "frost_mastery" or "fire_mastery")
  return own and tonumber(own.id) and ("bracers" .. own.id) or nil
end

--- The container for gold in the basher's rounds: `levi setup basher goldpack <id>`.
function ataxia_goldPack()
  return (ataxiaBasher and ataxiaBasher.goldPack) or (ataxia_isMaintainer() and LEVITICUS.goldPack) or "pack"
end

--- The container that `levi restock go` takes its gold from and puts the rest back in: `aconfig restock gold <id>`,
-- else (Leviticus) his wyrmskin pack, else the basher's gold pack.
function ataxia_restockGoldFrom()
  local set = ataxiaSupplies and ataxiaSupplies.data and ataxiaSupplies.data.restock and ataxiaSupplies.data.restock.gold
  if set and set ~= "" then return set end
  if ataxia_isMaintainer() then return LEVITICUS.goldStore end
  return ataxia_goldPack()
end

--- The commands that pick gold up outside a round (a step with gold in the room, a corpse that spills
-- it). `aconfig goldgrab <commands>` sets them.
function ataxia_goldGrab(sp)
  sp = sp or (ataxia and ataxia.settings and ataxia.settings.separator) or ";"
  if ataxia_isMaintainer() then return "get gold" .. sp .. "put gold in " .. LEVITICUS.goldHat end
  return ataxia_goldCommand(sp)
end

--- The commands for a corpse's spill line (trigger 009, v4.7.708). The Prosperian attractor's line, "... spills
-- from the corpse, flying into your hands before they can reach the ground.", puts the gold in our inventory
-- (ARTEFACT gold_attractor: "Gold from kills goes directly to inventory"): no GET then, only the PUT (anti-theft).
-- In four wades 890 such lines each sent a GET, and not one found gold (788 "I see no "gold" to take.").
-- The LINE decides, not ownership alone: an owner's attractor works only on its own kills, and a kill of another
-- spills plainly to the ground. Returns the command (nil when nothing is left) and, on a skip, the reason.
function ataxia_goldSpillCommand(line, sp)
  sp = sp or (ataxia and ataxia.settings and ataxia.settings.separator) or ";"
  local grab = ataxia_goldGrab(sp)
  if not tostring(line or ""):find("flying into your hands", 1, true) then return grab end
  local keep = {}
  for part in tostring(grab):gmatch("[^" .. sp:gsub("%p", "%%%0") .. "]+") do
    if not part:lower():match("^%s*get gold%s*$") then keep[#keep + 1] = part end
  end
  local owned = ataxia_artefact and ataxia_artefact("gold_attractor")
  local why = "the Prosperian attractor put the gold in our hands"
    .. (owned and (" (" .. tostring(owned.name) .. ", our artefact list)") or " (its line; not on our artefact list)")
  if #keep == 0 then return nil, why end
  return table.concat(keep, sp), why
end

--- `aconfig goldgrab`, or (with none set) gold into the pack. 002_Check_For_Any_Missing_Variables writes
-- "get gold;put gold in pack" into every profile, so for that text the container of `levi setup basher
-- goldpack` decides: else a player who set it had the rounds use it and nothing else. That text can hold an older separator.
function ataxia_goldCommand(sp)
  sp = sp or (ataxia and ataxia.settings and ataxia.settings.separator) or ";"
  local cmd = ataxia and ataxia.settings and ataxia.settings.goldcommand
  if cmd and (not cmd:find("^get gold%p+put gold in pack$") or ataxia_isMaintainer()) then return cmd end
  return "get gold" .. sp .. "put gold in " .. ataxia_goldPack()
end

--- Gold that drops, queued (v4.7.666, 2026-12-14): `queue add eqbal <cmd>`, never `queue addclear free`, which
-- deleted the sweep's step waiting in the free queue (.claude/projects/mnemosyne/07-explorer.md, "Downtime
-- between rooms"). ONE entry at a time: a plain add piles up, and the game's queue holds ten entries in all
-- (kb/raw/help/4.6.1_queueing.txt), so a pile would make `lvmove` and `lvbash` fail. The entry runs when
-- balance comes back or a clear wipes it; GOLD_QUEUE_GAP s covers both. Two triggers can match one spill line
-- (clean-up/004; a second trigger of the spill line, undead/002, ignored `aconfig goldgrab` and is gone since v4.7.806). Returns true when it sent, else false and why.
local GOLD_QUEUE_GAP = 4
function ataxia_queueGold(cmd)
  ataxiaTemp = ataxiaTemp or {}
  local now = (getEpoch and getEpoch()) or 0
  local at = tonumber(ataxiaTemp.goldQueuedAt)
  if at and now - at >= 0 and now - at < GOLD_QUEUE_GAP then return false, "a gold entry is already queued" end
  ataxiaTemp.goldQueuedAt = now
  local full = "queue add eqbal " .. tostring(cmd or ataxia_goldCommand())
  if ataxia_sendMarked then ataxia_sendMarked("gold pickup", full) else send(full) end -- not the player's: misc_scripts/052
  return true
end

--- The two weapons of a Dual Blunt knight, left and right: kind "flail" or "morningstar" (slots flail1, flail2
-- and mstar1, mstar2). Without a kind: what goes back in the hands when the game says that we hold none
-- (trigger 213), the flails of Leviticus or the slots mstar1 and mstar2.
function ataxia_bluntWeapons(kind)
  if ataxia_isMaintainer() then
    local own = LEVITICUS[kind or "flail"]
    return own[1], own[2]
  end
  local slot = kind == "flail" and "flail" or "mstar"
  return ataxia.getWeapon(slot .. "1"), ataxia.getWeapon(slot .. "2")
end

--- One sword or hammer of a knight, "bastard", "warhammer" or "longsword": the weapon slot of that name, then
-- Leviticus's own, then the word.
function ataxia_ownWeapon(kind)
  local w = (ataxia and ataxia.settings and ataxia.settings.weapons) or {}
  return w[kind] or (ataxia_isMaintainer() and LEVITICUS[kind]) or kind
end

--- Our own city as the game names it ("Mhaldor (3)" is Mhaldor), or nil for a rogue.
function ataxia_homeCity()
  local c = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.city
  c = type(c) == "string" and c:gsub("%s*%b()%s*$", ""):gsub("^%s+", "") or ""
  if c == "" or c:lower() == "none" then return ataxia_isMaintainer() and LEVITICUS.city or nil end
  return c
end

--- True when the player database lists this player as a citizen of OUR city. Four places asked for "Mhaldor" instead (2026-12-24): a
-- Shikudo Monk of another city never dispatched a Mhaldorian, and the skywatch pull took his own citizens out of the air.
function ataxia_ownCitizen(name)
  local home = ataxia_homeCity()
  if not home or type(name) ~= "string" or name == "" then return false end
  if type(ataxiaNDB) ~= "table" or type(ataxiaNDB.players) ~= "table" or not ataxiaNDB_getCitizenship then return false end
  return tostring(ataxiaNDB_getCitizenship(name)):lower() == home:lower()
end

--- True while we stand in our own city. `area` is the game's area name: the city's name, or that name after a title ("the City of Ashtan").
-- Not a place that only starts with it (a harbour).
function ataxia_inHomeCity(area)
  local home = ataxia_homeCity()
  area = area or (gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.area)
  if not home or type(area) ~= "string" then return false end
  home, area = home:lower(), area:lower()
  return area == home or area:sub(-#home - 1) == " " .. home
end
