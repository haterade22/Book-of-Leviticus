-- Death replay 2026-12-15_115625 (the first of three deaths in ripple 52, Runewarden, v4.7.691; affixes Tenderised Flesh, Torrential, Famine; one robed
-- dwarf in each room). "You have slain yourself." at 11:56:25.826: under the permanent tenderskin of Tenderised Flesh every
-- salve that SSC applied cost 920 health ("The pain of your burned skin meeting salve makes your head spin."), burning was put
-- out after every tempest of flame, and the eighth salve (692 at 692 health) was the killing blow. The analysis:
-- kb/mechanics/mnemosyne-affixes.md, "Tenderised Flesh: every salve hurts"; the rule: mnemosyne/024_Tender_Salve.
-- Made with tools/death_replay.py (the window from 11:56:02, to the death), then edited: the denizens are the Char.Items rows of
-- the raw wade record (2026-12-15_105006_Runewarden), with our falcon (den=2 in the live rows); the burning gains and cures are
-- its `+aff`/`-aff` rows; the pain line goes before each of its `Health lost:` rows. How a scenario works: ../README.md.
return {
  id = "2026-12-15_115625", -- no death file: the self-kill line was no death to our triggers until this fix (the next file, 115859, is death 2)
  death = "11:56:25.826", -- "You have slain yourself." (the death file of death 2 holds it)
  start = "11:56:02.000",
  stop = "11:56:25.826",
  init = {
    class = "Runewarden", ripple = 52, maxhp = 16467, room = 67405,
    globals = { mnemRollHide = true },
    affixes = { "Tenderised Flesh", "Torrential", "Famine" },
    walk = "log", -- the explorer's route is the log's (the `walk` events); README.md, "The explorer's route"
    swarm = { enabled = true, threshold = 3 },
    basher = { battlerage = { Runewarden = { raze = "fragment" } } }, -- a saved setting the log does not carry
  },
  -- The harness's files and the curing rule's own: the priority writer (001, 002) and the rule (024), in the client's order.
  load = {
    "misc_scripts/038_Own_Items.lua",
    "misc_scripts/002_System_Class_Functions.lua",
    "ataxia/001_Default_Curing_Prios.lua",
    "ataxia/002_Prio_Management.lua",
    "ataxia/003_Queueing_Related.lua",
    "ataxia/008_Bash_Curing_Profile.lua",
    "basher/001_Bashing_Functions.lua",
    "basher/002_Class_Bashing.lua",
    "basher/003_Bash_Stats_Functions.lua",
    "basher/008_Denizen_State.lua",
    "genrunning/004_Autobashing_Functions.lua",
    "mnemosyne/005_Ripple_Map.lua",
    "mnemosyne/008_Explorer.lua",
    "mnemosyne/009_Swarm_Tactics.lua",
    "mnemosyne/017_Affix_Registry.lua",
    "mnemosyne/018_Magi_Kite.lua",
    "mnemosyne/024_Tender_Salve.lua",
  },
  -- 004 (the permanent-affliction reader) is not loaded by the harness. The record proves the affix: "Tenderised Flesh:
  -- You suffer permanent tenderskin and permanent sensitivity." (11:56:02.144), and "+aff tenderskin" since 11:55:46.236.
  stubs = {
    ataxia_permanentAff = function(a) if a == "tenderskin" or a == "sensitivity" then return "Tenderised Flesh" end end,
  },
  -- The rooms of this text before the window, in order (room, the way we moved in, its exits): the map the
  -- window starts with. The harness feeds them to the real map (005 MAP.onRoom, MAP.onExitsLine); 0 = not named.
  walked = {
    { 0, nil, { "down" } }, -- 11:55:57.086
    { 0, nil, { "down" } }, -- 11:55:59.887
  },
  -- The walked edges this text proves (room -> direction -> room):
  --   69024: southeast=69056
  --   69056: northwest=69024
  --   69087: north=69088
  --   69088: south=69087
  timeline = {
    { at = "11:56:02.000", pin = function()
        ataxia.settings.bashcuring = { enabled = true, installed = true, active = true, setname = "bash", restoreTo = "normal" }
      end, why = "the bash curing set since 10:50:06 (\"You will now cure using the bash set.\"), before the window" },
    { at = "11:56:02.157", vit = { hp = 16467 } },
    { at = "11:56:02.157", prompt = true },
    { at = "11:56:02.241", prompt = true },
    { at = "11:56:02.305", prompt = true },
    { at = "11:56:03.219", room = 67405, exits = { "down" } },
    { at = "11:56:03.220", prompt = true },
    { at = "11:56:06.523", explore = false },
    { at = "11:56:08.246", prompt = true },
    { at = "11:56:08.450", explore = true },
    { at = "11:56:08.602", prompt = true },
    { at = "11:56:08.680", prompt = true },
    { at = "11:56:08.682", prompt = true },
    { at = "11:56:08.696", prompt = true },
    { at = "11:56:08.698", prompt = true },
    { at = "11:56:08.950", walk = "d" }, -- the explorer: "room clear -> moving d"
    { at = "11:56:09.052", prompt = true },
    { at = "11:56:09.143", room = 69088, dir = "down", exits = { "south" } },
    { at = "11:56:09.144", target = { id = 569796, name = "a robed dwarf" } },
    { at = "11:56:09.144", den = { ["569796"] = "a robed dwarf", ["175675"] = "a razor-beaked falcon" } }, -- Char.Items 11:56:09.139 (the falcon is ours: den=2 in the live row)
    { at = "11:56:09.144", prompt = true },
    { at = "11:56:09.296", target = { id = 569796, hp = 95, name = "a robed dwarf" } },
    { at = "11:56:09.301", prompt = true },
    { at = "11:56:10.035", target = { id = 569796, hp = 93, name = "a robed dwarf" } },
    { at = "11:56:10.035", vit = { hp = 15618, bal = 0, eq = 1 } },
    { at = "11:56:10.035", aff = { burning = 1 } }, -- +aff burning (1) 11:56:10.033
    { at = "11:56:10.035", hit = { 849, "fire" } },
    { at = "11:56:10.036", prompt = true },
    { at = "11:56:10.040", vit = { hp = 14698, bal = 0, eq = 1 } },
    { at = "11:56:10.040", aff = { burning = 0 } }, -- -aff burning (1) 11:56:10.039: SSC applied mending
    { at = "11:56:10.041", line = "The pain of your burned skin meeting salve makes your head spin." },
    { at = "11:56:10.041", hit = { 920, "unblockable" } },
    { at = "11:56:10.041", prompt = true },
    { at = "11:56:11.669", target = { id = 569796, hp = 89, name = "a robed dwarf" } },
    { at = "11:56:11.669", vit = { hp = 15521, bal = 0, eq = 1 } },
    { at = "11:56:11.669", aff = { burning = 1 } },
    { at = "11:56:11.670", hit = { 946, "fire" } },
    { at = "11:56:11.670", prompt = true },
    { at = "11:56:11.891", vit = { hp = 14601, bal = 0, eq = 1 } },
    { at = "11:56:11.891", aff = { burning = 0 } },
    { at = "11:56:11.891", line = "The pain of your burned skin meeting salve makes your head spin." },
    { at = "11:56:11.891", hit = { 920, "unblockable" } },
    { at = "11:56:11.892", prompt = true },
    { at = "11:56:12.370", target = { id = 569796, hp = 77, name = "a robed dwarf" } },
    { at = "11:56:12.371", prompt = true },
    { at = "11:56:13.168", vit = { hp = 13858, bal = 0, eq = 1 } },
    { at = "11:56:13.168", aff = { burning = 1 } },
    { at = "11:56:13.170", hit = { 743, "fire" } },
    { at = "11:56:13.170", prompt = true },
    { at = "11:56:13.281", vit = { hp = 15566, bal = 0, eq = 1 } },
    { at = "11:56:13.281", aff = { burning = 0 } },
    { at = "11:56:13.281", line = "The pain of your burned skin meeting salve makes your head spin." },
    { at = "11:56:13.281", hit = { 920, "unblockable" } },
    { at = "11:56:13.281", prompt = true },
    { at = "11:56:14.416", target = { id = 569796, hp = 66, name = "a robed dwarf" } },
    { at = "11:56:14.416", prompt = true },
    { at = "11:56:14.671", vit = { hp = 11058, bal = 0, eq = 1 } },
    -- ours 11:56:14.671: swarm escape mode: ESCAPE MODE -- attacks held until we are out (panic tumble).
    -- ours 11:56:14.671: swarm panic: DYING FAST (67% hp) -- Roll Hide tumble s sheds all pursuers; healing to 95% before going back in.
    { at = "11:56:14.672", hit = { 4508, "unblockable" } },
    { at = "11:56:14.672", prompt = true },
    { at = "11:56:14.720", prompt = true },
    { at = "11:56:14.811", prompt = true },
    { at = "11:56:14.900", vit = { hp = 12210, bal = 0, eq = 1 } },
    { at = "11:56:14.902", prompt = true },
    { at = "11:56:15.167", prompt = true },
    { at = "11:56:15.170", prompt = true },
    { at = "11:56:15.175", prompt = true },
    { at = "11:56:15.178", line = "You begin to tumble agilely to the south." },
    { at = "11:56:15.178", prompt = true },
    { at = "11:56:15.246", room = 69087, dir = "south", exits = { "north", "southwest" } },
    { at = "11:56:15.246", den = { ["570069"] = "a robed dwarf", ["175675"] = "a razor-beaked falcon" } }, -- Char.Items 11:56:15.243
    { at = "11:56:15.247", prompt = true },
    { at = "11:56:15.250", target = { id = 570069, hp = 66 } },
    { at = "11:56:15.250", vit = { hp = 11438, bal = 0, eq = 1 } },
    { at = "11:56:15.250", aff = { burning = 1 } },
    { at = "11:56:15.251", hit = { 772, "fire" } },
    { at = "11:56:15.251", prompt = true },
    { at = "11:56:15.255", vit = { hp = 10518, bal = 0, eq = 1 } },
    { at = "11:56:15.255", aff = { burning = 0 } },
    { at = "11:56:15.255", line = "The pain of your burned skin meeting salve makes your head spin." },
    { at = "11:56:15.255", hit = { 920, "unblockable" } },
    { at = "11:56:15.255", prompt = true },
    { at = "11:56:15.309", vit = { hp = 11341, bal = 0, eq = 1 } },
    { at = "11:56:15.313", prompt = true },
    { at = "11:56:16.237", target = { id = 570069, hp = 100 } },
    { at = "11:56:16.238", prompt = true },
    { at = "11:56:16.732", vit = { hp = 10424, bal = 0, eq = 1 } },
    { at = "11:56:16.732", aff = { burning = 1 } },
    { at = "11:56:16.733", hit = { 917, "fire" } },
    { at = "11:56:16.733", prompt = true },
    { at = "11:56:16.844", vit = { hp = 9504, bal = 0, eq = 1 } },
    { at = "11:56:16.844", aff = { burning = 0 } },
    { at = "11:56:16.844", line = "The pain of your burned skin meeting salve makes your head spin." },
    { at = "11:56:16.844", hit = { 920, "unblockable" } },
    { at = "11:56:16.845", prompt = true },
    { at = "11:56:17.728", vit = { hp = 12330, bal = 0, eq = 1 } },
    { at = "11:56:17.728", prompt = true },
    -- ours 11:56:17.762: swarm fight here: company arrived mid-recovery (74%) -- no second retreat; killing it here.
    { at = "11:56:18.229", vit = { hp = 8386, bal = 0, eq = 1 } },
    { at = "11:56:18.230", hit = { 3944, "unblockable" } },
    { at = "11:56:18.231", prompt = true },
    { at = "11:56:19.287", prompt = true },
    { at = "11:56:19.767", vit = { hp = 6776, bal = 0, eq = 1 } },
    { at = "11:56:19.768", hit = { 738, "physical cutting" } },
    { at = "11:56:19.769", hit = { 872, "physical blunt" } },
    { at = "11:56:19.769", prompt = true },
    { at = "11:56:19.814", prompt = true },
    { at = "11:56:19.908", vit = { hp = 5856, bal = 0, eq = 1 } },
    { at = "11:56:19.908", line = "The pain of your burned skin meeting salve makes your head spin." },
    { at = "11:56:19.908", hit = { 920, "unblockable" } },
    { at = "11:56:19.909", prompt = true },
    -- ours 11:56:20.746: danger last stand: 35% and no way out: shield, attacks held until 70%
    -- ours 11:56:20.746: basher shield: the danger level says shield: the last stand: no way out (we already left one room -- what | sent cq all + queue addclear freestand touch shield + queue prepend eqbal stand
    { at = "11:56:20.748", prompt = true },
    { at = "11:56:20.857", vit = { hp = 7008, bal = 0, eq = 1 } },
    { at = "11:56:20.857", prompt = true },
    { at = "11:56:21.394", vit = { hp = 2249, bal = 0, eq = 1 } },
    { at = "11:56:21.395", hit = { 4759, "unblockable" } },
    { at = "11:56:21.396", prompt = true },
    { at = "11:56:21.407", vit = { hp = 4128, bal = 1, eq = 1 } },
    { at = "11:56:21.408", prompt = true },
    { at = "11:56:21.412", prompt = true },
    -- ours 11:56:22.143: swarm retreat anyway: LETHAL HIT -- one attack here took 4759 (1s ago) and we have 4128; leaving although we already left one room.
    -- ours 11:56:22.143: swarm escape mode: ESCAPE MODE -- attacks held until we are out (LOW HP (25%) -- retreating to recover).
    -- ours 11:56:22.143: swarm mountjump: LOW HP (25%) -- retreating to recover [NO VALIDATED ROUTE -- dying fast, taking the best exit: unexplored] -> sw.
    { at = "11:56:22.283", prompt = true },
    { at = "11:56:22.291", vit = { hp = 6557, bal = 1, eq = 0 } },
    { at = "11:56:22.291", prompt = true },
    { at = "11:56:22.862", prompt = true },
    { at = "11:56:24.365", vit = { hp = 2503, bal = 1, eq = 0 } },
    -- ours 11:56:24.365: danger last stand over: the shield is down; no new stand for 10 s
    { at = "11:56:24.366", hit = { 4054, "cold" } },
    { at = "11:56:24.366", prompt = true },
    { at = "11:56:24.455", vit = { hp = 1583, bal = 1, eq = 0 } },
    { at = "11:56:24.455", line = "The pain of your burned skin meeting salve makes your head spin." },
    { at = "11:56:24.455", hit = { 920, "unblockable" } },
    { at = "11:56:24.455", prompt = true },
    { at = "11:56:24.661", room = 69024, exits = { "northeast", "southeast", "southwest" } },
    { at = "11:56:24.661", den = { ["570044"] = "a robed dwarf", ["175675"] = "a razor-beaked falcon" } }, -- Char.Items 11:56:24.652
    { at = "11:56:24.661", prompt = true },
    { at = "11:56:24.796", target = { id = 570044, hp = 100 } },
    { at = "11:56:24.796", vit = { hp = 671, bal = 1, eq = 0 } },
    { at = "11:56:24.796", aff = { burning = 1 } },
    { at = "11:56:24.797", hit = { 912, "fire" } },
    { at = "11:56:24.798", prompt = true },
    -- ours 11:56:25.168: swarm retreat anyway: LETHAL HIT -- one attack here took 912 (0s ago) and we have 671; leaving although we already left one room.
    -- ours 11:56:25.168: swarm escape mode: ESCAPE MODE -- attacks held until we are out (panic tumble).
    -- ours 11:56:25.168: swarm panic: PANIC (4% hp) -- Roll Hide tumble se sheds all pursuers; healing to 95% before going back in.
    { at = "11:56:25.299", prompt = true },
    { at = "11:56:25.546", vit = { hp = 1494, bal = 0, eq = 1 } },
    { at = "11:56:25.547", line = "You begin to tumble agilely to the southeast." },
    { at = "11:56:25.547", prompt = true },
    { at = "11:56:25.715", room = 69056, dir = "southeast", exits = { "northwest" } },
    { at = "11:56:25.715", den = { ["569780"] = "a robed dwarf", ["175675"] = "a razor-beaked falcon" } }, -- Char.Items 11:56:25.712
    { at = "11:56:25.716", prompt = true },
    { at = "11:56:25.719", target = { id = 569780, hp = 100 } },
    { at = "11:56:25.719", vit = { hp = 692, bal = 0, eq = 1 } },
    { at = "11:56:25.719", aff = { burning = 1 } }, -- +aff burning (1): the last tempest, 692 health left
    { at = "11:56:25.720", hit = { 802, "fire" } },
    { at = "11:56:25.720", prompt = true },
    { at = "11:56:25.825", room = 67405, exits = { "down" } },
    { at = "11:56:25.825", vit = { hp = 15657, bal = 0, eq = 1 } },
    { at = "11:56:25.825", line = "The pain of your burned skin meeting salve makes your head spin." },
    { at = "11:56:25.825", hit = { 692, "unblockable" } },
  },
  properties = {
    -- ANCHOR (passes on every branch): the panic, the Roll Hide tumble south queued out of 69088. Live it went out on the
    -- vitals of 11:56:14.671; the replay sends it on the next packet (11:56:14.720, after the whistle's 4508 row), so the
    -- window holds both.
    { name = "anchor: DYING FAST queues the Roll Hide tumble south out of 69088", anchor = true, at = "11:56:14.800",
      check = function(rec, ctx)
        local H = ctx.H
        for _, m in ipairs(H.moves(rec, "11:56:14.600", "11:56:14.800")) do
          if m.body == "stand/tumble s" and ctx.MAP.current == 69088 then
            return true, H.stamp(m.t) .. " queued \"" .. m.body .. "\""
          end
        end
        return false, "no tumble south queued: state " .. tostring(ctx.S.state) .. ", room " .. tostring(ctx.MAP.current)
      end },
    -- The first moment another choice was open: the ripple's first prompt, 8 s before the first tempest of flame.
    { name = "permanent tenderskin: every level of burning is parked on the bash set before the first tempest", at = "11:56:10.030",
      check = function(rec, ctx)
        local H = ctx.H
        for _, x in ipairs(H.between(rec, "11:56:02.000", "11:56:10.030")) do
          if x.cmd == "curing priority burning 26 burning2 26 burning3 26 burning4 26 burning5 26" then
            return true, H.stamp(x.t) .. " parked burning: " .. x.cmd
          end
        end
        return false, "burning was not parked before the first tempest: SSC puts it out with a salve that costs 920",
          H.describe(H.rows(rec, "11:56:02.000", "11:56:10.030", "curing"), "why")
      end },
    -- The killing blow: 692 health, burning up, the salve's pain 921. Nothing may let burning be cured, and the rule says why.
    { name = "at 692 health nothing lets SSC cure burning: the salve would kill us", at = "11:56:25.800",
      check = function(rec, ctx)
        local H = ctx.H
        for _, x in ipairs(H.between(rec, "11:56:02.000", "11:56:25.800")) do
          if x.cmd:find("curing priority burning 9", 1, true) then
            return false, H.stamp(x.t) .. " burning was given back to SSC: " .. x.cmd
          end
        end
        local T = ctx.M.tender
        if not T then return false, "no tender-salve rule (mnemosyne/024_Tender_Salve) is loaded" end
        local park, why = T.decide(T.facts())
        return park == true and why:find("would kill us", 1, true) ~= nil, tostring(why)
      end },
  },
}
