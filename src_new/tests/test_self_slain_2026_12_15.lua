-- test_self_slain_2026_12_15.lua -- "You have slain yourself." is our death, not a kill.
-- 2026-12-15 11:56:25.826 (ripple 52, Tenderised Flesh): our own salve's pain took our last 692 health and the game printed
-- "You have slain yourself." (the death file 2026-12-15_115859). Triggers 407 and mnemosyne/007 matched only "You have been
-- slain by", so no death was recorded and the explorer and the basher went on; trigger 401 matched "You have slain (\w+)."
-- and called "pt Slain yourself" (the raw wade record: "> pt (text left out)" at 11:56:25.826); trigger 144 took it for a
-- kill in another room. Real triggers, through their own patterns; the functions they call are recorders.

local TL = dofile("src_new/tests/trigger_lib.lua")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local ok, err = pcall(function()

local TRG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local T401, T407 = TRG .. "401_Target_Has_Died.lua", TRG .. "407_Player_Slain.lua"
local T007, T144 = TRG .. "mnemosyne/007_Death.lua", TRG .. "mnemosyne/144_Slain_Away.lua"
local SELF = "You have slain yourself."

local calls
local function fire(path, text)
  local pats = TL.patterns(path)
  if not TL.anyMatches(pats, text) then return false end
  line, matches = text, TL.captures(pats, text)
  local okF, errF = pcall(dofile, path)
  line, matches = nil, nil
  if not okF then error(errF, 0) end
  return true
end
-- Trigger 007's pattern `(.+?)` is beyond trigger_lib: its line is matched here by the same pattern in Lua (the harness's
-- H.TRIGGERS does the same), after a check that the file still has it.
local function fire007(text)
  local src = assert(io.open(T007, "r")):read("*a")
  assert(src:find("- pattern: ^You have been slain by (.+?)\\.?$", 1, true), "007 lost its pattern")
  assert(src:find("- pattern: You have slain yourself.", 1, true), "007 lost the self line")
  local who = text:match("^You have been slain by (.-)%.?$")
  if not who and text ~= SELF then return false end
  line, matches = text, { text, who }
  local okF, errF = pcall(dofile, T007)
  line, matches = nil, nil
  if not okF then error(errF, 0) end
  return true
end
local function reset()
  calls = { sent = {}, death = 0, slainLine = {}, explore = {}, slain = {} }
  send = function(c) calls.sent[#calls.sent + 1] = c end
  ataxiaBasher_onDeath = function() calls.death = calls.death + 1 end
  ataxiaWades = { slainLine = function(k) calls.slainLine[#calls.slainLine + 1] = k; return nil end,
                  slainOutside = function() end }
  ataxiaGoWade_onDeath = nil
  target = 569780
  ataxia = { mnemosyne = { _inRun = function() return false end,
                           exploreOnDeath = function(k) calls.explore[#calls.explore + 1] = k end,
                           swarm = { onSlain = function(id, name) calls.slain[#calls.slain + 1] = name end } } }
  cecho = function() end
  ataxia.defences = {}
  ataxia_paused = function() calls.paused = true; return false end
end

describe("\"You have slain yourself.\" is our death", function()
  it("trigger 407 takes it: the basher's death handler runs", function()
    reset()
    expect(fire(T407, SELF)).toBeTrue()
    expect(calls.death).toBe(1)
  end)
  it("the tower's death trigger takes it: the wade log and the explorer hear of a death by 'yourself'", function()
    reset()
    expect(fire007(SELF)).toBeTrue()
    expect(calls.slainLine[1]).toBe("yourself")
    expect(calls.explore[1]).toBe("yourself")
  end)
  it("trigger 401 matches the line, and stops before the party call and the rest of a kill", function()
    reset()
    expect(fire(T401, SELF)).toBeTrue()
    expect(#calls.sent).toBe(0)
    expect(calls.paused).toBeNil()
  end)
  it("trigger 144 takes it for no kill in another room; a real one still counts", function()
    reset()
    fire(T144, SELF)
    expect(#calls.slain).toBe(0)
    fire(T144, "You have slain a muscular angelic razer.")
    expect(calls.slain[1]).toBe("a muscular angelic razer")
  end)
  it("the old line still works: \"You have been slain by a robed dwarf.\"", function()
    reset()
    expect(fire(T407, "You have been slain by a robed dwarf.")).toBeTrue()
    expect(fire007("You have been slain by a robed dwarf.")).toBeTrue()
    expect(calls.death).toBe(1)
    expect(calls.slainLine[1]).toBe("a robed dwarf")
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
