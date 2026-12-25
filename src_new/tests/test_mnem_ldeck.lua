--- test_mnem_ldeck.lua -- Mnemosyne legend deck auto-draw (basher/010, v4.7.165)
-- The rules under test (user spec): Maran at 20% hp, Seasone (FOR ELIXIR) at 35%,
-- Morimbuul while bound, Matic at 3+ denizens, and Covenant/Xylthus only when we can
-- afford the battlerage that cashes in the affliction they plant.
--
-- The economics matter as much as the conditions: these cards hold 2-3 charges and
-- regenerate one per HOUR, so the charge gate, the per-card interval, the one-card-
-- per-round cap and the in-flight replay (which stops the 0.3s addclearfull rebuild
-- loop from stamping a draw away unsent) are all first-class assertions here.

require("mock_mudlet")
dofile("src_new/scripts/levi_ataxia/levi/ataxia/basher/001_Bashing_Functions.lua") -- 002 calls it; before our own stubs

target = 7
secondTarget = "a lean dirangi"
ataxia = {
  settings = { separator = ";" },
  vitals = { rage = 0, hpp = 100 },
  afflictions = {},
  mnemosyne = { run = {} },
}
ataxiaBasher = { inMnemosyne = true }
ataxiaTemp = {}
gmcp = {
  Room = { Info = { area = "", num = 5 } },
  Char = { Status = { class = "Runewarden" } },
}
function ataxiaEcho() end
function ataxiaBasher_rageAfford(rage, cost)
  return (tonumber(rage) or 0) >= (cost + (tonumber(ataxiaBasher.rageFloor) or 0))
end
local denizenAffs = {}
function ataxiaBasher_dsHasAff(_, aff) return denizenAffs[aff] == true end
local setAffs = {}
-- FILE-SCOPE STUB OF A SHARED GLOBAL -- restored at the bottom of this file (v4.7.268). Left
-- unrestored it replaced the REAL denizen-model setter for every test file loaded after this one,
-- so their dsSetAff calls wrote into `setAffs` here and the model they were testing stayed empty.
local _realDsSetAff = ataxiaBasher_dsSetAff
function ataxiaBasher_dsSetAff(_, aff) setAffs[aff] = true end
function ataxiaBasher_dsAlert() end

local lowOf -- the health that the escapes read: it can be our mana (basher/016); nil: the real one
local _realSafeHpp = ataxiaBasher_safeHpp -- put back at the end, as dsSetAff
function ataxiaBasher_safeHpp(kind) return kind ~= "blows" and lowOf or ataxia.vitals.hpp end
local denizens = 0
ataxia.mnemosyne._denizenCount = function() return denizens end

-- A minimal ldm stand-in. `deck` is the source of truth (the rejection path zeroes
-- it, exactly as the real "lacks the power" trigger does).
ldm = {
  deck = {},
  getCharges = function(key) return (ldm.deck[key] and ldm.deck[key].charges) or 0 end,
  save = function() end,
}
local function setCharges(t)
  ldm.deck = {}
  for k, v in pairs(t) do ldm.deck[k] = { charges = v, max_charges = v } end
end

local _epoch = getEpoch
local clock = 900000
getEpoch = function() return clock end

local ok = pcall(dofile, "src_new/scripts/levi_ataxia/levi/ataxia/basher/010_Mnemosyne_Legend_Deck.lua")
if not ok then error("Failed to load the Mnemosyne legend deck file") end

local function reset()
  ataxiaBasher.inMnemosyne = true
  ataxiaBasher.rageFloor = nil
  ataxiaBasher.mnemLdeck.enabled = true
  ataxiaBasher.mnemLdeck.maranAt, ataxiaBasher.mnemLdeck.seasoneAt = 20, 35
  ataxiaBasher.mnemLdeck.maticAt = 3
  ataxia.vitals.rage, ataxia.vitals.hpp = 0, 100
  ataxia.afflictions = {}
  ataxia.mnemosyne.run = {}
  gmcp.Char.Status.class = "Runewarden"
  gmcp.Room.Info.num = 5
  target, secondTarget = 7, "a lean dirangi"
  denizens = 0
  denizenAffs = {}
  setAffs = {}
  ataxiaTemp = {}
  setCharges({ Maran = 2, Seasone = 3, Morimbuul = 3, Matic = 3, Covenant = 3, Xylthus = 3 })
  clock = clock + 1000 -- well past every interval
end

local function pick()
  local key = ataxiaBasher_mnemLdeckPick()
  return key
end

