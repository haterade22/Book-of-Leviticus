-- levi flag: loads the real script and the real alias; writes to an isolated temp profile.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local realOsDate, realIo = os.date, io
local SCRIPT = "src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/050_Flag.lua"
local ALIAS = "src_new/aliases/levi_ataxia/for_levi/levi_062424/207_Flag.lua"
local windows = package.config:sub(1, 1) == "\\"
local dir = os.tmpname()
if windows and dir:sub(1, 1) == "\\" then dir = (os.getenv("TEMP") or os.getenv("TMP")) .. dir end
os.remove(dir)
local function shellPath(p) return windows and p:gsub("/", "\\") or p end
local dirs, files, echoes, mkdirCalls = {}, {}, {}, {}
local function mkdir(p)
  mkdirCalls[#mkdirCalls + 1] = p
  if dirs[p] then return nil, "exists" end
  os.execute((windows and 'mkdir "' or 'mkdir -p "') .. shellPath(p) .. '" ' .. (windows and "2>nul" or "2>/dev/null"))
  dirs[p] = true
  return true
end
local FLAGFILE = dir .. "/wades/flags/2026-12-14_115203.txt"

local function consoleLines(n)
  local t = {}
  for i = 1, n do t[i] = "game line " .. i end
  return t
end

local function cleanFiles()
  os.remove(FLAGFILE)
  os.remove(dir .. "/wades/flags/2026-12-14_115203_2.txt")
end
local function dropFolders()
  cleanFiles()
  for _, p in ipairs({ dir .. "/wades/flags", dir .. "/wades", dir }) do
    os.execute('rmdir "' .. shellPath(p) .. '" ' .. (windows and "2>nul" or "2>/dev/null"))
  end
  dirs = {}
end

local function fresh()
  dropFolders()
  echoes, mkdirCalls = {}, {}
  ataxiaVersion = "4.7.999"
  ataxia = { afflictions = { asthma = true, burning = 2, paralysis = 0, slickness = true } }
  ataxiaBasher = { inMnemosyne = true }
  ataxia.mnemosyne = { run = { ripple = 14, paused = false }, explore = { on = true } }
  ataxiaWhy = { state = function() return { path = "C:/p/decisions/2026-12-14_1100_Magi.log" } end }
  gmcp = {
    Room = { Info = { num = 1234, name = "A dark hall" } },
    Char = { Vitals = { hp = "3000", maxhp = "4000", mp = "2500", maxmp = "3500" }, Status = { class = "Magi" } },
  }
  getEpoch = function() return 1796000000.5 end
  getMudletHomeDir = function() return dir end
  leviEcho = function(tag, text) echoes[#echoes + 1] = tag .. "|" .. text end
  lfs = { mkdir = mkdir }
  send, sendAll = nil, nil
  getLineCount = function() return 250 end
  getLines = function(win, from, to)
    local t = {}
    for i = from, to - 1 do t[#t + 1] = "game line " .. (i + 1) end
    return t
  end
  os.date = function(fmt, t)
    if fmt == "%Y-%m-%dT%H:%M:%S" then return "2026-12-14T11:52:03" end
    if fmt == "%Y-%m-%d_%H%M%S" then return "2026-12-14_115203" end
    return realOsDate(fmt, t)
  end
  dofile(SCRIPT)
end

local function command(arg)
  matches = { "levi flag " .. (arg or ""), arg }
  dofile(ALIAS)
end
local function read(p)
  local f = realIo.open(p or FLAGFILE, "rb")
  if not f then return nil end
  local s = f:read("*a"); f:close(); return s
end
local HEADER = table.concat({
  "LEVI FLAG v1",
  "time: 2026-12-14T11:52:03",
  "epoch: 1796000000",
  "version: 4.7.999",
  "note: the lock broke",
  "room: 1234 A dark hall",
  "vitals: 3000/4000 2500/3500",
  "mnem: ripple=14 inTower=true explore=on paused=false",
  "class: Magi",
  "affs: asthma,burning,slickness",
  "decisions: C:/p/decisions/2026-12-14_1100_Magi.log",
  "--- last 200 lines ---",
}, "\n") .. "\n"

local ok, err = pcall(function()
describe("levi flag", function()
  it("the alias takes a note, and no note, and nothing else", function()
    fresh()
    local f = realIo.open(ALIAS, "rb"); local src = f:read("*a"); f:close()
    expect(src).toContain("regex: '^levi flag(?: (.*))?$'")
    expect(src).toContain("ataxia_flagCommand(matches[2])")
    local rx = src:match("regex: '([^']*)'")
    local function hit(line)
      for _, pat in ipairs({ "^levi flag$", "^levi flag .*$" }) do
        if line:match(pat) then return true end
      end
      return false
    end
    expect(rx).toBe("^levi flag(?: (.*))?$")
    expect(hit("levi flag")).toBeTrue()
    expect(hit("levi flag x")).toBeTrue()
    expect(hit("levi flags")).toBeFalse()
    command("the lock broke")
    expect(read()).toContain("note: the lock broke\n")
    cleanFiles()
  end)
  it("console lines and vitals are ASCII: control characters removed, non-ASCII -> ?", function()
    fresh()
    getLineCount = function() return 2 end
    getLines = function() return { "caf\195\169 \27[1mbold\r", "a\tb  c" } end
    gmcp.Char.Vitals.hp = "30\n00"
    command("x")
    local body = read()
    expect(body).toContain("vitals: 30 00/4000 2500/3500\n")
    expect(body:match("%-%-%- last 200 lines %-%-%-\n(.*)$")).toBe("caf?? [1mbold\nab  c\n")
    expect(body:find("[^\n\32-\126]")).toBeNil()
    cleanFiles()
  end)
  it("a console that raises still gives the header with an empty tail", function()
    fresh()
    getLines = function() error("no console") end
    command("x")
    local body = read()
    expect(body).toContain("--- last 200 lines ---\n")
    expect(body:sub(-#"--- last 200 lines ---\n")).toBe("--- last 200 lines ---\n")
    cleanFiles()
  end)
  it("writes the exact format: header, then the last 200 console lines verbatim", function()
    fresh()
    command("the lock broke")
    local body = read()
    local want = {}
    for i = 51, 250 do want[#want + 1] = "game line " .. i end
    expect(body).toBe(HEADER .. table.concat(want, "\n") .. "\n")
    cleanFiles()
  end)
  it("creates the wades and flags folders, and echoes where it wrote", function()
    fresh()
    command("x")
    expect(mkdirCalls[1]).toBe(dir .. "/wades")
    expect(mkdirCalls[2]).toBe(dir .. "/wades/flags")
    expect(#echoes).toBe(1)
    expect(echoes[1]).toContain("flag|")
    expect(echoes[1]).toContain(FLAGFILE)
    expect(echoes[1]).toContain("15-minute task")
    cleanFiles()
  end)
  it("no note gives the note 'no note'", function()
    fresh()
    command(nil)
    expect(read()).toContain("note: no note\n")
    command("   ")
    expect(read(dir .. "/wades/flags/2026-12-14_115203_2.txt")).toContain("note: no note\n")
    cleanFiles()
  end)
  it("strips control characters and non-ASCII from the note: one line", function()
    fresh()
    command("bad\27[31m\ttab\r\nline\1 caf\195\169")
    local note = read():match("\nnote: ([^\n]*)\n")
    expect(note).toBe("bad [31m tab line caf??")
    cleanFiles()
  end)
  it("a failed write echoes FAILED, never raises, and sends nothing", function()
    fresh()
    local sent = 0
    send = function() sent = sent + 1 end
    sendAll = send
    io = {}
    for k, v in pairs(realIo) do io[k] = v end
    io.open = function() return nil, "disk full" end
    local ran = pcall(command, "x")
    io = realIo
    expect(ran).toBeTrue()
    expect(#echoes).toBe(1)
    expect(echoes[1]).toContain("FAILED")
    expect(echoes[1]).toContain("disk full")
    expect(sent).toBe(0)
  end)
  it("a write error in the middle closes the file and echoes FAILED", function()
    fresh()
    local closed = 0
    io = {}
    for k, v in pairs(realIo) do io[k] = v end
    local wrote = 0
    io.open = function(p, mode)
      if mode == "wb" then
        return { write = function() wrote = wrote + 1; error("no space") end,
          close = function() closed = closed + 1; return true end }
      end
      return nil
    end
    command("x")
    io = realIo
    expect(wrote).toBe(1)
    expect(closed).toBe(1)
    expect(echoes[1]).toContain("no space")
    expect(echoes[1]).toContain("FAILED")
  end)
  it("a missing console and missing gmcp still write a readable file", function()
    fresh()
    gmcp, getLines, getLineCount, ataxiaWhy, ataxiaBasher = nil, nil, nil, nil, nil
    command("x")
    local body = read()
    expect(body).toContain("room: ? ?\n")
    expect(body).toContain("vitals: ?/? ?/?\n")
    expect(body).toContain("decisions: \n")
    expect(body).toContain("inTower=false")
    cleanFiles()
  end)
end)
end)

local cleaned, cleanupError = pcall(function()
  dropFolders()
end)
os.date, io = realOsDate, realIo
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
if not cleaned then error(cleanupError, 0) end
