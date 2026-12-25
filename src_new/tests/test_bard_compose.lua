--- test_bard_compose.lua — the Bard bash-performance compose sequence (basher/002)
--
-- From a live log, 2026-08-07:
--   (LEVI): Bard bash: composed paean prelude scherzo sonata maqam
--   You aren't wearing a Lasallian lyre.
--   How are you going to perform a song without your instrument wielded?
--
-- The three commands went out RAW and the basher dispatches an attack on the very next prompt.
-- That attack re-wields the SHIELD into the left hand, so the lyre was pulled back out between
-- `wield` and `compose` -- and the echo still claimed success, announcing a performance that
-- never started.
--
-- 2026-12-24, the readiness check of a Bard's wade: only `remove lyre` was in the queue (Mudlet splits the line at `;`), nothing read
-- the game's answer, and the compose asked nobody before it cleared the queue. Raw records of 2026-12-19 (OURS):
--   16:46:23.119 You have no free hands to wield a Lasallian lyre.
--   17:34:53.786 You raise a Lasallian lyre and channel avenging hostility into a rousing paean.

require("mock_mudlet")

local sent = {}
local _mockSend = send
function send(cmd) sent[#sent + 1] = cmd end

local timers, killed, nextId = {}, {}, 0
local _mockTempTimer, _mockKillTimer = tempTimer, killTimer
function tempTimer(delay, fn)
  nextId = nextId + 1
  timers[nextId] = { delay = delay, fn = fn }
  return nextId
end
function killTimer(id) killed[id] = true; timers[id] = nil; return true end
local function fire(id)
  local t = timers[id]
  if not t then error("timer " .. tostring(id) .. " is not armed") end
  timers[id] = nil
  if type(t.fn) == "function" then t.fn() end
end

function enableTimer() end
function ataxiaEcho() end
function ataxia_isClass() return false end

ataxia = ataxia or {}
ataxia.settings = { separator = ";" }
ataxia.bardStuff = {}
ataxia.vitals = { rage = 0 }
ataxiaBasher = ataxiaBasher or {}
ataxiaTemp = {}
local clock = 1000
local _mockEpoch = getEpoch
function getEpoch() return clock end

-- basher/002 is large and pulls in a lot at load; slice out just the compose functions, which
-- are self-contained. Slicing the REAL source (never a re-typed copy) is what keeps this
-- honest -- a hand-written duplicate stops being the thing under test the moment 002 changes.
local src = io.open("src_new/scripts/levi_ataxia/levi/ataxia/basher/002_Class_Bashing.lua"):read("*a")
local i = src:find("ataxiaBasher_BARD_COMPOSE_HOLD = 3", 1, true)
local j = src:find("\nend\n", src:find("function ataxiaBasher_bardComposeDone", 1, true), true)
assert(i and j, "could not slice the compose functions out of basher/002")
local chunk = assert(loadstring or load)(src:sub(i, j + 4), "compose")
chunk()

local SONG = "unwield shield/remove lyre/wield lyre/compose paean prelude scherzo sonata maqam"
local alias = {}
function ataxia_setChainAlias(name, cmds) alias[name] = table.concat(cmds, "/"); return alias[name] end

local function reset()
  sent, timers, killed, nextId, alias = {}, {}, {}, 0, {}
  ataxiaTemp = {}
  ataxia.afflictions = {}
  ataxia.mnemosyne = { _denizenCount = function() return 0 end }
  ataxiaBasher.enabled, ataxiaBasher.paused = true, nil
  gmcp = { Char = { Status = { class = "Bard" } } }
  ataxiaBasher_bardComposeT, ataxiaBasher_bardSongT = nil, nil
  ataxiaBasher_queueOwnedWhy, ataxiaBasher_bardDanger, ataxia_paused = nil, nil, nil
  clock = 1000
end

-- One second goes by: the song's own timer, and the end of the hold when it is due.
local function second(n)
  for _ = 1, n or 1 do
    clock = clock + 1
    if ataxiaBasher_bardComposeT and clock - ataxiaTemp.bardSongAt >= 3 then fire(ataxiaBasher_bardComposeT) end
    if ataxiaBasher_bardSongT then fire(ataxiaBasher_bardSongT) end
  end
end

describe("ataxiaBasher_bardCompose", function()
  it("sends unwield -> remove -> wield -> compose as ONE alias on the free queue", function()
    reset()
    ataxiaBasher_bardCompose()
    expect(#sent).toBe(1)
    expect(sent[1]).toBe("queue addclearfull free lvsong")
    expect(alias.lvsong).toBe(SONG)
  end)

  it("goes out as the raw line when the list cannot be an alias", function()
    reset()
    local real = ataxia_setChainAlias
    ataxia_setChainAlias = function() return nil, "a command holds / % or {" end
    ataxiaBasher_bardCompose()
    ataxia_setChainAlias = real
    expect(sent[1]).toBe("queue addclearfull free " .. SONG:gsub("/", ";"))
  end)

  -- The whole point: an attack landing mid-sequence re-wields the shield and the compose fails.
  it("holds the attack before sending, not after", function()
    reset()
    -- Capture the hold state at send time, which is what actually matters -- setting it after
    -- the send leaves exactly the gap this bug lived in.
    local heldAtSend
    send = function(cmd)
      heldAtSend = ataxiaTemp.bardComposeHold
      sent[#sent + 1] = cmd
    end
    ataxiaBasher_bardCompose()
    send = function(cmd) sent[#sent + 1] = cmd end
    expect(heldAtSend).toBeTrue()
    expect(ataxiaTemp.bardComposeHold).toBeTrue()
  end)

  it("releases the hold when its timer expires, so it can never wedge", function()
    reset()
    ataxiaBasher_bardCompose()
    local id = ataxiaBasher_bardComposeT
    expect(id ~= nil).toBeTrue()
    fire(id)
    expect(ataxiaTemp.bardComposeHold).toBe(nil)
  end)

  it("releases early once a performance is confirmed running, and owes nothing", function()
    reset()
    ataxiaBasher_bardCompose()
    ataxiaTemp.bardPerfProbe = true
    local id, song = ataxiaBasher_bardComposeT, ataxiaBasher_bardSongT
    ataxiaBasher_bardComposeDone()
    expect(ataxiaTemp.bardComposeHold).toBe(nil)
    expect(killed[id]).toBeTrue() -- and the timer is killed, not left to fire later
    expect(killed[song]).toBeTrue()
    expect(ataxiaBasher_bardComposeT).toBe(nil)
    expect(ataxiaTemp.bardSongOwed).toBe(nil)
    expect(ataxiaTemp.bardPerfProbe).toBe(nil)
  end)

  it("is safe to confirm when nothing is composing", function()
    reset()
    ataxiaBasher_bardComposeDone()
    expect(ataxiaTemp.bardComposeHold).toBe(nil)
  end)

  it("sends once for repeat calls", function()
    reset()
    ataxiaBasher_bardCompose()
    ataxiaBasher_bardCompose()
    expect(#sent).toBe(1)
  end)

  it("honours a configured compose list", function()
    reset()
    ataxia.bardStuff.bashCompose = "paean sonata"
    ataxiaBasher_bardCompose()
    expect(alias.lvsong).toContain("compose paean sonata")
    ataxia.bardStuff.bashCompose = nil
  end)
end)

describe("the song is owed until the game says that it plays (2026-12-24)", function()
  it("asks again 5 s after a compose that nothing answered", function()
    reset()
    ataxiaBasher_bardCompose()
    second(4)
    expect(#sent).toBe(1)
    expect(ataxiaTemp.bardComposeHold).toBe(nil) -- the swing went on in between
    second(1)
    expect(#sent).toBe(2)
    expect(ataxiaTemp.bardComposeHold).toBeTrue()
  end)

  it("asks no more once the song plays", function()
    reset()
    ataxiaBasher_bardCompose()
    ataxiaBasher_bardComposeDone()
    second(20)
    expect(#sent).toBe(1)
  end)

  it("with denizens here it tries 3 times, then waits for a clear room", function()
    reset()
    local n = 4
    ataxia.mnemosyne._denizenCount = function() return n end
    ataxiaBasher_bardCompose()
    second(60)
    expect(#sent).toBe(3)
    n = 0
    second(1)
    expect(#sent).toBe(4)
  end)

  it("another room gets its own 3 tries: outside the tower a clear room can be long in coming", function()
    reset()
    gmcp.Room = { Info = { num = 1 } }
    ataxia.mnemosyne._denizenCount = function() return 1 end
    ataxiaBasher_bardCompose()
    second(60)
    expect(#sent).toBe(3)
    gmcp.Room.Info.num = 2
    second(1)
    expect(#sent).toBe(4)
    second(60)
    expect(#sent).toBe(6)
  end)

  it("gives up after 8 tries: no lyre is no reason to stand still for ever", function()
    reset()
    ataxiaBasher_bardCompose()
    second(200)
    expect(#sent).toBe(8)
    expect(ataxiaTemp.bardSongOwed).toBe(nil)
    ataxiaBasher_bardCompose() -- the next ripple asks anew
    expect(#sent).toBe(9)
  end)

  it("stops when the basher goes off or the class changes", function()
    reset()
    ataxiaBasher_bardCompose()
    ataxiaBasher.enabled = false
    second(20)
    expect(#sent).toBe(1)
    reset()
    ataxiaBasher_bardCompose()
    gmcp.Char.Status.class = "Runewarden"
    second(20)
    expect(#sent).toBe(1)
  end)

  it("sends nothing while an escape owns the queue, and goes when it is over", function()
    reset()
    ataxiaTemp.escapeMode = true
    ataxiaBasher_queueOwnedWhy = function() return ataxiaTemp.escapeMode and "the escape owns the equilibrium" or nil end
    ataxiaBasher_bardCompose()
    expect(#sent).toBe(0)
    expect(ataxiaTemp.bardComposeHold).toBe(nil) -- and holds nothing
    second(3)
    expect(#sent).toBe(0)
    ataxiaTemp.escapeMode = nil
    second(1)
    expect(sent[1]).toBe("queue addclearfull free lvsong")
  end)

  it("a recovery's hold is no queued chain: the question names it", function()
    reset()
    ataxia.mnemosyne.swarm = { _recoverHoldOnly = function() return true end }
    local asked
    ataxiaBasher_queueOwnedWhy = function(attacksOnly) asked = attacksOnly; return nil end
    ataxiaBasher_bardCompose()
    expect(asked).toBeTrue()
    expect(#sent).toBe(1)
  end)

  it("waits while we are bound, prone, in aeon or in danger", function()
    for _, aff in ipairs({ "prone", "aeon", "paralysis", "webbed" }) do
      reset()
      ataxia.afflictions[aff] = true
      ataxiaBasher_bardCompose()
      expect(#sent).toBe(0)
      ataxia.afflictions[aff] = nil
      second(1)
      expect(#sent).toBe(1)
    end
    reset()
    local danger = "our health is 50%" -- basher/001 has the lines: test_bard_wade_ready_2026_12_24.lua
    ataxiaBasher_bardDanger = function() return danger end
    ataxiaBasher_bardCompose()
    expect(#sent).toBe(0)
    danger = nil
    second(1)
    expect(#sent).toBe(1)
  end)

  it("tells the DIAGNOSE and the dance that their queue was cleared", function()
    reset()
    local told
    ataxiaBasher_diagnoseNoteSent = function(line) told = line end
    ataxiaBasher_bardCompose()
    ataxiaBasher_diagnoseNoteSent = nil
    expect(told).toBe("queue addclearfull free lvsong")
  end)
end)

-- ---------------------------------------------------------------------------------------------
-- The game's own lines, through the patterns and the bodies of the real trigger files.
local TD = "src_new/triggers/levi_ataxia/for_levi/leviticus/performance_tracking/"
local function trigger(file)
  local text = io.open(TD .. file):read("*a")
  local head, body = text:match("^%-%-%[%[mudlet(.-)%]%]%-%-(.*)$")
  local pats = {}
  for pat, kind in head:gmatch("%- pattern: ([^\n]+)\n%s+type: (%d)") do pats[#pats + 1] = { pat, kind } end
  assert(#pats > 0, "no pattern in " .. file)
  -- The few PCRE signs these patterns use, as Lua ones.
  local function hits(line)
    for _, p in ipairs(pats) do
      if p[2] == "1" then
        local lua = p[1]:gsub("%(%?<%w+>(.-)%)", "(%1)"):gsub("\\", "%%"):gsub(" an%?", " an?")
        if line:find(lua) then return true end
      elseif p[2] == "2" and line:sub(1, #p[1]) == p[1] or p[2] == "3" and line == p[1] then return true end
    end
    return false
  end
  return hits, assert((loadstring or load)(body, file))
end

describe("the game's lines about the song", function()
  it("PERFORMANCE SHOW is read with seconds and without", function()
    local hits, body = trigger("001_Performance_-_Bashing.lua")
    expect(hits("Your grand performance shall last another 13 minutes.")).toBeTrue()
    expect(hits("Your grand performance shall last another 6 minutes and 30 seconds.")).toBeTrue()
    reset()
    ataxiaTemp.bardPerfProbe = true
    body()
    expect(ataxiaTemp.bardPerfProbe).toBe(nil)
  end)

  it("a song that starts ends the hold", function()
    local hits, body = trigger("007_Song_Started.lua")
    expect(hits("You raise a Lasallian lyre and channel avenging hostility into a rousing paean.")).toBeTrue()
    expect(hits("The beauty of your symphony rises to underpin your song as you weave the maqam, prelude, scherzo, and sonata movements ")).toBeTrue()
    expect(hits("You raise your hands dramatically and summon an icewall to the southwest.")).toBeFalse()
    reset()
    ataxiaBasher_bardCompose()
    body()
    expect(ataxiaTemp.bardComposeHold).toBe(nil)
    expect(ataxiaTemp.bardSongOwed).toBe(nil)
  end)

  it("a refused song ends the hold and stays owed", function()
    local hits, body = trigger("008_Song_Refused.lua")
    expect(hits("How are you going to perform a song without your instrument wielded?")).toBeTrue()
    reset()
    ataxiaBasher_bardCompose()
    body()
    expect(ataxiaTemp.bardComposeHold).toBe(nil)
    expect(ataxiaTemp.bardSongOwed ~= nil).toBeTrue()
    second(5)
    expect(#sent).toBe(2)
  end)

  it("\"already performing\" ends the hold and owes nothing", function()
    local hits, body = trigger("006_Already_Performing.lua")
    expect(hits("You are already performing, wordsmith.")).toBeTrue()
    reset()
    ataxiaBasher_bardCompose()
    body()
    expect(ataxiaTemp.bardComposeHold).toBe(nil)
    expect(ataxiaTemp.bardSongOwed).toBe(nil)
  end)
end)

-- Restore the mock's globals for whoever runs after us (shared Lua state).
send, tempTimer, killTimer, getEpoch = _mockSend, _mockTempTimer, _mockKillTimer, _mockEpoch
ataxia_setChainAlias, ataxiaBasher_queueOwnedWhy, ataxiaBasher_bardDanger = nil, nil, nil