describe("threshold cards -- maran / seasone / morimbuul", function()
  it("draws nothing at full health in an empty room", function()
    reset()
    expect(pick()).toBe(nil)
  end)

  it("no health card for mana near half by a corrupted priest (v4.7.849): the escapes read 1%, our health is 88%", function()
    reset(); ataxia.vitals.hpp, lowOf = 88, 1
    expect(pick()).toBe(nil)
    lowOf = nil
  end)

  it("SEASONE at 35% and MARAN at 20% -- maran outranks it when both apply", function()
    reset(); ataxia.vitals.hpp = 36
    expect(pick()).toBe(nil)
    reset(); ataxia.vitals.hpp = 35
    expect(pick()).toBe("Seasone")
    reset(); ataxia.vitals.hpp = 20
    expect(pick()).toBe("Maran") -- the barrier is the more urgent of the two
  end)

  it("draws the ELIXIR half of Seasone, not the room-poison half", function()
    reset(); ataxia.vitals.hpp = 30
    local _, cmd = ataxiaBasher_mnemLdeckPick()
    expect(cmd).toBe("ldeck draw seasone elixir")
  end)

  it("treats an hpp of 0 as blackout/unknown, never as an emergency", function()
    reset(); ataxia.vitals.hpp = 0
    expect(pick()).toBe(nil)
  end)

  it("MORIMBUUL while bound, but the barrier first: both go when the web ends, and it stops the blows of now", function()
    reset(); ataxia.afflictions.webbed = true
    expect(pick()).toBe("Morimbuul")
    reset(); ataxia.afflictions.entangled = true; ataxia.vitals.hpp = 15
    expect(pick()).toBe("Maran")
  end)
end)

describe("MATIC -- the guaranteed crit, on a crowd", function()
  it("needs the configured denizen count", function()
    reset(); denizens = 2
    expect(pick()).toBe(nil)
    denizens = 3
    expect(pick()).toBe("Matic")
  end)

  it("is once per ROOM even after its interval lapses", function()
    reset(); denizens = 3
    expect(pick()).toBe("Matic")
    expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw matic;")
    ataxiaBasher_mnemLdeckConfirm("Matic")
    clock = clock + 600
    expect(pick()).toBe(nil)     -- same room
    gmcp.Room.Info.num = 6
    expect(pick()).toBe("Matic") -- new room
  end)
end)

describe("COVENANT / XYLTHUS -- only with the rage to cash them in", function()
  it("XYLTHUS needs Etch's 25 rage as Runewarden (it plants stun)", function()
    reset(); ataxia.vitals.rage = 24
    expect(pick()).toBe(nil)
    ataxia.vitals.rage = 25
    expect(pick()).toBe("Xylthus")
  end)

  it("skips when the denizen ALREADY carries the affliction", function()
    reset(); ataxia.vitals.rage = 60; denizenAffs.stun = true
    expect(pick()).toBe(nil)
  end)

  it("respects the rage floor -- the surplus, not the raw rage, must cover it", function()
    reset(); ataxia.vitals.rage = 30; ataxiaBasher.rageFloor = 40
    expect(pick()).toBe(nil)
    ataxia.vitals.rage = 65
    expect(pick()).toBe("Xylthus")
  end)

  it("never spends Xylthus on a boss -- the card cannot bind one", function()
    reset(); ataxia.vitals.rage = 60
    ataxia.mnemosyne.run.boss = "Seasone the Industrious"
    secondTarget = "Seasone, the Industrious"
    expect(pick()).toBe(nil)
    secondTarget = "a lean dirangi" -- an ordinary mob on a boss ripple is fair game
    expect(pick()).toBe("Xylthus")
    -- a short first word (the wade of 2026-12-15: "defeat the Imp Lord", "defeat Dr. Kortoxian"): the first word of 4+ letters
    ataxia.mnemosyne.run.boss = "the Imp Lord"
    secondTarget = "the Imp Lord"
    expect(pick()).toBe(nil)
    ataxia.mnemosyne.run.boss = "Dr. Kortoxian"
    secondTarget = "Dr. Kortoxian"
    expect(pick()).toBe(nil)
  end)

  it("card -> CONFIRMED -> battlerage: the stun lands on confirmation, not on send", function()
    reset(); ataxia.vitals.rage = 60
    expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw xylthus 7;")
    expect(setAffs.stun).toBe(nil)   -- Etch must NOT cash a phantom this round
    ataxiaBasher_mnemLdeckConfirm("Xylthus")
    expect(setAffs.stun).toBeTrue()  -- the draw landed: now it is real
  end)

  it("a REJECTED draw stamps nothing, zeroes the charges and drops the replay", function()
    reset(); ataxia.vitals.rage = 60
    ataxiaBasher_mnemLdeck(";")
    ataxiaBasher_mnemLdeckRejected("Xylthus")
    expect(setAffs.stun).toBe(nil)
    expect(ataxiaTemp.mnemLdeckPending).toBe(nil) -- no re-send into the same wall
    expect(ataxiaBasher_mnemLdeck(";")).toBe("")  -- charge gate now holds
  end)

  it("skips the card while its payoff battlerage is still on cooldown", function()
    reset(); ataxia.vitals.rage = 60
    ataxiaTemp.rwBrAt = { etch = clock }        -- Etch just fired, 23s to go
    expect(pick()).toBe(nil)
    ataxiaTemp.rwBrAt = { etch = clock - 25 }
    expect(pick()).toBe("Xylthus")
  end)

  it("COVENANT is drawn by a class that can spend recklessness, and not otherwise", function()
    reset(); ataxia.vitals.rage = 60; gmcp.Char.Status.class = "Blademaster"
    expect(pick()).toBe("Covenant") -- Headstrike, 25 rage
    reset(); ataxia.vitals.rage = 60; gmcp.Char.Status.class = "Magi"
    expect(pick()).toBe("Covenant") -- Firefall, 25 rage
    reset(); ataxia.vitals.rage = 100; gmcp.Char.Status.class = "Psion"
    expect(pick()).toBe(nil)        -- nothing in the Psion rotation reads it
  end)

  it("needs a numeric denizen target -- inert in PvP", function()
    reset(); ataxia.vitals.rage = 60; target = "Somebody"
    expect(pick()).toBe(nil)
  end)
end)

