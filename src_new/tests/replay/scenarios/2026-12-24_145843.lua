-- Death replay 2026-12-24_145843 (ripple 55; Serpent, v4.7.847): two elite Quisalis assassins and a HaHaHa lancer in 56567. The live code had spent its three
-- hit and run cycles, stood and attacked; the first way out went out 5.6 s before the death and ran 2.8 s before it (the lancer impaled us for 4.6 s).
-- Next door poison relapses killed us while recklessness hid our health: every reading said 100%, and no sip and no potash went.
-- The replay starts with fresh budgets, so its first property says what v4.7.849 does at the door, not that the spent budget is given back.
-- From the raw wade record (tools/death_replay.py 2026-12-24_145843 --raw --from <start>), then edited. How a scenario works: ../README.md.
return {
  id = "2026-12-24_145843",
  death = "14:58:43.398", -- slain by an elite Quisalis assassin, Serpent, v4.7.847
  start = "14:58:32.700",
  stop = "14:58:43.398",
  init = {
    class = "Serpent", ripple = 55, maxhp = 30765, maxmp = 13775, room = 64787,
    run = { lives = 3, boss = "Ironbeard, the Magnanimous" },
    affixes = { "Apathetic", "Deathmarked", "Venomous" },
    boons = { "Toxicologist", "Death's Demise", "Battle-Scarred", "Obligate Carnivore", "Crimson Scales", "Conqueror", "Diagnostician", "Sure-Footed", "Adroit", "The Human Spirit", "Oxygenated", "Acrobat", "Hammer and Anvil", "Legacy of Estach", "Training Arc", "Savant", "Lithe", "Brute Force", "Indomitable", "Social Anxiety", "Serpentine", "Escape Artist", "Plasmatic", "Resourceful", "Bloodscent", "Deerstalker", "Fire Mastery", "Legacy of the Scrula", "Abundance", "Cataclysm", "Mana Reserves", "Strength of Lessers", "Coarse Flesh", "Iron Throat", "Inevitable End", "Roll Hide", "Dulled Senses", "Resilience of Lessers", "Azure Scales", "Expansive Mind", "Searing Light", "Crystal Blue Protection", "Serpent's Maw", "Passionate", "Truther", "Ogre's Strike", "Ashaxei's Mirror", "Miracle", "Worldreaver", "Fae-Lapse", "Forgeweaver", "Flameheart", "Flame Soul", "Cleave", "Mana Powered", "Ceylon's Resolve", "Argent Scales", "Hawk Eyes", "Violent Impulse", "Physical Mastery", "Font of Life", "Lucid Mind" },
    basher = { ownDenizens = { "falcon", "phantom grizzly bear" } },
    explore = true, walk = "log",
    swarm = { enabled = true, threshold = 3 },
  },
  walked = {
    { 69948, nil, {} }, -- 14:43:58.510
    { 64642, "down", { "northeast" } }, -- 14:46:52.235
    { 65030, "northeast", { "northeast", "southeast", "southwest" } }, -- 14:47:08.319
    { 66204, "northeast", { "north", "southwest" } }, -- 14:47:10.659
    { 65030, "southwest", { "northeast", "southeast", "southwest" } }, -- 14:47:13.985
    { 64642, "southwest", { "northeast" } }, -- 14:47:15.052
    { 65030, "northeast", { "northeast", "southeast", "southwest" } }, -- 14:49:31.283
    { 66204, "northeast", { "north", "southwest" } }, -- 14:49:48.156
    { 66450, "north", { "south" } }, -- 14:49:52.505
    { 66204, "south", { "north", "southwest" } }, -- 14:49:52.800
    { 65030, "southwest", { "northeast", "southeast", "southwest" } }, -- 14:49:53.105
    { 65999, "southeast", { "northwest", "west" } }, -- 14:49:53.758
    { 64895, "west", { "east", "northeast" } }, -- 14:49:54.327
    { 65999, "east", { "northwest", "west" } }, -- 14:50:01.468
    { 64895, "west", { "east", "northeast" } }, -- 14:50:31.791
    { 66098, "northeast", { "northwest", "southwest" } }, -- 14:50:36.086
    { 65843, "northwest", { "north", "southeast" } }, -- 14:50:39.487
    { 65997, "north", { "south", "west" } }, -- 14:50:40.081
    { 65843, "south", { "north", "southeast" } }, -- 14:50:46.358
    { 66098, "southeast", { "northwest", "southwest" } }, -- 14:52:05.820
    { 65843, "northwest", { "north", "southeast" } }, -- 14:52:41.206
    { 65997, "north", { "south", "west" } }, -- 14:52:49.717
    { 64889, "west", { "east", "southwest", "west" } }, -- 14:52:55.556
    { 65997, "east", { "south", "west" } }, -- 14:53:01.250
    { 64889, "west", { "east", "southwest", "west" } }, -- 14:54:53.617
    { 61923, "west", { "east" } }, -- 14:55:03.692
    { 64889, "east", { "east", "southwest", "west" } }, -- 14:55:04.013
    { 65997, "east", { "south", "west" } }, -- 14:55:04.357
    { 65843, "south", { "north", "southeast" } }, -- 14:55:04.655
    { 66098, "southeast", { "northwest", "southwest" } }, -- 14:55:05.021
    { 64895, "southwest", { "east", "northeast" } }, -- 14:55:05.402
    { 65999, "east", { "northwest", "west" } }, -- 14:55:05.700
    { 65030, "northwest", { "northeast", "southeast", "southwest" } }, -- 14:55:06.005
    { 65999, "southeast", { "northwest", "west" } }, -- 14:55:08.252
    { 64895, "west", { "east", "northeast" } }, -- 14:55:08.581
    { 66098, "northeast", { "northwest", "southwest" } }, -- 14:55:08.874
    { 65843, "northwest", { "north", "southeast" } }, -- 14:55:09.186
    { 65997, "north", { "south", "west" } }, -- 14:55:09.496
    { 64889, "west", { "east", "southwest", "west" } }, -- 14:55:09.804
    { 56927, "southwest", { "northeast", "southeast" } }, -- 14:55:10.407
    { 64786, "southeast", { "north", "northwest" } }, -- 14:55:18.489
    { 64787, "north", { "south", "southwest" } }, -- 14:55:19.099
    { 56567, "southwest", { "northeast", "south" } }, -- 14:55:19.615
    { 64787, "northeast", { "south", "southwest" } }, -- 14:55:20.923
  },
  timeline = {
    { at = "14:58:32.700", vit = { hp = 29765, mp = 12687, bal = 1, eq = 1 }, items = { op = "List", list = {} }, aff = { insomnia = true, ["unknown(16)"] = true }, def = { ["(head)"] = true, astronomy = true, avoid = true, blindness = true, bloodshield = true, boartattoo = true, cloak = true, coldresist = true, deathsight = true, density = true, electricresist = true, fangbarrier = true, fireresist = true, ghost = true, groundwatch = true, insomnia = true, insulation = true, kola = true, levitating = true, lifesteal = true, lifevision = true, lipreading = true, magicresist = true, megalithtattoo = true, mindseye = true, moontattoo = true, mosstattoo = true, nightsight = true, oxtattoo = true, parrying = true, poisonresist = true, scales = true, shroud = true, speed = true, temperance = true, thirdeye = true, weaving = true }, target = { id = 498264, hp = 63 } }, -- the state at the start
    { at = "14:58:33.129", walk = "sw" },
    { at = "14:58:33.309", prompt = true },
    { at = "14:58:33.409", items = { op = "List", list = { { 496766, "a HaHaHa lancer" }, { 498264, "an elite Quisalis assassin" }, { 498807, "an elite Quisalis assassin" } } } },
    { at = "14:58:33.409", target = { id = 498264, hp = 63, name = "an elite Quisalis assassin" } },
    { at = "14:58:33.412", room = 56567, dir = "southwest", exits = { "northeast", "south" } },
    { at = "14:58:33.412", vit = {  } },
    { at = "14:58:33.414", line = "[System]: Added LVMOVE to your free queue." },
    { at = "14:58:33.415", line = "[System]: Running queued free command: LVMOVE" },
    { at = "14:58:33.420", prompt = true },
    { at = "14:58:33.488", vit = { hp = 30765, mp = 13775 } },
    { at = "14:58:33.492", prompt = true },
    { at = "14:58:33.578", target = { id = 498264, hp = 59, name = "an elite Quisalis assassin" } },
    { at = "14:58:33.578", target = { id = 498264, hp = 57, name = "an elite Quisalis assassin" } },
    { at = "14:58:33.578", vit = { bal = 0 } },
    { at = "14:58:33.582", line = "Balance used: 1.1s." },
    { at = "14:58:33.583", prompt = true },
    { at = "14:58:33.583", vit = {  } },
    { at = "14:58:33.586", prompt = true },
    { at = "14:58:34.351", def = { bloodshield = false } },
    { at = "14:58:34.355", vit = {  } },
    { at = "14:58:34.363", prompt = true },
    { at = "14:58:34.427", prompt = true },
    { at = "14:58:34.529", prompt = true },
    { at = "14:58:34.529", vit = {  } },
    { at = "14:58:34.531", prompt = true },
    { at = "14:58:34.532", line = "You must regain balance first." },
    { at = "14:58:34.533", line = "bite 498264 was added to your balance queue." },
    { at = "14:58:34.533", prompt = true },
    { at = "14:58:34.619", target = { id = 498264, hp = 53, name = "an elite Quisalis assassin" } },
    { at = "14:58:34.621", vit = {  } },
    { at = "14:58:34.626", line = "Balance used: 2.8s." },
    { at = "14:58:34.626", prompt = true },
    { at = "14:58:34.714", target = { id = 498264, hp = 52, name = "an elite Quisalis assassin" } },
    { at = "14:58:34.722", prompt = true },
    { at = "14:58:34.782", vit = {  } },
    { at = "14:58:34.789", prompt = true },
    { at = "14:58:34.868", vit = {  } },
    { at = "14:58:34.870", prompt = true },
    { at = "14:58:34.870", vit = {  } },
    { at = "14:58:34.873", prompt = true },
    { at = "14:58:34.874", line = "You must regain balance first." },
    { at = "14:58:34.874", line = "bite 498264 was added to your balance queue." },
    { at = "14:58:34.875", prompt = true },
    { at = "14:58:34.958", aff = { deafness = true } },
    { at = "14:58:34.958", def = { deafness = true } },
    { at = "14:58:34.958", aff = { slashedthroat = true } },
    { at = "14:58:34.958", aff = { fratricide = true } },
    { at = "14:58:34.958", aff = { scytherus = true } },
    { at = "14:58:34.959", vit = { hp = 25663 } },
    { at = "14:58:34.961", hit = { 1332, "physical cutting" } },
    { at = "14:58:34.964", hit = { 3770, "poison" } },
    { at = "14:58:34.968", prompt = true },
    { at = "14:58:34.969", aff = { scytherus = false } },
    { at = "14:58:34.969", aff = { slashedthroat = false } },
    { at = "14:58:34.969", aff = { voyria = false } },
    { at = "14:58:34.970", aff = { depression = false } },
    { at = "14:58:34.970", vit = { hp = 28124 } },
    { at = "14:58:34.972", line = "You feel your health and mana replenished." },
    { at = "14:58:34.973", prompt = true },
    { at = "14:58:35.629", target = { id = 498264, hp = 48, name = "an elite Quisalis assassin" } },
    { at = "14:58:35.629", target = { id = 498264, hp = 47, name = "an elite Quisalis assassin" } },
    { at = "14:58:35.630", vit = { hp = 28739 } },
    { at = "14:58:35.636", prompt = true },
    { at = "14:58:35.719", prompt = true },
    { at = "14:58:35.825", prompt = true },
    { at = "14:58:35.932", prompt = true },
    { at = "14:58:36.013", aff = { impaled = true } },
    { at = "14:58:36.013", aff = { prone = true } },
    { at = "14:58:36.014", vit = {  } },
    { at = "14:58:36.017", prompt = true },
    { at = "14:58:36.072", vit = { mp = 13737 } },
    { at = "14:58:36.075", prompt = true },
    { at = "14:58:36.361", prompt = true },
    { at = "14:58:36.452", prompt = true },
    { at = "14:58:36.549", prompt = true },
    { at = "14:58:36.549", aff = { weariness = true } },
    { at = "14:58:36.549", aff = { scytherus = true } },
    { at = "14:58:36.549", vit = { hp = 17027 } },
    { at = "14:58:36.551", hit = { 7107, "asphyxiation" } },
    { at = "14:58:36.554", hit = { 4605, "poison" } },
    { at = "14:58:36.556", prompt = true },
    { at = "14:58:36.636", target = { id = 498264, hp = 46, name = "an elite Quisalis assassin" } },
    { at = "14:58:36.640", prompt = true },
    { at = "14:58:36.733", aff = { addiction = false } },
    { at = "14:58:36.733", vit = { hp = 22994 } },
    { at = "14:58:36.736", line = "The elixir heals and soothes you." },
    { at = "14:58:36.737", prompt = true },
    { at = "14:58:37.433", vit = { bal = 1 } },
    { at = "14:58:37.438", prompt = true },
    { at = "14:58:37.553", aff = { deafness = false } },
    { at = "14:58:37.553", def = { deafness = false } },
    { at = "14:58:37.553", vit = { hp = 21931 } },
    { at = "14:58:37.555", hit = { 1063, "physical blunt" } },
    { at = "14:58:37.557", prompt = true },
    { at = "14:58:37.841", line = "You are no longer stunned." },
    { at = "14:58:37.842", prompt = true },
    { at = "14:58:37.923", vit = {  } },
    { at = "14:58:37.926", prompt = true },
    { at = "14:58:38.019", prompt = true },
    { at = "14:58:38.020", line = "[System]: Added LVMOVE to your free queue." },
    { at = "14:58:38.022", prompt = true },
    { at = "14:58:38.022", vit = { bal = 0 } },
    { at = "14:58:38.023", line = "Balance used: 0.9s." },
    { at = "14:58:38.023", prompt = true },
    { at = "14:58:38.119", vit = { hp = 21874 } },
    { at = "14:58:38.120", hit = { 57, "raw" } },
    { at = "14:58:38.122", prompt = true },
    { at = "14:58:38.122", def = { insulation = false } },
    { at = "14:58:38.122", aff = { deafness = true } },
    { at = "14:58:38.122", def = { deafness = true } },
    { at = "14:58:38.123", vit = { hp = 30765, mp = 13775 } },
    { at = "14:58:38.124", hit = { 4194, "poison" } },
    { at = "14:58:38.124", predict = "recklessness" },
    { at = "14:58:38.127", prompt = true },
    { at = "14:58:38.231", prompt = true },
    { at = "14:58:38.231", aff = { scytherus = false } },
    { at = "14:58:38.231", def = { insulation = true } },
    { at = "14:58:38.234", prompt = true },
    { at = "14:58:38.330", prompt = true },
    { at = "14:58:38.331", prompt = true },
    { at = "14:58:38.441", aff = { sandfever = true } },
    { at = "14:58:38.444", prompt = true },
    { at = "14:58:38.630", aff = { impatience = true } },
    { at = "14:58:38.630", aff = { itching = true } },
    { at = "14:58:38.630", vit = {  } },
    { at = "14:58:38.632", prompt = true },
    { at = "14:58:38.922", vit = { bal = 1 } },
    { at = "14:58:38.925", prompt = true },
    { at = "14:58:39.111", vit = {  } },
    { at = "14:58:39.114", prompt = true },
    { at = "14:58:39.114", vit = {  } },
    { at = "14:58:39.116", prompt = true },
    { at = "14:58:39.226", vit = {  } },
    { at = "14:58:39.229", prompt = true },
    { at = "14:58:39.230", prompt = true },
    { at = "14:58:39.445", aff = { itching = false } },
    { at = "14:58:39.449", prompt = true },
    { at = "14:58:39.689", def = { insulation = false } },
    { at = "14:58:39.689", aff = { scytherus = true } },
    { at = "14:58:39.694", prompt = true },
    { at = "14:58:39.802", vit = {  } },
    { at = "14:58:39.804", prompt = true },
    { at = "14:58:40.016", aff = { sandfever = false } },
    { at = "14:58:40.020", prompt = true },
    { at = "14:58:40.110", vit = {  } },
    { at = "14:58:40.112", prompt = true },
    { at = "14:58:40.266", prompt = true },
    { at = "14:58:40.483", def = { insulation = true } },
    { at = "14:58:40.490", prompt = true },
    { at = "14:58:40.573", aff = { impaled = false } },
    { at = "14:58:40.573", aff = { prone = false } },
    { at = "14:58:40.577", prompt = true },
    { at = "14:58:40.577", vit = { bal = 0 } },
    { at = "14:58:40.578", line = "[System]: Running queued free command: LVMOVE" },
    { at = "14:58:40.578", line = "You begin to tumble agilely to the northeast." },
    { at = "14:58:40.579", line = "Balance used: 8.3s." },
    { at = "14:58:40.579", prompt = true },
    { at = "14:58:40.579", def = { cloak = false } },
    { at = "14:58:40.579", items = { op = "List", list = {} } },
    { at = "14:58:40.581", room = 64787, dir = "northeast", exits = { "south", "southwest" } },
    { at = "14:58:40.583", line = "You tumble out of the room." },
    { at = "14:58:40.583", line = "Your inelegant departure sends your pursuers reeling in confusion." },
    { at = "14:58:40.584", prompt = true },
    { at = "14:58:40.641", prompt = true },
    { at = "14:58:40.641", def = { insulation = false } },
    { at = "14:58:40.643", prompt = true },
    { at = "14:58:40.731", aff = { brokenleftarm = true } },
    { at = "14:58:40.731", aff = { brokenrightarm = true } },
    { at = "14:58:40.734", prompt = true },
    { at = "14:58:40.822", prompt = true },
    { at = "14:58:41.109", prompt = true },
    { at = "14:58:41.356", prompt = true },
    { at = "14:58:41.441", aff = { brokenleftarm = false } },
    { at = "14:58:41.444", prompt = true },
    { at = "14:58:41.446", prompt = true },
    { at = "14:58:41.539", aff = { voyria = true } },
    { at = "14:58:41.542", prompt = true },
    { at = "14:58:41.630", aff = { fratricide = false } },
    { at = "14:58:41.630", aff = { voyria = false } },
    { at = "14:58:41.635", prompt = true },
    { at = "14:58:41.723", aff = { stupidity = true } },
    { at = "14:58:41.725", prompt = true },
    { at = "14:58:41.817", aff = { hellsight = false } },
    { at = "14:58:41.820", prompt = true },
    { at = "14:58:42.056", aff = { shivering = true } },
    { at = "14:58:42.057", vit = {  } },
    { at = "14:58:42.059", prompt = true },
    { at = "14:58:42.403", prompt = true },
    { at = "14:58:42.592", aff = { brokenrightarm = false } },
    { at = "14:58:42.596", prompt = true },
    { at = "14:58:42.669", prompt = true },
    { at = "14:58:43.162", vit = {  } },
    { at = "14:58:43.165", prompt = true },
    { at = "14:58:43.388", def = { coldresist = false } },
    { at = "14:58:43.388", def = { electricresist = false } },
    { at = "14:58:43.388", def = { fireresist = false } },
    { at = "14:58:43.388", def = { temperance = false } },
    { at = "14:58:43.389", def = { groundwatch = false } },
    { at = "14:58:43.389", def = { kola = false } },
    { at = "14:58:43.389", def = { levitating = false } },
    { at = "14:58:43.389", def = { magicresist = false } },
    { at = "14:58:43.389", def = { nightsight = false } },
    { at = "14:58:43.389", def = { thirdeye = false } },
    { at = "14:58:43.389", def = { poisonresist = false } },
    { at = "14:58:43.389", def = { avoid = false } },
    { at = "14:58:43.389", def = { deathsight = false } },
    { at = "14:58:43.389", def = { lifevision = false } },
    { at = "14:58:43.389", def = { mindseye = false } },
    { at = "14:58:43.389", def = { fangbarrier = false } },
    { at = "14:58:43.389", def = { astronomy = false } },
    { at = "14:58:43.389", def = { shroud = false } },
    { at = "14:58:43.389", def = { ghost = false } },
    { at = "14:58:43.389", def = { lipreading = false } },
    { at = "14:58:43.389", def = { scales = false } },
    { at = "14:58:43.389", def = { weaving = false } },
    { at = "14:58:43.389", def = { insomnia = false } },
    { at = "14:58:43.389", aff = { insomnia = false } },
    { at = "14:58:43.389", aff = { blindness = false } },
    { at = "14:58:43.389", items = { op = "List", list = {} } },
    { at = "14:58:43.389", def = { blindness = false } },
    { at = "14:58:43.389", aff = { weariness = false } },
    { at = "14:58:43.389", aff = { recklessness = false } },
    { at = "14:58:43.390", aff = { sensitivity = false } },
    { at = "14:58:43.390", aff = { deafness = false } },
    { at = "14:58:43.390", def = { deafness = false } },
    { at = "14:58:43.390", aff = { impatience = false } },
    { at = "14:58:43.390", aff = { scytherus = false } },
    { at = "14:58:43.390", aff = { healthleech = false } },
    { at = "14:58:43.390", aff = { darkshade = false } },
    { at = "14:58:43.390", aff = { stupidity = false } },
    { at = "14:58:43.390", aff = { shivering = false } },
    { at = "14:58:43.390", items = { op = "List", list = {} } },
    { at = "14:58:43.390", items = { op = "List", list = {} } },
    { at = "14:58:43.391", items = { op = "Add", 494261, "a phantom grizzly bear" } },
    { at = "14:58:43.393", items = { op = "List", list = {} } },
    { at = "14:58:43.396", room = 69948, exits = { "down" } },
    { at = "14:58:43.396", vit = { bal = 1 } },
  },
  properties = {
    { name = "anchor: in 56567 with the three of them, before their first blow", anchor = true, at = "14:58:33.420",
      check = function(_, ctx)
        local n = 0
        for _ in pairs(ataxia.denizensHere) do n = n + 1 end
        return ctx.MAP.current == 56567 and n == 3 and target == 498264 and ataxia.vitals.hpp == 96,
          "room " .. tostring(ctx.MAP.current) .. ", " .. n .. " denizens, target " .. tostring(target) .. ", health " .. tostring(ataxia.vitals.hpp) .. "%"
      end },
    { name = "the first attack in there carries the step back ne", at = "14:58:33.500",
      check = function(rec, ctx)
        for _, m in ipairs(ctx.H.moves(rec, "14:58:33.400", "14:58:33.500")) do
          if m.body:find("ne$") then return true, ctx.H.stamp(m.t) .. " " .. m.body end
        end
        return false, "the first attack went alone"
      end },
    -- Ledger T105. The sip balance was back at 14:58:41.11 and the potash balance at 14:58:40.82 (the raw record); the server reads the same false 100%.
    { name = "next door, our health hidden and our own estimate falling, a heal of ours goes out before the death", at = "14:58:43.300",
      check = function(rec, ctx)
        for _, x in ipairs(ctx.H.between(rec, "14:58:40.800", "14:58:43.300")) do
          if x.cmd:find("sip health", 1, true) or x.cmd:find("eat potash", 1, true) or x.cmd:find("eat moss", 1, true) then return true, ctx.H.stamp(x.t) .. " " .. x.cmd end
        end
        return false, "no sip and no potash of ours in 2.5 s with our health hidden"
      end },
  },
}
