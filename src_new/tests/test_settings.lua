--- test_settings.lua
-- Tests for ataxia_saveSettings() in 001_Save_Load_Settings.lua.
-- Mocks all Mudlet I/O so tests run outside the client.

-- ─── Mock I/O ────────────────────────────────────────────────────────────────

getMudletHomeDir = function() return "/tmp/test_mudlet" end

local _saved = {}   -- in-memory "disk" for table.save / table.load

table.save = function(path, t)
  -- Deep-copy to mimic real serialization
  local function copy(src)
    if type(src) ~= "table" then return src end
    local dst = {}
    for k, v in pairs(src) do dst[copy(k)] = copy(v) end
    return dst
  end
  _saved[path] = copy(t)
end

table.load = function(path, t)
  if _saved[path] then
    for k, v in pairs(_saved[path]) do t[k] = v end
  end
end

io.exists = function(path) return _saved[path] ~= nil end

-- The REAL io.open is restored at the end of this file: test files share one Lua state, and this
-- mock (a write handle for any path opened without a mode) broke every later test that reads a
-- source file -- a trigger-pattern test in test_swarm_tactics found it (v4.7.321).
local _realOpen = io.open
io.open = function(path, mode)
  if mode == "r" or mode == "rb" then
    if not _saved[path] then return nil end
    -- A minimal handle whose read() returns a file that loads: the loader and the save check the
    -- bytes before they use a file (test_settings_damaged_file.lua).
    return { read = function() return 'return {{["__version"]=1}}' end, close = function() end }
  end
  -- Write mode — no-op handle
  return { write = function() end, close = function() end }
end

-- The loader's verdict compiles with loadfile, the reader of dofile (checkSaveFile): on this in-memory
-- disk a saved path gives a chunk that returns a saved table. The real one is restored at the end.
local _realLoadfile = loadfile
loadfile = function(path)
  if not _saved[path] then return nil, "cannot open " .. tostring(path) end
  return function() return { { __version = 1 } } end
end

ataxia_Echo = function() end   -- silence UI output during tests
ataxiaEcho  = function() end   -- NDB/extraction echo helper (used by ataxia_loadSettings)

-- deepcopy is a Mudlet global used by the load path's profile-backup restores.
deepcopy = function(src)
  local function copy(s)
    if type(s) ~= "table" then return s end
    local d = {}
    for k, v in pairs(s) do d[copy(k)] = copy(v) end
    return d
  end
  return copy(src)
end

-- ataxiaNDB_Install lives in another file (not loaded here). The load path only
-- calls it when there is genuinely no name database on disk or in backup; the
-- tests below avoid that branch, but stub it so an accidental hit is observable.
ataxiaNDB_Install = function() ataxiaNDB = { installed = true, players = {}, _installed_by_stub = true } end

-- ─── Reset namespaces ────────────────────────────────────────────────────────

ataxia         = { afflictions = {}, vitals = { bleed = 0 } }
ataxiaBasher   = nil
ataxiaNDB      = nil
ataxiaExtraction = nil
selfLimbDamage = nil
itemCatalog    = nil
ldm            = nil
_ataxia_backup = {}

dofile("src_new/scripts/levi_ataxia/levi/ataxia/001_Save_Load_Settings.lua")

-- ─── ataxia_saveSettings() ───────────────────────────────────────────────────

describe("ataxia_saveSettings()", function()
  it("returns false when ataxia.settings is nil", function()
    ataxia.settings = nil
    local result = ataxia_saveSettings()
    expect(result).toBeFalse()
  end)

  it("calls table.save for the main ataxia table when settings exist", function()
    _saved = {}
    ataxia.settings = { class = "Serpent", separator = "/" }
    ataxia_saveSettings()
    local found = false
    for path in pairs(_saved) do
      if path:find("ataxia") then found = true end
    end
    expect(found).toBeTrue()
  end)

  it("does not save basher when ataxiaBasher is nil", function()
    _saved = {}
    ataxia.settings = { class = "Serpent" }
    ataxiaBasher = nil
    ataxia_saveSettings()
    local basherSaved = false
    for path in pairs(_saved) do
      if path:find("basher") then basherSaved = true end
    end
    expect(basherSaved).toBeFalse()
  end)

  it("saves basher table when ataxiaBasher is populated", function()
    _saved = {}
    ataxia.settings = { class = "Serpent" }
    ataxiaBasher = { enabled = false, targetList = {} }
    ataxia_saveSettings()
    local found = false
    for path in pairs(_saved) do
      if path:find("basher") then found = true end
    end
    expect(found).toBeTrue()
  end)

  it("does not error when optional subsystems are absent", function()
    _saved = {}
    ataxia.settings  = { class = "Magi" }
    ataxiaBasher     = nil
    ataxiaNDB        = nil
    ataxiaExtraction = nil
    selfLimbDamage   = nil
    itemCatalog      = nil
    ldm              = nil
    -- Should complete without raising an error
    ataxia_saveSettings()
    expect(true).toBeTrue()
  end)

  it("populates _ataxia_backup.ataxia after saving", function()
    _saved = {}
    _ataxia_backup = {}
    ataxia.settings = { class = "Blademaster" }
    ataxia_saveSettings()
    -- table.load fills _ataxia_backup.ataxia from the just-saved file
    expect(type(_ataxia_backup.ataxia)).toBe("table")
  end)
end)

