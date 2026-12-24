-- Death replay 2026-12-15_120943 (the third of three deaths in ripple 52, our last life; Runewarden, v4.7.691; Tenderised Flesh,
-- Torrential, Famine). We waited by hand in the dead end 69088; a robed dwarf walked in from the south (12:09:38.083). Frost
-- 3,235 at 39.004, SSC put insulation back with caloric (914), the whistle 3,840 at 40.515; DYING FAST at 70% queued the Roll
-- Hide tumble s (12:09:41.491), the only door, into 69087 with two robed dwarves: frost 3,822 and whistle 4,215 at 41.690
-- (3,443 left), SSC put insulation back again (914, 3,674 left after a potash), and the whistle of 43.465 took exactly 3,674.
-- Insulation stays kept up (review M5: which is cheaper during an escape is not in the data; live check 213).
-- Made with tools/death_replay.py, then edited: the denizen lists and the pain lines come from the raw wade record
-- (2026-12-15_105006_Runewarden). How a scenario works: ../README.md.
return {
  id = "2026-12-15_120943",
  death = "12:09:43.466", -- slain by a robed dwarf, Runewarden, v4.7.691
  start = "12:09:37.000",
  stop = "12:09:43.500",
  init = {
    class = "Runewarden", ripple = 52, maxhp = 16371, room = 69088,
    indoors = true, -- the title of that room says so
    globals = { mnemRollHide = true },
    explore = false, -- the last "[explore] on/off" line before the window
    walk = "log", -- the explorer's route is the log's (the `walk` events); README.md, "The explorer's route"
    swarm = { enabled = true, threshold = 3 },
    affixes = { "Tenderised Flesh", "Torrential", "Famine" },
    basher = { battlerage = { Runewarden = { raze = "fragment" } } }, -- a saved setting the log does not carry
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
    { 69088, nil, { "south" } }, -- 11:58:43.829
    { 0, nil, { "north", "southwest" } }, -- 11:58:47.291
    { 69024, nil, { "northeast", "southeast", "southwest" } }, -- 11:58:48.569
    { 69056, "southeast", { "northwest" } }, -- 11:58:49.691
    { 69024, nil, { "northeast", "southeast", "southwest" } }, -- 11:58:57.374
    { 67405, nil, { "down" } }, -- 11:58:59.533
    { 0, nil, { "south" } }, -- 12:08:32.001
    { 69088, nil, { "south" } }, -- 12:08:35.226
  },
  -- The walked edges this text proves (room -> direction -> room):
  --   69024: southeast=69056
  --   69056: northwest=69024
  --   69087: north=69088
  --   69088: south=69087
  timeline = {
    { at = "12:09:37.000", pin = function()
        ataxia.settings.bashcuring = { enabled = true, installed = true, active = true, setname = "bash", restoreTo = "normal" }
      end, why = "the bash curing set since 10:50:06 (\"You will now cure using the bash set.\"), before the window" },
    { at = "12:09:38.083", vit = { hp = 16371, bal = 1, eq = 1 } },
    { at = "12:09:38.084", target = { id = 569800, name = "a robed dwarf" } },
    { at = "12:09:38.084", prompt = true },
    { at = "12:09:38.241", target = { id = 569800, hp = 96, name = "a robed dwarf" } },
    { at = "12:09:38.241", prompt = true },
    { at = "12:09:38.473", target = { id = 569800, hp = 87, name = "a robed dwarf" } },
    { at = "12:09:38.479", prompt = true },
    { at = "12:09:39.005", vit = { hp = 13136, bal = 0, eq = 1 } },
    { at = "12:09:39.006", hit = { 3235, "cold" } },
    { at = "12:09:39.006", prompt = true },
    { at = "12:09:39.052", vit = { hp = 15320, bal = 0, eq = 1 } },
    { at = "12:09:39.052", line = "The pain of your burned skin meeting salve makes your head spin." },
    { at = "12:09:39.052", hit = { 914, "unblockable" } },
    { at = "12:09:39.054", prompt = true },
    { at = "12:09:39.120", prompt = true },
    { at = "12:09:39.499", target = { id = 569800, hp = 85, name = "a robed dwarf" } },
    { at = "12:09:39.500", prompt = true },
    { at = "12:09:39.818", prompt = true },
    { at = "12:09:39.868", prompt = true },
    { at = "12:09:40.506", target = { id = 569800, hp = 84, name = "a robed dwarf" } },
    { at = "12:09:40.512", prompt = true },
    { at = "12:09:40.515", vit = { hp = 11480, bal = 0, eq = 1 } },
    { at = "12:09:40.516", hit = { 3840, "unblockable" } },
    { at = "12:09:40.516", prompt = true },
    { at = "12:09:40.568", prompt = true },
    -- ours 12:09:41.490: basher hold: the danger level says wait: the panic tumble owns the moment (dying fast: the shed goes fi | sent cq all + setalias lvmove stand/tumble s + queue addclear free lvmove
    -- ours 12:09:41.491: swarm escape mode: ESCAPE MODE -- attacks held until we are out (panic tumble).
    -- ours 12:09:41.492: swarm panic: DYING FAST (70% hp) -- Roll Hide tumble s sheds all pursuers; healing to 95% before going back in.
    -- ours 12:09:41.492: danger panic first: 70%: dying fast: the shed goes first -- no last stand and no attack
    { at = "12:09:41.497", target = { id = 569800, hp = 83, name = "a robed dwarf" } },
    { at = "12:09:41.497", prompt = true },
    { at = "12:09:41.638", prompt = true },
    { at = "12:09:41.641", line = "You begin to tumble agilely to the south." },
    { at = "12:09:41.641", prompt = true },
    { at = "12:09:41.644", den = { ["570060"] = "a robed dwarf", ["569868"] = "a robed dwarf" } }, -- Char.Items
    { at = "12:09:41.646", room = 69087, indoors = true, dir = "south", exits = { "north", "southwest" } },
    { at = "12:09:41.647", target = { id = 570060, name = "a robed dwarf" } },
    { at = "12:09:41.647", prompt = true },
    { at = "12:09:41.690", target = { id = 570060, hp = 83, name = "a robed dwarf" } },
    { at = "12:09:41.690", vit = { hp = 3443, bal = 0, eq = 1 } },
    { at = "12:09:41.690", hit = { 3822, "cold" } },
    { at = "12:09:41.691", hit = { 4215, "unblockable" } },
    { at = "12:09:41.691", prompt = true },
    { at = "12:09:41.824", target = { id = 570060, hp = 100, name = "a robed dwarf" } },
    { at = "12:09:41.824", prompt = true },
    { at = "12:09:41.827", vit = { hp = 3674, bal = 0, eq = 1 } },
    { at = "12:09:41.828", line = "The pain of your burned skin meeting salve makes your head spin." },
    { at = "12:09:41.828", hit = { 914, "unblockable" } },
    { at = "12:09:41.828", prompt = true },
    { at = "12:09:42.074", prompt = true },
    { at = "12:09:43.456", den = { ["570060"] = "a robed dwarf", ["569868"] = "a robed dwarf" } }, -- Char.Items
    { at = "12:09:43.457", den = { ["570060"] = "a robed dwarf", ["569868"] = "a robed dwarf" } }, -- Char.Items
    { at = "12:09:43.465", hit = { 3674, "unblockable" } },
    -- ours 12:09:43.687: swarm note: a new ripple (0): the one retreat is ours again (the explorer is off)
  },
  properties = {
    -- ANCHOR (passes on every branch): the panic, the tumble s out of 69088 at the live time.
    { name = "anchor: DYING FAST queues the Roll Hide tumble s out of 69088", anchor = true, at = "12:09:41.600",
      check = function(rec, ctx)
        local H = ctx.H
        for _, m in ipairs(H.moves(rec, "12:09:41.400", "12:09:41.600")) do
          if m.body == "stand/tumble s" then return true, H.stamp(m.t) .. " queued \"" .. m.body .. "\"" end
        end
        return false, "no tumble s queued: state " .. tostring(ctx.S.state) .. ", room " .. tostring(ctx.MAP.current)
      end },
    -- The ripple's affix holds: burning is parked on the first prompt of the window (12:09:38.083, as the dwarf walks in).
    { name = "permanent tenderskin: burning is parked on the first prompt", at = "12:09:38.300",
      check = function(rec, ctx)
        local H = ctx.H
        for _, x in ipairs(H.between(rec, "12:09:37.000", "12:09:38.300")) do
          if x.cmd == "curing priority burning 26 burning2 26 burning3 26 burning4 26 burning5 26" then
            return true, H.stamp(x.t) .. " parked burning"
          end
        end
        return false, "burning was not parked"
      end },
  },
}
