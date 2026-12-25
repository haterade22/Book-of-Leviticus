-- test_thief_snap_2026_12_24.lua -- a player who snaps their fingers in a hunt does not become the target. The REAL trigger 005_THIEF.
require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")
local PATH = "src_new/triggers/levi_ataxia/for_levi/leviticus/005_THIEF.lua"
local ROW = "Thato snaps her fingers in front of you." -- kb/raw/logs/2026-11-01_claes_runewarden-vs-serpent_loss_azbErKcK.txt:275

local before = {}
for _, k in ipairs({ "target", "matches", "ataxiaBasher", "ataxiaEcho", "cecho", "deleteFull", "moveCursor", "getLineCount", "ataxia_isMaintainer", "ataxia_isFriend" }) do before[k] = { _G[k] } end

local ok, err = pcall(function()
  local f = assert(io.open(PATH, "rb")); local src = f:read("*a"):gsub("\r\n", "\n"); f:close()
  local body = assert((loadstring or load)(src:match("%]%]%-%-\n(.*)$"), "=" .. PATH))
  -- What the player reads after the row, with `basher` as the basher and `was` as the target.
  local function snap(basher, was, name, friend)
    ataxia_isMaintainer = function() return name ~= "Somebody" end
    ataxia_isFriend = function(who) return who == friend end
    local said, gone = {}, 0
    ataxiaBasher, target, matches = basher, was, { ROW, "Thato", "her" }
    ataxiaEcho = function(t) said[#said + 1] = t end
    cecho, deleteFull, moveCursor, getLineCount = ataxiaEcho, function() gone = gone + 1 end, function() end, function() return 1 end
    body()
    return said, gone
  end

  describe("a snap of the fingers in front of us", function()
    it("the row of the log is the trigger's", function()
      local hit = false
      for _, p in ipairs(TL.patterns(PATH)) do hit = hit or TL.matches(p.pat, p.type, ROW) end
      expect(hit and true or false).toBeTrue()
    end)
    it("in a hunt the target stays, and one line says so", function()
      for _, was in ipairs({ 4001, "Foeman" }) do
        local said, gone = snap({ enabled = true }, was)
        expect(target).toBe(was)
        expect(#said).toBe(1); expect(gone).toBe(1)
        expect(said[1]:find("Thato", 1, true) ~= nil).toBeTrue(); expect(said[1]:find("the target stays", 1, true) ~= nil).toBeTrue()
        local f1, t = said[1]:find("F1", 1, true), said[1]:find("t thato", 1, true)     -- first the hunt stops, then the target
        expect(f1 ~= nil and t ~= nil and f1 < t).toBeTrue()
      end
    end)
    it("for another player it is an alarm: the target stays with the basher off too; and nobody targets one who is with us", function()
      local said = snap({ enabled = false }, "Foeman", "Somebody")
      expect(target).toBe("Foeman"); expect(said[1]:find("YOU WERE SNAPPED!", 1, true) ~= nil).toBeTrue()
      expect(said[2]:find("t thato", 1, true) ~= nil).toBeTrue()
      expect(#snap({ enabled = false }, "Foeman", "Leviticus", "Thato")).toBe(1); expect(target).toBe("Foeman")
    end)
    it("with the basher off, or before it is loaded, the one who snapped is Leviticus's target, as before", function()
      for _, basher in ipairs({ { enabled = false }, {}, false }) do
        local said = snap(basher or nil, "Foeman")
        expect(target).toBe("Thato"); expect(said[1]:find("YOU WERE SNAPPED!", 1, true) ~= nil).toBeTrue()
      end
    end)
  end)
end)

for k, v in pairs(before) do _G[k] = v[1] end
if not ok then error(err, 0) end
