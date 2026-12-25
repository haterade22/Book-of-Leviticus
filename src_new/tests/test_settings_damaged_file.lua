--- test_settings_damaged_file.lua -- a settings file that exists but does not load (2026-12-03).
---
--- Before: the loader took a file because it existed. A cut or empty file then gave defaults, and the next
--- save copied the bad file over the good `.bak` and wrote the defaults over the file: both copies gone.
--- Now a file that does not load falls back to its `.bak`, the save never copies it over the `.bak`, and
--- it is kept as `<name>.damaged`.
---
--- The real settings save and loader (001) run here, on real files in a temporary folder. `table.save`
--- and `table.load` work like Mudlet's (mudlet-lua Other.lua): the file is `return {<table>, ...}`,
--- the load is a dofile, so a cut file raises and an empty one loads nothing without an error.

require("mock_mudlet")

local SCRIPT = "src_new/scripts/levi_ataxia/levi/ataxia/001_Save_Load_Settings.lua"
local SAVED = {}
local function setGlobal(name, value)
  if SAVED[name] == nil then SAVED[name] = { v = _G[name] } end
  _G[name] = value
end
local realSave, realLoad, realExists, realOpen = table.save, table.load, io.exists, io.open

-- A writable place on every runtime (test_fight_log.lua): lua5.1's os.tmpname() can name the drive root.
local BASE = os.tmpname()
if BASE:sub(1, 1) == "\\" and BASE:sub(2, 2) ~= "\\" then
  local d = os.getenv("TEMP") or os.getenv("TMP")
  if d then BASE = d .. BASE end
