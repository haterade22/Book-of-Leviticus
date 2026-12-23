--[[mudlet
type: script
name: Curing Class Rows
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- System-related
- Curing Stuff
- Priority-related
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- THE FIRST CLASS LAYER OF THE CURING SYNC (010), 2026-12-16.
--
-- The rows of the PvP curing-set audit of 2026-12-16 ("Are our curing sets correct for the classes they fight?"; its table
-- "Proposed priorities: the first class layer"), for the class sets that EXIST on the server and are on classDetect's allowed
-- list. Every other row of a class set stays the player's own: the sync touches only the names below.
-- The values each set held on 2026-12-16 (the live read of all 21 sets) are the "was" in each source; all 30 were checked
-- against that read. Under the sync's three-way merge (010) none of them is written by itself on the first run: the set has
-- no BASE yet, so `levi curing sync status` lists each one as "differs from the package", and the player chooses
-- `levi curing sync apply` or `keep`.
-- NOT here: the proposed sets for the Air Lord, Jester, Magi and Shaman (the server is at 22 of 22 sets; the proposal is in
-- .claude/projects/curing/README.md, "The curing sync", for the maintainer).

ataxiaCuringSync = ataxiaCuringSync or {}
local CS = ataxiaCuringSync

local A = "PvP audit 2026-12-16: "
local function r(value, why) return { value = value, source = A .. why } end
-- The second source, 2026-12-21: our fight logs against the read of all sets of 2026-12-16 (kb/raw/live/2026-12-16_curingsets-read.txt).
-- Two eaten afflictions at one priority: the server picks, and between paralysis and nausea (both 3 on `knights`) it ate for
-- nausea 13 times of 15 (OURS, UNCHECKED, 2026-12-16 Arcturus, 296 s). So paralysis stands alone on top of what a class gives
-- by the mouth: docs/reviews/rca-knights-set-tie-2026-12-21.md, test_curing_rows_tie_2026_12_21.lua.
local function f(value, why) return { value = value, source = "Fight review 2026-12-21: " .. why } end

CS.auditRows = {
  depthswalker = {
    depression   = r(4, "a SHADOW DICTATE amplifier (docs/kill-paths.md, CONFIRMED KILL); matrix: gives. Was 12"),
    retribution  = r(4, "a SHADOW DICTATE amplifier (docs/kill-paths.md, CONFIRMED KILL); matrix: gives. Was 12"),
    parasite     = r(5, "a SHADOW DICTATE amplifier; the matrix names it only, so the give is UNVERIFIED. Was 12"),
    recklessness = r(5, "hid a lethal state in a confirmed kill (docs/kill-paths.md). Was 16"),
    manaleech    = r(6, "DICTATE is a mana threshold; matrix: gives. INFERRED. Was 17"),
    disrupted    = r(3, "on the matrix's never_ignore list; 1 in 12 of the 14 class sets read. Was 14"),
  },
  serpent = {
    asthma      = r(2, "truelock CONFIRMED KILL x2 (docs/kill-paths.md, Serpent); 4 Serpent herb afflictions above it. Was 7"),
    anorexia    = r(1, "the same truelock; 1 in 12 of the 14 class sets read. Was 4"),
    impatience  = r(2, "the same truelock (the monkshood/hypochondria impatience). Was 4"),
    haemophilia = r(5, "the bomb route: addiction + nausea + haemophilia (docs/kill-paths.md, Serpent). Was 11"),
    addiction   = r(5, "the bomb route (docs/kill-paths.md, Serpent). Was 9"),
    nausea      = r(5, "the bomb route (docs/kill-paths.md, Serpent). Was 8"),
  },
  shikudo = {
    asthma          = r(2, "lock route and KAI CHOKE (matrix route); 8 Shikudo herb afflictions above it. Was 7"),
    damagedleftleg  = r(4, "the class aims at the legs (matrix parry_targets); UNVERIFIED that 25 was not for our own Shikudo play. Was 25"),
    damagedrightleg = r(4, "the class aims at the legs (matrix parry_targets); UNVERIFIED that 25 was not for our own Shikudo play. Was 25"),
    damagedleftarm  = r(6, "the class aims at the arms (matrix parry_targets); same UNVERIFIED. Was 25"),
    damagedrightarm = r(6, "the class aims at the arms (matrix parry_targets); same UNVERIFIED. Was 25"),
    confusion       = r(8, "matrix: Shikudo gives confusion. Was 20"),
  },
  knights = {
    paralysis = f(2, "tied with nausea at 3, the server ate for nausea first; paralysis stops our attack, our leaving and our parry. Was 3"),
    asthma    = f(3, "truelock buildable (matrix), 14 Runewarden herb afflictions above it; the audit's 2 would tie with paralysis. Was 7"),
  },
  waterlord = {
    paralysis   = f(2, "tied with nausea at 4, under asthma, weariness and stupidity at 3 (the set read); no Water Lord fight measured. Was 4"),
    haemophilia = r(5, "Desiccate needs severe bleeding (matrix route, DOSSIER). Was 11"),
  },
  unnamable = {
    damagedhead = r(4, "Behead route (DOSSIER, ASSUMED); no rule raises the head for this class. Was 7"),
    mangledhead = r(4, "Behead route (DOSSIER, ASSUMED); no rule raises the head for this class. Was 7"),
  },
  infernal = {
    damagedleftleg  = r(4, "VIVISECT needs all four limbs withered (kb/raw/abadmin/oppression_vivisect_2846.txt); an ignored damaged limb is never restored. Level UNVERIFIED. Was 26"),
    damagedrightleg = r(4, "VIVISECT needs all four limbs withered (record 2846); level UNVERIFIED. Was 26"),
    damagedleftarm  = r(6, "VIVISECT needs all four limbs withered (record 2846); level UNVERIFIED. Was 26"),
    damagedrightarm = r(6, "VIVISECT needs all four limbs withered (record 2846); level UNVERIFIED. Was 26"),
    haemophilia     = r(6, "matrix: Infernal gives it (bleeding). Was 11"),
    confusion       = r(8, "matrix: Infernal gives it. Was 20"),
  },
}

-- One layer by this name: a reload replaces it instead of adding a second one.
CS.classLayers = CS.classLayers or {}
local LAYER = "PvP audit 2026-12-16"
for i = #CS.classLayers, 1, -1 do
  if type(CS.classLayers[i]) == "table" and CS.classLayers[i].name == LAYER then table.remove(CS.classLayers, i) end
end
table.insert(CS.classLayers, 1, { name = LAYER, rows = function(set) return CS.auditRows[set] end })