describe("economics -- charges, intervals, one card per round", function()
  it("never draws a card with no charges left", function()
    reset(); ataxia.vitals.hpp = 15; ldm.deck.Maran.charges = 0
    expect(pick()).toBe("Seasone") -- falls through to the next applicable card
    ldm.deck.Seasone.charges = 0
    expect(pick()).toBe(nil)
  end)

  it("honours the per-card interval once a draw is confirmed", function()
    reset(); ataxia.vitals.hpp = 15
    expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw maran;")
    ataxiaBasher_mnemLdeckConfirm("Maran")
    clock = clock + 10
    expect(pick()).toBe("Seasone") -- maran held; the 35% card is still live
    clock = clock + 60             -- 70s > the 65s barrier interval
    expect(pick()).toBe("Maran")
  end)

  it("draws at most ONE card per round", function()
    reset(); ataxia.vitals.hpp = 15; denizens = 4; ataxia.vitals.rage = 60
    local cmd = ataxiaBasher_mnemLdeck(";")
    expect(cmd).toBe("ldeck draw maran;")
    expect(select(2, cmd:gsub("ldeck draw", ""))).toBe(1)
  end)

  it("REPLAYS the pending pick across the addclearfull rebuild loop", function()
    reset(); ataxia.vitals.hpp = 15
    local first = ataxiaBasher_mnemLdeck(";")
    clock = clock + 1
    expect(ataxiaBasher_mnemLdeck(";")).toBe(first) -- verbatim, not stamped away
    expect(ataxiaTemp.mnemLdeckAt.Maran).toBe(nil)  -- nothing stamped until confirmed
  end)

  -- A second Maran while the first stands costs no charge, so no answer means 10 s of rest and not its 65 s (2026-12-24).
  it("stops replaying once the window lapses, and rests so it cannot loop", function()
    reset(); ataxia.vitals.hpp = 15; ldm.deck.Seasone.charges = 0
    expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw maran;")
    ataxiaBasher_mnemLdeckSent()
    clock = clock + 5 -- past the 4s pending window, no confirmation ever came
    expect(ataxiaBasher_mnemLdeck(";")).toBe("")
    expect(ataxiaTemp.mnemLdeckAt.Maran).toBe(nil)
    clock = clock + 9; expect(ataxiaBasher_mnemLdeck(";")).toBe("")
    clock = clock + 1; expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw maran;")
  end)

  it("hands the gated-round free-queue command out exactly ONCE per pick", function()
    reset(); ataxia.afflictions.webbed = true
    ataxiaBasher_mnemLdeck(";")
    expect(ataxiaBasher_mnemLdeckFree()).toBe("ldeck draw morimbuul")
    expect(ataxiaBasher_mnemLdeckFree()).toBe(nil) -- `queue add free` accumulates
  end)
end)

