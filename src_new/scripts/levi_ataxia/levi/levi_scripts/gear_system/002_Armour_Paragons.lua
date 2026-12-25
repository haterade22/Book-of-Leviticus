--[[mudlet
type: script
name: Armour Paragons
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Gear System
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- Armour & Paragon Management System
-- Configurable profiles for paragon slots, traits, and armour morphing
-- Auto-swaps on basher enable/disable
-- Usage: armour [add|remove|set|show|auto|bash|pvp|morph|scan|help]

--------------------------------------------------------------------------------
-- NAMESPACE
--------------------------------------------------------------------------------

ataxia = ataxia or {}
ataxia.armour = ataxia.armour or {}

--------------------------------------------------------------------------------
-- CLASS → ARMOUR TYPE MAP
--------------------------------------------------------------------------------

ataxia.armour.classArmourType = {
  -- Full plate
  Infernal = "fullplate", Paladin = "fullplate",
  Runewarden = "fullplate", Unnamable = "fullplate",
  -- Cloth
  Magi = "cloth", Psion = "cloth", Pariah = "cloth",
  ["Red Dragon"] = "cloth", ["Blue Dragon"] = "cloth",
  ["Black Dragon"] = "cloth", ["Silver Dragon"] = "cloth",
  ["Gold Dragon"] = "cloth", ["Golden Dragon"] = "cloth",
  ["Green Dragon"] = "cloth",
  Airlord = "cloth", Earthlord = "cloth",
  Firelord = "cloth", Waterlord = "cloth",
  -- Leather
  Monk = "leather", Bard = "leather",
  -- Ringmail
  Alchemist = "ringmail", Apostate = "ringmail",
  -- Scalemail
  Serpent = "scalemail", Jester = "scalemail",
  Shaman = "scalemail", Depthswalker = "scalemail",
  Occultist = "scalemail", Blademaster = "scalemail",
  -- Chainmail
  Druid = "chainmail", Sentinel = "chainmail", Sylvan = "chainmail",
  -- Splintmail
  Priest = "splintmail",
}

--------------------------------------------------------------------------------
-- PARAGON TYPE REFERENCE (keyword → display name with effect)
-- Used by registerParagon() to resolve raw game names to clean display
--------------------------------------------------------------------------------

ataxia.armour.PARAGON_TYPES = {
  -- Damage resistance
  fuscous       = "fuscous (~5% blunt resist)",
  vinaceous     = "vinaceous (~5% cutting resist)",
  viridescent   = "viridescent (~7% poison resist)",
  piceous       = "piceous (~7% asphyx resist)",
  citreous      = "citreous (~7% magic resist)",
  aurous        = "aurous (~7% psychic resist)",
  cyaneous      = "cyaneous (~7% cold resist)",
  oleaginous    = "oleaginous (~7% fire resist)",
  caliginous    = "caliginous (~7% electricity resist)",
  metalliferous = "metalliferous (7.5% shifting resist)",
  -- Morphing
  tetrahedral   = "tetrahedral (morph, 1hr CD)",
  octahedral    = "octahedral (morph, 20min CD)",
  deltahedral   = "deltahedral (morph, 10min CD)",
  -- Combat/utility
  aeneaous      = "aeneaous (absorption)",
  prismatic     = "prismatic (auto-barrier <25% HP)",
  icosagon      = "icosagon (20% crit boost)",
  crucious      = "crucious (crit multiplier)",
  rufescent     = "rufescent (revenge dmg boost)",
  -- Regen/resource
  torpous       = "torpous (2x end/wp regen sleep)",
  niveous       = "niveous (5% dmg->EP)",
  serendipitous = "serendipitous (5% dmg->WP)",
  -- Storage/utility
  cupreous      = "cupreous (20 item container)",
  dodecahedron  = "dodecahedron (20 items + stasis)",
  euphonious    = "euphonious (discuss denizens)",
}

--------------------------------------------------------------------------------
-- CONFIGURATION (persisted)
--------------------------------------------------------------------------------

ataxia.armour.config = ataxia.armour.config or {
  autoSwap = false,
  bashProfile = nil,
  pvpProfile = nil,
  morphParagonId = "paragon424404",
  currentArmourType = nil,
  lastMorphTime = 0,
  morphCooldown = 600, -- 10 minutes
  profiles = {},
  paragons = {},       -- auto-detected: {["paragon123456"] = "a crucious paragon"}
}

--------------------------------------------------------------------------------
-- RUNTIME STATE (not persisted)
--------------------------------------------------------------------------------

ataxia.armour.state = ataxia.armour.state or {
  swapping = false,
  swapStartTime = 0,    -- os.time() when the current swap began (for stuck-flag recovery)
  currentSlots = {nil, nil, nil},
  -- The event handler ids are NOT here (v4.7.665): this table is saved with `ataxia`, and a saved id named
  -- a handler of an older session. They live on ataxiaTemp.armourEventHandlers (registerEvents).
  scanning = false,     -- true during ii paragon scan
  probing = false,      -- true while a probe WE sent is being read
  probeSlotIndex = 0,   -- tracks which embrasure line we're on
  -- v4.7.323 (all set by `refresh` / the probe): probeBuf (the snapshot being read),
  -- embrasures (the armour's capacity), inventory (ids `ii paragon` just listed), refreshToken,
  -- refreshCb.
}

--------------------------------------------------------------------------------
-- ECHO
--------------------------------------------------------------------------------

function ataxia.armour.echo(text)
  cecho("\n<dark_orchid>[<light_slate_blue>Armour<dark_orchid>]<lavender>: <plum>" .. text)
end

--------------------------------------------------------------------------------
-- PERSISTENCE (self-contained, like gearAudit)
--------------------------------------------------------------------------------

-- True when `armourconfig` holds the player's own profiles: it was there at load, or a change was saved since. False when the
-- file was missing and the defaults were just seeded: then the copy in the main settings file is the better one.
local ownFile = false

function ataxia.armour.save()
  ownFile = true
  local sep = package.config:sub(1, 1)
  local filepath = getMudletHomeDir() .. sep .. "armourconfig"
  table.save(filepath, ataxia.armour.config)

  _ataxia_backup = _ataxia_backup or {}
  _ataxia_backup.armourconfig = {}
  table.load(filepath, _ataxia_backup.armourconfig)
end

function ataxia.armour.load()
  local sep = package.config:sub(1, 1)
  local filepath = getMudletHomeDir() .. sep .. "armourconfig"
  if io.exists(filepath) then
    local loaded = {}
    table.load(filepath, loaded)
    -- Merge into existing config (preserves defaults for new fields)
    for k, v in pairs(loaded) do
      ataxia.armour.config[k] = v
    end
    ownFile = next(loaded) ~= nil
  elseif _ataxia_backup and _ataxia_backup.armourconfig then
    for k, v in pairs(_ataxia_backup.armourconfig) do
      ataxia.armour.config[k] = v
    end
    ownFile = next(_ataxia_backup.armourconfig) ~= nil
  end
end

-- The settings loader calls this after it merged the main file over `ataxia` (ataxia/001). `armourconfig` is written at each
-- change, the copy in the main file only at a save: after a crash that copy is the older one, so our own file wins. Without
-- our own file the merged copy stays, and is written to it: the next start would read the seeded defaults from it.
function ataxia.armour.afterSettingsLoad()
  if ownFile then ataxia.armour.load() else ataxia.armour.save() end
end

--------------------------------------------------------------------------------
-- DEFAULT PROFILES (seeded on first load)
--------------------------------------------------------------------------------

function ataxia.armour.seedDefaults()
  if next(ataxia.armour.config.profiles) then return end

  -- Slots are paragon TYPE NAMES (v4.7.323), so the defaults work for any character that owns
  -- the paragons: the swap inserts the id `ii paragon` shows for a paragon of that type (v4.7.326 --
  -- the bare word is refused for two-word paragons). They used to be one character's item ids,
  -- which named nothing on anyone else's account.
  ataxia.armour.config.profiles = {
    bash = {
      slots = {"icosagon", "serendipitous", "crucious"},
      traits = {"quick-witted", "fully fit", "marksman", "lucky",
                "master contemplator", "decorated", "brilliance", "in service"},
      armourType = nil,
    },
    magepve = {
      slots = {"icosagon", "serendipitous", "crucious"},
      traits = {"quick-witted", "fully fit", "marksman", "lucky",
                "master contemplator", "decorated", "brilliance", "in service"},
      armourType = nil,
    },
    serppve = {
      slots = {"icosagon", "metalliferous", "crucious"},
      traits = {},
      armourType = nil,
    },
    stickpve = {
      slots = {"icosagon", "aeneaous", "crucious"},
      traits = {"nimble", "fully fit", "marksman", "lucky",
                "master contemplator", "decorated", "improved physique", "in service"},
      armourType = nil,
    },
    pariahpve = {
      slots = {"icosagon", "metalliferous", "crucious"},
      traits = {"nimble", "fully fit", "marksman", "lucky",
                "master contemplator", "decorated", "brilliance", "in service"},
      armourType = nil,
    },
    bmpve = {
      slots = {},
      traits = {"nimble", "fully fit", "marksman", "lucky",
                "master contemplator", "decorated", "health inspector", "in service"},
      armourType = nil,
    },
    pvp = {
      slots = {"metalliferous", "deltahedral", "aeneaous"},
      traits = {"quick-witted", "fully fit", "marksman", "health inspector",
                "master contemplator", "decorated", "brilliance", "in service"},
      armourType = nil,
    },
    stickpvp = {
      slots = {"metalliferous", "crucious", "aeneaous"},
      traits = {"nimble", "fully fit", "marksman", "health inspector",
                "master contemplator", "decorated", "improved physique", "in service"},
      armourType = nil,
    },
  }

  -- No seeded id registry any more (v4.7.323): it held one character's ids. `armour scan`, and
  -- every swap's refresh, register what this character actually owns.

  ataxia.armour.config.bashProfile = "bash"
  ataxia.armour.config.pvpProfile = "pvp"
  ataxia.armour.save()
  ownFile = false
  ataxia.armour.echo("Seeded default profiles: bash, pvp, stickpvp, magepve, serppve, stickpve, pariahpve, bmpve")
end

--------------------------------------------------------------------------------
-- PARAGON NAME LOOKUP
--------------------------------------------------------------------------------

-- v4.7.205: Achaea now accepts paragons BY NAME -- "INSERT CRUCIOUS INTO FULLPLATE" works
-- without knowing the ID. (v4.7.326: only where the TYPE word is the item's keyword -- "insert
-- icosagon" and "insert metalliferous" are refused, so inserts use ids; see planSwap.) So a profile slot may now hold either a registered id
-- (`paragon514466`) or a bare type keyword (`crucious`), and every reader has to cope with
-- both. Resolution order: a registered id wins (it is proven to exist on this character),
-- then a known type keyword, then the raw string.
function ataxia.armour.paragonName(ref)
  if not ref then return "(empty)" end
  local known = ataxia.armour.config.paragons[ref]
  if known then return known end
  local t = ataxia.armour.PARAGON_TYPES and ataxia.armour.PARAGON_TYPES[tostring(ref):lower()]
  if t then return t end
  return ref
end

-- The canonical TYPE keyword behind any reference: an id, a bare name, or a display string
-- all collapse to e.g. "metalliferous".
--
-- This is what "the same paragon" means for slotting purposes, and comparing display STRINGS
-- instead is what let v4.7.211's first cut still double-slot: a registered id resolves to
-- whatever `resolveParagonName` stored ("metalliferous (7.5% resist)") while the bare name
-- resolves through PARAGON_TYPES ("metalliferous (7.5% shifting resist)"). Two spellings of
-- one physical object, so a string compare says they are different and the armour ends up
-- naming it twice.
--
-- Collapsing by TYPE also handles the case of owning two paragons of the same type: slotting
-- the second buys nothing, so treating them as one is the answer we want anyway.
function ataxia.armour.paragonKey(ref)
  if not ref then return nil end
  local nm = tostring(ataxia.armour.paragonName(ref) or ref):lower()
  for keyword in pairs(ataxia.armour.PARAGON_TYPES or {}) do
    if nm:find(keyword, 1, true) then return keyword end
  end
  return nm
end

-- Is this reference a bare paragon TYPE keyword rather than an id? Ids are `paragonNNNN`.
function ataxia.armour.isParagonTypeName(ref)
  if type(ref) ~= "string" then return false end
  return ataxia.armour.PARAGON_TYPES ~= nil
    and ataxia.armour.PARAGON_TYPES[ref:lower()] ~= nil
end

function ataxia.armour.resolveParagonName(rawName)
  -- Try to match a keyword from PARAGON_TYPES in the raw game name
  if not rawName then return nil end
  local lower = rawName:lower()
  for keyword, displayName in pairs(ataxia.armour.PARAGON_TYPES) do
    if lower:find(keyword, 1, true) then
      return displayName
    end
  end
  return rawName  -- fallback to raw name if no match
end

function ataxia.armour.registerParagon(id, name, effect)
  if not id or not name then return end
  ataxia.armour.config.paragons[id] = ataxia.armour.resolveParagonName(name)
  -- The game's own wording from `probe armour` ("critical level increase chance"), kept beside
  -- our short display name (v4.7.323).
  if type(effect) == "string" and effect ~= "" then
    ataxia.armour.config.paragonEffects = ataxia.armour.config.paragonEffects or {}
    ataxia.armour.config.paragonEffects[id] = effect
  end
  ataxia.armour.save()
end

--------------------------------------------------------------------------------
-- MORPH LOGIC
--------------------------------------------------------------------------------

function ataxia.armour.canMorph()
  local elapsed = os.time() - (ataxia.armour.config.lastMorphTime or 0)
  return elapsed >= (ataxia.armour.config.morphCooldown or 600)
end

function ataxia.armour.morphCooldownRemaining()
  local elapsed = os.time() - (ataxia.armour.config.lastMorphTime or 0)
  local remaining = (ataxia.armour.config.morphCooldown or 600) - elapsed
  return math.max(0, remaining)
end

function ataxia.armour.getArmourTypeForClass()
  if not gmcp or not gmcp.Char or not gmcp.Char.Status then return nil end
  local class = gmcp.Char.Status.class
  return ataxia.armour.classArmourType[class]
end

function ataxia.armour.resolveArmourType(profileArmourType)
  if not profileArmourType then return nil end
  if profileArmourType == "auto" then
    return ataxia.armour.getArmourTypeForClass()
  end
  return profileArmourType
end

-- THE MORPH IN THREE COMMANDS (v4.7.759; Gemini review of 759, checked at OURS logs). The game refuses a morph of worn
-- armour ("Please remove your armour before attempting to morph it.", kb/raw/logs/ours/2026-11-07_164635_Saibel.log:99)
-- and leaves the morphed suit unworn until WEAR (2026-11-19_131350_Pharaus.log:5875-5876). So: remove, morph, wear.
-- Every morph we send goes through here (A.morph, swap, Forgeweaver).
function ataxia.armour.morphSend(armourType)
  send("remove armour", false)
  send("morpharmour armour into " .. armourType, false)
  send("wear armour", false)
end

function ataxia.armour.morph(armourType)
  if not armourType then
    ataxia.armour.echo("No armour type specified.")
    return
  end

  if armourType == "auto" then
    armourType = ataxia.armour.getArmourTypeForClass()
    if not armourType then
      ataxia.armour.echo("Could not determine armour type for current class.")
      return
    end
  end

  if ataxia.armour.config.currentArmourType == armourType then
    ataxia.armour.echo("Armour is already " .. armourType .. ".")
    return
  end

  if not ataxia.armour.canMorph() then
    local remaining = ataxia.armour.morphCooldownRemaining()
    local mins = math.floor(remaining / 60)
    local secs = remaining % 60
    ataxia.armour.echo("Morph on cooldown. " .. mins .. "m " .. secs .. "s remaining.")
    return
  end

  ataxia.armour.morphSend(armourType)
  ataxia.armour.config.lastMorphTime = os.time()
  ataxia.armour.config.currentArmourType = armourType
  ataxia.armour.save()
  ataxia.armour.echo("Morphing armour to " .. armourType .. ".")
end

--------------------------------------------------------------------------------
-- SWAP EXECUTION
--------------------------------------------------------------------------------

--------------------------------------------------------------------------------
-- PROBE THE ARMOUR -- WHAT IS ACTUALLY IN IT (v4.7.323, user-directed)
--------------------------------------------------------------------------------
-- User: "we should be probing the armour to see what paragons we have and what we need when we
-- do armour pvp for example." A swap used to trust `state.currentSlots`, which is runtime-only:
-- on a fresh session it knew NOTHING and pried and re-inserted all three embrasures, and after
-- anything that changed the armour outside this module it acted on a stale belief. It also had
-- no idea what we OWN: `ii paragon` lists the inventory only, so a paragon sitting in an
-- embrasure was invisible to the registry, and a profile asking for a paragon we do not have
-- pried the old one out and left the embrasure EMPTY (the v4.7.211 failure mode).
--
-- Now every swap asks the game first -- `ii paragon` (what we could insert) and `probe armour`
-- (what is in it) -- plans from those answers, and probes again afterwards to verify.
--
-- The probe prints, in one burst:
--   This armour has 3 embrasures.
--   The following paragons have been inserted:
--   1: an auspicious icosagon paragon (paragon361796)     critical level increase chance
--   2: a nacreous deltahedral paragon (paragon424404)     morphing (level 3)
--   3: a crucious paragon (paragon514466)     critical level gambling
-- and an empty embrasure prints as "3: Empty." (live log, v4.7.211). The header opens a SNAPSHOT;
-- the slot lines fill it; it commits PROBE_SETTLE later, so an embrasure the probe did not list
-- is EMPTY rather than whatever we believed before. Pry and insert answer at once too (the same
-- log: six lines back to back), which is what makes the verification probe safe to schedule.
--
-- Only probes WE sent are read (`state.probing`): a PROBE of some other armour in the inventory
-- would otherwise overwrite the state of the one we wear.
local PROBE_SETTLE = 0.5  -- the burst is one packet; commit shortly after its header
local PROBE_TIMEOUT = 3   -- no header by then: the probe was refused or lost
local VERIFY_DELAY = 1.5  -- after the pry/insert burst, probe again to confirm

function ataxia.armour.onProbeHeader(n)
  local st = ataxia.armour.state
  if not st.probing then return end
  st.probeBuf = { embrasures = tonumber(n), slots = {} }
  tempTimer(PROBE_SETTLE, function() ataxia.armour.commitProbe() end)
end

-- One embrasure line, classified here rather than in the trigger (a guard inside a trigger is a
-- guard the suite cannot see).
function ataxia.armour.onProbeLine(ln)
  local st = ataxia.armour.state
  if not st.probing or type(ln) ~= "string" then return end
  local n, name, id, effect = ln:match("^(%d+): (.-) %((paragon%d+)%)%s*(.-)%s*$")
  if not n then n = ln:match("^(%d+): Empty%.?%s*$") end
  n = tonumber(n)
  if not n or n < 1 or n > 3 then return end
  if not st.probeBuf then
    -- Slot lines with no header: still a snapshot, just without a capacity.
    st.probeBuf = { slots = {} }
    tempTimer(PROBE_SETTLE, function() ataxia.armour.commitProbe() end)
  end
  if id then
    st.probeBuf.slots[n] = id
    -- An inserted paragon is not in the inventory, so `ii paragon` never registers it.
    ataxia.armour.registerParagon(id, name, effect)
  end
end

function ataxia.armour.commitProbe()
  local st = ataxia.armour.state
  local buf = st.probeBuf
  if not buf then return end
  st.probeBuf = nil
  st.currentSlots = { buf.slots[1], buf.slots[2], buf.slots[3] }
  st.slotsKnown = true
  if buf.embrasures then st.embrasures = buf.embrasures end
  ataxia.armour.finishRefresh(true)
end

-- `ii paragon` rows ("    paragon514466           a crucious paragon") while a refresh is running.
function ataxia.armour.onInventoryParagon(id, name)
  local st = ataxia.armour.state
  if not st.scanning or not id or not name then return end
  ataxia.armour.registerParagon(id, (name:gsub("^%s+", ""):gsub("%s+$", "")))
  if st.inventory then st.inventory[id] = true end
end

-- Ask the game what we have: `ii paragon` (inventory, skipped with withInventory == false) and
-- `probe armour`. `cb(ok)` runs once, when the probe commits or times out.
function ataxia.armour.refresh(cb, withInventory)
  local st = ataxia.armour.state
  st.refreshToken = (st.refreshToken or 0) + 1
  local token = st.refreshToken
  st.refreshCb = cb
  st.probeBuf = nil
  st.probing = true
  if withInventory ~= false then
    st.inventory = {}
    st.scanning = true
    send("ii paragon")
  end
  send("probe armour")
  tempTimer(PROBE_TIMEOUT, function()
    if st.refreshToken == token and st.probing then ataxia.armour.finishRefresh(false) end
  end)
end

function ataxia.armour.finishRefresh(ok)
  local st = ataxia.armour.state
  st.probing = false
  st.scanning = false
  local cb = st.refreshCb
  st.refreshCb = nil
  if cb then cb(ok) end
end

-- A registered id of this paragon TYPE (from `ii paragon` or a probe), lowest NUMBER first so the
-- choice is stable ("paragon99" before "paragon100"). `busy` is a set of ids to pass over -- the ones
-- still sitting in an embrasure this swap keeps, which cannot be inserted anywhere else. nil when we
-- have registered none that is free.
function ataxia.armour.idForType(k, busy)
  if not k then return nil end
  local ids = {}
  for id in pairs(ataxia.armour.config.paragons or {}) do
    local s = tostring(id)
    if s:match("^paragon%d+$") and not (busy and busy[s]) and ataxia.armour.paragonKey(s) == k then
      ids[#ids + 1] = s
    end
  end
  table.sort(ids, function(a, b) return tonumber(a:match("%d+")) < tonumber(b:match("%d+")) end)
  return ids[1]
end

-- WHAT A SWAP WILL DO, AS DATA (v4.7.323). Pure, so the suite tests the real decision -- the
-- v4.7.212 tests had to copy this logic into the test file, and a copy cannot catch a regression.
--
--   slots      the profile's three wants (ids or bare type names; "" or nil = leave empty)
--   cur        what the armour holds, by slot
--   known      whether `cur` is ground truth (a probe or a swap told us)
--   inventory  set of paragon ids `ii paragon` just showed, or nil when we did not ask
--   capacity   the armour's embrasure count, or nil when unknown
--
-- Rules, in order:
--   * Unknown contents: every wanted slot is pried and inserted (the old behaviour) -- skipping on
--     an assumption would leave the wrong paragon in place silently.
--   * A slot whose paragon already matches (by TYPE, `paragonKey`) is left alone.
--   * A want we cannot supply -- not in the inventory and not coming out of another embrasure
--     this swap -- is MISSING: that embrasure is not touched at all, so it keeps its paragon
--     instead of being emptied. Resolved to a fixed point, because keeping one slot can take away
--     the paragon another slot was counting on.
--   * A profile is a list of TYPES: any paragon of that type we hold will do. But the INSERT
--     names an ID (v4.7.326, from a live failure). v4.7.323 sent the type word -- "insert icosagon
--     into armour embrasure 1" -- and the game refused it ("That is not a valid paragon.") for "an
--     auspicious icosagon paragon" and "a resonate metalliferous paragon" while both sat in the
--     inventory: the type word is the item's keyword only when the name IS one word ("a crucious
--     paragon", v4.7.205's example). The swap had already pried, so the embrasures were left
--     EMPTY. The id `ii paragon` lists always works, so the insert uses the id of the paragon of
--     that type we actually HOLD; with no inventory answer, the profile's own id, else a
--     registered id of that type, and only as a last resort the bare word.
--   * Every pry goes out before every insert, so a paragon can move between embrasures.
--   * Slots past the armour's embrasure count are skipped and reported.
function ataxia.armour.planSwap(slots, cur, known, inventory, capacity)
  slots, cur = slots or {}, cur or {}
  local key = ataxia.armour.paragonKey
  local function insertRef(want, pick, busy)
    if pick then return pick end
    if not ataxia.armour.isParagonTypeName(want) then return want end -- an id, or unrecognised
    return ataxia.armour.idForType(key(want), busy) or want
  end
  local rows = {}
  for i = 1, 3 do
    local want = slots[i]
    if want == "" then want = nil end
    local have = known and cur[i] or nil
    local row = { slot = i, want = want, have = have, known = known }
    if capacity and i > capacity then
      row.action = want and "noslot" or "none"
    elseif known and want and have and key(want) == key(have) then
      row.action = "keep"
    elseif known and not want and not have then
      row.action = "none"
    elseif not want then
      row.action = "clear"
    else
      row.action = "change"
    end
    rows[i] = row
  end

  if known and inventory then
    for _ = 1, 4 do -- each unsettled pass removes a slot; the 4th always settles
      -- What can be inserted: the inventory, plus whatever the slots still changing will release.
      local pool = {}
      local function add(id)
        local k = key(id)
        if k then pool[k] = pool[k] or {}; table.insert(pool[k], id) end
      end
      local ids = {}
      for id in pairs(inventory) do ids[#ids + 1] = id end
      table.sort(ids) -- a substitute is chosen the same way every time
      for _, id in ipairs(ids) do add(id) end
      for i = 1, 3 do
        local r = rows[i]
        if (r.action == "change" or r.action == "clear") and r.have then add(r.have) end
      end
      local settled = true
      for i = 1, 3 do
        local r = rows[i]
        if r.action == "change" then
          local list = pool[key(r.want)]
          local pick
          if list then
            for j, id in ipairs(list) do
              if id == r.want then pick = table.remove(list, j); break end
            end
            if not pick and #list > 0 then pick = table.remove(list, 1) end
          end
          if pick then
            r.insert = insertRef(r.want, pick)
          else
            r.action, r.insert = "missing", nil
            settled = false
          end
        end
      end
      if settled then break end
      -- A slot just turned MISSING keeps its paragon, so re-plan the rest without it.
      for i = 1, 3 do if rows[i].action == "change" then rows[i].insert = nil end end
    end
  else
    -- No inventory answer: a paragon still sitting in an embrasure we keep is not ours to insert.
    local busy = {}
    for i = 1, 3 do
      local r = rows[i]
      if r.have and not (r.action == "change" or r.action == "clear") then busy[tostring(r.have)] = true end
    end
    for i = 1, 3 do if rows[i].action == "change" then rows[i].insert = insertRef(rows[i].want, nil, busy) end end
  end

  local pries, inserts, missing, after = {}, {}, {}, {}
  for i = 1, 3 do
    local r = rows[i]
    if r.action == "change" or r.action == "clear" then
      if (not known) or r.have then table.insert(pries, "pry armour embrasure " .. i) end
      if r.insert then table.insert(inserts, "insert " .. r.insert .. " into armour embrasure " .. i) end
      after[i] = r.insert
    else
      after[i] = known and cur[i] or nil
      if r.action == "missing" then table.insert(missing, i) end
    end
  end
  local cmds = {}
  for _, c in ipairs(pries) do cmds[#cmds + 1] = c end
  for _, c in ipairs(inserts) do cmds[#cmds + 1] = c end
  return { cmds = cmds, rows = rows, missing = missing, after = after }
end

-- One line per embrasure: what is there, what the profile wants, and what happens.
function ataxia.armour.planReport(profileName, plan, dryRun)
  local nm = ataxia.armour.paragonName
  ataxia.armour.echo((dryRun and "Profile " or "Swapping to ") .. "'<white>" .. profileName
    .. "<plum>'" .. (dryRun and " against what the armour holds:" or ":"))
  for i = 1, 3 do
    local r = plan.rows[i]
    local line
    if r.action == "keep" then
      line = "<green>" .. nm(r.have) .. " <grey>(already in)"
    elseif r.action == "none" then
      line = "<grey>(empty, stays empty)"
    elseif r.action == "clear" then
      line = "<yellow>" .. nm(r.have) .. " <grey>-> (empty)"
    elseif r.action == "change" then
      line = "<yellow>" .. (r.have and nm(r.have) or (r.known and "(empty)" or "(unknown)"))
        .. " <grey>-> <white>" .. nm(r.insert)
    elseif r.action == "missing" then
      line = "<red>NEED " .. nm(r.want) .. "<grey> -- not in your inventory; "
        .. (r.have and ("keeping " .. nm(r.have)) or "leaving it empty")
    elseif r.action == "noslot" then
      line = "<red>no embrasure " .. i .. "<grey> -- this armour has " .. tostring(ataxia.armour.state.embrasures)
        .. "; " .. nm(r.want) .. " cannot go in"
    end
    ataxia.armour.echo("  " .. i .. ": " .. line)
  end
end

-- After the burst, probe again: the game's own answer is the only proof the swap took.
function ataxia.armour.verifySwap(profileName, expected)
  ataxia.armour.refresh(function(ok)
    if not ok then
      return ataxia.armour.echo("<yellow>Could not verify '" .. profileName .. "' -- the probe got no answer.")
    end
    local cur = ataxia.armour.state.currentSlots or {}
    local key = ataxia.armour.paragonKey
    local wrong = {}
    for i = 1, 3 do
      if key(cur[i]) ~= key(expected[i]) then
        wrong[#wrong + 1] = i .. ": has " .. ataxia.armour.paragonName(cur[i])
          .. ", expected " .. ataxia.armour.paragonName(expected[i])
      end
    end
    if #wrong == 0 then
      ataxia.armour.echo("<green>Verified<plum> '" .. profileName .. "' -- the probe matches.")
    else
      ataxia.armour.echo("<red>Swap did not fully take<plum> -- " .. table.concat(wrong, "; ") .. ".")
    end
  end, false)
end

-- `armour probe [profile]`: what is in the armour, and -- given a profile -- what it would take.
function ataxia.armour.inspect(profileName)
  local profile = profileName and profileName ~= "" and ataxia.armour.config.profiles[profileName:lower()]
  if profileName and profileName ~= "" and not profile then
    return ataxia.armour.echo("Profile '" .. profileName .. "' not found.")
  end
  ataxia.armour.refresh(function(ok)
    local st = ataxia.armour.state
    if not ok then return ataxia.armour.echo("<yellow>No answer from the probe -- are you wearing the armour?") end
    ataxia.armour.echo("Armour: <white>" .. tostring(st.embrasures or "?") .. "<plum> embrasure(s).")
    for i = 1, (st.embrasures or 3) do
      local id = st.currentSlots[i]
      local eff = id and ataxia.armour.config.paragonEffects and ataxia.armour.config.paragonEffects[id]
      ataxia.armour.echo("  " .. i .. ": " .. (id and ("<white>" .. ataxia.armour.paragonName(id)
        .. (eff and (" <grey>-- " .. eff) or "")) or "<grey>(empty)"))
    end
    local spare = {}
    for id in pairs(st.inventory or {}) do spare[#spare + 1] = ataxia.armour.paragonName(id) end
    table.sort(spare)
    ataxia.armour.echo("In your inventory: " .. (#spare > 0 and ("<white>" .. table.concat(spare, "<plum>, <white>")) or "<grey>(none)"))
    if profile then
      ataxia.armour.planReport(profileName:lower(), ataxia.armour.planSwap(profile.slots, st.currentSlots,
        st.slotsKnown == true, st.inventory, st.embrasures), true)
    end
  end)
end

-- Max seconds a swap may hold the `swapping` guard before it is treated as
-- stuck. Comfortably above the 2s insert timer + command round-trip; os.time()
-- has 1s granularity so a 5s window is safe.
local SWAP_TIMEOUT = 5

-- THE TRAITS OF A SEEDED PROFILE ARE LEVITICUS'S CHOICE (2026-12-24). A TRAIT SELECT ... CONFIRM fills a free trait slot for good, and
-- the Borrowed Power boon swaps by itself: a player with a free slot got eight traits that he never chose. So a list that is one of
-- the seeded ones, and that the player did not write himself (`armour set <n> traits`), is not sent for him. It is asked at the swap,
-- not at the seeding: the seeding runs before the first login, when nobody knows the character, and old saves hold the lists too.
local AUTHOR_TRAITS = {
  "quick-witted,fully fit,marksman,lucky,master contemplator,decorated,brilliance,in service",
  "nimble,fully fit,marksman,lucky,master contemplator,decorated,improved physique,in service",
  "nimble,fully fit,marksman,lucky,master contemplator,decorated,brilliance,in service",
  "nimble,fully fit,marksman,lucky,master contemplator,decorated,health inspector,in service",
  "quick-witted,fully fit,marksman,health inspector,master contemplator,decorated,brilliance,in service",
  "nimble,fully fit,marksman,health inspector,master contemplator,decorated,improved physique,in service",
}
function ataxia.armour.authorTraits(profile)
  if type(profile) ~= "table" or type(profile.traits) ~= "table" or profile.traitsSet then return false end
  if ataxia_isMaintainer and ataxia_isMaintainer() then return false end
  local list = table.concat(profile.traits, ",")
  for _, seeded in ipairs(AUTHOR_TRAITS) do if list == seeded then return true end end
  return false
end

function ataxia.armour.swap(profileName)
  local profile = ataxia.armour.config.profiles[profileName]
  if not profile then
    ataxia.armour.echo("Profile '" .. profileName .. "' not found.")
    return
  end

  if ataxia.armour.state.swapping then
    if os.time() - (ataxia.armour.state.swapStartTime or 0) >= SWAP_TIMEOUT then
      -- Stale flag from an interrupted prior swap — recover instead of blocking.
      ataxia.armour.state.swapping = false
    else
      ataxia.armour.echo("Already swapping. Please wait.")
      return
    end
  end

  -- A swap asked for here (by hand, by the basher) replaces a pvp swap still waiting (review 2 of v4.7.665);
  -- the due swap's own call clears the due state first, so it does not cancel itself.
  if ataxiaTemp and ataxiaTemp.armourPvpDue and ataxia.armour.pvpDueCancel then
    ataxia.armour.pvpDueCancel("a swap to '" .. tostring(profileName) .. "' was asked")
  end
  ataxia.armour.state.swapping = true
  ataxia.armour.state.swapProfile = profileName -- the deferred pvp swap reads it (pvpWait, v4.7.665)
  ataxia.armour.state.swapStartTime = os.time()
  local sp = ataxia.settings and ataxia.settings.separator or "::"

  -- 1. Send traits immediately (no balance cost). Not within 15 minutes of the game's "You have no free trait
  -- slots." (trigger 812, misc_scripts/031): each select is refused, 8 refusals for one swap (v4.7.665).
  local traitsSent = false
  if ataxia.armour.authorTraits(profile) then
    ataxia.armour.echo("<grey>Traits not sent: those of '" .. tostring(profileName) .. "' are the choice of the package's author."
      .. " Yours: <white>traits plan<grey>.")
  elseif profile.traits and #profile.traits > 0 and ataxia_traitSlotsFull and ataxia_traitSlotsFull() then
    ataxia.armour.echo("<grey>Traits not sent: the game said 'You have no free trait slots.' in the last 15 minutes"
      .. " (<white>traits<grey> reads them again and lets the swap try now).")
  elseif traitPlans and traitPlans.owns and traitPlans.owns() then
    -- Every major slot is filled, so each select would be refused: the trait plans own them (misc_scripts/060, `traits plan`).
  elseif profile.traits and #profile.traits > 0 then
    local traitCmds = {}
    for _, trait in ipairs(profile.traits) do
      table.insert(traitCmds, "trait select " .. trait .. " confirm")
    end
    send(table.concat(traitCmds, ";"))
    traitsSent = true
  end

  -- 2. Handle morphing if needed
  local targetArmourType = ataxia.armour.resolveArmourType(profile.armourType)
  if targetArmourType and targetArmourType ~= ataxia.armour.config.currentArmourType then
    if ataxia.armour.canMorph() then
      ataxia.armour.morphSend(targetArmourType)
      ataxia.armour.config.lastMorphTime = os.time()
      ataxia.armour.config.currentArmourType = targetArmourType
    else
      local remaining = ataxia.armour.morphCooldownRemaining()
      local mins = math.floor(remaining / 60)
      local secs = remaining % 60
      ataxia.armour.echo("<yellow>Morph on cooldown (" .. mins .. "m " .. secs .. "s). Skipping morph.")
    end
  end

  -- 3. Pry + insert, planned from what the game says is in the armour (v4.7.323). This used to
  -- act on `state.currentSlots` alone -- runtime-only, so on a fresh session every swap pried and
  -- re-inserted all three blind (v4.7.212's diff only ever worked after a swap or `armour scan`).
  if profile.slots and #profile.slots > 0 then
    -- Watchdog: force-clear the guard if the plan never runs (e.g. an error inside its
    -- callback). Keyed on swapStartTime so a later legitimate swap is never cancelled by an
    -- earlier swap's watchdog.
    local startedAt = ataxia.armour.state.swapStartTime
    tempTimer(SWAP_TIMEOUT, function()
      if ataxia.armour.state.swapping and ataxia.armour.state.swapStartTime == startedAt then
        ataxia.armour.state.swapping = false
        ataxia.armour.echo("<yellow>Swap watchdog cleared a stuck swap flag.")
      end
    end)

    -- Ask first, then plan. The plan waits for BOTH the answer and the old 2s settle (traits and
    -- the morph go out first); the refresh times out on its own, so this cannot wait forever.
    local waited, answered, freshOk, planned = false, false, false, false
    local function go()
      if planned or not (waited and answered) then return end
      planned = true
      local st = ataxia.armour.state
      -- No answer, no pries (v4.7.326 review). A pry goes out BEFORE its insert, so a swap planned
      -- blind -- from an old probe, with ids that may since have moved or been sold -- is exactly
      -- how v4.7.323 left embrasures EMPTY. Better to change nothing and say so.
      if not freshOk then
        st.swapping = false
        return ataxia.armour.echo("<yellow>No answer from the armour probe -- not swapping paragons"
          .. (traitsSent and " (traits sent)" or "") .. ". Are you wearing it? Try again, or <white>armour probe<yellow>.")
      end
      local plan = ataxia.armour.planSwap(profile.slots, st.currentSlots, st.slotsKnown == true,
        st.inventory, st.embrasures)
      ataxia.armour.planReport(profileName, plan)
      if #plan.cmds > 0 then
        send(table.concat(plan.cmds, ";"))
      else
        ataxia.armour.echo("<grey>Paragons already correct -- nothing to swap.")
      end
      st.currentSlots = plan.after
      st.slotsKnown = true
      st.swapping = false
      ataxia.armour.save()
      if #plan.cmds > 0 then
        tempTimer(VERIFY_DELAY, function() ataxia.armour.verifySwap(profileName, plan.after) end)
      end
    end
    ataxia.armour.refresh(function(ok) answered, freshOk = true, ok; go() end)
    tempTimer(2, function() waited = true; go() end)
  else
    ataxia.armour.state.swapping = false
    ataxia.armour.echo("Profile '<white>" .. profileName .. "<plum>' has no paragon slots." .. (traitsSent and " Traits sent." or ""))
  end
end

--------------------------------------------------------------------------------
-- FORGEWEAVER: FULL PLATE BEFORE THE DESCENT (2026-12-19)
--------------------------------------------------------------------------------
-- The maintainer, 2026-12-19: "When we pick forgeweaver, we need to identify what we are wearing, put in the
-- correct paragon to switch armour to fullplate and do it before we go D into the wade. We can only go it
-- after they say GO as that is when the boon takes effect." Lines: kb/raw/live/2026-12-19_forgeweaver_morph_fullplate.txt.
-- Design and the commands in order: .claude/projects/armour/README.md, "Forgeweaver".
--
-- Flow (each step waits for the game's answer; each wait has FW_STEP_TIMEOUT, then it releases with a reason):
--   claim confirmed (mnemosyne/004 onBoonClaimConfirmed) -> forgeweaverClaimed: due, on ataxiaTemp (session, not saved)
--   GO!             (mnemosyne/004 onGo)                  -> forgeweaverOnGo: `ii armour`, read the worn row
--   not full plate  -> refresh (ii paragon + probe armour) -> a morphing paragon in an embrasure? else INSERT it
--                      (a free embrasure) or PRY one first (forgeweaverPry; default 2: the maintainer pried
--                      embrasure 2 by hand on 2026-12-19) -> probe again -> `morpharmour armour into fullplate`
--   "You are now wearing a shimmering suit of full plate armour." -> done.
-- The explorer is held (forgeweaverHold, asked by mnemosyne/008 M._engageHold) from the claim until the change is
-- over, so it does not go D before the plate is on. The hold ends by itself after FW_HOLD_MAX seconds.
-- UNVERIFIED: whether PRY, INSERT and MORPHARMOUR need balance (the swap above sends pry and insert in one burst
-- and the 2026-12-19 capture shows the morph answering at once); and the game's refusal line for a morph on cooldown.
-- Out of scope: the bash/pvp profile swap (onBasherDisabled and the others) puts its own paragons back later.
local FW_STEP_TIMEOUT = 15
local FW_HOLD_MAX = 60
local FW_PRY_DEFAULT = 2
local FW_MORPH_KEYS = { tetrahedral = true, octahedral = true, deltahedral = true }
local FW_WHY = "Forgeweaver: changing to full plate"

local function fwState()
  ataxiaTemp = ataxiaTemp or {}
  return ataxiaTemp.forgeweaverPlate
end

local function fwIsMorph(id)
  if not id then return false end
  local cfg = ataxia.armour.config
  if FW_MORPH_KEYS[ataxia.armour.paragonKey(id) or ""] then return true end
  local eff = cfg.paragonEffects and cfg.paragonEffects[id]
  return type(eff) == "string" and eff:lower():find("morphing", 1, true) ~= nil
end

-- A new run or the way out: forget the claim and stop any change in flight (state and trigger).
function ataxia.armour.forgeweaverReset(why)
  local cur = fwState()
  if not cur then return end
  if cur.trig then pcall(killTrigger, cur.trig) end
  cur.token = (cur.token or 0) + 1 -- every timer of the change ignores itself from now on
  ataxiaTemp.forgeweaverPlate = nil
  if cur.busy or cur.due then
    ataxia.armour.echo("<grey>Forgeweaver change dropped (" .. tostring(why or "reset") .. ").")
  end
end

-- Done, failed or timed out: stop listening, let the explorer go on, and say why. Once for each run, success or not.
local function fwRelease(cur, ok, reason)
  if ataxiaTemp.forgeweaverPlate ~= cur then return end
  if cur.trig then pcall(killTrigger, cur.trig); cur.trig = nil end
  cur.token = (cur.token or 0) + 1
  cur.busy, cur.due, cur.done = false, false, true
  if not ok and cur.morphSent then send("wear armour", false) end -- the change sent REMOVE: never leave the armour off
  if ok then
    ataxia.armour.echo("<green>Forgeweaver<plum>: " .. reason)
  else
    ataxia.armour.echo("<yellow>Forgeweaver: not changed to full plate<plum> -- " .. reason
      .. ". By hand: <white>armour morph fullplate<plum>.")
  end
  local mn = ataxia.mnemosyne
  if mn and mn._scheduleTick then pcall(mn._scheduleTick, 0.5) end
end

-- Arm the wait of one step. The timer belongs to the step it was armed for.
local function fwStep(cur, step, what)
  cur.step = step
  cur.token = (cur.token or 0) + 1
  local tok = cur.token
  tempTimer(FW_STEP_TIMEOUT, function()
    if ataxiaTemp.forgeweaverPlate == cur and cur.token == tok and cur.busy then
      fwRelease(cur, false, "no answer from the game in " .. FW_STEP_TIMEOUT .. "s (" .. what .. ")")
    end
  end)
end

local function fwMorph(cur)
  fwStep(cur, "morph", "remove / morpharmour / wear")
  cur.morphSent = true
  ataxia.armour.morphSend("fullplate")
end

local function fwDone(cur, how)
  local cfg = ataxia.armour.config
  cfg.currentArmourType = "fullplate"
  cfg.lastMorphTime = os.time()
  ataxia.armour.save()
  ataxiaTemp.forgeweaverBack = true -- OUR change completed: morph back to the class armour on leaving the tower
  fwRelease(cur, true, how)
end

-- Which embrasure to pry, and why not: returns the number, or nil and the reason.
local function fwPryTarget(cap, slots)
  local want = ataxia.armour.config.forgeweaverPry
  if want == nil then want = FW_PRY_DEFAULT end
  local n = tonumber(want)
  if n then
    if n >= 1 and n <= cap then return n end
    return nil, "forgeweaverPry " .. tostring(want) .. " is not one of the " .. cap .. " embrasures"
  end
  local key = ataxia.armour.paragonKey(tostring(want))
  for i = 1, cap do
    if slots[i] and ataxia.armour.paragonKey(slots[i]) == key then return i end
  end
  return nil, "no '" .. tostring(want) .. "' paragon is in the armour to pry"
end

-- The probe answered (or not): find the morphing paragon, put it in, then morph.
local function fwAfterRefresh(cur, ok)
  if ataxiaTemp.forgeweaverPlate ~= cur or not cur.busy then return end
  local st = ataxia.armour.state
  if not ok then return fwRelease(cur, false, "no answer from the armour probe -- are you wearing it?") end
  local cap = tonumber(st.embrasures) or 3
  local slots = st.currentSlots or {}
  for i = 1, cap do
    if fwIsMorph(slots[i]) then return fwMorph(cur) end -- already in the armour
  end
  local pick
  local ids = {}
  for id in pairs(st.inventory or {}) do if fwIsMorph(id) then ids[#ids + 1] = id end end
  table.sort(ids)
  local pref = ataxia.armour.config.morphParagonId
  for _, id in ipairs(ids) do if id == pref then pick = id end end
  pick = pick or ids[1]
  if not pick then return fwRelease(cur, false, "no morphing paragon in the armour or in your inventory") end
  local free
  for i = 1, cap do if not slots[i] then free = i; break end end
  local cmds = {}
  local n = free
  if not n then
    local why
    n, why = fwPryTarget(cap, slots)
    if not n then return fwRelease(cur, false, why) end
    cmds[#cmds + 1] = "pry armour embrasure " .. n
  end
  cmds[#cmds + 1] = "insert " .. pick .. " into armour embrasure " .. n
  -- Pry and insert answer at once, as the swap above sends them (one burst); the probe below confirms the result.
  fwStep(cur, "insert", "pry/insert")
  for _, c in ipairs(cmds) do send(c) end
  st.currentSlots[n] = pick
  local tok = cur.token
  tempTimer(VERIFY_DELAY, function()
    if ataxiaTemp.forgeweaverPlate ~= cur or cur.token ~= tok or not cur.busy then return end
    ataxia.armour.refresh(function(ok2)
      if ataxiaTemp.forgeweaverPlate ~= cur or cur.token ~= tok or not cur.busy then return end
      if not ok2 then return fwRelease(cur, false, "no answer from the armour probe after the insert") end
      for i = 1, cap do
        if fwIsMorph(st.currentSlots[i]) then return fwMorph(cur) end
      end
      fwRelease(cur, false, "the morphing paragon is not in the armour after the insert")
    end, false)
  end)
end

-- The worn rows of `ii armour` are read: decide.
local function fwWornRead(cur, worn)
  if #worn == 0 then return fwRelease(cur, false, "`ii armour` showed no worn armour") end
  for _, ty in ipairs(worn) do
    if ty == "fullplate" then
      ataxia.armour.config.currentArmourType = "fullplate"
      ataxia.armour.save()
      ataxiaTemp.forgeweaverBack = true -- full plate after a Forgeweaver claim: back to the class armour on leaving
      return fwRelease(cur, true, "already in full plate -- nothing to change.")
    end
  end
  ataxia.armour.config.currentArmourType = worn[1]
  ataxia.armour.echo("Forgeweaver: wearing <white>" .. worn[1] .. "<plum>; looking for the morphing paragon.")
  fwStep(cur, "paragon", "ii paragon / probe armour")
  ataxia.armour.refresh(function(ok) fwAfterRefresh(cur, ok) end)
end

-- Every line while a change is in flight (the temp trigger below feeds it; one trigger, one state machine).
-- It answers only in its own steps, and the `ii armour` rows only between "You are wearing:" and "N items were shown."
function ataxia.armour.forgeweaverLine(text)
  local cur = fwState()
  if not (cur and cur.busy) then return end
  text = tostring(text or "")
  if cur.step == "worn" then
    if text:match("^You are wearing:%s*$") then cur.reading, cur.worn = true, {}; return end
    if not cur.reading then return end
    local ty = text:match("^%s+(%a+)%d+%s+%S")
    if ty then cur.worn[#cur.worn + 1] = ty; return end
    if text:match("^%d+ items? w%a+ shown") or text:match("^No items w%a+ shown") then
      cur.reading = false
      -- No armour row: another `ii` answered (ii stone, wade stones). Wait for ours; the step timer ends a true "none".
      if #cur.worn == 0 then return end
      return fwWornRead(cur, cur.worn)
    end
  elseif cur.step == "morph" then
    -- Done only when the plate is ON: "Drawing upon..." comes first, with the suit not yet worn (Gemini review of 759).
    if text:match("^You are now wearing a shimmering suit of full plate armour%.$") then
      return fwDone(cur, "changed to full plate.")
    end
  end
end

-- The claim of Forgeweaver was CONFIRMED by the game (mnemosyne/004 onBoonClaimConfirmed). The boon only works from GO!.
function ataxia.armour.forgeweaverClaimed(runKey)
  ataxiaTemp = ataxiaTemp or {}
  if ataxia.armour.config.forgeweaver == false then
    ataxia.armour.echo("<grey>Forgeweaver claimed; the armour change is off (<white>armour forgeweaver on<grey>).")
    return false, "off"
  end
  local cur = fwState()
  if cur and (cur.busy or cur.done or cur.due) then return false, "already handled in this run" end
  ataxiaTemp.forgeweaverPlate = { due = true, run = runKey, since = os.time(), token = 0 }
  ataxia.armour.echo("Forgeweaver claimed: the armour changes to full plate at GO!.")
  return true
end

-- GO!: the boon is in effect. Start the change once.
function ataxia.armour.forgeweaverOnGo()
  local cur = fwState()
  if not (cur and cur.due) then return false, "no Forgeweaver change due" end
  if cur.busy then return false, "already changing" end
  local st = ataxia.armour.state
  cur.due, cur.busy, cur.since = false, true, os.time()
  if st.swapping and os.time() - (st.swapStartTime or 0) < SWAP_TIMEOUT then
    -- No next GO! comes before this ripple is cleared, so a deferral only held the explorer (Gemini review of 759).
    return fwRelease(cur, false, "a paragon swap is running"), "a swap is running"
  end
  if not ataxia.armour.canMorph() then -- before any pry: a morph on cooldown would leave an embrasure changed for nothing
    return fwRelease(cur, false, "the morph is on cooldown (" .. ataxia.armour.morphCooldownRemaining() .. "s)"), "cooldown"
  end
  cur.reading, cur.worn = false, {}
  cur.trig = tempRegexTrigger("^.*$", function() ataxia.armour.forgeweaverLine(line) end)
  fwStep(cur, "worn", "ii armour")
  send("ii armour")
  return true
end

-- Asked by the explorer before a step (mnemosyne/008 M._engageHold): true and why while the change is due or running.
-- Bounded: after FW_HOLD_MAX seconds from the claim (or the start) the hold lets go by itself, with the reason said.
function ataxia.armour.forgeweaverHold()
  local cur = fwState()
  if not (cur and (cur.busy or cur.due)) then return false end
  if os.time() - (cur.since or 0) >= FW_HOLD_MAX then
    if cur.busy then
      fwRelease(cur, false, "the change took longer than " .. FW_HOLD_MAX .. "s")
    elseif not cur.holdLapsed then
      -- No GO! yet (a paused boon screen): stop holding the explorer, but keep the change due for GO!
      -- (PM review of v4.7.759: releasing here dropped the change for the whole run).
      cur.holdLapsed = true
      ataxia.armour.echo("<grey>Forgeweaver: no GO! within " .. FW_HOLD_MAX .. "s of the claim -- the explorer is not held;"
        .. " the change to full plate still starts at GO!.")
    end
    return false
  end
  return true, FW_WHY
end

-- BACK TO THE CLASS ARMOUR ON LEAVING THE TOWER (the maintainer, 2026-12-19: "Yes."). Only when this run put us in full
-- plate (ataxiaTemp.forgeweaverBack, set when our change completed or full plate was found after the claim). ONE morph:
--   * the pvp swap on leaving owns the morph when its profile has an armourType (swap() morphs to it): we leave that to it;
--   * a swap that already changed the armour (currentArmourType is no longer fullplate) leaves nothing to do;
--   * on cooldown: one retry when it ends (cancelled by the next wade start, forgeweaverBackCancel).
-- The flag survives the run's end (forgeweaverReset leaves it alone); it dies with the morph, the reason, or a new wade.
function ataxia.armour.forgeweaverBackCancel()
  ataxiaTemp = ataxiaTemp or {}
  if ataxiaTemp.forgeweaverBackTimer then pcall(killTimer, ataxiaTemp.forgeweaverBackTimer) end
  ataxiaTemp.forgeweaverBackTimer, ataxiaTemp.forgeweaverBack = nil, nil
end

function ataxia.armour.forgeweaverBack(isRetry)
  ataxiaTemp = ataxiaTemp or {}
  if not ataxiaTemp.forgeweaverBack then return false, "no Forgeweaver change in this run" end
  local A = ataxia.armour
  local function stop(why)
    if ataxiaTemp.forgeweaverBackTimer then pcall(killTimer, ataxiaTemp.forgeweaverBackTimer) end
    ataxiaTemp.forgeweaverBack, ataxiaTemp.forgeweaverBackTimer = nil, nil
    A.echo("<grey>Forgeweaver: staying as we are (" .. why .. ").")
    return false, why
  end
  local target = A.getArmourTypeForClass()
  if not target then return stop("the class armour is not known") end
  if A.config.currentArmourType ~= "fullplate" then return stop("the armour is already " .. tostring(A.config.currentArmourType)) end
  if target == "fullplate" then return stop("full plate is the class armour") end
  -- Still inside (a retry that fires in the next wade, or a guessed leave): never morph out of the plate in the tower.
  if ataxiaBasher and ataxiaBasher.inMnemosyne then return stop("we are in the tower again") end
  -- A pvp swap that runs now (onMnemosyneLeft calls us after it) has stamped its own armour: the check above stops us.
  local st = A.state
  local swapping = st.swapping and os.time() - (st.swapStartTime or 0) < SWAP_TIMEOUT
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals
  local dead = v and tonumber(v.hp) == 0
  if swapping or dead or not A.canMorph() then
    local why = swapping and "a paragon swap is running" or dead and "we are dead" or "morph on cooldown"
    if isRetry then return stop(why .. " at the retry -- by hand: armour morph " .. target) end
    local wait = (swapping or dead) and 60 or A.morphCooldownRemaining() + 1
    A.echo("Forgeweaver: " .. why .. "; back to <white>" .. target .. "<plum> in " .. wait .. "s.")
    if ataxiaTemp.forgeweaverBackTimer then pcall(killTimer, ataxiaTemp.forgeweaverBackTimer) end
    ataxiaTemp.forgeweaverBackTimer = tempTimer(wait, function()
      ataxiaTemp.forgeweaverBackTimer = nil
      ataxia.armour.forgeweaverBack(true)
    end)
    return false, why
  end
  ataxiaTemp.forgeweaverBack, ataxiaTemp.forgeweaverBackTimer = nil, nil
  A.echo("Forgeweaver: leaving the tower -- back to <white>" .. target .. "<plum>.")
  A.morph(target)
  return true
end

--------------------------------------------------------------------------------
-- PROFILE MANAGEMENT
--------------------------------------------------------------------------------

-- BORROWED POWER (Mnemosyne boon, v4.7.204): "Your critical hits can now reach plane-razing
-- level without requiring paragons or the Psion class. THIS DOES NOT STACK with those
-- effects, however."
--
-- That last sentence is the whole point: while the boon is up, the paragon that buys crit
-- TIER is dead weight in an embrasure. The user's instruction (2026-08-03) is to put
-- something useful there instead -- "either the will power or shifting damage one".
--
-- WHICH PARAGON IS REDUNDANT. Plane-razing is a crit TIER, so the dead one is `crucious`
-- (crit multiplier). `icosagon` is crit CHANCE -- how OFTEN you crit, which the boon does not
-- grant -- so it is deliberately left alone; the boon says it does not stack with the
-- tier effect, not that it replaces the whole crit kit. `borrowedRedundant` holds that list
-- if the reading turns out to be wrong.
--
-- HOW. Rather than prying slots by hand this builds a `borrowed` PROFILE from the bash one
-- and hands it to ataxia.armour.swap, which already owns the pry/insert sequencing, the
-- morph handling, the swap guard and its watchdog. The profile is a normal profile: it shows
-- up in `armour show`, and can be edited with `armour set` like any other.
--
-- REVERTING MATTERS MORE THAN SWAPPING. The boon is per-RUN, so leaving the swap in place
-- would silently cost the crit paragon everywhere OUTSIDE the tower. It reverts on the
-- confirmed run end, and `armour borrowed off` forces it back by hand if a run ever ends
-- without that confirmation.
ataxia.armour.config.borrowedRedundant = ataxia.armour.config.borrowedRedundant or { "crucious" }

-- `worn` is a set of paragon references ALREADY in the armour, keyed by resolved name.
--
-- v4.7.211, from a live failure. A paragon is a physical object: it can sit in exactly one
-- embrasure. Picking a replacement that is already worn produces a profile naming the same
-- paragon twice, and the second insert is rejected ("That is not a valid paragon") -- leaving
-- that embrasure EMPTY. Worse than not swapping at all, because the crit paragon has already
-- been pried out by then.
--
-- v4.7.204 shipped a comment claiming exactly this was handled ("shifting goes first because
-- the willpower paragon is usually already slotted, and doubling it would waste the embrasure
-- a second time") and then implemented only an ORDERING PREFERENCE, with no check. A comment
-- describing a safeguard that does not exist is worse than no comment: it stopped me looking.
function ataxia.armour.borrowedReplacementId(worn)
  worn = worn or {}
  local cfg = ataxia.armour.config
  local function free(ref)
    if not ref then return false end
    local k = ataxia.armour.paragonKey(ref)
    return k ~= nil and not worn[k]
  end

  -- An explicit choice still has to be wearable. If the user pinned one that is already in
  -- the armour, refuse rather than silently substitute something they did not ask for.
  if cfg.borrowedReplacement and cfg.borrowedReplacement ~= "" then
    return free(cfg.borrowedReplacement) and cfg.borrowedReplacement or nil
  end

  -- Preference: shifting damage, then willpower. Both named by the user.
  --
  -- TWO PASSES, and the order between them matters. A REGISTERED id is proven to exist on
  -- this character; a bare type name is only a hope that we own one. So exhaust the ids for
  -- every preference first, and only then fall back to names -- otherwise a guessed
  -- "metalliferous" would beat a serendipitous we are known to own. (Caught by the test that
  -- pins exactly that fallback.)
  local wants = { "metalliferous", "serendipitous" }
  for _, want in ipairs(wants) do
    for id, nm in pairs(cfg.paragons or {}) do
      if type(nm) == "string" and nm:lower():find(want, 1, true) and free(id) then return id end
    end
  end
  -- v4.7.205: the game takes the NAME directly, so an unscanned character is not a dead end.
  for _, want in ipairs(wants) do
    if free(want) then return want end
  end
  return nil
end

-- Is this paragon id one the boon makes redundant?
-- Accepts an id OR a bare type name in the slot (v4.7.205): paragonName resolves both.
function ataxia.armour.isBorrowedRedundant(id)
  local nm = ataxia.armour.paragonName and ataxia.armour.paragonName(id)
  if type(nm) ~= "string" then return false end
  nm = nm:lower()
  for _, key in ipairs(ataxia.armour.config.borrowedRedundant or {}) do
    if nm:find(tostring(key):lower(), 1, true) then return true end
  end
  return false
end

-- on == true  -> build + wear the `borrowed` profile
-- on == false -> go back to the bash profile
function ataxia.armour.borrowedPower(on)
  local cfg = ataxia.armour.config
  if cfg.borrowed == false then return false end -- `armour borrowed off` opt-out
  local baseName = cfg.bashProfile or "bash"

  if not on then
    if not (cfg.profiles and cfg.profiles[baseName]) then return false end
    ataxia.armour.echo("Borrowed Power gone -- restoring the <cyan>" .. baseName .. "<reset> paragons.")
    return ataxia.armour.swap(baseName)
  end

  local base = cfg.profiles and cfg.profiles[baseName]
  if not (base and base.slots) then
    ataxia.armour.echo("<yellow>Borrowed Power: no '" .. baseName .. "' profile to build from.")
    return false
  end
  -- Everything the profile ALREADY wears, minus the redundant slot we are about to free.
  -- Keyed by resolved NAME so an id and a bare type name for the same paragon collide
  -- correctly (paragon500167 and "metalliferous" are one object).
  local worn = {}
  for _, id in ipairs(base.slots) do
    if id and id ~= "" and not ataxia.armour.isBorrowedRedundant(id) then
      local k = ataxia.armour.paragonKey(id)
      if k then worn[k] = true end
    end
  end

  local repl = ataxia.armour.borrowedReplacementId(worn)
  if not repl then
    ataxia.armour.echo("<yellow>Borrowed Power: no spare willpower/shifting paragon to slot "
      .. "(they may already be worn) -- keeping the crit paragon rather than emptying an "
      .. "embrasure. <white>armour scan<reset>, or pick one with <white>armour borrowed use <paragonID>")
    return false
  end

  local slots, swapped = {}, false
  for i, id in ipairs(base.slots) do
    if ataxia.armour.isBorrowedRedundant(id) and id ~= repl then
      slots[i] = repl
      swapped = true
    else
      slots[i] = id
    end
  end
  if not swapped then
    ataxia.armour.echo("Borrowed Power: no redundant crit paragon in <cyan>" .. baseName
      .. "<reset> -- nothing to swap.")
    return false
  end

  cfg.profiles.borrowed = {
    slots = slots,
    traits = base.traits,
    traitsSet = base.traitsSet,
    armourType = base.armourType,
  }
  ataxia.armour.save()
  ataxia.armour.echo("<green>Borrowed Power<reset> -- the crit paragon is dead weight, swapping in <cyan>"
    .. (ataxia.armour.paragonName(repl) or repl) .. "<reset>.")
  return ataxia.armour.swap("borrowed")
end

function ataxia.armour.addProfile(name)
  if not name or name == "" then
    ataxia.armour.echo("Usage: armour add <name>")
    return
  end
  name = name:lower()
  if ataxia.armour.config.profiles[name] then
    ataxia.armour.echo("Profile '" .. name .. "' already exists.")
    return
  end
  ataxia.armour.config.profiles[name] = {
    slots = {},
    traits = {},
    armourType = nil,
  }
  ataxia.armour.save()
  ataxia.armour.echo("Created profile: <white>" .. name)
end

function ataxia.armour.removeProfile(name)
  if not name or name == "" then
    ataxia.armour.echo("Usage: armour remove <name>")
    return
  end
  name = name:lower()
  if not ataxia.armour.config.profiles[name] then
    ataxia.armour.echo("Profile '" .. name .. "' not found.")
    return
  end
  ataxia.armour.config.profiles[name] = nil
  if ataxia.armour.config.bashProfile == name then ataxia.armour.config.bashProfile = nil end
  if ataxia.armour.config.pvpProfile == name then ataxia.armour.config.pvpProfile = nil end
  ataxia.armour.save()
  ataxia.armour.echo("Removed profile: <white>" .. name)
end

function ataxia.armour.setSlot(name, slotNum, paragonId)
  name = (name or ""):lower()
  local profile = ataxia.armour.config.profiles[name]
  if not profile then
    ataxia.armour.echo("Profile '" .. name .. "' not found.")
    return
  end
  slotNum = tonumber(slotNum)
  if not slotNum or slotNum < 1 or slotNum > 3 then
    ataxia.armour.echo("Slot must be 1, 2, or 3.")
    return
  end
  if not paragonId or paragonId == "" then
    ataxia.armour.echo("Usage: armour set <name> slot<N> <paragonID>")
    return
  end
  -- Ensure slots table exists and is big enough
  profile.slots = profile.slots or {}
  profile.slots[slotNum] = paragonId
  ataxia.armour.save()
  ataxia.armour.echo("Set " .. name .. " slot " .. slotNum .. " = <white>" .. ataxia.armour.paragonName(paragonId))
end

function ataxia.armour.setTraits(name, traitStr)
  name = (name or ""):lower()
  local profile = ataxia.armour.config.profiles[name]
  if not profile then
    ataxia.armour.echo("Profile '" .. name .. "' not found.")
    return
  end
  if not traitStr or traitStr == "" then
    ataxia.armour.echo("Usage: armour set <name> traits <trait1> <trait2> ...")
    return
  end
  local traits = {}
  for trait in traitStr:gmatch("%S+") do
    table.insert(traits, trait)
  end
  profile.traits = traits
  profile.traitsSet = true -- the player's own word (authorTraits above)
  ataxia.armour.save()
  ataxia.armour.echo("Set " .. name .. " traits: <white>" .. table.concat(traits, ", "))
end

function ataxia.armour.setArmourType(name, armourType)
  name = (name or ""):lower()
  local profile = ataxia.armour.config.profiles[name]
  if not profile then
    ataxia.armour.echo("Profile '" .. name .. "' not found.")
    return
  end
  if not armourType or armourType == "" then
    ataxia.armour.echo("Usage: armour set <name> armourtype <type|auto|none>")
    return
  end
  if armourType == "none" or armourType == "nil" then
    profile.armourType = nil
    ataxia.armour.echo("Cleared armour type for " .. name .. ".")
  else
    profile.armourType = armourType
    ataxia.armour.echo("Set " .. name .. " armour type: <white>" .. armourType)
  end
  ataxia.armour.save()
end

--------------------------------------------------------------------------------
-- DISPLAY
--------------------------------------------------------------------------------

function ataxia.armour.listProfiles()
  local autoStr = ataxia.armour.config.autoSwap and "<green>ON" or "<red>OFF"
  local bashStr = ataxia.armour.config.bashProfile or "<dark_grey>(none)"
  local pvpStr = ataxia.armour.config.pvpProfile or "<dark_grey>(none)"
  local armourStr = ataxia.armour.config.currentArmourType or "<dark_grey>(unknown)"
  local morphStr = ataxia.armour.canMorph() and "<green>Ready" or
    ("<yellow>" .. math.floor(ataxia.armour.morphCooldownRemaining() / 60) .. "m " ..
     (ataxia.armour.morphCooldownRemaining() % 60) .. "s")

  cecho("\n<cyan>===== Armour Paragon Profiles =====")
  cecho("\n<grey>Auto-swap: " .. autoStr .. "<grey>  |  Bash: <white>" .. bashStr ..
        "<grey>  |  PvP: <white>" .. pvpStr)
  cecho("\n<grey>Armour type: <white>" .. armourStr .. "<grey>  |  Morph: " .. morphStr)
  cecho("\n<cyan>---")

  local count = 0
  for name, profile in pairs(ataxia.armour.config.profiles) do
    count = count + 1
    local slotNames = {}
    for i = 1, 3 do
      table.insert(slotNames, ataxia.armour.paragonName(profile.slots and profile.slots[i]))
    end
    local traitStr = ""
    if profile.traits and #profile.traits > 0 then
      traitStr = table.concat(profile.traits, ", ")
      if #traitStr > 60 then traitStr = traitStr:sub(1, 57) .. "..." end
    end
    local typeStr = profile.armourType and (" | morph: " .. profile.armourType) or ""

    local marker = ""
    if name == ataxia.armour.config.bashProfile then marker = " <yellow>[BASH]" end
    if name == ataxia.armour.config.pvpProfile then marker = marker .. " <magenta>[PVP]" end

    cecho("\n<green>[" .. name .. "]" .. marker)
    cecho("\n<grey>  slots: <white>" .. table.concat(slotNames, " / ") .. typeStr)
    if traitStr ~= "" then
      cecho("\n<grey>  traits: <light_grey>" .. traitStr)
    end
  end

  if count == 0 then
    cecho("\n<dark_grey>  No profiles defined. Use 'armour add <name>' to create one.")
  end

  cecho("\n<cyan>---")
  cecho("\n<grey>Type '<white>armour <name><grey>' to swap. '<white>armour help<grey>' for commands.\n")
end

function ataxia.armour.showProfile(name)
  name = (name or ""):lower()
  local profile = ataxia.armour.config.profiles[name]
  if not profile then
    ataxia.armour.echo("Profile '" .. name .. "' not found.")
    return
  end

  cecho("\n<cyan>===== Profile: " .. name .. " =====")
  for i = 1, 3 do
    local id = profile.slots and profile.slots[i]
    cecho("\n<grey>  Slot " .. i .. ": <white>" .. (id or "(empty)") ..
          " <dark_grey>(" .. ataxia.armour.paragonName(id) .. ")")
  end
  if profile.traits and #profile.traits > 0 then
    cecho("\n<grey>  Traits: <white>" .. table.concat(profile.traits, ", "))
  else
    cecho("\n<grey>  Traits: <dark_grey>(none)")
  end
  cecho("\n<grey>  Armour type: <white>" .. (profile.armourType or "(none)"))
  cecho("\n")
end

function ataxia.armour.showParagons()
  cecho("\n<cyan>===== Known Paragons =====")
  local count = 0
  local slotOf = {}
  for i = 1, 3 do
    local id = ataxia.armour.state.currentSlots and ataxia.armour.state.currentSlots[i]
    if id then slotOf[id] = i end
  end
  local effects = ataxia.armour.config.paragonEffects or {}
  for id, name in pairs(ataxia.armour.config.paragons) do
    count = count + 1
    cecho("\n<yellow>  " .. id .. " <grey>- <white>" .. name
      .. (effects[id] and (" <grey>(" .. effects[id] .. ")") or "")
      .. (slotOf[id] and (" <green>[in embrasure " .. slotOf[id] .. "]") or ""))
  end
  if count == 0 then
    cecho("\n<dark_grey>  No paragons detected. Use 'armour scan' to detect.")
  end
  cecho("\n")
end

function ataxia.armour.showParagonTypes()
  cecho("\n<cyan>===== All Paragon Types =====")
  -- Group by category
  local categories = {
    {"Damage Resistance", {"fuscous", "vinaceous", "viridescent", "piceous", "citreous",
                           "aurous", "cyaneous", "oleaginous", "caliginous", "metalliferous"}},
    {"Morphing",          {"tetrahedral", "octahedral", "deltahedral"}},
    {"Combat/Utility",    {"aeneaous", "prismatic", "icosagon", "crucious", "rufescent"}},
    {"Regen/Resource",    {"torpous", "niveous", "serendipitous"}},
    {"Storage/Utility",   {"cupreous", "dodecahedron", "euphonious"}},
  }
  for _, cat in ipairs(categories) do
    cecho("\n<green>  " .. cat[1] .. ":")
    for _, key in ipairs(cat[2]) do
      local display = ataxia.armour.PARAGON_TYPES[key] or key
      cecho("\n<grey>    <white>" .. display)
    end
  end
  cecho("\n")
end

--------------------------------------------------------------------------------
-- SCAN (auto-detect paragons + current embrasures)
--------------------------------------------------------------------------------

function ataxia.armour.scan()
  -- One refresh does both halves now (v4.7.323): `ii paragon` registers what is in the inventory,
  -- and the probe registers what is IN the armour -- which `ii` never lists.
  ataxia.armour.refresh(function(ok)
    ataxia.armour.save()
    local inArmour = 0
    for i = 1, 3 do
      if ataxia.armour.state.currentSlots and ataxia.armour.state.currentSlots[i] then inArmour = inArmour + 1 end
    end
    ataxia.armour.echo("Scan complete. " .. ataxia.armour.tableSize(ataxia.armour.config.paragons)
      .. " paragon(s) known" .. (ok and ("; " .. inArmour .. " in the armour.") or "; the probe got no answer."))
  end)
end

function ataxia.armour.tableSize(t)
  local count = 0
  for _ in pairs(t or {}) do count = count + 1 end
  return count
end

--------------------------------------------------------------------------------
-- BASHER EVENT HANDLERS
--------------------------------------------------------------------------------

function ataxia.armour.onBasherEnabled()
  if not ataxia.armour.config.autoSwap then return end
  if not ataxia.armour.config.bashProfile then return end
  if not ataxia.armour.config.profiles[ataxia.armour.config.bashProfile] then return end
  ataxia.armour.echo("Basher enabled -- swapping to '<white>" .. ataxia.armour.config.bashProfile .. "<plum>'")
  ataxia.armour.swap(ataxia.armour.config.bashProfile)
end

-- INSIDE THE TOWER THE BASH ARMOUR IS HELD through a basher stop (v4.7.665, 2026-12-14), as the bash
-- curing set is (ataxia/008_Bash_Curing_Profile.lua, ataxia_bashProfileOnBasherDisabled). Live, v4.7.663:
-- the explorer's stop in a ripple raised "basher disabled" and this handler pried out all three paragons
-- for 'pvp' in the middle of a wade. "basher disabled" fires mid-wade from a death, `mnem explore off`
-- and a manual toggle; none of them means we are out. The deferred swap runs on "mnemosyne left"
-- (ataxiaBasher_mnemLeft clears inMnemosyne before it raises it), and only if the basher is still off.
--
-- THE PVP SWAP WAITS, IT IS NOT DROPPED (review of e344efa7). Two cases lost it: Borrowed Power's run-end
-- swap (mnemosyne/004 onRunEnd) holds `state.swapping` when "mnemosyne left" comes in the same tick, and swap()
-- answered "Already swapping"; and a last-life death raises "mnemosyne left" while we are dead (health 0,
-- kb/raw/live/survey_silence_death_2026-12-03.txt), where a pry is not known to work (UNVERIFIED in kb/). So
-- the swap is due (ataxiaTemp.armourPvpDue) and is tried again on each gmcp.Char.Vitals until we are alive
-- and no swap runs, for at most PVP_DUE_FOR seconds. A swap already going to pvp makes it done.
local PVP_DUE_FOR = 600

local function pvpWait()
  local st = ataxia.armour.state
  local pvp = ataxia.armour.config.pvpProfile
  if st.swapping and os.time() - (st.swapStartTime or 0) < SWAP_TIMEOUT then
    if st.swapProfile == pvp then return nil, true end -- already going there
    return "another swap ('" .. tostring(st.swapProfile) .. "') is running"
  end
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals
  if v and tonumber(v.hp) == 0 then return "we are dead" end
  return nil
end

local function pvpDueOff()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.armourPvpDue = nil
  if ataxiaTemp.armourPvpDueH then pcall(killAnonymousEventHandler, ataxiaTemp.armourPvpDueH) end
  ataxiaTemp.armourPvpDueH = nil
end

local function pvpSwapNow()
  pvpDueOff()
  ataxia.armour.echo("Basher disabled -- swapping to '<white>" .. ataxia.armour.config.pvpProfile .. "<plum>'")
  ataxia.armour.swap(ataxia.armour.config.pvpProfile)
end

function ataxia.armour.pvpDueCancel(why)
  if not (ataxiaTemp and ataxiaTemp.armourPvpDue) then return end
  pvpDueOff()
  ataxia.armour.echo("<grey>The waiting pvp swap is off: " .. tostring(why) .. ".")
end

-- One try of the due swap: on every gmcp.Char.Vitals while it is due. Each end says why.
function ataxia.armour.pvpDueTry()
  local due = ataxiaTemp and ataxiaTemp.armourPvpDue
  if not due then return end
  -- The config is read again on every try (review 2 of v4.7.665): `armour auto off` or a removed pvp profile ends it.
  local cfg = ataxia.armour.config
  if not cfg.autoSwap then return ataxia.armour.pvpDueCancel("auto-swap is off") end
  if not (cfg.pvpProfile and cfg.profiles[cfg.pvpProfile]) then
    return ataxia.armour.pvpDueCancel("no pvp profile is set")
  end
  if ataxiaBasher and ataxiaBasher.enabled then
    pvpDueOff(); return ataxia.armour.echo("<grey>The pvp swap is off: the basher is on again.")
  end
  if ataxiaBasher and ataxiaBasher.inMnemosyne then
    pvpDueOff(); return ataxia.armour.echo("<grey>The pvp swap is off: back in Mnemosyne.")
  end
  local nowT = (getEpoch and getEpoch()) or os.time()
  if nowT - (tonumber(due.at) or nowT) > PVP_DUE_FOR then
    pvpDueOff()
    return ataxia.armour.echo("<yellow>Gave up the swap to '<white>" .. ataxia.armour.config.pvpProfile
      .. "<yellow>' after " .. PVP_DUE_FOR .. " s (" .. tostring(due.last) .. "). <white>armour "
      .. ataxia.armour.config.pvpProfile .. "<yellow> swaps by hand.")
  end
  local wait, going = pvpWait()
  if going then pvpDueOff(); return end
  if wait then
    if due.last ~= wait then
      due.last = wait
      ataxia.armour.echo("<grey>The swap to '<white>" .. ataxia.armour.config.pvpProfile .. "<grey>' waits: " .. wait .. ".")
    end
    if not ataxiaTemp.armourPvpDueH then
      ataxiaTemp.armourPvpDueH = registerAnonymousEventHandler("gmcp.Char.Vitals", function() ataxia.armour.pvpDueTry() end)
    end
    return
  end
  pvpSwapNow()
end

function ataxia.armour.pvpDue()
  ataxiaTemp = ataxiaTemp or {}
  if not ataxiaTemp.armourPvpDue then
    ataxiaTemp.armourPvpDue = { at = (getEpoch and getEpoch()) or os.time() }
  end
  ataxia.armour.pvpDueTry()
end

function ataxia.armour.onBasherDisabled()
  if not ataxia.armour.config.autoSwap then return end
  if not ataxia.armour.config.pvpProfile then return end
  if not ataxia.armour.config.profiles[ataxia.armour.config.pvpProfile] then return end
  ataxiaTemp = ataxiaTemp or {}
  if ataxiaBasher and ataxiaBasher.inMnemosyne then
    if not ataxiaTemp.armourHeldInTower then
      ataxia.armour.echo("Basher off in Mnemosyne -- keeping the bash armour; '<white>"
        .. ataxia.armour.config.pvpProfile .. "<plum>' when we leave the tower.")
    end
    ataxiaTemp.armourHeldInTower = true
    return
  end
  ataxiaTemp.armourHeldInTower = nil
  local wait, going = pvpWait()
  if going then return end -- a second "basher disabled" while the first one's swap runs
  if wait then return ataxia.armour.pvpDue() end
  pvpSwapNow()
end

-- "mnemosyne left": the swap a basher stop deferred in the tower. A basher that is on again (a new
-- hunt outside) keeps its armour; the explorer's own stop on leaving swaps (and clears the hold) itself.
function ataxia.armour.onMnemosyneLeft(why)
  ataxia.armour.forgeweaverReset("left Mnemosyne") -- the claim and any change in flight end with the tower
  if ataxiaTemp and ataxiaTemp.armourHeldInTower then
    ataxiaTemp.armourHeldInTower = nil
    if not (ataxiaBasher and ataxiaBasher.enabled) then ataxia.armour.onBasherDisabled() end
  end
  -- After the pvp swap, so that a swap which morphed wins and one that could not leaves the morph to us (Gemini review
  -- of 759). A guessed leave ("no SURVEY reply") can come inside the tower: keep the plate and the flag.
  if why == "no SURVEY reply" then
    if ataxiaTemp and ataxiaTemp.forgeweaverBack then
      ataxia.armour.echo("<grey>Forgeweaver: the leave is a guess -- keeping full plate; out of the tower: <white>armour morph auto<grey>.")
    end
    return
  end
  -- The basher is still on: ataxiaBasher_mnemLeft turns it off right after this event (v4.7.817), and the pvp swap comes with
  -- that. A morph now would use the cooldown that the swap needs. ataxia.armour.basherWentOff does it after the swap.
  if ataxiaBasher and ataxiaBasher.enabled then return end
  ataxia.armour.forgeweaverBack() -- one morph back to the class armour, if this run's Forgeweaver put us in full plate
end

-- "basher disabled": the pvp swap, and then the morph back that a leave with the basher on left to us. Only when we are sure that
-- we are outside; with no Forgeweaver change in this run it does nothing.
function ataxia.armour.basherWentOff()
  ataxia.armour.onBasherDisabled()
  if ataxiaTemp and ataxiaTemp.forgeweaverBack and not ataxiaTemp.mnemLeaveGuess
    and not (ataxiaBasher and ataxiaBasher.inMnemosyne) and not ataxiaTemp.forgeweaverBackTimer then
    ataxia.armour.forgeweaverBack()
  end
end

--------------------------------------------------------------------------------
-- EVENT REGISTRATION (with cleanup on reload)
--------------------------------------------------------------------------------

-- SESSION IDS ON ataxiaTemp (v4.7.665, review of e344efa7). Until then the ids sat on ataxia.armour.state,
-- which is saved with `ataxia`: the login load merged the LAST session's ids over this session's, and the
-- next registerEvents (a package update) killed those stale numbers -- maybe another module's handlers --
-- and left its own alive: "Basher disabled -- swapping to 'pvp'" printed twice in the 2026-12-14 incident.
-- Now only ids this session made are killed, and the saved field is dropped (here and after the login load).
function ataxia.armour.registerEvents()
  ataxiaTemp = ataxiaTemp or {}
  for _, id in ipairs(ataxiaTemp.armourEventHandlers or {}) do
    pcall(killAnonymousEventHandler, id)
  end
  ataxiaTemp.armourEventHandlers = {}
  ataxia.armour.state.eventHandlers = nil

  local hs = ataxiaTemp.armourEventHandlers
  hs[#hs + 1] = registerAnonymousEventHandler("basher enabled", function()
    ataxia.armour.onBasherEnabled()
  end)
  hs[#hs + 1] = registerAnonymousEventHandler("basher disabled", function()
    ataxia.armour.basherWentOff()
  end)
  hs[#hs + 1] = registerAnonymousEventHandler("mnemosyne left", function(_, why)
    ataxia.armour.onMnemosyneLeft(why)
  end)
  -- The one-shot clean of the saved table: the login load merges the old field back in after this file ran.
  hs[#hs + 1] = registerAnonymousEventHandler("ataxia system loaded", function()
    if ataxia.armour and ataxia.armour.state then ataxia.armour.state.eventHandlers = nil end
  end)
end

--------------------------------------------------------------------------------
-- HELP
--------------------------------------------------------------------------------

function ataxia.armour.help()
  cecho("\n<cyan>+----------------------------------------------------------------------+")
  cecho("\n<cyan>|                    <white>ARMOUR PARAGON COMMANDS<cyan>                         |")
  cecho("\n<cyan>+----------------------------------------------------------------------+")
  cecho("\n<cyan>| <green>armour<cyan>                       - Show all profiles & status           |")
  cecho("\n<cyan>| <green>armour <name><cyan>                - Swap to a profile                    |")
  cecho("\n<cyan>| <green>armour add <name><cyan>            - Create a new profile                 |")
  cecho("\n<cyan>| <green>armour remove <name><cyan>         - Delete a profile                     |")
  cecho("\n<cyan>| <green>armour set <n> slot1 <id><cyan>    - Set paragon in slot 1 (1-3)          |")
  cecho("\n<cyan>| <green>armour set <n> slot2 <id><cyan>    - Set paragon in slot 2                |")
  cecho("\n<cyan>| <green>armour set <n> slot3 <id><cyan>    - Set paragon in slot 3                |")
  cecho("\n<cyan>| <green>armour set <n> traits <...><cyan>  - Set trait list (space-separated)     |")
  cecho("\n<cyan>| <green>armour set <n> armourtype <t><cyan> - Set morph target (type/auto/none)   |")
  cecho("\n<cyan>| <green>armour auto on|off<cyan>           - Toggle auto-swap on basher           |")
  cecho("\n<cyan>| <green>armour forgeweaver on|off<cyan>    - Full plate after a Forgeweaver claim |")
  cecho("\n<cyan>| <green>armour forgeweaver pry <n><cyan>   - Embrasure to pry (n or type)         |")
  cecho("\n<cyan>| <green>armour bash <name><cyan>           - Set bash profile                     |")
  cecho("\n<cyan>| <green>armour pvp <name><cyan>            - Set PvP profile                      |")
  cecho("\n<cyan>| <green>armour show <name><cyan>           - Show profile details                 |")
  cecho("\n<cyan>| <green>armour morph <type|auto><cyan>     - Manually morph armour now            |")
  cecho("\n<cyan>| <green>armour scan<cyan>                  - Detect paragons (ii paragon + probe) |")
  cecho("\n<cyan>| <green>armour probe [profile]<cyan>       - What's in the armour; what a profile needs |")
  cecho("\n<cyan>| <green>armour paragons<cyan>              - Show known paragons                  |")
  cecho("\n<cyan>| <green>armour types<cyan>                 - Show all paragon types & effects     |")
  cecho("\n<cyan>| <green>armour help<cyan>                  - Show this help                       |")
  cecho("\n<cyan>+----------------------------------------------------------------------+\n")
end

--------------------------------------------------------------------------------
-- COMMAND DISPATCHER
--------------------------------------------------------------------------------

function ataxia.armour.dispatch(args)
  args = (args or ""):match("^%s*(.-)%s*$") -- trim
  if args == "" then
    ataxia.armour.listProfiles()
    return
  end

  local cmd, rest = args:match("^(%S+)%s*(.*)$")
  cmd = cmd:lower()

  -- Check if cmd is a profile name first
  if ataxia.armour.config.profiles[cmd] and rest == "" then
    ataxia.armour.swap(cmd)
    return
  end

  if cmd == "add" then
    ataxia.armour.addProfile(rest)
  elseif cmd == "remove" or cmd == "rm" or cmd == "delete" then
    ataxia.armour.removeProfile(rest)
  elseif cmd == "set" then
    -- Parse: <name> <field> <value...>
    local name, field, value = rest:match("^(%S+)%s+(%S+)%s+(.+)$")
    if not name then
      ataxia.armour.echo("Usage: armour set <name> <slot1|slot2|slot3|traits|armourtype> <value>")
      return
    end
    field = field:lower()
    if field == "slot1" then
      ataxia.armour.setSlot(name, 1, value:match("^%s*(.-)%s*$"))
    elseif field == "slot2" then
      ataxia.armour.setSlot(name, 2, value:match("^%s*(.-)%s*$"))
    elseif field == "slot3" then
      ataxia.armour.setSlot(name, 3, value:match("^%s*(.-)%s*$"))
    elseif field == "traits" then
      ataxia.armour.setTraits(name, value)
    elseif field == "armourtype" or field == "type" or field == "morph" then
      ataxia.armour.setArmourType(name, value:match("^%s*(.-)%s*$"))
    else
      ataxia.armour.echo("Unknown field: " .. field .. ". Use slot1/slot2/slot3/traits/armourtype.")
    end
  elseif cmd == "borrowed" then
    -- Borrowed Power (Mnemosyne): plane-razing crits without a paragon, explicitly
    -- NON-STACKING, so the crit-tier paragon is dead weight while the boon is up.
    local a = rest:lower():match("^(%S*)")
    local arg = rest:match("^%S+%s+(.+)$")
    if a == "on" then
      ataxia.armour.config.borrowed = true
      ataxia.armour.save()
      ataxia.armour.borrowedPower(true)
    elseif a == "off" then
      -- Restore FIRST, then latch the opt-out: `armour borrowed off` is exactly how you undo
      -- a swap left stuck by a run that ended without a confirmed run-end line, so the
      -- restore must not be blocked by the flag it is about to set.
      ataxia.armour.config.borrowed = nil
      ataxia.armour.borrowedPower(false)
      ataxia.armour.config.borrowed = false
      ataxia.armour.save()
      ataxia.armour.echo("Borrowed-Power swapping <red>OFF<plum> (paragons restored).")
    elseif a == "use" and arg then
      ataxia.armour.config.borrowedReplacement = arg:match("^%s*(.-)%s*$")
      ataxia.armour.save()
      ataxia.armour.echo("Borrowed Power will slot <cyan>"
        .. (ataxia.armour.paragonName(ataxia.armour.config.borrowedReplacement)
            or ataxia.armour.config.borrowedReplacement) .. "<plum>.")
    else
      local repl = ataxia.armour.borrowedReplacementId()
      ataxia.armour.echo("Borrowed Power swapping: "
        .. (ataxia.armour.config.borrowed == false and "<red>OFF" or "<green>ON") .. "<plum>")
      ataxia.armour.echo("  replaces: <white>"
        .. table.concat(ataxia.armour.config.borrowedRedundant or {}, ", "))
      ataxia.armour.echo("  slots in: <white>"
        .. (repl and (ataxia.armour.paragonName(repl) or repl) or "(none known -- armour scan)"))
      ataxia.armour.echo("  <grey>armour borrowed on|off|use <paragonID>")
    end
  elseif cmd == "auto" then
    if rest:lower() == "on" then
      ataxia.armour.config.autoSwap = true
      ataxia.armour.save()
      ataxia.armour.echo("Auto-swap <green>ON<plum>.")
    elseif rest:lower() == "off" then
      ataxia.armour.config.autoSwap = false
      ataxia.armour.save()
      ataxia.armour.echo("Auto-swap <red>OFF<plum>.")
    else
      ataxia.armour.echo("Usage: armour auto on|off")
    end
  elseif cmd == "forgeweaver" then
    -- Forgeweaver: change to full plate after the claim, at GO! (see FORGEWEAVER above).
    local a, arg = rest:lower():match("^(%S*)%s*(.-)$")
    local cfg = ataxia.armour.config
    if a == "on" then
      cfg.forgeweaver = true
      ataxia.armour.save()
      ataxia.armour.echo("Forgeweaver full plate <green>ON<plum>.")
    elseif a == "off" then
      cfg.forgeweaver = false
      ataxia.armour.save()
      ataxia.armour.echo("Forgeweaver full plate <red>OFF<plum>.")
    elseif a == "pry" and arg ~= "" then
      local n = tonumber(arg)
      if n and (n < 1 or n > 3 or n ~= math.floor(n)) then
        ataxia.armour.echo("Embrasure 1-3, or a paragon type word (e.g. <white>metalliferous<plum>).")
        return
      end
      cfg.forgeweaverPry = n or arg
      ataxia.armour.save()
      ataxia.armour.echo("Forgeweaver pries <white>" .. (n and ("embrasure " .. n) or ("the " .. arg .. " paragon"))
        .. "<plum> when all embrasures are full.")
    else
      ataxia.armour.echo("Forgeweaver full plate: " .. (cfg.forgeweaver == false and "<red>OFF" or "<green>ON")
        .. "<plum>; pries <white>" .. tostring(cfg.forgeweaverPry or 2) .. "<plum> when full."
        .. " <grey>armour forgeweaver on|off|pry <n|type>")
    end
  elseif cmd == "bash" then
    local name = rest:lower()
    if name == "" then
      ataxia.armour.echo("Current bash profile: <white>" .. (ataxia.armour.config.bashProfile or "(none)"))
      return
    end
    if not ataxia.armour.config.profiles[name] then
      ataxia.armour.echo("Profile '" .. name .. "' not found.")
      return
    end
    ataxia.armour.config.bashProfile = name
    ataxia.armour.save()
    ataxia.armour.echo("Bash profile set to: <white>" .. name)
  elseif cmd == "pvp" then
    local name = rest:lower()
    if name == "" then
      ataxia.armour.echo("Current PvP profile: <white>" .. (ataxia.armour.config.pvpProfile or "(none)"))
      return
    end
    if not ataxia.armour.config.profiles[name] then
      ataxia.armour.echo("Profile '" .. name .. "' not found.")
      return
    end
    ataxia.armour.config.pvpProfile = name
    ataxia.armour.save()
    ataxia.armour.echo("PvP profile set to: <white>" .. name)
  elseif cmd == "show" then
    if rest == "" then
      ataxia.armour.listProfiles()
    else
      ataxia.armour.showProfile(rest)
    end
  elseif cmd == "morph" then
    ataxia.armour.morph(rest:lower())
  elseif cmd == "scan" then
    ataxia.armour.scan()
  elseif cmd == "probe" or cmd == "need" then
    ataxia.armour.inspect(rest)
  elseif cmd == "paragons" then
    ataxia.armour.showParagons()
  elseif cmd == "types" then
    ataxia.armour.showParagonTypes()
  elseif cmd == "help" or cmd == "?" then
    ataxia.armour.help()
  else
    -- Maybe it's a profile name with extra args? Try as profile
    if ataxia.armour.config.profiles[cmd] then
      ataxia.armour.swap(cmd)
    else
      ataxia.armour.echo("Unknown command: " .. cmd .. ". Type 'armour help' for usage.")
    end
  end
end

--------------------------------------------------------------------------------
-- INITIALIZATION
--------------------------------------------------------------------------------

-- Load config
ataxia.armour.load()
ataxia.armour.seedDefaults()
ataxia.armour.registerEvents()
local ownAtLoad = ownFile   -- the two saves below are ours, not the player's: seeded defaults stay seeded defaults

-- Re-resolve paragon names using lookup table (cleans up raw game names)
if ataxia.armour.config.paragons then
  local dirty = false
  for id, name in pairs(ataxia.armour.config.paragons) do
    local resolved = ataxia.armour.resolveParagonName(name)
    if resolved ~= name then
      ataxia.armour.config.paragons[id] = resolved
      dirty = true
    end
  end
  if dirty then ataxia.armour.save() end
end

-- Auto-detect armour type from class if unknown
if not ataxia.armour.config.currentArmourType then
  local detected = ataxia.armour.getArmourTypeForClass()
  if detected then
    ataxia.armour.config.currentArmourType = detected
    ataxia.armour.save()
  end
end
ownFile = ownAtLoad
