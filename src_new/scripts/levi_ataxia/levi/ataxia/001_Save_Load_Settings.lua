--[[mudlet
type: script
name: Save/Load Settings
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- System-related
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- unnamed > For Levi > Levi_062424 > leviticus > LeviAtaxia > Ataxia-DownloadThis > Ataxia > System-related > Save/Load Settings

-- A SAVE FILE THAT EXISTS BUT DOES NOT LOAD (2026-12-03). Mudlet's table.load is a dofile: a cut or
-- garbled file raises, and an empty one loads nothing without a word. Before this, the loader took
-- such a file because it existed, ran on defaults, and the next save copied the bad file over the
-- good `.bak` and wrote the defaults over the file: one bad file cost both copies. A client stopped
-- in the middle of a save leaves a cut file (.claude/AGENTS.md, "A save in a row trigger").
-- So the loader and the save ask the same question of the bytes on disk, here. Returns
-- "ok" | "missing" | "unreadable" | "damaged", the reason, and the bytes.
--
-- THE VERDICT USES THE LOADER'S OWN READER (2026-12-03). table.load is a dofile, and Lua 5.1 opens the
-- file in TEXT mode ("r"); on Windows a 0x1A byte ends a text-mode read there. table.save writes a string
-- with %q, which leaves a raw 0x1A as it is. Compiled from the "rb" bytes, such a file passed this check
-- and then failed the dofile, so the bad file was again copied over the good `.bak`. loadfile reads as
-- dofile does; the "rb" bytes are kept only for the copies (keepDamaged, rotateBackup).
local function saveFileReason(why)
	return (tostring(why):gsub("[^\32-\126]", "?"))
end

local function checkSaveFile(path)
	if not io.exists(path) then return "missing" end
	local f = io.open(path, "rb")
	if not f then return "unreadable", "it cannot be opened" end
	local data = f:read("*a")
	f:close()
	if not data or data == "" then return "damaged", "it is empty", data end
	local chunk, err = loadfile(path)
	if not chunk then return "damaged", saveFileReason(err), data end
	-- A table.save file is data only; it gets no globals to touch.
	setfenv(chunk, {})
	local ok, t = pcall(chunk)
	if not ok then return "damaged", saveFileReason(t), data end
	if type(t) ~= "table" then return "damaged", "it holds no saved table", data end
	-- Valid Lua is not yet a file that table.load takes (Mudlet 5.1.1 Other.lua): it reads tables[1] and
	-- unpickles it. An outer [1] that is no table, or a {N} reference to a table that is not there, fails
	-- there, so ask the same question here with the same call (into a throwaway table).
	if type(t[1]) ~= "table" then return "damaged", "its first entry is no table", data end
	if table.unpickle then
		local okU, errU = pcall(table.unpickle, t[1], t, {})
		if not okU then return "damaged", "its references do not load: " .. saveFileReason(errU), data end
	end
	return "ok", nil, data
end

-- table.save, and then the raw 0x1A bytes escaped (2026-12-04). %q leaves a 0x1A in a string as it is,
-- and the text-mode dofile of table.load stops there on Windows: the file was "damaged" at every save,
-- the `.bak` was never brought up to date, and the next load took the old `.bak`. table.save writes
-- every string with %q and every other token in ASCII, so a 0x1A byte can only stand inside a string
-- literal, where `\026` is the same byte (three digits: a digit after it cannot join the escape). A file
-- with a long bracket anywhere is not rewritten (an older Mudlet; see below).
local function saveTable(path, t)
	table.save(path, t)
	local f = io.open(path, "rb")
	if not f then return end
	local data = f:read("*a")
	f:close()
	if not data or not data:find("\26", 1, true) then return end
	-- Mudlet 5.1.1 writes every string with %q. An older table.save wrote long brackets ([[...]]), where
	-- `\026` is four characters: such a file is left as it was (it was damaged before this fix too).
	if data:find("[[", 1, true) or data:find("[=", 1, true) then return end
	local w = io.open(path, "wb")
	if not w then return end
	w:write((data:gsub("\26", "\\026")))
	w:close()
end

-- The bad file is kept beside the good ones, so nothing is lost.
-- An older copy is not written over: it can be the one with the player's settings, and the file that is damaged now only a set of defaults
-- (2026-12-24). The second different one goes to `.damaged.2`, which later ones replace. An empty file leaves an older copy alone.
-- Returns the name of the copy, or nil when nothing was kept.
local function keepDamaged(path, why, data)
	data = data or ""
	local to = path .. ".damaged"
	local f = io.open(to, "rb")
	local older = f and f:read("*a") or ""
	if f then f:close() end
	if older ~= "" and data == "" then
		ataxia_Echo("Save file " .. path .. " does not load (" .. why .. "). The older copy " .. to .. " stays.")
		return to
	end
	if older ~= "" and older ~= data then to = to .. ".2" end
	f = io.open(to, "wb")
	local wrote = f and f:write(data)
	if f and not f:close() then wrote = nil end
	if not wrote then
		ataxia_Echo("Save file " .. path .. " does not load (" .. why .. "), and it could not be copied to " .. to .. ".")
		return nil
	end
	ataxia_Echo("Save file " .. path .. " does not load (" .. why .. "). It is kept as " .. to .. ".")
	return to
end

-- Load: the primary file if it loads, else its `.bak` if that loads, else nil (the caller then takes the
-- profile backup or its defaults) and true when a file was there but did not load.
local function findFile(path)
	local state, why = checkSaveFile(path)
	if state == "ok" then return path end
	if state == "damaged" then
		ataxia_Echo("Save file " .. path .. " does not load (" .. why .. ").")
	elseif state == "unreadable" then
		ataxia_Echo("Save file " .. path .. " exists but " .. why .. ".")
	end
	local bstate, bwhy = checkSaveFile(path .. ".bak")
	if bstate == "ok" then
		ataxia_Echo((state == "missing" and "Primary save missing" or "Primary save not usable") .. ", using backup: " .. path .. ".bak")
		return path .. ".bak"
	end
	if bstate ~= "missing" then
		ataxia_Echo("Backup " .. path .. ".bak is not usable either (" .. (bwhy or bstate) .. ").")
	end
	return nil, (state ~= "missing" or bstate ~= "missing")
end

-- Save: copy the file on disk to `.bak` before it is overwritten, ONLY when it loads. A file that does not
-- load is kept as `.damaged`, and the `.bak` stays as it was.
local function rotateBackup(path)
	local state, why, data = checkSaveFile(path)
	if state == "ok" then
		local dst = io.open(path .. ".bak", "wb")
		if not dst then
			ataxia_Echo("Could not write the backup " .. path .. ".bak; the old one stays.")
			return
		end
		dst:write(data)
		dst:close()
	elseif state == "damaged" then
		keepDamaged(path, why, data)
	elseif state == "unreadable" then
		ataxia_Echo("Save file " .. path .. " " .. why .. "; its backup " .. path .. ".bak is left as it was.")
	end
	-- "missing": the first save of this file, nothing to copy.
end

-- A copy of plain data. Unlike the global deepcopy it ends on a table that holds itself (an old save can have one).
local function copyData(v, seen)
	if type(v) ~= "table" then return v end
	seen = seen or {}
	if seen[v] then return seen[v] end
	local out = {}
	seen[v] = out
	for k, x in pairs(v) do out[k] = copyData(x, seen) end
	return out
end

-- THE NAME DATABASE HOLDS IDS OF THIS SESSION: its highlight triggers (one for each player: 2,523 in the live file of
-- 2026-12-21), two timers and, until then, a stopwatch. Saved, they name whatever has those numbers in the next session: the
-- login killed any trigger that had one of 2,523 old numbers, and the stopwatch could be another system's. A saved
-- `_honoursQueueTimer` would stop the automatic honours for good (read in ataxia_ndb/006, not seen). So they are left out of the file, and dropped from a file or a backup that still has them. A copy of the
-- top level only; the live table keeps its ids (a second login must still kill its own triggers).
local NDB_SESSION_KEYS = { highlightTriggers = true, _honoursQueueTimer = true, _refreshPollTimer = true, _watcher = true,
	_highlightHandlerId = true }
local function ndbData(ndb)
	local out = { highlightTriggers = {} }
	for k, v in pairs(ndb) do
		if not NDB_SESSION_KEYS[k] then out[k] = v end
	end
	return out
end

-- opts.keepNdb: the name database (more than half of all the bytes) is neither written nor read back. The start and the end of a
-- hunt, the class options (misc_scripts/057) and the death cape (mnemosyne/021) pass it, which change no player record. What a player types into the database (a note, a colour, the priority and the look
-- of enemies) comes back from no API, so each of those aliases calls a whole save itself. There is no "changed" flag on purpose: the
-- database is written from many places, and one missed mark would lose data. Every other save, the logout and the load write all of it.
function ataxia_saveSettings(disp, opts)
	local keepNdb = type(opts) == "table" and opts.keepNdb == true
	if not ataxia.settings then
		ataxia_Echo("System settings not found; won't save anything.")
		return false
	end

	local separator = string.char(getMudletHomeDir():byte()) == "/" and "/" or "\\"
	local file_loc = getMudletHomeDir() .. separator .. "ataxia"
	local bash_loc = getMudletHomeDir() .. separator .. "basher"
	local paths_loc = getMudletHomeDir()..separator.."basherpaths"
	local ndb_loc = getMudletHomeDir()..separator.."andb"
  local ext_loc = getMudletHomeDir()..separator.."extractLocations"

	-- Rotate backups: rotateBackup (top of this file) copies the disk file to .bak before it is
	-- overwritten, only when that file loads.

	-- Strip live GUI objects (Geyser/Adjustable windows, labels, ...) from the data
	-- before serializing. Some live in the saved `ataxia` namespace
	-- (ataxia.mnemosyne.map.window, ataxia.data.hunter.window, vital bars, chat); they
	-- carry circular refs and, if reloaded, deserialize into methodless tables that
	-- crash Geyser (container:hide/show, label:hide). Detected reliably here because
	-- these are LIVE objects whose hide/show are functions.
	--
	-- THE RUN HISTORY IS LEFT OUT (v4.7.596). mnemosyne/007 writes it to its own file at each change.
	-- Here it was a second copy: 6.5 of the 7.4 MB of this file after 266 climbs, so each save took a
	-- second and more, and it grew with every climb. Measured on that profile with Mudlet's own
	-- table.save: 0.44 s with it, 0.01 s without it, and the same again for the read-back below.
	local ownFile = type(ataxia.mnemosyne) == "table" and ataxia.mnemosyne.history or nil
	local function sanitizeForSave(v, seen)
		if type(v) ~= "table" then
			if type(v) == "function" then return nil end
			return v
		end
		if rawequal(v, ownFile) then return nil end
		-- getmetatable/rawget ONLY -- never index v.hide/v.show: for a Mudlet `db`
		-- proxy stored under ataxia that fires __index -> "access sheet 'hide'".
		-- Live GUI/db/runtime objects carry metatables; methodless GUI snapshots are
		-- caught by their raw windowList/nestedLabels fields.
		if getmetatable(v) ~= nil
			or rawget(v, "windowList") ~= nil or rawget(v, "nestedLabels") ~= nil then
			return nil
		end
		seen = seen or {}
		if seen[v] then return nil end
		seen[v] = true
		local out = {}
		for k, val in pairs(v) do
			local tk = type(k)
			if tk == "string" or tk == "number" or tk == "boolean" then
				local cleaned = sanitizeForSave(val, seen)
				if cleaned ~= nil then out[k] = cleaned end
			end
		end
		return out
	end

	rotateBackup(file_loc)
	saveTable(file_loc, sanitizeForSave(ataxia))

	if ataxiaBasher then
		rotateBackup(bash_loc)
		saveTable(bash_loc, ataxiaBasher)
		if ataxiaBasherPaths then
			rotateBackup(paths_loc)
			saveTable(paths_loc, ataxiaBasherPaths)
		end
	end

	if ataxiaNDB and not keepNdb then
		rotateBackup(ndb_loc)
		saveTable(ndb_loc, ndbData(ataxiaNDB))
	end

  if ataxiaExtraction then
    rotateBackup(ext_loc)
    saveTable(ext_loc, ataxiaExtraction)
  end

  -- Save Legend Deck Manager state
  if ldm and ldm.save then
    ldm.save()
  end

  -- Save SLC config
  if selfLimbDamage and selfLimbDamage.config then
    local slc_loc = getMudletHomeDir() .. separator .. "slcconfig"
    rotateBackup(slc_loc)
    saveTable(slc_loc, selfLimbDamage.config)
  end

  -- Save Item Catalog state
  if itemCatalog and itemCatalog.save then
    itemCatalog.save()
  end

  -- Profile backup (persists via Mudlet saved variables)
  -- Re-read from just-saved files to get clean serialized data (avoids
  -- deepcopy stack overflow on tables with circular refs like GUI objects)
  -- A file that does not load back (a write cut short) leaves its key as it was: a raise here used to
  -- leave that key empty and stop the save.
  _ataxia_backup = _ataxia_backup or {}
  local function readBack(key, path)
    -- The same verdict as the loader (checkSaveFile): an EMPTY file loads with no error, and the key
    -- was then set to {} -- the profile backup lost what it had.
    local state, why = checkSaveFile(path)
    if state ~= "ok" then
      ataxia_Echo("Profile backup '" .. key .. "' not updated: " .. path .. " does not load after the save (" .. tostring(why or state) .. ").")
      return
    end
    local into = {}
    local ok, err = pcall(table.load, path, into)
    if ok then
      _ataxia_backup[key] = into
    else
      ataxia_Echo("Profile backup '" .. key .. "' not updated: " .. path .. " does not load after the save (" .. saveFileReason(err) .. ").")
    end
  end
  readBack("ataxia", file_loc)
  if ataxiaBasher then readBack("basher", bash_loc) end
  if ataxiaBasherPaths then readBack("basherpaths", paths_loc) end
  if ataxiaNDB and not keepNdb then readBack("ndb", ndb_loc) end
  if ataxiaExtraction then readBack("extraction", ext_loc) end
  if selfLimbDamage and selfLimbDamage.config then
    readBack("slcconfig", getMudletHomeDir() .. separator .. "slcconfig")
  end

	if disp then
		ataxia_Echo("Nap time. Don't come back soon, "..(gmcp and gmcp.Char and gmcp.Char.Name and gmcp.Char.Name.name or "thanks")..".")
	end
end

-- The merge of saved data into a live table, for a file and for a backup: our functions and live windows stay.
local function mergeData(loaded, target)
	-- A live Geyser/Adjustable GUI object (window, container, label, etc.) carries
	-- methods and a metatable; a serialized snapshot from table.save never does.
	-- GUI objects get serialized because some live in the saved `ataxia` namespace
	-- (e.g. ataxia.mnemosyne.map.window, ataxia.data.hunter.window). We must NOT
	-- merge a stale snapshot into the live object: recursing pollutes its internal
	-- state -- notably adding plain-table children to a container's windowList, so
	-- a later container:hide() (on gmcp.Room) crashes with "attempt to call method
	-- 'hide' (a nil value)". Leave any such live object entirely as-is.
	-- Detect via getmetatable ONLY -- never index t.hide/t.show. Live Geyser
	-- objects have metatables, and so do other runtime objects like Mudlet `db`
	-- proxies; indexing `.hide` on a db proxy fires its __index and errors with
	-- "access sheet 'hide' that does not exist". getmetatable has no side effects.
	local function isRuntimeObject(t)
		return getmetatable(t) ~= nil
	end
	-- A *serialized* Geyser snapshot (functions stripped by table.save, so
	-- isRuntimeObject can't catch it) restored into a fresh/empty key would
	-- become a methodless table that later crashes container:hide()/show() or
	-- label:move(). Recognise the GUI-internal fields Geyser objects carry.
	local function looksLikeSerializedGui(t)
		local ty = rawget(t, "type")
		return rawget(t, "windowList") ~= nil or rawget(t, "nestedLabels") ~= nil
			or rawget(t, "windowname") ~= nil
			or (type(ty) == "string" and (rawget(t, "container") ~= nil or rawget(t, "stylesheet") ~= nil))
	end
	-- Recursively drop serialized GUI snapshots from the loaded data BEFORE merging.
	-- Per-key checks in deepMerge miss GUI objects nested inside a subtree that gets
	-- assigned wholesale (e.g. ataxia.bars = { name = { window = <snapshot> } } when
	-- ataxia.bars doesn't exist yet). Stripping the whole loaded tree first guarantees
	-- no methodless GUI table is ever merged/assigned, at any depth.
	local function stripGui(t, seen)
		seen = seen or {}
		if seen[t] then return end
		seen[t] = true
		for k, v in pairs(t) do
			if type(v) == "table" then
				if looksLikeSerializedGui(v) then
					t[k] = nil
				else
					stripGui(v, seen)
				end
			end
		end
	end
	-- `seen` guards against cyclic/self-referential tables in the saved data
	-- (e.g. a stray back-reference stored into `ataxia`). Without it, a cycle
	-- makes deepMerge recurse forever -> stack overflow, which aborts the whole
	-- loader before the NDB/basher blocks and leaves ataxiaNDB nil.
	--
	-- A LIST (2026-12-18): the saved one takes the place of the default one, whole. Merged by index, the tail of a
	-- longer default list came back at each load (a card rule or a trait that the player had taken out), and a row
	-- became a mix of two rules. Named keys still merge, so a new setting arrives. Two limits:
	--   * a list of our CODE that the save also holds merges by index, or a row that a release adds would never reach an old
	--     save. CODE_LISTS names them (the balances we read, the chat tabs, the main stats of a class);
	--   * a list that holds functions or live objects is not data: it merges as before.
	-- A new row in a default list of the PLAYER therefore needs a one-shot migration (.claude/AGENTS.md).
	--
	-- AN ALL-CAPS NAME IS OURS (v4.7.847): a table of texts or weights (`M.BOON_SEED`, `M.BOON_WEIGHTS`) or a number of the tower's
	-- tactics (`S.HIT_RUN_WAIT_MAX`). The save holds a copy of each (126 names in the maintainer's file of 2026-12-23), and until now the copy won: a
	-- profile that got the package before its login went back to the old texts, weights and seconds, and saved them again. What our code has
	-- under such a name stays as the code has it, and a row that a release took out does not come back. An EMPTY table of the code is the place
	-- for a player's own values (`M.BOON_CLASS_WEIGHTS`): the save fills it.
	local CODE_LISTS = { bals = true, tabs = true, classPrimaryStat = true }
	local function oursStays(k, live)
		if type(k) ~= "string" or live == nil or not k:find("^%u[%u%d_][%u%d_]+$") then return false end
		return type(live) ~= "table" or next(live) ~= nil
	end
	local function rowKeys(t)
		local keys = {}
		for k in pairs(t) do if type(k) == "number" then keys[#keys + 1] = k end end
		table.sort(keys)
		return keys
	end
	local function holdsLive(t, seen)
		seen = seen or {}
		if seen[t] then return false end
		seen[t] = true
		if isRuntimeObject(t) then return true end
		for _, v in pairs(t) do
			if type(v) == "function" or type(v) == "userdata" then return true end
			if type(v) == "table" and holdsLive(v, seen) then return true end
		end
		return false
	end
	-- Puts the saved rows in place of the default rows of `dst`. True when it did: the caller then merges only the named keys.
	local function replaceList(src, dst)
		if dst[1] == nil or holdsLive(dst) then return false end
		local saved = rowKeys(src)
		-- Named keys and no row: a table that had no list part when it was saved. The default list is the new setting.
		if #saved == 0 and next(src) ~= nil then return false end
		-- A list of records takes records only, and a list of words takes no record: a reader indexes each row
		-- (`rule.mob`), and a number there is an error at every prompt. So a row has the type of the default rows, and a
		-- list with no sound row left keeps the default.
		local kind = type(dst[1])
		local records = kind == "table"
		local rows, sound = {}, 0
		for _, i in ipairs(saved) do
			if type(src[i]) == kind then
				sound = sound + 1
				rows[records and sound or i] = src[i] -- words keep their place: an armour slot can be empty
			end
		end
		if #saved > 0 and sound == 0 then return true end
		for _, i in ipairs(rowKeys(dst)) do dst[i] = nil end
		for i, v in pairs(rows) do dst[i] = v end
		return true
	end
	local function deepMerge(src, dst, seen, code)
		seen = seen or {}
		if seen[src] then return end
		seen[src] = true
		local listDone = not code and replaceList(src, dst)
		for k, v in pairs(src) do
			if listDone and type(k) == "number" then
				-- the list part is in place already
			elseif oursStays(k, dst[k]) then
				-- a name of our code: see above
			elseif type(v) == "table" then
				if type(dst[k]) == "table" then
					if not isRuntimeObject(dst[k]) then
						deepMerge(v, dst[k], seen, code or CODE_LISTS[k])
					end
					-- else: keep the live GUI/runtime object untouched
				elseif dst[k] == nil and not looksLikeSerializedGui(v) then
					dst[k] = v  -- plain data with no runtime object to protect
				end
				-- skip if dst[k] is a non-table (function, userdata, etc.)
			elseif type(dst[k]) ~= "function" then -- an old saved value never takes the place of our code
				dst[k] = v
			end
		end
	end
	stripGui(loaded)
	deepMerge(loaded, target)
end

-- The same for a namespace with its own file (shaman_system/002): a COPY of the backup is merged, so the two share no table.
function ataxia_mergeBackup(saved, live)
	mergeData(copyData(saved), live)
end

function ataxia_loadSettings()
	if ataxia.loaded then
		ataxia_Echo("Systems have already been initiliased.") 
		return 
	end

	local separator = string.char(getMudletHomeDir():byte()) == "/" and "/" or "\\"
	local file_loc = getMudletHomeDir() .. separator .. "ataxia"
	local bash_loc = getMudletHomeDir() .. separator .. "basher"
	local paths_loc = getMudletHomeDir()..separator.."basherpaths"
	local ndb_loc = getMudletHomeDir()..separator.."andb"
  local ext_loc = getMudletHomeDir()..separator.."extractLocations"

	-- Merge-load helper: loads saved data into target table without wiping
	-- existing keys. This preserves runtime functions and state that were
	-- set up by scripts before sysLoadEvent (e.g. ataxia.data.movement,
	-- ataxia.data.db.addChar). table.save can't serialize functions, so
	-- a plain table.load would replace sub-tables with function-less copies.
	-- Recursive merge: preserves functions at all nesting levels.
	-- table.save can't serialize functions or GUI objects, so we only
	-- recurse into sub-tables that ALREADY exist in the destination.
	-- A saved table with no dst counterpart is taken over; a serialized GUI object (like ataxia.data.hunter.window) is not.
	-- The data comes from a file (mergeLoad) or from the profile backup (issue #177): the same merge for both.
	local historyAdopted = false
	-- A SAVED ID IS NOT THIS SESSION'S ID (v4.7.831). `ataxia.mnemosyne` is saved, and with it the ids of its handlers and timers (`_explRoomH`,
	-- `_explTickT`, `map._roomHandler`). Merged over the live ones at login, the next import killed the OLD numbers: the handlers of the version
	-- before stayed, and each ran twice for the rest of the session (OURS, live 2026-12-23: 8 events of the explorer, the map and the reporter).
	-- The second run of the arrival handler put the 0.5 s settle over the 0.15 s of v4.7.785, at each of about 1,360 empty arrivals in 8 wade records.
	-- So an id in a save is dropped: a number under a name with a leading underscore that ends in T, H, Timer, Trig or Handler.
	local function dropIds(t, seen)
		if seen[t] then return end
		seen[t] = true
		for k, v in pairs(t) do
			if type(v) == "table" then dropIds(v, seen)
			elseif type(v) == "number" and type(k) == "string" and (k:find("^_.*%l[TH]$") or k:find("^_.*Timer$") or k:find("^_.*Trig$") or k:find("^_.*Handler$")) then t[k] = nil end
		end
	end
	local function mergeSaved(loaded, target)
		if target == ataxia then dropIds(loaded, {}) end
		-- A save from before v4.7.596 holds a copy of the run history. Its own file is as new or newer
		-- (mnemosyne/007 has read it by now), and merged over it the copy put back an older run number.
		-- It counts only when that file gave nothing.
		local M = target == ataxia and type(ataxia.mnemosyne) == "table" and ataxia.mnemosyne
		local old = M and type(loaded.mnemosyne) == "table" and loaded.mnemosyne
		if old and old.history and M._historyEmpty then
			if M._historyEmpty() then historyAdopted = true else old.history = nil end
		end
		mergeData(loaded, target)
	end
	local function mergeLoad(path, target)
		local loaded = {}
		table.load(path, loaded)
		mergeSaved(loaded, target)
	end

	-- Try primary file, then .bak (findFile, top of this file: each only if it loads), then profile backup

	-- Isolate the main-settings load: a failure here (e.g. a stack overflow from a
	-- cyclic save merged by deepMerge) must NOT abort the whole loader, or every
	-- later block -- basher, paths, extraction, and critically the NDB block that
	-- assigns ataxiaNDB -- never runs. On failure we warn and fall through to the
	-- self-healing defaults below and the remaining sub-loads.
	local ok_main, err_main = pcall(function()
		local ataxia_file, diskBad = findFile(file_loc)
		if not ataxia_file then
			if _ataxia_backup and _ataxia_backup.ataxia then
				-- Say which it was (2026-12-03): since findFile, a save that is there but does not load comes here
				-- too, and "not found" sent the player looking for a file that exists.
				if diskBad then
					ataxia_Echo("Disk save found, but neither it nor its .bak loads -- restoring from profile backup.")
				else
					ataxia_Echo("Disk save not found -- restoring from profile backup.")
				end
				-- The same merge as for a file (issue #177). The backup holds data only (sanitizeForSave drops functions and
				-- windows); until then it was copied over each live namespace, and ataxia.mnemosyne, ataxia.armour, ataxia.bars
				-- and others had no functions until a reload. A copy, because the merge drops parts of what it reads and the
				-- live tables must not share tables with the backup.
				local okMerge, errMerge = pcall(function() mergeSaved(copyData(_ataxia_backup.ataxia), ataxia) end)
				if not okMerge then
					-- The save at the end of this load writes the backup again, from what we have now: keep the only good copy.
					_ataxia_backup.ataxia_unrestored = _ataxia_backup.ataxia_unrestored or _ataxia_backup.ataxia
					ataxia_Echo("The restore stopped; the old backup is kept as _ataxia_backup.ataxia_unrestored.")
					error(errMerge, 0)
				end
			elseif diskBad then
				-- Not a first start: `atinstall` would reset what the player can still get back from that file.
				-- Both are copied now: the save at the end of this load writes over the file, and the next one over its .bak.
				local kept = {}
				for _, path in ipairs({ file_loc, file_loc .. ".bak" }) do
					local state, why, data = checkSaveFile(path)
					kept[#kept + 1] = state == "damaged" and keepDamaged(path, why, data) or nil
				end
				ataxiaEcho("Your saved settings are there, but neither the file nor its .bak loads. I run on the defaults now. "
					.. (#kept > 0 and "Kept: <green>" .. table.concat(kept, "<NavajoWhite> and <green>") .. "<NavajoWhite>. Do not type atinstall before you have looked at them."
					or "I could not copy it: save <green>" .. tostring(file_loc) .. "<NavajoWhite> yourself before you type anything. Do not type atinstall."))
			else
				ataxiaEcho("No saved settings here, so this is your first start. Connect to Achaea, then type <green>atinstall<NavajoWhite> "
					.. "(twice) and <green>abinstall<NavajoWhite>. The guide: <green>atut<NavajoWhite>. The settings: <green>levi setup<NavajoWhite>.")
			end
		else
			mergeLoad(ataxia_file, ataxia)
		end
		-- The armour's own file is written at each change, the copy in the main file only at a save: after a crash the copy is
		-- the older one, and it has just been merged over the profiles (the review of 2026-12-18).
		if type(ataxia.armour) == "table" and ataxia.armour.afterSettingsLoad then pcall(ataxia.armour.afterSettingsLoad) end
		-- The next save of this file drops that copy, so the history file gets it now.
		-- Then its closed climbs go to the archive (mnemosyne/007, v4.7.599), which needs the file.
		if historyAdopted then
			local M = ataxia.mnemosyne
			M._historySave()
			if M._historyTidy then M._historyTidy() end
		end
	end)
	if not ok_main then
		ataxia_Echo("Warning: main settings failed to load ("..tostring(err_main).."). Continuing with defaults; other systems will still load.")
	end

	-- Self-healing: ensure critical settings sub-tables exist after load
	-- (protects against corrupted save files missing these keys)
	ataxia.settings = ataxia.settings or {}
	if not ataxia.settings.defences then
		ataxia.settings.defences = { current = "", defup = {}, keepup = {} }
	end
	ataxia.settings.have = ataxia.settings.have or {}
	ataxia.settings.use = ataxia.settings.use or {}
	ataxia.settings.sipping = ataxia.settings.sipping or {}
	ataxia.settings.precache = ataxia.settings.precache or {}
	ataxia.settings.highlighting = ataxia.settings.highlighting or {}
	ataxia.settings.prompt = ataxia.settings.prompt or {}
	ataxia.settings.raid = ataxia.settings.raid or {}
	if ataxia.settings.raid.mindnet == nil then ataxia.settings.raid.mindnet = true end
	ataxia.settings.fishing = ataxia.settings.fishing or {}
	ataxia.settings.weapons = ataxia.settings.weapons or {}
	-- What the commands deleted in v4.7.806 left in a save (the target lists: below, after the basher file), and the answers of an old weapon scan.
	if ataxia.weaponDetect then ataxia.weaponDetect.suggested = nil end
	ataxia.settings.resetonlogin, ataxia.settings.relayingto = nil, nil
	if ataxia.bardStuff then ataxia.bardStuff.ariaBash, ataxia.bardStuff.bashHarms, ataxia.bardStuff.rapierLevel = nil, nil, nil end
	ataxia.settings.user = ataxia.settings.user or {}
	ataxia.settings.reporting = ataxia.settings.reporting or { enabled = false, contemplate = true, url = "http://104.128.56.238:8000" }
	ataxia.curingprio = ataxia.curingprio or {}

  -- MNEMOSYNE RUN STATE IS TRANSIENT, BUT IT IS STORED UNDER `ataxia` (v4.7.299).
  -- `sanitizeForSave` keeps plain scalar tables, and `deepMerge` above ends in an unconditional
  -- `dst[k] = v`, so a previous session's `run.active` / `ripple` / `publicId` / `lastOffered`
  -- come back from disk and win. That is not only a telemetry concern: `run.boss` steers the
  -- Bard's dance choice and makes the legend deck withhold Xylthus, and `run.ripple` feeds the
  -- swarm's depth-scaled thresholds -- none of which is gated on reporting being enabled, while
  -- the only thing that CLEARS the state (`_resetRun`, via startRun/endRun) is.
  -- Placed after the whole main-load pcall so it covers the `_ataxia_backup` restore branch too,
  -- which copies the same keys in wholesale. Same shape as the Berserker's Edge revert below.
  if ataxia.mnemosyne and ataxia.mnemosyne._clearStaleRun then
    pcall(ataxia.mnemosyne._clearStaleRun)
  end
  -- ...AND ITS HTTP QUEUE CAME BACK TOO (v4.7.336). `ataxia.mnemosyne._busy`/`_queue` are merged
  -- back by the same deepMerge. A save that caught a POST in flight restored `_busy = true` with
  -- no request and no watchdog behind it, so `_pump` returned early forever and every report after
  -- it queued silently (711 of them, about nine runs, in the live save). `_resumeQueue` clears the
  -- flag and sends the restored requests in order. It has to run HERE, after the merge: the script
  -- body's own call ran first, on an empty queue. This is also the path an XML reimport takes on a
  -- fresh start (sysInstallPackage -> ataxia_updateApplied -> ataxia_loadSettings).
  if ataxia.mnemosyne and ataxia.mnemosyne._resumeQueue then
    pcall(ataxia.mnemosyne._resumeQueue, "restored from disk")
  end
  -- A save taken during a CURINGSET LIST read keeps `_csCallbacks` as an empty table, which
  -- ataxia_curingsetRefresh (009) takes for a capture in flight, for good. After the merge, which is
  -- what brings it back.
  ataxia._csCallbacks, ataxia._csLines, ataxia._csCollectT, ataxia._csEndT, ataxia._csTimer = nil, nil, nil, nil, nil
  -- Two more ids that v4.7.598 moved to ataxiaTemp (005_Balance_Tracking, 006_Pariah_Cooldown). An old save
  -- still holds them, and the merge brings them back. They are CLEARED, never killed: deepMerge writes every
  -- saved scalar over the live one, so the field held an id of an EARLIER session (never this session's
  -- handler or timer), and killing it could kill an unrelated handler or timer that has that number now.
  if type(ataxia.bals) == "table" then ataxia.bals.handler = nil end

	ataxia_Echo("I suppose I can lend you my aid. Go and annihilate our foes.")

	local ok_bash, err_bash = pcall(function()
	local bash_file = findFile(bash_loc)
	if not bash_file then
    if _ataxia_backup and _ataxia_backup.basher then
      -- Merged, as a file is: the defaults that the scripts set at load stay (issue #177).
      ataxiaBasher = ataxiaBasher or {}
      local okMerge, errMerge = pcall(ataxia_mergeBackup, _ataxia_backup.basher, ataxiaBasher)
      if not okMerge then -- as for the main settings: the save at the end of this load writes the backup again
        _ataxia_backup.basher_unrestored = _ataxia_backup.basher_unrestored or _ataxia_backup.basher
        ataxia_Echo("The restore stopped; the old backup is kept as _ataxia_backup.basher_unrestored.")
        error(errMerge, 0)
      end
      ataxia_Echo("Bashing systems restored from profile backup.")
    else
      ataxia_Echo("Bashing systems not yet enabled.")
    end
	else
		if ataxiaBasher then
			mergeLoad(bash_file, ataxiaBasher)
		else
			ataxiaBasher = {}
			table.load(bash_file, ataxiaBasher)
		end
		ataxia_Echo("Bashing systems enabled, go and lay waste.")
	end
	end)
	if not ok_bash then
		ataxia_Echo("Warning: bashing systems failed to load ("..tostring(err_bash)..").")
	end
  -- The old saved Pariah timer id (now ataxiaTemp.swarmDevourTimerId): cleared, never killed (see ataxia.bals.handler above).
  if type(ataxiaBasher) == "table" then ataxiaBasher.swarmDevourTimerId = nil end
  -- `cbkey` (gone since v4.7.806) kept its word among the names of a target list, where each loop took it for a denizen.
  if type(ataxiaBasher) == "table" and type(ataxiaBasher.targetList) == "table" then
    for _, list in pairs(ataxiaBasher.targetList) do
      if type(list) == "table" then list.keyword = nil end
    end
  end
  -- Initialize hyena maul cooldown for Infernal PVE (30s cooldown, starts ready)
  -- A saved `false` counts too (v4.7.804): its timer died with the session that started it, no round then sends the order, and so no
  -- ready line ever comes. Only a timer of THIS session keeps the pet down; an order sent too early is refused and starts it again.
  if ataxiaBasher and not ataxiaBasher_hyenaMaulTimer then
    ataxiaBasher.hyenaMaulReady = true
  end
  -- Initialize falcon rake cooldown for Runewarden PVE (30s cooldown, starts ready)
  if ataxiaBasher and not ataxiaBasher_falconRakeTimer then
    ataxiaBasher.falconRakeReady = true
  end
  if ataxiaBasher and not (ataxiaTemp and ataxiaTemp.swarmDevourTimerId) then
    ataxiaBasher.swarmDevourReady = true
  end

  -- BERSERKER'S EDGE DEFENSIVE REVERT, ON LOAD (review CRITICAL, 2026-09-03).
  -- `ataxiaBasher_berserkersEdgeApply/Revert` (basher/001) pin `ataxiaBasher.rageFloor` to 100
  -- for the boon's duration -- and that field, plus the two bookkeeping keys it saves the prior
  -- floor under, all live on `ataxiaBasher`, which is SERIALIZED wholesale. The only revert call
  -- sites were the confirmed Mnemosyne run-end and the wade-entry defensive reset in
  -- `mnemosyne/001_Run_Start.lua` -- neither of which fires on a plain disconnect/reconnect or a
  -- SYSUPDATE reload mid-run. A player holding the boon who drops connection before the run ends
  -- keeps rageFloor pinned at 100 on disk, silently starving every one of the 37 rotation
  -- affordability checks `ataxiaBasher_rageAfford` gates -- in and out of Mnemosyne, PvE or PvP --
  -- until the next wade's defensive reset or a manual `bash floor`. Reverting here is safe even
  -- for a run still genuinely in progress: it costs at most a few seconds at the pre-boon floor
  -- until the next wade re-applies it, against leaving a normal bashing session silently capped.
  if ataxiaBasher_berserkersEdgeRevert then
    pcall(ataxiaBasher_berserkersEdgeRevert)
  end

  if ataxiaBasher then
    local ok_paths, err_paths = pcall(function()
    local paths_file = findFile(paths_loc)
    if not paths_file then
      if _ataxia_backup and _ataxia_backup.basherpaths then
        ataxiaBasherPaths = deepcopy(_ataxia_backup.basherpaths)
        ataxia_Echo("Paths restored from profile backup.")
      else
        ataxiaBasherPaths = {}
        ataxia_Echo("Area paths not yet enabled. Will have to start those from scratch, I'm afraid.")
      end
    else
      ataxia_Echo("Paths have been acquired for bashing.")
      ataxiaBasherPaths = {}
      table.load(paths_file, ataxiaBasherPaths)
    end
    end)
    if not ok_paths then
      ataxia_Echo("Warning: bashing paths failed to load ("..tostring(err_paths)..").")
    end
  end

  local ok_ext, err_ext = pcall(function()
  local ext_file = findFile(ext_loc)
  if ext_file then
    ataxiaExtraction = {}
    table.load(ext_file, ataxiaExtraction)
    ataxiaEcho("Loaded extraction database.")
  elseif _ataxia_backup and _ataxia_backup.extraction then
    ataxiaExtraction = deepcopy(_ataxia_backup.extraction)
    ataxiaEcho("Extraction database restored from profile backup.")
  end
  end)
  if not ok_ext then
    ataxia_Echo("Warning: extraction database failed to load ("..tostring(err_ext)..").")
  end

	local ok_ndb, err_ndb = pcall(function()
		local ndb_file = findFile(ndb_loc)
		if not ndb_file then
			if _ataxia_backup and _ataxia_backup.ndb then
				ataxiaNDB = ndbData(deepcopy(_ataxia_backup.ndb))
				ataxiaEcho("Name database restored from profile backup.")
			else
				ataxiaEcho("Name database not initialised. Loading default settings.")
				ataxiaNDB_Install()
			end
		else
			-- Load into a temp table first; only commit to ataxiaNDB once the load AND
			-- migration have succeeded. If table.load throws on a corrupt/locked file,
			-- ataxiaNDB is left untouched (nil) rather than a half-populated {} that a
			-- later save would write back over the still-good on-disk file.
			local loaded = {}
			table.load(ndb_file, loaded)
			-- Migrate array tables to hash tables (one-time)
			local function migrateArrayToHash(tbl)
				if not tbl or not tbl[1] then return tbl or {} end
				local hash = {}
				for _, v in ipairs(tbl) do hash[v] = true end
				return hash
			end
			loaded.notPlayers = migrateArrayToHash(loaded.notPlayers)
			loaded.divine = migrateArrayToHash(loaded.divine)
			ataxiaNDB = ndbData(loaded)
			ataxiaEcho("Name database loaded in.")
		end
	end)
	if not ok_ndb then
		-- Do NOT ataxiaNDB_Install() on a load throw: that calls ataxia_saveSettings()
		-- and would overwrite a present-but-unreadable `andb` with an empty DB,
		-- destroying the user's data. Prefer the in-memory profile backup; otherwise
		-- leave ataxiaNDB nil so the on-disk file survives for manual recovery.
		ataxiaEcho("Warning: name database failed to load ("..tostring(err_ndb)..").")
		if not ataxiaNDB and _ataxia_backup and _ataxia_backup.ndb then
			ataxiaNDB = ndbData(deepcopy(_ataxia_backup.ndb))
			ataxiaEcho("Name database restored from profile backup instead.")
		end
	end

  -- Load Legend Deck Manager state
  if ldm and ldm.load then
    local ok_ldm, err_ldm = pcall(ldm.load)
    if not ok_ldm then
      ataxia_Echo("Warning: legend deck failed to load ("..tostring(err_ldm)..").")
    end
  end

  -- Load SLC config
  local ok_slc, err_slc = pcall(function()
  local slc_file = findFile(getMudletHomeDir() .. separator .. "slcconfig")
  if slc_file then
    local saved = {}
    table.load(slc_file, saved)
    if ataxia_parryMigrate then ataxia_parryMigrate(saved) end
    selfLimbDamage = selfLimbDamage or {}
    selfLimbDamage.config = selfLimbDamage.config or {}
    for k, v in pairs(saved) do
      selfLimbDamage.config[k] = v
    end
  elseif _ataxia_backup and _ataxia_backup.slcconfig then
    selfLimbDamage = selfLimbDamage or {}
    selfLimbDamage.config = selfLimbDamage.config or {}
    if ataxia_parryMigrate then ataxia_parryMigrate(_ataxia_backup.slcconfig) end
    for k, v in pairs(_ataxia_backup.slcconfig) do
      selfLimbDamage.config[k] = v
    end
  end
  end)
  if not ok_slc then
    ataxia_Echo("Warning: SLC config failed to load ("..tostring(err_slc)..").")
  end

  -- Load Item Catalog state
  if itemCatalog and itemCatalog.load then
    local ok_cat, err_cat = pcall(itemCatalog.load)
    if not ok_cat then
      ataxia_Echo("Warning: item catalog failed to load ("..tostring(err_cat)..").")
    end
  end

  -- Mark fully loaded only after every subsystem above has been attempted, so an
  -- interrupted load is retried on the next sysLoadEvent instead of being
  -- permanently short-circuited by the `if ataxia.loaded then return` guard at the
  -- top of this function. (ataxiaNDB and the other globals are only assigned inside
  -- the pcall-isolated blocks above; committing this flag too early is what left
  -- ataxiaNDB nil, which is what made qwp wrongly report the NDB as not loaded.)
  ataxia.loaded = true

  if ataxia_mapperStub then ataxia_mapperStub() end
  raiseEvent("ataxia system loaded")
	ataxia_saveSettings(false)
end

function ataxia_defaultSettings()
	ataxia.settings = {
		--Defence related.
		defences = {
			current = "",
			defup = {
			},
			keepup = {
			},
		},
		--Specific skills.
		have = {
			breathing = true,
			clot = true,
			deathsight = true,
			focus = true,
			insomnia = false,
			parry = true,
			rage = true,
			transmute = false,
		},
		--Use said skills.
		use = {
			breathing = true,
			clot = true,
			deathsight = true,
			focus = true,
			insomnia = false,
			parry = true, -- as the login sets it: `atinstall` puts this table over it, and no parry went out for the rest of the session
			rage = false,
			transmute = false,
		},
		--For vitals-related things.
		sipping = {
			manause = 30,
			mosshealth = 70,
			mossmana = 60,
			siphealth = 80,
			sipmana = 70,
			-- Monk transmute (Kaido) is a gap-filler for when sip balance is DOWN: fire only at
			-- or below transmuteat% health, top back up to transmuteto%, never spending mana
			-- past the manause% floor. See ataxiaBasher_monkBashing2.
			transmuteat = 70,
			transmuteto = 99,
		},
		--Precaching herbs.
		precache = {
		},
		-- PvE bashing curing profile (ataxia/008_Bash_Curing_Profile.lua). A server-side
		-- curingset holding the PvE priority table -- limbs first, mental spray parked --
		-- switched on "basher enabled" and back on "basher disabled". `installed` flips only
		-- after the one-time `aconfig bashcuring install` finishes writing the set.
		bashcuring = {
			enabled = true,
			installed = false,
			setname = "bash",
			restoreTo = "normal",
		},
		--Other stuff that doesn't fall into above categories.
		aeoncommandblock = true,
		-- Monk bashing: false = Shikudo staff combos / Tekura, true = mind crush + DRS.
		-- Must be a real boolean, never nil: ataxiaBasher_monkBashing2 branches on it.
		crushbash = false,
		gagclot = true,
    highlighting = {guards = true, sigils = true, totems = true, runes = true, bals = true, limbs = true},
		looting = true,
		paused = false,
		prompt = {timestamp = true, afflictions = true},
		separator = ";",
		customprompt = "#grey@timestamp #white[#hcolour@health#white] #white[#mcolour@percentmana#white] #gold|@targetinfo#gold|[@affs] @paused",
		roomshorten = "normal",
		autogallop = false,
    avoidType = "physical",  -- Options: physical, mental, arcane, aoe
    metaboliseAff = "paralysis",  -- METABOLISE <aff> on every defup; false = off (deffing/001)
    extispicy = true,  -- Alchemist: DISSECT the rat corpse after a rat kill while the defence is down (class_things/005)
    robesImbue = "auto",  -- Alchemist ROBES IMBUE: "auto" = worst 4 damage types taken, false = off, or fixed symbols (class_things/004)
    raid = {enabled = false},
    fishing = {
      bait = "shrimp",
      type = "normal",
      direction = "n",
      enabled = false,
      count = 0,
    }
	}
	ataxia.curingprio = {}
	ataxia.bardStuff = {symphony = false, harmsList = {}, instrument = "lyre", bashTempo = "vivace", bashCompose = "paean prelude scherzo sonata maqam", bashPunctuate = false}
	ataxia.sylvanStuff = {propagateList = {arms = false, legs = false, head = false, body = false}}

	-- User-configurable weapons, mount, artefacts (populated via Setup Wizard)
	ataxia.settings.weapons = {}
	ataxia.settings.user = {
		mount = nil,
		artefacts = {
			pendant = nil,
			bracelet = nil,
			belt = nil,
			ring = nil,
			earrings = {},
		},
	}

	-- Mnemosyne Run Tracker reporting (token entered in-game via `mnem token`)
	ataxia.settings.reporting = {
		enabled = false,
		contemplate = true,
		token = nil,
		url = "http://104.128.56.238:8000",
	}

	--ataxia_resetPrios()
	ataxia_Echo("Default systems have been enabled. Enjoy.")
	ataxia_saveSettings(false)
end


-- The logout save, at EACH disconnect. Never a one-shot (`, true`): Mudlet wraps a one-shot in a new closure, so each reimport
-- added one more save to the first logout, and no later disconnect of that Mudlet session saved anything
-- (OURS, 2026-12-21: six saves in 2.2 s after five reimports; 2026-12-20: none at the second logout).
registerAnonymousEventHandler("sysDisconnectionEvent", "ataxia_saveSettings")
registerAnonymousEventHandler("sysLoadEvent", "ataxia_loadSettings")

-- Guarantee ataxia.bardStuff exists with all fields at package load. Many scripts, triggers,
-- and aliases index ataxia.bardStuff.* directly (instrument, symphony, tunesmith,
-- bashTempo, bashCompose, bashPunctuate); if a save predates a field -- or the loader hasn't
-- populated it yet -- those would nil-error (e.g. Queue Scanning, bashpunctuate). This backfills
-- missing fields WITHOUT clobbering saved values, and runs before sysLoadEvent merges the save.
ataxia = ataxia or {}
ataxia.bardStuff = ataxia.bardStuff or {}
for k, v in pairs({
	symphony = false, harmsList = {},
	instrument = "lyre", bashTempo = "vivace",
	bashCompose = "paean prelude scherzo sonata maqam", bashPunctuate = false,
	footworkFlourish = true,
}) do
	if ataxia.bardStuff[k] == nil then ataxia.bardStuff[k] = v end
end
-- FOOTWORK FLOURISH DEFAULTS ON (v4.7.312, user: "We should flourish from the front to get to the
-- back"). v4.7.311 shipped it opt-in and its backfill wrote `false` into every existing save, so
-- flipping the default above reaches nobody -- migrate ONCE behind a persisted marker, the same
-- shape as the tempo migration below; a later `bashflourish off` is respected thereafter.
if not ataxia.bardStuff.footworkFlourishDefaulted then
	ataxia.bardStuff.footworkFlourishDefaulted = true
	if ataxia.bardStuff.footworkFlourish == false then ataxia.bardStuff.footworkFlourish = true end
end
-- VIVACE REPLACES MODERATO AS THE DEFAULT (v4.7.311). The 2026-09-16 tempo analysis (see
-- .claude/classes/bard.md, "Tempo: the numbers") put Vivace first. The game's own numbers are 1/6/3 (2026-11-13), not
-- the 1/6/5 of that analysis: 3 of 10 hits from the back against Moderato's 2 of 7, so it is still first, by about 1%. Migrated ONCE behind a persisted marker (the `panicAt35` shape): the old
-- default is moved off, but a user who later types `bashtempo moderato` is not dragged back on
-- every load.
if not ataxia.bardStuff.tempoVivaceMigrated then
	ataxia.bardStuff.tempoVivaceMigrated = true
	if ataxia.bardStuff.bashTempo == "moderato" then ataxia.bardStuff.bashTempo = "vivace" end
end