describe("gates", function()
  it("is inert outside Mnemosyne -- the tower is what this layer is for", function()
    reset(); ataxia.vitals.hpp = 10; ataxiaBasher.inMnemosyne = false
    expect(pick()).toBe(nil)
    expect(ataxiaBasher_mnemLdeck(";")).toBe("")
  end)

  it("is inert when switched off", function()
    reset(); ataxia.vitals.hpp = 10; ataxiaBasher.mnemLdeck.enabled = false
    expect(pick()).toBe(nil)
  end)

  it("reset() forgets the per-room and in-flight state but keeps the intervals", function()
    reset(); ataxia.vitals.hpp = 15
    ataxiaBasher_mnemLdeck(";")
    ataxiaBasher_mnemLdeckConfirm("Maran")
    ataxiaBasher_mnemLdeckReset()
    expect(ataxiaTemp.mnemLdeckPending).toBe(nil)
    expect(ataxiaTemp.mnemLdeckAt.Maran).toBe(clock) -- charges are global, not per ripple
  end)
end)


-- ---------------------------------------------------------------------------
-- v4.7.167 corrections, all driven by the live log of 2026-07-30.
-- ---------------------------------------------------------------------------
describe("v4.7.167 -- lapse is not confirmation, and dying mobs are not worth a card", function()
  it("a LAPSED draw stamps NOTHING -- it is not a confirmation", function()
    reset(); ataxia.vitals.rage = 60
    expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw xylthus 7;")
    ataxiaBasher_mnemLdeckSent()                   -- as basher/001 does when the round went out
    clock = clock + 5                              -- past the 4s pending window
    expect(ataxiaBasher_mnemLdeck(";")).toBe("")   -- replay released
    expect(setAffs.stun).toBe(nil)                 -- and NO phantom stun for Etch to buy
    expect(ataxiaTemp.mnemLdeckAt.Xylthus).toBe(clock) -- interval still held
  end)

  it("skips the offensive cards on a mob that is about to die", function()
    reset(); ataxia.vitals.rage = 60
    gmcp.IRE = { Target = { Info = { hpperc = "8%" } } }
    expect(pick()).toBe(nil)
    gmcp.IRE.Target.Info.hpperc = "60%"
    expect(pick()).toBe("Xylthus")
  end)

  it("still draws the DEFENSIVE cards on a dying mob -- they protect US, not the kill", function()
    reset(); ataxia.vitals.hpp = 15
    gmcp.IRE = { Target = { Info = { hpperc = "3%" } } }
    expect(pick()).toBe("Maran")
  end)

  it("never blocks on a missing or unreadable target reading", function()
    reset(); ataxia.vitals.rage = 60
    gmcp.IRE = nil                     -- GMCP not delivered yet
    expect(pick()).toBe("Xylthus")
    gmcp.IRE = { Target = { Info = {} } }
    expect(pick()).toBe("Xylthus")
  end)
end)


describe("a malformed draw must not replay for the whole pending window", function()
  it("lapsing the pick releases the replay WITHOUT touching charges", function()
    reset(); ataxia.vitals.hpp = 30
    expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw seasone elixir;")
    ataxiaBasher_mnemLdeckSent()
    -- What trigger 009 does on "You must draw that card for either ELIXIR or POISON."
    ataxiaBasher_mnemLdeckLapse(ataxiaTemp.mnemLdeckPending.key)
    expect(ataxiaTemp.mnemLdeckPending).toBe(nil)   -- not re-sent every rebuild
    expect(ldm.deck.Seasone.charges).toBe(3)        -- a refused draw spends nothing
    expect(ataxiaBasher_mnemLdeck(";")).toBe("")    -- interval holds it off
  end)
end)

