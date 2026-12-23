--[[mudlet
type: script
name: Flag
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

-- `levi flag <note>`: one file for the package's maintainer team, instead of pasted logs.
-- Format (v1) is read by a Python reader: .claude/projects/mnemosyne/10-wade-log.md, "The flag files".
-- It only reads the client and writes ONE file. It sends nothing to the game.
ataxia = ataxia or {}

local TAIL = 200

local function oneLine(text, fallback)
  text = tostring(text == nil and "" or text)
  text = text:gsub("[%c]", " "):gsub("[^\32-\126]", "?"):gsub("%s+", " "):match("^%s*(.-)%s*$")
  if text == "" then return fallback or "" end
  return text
end

-- A console line: control characters (also \r) removed, non-ASCII -> "?"; spaces stay as they are.
local function asciiLine(text)
  return (tostring(text):gsub("%c", ""):gsub("[^\32-\126]", "?"))
end

local function field(...)
  local v = ...
  for _, key in ipairs({ select(2, ...) }) do
    if type(v) ~= "table" then return nil end
    v = v[key]
  end
  return v
end

local function affList()
  local out = {}
  for name, v in pairs(ataxia.afflictions or {}) do
    if v and v ~= 0 then out[#out + 1] = oneLine(name) end
  end
  table.sort(out)
  return #out > 0 and table.concat(out, ",") or "none"
end

local function tailLines()
  local out = {}
  local okN, n = pcall(function() return (getLineCount and getLineCount("main")) or 0 end)
  n = okN and tonumber(n) or 0
  if n > 0 and getLines then
    local okG, got = pcall(getLines, "main", math.max(0, n - TAIL), n)
    if okG and type(got) == "table" then
      local keys = {}
      for k in pairs(got) do keys[#keys + 1] = k end
      table.sort(keys)
      for _, k in ipairs(keys) do out[#out + 1] = asciiLine(got[k]) end
    end
  end
  while #out > TAIL do table.remove(out, 1) end
  return out
end

function ataxia_flagBuild(note)
  local epoch = math.floor(tonumber(getEpoch and getEpoch()) or os.time())
  local gm = gmcp or {}
  local vit = field(gm, "Char", "Vitals") or {}
  local info = field(gm, "Room", "Info") or {}
  local mnem = ataxia.mnemosyne or {}
  local run, explore = mnem.run or {}, mnem.explore or {}
  local decisions = ""
  if ataxiaWhy and ataxiaWhy.state then
    local ok, st = pcall(ataxiaWhy.state)
    if ok and type(st) == "table" and st.path then decisions = tostring(st.path) end
  end
  local lines = {
    "LEVI FLAG v1",
    "time: " .. os.date("%Y-%m-%dT%H:%M:%S", epoch),
    "epoch: " .. epoch,
    "version: " .. oneLine(ataxiaVersion, "unknown"),
    "note: " .. oneLine(note, "no note"),
    "room: " .. oneLine(tostring(info.num or "?") .. " " .. tostring(info.name or "?")),
    "vitals: " .. string.format("%s/%s %s/%s", oneLine(vit.hp, "?"), oneLine(vit.maxhp, "?"),
      oneLine(vit.mp, "?"), oneLine(vit.maxmp, "?")),
    "mnem: " .. string.format("ripple=%s inTower=%s explore=%s paused=%s", tostring(tonumber(run.ripple) or 0),
      tostring((ataxiaBasher and ataxiaBasher.inMnemosyne) and true or false),
      explore.on and "on" or "off", tostring(run.paused and true or false)),
    "class: " .. oneLine(field(gm, "Char", "Status", "class"), "?"),
    "affs: " .. affList(),
    "decisions: " .. oneLine(decisions),
    "--- last " .. TAIL .. " lines ---",
  }
  for _, l in ipairs(tailLines()) do lines[#lines + 1] = l end
  return table.concat(lines, "\n") .. "\n", epoch
end

function ataxia_flagWrite(note)
  local path, file
  local ok, err = pcall(function()
    local body, epoch = ataxia_flagBuild(note)
    local base = (getMudletHomeDir and getMudletHomeDir() or ".") .. "/wades"
    local dir = base .. "/flags"
    if lfs and lfs.mkdir then lfs.mkdir(base); lfs.mkdir(dir) end
    local stem = dir .. "/" .. os.date("%Y-%m-%d_%H%M%S", epoch)
    path = stem .. ".txt"
    local n = 1
    while n < 100 do
      local probe = io.open(path, "rb")
      if not probe then break end
      probe:close()
      n = n + 1
      path = stem .. "_" .. n .. ".txt"
    end
    file = assert(io.open(path, "wb"))
    assert(file:write(body))
    local closed, closeError = file:close()
    file = nil
    assert(closed, closeError)
  end)
  if file then pcall(function() file:close() end) end
  if not ok then return nil, tostring(err), path end
  return path
end

local function say(text)
  if leviEcho then pcall(leviEcho, "flag", text) elseif ataxiaEcho then pcall(ataxiaEcho, text) end
end

function ataxia_flagCommand(note)
  local path, err, tried = ataxia_flagWrite(note)
  if not path then
    say("<indian_red>FAILED<reset> -- the flag file was not written (" .. oneLine(err) .. "). Check the folder "
      .. oneLine(tried or "wades/flags") .. " and the disk space. Nothing was sent to the game.")
    return false, err
  end
  say("<green>FLAGGED<reset> -- written to <white>" .. path .. "<reset>. The 15-minute task will pick it up.")
  return true, path
end
