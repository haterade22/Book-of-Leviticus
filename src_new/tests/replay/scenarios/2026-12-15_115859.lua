-- Death replay 2026-12-15_115859 (the second of three deaths in ripple 52, Runewarden, v4.7.691; Tenderised Flesh, Torrential,
-- Famine). Walked by hand into 69024, where four robed dwarves stood (the three of the first death and one more): the panic
-- tumble se went at 11:58:49.687 and landed in the empty dead end 69056, which healed us to 100%. A `queue addclear free nw`
-- sent three times (11:58:54.320, 55.631, 57.208; no decision row of ours) ran when the 7.8 s tumble balance came back,
-- 11:58:57.372, into the same four. Dead 1.98 s later. Four salves cost 914 each before the death (legs, caloric for
-- insulation, the body for burning, caloric for shivering). The tender-salve rule (mnemosyne/024_Tender_Salve) parks burning; the rest of
-- this death (the walk back, the panic cooldown) is not that rule's. Made with tools/death_replay.py, then edited: the denizen lists, the burning and shivering rows and the pain
-- lines come from the raw wade record (2026-12-15_105006_Runewarden). How a scenario works: ../README.md.
return {
  id = "2026-12-15_115859",
  death = "11:58:59.349", -- slain by a robed dwarf, Runewarden, v4.7.691
  start = "11:58:43.000",
  stop = "11:58:59.400",
  init = {
    class = "Runewarden", ripple = 52, maxhp = 16371, room = 67405,
    globals = { mnemRollHide = true },
    explore = false, -- the last "[explore] on/off" line before the window
    walk = "log", -- the explorer's route is the log's (the `walk` events); README.md, "The explorer's route"
    swarm = { enabled = true, threshold = 3 },
    affixes = { "Tenderised Flesh", "Torrential", "Famine" },
    basher = { battlerage = { Runewarden = { raze = "fragment" } }, -- a saved setting the log does not carry
               -- Our own creatures, a saved setting the log does not carry: the live save holds "falcon" and "phantom grizzly
               -- bear" (ataxiaBasher.ownDenizens, read through the Mudlet MCP on 2026-12-17, v4.7.725), and live the recovery
               -- in 69056 ended "recovered (95%, aff-free)" at 11:58:53.555, so they were no company there. Without it the
               -- replay fought them as company and never ended the recovery.
               ownDenizens = { "falcon", "phantom grizzly bear" } },
  },
  -- The rooms of this text before the window, in order (room, the way we moved in, its exits): the map the
  -- window starts with. The harness feeds them to the real map (005 MAP.onRoom, MAP.onExitsLine); 0 = not named.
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
  -- 004 (the permanent-affliction reader) is not loaded by the harness. The record proves the affix ("Tenderised Flesh: You
  -- suffer permanent tenderskin and permanent sensitivity.", 11:56:02.144) and "+aff tenderskin" after each rebirth.
  stubs = {
    ataxia_permanentAff = function(a) if a == "tenderskin" or a == "sensitivity" then return "Tenderised Flesh" end end,
  },
  walked = {
    { 0, nil, { "down" } }, -- 11:56:03.220
    { 69088, nil, { "south" } }, -- 11:56:09.144
    { 69087, "south", { "north", "southwest" } }, -- 11:56:15.247
    { 69024, nil, { "northeast", "southeast", "southwest" } }, -- 11:56:24.661
    { 69056, "southeast", { "northwest" } }, -- 11:56:25.716
    { 67405, nil, { "down" } }, -- 11:56:25.827
  },
  -- The walked edges this text proves (room -> direction -> room):
  --   69024: southeast=69056
  --   69056: northwest=69024
  --   69087: north=69088
  --   69088: south=69087
  timeline = {
    { at = "11:58:43.000", pin = function()
        ataxia.settings.bashcuring = { enabled = true, installed = true, active = true, setname = "bash", restoreTo = "normal" }
      end, why = "the bash curing set since 10:50:06 (\"You will now cure using the bash set.\"), before the window" },
    { at = "11:58:43.284", vit = { hp = 16369 } },
    { at = "11:58:43.285", prompt = true },
    { at = "11:58:43.825", den = { ["569796"] = "a robed dwarf" } }, -- Char.Items
    { at = "11:58:43.829", room = 69088, indoors = true, exits = { "south" } },
    { at = "11:58:43.829", target = { id = 569796, name = "a robed dwarf" } },
    { at = "11:58:43.829", prompt = true },
    -- 11:58:43.977 slain: a robed dwarf (remove its id from the next `den`)
    -- ours 11:58:43.977: swarm note: room 69088: the denizen we left there (569796) is slain -- the room ranks as cleared again
    { at = "11:58:44.133", prompt = true },
    { at = "11:58:44.271", prompt = true },
    { at = "11:58:45.889", room = 69088, indoors = true, exits = { "south" } }, -- a look: no move line since the last room
    { at = "11:58:45.890", prompt = true },
    { at = "11:58:46.256", prompt = true },
    { at = "11:58:47.291", room = 69087, indoors = true, exits = { "north", "southwest" } },
    { at = "11:58:47.292", prompt = true },
    { at = "11:58:48.562", den = { ["570044"] = "a robed dwarf", ["569868"] = "a robed dwarf", ["569780"] = "a robed dwarf", ["570069"] = "a robed dwarf" } }, -- Char.Items
    { at = "11:58:48.569", room = 69024, indoors = true, exits = { "northeast", "southeast", "southwest" } },
    { at = "11:58:48.569", prompt = true },
    { at = "11:58:48.625", aff = { burning = 1 } }, -- +aff burning (1)
    { at = "11:58:48.626", vit = { hp = 10211, bal = 1, eq = 1 } },
    { at = "11:58:48.627", hit = { 3822, "cold" } },
    { at = "11:58:48.629", hit = { 643, "physical cutting" } },
    { at = "11:58:48.630", hit = { 802, "physical blunt" } },
    { at = "11:58:48.631", hit = { 891, "fire" } },
    { at = "11:58:48.632", prompt = true },
    { at = "11:58:48.685", line = "The pain of your burned skin meeting salve makes your head spin." },
    { at = "11:58:48.685", hit = { 914, "unblockable" } },
    { at = "11:58:48.692", target = { id = 569868, hp = 100 } },
    { at = "11:58:48.692", vit = { hp = 13435, bal = 1, eq = 1 } },
    { at = "11:58:48.692", prompt = true },
    { at = "11:58:48.739", prompt = true },
    -- ours 11:58:49.553: swarm escape mode: ESCAPE MODE -- attacks held until we are out (panic tumble).
    -- ours 11:58:49.553: basher hold: the danger level says wait: the panic tumble owns the moment (dying fast: the shed goes fi | sent cq all + setalias lvmove stand/tumble se + queue addclear free lvmove
    -- ours 11:58:49.554: swarm panic: DYING FAST (82% hp) -- Roll Hide tumble se sheds all pursuers; healing to 95% before going back in.
    -- ours 11:58:49.554: danger panic first: 82%: dying fast: the shed goes first -- no last stand and no attack
    { at = "11:58:49.683", prompt = true },
    { at = "11:58:49.687", line = "You begin to tumble agilely to the southeast." },
    { at = "11:58:49.687", prompt = true },
    { at = "11:58:49.690", room = 69056, indoors = true, dir = "southeast", exits = { "northwest" } },
    { at = "11:58:49.690", den = { ["175675"] = "a razor-beaked falcon", ["494261"] = "a phantom grizzly bear" } }, -- Char.Items
    { at = "11:58:49.690", aff = { burning = 0 } }, -- -aff burning (1)
    { at = "11:58:49.707", prompt = true },
    { at = "11:58:49.712", vit = { hp = 12521, bal = 1, eq = 1 } },
    { at = "11:58:49.712", line = "The pain of your burned skin meeting salve makes your head spin." },
    { at = "11:58:49.712", hit = { 914, "unblockable" } },
    { at = "11:58:49.712", prompt = true },
    { at = "11:58:53.065", vit = { hp = 15593, bal = 0, eq = 1 } },
    { at = "11:58:53.065", prompt = true },
    { at = "11:58:53.149", den = { ["175675"] = "a razor-beaked falcon", ["494261"] = "a phantom grizzly bear" } }, -- Char.Items
    { at = "11:58:53.151", room = 69056, indoors = true, exits = { "northwest" } }, -- a look: no move line since the last room
    { at = "11:58:53.151", prompt = true },
    -- ours 11:58:53.555: swarm recover end: recovered (95%, aff-free) -- the attacks are free again; the explorer is off, so you move by hand.
    { at = "11:58:54.558", prompt = true },
    { at = "11:58:56.310", vit = { hp = 16371, bal = 0, eq = 1 } },
    { at = "11:58:56.311", prompt = true },
    { at = "11:58:56.555", den = { ["175675"] = "a razor-beaked falcon", ["494261"] = "a phantom grizzly bear" } }, -- Char.Items
    { at = "11:58:56.556", room = 69056, indoors = true, exits = { "northwest" } }, -- a look: no move line since the last room
    { at = "11:58:56.558", prompt = true },
    { at = "11:58:57.366", prompt = true },
    { at = "11:58:57.368", den = { ["570044"] = "a robed dwarf", ["569868"] = "a robed dwarf", ["569780"] = "a robed dwarf", ["570069"] = "a robed dwarf" } }, -- Char.Items
    { at = "11:58:57.372", room = 69024, indoors = true, exits = { "northeast", "southeast", "southwest" } },
    { at = "11:58:57.374", prompt = true },
    { at = "11:58:57.423", aff = { burning = 1 } }, -- +aff burning (1)
    { at = "11:58:57.423", aff = { shivering = 1 } }, -- +aff shivering
    { at = "11:58:57.424", vit = { hp = 7979, bal = 1, eq = 1 } },
    { at = "11:58:57.424", hit = { 3324, "cold" } },
    { at = "11:58:57.425", hit = { 955, "fire" } },
    { at = "11:58:57.426", hit = { 3146, "cold" } },
    { at = "11:58:57.426", hit = { 967, "fire" } },
    { at = "11:58:57.427", prompt = true },
    { at = "11:58:57.535", vit = { hp = 7930, bal = 1, eq = 1 } },
    { at = "11:58:57.535", hit = { 49, "fire" } },
    { at = "11:58:57.535", prompt = true },
    { at = "11:58:57.619", aff = { burning = 0 } }, -- -aff burning (1)
    { at = "11:58:57.620", vit = { hp = 8161, bal = 1, eq = 1 } },
    { at = "11:58:57.620", line = "The pain of your burned skin meeting salve makes your head spin." },
    { at = "11:58:57.620", hit = { 914, "unblockable" } },
    { at = "11:58:57.621", prompt = true },
    { at = "11:58:57.734", vit = { hp = 11075, bal = 1, eq = 1 } },
    { at = "11:58:57.734", prompt = true },
    { at = "11:58:58.216", prompt = true },
    { at = "11:58:58.268", prompt = true },
    { at = "11:58:58.530", aff = { shivering = 0 } }, -- -aff shivering
    { at = "11:58:58.532", vit = { hp = 10161, bal = 1, eq = 1 } },
    { at = "11:58:58.533", line = "The pain of your burned skin meeting salve makes your head spin." },
    { at = "11:58:58.533", hit = { 914, "unblockable" } },
    { at = "11:58:58.533", prompt = true },
    { at = "11:58:58.581", prompt = true },
    { at = "11:58:58.887", vit = { hp = 2339, bal = 1, eq = 1 } },
    { at = "11:58:58.887", hit = { 789, "physical cutting" } },
    { at = "11:58:58.888", hit = { 846, "physical blunt" } },
    { at = "11:58:58.889", hit = { 3923, "unblockable" } },
    { at = "11:58:58.890", hit = { 723, "physical cutting" } },
    { at = "11:58:58.891", hit = { 690, "physical cutting" } },
    { at = "11:58:58.892", hit = { 851, "physical blunt" } },
    { at = "11:58:58.892", prompt = true },
    { at = "11:58:59.028", prompt = true },
    { at = "11:58:59.030", prompt = true },
    { at = "11:58:59.032", prompt = true },
    { at = "11:58:59.075", prompt = true },
    { at = "11:58:59.166", prompt = true },
    { at = "11:58:59.347", den = { ["570044"] = "a robed dwarf", ["569868"] = "a robed dwarf", ["569780"] = "a robed dwarf", ["570069"] = "a robed dwarf" } }, -- Char.Items
    { at = "11:58:59.347", den = { ["570044"] = "a robed dwarf", ["569868"] = "a robed dwarf", ["569780"] = "a robed dwarf", ["570069"] = "a robed dwarf" } }, -- Char.Items
    { at = "11:58:59.349", hit = { 2339, "unblockable" } },
  },
  properties = {
    -- ANCHOR (passes on every branch): the panic out of the four, the Roll Hide tumble se. Live it went out at 11:58:49.553 on a
    -- gmcp event with no game line; the timeline has no event there, so the replay sends it on the next one (49.683).
    { name = "anchor: DYING FAST queues the Roll Hide tumble se out of 69024", anchor = true, at = "11:58:49.686",
      check = function(rec, ctx)
        local H = ctx.H
        for _, m in ipairs(H.moves(rec, "11:58:49.500", "11:58:49.686")) do
          if m.body == "stand/tumble se" then return true, H.stamp(m.t) .. " queued \"" .. m.body .. "\"" end
        end
        return false, "no tumble se queued: state " .. tostring(ctx.S.state) .. ", room " .. tostring(ctx.MAP.current)
      end },
    -- WHERE IT WAS LOST (the death file): back in 69024, the room the panic of 49.687 fled, the panic was refused by its own
    -- 10 s cooldown ("the last panic was 7.8s ago (cooldown 10s)" at 57.374, again at 9.3 s). The cooldown is there to stop a
    -- tumble every 10 s while we heal elsewhere; back in the fled room it protects nothing. The fix (009 S._backInPanicRoom,
    -- 2026-12-17): no cooldown in the room the last panic fled, once we stood elsewhere, for the panic floor or a rate alarm
    -- with a hit taken in this visit. FAITHFULNESS: live the alarm already read DYING FAST at 57.374 (100%, the old visit's
    -- memory); the replay's alarm first reads it at 57.734 (67%, after the 8,392 volley of 57.424), and before the fix it is
    -- refused there by the cooldown ("8.1s ago (cooldown 10s)"). The fix tumbles on the first alarm after a hit of this visit,
    -- so on that same 57.734 prompt; at 57.374 (memory only, no hit yet) it would still hold, by design (the hit and run risk
    -- of the death file). Judged over the stand in 69024 up to the prompt before the 14% round (58.887).
    { name = "back in the room the last panic fled, the panic is not refused by its cooldown: the tumble se goes",
      at = "11:58:58.886",
      check = function(rec, ctx)
        local H = ctx.H
        local held = H.rows(rec, "11:58:57.366", "11:58:58.886", nil, "cooldown")
        for _, m in ipairs(H.moves(rec, "11:58:57.366", "11:58:58.886")) do
          if m.body == "stand/tumble se" then
            if held[1] and held[1].t < m.t then return false, "refused first: " .. held[1].why end
            return true, H.stamp(m.t) .. " queued \"" .. m.body .. "\""
          end
        end
        if held[1] then return false, "refused: " .. held[1].why end
        return false, "no tumble se queued and no cooldown row: state " .. tostring(ctx.S.state) .. ", room "
          .. tostring(ctx.MAP.current)
      end },
    { name = "permanent tenderskin: burning is parked before the first tempest (11:58:48.625)", at = "11:58:48.620",
      check = function(rec, ctx)
        local H = ctx.H
        for _, x in ipairs(H.between(rec, "11:58:43.000", "11:58:48.620")) do
          if x.cmd == "curing priority burning 26 burning2 26 burning3 26 burning4 26 burning5 26" then
            return true, H.stamp(x.t) .. " parked burning"
          end
        end
        return false, "burning was not parked before the first tempest"
      end },
  },
}