-- A TARGETED REPLAY IS ONLY VALID FOR THE DENIZEN IT WAS DRAWN AT (v4.7.193). Covenant
-- and Xylthus bake the numeric id into `cmd` via the <t> substitution, and the pending
-- replay resends that string verbatim for up to 4s across the addclearfull rebuild loop.
-- The basher retargets the instant a denizen dies -- so a kill inside the window had us
-- redrawing an HOURLY-regenerating card at a mob that is no longer in the room. Found
-- alongside the Codex review; Codex did not flag it.
describe("in-flight replay is dropped when the target changes", function()
  it("replays verbatim while the target is unchanged", function()
    reset(); ataxia.vitals.rage = 60
    local first = ataxiaBasher_mnemLdeck(";")
    expect(first).toBe("ldeck draw xylthus 7;")
    expect(ataxiaBasher_mnemLdeck(";")).toBe(first) -- byte-stable across the rebuild
  end)

  it("drops the pick when the basher retargets mid-window", function()
    reset(); ataxia.vitals.rage = 60
    expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw xylthus 7;")
    target = 9 -- the mob died; the basher moved on
    local cmd = ataxiaBasher_mnemLdeck(";")
    expect(cmd:find("xylthus 7", 1, true)).toBe(nil) -- never redraw at the dead id
  end)

  it("holds the card's interval when it drops -- the first send may have landed", function()
    reset(); ataxia.vitals.rage = 60
    ataxiaBasher_mnemLdeck(";"); ataxiaBasher_mnemLdeckSent()
    target = 9
    ataxiaBasher_mnemLdeck(";")
    expect(ataxiaTemp.mnemLdeckAt.Xylthus).toBe(clock) -- Lapse held it, as on a timeout
  end)

  it("a pick that never went out holds nothing: the next round draws at the new target", function()
    reset(); ataxia.vitals.rage = 60
    ataxiaBasher_mnemLdeck(";")
    target = 9
    expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw xylthus 9;")
    clock = clock + 5; expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw xylthus 9;") -- nor when the window ends
  end)

  it("stamps NO affliction on the drop -- an unacknowledged draw is a phantom", function()
    reset(); ataxia.vitals.rage = 60
    ataxiaBasher_mnemLdeck(";")
    target = 9
    ataxiaBasher_mnemLdeck(";")
    expect(setAffs[7]).toBe(nil)
    expect(setAffs[9]).toBe(nil)
  end)

  -- The guard keys on `targeted` (the card TEMPLATE contained <t>), not on `target`.
  -- Every pending record carries `target` -- Confirm needs it to attribute stampAff --
  -- so keying on that would drop the untargeted cards too, whose commands hold no id
  -- that could have gone stale.
  it("leaves UNTARGETED cards alone -- they carry no id to go stale", function()
    reset(); ataxia.vitals.hpp = 30 -- Seasone (<=35, above Maran's 20); no <t> in its cmd
    local first = ataxiaBasher_mnemLdeck(";")
    expect(first).toBe("ldeck draw seasone elixir;")
    expect(ataxiaTemp.mnemLdeckPending.targeted).toBeFalse()
    target = 9
    expect(ataxiaBasher_mnemLdeck(";")).toBe(first) -- still replays
  end)

  it("marks the targeted cards as such", function()
    reset(); ataxia.vitals.rage = 60
    ataxiaBasher_mnemLdeck(";")
    expect(ataxiaTemp.mnemLdeckPending.targeted).toBeTrue()
  end)
end)

-- BRAVADO (v4.7.206): "unable to benefit from ... prismatic barriers". Maran IS a prismatic
-- barrier, and its charges regenerate ONE PER HOUR -- so drawing one under this affix spends
-- an hour of regeneration on literally nothing. The most wasteful draw the layer could make.
describe("Bravado kills the Maran draw", function()
  it("draws Maran normally at low hp", function()
    reset(); mnemBravado = false; ataxia.vitals.hpp = 15
    expect(pick()).toBe("Maran")
  end)

  -- At 15% hp BOTH Maran (<=20) and Seasone (<=35) qualify, so the right assertion is
  -- "not Maran" rather than "nothing": Seasone is an ELIXIR, not a barrier, and Bravado has
  -- no opinion about it. Asserting nil here was my sloppiness, not a bug.
  it("refuses Maran while the affix is up, and takes the elixir instead", function()
    reset(); mnemBravado = true; ataxia.vitals.hpp = 15
    expect(pick()).toBe("Seasone")
    mnemBravado = false
  end)

  it("refuses Maran even when it is the ONLY card that would qualify", function()
    reset(); mnemBravado = true; ataxia.vitals.hpp = 15
    setCharges({ Maran = 2 })   -- no Seasone/Morimbuul/etc to fall through to
    expect(pick()).toBe(nil)
    mnemBravado = false
  end)

  it("leaves the NON-barrier cards alone -- only prismatic is dead", function()
    reset(); mnemBravado = true; ataxia.vitals.hpp = 30 -- Seasone: an elixir, not a barrier
    expect(pick()).toBe("Seasone")
    mnemBravado = false
  end)
end)

-- RECKLESS RAGE (v4.7.635): the boon's text names "prismatic barriers", as Bravado does.
describe("Reckless Rage kills the Maran draw", function()
  it("refuses Maran while the boon is held, and takes the elixir instead", function()
    local saved = ataxiaBasher_recklessRage
    reset(); mnemBravado = false; ataxia.vitals.hpp = 15
    ataxiaBasher_recklessRage = function() return true end
    local ok, got = pcall(pick)
    ataxiaBasher_recklessRage = saved
    expect(ok).toBeTrue()
    expect(got).toBe("Seasone")
  end)
end)

-- WE ASK THE GAME FOR THE COUNTS, AND MATIC BEFORE THE DOOR (v4.7.789, the maintainer, 2026-12-21).
describe("LDECK LIST asked by us", function()
  local realSend, sent = send, {}
  local function fresh()
    reset(); sent = {}
    ldm.state = {}
    send = function(c) sent[#sent + 1] = c end
  end
  local function asks() local n = 0 for _, c in ipairs(sent) do if c == "ldeck list" then n = n + 1 end end return n end

  it("the first round in the tower asks once, and not again within a minute", function()
    fresh()
    local marked
    send = function(c) sent[#sent + 1] = c; marked = ldm.state.asking end
    ataxiaBasher_mnemLdeck(";"); ataxiaBasher_mnemLdeck(";")
    expect(asks()).toBe(1)
    expect(marked).toBe(true) -- the input hook of legend_deck/003 tells our send from the player's
    expect(ldm.state.asking).toBe(nil)
    expect(ldm.state.quietAt).toBe(clock)
  end)
  it("no answer: three asks a minute apart, then no more", function()
    fresh()
    for _ = 1, 6 do ataxiaBasher_ldeckAsk(); clock = clock + 61 end
    expect(asks()).toBe(3)
  end)
  it("after a list: again only when it is 10 minutes old and a card is not full", function()
    fresh()
    ataxiaBasher_ldeckAsk(); ataxiaBasher_ldeckListed(true)
    clock = clock + 599; ldm.deck.Matic.charges = 1
    expect(ataxiaBasher_ldeckAsk()).toBe(false)
    clock = clock + 2; ldm.deck.Matic.charges = 3
    expect(ataxiaBasher_ldeckAsk()).toBe(false)
    ldm.deck.Matic.charges = 1
    expect(ataxiaBasher_ldeckAsk()).toBe(true)
    expect(asks()).toBe(2)
  end)
  it("not while ELIXSUM's rows are awaited (mnemosyne/029, or `levi supplies`): once more 3 s later, one timer only", function()
    for _, key in ipairs({ "cureAsk", "supplies" }) do
      fresh()
      local realTimer, timers = tempTimer, {}
      tempTimer = function(s, f) timers[#timers + 1] = { s = s, f = f }; return #timers end
      ataxiaTemp[key] = {}
      expect(ataxiaBasher_ldeckAsk()).toBe(false)
      expect(ataxiaBasher_ldeckAsk()).toBe(false)
      expect(asks()).toBe(0)
      expect(#timers).toBe(1)
      expect(timers[1].s).toBe(3)
      timers[1].f() -- still awaited: one more
      expect(asks()).toBe(0); expect(#timers).toBe(2)
      ataxiaTemp[key] = nil
      timers[2].f()
      expect(asks()).toBe(1); expect(#timers).toBe(2)
      -- an answer that never ends: five more tries, then the next round or ripple
      fresh(); timers = {}; ataxiaTemp[key] = {}
      ataxiaBasher_ldeckAsk()
      local i = 1
      while timers[i] and i < 20 do timers[i].f(); i = i + 1 end
      expect(#timers).toBe(5)
      tempTimer = realTimer
    end
  end)
  it("not outside the tower, not with the cards off, not in aeon, not with no deck module", function()
    fresh(); ataxiaBasher.inMnemosyne = false; expect(ataxiaBasher_ldeckAsk()).toBe(false)
    fresh(); ataxiaBasher.mnemLdeck.enabled = false; expect(ataxiaBasher_ldeckAsk()).toBe(false)
    fresh(); ataxia.afflictions.aeon = true; expect(ataxiaBasher_ldeckAsk()).toBe(false)
    fresh()
    local saved = ldm
    ldm = nil
    local ok2, got = pcall(ataxiaBasher_ldeckAsk)
    ldm = saved
    expect(ok2).toBe(true); expect(got).toBe(false)
    expect(asks()).toBe(0)
  end)
  send = realSend
end)

describe("Matic before a door with a crowd behind it", function()
  local realSend, sent = send, {}
  local DRAW = "queue add freestand ldeck draw matic"
  local function fresh()
    reset(); sent = {}
    ataxia.defences = {}
    ataxiaTemp.ldeckListed = { Matic = true }
    send = function(c) sent[#sent + 1] = c end
  end
  it("three behind it: drawn once, the step waits, 3 s at most; two or no glance: no draw", function()
    fresh()
    expect(ataxiaBasher_ldeckBeforeDoor(2)).toBe(false)
    expect(ataxiaBasher_ldeckBeforeDoor(nil)).toBe(false)
    expect(ataxiaBasher_ldeckBeforeDoor(3)).toBe(true)
    clock = clock + 2.9
    expect(ataxiaBasher_ldeckBeforeDoor(3)).toBe(true)
    clock = clock + 0.2
    expect(ataxiaBasher_ldeckBeforeDoor(3)).toBe(false)
    clock = clock + 5
    expect(ataxiaBasher_ldeckBeforeDoor(3)).toBe(false) -- no answer came: the card keeps its 45 s
    expect(table.concat(sent, "|")).toBe(DRAW)
  end)
  it("the answer ends the wait at once, and the next room does not draw it again", function()
    fresh()
    ataxiaBasher_ldeckBeforeDoor(4)
    ataxiaBasher_mnemLdeckConfirm("Matic")
    expect(ataxiaBasher_ldeckBeforeDoor(4)).toBe(false)
    denizens = 4
    expect(pick()).toBe(nil)
    expect(#sent).toBe(1)
  end)
  it("not while the last one still waits for our attack, at the door and in the room", function()
    fresh(); ataxia.defences.maticlegend = true; denizens = 4
    expect(ataxiaBasher_ldeckBeforeDoor(4)).toBe(false)
    expect(pick()).toBe(nil)
    ataxia.defences.maticlegend = nil
    expect(pick()).toBe("Matic")
  end)
  it("not with 0 charges, not for a player whose deck does not hold it, not outside the tower", function()
    fresh(); ldm.deck.Matic.charges = 0; expect(ataxiaBasher_ldeckBeforeDoor(4)).toBe(false)
    fresh(); ataxiaTemp.ldeckListed = nil; expect(ataxiaBasher_ldeckBeforeDoor(4)).toBe(false)
    fresh(); ataxiaBasher.inMnemosyne = false; expect(ataxiaBasher_ldeckBeforeDoor(4)).toBe(false)
    expect(#sent).toBe(0)
  end)
  it("a draw that no round ended does not stop it; one that is on its way does", function()
    fresh()
    ataxiaTemp.mnemLdeckPending = { key = "Seasone", cmd = "ldeck draw seasone elixir", at = clock - 1, sent = true }
    expect(ataxiaBasher_ldeckBeforeDoor(4)).toBe(false)
    ataxiaTemp.mnemLdeckPending.at = clock - 5
    expect(ataxiaBasher_ldeckBeforeDoor(4)).toBe(true)
    expect(table.concat(sent, "|")).toBe(DRAW)
  end)

  -- 2026-12-24: Seasone was drawn only at 35% health, in the fight (1.4 to 2.4 s of balance each, 2 of 5 draws in a death).
  it("Seasone goes first, next door; its answer lets Matic go; then the step", function()
    fresh(); ataxiaTemp.ldeckListed.Seasone = true
    expect(ataxiaBasher_ldeckBeforeDoor(2)).toBe(false)
    expect(ataxiaBasher_ldeckBeforeDoor(3)).toBe(true)
    expect(ataxiaBasher_ldeckBeforeDoor(3)).toBe(true) -- on its way: no second order
    ataxiaBasher_mnemLdeckConfirm("Seasone"); ataxia.defences.seasonelegend = true
    expect(ataxiaBasher_ldeckBeforeDoor(3)).toBe(true)
    ataxiaBasher_mnemLdeckConfirm("Matic"); ataxia.defences.maticlegend = true
    expect(ataxiaBasher_ldeckBeforeDoor(3)).toBe(false)
    expect(table.concat(sent, "|")).toBe("queue add freestand ldeck draw seasone elixir|" .. DRAW)
  end)
  it("Seasone also while Matic is still up, and again only after 300 s and when it is gone", function()
    fresh(); ataxiaTemp.ldeckListed.Seasone = true; ataxia.defences.maticlegend = true
    expect(ataxiaBasher_ldeckBeforeDoor(3)).toBe(true)
    ataxiaBasher_mnemLdeckConfirm("Seasone")
    clock = clock + 299; expect(ataxiaBasher_ldeckBeforeDoor(3)).toBe(false)
    clock = clock + 2; ataxia.defences.seasonelegend = true; expect(ataxiaBasher_ldeckBeforeDoor(3)).toBe(false)
    ataxia.defences.seasonelegend = nil; expect(ataxiaBasher_ldeckBeforeDoor(3)).toBe(true)
    expect(#sent).toBe(2)
  end)
  it("no Seasone at the door with `aconfig seasone` off, with 0 charges, or for a deck that does not hold it", function()
    local savedSwitch = ataxiaBasher.seasone
    for _, case in ipairs({ "off", "empty", "unlisted" }) do
      fresh(); ataxiaTemp.ldeckListed = { Seasone = case ~= "unlisted" }
      ataxiaBasher.seasone = case ~= "off"
      if case == "empty" then ldm.deck.Seasone.charges = 0 end
      expect(ataxiaBasher_ldeckBeforeDoor(4)).toBe(false)
      expect(#sent).toBe(0)
    end
    ataxiaBasher.seasone = savedSwitch
  end)
  -- The review of 2026-12-24. The real shield and gate of basher/001: test_bloodshield_2026_12_22.lua.
  it("no answer at the door: the door waits its 300 s, the draw at 35% does not, and no round repeats it", function()
    fresh(); ataxiaTemp.ldeckListed = { Seasone = true }; denizens = 0
    expect(ataxiaBasher_ldeckBeforeDoor(4)).toBe(true)
    clock = clock + 1.2; ataxia.vitals.hpp = 100
    expect(ataxiaBasher_mnemLdeck(";")).toBe("") -- a denizen walked in: the fight's round deletes the draw and does not send it again
    expect(ataxiaTemp.mnemLdeckPending).toBe(nil)
    clock = clock + 5
    expect(ataxiaBasher_ldeckBeforeDoor(4)).toBe(false)
    ataxia.vitals.hpp = 30
    expect(pick()).toBe("Seasone")
  end)
  it("a draw at the door on its way does not go before Maran at 15% health", function()
    fresh(); ataxiaTemp.ldeckListed = { Seasone = true }
    expect(ataxiaBasher_ldeckBeforeDoor(4)).toBe(true)
    clock = clock + 1.2; ataxia.vitals.hpp = 15
    expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw maran;")
  end)
  it("at 35% health it is not drawn again while it is up", function()
    fresh(); ataxia.vitals.hpp = 30
    expect(pick()).toBe("Seasone")
    ataxia.defences.seasonelegend = true
    expect(pick()).toBe(nil)
    ataxia.defences.seasonelegend = nil
  end)

  -- The LAST charge: the game answers "All of the potential ..." in the place of "may be used N more times", and Matic's own draw
  -- line has no "You draw forth" (kb/raw/live/2026-12-21_splendour-cards-mantle.txt, 11:54:41). The real trigger 002.
  it("the draw of the last charge is an answer; the refusal is not", function()
    fresh()
    local TL = dofile("src_new/tests/trigger_lib.lua")
    local T = "src_new/triggers/levi_ataxia/for_levi/leviticus/legenddeck_cards/002_LDeck_Card_Out.lua"
    local savedLine, savedMatches = line, matches
    ldm.matchFullName = function(n) return n:match("^(%w+)") end
    local function fire(text)
      line, matches = text, TL.captures(TL.patterns(T), text)
      expect(matches ~= nil).toBe(true)
      dofile(T)
    end
    ataxiaBasher_ldeckBeforeDoor(4)
    fire("All of the potential for a card depicting Matic Ridley, The Salvation has been expended for the moment.")
    expect(ataxiaTemp.mnemLdeckPending).toBe(nil)
    expect(ldm.deck.Matic.charges).toBe(0)
    ataxiaTemp.mnemLdeckAt = {}
    fire("A card depicting Xylthus, the Outcast currently lacks the power to invoke its stored potential.")
    expect(ataxiaTemp.mnemLdeckAt.Xylthus).toBe(nil) -- 008 owns the refusal
    line, matches = savedLine, savedMatches
  end)
  send = realSend
end)

-- Restore shared state for whoever runs after us (files share one Lua state).
getEpoch = _epoch
target, secondTarget = nil, nil
ldm = nil

-- Put the real denizen-model setter back for every suite that loads after this file.
ataxiaBasher_dsSetAff = _realDsSetAff
ataxiaBasher_safeHpp = _realSafeHpp
