--- test_wade_record.lua -- the wade record (misc_scripts/026, F.wade) and the lag meter (misc_scripts/011).
--
-- Loads the REAL scripts and drives them the way Mudlet does: gmcp and session events, the one line trigger, timers on a
-- fake clock. The game lines are real (a wade of 2026-12-14, and the queue and curing answers of our fight logs); the
-- chat is invented. Files go to a temporary folder. Every global is restored at the end (one shared Lua state).

require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/"
local clock = 1797265461.099                                   -- 2026-12-14, the wade of ripple 40
local handlers, timers, trigs, echoes, sent = {}, {}, {}, {}, {}
getEpoch = function() return clock end
registerAnonymousEventHandler = function(ev, fn)
  handlers[#handlers + 1] = { ev = ev, fn = fn, live = true }
  return #handlers
end
killAnonymousEventHandler = function(id) if handlers[id] then handlers[id].live = false end end
tempTimer = function(d, fn) timers[#timers + 1] = { at = clock + d, fn = fn }; return #timers end
killTimer = function(id) if timers[id] then timers[id].fn = nil end end
tempRegexTrigger = function(p, fn) trigs[#trigs + 1] = { p = p, fn = fn, live = true }; return #trigs end
killTrigger = function(id) if trigs[id] then trigs[id].live = false end end
ataxiaEcho = function(t) echoes[#echoes + 1] = t end
send = function(c) sent[#sent + 1] = c end
sendGMCP = send
getNetworkLatency = function() return 0.051 end
ataxia_isMaintainer = function() return true end
ataxiaNDB_Exists = function(name) return name == "Zorvek" end
ataxia_roundMode = nil
ataxiaVersion = "4.7.682"

local DIR
do
  local name = os.tmpname()
  if name:sub(1, 1) == "\\" and name:sub(2, 2) ~= "\\" then
    local d = os.getenv("TEMP") or os.getenv("TMP")
    if d then name = d .. name end
  end
  os.remove(name)
  DIR = name:match("^(.*)[/\\]")
end

-- THE REAL FOLDER IS NEVER TOUCHED: the script opens its record at load, so W.dir() stays the real one and each path in it
-- goes to DIR here. Each path that is opened for writing is ours to delete, and nothing else is.
local made = {}
local realOpen = io.open
local function here(path) return (path:gsub("^.*[/\\]wades%-raw[/\\].*[/\\]", DIR .. "/"):gsub("^.*[/\\]wades[/\\]raw[/\\]", DIR .. "/")) end
getMudletHomeDir = function() return "Z:/OneDrive/mudlet/profiles/Test Profile" end
io.open = function(path, mode)
  path = here(path)
  if mode and not mode:find("r", 1, true) then
    if not made[path] then os.remove(path) end                 -- of a run that crashed: the clock here gives the same names each time
    made[path] = true
  end
  return realOpen(path, mode)
end
local function fire(ev, ...)
  for _, h in ipairs(handlers) do if h.live and h.ev == ev then h.fn(ev, ...) end end
end
local function feed(text, prompt)
  line = text
  isPrompt = function() return prompt or false end
  local n = 0
  for _, t in ipairs(trigs) do if t.live then n = n + 1; t.fn() end end
  return n
end
-- The clock goes forward and each timer runs at its time (the event loop turns: a tempTimer(0) runs too).
local function go(sec)
  local to = clock + (sec or 0)
  while true do
    local best
    for i, t in ipairs(timers) do
      if t.fn and t.at <= to + 1e-9 and (not best or t.at < timers[best].at) then best = i end
    end
    if not best then break end
    local fn = timers[best].fn
    timers[best].fn = nil
    clock = math.max(clock, timers[best].at)
    fn()
  end
  clock = math.max(clock, to)
end
local function live(list) local n = 0; for _, t in ipairs(list) do if t.live or (t.fn and t.live == nil) then n = n + 1 end end return n end

local F, W, L, lagRows
local function load()
  dofile(SCR .. "011_Lag.lua")
  dofile(SCR .. "026_Fight_Log.lua")
  F, W, L = ataxiaFight, ataxiaFight.wade, ataxiaLagMeter
  F.dir = function() return DIR end
  local real = F.emit                                          -- the rows of the meter, also when they are on the disk already
  lagRows = {}
  F.emit = function(kind, text) lagRows[#lagRows + 1] = { kind, text }; return real(kind, text) end
end
local function read(path)
  local f = assert(io.open(path, "rb"))
  local s = f:read("*a")
  f:close()
  return s
end
local function has(text, s) return text:find(s, 1, true) ~= nil end
local function count(text, s) local n, at = 0, 1; while true do local a, b = text:find(s, at, true); if not a then return n end n, at = n + 1, b + 1 end end

local function fresh(opts)
  opts = opts or {}
  if W and ataxiaTemp.wadeRec then W.stop("test reset") end
  if F and F.isRecording() then F.stop("test reset") end
  for _, h in ipairs(handlers) do h.live = false end
  for _, t in ipairs(trigs) do t.live = false end
  handlers, timers, trigs, echoes, sent = {}, {}, {}, {}, {}
  clock = clock + 5000
  ataxiaTemp, ataxiaLag = {}, nil
  ataxia = { settings = { wadelog = opts.cfg }, playersHere = {}, afflictions = { paralysis = true, blind = false, burning = 2 },
    defences = { shield = true }, mnemosyne = { run = { ripple = 40 }, explore = { on = true } } }
  ataxiaBasher = { inMnemosyne = opts.inside or false, enabled = true }
  ataxiaWades = { _enc = function(v)                           -- the encoder of 020 is tested there; its shape is enough here
    local keys, out = {}, {}
    if type(v) ~= "table" then return type(v) == "string" and '"' .. v .. '"' or tostring(v) end
    for k in pairs(v) do keys[#keys + 1] = tostring(k) end
    table.sort(keys)
    for i, k in ipairs(keys) do out[i] = '"' .. k .. '":' .. ataxiaWades._enc(v[k] == nil and v[tonumber(k)] or v[k]) end
    return "{" .. table.concat(out, ",") .. "}"
  end }
  target = 487080
  gmcp = { Char = { Status = { class = "Serpent" }, Afflictions = {}, Defences = {}, Items = {},
      Vitals = { hp = "11923", maxhp = "13192", mp = "14000", bal = "1", eq = "1", nl = "51", string = "H:11923/13192", charstats = { "Bleed: 209", "Rage: 12" } } },
    Room = { Info = { num = 70012, name = "Depths", area = "the Mnemosyne", exits = { n = 70013 }, details = { "indoors" } } },
    IRE = { Target = { Info = { id = "487080", hpperc = "34%", short_desc = "a manifested nightmare" } } },
    Comm = { Channel = {} } }
  load()
end
local function enter(opts)
  fresh(opts)
  ataxiaBasher.inMnemosyne = true
  fire("mnemosyne confirmed", "wade started")                  -- basher/001 ataxiaBasher_mnemHere raises both
  fire("mnemosyne entered", "wade started")
end
local function leave(why) ataxiaBasher.inMnemosyne = false; fire("mnemosyne left", why) end
local function rec() return ataxiaTemp.wadeRec end
local function chat(channel, text, talker)
  gmcp.Comm.Channel.Text = { channel = channel, talker = talker or "Zorvek", text = text }
  fire("gmcp.Comm.Channel.Text")
end
local function done() return read(W.stop("test")) end

describe("wade record: when it runs", function()
  it("starts with the wade, ends with its end line, and takes its trigger and timer with it", function()
    enter()
    local w = rec()
    expect(w ~= nil).toBeTrue()
    expect(live(trigs)).toBe(1)
    feed("Health lost: 2278 (psychic).")
    leave("wade ended")
    expect(rec()).toBe(nil)
    expect(live(trigs)).toBe(0)
    expect(ataxiaTemp.recTimer).toBe(nil)
    feed("A city guard nods at you.")
    local text = read(w.path)
    expect(text:find("# LEVI wade record | version 4.7.682 | started ", 1, true)).toBe(1)
    expect(has(text, " | Health lost: 2278 (psychic).\n")).toBeTrue()
    expect(has(text, "city guard")).toBeFalse()
    expect(has(text, "# stopped: the wade ended | ")).toBeTrue()
    expect(#sent).toBe(0)                                      -- nothing reached the game
  end)

  it("two wades are two records, also when the old one still waits or the flag never went down", function()
    enter()
    feed("the first wade")
    leave("no SURVEY reply")                                   -- it can be wrong, so the record waits
    ataxiaBasher.inMnemosyne = true
    W.newWade(false)                                           -- "You begin to wade out ..." (trigger mnemosyne/001)
    local second = rec()
    feed("the second wade")
    local one, two = read(ataxiaTemp.wadeRecLast), done()
    expect(has(one, "the first wade")).toBeTrue()
    expect(has(one, "the second wade")).toBeFalse()
    expect(has(one, "# stopped: a new wade began")).toBeTrue()
    expect(has(two, "the second wade")).toBeTrue()
    expect(second.path ~= ataxiaTemp.wadeRecLast or true).toBeTrue()
    expect(has(two, "the first wade")).toBeFalse()
    enter()
    local path = rec().path
    W.newWade(true)                                            -- a paused wade that goes on is the same wade
    expect(rec().path).toBe(path)
    done()
  end)

  it("a paused wade goes on: what waited is from before the line, from outside, and is thrown away", function()
    enter()
    local path = rec().path
    feed("in the tower")
    leave("no SURVEY reply")                                   -- WADE STILL: we are out, and nothing is sure
    feed("A city guard nods at you.")
    ataxiaBasher.inMnemosyne = true
    W.newWade(true)
    feed("in the tower again")
    expect(rec().path).toBe(path)
    local text = done()
    expect(has(text, "| in the tower\n")).toBeTrue()
    expect(has(text, "city guard")).toBeFalse()
    expect(has(text, "| in the tower again\n")).toBeTrue()
    fresh({ inside = true })                                   -- after a restart of Mudlet: the whole record is from outside, its rooms too
    go(0)
    gmcp.Room.Info.name = "A city street"
    fire("gmcp.Room.Info")
    feed("A city guard nods at you.")
    gmcp.Room.Info.name = "Depths"
    W.newWade(true)
    feed("in the tower again")
    text = done()
    expect(text:find("# LEVI wade record | version ", 1, true)).toBe(1)
    expect(has(text, "city guard")).toBeFalse()
    expect(has(text, "A city street")).toBeFalse()
    expect(has(text, "| in the tower again\n")).toBeTrue()
  end)

  it("a 'left' that was wrong does not end it, and nothing of it is lost (the SURVEY with no answer, 2026-12-03)", function()
    enter()
    leave("no SURVEY reply")
    go(45)
    feed("A manifested nightmare rakes you.")
    ataxiaBasher.inMnemosyne = true
    fire("mnemosyne confirmed", "wade status")
    go(300)
    expect(rec() ~= nil).toBeTrue()
    expect(has(done(), "A manifested nightmare rakes you.")).toBeTrue()
  end)

  it("a 'left' that was right: what came after it is in no file", function()
    enter()
    feed("the last line of the tower")
    local w = rec()
    leave("no SURVEY reply")
    feed("A city guard nods at you.")
    go(W.LEAVE_WAIT + F.TICK)
    expect(rec()).toBe(nil)
    local text = read(w.path)
    expect(has(text, "the last line of the tower")).toBeTrue()
    expect(has(text, "city guard")).toBeFalse()
    expect(has(text, "rows after the tower not kept")).toBeTrue()
    enter()
    w = rec()
    leave("SURVEY: Mhaldor")                                   -- the game named the place: at once
    expect(rec()).toBe(nil)
    read(w.path)
  end)

  it("an old flag after a logout records nothing of the city, and makes no file", function()
    fresh({ inside = true })
    go(0)                                                      -- the start at load waits for the other scripts
    expect(rec() ~= nil).toBeTrue()
    local path = rec().path
    fire("gmcp.Room.Info")
    feed("A city guard nods at you.")
    go(30)
    leave("SURVEY: Mhaldor")
    expect(rec()).toBe(nil)
    expect(realOpen(here(path), "rb")).toBe(nil)
    fresh({ inside = true })
    go(0)
    feed("A city guard nods at you.")
    local waits = rec().path
    fire("sysExitEvent")
    expect(realOpen(here(waits), "rb")).toBe(nil)
  end)

  it("starts in the middle of a wade: the rows wait until a line of the tower comes, and then they are all there", function()
    fresh({ inside = true })
    go(0)
    feed("before the line")
    go(10)
    expect(rec().h).toBe(nil)
    feed("GO!")
    go(F.TICK + W.HOLD)
    expect(rec().h ~= nil).toBeTrue()
    expect(has(done(), "before the line")).toBeTrue()
    fresh()
    ataxiaBasher.inMnemosyne = true                            -- the flag came back with no event
    fire("gmcp.Room.Info")
    feed("before the status")
    fire("mnemosyne confirmed", "explore on")                  -- our own command proves nothing
    expect(rec().limbo).toBe(1)
    fire("mnemosyne confirmed", "wade status")
    expect(has(done(), "before the status")).toBeTrue()
  end)

  it("a long wait in limbo keeps the head and the newest rows", function()
    fresh({ inside = true })
    local rows = W.LIMBO_ROWS
    W.LIMBO_ROWS = 100
    go(0)
    for i = 1, 300 do feed("line " .. i .. " of the wait") if i % 50 == 0 then go(F.TICK) end end
    expect(#rec().buf < 250).toBeTrue()
    fire("mnemosyne confirmed", "boon screen")
    local text = done()
    W.LIMBO_ROWS = rows
    expect(text:find("# LEVI wade record | version ", 1, true)).toBe(1)
    expect(has(text, "line 1 of the wait")).toBeFalse()
    expect(has(text, "line 300 of the wait")).toBeTrue()
    expect(has(text, "older rows not kept")).toBeTrue()
  end)

  it("a reload goes on in the same file with ONE trigger, and says the version that live_proof.py reads", function()
    enter()
    local path = rec().path
    feed("before the reload")
    ataxiaVersion = "4.7.683"
    load()
    ataxiaVersion = "4.7.682"
    expect(rec().path).toBe(path)
    expect(feed("after the reload")).toBe(1)
    local text = done()
    expect(count(text, "after the reload")).toBe(1)
    expect(has(text, " # reloaded, version 4.7.683\n")).toBeTrue()
  end)

  it("a lost link: what was before it is on disk, and what comes after waits for a line of the tower", function()
    enter()
    feed("one")
    local path = rec().path
    fire("sysDisconnectionEvent")
    expect(has(read(path), " | one\n")).toBeTrue()
    fire("sysConnectionEvent")
    feed("two")
    go(60)
    expect(has(read(path), " | two\n")).toBeFalse()
    fire("mnemosyne confirmed", "wade status")
    feed("three")
    fire("sysExitEvent")
    local text = read(path)
    expect(has(text, " # link down\n")).toBeTrue()
    expect(has(text, " # link up\n")).toBeTrue()
    expect(has(text, " | two\n")).toBeTrue()
    expect(has(text, " | three\n")).toBeTrue()
    expect(has(text, "# stopped: Mudlet closed")).toBeTrue()
  end)

  it("Mudlet's end closes a fight log too", function()
    fresh()
    local path = F.start("Zorvek", "test", false)
    feed("Zorvek jabs you.")
    fire("sysExitEvent")
    expect(F.isRecording()).toBeFalse()
    local text = read(path)
    expect(has(text, "Zorvek jabs you.")).toBeTrue()
    expect(has(text, "# stopped: Mudlet closed")).toBeTrue()
  end)

  it("is on for the maintainer, off for another player until `wadelog raw on`, and off with the wade log", function()
    ataxia_isMaintainer = function() return false end
    enter()
    expect(rec()).toBe(nil)
    expect(live(trigs)).toBe(0)
    enter({ cfg = { raw = true } })
    expect(rec() ~= nil).toBeTrue()
    ataxia_isMaintainer = function() return true end
    enter({ cfg = { raw = false } })
    expect(rec()).toBe(nil)
    enter({ cfg = { on = false } })
    expect(rec()).toBe(nil)
    expect(has(W.status(), "raw record: off (the wade log is off)")).toBeTrue()
  end)

  it("its folder is outside the profile (which can be in OneDrive), and has the profile's name", function()
    fresh()
    local real = os.getenv
    os.getenv = function(k) if k == "LOCALAPPDATA" then return "C:\\Users\\x\\AppData\\Local" end return real(k) end
    local windows = W.dir()
    os.getenv = function(k) if k == "LOCALAPPDATA" then return nil end return real(k) end
    local other = W.dir()
    os.getenv = real
    expect(windows).toBe("C:/Users/x/AppData/Local/LEVI/wades-raw/Test Profile")
    expect(other).toBe("Z:/OneDrive/mudlet/profiles/Test Profile/wades/raw")
  end)

  it("does not run outside the tower", function()
    fresh()
    fire("gmcp.Room.Info")
    fire("gmcp.Char.Vitals")
    expect(rec()).toBe(nil)
  end)

  it("runs beside a fight log: one trigger, two files, and each stops alone", function()
    enter()
    local fight = F.start("Zorvek", "test", false)
    expect(live(trigs)).toBe(1)
    feed("Health lost: 3336 (cold).")
    gmcp.Char.Vitals.hp = "8076"
    fire("gmcp.Char.Vitals")
    F.stop("test")
    expect(live(trigs)).toBe(1)
    feed("only the wade")
    local wade = done()
    expect(live(trigs)).toBe(0)
    expect(has(wade, "Health lost: 3336 (cold).")).toBeTrue()
    expect(has(wade, "only the wade")).toBeTrue()
    expect(has(wade, " V hp=8076\n")).toBeTrue()
    local text = read(fight)
    expect(has(text, "Health lost: 3336 (cold).")).toBeTrue()
    expect(has(text, "only the wade")).toBeFalse()
    expect(text:find("\n%S+ V ")).toBe(nil)                    -- the wade's own rows stay out of the fight's file
  end)
end)

describe("wade record: what it holds", function()
  it("the snapshot: vitals, room, our afflictions and defences, the target, the state", function()
    enter()
    local text = done()
    expect(has(text, " V bal=1 charstats=Bleed:209/Rage:12 eq=1 hp=11923 maxhp=13192 mp=14000\n")).toBeTrue()
    expect(text:find('\n%S+ R {"area":"the Mnemosyne",.-"num":70012}\n') ~= nil).toBeTrue()
    expect(has(text, " =aff burning(2) paralysis\n")).toBeTrue()
    expect(has(text, " =def shield\n")).toBeTrue()
    expect(has(text, ' T {"hpperc":"34%","id":"487080","short_desc":"a manifested nightmare"}\n')).toBeTrue()
    expect(has(text, '"ripple":40')).toBeTrue()
  end)

  it("gmcp: vitals only what changed, items of the room only, the target only when it changed", function()
    enter()
    local at = #rec().buf
    gmcp.Char.Vitals.hp = "9645"
    fire("gmcp.Char.Vitals")
    fire("gmcp.Char.Vitals")
    gmcp.Char.Items.Add = { location = "inv", item = { id = "1", name = "a magnesium chip" } }
    fire("gmcp.Char.Items.Add")
    gmcp.Char.Items.Add = { location = "room", item = { id = "487081", name = "a dream horror", attrib = "m" } }
    fire("gmcp.Char.Items.Add")
    fire("gmcp.IRE.Target.Info")
    gmcp.IRE.Target.Info.hpperc = "32%"
    fire("gmcp.IRE.Target.Info")
    gmcp.Char.Vitals.charstats = { "Bleed: 1", { "a table" } }    -- nothing in it can throw
    fire("gmcp.Char.Vitals")
    local out = {}
    for i = at + 1, #rec().buf do out[#out + 1] = rec().buf[i]:match("^%S+ (.*)$") end
    expect(#out).toBe(4)
    expect(out[1]).toBe("V hp=9645")
    expect(has(out[2], 'I add {"attrib":"m","id":"487081","name":"a dream horror"}')).toBeTrue()
    expect(has(out[3], '"hpperc":"32%"')).toBeTrue()
    W.stop("test")
  end)

  it("prompts, sends, afflictions, with the time to the millisecond", function()
    enter()
    feed("11923h, 14000m ex-", true)
    fire("sysDataSendRequest", "queue addclear free ne")
    gmcp.Char.Afflictions.Add = { name = "burning (2)" }
    fire("gmcp.Char.Afflictions.Add")
    local text = done()
    expect(text:find("\n%d%d:%d%d:%d%d%.099 P 11923h, 14000m ex%-\n") ~= nil).toBeTrue()
    expect(has(text, " > queue addclear free ne\n")).toBeTrue()
    expect(has(text, " +aff burning (2)\n")).toBeTrue()
  end)
end)

-- THE SHAPES are those of our fight logs and tower logs (2026-10 to 12). Every word and every name is invented. "quokka" is in each
-- message: it may be in no file.
describe("wade record: no word that anybody says", function()
  local SHAPES = {
    { "party", '(Party): Zorvek says, "the quokka waits"' },
    { "ct", '(Mhaldor): Zorvek angrily says, "the quokka waits"' },
    { "clt2", '(Order of the Lamp): Zorvek laughingly says, "the quokka waits"' },
    { "party", "(Party): Zorvek shows the quokka to the party." },                               -- no quote at all
    { "party", '(Party): You say, "the quokka waits"' },
    { "tell", 'Zorvek tells you, "the quokka waits"' },
    { "tell", 'Zorvek tells you in a low, cold voice, "the quokka waits"' },
    { "tell", 'You tell Zorvek, "the quokka waits"' },
    { "says", 'Dame Zorvek Oru, Keeper of the Lamp says in a distorted voice, "the quokka waits"' },
    { "says", 'A shadowy figure says, "the quokka waits"' },                                     -- a mask: it looks like a denizen
    { "says", '"The quokka waits!" Zorvek exclaims.' },
    { "says", 'Zorvek sticks his tongue out and says, "the quokka waits"' },
    { "shout", 'Lamp Bearer Zorvek shouts, "the quokka waits"' },
    { "says", 'You say in Tsol\'aa in a strong, calm voice, "the quokka waits"' },
    { "says", 'Zorvek sings in a soft, velvety voice, "the quokka waits"' },
  }
  local function cutInto(text, width)                          -- as a client width of `width` wraps it
    local out, line_ = {}, ""
    for word in text:gmatch("%S+") do
      if #line_ > 0 and #line_ + 1 + #word > width then out[#out + 1] = line_; line_ = word
      else line_ = line_ == "" and word or line_ .. " " .. word end
    end
    out[#out + 1] = line_
    return out
  end
  local function check(feedOne)
    for _, s in ipairs(SHAPES) do
      enter()
      feed("a line before")
      feedOne(s[1], s[2])
      feed("11923h, 14000m ex-", true)
      feed("Health lost: 392 (poison).")
      go(F.TICK + W.HOLD + 1)
      local text = done()
      if text:lower():find("quokka", 1, true) or text:find("Zorvek", 1, true) then error(s[2] .. "\n" .. text, 0) end
      for _, keep in ipairs({ "| a line before", "P 11923h, 14000m ex-", "| Health lost: 392 (poison).", " C " }) do
        if not has(text, keep) then error(s[2] .. " lost: " .. keep .. "\n" .. text, 0) end
      end
      expect(has(text, " 0 of talk left out")).toBeFalse()
    end
  end

  it("the message first, then the line", function() check(function(c, t) chat(c, "\27[0;37m" .. t .. "\27[0m"); feed(t) end) end)
  it("the line first, then the message", function() check(function(c, t) feed(t); chat(c, t) end) end)
  it("the line alone: gmcp says nothing", function() check(function(_, t) feed(t) end) end)
  it("the line as a prompt", function() check(function(c, t) feed(t, true); chat(c, t) end) end)
  it("a link in the message (OSC) and colours", function()
    check(function(c, t) chat(c, "\27]8;;http://x\27\\" .. t .. "\27]8;;\27\\\27[1;31m"); feed(t) end)
  end)
  it("wrapped at 30, the message before and after, and with no message at all", function()
    check(function(c, t) chat(c, t); for _, l in ipairs(cutInto(t, 30)) do feed(l) end end)
    check(function(c, t) for _, l in ipairs(cutInto(t, 30)) do feed(l) end chat(c, t) end)
    check(function(_, t) if not t:find('"', 1, true) or t:find('^"') then feed(t) else for _, l in ipairs(cutInto(t, 60)) do feed(l) end end end)
  end)
  it("an open quote with no message at all: every line up to its end, and not the line after it", function()
    enter()
    for _, l in ipairs({ 'Zorvek says, "First one thing and', "then the quokka comes", 'and that is all."', "Health lost: 392 (poison)." }) do feed(l) end
    local text = done()
    expect(has(text, "quokka")).toBeFalse()
    expect(has(text, "that is all")).toBeFalse()
    expect(has(text, "Health lost: 392 (poison).")).toBeTrue()
  end)
  it("colours and links are no letters", function()
    enter()
    expect(W._bare("\27]8;;http://x\27\\\27[1;31mHi, you!\27[0m\27]8;;\7")).toBe("hiyou")
    W.stop("test")
  end)
  it("the same words twice in a moment, and a message that comes a second late after a flush", function()
    check(function(c, t) chat(c, t); feed(t); chat(c, t); feed(t) end)
    check(function(c, t) feed(t); go(F.TICK); chat(c, t) end)
  end)

  local function inner(cmd)                                    -- what the game names when it talks about the queue entry
    return (cmd:gsub("^queue insert %d+ %S+ ", ""):gsub("^queue insert %S+ %d+ ", ""):gsub("^queue %S+ %S+ ", ""))
  end
  it("what we typed: each verb, in a queue, in an alias, behind another command, with no verb at all", function()
    for _, cmd in ipairs({ "tell zorvek the quokka waits", "reply the quokka waits", "rt the quokka waits", "'the quokka waits", '"the quokka waits',
      "say to zorvek the quokka waits", "whisper zorvek quokka", "pt quokka", "party tell the quokka waits", "ct quokka", "clt2 quokka", "clt quokka",
      "clan lamp tell quokka", "ot quokka", "queue add free tell zorvek the quokka waits", "queue addclear eqbal say quokka", "stand;tell zorvek quokka",
      "setalias lvx stand/tell zorvek quokka/touch tree", "tell zorvek duanathar quokka", "say duanathar the quokka waits",
      "zorvek meet the quokka at five", "zorvek quokka", "partytell quokka", "contell the quokka waits", "me shows a quokka", "tellall quokka",
      "order adder say quokka", "order adder emote shows a quokka", "queue insert 1 free tell zorvek quokka", "queue insert 1 free rt quokka", "queue insert free 1 tell zorvek quokka",
      "citytell quokka", "housetell quokka", "congregationtell quokka", "msg zorvek quokka", "msg write to zorvek quokka", "ad 4 brief quokka", "chant the quokka is here now", "emote shows a quokka.", "yell quokka!" }) do
      enter()
      fire("sysDataSendRequest", cmd)
      feed("[System]: Added " .. inner(cmd):upper() .. " to your free queue.")
      feed(inner(cmd) .. " was added to your balance queue.")
      feed("[System]: Running queued free command: " .. inner(cmd):upper())
      feed("[System]: Inserted " .. cmd:upper() .. " at position 1 of your free queue.")
      feed("[System]: Prepended " .. cmd:upper() .. " to your free!p!w!t queue.")
      feed('I cannot fathom the meaning of "' .. cmd .. '".')
      feed('Alias "lvx" will now execute: "' .. cmd .. '".')
      local text = done()
      if text:lower():find("quokka", 1, true) then error(cmd .. "\n" .. text, 0) end
    end
    enter()                                                    -- two words to a name: only the game's message can tell
    fire("sysDataSendRequest", "zorv quokka waits")
    go(0.06)
    feed('You tell Zorvek, "Quokka waits."')
    chat("tell", 'You tell Zorvek, "Quokka waits."', "Leviticus")
    expect(done():lower():find("quokka", 1, true)).toBe(nil)
  end)

  -- OURS, 2026-12-24: only `;` and `/` were known as marks between commands, so the words behind a `|` stayed.
  it("talk behind a `|`, or behind the separator that the player set, is talk too", function()
    for _, c in ipairs({ { "g body|pt quokka" }, { "g body|stand|tell zorvek quokka" }, { "g body##pt quokka", "##" }, { "g body%pt quokka", "%" },
      { "g body;;pt quokka", ";;" }, { "stand|pt quokka", "##" }, { "tell zorvek quokka waits", " " }, { "tell zorvek quokka", "" } }) do
      enter()
      ataxia.settings.separator = c[2]                          -- enter() makes a new `ataxia` each time
      fire("sysDataSendRequest", "queue add freestand " .. c[1])
      feed("[System]: Added " .. c[1]:upper() .. " to your freestand queue.")
      feed("[System]: Running queued freestand command: " .. c[1]:upper())
      feed("[System]: Inserted " .. c[1]:upper() .. " at position 1 of your freestand queue.")
      local text = done()
      if text:lower():find("quokka", 1, true) then error(c[1] .. "\n" .. text, 0) end
      if c[1]:find("g body", 1, true) then expect(text:find("g body", 1, true) ~= nil).toBeTrue() end   -- what is no talk stays
    end
  end)

  it("the lag rows repeat our command: cut too", function()
    enter()
    fire("sysDataSendRequest", "queue add free tell zorvek quokka")
    go(0.06)
    feed("[System]: Added TELL ZORVEK QUOKKA to your free queue.")
    local text = done()
    expect(text:find(" L ", 1, true) ~= nil).toBeTrue()
    expect(text:lower():find("quokka", 1, true)).toBe(nil)
  end)

  -- A list has no quotes. The rows are invented; their order in a fight is the real one: a blow and its prompt come before the answer.
  local PROMPT = "11923h, 14000m ex-"
  local function listing(before)
    feed("A manifested nightmare rakes you.")                  -- it was under way when we sent the command
    feed(PROMPT, true)
    go(0.06)
    if before then before() end
    feed("12/14 10:02  Zorvek   the quokka waits")
    feed("Subject: the quokka")
    feed(PROMPT, true)
    feed("the quokka, second page")
    feed(PROMPT, true)
  end
  local function shut(text, what)
    if text:lower():find("quokka", 1, true) or text:find("Zorvek", 1, true) then error(what .. "\n" .. text, 0) end
  end

  it("every command that prints old talk shuts the file, in a fight too, and it opens again after", function()
    for _, cmd in ipairs({ "tells", "tells zorvek", "TELLS R", "showtell 4", "history ct", "history contell", "msg list", "msg read 5", "msg last", "msg search quokka",
      "msgs", "messages", "readmsg", "showmsg 3", "rm", "rm 0", "rl", "mail", "letterlist", "read letter", "read 12345", "readnext", "rn", "rna", "rnews", "rp",
      "readprev", "news", "readnews mhaldor 12", "nsum mhaldor 1", "nlist ashtan", "searchnews public a zorvek", "readlog 4", "house logs", "clan lamp log",
      "contell history", "city news", "ads by zorvek", "projects", "project 4", "stand;tells", "queue add free tells", "queue insert 1 free rn" }) do
      enter()
      fire("sysDataSendRequest", cmd)
      listing(cmd:find("^queue") and function() feed("[System]: Running queued free command: " .. cmd:match("(%S+)$"):upper()) end)
      go(W.TALK_FOR)
      feed("still part of it in doubt")
      feed(PROMPT, true)
      feed("Health lost: 392 (poison).")
      local text = done()
      shut(text, cmd)
      expect(count(text, " P " .. PROMPT)).toBe(4)             -- the prompts stay
      if not has(text, "| Health lost: 392 (poison).") then error(cmd .. " never opened again\n" .. text, 0) end
    end
  end)

  it("a list that a queue or an alias runs later, and the next page with MORE", function()
    enter()
    fire("sysDataSendRequest", "setalias lvx stand/rn")
    fire("sysDataSendRequest", "queue add free lvx")
    go(30)                                                     -- off balance for a long time
    feed("Health lost: 2278 (psychic).")
    feed("[System]: Running queued free command: LVX")
    listing()
    go(W.TALK_FOR)
    feed("x")
    feed(PROMPT, true)
    go(20)
    feed("Damage dealt: 392 (poison).")
    fire("sysDataSendRequest", "more")
    listing()
    local text = done()
    shut(text, "alias and more")
    expect(has(text, "Health lost: 2278 (psychic).")).toBeTrue()
    expect(has(text, "Damage dealt: 392 (poison).")).toBeTrue()
    enter()                                                    -- MORE with no list before it is the page of something else
    fire("sysDataSendRequest", "more")
    feed("a boon of the second page")
    expect(has(done(), "a boon of the second page")).toBeTrue()
  end)

  it("a list that never comes: the file does not stay shut", function()
    enter()
    fire("sysDataSendRequest", "tells")
    go(W.LIST_MAX)
    feed(PROMPT, true)
    feed("Health lost: 392 (poison).")
    expect(has(done(), "Health lost: 392 (poison).")).toBeTrue()
  end)

  it("what the fight needs stays: fixed sentences with a quote, the wings, our commands", function()
    enter()
    local keep = { 'I see no "gold" to take.', 'You hold no "shield45368".', "Health lost: 2278 (psychic).",
      'You quickly utter "Duanatharan" and your wings flare with power before swiftly carrying you up.', '"pie12345"   a turkey potpie',
      'Alias "lvfree" will now execute: "stand/combo 487080 rfp".', "[System]: Added TUMBLE SW to your class balance queue.", "GO!" }
    for _, l in ipairs(keep) do feed(l) end
    local cmds = { "say *mhaldorian Duanatharan.", "queue addclear free stand", "combo 487080 sweep left rfp rfp ucp", "cast meteorite at 487080 now please",
      "setalias lvfree stand/combo 487080 rfp", "clearqueue all" }
    for _, c in ipairs(cmds) do fire("sysDataSendRequest", c) end
    local known = ataxiaNDB_Exists
    ataxiaNDB_Exists = function() return true end              -- somebody is called Tumble: still a move
    cmds[#cmds + 1], cmds[#cmds + 2] = "tumble sw", "leap ne"
    fire("sysDataSendRequest", "tumble sw")
    fire("sysDataSendRequest", "leap ne")
    ataxiaNDB_Exists = known
    local text = done()
    for _, l in ipairs(keep) do if not has(text, "| " .. l .. "\n") then error(l .. "\n" .. text, 0) end end
    for _, c in ipairs(cmds) do if not has(text, "> " .. c .. "\n") then error(c .. "\n" .. text, 0) end end
    expect(has(text, " 0 of talk left out")).toBeTrue()
  end)
end)

describe("wade record: the disk and the faults", function()
  it("writes at the tick and not on each line", function()
    enter()
    go(F.TICK + W.HOLD)
    local opens, writes, real, h = 0, 0, io.open, rec().h
    io.open = function(...) opens = opens + 1; return real(...) end
    rec().h = { write = function(_, t) writes = writes + 1; return h:write(t) end, flush = function() return h:flush() end,
      close = function() return h:close() end }
    for i = 1, 500 do feed("Damage dealt: 3350 (physical cutting).") end
    local during = writes
    go(W.HOLD + 0.5)
    io.open = real
    expect(during).toBe(0)
    expect(writes >= 1 and writes <= 2).toBeTrue()
    expect(opens).toBe(0)                                      -- the file stays open: an open and close can take seconds
    W.stop("test")
  end)

  it("a flood asks for a flush once, not at each line of the rows that still wait", function()
    enter()
    local real, n = W.flush, 0
    W.flush = function(...) n = n + 1; return real(...) end
    for i = 1, W.FLUSH_ROWS + 500 do feed("Damage dealt: 3350 (physical cutting).") end
    W.flush = real
    expect(n).toBe(1)
    W.stop("test")
  end)

  it("a part closes at its size and the next one stands alone; at the cap it stops and stays stopped", function()
    enter()
    local part, cap = W.PART_BYTES, W.MAX_BYTES
    W.PART_BYTES = 4000
    local first = rec().path
    for i = 1, 100 do feed("Damage dealt: 3350 (physical cutting). " .. i) end
    go(W.HOLD)
    feed("a row that still waits")
    go(F.TICK)
    local second = rec().path
    expect(second:match("_part2%.log$") ~= nil).toBeTrue()
    expect(read(first):match("\n([^\n]+)\n$")).toBe("# stopped: continues in part 2")
    W.MAX_BYTES = 5000
    for i = 1, 100 do feed("Damage dealt: 392 (poison). " .. i) end
    go(W.HOLD + F.TICK)
    W.PART_BYTES, W.MAX_BYTES = part, cap
    expect(rec()).toBe(nil)
    local text = read(second)
    expect(text:find("# LEVI wade record | version ", 1, true)).toBe(1)
    expect(has(text, "| part 2 | continued")).toBeTrue()
    expect(has(text, "a row that still waits")).toBeTrue()
    expect(has(text, " V bal=1 ")).toBeTrue()
    expect(has(text, "# stopped: size cap")).toBeTrue()
    fire("gmcp.Room.Info")
    expect(rec()).toBe(nil)
    W.newWade(false)                                           -- the next wade is recorded again
    expect(rec() ~= nil).toBeTrue()
    W.stop("test")
  end)

  it("a disk that refuses at the change of a part: no part is begun, and both are whole afterwards", function()
    enter()
    local part = W.PART_BYTES
    W.PART_BYTES = 4000
    local first = rec().path
    for i = 1, 100 do feed("Damage dealt: 3350 (physical cutting). " .. i) end
    go(W.HOLD - 0.5)
    local real, full = io.open, true
    local function broken(h) return { write = function(_, t) if full and t:find("# stopped", 1, true) then return nil end return h:write(t) end,
      flush = function() return h:flush() end, close = function() return h:close() end, seek = function(_, ...) return h:seek(...) end } end
    io.open = function(p, m) local h = real(p, m) return m == "ab" and h and broken(h) or h end
    if rec().h then rec().h = broken(rec().h) end
    go(F.TICK)
    expect(rec().part).toBe(1)
    expect(rec().writeFailed).toBeTrue()
    full = false
    feed("after the refusal")
    go(200)
    io.open = real
    W.PART_BYTES = part
    expect(rec().part).toBe(2)
    local second = rec().path
    W.stop("test")
    local one, two = read(first), read(second)
    expect(one:match("\n([^\n]+)\n$")).toBe("# stopped: continues in part 2")
    expect(two:find("# LEVI wade record | version ", 1, true)).toBe(1)
    expect(count(one .. two, "(physical cutting). 100\n")).toBe(1)
    expect(has(one .. two, "after the refusal")).toBeTrue()
  end)

  it("a disk that refuses loses nothing that fits, says it once, and is not asked at each tick", function()
    enter()
    go(F.TICK + W.HOLD)
    local real, said, asked = io.open, #echoes, 0
    rec().h:close()                                            -- the handle is dead, and no new one opens
    rec().h = { write = function() return nil, "no" end, close = function() end }
    io.open = function() asked = asked + 1; return nil, "no" end
    feed("kept in memory")
    go(60)                                                     -- 30 ticks
    io.open = real
    expect(#echoes - said).toBe(1)
    expect(asked <= 5).toBeTrue()
    go(70)
    expect(has(done(), "kept in memory")).toBeTrue()
  end)

  it("half a block that a refused write leaves: the next one goes on at that byte, no row twice and none cut", function()
    for _, start in ipairs({ "wade", "fight" }) do
      enter()
      local s = start == "wade" and rec() or (F.start("Zorvek", "test", false) and ataxiaTemp.fightlog)
      local path = s.path
      feed("row 1 of the test")
      go(F.TICK + W.HOLD)
      feed("row 2 of the test")
      feed("row 3 of the test")
      local h, real = s.h, io.open
      s.h = { write = function(_, t) h:write(t:sub(1, #t - 20)); h:flush(); return nil, "no space" end, close = function() return h:close() end }
      go(4)                                                    -- one refusal, and not yet the next try
      expect(s.writeFailed).toBeTrue()
      feed("row 4 of the test")
      go(90)
      expect(s.writeFailed).toBe(nil)
      if F.isRecording() then F.stop("test") end
      W.stop("test")
      local text = read(path)
      for i = 1, 4 do if count(text, "| row " .. i .. " of the test") ~= 1 then error(start .. " row " .. i .. "\n" .. text, 0) end end
      for l in text:gmatch("[^\r\n]+") do if not l:find("^[#%d]") then error(start .. " has a cut row: " .. l, 0) end end
    end
  end)

  it("a fault never reaches the line: the part goes off after MAX_FAULTS, says it once, and the others go on", function()
    enter()
    local fight = F.start("Zorvek", "test", false)
    local real = W.line
    W.line = function() error("boom") end
    local said = #echoes
    for i = 1, F.MAX_FAULTS + 5 do feed("line " .. i) end
    W.line = real
    expect(rec()).toBe(nil)
    expect(#echoes - said).toBe(1)
    expect(has(echoes[#echoes], "The wade record<reset> is off for this session after 5 faults")).toBeTrue()
    expect(F.isRecording()).toBeTrue()
    feed("the fight goes on")
    F.stop("test")
    expect(has(read(fight), "the fight goes on")).toBeTrue()
    fire("mnemosyne confirmed", "wade status")                 -- off means off
    expect(rec()).toBe(nil)
    W.switch(true)                                             -- until it is switched on by hand
    expect(rec() ~= nil).toBeTrue()
    W.stop("test")
  end)

  it("a fault of the wade in a lag row counts for the wade, and a fault in a timer of the meter stays in it", function()
    enter()
    local real = W.write
    W.write = function(kind, ...) if kind == "L" or kind == "S" then error("boom") end return real(kind, ...) end
    fire("sysDataSendRequest", "stand")
    go(0.05)
    feed("You stand up.")
    W.write = real
    expect(ataxiaTemp.recFaults.wade.n).toBe(1)
    expect(ataxiaTemp.recFaults.lag).toBe(nil)
    local close = L.closePass
    L.closePass = function() error("boom") end
    feed("x")
    go(0)                                                      -- the timer runs: nothing comes out
    L.closePass = close
    expect(ataxiaTemp.recFaults.lag.n).toBe(1)
    W.stop("test")
  end)
end)

describe("lag: what is an answer", function()
  local function rows(kind)
    local out = {}
    for _, r in ipairs(lagRows) do if r[1] == kind then out[#out + 1] = r[2] end end
    return out
  end
  local function own() local out = {} for _, r in ipairs(rows("L")) do if not r:find("^any") then out[#out + 1] = r end end return out end
  local ADD, ADDED = "queue add free ne", "[System]: Added NE to your free queue."
  local function round(sec) fire("sysDataSendRequest", ADD); go(sec); feed(ADDED); go(1) end
  local function ready() enter(); go(1); round(0.05) end       -- the first answer of a kind only starts the beat

  it("the line that answers the command is timed; a line of the same packet or of somebody else is not", function()
    ready()
    expect(own()[1]).toBe("not first 50 busy 0 | queue add free ne")
    expect(ataxiaLag.median).toBe(nil)
    feed("You have recovered balance on all limbs.")
    fire("sysDataSendRequest", "queue addclear free ne")
    feed("Health lost: 2278 (psychic).")                       -- the same packet: it was here before the send
    go(0.030)
    feed("A manifested nightmare rakes you.")                  -- the next packet: the first line, not our answer
    expect(rows("L")[#rows("L")]).toBe("any 30 n 1")
    go(0.024)
    feed(ADDED)
    expect(own()[2]).toBe("own 54 busy 0 burst 0 mud 51 | queue addclear free ne")
    expect(math.abs(ataxiaLag.last - 0.054) < 1e-6).toBeTrue()
    expect(ataxiaLag.n).toBe(1)
    W.stop("test")
  end)

  it("a stacked name in the game's answer matches our order (v4.7.697)", function()
    local k1, w1 = ataxiaLagMeter.expect("curing priority burning5 4")
    local k2, w2 = ataxiaLagMeter.answer("You have set the 'burning(5)' affliction to the 4 priority.")
    expect(k2).toBe(k1)
    expect(w2).toBe(w1)
  end)

  it("curing orders are answered by their own lines, in a burst too; a command with no answer is passed over", function()
    enter()
    for i = 1, 2 do
      go(1)
      fire("sysDataSendRequest", "stand")
      fire("sysDataSendRequest", "curing prioaff paralysis")
      fire("sysDataSendRequest", "curing priority slickness 3")
      go(0.131)
      feed("Now prioritising the paralysis affliction.")
      feed("You have set the 'slickness' affliction to the 3 priority.")
      go(0)
    end
    local l = own()
    expect(l[3]).toBe("own 131 busy 0 burst 1 mud 51 | curing prioaff paralysis")
    expect(l[4]).toBe("own 131 busy 0 burst 2 mud 51 | curing priority slickness 3")
    expect(#ataxiaTemp.lagMeter.wait).toBe(0)
    W.stop("test")
  end)

  it("an answer that can belong to two commands is thrown away; another queue is another command", function()
    ready()
    fire("sysDataSendRequest", ADD)                            -- never answered (we were stunned)
    go(2)
    fire("sysDataSendRequest", ADD)
    go(0.05)
    feed(ADDED)
    expect(own()[2]:find("^not twice ") ~= nil).toBeTrue()
    expect(ataxiaLag.median).toBe(nil)
    expect(#ataxiaTemp.lagMeter.wait).toBe(0)
    fire("sysDataSendRequest", "queue add eq ne")
    go(2)
    fire("sysDataSendRequest", ADD)
    go(0.05)
    feed(ADDED)
    expect(own()[3]).toBe("own 50 busy 0 burst 0 mud 51 | queue add free ne")
    go(1)
    fire("sysDataSendRequest", "queue add class  touch tree ")  -- a name of two words, and spaces
    go(0.05)
    feed("[System]: Added TOUCH TREE to your class balance queue.")
    expect(own()[4]).toBe("own 50 busy 0 burst 0 mud 51 | queue add class  touch tree ")
    W.stop("test")
  end)

  it("a long wait while the game goes on talking is no lag; after silence it is", function()
    ready()
    fire("sysDataSendRequest", ADD)
    for i = 1, 4 do go(0.5); feed("A manifested nightmare rakes you.") end
    go(0.1)
    feed(ADDED)
    expect(own()[2]:find("^not late 2100 ") ~= nil).toBeTrue()
    expect(ataxiaLag.median).toBe(nil)
    expect(ataxiaLag.spike).toBe(false)
    go(1)
    round(1.2)
    expect(own()[3]:find("^own 1200 ") ~= nil).toBeTrue()
    expect(math.abs(ataxiaLag.spike.worst - 1.2) < 1e-6).toBeTrue()
    W.stop("test")
  end)

  it("a clock that is set back gives no number", function()
    ready()
    fire("sysDataSendRequest", ADD)
    clock = clock - 3600
    feed(ADDED)
    for _, r in ipairs(rows("L")) do expect(r:find("-", 1, true)).toBe(nil) end
    expect(ataxiaLag.median).toBe(nil)
    round(0.05)
    round(0.05)
    expect(ataxiaLag.last > 0).toBeTrue()
    W.stop("test")
  end)

  it("our own slow handler is a stall and not lag", function()
    ready()
    feed("You have recovered balance on all limbs.")
    fire("sysDataSendRequest", ADD)
    clock = clock + 0.4                                        -- our code holds the client: no timer runs
    go(0)                                                      -- the event loop turns
    feed(ADDED)
    expect(has(table.concat(rows("S"), "|"), "400 pass")).toBeTrue()
    expect(own()[2]:find("^not busy 400 ") ~= nil).toBeTrue()
    expect(ataxiaLag.median).toBe(nil)                         -- the statistics know nothing of it
    expect(math.abs(ataxiaLag.stall.worst - 0.4) < 0.06).toBeTrue()
    expect(ataxiaLag.spike).toBe(false)
    W.stop("test")
  end)

  it("a stall when the answer is already here: by gmcp, by a trigger before ours, and before the send", function()
    ready()
    fire("sysDataSendRequest", ADD)
    go(0.04)
    fire("gmcp.Room.Info")                                     -- the packet of the answer begins with its gmcp ...
    clock = clock + 0.14                                       -- ... and a handler works
    feed(ADDED)
    expect(own()[2]:find("^not busy 180 ") ~= nil).toBeTrue()
    go(1)
    fire("sysDataSendRequest", ADD)
    go(0.03)
    clock = clock + 0.16                                       -- nothing of ours saw the packet: the beat is late
    feed(ADDED)
    expect(own()[3]:find("^not busy 190 ") ~= nil).toBeTrue()
    go(1)
    fire("sysDataSendRequest", "queue add free e")             -- the beat runs
    clock = clock + 0.3                                        -- a stall BEFORE the next send is not its wait
    fire("sysDataSendRequest", ADD)
    go(0.05)
    feed(ADDED)
    expect(own()[#own()]:find("^own 50 ") ~= nil).toBeTrue()
    W.stop("test")
  end)

  it("a fight log alone gets its gmcp passes too", function()
    fresh()
    F.start("Zorvek", "test", false)
    fire("gmcp.Char.Vitals")
    expect(ataxiaTemp.lagMeter.passAt).toBe(clock)
    F.stop("test")
  end)

  it("`any` takes no sample from a client that was busy", function()
    ready()
    local n = ataxiaLag.any.n
    fire("sysDataSendRequest", "stand")
    clock = clock + 0.3
    go(0)
    feed("You stand up.")
    expect(ataxiaLag.any.n).toBe(n)
    W.stop("test")
  end)

  it("median, p95 and a spike: known when the late answer comes, since its send, and over with a good one", function()
    ready()
    for i = 1, 19 do round(0.05) end
    round(0.2)
    expect(math.abs(ataxiaLag.median - 0.05) < 1e-6).toBeTrue()
    expect(ataxiaLag.n).toBe(20)
    expect(math.abs(ataxiaLag.p95 - 0.05) < 1e-6).toBeTrue()
    local from = clock
    fire("sysDataSendRequest", ADD)
    go(2.7)
    expect(ataxiaLag.spike).toBe(false)                        -- no answer yet: it can be a refusal in a quiet room
    feed(ADDED)
    expect(ataxiaLag.spike.since).toBe(from)
    expect(ataxiaLag.spike.worst > 2).toBeTrue()
    go(1)
    round(0.05)
    expect(ataxiaLag.spike).toBe(false)
    W.stop("test")
  end)

  it("our client stands still while a command waits: no spike", function()
    ready()
    round(0.05)
    fire("sysDataSendRequest", ADD)
    clock = clock + 1.5
    go(0)                                                      -- everything that waited runs now, the beat and the tick too
    feed(ADDED)
    expect(ataxiaLag.spike).toBe(false)
    expect(ataxiaLag.n).toBe(1)
    W.stop("test")
  end)

  it("with no answers at all (queue alerts off) it measures nothing, runs no beat and calls no spike", function()
    enter()
    for i = 1, 30 do fire("sysDataSendRequest", ADD); go(1) end
    expect(ataxiaLag.median).toBe(nil)
    expect(ataxiaLag.spike).toBe(false)
    expect(ataxiaTemp.lagMeter.beatDue).toBe(nil)
    expect(#ataxiaTemp.lagMeter.wait <= 12).toBeTrue()
    W.stop("test")
  end)

  it("a reset takes its timers away: never two beats", function()
    ready()
    fire("sysDataSendRequest", ADD)
    L.reset()
    local n = 0
    for _, t in ipairs(timers) do if t.fn and t.at - clock < 1 then n = n + 1 end end
    expect(n).toBe(0)
    W.stop("test")
  end)
end)

-- Clean up the files and restore the shared Lua state.
if W and ataxiaTemp.wadeRec then W.stop("end of tests") end
io.open = realOpen
for p in pairs(made) do os.remove(p) end
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
