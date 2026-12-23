-- Death 2026-12-14_102918 (ripple 32, Tundral): Maklak's wall and a leap from a room that no slip had marked icy yet; 15 of
-- 15 leaps over our own wall slipped. The death itself is replay/scenarios/2026-12-14_102918.lua. Here: the second defence
-- (the affix not known: one slip, then a tumble, which crosses our wall), each sender that chose its own verb at a wall, the
-- fight where neither may act, and the one reader S._icyHere.
local H = dofile("src_new/tests/replay/harness.lua")
local SCN = "src_new/tests/replay/scenarios/2026-12-14_102918.lua"
local DIR = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/"

local function leaps(rec, from, to)
  local n, at = 0, {}
  for _, m in ipairs(H.moves(rec, from, to)) do
    if m.body:find("leap", 1, true) then n = n + 1; at[#at + 1] = H.stamp(m.t) .. " " .. m.body end
  end
  return n, table.concat(at, "; ")
end
-- A property that only looks (never fails the replay): the state at a time.
local function at(stamp, fn) return { name = stamp, at = stamp, check = function(rec, ctx) fn(rec, ctx); return true, "" end } end

describe("Tundral: every room is icy (death 2026-12-14 10:29:18)", function()
  it("the affix NOT known: the first leap slips, and the next move is a tumble through our own wall", function()
    local scn = dofile(SCN)
    scn.init.affixes = nil -- Mudlet restarted in the ripple
    scn.properties = {}
    local rec = H.run(scn)
    local n, list = leaps(rec, "10:28:55.000", "10:29:10.000")
    if n ~= 1 then error("1 leap expected (before the first slip), got " .. n .. ": " .. list, 0) end
    local after = H.moves(rec, "10:29:01.890", "10:29:02.000")
    expect(after[1] and after[1].body or "no move").toBe("stand/tumble s")
  end)

  -- Every sender that chose its own verb at a wall: the pull's step out, the way back in, the cleared door.
  it("in an icy room no sender leaps our wall: the pull's step out, the way back in, the verb", function()
    local scn = dofile(SCN)
    local out, reenter, verb, far, dry
    scn.properties = { at("10:28:50.000", function(_, ctx)
      local S, MAP = ctx.S, ctx.MAP
      S.wallRaised = { [61455] = "south" }
      S.swarmRoom, S.funnelRoom, S.backShort, S.backLong, S.fwdShort, S.mode = 61455, 57686, "s", "south", "n", "wall"
      out = table.concat(S._escapeCmds(), "/")
      verb = S.moveVerb("s")
      MAP.current = 57686 -- next door: the wall is on the far side of the door
      far = S.moveVerb("n")
      local sent = {}
      local realGo = S._tacticalGo
      S._tacticalGo = function(d) sent[#sent + 1] = S.moveVerb(d) .. " " .. d; return true end
      ataxia.vitals.hpp, ataxia.vitals.hp, gmcp.Char.Vitals.hp = 100, 13108, "13108"
      S._tumbleInPrice = function() return nil end
      S.state = "funnel"
      S._beginReenter()
      S._tacticalGo = realGo
      reenter = sent[1]
      ataxiaTemp.mnemAffixes, S.icyRooms, S.state = {}, {}, "idle"
      dry = S.moveVerb("n")
    end) }
    H.run(scn)
    expect(out).toBe("tumble s")
    expect(verb).toBe("tumble")
    expect(far).toBe("tumble")
    expect(reenter).toBe("tumble n")
    expect(dry).toBe("leap")
  end)

  it("a wall on the far side of the door: the Bard leaps it, and the Magi kite does not walk into it", function()
    local scn = dofile(SCN)
    scn.init.affixes = { "Snakeblood" }
    local bard, bardFree, back, backFree
    scn.properties = { at("10:28:47.000", function(_, ctx)
      local S, MAP = ctx.S, ctx.MAP
      S.icyRooms = {}
      MAP.rooms[57686].edges = { north = 61455 }
      S.wallRaised = { [61455] = "south" }
      gmcp.Char.Status.class = "Bard"
      bard, back = S.moveVerb("n"), ctx.M.magiKite.backVerb("n")
      S.wallRaised = {}
      bardFree, backFree = S.moveVerb("n"), ctx.M.magiKite.backVerb("n")
      gmcp.Char.Status.class = "Serpent"
    end) }
    H.run(scn)
    expect(bard).toBe("leap")
    expect(back).toBe("leap")
    expect(bardFree).toBe("backflip")
    expect(backFree).toBe("walk")
  end)

  it("the next ripple forgets the slips; a Tundral ripple stays icy without one", function()
    local scn = dofile(SCN)
    local cleared, tundral
    scn.properties = { at("10:28:50.000", function(_, ctx)
      ctx.S.icyRooms = { [61455] = true }
      ctx.M.onRippleReset() -- the explorer off, or a boon screen missed: S.onRipple does not run
      tundral = ctx.S._icyHere(61455)
      ataxiaTemp.mnemAffixes = {}
      cleared = ctx.S._icyHere(61455)
    end) }
    H.run(scn)
    expect(tundral).toBeTrue()
    expect(cleared).toBeFalse()
  end)

  -- THE OPPOSITE CASE: no ice. Maklak's wall and the leap are the right step out, and nothing here may stop them.
  it("another affix: the hit and run still walls the door and leaps it", function()
    local scn = dofile(SCN)
    scn.init.affixes = { "Snakeblood", "Khentimen's Enmity" }
    for i = #scn.timeline, 1, -1 do if scn.timeline[i].line then table.remove(scn.timeline, i) end end -- no slips
    local icy, wallable
    scn.properties = { at("10:28:54.400", function(_, ctx)
      icy, wallable = ctx.S._icyHere(61455), ctx.S._maklakWallable()
    end) }
    local rec = H.run(scn)
    expect(icy).toBeFalse()
    expect(wallable).toBeTrue()
    local m = H.moves(rec, "10:28:54.500", "10:28:56.000")
    expect(m[1] and m[1].body or "none").toBe("stand/point bracers417868 south/leap s")
  end)

  it("S._icyHere is the one reader of icyRooms, in 009 and in 018", function()
    for _, f in ipairs({ "008_Explorer.lua", "009_Swarm_Tactics.lua", "018_Magi_Kite.lua" }) do
      local fh = assert(io.open(DIR .. f, "r"))
      local reads = {}
      for l in fh:lines() do
        local code = l:gsub("%-%-.*$", "")
        if code:find("icyRooms%[") then reads[#reads + 1] = code end
      end
      fh:close()
      -- 009: the reader itself, and S.noteIce (its test and its write).
      local allowed = f == "009_Swarm_Tactics.lua" and 3 or 0
      if #reads ~= allowed then error(f .. " reads icyRooms at " .. #reads .. " sites: use S._icyHere\n" .. table.concat(reads, "\n"), 0) end
    end
  end)

  it("the Magi kite's way back is a tumble in a Tundral ripple, a walk in another", function()
    local scn = dofile(SCN)
    local v1, v2
    scn.properties = { at("10:28:50.000", function(_, ctx)
      v1 = ctx.M.magiKite.backVerb("s")
      ataxiaTemp.mnemAffixes = {}
      ctx.S.icyRooms = {}
      v2 = ctx.M.magiKite.backVerb("s")
    end) }
    H.run(scn)
    expect(v1).toBe("tumble")
    expect(v2).toBe("walk")
  end)
end)