end
os.remove(BASE)
local HOME = BASE:gsub("%.+$", "") .. "_levi_dmg"
-- The script asks for <home><sep><name>; the files are <HOME><name>, so the test needs no folder.
local function flat(p)
  if p:sub(1, #HOME) == HOME then
    local rest = p:sub(#HOME + 1)
    if rest:sub(1, 1) == "/" or rest:sub(1, 1) == "\\" then return HOME .. rest:sub(2) end
  end
  return p
end
local function path(name) return HOME .. name end
local SEP = HOME:sub(1, 1) == "/" and "/" or "\\" -- the script's own rule

local NAMES = { "ataxia", "basher", "basherpaths", "andb", "extractLocations", "slcconfig", "armourconfig" }
local function clean()
  for _, n in ipairs(NAMES) do
    for _, ext in ipairs({ "", ".bak", ".damaged", ".bak.bak", ".damaged.bak", ".bak.damaged", ".damaged.2", ".bak.damaged.2" }) do os.remove(path(n .. ext)) end
  end
end

local function text(v)
  if type(v) ~= "table" then return type(v) == "string" and string.format("%q", v) or tostring(v) end
  local o = {}
  for k, x in pairs(v) do
    if type(x) ~= "function" then o[#o + 1] = "[" .. text(k) .. "]=" .. text(x) end
  end
  return "{" .. table.concat(o, ",") .. "}"
end
local cutSave -- a name: table.save writes only the first half of that file (a client stopped in the write)
local emptySave -- a name: table.save writes an EMPTY file (a write that never got its bytes out)
table.save = function(p, t)
  local s = "return {" .. text(t) .. "}"
  if cutSave and p:find(cutSave, 1, true) then s = s:sub(1, math.floor(#s / 2)) end
  if emptySave and p:sub(-#emptySave) == emptySave then s = "" end
  local f = assert(realOpen(flat(p), "w"))
  f:write(s)
  f:close()
  return true
end
-- copied from Mudlet 5.1.1 Other.lua (table.unpickle); restored at the end of the file
local realUnpickle = table.unpickle
local function mudletUnpickle( t, tables, tcopy, pickled )
  pickled = pickled or {}
  pickled[t] = tcopy
  for i, v in pairs( t ) do
    local i2 = i
    if type( i ) == "table" then
      local pointer = tables[ i[1] ]
      if pickled[pointer] then
        i2 = pickled[pointer]
      else
        i2 = {}
        mudletUnpickle( pointer, tables, i2, pickled )
      end
    end
    local v2 = v
    if type( v ) == "table" then
      local pointer = tables[ v[1] ]
      if pickled[pointer] then
        v2 = pickled[pointer]
      else
        v2 = {}
        mudletUnpickle( pointer, tables, v2, pickled )
      end
    end
    tcopy[i2] = v2
  end
end
-- Mudlet's: `local tables = dofile(sfile); if tables then table.unpickle(tables[1], ...) end`
table.load = function(p, into)
  local tables = dofile(flat(p))
  if tables then
    for k, v in pairs(tables[1]) do into[k] = v end
  end
end
io.exists = function(p)
  local f = realOpen(flat(p), "r")
  if f then f:close() end
  return f ~= nil
end
io.open = function(p, mode) return realOpen(type(p) == "string" and flat(p) or p, mode) end
-- The verdict reads as dofile does (loadfile, text mode): the same file, through the test's flat path.
local realLoadfile = loadfile
setGlobal("loadfile", function(p) return realLoadfile(type(p) == "string" and flat(p) or p) end)

local function read(name)
  local f = realOpen(path(name), "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end
local function write(name, s)
  local f = assert(realOpen(path(name), "wb"))
  f:write(s)
  f:close()
end
local function disk(name) return dofile(path(name))[1] end
local function cut(name) local s = read(name); write(name, s:sub(1, math.floor(#s / 2))) end

local said = {}
local function heard(s) return table.concat(said, "\n"):find(s, 1, true) ~= nil end
setGlobal("getMudletHomeDir", function() return HOME end)
setGlobal("ataxia_Echo", function(m) said[#said + 1] = m end)
setGlobal("ataxiaEcho", function(m) said[#said + 1] = m end)
setGlobal("ataxiaNDB_Install", function() ataxiaNDB = { installed = true, players = {}, fresh = true } end)
setGlobal("deepcopy", function(src)
  local function copy(s)
    if type(s) ~= "table" then return s end
    local d = {}
    for k, v in pairs(s) do d[copy(k)] = copy(v) end
    return d
  end
  return copy(src)
end)
for _, n in ipairs({ "ataxia", "ataxiaBasher", "ataxiaBasherPaths", "ataxiaNDB", "ataxiaExtraction", "selfLimbDamage",
                     "itemCatalog", "ldm", "_ataxia_backup", "ataxiaTemp", "ataxia_saveSettings", "ataxia_loadSettings",
                     "ataxia_defaultSettings", "ataxia_mapperStub", "ataxiaBasher_berserkersEdgeRevert" }) do
  setGlobal(n, nil)
end

-- What the profile held: every file and its `.bak` are good, and they hold this.
local function goodProfile()
  ataxia = { settings = { class = "Magi", defences = { current = "", defup = { magi = { "x" } }, keepup = {} } } }
  ataxiaBasher = { marker = "basher" }
  ataxiaBasherPaths = { marker = "paths" }
  ataxiaNDB = { installed = true, players = { Keeper = { city = "Mhaldor" } } }
  ataxiaExtraction = { marker = "extraction" }
  selfLimbDamage = { config = { marker = "slc" } }
  _ataxia_backup = {}
  ataxia_saveSettings(false)
  ataxia_saveSettings(false) -- the second save makes each `.bak`
end

-- Mudlet starts: the scripts load (nothing is loaded yet), then the loader runs and saves at its end.
local function start()
  said = {}
  ataxia = { settings = nil }
  ataxiaBasher, ataxiaBasherPaths, ataxiaNDB, ataxiaExtraction = nil, nil, nil, nil
  selfLimbDamage = { config = {} }
  _ataxia_backup = {}
  dofile(SCRIPT)
  ataxia_loadSettings()
end

local ok, err = pcall(function()
describe("a settings file that exists but does not load", function()
  it("a cut settings file: the .bak is read, the bad file is kept, and the .bak stays good", function()
    clean(); dofile(SCRIPT); goodProfile()
    cut("ataxia")
    local bad = read("ataxia")
    start()
    expect(ataxia.settings.class).toBe("Magi")                 -- the .bak was read
    expect(ataxia.settings.defences.defup.magi[1]).toBe("x")
    expect(heard("Save file " .. HOME .. SEP .. "ataxia does not load")).toBeTrue()
    expect(heard("using backup: " .. HOME .. SEP .. "ataxia.bak")).toBeTrue()
    -- the loader's own save: the bad file is kept, not copied over the .bak
    expect(read("ataxia.damaged")).toBe(bad)
    expect(disk("ataxia.bak").settings.class).toBe("Magi")
    expect(disk("ataxia").settings.class).toBe("Magi")         -- the file is good again
    ataxia_saveSettings(false)
    expect(disk("ataxia.bak").settings.defences.defup.magi[1]).toBe("x")
  end)

  it("both copies cut: no first start, no advice to type atinstall; the way to the kept file is named", function()
    clean(); dofile(SCRIPT); goodProfile()
    cut("ataxia"); cut("ataxia.bak")
    local bad = read("ataxia")
    start()
    expect(heard("first start")).toBeFalse()
    expect(heard("neither the file nor its .bak loads")).toBeTrue()
    expect(heard("ataxia.damaged")).toBeTrue(); expect(heard("Do not type atinstall")).toBeTrue()
    expect(read("ataxia.damaged")).toBe(bad)
    expect(heard("ataxia.bak.damaged")).toBeTrue(); expect(read("ataxia.bak.damaged") ~= nil).toBeTrue()
    -- The file is gone and its .bak is cut: the text names the copy that is really there, and it outlives the next saves.
    clean(); dofile(SCRIPT); goodProfile(); cut("ataxia.bak"); os.remove(path("ataxia"))
    bad = read("ataxia.bak"); start()
    expect(heard("Kept: <green>" .. HOME .. SEP .. "ataxia.bak.damaged<")).toBeTrue()
    expect(heard("ataxia.damaged")).toBeFalse(); expect(read("ataxia.damaged")).toBeNil()
    ataxia_saveSettings(false); ataxia_saveSettings(false)
    expect(read("ataxia.bak.damaged")).toBe(bad)
    clean(); start() -- no file at all
    expect(heard("this is your first start")).toBeTrue(); expect(heard("does not load")).toBeFalse()
  end)

  it("a whole load takes out what a deleted command left: the word of `cbkey` in a target list, an old weapon scan", function()
    clean(); dofile(SCRIPT); goodProfile()
    ataxiaBasher.targetList = { Moghedu = { "a mhun guard", keyword = "mhun" } }
    ataxia.weaponDetect = { suggested = { weapon1 = "scimitar7" } }
    ataxia_saveSettings(false)
    expect(disk("basher").targetList.Moghedu.keyword).toBe("mhun")
    start()
    expect(ataxiaBasher.targetList.Moghedu.keyword).toBeNil(); expect(ataxiaBasher.targetList.Moghedu[1]).toBe("a mhun guard")
    expect(disk("basher").targetList.Moghedu.keyword).toBeNil()
    expect(ataxia.weaponDetect.suggested).toBeNil()
  end)

  it("an empty settings file: the .bak is read (it loaded nothing before, without a word)", function()
    clean(); dofile(SCRIPT); goodProfile()
    write("ataxia", "")
    start()
    expect(ataxia.settings.class).toBe("Magi")
    expect(heard("it is empty")).toBeTrue()
    ataxia_saveSettings(false)
    ataxia_saveSettings(false)
    expect(disk("ataxia.bak").settings.class).toBe("Magi")
  end)

  it("each file of this script: basher, paths, name database, extraction, SLC config", function()
    clean(); dofile(SCRIPT); goodProfile()
    for _, n in ipairs({ "basher", "basherpaths", "andb", "extractLocations", "slcconfig" }) do cut(n) end
    start()
    expect(ataxiaBasher.marker).toBe("basher")
    expect(ataxiaBasherPaths.marker).toBe("paths")
    expect(ataxiaNDB.players.Keeper.city).toBe("Mhaldor")
    expect(ataxiaNDB.fresh).toBeNil()
    expect(ataxiaExtraction.marker).toBe("extraction")
    expect(selfLimbDamage.config.marker).toBe("slc")
    ataxia_saveSettings(false)
    expect(disk("basher.bak").marker).toBe("basher")
    expect(disk("basherpaths.bak").marker).toBe("paths")
    expect(disk("andb.bak").players.Keeper.city).toBe("Mhaldor")
    expect(disk("extractLocations.bak").marker).toBe("extraction")
    expect(disk("slcconfig.bak").marker).toBe("slc")
    for _, n in ipairs({ "basher", "basherpaths", "andb", "extractLocations", "slcconfig" }) do
      expect(read(n .. ".damaged") ~= nil).toBeTrue()
    end
  end)

  it("the old parry default in a saved SLC config becomes adaptive once; a choice after that stays", function()
    for _, from in ipairs({ "file", "backup" }) do
      clean(); dofile(SCRIPT); goodProfile()
      setGlobal("ataxia_parryMigrate", nil)
      local temp = ataxiaTemp
      dofile("src_new/scripts/levi_ataxia/levi/ataxia/self_limb_tracking/006_Adaptive_Parry.lua")
      ataxiaTemp = temp
      selfLimbDamage.config.parryMode, selfLimbDamage.config.parryAdaptive = "stand", nil
      ataxia_saveSettings(false)
      if from == "file" then start() else
        os.remove(path("slcconfig")); os.remove(path("slcconfig.bak"))
        ataxia, selfLimbDamage = { settings = nil }, { config = {} }
        _ataxia_backup = { slcconfig = { parryMode = "stand" } }
        ataxia_loadSettings()
      end
      expect(selfLimbDamage.config.parryMode).toBe("adaptive")
      selfLimbDamage.config.parryMode = "stand"
      ataxia_saveSettings(false); start()
      expect(selfLimbDamage.config.parryMode).toBe("stand")
    end
  end)

  it("a second damaged start does not write over the copy of the first; an empty file is no copy", function()
    clean(); dofile(SCRIPT); goodProfile()
    cut("ataxia"); os.remove(path("ataxia.bak"))
    local first = read("ataxia")
    start()
    expect(read("ataxia.damaged")).toBe(first)
    local function again(bytes)
      local f = realOpen(path("ataxia"), "wb"); f:write(bytes); f:close(); os.remove(path("ataxia.bak"))
      start()
    end
    again("return {{[\"x\"]=")
    expect(read("ataxia.damaged")).toBe(first); expect(read("ataxia.damaged.2")).toBe("return {{[\"x\"]=")
    expect(heard("ataxia.damaged.2<")).toBeTrue()
    again("")
    expect(read("ataxia.damaged")).toBe(first); expect(read("ataxia.damaged.2")).toBe("return {{[\"x\"]=")
  end)
  it("a cut file with no .bak: kept as .damaged, and the save writes what the session has", function()
    clean(); dofile(SCRIPT); goodProfile()
    cut("ataxia")
    os.remove(path("ataxia.bak"))
    local bad = read("ataxia")
    start()
    expect(read("ataxia.damaged")).toBe(bad)
    expect(type(disk("ataxia").settings)).toBe("table")
    expect(heard("It is kept as " .. HOME .. SEP .. "ataxia.damaged")).toBeTrue()
  end)

  it("a sound profile: nothing is said about a backup, and no .damaged file is made", function()
    clean(); dofile(SCRIPT); goodProfile()
    start()
    expect(ataxia.settings.class).toBe("Magi")
    expect(heard("backup")).toBeFalse()
    expect(heard("does not load")).toBeFalse()
    expect(read("ataxia.damaged")).toBeNil()
  end)

  it("a save cut short: the profile backup keeps what it had, and the save does not stop", function()
    clean(); dofile(SCRIPT); goodProfile()
    cutSave = SEP .. "ataxia"
    local done = pcall(ataxia_saveSettings, false)
    cutSave = nil
    expect(done).toBeTrue()
    expect(_ataxia_backup.ataxia.settings.class).toBe("Magi")
    expect(heard("Profile backup 'ataxia' not updated")).toBeTrue()
    expect(_ataxia_backup.ndb.players.Keeper.city).toBe("Mhaldor") -- the files after it were still read
  end)
end)

-- The review of 2026-12-03, second pass: the verdict must use the loader's reader, the read-back the
-- loader's verdict, and the restore must say what it found.
describe("the loader's own reader decides (2026-12-03)", function()
  -- A %q string keeps a raw 0x1A. Read in text mode (dofile, loadfile) on Windows that byte ends the
  -- file; read "rb" (the old verdict) it does not. Written here in text mode, as table.save does.
  local function writeText(name, s)
    local f = assert(realOpen(path(name), "w"))
    f:write(s)
    f:close()
  end
  local BAD = 'return {{["settings"]={["class"]="Bad"},["note"]="ab\26cd"}}'
  local function textModeCuts()
    writeText("probe1a", BAD)
    local fn = realLoadfile(path("probe1a"))
    os.remove(path("probe1a"))
    return fn == nil
  end

  it("a primary with a raw 0x1A in a string: the .bak is read, and the .bak is not overwritten", function()
    if not textModeCuts() then
      -- This Lua runtime does not end a text-mode read at 0x1A (not the MSVC runtime): the case cannot
      -- be made here. Say so in the run instead of passing on nothing.
      print("  NOTE: this runtime reads 0x1A in text mode; the 0x1A case is NOT RUN here")
      return
    end
    clean(); dofile(SCRIPT); goodProfile()
    writeText("ataxia", BAD)
    local bad = read("ataxia")
    start()
    expect(ataxia.settings.class).toBe("Magi")       -- the .bak was read, not the file dofile cannot read
    expect(heard("using backup: " .. HOME .. SEP .. "ataxia.bak")).toBeTrue()
    expect(read("ataxia.damaged")).toBe(bad)         -- kept, byte for byte
    expect(disk("ataxia.bak").settings.class).toBe("Magi") -- rotateBackup left the .bak alone
  end)

  -- 2026-12-04: the save itself no longer writes such a file. %q (Lua 5.1, and the fake table.save above)
  -- leaves the 0x1A raw; the save escapes it to \026, the same byte inside the string literal.
  it("a saved string with a 0x1A: written as \\026, it loads whole, and the .bak follows the save", function()
    clean(); dofile(SCRIPT); goodProfile()
    ataxia.settings.note = "a\26b"
    ataxia_saveSettings(false)
    ataxia_saveSettings(false)
    for _, n in ipairs({ "ataxia", "ataxia.bak" }) do
      expect(read(n):find("\26", 1, true)).toBeNil()     -- no raw byte on disk
      local chunk = assert(loadfile(path(n)))          -- the text-mode read of table.load
      expect(chunk()[1].settings.note).toBe("a\26b")   -- the byte comes back
    end
    expect(read("ataxia.damaged")).toBeNil()
  end)

  -- An older Mudlet wrote long brackets: there `\026` would be four characters, so such a file stays as written.
  it("a file with a long bracket is not rewritten", function()
    clean(); dofile(SCRIPT); goodProfile()
    local save = table.save
    table.save = function(p, t)
      local f = assert(realOpen(flat(p), "wb"))
      f:write("return {{note=[[a\26b]]}}")
      f:close()
      return true
    end
    ataxia_saveSettings(false)
    table.save = save
    expect(read("ataxia")).toBe("return {{note=[[a\26b]]}}")
  end)

  it("an EMPTY file after the save: the profile backup keeps what it had", function()
    clean(); dofile(SCRIPT); goodProfile()
    expect(_ataxia_backup.ataxia.settings.class).toBe("Magi")
    said = {}
    emptySave = SEP .. "ataxia"
    local done = pcall(ataxia_saveSettings, false)
    emptySave = nil
    expect(done).toBeTrue()
    expect(_ataxia_backup.ataxia.settings ~= nil).toBeTrue() -- it was set to {} before
    expect(_ataxia_backup.ataxia.settings.class).toBe("Magi")
    expect(heard("Profile backup 'ataxia' not updated")).toBeTrue()
    expect(heard("it is empty")).toBeTrue()
  end)

  local function startWithProfileBackup()
    said = {}
    ataxia = { settings = nil }
    ataxiaBasher, ataxiaBasherPaths, ataxiaNDB, ataxiaExtraction = nil, nil, nil, nil
    selfLimbDamage = { config = {} }
    _ataxia_backup = { ataxia = { settings = { class = "Magi" } } }
    dofile(SCRIPT)
    ataxia_loadSettings()
  end

  it("a save and a .bak that do not load: the restore says the file is there", function()
    clean(); dofile(SCRIPT); goodProfile()
    cut("ataxia"); cut("ataxia.bak")
    startWithProfileBackup()
    expect(ataxia.settings.class).toBe("Magi")
    expect(heard("Disk save found, but neither it nor its .bak loads")).toBeTrue()
    expect(heard("Disk save not found")).toBeFalse()
    expect(heard("Reload Mudlet")).toBeFalse()                 -- no longer needed (issue #177)
  end)

  it("no save on disk at all: 'not found'", function()
    clean(); dofile(SCRIPT)
    startWithProfileBackup()
    expect(heard("Disk save not found")).toBeTrue()
    expect(heard("Reload Mudlet")).toBeFalse()
  end)

  it("the old saved ids (ataxia.bals.handler, ataxiaBasher.swarmDevourTimerId) are cleared by the load", function()
    clean(); dofile(SCRIPT)
    ataxia = { settings = { class = "Magi", defences = { current = "", defup = {}, keepup = {} } },
               bals = { handler = 7, get = { "bal" } } }
    ataxiaBasher = { marker = "basher", swarmDevourTimerId = 9 }
    ataxiaBasherPaths, ataxiaNDB, ataxiaExtraction = nil, nil, nil
    selfLimbDamage = { config = {} }
    _ataxia_backup = {}
    ataxia_saveSettings(false)
    expect(disk("ataxia").bals.handler).toBe(7) -- an old save holds them
    expect(disk("basher").swarmDevourTimerId).toBe(9)
    start()
    expect(ataxia.bals.get[1]).toBe("bal")       -- the rest of the table came back
    expect(ataxia.bals.handler).toBeNil()
    expect(ataxiaBasher.marker).toBe("basher")
    expect(ataxiaBasher.swarmDevourTimerId).toBeNil()
  end)
end)

-- Issue #177: the restore from the profile backup copied data-only tables over the live namespaces, so their functions were
-- gone until a reload. The real save makes the backup here, and the real armour and history scripts are the live code.
describe("a restore from the profile backup keeps the live code (issue #177)", function()
  local LEVI = "src_new/scripts/levi_ataxia/levi/"
  local window
  -- The scripts of a start, before the loader runs: namespaces with functions, defaults, a live window.
  local function scripts()
    window = setmetatable({ hide = function() return "hidden" end, windowList = {} }, { __index = {} })
    ataxia = {
      settings = nil,
      mnemosyne = { echo = function() end, run = { active = false }, map = { window = window } },
      updater = { check = function() return "checked" end, config = { auto = true } },
      bars = { update = function() return "bars" end, config = { enabled = {}, masterEnabled = false } },
      defense = { has = function() return "defense" end },
      data = { movement = { go = function() return "go" end } },
    }
    ataxiaBasher, ataxiaBasherPaths, ataxiaNDB, ataxiaExtraction = { cardRules = { joker = true } }, nil, nil, nil
    selfLimbDamage = { config = {} }
    ataxiaTemp = {}
    dofile(SCRIPT)
    dofile(LEVI .. "ataxia/mnemosyne/007_History.lua")
    dofile(LEVI .. "levi_scripts/gear_system/002_Armour_Paragons.lua")
  end
  -- Every function under `t`, as path -> function (live windows are objects, not namespaces).
  local function functions(t, prefix, out, seen)
    out, seen = out or {}, seen or {}
    if seen[t] then return out end
    seen[t] = true
    for k, v in pairs(t) do
      local name = prefix .. "." .. tostring(k)
      if type(v) == "function" then out[name] = v
      elseif type(v) == "table" and getmetatable(v) == nil then functions(v, name, out, seen) end
    end
    return out
  end
  -- Play: settings of the player in many places, then the real save; then the files are gone.
  local function playedAndLost()
    clean(); _ataxia_backup = {}; scripts()
    ataxia.settings = { class = "Magi", separator = "/", reporting = { enabled = true, token = "made-up" },
      defences = { current = "", defup = { magi = { "x" } }, keepup = {} } }
    ataxia.curingprio = { paralysis = 3 }
    ataxia.updater.config.auto = false
    ataxia.bars.config.masterEnabled = true
    ataxia.mnemosyne.map.rooms = { r1 = 7 }
    ataxia.armour.config.myProfile = "spear"
    ataxiaBasher.danger = 5
    ataxiaNDB = { installed = true, players = {} }
    ataxia_saveSettings(false)
    clean()
  end

  -- The load, with an error at the first write of a saved table under `key`. The metatable goes again, also after a failure.
  local function loadStopping(live, key)
    local t = live()
    setmetatable(t, { __newindex = function(s, k, v)
      if k == key and type(v) == "table" and next(v) ~= nil then error("made-up stop") end
      rawset(s, k, v)
    end })
    local okL, errL = pcall(ataxia_loadSettings)
    setmetatable(t, nil)
    if not okL then error(errL, 0) end
  end

  it("every function of every namespace is the same one after it, and the data is back", function()
    playedAndLost()
    scripts()
    local before, n = functions(ataxia, "ataxia"), 0
    ataxia_loadSettings()
    local after = functions(ataxia, "ataxia")
    for name, f in pairs(before) do
      n = n + 1
      if after[name] ~= f then error("lost: " .. name, 0) end
    end
    expect(n > 40).toBeTrue()                                  -- the real scripts are in it
    expect(type(ataxia.armour.save)).toBe("function")
    expect(ataxia.mnemosyne._climbOpen()).toBeNil()            -- called, no error
    expect(ataxia.settings.class).toBe("Magi")
    expect(ataxia.settings.separator).toBe("/")
    expect(ataxia.settings.reporting.token).toBe("made-up")
    expect(ataxia.settings.defences.defup.magi[1]).toBe("x")
    expect(ataxia.curingprio.paralysis).toBe(3)
    expect(ataxia.updater.config.auto).toBeFalse()             -- the player's value, not the default
    expect(ataxia.bars.config.masterEnabled).toBeTrue()
    expect(ataxia.mnemosyne.map.rooms.r1).toBe(7)
    expect(ataxia.armour.config.myProfile).toBe("spear")
    expect(heard("Reload Mudlet")).toBeFalse()
  end)

  it("a live window is still the live window, and an old snapshot of one is left out", function()
    playedAndLost()
    _ataxia_backup.ataxia.mnemosyne.map.window = { windowList = { a = { name = "x" } }, name = "old" }
    _ataxia_backup.ataxia.oldWindow = { windowList = {}, name = "old" }
    scripts()
    ataxia_loadSettings()
    expect(rawequal(ataxia.mnemosyne.map.window, window)).toBeTrue()
    expect(ataxia.mnemosyne.map.window.hide()).toBe("hidden")
    expect(next(window.windowList)).toBeNil()
    expect(ataxia.oldWindow).toBeNil()
  end)

  it("the save after it writes the player's settings to disk and to the backup again", function()
    playedAndLost()
    scripts()
    ataxia_loadSettings()
    expect(disk("ataxia").settings.reporting.token).toBe("made-up")
    expect(_ataxia_backup.ataxia.settings.class).toBe("Magi")
    ataxia.settings.class = "Bard"                             -- no table is shared with the backup
    expect(_ataxia_backup.ataxia.settings.class).toBe("Magi")
  end)

  it("a saved value never takes the place of a function; a table that holds itself ends", function()
    playedAndLost()
    _ataxia_backup.ataxia.updater.check = true
    _ataxia_backup.ataxia.loop = { x = 1 }
    _ataxia_backup.ataxia.loop.me = _ataxia_backup.ataxia.loop
    local keep = ataxia_saveSettings
    scripts()
    ataxia_saveSettings = function() end                       -- this test's table.save cannot write a loop
    ataxia_loadSettings()
    ataxia_saveSettings = keep
    expect(ataxia.updater.check()).toBe("checked")
    expect(ataxia.loop.me.x).toBe(1)
  end)

  it("the basher: the defaults of the scripts stay, the saved values win", function()
    playedAndLost()
    scripts()
    ataxiaBasher.newDefault = "from the script"
    ataxia_loadSettings()
    expect(ataxiaBasher.danger).toBe(5)
    expect(ataxiaBasher.newDefault).toBe("from the script")
  end)

  it("a restore that stops keeps the old backup: the save at the end of the load writes a poor one", function()
    playedAndLost()
    _ataxia_backup.ataxia.oldWindow = { windowList = {}, name = "old" }
    scripts()
    loadStopping(function() return ataxia end, "curingprio")
    expect(_ataxia_backup.ataxia_unrestored.settings.class).toBe("Magi")
    expect(_ataxia_backup.ataxia_unrestored.curingprio.paralysis).toBe(3)
    expect(_ataxia_backup.ataxia_unrestored.oldWindow.name).toBe("old") -- whole: the merge worked on a copy
    expect(heard("ataxia_unrestored")).toBeTrue()
    expect(heard("main settings failed to load (")).toBeTrue()
    expect(heard("made-up stop")).toBeTrue()                   -- the reason is told
  end)

  it("a basher restore that stops keeps the old backup too, and says why", function()
    playedAndLost()
    _ataxia_backup.basher.stopHere = { 1 }
    scripts()
    loadStopping(function() return ataxiaBasher end, "stopHere")
    expect(_ataxia_backup.basher_unrestored.danger).toBe(5)
    expect(_ataxia_backup.basher_unrestored.stopHere[1]).toBe(1)
    expect(_ataxia_backup.basher.stopHere).toBeNil()           -- the save after it wrote the poor one
    expect(heard("basher_unrestored")).toBeTrue()
    expect(heard("bashing systems failed to load (")).toBeTrue()
    expect(heard("made-up stop")).toBeTrue()
    expect(_ataxia_backup.ataxia_unrestored).toBeNil()
  end)

  it("the Shaman's profile: the same merge (shaman.load, no file)", function()
    for _, n in ipairs({ "shaman", "shecho", "_sep" }) do setGlobal(n, _G[n]) end -- put back at the end of this file
    local told = {}
    shecho = function(s) told[#told + 1] = s end
    local code = function() return "code" end
    shaman = { helper = { run = code }, settings = { precommune = "", newDefault = "from the script" },
      spiritlore = { attunements = { "old" }, bindings = { "old" }, profiles = {} } }
    dofile(LEVI .. "ataxia/shaman_system/002_Save_Load_functions.lua")
    _ataxia_backup = { shaman = { helper = { data = 1 }, settings = { precommune = "perform rite" },
      spiritlore = { attunements = {}, bindings = {}, tether = "", profiles = { duel = { "a" } } } } }
    shaman.load()
    expect(shaman.helper.run).toBe(code)
    expect(shaman.helper.data).toBe(1)
    expect(shaman.settings.precommune).toBe("perform rite")
    expect(shaman.settings.newDefault).toBe("from the script")
    expect(shaman.spiritlore.profiles.duel[1]).toBe("a")
    expect(#shaman.spiritlore.attunements).toBe(0)             -- empty in a save: the old ones do not stay
    expect(#shaman.spiritlore.bindings).toBe(0)
    shaman.spiritlore.profiles.duel[1] = "b"
    expect(_ataxia_backup.shaman.spiritlore.profiles.duel[1]).toBe("a") -- no shared table
    expect(told[1]).toBe("Settings restored from profile backup.")
  end)
end)

-- A saved LIST takes the place of the default list (2026-12-18). Merged by index, the tail of a longer default list
-- came back at each load: a card rule or a trait that the player took out. The real scripts make the defaults.
describe("a saved list takes the place of the default list", function()
  local LEVI = "src_new/scripts/levi_ataxia/levi/"
  for _, n in ipairs({ "registerAnonymousEventHandler", "raiseEvent", "killAnonymousEventHandler", "cecho",
                       "ataxiaBasher_stormhammerDirty", "stormhammerTargets" }) do setGlobal(n, _G[n]) end
  local handlers
  local function scripts()
    handlers = {}
    registerAnonymousEventHandler = function(ev, f) handlers[#handlers + 1] = { ev, f }; return #handlers end
    killAnonymousEventHandler = function(id) handlers[id] = { "" } end
    raiseEvent = function(ev) for _, h in ipairs(handlers) do if h[1] == ev and type(h[2]) == "function" then h[2](ev) end end end
    cecho = function() end
    ataxia = { settings = nil, mnemosyne = { echo = function() end, BOON_CLASS_SYNERGY = { Coda = { "strong", "text" } } } }
    ataxiaBasher, ataxiaBasherPaths, ataxiaNDB, ataxiaExtraction = {}, nil, nil, nil
    selfLimbDamage = { config = {} }
    ataxiaTemp = {}
    dofile(SCRIPT)
    dofile(LEVI .. "ataxia/genrunning/002_search_targets.lua")
    dofile(LEVI .. "levi_scripts/gear_system/002_Armour_Paragons.lua")
  end
  -- A session: the scripts, the player's change, the real save. Then the next start reads it (from = "backup": no files).
  local function session(change, from)
    clean(); _ataxia_backup = {}; scripts()
    ataxia.settings = { class = "Magi", defences = { current = "", defup = {}, keepup = {} } }
    ataxiaNDB = { installed = true, players = {} }
    change()
    ataxia_saveSettings(false)
    if from == "backup" then clean(); _ataxia_backup.armourconfig = nil else _ataxia_backup = {} end
    os.remove(path("armourconfig")) -- the armour's own file holds the profiles whole; without it the script seeds its defaults
    scripts()
    ataxia_loadSettings()
  end

  for _, from in ipairs({ "file", "backup" }) do
    it("a card rule that was taken out stays out, and no rule is a mix of two (" .. from .. ")", function()
      session(function() table.remove(ataxiaBasher.ldeckRules, 1); table.remove(ataxiaBasher.ldeckRules, 2) end, from)
      expect(#ataxiaBasher.ldeckRules).toBe(1)
      expect(ataxiaBasher.ldeckRules[1].mob).toBe("a mhun knight")
      expect(table.concat(ataxiaBasher.ldeckRules[1].cards, " ")).toBe("maran")
    end)

    it("an armour profile keeps the shorter trait list when its own file is lost (" .. from .. ")", function()
      session(function() ataxia.armour.setTraits("bash", "marksman lucky") end, from)
      expect(table.concat(ataxia.armour.config.profiles.bash.traits, " ")).toBe("marksman lucky")
      expect(#ataxia.armour.config.profiles.bash.slots).toBe(3)
      expect(#ataxia.armour.config.profiles.pvp.traits).toBe(8)
    end)
  end

  it("a list that the player emptied stays empty", function()
    session(function() ataxiaBasher.ldeckRules = {} end)
    expect(#ataxiaBasher.ldeckRules).toBe(0)
  end)

  it("a named key still merges: a new default arrives, the saved value wins", function()
    session(function() ataxiaBasher.shieldTimers = { ["a rat"] = 2 } end)
    expect(ataxiaBasher.shieldTimers["a rat"]).toBe(2)
    expect(ataxiaBasher.shieldTimers["a mhun knight"]).toBe(4.7)
  end)

  it("a damaged row (a number) is left out; a list of damaged rows keeps the default", function()
    session(function() ataxiaBasher.ldeckRules = { 5, { mob = "a rat", count = 1, cards = { "maran" } } } end)
    expect(#ataxiaBasher.ldeckRules).toBe(1)
    expect(ataxiaBasher.ldeckRules[1].mob).toBe("a rat")
    session(function() ataxiaBasher.ldeckRules = { 5, 6 } end)
    expect(#ataxiaBasher.ldeckRules).toBe(3)
    expect(ataxiaBasher.ldeckRules[1].mob).toBe("an elite mhun keeper")
    session(function() ataxia.armour.config.profiles.bash.traits = { "lucky", { "a" } } end)
    expect(#ataxia.armour.config.profiles.bash.traits).toBe(1)
    -- Break-back: accept any row that is no table (a table.concat of a boolean is an error).
    session(function() ataxia.armour.config.profiles.bash.traits = { 5, true, "lucky" } end)
    expect(table.concat(ataxia.armour.config.profiles.bash.traits, " ", 3, 3)).toBe("lucky")
    expect(ataxia.armour.config.profiles.bash.traits[1]).toBeNil()
  end)

  -- Break-back: take a name out of CODE_LISTS: the row that a release adds never reaches an old save.
  it("a code list with a lower-case name keeps the row that a release added", function()
    local into = { bals = { get = { "bal", "eq", "new" } }, chat = { tabs = { "All", "City", "Why" } },
      data = { classPrimaryStat = { jester = { "dex", "new" } } } }
    ataxia_mergeBackup({ bals = { get = { "bal", "eq" } }, chat = { tabs = { "All", "City" } },
      data = { classPrimaryStat = { jester = { "dex" } } } }, into)
    expect(into.bals.get[3]).toBe("new"); expect(into.chat.tabs[3]).toBe("Why")
    expect(into.data.classPrimaryStat.jester[2]).toBe("new")
  end)

  -- Break-back: drop the call of ataxia.armour.afterSettingsLoad() in the loader: the older copy in the main file wins.
  it("armour traits set after the last main save are kept (the client was killed)", function()
    clean(); _ataxia_backup = {}; scripts()
    ataxia.settings = { class = "Magi", defences = { current = "", defup = {}, keepup = {} } }
    ataxiaNDB = { installed = true, players = {} }
    ataxia.armour.setTraits("bash", "marksman lucky")
    ataxia_saveSettings(false)
    ataxia.armour.setTraits("bash", "marksman lucky decorated")
    _ataxia_backup = {}
    scripts(); ataxia_loadSettings()
    expect(table.concat(ataxia.armour.config.profiles.bash.traits, " ")).toBe("marksman lucky decorated")
  end)

  -- Break-back: afterSettingsLoad does nothing without our own file: the second start reads the seeded defaults.
  it("profiles that came back from the main file are still there at the start after that", function()
    session(function() ataxia.armour.setTraits("bash", "marksman lucky") end)
    _ataxia_backup = {}
    scripts(); ataxia_loadSettings()
    expect(table.concat(ataxia.armour.config.profiles.bash.traits, " ")).toBe("marksman lucky")
  end)

  -- Break-back: drop `ownFile = ownAtLoad` at the end of the armour script: its own save of the armour type at load makes the
  -- seeded defaults look like the player's file, and they win over the main file.
  it("a known class at load does not turn the seeded armour defaults into the player's own file", function()
    local saveGmcp = gmcp
    gmcp = { Char = { Status = { class = "Magi" } } }
    local okR, errR = pcall(function()
      session(function() ataxia.armour.setTraits("bash", "marksman lucky") end)
      expect(ataxia.armour.getArmourTypeForClass() ~= nil).toBe(true)   -- the load-time save ran
      expect(table.concat(ataxia.armour.config.profiles.bash.traits, " ")).toBe("marksman lucky")
    end)
    gmcp = saveGmcp
    if not okR then error(errR, 0) end
  end)

  it("an empty armour slot keeps its place", function()
    session(function() ataxia.armour.config.profiles.bash.slots = { "icosagon", nil, "crucious" } end)
    local s = ataxia.armour.config.profiles.bash.slots
    expect(s[1]).toBe("icosagon"); expect(s[2]).toBeNil(); expect(s[3]).toBe("crucious")
  end)

  it("a list of the code (an ALL-CAPS key) keeps the row that a release added", function()
    session(function() ataxia.mnemosyne.BOON_CLASS_SYNERGY.Coda = { "strong" } end)
    expect(ataxia.mnemosyne.BOON_CLASS_SYNERGY.Coda[2]).toBe("text")
  end)

  it("a list that holds functions or live objects is not replaced", function()
    local f, live = function() end, setmetatable({}, { __index = {} })
    local into = { hooks = { { run = f }, { run = f } }, panes = { live, live }, mixed = { "a", "b" } }
    ataxia_mergeBackup({ hooks = { {} }, panes = {}, mixed = { named = 1 } }, into)
    expect(into.hooks[2].run).toBe(f)
    expect(into.panes[2]).toBe(live)
    expect(#into.mixed).toBe(2)      -- the save knew no list here: the default list is a new setting
    expect(into.mixed.named).toBe(1)
  end)
end)

-- Third pass (2026-12-03): valid Lua that table.load rejects. checkSaveFile must call it damaged.
-- The files here are in Mudlet's real pickled format ({N} = the Nth table of the list), and
-- table.unpickle / table.load are Mudlet's (copied from Mudlet 5.1.1 Other.lua).
describe("a primary that is valid Lua but that table.load rejects (2026-12-03)", function()
  local GOOD = 'return {{["settings"]={2}},{["class"]="Magi"}}'
  local function withMudletLoad(fn)
    local saveLoad = table.load
    table.unpickle = mudletUnpickle
    table.load = function(p, into)
      local tables = dofile(flat(p))
      if tables then table.unpickle(tables[1], tables, into) end
    end
    local okR, errR = pcall(fn)
    table.load, table.unpickle = saveLoad, realUnpickle
    if not okR then error(errR, 0) end
  end
  local function case(bad)
    clean(); dofile(SCRIPT)
    write("ataxia", bad)
    write("ataxia.bak", GOOD)
    withMudletLoad(function()
      said = {}
      ataxia = { settings = nil }
      ataxiaBasher, ataxiaBasherPaths, ataxiaNDB, ataxiaExtraction = nil, nil, nil, nil
      selfLimbDamage = { config = {} }
      _ataxia_backup = {}
      dofile(SCRIPT)
      ataxia_loadSettings()
    end)
    expect(ataxia.settings.class).toBe("Magi")
    expect(heard("using backup: " .. HOME .. SEP .. "ataxia.bak")).toBeTrue()
    expect(read("ataxia.bak")).toBe(GOOD)
  end

  it("a dangling {N} reference: the .bak is loaded and stays", function()
    case('return {{["settings"] = {9},},\n}')
  end)

  it("an outer [1] that is no table: the .bak is loaded and stays", function()
    case("return {5}")
  end)
end)
end)

cutSave = nil
clean()
os.remove(BASE)
io.open, io.exists, table.save, table.load = realOpen, realExists, realSave, realLoad
table.unpickle = realUnpickle
for name, s in pairs(SAVED) do _G[name] = s.v end
if not ok then error(err, 0) end