-- ─── ataxia_loadSettings() resilience ────────────────────────────────────────
-- Regression coverage for the qwp "NDB not loaded" bug: the load path used to set
-- ataxia.loaded early and run every sub-load in one un-isolated function, so a
-- corrupt basher/paths/extraction file could abort the whole load before the NDB
-- block ran, leaving ataxiaNDB nil forever.

local ATAXIA = "/tmp/test_mudlet/ataxia"
local BASHER = "/tmp/test_mudlet/basher"
local ANDB   = "/tmp/test_mudlet/andb"

local function freshLoadState()
  _saved         = {}
  _ataxia_backup = {}
  ataxia         = { afflictions = {}, vitals = { bleed = 0 } }
  ataxiaBasher   = nil
  ataxiaNDB      = nil
  ataxiaExtraction = nil
  selfLimbDamage = nil
  itemCatalog    = nil
  ldm            = nil
end

describe("ataxia_loadSettings()", function()
  it("loads the name database and marks loaded on a clean start", function()
    freshLoadState()
    _saved[ATAXIA] = { settings = { class = "Priest" } }
    _saved[ANDB]   = { installed = true, players = { Someone = { city = "Targossas" } } }

    ataxia_loadSettings()

    expect(type(ataxiaNDB)).toBe("table")
    expect(ataxiaNDB.players.Someone.city).toBe("Targossas")
    expect(ataxia.loaded).toBeTrue()
  end)

  -- `raid mindnet` (v4.7.472): the toggle flips nil to true, so an unseeded save's first toggle would
  -- say "Enabled" and change nothing. Every save before this has `raid = {}`.
  it("seeds raid.mindnet on an old save and keeps a saved off", function()
    freshLoadState()
    _saved[ATAXIA] = { settings = { class = "Monk", raid = {} } }
    ataxia_loadSettings()
    expect(ataxia.settings.raid.mindnet).toBeTrue()

    freshLoadState()
    _saved[ATAXIA] = { settings = { class = "Monk", raid = { mindnet = false } } }
    ataxia_loadSettings()
    expect(ataxia.settings.raid.mindnet).toBeFalse()
  end)

  -- A save taken during a CURINGSET LIST read holds `_csCallbacks` as an empty table. 009 would take
  -- it for a capture in flight and never read the list again.
  it("the curingset capture state in a save is dropped after the merge", function()
    freshLoadState()
    _saved[ATAXIA] = { settings = { class = "Monk" }, _csCallbacks = {}, _csLines = { "x" }, _csCollectT = 7,
      _csEndT = 8, _csTimer = 9 }
    ataxia_loadSettings()
    expect(ataxia._csCallbacks).toBeNil()
    expect(ataxia._csLines).toBeNil()
    expect(ataxia._csCollectT).toBeNil()
    expect(ataxia._csEndT).toBeNil()
    expect(ataxia._csTimer).toBeNil()
    expect(ataxia.settings.class).toBe("Monk")
  end)

  -- MNEMOSYNE RUN STATE MUST NOT SURVIVE A RELOAD (v4.7.299).
  --
  -- This is the SEAM test, and it is the point of the fix: `_clearStaleRun` having its own unit
  -- test in test_mnemosyne.lua proves only that the function works, not that anything calls it.
  -- That exact gap shipped once before -- v4.7.297's starvation path had a tested function and a
  -- caller that bypassed it, so the behaviour was unreachable in production while the suite
  -- stayed green.
  --
  -- It also pins the ORDERING, which is the subtle half. The reset has to run AFTER deepMerge,
  -- or it wipes fresh values and the stored ones land on top of it. The stub reads the run table
  -- at the moment it is called: seeing the STORED values there is what proves the ordering, and
  -- it simultaneously demonstrates the bug being fixed (that the values reach memory at all).
  it("wipes stale Mnemosyne run state that came back from disk", function()
    freshLoadState()
    -- Mirrors reality: the module is loaded (so the function exists) before settings load.
    local sawActive, sawRipple, sawBoss
    ataxia.mnemosyne = {
      run = { active = false, ripple = 0 },
      _clearStaleRun = function()
        sawActive = ataxia.mnemosyne.run.active
        sawRipple = ataxia.mnemosyne.run.ripple
        sawBoss   = ataxia.mnemosyne.run.boss
        ataxia.mnemosyne.run.active = false
        ataxia.mnemosyne.run.ripple = 0
        ataxia.mnemosyne.run.boss = nil
      end,
    }
    _saved[ATAXIA] = {
      settings = { class = "Bard" },
      mnemosyne = { run = { active = true, ripple = 30, boss = "Seasone the Industrious" } },
    }

    ataxia_loadSettings()

    -- The premise: this state really does come back from disk and win.
    expect(sawActive).toBeTrue()
    expect(sawRipple).toBe(30)
    expect(sawBoss).toBe("Seasone the Industrious")
    -- The fix: and the reset ran after it, not before.
    expect(ataxia.mnemosyne.run.active).toBeFalse()
    expect(ataxia.mnemosyne.run.ripple).toBe(0)
    expect(ataxia.mnemosyne.run.boss).toBeNil()
  end)

  -- ...AND THE TRACKER QUEUE MUST BE RESUMED AFTER THE MERGE (v4.7.336).
  --
  -- The seam again, for the HTTP client: `_resumeQueue` has its own tests in test_mnemosyne.lua,
  -- and none of them prove the loader calls it. The live save carried `_busy = true` with 711
  -- queued requests; the stub must SEE both when it runs, which is what proves it runs after
  -- deepMerge (the script body's own call already ran, on an empty queue, before the merge).
  it("resumes the Mnemosyne HTTP queue that came back from disk", function()
    freshLoadState()
    local sawBusy, sawQueued, why
    ataxia.mnemosyne = {
      run = { active = false, ripple = 0 },
      _queue = {},
      _busy = false,
      _resumeQueue = function(w)
        why = w
        sawBusy = ataxia.mnemosyne._busy
        sawQueued = #ataxia.mnemosyne._queue
        ataxia.mnemosyne._busy = false
      end,
    }
    _saved[ATAXIA] = {
      settings = { class = "Bard" },
      mnemosyne = {
        _busy = true,
        _queue = { { endpoint = "/death", payload = { killer = "a fairy" } },
                   { endpoint = "/run_start", payload = {} } },
      },
    }

    ataxia_loadSettings()

    expect(sawBusy).toBeTrue()          -- the premise: the wedge really does come back
    expect(sawQueued).toBe(2)
    expect(why).toBe("restored from disk")
    expect(ataxia.mnemosyne._busy).toBeFalse()
  end)

  it("still loads the name database when an earlier sub-load throws", function()
    freshLoadState()
    _saved[ATAXIA] = { settings = { class = "Serpent" } }
    _saved[BASHER] = { enabled = true }
    _saved[ANDB]   = { installed = true, players = { Keeper = { city = "Mhaldor" } } }

    -- Simulate a corrupt basher file: table.load throws the first time it is read.
    local realLoad = table.load
    local threw = false
    table.load = function(path, t)
      if path:find("basher") and not threw then
        threw = true
        error("simulated corrupt basher file")
      end
      return realLoad(path, t)
    end

    ataxia_loadSettings()
    table.load = realLoad

    -- NDB block runs despite the earlier failure, and the load completes.
    expect(type(ataxiaNDB)).toBe("table")
    expect(ataxiaNDB.players.Keeper.city).toBe("Mhaldor")
    expect(ataxia.loaded).toBeTrue()
  end)

  it("does not overwrite the on-disk name database when its own load throws", function()
    freshLoadState()
    _saved[ATAXIA] = { settings = { class = "Magi" } }
    _saved[ANDB]   = { installed = true, players = { Archivist = { city = "Cyrene" } } }

    -- andb is present but unreadable: table.load throws only for it.
    local realLoad = table.load
    table.load = function(path, t)
      if path:find("andb") then error("simulated corrupt andb file") end
      return realLoad(path, t)
    end

    ataxia_loadSettings()
    table.load = realLoad

    -- Must NOT install an empty DB over the good file: ataxiaNDB stays nil (so the
    -- save guard `if ataxiaNDB then` skips it) and the disk file is preserved intact.
    expect(ataxiaNDB).toBeNil()
    expect(_saved[ANDB].players.Archivist.city).toBe("Cyrene")
  end)

  it("loads without stack-overflowing when the saved data has a cyclic reference", function()
    -- Regression for the real "NDB not loaded" root cause: deepMerge in mergeLoad had
    -- no cycle guard, so a cyclic/self-referential saved table recursed forever ->
    -- stack overflow -> the whole loader aborted before the NDB block.
    freshLoadState()
    ataxia = { afflictions = {}, vitals = { bleed = 0 } }
    ataxia.selfref = ataxia                       -- live parallel cycle -> deepMerge recurses into it
    local loaded = { settings = { class = "Serpent" } }
    loaded.selfref = loaded                       -- cyclic saved data
    _saved[ATAXIA] = loaded
    _saved[ANDB]   = { installed = true, players = { Cyclist = { city = "Hashan" } } }

    -- Neutralize the cycle-unsafe mock serializer for the end-of-load save so this
    -- test isolates the loader's deepMerge, not the mock's table.save.
    local realSave = table.save
    table.save = function() end

    ataxia_loadSettings()                          -- must return, not stack overflow

    table.save = realSave

    expect(ataxia.loaded).toBeTrue()
    expect(type(ataxiaNDB)).toBe("table")
    expect(ataxiaNDB.players.Cyclist.city).toBe("Hashan")
  end)

  it("still loads NDB when the main-settings load itself throws", function()
    freshLoadState()
    _saved[ATAXIA] = { settings = { class = "Sylvan" } }
    _saved[ANDB]   = { installed = true, players = { Survivor = { city = "Eleusis" } } }

    -- Main ataxia file read throws once (e.g. a bad merge). The pcall around the
    -- main-settings load must keep the loader going so NDB still loads.
    local realLoad = table.load
    local threw = false
    table.load = function(path, t)
      if path:find("ataxia") and not path:find("andb") and not threw then
        threw = true
        error("simulated main-settings load failure")
      end
      return realLoad(path, t)
    end

    ataxia_loadSettings()
    table.load = realLoad

    expect(type(ataxiaNDB)).toBe("table")
    expect(ataxiaNDB.players.Survivor.city).toBe("Eleusis")
  end)

  it("does not pollute a live GUI object with a stale serialized snapshot", function()
    -- GUI objects (e.g. ataxia.mnemosyne.map.window) live in the saved `ataxia`
    -- namespace, so a stale serialized snapshot is on disk. deepMerge must leave the
    -- live Geyser object untouched -- merging the snapshot pollutes its windowList
    -- with plain-table children, so container:hide()/show() later crashes.
    freshLoadState()
    ataxia = { afflictions = {}, vitals = { bleed = 0 } }
    local liveWindow = setmetatable(
      { windowList = { realChild = { name = "real" } }, hide = function() end, show = function() end },
      {})
    ataxia.gui = { window = liveWindow }
    _saved[ATAXIA] = { gui = { window = { windowList = { staleChild = { name = "stale" } } } } }
    _saved[ANDB]   = { installed = true, players = {} }

    local realSave = table.save
    table.save = function() end
    ataxia_loadSettings()
    table.save = realSave

    expect(ataxia.gui.window).toBe(liveWindow)                 -- same object, not replaced
    expect(ataxia.gui.window.windowList.staleChild).toBeNil()  -- not polluted
    expect(ataxia.gui.window.windowList.realChild.name).toBe("real")
    expect(ataxia.loaded).toBeTrue()
  end)

  it("does not restore a serialized GUI snapshot into a fresh/empty key", function()
    -- Cells (labels) start as an empty {} at load, so a saved snapshot would hit the
    -- assign branch and become a methodless table. It must be skipped; plain sibling
    -- data must still load normally (no false positive).
    freshLoadState()
    ataxia = { afflictions = {}, vitals = { bleed = 0 } }
    ataxia.map = { cells = {} }
    _saved[ATAXIA] = { map = {
      cells = { cell1 = { type = "label", stylesheet = "x", container = { name = "c" } } },
      cfg   = { zoom = 3 },
    } }
    _saved[ANDB] = { installed = true, players = {} }

    local realSave = table.save
    table.save = function() end
    ataxia_loadSettings()
    table.save = realSave

    expect(ataxia.map.cells.cell1).toBeNil()   -- GUI snapshot skipped
    expect(ataxia.map.cfg.zoom).toBe(3)        -- plain data still loaded
  end)

  it("strips GUI snapshots nested inside a wholesale-assigned subtree", function()
    -- ataxia.bars doesn't exist at load, so the whole subtree is assigned at once;
    -- the recursive pre-strip must still remove the nested window snapshot while
    -- keeping sibling data (the per-key deepMerge guard alone would miss this).
    freshLoadState()
    ataxia = { afflictions = {}, vitals = { bleed = 0 } }
    _saved[ATAXIA] = { bars = {
      hp = { window = { nestedLabels = { l1 = { name = "x" } } }, max = 100 },
    } }
    _saved[ANDB] = { installed = true, players = {} }

    local realSave = table.save
    table.save = function() end
    ataxia_loadSettings()
    table.save = realSave

    expect(ataxia.bars.hp.window).toBeNil()   -- nested GUI snapshot stripped
    expect(ataxia.bars.hp.max).toBe(100)      -- sibling data kept
  end)

  it("saveSettings strips live GUI objects from the serialized data", function()
    _saved = {}
    _ataxia_backup = {}
    ataxiaBasher, ataxiaNDB, ataxiaExtraction, selfLimbDamage, itemCatalog, ldm = nil, nil, nil, nil, nil, nil
    ataxia = { settings = { class = "Serpent" }, mnemosyne = { map = {} } }
    ataxia.mnemosyne.map.window = setmetatable(
      { windowList = {}, hide = function() end, show = function() end }, {})
    ataxia.mnemosyne.map.rooms = { r1 = { num = 1 } }

    ataxia_saveSettings()

    local savedAtaxia
    for path, data in pairs(_saved) do
      if path:find("ataxia") and not path:find("andb") then savedAtaxia = data end
    end
    expect(type(savedAtaxia)).toBe("table")
    expect(savedAtaxia.mnemosyne.map.window).toBeNil()      -- live GUI object stripped
    expect(savedAtaxia.mnemosyne.map.rooms.r1.num).toBe(1)  -- data kept
    expect(savedAtaxia.settings.class).toBe("Serpent")
  end)
end)

-- ─── The logout save (2026-12-21) ────────────────────────────────────────────
-- It was a one-shot handler: after three reimports the first logout saved four times, and the next one not at all.
-- The registration rules are Mudlet's own (mudlet_events.lua).
describe("the logout save runs once at each disconnect", function()
  local SCRIPT = "src_new/scripts/levi_ataxia/levi/ataxia/001_Save_Load_Settings.lua"

  local function withLogouts(gmcpValue, fn)
    local realRegister, realSave, realGmcp, realEcho, realShow =
      registerAnonymousEventHandler, table.save, gmcp, ataxia_Echo, showHandlerError
    local events = dofile("src_new/tests/mudlet_events.lua").new()
    local saves, said, errors = 0, {}, {}
    registerAnonymousEventHandler = events.register
    showHandlerError = function(_, err) errors[#errors + 1] = tostring(err) end
    ataxia_Echo = function(t) said[#said + 1] = t end
    gmcp = gmcpValue
    table.save = function(path, t)
      if path:sub(-6) == "ataxia" then saves = saves + 1 end
      return realSave(path, t)
    end
    ataxia = { settings = { class = "Serpent" } }
    local ok, err = pcall(fn, function()
      saves, said = 0, {}
      events.raise("sysDisconnectionEvent")
      return saves, table.concat(said, "\n"), errors
    end)
    registerAnonymousEventHandler, table.save, gmcp, ataxia_Echo, showHandlerError =
      realRegister, realSave, realGmcp, realEcho, realShow
    if not ok then error(err, 0) end
  end

  it("once at the first and once at the second logout, after a load and three reimports", function()
    withLogouts({ Char = { Name = { name = "Someone" } } }, function(logout)
      for _ = 1, 4 do dofile(SCRIPT) end
      local n, said = logout()
      expect(n).toBe(1)
      expect(said:find("Nap time. Don't come back soon, Someone.", 1, true) ~= nil).toBeTrue()
      expect((logout())).toBe(1)
      expect((logout())).toBe(1)
    end)
  end)

  it("a link that drops before the character is known saves and raises nothing", function()
    withLogouts({}, function(logout)
      dofile(SCRIPT)
      local n, _, errors = logout()
      expect(n).toBe(1)
      expect(#errors).toBe(0)
    end)
  end)
end)

-- ─── No id of a session in the name database (2026-12-21) ─────────────────────
-- The file held 2,523 trigger ids, and the login of the next session killed whatever had those numbers.
describe("the name database keeps no trigger, timer or stopwatch id of another session", function()
  local ANDB = "/tmp/test_mudlet/andb"
  local HIGHLIGHT = "src_new/scripts/levi_ataxia/levi/ataxia/ataxia_ndb/004_ataxiaNDB_Highlighting.lua"
  local IDS = { "_honoursQueueTimer", "_refreshPollTimer", "_watcher", "_highlightHandlerId" }

  -- A new session: nothing loaded, and killTrigger and tempTrigger say what they were asked.
  local function session(fn)
    local realKill, realTemp, realSaved, realBackup = killTrigger, tempTrigger, _saved, _ataxia_backup
    local killed, nextId = {}, 100
    killTrigger = function(id) killed[#killed + 1] = id end
    tempTrigger = function() nextId = nextId + 1; return nextId end
    ataxia = { afflictions = {}, vitals = { bleed = 0 } }
    ataxiaNDB, _saved, _ataxia_backup = nil, { ["/tmp/test_mudlet/ataxia"] = {} }, {}
    dofile(HIGHLIGHT)
    local ok, err = pcall(fn, killed)
    killTrigger, tempTrigger, _saved, _ataxia_backup = realKill, realTemp, realSaved, realBackup
    if not ok then error(err, 0) end
  end

  local function oldData()
    return { installed = true, highlightNames = true, highlighting = { Rogues = "a_brown" }, cityEnemies = {}, divine = {}, notPlayers = {},
      players = { Alpha = { name = "Alpha", city = "None" } }, highlightTriggers = { Alpha = 5, Bravo = 6 }, _honoursQueueTimer = 7,
      _refreshPollTimer = 8, _watcher = 4, _highlightHandlerId = 1451, _honoursQueue = { "Charlie" } }
  end

  it("a file with old ids: the first highlights of the session kill nothing, and the players are there", function()
    session(function(killed)
      _saved[ANDB] = oldData()
      ataxia_loadSettings()
      expect(ataxiaNDB.players.Alpha.name).toBe("Alpha")
      expect(ataxiaNDB._honoursQueue[1]).toBe("Charlie")
      for _, k in ipairs(IDS) do expect(ataxiaNDB[k]).toBeNil() end
      ataxiaNDB_loadHighlights()
      expect(#killed).toBe(0)
      expect(ataxiaNDB.highlightTriggers.Alpha).toBe(101)
    end)
  end)

  it("the profile backup with old ids: the same", function()
    session(function(killed)
      _ataxia_backup = { ndb = oldData() }
      ataxia_loadSettings()
      expect(ataxiaNDB.players.Alpha.name).toBe("Alpha")
      for _, k in ipairs(IDS) do expect(ataxiaNDB[k]).toBeNil() end
      ataxiaNDB_loadHighlights()
      expect(#killed).toBe(0)
    end)
  end)

  it("a file that cannot be read, and the backup with old ids: the same", function()
    session(function(killed)
      _saved[ANDB] = oldData()
      _ataxia_backup = { ndb = oldData() }
      local realLoad = table.load
      table.load = function(path, t)
        if path == ANDB then error("cannot read it") end
        return realLoad(path, t)
      end
      local ok, err = pcall(ataxia_loadSettings)
      table.load = realLoad
      expect(tostring(err)).toBe("nil")
      expect(ok).toBeTrue()
      for _, k in ipairs(IDS) do expect(ataxiaNDB[k]).toBeNil() end
      ataxiaNDB_loadHighlights()
      expect(#killed).toBe(0)
    end)
  end)

  it("a second load and a second login of the same session kill the session's own triggers", function()
    session(function(killed)
      _saved[ANDB] = oldData()
      ataxia_loadSettings()
      ataxiaNDB_loadHighlights()
      ataxia_loadSettings() -- a reimport: `ataxia.loaded` is true, so nothing is read
      expect(ataxiaNDB.highlightTriggers.Alpha).toBe(101)
      ataxiaNDB_loadHighlights()
      expect(#killed).toBe(1)
      expect(killed[1]).toBe(101)
    end)
  end)

  it("a save writes no id, keeps every other key, and leaves the live table alone", function()
    session(function()
      ataxia.settings = { class = "Serpent" }
      ataxiaNDB = oldData()
      ataxia_saveSettings(false)
      local file = _saved[ANDB]
      expect(next(file.highlightTriggers)).toBeNil()
      for _, k in ipairs(IDS) do expect(file[k]).toBeNil() end
      for k in pairs(oldData()) do
        local id = k == "highlightTriggers"
        for _, name in ipairs(IDS) do id = id or name == k end
        if not id then expect(file[k] ~= nil).toBeTrue() end
      end
      expect(file.players.Alpha.city).toBe("None")
      expect(ataxiaNDB.highlightTriggers.Alpha).toBe(5)
      expect(ataxiaNDB._honoursQueueTimer).toBe(7)
    end)
  end)
end)

-- ─── A hunt saves without the name database, and once at its end (2026-12-21) ─
describe("the save of a hunt", function()
  local HUNT = "src_new/scripts/levi_ataxia/levi/ataxia/genrunning/003_Engaged_Disengage.lua"
  local ANDB = "/tmp/test_mudlet/andb"
  local STUBS = { "disableTimer", "enableTimer", "disableTrigger", "enableTrigger", "ataxiaBasher_alert", "lockRoom", "search_targets", "send",
    "startStopWatch", "ataxiaBasher_knightWield" }
  local KEEP = { "gmcp", "ataxiaTemp", "ataxiaBasher", "ataxiaNDB", "ataxiagui", "zgui", "tempTimer", "killTimer", "bashWatcher", "getCurExp",
    "getCurGold", "ataxia_isClass", "ataxia_lilyDrop", "ataxia_isMaintainer", "autoHarvesting", "autoExtracting", "autoBashRotation", "createStopWatch",
    "stopStopWatch", "registerAnonymousEventHandler", "basher_engaged", "basher_disengaged", "ataxiaBasher_syncLineTriggers",
    "toggleAutoBashRotation", "autoMoveAndBash", "_ataxia_backup" }

  -- fn(writes, timers, events): writes = the files written, in order; events = Mudlet's rules with the hunt's own handlers.
  local function hunt(fn)
    local old = {}
    for _, k in ipairs(STUBS) do old[k] = { _G[k] }; _G[k] = function() end end
    for _, k in ipairs(KEEP) do old[k] = { _G[k] } end
    local realSave, realSaved = table.save, _saved
    local writes, timers = {}, {}
    _saved, _ataxia_backup = {}, {}
    table.save = function(path, t) writes[#writes + 1] = path:match("[^/]+$"); return realSave(path, t) end
    tempTimer = function(d, f) timers[#timers + 1] = { d = d, f = f }; return #timers end
    killTimer = function(id) timers[id].dead = true end
    local events = dofile("src_new/tests/mudlet_events.lua").new()
    registerAnonymousEventHandler = events.register
    gmcp = { Char = { Name = { name = "Someone" }, Status = { class = "Runewarden", level = "100", gold = "5" }, Vitals = {} },
      Room = { Info = { area = "the Test Wood", num = 10 } } }
    ataxia = { settings = { class = "Runewarden", weapons = {} }, usegui = false, vitals = {}, afflictions = {}, defences = {} }
    ataxiaTemp, zgui, bashWatcher = { class = "runewarden" }, { bwindow = { console = { clear = function() end } } }, 1
    createStopWatch, stopStopWatch = function() return 1 end, function() return 60 end
    getCurExp, getCurGold, autoBashRotation, ataxia_lilyDrop = "100", "5", false, nil
    ataxia_isClass = function() return false end
    ataxiaBasher = { enabled = true, autoLearn = true, manual = true }
    ataxiaNDB = { players = { Alpha = { name = "Alpha", city = "None" } } }
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/001_Save_Load_Settings.lua")
    dofile(HUNT)
    local ok, err = pcall(fn, writes, timers, events)
    table.save, _saved = realSave, realSaved
    for k, v in pairs(old) do _G[k] = v[1] end
    if not ok then error(err, 0) end
  end
  local function count(list, what) local n = 0; for _, x in ipairs(list) do if x == what then n = n + 1 end end; return n end
  local function runTimers(timers)
    for i = 1, #timers do local t = timers[i]; if not t.dead then t.dead = true; t.f() end end
  end

  it("the start: every file but the database, which is not opened", function()
    hunt(function(writes, _, events)
      _saved[ANDB] = { players = {} }
      local realOpen, opened = io.open, 0
      io.open = function(path, mode) if path:find("andb", 1, true) then opened = opened + 1 end; return realOpen(path, mode) end
      events.raise("basher enabled")
      io.open = realOpen
      expect(count(writes, "ataxia")).toBe(1)
      expect(count(writes, "basher")).toBe(1)
      expect(count(writes, "andb")).toBe(0)
      expect(opened).toBe(0)
    end)
  end)

  it("a death ends the hunt twice: one save, 1 s later, with what the second end put back", function()
    hunt(function(writes, timers, events)
      ataxiaBasher.enabled = false
      events.raise("basher disabled")
      ataxiaBasher.autoLearn, ataxiaBasher.manual = false, false -- mnemosyne/008 M._exploreStop puts the player's own back
      events.raise("basher disabled")
      expect(#writes).toBe(0)
      runTimers(timers)
      expect(count(writes, "ataxia")).toBe(1)
      expect(count(writes, "basher")).toBe(1)
      expect(count(writes, "andb")).toBe(0)
      expect(_saved["/tmp/test_mudlet/basher"].autoLearn).toBeFalse()
      expect(_saved["/tmp/test_mudlet/basher"].manual).toBeFalse()
      expect(ataxiaTemp.huntSaveT).toBeNil()
    end)
  end)

  it("a new hunt in that second: its own save is the only one", function()
    hunt(function(writes, timers, events)
      events.raise("basher disabled")
      events.raise("basher enabled")
      runTimers(timers)
      expect(count(writes, "ataxia")).toBe(1)
    end)
  end)

  it("a player record changed in the hunt reaches the disk by a plain save, and by the logout", function()
    hunt(function(_, timers, events)
      ataxiaNDB.players.Alpha.city = "Hashan"
      events.raise("basher disabled")
      runTimers(timers)
      expect(_saved[ANDB]).toBeNil()
      ataxia_saveSettings(false)
      expect(_saved[ANDB].players.Alpha.city).toBe("Hashan")
      ataxiaNDB.players.Alpha.city = "Cyrene"
      events.raise("sysDisconnectionEvent")
      expect(_saved[ANDB].players.Alpha.city).toBe("Cyrene")
      expect(_ataxia_backup.ndb.players.Alpha.city).toBe("Cyrene")
    end)
  end)
end)

-- ─── What the player types into the name database (review of 2026-12-21) ──────
-- A hunt no longer writes the database, and a note or a colour comes back from no API: each alias saves by itself.
describe("a note, a colour and the enemy options are on disk right after the alias", function()
  local DIR = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"
  local HIGHLIGHT = "src_new/scripts/levi_ataxia/levi/ataxia/ataxia_ndb/004_ataxiaNDB_Highlighting.lua"
  local ANDB = "/tmp/test_mudlet/andb"
  local KEEP = { "ataxia", "ataxiaNDB", "ataxiaBasher", "matches", "color_table", "cecho", "killTrigger", "tempTrigger", "tempTimer", "_ataxia_backup",
    "ataxiaNDB_Exists", "ataxiaNDB_Unhighlight", "ataxiaNDB_enemyHighlights", "ataxiaNDB_loadHighlights", "ataxiaNDB_addHighlight",
    "ataxiaNDB_updateHighlights", "ataxiaNDB_highlightName", "ataxiaNDB_highlight" }

  -- The alias as the player types it: its own regex takes the line, then its own body runs.
  local function typed(file, line)
    local f = assert(_realOpen(DIR .. file, "r"))
    local src = f:read("*a"); f:close()
    local regex = assert(src:match("\nregex: ([^\r\n]+)"))
    local pattern = regex:gsub("%([%a|]+|%a+%)", "(%%a+)"):gsub("\\w", "[%%w_]"):gsub("\\d", "%%d")
    local got = { line:match(pattern) }
    if #got == 0 then error(regex .. " does not take: " .. line, 0) end
    matches = { line, unpack(got) }
    assert(loadstring(src:match("%]%]%-%-\r?\n(.*)$"), file))()
  end

  local function database(fn)
    local old, realSaved, realContains = {}, _saved, table.contains
    for _, k in ipairs(KEEP) do old[k] = { _G[k] } end
    _saved, _ataxia_backup = {}, {}
    cecho, tempTimer = function() end, function() return 1 end
    tempTrigger = function() return 100 end
    killTrigger = function(id) if type(id) ~= "number" then error("killTrigger: bad argument #1") end end -- as Mudlet does
    table.contains = function(t, x)
      for k, v in pairs(t) do if k == x or v == x then return true end end
      return false
    end
    color_table = { red = { 255, 0, 0 } }
    ataxia, ataxiaBasher = { settings = { class = "Serpent" } }, nil
    ataxiaNDB = { players = { Alpha = { name = "Alpha", city = "Hashan" } }, highlighting = { Rogues = "a_brown", Hashan = "blue" }, highlightNames = true,
      highlightPriority = "city", enemySettings = {}, cityEnemies = {}, highlightTriggers = { Alpha = 5 } }
    dofile(HIGHLIGHT)
    ataxiaNDB_Exists = function(name) return ataxiaNDB.players[name] ~= nil end
    local ok, err = pcall(fn)
    _saved, table.contains = realSaved, realContains
    for k, v in pairs(old) do _G[k] = v[1] end
    if not ok then error(err, 0) end
  end
  local function disk() return _saved[ANDB] or {} end

  it("an noteadd and an noteremove", function()
    database(function()
      typed("notes/001_Add_Note.lua", "an noteadd alpha never trust him")
      expect(((disk().player_Notes or {}).Alpha or {})[1]).toBe("never trust him")
      typed("notes/002_Remove_Note.lua", "an noteremove alpha 1")
      expect(#disk().player_Notes.Alpha).toBe(0)
    end)
  end)

  it("highlight <name> <colour>, and none", function()
    database(function()
      typed("configs/006_Highlight_Irrespective_of_NDB.lua", "highlight alpha red")
      expect((disk().special or {}).Alpha).toBe("red")
      typed("configs/006_Highlight_Irrespective_of_NDB.lua", "highlight alpha none")
      expect(disk().special.Alpha).toBeNil()
    end)
  end)

  it("highlight <name> none while no name is highlighted: no error, and it is saved", function()
    database(function()
      ataxiaNDB.special, ataxiaNDB.highlightTriggers = { Alpha = "red" }, {}
      typed("configs/006_Highlight_Irrespective_of_NDB.lua", "highlight alpha none")
      expect(_saved[ANDB] ~= nil).toBeTrue()
      expect(disk().special.Alpha).toBeNil()
    end)
  end)

  it("anhl <city> <colour>", function()
    database(function()
      typed("configs/002_Set_Colours_of_Orgs.lua", "anhl hashan red")
      expect((disk().highlighting or {}).Hashan).toBe("red")
    end)
  end)

  it("an prio and aneh", function()
    database(function()
      typed("configs/004_Set_Highlight_Prioritiy.lua", "an prio enemies")
      expect(disk().highlightPriority).toBe("enemies")
      typed("configs/005_Toggle_Options_For_Enemy_Highlighting.lua", "aneh b")
      expect(disk().enemySettings.bold).toBeTrue()
    end)
  end)
end)

-- Restore the real io.open and loadfile for whoever runs after us (see the note on the mock).
io.open = _realOpen
loadfile = _realLoadfile
